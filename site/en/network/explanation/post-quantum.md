# Post-quantum cryptography

What the lab changed after the NSA advisory of 2026-12-01, and where it stood before ([#857](https://github.com/admin/nixlab/issues/857)). In short: **every key exchange the lab controls is post-quantum now** (SSH, TLS, sops). WireGuard inside the NetBird mesh is the exception: NetBird 0.85.0 added a post-quantum pre-shared key, which runs on four peers so far; until every peer has it, the flows in the mesh carry their own TLS. Authentication (signatures, certificates) stays classical for now, with a written contingency plan.

## Why

On 2026-12-01 the NSA published an advisory urging an immediate move to post-quantum cryptography ([PDF](https://media.defense.gov/2026/Dec/01/2004039413/-1/-1/0/CSA_Immediate_Actions_Push_Toward_PQC.PDF)). Filippo Valsorda reads it as: 256-bit elliptic curves – P-256, X25519, Ed25519 – are likely weakened by a *classical* attack, RSA-3072 and P-384 do as a stopgap, ML-KEM and ML-DSA are the target ([What to Make of the NSA Advisory](https://words.filippo.io/nsa-advisory/)). That is his interpretation, not an NSA statement; the joint ONCD/NSA/CISA statement calls it no "immediate and widespread threat".

The order follows from what a broken algorithm costs:

| Broken part | Consequence | Priority |
| --- | --- | --- |
| **Key exchange** (X25519, P-256 ECDH) | Traffic recorded today and ciphertext stored today become readable later ("harvest now, decrypt later") | first |
| **Signatures** (Ed25519, ECDSA P-256) | Only live attacks: impersonating a host or user while sitting on the path | second, prepared |

Post-quantum here always means **hybrid**: ML-KEM-768 or sntrup761 together with X25519 (ML-KEM-1024 in NetBird's pre-shared key). A connection stays safe as long as *one* of the two holds.

## Before and after

As of 2026-12-11. "Checked" means a handshake or a decryption was run against the live system, not only the configuration read.

| Area | Before (2026-12-05) | After | Change |
| --- | --- | --- | --- |
| SSH client on gusto | `ecdh-sha2-nistp256` to every server that still accepts P-256 (gruffi, OpenWrt devices, GitHub): macOS' `/etc/ssh/crypto.conf` moves P-256 to the front, and nixpkgs' ssh reads it too | `mlkem768x25519-sha256` everywhere, checked against gruffi and GitHub | #858 |
| sshd on OpenWrt (gruffi, ap-dachboden, sw-dachboden, sw-og-flur) | offered P-256 and plain curve25519 | only `mlkem768x25519-sha256` and `sntrup761x25519-sha512`; a P-256-only client is refused (checked) | #861 |
| sshd on the NixOS hosts | NixOS default: ML-KEM first, but plain curve25519 and DH group exchange as fallback | same list as OpenWrt (`modules/ssh.nix`); a curve25519-only client is refused (checked on the seven hosts of 2026-12-05; sunni, set up later, uses the same module). The initrd sshd on remote-collector takes the setting over by itself (checked in the generated configuration) | #862 |
| sshd on the Macs (gusto, zorlock) | Apple's default: `ecdh-sha2-nistp256` first, so a client with Apple's defaults (the work Mac at the agent gate) got P-256; plain curve25519 offered too | same list as the NixOS hosts (`modules/darwin/sshd-pq.nix`), in a drop-in that sorts before Apple's `100-macos.conf` | #1048 |
| TLS on the web fronts (nginx, Traefik) | already `X25519MLKEM768` (OpenSSL 3.5, Go) | unchanged, checked on every public name | – |
| sops/age (149 files) | 12 X25519 recipients, the YubiKey's PIV key (P-256), host keys derived from the ed25519 SSH host keys; ciphertext in the GitHub repository | hybrid ML-KEM-768 recipients only: one PQ key per host (`/var/lib/sops-nix/key.txt`), `admin-pq`, `workstation-pq` (guarded by the YubiKey); the classic recipients are removed and every file has a new data key (`sops rotate`); sops-nix no longer reads SSH host keys (`sops.age.sshKeyPaths = [ ]`) and ssh-to-age is used nowhere; checked per host and per file | #924, #934, #949 (phase A), #950 (phase B) |
| Flows in the NetBird mesh | WireGuard (X25519) carried telemetry, journals, basic-auth passwords and the reverse proxy's backend traffic in plain HTTP | telemetry ingest, the reverse proxy's backends and the DNS-01 proxy over TLS 1.3 with `X25519MLKEM768`, clients included; the plain telemetry port is closed; the rest is accepted with a reason, see [Mesh](#mesh) | #929, #935, #980, #986, #998 |
| WireGuard handshake in the NetBird mesh | X25519 only; Rosenpass off since its re-keying broke tunnels | NetBird 0.85.0 on every NixOS and macOS client; its hybrid ML-KEM-1024 pre-shared key (`services.netbirdMesh.pqMlkem`) runs `permissive` on ursalia, tummi, grammi and Home Assistant, stable over the first 24 hours on the test pair | #1081, #1106, #1121 |
| ACME certificates | ECDSA P-256 | ECDSA **P-384** on the NixOS hosts, dns01proxy, zorlock's Caddy, gruffi and the Home Assistant add-on; checked over the public path | #932 |
| SSH user keys, git signing, host keys | Ed25519 (YubiKey FIDO, `sk-ssh-ed25519`) | unchanged; [contingency plan](../../secrets/how-to/pq-auth-contingency.md) written | #925 |
| DKIM on sunni (new) | – | RSA-3072 only, no Ed25519 selector, rotation every six months | #853 |
| NetBird peer authentication (planned) | shared relay secret | Ed25519 tokens: an improvement for authentication, no PQ option | #841 |

## Mesh

The NetBird mesh is WireGuard, and WireGuard's handshake is X25519 only. Its older post-quantum option, Rosenpass, has been deprecated since 0.82 and stays off here (`modules/netbird.nix`). The relay's TLS wrapper (`mesh.homelab.example`) negotiates `X25519MLKEM768`, but the WireGuard packets inside it are still X25519.

NetBird 0.85.0 brings the successor (netbirdio/netbird#7098): the two peers derive a pre-shared key from a hybrid X25519 + ML-KEM-1024 exchange and feed it into WireGuard, so the tunnel holds as long as one of the two holds. `services.netbirdMesh.pqMlkem` sets it per host: `off` (default), `permissive` (a PQ key with every peer that offers one, classic WireGuard with the rest) or `strict` (no tunnel without it). As of 2026-12-11 ursalia and tummi run `permissive`: over the first 24 hours their tunnel used the PQ key the whole time, and no other peer moved from P2P to relay (#1081). The metrics `nixlab_netbird_pq_*` show per host whether the exchange is on and how many connected peers use it; they come from the daemon's status, because the client's own metrics endpoint has none of it. Since the evening of 2026-12-11 grammi and Home Assistant use it too, for the two flows without their own TLS (#1121, #988); grammi watches that pair (`services.netbirdMesh.pqWatchPeers`), and the alert `NetbirdPeerNotQuantumResistant` fires if it falls back to classic WireGuard. `strict` waits until every peer can do it: gruffi needs NetBird 0.85 in openwrt/packages, mudi7, the NanoKVM, the phones and the reverse proxy's embedded client are not on it yet.

Until then the lab protects what crosses the mesh one layer up as well: a flow that is not already SSH or TLS with a PQ hybrid gets its own TLS 1.3, or is accepted with a reason. The starting point was an inventory of every flow the NetBird policies allow (`terraform/netbird/`, default deny); each one is listed with source, target, port, protocol, sensitivity and state in [Mesh flows](../reference/pq-mesh-flows.md).

| Kind of flow | Before | Now |
| --- | --- | --- |
| Telemetry ingest: every host's metrics and journals, with basic auth | HTTP in the tunnel | TLS 1.3 with `X25519MLKEM768`, certificate P-384 (#929); senders switched (#935); the plain port is closed (#980) |
| Reverse proxy to the web apps (documents, photos, bookmarks …) | HTTP in the tunnel | TLS 1.3 between proxy and backend, self-signed certificate per host (#986) |
| DNS-01 proxy | HTTPS with basic auth | already TLS 1.3 with `X25519MLKEM768`; both clients checked to negotiate it (#998, #999) |
| Monitoring and alerts to Home Assistant | HTTP with token | NetBird's ML-KEM pre-shared key between grammi and Home Assistant, checked (#1121); TLS in Home Assistant later as a second layer (#988) |
| Admin tools, test devices, port-80 redirects | HTTP | accepted: only from the admin workstation, no secrets, or redirects only |
| SMB, ESPHome API | their own encryption | accepted: the keys do not depend on X25519 (SMB3 from the password, ESPHome from a pre-shared key) |
| Routes into the home and site networks, exit nodes | user traffic, mostly TLS | accepted: no worse than without the mesh |

Already post-quantum and not affected: SSH everywhere, the web fronts on 443, the relay's TLS and MQTT over TLS. Object storage, the identity provider and the Nix cache use public TLS, not the mesh.

## What stays open

| Gap | Why | Tracked in |
| --- | --- | --- |
| sops: values in the Git history | stay encrypted to the classic recipients there (phase B only converted the current files) | #951 (phase C) |
| WireGuard in the mesh | NetBird's ML-KEM pre-shared key runs only on ursalia, tummi, grammi and Home Assistant; more hosts, the reverse proxy, the account-wide setting and `strict` are separate decisions; the flows above carry their own TLS meanwhile | #1081, [Mesh flows](../reference/pq-mesh-flows.md) |
| Authentication: Ed25519 and ECDSA P-256 | no hardware token can hold ML-DSA keys yet; not retroactive | [contingency plan](../../secrets/how-to/pq-auth-contingency.md) |
| NetBird reverse proxy certificates stay P-256 | `autocert` has no key-type setting | netbirdio/netbird#8856 |
| DKIM2 with ML-DSA-44 | draft, no receiver verifies it | #857 |
| FileVault unlock before login on zorlock | a separate SSH service of macOS, not configured by `sshd_config`; reached from the home LAN only | – |
| Old switches at the Hackspace | they only speak SHA-1 key exchange; gusto's client adds it for `switch-*` and their networks only (`hosts/gusto/ssh.nix`) | – |
| ap-keller, br-multy1 | not set up yet; get the sshd setting with their image | #286, #285 |

## Checking it yourself

SSH key exchange (`-o ControlPath=none`, otherwise an open ControlMaster connection answers and no key exchange is logged):

```bash
ssh -v -o ControlPath=none ursalia true 2>&1 | grep "kex: algorithm"
ssh -o ControlPath=none -o BatchMode=yes -o KexAlgorithms=curve25519-sha256 ursalia true
```

The first must print `mlkem768x25519-sha256`, the second "no matching key exchange method".

TLS key exchange and certificate key:

```bash
nix shell nixpkgs#openssl -c openssl s_client -connect auth.homelab.example:443 -servername auth.homelab.example </dev/null 2>&1 | grep -E "Negotiated TLS1.3 group|Peer signature type"
```

Expected: `X25519MLKEM768` and `ecdsa_secp384r1_sha384`.

NetBird's pre-shared key, on a host with `pqMlkem` set (the daemon gives per-peer details only to root):

```bash
sudo netbird-mesh status --json | jq -r '.peers.details[] | select(.status == "Connected") | "\(.fqdn) \(.quantumResistance)"'
```

`true` marks a peer whose last WireGuard handshake used the ML-KEM key.

sops: `checks.sops-recipients` requires a `&<host>-pq` recipient for every host in the matching rule and in each file it reads; `checks.inventory-sops` requires it for every installed host and allows only `age1pq1` recipients in `.sops.yaml` and in every sops file; `checks.sops-age-pq` tests the per-host PQ key in a VM.

## Lessons

- **macOS reorders SSH key exchange.** `/etc/ssh/crypto.conf` (a link to `crypto/apple.conf`) sets `KexAlgorithms ^ecdh-sha2-nistp256` for every host, and nixpkgs' ssh reads `/etc/ssh/ssh_config` as well. `~/.ssh/config` is read first and the first value wins, so a `KexAlgorithms` line in the last `Host *` block of `hosts/gusto/ssh.nix` replaces it.
- **NixOS hosts hid the problem.** Their sshd did not offer P-256, so gusto still got ML-KEM there; only servers that accept P-256 showed it.
- **`/etc/init.d/sshd restart` over SSH on OpenWrt kills itself:** stopping sshd ends the session and with it the script, before the start half runs. sshd on gruffi stayed down until it was started in LuCI. `kill -HUP "$(cat /var/run/sshd.pid)"` reloads without dropping sessions; the GS1900 switches need about ten seconds before they accept new connections.
- **Changing `security.acme` `keyType` changes the account.** The lego account directory depends on the key type, so new Let's Encrypt accounts would break the CAA `accounturi` pins. `--key-type ec384` in `extraLegoFlags` changes only the certificate key.
- **NetBird 0.83 hides per-peer status from other users.** `netbird status` lists the peers only for the daemon's own user (root here); any other user gets the summary without them. The `netbird-pq` metrics job therefore runs as root with only `CAP_DAC_READ_SEARCH`.
- **The YubiKey guards the workstation's PQ key instead of holding it.** When the PQ recipients were set up, age-plugin-yubikey (0.5.1) had no post-quantum key type, so `workstation-pq` is a software key encrypted to the YubiKey's PIV key. As of 2026-12-11 that has changed upstream: age-plugin-yubikey 0.6.0 (2026-12-03) generates hybrid `age1tagpq1…` identities by default (ML-KEM-768 with P-256). Only the P-256 half lives in the YubiKey; the ML-KEM seed sits in a PIV data object, sealed with a PIN-protected key, and unlike the P-256 key it can be read out of the YubiKey, and the touch policy does not protect it. age 1.4.0 (2026-12-01) generates post-quantum keys by default and warns on every use of a classic one. gusto still runs 0.5.1 until nixpkgs has 0.6.0 (#816); whether the YubiKey should hold a hybrid identity is decided in #950.

Next: [---](../reference/lab-map.md).
