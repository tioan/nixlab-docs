# 30-minute SSH certificates for the agent

`lab-cert` on gusto signs a short-lived SSH certificate with the lab's user CA (a YubiKey key) and hands it to Claude Code's ssh. The hosts' side is [sshd: user CA](../explanation/access.md#ssh-user-ca) ([admin/nixlab#1962](https://github.com/admin/nixlab/issues/1962)); this page is the signing routine ([admin/nixlab#1964](https://github.com/admin/nixlab/issues/1964), spec [#1960](https://github.com/admin/nixlab/issues/1960)). Code: `hosts/gusto/lab-cert.sh`, `hosts/gusto/lab-cert.nix`.

## Issue a certificate

```sh
lab-cert read [--issue <n>] [--reason <text>]
lab-cert root <host>... --issue <n> --reason <text>
```

- `read` signs the principal `agent-read` (login as the user `agent`, forced command with a fixed list of read-only questions).
- `root` signs one principal `agent-root@<host>` per host. `--issue` and `--reason` are required; the key ID is `claude/<session>/<issue>/<reason>` (the reason is cut to plain characters). The session comes from `CLAUDE_CODE_SESSION_ID`, then `LAB_CERT_SESSION`, else `none`.

Per call: an ephemeral ed25519 key, signed with `-V +30m` and a unique serial (the millisecond), one working directory per issuance. Key and certificate go into a dedicated ssh-agent (`ssh-add -t 1800`, socket `$XDG_STATE_HOME/lab-cert/agent.sock`), then the key files are removed. A notification "Antippen: cert agent-root@zummi: <reason>" ([`yubikey-touch.nix`](https://github.com/admin/nixlab/blob/main/hosts/gusto/yubikey-touch.nix)) appears before the touch.

Refused while another `ssh-sk-helper` or `ssh-keygen` holds the YubiKey (a git signature, an ssh login): `lab-cert` retries once after 3 seconds, then stops.

Each issuance appends one JSON line to `$XDG_STATE_HOME/lab-cert/issuances.jsonl`: `v`, `serial`, `keyid`, `kind`, `principals`, `hosts`, `session`, `issue`, `reason`, `issued_at`, `valid_until`.

It then rewrites the counters in `$XDG_STATE_HOME/lab-cert/lab_cert.prom` from that log: `lab_cert_issued_total{kind}`, `lab_cert_root_issued_hosts_total{target}` and `lab_cert_last_issued_timestamp_seconds{kind}`. The usage exporter ([claude-usage](https://github.com/admin/nixlab/tree/main/scripts/claude-usage)) pushes the `lab_cert_*` lines of that file with its own metrics, so there is no new shipper. The dashboard "Homelab / Agent SSH certificates" shows them.

## Status

```sh
lab-cert status          # human-readable
lab-cert status --json   # schema 1
```

The JSON has `schema`, `now`, `agent` (`socket`, `running`, `identities`) and `certificates`, one entry per certificate that is valid now and whose key the agent still holds, with `remaining_seconds`.

## How ssh uses it

`hosts/gusto/ssh.nix` has `Match exec` blocks (before the YubiKey blocks) for every NixOS host, by short and mesh name: for `root@<host>` and for `agent@<host>`. They apply only if **both** hold:

1. ssh runs inside a Claude Code session (`CLAUDECODE` is set).
2. `lab-cert match` finds a valid certificate for that host (the principal and host in the log, not expired, the agent still holding it).

Then ssh uses the dedicated agent and the public certificate `$XDG_STATE_HOME/lab-cert/pub/<principal>.pub`. It opens a connection of its own each time (no `ControlMaster`), so it never shares one with your logins and none outlives the command. Anywhere else the blocks do not apply, and your own ssh keeps its keys and behaviour. Check: `ssh -G zummi | grep -i lab-cert` prints nothing in a normal shell, and the agent path inside a session with a valid certificate.

## Settings (environment, for tests)

| Variable | Default |
| --- | --- |
| `LAB_CERT_CA_KEYS` | the YubiKey handles `~/.ssh/yubikey/id_ed25519_sk_rk_lab-user-ca-{s,r}`, tried in this order |
| `LAB_CERT_STATE_DIR` | `$XDG_STATE_HOME/lab-cert` |
| `LAB_CERT_VALIDITY` | `+30m` |
| `LAB_CERT_AGENT_LIFETIME` | `1800` (seconds) |

## Test and rollout

`just test-vm lab-cert` uses a software CA and a test sshd: issue, log in, refusal after expiry, `status --json`, the Match blocks inside and outside a session, the busy retry. The YubiKey is not part of it.

After the merge: `just mac-switch gusto`, then a live test with the YubiKey once the CA key exists and the hosts trust it (`lab.ssh.userCA.keyFiles`).
