# macOS hosts

Two machines in this repo run macOS with nix-darwin instead of NixOS: **zorlock**, the Mac mini serving Ollama, and **gusto**, the MacBook that is the admin workstation. Both are `darwinConfigurations` in the same flake and use the same darwin-tested nixpkgs (`nixpkgs-darwin`). Apart from that they are opposites – one is a server nobody sits at, the other a laptop that is only ever used by a person – and several things are therefore solved differently on purpose. This page explains what the two share, where they differ, and why.

| | zorlock | gusto |
| --- | --- | --- |
| Role | LLM server (Ollama for paperless-gpt), the lab's aarch64-linux builder ([how-to](../how-to/aarch64-builds.md)) | Admin workstation: deploys, secrets, Tofu, docs |
| Configuration | `hosts/zorlock/` | `hosts/gusto/` (system) + `home.nix`, `ssh.nix` (home-manager) |
| Built and switched | on zorlock, from `/etc/nixos` (`just mac-switch zorlock`) | on gusto, from the working copy (`just mac-switch`) |
| Homebrew | off | on – the apps are casks |
| Software list | in `configuration.nix` | `hosts/gusto/apps.json` – `apps`, `apps-rm` |
| home-manager | no | yes, for admin's dotfiles |
| NetBird client | nix-darwin `services.netbird`, client from `nixpkgs-netbird` | Homebrew cask `netbird-ui` from NetBird's tap |
| NetBird login | setup key from sops, unattended | SSO (Pocket ID) in the app |
| SSH into it | yes, as admin, keys only | only the agent's forced-command key (`agent-gate`), nothing else |
| sops secrets | yes (deploy key, deSEC token, NetBird key, Wi-Fi) | only the lab cache's read key |
| Monitoring, logs | vmagent, Vector → grammi | none – not in the topology |
| Availability | always on (`criticality: service`) | intermittent (`kind: laptop`) |

Almost none of `modules/*.nix` applies to either Mac – those modules are written for NixOS (systemd, networkd, nginx); the exceptions are `hotfixes.nix` (both, through `profiles/darwin.nix`) and `dns01-names.nix` (zorlock). What does carry over is restated in each host's `configuration.nix` in nix-darwin's terms. What the two share is `modules/darwin/apps-lab.nix`: the Homebrew policy and the apps file from our own public flake [admin/nix-darwin-apps](https://github.com/tioan/nix-darwin-apps) (input `darwin-apps`, pinned by tag).

## Homebrew: one policy for both Macs

Some macOS software exists only as a Homebrew cask, or should come signed by its vendor: 1Password, Vivaldi, Arq, Ghostty, the NetBird app. The Homebrew policy of [admin/nix-darwin-apps](https://github.com/tioan/nix-darwin-apps) (`darwinApps.homebrew`, turned on in `modules/darwin/apps-lab.nix` for every `darwinConfiguration`) sets it (decided on 2026-10-21). It only takes effect where a host sets `homebrew.enable = true` – today that is gusto; on zorlock the module changes nothing, its system closure is identical with and without it.

**Homebrew and its taps are pinned in `flake.lock`.** Homebrew itself is not installed with the `curl | bash` script but by the `nix-homebrew` input. `homebrew-core`, `homebrew-cask` and every third-party tap are flake inputs (`flake = false`), with `mutableTaps = false`. There is no git checkout for `brew update` to move: which version of a cask a switch installs depends on `flake.lock` alone – the same logic as for nixpkgs. A host adds a tap with one line,

```nix
nix-homebrew.taps."netbirdio/homebrew-tap" = inputs.netbirdio-tap;
```

and `homebrew.taps` (the list nix-darwin writes into the Brewfile) is derived from that set automatically.

**Homebrew's own version comes from nix-homebrew's pin.** nix-homebrew pins Homebrew itself (7.0.11 as of 2026-11-25), and the lab uses that pin: moving it means updating the `nix-homebrew` input. For a short time this repo pinned Homebrew by its own tag, because the pin of nix-homebrew (7.0.4) lagged behind the casks: since [Homebrew/brew#24369](https://github.com/Homebrew/brew/pull/24369) (2026-10-27) homebrew-cask writes `zap :not_required`, which only Homebrew 7.0.11 and later understand ([Homebrew/brew#24315](https://github.com/Homebrew/brew/pull/24315)) – with 7.0.4 `brew bundle` stopped at `android-platform-tools`. That override is gone now that nix-homebrew pins 7.0.11 itself (admin/nixlab#8). If a cask ever needs a newer Homebrew again, the way back is an input on a release tag plus `nix-homebrew.inputs.brew-src.follows`.

**A switch does what the configuration says – and nothing else.**

- `onActivation.autoUpdate = false`: no `brew update` during a switch.
- `onActivation.upgrade = false`: no `brew upgrade` during a switch either; an installed cask stays at its version until it is upgraded on purpose.
- `onActivation.cleanup = "zap"`: whatever is installed but not declared is removed, casks including their application data (`brew uninstall --zap`). Deleting a cask from the configuration (`apps.json`) therefore really uninstalls the app with its settings. This applies to Mac App Store apps as well (Homebrew used to leave them alone). `just mac-diff` shows this before it happens, and `just mac-switch` stops before it: if the switch would remove anything, it lists it and asks `[y/N]`; without a terminal it aborts. `MAC_SWITCH_ALLOW_REMOVALS=1 just mac-switch` goes ahead without asking. Usually the fix is to declare what is missing in `apps.json` (decided on 2026-10-23, after a switch would have removed three App Store apps installed by hand).
- A downgrade stops `just mac-switch` the same way: if `nvd` lists a package going to an older version (`[D.]`, e.g. a switch from a branch without a newer pin such as a beta), it lists it and asks `[y/N]`; without a terminal it aborts. `MAC_SWITCH_ALLOW_DOWNGRADES=1 just mac-switch` goes ahead without asking (darwin-rebuild-guard 0.2.0, since 2026-12-05, after two switches from `main` had rolled HyprMac back from the beta to 0.29.0).
- The guard's own names `DARWIN_REBUILD_ALLOW_REMOVALS` and `DARWIN_REBUILD_ALLOW_DOWNGRADES`, which its hint prints, work through `just` as well. If both names are set, the `MAC_SWITCH_*` one wins.
- `global.autoUpdate = false` and `global.brewfile = true`: the same for `brew` typed by hand, and `HOMEBREW_BUNDLE_FILE` points at the generated Brewfile, so a plain `brew bundle check` compares against the configuration.

Apps with their own updater, and Mac App Store apps, keep updating themselves; the policy only concerns what Homebrew does.

**No `brew shellenv`.** Neither nix-darwin's nor nix-homebrew's shell integration is used – both would run `brew shellenv` in every new shell and put Homebrew *in front of* Nix in `PATH`. Instead `/opt/homebrew/bin` and `sbin` are added to the system `PATH` directly, after the Nix profiles and before macOS' own directories:

```text
~/.nix-profile/bin : /etc/profiles/per-user/$USER/bin : /run/current-system/sw/bin : /nix/var/nix/profiles/default/bin : /opt/homebrew/bin : /opt/homebrew/sbin : /usr/local/bin : /usr/bin : …
```

A tool from Nix always wins over the same tool from Homebrew, Homebrew wins over Apple's stubs, and opening a shell starts no `brew` at all.

### The mac-* recipes

| Recipe | What it does |
| --- | --- |
| `just mac-diff [host]` | Builds the configuration and shows what a switch would change: the Nix closure (`nvd diff`), the casks and formulae that would be **removed** (`brew bundle cleanup --zap` without `--force`) and those that would be **installed**. Changes nothing. |
| `just mac-switch [host]` | Builds, stops if Homebrew would remove anything (see above), switches, and ends with a compact summary: Nix packages added/removed/updated (nvd) and Homebrew `- removed` / `+ new`. |
| `just mac-upgrade` | Updates only the Homebrew pins (`nix-homebrew` and every input from a `github:<owner>/homebrew-<name>` repository – `homebrew-core`, `homebrew-cask`, `netbirdio-tap`, `stablyai-orca-tap`, found in `flake.lock`), switches, runs `brew upgrade` and prints `old -> new` per upgraded item, plus the NetBird client version on gusto next to the mesh's pin. The result is a `flake.lock` change to commit. |

The host defaults to `gusto`, which is built from the working copy (uncommitted changes included – but nix only sees files git knows, so `git add` new files first). `zorlock` is reached over SSH: `git pull` in `/etc/nixos`, then the same script under sudo. `deploy-zorlock` and `check-zorlock` are now short forms of `mac-switch zorlock` and `mac-diff zorlock`. The work itself is done by `darwin-rebuild-guard` from [admin/nix-darwin-apps](https://github.com/tioan/nix-darwin-apps) on the Mac (`nix run .#darwin-rebuild-guard`).

`mac-upgrade` exists only for gusto: it changes `flake.lock`, which is committed on the workstation; zorlock has no Homebrew.

### Software as data: apps.json

What a Mac runs – casks, Homebrew formulae, Mac App Store apps and nixpkgs packages – is not written into its `configuration.nix` but listed in `hosts/<host>/apps.json` (decided 2026-10-22; gusto today, zorlock does not opt in). The apps module of [admin/nix-darwin-apps](https://github.com/tioan/nix-darwin-apps) (`darwinApps.file`) turns the file into `homebrew.casks`, `homebrew.brews`, `homebrew.masApps`, `environment.systemPackages`, the user's `home.packages` and `fonts.packages`. Each entry is keyed by its name in its source and carries a `note` (why it is there) and the day it was `added`; nixpkgs entries also a `scope` (`system`, `user`, `font`). Taps stay Nix, in the host's configuration – they are flake inputs; `apps` can add one (below).

The file is data on purpose: a tool can add and remove entries without parsing Nix, and the configuration checks it on every evaluation – unknown sources or fields, a nixpkgs attribute that does not exist, an entry from a tap the host does not pin – and lists every problem at once (`checks.darwin-apps`). Its `apps.schema.json` (referenced by URL from `apps.json`) gives the editor completion and hover help.

`apps` is that tool (package `darwin-apps` from [admin/nix-darwin-apps](https://github.com/tioan/nix-darwin-apps), its settings for this repository in `.darwin-apps.json`): one round of searching, adding and removing, then one switch and one commit. It searches nixpkgs, Homebrew and the Mac App Store online, groups the hits that are the same software and marks the recommended source – for a GUI app cask before App Store before nixpkgs (signed, in `/Applications`, updates itself), for a command line tool nixpkgs before a formula. The pick is then checked against the **pin**, because a switch installs what `flake.lock` says, not what the search showed: a nixpkgs package must evaluate in `nixpkgs-darwin` (available, not unfree), a cask or formula must be in the pinned tap. A missing cask or formula can bump `homebrew-cask` / `homebrew-core` in a commit of its own – harmless, `upgrade = false` leaves installed casks alone. `nixpkgs-darwin` is never bumped there: it is the whole system of both Macs. The pinned third-party taps are searched too, offline from their pin; a cask from a tap that is not pinned yet is found by its full name (`apps stablyai/orca/orca`), and picking it pins the tap – flake input, `nix-homebrew.taps` line, `nix flake lock`, a commit of its own – after showing who publishes it and asking. That question is the trust decision: every pinned tap is trusted (decided 2026-10-23, with Orca as the first such tap). Steps: [Software on the Macs](../../operate/how-to/software.md).

## NetBird on the two Macs

Both Macs are peers in the NetBird mesh, but they get their client in two different ways. This is deliberate.

### zorlock: nix-darwin module, client from the mesh pin

`hosts/zorlock/netbird.nix` turns on nix-darwin's `services.netbird`. That module runs only the daemon – `netbird service run` as a launchd daemon, as root, state in `/var/lib/netbird` – and leaves login and settings to the user. The rest is done by a second launchd job, `netbird-login`, the same pattern as on the Linux hosts:

- The **client binary** comes from the `nixpkgs-netbird` input, the pin the NetBird server on grammi and every NixOS client use. The whole mesh moves together with `nix flake update nixpkgs-netbird` – server first, then the clients.
- **Login** is unattended: `netbird-login` registers once with a single-use setup key from `hosts/zorlock/netbird.yaml` (sops, `just netbird-key zorlock`). After that the key is spent and the peer's identity lives in `/var/lib/netbird/config.json`.
- **Rosenpass** is turned off by the same job (off mesh-wide for good since 2026-10-24, see below), the client's local Prometheus endpoint (`127.0.0.1:9191`, scraped by vmagent) on – nix-darwin's module has no `config.d` like the NixOS one.
- **Per-peer traffic:** that endpoint has no traffic counters, so a third launchd job, `netbird-status-metrics`, turns `netbird status --json` into `nixlab_netbird_peer_*` series every minute (bytes per peer and path, last handshake), written to node_exporter's textfile directory. Same jq program as the Linux hosts' state-metrics job `netbird-status` (`lib/netbird-status-metrics.nix`); the alert `NetbirdStatusMetricsStale` fires when it stops.
- After a reboot zorlock joins the mesh only once FileVault has been unlocked (over SSH on its home LAN address), because the daemon lives on the data volume. The way is `ssh zorlock` on gusto and admin's password: when zorlock does not answer in the mesh, it tries Ethernet, Wi-Fi and, from away, a jump through gruffi (`hosts/gusto/zorlock-connect.nix`), and says which. The unlock ends the connection; connect again after it. `zorlock-lan`, `zorlock-wlan` and `zorlock-away` force one path; Ethernet answers only once the cable to gruffi lan4 is plugged in. Over Wi-Fi the unlock worked in the test of 2026-11-06 with "Limit IP Address Tracking" and "Private Wi-Fi Address" off, and not with both on. They were changed together; whether one of them alone is enough is not known.
- **macOS updates** are installed with `just upgrade-macos zorlock` (never unattended). `softwareupdate --restart` restarts with an authenticated restart: on the 27.2 → 27.2.1 update of 2026-11-25 zorlock came back into the mesh by itself, without the FileVault prompt, 234 s after going down. Should that ever fail, the unlock from the home LAN remains; so the recipe only starts when zorlock's current LAN address answers from here, and prints the command for it.
- **Apple Content Caching** (`hosts/zorlock/content-caching.nix`): zorlock keeps macOS, iOS, App Store and iCloud downloads (up to 40 GB together) and serves them to devices in its own subnet. It fills on demand; there is no preloading. Limit and content come from a configuration profile, `/etc/nixlab/content-caching.mobileconfig`, installed by hand on zorlock (again after a change of it). `AssetCacheLocatorUtil` on a Mac shows whether it finds the cache.
- **Weekly restart:** Saturdays at 04:30, once the boot is two days old, zorlock restarts itself with `fdesetup authrestart` and the password from `hosts/zorlock/authrestart.yaml` (`hosts/zorlock/reboot.nix`, log `/var/log/planned-reboot.log`). Without that file there is no job. If it ever stays at the FileVault screen, unlock it from the home LAN as above.

That is what a server needs: no GUI session (zorlock should stay logged out, Ollama counts free RAM), coming back by itself, the same client version as the rest of the mesh, and metrics.

### gusto: the official app as Homebrew cask

gusto installs `netbirdio/homebrew-tap/netbird-ui`, the cask from NetBird's own tap, pinned as the flake input `netbirdio-tap` (decided on 2026-10-21). The cask is the signed menu-bar app; it depends on the formula `netbird` from the same tap (the CLI and daemon), and its installer registers the daemon as `/Library/LaunchDaemons/netbird.plist`. That is the same software the official `.pkg` installer puts on a Mac, only installed and removed through the configuration. The formula is also listed on its own (`homebrew.brews`), so `cleanup = "zap"` can never treat the daemon as an orphan and remove it from under the app.

- **Login** is interactive: in the app, with SSO through Pocket ID – the peer then belongs to the admin's user and its groups, the way a person's device should. There is no setup key and no NetBird sops file for gusto.
- **Rosenpass** is set once in the app's settings (Quantum-Resistance); the daemon keeps it in its own config. Since 2026-10-21 it is **off** on the workstation – a test against tunnels that stayed "Connected" without a WireGuard handshake after the Rosenpass key expired (upstream #3107, #3121); gusto starts the same way, off. The dead tunnels came back anyway, between two peers that both ran Rosenpass (ursalia↔zorlock, 2026-10-23: key expired without renewal, the two sides ended up with different pre-shared keys, no handshake any more – and Rosenpass itself runs through that tunnel). So since 2026-10-24 Rosenpass is **off mesh-wide**; the apps (iPhone, Apple TVs, Home Assistant) by hand. With NetBird 0.82.0 upstream deprecated Rosenpass, so it stays off for good (decision of 2026-11-03, #6).
- **Version**: whatever the pinned tap holds. It changes only with `just mac-upgrade`, which prints gusto's client version next to `nixpkgs-netbird`'s so the two do not drift far apart. The usual rule still applies: the server (grammi) is updated first, clients follow.
- **Updates from elsewhere**: the app's own update notice and NetBird's dashboard-driven auto-update must not move the version behind the configuration's back; this is checked on the first switch and switched off if the app offers it.
- No metrics endpoint and no log shipping – gusto is not monitored.

### Why not the same on both?

| Question | Answer |
| --- | --- |
| Why does gusto not use the nix-darwin module like zorlock? | That module has no menu-bar app; everything would be CLI. On a laptop that changes networks all the time, the app is how one sees at a glance whether the mesh is up, switches profiles and signs in again. Login on gusto is SSO anyway, which needs a browser and a person – the unattended setup-key job that makes zorlock's variant worthwhile does not apply. |
| Why does zorlock not use the cask? | A server must come back on its own after a reboot, without anybody signing in, with the same client version as the mesh and with metrics. The cask's app needs a GUI session, and its version follows the tap, not the mesh pin. |
| Why not `netbird-ui` from nixpkgs on gusto? | nixpkgs packages the UI for Linux first; whether it builds and runs properly on macOS (signing, the menu-bar integration) is not verified, and it would not be the signed binary NetBird ships. |
| Mac App Store? | NetBird offers no Mac App Store version (only iOS). |
| What is the price? | gusto's client version is pinned separately from the mesh's (`netbirdio-tap` instead of `nixpkgs-netbird`). `just mac-upgrade` makes the gap visible; it is closed by hand. |

### The peer in Tofu

`terraform/netbird/hackspace.tf` looks up the admin workstation by peer name (`data "netbird_peer"`) for the group `admin-workstations` – the group that may reach the Hackspace devices and the docs site. Changing the workstation (old MacBook → gusto) is done with both peers in the group for a short while: add a second data source `gusto`, `just netbird-apply`, deploy aldrin and ursalia (docs site allow-list), test, and only then remove the old peer.

## zorlock: backup and certificate { #zorlock-backup }

Since 2026-11-20 (admin/nixlab#516) zorlock backs up with restic to the bucket `zorlock-backups` in Garage on aldrin, like the servers: [`modules/darwin/restic-s3.nix`](https://github.com/tioan/nixos-restic-verified/blob/main/modules/darwin/restic-s3.nix), a launchd job at 03:45 that runs the servers' verification (`modules/restic-verified.sh`, see [When a backup counts as successful](../../operate/explanation/monitoring.md#backup-verified)). It holds what the configuration cannot recreate:

- Caddy's Let's Encrypt accounts (production and staging) under `/opt/caddy/data/acme/*/users` – `ollama.homelab.example` is pinned to them by CAA ([Certificates: deSEC tokens and CAA](../../network/explanation/access.md#acme-caa)), so a lost account would stop the renewal,
- the post-quantum age key `/var/lib/sops-nix/key.txt`, which decrypts zorlock's sops files, and the SSH host key,
- version-check's nightly results (`/opt/version-check/runs`, with `known.json`).

Not the Ollama models (38 GB, pulled again), NetBird's state (a setup key registers the peer anew), Nix caches or Claude's session data. Secrets: `just host-backup-secrets zorlock` (bucket key and a new repository password into `hosts/zorlock/backup.yaml`, the password also onto the clipboard for 1Password); by hand as root: `restic-zorlock snapshots`, `restic-zorlock init` once. The CAA check (`modules/darwin/acme-caa.nix`) runs hourly from launchd, with the same clients and metrics as on the servers.

## gusto in detail

The reasons behind gusto's setup; the complete list of what is on it, every setting and the day-to-day tasks are on [gusto – the admin workstation](../reference/gusto.md).

### Starting from scratch

gusto was set up deliberately bare (2026-10-21): no app list taken over from the old installation, only a small base. Everything else is added the moment it is needed – `apps` (into `hosts/gusto/apps.json`, switch, commit), and, if there is data, it comes back from the backup.

| Where | What |
| --- | --- |
| Casks | 1Password + `1password-cli`, Vivaldi, Arq, Claude, Ghostty, NetBird |
| System (`environment.systemPackages`) | git, gh, just, jq, neovim (`EDITOR`), curl, wget, rsync |
| admin (home-manager) | zsh, atuin, fzf, zoxide, direnv + nix-direnv, bat, eza, ripgrep, fd, tree, lazygit, btop, yazi, tmux, nvd, nix-output-monitor, uv, typst |
| Font | Maple Mono NF (Nerd Font) for Ghostty and the TUIs |
| Repo tools | sops, age, opentofu, dnscontrol, nvd – from the flake's devShell, see below |

`op` comes as a cask and not from nixpkgs because the CLI unlocks through the 1Password app with Touch ID, which only works with the vendor's signed binary.

### XDG and home-manager

Project rule: configuration lives under `~/.config/<tool>` wherever the tool supports it – zsh (`ZDOTDIR=~/.config/zsh`), git (`~/.config/git/config`), Ghostty, tmux, direnv. A tool without XDG support keeps its real file in the classic place and gets a link `~/.config/<tool>` pointing at it, e.g. `~/.config/ssh → ~/.ssh`. Data goes to `~/.local/share`, state (zsh history) to `~/.local/state`. Since 2026-12-12 the stricter rule in [Conventions](../../project/conventions.md) applies: XDG is mandatory, and this link is only the fallback for tools that cannot be redirected.

Documented exception, HyprMac (2026-12-17, #1433): HyprMac fixes its folder to `~/Library/Application Support/HyprMac` (`ConfigStore.configDir`, checked against main at 40df20a, v0.30.1); there is no environment variable, flag or defaults key, and `state.json` lives there too. An opt-in split of configuration and state was declined upstream on 2026-12-24 ([zacharytgray/HyprMac#134](https://github.com/zacharytgray/HyprMac/issues/134)): release and Debug builds share the folder and its lock, status bar scripts read `state.json` there, and `$XDG_STATE_HOME` is usually unset for apps opened from Finder or at login. The folder stays. gusto links `config.json` and `monitor-config.json` one by one (Home Manager), so only generated files are real files in it. Alternative: the whole folder may be a link, e.g. the real folder at `$XDG_CONFIG_HOME/hyprmac` with `~/Library/Application Support/HyprMac` pointing to it. Per-file links work for `config.json` and `monitor-config.json` only, not for `state.json` and `layout-snapshots.json`, because HyprMac replaces them with an atomic write that drops the link.

`PATH` gets exactly one personal directory, `~/.local/bin`: `GOBIN` points there, `CARGO_INSTALL_ROOT` is `~/.local`, and `uv tool install` uses it by default. `GOPATH` and `CARGO_HOME` live under `~/.local/share`. No `~/go/bin`, `~/.cargo/bin` or pnpm path any more.

git: name `admin`, default address `mail@personal.example`; for everything below `~/Projects/homelab/` an `includeIf gitdir:` switches to `admin@homelab.example`.

### SSH: YubiKey first, 1Password as fallback

For the lab hosts and GitHub, gusto signs in with resident FIDO keys on a YubiKey (one key per target and YubiKey, touch only) while one is plugged in; otherwise, and for every other target, with the keys in 1Password (admin/nixlab#651). There are two YubiKeys, both 5C NFC with the same keys: the primary with serial 41184579 and a black case (files and handles with the suffix `-s`) and the backup with serial 40723684 and a red case (`-r`). The 1Password keys stay authorized on the hosts as the fallback. Their PINs and PUK are in 1Password, in one note per key. The 1Password private keys exist only in 1Password; its agent offers them. Two links make the agent reachable under a path without spaces: `~/.1password/agent.sock` (home-manager) and `SSH_AUTH_SOCK` – in every shell (home-manager) and for GUI apps through `launchd.user.envVariables`.

`~/.ssh/config` is generated by home-manager (`hosts/gusto/ssh.nix`):

- **Global lines first**, before any `Host` block (`extraOptionOverrides`): `IdentitiesOnly`, `Compression`, `SendEnv`. The first value ssh finds wins, so no later block – and no included file – can change them. Exactly that had broken the old config: an included file's `Host *` sent IdentityAgent to another user's agent. `IdentityAgent` itself sits in `Host *` at the very end, so the YubiKey blocks can switch it off.
- **YubiKey blocks first** (`ykBlocks`): one `Match originalhost … exec` block per target with a YubiKey key sets `IdentityAgent none` and names only the two key handles `~/.ssh/yubikey/id_ed25519_sk_rk_<name>-s` and `-r` (the one whose YubiKey is not plugged in fails without a touch). It applies only when one of them exists, the calling ssh is nixpkgs' (Apple's `/usr/bin/ssh` cannot use FIDO keys; GUI apps keep 1Password) and the YubiKey is plugged in (`~/.ssh/yubikey-usable`). A Match block rather than an `IdentityFile` order, because ssh always tries agent keys before key files. ControlMaster keeps it to one touch per host and hour. On another machine: `cd ~/.ssh/yubikey && ssh-keygen -K` with the FIDO2 PIN, then add the suffix (`-s` or `-r`) to the files.
- **One key per target**: `IdentityFile` names the *public* half (`hosts/gusto/ssh/*.pub`, linked to `~/.ssh/pub/`). That tells the agent which key to offer; the private half never touches the disk.
- **Lab hosts are generated** from `inventory.json` – every managed host except gusto: `<host>` / `<host>.peer.homelab.example` over the mesh as root (zorlock as admin); and for hosts with a public address (aldrin, grammi, zummi) `<host>.homelab.example` as admin – root is refused on public addresses (`modules/ssh.nix`), so this fallback works when the mesh is down. The public names use `HostKeyAlias <host>.peer.homelab.example`, so all of them are checked against the one host key from the inventory.
- **Host keys** come from the inventory (`/etc/ssh/ssh_known_hosts`, like on every host); GitHub's key is pinned in `configuration.nix`. `just known-hosts` is not needed on gusto.
- By hand: `zorlock-lan`/`zorlock-wlan`/`zorlock-away` (FileVault unlock over Ethernet, Wi-Fi or from away through gruffi, addresses from the inventory), `gruffi`/`gruffi-mesh`, `arkkvm`/`arkkvm01`, the Hackspace router as jump host (with its port forwards), vogon, amnesia, unifi, git.hackspace.example, edi, a block for old switches that only *adds* legacy algorithms (`+…`), and GitHub (with a 60 s ControlMaster).

### devShell and direnv

The repo's own tools are not installed globally. `flake.nix` has `devShells.aarch64-darwin.default` with sops, age, opentofu, dnscontrol and nvd from the flake's pins; `.envrc` (`use flake`) makes direnv load it whenever a shell enters the checkout – once per checkout `direnv allow`. nix-direnv caches the shell and protects it from garbage collection. The docs tools are not in it: `just docs` and `just docs-serve` fetch their own through `nix shell`.

sops on gusto gets the workstation's post-quantum age key (`workstation-pq`, #857) through `SOPS_AGE_KEY_CMD` (`sops-age-key`, `hosts/gusto/sops-yubikey.nix`): with a YubiKey plugged in it decrypts its own copy (`~/.config/sops/age/workstation-pq.age` for the primary, `workstation-pq-40723684.age` for the backup; one touch), otherwise `op` reads the key from 1Password (`op://<vault>/<item>/password`), unlocked with Touch ID through the app – no `op signin`, no plain-text key file. Details: [gusto](../reference/gusto.md).

### DNSControl

The public DNS records live in `dns/dnsconfig.js` in this repo (until 2026-12-05 in the separate local repo `DNSControl`, whose history is kept as a git bundle in `~/Projects/homelab/archive/DNSControl.bundle`). dnscontrol comes from the flake's devShell, so from the same pins as everything else.

The providers' credentials (deSEC, OVH, hosting.de) live sops-encrypted in `dns/creds.sops.json`, never in plaintext on disk. Its rule in `.sops.yaml` names the same recipients as the Tofu modules: the PQ workstation key `workstation-pq` (1Password and YubiKey) and the `admin-pq` recovery key.

dnscontrol is run through `just/dns.just`:

- `just dns-check` checks `dnsconfig.js` offline, without credentials.
- `just dns-preview` shows what a push would change; `just dns-push` shows the preview, asks, and pushes.
- Both add `--creds '!sops -d creds.sops.json --output-type json'`: sops decrypts (`SOPS_AGE_KEY_CMD`), dnscontrol reads the JSON from its output, nothing touches the disk. `--output-type` comes last on purpose: dnscontrol takes a `--creds` value ending in `.json` for a file name, even after the `!`.

Changing a token means `sops dns/creds.sops.json` and a commit. The `.gitignore` blocks a `dns/creds.json`, so plaintext never gets in. An executable `creds.json` instead of the `!` command does not work: dnscontrol does not check the executable bit for names ending in `.json`.

Next: [Hosts & roles](../reference/hosts.md).
