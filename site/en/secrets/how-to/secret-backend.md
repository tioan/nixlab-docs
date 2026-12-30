# Read secrets from Vaultwarden instead of 1Password

How to switch a single call on gusto from 1Password to the Vaultwarden pilot ([#2047](https://github.com/admin/nixlab/issues/2047), [#2048](https://github.com/admin/nixlab/issues/2048)), and what Touch ID does on the way. 1Password stays the default; nothing changes unless you set the variable.

## The switch

`NIXLAB_SECRET_BACKEND` picks the source for every read-only call that goes through `scripts/secret-read/secret-read.sh`:

| Value | Source |
|---|---|
| `op` (default) | `op read` with the reference unchanged |
| `rbw` | `rbw get <item>`, with `--field <field>` unless the field is `password` |

The call sites keep one reference, `op://<vault>/<item>/<field>`. For `rbw` the vault part is dropped: `op://<vault>/<item>/password` becomes `rbw get <item>`, and `op://<vault>/<item>/<field>` becomes `rbw get <item> --field <field>`. An unknown value fails with a message that names the value and nothing else.

```bash
NIXLAB_SECRET_BACKEND=rbw just dns-preview                   # a recipe
NIXLAB_SECRET_BACKEND=rbw NIXLAB_SOPS_1PASSWORD=1 sops -d <secrets file>.yaml
```

`NIXLAB_SOPS_1PASSWORD=1` skips the YubiKey in `sops-age-key` (`hosts/gusto/sops-yubikey.nix`); with `NIXLAB_SECRET_BACKEND=rbw` the fallback then reads the key from the vault.

Used by the read-only recipes in `just/` (sops key for `tofu`, `dns`, `inventory`; the admin key in `netbird` and `tests`) and by the fallback in `sops-yubikey.nix`. Recipes that write stay on `op`: Stalwart accounts and app passwords, LUKS rotation, `scripts/op-store-secret.sh`.

## Setup on gusto

`just mac-switch` installs `rbw-ng` and `pinentry-mac` (Homebrew, taps pinned in `flake.lock`) and sets the configuration: server `https://vaultwarden.homelab.example`, `touch_id_unlock`, `pinentry-mac`, lock timeout 3600 s, a confirmation for every SSH signature. The account is yours to set up:

```bash
rbw config set email <your address>
rbw login
rbw sync
```

## Touch ID

- The first unlock after a reboot, after `rbw stop-agent` or after the lock timeout asks for the **master password** (pinentry window).
- Later unlocks in the same agent session ask for **Touch ID**.
- `rbw lock` or `rbw stop-agent` ends the session; the next unlock asks for the master password again.
- With the vault locked and no way to show a prompt (a headless run), `rbw get` fails and the helper says so.

## SSH agent test

`rbwAgentHosts` in `hosts/gusto/ssh.nix` lists lab hosts (for example `"zorlock"`) whose fallback `IdentityAgent` is rbw-agent's socket instead of 1Password's. It is empty by default. The YubiKey blocks stay first, so with the YubiKey plugged in nothing changes; without it, `ssh` asks for a confirmation per signature. Add a host only after the vault key's public key is in its `authorized_keys`.

## Where rbw keeps its files (XDG exception)

rbw uses macOS' native directories: configuration under `~/Library/Application Support/rbw`, cache under `~/Library/Caches/rbw`. It reads no `XDG_*_HOME`, and no variable or flag moves them, so this is a documented exception to the XDG rule in `AGENTS.md`. The sockets are not an exception. On macOS rbw-ng ignores `XDG_RUNTIME_DIR` and uses `$(getconf DARWIN_USER_TEMP_DIR)rbw-<uid>/`, created with mode 0700: a private directory under the user's temp directory, which is what the rule asks for where `XDG_RUNTIME_DIR` is unset. No wrapper is needed. Because that path is only known at runtime, `just mac-switch` keeps a symlink at `$XDG_STATE_HOME/rbw/ssh-agent-socket` that points to the agent's socket; `hosts/gusto/ssh.nix` names the symlink.

## Going back to the Homebrew core formula

The helper only uses `rbw get`, which upstream `rbw` 1.15.0 also has, so the formula can be swapped for `rbw` from Homebrew core without touching it. `touch_id_unlock` and `ssh_confirm` are rbw-ng's own keys (not checked against 1.15.0's source); with the core formula their `config set` reports an error. A failing `touch_id_unlock` lets the switch go on. A failing `ssh_confirm` prints an error and removes the socket symlink, so no host can use the rbw SSH agent without a confirmation.
