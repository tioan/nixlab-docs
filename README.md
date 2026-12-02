# nixlab – Project documentation

As of: 2026-12-03 · [Deutsch](README.de.md) · [PDF](nixlab-documentation.en.pdf) · [Website](https://tioan.github.io/nixlab-docs/)

> This documentation describes a private repo. The domain and internal addresses are replaced with example values: the domain with `homelab.example` ([RFC 2606](https://www.rfc-editor.org/rfc/rfc2606)), IPv4 per [RFC 5737](https://www.rfc-editor.org/rfc/rfc5737) (`192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24`), IPv6 per [RFC 3849](https://www.rfc-editor.org/rfc/rfc3849) (`2001:db8::/32`), the tailnet name with `example-tailnet.ts.net`. The real mesh range is a /22 out of RFC 1918. Modules, documentation and build tooling were written together with Claude (Anthropic). License: [MIT](LICENSE).


## Overview

nixlab is the flake monorepo for the **homelab.example** homelab: five NixOS hosts, a Mac mini running nix-darwin and the admin workstation gusto (a MacBook, nix-darwin + home-manager), plus three OpenTofu modules for the NetBird account, the deSEC API tokens and the GitHub repositories with their deploy keys. Everything is operated through a `justfile` from gusto; the hosts pull their own configuration from the private GitHub repo and update themselves overnight.

Short answer to the question *"Did you wire NixOS and OpenTofu together somehow?"*: **Yes, but deliberately loosely – through files in the repo, not through a shared tool.** OpenTofu writes sops-encrypted files into `hosts/<host>/` that the NixOS modules read at build time, and both sides read the same service list `hosts/grammi/proxy-services.json`. No terranix, no Tofu run from within Nix. Details in [NixOS & OpenTofu](#nixos--opentofu).

Audience: people who can read NixOS flakes, sops-nix and Terraform/OpenTofu.

## NixOS & OpenTofu

Yes, the two are wired together – with the repo as the shared interface. OpenTofu manages what exists outside the machines behind an API (NetBird account, deSEC tokens, Pocket ID groups); NixOS manages the machines. The two never talk to each other directly: Tofu only runs on the MacBook through `just`, Nix never evaluates Tofu state.

<figure class="nx-diagram">
<svg viewBox="0 0 680 452" role="img" aria-label="Tofu and NixOS only share files in the repo: OpenTofu talks to the APIs, its results land as files in the repo, and the Nix flake reads those files" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-ts{font-size:12px}.nx-tx{font-size:11px}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-coral rect{fill:#faece7;stroke:#993c1d}.nx-coral .nx-t{fill:#4a1b0c}.nx-coral .nx-s{fill:#993c1d}.nx-blue rect{fill:#e6f1fb;stroke:#185fa5}.nx-blue .nx-t{fill:#042c53}.nx-blue .nx-s{fill:#185fa5}</style>
<text class="nx-t" x="16" y="24">Tofu and NixOS only share files in the repo</text>
<text class="nx-s" x="16" y="42">Arrows show where data flows</text>
<text class="nx-s" x="76" y="78" text-anchor="middle">API (over the network)</text>
<text class="nx-s" x="224" y="78" text-anchor="middle">OpenTofu on the MacBook</text>
<text class="nx-s" x="387" y="78" text-anchor="middle">Repo files</text>
<text class="nx-s" x="571" y="78" text-anchor="middle">Nix flake</text>
<path class="nx-line" d="M152 114.0 H136"/><path class="nx-line" d="M142 110.0 L136 114.0 L142 118.0"/><path class="nx-line" d="M146 110.0 L152 114.0 L146 118.0"/>
<path class="nx-line" d="M152 174.0 H136"/><path class="nx-line" d="M142 170.0 L136 174.0 L142 178.0"/><path class="nx-line" d="M146 170.0 L152 174.0 L146 178.0"/>
<path class="nx-line" d="M152 234.0 H136"/><path class="nx-line" d="M142 230.0 L136 234.0 L142 238.0"/><path class="nx-line" d="M146 230.0 L152 234.0 L146 238.0"/>
<path class="nx-line" d="M296 114.0 H312"/><path class="nx-line" d="M306 110.0 L312 114.0 L306 118.0"/>
<path class="nx-line" d="M312 174.0 H296"/><path class="nx-line" d="M302 170.0 L296 174.0 L302 178.0"/>
<path class="nx-line" d="M296 234.0 H312"/><path class="nx-line" d="M306 230.0 L312 234.0 L306 238.0"/>
<path class="nx-line" d="M462 114.0 H478"/><path class="nx-line" d="M472 110.0 L478 114.0 L472 118.0"/>
<path class="nx-line" d="M462 174.0 H478"/><path class="nx-line" d="M472 170.0 L478 174.0 L472 178.0"/>
<path class="nx-line" d="M462 234.0 H478"/><path class="nx-line" d="M472 230.0 L478 234.0 L472 238.0"/>
<path class="nx-line" d="M462 294.0 H478"/><path class="nx-line" d="M472 290.0 L478 294.0 L472 298.0"/>
<path class="nx-line" d="M296 186 H304 V294.0 H312"/><path class="nx-line" d="M306 290.0 L312 294.0 L306 298.0"/>
<a data-target="nixos-to-tofu" tabindex="0" role="link" class="nx-coral"><rect x="16" y="90" width="120" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="76" y="112" text-anchor="middle">NetBird API</text><text class="nx-s" x="76" y="129" text-anchor="middle">mesh.homelab.example</text></a>
<a data-target="nixos-to-tofu" tabindex="0" role="link" class="nx-coral"><rect x="16" y="150" width="120" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="76" y="172" text-anchor="middle">Pocket ID API</text><text class="nx-s" x="76" y="189" text-anchor="middle">auth.homelab.example</text></a>
<a data-target="desec-token" tabindex="0" role="link" class="nx-gray"><rect x="16" y="210" width="120" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="76" y="232" text-anchor="middle">deSEC API</text><text class="nx-s" x="76" y="249" text-anchor="middle">token management</text></a>
<a data-target="netbird-setup-key" tabindex="0" role="link" class="nx-gray"><rect x="152" y="90" width="144" height="108" rx="8" stroke-width="1"/><text class="nx-t" x="224" y="142" text-anchor="middle">netbird</text><text class="nx-s" x="224" y="159" text-anchor="middle">terraform/netbird</text></a>
<a data-target="desec-token" tabindex="0" role="link" class="nx-gray"><rect x="152" y="210" width="144" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="224" y="232" text-anchor="middle">desec-tokens</text><text class="nx-s" x="224" y="249" text-anchor="middle">terraform/desec-tokens</text></a>
<a data-target="netbird-setup-key" tabindex="0" role="link" class="nx-gray"><rect x="312" y="90" width="150" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="387" y="112" text-anchor="middle">netbird.yaml</text><text class="nx-s" x="387" y="129" text-anchor="middle">hosts/host/, sops</text></a>
<a data-target="proxy-services" tabindex="0" role="link" class="nx-blue"><rect x="312" y="150" width="150" height="48" rx="8" stroke-width="1"/><text class="nx-t nx-ts" x="387" y="172" text-anchor="middle">proxy-services.json</text><text class="nx-s" x="387" y="189" text-anchor="middle">hosts/grammi/, plain text</text></a>
<a data-target="desec-token" tabindex="0" role="link" class="nx-gray"><rect x="312" y="210" width="150" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="387" y="232" text-anchor="middle">desec.yaml</text><text class="nx-s" x="387" y="249" text-anchor="middle">hosts/host/, sops</text></a>
<a data-target="peers" tabindex="0" role="link" class="nx-gray"><rect x="312" y="270" width="150" height="48" rx="8" stroke-width="1"/><text class="nx-t nx-ts" x="387" y="292" text-anchor="middle">expected-peers.json</text><text class="nx-s" x="387" y="309" text-anchor="middle">terraform/netbird/</text></a>
<a data-target="netbird-setup-key" tabindex="0" role="link" class="nx-gray"><rect x="478" y="90" width="186" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="571" y="112" text-anchor="middle">netbird.nix</text><text class="nx-s" x="571" y="129" text-anchor="middle">modules/, setup key</text></a>
<a data-target="proxy-services" tabindex="0" role="link" class="nx-gray"><rect x="478" y="150" width="186" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="571" y="172" text-anchor="middle">topology.nix</text><text class="nx-s" x="571" y="189" text-anchor="middle">Grafana topology</text></a>
<a data-target="desec-token" tabindex="0" role="link" class="nx-gray"><rect x="478" y="210" width="186" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="571" y="232" text-anchor="middle">acme.nix</text><text class="nx-s" x="571" y="249" text-anchor="middle">modules/, DNS-01 token</text></a>
<a data-target="peers" tabindex="0" role="link" class="nx-gray"><rect x="478" y="270" width="186" height="48" rx="8" stroke-width="1"/><text class="nx-t nx-tx" x="571" y="292" text-anchor="middle">netbird-expected-peers.nix</text><text class="nx-s" x="571" y="309" text-anchor="middle">hosts/grammi/, metric</text></a>
<text class="nx-s" x="16" y="346">tofu apply creates account, policies and tokens and gets setup keys and tokens back;</text>
<text class="nx-s" x="16" y="363">just netbird-key and desec-key encrypt them with sops for the target host into the repo.</text>
<a data-target="proxy-services" tabindex="0" role="link" class="nx-blue"><rect x="16" y="382" width="316" height="52" rx="8" stroke-width="1"/><text class="nx-t" x="174" y="406" text-anchor="middle">Both sides read proxy-services.json</text><text class="nx-s" x="174" y="423" text-anchor="middle">maintained by hand, plain text in the repo</text></a>
<a data-target="nixos-to-tofu" tabindex="0" role="link" class="nx-coral"><rect x="348" y="382" width="316" height="52" rx="8" stroke-width="1"/><text class="nx-t" x="506" y="406" text-anchor="middle">Runs on NixOS itself (grammi, zummi)</text><text class="nx-s" x="506" y="423" text-anchor="middle">Reverse direction: no tofu apply without these hosts</text></a>
</svg>
</figure>

Tofu never writes to a host directly: every result ends up as a file in the repo and reaches the host only with the next deploy.

### The touch points

#### NetBird setup key

| Direction | File | Created by | Read by | Contents |
| --- | --- | --- | --- | --- |
| Tofu → NixOS | `hosts/<host>/netbird.yaml` | `just netbird-key <host>` (`tofu output setup_keys` → `sops encrypt`) | `modules/netbird.nix` (`sopsFile`) | One-time setup key, valid for 24 h |

The flow for a new host: Tofu creates the setup key, `just netbird-key` writes it encrypted for exactly that host (age key derived from its SSH host key) to `hosts/<host>/netbird.yaml`, commit, deploy within 24 h. The host registers itself on start; Tofu does not manage peers, it looks them up by name via `data "netbird_peer"`.

#### deSEC token

| Direction | File | Created by | Read by | Contents |
| --- | --- | --- | --- | --- |
| Tofu → NixOS | `hosts/<host>/desec.yaml` | `just desec-key <host>` (`tofu output acme_tokens` → `sops encrypt`) | `modules/acme.nix` (`sopsFile`) | deSEC token only for the `_acme-challenge` TXT records of its own names, VMs pinned to their IP |

#### Expected and admin peers

| Direction | File | Created by | Read by | Contents |
| --- | --- | --- | --- | --- |
| Tofu → NixOS | `terraform/netbird/expected-peers.json` | `just netbird-apply` (`tofu output expected_peers`, computed from the policies in `expected-peers.tf`) | `hosts/grammi/netbird-expected-peers.nix` (`builtins.readFile`) | Expected NetBird peers per host as metric `netbird_expected_peers`, next to the real network map in the NetBird dashboard (e.g. aldrin 6, grammi 8) |
| Tofu → NixOS | `terraform/netbird/admin-peers.json` | `just netbird-apply` (`tofu output admin_peers`, from the group `admin-workstations`, `admin-peers.tf`) | `profiles/docs-site.nix` (`builtins.readFile`, option `services.docsSite.allow`) | Mesh addresses of the admins' devices (v4 and v6 per device) – who may read the private docs |

#### proxy-services.json

| Direction | File | Created by | Read by | Contents |
| --- | --- | --- | --- | --- |
| shared | `hosts/grammi/proxy-services.json` | by hand | `terraform/netbird/reverse-proxy.tf` (`jsondecode(file(...))`) and `topology.nix` | Name → app, port, groups of the reverse proxy services |

#### GitHub deploy key

| Direction | File | Created by | Read by | Contents |
| --- | --- | --- | --- | --- |
| repo → both | `hosts/<host>/github.yaml` + `github-deploy.pub` | `just github-key <host>` (`ssh-keygen` → `sops encrypt`) | private half: `modules/deploy.nix` (`sopsFile`); public half: `terraform/github` (`file(...)`) | Deploy key for `/etc/nixos`; Tofu only ever sees the public half |

#### NixOS → Tofu

| Direction | File | Created by | Read by | Contents |
| --- | --- | --- | --- | --- |
| NixOS → Tofu | NetBird server on grammi | `hosts/grammi/netbird.nix` | provider via `https://mesh.homelab.example` | The API Tofu runs against in the first place |
| NixOS → Tofu | Bootstrap tokens | `just netbird-setup-owner`, `netbird-proxy-token` (SSH to grammi, server API) | `terraform/netbird/secrets.yaml` and `hosts/grammi/netbird-proxy.yaml` | Owner PAT, proxy token |
| NixOS → Tofu | Garage admin token | `hosts/aldrin/secrets.yaml` (`garage_admin_token`), copied by `just garage-admin-token` (SSH to aldrin) | `terraform/secrets.yaml`, `terraform/lib.sh` (`garage_env`) for `terraform/garage` and `just healthlog-offhost` | Full admin API at `http://aldrin.peer.homelab.example:3903` (admin devices in the mesh only, `admin-peers.json`); after a rotation run the recipe again |

### Tofu state

Every module has exactly one state file in the main checkout (`terraform/<module>/<name>.tfstate`), also when a recipe runs from a worktree. It holds setup keys and tokens and is therefore encrypted with OpenTofu's state encryption (AES-GCM, key via PBKDF2) and **committed**. The passphrase is `tf_state_passphrase` in `terraform/secrets.yaml`, sops-encrypted for the workstation and the admin key, one for all modules. `terraform/lib.sh` builds `TF_ENCRYPTION` from it; the passphrase never sits in a file. Recipes whose tofu call changed the state commit exactly that file right afterwards (other staged changes stay untouched); pushing stays manual. A plaintext state is never committed – `tf_init` and the commit refuse it.

**Restoring** after a lost workstation: clone the repo, set up the sops key (see [Recipes](#just-recipes)), done – the recipes read the state from the checkout. Without the workstation key, the admin recovery key decrypts `terraform/secrets.yaml`. `just netbird-import` is only needed when git does not have the state either. Since 2026-10-24; before that the state was gitignored and lived on the workstation only (on 2026-10-22 only in the old MacBook's Time Machine backup).

### What is deliberately not wired

- **No shared host list.** Hosts are listed three times: `nixosConfigurations` in `flake.nix`, `local.hosts` in the Tofu modules and `hosts :=` in the `justfile`. A new host has to be added in all three places.
- **No terranix / no Tofu in the Nix build.** Tofu runs on the workstation only; the state is in the repo, encrypted ([Tofu state](#tofu-state)), and Nix never evaluates it.
- **No provisioning of the machines.** The VMs are created by hand at the provider, ursalia/cuckoosegg following `docs/install-*.md`.
- **Public DNS** lives in DNSControl (its own repo, only linked in via symlink), not in Tofu.

So the line is: whatever Nix can build deterministically from the repo, Nix does. Whatever is created once through an API and returns a secret, Tofu does – and hands it over encrypted as a file.

## Secrets, network & access

### Secrets (sops-nix, age)

Every host file is encrypted for exactly two recipients: the age key derived from the host's SSH host key and the offline recovery key `admin`. So the MacBook cannot read host secrets – `just secrets <host>` edits them on the host and fetches the result back. Encrypting for a host, on the other hand, works anywhere (only the public key is needed); that is exactly what `netbird-key` and `desec-key` use.

| File | Recipients | Contents |
| --- | --- | --- |
| `hosts/<host>/secrets.yaml` | host + admin | Deploy key, app passwords, OIDC clients, restic |
| `hosts/<host>/netbird.yaml` | host + admin | NetBird setup key (from Tofu) |
| `hosts/<host>/desec.yaml` | host + admin | deSEC token (from Tofu) |
| `hosts/<host>/github.yaml` | host + admin | GitHub deploy key (from `just github-key`) |
| `hosts/<host>/waf.yaml` | host + admin | the WAF bouncer's key (from `just waf-key`, see [WAF](#web-application-firewall)) |
| `terraform/*/secrets.yaml` | workstation + admin | API tokens for the providers |

The workstation decrypts with the YubiKey's PIV key while it is plugged in (a touch covers 15 s, no PIN) and otherwise with the age key in 1Password; `SOPS_AGE_KEY_CMD` (`sops-age-key`) picks one, and neither key is ever a file (admin/nixlab#651). `env.sh` in each Tofu module decrypts the tokens into unexported variables of the respective recipe's shell: only the `tofu` process gets them in its environment (`tf_env` and `tf_tofu` in `terraform/lib.sh`), and from it the module's provider plugins - not `jq`, `curl`, `git`, `ssh` or `sops`, which the recipe also runs (admin/nixlab#474). No module has a `local-exec` provisioner or an `external` or `http` data source that would pass them on.

### Network

- **NetBird mesh** (`192.0.2.0/24` and `2001:db8:203:0::/64`, peer names under `peer.homelab.example`): control plane on grammi, login via Pocket ID. Private range (RFC 1918) instead of CGNAT, because tailscaled dropped packets from 100.64/10 while both clients ran in parallel; renumbering now would move every peer.
- **Groups:** `servers` (all hosts except cuckoosegg), `subraum-devices`, `remote-devices` (gw-remote, [site gateway](#site-gateway-remote)), `admin-workstations` (MacBook), plus person groups from Pocket ID.
- **Home LAN** (`198.51.100.0/24`): routed through ursalia (metric 100), with the two Apple TVs as fallback (group `home-routers`, metric 200, own setup key via `just netbird-router-key`, owned by nobody, in no policy); for group `home-lan`, not for devices that are already at home (posture check `not-at-home`). Rosenpass is off mesh-wide for good (since 2026-10-24, deprecated upstream, see [macOS hosts](#netbird-on-the-two-macs)); "Quantum-Resistance" in the Apple TVs' app belongs off as well.
- **Travel router** (Mudi 7, GL.iNet GL-E5800): peer `mudi7`, group `travel-routers`, own setup key via `just netbird-key-mudi7`, owned by nobody and in no policy for now. The OpenWrt package only ships NetBird 0.24.3; the binary is swapped by hand for the `linux_arm64` release at the mesh's version (`terraform/netbird/travel-router.tf`).
- **TECHO5** (Echo Show 8 on the TECHO5 firmware, for now the test unit "TECHO5 Test"): group `techo5`, own setup key via `just netbird-key-techo5`, pasted on the device's setup page (Network → NetBird), owned by nobody. Home Assistant reaches the ESPHome API (TCP 6053), `admin-workstations` the setup page (TCP 8181), SSH and ping; TECHO5's own firewall lets in nothing more from the mesh anyway, and the device takes no DNS or routes from it. As a test device that is often off it is not counted among the expected peers (`terraform/netbird/techo5.tf`).
- **ursalia's uplink:** since 2026-11-02 a 2.5G cable (`enp46s0`, `hosts/ursalia/lan.nix`) into the home LAN's main network, DHCP without a reservation. The WLAN (Intel AX211, `modules/home-wifi.nix`) is off: on the Flint 4 the association failed because the 5 GHz network advertises SAE H2E, and wpa_supplicant needs the passphrase in its own configuration for that, which `ext_password` keeps out of it ("SAE: Could not find PT for group 19"). WLAN as a standby next to the cable is left out on purpose: both links up at once is what NetBird handled badly on the M720q.
- **zorlock's uplink:** WLAN as well (`en1`, Broadcom); `hosts/zorlock/wifi.nix` makes sure `homelab` is a preferred network (`networksetup`, only ever adds it, passphrase via sops in `hosts/zorlock/wifi.yaml`). nix-darwin has no Wi-Fi module; band choice stays with macOS.
- **Exit nodes and IPv6:** aldrin and zummi as exit nodes for the group `exit-nodes`; the mesh is dual stack (`2001:db8:203:0::/64`) – see [Exit nodes & IPv6](#exit-nodes--ipv6).
- **Subraum:** routed through cuckoosegg for `subraum-access`. cuckoosegg itself may only reach grammi's ingest (TCP 8427, vmauth: write only, as itself) and may only be reached from the MacBook via SSH.
- **Subraum names per device:** the domain resource `subraum-names` (`*.subraum.hackspace.example`, since 2026-11-13) gives `subraum-access` devices outside the Subraum the Subraum router's internal view: A records and ULAs instead of public GUAs only. The NetBird client sends the queries to the DNS forwarder on cuckoosegg and routes every answered address, IPv4 and IPv6, through cuckoosegg. Selected by default; switch it off in the Networks menu or with `netbird networks deselect subraum-names` to get the public view back. Inside the Subraum the posture check `not-in-subraum` applies. The apex `subraum.hackspace.example` stays public. cuckoosegg takes DNS only from the Subraum router via DHCPv4, not from router advertisements – a second device in VLAN 10 announces itself as DNS server there and returns no A records.
- **Break-glass while the mesh is down** (grammi gone, gusto off the mesh): for the hosts with a public address (aldrin, grammi, zummi), jump through admin on the host's public name to the host's own mesh address, `ssh -i ~/.ssh/pub/<host>.homelab.example.pub -J admin@<host>.homelab.example root@<own nb-mesh address>` (the address: `ip -4 -o addr show dev nb-mesh` as admin). root gets in because the connection arrives on the mesh address (`modules/ssh.nix`); no working mesh is needed, only the address still on `nb-mesh` – not after a reboot during the outage. Then: provider console (realtox: aldrin, grammi; IONOS: zummi) with the root password from `just root-password-show <host>`. Both rehearsed on 2026-11-15. Tailscale, the earlier break-glass, is gone since [nixlab#360](https://github.com/admin/nixlab/issues/360).

#### Exit nodes & IPv6

aldrin and zummi are exit nodes: a client can send all its traffic, IPv4 and IPv6, through one of them and then appears on the internet with that host's public address. The two sit with different providers (realtox in Düsseldorf, IONOS in Berlin), hence two separate routes instead of one HA route – the client picks its way out. Configuration: `terraform/netbird/exit-nodes.tf` (routes, policy) and `modules/netbird-exit-node.nix` (hosts).

<figure class="nx-diagram">
<svg viewBox="0 0 680 420" role="img" aria-label="A client in the group exit-nodes sends all its IPv4 and IPv6 traffic through the NetBird tunnel to either aldrin or zummi; the exit node masquerades it to its public addresses at realtox or IONOS" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-teal rect{fill:#e1f5ee;stroke:#0f6e56}.nx-teal .nx-t{fill:#04342c}.nx-teal .nx-s{fill:#0f6e56}.nx-blue rect{fill:#e6f1fb;stroke:#185fa5}.nx-blue .nx-t{fill:#042c53}.nx-blue .nx-s{fill:#185fa5}.nx-coral rect{fill:#faece7;stroke:#993c1d}.nx-coral .nx-t{fill:#4a1b0c}.nx-coral .nx-s{fill:#993c1d}</style>
<text class="nx-t" x="16" y="24">Exit nodes: one client, two ways out</text>
<text class="nx-s" x="16" y="42">The client picks one of the two, v4 and v6 always together</text>
<text class="nx-s" x="86" y="72" text-anchor="middle">Client</text>
<text class="nx-s" x="266" y="72" text-anchor="middle">NetBird mesh</text>
<text class="nx-s" x="446" y="72" text-anchor="middle">Exit node</text>
<text class="nx-s" x="596" y="72" text-anchor="middle">Internet as</text>
<path class="nx-line" d="M156 180 H176"/><path class="nx-line" d="M170 176 L176 180 L170 184"/>
<path class="nx-line" d="M356 180 H366 V120 H376"/><path class="nx-line" d="M370 116 L376 120 L370 124"/>
<path class="nx-line" d="M366 180 V240 H376"/><path class="nx-line" d="M370 236 L376 240 L370 244"/>
<path class="nx-line" d="M516 120 H528"/><path class="nx-line" d="M522 116 L528 120 L522 124"/>
<path class="nx-line" d="M516 240 H528"/><path class="nx-line" d="M522 236 L528 240 L522 244"/>
<a data-target="exit-nodes-use" tabindex="0" role="link" class="nx-teal"><rect x="16" y="145" width="140" height="70" rx="8" stroke-width="1"/><text class="nx-t" x="86" y="168" text-anchor="middle">Client</text><text class="nx-s" x="86" y="185" text-anchor="middle">group exit-nodes</text><text class="nx-s" x="86" y="202" text-anchor="middle">app or CLI</text></a>
<a data-target="mesh-ipv6" tabindex="0" role="link" class="nx-gray"><rect x="176" y="135" width="180" height="90" rx="8" stroke-width="1"/><text class="nx-t" x="266" y="159.5" text-anchor="middle">WireGuard tunnel</text><text class="nx-s" x="266" y="176.5" text-anchor="middle">192.0.2.0/24</text><text class="nx-s" x="266" y="193.5" text-anchor="middle">2001:db8:203:0::/64</text><text class="nx-s" x="266" y="210.5" text-anchor="middle">0.0.0.0/0 + ::/0</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-blue"><rect x="376" y="90" width="140" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="446" y="108" text-anchor="middle">aldrin</text><text class="nx-s" x="446" y="125" text-anchor="middle">exit-aldrin</text><text class="nx-s" x="446" y="142" text-anchor="middle">NAT44 + NAT66</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-blue"><rect x="376" y="210" width="140" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="446" y="228" text-anchor="middle">zummi</text><text class="nx-s" x="446" y="245" text-anchor="middle">exit-zummi</text><text class="nx-s" x="446" y="262" text-anchor="middle">NAT44 + NAT66</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-coral"><rect x="528" y="90" width="136" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="596" y="108" text-anchor="middle">realtox</text><text class="nx-s" x="596" y="125" text-anchor="middle">203.0.113.11</text><text class="nx-s" x="596" y="142" text-anchor="middle">2001:db8:11::2</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-coral"><rect x="528" y="210" width="136" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="596" y="228" text-anchor="middle">IONOS</text><text class="nx-s" x="596" y="245" text-anchor="middle">203.0.113.10</text><text class="nx-s" x="596" y="262" text-anchor="middle">2001:db8:10::1</text></a>
<a data-target="exit-nodes-who" tabindex="0" role="link" class="nx-gray"><rect x="16" y="300" width="204" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="118" y="318" text-anchor="middle">Who may</text><text class="nx-s" x="118" y="335" text-anchor="middle">Pocket ID group exit-nodes</text><text class="nx-s" x="118" y="352" text-anchor="middle">policy → exit-node-access</text></a>
<a data-target="exit-nodes-use" tabindex="0" role="link" class="nx-gray"><rect x="238" y="300" width="204" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="318" text-anchor="middle">Choice in the client</text><text class="nx-s" x="340" y="335" text-anchor="middle">skip_auto_apply: off until picked</text><text class="nx-s" x="340" y="352" text-anchor="middle">one toggle for v4 and v6</text></a>
<a data-target="exit-nodes-monitoring" tabindex="0" role="link" class="nx-gray"><rect x="460" y="300" width="204" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="562" y="318" text-anchor="middle">Counters → Grafana</text><text class="nx-s" x="562" y="335" text-anchor="middle">nftables, postrouting</text><text class="nx-s" x="562" y="352" text-anchor="middle">Homelab / NetBird</text></a>
<text class="nx-s" x="16" y="390">Without a choice nothing changes: the client reaches the internet through its own uplink as before.</text>
<text class="nx-s" x="16" y="406">The overlay is ULA; the public addresses only come in through masquerade on the exit node.</text>
</svg>
</figure>

##### Who may

The Pocket ID group `exit-nodes`. Someone joins by being added to the group in Pocket ID (auth.homelab.example); within a minute the [group sync](#pocket-id--netbird-group-sync) carries the membership over to the NetBird group of the same name and so to all of the person's devices. The policy `exit-nodes` lets only this group into the routes' access group `exit-node-access`. Deliberately not everyone: whoever uses an exit node shows up with the server's address.

##### Using them

The routes are present on every device of the group but off (`skip_auto_apply`) until one is picked – in the NetBird app under "Exit Node" or "Networks", or on the CLI:

```bash
netbird networks select exit-aldrin
```

```bash
netbird networks deselect exit-aldrin
```

Each exit node has two routes, `exit-aldrin` (`0.0.0.0/0`) and `exit-aldrin-v6` (`::/0`). A client from 0.81 on pairs them by name and shows them as one entry "0.0.0.0/0, ::/0": one toggle moves v4 and v6, no IPv6 leaks past the exit node through the client's own uplink. Check with `curl -4 ifconfig.co` and `curl -6 ifconfig.co`.

##### On the hosts

Routing and NAT are set up by the NetBird client itself: masquerade for v4 (NAT44) and v6 (NAT66) to the host's public addresses, the policy's ACL in its own nftables table. `modules/netbird-exit-node.nix` additionally turns on forwarding for both families, so it does not depend on the client. Reverse-path filtering stays "strict".

**Forwarding is filtered** (`modules/forwarding.nix`, #311) on every host that routes – aldrin, zummi, ursalia, cuckoosegg: the NixOS firewall's forward chain drops by default and lets new connections through along the pairs each role names, plus DNAT port forwards and ICMPv6 (except into nb-mesh, see the guard below) (exit node: nb-mesh → public interface; routing peer: nb-mesh → LAN; plus the gw-remote container to the internet on aldrin and the podman bridge on ursalia). A guard chain of its own drops anything new *into* nb-mesh from any other interface, ICMPv6 included. Why: NetBird's forward chain only judges traffic coming out of the mesh, and NetBird masquerades traffic from outside into the mesh as the routing host – before the filter, a device in the home LAN, in the Subraum or on-link in a provider network reached mesh peers as that host by setting a single route (shown with a namespace neighbour on all four hosts). `just test-vm forwarding` checks the module in VMs, `just forward-probe <host>` repeats the neighbour test on the live host.

Why NAT66 rather than public addresses for the clients: a client's overlay address holds mesh-wide, whatever the exit node – a GUA out of aldrin's network would leave through zummi with a foreign source address. Besides, neither host has a routed prefix: aldrin's /64 is on-link, zummi has a /128.

##### Dual stack in the mesh

Since 2026-10-25 the whole mesh is dual stack. Next to its address out of `192.0.2.0/24`, every peer gets one out of the ULA `2001:db8:203:0::/64` (`ipv6_enabled_groups` = All, `terraform/netbird/main.tf`). Peer names under `peer.homelab.example` and the service names (`garage-ui`, `dokumente`, `doku`, `ollama`, `acme`, `terraform/netbird/mesh-services.tf`) have AAAA next to A; NetBird serves AAAA only to peers that have v6 themselves. The Apple TVs (client 0.66) stay on v4.

The range sits next to `192.0.2.0/24` everywhere: root SSH (`modules/ssh.nix`), CrowdSec's whitelist, the docs site, garage-ui on aldrin, Paperless and Samba on ursalia, Traefik's `trustedIPs` on grammi, Caddy on zorlock. `admin-peers.json` lists v4 and v6 per device. A new allow list for the mesh gets both ranges.

When the groups in `ipv6_enabled_groups` change, NetBird hands out new v6 addresses. Tofu reads the services' AAAA records at plan time, so after such a change, or for a newly registered peer, it takes a second `just netbird-apply`.

##### Monitoring

Each exit node counts the forwarded traffic per family and direction in an nftables table of its own and hands it to node_exporter as `netbird_exit_node_bytes_total` / `netbird_exit_node_packets_total`. In the dashboard "Homelab / NetBird", the section "Exit nodes" shows throughput and volume. The counters hang off `postrouting`, not `forward`: the NetBird client puts `iifname nb-mesh accept` at the top of every foreign forward chain, so counters behind it would never be reached.

##### Provider from PR #215

The released NetBird provider (v0.0.10) knows neither `ipv6_enabled_groups` nor `network_range_v6` and resets them on every apply of the account settings ([#243](https://github.com/netbirdio/terraform-provider-netbird/issues/243)). Until [PR #215](https://github.com/netbirdio/terraform-provider-netbird/pull/215) is released, `pkgs/terraform-provider-netbird.nix` builds the provider from that PR and `terraform/netbird/env.sh` swaps it in through `dev_overrides`; Tofu warns about it on every run. To undo: remove the package file, its lines in `pkgs/default.nix` and in `ownPlatforms` (`flake.nix`) and the block in `env.sh`, then `tofu init -upgrade` ([open item](#open-items)).

#### DNS with AdGuard Home

AdGuard Home on ursalia (`hosts/ursalia/adguardhome.nix`, since 2026-11-01) filters DNS for the home LAN and for every person's device in the mesh. Upstream is the same DoT connection to Freifunk München as on every host. Chosen over Pi-hole (no DoT to the upstream without an extra service) and Technitium (configuration only through UI/API, kept in `/var/lib` instead of the flake).

| Who | How | Protocol |
| --- | --- | --- |
| Home LAN | The Flint 4 hands out ursalia as DNS server via DHCP | DNS on 53 (redirected to 5354 by nftables), DoT/DoQ on 853 (`dns.homelab.example`), DoH through nginx (`https://dns.homelab.example/dns-query`) |
| People's devices in the mesh (`homelab`, `homelab_admins`) | NetBird nameserver group `adguard`, primary (`terraform/netbird/nameservers.tf`) | DNS on 5354 over the mesh address (policies `to-dns-udp`/`to-dns-tcp`, ursalia only); the hop runs inside WireGuard |
| Servers, Apple TVs, cuckoosegg, Home Assistant | not at all – their own resolver policy or the router | – |

- **Port 5354 instead of 53:** resolved's stub holds `127.0.0.53:53`, and AdGuard cannot open TCP on `0.0.0.0:53` next to it. Turning the stub off is no option (NixOS points `/etc/resolv.conf` at it), fixed addresses would need the mesh IP in the repo and `ip_nonlocal_bind` for the whole host. Hence: AdGuard on 5354, in the LAN nftables redirects 53 there, the NetBird group uses 5354 directly. On ursalia itself test with `dig @127.0.0.1 -p 5354`.
- **Mesh names** (`peer.homelab.example`, the zones from `mesh-services.tf`) are answered by the NetBird client itself and never reach AdGuard.
- **Subraum names** (`*.subraum.hackspace.example`) go to the forwarder on cuckoosegg instead of AdGuard while the resource `subraum-names` is selected – see above.
- **The router's names:** AdGuard forwards `doku.homelab.example`, `mqtt.homelab.example` and `.lan` to the Flint 4, for the LAN only – see [below](#the-routers-names-conditional-forwarding).
- **ursalia itself** does not resolve through AdGuard but through the router directly (DHCP DNS ignored): an AdGuard failure must not take ursalia's NetBird and the route into the home LAN with it.
- **Configuration from Nix only** (`mutableSettings = false`): changes in the UI are gone after a restart. The UI is for the query log (7 days), statistics and a quick unblock.
- **Admin UI** at `adguard.homelab.example`: reverse proxy with SSO for `homelab_admins`, then AdGuard's own login (user `admin`). Both: besides the proxy, the admin workstations reach the listener on ursalia (port 8096, every port), and AdGuard should not depend on the policies staying this narrow – without its own login it would be open to anyone talking to that port directly.
- **Password:** plaintext only in 1Password; ursalia gets only the bcrypt hash (`hosts/ursalia/adguardhome.yaml`), which AdGuard puts into its configuration on start. New password: `just adguardhome-password`, store it in 1Password, commit, deploy ursalia.
- **Break-glass** without Pocket ID and the proxy: `ssh -L 3020:127.0.0.1:3020 root@ursalia.peer.homelab.example`, then `http://127.0.0.1:3020` with the password from 1Password.
- **ursalia down, in the mesh:** NetBird keeps trying AdGuard for about a minute, then falls back to the device's own DNS and returns by itself once AdGuard answers again (tested 2026-11-01 with the iPhone: AdGuard stopped for 2 min, pages kept loading, back on AdGuard some 20 s after the restart). An outage costs the filtering, not name resolution. The LAN has no such fallback as long as the Flint 4 hands out ursalia only.
- **On the Flint 4, by hand:** DHCP DNS option set to ursalia's LAN address; check IPv6 DNS (RA/DHCPv6) – as long as the router announces itself there, dual-stack devices partly ask past AdGuard. For IPv6, ursalia has a fixed address in the home network's ULA, `<ULA /64>::53` on the cable (derived from `sites.home.ipv6Ula` and `ipv6SubnetId`, `hosts/ursalia/adguardhome.nix`); gruffi's OpenWrt image (`openwrt/gruffi/`) is to announce exactly that one. ursalia itself takes no announced DNS server, neither via DHCPv4 nor via RA/DHCPv6. Home Assistant keeps the router as its DNS.

##### The router's names: conditional forwarding

Some names are answered by the router itself with a LAN address (a local entry), so they work directly at home and without internet – e.g. `mqtt.homelab.example` → Home Assistant. Since AdGuard is the LAN's DNS server, no device asks the router directly any more. AdGuard therefore passes these names on to the router (*conditional forwarding*) instead of knowing the addresses itself:

```nix
upstream_dns = [
  "tls://dot.ffmuc.net"                                   # everything else
  "[/doku.homelab.example/mqtt.homelab.example/lan/]198.51.100.1"  # these names: the router
];
```

- **Syntax:** `[/name1/name2/]server` applies to the names listed *and all names below them*; the most specific match wins. `[/sub.name/]#` takes a subname out again (back to the normal upstream).
- **Order of a query:** AdGuard's rewrites (here only `dns.homelab.example`) → blocklists → cache → matching upstream. What goes to the router is filtered too.
- **Why forwarding rather than rewrites:** the entries stay in *one* place, the router. No IP duplicated in the repo, changes on the router take effect at once – except for the cache: AdGuard keeps the answer for its TTL; if impatient: UI → Settings → DNS settings → Clear cache.
- **LAN only:** for the mesh ranges (`192.0.2.0/24`, `2001:db8:203:0::/64`) AdGuard has a persistent client "NetBird mesh" with upstreams of its own – ffmuc only. A client's own upstreams *replace* the global list entirely, so the forwarding line is absent there. A phone on the road gets the public answer for `mqtt.homelab.example` (reverse proxy) instead of 198.51.100.168, which it cannot reach from there.
- **Reverse lookups** (PTR for private addresses) also go to the router via `local_ptr_upstreams`, which knows the DHCP names; private PTR queries never leave the house.

**Adding a new local name:**

1. Create the entry on the router (Flint 4).
2. Add the name to the forwarding line in `hosts/ursalia/adguardhome.nix`, deploy ursalia. AdGuard does not know by itself which names the router overrides – without this step the LAN gets the public answer.
3. Check, in the LAN and in the mesh:

```bash
dig +short mqtt.homelab.example @ursalia.peer.homelab.example -p 5354
```

NetBird's counterpart are nameserver groups with `domains` (match domains): the same idea one level up, per peer group instead of per client address.

##### Clients behind gruffi: ECS client identification

When a forwarder asks AdGuard on behalf of its clients, AdGuard sees only the forwarder: query log, statistics, per-client rules and upstreams all apply to it. For the IoT groups that are to resolve through gruffi's dnsmasq (nixlab#105, option 4a′), AdGuard therefore takes the client's address from an EDNS Client Subnet (ECS) option that dnsmasq adds (`add-subnet=32,128`).

- **Patched AdGuard Home:** `use_client_addr_from_ecs` is not in any release yet. ursalia runs nixpkgs' AdGuard Home with six patches (`pkgs/adguardhome-ecs/`, `pkgs.nixlab.adguardhome-ecs`). It is a permanent override, not a [hotfix](#hotfix-a-package); nixlab#416 tracks removing it once AdGuard Home ships it.
- **Only from trusted senders:** AdGuard believes ECS only from `trusted_proxies` (loopback for nginx, and gruffi's address in the server network) and only with a host prefix (`/32`, `/128`). Anyone else's ECS is ignored and removed, so a client cannot pose as another one. gruffi must send from exactly the trusted address (`server=<AdGuard>@<address>`): from any other address its queries show up as gruffi, not as the devices. gruffi's dnsmasq also needs `strip-subnet`, otherwise it passes on an ECS option the client sent itself.
- **Not passed on:** AdGuard removes the ECS option it used before forwarding, so LAN addresses never reach ffmuc. Without that patch, AdGuard passes ECS on unchanged, even with `edns_client_subnet` disabled (measured, nixlab#105).
- **dnsmasq cache:** with `add-subnet`, dnsmasq 2.93 answers nothing from its cache, so no answer is shared between clients and every query reaches AdGuard's log. `cachesize=0` is not needed.
- **Direct clients** (every network that asks AdGuard itself, the mesh) are unaffected.

**Credits:** the option is by elkrammer (Mauricio Massa), AdguardTeam/AdGuardHome#8571 ([0ebb59f](https://github.com/elkrammer/AdGuardHome/commit/0ebb59f02e9aa4593b2c64c61d34255beb6d2a0c), [1d449c0](https://github.com/elkrammer/AdGuardHome/commit/1d449c0460489a3affda5df80f6451bf6caf6b5f), [19e67b4](https://github.com/elkrammer/AdGuardHome/commit/19e67b4a25e6f92955551bfbddaffbc00fda4e1e)). The trusted-sender check, the host-prefix rule and per-client upstreams ([709e201](https://github.com/admin/AdGuardHome/commit/709e201890bdf0ea18516c422e224c265be0c78f), merged into #8571) and the removal before forwarding ([b18395b](https://github.com/admin/AdGuardHome/commit/b18395bd9b0ef862ec3dfd1303f77c7a3699ea68)) and of ECS from untrusted senders ([7891212](https://github.com/admin/AdGuardHome/commit/7891212c64491928a488be88bd5c61ba470ee073)), both elkrammer/AdGuardHome#2, are ours.

### Access

Only 22/80/443 are open to the public. `modules/ssh.nix` allows root SSH only on the host's mesh address (including the admin jump above); every host has its own login keypair. Mesh means both ranges, `192.0.2.0/24` and `2001:db8:203:0::/64` ([dual stack](#dual-stack-in-the-mesh)).

#### Who reaches the servers

`nb-mesh` is a trusted interface on every host; what may reach a server over the mesh is decided by the NetBird policies alone (`terraform/netbird/main.tf`). Since 2026-11-01 (risk register R9) they are split by origin – policies can only allow, so split rather than subtract:

| Policy | from | to | allows |
|---|---|---|---|
| `to-servers` | people's devices (`homelab`, `homelab_admins`) | all servers | TCP 80, 443 |
| `to-smb` | people's devices | ursalia (group `smb-servers`) | TCP 445 |
| `admin-to-servers` | `admin-workstations` (gusto) | all servers | everything |
| `servers-to-servers` | `servers` | all servers | TCP 443 |
| `servers-telemetry` | `servers` | grammi (group `telemetry-sink`) | TCP 8427 (vmauth) |
| `icmp-own` | every own peer (servers, people's devices, gusto, Home Assistant, Apple TVs, gruffi, TECHO5, NanoKVM, travel router) | the same, both ways | ICMP |
| `icmp-foreign` | cuckoosegg, gw-remote | all servers, both ways | ICMP |

People's devices thus reach only the web front doors (nginx, Traefik, Caddy with their own rules) and the Samba share – no longer SSH, exporters, Garage's admin API, VictoriaMetrics/-Logs or Traefik's `apps` entrypoint. `homelab_admins` gets no more than `homelab`: admin is a device named in `admin-workstations`, not a login. Ping works between every pair of own peers since 2026-11-15, IPv4 and IPv6; cuckoosegg and gw-remote, which run on hardware or end networks others administer, only ping the servers and learn of no other peer. All of ICMP rather than just ping, because a NetBird rule cannot filter by ICMP type.

The reverse proxy needs none of these policies: NetBird allows its peers to each service target's port by itself (`management/server/types/legacynmap/proxy_policies.go`, 0.81.0). cuckoosegg and gw-remote (only 8427 on grammi, plus ICMP), Home Assistant and the exit nodes keep policies of their own. Between servers only what they use is open since 2026-11 ([nixlab#14](https://github.com/admin/nixlab/issues/14)): 443 for ursalia → zorlock (Ollama), aldrin → ursalia (Immich shared links) and grammi → zummi (Pocket ID for the group sync), and the ingest. Garage S3, the Pocket ID logins and the NetBird management server are reached over their public addresses; deploys come from the admin workstations.

To check from a device that is only in `homelab` (MacBook Pro, iPhone): `nc -zv grammi.peer.homelab.example 443` connects, `nc -zv grammi.peer.homelab.example 8090` and `… 8427` time out. From a server, e.g. aldrin: 443 on another server and 8427 on grammi connect, 22 and 8090 time out.

#### Apps on grammi: only through Traefik `:8090`

Mealie, Grist, logchef and Grafana listen on `127.0.0.1` only on grammi. The reverse proxy reaches them through Traefik's `apps` entrypoint (port 8090), which puts the maintenance switch and error pages in front of every app ([maintenance mode](#maintenance-mode)). So do VictoriaMetrics and VictoriaLogs; the other hosts reach them only through vmauth on 8427, and only to write ([monitoring](#monitoring-2)).

**Remaining gap:** `:8090` itself has no SSO. From 2026-10-23 to 2026-11-01 it was open to every mesh peer, every person's devices included; since [`to-servers`](#who-reaches-the-servers) was narrowed to 80/443, only the proxy, the admin devices and – until [`servers-to-servers`](#who-reaches-the-servers) was narrowed to 443 in 2026-11 – the other servers reach the port. It closes completely once the proxy can reach loopback via `direct_upstream` ([open item](#open-items)).

#### Private docs: admin devices, home LAN, login

The private version of this documentation (`doku.homelab.example`, on aldrin and ursalia) contains every internal address and describes how the lab is run. That is more than every device in the mesh needs to see. So nginx serves it only to the mesh addresses of the admins' devices; everyone else gets 403 – with a page of its own that says why, which address the request came from and how a device gets in (without the navigation, so the page titles stay hidden). The name itself resolves for all peers.

**From outside** the same name leads to the public, anonymised docs (GitHub Pages): publicly `doku` is a CNAME to the reverse proxy, whose service `doku` hands it on without a login to a listener on aldrin (port 8091, mesh only) that knows nothing but a redirect. Whoever is in the mesh gets to aldrin and ursalia directly through the NetBird zone.

| Who | Path | Result |
| --- | --- | --- |
| Outside, or NetBird off | reverse proxy (grammi) → aldrin:8091 | 301 to the public docs |
| In the mesh, device in `admin-workstations` | straight to aldrin/ursalia | private docs |
| In the mesh, any other device | straight to aldrin/ursalia | 403 page |
| Outside, `doku.homelab.example/login` | aldrin:8091 → 302 to `doku-login.homelab.example` → reverse proxy with SSO (`docs-readers`) → aldrin:8094 | private docs |
| Home LAN, through the router's own record | straight to ursalia's LAN address | private docs, except devices on the deny list |

**Login from the internet** (decided 2026-10-23): for a device without NetBird, e.g. a work laptop. `doku.homelab.example/login` leads to `doku-login.homelab.example`, a reverse proxy service of its own with SSO for the Pocket ID group `docs-readers` – a name of its own because the proxy's login is per service, not per path, and SSO on `doku` itself would put the public docs behind it. Its target is a listener on aldrin (port 8094) that serves the private site. Because the admin devices and the other servers reach that port over the mesh as well (until 2026-11-01 every person's devices too, see [`to-servers`](#who-reaches-the-servers)), the proxy sends a secret header (`X-Nixlab-Docs-Key`) and aldrin serves only requests that carry it; new key: `just docs-login-key`. This way depends on grammi and zummi – it is an addition for when the mesh is not at hand, not a replacement for it.

**Home LAN** (decided 2026-10-23): the home router answers `doku.homelab.example` with ursalia's LAN address (a record of its own, like `mqtt.homelab.example`), and ursalia serves the private docs to the whole main home network – except the addresses on a deliberate deny list (`services.docsSite.lan` in `hosts/ursalia/configuration.nix`, inventory devices with a fixed address). A deny list by address catches only devices with a reserved address; guests and anything with a changing address get in. The Apple TVs belong on it once they have a reservation: as NetBird fallback routers into the LAN they masquerade mesh peers to their own address. Mesh devices are not affected – for them the name keeps resolving to the mesh addresses.

**Why through the proxy:** this way `doku` is listed with the other public names in the NetBird dashboard instead of being a public vhost of its own on aldrin. The proxy cannot redirect by itself, only forward – hence the redirect listener. It has a port of its own rather than the docs vhost recognising the proxy by its address: the proxy is a peer of its own whose mesh address Tofu does not know. Linking `homelab.example` to the public docs is accepted on purpose; the real addresses stay replaced there.

**What counts as an admin device:** the devices in the group `admin-workstations` (`terraform/netbird/subraum.tf`), today the MacBook – the same device that may also SSH to the Subraum devices. Deliberately not the person group `homelab_admins`: that one is filled from Pocket ID with *all* devices of an admin user. Today that would be none (Calla has no devices of its own), and a phone signing in under an admin user would be in at once. An admin here is a device named in Tofu, not a login. A further device in `admin-workstations` therefore also gets SSH to the Subraum devices – the same trust. Tofu reads the members on every `just netbird-apply` and writes name → address to `terraform/netbird/admin-peers.json`; `profiles/docs-site.nix` hands the addresses to `services.docsSite.allow`. A new admin device therefore gets in after `just netbird-apply`, a commit and a deploy of aldrin and ursalia.

**Why nginx and not a NetBird policy:** [`to-servers`](#who-reaches-the-servers) lets the devices of all persons (`homelab` and `homelab_admins`) reach port 443 on all servers, and the docs share 443 with everything else nginx serves there. A policy works per port, not per vhost. So the policy decides which ports a device reaches, and nginx decides who gets the docs.

**Why no login in the mesh (Pocket ID):** you read the docs when something is broken. A login would tie them to zummi (Pocket ID) and, through the reverse proxy, to grammi – exactly the hosts they are meant to be independent of. An address list needs nothing at runtime but nginx on the host itself. The login from the internet above does not change that: the mesh and LAN ways keep working without it.

**What this deliberately accepts:**

- The list is as current as the last `just netbird-apply` followed by a deploy. Until then a new admin device sees 403, and a removed device still gets in.
- The address stands for the device, not the person: whoever uses an admin device reads the docs.
- The list must never be empty – `just netbird-admin-peers` refuses an empty output, and the module fails the build with an assertion instead of quietly giving everyone 403.
- v4 and v6 per device, like the mesh ([dual stack](#dual-stack-in-the-mesh)). NetBird hands out a new v6 address when the groups in `ipv6_enabled_groups` change – then `just netbird-apply` and a deploy of aldrin and ursalia, or the device sees 403 over v6.

#### Pocket ID: admin pages only from admin devices

Since 2026-10-25 nginx on zummi answers Pocket ID's admin paths with 403 unless the request comes from an address in `admin-peers.json` – the same list as for the private docs. Closed is everything an admin session or an admin API key can do: `/settings/admin`, users, groups, OIDC clients, APIs, API keys, settings, audit log, signup tokens, SCIM (list: `$pocketid_admin_path` in `hosts/zummi/pocket-id-nginx.nix`, by the permissions of Pocket ID 2.19.2's routes – re-check on every minor bump). Login, account pages (`/api/users/me…`), the OIDC endpoints and logos stay public. The one other exception: the [group sync](#pocket-id--netbird-group-sync)'s reads from grammi. Since #441 the same goes for every request carrying an API key (`X-API-Key`): from anywhere but the admin devices it is 403, the group sync's reads aside – an API key holds every account permission too, and the account paths are public. The rules are matched on the decoded path (`$uri`), the one Pocket ID's router sees, so `%`-encoded variants of a path get the same answer and the same rate limit. Test: `just test-vm pocket-id-nginx` (`tests/pocket-id-nginx.nix`), the same rules in front of a stub.

So that admin devices arrive with their mesh address, a NetBird DNS zone points `auth.homelab.example` at zummi's mesh addresses for `admin-workstations` only (`terraform/netbird/pocket-id-admin.tf`); the vhost listens on the wildcard for it. Every other peer, NetBird's server on grammi included, keeps the public record.

- Without NetBird on the device the public record applies: login works, the admin pages answer 403. A browser with its own DNS-over-HTTPS bypasses NetBird's DNS the same way.
- `just pocketid-plan`/`-apply` therefore need NetBird on the MacBook.
- A new admin device: into `admin-workstations`, `just netbird-apply`, then deploy zummi (and aldrin and ursalia, as for the docs).

#### Certificates: deSEC tokens and CAA

Every host gets its certificates via DNS-01 with a deSEC token of its own (`terraform/desec-tokens`). Since 2026-11-15 each token may only write the `_acme-challenge` TXT records of its own host's names (`acme-names.json`, derived from `security.acme.certs` by `just desec-names`), nothing else; the VM tokens are also pinned to the host's public address. No token can get a certificate for another host's name or a wildcard.

CAA on top (DNSControl repo; zummi since 2026-11-15, every other name since 2026-11-20, admin/nixlab#411): every name the lab gets a certificate for may only be issued by Let's Encrypt, to the account of the client that gets it, with that client's validation method (RFC 8657 `accounturi` + `validationmethods`). Even with a token that may write a name's `_acme-challenge` record, a certificate needs the account key; a foreign account that can repoint an address gets nothing either.

Let's Encrypt looks for CAA at the name, follows a CNAME, and if it finds nothing there climbs towards the apex. So a record sits where that lookup ends:

| Record at | Covers | Allowed (account, method) |
|---|---|---|
| `proxy.homelab.example` | every name that CNAMEs to `proxy` (the NetBird reverse proxy's services: `dokumente`, `doku`, `fotos`, `mqtt`, `grist`, …) | NetBird proxy `3880222517` tls-alpn-01; ursalia `3915581512` dns-01 (`doku`, `dokumente`, `fotos` in the mesh); aldrin `3616075631` dns-01 (`doku`); Home Assistant's add-on `3887858217` dns-01 (`mqtt`) |
| `grammi.homelab.example` | grammi, `mesh`, `*.proxy` | grammi `3632644011` dns-01; NetBird proxy `3880222517` tls-alpn-01 (`<name>.proxy`) |
| `aldrin.homelab.example` | aldrin, `cloud`, `s3.aldrin` | aldrin `3616075631` dns-01 |
| `zummi.homelab.example` | zummi, `auth` | zummi `3599937201` dns-01 |
| apex `short.homelab.example` | the whole zone | aldrin `3616075631` dns-01 |
| the name itself | names without a public address: `garage-ui` (aldrin), `debug-upload` (grammi lego), `acme` (dns01proxy `3887855907`, plus its staging account `356071063`), `homeassistant` (the add-on `3887858217`), `dns`, `healthlog` (ursalia), `ollama` (zorlock's Caddy `3964019482`, plus its staging account `366412493`) | the one client of that name, dns-01 |

The records at `proxy` are a union: a name there can be issued to any of the four accounts. That is still narrow, because each dns-01 account can only answer for the names its deSEC token may write (lego per host, the add-on via dns01proxy's `allow_domains`), and the proxy's account only via tls-alpn-01 on grammi's address.

What stays open: the apex of `homelab.example` (`issue "letsencrypt.org"`), for names outside the lab whose accounts are not ours – the apex server, `mail`, `home` (Nabu Casa, which falls back to our apex through its CNAME) – and `personal.example`/`mattheus-happe.de`, where no service has a certificate.

- **Caddy's staging account is allowed at `acme`:** after a failed order (deSEC propagation, see `modules/acme.nix`) Caddy retries against Let's Encrypt staging and returns to production only once staging succeeds. With staging refused by CAA, one failed attempt blocked the renewal for good (forced renewal, 2026-11-20). Staging certificates are trusted nowhere. Both accounts are in grammi's backup and in the check (`dns01proxy`, `dns01proxy-staging`). The same holds for zorlock's Caddy at `ollama` since 2026-11-20: both accounts pinned, in zorlock's restic backup and in its check ([macOS hosts](#zorlock-backup-and-certificate), admin/nixlab#516).
- **No wildcards:** `issuewild ";"` at the apex of all four zones; nothing in the lab uses one.
- **A new account breaks the renewal:** every client keeps its account in a state directory – lego under `/var/lib/acme/.lego/accounts` (the directory depends on email, key type and server: a changed `security.acme.defaults.email` registers a new account), Caddy under its data directory, the NetBird proxy as `acme_account+key` in its certificate cache. A new account (lost state, changed email) is refused by CAA. Update the `accounturi` in DNSControl first, then let the client register.
- **Accounts are in the backups:** `services.acmeCaa.clients` (`modules/acme-caa.nix`) names each client's account paths; every host adds `config.services.acmeCaa.backupPaths` to its restic job. aldrin's backup is on aldrin itself (admin/nixlab#22): it helps against a wiped directory, not a lost host.
- **The check:** `acme-caa-check`, hourly on every host with a client, resolves the CAA records that apply to each of the client's names (CNAME, climbing) and compares them with the account in use – from lego's `account.json`, Caddy's account file, for the NetBird proxy derived from its key (a `newAccount` request with `onlyReturnExisting`; autocert stores no URI). Metrics `nixlab_acme_caa_allowed`, `nixlab_acme_caa_pinned`, `nixlab_acme_account_info`; alerts `AcmeCaaRefusesAccount` (the next renewal would fail), `AcmeCaaNotPinned` (a name falls back to an open record – e.g. a new mesh-only name without its own record), `AcmeCaaCheckFailing`, `AcmeCaaCheckStale`. Grafana "Homelab / Hosts Overview", below the certificate expiry: "CAA pin check" (counts), "CAA per name" (allowed, pinned, lookup per host, client and name) and "ACME accounts (CAA pin check)" (account and method per client, time since the last check; admin/nixlab#523). Home Assistant's account is not on a lab host; its URI is set in `hosts/grammi/dns01proxy.nix` and checked against DNS only.
- **A new name:** a service behind the proxy (CNAME to `proxy`) or a host name CNAMEd to its host needs nothing. A name without a public address needs its own two records (`issue` with the client's account and method, `issuewild ";"`); until then `AcmeCaaNotPinned` reports it.
- **Clients without an email are intentional:** dns01proxy (Caddy) and the NetBird proxy on grammi registered their accounts without one. Let's Encrypt no longer sends expiry mails; expiry is watched by the certificate exporter (`modules/metrics.nix`), and adding an email would create new accounts.
- **Tokens that can still write CAA:** `DNSControl` (workstation, sops) and the Tofu bootstrap token (`OpenTofu API-Key Management`), which may manage tokens and so effectively has full access (sops, `terraform/desec-tokens/secrets.yaml`). Both are left as they are on purpose.

#### Pocket ID → NetBird: group sync

Who is in which person group lives in Pocket ID only (`terraform/netbird/people.tf`). Until 2026-11-01 a change reached NetBird – and with it the reverse proxy's SSO group checks – only with the next `just netbird-apply`. Since then a timer on grammi reconciles every minute (`hosts/grammi/netbird-group-sync.nix`): for every person in `local.people` it sets `auto_groups` and `is_blocked` exactly as `netbird_user.person` computes them (person groups in Tofu's order, disabled in Pocket ID = blocked in NetBird), so the next plan shows no drift for them. Other groups in `auto_groups` stay untouched. Someone in neither `homelab` nor `homelab_admins` in Pocket ID is left alone and the run fails (the same check as Tofu's precondition). Every change is a line in the journal (`naddi: +home-lan`); right now instead of within a minute: `just netbird-group-sync`.

Decided 2026-11-01 (1b) over an unattended `tofu apply` (applies everything, the state lives on the workstation) and over drift detection alone. NetBird's own JWT group sync stays off (reasons in the header of `people.tf`). A SCIM receiver that Pocket ID pushes changes to right away is noted for later.

**Credentials**, each in a sops file of its own so either can be renewed alone:

- **NetBird:** token of the service user `group-sync` (`terraform/netbird/group-sync.tf`), role admin – NetBird 0.81 allows nothing narrower for updating users (`network_admin` may only read them). Whoever owns grammi owns NetBird's database anyway. Store: `just netbird-group-sync-token`, renew yearly: `just netbird-group-sync-token renew`.
- **Pocket ID:** API key of the dedicated admin user `netbird-group-sync` (no passkey, only for this key; shows up separately in the audit log, disabling the user locks the key at once). Pocket ID 2.19.2 cannot scope API keys: the key can do anything an admin can. It is fenced in on zummi: from grammi's mesh addresses nginx lets through only `GET` on the user list, single users and the key's own key list (`$pocketid_sync_allowed`); any other request with an API key is 403, from grammi and from the internet alike, so the key cannot change its own account either. Fully usable, the key would only be from the admin devices, and zummi refuses to build should grammi's addresses ever appear among them. That is why the sync reaches Pocket ID at zummi's mesh name (TLS still for `auth.homelab.example`). Creating the key: log in as `netbird-group-sync` with a login code from the admin UI, create the API key "netbird-group-sync" valid for a year, delete that user's old keys, then `just netbird-group-sync-pocketid-key`.

Then commit and deploy grammi each time. **Alerts** (`hosts/grammi/alerting/identity.nix`): NetbirdGroupSyncStale (an hour without a clean run), SyncCredentialExpiring (token or key expire in less than 30 days), PersonNotManaged (someone is in `homelab`/`homelab_admins` in Pocket ID but not in `people.tf`); every failed run also trips UnitFailed.

- A new person: after `just netbird-apply` commit the new `terraform/netbird/group-sync.json` and deploy grammi.
- `group-sync.json` also holds grammi's mesh addresses; when they change (new v6 address), deploy zummi.

#### Paperless: from outside, share links (public) and the app (SSO)

In the mesh `dokumente.homelab.example` resolves straight to ursalia through the NetBird zone (full app, Pocket ID login).

**From outside** `dokumente` is a CNAME to the reverse proxy. Its service `dokumente` has three targets, both a listener on ursalia (port 8092, mesh only, HTTP through the tunnel), told apart by path (`access_action`, NetBird 0.81 and later):

- **`/share/`, without any login**, for third parties with a share link: `share/<slug>` only (documents and bundles, both paperless' `SharedLinkView`), 404 otherwise. An expired or unknown link makes paperless redirect to its login page; the listener catches that redirect and answers with a short note.
- **`/admin/`, blocked** (403): paperless' regular login is disabled, but the break-glass `admin` signs in at `/admin/login/`, which every SSO user could otherwise reach from outside. It stays available in the mesh.
- **everything else, SSO** via Pocket ID (groups `paperless-users`/`paperless-admins`): the full app including paperless-gpt, as in the mesh. Paperless' own Pocket ID login still follows, usually without a prompt.

| Who | Path | Result |
| --- | --- | --- |
| Outside, no login | reverse proxy (grammi) → ursalia:8092 | `/share/<slug>` only; any other path goes to SSO |
| Outside with SSO | reverse proxy (grammi) → ursalia:8092 | full app |
| In the mesh | straight to ursalia:443 | full app |

**How the listener recognises SSO:** by the header `X-NetBird-User`. The proxy deletes whatever the client sends under that name on every request – on the public path too – and sets it to the email address for SSO sessions only (`stampNetBirdIdentity` in NetBird, checked with 0.81.0; a spoofed header on the public path tested stripped with 0.82.0 – check again on NetBird updates). The header only picks the paths, it logs nobody in: paperless still asks for its own login. A mesh peer sending the header straight to port 8092 gets nothing it would not get on 443 anyway.

**Why the same name:** paperless builds a share link from the origin of the UI. A link `https://dokumente.homelab.example/share/<slug>` therefore works for third parties without rewriting – whether created in the mesh or via SSO. Paperless has no setting for a separate share-link URL (upstream declined one, [paperless-ngx#14251](https://github.com/paperless-ngx/paperless-ngx/pull/14251)).

**Two filters:** the proxy lets only `/share/` through without a login (literal, case-sensitive prefix: `/share` without the slash and `/SHARE/` go to SSO; traversal is rejected). Behind it, ursalia's listener serves nothing but `share/<slug>` to a request without `X-NetBird-User`. Either one alone would keep the app closed.

**Terraform provider:** the registry release knows no `access_action` yet. `pkgs/terraform-provider-netbird.nix` builds it from upstream PR #215 plus a patch with `access_action` and PR #264 (two targets on one peer), both by Sebastien Baillet; it goes away with the first release that contains them.

**What this deliberately accepts:**

- Whoever has a link gets the document, with no second hurdle – like Immich's shared links (`fotos`). The 50-character slug is the secret. So create shares in paperless with an expiry date and delete them once they are no longer needed.
- Telling the paths apart in the listener rests on a behaviour of the proxy, not on a documented interface.
- CrowdSec sees no requests to the app or the share links (TCP passthrough, no HTTP log on grammi), as with every proxy name; the proxy's IP/geo/CrowdSec rules and paperless' login remain.
- ursalia's nginx logs the proxy's mesh address as the client, not the visitor's (no `realip`: it would rewrite the address before `allow`/`deny`).

#### Grafana: public dashboards through `dash`

Since 2026-10-23 dashboards can be shared outside ("Share externally", "public dashboards" in Grafana). Only the Grafana role Admin may do that; the SSO login grants it to the Pocket ID group `grafana_admins` (a group just for this, `terraform/netbird/people.tf`; members are kept in Pocket ID and count from the next Grafana login). Everyone else is Viewer since #306: dashboards yes, Explore no – Explore would mean arbitrary queries against every host's journal. For the same reason `victoriametrics.homelab.example` and `victorialogs.homelab.example` (the vmui of VictoriaMetrics and VictoriaLogs, no auth of their own) only admit `homelab_admins`. The Viewer role hides Explore but is no hard barrier: Grafana OSS has no datasource permissions, so a Viewer can still send queries to `/api/ds/query`; the real gate is the proxy group of `metrics`.

**The path:** `metrics.homelab.example` has three kinds of path (per target, `access_action`, see [Publish a new service](#publish-a-new-service)): `/public-dashboards/`, `/api/public/` and `/public/` (assets) go through **without a login** and, in Traefik, through the AppSec WAF; `/metrics` (Grafana's own Prometheus endpoint, open by default – VictoriaMetrics scrapes it on loopback) is blocked with a 403; everything else goes to the SSO login. Until 2026-11-20 a name of its own, `dash.homelab.example`, carried the public paths; its links are gone. The proxy's bypass is what lets anonymous visitors in, Traefik's WAF router is what inspects them.

| Who | Path | Result |
| --- | --- | --- |
| Anyone with the link | reverse proxy → Traefik `apps` (host `metrics`, public paths) → Grafana | the shared dashboard only, read-only |
| SSO | `metrics.homelab.example` | dashboards; Explore and sharing for `grafana_admins` only |

**Passing a link on:** Grafana builds it from `root_url`, so it reads `https://metrics.homelab.example/public-dashboards/<token>`, and that is the link guests open – no host swap since 2026-11-20. The list of all shares is on the dashboard "Homelab / Shared dashboards" (`hosts/grammi/grafana-shares.nix`). It has two sources, joined on the dashboard's uid: a timer on grammi asks Grafana's API every 10 seconds and writes each share with its title, state and the template variables it uses as the metric `grafana_public_dashboard_info`; the link itself comes live from the same API through the datasource "Grafana API" (Infinity plugin) whenever the dashboard is opened. Both read as the service account "public-shares" (role Viewer), whose token `just grafana-shares-token` creates over SSH on grammi and writes straight into `hosts/grammi/grafana-shares.yaml`; neither needs the admin password (#407), and the datasource may reach only the list endpoint. Every dashboard links to the list at the top right ("Share externally"). The column "Manage" opens the dashboard's share dialog for pausing and revoking – a switch right in the table is not possible, since Grafana lets panel actions call its own API only with POST/PUT and pausing needs PATCH.

**Accepted on purpose:**

- The token in the link is the only secret, no PIN in front. A public dashboard is read-only and can be paused or deleted in Grafana at any time.
- Everyone who can open Grafana sees the links of active and paused shares in the list – they are meant to be passed on. The tokens stay out of VictoriaMetrics, though, which would keep them 12 months past a revoke, and a paused share's token works again once resumed (#408). Every share up to 2026-11-20 was revoked when this changed; the dead tokens in the old series expire with the retention. For a link that must stop working for good, **revoke** the share instead of pausing it.
- Grafana does share dashboards with template variables, but panels using one (e.g. `$job` in Hosts Overview) stay empty for guests; those need a copy without variables. The column "Variables" in "Homelab / Shared dashboards" shows which share is affected. Every panel also needs its datasource's uid, which is why the uids are pinned in provisioning and named in every dashboard (`hosts/grammi/grafana.nix`).
- As with every proxy name, CrowdSec on grammi only sees what Traefik logs on the `apps` entrypoint, not the TLS part in front of it.

#### MQTT from outside: TLS passthrough to Home Assistant

`mqtt.homelab.example:8883` is the Mosquitto add-on on Home Assistant, for MQTT devices that are also used away from home (AWTRIX NG on an Ulanzi TC002). Same name, port and certificate everywhere, so a device is configured once:

| Where | Path |
| --- | --- |
| At home | the home router (Flint 4) answers `mqtt.homelab.example` with HA's LAN address (local DNS entry) → HA:8883 directly, also without internet |
| Outside | public CNAME to the reverse proxy → `netbird-proxy` on grammi, port 8883 → through the mesh to HA:8883 |

**HA is a NetBird peer** (NetBird add-on, `terraform/netbird/home-assistant.tf`), in a group of its own `home-assistant` – not in `servers`, so it reaches exactly two things and nothing reaches it but the proxy. NetBird's DNS management is off for that group: HA keeps resolving through the home router (Flint 4), also when the internet is gone.

**TLS ends in Mosquitto, not at the proxy.** The service `mqtt` (`terraform/netbird/reverse-proxy.tf`) runs in L4 mode `tls` with the peer HA as its target: the proxy reads only the SNI and passes the connection through untouched. For an L4 service with a port of its own the proxy binds that port itself on all addresses (only 127.0.0.1 has to send a PROXY header there); grammi's firewall opens 8883 in `hosts/grammi/netbird-proxy.nix`.

**Rate limit instead of a login** (nixlab#309). L4 has no SSO, so Mosquitto's own users are the gate – and Mosquitto sees the proxy's mesh address for every outside connection, CrowdSec sees nothing of the passthrough. The only place that knows the real source is grammi's kernel: the nftables table `mqtt-ratelimit` (same file) lets each source (IPv4 address, IPv6 /64) open 20 new connections at once and then 4 a minute, and drops the rest; established connections are never touched. A device reconnecting after a power cut (AWTRIX: about 5 attempts in 70 s) stays well below. Dropped and accepted connections are counted (`nixlab_mqtt_ratelimit_packets_total`, dashboard *Homelab / MQTT edge*), and the alert `MqttConnectionFlood` fires above 50 drops in 15 minutes. Client certificates for the devices outside are the stronger gate, open in nixlab#347.

**The certificate** covers `homeassistant.homelab.example` and `mqtt.homelab.example`. HA's Let's Encrypt add-on gets it via DNS-01 – but without a deSEC token of its own (it could not be pinned to an address, the home address changes). It asks dns01proxy on grammi instead (`hosts/grammi/dns01proxy.nix`, provider `dns-httpreq`), at `https://acme.homelab.example:8446`:

- The port is open only on the mesh, and the policy `home-assistant-acme` lets only HA reach it. HA resolves the name through the home router (Flint 4) (local entry to grammi's mesh address, `tofu output acme_proxy_address`), every other peer through the NetBird zone.
- The proxy writes the TXT records with grammi's address-pinned token. HA's account (password in the add-on, bcrypt hash in `hosts/grammi/dns01proxy.yaml`, `just dns01proxy-key-homeassistant`) may only answer challenges for the two names above.
- dns01proxy serves HTTPS itself and fetches its own certificate for `acme.homelab.example` the same way.

**The two local DNS entries** are `domain` entries in dnsmasq on gruffi, set by hand over SSH (`uci add dhcp domain`, then `name` and `ip`, `uci commit dhcp`, restart dnsmasq). The "Hostnames" page is missing from GL.iNet's LuCI (404 on `view/network/hosts.js`):

| Name | Address | Why |
| --- | --- | --- |
| `mqtt.homelab.example` | 198.51.100.168 (HA's LAN address) | MQTT stays in the home network and works without internet |
| `acme.homelab.example` | 192.0.2.122 (grammi's mesh address, `tofu output acme_proxy_address`) | HA reaches dns01proxy; NetBird does not manage HA's DNS |

If HA's address or grammi's mesh address changes (new lease, NetBird re-registration), the entry has to follow by hand.

The add-on does not renew by itself: an HA automation starts it daily and restarts Mosquitto weekly, so the renewed certificate gets loaded.

**What this deliberately accepts:**

- No login at the proxy – L4 has none. Mosquitto's own users are the only gate, and that includes every login the add-on accepts (its own list and Home Assistant users).
- Mosquitto sees the proxy's mesh address as the sender of every outside connection (the add-on cannot take a PROXY header), so neither HA nor CrowdSec can block a single client by address. The proxy can filter by country or address range (`access_restrictions`), not set for now.
- Certificate renewal needs grammi and the mesh – with 30 days of slack before expiry.
- A device that restarts while the internet is down needs the time from somewhere other than the internet to check the certificate.

## Site gateway: Remote

The remote site (a club whose Omada network is looked after from here) is connected to the lab through **gw-remote**: a NixOS container on aldrin that is the OpenVPN server for the site's router and, in the mesh, the routing peer into its four VLANs. Only the admin device reaches the devices there, nothing behind the router reaches the lab. Click a box to jump to its section.

### Architecture

<figure class="nx-diagram">
<svg viewBox="0 0 680 490" role="img" aria-labelledby="gw-remote-title gw-remote-desc" xmlns="http://www.w3.org/2000/svg">
<title id="gw-remote-title">The remote site through gw-remote</title>
<desc id="gw-remote-desc">gusto reaches the container gw-remote on aldrin over NetBird. The ER7206 at the remote site opens two OpenVPN tunnels to it, one per uplink. Other peers have no access, from the site only replies come back.</desc>
<style>
.nx-t { font-size: 14px; font-weight: 500; fill: #1f1e1d; }
.nx-s { font-size: 12px; fill: #6b6965; }
.nx-line { stroke: #b4b2a9; stroke-width: 0.75; fill: none; }
.nx-frame { fill: none; stroke: #b4b2a9; stroke-width: 0.75; stroke-dasharray: 4 4; }
.nx-box { fill: #fbfaf7; stroke: #b4b2a9; stroke-width: 0.75; }
.nx-gray rect { fill: #f1efe8; stroke: #5f5e5a; stroke-width: 0.75; }
.nx-gray .nx-t { fill: #444441; } .nx-gray .nx-s { fill: #5f5e5a; }
.nx-purple rect { fill: #eeedfe; stroke: #534ab7; stroke-width: 0.75; }
.nx-purple .nx-t { fill: #3c3489; } .nx-purple .nx-s { fill: #534ab7; }
.nx-coral rect { fill: #faece7; stroke: #993c1d; stroke-width: 0.75; }
.nx-coral .nx-t { fill: #712b13; } .nx-coral .nx-s { fill: #993c1d; }
</style>
<g class="nx-gray"><rect x="40" y="60" width="120" height="56" rx="8"/><text class="nx-t" x="100" y="83" text-anchor="middle">grammi</text><text class="nx-s" x="100" y="102" text-anchor="middle">NetBird mgmt</text></g>
<a href="#access"><g class="nx-purple"><rect x="40" y="158" width="120" height="56" rx="8"/><text class="nx-t" x="100" y="181" text-anchor="middle">gusto</text><text class="nx-s" x="100" y="200" text-anchor="middle">MacBook, mesh</text></g></a>
<a href="#access"><g class="nx-gray"><rect x="40" y="290" width="120" height="56" rx="8"/><text class="nx-t" x="100" y="313" text-anchor="middle">Other peers</text><text class="nx-s" x="100" y="332" text-anchor="middle">no policy</text></g></a>
<rect class="nx-frame" x="190" y="60" width="260" height="380" rx="16"/>
<text class="nx-t" x="210" y="88">aldrin</text><text class="nx-s" x="210" y="106">Realtox DUS, static IPv4</text>
<rect class="nx-box" x="210" y="120" width="220" height="300" rx="12"/>
<text class="nx-t" x="225" y="144">gw-remote (container)</text>
<a href="#access"><g class="nx-purple"><rect x="230" y="158" width="180" height="56" rx="8"/><text class="nx-t" x="320" y="181" text-anchor="middle">NetBird router</text><text class="nx-s" x="320" y="200" text-anchor="middle">policy: gusto only</text></g></a>
<a href="#isolation"><g class="nx-gray"><rect x="230" y="224" width="180" height="56" rx="8"/><text class="nx-t" x="320" y="247" text-anchor="middle">nftables</text><text class="nx-s" x="320" y="266" text-anchor="middle">from the site: replies only</text></g></a>
<a href="#failover"><g class="nx-coral"><rect x="230" y="290" width="180" height="56" rx="8"/><text class="nx-t" x="320" y="313" text-anchor="middle">tun-remote-uplink1</text><text class="nx-s" x="320" y="332" text-anchor="middle">udp/1194</text></g></a>
<a href="#failover"><g class="nx-coral"><rect x="230" y="356" width="180" height="56" rx="8"/><text class="nx-t" x="320" y="379" text-anchor="middle">tun-remote-uplink2</text><text class="nx-s" x="320" y="398" text-anchor="middle">udp/1195</text></g></a>
<rect class="nx-frame" x="475" y="60" width="165" height="360" rx="16"/>
<text class="nx-t" x="490" y="88">Remote site</text>
<g class="nx-coral"><rect x="485" y="100" width="145" height="56" rx="8"/><text class="nx-t" x="557" y="123" text-anchor="middle">LAN</text><text class="nx-s" x="557" y="142" text-anchor="middle">VLANs 1, 79, 80, 81</text></g>
<line class="nx-line" x1="557" y1="156" x2="557" y2="176"/>
<a href="#profiles"><g class="nx-coral"><rect x="485" y="176" width="145" height="56" rx="8"/><text class="nx-t" x="557" y="199" text-anchor="middle">ER7206</text><text class="nx-s" x="557" y="218" text-anchor="middle">OpenVPN client 2.3.8</text></g></a>
<g class="nx-coral"><rect x="485" y="296" width="122" height="44" rx="8"/><text class="nx-t" x="546" y="323" text-anchor="middle">SFP WAN</text></g>
<g class="nx-coral"><rect x="485" y="362" width="122" height="44" rx="8"/><text class="nx-t" x="546" y="389" text-anchor="middle">WAN (CGNAT)</text></g>
<path class="nx-line" d="M622 232 L622 384 L609 384"/>
<path class="nx-line" d="M622 318 L609 318"/>
<line x1="160" y1="186" x2="227" y2="186" stroke="#7F77DD" stroke-width="1.5"/><path d="M222 182 L228 186 L222 190" stroke="#7F77DD" stroke-width="1.5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
<line x1="485" y1="318" x2="413" y2="318" stroke="#D85A30" stroke-width="1.5"/><path d="M418 314 L412 318 L418 322" stroke="#D85A30" stroke-width="1.5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
<line x1="485" y1="384" x2="413" y2="384" stroke="#D85A30" stroke-width="1.5" stroke-dasharray="5 4"/><path d="M418 380 L412 384 L418 388" stroke="#D85A30" stroke-width="1.5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
<line x1="40" y1="462" x2="80" y2="462" stroke="#D85A30" stroke-width="1.5"/>
<text class="nx-s" x="90" y="466">tunnel up, metric 100</text>
<line x1="270" y1="462" x2="310" y2="462" stroke="#D85A30" stroke-width="1.5" stroke-dasharray="5 4"/>
<text class="nx-s" x="320" y="466">standby, metric 200</text>
<text class="nx-s" x="40" y="486">arrow = who opens the connection</text>
</svg>
</figure>

### Who gets in

Only the admin device: the four NetBird policies `remote-*` (`terraform/netbird/remote.tf`, one per VLAN) have `admin-workstations` as their source, that is gusto, and no person group. Every other peer does not even get the route. When gusto is at the site itself, the route goes away (posture check `not-at-remote`) and traffic goes direct.

gw-remote itself is in the group `remote-devices`, not `servers`: it ends tunnels from a network others run, so it reaches only what it is explicitly allowed, grammi's metrics and log ingest (`remote-devices-telemetry`, TCP 8427 – vmauth, write only, as itself), like cuckoosegg.

### Isolation

Nothing from the site gets into the lab. Three layers see to that:

- **A container with a network namespace of its own** on aldrin: `tun-remote-*` and a second `nb-mesh` never meet aldrin's trusted mesh interface. No kernel of its own - the deliberate trade-off against a VM (2026-10-22).
- **nftables in the container** (`hosts/gw-remote/container.nix`): the tunnels are not trusted. New connections into a tunnel only from the admin devices' mesh addresses (`admin-peers.json`), out of a tunnel only replies (`established,related`), nothing at all to the container itself. Masquerade per tunnel: the site only sees gw-remote's tunnel address and needs no route back.
- **nftables on aldrin** (`hosts/aldrin/gw-remote.nix`): the OpenVPN ports are forwarded to the container only from the two uplinks' addresses; the container reaches the internet only, neither aldrin nor its mesh.

No CrowdSec on these ports: its bouncer only hooks input, the ports are forwarded, and community blocklists list CGNAT addresses. The protection is the source filter and `tls-auth`.

Tested 2026-11-02: gusto reaches the devices, ursalia and aldrin do not; from the ER7206, gw-remote, aldrin's end of the container link and mesh addresses get no answer.

### Tunnels and failover

One OpenVPN server per uplink, not one for both clients: with one server both clients would announce the same networks via `iroute`, and OpenVPN rather than the kernel would pick which one gets the traffic - with no clean way back when the active one drops. Two servers are two tun interfaces, and the kernel picks by route metric.

| Uplink | Line at the ER7206 | Port | Interface | Metric |
| --- | --- | --- | --- | --- |
| uplink1 | SFP WAN, Vodafone, static IPv4 | udp/1194 | `tun-remote-uplink1` | 100 |
| uplink2 | WAN, CGNAT | udp/1195 | `tun-remote-uplink2` | 200 |

`client-connect` sets the routes to the VLANs once an uplink's client is connected, `client-disconnect` removes them. OpenVPN runs without root for that, with `CAP_NET_ADMIN` only. The VLANs come from the inventory (networks with `site: "remote"`), ports, transfer nets and metrics from `hosts/gw-remote/site.json`.

`keepalive 2 10`: when an uplink fails, gw-remote notices after 20 s. In the test with the previous `keepalive 10 60` the site was unreachable for exactly 120 s, failing back cost 3 s. Connections opened while uplink2 carried the traffic keep its masquerade address after failback and may break.

### Profiles on the ER7206

The ER7206 (firmware 1.4.3) ships **OpenVPN 2.3.8**. Hence:

- no `tls-crypt`: it silently drops a profile with it - no packet, no log, no session. Hence `tls-auth`.
- no cipher negotiation: the server offers GCM first and falls back to `AES-256-CBC` with `auth SHA256` for it.
- the controller takes only an IP as the server, no name. `just gw-remote-ovpn` writes aldrin's address into the profile.
- the controller's VPN status page stays empty for these clients even while the tunnel is up. gw-remote's metrics show the state.

New profile (needs the workstation key):

```bash
just gw-remote-ovpn uplink1 ~/Downloads/remote-uplink1.ovpn
```

Create it in the controller as a VPN client of type OpenVPN (name `remote_uplink1`, it takes no dashes), mode Certificate, interface SFP WAN (uplink1) or WAN (uplink2), all four VLANs as local networks. Delete the file afterwards. `just gw-remote-pki` creates the CA, the server and the two client certificates; the CA key is thrown away, a new client means a new CA and new profiles.

### Monitoring

gw-remote ships metrics and logs to grammi like every host. On top, per uplink, `nixlab_remote_uplink_connected`, `…_connected_since_seconds` and the bytes of the current session (`hosts/gw-remote/uplink-metrics.nix`, from OpenVPN's status file). Alerts: **RemoteUplinkDown** (one uplink disconnected for 30 min - also what an address that left the source filter looks like) and **RemoteSiteUnreachable** (none for 10 min). Dashboard: the "Site tunnels" row in Homelab / NetBird.

### Operations

- **Commands in the container:** `ssh root@aldrin.peer.homelab.example systemd-run -M gw-remote --wait --pipe -q -E PATH=/run/current-system/sw/bin /run/current-system/sw/bin/bash -c '…' </dev/null`. Not `nixos-container run` without a terminal: it stays stopped and keeps the container's init alive (2026-11-02).
- **First deploy:** the NetBird login in the container is deliberately no boot job (`Type=exec`). aldrin brings up its end of the container link only once the container reports it has booted - a waiting login had deadlocked that.
- **uplink2's address changed:** RemoteUplinkDown fires, the new address is in OpenVPN's log or `tcpdump` on aldrin; then adjust `sources.uplink2` in `hosts/aldrin/gw-remote.nix`. Whether the extra single address is still needed gets checked against the logs at the end of November 2026.

## Deployment & operations

The pull hosts (zummi, aldrin, grammi, ursalia, tummi) keep `/etc/nixos` as a checkout of the private GitHub repo and build themselves. cuckoosegg and remote-collector are pushed to, zorlock and gusto are switched on the Mac itself with `darwin-rebuild` ([macOS hosts](#macos-hosts)).

| Host | Manual deploy | Automatic |
| --- | --- | --- |
| zummi, aldrin, grammi, ursalia, tummi | `just ship <host> "<message>"` = commit, push, `git pull` + `nixos-rebuild switch` on the host | nightly auto-upgrade, reboot window 04:00–06:00 |
| cuckoosegg, remote-collector | `just deploy-push <host>` (from a committed tree, built on ursalia, copied to the target) | ursalia pushes daily, cuckoosegg at 06:30, remote-collector at 07:00 |
| zorlock | `just mac-switch zorlock` (= `deploy-zorlock`: `git pull` + `darwin-rebuild switch` with sudo, with a summary) | none |
| gusto | `just mac-switch` on gusto, from the working copy | none – `just mac-upgrade` for the Homebrew pins |

### Nightly upgrade

Since 2026-10-31 only ursalia updates the inputs: `git-deploy-prebuild` (`services.gitDeploy.prebuild` from [git-deploy](https://github.com/tioan/nixos-git-deploy/blob/v0.2.1/modules/prebuild.nix); its upload in `modules/nix-cache-lab.nix`, with the input [s3-binary-cache](https://github.com/tioan/nixos-s3-binary-cache)) pulls `main` at 02:30, updates `nixpkgs` and `nixpkgs-unstable`, builds every host, uploads everything not on cache.nixos.org, signed, to the nix cache (bucket `nix-cache` in Garage on aldrin) and only then pushes the new `flake.lock` with its deploy key, in a commit signed with its own key. `sops-nix` is bumped by hand with the diff read: its activation code runs as root with every secret. If one host does not build, the lock is held back for all. If the push fails after the lock commit, the run resets the checkout to the verified commit it built on, so the next pull there still fast-forwards (nixlab#762). From 04:00 the nightly upgrade from the input [git-deploy](https://github.com/tioan/nixos-git-deploy) on every host resets `flake.lock` to HEAD, fast-forwards `main` if its tip is signed (see below), builds and switches – with the cache as a second substituter after cache.nixos.org, so even small hosts like zummi no longer build anything themselves. Since 2026-11-18 that includes the hundreds of small configuration derivations (units, `etc` files) that nixpkgs marks `allowSubstitutes = false`: `always-allow-substitutes` lets Nix fetch them from the cache too (nixlab#326). Before the rebuild the upgrade checks that aldrin's S3 answers; if it does not, that run goes without the lab cache instead of waiting on its lookups (nixlab#460). An aborted run no longer leaves a modified `flake.lock` behind (reset at the start and in `ExecStopPost`; `just sync` discards it too). The GitHub host key is pinned because nobody is watching. A configuration error that only shows up on a cold boot therefore takes the host down at 04:00 – for the VMs there is the provider's console for that.

While `just try` holds a host on a topic branch, the upgrade skips it until the branch is merged ([Test a branch before merging](#test-a-branch-on-a-host-before-merging)).

### Planned reboot

`nixos-upgrade` reboots on its own only when kernel, initrd or kernel modules changed; everything else is switched live, and a configuration error that only a cold boot shows can then sit there for weeks (#708). So each host also reboots once a week on its own day, if its last boot is at least six days old: Mon tummi, Tue aldrin and cuckoosegg, Wed zummi and remote-collector, Thu grammi, Fri ursalia (`profiles/planned-reboot.nix`). The unit that has just switched the host asks `planned-reboot-due`: `nixos-upgrade` within 04:00–06:00, ursalia's push to cuckoosegg and remote-collector within 06:00–09:00. A failed or held upgrade does not reboot. As with a new kernel there is no automatic way back to the previous generation, and the alerts are muted until 06:00.

zorlock restarts on Saturdays at 04:30 under the same rule (`hosts/zorlock/reboot.nix`), with an authenticated restart so that FileVault does not stop it. The password for that is a sops secret of zorlock (`just zorlock-authrestart-password`): whoever is root there can read it. `just reboot-zorlock` does the same by hand, from the home LAN.

### Signed main

Every pull of `/etc/nixos` – the nightly upgrade, ursalia's prebuild, `just sync`/`deploy`/`check` – goes through `auto-upgrade-git-pull` (Input `git-deploy`, [`pkgs/auto-upgrade-git-pull.nix`](https://github.com/tioan/nixos-git-deploy/blob/v0.1.0/pkgs/auto-upgrade-git-pull.nix)): it fetches, checks the SSH signature of the tip of `main` against `/etc/auto-upgrade-git/allowed-signers` from the running system, and fast-forwards only to that checked commit. Who may sign is in `git-signers.nix`:

- **trusted** – the workstation keys: the YubiKey's resident key `admin-yubikey` while it is plugged in, else "nixlab commit signing" in 1Password through `op-ssh-sign` (both through gusto's `git-ssh-sign`; gusto signs every commit, `just merge`/`seal`/`bump` too; `NIXLAB_SIGN_1PASSWORD=1` forces 1Password). A commit signed by either vouches for everything below it.
- **lock-only** – ursalia's prebuild key. Accepted only for a commit with one parent that changes `flake.lock` and nothing else, on top of an accepted commit; so it cannot carry anything else onto `main`.

Anything else – unsigned, unknown key, a lock-only commit that changes more – fails the run before it builds; the host keeps running what it has, and `NixosUpgradeStale` reports it after a while. The deploy keys of all hosts except ursalia are read-only (`terraform/github/main.tf`), so a compromised host cannot push either.

GitHub's own merge commits are unsigned. PRs are therefore merged with `just merge <branch>` (signed merge commit, push; GitHub marks the PR merged). If an unsigned commit ends up as the tip anyway, `just seal` shows the last commits and puts a signed empty commit on top. A host can always be updated by hand: `ssh root@<host>`, then `cd /etc/nixos && git pull --ff-only && nixos-rebuild switch --flake .#<host>`.

## Monitoring

Everything ends up on grammi: **vmagent** on every host sends metrics, **Vector** journald and nginx logs, both over the mesh to **vmauth** on grammi (`:8427`), which passes them on to VictoriaMetrics and VictoriaLogs on loopback. Every sender logs in as itself (one user and password per host, `just telemetry-credentials`), may only write, and vmauth stamps its `host` onto everything it writes – a host taken over can neither read the other hosts' data nor write in their name. ursalia is the exception for `host`, because it writes for gruffi and the OpenWrt devices; it and zorlock's version check may also run instant queries (`hosts/grammi/telemetry-ingest.json`). Deleting series needs an admin key from sops. Grafana (`metrics`) and logchef (`logs`) sit behind the reverse proxy with SSO. Exporters per host come from `modules/metrics.nix`; whatever has no endpoint of its own goes through node_exporter's textfile collector (`/var/lib/prometheus-node-exporter-text-files`), written by small timers or services. Each of them runs sandboxed as its own user and can write only its own subdirectory `writers/<name>/` ([`nixos-textfile-metrics: modules/textfile-metrics.nix`](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/textfile-metrics.nix), #320); only the root jobs nixos-upgrade and the restic backups write the main directory. Every writer with a periodic timer is also listed with its interval in `textfile-writers.prom` (`nixlab_textfile_writer_interval_seconds{dir}`, taken from `OnUnitActiveSec` or the `interval` option), which `TextfileWriterStale` compares with the file times; `interval = null` takes a writer out (#499). The Hosts Overview shows the age against the alert limit in the table "Textfile writer freshness". The writers:

| Textfile metric | Host | Source |
| --- | --- | --- |
| `fwupd_updates_*` | ursalia | `fwupdmgr get-updates` after each metadata refresh |
| `smart_selftest_*` | ursalia | self-test log of every disk in `services.diskHealth.devices` (`smartctl -l selftest`), hourly (`nixos-textfile-metrics: modules/disk-health.nix`) |
| `wifi_link_*` | tummi | `iw dev wlo1 link` (PHY mode, width, MCS, NSS), every 30 s |
| `node_wifi_*`, `wifi_link_*` | zorlock | `system_profiler SPAirPortDataType -json` every 60 s, same names as on tummi (no receive rate, retries or separate receive PHY mode on macOS; macOS redacts SSID/BSSID without Location Services even for root, shown as "n/a" in the dashboard), plus `wifi_link_noise_dbm` |
| `unit_cgroup_*` | all Linux hosts | CPU time and memory per systemd service from its cgroup, every 15 s (`unit-metrics` in `modules/metrics.nix`); counts every process of the unit, containers with `--cgroups=split` included |
| `esphome_builder_data_bytes` | ursalia | Size of `/var/lib/esphome-builder` (toolchain cache), hourly |
| `gruffi_power_watchdog_*` | ursalia | Whether gruffi answers, the strip's Wi-Fi over BLE, the decision and its brakes, every 30 s ([gruffi](#power-watchdog)); dashboard "Homelab / gruffi power watchdog" |
| `grafana_public_dashboard_info` | grammi | public dashboards from Grafana's API with the template variables they use, every 10 s; without their links, which carry the access token (#408) |
| `netbird_expected_peers` | grammi | `terraform/netbird/expected-peers.json`, baked into the system at build time; label `netbird_host` (the host it is about), since `host` is the sending host on every series as of 2026-11-02 |
| `shortener_*`, `healthlog_healthkit_*`, `nixlab_state_metrics_*` | aldrin, ursalia | App state from read-only queries ([`nixos-textfile-metrics: modules/state-metrics.nix`](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/state-metrics.nix), #268), every 5 min: short.homelab.example links by state and Chhoto's hit sum (SQLite), HealthLog's HealthKit sync timestamps only (Postgres role with column GRANTs, no values); each job also reports its last success and interval |
| `nixlab_remote_uplink_*` | gw-remote | OpenVPN's status file per uplink: connected, since when, bytes of the current session, every 30 s ([site gateway](#monitoring-1)) |
| `nixlab_netbird_group_sync_*` | grammi | Pocket ID → NetBird group sync (`hosts/grammi/netbird-group-sync.nix`, module from the input netbird-extras): last clean run, token and key expiry, Pocket ID users outside `people.tf` |
| `nixlab_netbird_geolite_*` | grammi | netbird-server's GeoLite files (`hosts/grammi/netbird-geolite.nix`, module from the input netbird-server): files on disk, their date, the date upstream offers, whether upstream answered |
| `nixlab_nixos_upgrade_last_success_seconds` | hosts with the nightly upgrade | time of the last successful `nixos-upgrade` (input `git-deploy`), for the NixosUpgradeStale alert |
| `nixlab_reboot_pending`, `nixlab_planned_reboot_info` | all NixOS hosts (the info series on zorlock too) | whether kernel, initrd or modules of the system profile differ from the booted ones, and the planned reboot day (`modules/planned-reboot.nix`), every 15 min; dashboard "Homelab / Reboots" |

The dashboards are JSON in `hosts/grammi/dashboards/`, provisioned from the repo (changes only via commit + deploy of grammi). `topology.json` is generated by `just topology`. "Export as image" is rendered by the Grafana image renderer on grammi (headless Chromium, loopback only `127.0.0.1:8082`); sharing outside see [access](#grafana-public-dashboards-through-dash).

| Dashboard | Shows |
| --- | --- |
| Overview | The network and the lab on one page: gruffi's WAN traffic, protocols, top devices, remote AS, services and countries from the flows, the home uplink's load against `uplinks.*.bandwidth` in `inventory.json`, exit nodes, Remote uplinks, firing alerts and their history. Flow panels stop 2 minutes before now, because flows arrive when they end. The layout follows the console of [Heimnull](https://heimnull.com/), only the layout is adopted; the assessment of the product is in nixlab#259. Not for sharing |
| Hosts Overview | Scrape targets, CPU/memory/disk/network per host, failed units, certificates and their CAA pin check, backups (btrbk, restic, run duration per phase), pending firmware, WLAN band/signal |
| Reboots | Days since the last boot, pending reboots and the planned reboot day per host with a planned reboot |
| Topology | Hosts, exporters and data flows as a Graphviz diagram |
| NetBird | Control plane reachable per host; peers per host as expected (Tofu) / known (network map) / connected P2P / connected relay, plus deviations; connection history, P2P latency, sync and setup times; netbird-server (signal, relay, gRPC, API); throughput and volume of the exit nodes aldrin/zummi per IP family ([exit nodes](#monitoring)) |
| Wi-Fi | ursalia's and zorlock's band (2.4 / 5 / 6 GHz) over time, channel, signal, PHY mode, link rate, traffic, MCS, retries, time associated |
| Disk Health | SMART of the disks in `services.diskHealth.devices` (ursalia, tummi): status, critical warnings, wear, spare, temperature, data written, ATA error counters, outcome and age of the last self-tests |
| Fiber modem | Modem on gruffi's `lan2`: optical Rx/Tx power with the class B+ limits, BIP/CRC errors, hardware status, traffic on the Link port; plus gruffi's load, memory, conntrack and `lan2` |
| gruffi Wi-Fi | gruffi's access points: stations per SSID and band, signal per client (with MAC, not for sharing), traffic and retries, PCI devices |
| gruffi Wi-Fi radio | gruffi's radios after mt7996app: channel, noise and busy time per radio, stations per SSID, traffic and stations with rate, MCS and airtime (with MAC, not for sharing), neighbours, mt76 transmit counters |
| gruffi cooling | gruffi's temperatures (CPU, Wi-Fi sensors), fan speed and PWM |
| gruffi DHCP | gruffi's current DHCPv4 leases with their inventory name, those not in the inventory, leases and pool usage per network (with MAC and client hostname, not for sharing) |
| Matter & Thread | Matter devices HA cannot reach (`sensor.matter_gerate_nicht_erreichbar`), Matter reports gruffi rejected per rule, state of the HA scrape |
| Home network flows | Who talks to whom in the home networks: traffic per device, top devices and destinations by AS, goflow2's health. Each device name opens "Flow device" with its destinations, ports and latest records; there a dropdown lists every device seen in the time range. Not for sharing |
| Paperless | Health (Celery, Redis, DB, index, classifier), documents, inbox, failed tasks, storage, log warnings |
| paperless-gpt | OCR and suggestion backlog, OCR time per page, LLM requests, durations, tokens, errors; zorlock's GPU and memory |
| ESPHome builds | The build server on ursalia: health, ESPHome version, builds and success rate, duration per build and device, CPU and memory next to Paperless, toolchain cache size, warnings. Builds and durations come from the log lines "Starting job …" / "Job … completed/failed" via LogsQL; device-builder has no metrics endpoint |
| Shared dashboards | Every public dashboard with the link for guests (live from Grafana's API), whether it is paused and which variables it uses (those panels stay empty for guests); every dashboard links here at the top right |
| Web & Security | nginx and Traefik requests, status codes, durations; CrowdSec bans, alerts, parser hits |
| short.homelab.example | Short links by state, code lookups by status (redirect vs. unknown code), OpenInvento scans through `/I/`, requests by route, response time, the external check from zummi; traffic from the vhost's own log `shortener.no-crowdsec.log` (nginxlog namespace `shortener`) |
| Public endpoints | Every public endpoint from `inventory.json`, over IPv4 and IPv6 separately, probed from another provider (zummi for aldrin, grammi for zummi): now and history, response time, last HTTP status, time left on the served certificate ([`modules/public-probes.nix`](modules/public-probes.nix), #169) |
| Garage (S3 storage) | aldrin's Garage: cluster health, disk, S3 requests/errors/duration, resync and GC queues |
| VictoriaMetrics & VictoriaLogs | Ingest rate, disk usage, query duration, active series |
| zorlock (Mac mini) | mactop: thermal state, CPU/GPU, power, temperatures, memory, fan; Ollama requests, speed, model load times |

**Expected vs. known peers (NetBird):** "expected" is computed by OpenTofu from the policies with the group membership at the last `just netbird-apply` (example: aldrin 6, grammi 8, cuckoosegg 4). "known" is what the management server really distributes. A device that joins later raises known at once, expected only after the next apply + deploy of grammi – on purpose, so a new peer is visible. The model ignores posture checks; see the header of `expected-peers.tf`.

**Log level:** Vector turns journald's `PRIORITY` into the `level` field. Python services log to stderr, so journald files every line as an error. Lines in the format `<date> <time> INFO|WARNING|ERROR …` therefore take their level from the text, minus the colour codes (`modules/log-shipping.nix`).

**Grafana pitfall:** state timelines with `mergeValues` and colour mode "thresholds" turn numbers into threshold buckets ("1+", "< 1") before value mappings are applied. Use colour mode "fixed" and put text and colour into the mappings.

### Alerting

**vmalert** on grammi evaluates rules, one instance against VictoriaMetrics, one against VictoriaLogs. **Alertmanager** groups, mutes and repeats. **Home Assistant** turns each group into a push notification on the iPhone and a notification in HA's web UI. Both disappear again once the alert resolves. Everything listens on `127.0.0.1` only. The single way out is the webhook to HA over the mesh (policy `alerting-home-assistant`, grammi → HA:8123 only). Alertmanager's web UI (alerts, silences) is at `alertmanager.homelab.example` or `alerts.homelab.example`, behind the reverse proxy with SSO, `homelab_admins` only. Code: `hosts/grammi/alerting.nix`, the rules in `hosts/grammi/alerting/`.

| Alert | Based on | Fires when |
| --- | --- | --- |
| UnitFailed | journal: systemd's "unit failed" (`MESSAGE_ID d9b373ed…`) per host and unit in 30 min (failures in the mute window: 3 h), plus `node_systemd_unit_state{state="failed"}` for 10 min | one failure is enough, the message gives the count |
| MacosUpdatePending, MacosUpdateCheckStale | `macos_updates_pending`, `macos_updates_last_check_timestamp_seconds` | macOS update pending for over a week, daily check without success for 3 days (zorlock); installed by hand |
| NixosUpgradeStale | `nixlab_nixos_upgrade_last_success_seconds` | no success for 26 h, except under a deploy hold |
| RebootPending | `nixlab_reboot_pending` | pending for 26 h, except under a deploy hold |
| RebootOverdue | `node_boot_time_seconds` | no reboot for 10 days, except under a deploy hold |
| BackupRunFailed, BackupNotVerified, BackupMetricMissing | `nixlab_backup_last_run_failed`, `nixlab_backup_verified_timestamp_seconds` | last run not verified, last verified run older than 26 h (0 = never), metric gone |
| BackupRunSlow | `nixlab_backup_last_run_duration_seconds{phase="backup"}` | last run's `restic backup` more than twice its 7-day median and over 15 minutes |
| BackupBucketNoNewObject, HealthlogOffhostIncomplete | `nixlab_s3_last_new_object_timestamp_seconds`, `nixlab_s3_new_objects_24h` | aldrin's view: nothing new in the bucket for 26 h; HealthLog fewer than 4 objects in 24 h |
| StateMetricsStale, HealthLogSyncStale | `nixlab_state_metrics_last_success_timestamp_seconds`, `healthlog_healthkit_last_sync_timestamp_seconds` | a state metrics job without success for three intervals (schema change, lost GRANT); no HealthKit sync for 48 h |
| ResticBackupStale, ResticCheckFailed | `restic_backup_timestamp`, `restic_check_success` | newest snapshot older than 26 h, check failed |
| BtrbkSnapshotStale | `btrbk_last_snapshot_timestamp_seconds` | older than 26 h |
| TextfileWriterStale | `node_textfile_mtime_seconds`, `nixlab_textfile_writer_interval_seconds` | no file of a textfile writer written for three of its intervals (at least 5 min, for 10 min): its timer is stopped or its runs fail; a stopped timer leaves the unit inactive, not failed, and the file at its last value, so `UnitFailed` stays silent. Only writers with a periodic timer are checked (the interval comes from the module, see below), not event-driven ones (`netbird-expected-peers`, `fwupd`), the `v64` writers or the root jobs |
| CertExpiring | `ssl_certificate_expiry_seconds`, only `/var/lib/acme/<domain>/cert.pem` | less than 21 days |
| DiskFull | `node_filesystem_*` | above 85 % for 15 min |
| BtrfsDeviceErrors | `node_btrfs_device_errors_total` | any btrfs device counter (corruption, read, write, flush, generation) above 0 for 5 min; the counter is stored in the filesystem, so the alert stays until it is reset with `btrfs device stats -z <mount>` after the cause is looked into (#276) |
| SmartHealthFailed, SmartCriticalWarning | `smartctl_device_smart_status`, `smartctl_device_critical_warning` | the drive's overall SMART verdict fails; an NVMe sets critical warning bits (each for 15 min) |
| SmartMediaErrorsRising, SmartAtaErrorsRising | `smartctl_device_media_errors`, `smartctl_device_attribute` (raw: reallocated, uncorrectable, pending, reserved blocks used, program/erase fail) | the counter rose within a day; fires on the rise only, never on the stored value (old damage such as tummi's 980 PRO stays silent, #276), and clears a day later |
| SmartSpareLow, SmartWearHigh | `smartctl_device_available_spare`, `…_available_spare_threshold`, `smartctl_device_percentage_used` | NVMe spare dropped within 7 days or is at most twice the drive's threshold; wear at 80 % or more (each for 1 h) |
| SmartLinkErrorsRising | `smartctl_device_attribute` (raw `UDMA_CRC_Error_Count`/`CRC_Error_Count`) | new SATA CRC errors within 7 days: cable or connector, not the flash (#803) |
| SmartAttributeAtThreshold, SmartSelfTestFailed | `smartctl_device_attribute` (value/thresh), `smart_selftest_last_passed` | a SATA attribute at or below the vendor threshold; the newest self-test of a type failed or was aborted (each for 15 min) |
| HostGone, TargetDown | `up` | host sent within the last 24 h, but not now; exporter down for 15 min |
| TargetFlapping | `up` | exporter dropped out at least 3 times within an hour; stays up 15 min after |
| PublicServiceDown, PublicProbeMissing | `probe_success` (blackbox exporter, [`modules/public-probes.nix`](modules/public-probes.nix)), `nixlab_public_probe_expected` | A public endpoint has not answered as expected over IPv4 or IPv6 for 5 min (status and body per endpoint in [`modules/public-probes-targets.nix`](modules/public-probes-targets.nix)); a probe the inventory expects has had no result for 15 min, e.g. because the exporter stopped |
| ServedCertExpiring | `probe_ssl_earliest_cert_expiry` | The certificate actually served expires in less than 14 days; renewal happens at 30, so the renewal did not reach the listener (CertExpiring only reads the file) |
| NetbirdGroupSyncStale | `nixlab_netbird_group_sync_last_success_seconds` | no clean run for 1 h |
| SyncCredentialExpiring | `nixlab_netbird_group_sync_credential_expiry_seconds` | the group sync's token or key expires in less than 30 days |
| PersonNotManaged | `nixlab_netbird_group_sync_unmanaged_person` | Pocket ID user in `homelab`/`homelab_admins` who is not in `people.tf`, for 1 h |
| NetbirdGeoliteMissing | `nixlab_netbird_geolite_files` | no GeoLite file of a kind on disk for 15 min: netbird-server's next start needs `pkgs.netbird.io` |
| NetbirdGeoliteBehind | `nixlab_netbird_geolite_{upstream,local}_date_seconds` | upstream's file more than 60 days newer than the one on disk |
| NetbirdGeoliteUpstreamUnreachable | `nixlab_netbird_geolite_upstream_reachable` | the daily check got no answer for 7 days |
| MqttConnectionFlood | `nixlab_mqtt_ratelimit_packets_total` | the rate limit on the public MQTT port 8883 on grammi dropped more than 50 new-connection packets in 15 min: password guessing or a device stuck reconnecting (nixlab#309) |
| RemoteUplinkDown, RemoteSiteUnreachable | `nixlab_remote_uplink_connected` | one uplink of the remote site disconnected for 30 min; none for 10 min |
| RemoteUplinkFlapping | `nixlab_remote_uplink_connected_since_seconds` | an uplink started at least 4 new sessions within 30 min; stays up 15 min after |
| ModemRxPowerOutOfSpec, ModemTxPowerOutOfSpec | `modem_pon_rx_power_dbm`, `modem_pon_tx_power_dbm` | Rx outside -27 to -8 dBm, Tx outside +0.5 to +5 dBm, 5 min each (ITU-T G.984.2, table A.1, class B+; whether the Telekom line is B+ is not confirmed) |
| ModemRxPowerDropped, ModemBipErrors, ModemUnreachable | `modem_pon_rx_power_dbm`, `modem_pon_rx_bip_crc_total`, `modem_scrape_success` | Rx 3 dB below the 7-day average for 1 h; BIP/CRC rising for 15 min; modem not answering for 10 min (all three thresholds our own choice) |
| ModemHardwareFault | `modem_hardware_ok` | the modem reports a hardware fault for 5 min |
| GruffiFanNotTurning, GruffiTooHot | `node_hwmon_temp_celsius`, `node_hwmon_fan_rpm` | CPU above 65 °C and the fan at 0 RPM for 5 min; CPU above 90 °C for 10 min |
| GruffiWifiMissing | `up`, `node_network_info` | gruffi answers, but no AP interface is `up` for 5 min: the Wi-Fi module may be missing (nixlab#93). A deliberate `wifi down` fires this too |
| MatterReportsRejected, MatterDevicesUnavailable | `gruffi_fw4_rule_packets_total`, `homeassistant_sensor_state` | gruffi rejected at least one Matter report to HA within the last 30 min, for 5 min - a single report is enough, and the alert stays until the 30 min are over (counted rules `r_matter_reject_*`); a Matter device is unavailable in HA for 30 min |
| LinkSpeedDropped | `node_network_speed_bytes` | an Ethernet link negotiates less than within the last 7 days, for 30 min |
| AddressNotInInventory, MacNotInInventory | `node_network_address_info`, `node_network_info` | an interface with an address or MAC in the inventory reports a different one, for 30 min |
| VersionCheckCriticalUpdate | journal: the "critical update" lines of the version check on zorlock (`hosts/zorlock/version-check.nix`) | a core service (`criticality: core` in `inventory.json`) has an upstream release no report has covered yet; held back until 07:00, stays up for 12 h; the assessment is in that night's `claude.md` (`just version-check-fetch`) |
| PinnedPackageNewerRelease | `nixlab_pinned_newer_release_age_seconds` (`modules/pinned-releases.nix`, every 6 h) | a pinned package has had a newer upstream release for 7 days: the packages of the single-service nixpkgs pins (netbird, mealie, opencloud, immich, karakeep, readeck), the container pins (`container-*`) and the OpenTofu providers (`tofu-*`) |
| PinnedPackageAdvisory | `nixlab_pinned_security_advisory` (`modules/pinned-releases.nix`, writer `pinned-advisories`, once a day) | a published GitHub security advisory of a pinned package's project lists the running version as affected, one alert per package and severity with the count; `match="unparsed"` is a range that was not understood and counts as affected; acknowledged advisories (`services.pinnedReleases.acknowledgedAdvisories`, with the reason) are left out. Not covered: Codeberg/Forgejo projects (readeck), projects without GitHub advisories, CVEs without a GHSA id (nixlab#649) |
| PinnedAdvisoryCheckFailing | `nixlab_pinned_advisory_check_success` | the advisories of a package could not be checked in two daily runs in a row (the repository does not answer after three tries a minute apart, or the running version is not a version number): no advisory then means nothing for it; clears with the next run that works. Panels *Pinned packages: security advisories* and *advisory check* |
| PinnedPackageBranchNewer | `nixlab_pinned_branch_newer_version_age_seconds` (`modules/pinned-releases.nix`, every 6 h) | the stable branch Pocket ID follows has had a newer version than the running one for 7 days |
| FlakeInputNewerTag | `nixlab_flake_input_newer_tag_age_seconds` (`modules/flake-input-tags.nix` on ursalia, every 6 h) | a flake input pinned by tag (own flakes, lanzaboote) has had a newer tag for 7 days |
| FlakeInputBehind | `nixlab_flake_input_behind_seconds` (`modules/flake-input-lag.nix` on ursalia, daily) | a flake input locked to a branch and bumped by hand is 14 days old while its branch has moved on |
| CrowdsecCacheFull | journal: the "crowdsec cache) is full" lines of the Lua bouncer (`modules/waf.nix`) | a new decision evicted a valid one from `lua_shared_dict crowdsec_cache`, so bans may be missing; stays up for 6 h |
| Watchdog | `vector(1)` | always, as heartbeat |

**GitHub rate limit:** The writers behind PinnedPackageNewerRelease, PinnedPackageBranchNewer, PinnedPackageAdvisory, FlakeInputNewerTag and FlakeInputBehind ask the GitHub API, which allows 60 unauthenticated requests an hour per address, shared with everything else on that address (`modules/github-api.nix`). They run on calendar slots of their own (pinned-releases 00/06/12/18 h, flake-input-tags 03/09/15/21 h, pinned-advisories 07:30 on every host with packages, one request per package and run, flake-input-lag 10:30, each up to 30 min later) and never on a switch: until 2026-11-29 every `switch-to-configuration` started all three at once, they ran into the limit and the failed units made the switch exit 4. A rate-limited run now counts as success and leaves the previous metrics file, so its age shows in *Textfile writer freshness* and TextfileWriterStale fires once the limit outlasts three intervals; `journalctl -u <writer>` names the reset time. `nixlab_github_api_ratelimit_remaining{writer}` (panel *GitHub API: requests left after the last run*) shows how tight the budget is. With `services.githubApi.tokenFile` the limit is 5000 an hour.

**Thread/Matter:** On 2026-11-14 gruffi had been dropping every motion and door report of the Thread sensors for days, because HA sent from a DHCPv6 address the Matter rules did not know (nixlab#46); HA saw the devices as available all along. So two reject rules at the end of the forward rules of `iot` and `private` count what no Matter rule lets through: `nft-counters` (root) writes the counters of the rules with `(counted)` in their name to `/tmp/fw4-rules` every 30 s, the collector `fw4_rules` in the exporter's jail reads them. A device outage (mesh, border router) only HA sees: grammi fetches `/api/prometheus` over the mesh (`hosts/grammi/ha-metrics.nix`), HA's `prometheus:` filter (`packages/nixlab_metrics.yaml`) exports the template sensor `sensor.matter_gerate_nicht_erreichbar` for this, besides the heating and room climate values below. A device is excluded in HA with the label "Kein Matter-Alarm" (`kein_matter_alarm`), no deploy needed; since 2026-11-14 the two Wi-Fi Shellys (Flood, Presence) and the Esstisch bulb carry it. The label alone does not re-render the sensor: run `homeassistant.update_entity` on `sensor.matter_gerate_nicht_erreichbar` afterwards, or it waits for the next state change of any Matter entity. Its token is put from the clipboard into `hosts/grammi/ha-metrics.yaml` by `just ha-metrics-token`.

**Heating and room climate:** The same scrape carries the heating (nixlab#253): the six HmIP heating groups `climate.*_heizungssteuerung` (actual, setpoint, `hvac_action`, preset), the valve opening `sensor.*_heizkorperthermostat_level`, the `mold_indicator` helpers `sensor.*_schimmelrisiko`, the window handles `binary_sensor.*_fensterzustand`, outdoor temperature and humidity, and the mode helpers. Room climate comes only from HA sensor groups, one per area and quantity, named `sensor.<room>_<temperatur|luftfeuchtigkeit|co2|tvoc|pm25>`; since 2026-11-23 every area except `Office` has all five, empty ones wait for members. The filter takes them by glob, and `exclude_entities` drops single sensors whose ids happen to end the same way (Awair, Luftreiniger, printer): HA checks `include_entities`, then `exclude_entities`, then the globs, so an exclude glob would not beat an include glob. A new group is exported without a change; a new device with such an id is exported until it is added to `exclude_entities`. On purpose this includes the DWD station 10430 Bad Lippspringe (`dwd_weather`, `sensor.bad_lippspringe_temperatur`, `..._relative_luftfeuchtigkeit`, enabled 2026-11-23): the outdoor values next to the carport sensor, which was unavailable 45 % of the time between 2026-11-12 and 2026-11-23; the dashboard keeps the station out of the room panels. The groups `sensor.aussentemperatur` and `sensor.aussenluftfeuchtigkeit` are `first_available` with `ignore_non_numeric` (carport first, station second), so the `mold_indicator` helpers keep working while the carport sensor is away; `ignore_non_numeric` is required, without it one unavailable member makes the group unknown. The exporter skips `input_select` states, so template sensors `sensor.*_index` carry the option index of `input_select.heizung_abwesenheitsstufe` (0 zuhause … 3 verreist) and `input_select.arbeitsort_heute_*` (0 Homeoffice, 1 Büro); reordering the options shifts the index and the dashboard's value mappings. A filter change needs a HA restart (`prometheus` has no reload), and after a restart the groups stay unavailable for a few minutes until the HmIP and Awair integrations are up. Dashboard: "Heating & room climate" (`dashboards/heating.json`); "heating share" is the time share with `hvac_action=heating`, a valve demand, not energy - there is no gas or heat meter.

**Link speed:** LinkSpeedDropped compares a link with its own past, not with `speed` in `inventory.json`: that is what one end can do, a link gets the slower of both ends (tummi's 2.5G port behind the Beryl's 1G). After a deliberate move to a slower port, silence it; it resolves once the faster week has passed. Wi-Fi and unplugged ports report no speed. Only ports with a `speed` in the inventory count: veths, taps and bridges report made-up speeds, and a bridge follows its ports. Negotiated and inventory capability side by side: table "Links: negotiated vs. capability" in the Hosts Overview, fed by `nixlab_inventory_link_speed_bytes` (vmalert group `nixlab-inventory`, one constant series per interface with a `speed`).

**Addresses:** node_exporter reports the IPs per interface (`--collector.netdev.address-info`) and, on Linux, the MAC. On zorlock `mac-metrics` writes the MAC to a text file under the same name `node_network_info`, because the netclass collector is missing there. The alerts compare only what a host reports, and only interfaces with an address or MAC in the inventory: an unplugged port with a reservation stays quiet, as do DHCP interfaces and podman bridges. The reference values are `nixlab_inventory_address` and `nixlab_inventory_mac` (vmalert group `nixlab-inventory`). The fix is either the network or `inventory.json`. MacNotInInventory adds to its message when the MAC is locally administered and the interface has no `macLocal`, which most likely means a private address. The bit alone does not say that: provider VMs like zummi have it for good.

**Why the journal:** the next switch clears a unit's failed state. `systemctl --failed` and any single query show nothing afterwards. The crash loops of paperless-secret-key (October 2026, ~33 000 failed starts) and grist-core (~22 000 a day) never showed up as "failed", but every start left systemd's message in the journal.

**Flapping (#170):** HostGone, TargetDown and the Remote alerts need a `for` of 10 to 30 min and never see short drops that repeat. TargetFlapping and RemoteUplinkFlapping count changes in a window instead and stay up for 15 min after the last one. The idea and the reference values (3 changes in 15 min, 15 min calm) come from Node64 by Dennis Schröder (Apache-2.0, [scheduler.go at 68b0c62](https://github.com/ipv64net/node64/blob/68b0c62fe986b490168e5ea9bc990d71f72022cc/internal/scheduler/scheduler.go)); no code is adopted. The thresholds are calibrated on our own history up to 2026-11-15: uplink1 of the remote site gets 2–3 new sessions within two minutes every night around 03:03 (#145), so 3 in 15 min would fire every night; 4 in 30 min never did. RemoteUplinkFlapping counts session starts, not `connected`: a reconnect faster than the 30 s timer leaves `connected` at 1. TargetFlapping wants three drops in an hour; in two weeks that would have fired twice, both during work on the network. What happens in which failure: [Failure modes](#failure-modes).

**Quiet:** between 04:00 and 06:00 (nightly upgrade and reboot window) everything but the Watchdog is muted. Whatever still fires at 06:00 is sent then. Hence a 3 h window for failures between 04:00 and 06:00, 30 min otherwise, so that a fixed unit clears its notification soon. Grouped by alert and host, repeated every 12 h. HostGone suppresses the other alerts of the same host.

**Dead man's switch:** the Watchdog reaches HA every 5 min and restarts the timer `timer.nixlab_alerting_heartbeat` (20 min) there. If it runs out, the HA automation "nixlab Alerting stumm" reports that grammi, vmalert, Alertmanager or the path to HA is down. Without internet at home nothing arrives. Alertmanager keeps retrying, and an alert that still fires then arrives afterwards.

**Dead man's switch outside the lab (#169):** since HA itself is at home, three heartbeats also go to healthchecks.io, which reports on its own channels (email and push, not through HA) as soon as one stops: the Watchdog through a second Alertmanager route; a ping from grammi every 5 min while all probes of Pocket ID succeed (it asks the blackbox exporter directly, not VictoriaMetrics); and HA's own automation. `just healthchecks-ping-url watchdog|probe` sets the ping URLs (sops, `hosts/grammi/healthchecks-*.yaml`); without those files the heartbeats stay off. The checks' grace time covers the 04:00-06:00 reboot window, so an outage there is reported only after it.

**In HA:** automation "nixlab Alertmanager" (webhook, one run per group; tag `nixlab-<alert>-<host>`, so that the resolve removes the push and the web UI notification again), "nixlab Alerting stumm" and the timer. The push goes through the legacy service `notify.mobile_app_…`, because `notify.send_message` takes no `data.tag`. The webhook ID is the only secret: `just alerting-webhook-key` puts a new one on the clipboard (for the automation's trigger) and the URL into `hosts/grammi/alerting.yaml`. Deploy grammi afterwards. "gruffi: Shelly-Leiste nicht erreichbar" sends a push when the strip's switch is `unavailable` for 5 min, and an all-clear; it does not need grammi, but it does need the internet through gruffi (nixlab#191).

**Testing:** send a synthetic alert straight to Alertmanager: `ssh root@grammi.peer.homelab.example amtool --alertmanager.url=http://127.0.0.1:9093 alert add alertname=Test host=test --annotation=summary=Test`. It goes away by itself after 5 min. End to end: `systemd-run --unit=alerting-selftest false` on a host, UnitFailed arrives within about 5 min; the resolve follows once the failure drops out of the 30 min window.

### When a backup counts as successful

Not when the unit reports `success`: the nightly switch resets failed units, and restic also exits 0 with a missing path. For the restic jobs on ursalia, tummi, grammi, zummi, aldrin and zorlock only what [`modules/restic-verified.nix`](https://github.com/tioan/nixos-restic-verified/blob/main/modules/restic-verified.nix) confirms counts:

- **Before:** every path holds data, and the inputs (dumps, the Paperless export) succeeded within 26 h. If not, the backup is stored anyway, but its snapshot gets the tag `unverified`.
- **After:** the snapshot is read back from the repository: it exists, it is from this run, its size is plausible, the required paths are in it, `restic check` passes (Sundays with 5% of the data, 1% for the `data` jobs). If one of these fails, this run's snapshot is tagged `unverified` afterwards, in jobs that prune (not on BorgBase, which is append-only). Until the tag is confirmed, no forget runs.
- **Only then** does `nixlab_backup_verified_timestamp_seconds` move and `forget --prune` run. Otherwise `nixlab_backup_last_run_failed` stays at 1, across switches too, until a run is verified.
- **Forget:** the job's keep policy applies per host, across changes of the path list, and to snapshots without a tag only, so `unverified` ones never take a verified snapshot's daily or weekly slot. Instead, the first verified run after they are older than `keepUnverifiedDays` (default 14 days) forgets them; while runs keep failing, nothing is forgotten.
- **Duration:** every run, failed ones too, writes `nixlab_backup_last_run_duration_seconds{backup,phase}` for the phases it reached: `backup`, `verify` (read-back and `restic check`), `forget` (forget and prune); a run stopped mid-phase lists that phase up to the stop, prepare steps are not included (v0.2.0, #536). The Hosts Overview shows 30 days of it, `BackupRunSlow` the outliers of the backup phase.

The restic modules live in the public flake [nixos-restic-verified](https://github.com/tioan/nixos-restic-verified), pinned by tag in `flake.nix` and bumped with `just bump restic-verified <tag>`; a newer tag shows in the version check's flake inputs and, after a week, as `FlakeInputNewerTag` ([`modules/flake-input-tags.nix`](modules/flake-input-tags.nix) on ursalia). The jobs to Garage are declared with [`modules/restic-s3.nix`](https://github.com/tioan/nixos-restic-verified/blob/main/modules/restic-s3.nix) (`services.resticS3.jobs.<name>`: bucket, paths, snapshots, time, keep policy; the restic exporter for one job per host), with the lab's values - Garage endpoint, region, per-host secret names, textfile directory - from [`modules/restic-lab.nix`](modules/restic-lab.nix); BorgBase on ursalia is a plain restic job. On the Mac (zorlock) [`modules/darwin/restic-s3.nix`](https://github.com/tioan/nixos-restic-verified/blob/main/modules/darwin/restic-s3.nix) runs the same `restic-verified.sh` from a launchd job, with the same metrics and the same defaults (`modules/restic-policy.nix`); there is no retry and no exporter, a failed night shows up as `BackupRunFailed`/`BackupNotVerified` and the next night runs again (`checks.<system>.restic-verified-darwin`). Unverified jobs start again at 05:15 and 07:15. When restoring, use the ID from `nixlab_backup_verified_snapshot_info` rather than `latest`, because the newest snapshot may be `unverified`. `just test-vm restic-verified` exercises this with forced failures. The exporter reads the repository with a key of its own that may only read the bucket (`exporter.ownKey`, keys in `terraform/garage/restic-exporter.tf`, into sops with `just restic-exporter-secrets`): its restic calls all run with `--no-lock`, `restic check` included, so a taken-over exporter can read the backups but not delete them. `just test-vm restic-exporter-readonly` shows both against a real Garage.

The `data` jobs on tummi and ursalia ([`modules/restic-data.nix`](modules/restic-data.nix)) back up the whole `/data` disk and have no restic exporter, so the Hosts Overview shows them only in the panel of verified backup ages. Their size check is minimal: on a box for sorting files, a large deletion is normal. A first run takes days over the home line; until it ends, `BackupNotVerified` and `BackupBucketNoNewObject` fire for that job.

## Failure modes

What actually happens when a part of the lab fails: who notices and how fast, the way the alert takes, what stops working, and how it comes back. Rows describe the configuration as it is, not as it should be. Where nothing has been rehearsed, the row says "not tested". The idea of such a matrix comes from Node64 by Dennis Schröder (Apache-2.0, [AUSFALLVERHALTEN.md at 68b0c62](https://github.com/ipv64net/node64/blob/68b0c62fe986b490168e5ea9bc990d71f72022cc/docs/AUSFALLVERHALTEN.md)); only the idea is adopted (#170).

### How alerts travel

vmalert and Alertmanager on **grammi** → webhook over the **NetBird mesh** → **Home Assistant** at home → push to the iPhone. Every link in that chain is also a row below. Times add up: a rule's `for`, then Alertmanager's `group_wait` of 1 min. Between 04:00 and 06:00 everything but the Watchdog is muted and arrives at 06:00 if it still fires. HostGone suppresses the other alerts of the same host. Details: [Monitoring](#alerting).

Two independent ways notice when that chain itself breaks:

- **HA's timer** (`timer.nixlab_alerting_heartbeat`, 20 min), restarted by the Watchdog every 5 min. Covers grammi, vmalert, Alertmanager and the mesh path to HA.
- **healthchecks.io** (#169), outside the lab, with its own email and push: the Watchdog, grammi's ping while Pocket ID's probes pass, and HA's own ping. Covers what the timer cannot: HA itself, and the home connection.

### Matrix

| Case | Who notices, how fast | Alert path | Effect | Recovery | Last tested |
| --- | --- | --- | --- | --- | --- |
| **grammi down** | HA timer after ≤ 20 min ("nixlab Alerting stumm"); healthchecks.io (Watchdog and probe ping stop, after its grace time) | HA push; healthchecks.io email/push | No alerting, no Grafana/metrics/logs view; NetBird management, Traefik, the NetBird proxy (mesh services on the internet) and the group sync are down. Existing tunnels keep working, new peers and logins fail. Metrics and logs queue on the hosts (vmagent disk queue, Vector backpressure) | Restore from restic onto a new machine, `docs/site/*/how-to/restore-test.md`. Hardware watchdog resets a hung kernel or PID 1 (30 s, VM) | Restore 2026-11-02, RTO 38 s once a machine exists. Outage of the alert path itself: not tested |
| **Home Assistant down** | healthchecks.io (HA's ping stops) | healthchecks.io only – the push path is HA itself | No push for any alert; Alertmanager keeps retrying and delivers what still fires once HA is back. Home automation stops | HA OS backups (daily, Nabu Casa) | not tested |
| **Home internet or gruffi down** | healthchecks.io (HA's ping stops); grammi raises HostGone for the home hosts, but cannot deliver it | healthchecks.io only | Everything at home is unreachable from outside: ursalia, tummi, zorlock, HA. The push path is gone, alerts arrive afterwards. Public services on aldrin and zummi stay up | On site: power-cycle gruffi; the strip's button if it has no Wi-Fi. The power watchdog on ursalia is a **dry run** and does not switch (nixlab#177). First boot after power loss: PPPoE needs 1–2 × 35 s | not tested; gruffi Wi-Fi recovered by a power cut on 2026-11-06 (incident) |
| **gruffi up, Wi-Fi module missing** | GruffiWifiMissing after 5 min; HA push when the strip is out of reach for 5 min | grammi → HA, and HA alone | No Wi-Fi at home; the strip is unreachable, so no remote cold boot | On site: save `dmesg`, 30 s without power, or plug in ap-og (nixlab#93) | incident 2026-11-02 to -06 |
| **NetBird mesh broken** (management or path grammi → HA) | HA timer after ≤ 20 min; healthchecks.io only if grammi's ping also fails | HA push (from HA's own timer) | Alerts do not reach HA. No dedicated alert for the management server; TargetDown/HostGone see it only indirectly | admin jump to the host's own mesh address (`modules/ssh.nix`), provider console with the root password | rehearsed 2026-11-15 |
| **zummi down** | healthchecks.io (grammi's ping stops with Pocket ID); HostGone after 10 min | healthchecks.io; HA push | Pocket ID down: no new login anywhere (services, NetBird). Probes of aldrin stop (PublicProbeMissing) | Restore, RTO 48 s once a machine exists; softdog resets a hung kernel | Restore 2026-11-02; softdog reset 2026-11-03 (login down ~9 min) |
| **aldrin down** | PublicServiceDown from zummi after 5 min; HostGone after 10 min | HA push | Garage S3 (restic target of every host, nix cache), OpenCloud, shortener, gw-remote and the remote site, an exit node. Backups fail to upload until it is back. The nightly upgrades notice it before the rebuild and run without the lab cache: they build what only it holds, without waiting for lookups (nixlab#460) | Provider console; aldrin has no provider backup, btrbk is local (nixlab#22) | not tested |
| **ursalia down** | HostGone after 10 min (for gruffi's metrics too, scraped from ursalia) | HA push | paperless, Immich, HealthLog, docs, AdGuard (mesh clients fall back to their own DNS, the LAN has none), the nightly prebuild and flake.lock update, the gruffi power watchdog | Hardware watchdog (60 s) for a hung kernel; otherwise on site | AdGuard fallback 2026-11-01; watchdog resets 2026-11-02/03 (incident, not a test) |
| **tummi down** | HostGone after 10 min | HA push | Samba share "Daten" and its restic job | On site | not tested |
| **One Remote uplink down** | RemoteUplinkDown after 30 min | HA push | Traffic moves to the other uplink after ~20 s (`keepalive 2 10`); no failover left | Usually by itself; uplink1 drops every night 22:53–03:03 (#145) | failover 2026-11-02 |
| **Both Remote uplinks down** | RemoteSiteUnreachable after 10 min | HA push | The remote site is unreachable | At the site (ER7206) | isolation test 2026-11-02; total outage not tested |
| **Remote uplink flapping** | RemoteUplinkFlapping at 4 new sessions in 30 min, stays 15 min after | HA push | Repeated short drops of a few seconds each | Look at the provider line or the ER7206 | backtest against 2026-11-02 to -15: never fired |
| **Exporter down / flapping** | TargetDown after 15 min; TargetFlapping at 3 drops in an hour | HA push | Missing metrics for that exporter; the service itself may be fine | Restart the exporter or the scrape | backtest: TargetFlapping would have fired twice in two weeks, both during network work |
| **Host stops sending** | HostGone after 10 min | HA push | All metrics of the host; other alerts of the host are suppressed | Depends on the host, see its row | not tested |
| **Kernel or PID 1 hangs** | nobody: the hardware watchdog resets the host (60 s NUCs, 30 s VMs, softdog on zummi) | – then HostGone if it does not come back | Short outage, reboot | Automatic; HardwareWatchdogInactive if systemd does not hold the device | zummi 2026-11-03; `kill -SEGV 1` procedure not run |
| **Unit fails** | UnitFailed within ~5 min (journal), also between switches | HA push | That service | Fix and deploy; the alert clears once the failure leaves the 30-min window | selftest procedure exists, date not recorded |
| **Nightly upgrade fails** | NixosUpgradeStale after 26 h (not under a deploy hold) | HA push | Host stays on the old generation; a broken boot takes the host down at 04:00 | Provider console or on site; rollback to the previous generation | not tested |
| **Backup fails** | BackupRunFailed after 5 min, BackupNotVerified after 26 h, BackupBucketNoNewObject (aldrin's view) | HA push (after 06:00 if at night) | No new verified snapshot | restic-verified retries at 05:15 and 07:15 | `just test-vm restic-verified`, date not recorded |
| **Disk full** | DiskFull above 85 % for 15 min | HA push | Depends on the mount | Free space | not tested |
| **Certificate not renewed** | CertExpiring below 21 days (file), ServedCertExpiring below 14 days (served) | HA push | Nothing yet – renewal starts at 30 days | Check ACME/deSEC; reload the listener | not tested |
| **Matter reports dropped** | MatterReportsRejected 5 min after a single rejected report (it stays 30 min); MatterDevicesUnavailable after 30 min | HA push (via HA, so not if HA is down) | Motion and door reports do not reach HA | Fix the address in gruffi's Matter rules (nixlab#46) | incident 2026-11-14 |

### Gaps

- Home Assistant and the home connection are covered only by healthchecks.io. Its grace time is set there, not in this repository.
- None of the alert path rows (grammi, HA, mesh, internet) has been rehearsed end to end.
- The gruffi power watchdog does not switch yet; going live needs a week of dry run and a rehearsal (nixlab#177).
- There is no alert of its own for the NetBird management server.

## Web application firewall

On every host CrowdSec reads the nginx and Traefik access logs and bans addresses that stand out (`modules/crowdsec.nix`). That happens after the fact: the one request carrying an exploit has already reached the service. The WAF (`modules/waf.nix`, since 2026-10-25) checks each request before the proxy passes it on – with CrowdSec's AppSec component, so the same engine, the same alerts and the same bans. Since #4 (2026-11-16) it runs on every host that has a public front door (nginx on zummi and aldrin, Traefik on grammi) and, for the NetBird proxy's listeners with public paths, on ursalia.

### Layout

| Part | What it does |
| --- | --- |
| AppSec (part of CrowdSec) | evaluates the rules on `127.0.0.1:7422`, raises alerts |
| nginx: OpenResty + Lua bouncer (`pkgs/crowdsec-lua-bouncer.nix`) | zummi, aldrin, ursalia: sends each request of the listed vhosts to AppSec in the access phase and acts on the answer; OpenResty replaces nginx (same NixOS module, Lua built in) |
| Traefik: CrowdSec plugin (`pkgs/crowdsec-traefik-plugin.nix`) | grammi: middleware `waf` on the routers that list it, loaded as a local plugin |
| Firewall bouncer | enforces bans in nftables as before, on every port |

`modules/waf.nix` holds no lab values; the host says which names go through it and how. Its neutral defaults: the own rules under the namespace `local` (`ruleNamespace`), each switchable (`ownRules.noServerSideScripts.enable`, `ownRules.foreignStackProbing.enable`), metric names without prefix (`metricPrefix`), and the two packages built from `pkgs/` next to it. `modules/waf-lab.nix` adds the lab's part: namespace `homelab` and prefix `nixlab_` (so rule names, exclusions, alerts and dashboards stay as they were), the packages through the flake's overlay (reachable by `hotfix`), the bouncer key from `hosts/<host>/waf.yaml` (sops) and the metric for "AppSec answers". Prepared for a public flake in #327 (item 9).

### Rules

| Rules | Phase | Effect (block) |
| --- | --- | --- |
| `crowdsecurity/appsec-virtual-patching` – about 200 rules for known CVEs | in-band | 403 |
| `crowdsecurity/appsec-generic-rules` – `.env`, `.git`, SSTI, … | in-band | 403 |
| `homelab/no-server-side-scripts` – `.php`, `.asp(x)`, `.jsp`, `.cgi`, `/cgi-bin/` | in-band | 403 |
| `homelab/foreign-stack-probing` – `/wp-admin`, `/phpmyadmin`, `/actuator`, `/owa`, `.aws`, `.ssh`, … | in-band | 403 |
| Method allowlist per name (`allowedMethods`) | in-band | 403 |
| `crowdsecurity/appsec-crs` – OWASP Core Rule Set | out-of-band | no block; ban when the bucket overflows (capacity 5, one token leaks every 30 s) |

The IP is banned once two *different* in-band rules hit within 60 s (`crowdsecurity/appsec-vpatch`). The two own rules are the coarse net under the CVE rules: no public service here runs PHP, ASP, JSP or CGI.

### Modes, per name

`services.waf.mode` is the default, `services.waf.hosts."<name>".mode` overrides it:

- **`block`**: in-band matches get a 403, matches feed the ban scenarios.
- **`detect`**: in-band matches are answered with "allow" and their events are cancelled – nothing is blocked, no ban scenario sees them; the alerts stay (`cscli alerts list`). Every new name starts here for a week.

The log-based HTTP scenarios from `modules/crowdsec.nix` do not depend on the mode.

Which name a request counts as: on nginx the server block that serves it (its `server_name`), for the mode, the exceptions and the counters alike. nginx picks that block ignoring case, a trailing dot and the port, and keeps the TLS server name's block for a Host it does not know (an IP, a made-up name); the module hands AppSec that block's name rather than the Host header as sent. Until #788 AppSec compared the raw header, so such requests to a name in `detect` were judged in the host's default mode – `block` on aldrin – and their 403s counted under the detect name (#4). On Traefik a router only matches its own names, so the question does not arise.

Neither WAF matches nor log scenarios ban the lab's own addresses, the mesh ranges or loopback (parser whitelist `homelab/lab-hosts` in `modules/crowdsec.nix`). Loopback matters because the firewall bouncer drops by source address on `lo` too: a ban on `127.0.0.1` would cut the host's services off from each other.

### Exceptions

All per name, under `services.waf.hosts."<name>"`:

- `exclusions = [ { rules = [ … ]; crsIds = [ … ]; paths/pathPrefixes/methods = [ … ]; } ]` – drop in-band rules (by name) or CRS rules (by ID) for the matching requests only.
- `allowedMethods = [ … ]` – any other method counts as a rule match.
- `skipInspection = [ { pathPrefixes = [ … ]; methods = [ … ]; } ]` – nginx only: the request is not sent to AppSec at all (large upload bodies; the bouncer would otherwise buffer them whole). Bans still apply.

| Name / path | Treatment | Why |
| --- | --- | --- |
| `auth.homelab.example` (Pocket ID) | block; CRS 931100 off on `/authorize` and `/api/oidc/token`; method allowlist | native OIDC clients log in with `redirect_uri=http://127.0.0.1:<port>`; three weeks without a hit on a real client |
| `mesh.homelab.example` dashboard and `/oauth2/` (NetBird) | detect for a week from 2026-11-16, then block | a wrong ban cuts everyone behind that address off the mesh |
| NetBird API, gRPC, relay | never behind the WAF | authenticated machine traffic |
| `s3.aldrin.homelab.example` (S3, `/nix-cache/`), `garage-ui`, `doku` | not behind the WAF | signed or binary bodies, or mesh only; bucket whitelist from #307 |
| `cloud.homelab.example` (OpenCloud) | block; `no-server-side-scripts` off on `/remote.php`, `/status.php`, `/ocs/`; CRS 911100 off for WebDAV methods, PUT, PATCH and DELETE, CRS 942290 off on `/graph/`; POST/PUT/PATCH bodies on `/remote.php/dav/`, `/remote.php/webdav/`, `/dav/`, `/data/` not inspected | the sync clients use ownCloud's paths and WebDAV; uploads with `proxy_request_buffering off` |
| `karakeep.homelab.example` (Karakeep's proxy listener) | block; CRS 911100 off for PUT, PATCH and DELETE under `/api/v1/` | the REST API (floccus, apps) uses them; six in one sync banned the home line (#544) |
| `short.homelab.example`, `fotos.homelab.example`, `metrics.homelab.example` (public dashboard paths only) | block | public, no login, only scanners in the detect data |
| ACME, MQTT 8883, Home Assistant app | nothing to do | DNS-01 / tls-alpn, plain TCP, and HA goes through the NetBird proxy, not through these front doors |

### Large requests

The module bounds the work AppSec does per request:

| Guard (`modules/waf.nix`) | Effect |
| --- | --- |
| `crsMaxBodySize` (32 KiB) | the out-of-band rules do not read a larger body; request line and headers are still judged, and the in-band rules still see the body |
| `alertMaxMatchedZones` (500) | a request matching more fields than this raises no alert; it is still refused (in band) or counted towards a ban. The rule metrics (`cs_appsec_rule_hits`) still show it |
| Traefik `maxHeaderBytes` 32 KiB (`hosts/grammi/traefik.nix`) | headers as large as nginx takes them by default, not Traefik's 1 MB |

The in-band rules (virtual patching and generic rules) have no body limit below AppSec's own of 10 MiB.

A body over 10 MiB is judged by its first 10 MiB (`SetBodySizeExceededAction("partial")`). AppSec's default refuses it instead, which in `block` answered every larger upload through nginx with a 403 – photos and videos on `fotos`, imports on Readeck; measured in the VM test with 11, 40 and 150 MiB. Traefik's plugin cuts what it sends at 10 MiB itself, so nothing was refused there. The price: what sits behind 10 MiB of padding is not seen.

### Home line

The home connection has a dynamic address and has been banned before: `http-crawl-non_statics` and `http-probing` caught a workstation running `tofu apply` and the first nightly prebuild. Since #444 (once deployed), CrowdSec drops the ban for those scenarios (and `homelab/http-malformed-request`) when the source is the resolved IPv4 address or in the resolved IPv6 prefix:

- gruffi keeps a dyndns name on the line's addresses (`uplinks.home.dyndnsName` in `inventory.json`; A the IPv4, AAAA gruffi's own address in the delegated prefix). The name sits in a zone of its own, `dyn.homelab.example`, delegated by DNSControl: deSEC's minimum TTL is per zone, 900 s for `homelab.example`, and the dyndns zone gets a lower one. The script `openwrt/gruffi/ddns-home.sh` runs when the line comes up and every 15 minutes; its deSEC token may write only those two records (`terraform/desec-tokens`).
- On the public hosts a postoverflow whitelist (`modules/crowdsec-dynamic-allow.nix`) resolves the name whenever a scenario overflows and drops the ban if the source is in the A address or the AAAA's prefix (`ipv6PrefixLength` from the inventory). A failed lookup means no exemption.
- The WAF still refuses bad requests from home with 403; only the ban is dropped. Brute force, CVE and WAF scenarios still ban the home line, so a compromised device at home is still caught. Not a LAPI allowlist: in CrowdSec 1.7.8 AppSec checks those too and would stop blocking the address in-band.
- Not covered: the community blocklist and bans added by hand.

Metrics: `cs_node_wl_hits_ok_total{name="homelab/home-line"}` (bans dropped), `nixlab_crowdsec_dynamic_allow_addresses{family}` per host, `gruffi_ddns_in_sync` and friends from gruffi. Alerts `CrowdsecHomeExemptionUnresolved`, `CrowdsecHomeExemptionStale`, `GruffiDyndnsOutOfSync`, `GruffiDyndnsNotRunning`. Dashboard: Web & Security, row "Home line exemption".

### Failure

`services.waf.failOpen = true` (default): if AppSec cannot be reached or does not answer in time, requests pass unchecked – Pocket ID, the NetBird login and the sync clients should not go down with CrowdSec. Neither bouncer can decide this per name. The Traefik plugin would block by default when AppSec or the LAPI is unreachable and until its first decision pull; the module switches all of that off.

How long "in time" is: `services.waf.appsecTimeout` (500 ms, the bouncer's `APPSEC_PROCESS_TIMEOUT`) for the nginx bouncer; the Traefik plugin waits `httpTimeoutSeconds` (10 s). That one is shared with its full decision pull, which failed every minute with 2 s on grammi (2026-11-19), so it stays at the plugin default; a crowdsec restart answers `connection refused` at once anyway. Traefik has no per-request counter; it logs `appsecQuery:unreachable` (no router named) for every request it let through unchecked, which a VictoriaLogs rule counts. A request AppSec gave no verdict for counts as `result="unchecked"` on nginx (#413): the module wraps the bouncer's AppSec call and takes its error return, which covers a timeout, AppSec not listening (`connection refused`) and AppSec closing the connection on an oversized body. A 401 or 5xx from AppSec returns no error and looks like a 200 when failing open; the probe covers those. With `failOpen = false` the same requests are refused and still count as unchecked. Measured 2026-11-05..19: almost all of them came while crowdsec restarted (nightly hub index update at 00:01, deploys) - mostly `connection refused`, so a longer timeout would not have helped; AppSec's own processing stayed under 25 ms at p99.9 on every host.

### Metrics and alerts

| Metric | Source |
| --- | --- |
| `nixlab_waf_requests_total{vhost, result="refused"\|"unchecked"\|"passed"}` | nginx, per vhost, counted in the log phase (`127.0.0.1:9932/metrics`, scraped by vmagent) |
| `nixlab_waf_appsec_duration_seconds` (histogram) | nginx, per host: how long the bouncer waited for AppSec, request body included; a timeout counts with its full wait |
| `traefik_router_requests_total{code="403"}` on `metrics-public`, `mesh-oauth2`, `mesh-dashboard` | Traefik on grammi |
| `nixlab_waf_appsec_up` | textfile writer `waf-appsec-up`, once a minute: AppSec answers on its port |
| `nixlab_waf_appsec_probe_ok` | same writer: a harmless request with the bouncer key got a 200 |
| `cs_appsec_reqs_total`, `cs_appsec_block_total`, `cs_appsec_rule_hits` | CrowdSec itself |

The probe (`services.waf.probe.package`) sends its request from `127.0.0.2` (`services.waf.probe.address`) with the host's bouncer key, which the writer gets as a systemd credential. CrowdSec labels its AppSec counters with the connecting address (`source`), which is `127.0.0.1` for everything a bouncer forwards; vmagent drops the series with the probe's address (`services.waf.probe.metricRelabelConfigs`), so the counters show bouncer traffic only. The parsing-time histograms carry `source` too and are filtered the same way. Without a key (a host before `just waf-key`, or a key file that cannot be read) the probe only opens a TCP connection, so `nixlab_waf_appsec_up` then means "the port accepts connections", not "AppSec answers HTTP"; with an unreadable key `nixlab_waf_appsec_probe_ok` is 0. Until #452 the probe asked without key, and CrowdSec logged "missing API key" at error level once a minute.

Alerts (`hosts/grammi/alerting/security.nix`): `WafAppsecDown` (no answer for 5 minutes), `WafAppsecProbeFailed` (answers, but the request with key fails for 10 minutes: key revoked or rules broken), `WafBlocksHigh` (more than 100 refused requests an hour on one name), `WafUncheckedHigh` (more than 10 unchecked requests in 15 minutes on one name, for 30 minutes - a restart burst does not fire it; for Traefik per host, from the journal in `hosts/grammi/alerting/journal.nix`). Dashboard: Web & Security, row "AppSec WAF".

### Hosts

| Host | Names | Mode |
| --- | --- | --- |
| zummi | `auth.homelab.example` | block (since 2026-11-08) |
| aldrin | `short.homelab.example`, `fotos.homelab.example` | block (#4) |
| ursalia | `inv.homelab.example` (OpenInvento's proxy listener, before its public lost-and-found paths) | block (#503) |
| ursalia | `karakeep.homelab.example` (proxy listener) | block (the host's default); exception under `/api/v1/` above |
| ursalia | `readeck.homelab.example` (proxy listener) | block, with a method allowlist (GET, HEAD, POST, PATCH, DELETE, OPTIONS); CRS in band planned (#571, open) |
| aldrin | `cloud.homelab.example` | block (since 2026-11-30, #4) |
| grammi | `metrics.homelab.example` (public dashboard paths only) | block (#4) |
| grammi | `mesh.homelab.example` (dashboard, `/oauth2/`) | detect, then block |

ursalia has its own CrowdSec engine since #503 (`modules/crowdsec.nix`, the same module as the public VMs; its `secrets.yaml` needs `crowdsec_enroll_token` and `crowdsec_bouncer_api_key`), only for NetBird proxy listeners that take public paths. Those listeners use `lab.vhosts.<name>.realip`, so the WAF and the application see the visitor and not the proxy's mesh address.

A Traefik plugin on grammi does not protect the services of other hosts: Traefik passes those names through as TCP to the NetBird proxy, which reaches its targets directly.

### Adding a host or a name

1. `services.waf.enable = true;` and `./modules/waf-lab.nix` in the host's modules in `flake.nix` (the public VMs have it through the `public-vm` profile); `waf` in the host's line in `.sops.yaml`. nginx: `lab.vhosts."<name>".waf = true;` (or `services.waf.nginx.vhosts`). Traefik: the router lists `config.services.waf.traefik.middleware`.
2. New names in `detect`: `services.waf.hosts."<name>".mode = "detect";`.
3. Deploy. The AppSec engine runs then; no proxy asks it yet.
4. `just waf-key <host>` – registers `nginx-appsec` or `traefik-appsec` with the host's LAPI and writes the key to `hosts/<host>/waf.yaml`. Commit, deploy.
5. Check: `cscli bouncers list` shows the bouncer with a recent pull; `curl -I https://<name>/crowdsec-test-NtktlJHV4TfBSK3wvlhiOBnl` raises a test alert.
6. After a week without false positives: drop the `mode = "detect"`.

Test: `just test-vm waf` (`tests/waf.nix`) – known-bad request blocked through nginx and Traefik, exceptions pass, detect only alerts, fail open with CrowdSec stopped, and an AppSec that never answers: the request waits `appsecTimeout`, passes and counts as unchecked; large requests get no out-of-band body inspection and no alert past the limits (a local rule stands in for the CRS). A body over 10 MiB is not refused, and the in-band rules see its start. Mode, exceptions and counters follow the nginx server block whatever the Host header looks like, over HTTP/1.1 and HTTP/2 (#788). The test runs the module with its own defaults (packages, no metric prefix) and a namespace of its own; at evaluation it checks that a switched-off own rule leaves no rule file, restart trigger or in-band glob behind.

Sources: the nginx wiring follows CrowdSec's [`crowdsec_nginx.conf`](https://github.com/crowdsecurity/cs-nginx-bouncer/blob/067541cdfff4b650182d819e92c04a207aa2fbb5/nginx/crowdsec_nginx.conf) from cs-nginx-bouncer v1.2.3 (MIT); the Lua library is CrowdSec's [lua-cs-bouncer v1.0.19](https://github.com/crowdsecurity/lua-cs-bouncer/tree/ec94d512927cf70be865686e4eb928d128189633) (MIT); the Traefik plugin is maxlerebourg's [crowdsec-bouncer-traefik-plugin v1.8.1](https://github.com/maxlerebourg/crowdsec-bouncer-traefik-plugin/tree/f9c85b1472d618e9188a025c9b2308d0b27e5321) (Apache-2.0).

## Web baseline: headers, default servers, vhosts

Every web front of the lab behaves the same way in three respects, set once in [`modules/web-baseline.nix`](modules/web-baseline.nix) (nginx on aldrin, ursalia and zummi) and in `hosts/grammi/netbird.nix` (Traefik on grammi). Decided 2026-11-15 (issues #308, #12, #234, #319).

### Security headers

| Header | Value |
| --- | --- |
| `Strict-Transport-Security` | `max-age=31536000` (one year) |
| `X-Content-Type-Options` | `nosniff` |
| `Referrer-Policy` | `strict-origin-when-cross-origin` |
| `X-Frame-Options` | `SAMEORIGIN` |

The values are kept once, in the option `lab.web.securityHeaders`; nginx and Traefik both render them from there.

- **nginx** sets them at the `http` level, so every server and location inherits them: the vhosts, the docs site, the plain-HTTP listeners for the NetBird proxy (the proxy passes the headers on to the browser over HTTPS) and every vhost added later.
- **A header the application sends itself wins.** Each header goes through a `map` on `$upstream_http_<name>`; an empty value makes `add_header` skip it. OpenCloud, paperless and HealthLog send their own, partly stricter values (HealthLog: HSTS with `includeSubDomains; preload`, `X-Frame-Options: DENY`) – those stay as they are, without a second copy.
- **`always`**, so the maintenance page and nginx's own error pages carry them too.
- **nginx's inheritance:** a level with an `add_header` of its own inherits none from above. Such a location has to repeat the shared lines (`config.lab.web.nginx.headers`; today only paperless' `@share` page). Evaluation fails otherwise.
- **Traefik** on grammi (the `mesh.homelab.example` routers in `netbird.nix`, the apps entrypoint's routers in `traefik.nix`): a `headers` middleware, first in every chain so the rate limits' 429s and the error pages carry them too. Unlike nginx it replaces a header the backend sent. NetBird, Caddy, Mealie, Grist, logchef, VictoriaMetrics/-Logs and Alertmanager send none of these; Grafana (`metrics`) sends `X-Frame-Options: deny` and `nosniff`, so its routers get a variant without those two (`security-headers-grafana`) – `SAMEORIGIN` would weaken its `deny`. The maintenance routers written at runtime have no headers.

**Why HSTS without `includeSubDomains` and `preload`:** on a service name like `cloud.homelab.example` the flag only covers names *below* it, of which there are none; only on `short.homelab.example` (an apex) would it cover future subdomains, which would then have to be HTTPS from their first day. `preload` is only accepted for apex domains. HSTS on `homelab.example` itself would be the step that matters (it closes cookie injection over plain HTTP from any `*.homelab.example`), but it would also hit the device pages under that name – a decision of its own. Way back for any name: send `max-age=0` over HTTPS, and every browser that visits again forgets it.

### Default servers

A request for a name no vhost serves used to land in the first vhost on that address – pocket-id on zummi and OpenCloud on aldrin answered it with a 200. Now each nginx has default servers on every address it serves 80 and 443 on (the wildcard plus, on aldrin and zummi, the public addresses – a wildcard default does not cover a specific address; evaluation fails if one is missing):

- **443:** the TLS handshake is refused for an unknown or missing SNI (`ssl_reject_handshake`, no certificate needed). A known SNI with an unknown `Host` header is closed without an answer (444).
- **80:** every `Host` gets a 301 to `https://$host` – port 80 does nothing else, whatever the name.

### Port 80 probes

Whether port 80 really only redirects is probed continuously (`modules/public-probes-targets.nix`): every web endpoint the lab serves itself – public and mesh ones on their own host, proxied ones on the proxy's host – by name, and once per host and kind of address with `Host: localhost` and an unknown name. Expected: 301 or 308 with a `Location` on `https://`, IPv4 and IPv6 apart. Mesh names are probed from grammi, the rest from the usual probers; a failure raises `PublicServiceDown` and shows on the *Public endpoints* dashboard.

### Appliances

Devices outside NixOS (LuCI on the OpenWrt devices, cameras, the modem, ESP-class devices) are measured against the same rule and recorded in `inventory.json` under `web` (nixlab#372). `redirect`: port 80 only redirects to https – LuCI gets `redirect_https` from `openwrt/luci.nix`, and ursalia probes these devices by address, IPv4 only, any redirect code with a `Location` on `https://` (*Appliances at home* on the *Public endpoints* dashboard); gruffi lets ursalia reach exactly their port 80 (`openwrt/web-probe-targets.nix`). `plain`: the firmware has no TLS or the device's API needs plain HTTP – an accepted gap, its reason in `web.gap`. No device can add security headers itself (uhttpd has no option for it); that gap is recorded the same way.

### The vhost helper

`lab.vhosts.<name>` for the shape that kept repeating: a DNS-01 certificate, `forceSSL`, a proxy to a loopback port, websockets, mesh-only `allow`/`deny`, maintenance and WAF registration.

```nix
lab.vhosts."healthlog.homelab.example" = {
  port = 8000;          # location / -> http://127.0.0.1:8000
  websockets = true;
  meshOnly = true;      # allow lab.mesh (+ allow), deny all; wildcard listen
  extraConfig = "client_max_body_size 0;";
};
```

| Option | Meaning |
| --- | --- |
| `port` | Loopback port `location /` proxies to; leave it out when the vhost brings its own locations. |
| `websockets` | Upgrade websockets on `location /`. |
| `meshOnly`, `allow` | Admit only the mesh ranges (`lab.mesh`, from `inventory.json`) plus `allow`. An HTTPS vhost then listens on the wildcard address – the mesh address is NetBird's to assign. |
| `proxyListener` | Instead of HTTPS: a plain-HTTP listener on this port for a NetBird reverse proxy service; always mesh-only, relative redirects. |
| `realip` | Only with `proxyListener`: the visitor's address from the proxy's `X-Forwarded-For` (rightmost non-mesh entry) instead of the proxy's mesh address, for the WAF, CrowdSec, logs and the application. The mesh-only check then judges the peer before realip. |
| `maintenance` | `switch` (default), `errorPages` or `none` – registration in [maintenance mode](#maintenance-mode). |
| `waf` | Send the requests through the [AppSec WAF](#web-application-firewall). |
| `serverName`, `extraConfig`, `nginx` | Server name when two vhosts share one; server-level directives; anything else, merged into `services.nginx.virtualHosts.<name>` unchanged. |

The mesh ranges themselves are in `inventory.json` under `overlays.mesh` and reach the hosts as `lab.mesh.ipv4`, `lab.mesh.ipv6` and `lab.mesh.networks` (`modules/lab.nix`). Other places still repeat them as literals (sshd, CrowdSec, Samba, Traefik's `trustedIPs`, AdGuard, zorlock's Caddy, `terraform/netbird/main.tf`); they follow one by one, the list is in #319.

## macOS hosts

Two machines in this repo run macOS with nix-darwin instead of NixOS: **zorlock**, the Mac mini serving Ollama, and **gusto**, the MacBook that is the admin workstation. Both are `darwinConfigurations` in the same flake and use the same darwin-tested nixpkgs (`nixpkgs-darwin`). Apart from that they are opposites – one is a server nobody sits at, the other a laptop that is only ever used by a person – and several things are therefore solved differently on purpose. This page explains what the two share, where they differ, and why.

| | zorlock | gusto |
| --- | --- | --- |
| Role | LLM server (Ollama for paperless-gpt), the lab's aarch64-linux builder ([how-to](#build-for-aarch64-linux)) | Admin workstation: deploys, secrets, Tofu, docs |
| Configuration | `hosts/zorlock/` | `hosts/gusto/` (system) + `home.nix`, `ssh.nix` (home-manager) |
| Built and switched | on zorlock, from `/etc/nixos` (`just mac-switch zorlock`) | on gusto, from the working copy (`just mac-switch`) |
| Homebrew | off | on – the apps are casks |
| Software list | in `configuration.nix` | `hosts/gusto/apps.json` – `apps`, `apps-rm` |
| home-manager | no | yes, for admin's dotfiles |
| NetBird client | nix-darwin `services.netbird`, client from `nixpkgs-netbird` | Homebrew cask `netbird-ui` from NetBird's tap |
| NetBird login | setup key from sops, unattended | SSO (Pocket ID) in the app |
| SSH into it | yes, as admin, keys only | only the agent's forced-command key (`agent-gate`), nothing else |
| sops secrets | yes (deploy key, deSEC token, NetBird key, Wi-Fi) | none |
| Monitoring, logs | vmagent, Vector → grammi | none – not in the topology |
| Availability | always on (`criticality: service`) | intermittent (`kind: laptop`) |

Almost none of `modules/*.nix` applies to either Mac – those modules are written for NixOS (systemd, networkd, nginx); the exceptions are `hotfixes.nix` (both, through `profiles/darwin.nix`) and `dns01-names.nix` (zorlock). What does carry over is restated in each host's `configuration.nix` in nix-darwin's terms. What the two share is `modules/darwin/apps-lab.nix`: the Homebrew policy and the apps file from our own public flake [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) (input `darwin-apps`, pinned by tag).

### Homebrew: one policy for both Macs

Some macOS software exists only as a Homebrew cask, or should come signed by its vendor: 1Password, Vivaldi, Arq, Ghostty, the NetBird app. The Homebrew policy of [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) (`darwinApps.homebrew`, turned on in `modules/darwin/apps-lab.nix` for every `darwinConfiguration`) sets it (decided on 2026-10-21). It only takes effect where a host sets `homebrew.enable = true` – today that is gusto; on zorlock the module changes nothing, its system closure is identical with and without it.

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
- `global.autoUpdate = false` and `global.brewfile = true`: the same for `brew` typed by hand, and `HOMEBREW_BUNDLE_FILE` points at the generated Brewfile, so a plain `brew bundle check` compares against the configuration.

Apps with their own updater, and Mac App Store apps, keep updating themselves; the policy only concerns what Homebrew does.

**No `brew shellenv`.** Neither nix-darwin's nor nix-homebrew's shell integration is used – both would run `brew shellenv` in every new shell and put Homebrew *in front of* Nix in `PATH`. Instead `/opt/homebrew/bin` and `sbin` are added to the system `PATH` directly, after the Nix profiles and before macOS' own directories:

```text
~/.nix-profile/bin : /etc/profiles/per-user/$USER/bin : /run/current-system/sw/bin : /nix/var/nix/profiles/default/bin : /opt/homebrew/bin : /opt/homebrew/sbin : /usr/local/bin : /usr/bin : …
```

A tool from Nix always wins over the same tool from Homebrew, Homebrew wins over Apple's stubs, and opening a shell starts no `brew` at all.

#### The mac-* recipes

| Recipe | What it does |
| --- | --- |
| `just mac-diff [host]` | Builds the configuration and shows what a switch would change: the Nix closure (`nvd diff`), the casks and formulae that would be **removed** (`brew bundle cleanup --zap` without `--force`) and those that would be **installed**. Changes nothing. |
| `just mac-switch [host]` | Builds, stops if Homebrew would remove anything (see above), switches, and ends with a compact summary: Nix packages added/removed/updated (nvd) and Homebrew `- removed` / `+ new`. |
| `just mac-upgrade` | Updates only the Homebrew pins (`nix-homebrew` and every input from a `github:<owner>/homebrew-<name>` repository – `homebrew-core`, `homebrew-cask`, `netbirdio-tap`, `stablyai-orca-tap`, found in `flake.lock`), switches, runs `brew upgrade` and prints `old -> new` per upgraded item, plus the NetBird client version on gusto next to the mesh's pin. The result is a `flake.lock` change to commit. |

The host defaults to `gusto`, which is built from the working copy (uncommitted changes included – but nix only sees files git knows, so `git add` new files first). `zorlock` is reached over SSH: `git pull` in `/etc/nixos`, then the same script under sudo. `deploy-zorlock` and `check-zorlock` are now short forms of `mac-switch zorlock` and `mac-diff zorlock`. The work itself is done by `darwin-rebuild-guard` from [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) on the Mac (`nix run .#darwin-rebuild-guard`).

`mac-upgrade` exists only for gusto: it changes `flake.lock`, which is committed on the workstation; zorlock has no Homebrew.

#### Software as data: apps.json

What a Mac runs – casks, Homebrew formulae, Mac App Store apps and nixpkgs packages – is not written into its `configuration.nix` but listed in `hosts/<host>/apps.json` (decided 2026-10-22; gusto today, zorlock does not opt in). The apps module of [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) (`darwinApps.file`) turns the file into `homebrew.casks`, `homebrew.brews`, `homebrew.masApps`, `environment.systemPackages`, the user's `home.packages` and `fonts.packages`. Each entry is keyed by its name in its source and carries a `note` (why it is there) and the day it was `added`; nixpkgs entries also a `scope` (`system`, `user`, `font`). Taps stay Nix, in the host's configuration – they are flake inputs; `apps` can add one (below).

The file is data on purpose: a tool can add and remove entries without parsing Nix, and the configuration checks it on every evaluation – unknown sources or fields, a nixpkgs attribute that does not exist, an entry from a tap the host does not pin – and lists every problem at once (`checks.darwin-apps`). Its `apps.schema.json` (referenced by URL from `apps.json`) gives the editor completion and hover help.

`apps` is that tool (package `darwin-apps` from [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps), its settings for this repository in `.darwin-apps.json`): one round of searching, adding and removing, then one switch and one commit. It searches nixpkgs, Homebrew and the Mac App Store online, groups the hits that are the same software and marks the recommended source – for a GUI app cask before App Store before nixpkgs (signed, in `/Applications`, updates itself), for a command line tool nixpkgs before a formula. The pick is then checked against the **pin**, because a switch installs what `flake.lock` says, not what the search showed: a nixpkgs package must evaluate in `nixpkgs-darwin` (available, not unfree), a cask or formula must be in the pinned tap. A missing cask or formula can bump `homebrew-cask` / `homebrew-core` in a commit of its own – harmless, `upgrade = false` leaves installed casks alone. `nixpkgs-darwin` is never bumped there: it is the whole system of both Macs. The pinned third-party taps are searched too, offline from their pin; a cask from a tap that is not pinned yet is found by its full name (`apps stablyai/orca/orca`), and picking it pins the tap – flake input, `nix-homebrew.taps` line, `nix flake lock`, a commit of its own – after showing who publishes it and asking. That question is the trust decision: every pinned tap is trusted (decided 2026-10-23, with Orca as the first such tap). Steps: [Software on the Macs](#software-on-the-macs).

### NetBird on the two Macs

Both Macs are peers in the NetBird mesh, but they get their client in two different ways. This is deliberate.

#### zorlock: nix-darwin module, client from the mesh pin

`hosts/zorlock/netbird.nix` turns on nix-darwin's `services.netbird`. That module runs only the daemon – `netbird service run` as a launchd daemon, as root, state in `/var/lib/netbird` – and leaves login and settings to the user. The rest is done by a second launchd job, `netbird-login`, the same pattern as on the Linux hosts:

- The **client binary** comes from the `nixpkgs-netbird` input, the pin the NetBird server on grammi and every NixOS client use. The whole mesh moves together with `nix flake update nixpkgs-netbird` – server first, then the clients.
- **Login** is unattended: `netbird-login` registers once with a single-use setup key from `hosts/zorlock/netbird.yaml` (sops, `just netbird-key zorlock`). After that the key is spent and the peer's identity lives in `/var/lib/netbird/config.json`.
- **Rosenpass** is turned off by the same job (off mesh-wide for good since 2026-10-24, see below), the client's local Prometheus endpoint (`127.0.0.1:9191`, scraped by vmagent) on – nix-darwin's module has no `config.d` like the NixOS one.
- After a reboot zorlock joins the mesh only once FileVault has been unlocked (over SSH from the home LAN), because the daemon lives on the data volume. Over Wi-Fi the unlock worked in the test of 2026-11-06 with "Limit IP Address Tracking" and "Private Wi-Fi Address" off, and not with both on. They were changed together; whether one of them alone is enough is not known.
- **macOS updates** are installed with `just upgrade-macos zorlock` (never unattended). `softwareupdate --restart` restarts with an authenticated restart: on the 27.2 → 27.2.1 update of 2026-11-25 zorlock came back into the mesh by itself, without the FileVault prompt, 234 s after going down. Should that ever fail, the unlock from the home LAN remains; so the recipe only starts when zorlock's current LAN address answers from here, and prints the command for it.
- **Weekly restart:** Saturdays at 04:30, once the boot is six days old, zorlock restarts itself with `fdesetup authrestart` and the password from `hosts/zorlock/authrestart.yaml` (`hosts/zorlock/reboot.nix`, log `/var/log/planned-reboot.log`). Without that file there is no job. If it ever stays at the FileVault screen, unlock it from the home LAN as above.

That is what a server needs: no GUI session (zorlock should stay logged out, Ollama counts free RAM), coming back by itself, the same client version as the rest of the mesh, and metrics.

#### gusto: the official app as Homebrew cask

gusto installs `netbirdio/homebrew-tap/netbird-ui`, the cask from NetBird's own tap, pinned as the flake input `netbirdio-tap` (decided on 2026-10-21). The cask is the signed menu-bar app; it depends on the formula `netbird` from the same tap (the CLI and daemon), and its installer registers the daemon as `/Library/LaunchDaemons/netbird.plist`. That is the same software the official `.pkg` installer puts on a Mac, only installed and removed through the configuration. The formula is also listed on its own (`homebrew.brews`), so `cleanup = "zap"` can never treat the daemon as an orphan and remove it from under the app.

- **Login** is interactive: in the app, with SSO through Pocket ID – the peer then belongs to the admin's user and its groups, the way a person's device should. There is no setup key and no sops file for gusto.
- **Rosenpass** is set once in the app's settings (Quantum-Resistance); the daemon keeps it in its own config. Since 2026-10-21 it is **off** on the workstation – a test against tunnels that stayed "Connected" without a WireGuard handshake after the Rosenpass key expired (upstream #3107, #3121); gusto starts the same way, off. The dead tunnels came back anyway, between two peers that both ran Rosenpass (ursalia↔zorlock, 2026-10-23: key expired without renewal, the two sides ended up with different pre-shared keys, no handshake any more – and Rosenpass itself runs through that tunnel). So since 2026-10-24 Rosenpass is **off mesh-wide**; the apps (iPhone, Apple TVs, Home Assistant) by hand. With NetBird 0.82.0 upstream deprecated Rosenpass, so it stays off for good (decision of 2026-11-03, #6).
- **Version**: whatever the pinned tap holds. It changes only with `just mac-upgrade`, which prints gusto's client version next to `nixpkgs-netbird`'s so the two do not drift far apart. The usual rule still applies: the server (grammi) is updated first, clients follow.
- **Updates from elsewhere**: the app's own update notice and NetBird's dashboard-driven auto-update must not move the version behind the configuration's back; this is checked on the first switch and switched off if the app offers it.
- No metrics endpoint and no log shipping – gusto is not monitored.

#### Why not the same on both?

| Question | Answer |
| --- | --- |
| Why does gusto not use the nix-darwin module like zorlock? | That module has no menu-bar app; everything would be CLI. On a laptop that changes networks all the time, the app is how one sees at a glance whether the mesh is up, switches profiles and signs in again. Login on gusto is SSO anyway, which needs a browser and a person – the unattended setup-key job that makes zorlock's variant worthwhile does not apply. |
| Why does zorlock not use the cask? | A server must come back on its own after a reboot, without anybody signing in, with the same client version as the mesh and with metrics. The cask's app needs a GUI session, and its version follows the tap, not the mesh pin. |
| Why not `netbird-ui` from nixpkgs on gusto? | nixpkgs packages the UI for Linux first; whether it builds and runs properly on macOS (signing, the menu-bar integration) is not verified, and it would not be the signed binary NetBird ships. |
| Mac App Store? | NetBird offers no Mac App Store version (only iOS). |
| What is the price? | gusto's client version is pinned separately from the mesh's (`netbirdio-tap` instead of `nixpkgs-netbird`). `just mac-upgrade` makes the gap visible; it is closed by hand. |

#### The peer in Tofu

`terraform/netbird/subraum.tf` looks up the admin workstation by peer name (`data "netbird_peer"`) for the group `admin-workstations` – the group that may reach the Subraum devices and the docs site. Changing the workstation (old MacBook → gusto) is done with both peers in the group for a short while: add a second data source `gusto`, `just netbird-apply`, deploy aldrin and ursalia (docs site allow-list), test, and only then remove the old peer.

### zorlock: backup and certificate

Since 2026-11-20 (admin/nixlab#516) zorlock backs up with restic to the bucket `zorlock-backups` in Garage on aldrin, like the servers: [`modules/darwin/restic-s3.nix`](https://github.com/tioan/nixos-restic-verified/blob/main/modules/darwin/restic-s3.nix), a launchd job at 03:45 that runs the servers' verification (`modules/restic-verified.sh`, see [When a backup counts as successful](#when-a-backup-counts-as-successful)). It holds what the configuration cannot recreate:

- Caddy's Let's Encrypt accounts (production and staging) under `/opt/caddy/data/acme/*/users` – `ollama.homelab.example` is pinned to them by CAA ([Certificates: deSEC tokens and CAA](#certificates-desec-tokens-and-caa)), so a lost account would stop the renewal,
- the SSH host key, which decrypts zorlock's sops files,
- version-check's nightly results (`/opt/version-check/runs`, with `known.json`).

Not the Ollama models (38 GB, pulled again), NetBird's state (a setup key registers the peer anew), Nix caches or Claude's session data. Secrets: `just host-backup-secrets zorlock` (bucket key and a new repository password into `hosts/zorlock/backup.yaml`, the password also onto the clipboard for 1Password); by hand as root: `restic-zorlock snapshots`, `restic-zorlock init` once. The CAA check (`modules/darwin/acme-caa.nix`) runs hourly from launchd, with the same clients and metrics as on the servers.

### gusto in detail

The reasons behind gusto's setup; the complete list of what is on it, every setting and the day-to-day tasks are on [gusto – the admin workstation](#gusto--the-admin-workstation).

#### Starting from scratch

gusto was set up deliberately bare (2026-10-21): no app list taken over from the old installation, only a small base. Everything else is added the moment it is needed – `apps` (into `hosts/gusto/apps.json`, switch, commit), and, if there is data, it comes back from the backup.

| Where | What |
| --- | --- |
| Casks | 1Password + `1password-cli`, Vivaldi, Arq, Claude, Ghostty, NetBird |
| System (`environment.systemPackages`) | git, gh, just, jq, neovim (`EDITOR`), curl, wget, rsync |
| admin (home-manager) | zsh, atuin, fzf, zoxide, direnv + nix-direnv, bat, eza, ripgrep, fd, tree, lazygit, btop, yazi, tmux, nvd, nix-output-monitor, uv, typst |
| Font | Maple Mono NF (Nerd Font) for Ghostty and the TUIs |
| Repo tools | sops, age, ssh-to-age, opentofu, nvd – from the flake's devShell; dnscontrol from a separate one for the DNSControl repo, see below |

`op` comes as a cask and not from nixpkgs because the CLI unlocks through the 1Password app with Touch ID, which only works with the vendor's signed binary.

#### XDG and home-manager

Project rule: configuration lives under `~/.config/<tool>` wherever the tool supports it – zsh (`ZDOTDIR=~/.config/zsh`), git (`~/.config/git/config`), Ghostty, tmux, direnv. A tool without XDG support keeps its real file in the classic place and gets a link `~/.config/<tool>` pointing at it, e.g. `~/.config/ssh → ~/.ssh`. Data goes to `~/.local/share`, state (zsh history) to `~/.local/state`.

`PATH` gets exactly one personal directory, `~/.local/bin`: `GOBIN` points there, `CARGO_INSTALL_ROOT` is `~/.local`, and `uv tool install` uses it by default. `GOPATH` and `CARGO_HOME` live under `~/.local/share`. No `~/go/bin`, `~/.cargo/bin` or pnpm path any more.

git: name `admin`, default address `mail@personal.example`; for everything below `~/Projects/homelab/` an `includeIf gitdir:` switches to `admin@homelab.example`.

#### SSH: YubiKey first, 1Password as fallback

For the lab hosts and GitHub, gusto signs in with resident FIDO keys on the YubiKey (serial 41184579, one key per target, touch only) while it is plugged in; otherwise, and for every other target, with the keys in 1Password (admin/nixlab#651). The 1Password keys stay authorized on the hosts until a second YubiKey exists. The 1Password private keys exist only in 1Password; its agent offers them. Two links make the agent reachable under a path without spaces: `~/.1password/agent.sock` (home-manager) and `SSH_AUTH_SOCK` – in every shell (home-manager) and for GUI apps through `launchd.user.envVariables`.

`~/.ssh/config` is generated by home-manager (`hosts/gusto/ssh.nix`):

- **Global lines first**, before any `Host` block (`extraOptionOverrides`): `IdentitiesOnly`, `Compression`, `SendEnv`. The first value ssh finds wins, so no later block – and no included file – can change them. Exactly that had broken the old config: an included file's `Host *` sent IdentityAgent to another user's agent. `IdentityAgent` itself sits in `Host *` at the very end, so the YubiKey blocks can switch it off.
- **YubiKey blocks first** (`ykBlocks`): one `Match originalhost … exec` block per target with a YubiKey key sets `IdentityAgent none` and names only the key handle `~/.ssh/yubikey/id_ed25519_sk_rk_<name>`. It applies only when that file exists, the calling ssh is nixpkgs' (Apple's `/usr/bin/ssh` cannot use FIDO keys; GUI apps keep 1Password) and the YubiKey is plugged in (`~/.ssh/yubikey-usable`). A Match block rather than an `IdentityFile` order, because ssh always tries agent keys before key files. ControlMaster keeps it to one touch per host and hour. On another machine: `cd ~/.ssh/yubikey && ssh-keygen -K` with the FIDO2 PIN.
- **One key per target**: `IdentityFile` names the *public* half (`hosts/gusto/ssh/*.pub`, linked to `~/.ssh/pub/`). That tells the agent which key to offer; the private half never touches the disk.
- **Lab hosts are generated** from `inventory.json` – every managed host except gusto: `<host>` / `<host>.peer.homelab.example` over the mesh as root (zorlock as admin); and for hosts with a public address (aldrin, grammi, zummi) `<host>.homelab.example` as admin – root is refused on public addresses (`modules/ssh.nix`), so this fallback works when the mesh is down. The public names use `HostKeyAlias <host>.peer.homelab.example`, so all of them are checked against the one host key from the inventory.
- **Host keys** come from the inventory (`/etc/ssh/ssh_known_hosts`, like on every host); GitHub's key is pinned in `configuration.nix`. `just known-hosts` is not needed on gusto.
- By hand: `zorlock-lan`/`zorlock-wlan` (FileVault unlock over Ethernet or Wi-Fi, addresses from the inventory), `gruffi`, `arkkvm`/`arkkvm01`, the Subraum router as jump host (with its port forwards), vogon, amnesia, unifi, git.hackspace.example, edi, a block for old switches that only *adds* legacy algorithms (`+…`), and GitHub (with a 60 s ControlMaster).

#### devShell and direnv

The repo's own tools are not installed globally. `flake.nix` has `devShells.aarch64-darwin.default` with sops, age, ssh-to-age, opentofu and nvd from the flake's pins; `.envrc` (`use flake`) makes direnv load it whenever a shell enters the checkout – once per checkout `direnv allow`. nix-direnv caches the shell and protects it from garbage collection. The docs tools are not in it: `just docs` and `just docs-serve` fetch their own through `nix shell`.

sops on gusto takes the workstation's age key straight from 1Password: home-manager sets `SOPS_AGE_KEY_CMD='op read "op://<vault>/<item>/password"'`, `op` unlocks with Touch ID through the app – no `op signin`, no key file.

#### DNSControl

The public DNS records live in the repo next door, `~/Projects/homelab/DNSControl` (local, no remote; linked in here as the `dnsconfig.js` symlink). dnscontrol comes from a second, slim devShell `devShells.aarch64-darwin.dns` that holds nothing but dnscontrol and sops; the `.envrc` there loads it with `use flake ../nixlab#dns`. DNSControl gets no `flake.nix` of its own – that keeps dnscontrol on this flake's pins, with no second `flake.lock`.

The providers' credentials (deSEC, OVH, hosting.de) live sops-encrypted in `creds.sops.json` in the repo, never in plaintext on disk. The `.sops.yaml` there names the same recipients as the Tofu modules: the workstation key and the `admin` recovery key – so they stay readable without 1Password. A wrapper does the rest:

- `bin/dnscontrol` sits in front of the real binary through the `.envrc` (`PATH_add bin`), which stores the real one's path in `DNSCONTROL_BIN`.
- For the commands that talk to providers – `preview`, `push`, `ppreview`, `ppush`, `check-creds`, `get-zones`, `get-certs` – it adds `--creds '!sops -d …/creds.sops.json --output-type json'`, unless `--creds` is on the line already. Everything else it passes through unchanged. `--output-type` comes last on purpose: dnscontrol takes a `--creds` value ending in `.json` for a file name, even after the `!`.
- sops decrypts with the workstation key (`SOPS_AGE_KEY_CMD`, Touch ID), dnscontrol reads the JSON from its output. None of it touches the disk.

The commands stay `dnscontrol preview` and `dnscontrol push`. Changing a token means `sops creds.sops.json` and a commit. The repo's `.gitignore` blocks a `creds.json`, so plaintext never gets in again. An executable `creds.json` instead of the wrapper does not work: dnscontrol does not check the executable bit for names ending in `.json`.

## Add a new host

A host appears in several places in the repo, because NixOS and OpenTofu deliberately share no host list (see [What is deliberately not wired](#what-is-deliberately-not-wired)). This guide walks through them in order.

### 1. Provide the machine

Rented VMs are created by hand at the provider; bare metal and the Subraum VM follow the installation guides in `docs/install-*.md`. The result is a NixOS install with an SSH host key – the host's age key is derived from it next.

### 2. Create the configuration

- Create `hosts/<host>/configuration.nix` and `hardware-configuration.nix`.
- Network: describe the links in `nixlab.networking.interfaces.<name>` (static addresses and gateways, or `dhcp.enable` and `acceptRA`), systemd-networkd configures them – see [modules](#modules) (`host-network.nix`, `networkd.nix`). Remove `networking.useDHCP` from the generated `hardware-configuration.nix` or leave its `mkDefault`; networkd turns it off.
- Add it to `nixosConfigurations` in `flake.nix`: the host's profiles by their names in `lib/hosts.nix` (`pulled`, `publicVm`, `services`, `homeNuc`, `docsSite`, from the files `profiles/pulled.nix`, `public-vm.nix`, … – `common` is always in) and the modules only it has. `mkHost` adds `hosts/<host>/configuration.nix` itself. A profile the host does not import gets a comment saying why ("does not import profile X because …"). A module reads another nixpkgs as `inputs.<pin>.legacyPackages.${system}`, never as an argument of its own and never as a `specialArgs` entry, a container's included (`checks.no-pin-args`).

### 3. Add it wherever hosts are listed

| File | Entry |
| --- | --- |
| `flake.nix` | `nixosConfigurations.<host>` (profiles and own modules) |
| `inventory.json` | `hosts.<host>` with `"managed": true` – kind, site, owner, unlock (see [Inventory](#inventory)) |
| `justfile` | `hosts := "…"` (pull hosts only, for `ship-all`) |
| `terraform/netbird/main.tf` | `local.hosts`: host → setup key group (`servers` or similar) |
| `terraform/desec-tokens/main.tf` | `local.hosts`: allowed source addresses; `just desec-names` writes the names to `acme-names.json` |
| `terraform/github/main.tf` | `local.hosts`: deploy key read-only or with write access |

### 4. sops recipient

Derive the age key from the new host's SSH host key (`ssh-to-age` on `/etc/ssh/ssh_host_ed25519_key.pub`) and add it to `.sops.yaml`: an anchor under `keys` and a `creation_rule` for `hosts/<host>/(secrets|netbird|desec|github)\.yaml$` with the host and `admin` as recipients. The public host key itself goes into `inventory.json` (`sshHostKeys`, or later via `just inventory-collect`); `checks.inventory-sops` compares the two.

### 5. Mint keys and tokens

| Recipe | Result | Note |
| --- | --- | --- |
| `just netbird-key <host>` | `hosts/<host>/netbird.yaml` | one-off setup key, **valid for 24 h** – deploy right after |
| `just desec-key <host>` | `hosts/<host>/desec.yaml` | only for hosts with their own certificates |
| `just github-key <host>` | `hosts/<host>/github.yaml` + `github-deploy.pub` | pull hosts only |

Recipes that need sops take the workstation key from 1Password (on gusto set up by home-manager, see [just recipes](#just-recipes)).

### 6. Deploy and check

- First deploy within 24 h of `netbird-key`. The host registers itself in the mesh at startup; Tofu finds it by name through `data "netbird_peer"`.
- Run `just topology` and commit the result – otherwise `nix flake check` fails.
- `just inventory-collect` (host key, interfaces), set `network`/`ipv4` by hand, then `just inventory-test`; `just mac-switch` on gusto (its known_hosts comes from the inventory) – a new managed host also gets its SSH block there automatically, with `hosts/gusto/ssh/<host>.homelab.example.pub`.
- Add app secrets once the host is running: [Add secrets](#add-secrets).
- Update the docs: [Hosts & roles](#hosts--roles), [Services](#services-2).

## Publish a new service

Services are named by function (`rezepte`, not `mealie`); new web services on grammi use PostgreSQL. First decide how the service should be reachable – that decides which files change.

| Reachability | For | Examples |
| --- | --- | --- |
| Mesh only | admin UIs, services for your own devices | `garage-ui`, `ollama` |
| Public behind the reverse proxy with SSO | web apps that should work on the road without the NetBird app | `rezepte`, `grist`, `metrics`, `dokumente` |
| Directly public | services with their own login, for machines or everyone | `auth`, `s3.aldrin` |

### Mesh only

1. One line under `local.mesh_services` in `terraform/netbird/mesh-services.tf`: name → host(s). This creates a NetBird DNS zone of its own with A record(s) on the mesh address(es); public DNS does not know the name.
2. `just netbird-apply` – since NetBird 0.81 new zones reach the clients without a restart.
3. On the host a vhost with `lab.vhosts.<name> = { port = …; meshOnly = true; }` – certificate via DNS-01 (deSEC), mesh-only allow list, security headers and the maintenance switch come with it ([web baseline](#the-vhost-helper)).
4. If the service gets a certificate via DNS-01: `just desec-names` and `just desec-apply` – every deSEC token may only write the `_acme-challenge` records of its host's names (`terraform/desec-tokens/acme-names.json`, derived from `security.acme.certs`). `nix flake check` fails until the file is up to date.
5. Deploy the host, `just topology` (new vhost).

### Public behind the reverse proxy

For services on grammi:

1. An entry in `hosts/grammi/proxy-services.json`: name → app, port, Pocket ID groups, optionally `start` (where `/` redirects to). Tofu (`reverse-proxy.tf`), Traefik and `topology.nix` read the same file; the proxy reaches every app through Traefik `:8090`.
2. The service listens on `127.0.0.1` only – Traefik connects over loopback, nothing more is needed ([apps on grammi](#apps-on-grammi-only-through-traefik-8090)).
3. Push a CNAME `<name>` → `proxy.homelab.example` in DNSControl – a few minutes before the apply, otherwise the resolver caches NXDOMAIN.
4. Deploy grammi first, then `just netbird-apply`. At the end it runs `just netbird-proxy-certs`: it requests every new name once from outside so the proxy fetches its certificate, then restarts `netbird-proxy` once – otherwise the dashboard hangs at "Issuing certificate…" (NetBird discussion #7118).

Services on other hosts get a resource of their own in `terraform/netbird/reverse-proxy.tf` with the host as peer target (examples: `dokumente` on ursalia – SSO for the app, share links under `/share/` without login –, `doku` on aldrin). Here too: push the CNAME first, `just netbird-apply` takes care of the certificates.

**One name, several paths** (public and SSO side by side, or a path blocked): list the service in `local.path_services` in `reverse-proxy.tf` – path, `access_action` (`inherit` = SSO, `bypass` = no login, `block` = 403), options – and take its targets from `local.path_targets`. The helper builds one target per path, switches them all to the maintenance page together and checks the rules at plan time: bypass/block paths end in `/`, the catch-all `/` is `inherit`, a target with a secret header stays `inherit`. Then add the paths to `just netbird-proxy-smoke` (public-side check with `curl --resolve`) and run it after the apply, in maintenance mode too.

### Directly public

nginx vhost on the host (ACME via DNS-01), A/AAAA records in DNSControl, CrowdSec reads the nginx logs. Only for services that have a login of their own anyway.

### Afterwards

- Docs: [Services](#services-2), and [Contents of hosts/&lt;host&gt;/](#contents-of-hostshost) if new files appear there.
- Dual stack wherever possible (A and AAAA).
- Maintenance switch and error pages: [maintenance mode](#adding-a-service) – automatic on grammi, one entry in the host elsewhere.

## Maintenance mode

A service can be closed for maintenance without stopping it: whoever opens it gets a page with status 503, the reason and `Retry-After`; the service itself keeps running and stays reachable for tests. The same page appears with 502 or 504 when the service does not answer – during a `switch`, say. Module: the flake input [nixos-maintenance-mode](https://github.com/tioan/nixos-maintenance-mode) (the machinery), the lab's settings in `modules/maintenance-lab.nix`.

### How it works

Every HTTP path to a service ends at nginx or Traefik on the host the service runs on – the path through the NetBird reverse proxy too, which only passes requests on. That is where the maintenance switch and the error pages sit; which software it is, is a detail per host.

<figure class="nx-diagram">
<svg viewBox="0 0 680 530" role="img" aria-label="Paths to the services: every HTTP path ends at nginx or Traefik on the target host, where the maintenance switch and the error pages sit" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-teal rect{fill:#e1f5ee;stroke:#0f6e56}.nx-teal .nx-t{fill:#04342c}.nx-teal .nx-s{fill:#0f6e56}</style>
<text class="nx-s" x="62" y="30" text-anchor="middle">Source</text>
<text class="nx-s" x="172" y="30" text-anchor="middle">grammi entry</text>
<text class="nx-s" x="298" y="30" text-anchor="middle">Proxy</text>
<text class="nx-s" x="432" y="30" text-anchor="middle">Front at target</text>
<text class="nx-s" x="584" y="30" text-anchor="middle">Services</text>
<g class="nx-gray"><rect x="20" y="48" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="78" text-anchor="middle">Internet</text></g>
<path class="nx-line" d="M104 73 H368"/><path class="nx-line" d="M362 69 L368 73 L362 77"/>
<a data-target="nginx" tabindex="0" role="link" class="nx-teal"><rect x="370" y="48" width="124" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="432" y="70" text-anchor="middle">nginx</text><text class="nx-s" x="432" y="87" text-anchor="middle">aldrin, zummi</text></a>
<path class="nx-line" d="M494 73 H506"/><path class="nx-line" d="M500 69 L506 73 L500 77"/>
<g class="nx-gray"><rect x="508" y="48" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="69" text-anchor="middle">s3.aldrin, cloud,</text><text class="nx-s" x="584" y="85" text-anchor="middle">auth</text></g>
<g class="nx-gray"><rect x="20" y="110" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="140" text-anchor="middle">Internet</text></g>
<path class="nx-line" d="M104 135 H116"/><path class="nx-line" d="M110 131 L116 135 L110 139"/>
<g class="nx-gray"><rect x="118" y="110" width="108" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="172" y="140" text-anchor="middle">Traefik :443</text></g>
<path class="nx-line" d="M226 135 H238"/><path class="nx-line" d="M232 131 L238 135 L232 139"/>
<g class="nx-gray"><rect x="240" y="110" width="116" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="298" y="140" text-anchor="middle">netbird-proxy</text></g>
<path class="nx-line" d="M356 135 H368"/><path class="nx-line" d="M362 131 L368 135 L362 139"/>
<a data-target="nginx" tabindex="0" role="link" class="nx-teal"><rect x="370" y="110" width="124" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="432" y="132" text-anchor="middle">nginx</text><text class="nx-s" x="432" y="149" text-anchor="middle">ursalia :8092</text></a>
<path class="nx-line" d="M494 135 H506"/><path class="nx-line" d="M500 131 L506 135 L500 139"/>
<g class="nx-gray"><rect x="508" y="110" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="140" text-anchor="middle">dokumente</text></g>
<g class="nx-gray"><rect x="20" y="172" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="202" text-anchor="middle">Internet</text></g>
<path class="nx-line" d="M104 197 H116"/><path class="nx-line" d="M110 193 L116 197 L110 201"/>
<g class="nx-gray"><rect x="118" y="172" width="108" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="172" y="202" text-anchor="middle">Traefik :443</text></g>
<path class="nx-line" d="M226 197 H238"/><path class="nx-line" d="M232 193 L238 197 L232 201"/>
<g class="nx-gray"><rect x="240" y="172" width="116" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="298" y="202" text-anchor="middle">netbird-proxy</text></g>
<path class="nx-line" d="M356 197 H368"/><path class="nx-line" d="M362 193 L368 197 L362 201"/>
<a data-target="traefik" tabindex="0" role="link" class="nx-teal"><rect x="370" y="172" width="124" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="432" y="194" text-anchor="middle">Traefik :8090</text><text class="nx-s" x="432" y="211" text-anchor="middle">all grammi apps</text></a>
<path class="nx-line" d="M494 197 H506"/><path class="nx-line" d="M500 193 L506 197 L500 201"/>
<g class="nx-gray"><rect x="508" y="172" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="193" text-anchor="middle">vm, vl, rezepte,</text><text class="nx-s" x="584" y="209" text-anchor="middle">grist, logs, metrics</text></g>
<g class="nx-gray"><rect x="20" y="234" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="264" text-anchor="middle">Mesh</text></g>
<path class="nx-line" d="M104 259 H368"/><path class="nx-line" d="M362 255 L368 259 L362 263"/>
<a data-target="nginx" tabindex="0" role="link" class="nx-teal"><rect x="370" y="234" width="124" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="432" y="256" text-anchor="middle">nginx</text><text class="nx-s" x="432" y="273" text-anchor="middle">ursalia :443</text></a>
<path class="nx-line" d="M494 259 H506"/><path class="nx-line" d="M500 255 L506 259 L500 263"/>
<g class="nx-gray"><rect x="508" y="234" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="264" text-anchor="middle">dokumente</text></g>
<g class="nx-gray"><rect x="20" y="296" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="326" text-anchor="middle">Internet</text></g>
<path class="nx-line" d="M104 321 H238"/><path class="nx-line" d="M232 317 L238 321 L232 325"/>
<g class="nx-gray"><rect x="240" y="296" width="116" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="298" y="318" text-anchor="middle">netbird-proxy</text><text class="nx-s" x="298" y="335" text-anchor="middle">:8883, TCP only</text></g>
<path class="nx-line" d="M356 321 H368"/><path class="nx-line" d="M362 317 L368 321 L362 325"/>
<g class="nx-gray"><rect x="370" y="296" width="124" height="50" rx="8" stroke-width="1" stroke-dasharray="5 4"/><text class="nx-t" x="432" y="326" text-anchor="middle">none</text></g>
<path class="nx-line" d="M494 321 H506"/><path class="nx-line" d="M500 317 L506 321 L500 325"/>
<g class="nx-gray"><rect x="508" y="296" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="326" text-anchor="middle">mqtt (Home Assistant)</text></g>
<g class="nx-gray"><rect x="20" y="358" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="388" text-anchor="middle">Internet</text></g>
<path class="nx-line" d="M104 383 H116"/><path class="nx-line" d="M110 379 L116 383 L110 387"/>
<g class="nx-gray"><rect x="118" y="358" width="108" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="172" y="388" text-anchor="middle">Traefik :443</text></g>
<path class="nx-line" d="M226 383 H238"/><path class="nx-line" d="M232 379 L238 383 L232 387"/>
<g class="nx-gray"><rect x="240" y="358" width="116" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="298" y="380" text-anchor="middle">netbird-proxy</text><text class="nx-s" x="298" y="397" text-anchor="middle">target switched</text></g>
<path class="nx-line" d="M356 383 H368" stroke-dasharray="5 4"/><path class="nx-line" d="M362 379 L368 383 L362 387"/>
<a data-target="proxy-maintenance" tabindex="0" role="link" class="nx-teal"><rect x="370" y="358" width="124" height="50" rx="8" stroke-width="1" stroke-dasharray="5 4"/><text class="nx-t" x="432" y="380" text-anchor="middle">Maintenance page</text><text class="nx-s" x="432" y="397" text-anchor="middle">grammi :8090</text></a>
<g class="nx-gray"><rect x="508" y="358" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="379" text-anchor="middle">when the target host</text><text class="nx-s" x="584" y="395" text-anchor="middle">is down entirely</text></g>
<a data-target="switching" tabindex="0" role="link" class="nx-teal"><rect x="20" y="430" width="640" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="453" text-anchor="middle">Shared on every host with a front</text><text class="nx-s" x="340" y="472" text-anchor="middle">Flag in /var/lib/maintenance · page 503/502/504 · bypass cookie</text></a>
<g class="nx-teal"><rect x="20" y="504" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="42" y="515">maintenance check and error pages</text>
<g class="nx-gray"><rect x="340" y="504" width="14" height="14" rx="3" stroke-width="1" stroke-dasharray="3 2"/></g><text class="nx-s" x="362" y="515">dashed: proxy maintenance, only when needed</text>
</svg>
</figure>

- **Flag**: `/var/lib/maintenance/<fqdn>` (or `all` for the whole host). The file's content is the reason on the page. Flags survive a reboot – maintenance stays on until someone ends it.
- **Page**: a small program on every host (`maintenance-responder`, 127.0.0.1:8089 only, started on demand by systemd). It decides between maintenance (503) and failure (502/504) the same way for nginx and Traefik.
- **Bypass**: one cookie for every name under `homelab.example` that keeps the service reachable in the browser despite maintenance.

### Switching on and off

From the workstation; the host is looked up in `inventory.json`:

```bash
just maintenance dokumente on "Paperless upgrade, until about 10 pm"
```

```bash
just maintenance dokumente off
```

```bash
just maintenance-list
```

A name without a dot gets `.homelab.example` appended. A whole host (every name with a maintenance switch there):

```bash
just maintenance all on "Moving to new hardware" aldrin
```

```bash
just maintenance all off "" aldrin
```

On the host itself the same works with `maintenance on|off|status`. Neither nginx nor Traefik needs a reload; nginx checks the flag on every request, Traefik picks the change up after two to four seconds.

Which names have a maintenance switch:

| Host | Names | Front |
| --- | --- | --- |
| aldrin | `s3.aldrin`, `cloud` | nginx |
| zummi | `auth` | nginx |
| ursalia | `dokumente` (443 and the proxy listener 8092) | nginx |
| grammi | every name in `hosts/grammi/proxy-services.json` | Traefik `:8090` |

Side effects: `s3.aldrin` in maintenance means every host's nightly restic backup fails; `auth` in maintenance means nobody can log in anew through Pocket ID. `garage-ui` only has the error pages: its 443 is open publicly, and the maintenance check would run before its mesh-only `allow`/`deny`.

### Seeing the service anyway

1. Copy the token to the clipboard (it is never shown):

    ```bash
    just maintenance-key
    ```

2. Open `https://<name>/_maintenance/bypass`, e.g. `https://dokumente.homelab.example/_maintenance/bypass`, and paste the token.

The cookie holds for 12 hours for every name under `homelab.example`, including the way back after logging in at Pocket ID. To remove it: `https://<name>/_maintenance/clear`. The bypass is a convenience, not a security boundary – login, the proxy's SSO and mesh-only restrictions still apply. The token is in `hosts/<host>/maintenance.yaml` (sops, the same token on all four hosts); to rotate it: delete all four files, run `just maintenance-token`, commit, deploy the four hosts.

The key is sent through a form, not as `?key=` in the address: addresses end up in the access logs, and those are shipped to VictoriaLogs.

### Testing behind maintenance with ssh -L

For checks without a browser – health check, API, version – a tunnel straight to the service, past nginx and Traefik, is enough:

```bash
ssh -L 8000:127.0.0.1:8000 root@ursalia.peer.homelab.example
```

```bash
curl -sI http://localhost:8000/api/
```

More examples: Grafana `ssh -L 3000:127.0.0.1:3000 root@grammi.peer.homelab.example`, Garage S3 `ssh -L 3900:127.0.0.1:3900 root@aldrin.peer.homelab.example` (then an S3 client against `http://localhost:3900`).

For a test in the browser this rarely works: services that check their own address refuse `localhost`. paperless compares the `Origin` with `PAPERLESS_URL` on login (CSRF), OpenCloud and everything with OIDC send you back to their real address after the login – which is in maintenance. The [bypass](#seeing-the-service-anyway) is what the browser needs.

### When the host is down entirely

When the target host itself is down (reboot, migration), its maintenance page is gone with it and the NetBird proxy shows its own error. For the services outside grammi (`dokumente`, `doku`) the proxy's target can therefore be switched to grammi, where Traefik answers every name it does not serve itself with the maintenance page:

```bash
just proxy-maintenance dokumente on "ursalia is being reinstalled"
```

```bash
just proxy-maintenance dokumente off
```

This writes `terraform/netbird/proxy-maintenance.json`, runs `just netbird-apply` and sets or removes the flag on grammi. Commit `proxy-maintenance.json` and `expected-peers.json` afterwards (while switched over, the host drops out of the proxy's targets). The login (SSO) stays in front, public paths stay public; straight from the mesh the host is of course still unreachable.

### Error pages for 502 and 504

No switch involved: when the service does not answer (502) or too slowly (504), the front shows the same page with "currently unreachable" and the real status code.

#### nginx

nginx replaces only its own errors (`error_page`). The service's own error responses pass unchanged – `proxy_intercept_errors` stays off, so S3 clients get their XML and OIDC clients their JSON.

#### Traefik

Traefik also replaces the service's responses with its `errors` middleware, hence 502 and 504 only, not 503. The maintenance routers are written by `maintenance-traefik-sync` from the flags into `/run/traefik-dynamic/`, which Traefik watches. The control plane `mesh.homelab.example` never gets a maintenance switch.

### Adding a service

- **nginx**: a vhost in `lab.vhosts` is in automatically (`maintenance = "errorPages"` or `"none"` to change that, [web baseline](#web-baseline-headers-default-servers-vhosts)). Any other: add it (attribute name) to the host's `services.maintenanceMode.nginx.vhosts`, or to `nginx.errorPagesOnly` for the error pages only. Not for vhosts with `allow`/`deny` whose port refused clients can reach too – the maintenance check runs before `allow`/`deny`.
- **grammi**: every entry in `hosts/grammi/proxy-services.json` is in automatically.
- **New host**: give it the `services` profile (`profiles/services.nix`, imports `modules/maintenance-lab.nix`), set `services.maintenanceMode.enable = true`, add the host to `.sops.yaml` (`maintenance`) and to `just maintenance-token`, and create the token anew.

## Add secrets

App passwords, OIDC clients and the like live in `hosts/<host>/secrets.yaml`, encrypted for the host and the recovery key `admin`. The MacBook cannot decrypt these files – that is why they are edited on the host (background: [Secrets, network & access](#secrets-network--access)).

### Steps

1. `just sync <host>` – otherwise the host has an outdated `secrets.yaml`, and `pull-secrets` brings it back into the repo.
2. `just secrets <host>` – opens sops on the host (with its host key, no 1Password sign-in) and afterwards fetches the result into the repo via `pull-secrets`.
3. Always quote values: `key: "value"`, single quotes if the value contains `"` or `\`. An unquoted value may be read by YAML as a number or bool; sops-nix then aborts `setupSecrets` and **no** secret of that generation gets installed.
4. Add the NixOS side (`sops.secrets."<name>"`) in the host module, commit, deploy: `just ship <host> "<message>"`.

### What is not edited by hand

| File | Written by |
| --- | --- |
| `hosts/<host>/netbird.yaml` | `just netbird-key <host>` |
| `hosts/<host>/desec.yaml` | `just desec-key <host>` |
| `hosts/<host>/github.yaml` | `just github-key <host>` |
| `terraform/*/secrets.yaml` | sops on the MacBook with the workstation key from 1Password |

Everything that needs sops on the MacBook runs with the sign-in in front – see [just recipes](#just-recipes).

### Writing a recipe that handles a secret

A process's command line is visible to everyone on the machine (`ps`), its environment to the same user. So a secret never goes into a child's arguments or into an environment variable set for it: into `jq` through a pipe (`printf '%s' "$v" | jq -Rs …`, or `--rawfile k <(printf '%s' "$v")` – `printf` is a shell builtin, no process of its own), into `curl` as a header file (`-H @<(printf 'Authorization: Token %s' "$t")`) and a body file (`--data-binary @<(…)`), into `sops` with `set --value-stdin` or `scripts/sops-write.sh`, into a remote host on stdin (nixlab#395, nixlab#401).

## Rotate keys

What can be renewed how, and what to do afterwards. The recipes replace the old key at once – so commit and deploy right after.

| Key | Recipe | Afterwards | When |
| --- | --- | --- | --- |
| A host's NetBird setup key | `just netbird-key <host>` | deploy within 24 h | after a reinstall or lost client state |
| A host's deSEC token | `just desec-key <host>` | deploy at once, then `just desec-verify` | on suspicion, otherwise never |
| A host's GitHub deploy key | `just github-key <host>` | commit + deploy | on suspicion |
| Workstation commit signing key (1Password "nixlab commit signing") | new SSH key in 1Password, public half to `hosts/gusto/git-signing.pub` | commit, sign with the **old** key, deploy every host, then `just mac-switch` | on suspicion |
| ursalia's prebuild signing key | `just prebuild-signing-key` | commit, deploy every host before 02:30 | on suspicion |
| Tofu token for NetBird (service user `terraform`) | `just netbird-renew-token` | – | yearly |
| App secrets | `just secrets <host>` (see [Add secrets](#add-secrets)) | deploy | on suspicion |

### SSH host key (= sops recipient)

A host's age key is derived from its SSH host key. A new host key therefore also means:

1. Derive the new age key with `ssh-to-age` and replace it in `.sops.yaml`.
2. Re-encrypt the host's files with `sops updatekeys` – this needs a key that can still read them (the old host key or `admin`).
3. Put the new public key into `inventory.json`: `just inventory-collect --force <host>`. `nix flake check` (`checks.inventory-sops`) fails until the inventory and `.sops.yaml` agree.
4. Commit and deploy before the old key is gone – every host's known_hosts comes from the inventory. On gusto: `just mac-switch`.

### After a rotation

- Delete old keys at the other end (GitHub, deSEC and NetBird are handled by the recipe through Tofu).
- `just docs` if names or procedures changed.

## Software on the Macs

Everything installed on gusto – casks, Homebrew formulae, Mac App Store apps, nixpkgs packages and fonts – is listed in `hosts/gusto/apps.json`. `apps` manages it and behaves like `brew`: `apps install`, `apps uninstall`, `apps list`, `apps search`, and `apps` alone (or with a term) for the search round; `apps-list` and `apps-rm` are short forms. Installed on gusto and usable from any directory; inside the checkout `just apps …`, `just apps-list` and `just apps-rm` do the same. The background (why a data file, why the pin check) is in [macOS hosts](#software-as-data-appsjson).

### Install and uninstall, like brew

```bash
apps install neohtop
```

```bash
apps uninstall neohtop
```

`apps install` takes one or more exact names – a cask's or formula's token (or `<owner>/<tap>/<name>`), a nixpkgs attribute, an App Store app's name – and does what a pick in the round does: pin check, tap bump or tap pin if needed, entry in `apps.json`. Then it switches without asking and commits. `--cask`, `--formula`, `--nix` or `--mas` pick the source; without one, a name found in several sources is offered as a short numbered list with the recommended source first (enter takes it, `s` skips). A name with no exact match opens the search round with that name, the already resolved names in its basket. No note is asked for – `--note "…"` gives one (to every name); a nixpkgs package asks for its scope unless `--scope user|system|font` is given.

`apps uninstall` (also `apps remove`, `apps rm`) takes one or more declared names – a tap's cask by its token alone – lists them, asks once (y/N), switches without asking and commits. A **cask is zapped**: the app and its data go; a **Mac App Store** app is uninstalled on the switch. A name declared from two sources needs `--source`.

`--host` works as everywhere; on another Mac only `apps.json` changes and is committed (switch there).

### One round: add and remove

```bash
apps obsidian
```

The start term is optional (`apps` alone starts with an empty search). One round is any number of changes and ends with one switch and one commit:

```
╭──────────── search: obsidian  filter: export ─╮   ← both fields
│ filter> export                                 │   ← the active one
╰────────────────────────────────────────────────╯
  this round:  + ripgrep (nixpkgs, user)   − shottr (cask) ZAP
  enter: add / remove   tab: search ⇄ filter   ctrl-o / ctrl-y: open / copy homepage   ctrl-s: done   esc: cancel
  nixpkgs ✓ 12  Homebrew ✓ 2  App Store ✓ 10
   nixpkgs  obsidian-export   25.3.0   CLI  Rust library and CLI to export …
…
  [ Done · ctrl-s ]  [ Cancel · esc ]     shift-tab: buttons
```

- **Two fields, `tab` switches between them.** `search>` searches online; `filter>` (optional) narrows the results of that search in fzf, fuzzy, without searching again (`'word` for an exact match). A new search term empties the filter – it was for the old results. The border above shows both.
- **The search** runs as you type (from 2 characters, after a short pause) against nixpkgs (search.nixos.org, release of `nixpkgs-darwin`), Homebrew (formulae.brew.sh), the Mac App Store and the third-party taps gusto pins (offline, from their pin). A fully qualified term – `owner/tap/name`, as in `brew install --cask owner/tap/name` – also looks that one cask or formula up on GitHub when its tap is not pinned yet (see [A cask from a third-party tap](#a-cask-from-a-third-party-tap)). If search.nixos.org is down, `nix search` against the pin takes over – slower, but always there. The line above the list says what each source returned.
- **★** marks the recommended source where the same software exists more than once: for a GUI app cask before App Store before nixpkgs, for a command line tool nixpkgs before a Homebrew formula. The preview below shows description, version, licence, homepage – and for a declared entry its note. A click opens the homepage; by key, `ctrl-o` opens it in the browser and `ctrl-y` copies it.
- **Enter on a new hit adds it.** The list closes for the questions:
    1. The pin check –

        | Source | Check | If it fails |
        | --- | --- | --- |
        | nixpkgs | evaluates in the pinned `nixpkgs-darwin`, available on aarch64-darwin, not unfree | not added – it comes with the next system update; unfree: take the cask |
        | cask / formula | the `.rb` file is in the pinned tap | offers to bump `homebrew-cask` / `homebrew-core` (own commit) |
        | cask / formula from a tap that is not pinned | – (comes before the check) | shows who publishes the tap and what it downloads, then offers to pin **and trust** it (own commit) |
        | App Store | – (no pin, the store installs the current version) | – |

    2. for nixpkgs the scope: `user` (admin's `home.packages`, the default), `system` (root and every shell) or `font`;
    3. a note – why it is there, in English, like a comment in the configuration; Enter leaves it out.

    Then the list is back with the same search and filter, in the field you were in, ready for the next one. Ctrl-C during the questions skips that hit.
- **Enter on a declared entry (✓) marks it for removal** (red, struck through, `−`). Nothing is deleted yet.
- **Enter on something added or marked this round undoes it.**
- The header line lists the round: `+` green, `−` red, **ZAP** for a cask – removing a cask deletes the app *and its data* (settings, caches, containers) on the switch.

**Done** – `ctrl-s`, or `shift-tab` to the *Done* button and Enter (a click works too):

1. the round once more, then the configuration is evaluated; if that fails, the error is shown and you are back in the list;
2. casks to zap: `just mac-diff` shows them, then *Continue? [y/N]* – no takes you back to the list;
3. on gusto itself: switch? (default yes, no if something is zapped);
4. the commit follows a successful switch – or a declined one; a failed switch leaves everything uncommitted.

One commit per round, `apps.json` only: `gusto: add obsidian (cask), remove shottr (cask)`, with a list in the body; a longer round is counted in the subject (`gusto: add 3 and remove 1 apps`). A tap bump is a commit of its own before it (`flake.lock: bump homebrew-cask for …`), so is a new tap (`gusto: pin tap stablyai/homebrew-orca for orca`).

**Cancel** – `esc`, or the *Cancel* button: with changes in the round it asks *Discard N change(s)?*, then `apps.json` (and `flake.lock`, and for a new tap `flake.nix` and `configuration.nix`) are back as they were. If `apps.json` already has uncommitted changes when `apps` starts, it stops before changing anything; the same for the other files once a round would change them.

### A cask from a third-party tap

Some vendors publish their Mac app only in a tap of their own; their install line then reads `brew install --cask <owner>/<tap>/<name>`. Give `apps` exactly that name:

```bash
apps stablyai/orca/orca
```

- Once the tap is pinned, its casks and formulae show up in every search like the others; the search reads them from the pin, without the network. In `apps.json` they are `"<owner>/homebrew-<tap>/<name>"`, e.g. `stablyai/homebrew-orca/orca`.
- A tap that is not pinned yet is found only through the fully qualified name; the hit is marked *tap not pinned*. Enter on it shows who publishes the tap (GitHub owner, verified or not, age of the repository, last push) and the URLs the cask downloads from, and asks *Pin stablyai/homebrew-orca as flake input stablyai-orca-tap for gusto and trust it?*
- **Yes** adds the input to `flake.nix` (after the last tap input, with a generated comment – rewrite it if the reason deserves more), the line `nix-homebrew.taps."stablyai/homebrew-orca" = inputs.stablyai-orca-tap;` to `hosts/gusto/configuration.nix` and runs `nix flake lock`. Then the usual pin check and the note follow. Because the start term named exactly this cask, the round ends right there – no return to the list, no *Switch?* question: summary, evaluation, `just mac-switch`, then the tap as a commit of its own (`flake.nix`, `flake.lock`, `configuration.nix`) before the one of `apps.json`. The same holds for `apps owner/tap/name` whose tap is already pinned. A round with a removal still asks before the switch.
- **Every pinned tap is trusted** (`brew trust`, [macOS hosts](#homebrew-one-policy-for-both-macs)): a cask runs its install code as you. Check the publisher before saying yes.
- From then on `just mac-upgrade` bumps the new input with the others – it finds every tap input in `flake.lock` by itself.

Removing the last cask of a tap leaves the tap pinned and trusted; take it out by hand (input, `nix-homebrew.taps` line, `nix flake lock`).

### Remove one thing directly

```bash
apps-rm shottr
```

The short form of `apps uninstall` (above): one y/N, switch, commit; a cask is zapped. If a name is declared from two sources, choose with `--source`, e.g. `apps-rm obsidian --source nixpkgs`.

### List

```bash
apps-list
```

By source, with the date it came in and the note.

### By hand

`apps.json` can be edited directly (the editor completes fields through the schema the file references), then `just mac-diff` and `just mac-switch`. Mistakes show up on evaluation with the complete list of problems; `nix build .#checks.aarch64-darwin.darwin-apps` checks the file alone.

Not in `apps.json`:

- **A new third-party tap** – it is a flake input: `apps <owner>/<tap>/<name>` adds it (above); by hand, add the input in `flake.nix` and `nix-homebrew.taps."<owner>/homebrew-<tap>" = inputs.<input>;` in `hosts/gusto/configuration.nix`, then `nix flake lock`. Its casks and formulae are then `"<owner>/homebrew-<tap>/<name>"` in `apps.json`.
- **A tool with configuration** – `programs.<tool>` in `hosts/gusto/home.nix` (zsh, git, tmux, …).

### Which checkout, which Mac

The commands change the nixlab checkout (or worktree) the current directory is in; anywhere else the one in `DARWIN_APPS_REPO` (`~/Projects/homelab/nixlab`, set in `home.nix`), or `--repo <path>`; a checkout counts if it has `.darwin-apps.json` at its root. They are the package `darwin-apps` from [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps), installed through `home.nix` – a change to the tool itself arrives with the next `just mac-switch`; `just apps*` always runs the working copy's version.

The host defaults to gusto; `--host zorlock` works provided the host has `darwinApps.file` set – zorlock does not today. For a Mac other than the one you are on, the round commits without switching; then `just push` and `just mac-switch <host>`.

## Hotfix a package

When nixpkgs ships a version with a security hole or a bug and the fix is not in our pin yet, we pin the package ourselves – but through `hotfix` from [`modules/hotfixes.nix`](modules/hotfixes.nix), not with a bare `overrideAttrs`. This is mandatory: every override whose comment would say "drop this once nixpkgs has …" is a `hotfix`. `hotfix` applies the override only while nixpkgs still needs it, and warns once it no longer does.

Why: the nightly auto-upgrade moves `nixpkgs` and `nixpkgs-unstable` on its own. A hand-written pin goes stale unnoticed, and as soon as nixpkgs is past it, it pins an *older* version. That is what happened to the paperless 3.3.2 bump on ursalia: unstable had shipped 3.3.2 for a while before anyone noticed. The warning is our addition; the rest is snowball's work, see [Credits](#credits).

### When the hotfix switches itself off

`hotfix` returns the nixpkgs package unchanged and warns as soon as one of these holds:

- `pkg.version` ≥ `fixedVersion` – nixpkgs has updated, or
- one of `pkg.patches` has `fixPatch` in its file name – stable has backported the fix as a patch without raising the version (the usual case for CVEs on a stable release), or
- `fixedWhen` is true – for a fix that no version number marks. Pick a test that flips in the same nixpkgs commit as the fix; e.g. "the package's own `pythonRelaxDeps` lists the dependency the hotfix relaxes".

Every hotfix needs `fixedVersion` or `fixedWhen` (or both); `fixPatch` only adds to them.

The override itself, src hash included, is no longer evaluated after that.

### Package from the host's nixpkgs: overlay in `modules/hotfixes/`

For packages from the normal `pkgs` of a NixOS host (sudo, openssh, nginx …). Every file in `modules/hotfixes/` is loaded as an overlay on **every** NixOS host – but not on the Macs, which do not get `modules/*.nix`.

```nix
# modules/hotfixes/sudo.nix
# CVE-2025-32463: chroot option lets local users run code as root.
hotfix: final: prev: {
  sudo = hotfix {
    name = "sudo CVE-2025-32463";
    pkg = prev.sudo;
    fixedVersion = "1.9.17p1";
    fixPatch = "CVE-2025-32463";
    override = pkg: pkg.overrideAttrs (old: rec {
      version = "1.9.17p1";
      src = final.fetchurl {
        url = "https://www.sudo.ws/dist/sudo-${version}.tar.gz";
        hash = "sha256-…";
      };
    });
  };
}
```

`fixPatch` is optional; it only makes sense where the nixpkgs patch will have a recognisable name (CVE number). Fill in the hash: first leave `lib.fakeHash`, then copy the right value from the build error.

An own package (`pkgs.nixlab.<name>`, `pkgs/default.nix`) is overridden inside its scope; the own overlay comes before the hotfix overlays:

```nix
hotfix: final: prev: {
  nixlab = prev.nixlab.overrideScope (f: p: {
    garage-ui = hotfix { name = "…"; pkg = p.garage-ui; fixedVersion = "…"; override = pkg: …; };
  });
}
```

### Package from a different nixpkgs: `hotfix` in the host module

Packages from `inputs.nixpkgs-unstable.legacyPackages.${system}` (paperless, Grist, …) do not see the overlays. There, `hotfix` is used as a module argument:

```nix
{ pkgs, inputs, hotfix, ... }:
let
  unstable = inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  paperless = hotfix {
    name = "paperless-ngx GHSA-…";
    pkg = unstable.paperless-ngx;
    fixedVersion = "3.4.1";
    override = pkg: pkg.overrideAttrs (finalAttrs: prev: { version = "3.4.1"; src = …; });
  };
in
```

### Overrides that are meant to stay

Not every override is a hotfix. A local patch upstream will not take, a build variant, tests switched off – these stay plain overrides (`overrideAttrs`, `override`), and their comment says they are permanent rather than "drop once …". Current examples: paperless without its test suites (`hosts/ursalia/paperless-v3.nix`), mactop bound to localhost (`hosts/zorlock/monitoring.nix`), the Proxmark5 build (`pkgs/proxmark3-pm5.nix` in admin/nix-proxmark5), the Crockford patch in `pkgs/chhoto-url.nix`.

The Macs do not load `modules/hotfixes.nix`; a hotfix there would need the module added to their configuration first.

### Where the warning shows up

It is an evaluation warning:

```
evaluation warning: hotfix "sudo CVE-2025-32463" is no longer needed: nixpkgs' sudo has version 1.9.17p1 (fix in 1.9.17p1) - remove it
```

It appears with every `just ship`, `nixos-rebuild` and `nix eval` of the host – and on the pull hosts in the nightly upgrade's journal, where nobody reads it:

```bash
journalctl -u nixos-upgrade --since today | grep 'hotfix "'
```

Then delete the file in `modules/hotfixes/`, or remove the `hotfix { … }` from the host module, and deploy.

### Credits

The pattern – version comparison, detection of a backported CVE patch, one overlay per file that is loaded automatically – is by snowball ([BBBSnowball](https://github.com/BBBSnowball)), who offered it for reuse: [`hotfixes/` in BBBSnowball/nixcfg](https://github.com/BBBSnowball/nixcfg/tree/35264a74189686e8ce0231b4752f85225d0c9e00/hotfixes). Our version adds the warning and the `hotfix` module argument for packages from another nixpkgs.

## Update a container image

The few services that run as Podman containers (on ursalia: Bambuddy, HealthLog, ph-intercept, the ESPHome builder) pull their images by digest, not by tag. A tag such as `latest` or `1.3.1` is whatever the registry says it is today; a digest is the content itself, just as a fetcher's hash is in Nix. Nothing updates on its own: there is no `podman auto-update` and no auto-update label. [`modules/container-pins.nix`](modules/container-pins.nix) refuses to evaluate a host that has either (admin/nixlab#305).

### Where the pins are

`hosts/<host>/container-images.json`, one entry per container:

```json
"healthlog": {
  "image": "ghcr.io/mbombeck/healthlog",
  "tag": "v1.47.6",
  "digest": "sha256:2f88…",
  "source": "https://github.com/MBombeck/HealthLog"
}
```

`tag` only says which tag the digest was read from. What gets pulled is `image@digest`. `source` is where the version check looks for releases.

### How a new version shows up

The weekly version check on zorlock lists every pin as a target of kind `container`, with the tag as the pinned version, and compares it with the newest stable GitHub release of `source`. A newer release appears there as `update`, with its release notes.

Every pin with a GitHub `source` is also watched by [`modules/pinned-releases.nix`](modules/pinned-releases.nix) as `container-<name>`: once a newer stable release has been out for a week, `PinnedPackageNewerRelease` fires ([#553](https://github.com/admin/nixlab/issues/553)). Once a day the same module (writer `pinned-advisories`) also compares the tag with the published GitHub security advisories of `source`; an affected tag fires `PinnedPackageAdvisory` without a waiting period ([#649](https://github.com/admin/nixlab/issues/649)). OpenInvento is built on the host from upstream's main and has no release to compare with.

### Bump

```bash
just container-bump ursalia healthlog
```

It takes the newest release tag (`1.2.3` or `v1.2.3`: no betas, dev builds or per-architecture tags), reads its digest with skopeo and writes both into the JSON. It prints the old and new tag and where the release notes are. To pin a particular tag, give it as the third argument: `just container-bump ursalia bambuddy 1.3.0`. Nothing on the host changes yet.

Then read the release notes, commit and deploy:

```bash
just deploy ursalia
```

Per service, before deploying:

- **HealthLog**: migrations are forward-only. The container writes a pg_dump to `/var/lib/healthlog/backups` before migrating, so the way back is reverting the bump and restoring that dump.
- **Bambuddy**: also migrates on start; the way back is reverting the bump plus the nightly pg_dump.
- **ESPHome builder**: the Home Assistant add-on updates itself and runs ahead until the next bump. Its version-match policy has to stay at "release" (Settings > Send builds), which accepts any stable release on the builder's side.

### A new container

Add an entry to the host's `container-images.json` (the recipe needs `image` and `source` in it; take `tag` and `digest` from `just container-bump`), import `modules/container-pins.nix` in the container's file, and set `image = config.services.containerPins.images.<name>.ref`. An image built on the host itself sets `pull = "never"` instead (OpenInvento).

## Test a branch on a host before merging

A topic is deployed from its worktree to a host and merged into main only once it works there. Without precautions that lasts until 04:00: the nightly upgrade builds `/etc/nixos` – that is, main – and quietly switches the host back. A `just deploy` from another topic does the same. `just try` therefore sets a **hold** on the host that every way back to main honours ([`hold.nix`](https://github.com/tioan/nixos-git-deploy/blob/v0.1.0/modules/hold.nix) from the input [git-deploy](https://github.com/tioan/nixos-git-deploy)).

### Flow

From the topic's worktree, in a real terminal – the recipes need SSH and do not work via `!` in the Claude app:

```bash
cd .worktrees/<topic>
git rebase origin/main
just try ursalia
```

`just try <host>`:

1. refuses with uncommitted changes (the hold names a commit), on main, or when the branch is not based on the current `origin/main` – otherwise the test would roll back what others merged meanwhile;
2. refuses when **another** branch already holds the host (the same branch may deploy again);
3. builds on ursalia and switches like `just deploy-push`;
4. writes `/etc/nixos-hold` on the host: branch, commit, time, from where.

If it works, merge and deploy:

```bash
git switch main && git merge --ff-only <topic> && git push
just deploy ursalia
```

`just deploy` (`rebuild`, to be exact) sees that the held commit is now in `/etc/nixos`, lifts the hold and builds as usual.

If it does not: back to main with

```bash
just release ursalia
just deploy ursalia
```

### With automatic rollback: `just try-confirm`

For changes that can cut the host off – network, NetBird, SSH, firewall – there is a variant with a dead-man switch:

```bash
just try-confirm ursalia        # 5 minutes to confirm
just try-confirm ursalia 10     # 10 minutes
```

1. Same checks and build as `just try`, but nothing is switched by nixos-rebuild.
2. On the host, a timer is armed first: after the deadline it switches back to the generation that is running now.
3. Then the branch is activated with `switch-to-configuration test`, as a unit of its own on the host – the activation survives a dropped SSH session. `test` leaves the boot default alone: a reboot or a hang also ends up in the old generation.
4. The workstation waits until it reaches the host over the mesh again and the activation has finished, and asks **Keep it? [y/N]**.
5. Only `y` stops the timer, sets the system profile and boot entry and writes the hold as `just try` does. Anything else – `n`, no answer, no connection – and the host rolls itself back at the deadline (`n` does it right away).

When the host answers under a different name afterwards (a rename), `via` names the address to deploy to; the confirmation always goes to `<host>.peer.homelab.example`. That was the case at ursalia's cut-over (2026-10-29), when the NUC still answered as ursalia-next:

```bash
just try-confirm ursalia 10 root@ursalia-next.peer.homelab.example   # or via=root@…
```

#### Back by reboot: `rollback=reboot`

After a change of the network stack, switching back can leave state of both generations behind – addresses, routes, links the new manager created. For that there is a second way back ([#664](https://github.com/admin/nixlab/issues/664)):

```bash
just try-confirm tummi 10 rollback=reboot
```

When the deadline passes (or the answer is `n`), the host reboots instead of switching back. As with switching back, the reboot waits for an activation that is still running. It only lands in the old generation because the activation with `switch-to-configuration test` leaves the boot default alone. So before arming, the host checks where a reboot would lead and refuses unless it is the running generation:

- `/nix/var/nix/profiles/system` must be the running generation (otherwise there was a `boot` or `switch` since).
- systemd-boot and lanzaboote (aldrin, grammi, tummi, ursalia): the default entry according to `bootctl list` – one-shot entry and `bootctl set-default` included – must have `init=<running generation>/init`.
- GRUB (zummi): `grub.cfg` boots entry 0, `grubenv` has no `next_entry` (`grub-reboot`), and the first entry has `init=<running generation>/init`.
- Any other boot loader: refused.

It does not check that the reboot gets through without a person: the NUCs unlock via TPM, the VMs have no LUKS. After `y` it is the same as in the default mode – timer off, system profile and boot entry set, hold written. It does not confirm once the host is already shutting down.

For a change of the network stack, use `rollback=reboot`: the default mode is not enough. Rehearsed on tummi (dhcpcd → networkd, [#664](https://github.com/admin/nixlab/issues/664), 2026-11-27), switching back twice left networkd state behind, and rebooting twice started clean:

- Once, systemd started `systemd-networkd` again from its socket right after the switch had stopped it, from a unit that no longer existed. That networkd runs without any `.network` file and with the default `networkd.conf`, which would also manage NetBird's routes and rules.
- Both times the unplugged cable port stayed up with a link-local address until the next boot.

If such a try ended with the default mode by mistake, a plain reboot cleans up.

The answer is what proves a person reached the host after the change, so `try-confirm` refuses to start without a terminal on stdin – a piped `y` would confirm blind. Before the activation and again before confirming, it checks that the rollback timer is armed; if the new generation runs without it, it stops with a loud error and the command to go back by hand ([#368](https://github.com/admin/nixlab/issues/368)). The host side is tested in VMs, the reboot mode with a real boot loader (systemd-boot and GRUB): `just test-vm try-confirm`.

The pattern – apply, check from outside, keep only when confirmed within a deadline, revert otherwise – comes from snowball (BBBSnowball): [`firewall-update.sh`](https://github.com/BBBSnowball/nixcfg/blob/35264a74189686e8ce0231b4752f85225d0c9e00/hosts/sonline0/firewall-update.sh) does it for iptables rules; `try-confirm` does it for a whole NixOS generation.

#### Second net: the watchdog

The timer only fires at the deadline. When a try cuts the host off completely, a second net takes the same way back sooner ([#664](https://github.com/admin/nixlab/issues/664), [`try-confirm-watchdog.nix`](https://github.com/tioan/nixos-git-deploy/blob/v0.1.0/modules/try-confirm-watchdog.nix)). It runs on every NixOS host and only while a try is open:

- **What it watches:** two servers on the mesh (grammi, ursalia, aldrin – never the host itself) and the next hops of the IPv4 and IPv6 default routes (on the VMs the on-link gateway and `fe80::1`). The mesh names are resolved and every target is pinged once when the try is armed. Targets that do not answer then are left out (on cuckoosegg and remote-collector, which reach no server in the mesh, the gateway stays); if none answers, there is no watchdog. Afterwards it pings the addresses only, so broken DNS alone does not count as cut off.
- **When it fires:** when **none** of the targets has answered for 3 minutes (one round every 10 s, 2 s per ping). A single peer that is down or a brief outage changes nothing. A try with less than 5 minutes (cut-off + 2 min) gets no watchdog.
- **What it does:** a journal line (`journalctl -u nixos-confirm-watchdog`, also `-b -1` after the reboot) and then the same as the answer `n`: it starts `nixos-confirm-rollback.service` and stops the timer. With `rollback=reboot` the host reboots into the old generation, otherwise it switches back – in both cases after an activation that is still running has finished.
- **Armed and disarmed with the timer:** the arm script starts the watchdog of the **running** (old) generation as a transient unit `nixos-confirm-watchdog.service`, bound to the timer (`BindsTo=`). It ends when the timer fires, on `n`, and on `y` – the keep script stops it explicitly before the timer and refuses to confirm if it is still there. A switch does not touch it, a reboot ends it.
- **Only from the running generation:** a host gets it once a generation with the module is running there (after its deploy); a try of a branch that brings it along runs without one.

`just try-confirm` shows it in its first line, e.g. `armed (reboot): back to … at 14:02:10 unless confirmed - watchdog on <peer address> … after 180s`; without one it says why (`no watchdog: …`). The VM test covers an open try cut off (reboot into the old generation before the timer), a confirmed try (no watchdog any more) and an outage shorter than the cut-off (nothing happens).

#### Snapshot before and after: `just net-snapshot`

For a change of the network stack ([#664](https://github.com/admin/nixlab/issues/664)), keep the host's network state before the change and compare it with the state after:

```bash
just net-snapshot tummi before        # before try-confirm
just try-confirm tummi 10 rollback=reboot
just net-snapshot tummi after         # in a second terminal, before answering y
just net-diff tummi before after
```

A snapshot holds `ip -j addr`, the IPv4 and IPv6 routes of every table, both rule lists, `resolvectl status` and the NetBird status. They are stored under `.net-snapshots/<host>/<UTC time>[-label].json` in the main checkout, also when the recipe runs from a worktree. The directory is gitignored: the snapshots contain public addresses and the IPv6 prefix of the home line.

From NetBird only an allowlist leaves the host: the host's own address, name, networks and DNS servers, whether management and signal are connected, and per peer its name, address, networks, state and connection type. Keys, ICE endpoints, relay addresses, handshake times, counters, events and the profile name are dropped on the host itself (`scripts/net-snapshot.sh`). Anything a newer NetBird adds is dropped too.

`just net-diff` compares the two snapshots after normalising them (`scripts/net-snapshot-normalize.jq`). It prints `same state` and exits 0 when nothing differs. Each argument is a file, a file name in the host's directory or a label (the newest snapshot with it); without arguments it compares the two newest. Before the diff it prints how many NetBird peers are connected in each snapshot. Ignored because they change without the state changing:

- time and generation of the snapshot, interface indexes (also in resolvectl's `Link N`)
- address lifetimes and `protocol` (`kernel_ll` appears once networkd has touched a link)
- temporary IPv6 addresses and their routes in the `local` table
- the `protocol` of routes (static, dhcp, ra, kernel – #664 expects only this to change) and their `expires`
- the gateway of router-advertised (`ra`) routes other than the default route: with several routers advertising one prefix (a Thread network's border routers) it is whoever advertised last. The route itself is still compared; shortly after a boot it can be missing – then take another snapshot a little later
- resolved's `Current DNS Server`, which moves between the DoT servers
- connection state and type of NetBird peers (lazy connections go idle)
- the order of lists

Expected diffs that remain: on the hosts that come from dhcpcd (tummi, ursalia), the SLAAC address can change, because dhcpcd and the kernel generate the stable address differently. dhcpcd also sets `noprefixroute` on its addresses, networkd does not. The check `nix build .#checks.<system>.net-snapshot` runs the host script against stand-ins (no NetBird field outside the allowlist) and the normalisation against sample snapshots.

### What honours the hold

| Path | With a hold |
| --- | --- |
| nightly `nixos-upgrade` | skipped (`ExecCondition`, not a failure): no flake update, no switch, no reboot. If the held commit has reached `/etc/nixos` meanwhile, it lifts the hold and runs. |
| `just rebuild`/`deploy`/`ship`/`deploy-all` | refused, unless the held commit is in the freshly pulled `/etc/nixos` – then the hold goes and the deploy runs |
| `just deploy-push <host>` | the same rule against the local checkout's `HEAD`; it refuses uncommitted changes, so `HEAD` is what gets deployed, and stops when it cannot ask the host for its hold (only a host without `nixos-hold` at all, a fresh one at its bootstrap, counts as unheld) |
| ursalia's nightly push to cuckoosegg | skipped, unless the held commit is in ursalia's `/etc/nixos` |

The rule is the same everywhere: a hold blocks as long as what is about to be deployed does not contain the held commit. A **rebase merge** rewrites the commit – then nothing recognises the merge, and the hold has to go with `just release <host>`.

### cuckoosegg

`just try cuckoosegg` works the same way, the hold lives on cuckoosegg. After the merge there is no `just deploy cuckoosegg`: either ursalia's push at 06:30 takes over once ursalia's checkout has the merge (`just deploy ursalia` or `just sync ursalia`), or right away from main with `just deploy-push cuckoosegg`.

### Seeing who holds what

- `just holds` – every NixOS host at once
- login shell on the host – a warning line, after 48 h with a pointer to `just release`
- Grafana "Homelab / Hosts Overview", panel **Deploy holds (just try)** – metric `nixlab_deploy_hold_since_seconds{branch,commit}`, orange while a hold exists, red after 48 h. The lab has no real alerting; the panel is the reminder.

### Limits

- **Tofu** (`netbird-apply`, `desec-apply`, `pocketid-apply`) has one state and is applied from main only. A topic that changes Tofu cannot be tested ahead this way.
- **Macs** (gusto, zorlock) are not covered – they have no nightly upgrade that would roll back.
- **Two topics on one host** at the same time do not work: the second `just try` refuses until the first is merged or released.
- A host from before the hold module knows no hold; the first `just try` on it brings the module along.
- **`try-confirm` and the nightly upgrade:** there is no hold until the confirmation. If the deadline spans 04:00, `nixos-upgrade` builds main. If the branch changes the hostname, it even builds main for the *new* name – at ursalia's cut-over (2026-10-27) the NUC booted the M720q's configuration that way. Set `nixos-hold set` first, or don't test into the night. With `rollback=reboot` such an upgrade also sets the boot default anew; the reboot then lands in what it built.

## Build for aarch64-linux

The lab has no ARM server. Builds for `aarch64-linux` – a package for an ARM board, `nixpkgs-review` on aarch64, an image – run in a NixOS VM on **zorlock**: nix-darwin's Linux builder (`nix.linux-builder`), native aarch64 under QEMU with Apple's hypervisor, 6 cores, 8 GiB RAM (admin/nixlab#793). Chosen on 2026-12-02 over buying hardware: a Raspberry Pi or an RK3588 board is an order of magnitude slower than the M6.

### Build

From gusto, in a real terminal (SSH to zorlock with the YubiKey):

```bash
nix build --eval-store auto --store ssh-ng://zorlock <installable>
```

for example `nixpkgs#legacyPackages.aarch64-linux.hello`. The flake is evaluated on gusto, the build runs on zorlock: its nix-daemon hands every `aarch64-linux` derivation to the VM. That works as an ordinary, untrusted client – nothing in `trusted-users` changes. The result stays in zorlock's store; `nix copy --from ssh-ng://zorlock <path>` fetches it if it is needed on gusto.

Large `nixpkgs-review` runs still belong on gusto, not zorlock: their results would fill the disk Ollama and paperless-gpt need.

### The VM runs only while it is used

Ollama needs most of zorlock's 32 GB and evicts models when free RAM runs low, and QEMU keeps guest memory it once touched until the VM stops. So the VM is not running all the time (`modules/darwin/linux-builder-on-demand.nix`):

- **Start:** the nix-daemon connects to `linux-builder` on `127.0.0.1:31022`. A socket-activated launchd job listens there, starts the VM if it is down, waits for the guest's sshd and passes the connection on to QEMU (`127.0.0.1:31023`). The first build after a pause waits for the boot, about 10–30 seconds.
- **Stop:** a watchdog looks every minute; after 15 minutes without a connection to the VM it stops it.
- **Disk:** ephemeral – wiped at every start, so nothing piles up inside the VM.

Both log to `/var/log/linux-builder-on-demand.log` on zorlock (`proxy: starting the VM`, `idle: … stopping the VM`). The guest system is the one cache.nixos.org has built; only QEMU's port forward differs, bound to `127.0.0.1` – nixpkgs' default listens on every interface.

| Recipe | What it does |
| --- | --- |
| `just builder-status` | Whether the VM job runs, its pid, and whether a QEMU process is left |
| `just builder-up` | Start the VM ahead of a batch of builds, through the proxy (counts as activity) |
| `just builder-down` | Stop the VM now instead of after 15 minutes |

The recipes are optional; a build starts the VM by itself.

### Pitfalls

**Never test with `--rebuild` or `--check`.** Nix builds check mode on the machine that runs the build and never asks a remote builder – zorlock then answers:

```text
error: Cannot build '…-hello-2.12.3.drv'.
       Reason: platform mismatch
       Required system: 'aarch64-linux'
       Current system: 'aarch64-darwin'
```

Without `--rebuild`, `hello` would only come from the cache and not test the VM either. To test the VM, build something no cache has:

```bash
nix build --eval-store auto --store ssh-ng://zorlock --print-out-paths --impure --expr 'derivation { name = "builder-test-${toString builtins.currentTime}"; system = "aarch64-linux"; builder = "/bin/sh"; args = [ "-c" "echo ok > $out" ]; }'
```

**The warning `ignoring the client-specified setting 'store'`** comes from zorlock's daemon echoing gusto's client settings and is harmless. The same goes for `builders`: it is a restricted setting, so gusto's empty `builders =` does not reach zorlock.

**`--builders` from gusto does not help either** – also restricted for an untrusted client. The VM is used because zorlock's own `/etc/nix/machines` lists it.

## Test a restore

A backup is only as good as the last restore that worked. `just restore-test <host>` brings grammi or zummi back from its restic backup into a throwaway VM on ursalia and measures how long that takes – from an empty disk until the services answer. It needs nothing but this repository and the recovery key `admin`, the same as after losing the host for real.

### Run it

From a checkout, in a terminal where `op` is signed in (`op whoami`; otherwise `eval "$(op signin)"`):

```bash
just restore-test grammi isolation
just restore-test grammi
just restore-test zummi
```

- `isolation` is the rehearsal: the VM boots and has to prove it reaches nothing. No secret is involved. Run it first after changing [`tests/restore/vm.nix`](https://github.com/admin/nixlab/blob/main/tests/restore/vm.nix).
- Without a mode it is the restore. 1Password asks for the `admin` key right at the start (`op://<vault>/<item>/password`, other reference via `NIXLAB_ADMIN_AGE_KEY`).
- About two minutes per host. Repeat after changing a host's backup paths, its databases, or a service's data directory, and otherwise every few months.

### What happens

1. **Build:** `lib.restoreTest.<host>` – the host's own configuration plus [`tests/restore/vm.nix`](https://github.com/admin/nixlab/blob/main/tests/restore/vm.nix) – is built on ursalia as a QEMU VM.
2. **T0:** the VM starts with an empty disk. Its services come up empty or fail on missing secrets, like after a reinstall.
3. **While it boots**, on ursalia: the `admin` key decrypts `restic_password` and the S3 key from the repository's `hosts/<host>/secrets.yaml`; restic restores the newest snapshot. The `admin` key is deleted again right after.
4. **Isolation:** the VM must reach neither ursalia, the internet nor aldrin's S3, and neither NetBird nor the restic timers may run – checked before any secret goes into the VM. The check proves itself on the VM's own sshd.
5. **Secrets:** the restored SSH host key must match `inventory.json`; in the VM, sops-nix then decrypts every secret of the host with it.
6. **Data:** grammi – fresh Postgres cluster, `pg_dumpall` dump loaded, mealie, Grist, Grafana, logchef and NetBird state in place. zummi – the pocket-id database from the consistent `.backup` copy and the Let's Encrypt account.
7. **Checks:** every service has to answer over HTTP; pocket-id's JWKS must hold a key (proves the encryption key fits the database). Then counts (users, peers, documents, OIDC clients) in the VM next to the same counts on the live host – read-only there.
8. **Cleanup:** VM and tmpfs are deleted. Should the recipe die halfway, the VM stops itself after 2 h and a timer deletes the tmpfs after 3 h.

### Isolation

The VM runs the host's real configuration with real secrets. That is safe only because it cannot send a single packet: QEMU's user network with `restrict=on` (`virtualisation.restrictNetwork`). The only way in is SSH on ursalia's loopback, with a key that exists only for this run. Its disk, the restored host key and every decrypted secret live under `/run/restore-test/<host>` on ursalia, a tmpfs – they never touch a disk. The hostname stays the real one, because the modules pick the sops files by it; without a network it shows up nowhere.

### Result 2026-11-02

| | grammi | zummi |
| --- | --- | --- |
| Build (from the cache) | 17–24 s | 14–20 s |
| VM up | 12 s | 13 s |
| Backup fetched | 2 s (65.7 MiB) | 2 s (5.2 MiB) |
| Secrets decrypted | 22 s (29/29) | 19 s (13/13) |
| Data in place | 29 s | 48 s |
| **RTO: services answer** | **38 s** | **48 s** |
| Counts restored / live | NetBird peers 15/15, users 6/6; mealie users 3/3; Grafana users 3/3; Grist documents 6/6 | users 4/4, OIDC clients 13/13, ACME files 3/3 |

Not measured: renting a replacement machine, installing NixOS on it, pointing DNS to it. The RTO above is the part after that.

### What the test found

1. **zummi's backup held no pocket-id database** – in none of the 22 snapshots from 2026-08-10 to 2026-11-02. The unanchored `"*.db"` exclude also matched the `.backup` copy. Fixed the same day (anchored to the data directory).
2. **grist needs pocket-id to start** (OIDC discovery at `auth.homelab.example`): with grammi and zummi both gone, zummi comes back first.
3. **netbird-server needed `pkgs.netbird.io` to start** – it asked for the current GeoLite file every time, although the files are in the backup. Since 2026-11-22 (#82) it starts from the files on disk (`disableGeoliteUpdate` in `hosts/grammi/netbird.nix`), and the test no longer lists it as blocked: a server that does not answer offline fails the run. Proven on 2026-11-22: netbird-server answered in the network-less VM, 50 s after T0, with peers and users complete. Whether upstream has newer files is checked daily (`hosts/grammi/netbird-geolite.nix`, alerts `NetbirdGeolite*`); refresh with `just netbird-geolite-refresh`, which restarts netbird-server.
4. **Only numeric owners:** restic keeps uids, not names, and `/var/lib/nixos` (the uid map) was in no backup, so a reinstalled host handed out uids anew and the test chowned each service's files by name. Since 2026-11 (#81) grammi, zummi and ursalia back up `/var/lib/nixos`. Restore it **before the host's first activation**: NixOS reads `uid-map`/`gid-map` only when it creates a user, one already in `/etc/passwd` keeps its number. The test's VM has booted already, so it drops the users numbered differently and lets the activation create them again from the restored maps, then checks every number. The restored files are not chowned any more; only what the VM's first boot created under its own numbers is handed over to the new ones, which a real reinstall never has.
5. **Where pocket-id's database goes** (`data/` in its working directory) is in no backup; the copy keeps its file name only.

## Repository layout

One flake, `nixosConfigurations` for seven hosts plus `darwinConfigurations` for the two Macs (zorlock, gusto) and two `devShells`: one for working on the repo, one with dnscontrol for the DNSControl repo. Every host is built by `mkHost` or `mkDarwin` (`lib/hosts.nix`) from its profiles (`profiles/*.nix`) and the modules only it has; a profile it does not import is missing with the reason in a comment next to it.

| Path | Contents |
| --- | --- |
| `flake.nix` / `flake.lock` | Inputs, host definitions, packages, `lib.topology`, `lib.inventory`, `checks` |
| `lib/hosts.nix` | `mkHost` and `mkDarwin`: profiles + own modules + `hosts/<host>/configuration.nix`, module arguments `inputs` and `inventory` |
| `profiles/` | Module lists several hosts share: `common`, `pulled`, `public-vm`, `services`, `home-nuc`, `docs-site`, `darwin` |
| `modules/` | The modules shared by the hosts, one file each; what each does and its options: [Modules](#modules) |
| `modules/darwin/` | For the Macs: `apps-lab.nix` (the lab's part of the input `darwin-apps`: Homebrew policy and apps file) and `sounds.nix` on both, plus `acme-caa.nix`, `restic-lab.nix` and `linux-builder-on-demand.nix` on zorlock |
| `hosts/gusto/` | The workstation: `configuration.nix` (system, casks, macOS settings), `home.nix` and `ssh.nix` (home-manager), `ssh/*.pub` (public halves of the 1Password SSH keys) |
| `.envrc` | direnv: loads the flake's devShell (sops, age, tofu, …) in the checkout |
| `hosts/<host>/` | `configuration.nix`, hardware, service modules, sops files (`secrets.yaml`, `netbird.yaml`, `desec.yaml`) |
| `pkgs/` | Own packages, listed once in `pkgs/default.nix`: on every host as `pkgs.nixlab.<name>` (the flake's `overlays.default`), on the workstation as `nix build .#<name>`. Hosts never call a package file themselves (`checks.own-packages`) |
| `terraform/netbird/` | OpenTofu: NetBird account, policies, DNS zones, reverse proxy services, people/groups (incl. Pocket ID) |
| `terraform/desec-tokens/` | OpenTofu: narrowly scoped deSEC tokens per host for DNS-01 |
| `terraform/github/` | OpenTofu: the repositories `nixlab` (private) and `nixlab-docs` (public), deploy keys per host |
| `terraform/garage/` | OpenTofu: buckets, keys and permissions in Garage on aldrin (lifecycle rules by hand) |
| `topology.nix` | Generates the Grafana topology dashboard from the host configs |
| `inventory.json` / `lib/inventory-lab.nix` | Lab inventory (every machine: kind, site, uplink, relations, unlock) and its validation, see [Inventory](#inventory) |
| `inventory.schema.json` | JSON Schema for editing `inventory.json`, generated |
| `tests/` | Tests evaluated by `nix flake check` (`inventory-lab.nix`) |
| `justfile` / `just/` | All operational workflows (`just --list`): the `justfile` holds the shared settings (`hosts`, `mesh`) and imports `just/<area>.just` – deploy, mac, inventory, docs, tests, tofu (desec-\*, …), netbird-\*, secrets; longer shell lives in `scripts/` |
| `docs/` | This project documentation: pages under `site/{de,en}/`, Zensical config, build (`build.sh`, `site-src.sh`, `assemble.py`, `gen-reference.py`, `gen-llms.py`), the private site's package (`package.nix`) and what it would otherwise load from third parties – fonts, glightbox (`assets.nix`), install guides (ursalia, cuckoosegg, gusto), drafts of upstream issues |
| `dnsconfig.js` | Symlink into the separate DNSControl repo – public DNS records live there |
| `.sops.yaml` | age recipients per host, `admin` (offline recovery) and `workstation` (1Password) |

## Where do I change what?

Which file is responsible for which change, how often that happens, and what to do afterwards.

| What | Where | How often | Afterwards |
| --- | --- | --- | --- |
| A service, package or option on one host | `hosts/<host>/*.nix` | often | `just ship <host> "…"` |
| Something for all hosts | `modules/*.nix` | now and then | `just ship-all "…"`; new module: public or in `docs/modules-private.txt`? |
| A name behind the reverse proxy (grammi) | `hosts/grammi/proxy-services.json` | rarely | CNAME in DNSControl, deploy grammi, `just netbird-apply` |
| A mesh-only name | `terraform/netbird/mesh-services.tf` | rarely | `just netbird-apply` |
| Who may read the private docs | group `admin-workstations` (`terraform/netbird/subraum.tf`, peer names) | rarely | `just netbird-apply`, commit `admin-peers.json`, deploy aldrin and ursalia |
| NetBird policies, groups, people, routes | `terraform/netbird/*.tf` | rarely | `just netbird-plan`, `just netbird-apply` |
| Who may use the exit nodes | Pocket ID group `exit-nodes` (auth.homelab.example) | rarely | `just netbird-apply` |
| Public DNS records | DNSControl repo (`dnsconfig.js`) | rarely | `dnscontrol preview`, `dnscontrol push` there, commit |
| What a deSEC token may do | `terraform/desec-tokens/main.tf` | rarely | `just desec-apply` |
| Repositories, deploy keys | `terraform/github/` | rarely | `just github-plan`, `just github-apply` |
| Version of an automatically updated input | `flake.lock` | nightly, automatic | – |
| Version of a separately pinned input | `flake.lock` (`nix flake update <input>`) | by hand | deploy the hosts that use it |
| A package version nixpkgs has not caught up with (security fix) | `modules/hotfixes/` or `hotfix` in the host module | when needed | deploy; remove once the build warns – [Hotfix a package](#hotfix-a-package) |
| Test a topic on a host before merging | the topic's worktree | when needed | `just try <host>`, after the merge `just deploy <host>` – [Test a branch before merging](#test-a-branch-on-a-host-before-merging) |
| Grafana dashboard | `hosts/grammi/dashboards/*.json` | now and then | deploy grammi |
| Topology (new host, exporter, vhost) | generated by `topology.nix` | when needed | `just topology`, commit |
| Machine data: kind, hardware, site, uplink, power, unlock, networks, interfaces, host keys | `inventory.json` | with every new device | `just inventory-collect`, `just inventory-test` ([Inventory](#inventory)) |
| An app or CLI tool on the workstation | `hosts/gusto/configuration.nix` (cask) or `hosts/gusto/home.nix` (CLI) | when needed | `just mac-diff`, `just mac-switch` |
| Homebrew policy of the Macs | [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) (input `darwin-apps`, `just bump darwin-apps <tag>`), on in `modules/darwin/apps-lab.nix` | rarely | `just mac-switch` on every Mac with Homebrew |
| Versions of the casks | `flake.lock` (Homebrew inputs) | by hand | `just mac-upgrade`, commit |
| Inventory format (fields, kinds) | `extraSpec` in `lib/inventory-lab.nix`, or the input `homelab-inventory` | rarely | `just inventory-schema`, test case, docs |
| A host's secrets | `hosts/<host>/secrets.yaml` | rarely | [Add secrets](#add-secrets) |
| This documentation | `docs/site/{de,en}/` | with every change | `just docs` |

## Contents of hosts/&lt;host&gt;/

What a host directory contains and who writes it. Not every host has every file.

| File | Content | Written by |
| --- | --- | --- |
| `configuration.nix` | host configuration: network, services, vhosts | by hand |
| `hardware-configuration.nix` | hardware, file systems | `nixos-generate-config`, then by hand |
| `disk-config.nix` | partitioning (disko, ursalia, tummi and remote-collector) | by hand |
| further `*.nix` | one service per file, e.g. `backup.nix`, `samba.nix`, `netbird.nix`, `traefik.nix` | by hand |
| `secrets.yaml` | app secrets, encrypted for host + admin | `just secrets <host>` |
| `netbird.yaml` | NetBird setup key | `just netbird-key <host>` (Tofu) |
| `desec.yaml` | deSEC token for DNS-01 | `just desec-key <host>` (Tofu) |
| `maintenance.yaml` | bypass token of the [maintenance mode](#seeing-the-service-anyway), the same on aldrin, zummi, grammi, ursalia | `just maintenance-token` |
| `github.yaml` | private half of the deploy key | `just github-key <host>` |
| `github-deploy.pub` | public half, read by `terraform/github` | `just github-key <host>` |
| further `*.yaml` | sops files of single services, e.g. `netbird-server.yaml`, `netbird-proxy.yaml` (grammi), `push-cuckoosegg.yaml` (ursalia) | their recipes, e.g. `just netbird-server-secrets`, `just netbird-proxy-token` |
| `push-key.pub` | public key for the push deploy (cuckoosegg only) | `just cuckoosegg-push-key` |
| `dashboards/*.json` | Grafana dashboards (grammi only) | by hand, `topology.json` via `just topology` |
| `proxy-services.json` | services behind the reverse proxy (grammi only) | by hand, read by Tofu and `topology.nix` |

## Inputs and their pins

Only `nixpkgs` and `nixpkgs-unstable` move with the nightly auto-upgrade (`services.gitDeploy.prebuild.updateInputs` in `modules/deploy.nix`, updated by ursalia for every host). Anything that would lock the whole lab out on a broken release is pinned separately and bumped by hand.

Every pin bumped by hand has an alert that says when it is due ([#553](https://github.com/admin/nixlab/issues/553)), see [monitoring](#monitoring-2):

- `PinnedPackageNewerRelease`, a week after a newer upstream release: the packages of the single-service nixpkgs pins (except Pocket ID), the container pins and the OpenTofu providers (`modules/pinned-releases.nix`).
- `PinnedPackageBranchNewer`, a week after the pinned branch got a newer version: Pocket ID, which follows the stable branch on purpose, so upstream is ahead of it most of a release cycle.
- `FlakeInputNewerTag`, a week after a newer tag: the inputs pinned by tag (`modules/flake-input-tags.nix`).
- `FlakeInputBehind`, after 14 days: the inputs locked to a branch, while the branch has moved on (`modules/flake-input-lag.nix`).

| Input | Branch / tag | Used by | Nightly? | Expiry |
| --- | --- | --- | --- | --- |
| `nixpkgs` | nixos-26.05 | all NixOS hosts | yes | – |
| `nixpkgs-unstable` | nixos-unstable | grammi (Grist), ursalia (Paperless 3.x, claude-code), aldrin (Immich Public Proxy), zorlock (mactop), docs-site (Zensical) | yes | per package, with the release bump that ships it (expected: 26.11) |
| `sops-nix` | main | all | no – by hand, diff read (runs as root with every secret) | – |
| `nixpkgs-netbird` | nixos-unstable | NetBird server and the clients of the NixOS hosts and zorlock (gusto: `netbirdio-tap`) | no – server first, then clients | once stable ships `netbird-server` and the dashboard, each at least at the running version (check at 26.11); then server and these clients together |
| `nixpkgs-pocketid` | nixos-26.05 | zummi (pocket-id package) | no | none – the IdP stays off the nightly update on purpose; the pin follows `nixpkgs` to each new release branch, and the zummi build fails while it is on another release |
| `nixpkgs-opencloud` | nixos-unstable | aldrin (OpenCloud package) | no – OpenCloud cannot be downgraded | once stable reaches the running version (the aldrin build warns) |
| `nixpkgs-immich` | nixos-unstable | ursalia (Immich module and package) | no – migrations only go forward, read the release notes | once stable ships Immich 3.x at least at the running version (expected: 26.11) |
| `nixpkgs-karakeep` | nixos-unstable | ursalia (Karakeep package) | no – SQLite migrations only go forward, read the release notes | once stable ships at least the running version (expected: 26.11) |
| `nixpkgs-readeck` | nixos-unstable | ursalia (Readeck package) | no – SQLite migrations only go forward, read the changelog | once stable ships at least the running version (expected: 26.11) |
| `disko` | main | ursalia, tummi, remote-collector (all mounts) | no | – |
| `lanzaboote` | v1.2.0 | ursalia, tummi, remote-collector (Secure Boot) | no | – |
| `textfile-metrics` | v0.1.0 (own public flake) | all NixOS hosts: the sandboxed textfile writers, their sandbox profile and the single writers; the other own flakes below build on it | no – by tag, `just bump textfile-metrics <tag>`, signed commit | – |
| `restic-verified` | v0.2.0 (own public flake) | restic modules of the NixOS hosts and zorlock: verification, S3 jobs, btrfs snapshots | no – by tag, `just bump restic-verified <tag>` | – |
| `git-deploy` | v0.2.1 (own public flake) | every host's pull deploy: the signature-checked nightly update, its prebuild and the way back | no – by tag, `just bump git-deploy <tag>`; never in the nightly `updateInputs` | – |
| `maintenance-mode` | v0.1.0 (own public flake) | hosts with nginx or Traefik: maintenance mode and error pages | no – by tag, `just bump maintenance-mode <tag>` | – |
| `s3-binary-cache` | v0.1.0 (own public flake) | hosts that use the S3 binary cache: substituter, credentials, upload tool | no – by tag, `just bump s3-binary-cache <tag>` | – |
| `netbird-extras` | v0.1.0 (own public flake) | the exit nodes (aldrin, zummi), the forward filter and grammi's group sync | no – by tag, `just bump netbird-extras <tag>` | – |
| `netbird-server` | v0.1.0 (own public flake) | grammi: the combined NetBird server, the reverse proxy and the upload server for debug bundles (`hosts/grammi/netbird*.nix`); the NetBird packages stay from `nixpkgs-netbird` | no – by tag, `just bump netbird-server <tag>` | – |
| `homelab-inventory` | v0.1.0 (own public flake) | the inventory's validator, the software view, `inventory-collect` and the lab map, read at evaluation by every host | no – by tag, `just bump homelab-inventory <tag>` | – |
| `intel-gpu-metrics` | v0.1.0 (own public flake) | ursalia: Intel GPU load from `intel_gpu_top` as textfile metrics | no – by tag, `just bump intel-gpu-metrics <tag>` | – |
| `disk-rescue` | v0.1.0 (own public flake) | tummi: images old disks once with ddrescue and mounts the images read-only | no – by tag, `just bump disk-rescue <tag>` | – |
| `nixpkgs-darwin`, `nix-darwin` | 26.05-darwin | zorlock, gusto | no (no auto-upgrade) | – |
| `home-manager` | release-26.05 | gusto (dotfiles) | no – together with `nix-darwin` | – |
| `nix-homebrew` | main | Macs with Homebrew (gusto): the module that installs Homebrew | no – `just mac-upgrade` | – |
| `homebrew-core`, `homebrew-cask` | main (`flake = false`) | Macs with Homebrew: the pinned taps | no – `just mac-upgrade` | – |
| `netbirdio-tap` | main (`flake = false`) | gusto: NetBird app (cask `netbird-ui`) | no – `just mac-upgrade` | – |
| `stablyai-orca-tap` | main (`flake = false`) | gusto: Orca (cask `orca`), pinned by `apps` | no – `just mac-upgrade` | – |
| `darwin-apps` | v0.1.0 (own public flake) | the Macs: software as data (`apps.json`), the Homebrew policy, the `apps` tool, `darwin-rebuild-guard` | no – by tag, `just bump darwin-apps <tag>` | – |
| `yetidevworks-drydock-tap` | main (`flake = false`) | gusto: drydock (Homebrew tap), pinned by `apps` | no – `just mac-upgrade` | – |
| `hyprmac` | main | gusto: the HyprMac tiling window manager and its home-manager module; the app updates only through `just mac-upgrade` | no – `just mac-upgrade` | – |
| `proxmark5` | v0.1.0 (own public flake) | gusto: client and firmware for the Proxmark5 (`proxmark3-pm5`) and the BLE bridge for macOS (`pm5-ble-bridge`), through `pkgs/default.nix` | no – by tag, `just bump proxmark5 <tag>`; a new firmware needs flashing afterwards | – |
| `pyproject-nix`, `uv2nix`, `pyproject-build-systems` | main | gusto: build the Claude app's Python MCP servers from their `uv.lock` (`pkgs/uv-mcp.nix`) | no – by hand with a look at the diff (`nix flake update pyproject-nix uv2nix pyproject-build-systems`) | – |
| `arkkvm-mcp-src`, `feedbin-mcp-src` | main (`flake = false`) | gusto: sources of the ArkKVM and Feedbin MCP servers (public forks) | no – by hand (`nix flake update arkkvm-mcp-src feedbin-mcp-src`) | – |

The deliberately bumped unstable pins (`nixpkgs-netbird`, `-opencloud`, `-immich`) move on their own days; a bump lands on a revision another of them already has where the wanted version is there – one revision fewer to evaluate, one copy less of every library in the closures. Hosts and modules read a pin as `inputs.<pin>.legacyPackages.${system}` ([#17](https://github.com/admin/nixlab/issues/17), [#315](https://github.com/admin/nixlab/issues/315)).

The Homebrew inputs are the reason a cask has a fixed version: with `mutableTaps = false` Homebrew cannot update its taps itself, see [macOS hosts](#macos-hosts).

`nix flake check` additionally verifies that `hosts/grammi/dashboards/topology.json` matches what `topology.nix` currently generates – a new exporter without `just topology` fails the check.

## Hosts & roles

Three rented VMs carry the public services, ursalia, tummi and zorlock sit at home, cuckoosegg in the Subraum hackerspace, remote-collector at the remote site; gusto is the admin workstation (a MacBook). All servers are reachable in the NetBird mesh as `<host>.peer.homelab.example`; root SSH exists only there. Kind, site, uplink and disk unlock of every machine – including the routers, KVM and appliances – are in the [inventory](#inventory), all of it at a glance on the [lab map](#lab-map).

| Host | Platform | Role | Notes |
| --- | --- | --- | --- |
| grammi | NixOS, rented VM | NetBird server (`mesh.homelab.example`) + reverse proxy, Traefik, monitoring (VictoriaMetrics/-Logs, Grafana, logchef), Mealie, Grist, PostgreSQL | Central sink for metrics and logs of all hosts; no Secure Boot: UEFI (Proxmox OVMF), systemd-boot unsigned, firmware in Setup Mode (as of the audit of 2026-11-17, #418) |
| zummi | NixOS, rented VM | Pocket ID (`auth.homelab.example`) – login for all services and NetBird | pocket-id pinned separately; legacy BIOS with GRUB, no Secure Boot (#418) |
| aldrin | NixOS, rented VM | Garage S3 (`s3.aldrin.homelab.example`), `garage-ui`, backup target for restic, docs site (`doku`), Immich Public Proxy (`fotos` from outside), OpenCloud (`cloud`), Chhoto URL (`short.homelab.example`) | Own garage-ui package built from upstream (`pkgs/garage-ui.nix`, no fork since 0.13.0); no Secure Boot: UEFI (Proxmox OVMF), systemd-boot unsigned, firmware in Setup Mode (as of the audit of 2026-11-17, #418) |
| ursalia | NixOS, bare metal (ASRock NUC BOX-1260P) | Paperless-ngx 3 + paperless-gpt (`dokumente`), HealthLog (`healthlog`), Immich (`fotos`), Karakeep (`karakeep`), Readeck (`readeck`), OpenInvento (`inv`), Bambuddy (`bambuddy`), AdGuard Home (`dns`, `adguard`), ph-intercept (`intercept`), docs site (`doku`), Samba for the scanner, routing peer into the home LAN, build host for cuckoosegg and remote-collector, ESPHome build server for Home Assistant (home LAN only, port 6055), Claude Code bridge to the NanoKVM Go+ (on demand) | LUKS + btrfs via disko, TPM unlock, Secure Boot (lanzaboote), cable only (no WLAN since 2026-11-02; the AX211 stays for Bluetooth), its own CrowdSec engine only for the NetBird proxy listeners with public paths (#503) |
| tummi | NixOS, bare metal (ASRock NUC BOX-1260P) | Copying and sorting files: 8 TB on `/data`, SMB share "Daten" on the mesh, all of `/data` backed up to Garage on aldrin; the AI agent's tests (VM tests, containers, VMs – user `agent-test`, see [gusto](#agent-gate)) | Built like ursalia (disko, TPM unlock, Secure Boot), WLAN with a wired fallback, nothing exposed |
| cuckoosegg | NixOS, VM on the Subraum Proxmox | NetBird routing peer into the Subraum networks | Group `subraum-devices` instead of `servers`, no repo/deploy key, deployed by push; legacy BIOS with GRUB (as of the audit of 2026-11-17), no Secure Boot (#418) |
| remote-collector | NixOS, bare metal (Acer Veriton N4680GT) at the remote site | Syslog and metrics of the remote site's Omada router and Synology, kept on the box: its own VictoriaMetrics, VictoriaLogs, Grafana (#622) | Built like tummi (disko, TPM unlock, Secure Boot with lanzaboote), plus SSH in the initrd as unlock fallback; NetBird group `remote-appliances`, reaches nothing in the mesh; no repo/deploy key, pushed from ursalia; nothing sent to grammi |
| zorlock | macOS + nix-darwin, Mac mini M6 | Ollama on the Apple GPU (`ollama`), used by paperless-gpt | Of `modules/*.nix` only `hotfixes.nix` (through `profiles/darwin.nix`) and `dns01-names.nix`, plus `modules/darwin/*` (CAA check, restic, Homebrew policy, system sounds, Linux builder VM only on demand); FileVault unlock after reboot via LAN SSH |
| gusto | macOS + nix-darwin + home-manager, MacBook Pro | Admin workstation: deploys, secrets, Tofu, docs | Laptop, sshd only for the agent's forced-command key, not monitored; the only secrets are the credentials of the Claude app's MCP servers (`mcp.yaml`); apps as Homebrew casks, NetBird as the official app – see [gusto](#gusto--the-admin-workstation) and [macOS hosts](#macos-hosts) |

## gusto – the admin workstation

gusto is the MacBook Pro everything in this repo is run from: deploys, secrets, Tofu, the docs. It is the second nix-darwin host next to zorlock, and the only machine in the lab a person sits at. This page is the complete reference for it – what is on it, where each part is configured, how it is used day to day and what to check when something does not work. *Why* it is built this way (Homebrew policy, NetBird as an app, the differences to zorlock) is on [macOS hosts](#macos-hosts).

### At a glance

| | |
| --- | --- |
| Hardware | Apple MacBook Pro (Apple silicon), `kind: laptop`, `availability: intermittent` in the inventory |
| System | macOS (English, region Germany), FileVault on |
| Configuration | `darwinConfigurations.gusto` in `flake.nix`: nix-darwin + home-manager (user `admin`) |
| Built and switched | on gusto itself, from the working copy `~/Projects/homelab/nixlab` – `just mac-switch` |
| Apps | Homebrew casks, Homebrew and its taps pinned in `flake.lock` (the darwin-apps input's Homebrew policy); all software listed in `hosts/gusto/apps.json` |
| Repo tools | from the flake's devShell, loaded by direnv in the checkout |
| SSH | a client, keys only in 1Password; Remote Login only for the agent's forced-command key ([Agent gate](#agent-gate)) |
| Mesh | NetBird peer `gusto` (cask `netbird-ui`), group `admin-workstations` |
| Secrets | only `hosts/gusto/mcp.yaml` (the [Claude app's MCP servers](#the-claude-apps-mcp-servers)), encrypted for the workstation age key from 1Password; gusto has no host key of its own |
| Monitoring | none; not in the topology, nothing in the lab depends on it (`criticality: lab`) |
| Backup | Arq 7 to Garage on aldrin, plus Time Machine |

### Files

| File | Content |
| --- | --- |
| `hosts/gusto/configuration.nix` | System: host name, Nix settings, Touch ID for sudo, taps, SSH known hosts, `SSH_AUTH_SOCK` for GUI apps, macOS settings, home-manager wiring |
| `hosts/gusto/home.nix` | admin's home: environment, links, zsh and its helpers, CLI/TUI tools, Ghostty, git |
| `hosts/gusto/ssh.nix` | `~/.ssh/config` and `~/.ssh/pub/` |
| `hosts/gusto/mcp.nix`, `mcp.yaml` | The Claude app's MCP servers: `mcp-run` and their entries in Claude's config files; their credentials (sops) |
| `hosts/gusto/sketchybar.nix` | SketchyBar in place of the menu bar: items, plugin scripts, HyprMac's status export |
| `pkgs/sketchybar-menus.nix` | `menus`, the helper that lists and opens the front app's menus for SketchyBar ([by Felix Kratz](https://github.com/FelixKratz/dotfiles/blob/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/helpers/menus/menus.c), GPL-3.0) |
| `pkgs/sketchybar-event-providers.nix` | `cpu_load` and `network_load`, which push the CPU load and an interface's rates to SketchyBar every two seconds ([by Felix Kratz](https://github.com/FelixKratz/dotfiles/tree/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/helpers/event_providers), GPL-3.0) |
| `hosts/gusto/dracula.nix` | the Dracula palette for `home.nix`, SketchyBar and HyprMac's focus border |
| `hosts/gusto/ssh/*.pub` | Public halves of the SSH keys (one per target), linked to `~/.ssh/pub/` |
| `hosts/gusto/agent-gate.nix`, `agent-gate.pub` | Remote Login and the `agent-gate` command for the AI agent's one forced-command key; that key's public half |
| `hosts/gusto/apps.json` | All software: casks, formulae, Mac App Store, nixpkgs (system, user, font), each with a note – `apps-list` |
| `modules/darwin/apps-lab.nix`, `.darwin-apps.json` | The lab's part of [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps): policy on, taps; the `apps` tool's settings |
| `darwin-apps` (input) | Module and schema for `apps.json`, the Homebrew policy, the tool behind `apps` (`install`, `uninstall`, `list`, `search`), `apps-list`, `apps-rm` |
| `darwin-rebuild-guard` (input) | The engine of the `mac-*` recipes |
| `.envrc` | `use flake` – direnv loads the devShell in the checkout |
| `docs/install-gusto.md` | Setting gusto up from scratch (private docs only) |

Flake inputs used only by gusto: `home-manager`, `nix-homebrew`, `homebrew-core`, `homebrew-cask`, `netbirdio-tap`, `stablyai-orca-tap`, `yetidevworks-drydock-tap`, `hyprmac`, `proxmark5`, and for the MCP servers `pyproject-nix`, `uv2nix`, `pyproject-build-systems`, `arkkvm-mcp-src`, `feedbin-mcp-src` – see [Flake inputs](#inputs-and-their-pins). The Homebrew policy (`darwin-apps`) applies to zorlock as well.

### What is installed

gusto was set up deliberately bare on 2026-10-21: no app list taken over from the previous installation, only a base. Anything else is added when it is needed (see [Day to day](#day-to-day)), so the list has grown since. The tables describe the main apps and are not complete; the complete, current list is `hosts/gusto/apps.json` – `apps-list`.

#### Apps (Homebrew casks)

| Cask | What for |
| --- | --- |
| `1password`, `1password-cli` | Passwords, the SSH agent with all SSH keys, `op` for scripts (sops' age key). The CLI as a cask, not from nixpkgs: it unlocks through the app with Touch ID, which only works with the vendor's signed binary. |
| `vivaldi` | Browser |
| `arq` | Backup to Garage on aldrin |
| `claude` | Claude desktop app; its local MCP servers: [the Claude app's MCP servers](#the-claude-apps-mcp-servers) |
| `ghostty` | Terminal |
| `netbirdio/homebrew-tap/netbird-ui` (+ formula `netbird`) | NetBird menu-bar app and daemon – see [NetBird](#netbird) |
| `stablyai/homebrew-orca/orca` | Orca – IDE for running several AI coding agents side by side in terminals and worktrees; from Stably's own tap (input `stablyai-orca-tap`), updates itself. Removing it zaps `~/.orca` too |
| `shottr` | Screenshots |
| `telegram`, `whatsapp` | Messengers |
| `spotify` | Music |
| `alfred` | AI chat against Ollama on zorlock, mesh only: the official ChatGPT workflow with its own address and a patch for Ollama's last stream chunk (`apps.json`); Powerpack and workflow stay in the app |
| Continue (not a cask) | AI assistant in VS Code against Ollama on zorlock, mesh only: extension from nixpkgs and `~/.continue/config.yaml` in `hosts/gusto/continue.nix`; telemetry off, the configuration is read-only |
| `visual-studio-code` | Editor (Microsoft's build, for Remote-SSH and Pylance); telemetry off, `settings.json` comes from home-manager and is read-only |

From the Mac App Store (`homebrew.masApps`, through `mas`; needs the App Store sign-in): **1Blocker**, **1Password for Safari**, **Ivory**, **TestFlight**, **Xcode** (for building HyprMac changes for upstream; the Command Line Tools stay the active developer directory, a build sets `DEVELOPER_DIR` itself). `zap` also removes App Store apps that are not declared; `just mac-switch` stops and asks first (see [macOS hosts](#macos-hosts)).

Before removing a cask that registers its own background services or a driver extension (Karabiner-Elements, for example), run the app's own uninstaller first. `zap` deletes the files but leaves those services registered; launchd keeps trying to start the missing app, and every attempt opens a "The file can't be found" dialog – about one every 10 seconds (happened 2026-11-21 after Karabiner was removed). Leftovers show up in `launchctl list | grep <vendor>` and `sudo launchctl list | grep <vendor>`; remove them with `launchctl bootout gui/$(id -u)/<label>` or `sudo launchctl bootout system/<label>`, and turn off the driver extension under System Settings > General > Login Items & Extensions.

#### System-wide (nix-darwin)

`git`, `gh`, `just`, `jq`, `neovim` (`EDITOR`/`VISUAL`, kept across sudo), `curl`, `wget`, `rsync`; zsh as the system shell (`programs.zsh`); the font **Maple Mono NF** (Nerd Font) for Ghostty and the TUIs.

#### admin (home-manager)

| Tool | Notes |
| --- | --- |
| zsh | config in `~/.config/zsh`, autosuggestions, syntax highlighting, history in `~/.local/state/zsh/history` |
| atuin | shell history in SQLite, Ctrl-R / ↑ search; update check off |
| fzf | Ctrl-T (files), Alt-C (cd) |
| zoxide | `z <part of a path>` |
| direnv + nix-direnv | per-directory environments; caches flake shells and protects them from GC |
| bat, eza, ripgrep, fd, tree | `cat`/`ls`/`grep`/`find` replacements; eza brings `ls`, `ll`, `la`, `lt` |
| lazygit, btop, yazi, tmux | TUIs; yazi as `y` (changes into the last directory on exit), tmux with mouse, `tmux-256color` |
| nvd, nix-output-monitor | closure diffs, readable build output (`nom`) |
| uv | Python tools (`uv tool install` → `~/.local/bin`) |
| typst | documents (real-fast-document) |
| HyprMac | tiling window manager (Hyprland-style, chosen over AeroSpace on 2026-11-21). From its own flake (input `hyprmac`): the signed release DMG and the home-manager module `programs.hyprmac` the project ships ([module](https://github.com/zacharytgray/HyprMac/blob/f8f9c8e500d61653d4fec00e34504f5e735ee83e/nix/hm-module.nix) by Emil Nymann Sølyst, reworked by Zachary Gray). Started by launchd at login; Caps Lock held is the Hypr key, Hypr+Return opens Ghostty, Ghostty's quick terminal is ⌃⌥⌘T. Updates only with `just mac-upgrade` – HyprMac's own updater stays off for a Nix install. |
| Trickpad | trackpad gestures: three fingers left/right switch HyprMac workspaces (`hyprmac://` links), resting one finger and tapping beside it sends Return/Escape. Own package `pkgs/trickpad.nix` (built from source without its updater, [after Eric Kuck's dotfiles](https://github.com/EricKuck/dotfiles/blob/c01ea776f1e8/packages/trickpad/default.nix)), real copy in Home Manager Apps for Accessibility, launchd agent, read-only `~/.config/trickpad/config.toml` |
| DockPin | keeps the Dock on the Dell instead of letting it jump to the LG at the bottom edge; Option held while pushing moves it on purpose. Own package `pkgs/dockpin.nix` (built from source with SwiftPM, without its Sparkle updater), real copy in Home Manager Apps for Accessibility, launchd agent; the allowed display is set in the app (only DELL U4021QW) |

#### Repo tools (devShell)

`sops`, `age`, `ssh-to-age`, `opentofu`, `nvd` – from `devShells.aarch64-darwin.default`, at the versions in `flake.lock`. They are there in every shell inside the checkout (direnv), not elsewhere. `dnscontrol` comes from `devShells.aarch64-darwin.dns` and is only there in the DNSControl folder, behind a wrapper that decrypts the credentials with sops – see [macOS hosts](#dnscontrol). The docs tools (pandoc, WeasyPrint, Zensical) are not in it; `just docs` and `just docs-serve` fetch their own.

### Environment

| Variable / path | Value | Why |
| --- | --- | --- |
| `PATH` | Nix profiles, then `/opt/homebrew/bin:sbin`, then macOS' directories; `~/.local/bin` in front for admin | Nix wins over Homebrew, Homebrew over Apple's stubs; no `brew shellenv` anywhere |
| `SSH_AUTH_SOCK` | `~/.1password/agent.sock` | every SSH client talks to 1Password – in shells (home-manager) and GUI apps (`launchd.user.envVariables`) |
| `SOPS_AGE_KEY_CMD` | `sops-age-key` (`hosts/gusto/sops-yubikey.nix`) | sops gets the YubiKey identity while the YubiKey is plugged in (one touch, cached for 15 s), else the workstation key from 1Password; `NIXLAB_SOPS_1PASSWORD=1` forces 1Password; never on disk |
| `EDITOR`, `VISUAL` | `nvim` | |
| `GOPATH` / `GOBIN` | `~/.local/share/go` / `~/.local/bin` | XDG; binaries into the one personal PATH directory |
| `CARGO_HOME` / `CARGO_INSTALL_ROOT` | `~/.local/share/cargo` / `~/.local` | same; `cargo install` writes to `<root>/bin` |
| `ZDOTDIR` | `~/.config/zsh` | set by the stub `~/.zshenv` home-manager writes |

#### Files and links home-manager manages

| Path | |
| --- | --- |
| `~/.zshenv` → `~/.config/zsh/.zshenv`, `.zshrc` | zsh |
| `~/.config/git/config` | git |
| `~/.config/ghostty/config` | Ghostty |
| `~/Library/Application Support/HyprMac/config.json` | HyprMac – read-only: a change in its Settings window lasts until the next reload and belongs in `home.nix` |
| `~/Applications/Home Manager Apps/HyprMac.app` | real copy (`targets.darwin.copyApps`) – the app macOS grants Accessibility to |
| `~/Library/Application Support/HyprMac/monitor-config.json` | HyprMac per Mac: workspaces per monitor, split limits, room for SketchyBar, status export, `hyprmac://` links – read-only like `config.json` |
| `~/.config/sketchybar/sketchybarrc` | SketchyBar – read-only; `sketchybar --reload` after a switch |
| `~/.config/tmux/tmux.conf`, `~/.config/atuin/config.toml`, `~/.config/direnv/…`, `~/.config/lazygit/config.yml` | the tools |
| `~/.ssh/config`, `~/.ssh/pub/` | SSH |
| `~/.1password/agent.sock` → `~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock` | path without spaces for the agent; 1Password does not create it |
| `~/.config/ssh` → `~/.ssh` | XDG rule: tools without XDG support get a link under `~/.config` |

A file home-manager wants to write but finds already there (first switch on a fresh macOS) is renamed to `<name>.before-hm` instead of failing the switch.

### macOS settings

Decided one by one on 2026-10-21; everything not listed is macOS' default.

| Area | Setting | nix-darwin option |
| --- | --- | --- |
| Menu bar | hidden, comes back when the pointer touches the top edge – SketchyBar takes its place | `NSGlobalDomain._HIHideMenuBar` |
| Menu bar clock | 24 h, weekday, no date | `menuExtraClock.Show24Hour`, `ShowDayOfWeek`, `ShowDate = 2` |
| Dock | always visible, no magnification, icon size 66 | `dock.autohide`, `magnification`, `tilesize` |
| | no launch animation, no bouncing | `dock.launchanim`, `CustomUserPreferences."com.apple.dock"."no-bouncing"` |
| | minimise into the app icon, effect "scale", no recent apps | `minimize-to-application`, `mineffect`, `show-recents` |
| | hot corner bottom right: Quick Note | `dock.wvous-br-corner = 14` |
| | Dock content | not managed (yet) |
| Finder | path bar on, status bar off, icons on the desktop, list view, folders first (windows and desktop) | `finder.ShowPathbar`, `ShowStatusBar`, `CreateDesktop`, `FXPreferredViewStyle = "Nlsv"`, `_FXSortFoldersFirst`, `_FXSortFoldersFirstOnDesktop` |
| General | dark appearance, all file extensions, auto-capitalisation, period on double space | `NSGlobalDomain.AppleInterfaceStyle`, `AppleShowAllExtensions`, `NSAutomaticCapitalizationEnabled`, `NSAutomaticPeriodSubstitutionEnabled` |
| Trackpad | Force Click on, tracking speed 1 | `NSGlobalDomain."com.apple.trackpad.forceClick"`, `"com.apple.trackpad.scaling"` |
| Keyboard | German (main) and U.S. input sources | `CustomUserPreferences."com.apple.HIToolbox".AppleEnabledInputSources` – U.S. for KVM sessions (NanoKVM Go+, ArkKVM type PC scancodes); effective after logging out once |
| | Caps Lock is HyprMac's Hypr key (mapped to F18 by HyprMac through `hidutil`); tapped alone it does nothing | not in Nix: Modifier Keys must keep Caps Lock as "Caps Lock" for every keyboard |
| | three-finger horizontal swipe off (Trickpad's), four fingers swipe between full-screen apps | `trackpad.TrackpadThreeFingerHorizSwipeGesture = 0` |
| Windows | click on the wallpaper does not reveal the desktop, macOS edge-drag tiling off, Stage Manager off; Spaces in fixed order, one per display – for HyprMac | `WindowManager.EnableStandardClickToShowDesktop`, `EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag`, `EnableTilingOptionAccelerator`, `GloballyEnabled`; `dock.mru-spaces`, `spaces.spans-displays` |
| HyprMac | workspaces 1–6 on the Dell, 7–0 on the LG (names and pinned apps in `home.nix`, Crest on 1); with the AirPanel 16, 1–6 on the built-in display and 7–0 on the AirPanel (`workspaceMonitorsPerDisplaySet`, 1b, 2026-12-02); otherwise on the road HyprMac spreads them over the connected screens; Spotify, Home Assistant, NeoHtop in the scratchpad; 1Password, Shottr, Raycast, Alfred never tiled; saved layout per display set restored at login; HyprMac's own focus border in Dracula purple, floating windows outlined pink, inactive windows dimmed (1a, 2026-11-21, admin/nixlab#540 – in place of JankyBorders, which would outline the 1 px HyprMac leaves of hidden workspaces in the bottom-right corner) | `programs.hyprmac.settings`, `monitorSettings` (home-manager) |
| SketchyBar | bar at the top of every display (decided 2026-11-21, admin/nixlab#540): left the Apple item – a click swaps the workspaces for the front app's menus and back (after Felix Kratz' dotfiles; a click on a menu opens the real one, the menus follow the front app until the next click on the Apple item) – then the HyprMac workspaces of that display with their app icons – empty ones dimmed, the shown one framed, the focused one purple; a click focuses the workspace (`hyprmac://focus`) – then the active app; right Spotify (only while playing, click: play/pause), a CPU graph (click: Activity Monitor), upload and download rates of the default route's interface, network (click: port, hostname, IP, subnet mask, router – a click on a row copies it; right click: Network settings), volume (click: slider and output devices; right click: Sound settings; scroll: volume), battery, date and time (click: Calendar). CPU graph, rates and the two popups are after Felix Kratz' widgets ([dotfiles](https://github.com/FelixKratz/dotfiles/tree/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/items/widgets)), on trial since 2026-11-21 (2a–2c). Started by launchd as admin's agent. HyprMac writes `state.json` and triggers `hyprmac_change` on every change, and keeps 40 px at the top of the Dell, the LG, the AirPanel and the built-in display free; Sidecar needs its name in `maxSplitsPerMonitor` first. No metrics or dashboard: nothing to watch from the lab | `programs.sketchybar` (home-manager), `hosts/gusto/sketchybar.nix`; font `sketchybar-app-font` (`apps.json`) |
| Network names | `gusto` as computer, local host and SMB NetBIOS name | `networking.*Name`, `smb.NetBIOSName` |
| Language, region | English, Germany | not in Nix – set during macOS setup |

After each switch `activateSettings -u` runs as admin, so most settings apply without logging out.

### Nix

Experimental features `nix-command flakes`; `admin` is a trusted user; no channels; `min-free` 5 GiB / `max-free` 20 GiB; store optimisation on; garbage collection Sundays 12:15, everything older than 30 days. No extra binary caches – every input follows nixpkgs, a community cache would have no hits.

### Security

- **FileVault** on (macOS setup).
- **sudo with Touch ID** (`/etc/pam.d/sudo_local`, which macOS updates leave alone), working inside tmux too (`pam_reattach`).
- **Remote Login only for the agent gate**: sshd accepts keys only, no root, only admin, and only the one key declared in `hosts/gusto/agent-gate.nix` (`AuthorizedKeysFile none`) – see [Agent gate](#agent-gate). Nothing in the inventory or in `.sops.yaml` has a key for gusto, so no secret is ever encrypted to it.
- **Keys only in 1Password**: SSH keys (agent), the sops age key (`op read`), the Arq credentials. Nothing private under `~/.ssh`. The MCP servers' credentials are in sops (`hosts/gusto/mcp.yaml`), readable only with that age key.

### SSH

`~/.ssh/config` is generated (`hosts/gusto/ssh.nix`). At the very top, before any `Host` block: `IdentitiesOnly yes`, `Compression yes`, `SendEnv LANG LC_*` – first value wins in ssh_config, so nothing below can change them. Then one YubiKey `Match` block per lab host and GitHub (`IdentityAgent none`, the key handle from `~/.ssh/yubikey/`), applied only while the YubiKey is plugged in and nixpkgs' ssh is asking; `IdentityAgent ~/.1password/agent.sock` comes last, in `Host *`. Every `IdentityFile` names a **public** key in `~/.ssh/pub/`; that is how the agent knows which single key to offer.

Host keys: lab hosts from `inventory.json` (`/etc/ssh/ssh_known_hosts`), GitHub pinned; the rest goes to `~/.ssh/known_hosts` on first use.

| `ssh …` | Goes to | User | Key (`~/.ssh/pub/`) | Notes |
| --- | --- | --- | --- | --- |
| `aldrin`, `grammi`, `zummi`, `ursalia`, `cuckoosegg` (also `<host>.peer.homelab.example`) | `<host>.peer.homelab.example` (NetBird) | root | `<host>.homelab.example.pub` | generated from the inventory: every managed host except gusto |
| `zorlock` | `zorlock.peer.homelab.example` | admin | `zorlock.homelab.example.pub` | no root on macOS |
| `aldrin.homelab.example`, `grammi.homelab.example`, `zummi.homelab.example` | public address | admin | as above | fallback when the mesh is down – a direct root login is refused on public addresses (`modules/ssh.nix`); jump host of the root break-glass to the host's own mesh address |
| `zorlock-lan` | 198.51.100.86 (en0, Ethernet) | admin | `zorlock.homelab.example.pub` | FileVault unlock after a reboot, from the home LAN; address from the inventory |
| `zorlock-wlan` | 198.51.100.112 (en1, Wi-Fi `homelab`) | admin | `zorlock.homelab.example.pub` | the same over Wi-Fi |
| `gruffi` | 198.51.100.1 | root | `gruffi.homelab.example.pub` | home router (Flint 4, GL.iNet firmware, Dropbear) |
| `arkkvm`, `arkkvm01` | `arkkvm01` (DHCP name) | root | `arkkvm.pub` | |
| `subraum-router` | jump.hackspace.example | admin | `hackspace.example.pub` | jump host; forwards 8006 → Proxmox, 8080/8081 → Home Assistant |
| `vogon`, `amnesia`, `unifi` | `<name>.subraum.hackspace.example` via `subraum-router` | root | `<name>.subraum.hackspace.example.pub` | |
| `git.hackspace.example` | | git | `git.hackspace.example.pub` | |
| `edi` | | admin | – | `HostKeyAlgorithms +ssh-rsa` |
| `switch-*`, `172.31.64.*`, `172.31.65.*` | | bernd (switches) | – | old switches: *adds* SHA-1 KEX, `ssh-rsa`, CBC ciphers |
| `github.com` | | git | `github.com.pub` | ControlMaster, 60 s |
| `github-443` | ssh.github.com:443 | git | `github.com.pub` | for networks that block port 22 |
| `agent-read` | `grammi.peer.homelab.example` | agent-read | `agent-read.pub` | the agent gate's metrics, alerts and logs (`hosts/grammi/agent-read.nix`) |
| `github-agent-gate` | github.com | git | `github-agent-gate.pub` | the agent gate's `fetch`: deploy key, read-only, admin/nixlab only (`terraform/github`); block in `hosts/gusto/agent-gate.nix` |
| `agent-test` | `tummi.peer.homelab.example` | agent-test | `agent-test.pub` | the agent gate's tests on tummi: VM tests (`ssh-ng://agent-test`), containers, VMs (`hosts/tummi/agent-test.nix`) |

The public names carry `HostKeyAlias <host>.peer.homelab.example`, so all of them are checked against the one host key in the inventory. A new managed host appears here by itself after `just mac-switch` – only its public key file has to be added to `hosts/gusto/ssh/`.

### Agent gate

An AI coding agent works from a checkout on the work Mac and has no Nix and no access to the lab. For evaluation, builds, `nix fmt` and read-only questions to the hosts it uses gusto through one SSH key whose line in `authorized_keys` is `restrict,command="…/agent-gate" <key>`: whatever the client asks for, `agent-gate` runs a command from a fixed list (`hosts/gusto/agent-gate.nix`) or refuses.

- **Key**: a Secure Enclave key on the work Mac (`sc_auth create-ctk-identity -k p-256-ne -t none`, type `sk-ecdsa-sha2-nistp256@openssh.com`), not exportable, but usable by any process of that user without Touch ID or Apple Watch. `-t bio` does not work: the signatures Apple's provider makes for it fail verification (tested 2026-11-24 on macOS 27.2, with sshd and `ssh-keygen -Y verify`). Public half: `hosts/gusto/agent-gate.pub`.
- **Commands**: `selftest`, `sync <name>` (stdin: tar.gz of the tree, plain files only, unpacked to `~/agent-scratch/<name>`; the sender, on a Mac: `git ls-files -z | COPYFILE_DISABLE=1 tar -czf - --no-mac-metadata --no-xattrs --null -T - | ssh gusto-agent sync <name>`, otherwise macOS adds `._*` files, which the gate drops), `fetch <name> <branch>` (gusto fetches any branch whose name is a plain word from GitHub itself with a read-only deploy key and unpacks it like `sync`; prints the commit – no upload from the work Mac, which the agent's own safety layer refuses, see admin/nixlab#617), `check <name>` (`nix flake check`), `fmt <name>` (`nix fmt`, prints the diff), `vmtest <name> [check …]` (`just test-vm`, builds on ursalia; `vmtest <name> tummi [check …]` builds on tummi instead), `ctest <name> <host> <container> [port [segment …]]` (the image pinned in the tree's `hosts/<host>/container-images.json`, by digest, as a smoke test on tummi: state, HTTP status of `/<segment>/…`, newest log lines), `vm start <name> <id> <host>`, `vm stop <id>`, `vm list`, `vm <id> version|failed|active <unit>|container <name>|journal <unit>|http <port> [segment …]|console` (a throwaway VM of a NixOS host on tummi, see below), `tummi status|clean`, `host <host> version|failed|active <unit>|container <name>` (read-only questions to the NixOS hosts; `container gw-remote` asks for `container@gw-remote.service`), `query` and `query_range <range> <step>` (stdin: a PromQL/MetricsQL expression for VictoriaMetrics, range and step like `30m`, `6h`, `7d`), `alerts` (vmalert's current alerts), `journal <host> <unit>` (newest 200 lines of the last 7 days from VictoriaLogs, only for units on the allowlist in `hosts/grammi/agent-read.nix`). Every argument is a plain word.
- **Log**: `~/agent-scratch/gate.log`, one line per call.
- **Limit**: whoever can use the key can have gusto build a tree of their choosing – code execution as admin within Nix's sandbox, and builds on ursalia. The key's protection is the boundary – it cannot be copied, but nothing asks before it signs; the command list limits mistakes, not a holder of the key. Not set yet: `from=` with the work Mac's mesh address – until then the key is the only gate on every network the laptop is in.
- **Host questions** use the 1Password agent through `~/.ssh/config`; 1Password may ask for an approval on gusto.
- **Tests on tummi** (`vmtest … tummi`, `ctest`, `vm`, `tummi`) go on to the user `agent-test` there (`ssh agent-test`, key `agent-test (tummi)` from 1Password, public half `hosts/gusto/ssh/agent-test.pub`; key line `restrict,from="<mesh ranges>",command="…/agent-test"`). agent-test (`modules/agent-test.nix`) checks every word again and logs each request (`journalctl -t agent-test` on tummi). VM tests build in tummi's nix-daemon as an *untrusted* client. Containers and VMs run as the user, rootless; its traffic reaches the internet only (no private or CGNAT range, no mesh, no LAN, none of tummi's own addresses, no IPv6), `/data` is closed to it by an ACL. Limits: 8 of 16 threads and 24 GB for everything of the user and for the nix-daemon, a 100 GB scratch image for home, Podman storage and VM disks, one container test at a time (and none while a VM test builds), at most two VMs, each stopped after 2 h. The VMs (`lib.agentVms.<host>`, `tests/agent-vm.nix`) are the host's own configuration without secrets: a fresh host key, so sops-nix decrypts nothing and units that need a secret fail – expected; no Secure Boot, LUKS, watchdog, NetBird or nightly pull. `tummi clean` stops all VMs and empties the scratch. The same rules hold for the nix-daemon's build users (group nixbld): a fixed-output build runs in tummi's network and its hash is checked only afterwards. Still open: containers and VMs leave through the home line's address – a test against the lab's public vhosts can get the home line banned by CrowdSec (only the noise scenarios are exempt); DNS through resolved also resolves internal names.
- **Metrics, alerts, logs** go on to the user `agent-read` on grammi (`ssh agent-read`, key `agent-read (grammi)` from 1Password, public half `hosts/gusto/ssh/agent-read.pub`). Its key line is `restrict,from="<mesh ranges>",command="…/agent-read"`; agent-read (`modules/agent-read.nix`) checks every word again, sends requests only to the read paths (`/api/v1/query`, `/api/v1/query_range`, `/api/v1/alerts`, `/select/logsql/query`, never VictoriaMetrics' admin endpoints on the same port) and logs each request with its expression to grammi's journal (`journalctl -t agent-read`). Journal units: allowlist, not denylist – a unit is added only after checking that its log holds no secrets; containers, nginx/Traefik, NetBird, Pocket ID, paperless and restic stay out.

### git

`~/.config/git/config`: name `admin`, address `mail@personal.example`; below `~/Projects/homelab/` (`includeIf gitdir:`) `admin@homelab.example`. `init.defaultBranch = main`, `pull.rebase = true`, alias `lg = log --oneline`. GitHub over SSH with the key `github.com SSH (admin)` from 1Password; `gh` for the API.

### NetBird

The official app from NetBird's tap (cask `netbird-ui`, formula `netbird` for the daemon), pinned as the input `netbirdio-tap`. Sign-in by SSO (Pocket ID) in the app, peer name `gusto`, group `admin-workstations` (Subraum devices, docs site). Rosenpass is **off** on the workstation (since 2026-10-21) and mesh-wide for good (since 2026-10-24; deprecated upstream). The version follows the tap, not `nixpkgs-netbird`; `just mac-upgrade` prints both. Details and the comparison with zorlock: [macOS hosts](#netbird-on-the-two-macs).

### The Claude app's MCP servers

The desktop app and Claude Code start their local MCP servers as stdio processes through `mcp-run <server>` (`hosts/gusto/mcp.nix`, set up on 2026-10-23). On every start `mcp-run` decrypts only that server's section of `hosts/gusto/mcp.yaml` (`moneymoney` has none and starts without sops). The file is encrypted with sops for the keys `workstation` and `admin`; `op` may ask for Touch ID while doing so. Then `mcp-run` starts the server. No credential is in any of Claude's config files.

| Server | What | Start | Credentials in `mcp.yaml` | Desktop | Claude Code |
| --- | --- | --- | --- | --- | --- |
| `homeassistant` | [ha-mcp](https://github.com/homeassistant-ai/ha-mcp) as an app (add-on) on the Raspberry Pi, port 9583 | `uvx fastmcp-remote <url>`, bridges HTTP to stdio | `homeassistant.url`: the app's secret URL, host `homeassistant.peer.homelab.example` | yes | yes |
| `feedbin` | [FeedbinMCP](https://github.com/admin/FeedbinMCP), admin's fork of [hypermoose/FeedbinMCP](https://github.com/hypermoose/FeedbinMCP) | `feedbin-mcp`, built from its `uv.lock` (`pkgs/uv-mcp.nix`, source pinned in `flake.lock`) | `feedbin.email`, `feedbin.password` | yes | no |
| `arkkvm` | [arkkvm-mcp](https://github.com/admin/arkkvm-mcp) | `arkkvm-mcp`, built from its `uv.lock` (`pkgs/uv-mcp.nix`, source pinned in `flake.lock`), host `arkkvm01`, keyboard layout `de` | `arkkvm.password` | yes | yes |
| `moneymoney` | [moneymoney-mcp](https://github.com/pipamann/moneymoney-mcp) by Leon Heuser, read-only, through AppleScript to the running, unlocked app | `moneymoney-mcp`, built from tag [v0.4.0](https://github.com/pipamann/moneymoney-mcp/tree/3266505c450ff92ceaa79df3d59965f8ea28f22f) (`pkgs/moneymoney-mcp.nix`) | none | yes | no |

- **ha-mcp rather than the built-in "Model Context Protocol Server" integration:** the built-in one only sees what is exposed to Assist and has no device registry. ha-mcp can handle automations, dashboards, registries, history and more, with write access. That is deliberate: Claude asks before every tool call, and ha-mcp takes a backup before it changes anything. The app talks to HA through the Supervisor, so no long-lived token is needed. Its secret URL is in the app's log at start.
- **Reached over the mesh:** the same URL works at home and away. The NetBird policy `home-assistant-mcp` (`terraform/netbird/home-assistant.tf`) allows `admin-workstations` → HA, TCP 9583 only. Outside the LAN and the mesh the URL alone is of no use.
- **No Feedbin and no MoneyMoney in Claude Code:** feed articles and transaction texts are text from strangers (anyone sending money picks the reference), so a way in for prompt injection, and Claude Code has a shell and sops on gusto.
- **Configuration:** every switch merges the servers with `jq` into `mcpServers` of `~/Library/Application Support/Claude/claude_desktop_config.json` and `~/.claude.json`, by name. Servers added by hand stay; one removed here has to be deleted there by hand. The apps read the file at start, so restart them after a switch.
- **Changing credentials:** `cd ~/Projects/homelab/nixlab && sops hosts/gusto/mcp.yaml`. The change applies from the next server start, without a switch, because `mcp-run` reads the file in the working copy. The HA URL can be taken straight from the clipboard, with its host replaced by the mesh name:
  `cd ~/Projects/homelab/nixlab && sops set hosts/gusto/mcp.yaml '["homeassistant"]["url"]' "\"$(pbpaste | sed -E 's#^http://[^/]+#http://homeassistant.peer.homelab.example:9583#')\""`
- **Feedbin and arkkvm built from their `uv.lock`, not `uv run` from a checkout** (since 2026-11-15, admin/nixlab#313): the code sits read-only in the store and every dependency is the exact wheel the lock names, checked against its hash. The password reaches the server as `FEEDBIN_PASSWORD_FILE` / `ARKKVM_PASSWORD_FILE` pointing at a pipe (process substitution): read once at start, not in the process environment, which other processes of the same user can read, and never on disk. Updating: push in the server's repo (with `uv.lock`), then `nix flake update arkkvm-mcp-src` or `feedbin-mcp-src`, `just mac-switch`, restart the app.
- **MoneyMoney built from the tag, not `npx -y moneymoney-mcp`:** upstream's `npx` resolves the newest release and its dependency ranges from npm on every start; for a server that reads the bank accounts the build from `package-lock.json` is pinned and fetches nothing at start. An update means bumping version and hashes (see the package file). Read-only on purpose: without `--enable-transfers` the `create_bank_transfer` tool does not exist. At the first access macOS asks under Automation whether Claude may control MoneyMoney (System Settings → Privacy & Security → Automation). Error `DATABASE_LOCKED`: unlock MoneyMoney.

### Backup

- **Arq 7** backs up the whole disk to the Garage bucket on aldrin, with its own backup plan for gusto (the previous MacBook's plan is kept for restores only). Encryption password and Garage credentials are in 1Password.
- **Time Machine** in addition.
- Nothing on gusto needs a backup to be rebuilt: the system and the dotfiles are this repo, the keys are in 1Password. A backup is for data.

### Day to day

| Task | How |
| --- | --- |
| Add or remove apps and CLI tools | `apps [term]` (any directory; `just apps` in the checkout) – one round: search, pick, change the search, pick again …, then one switch and one commit ([how-to](#software-on-the-macs)); a tool with configuration: `programs.<tool>` in `hosts/gusto/home.nix` |
| Install / uninstall like brew | `apps install <name>…` / `apps uninstall <name>…` (also `remove`, `rm`, `apps-rm`): switch and commit without a round; casks go with their data (`zap`) |
| See what is declared | `apps-list` |
| Update apps (Homebrew) | `just mac-upgrade` – bumps only the tap inputs, switches, `brew upgrade`, summary; then commit `flake.lock` |
| Update the system (Nix) | `nix flake update nixpkgs-darwin nix-darwin home-manager` → `just mac-switch` → also `just mac-switch zorlock` (same inputs) |
| Deploy a NixOS host | `just ship <host> "<message>"` or `just deploy <host>` – over the mesh as root |
| Edit secrets | `just secrets <host>` (Touch ID for `op`) |
| Docs | `just docs-serve` (preview), `just docs` (PDFs + public repo) |
| New checkout or worktree | `direnv allow` once inside it |

All `mac-*` recipes take the host as an optional parameter (default `gusto`; `zorlock` runs over SSH after a `git pull` there). New files must be known to git (`git add`) before a switch sees them.

### Troubleshooting

| Symptom | Check |
| --- | --- |
| `ssh-add -L`: "The agent has no identities" / "Could not open a connection" | 1Password running and unlocked, Settings → Developer → *Use the SSH agent*; `ls -l ~/.1password/agent.sock`; `echo $SSH_AUTH_SOCK` |
| ssh offers the wrong key / "Too many authentication failures" | `ssh -G <host> \| grep -E 'identityfile\|identityagent'` – YubiKey plugged in: `identityagent none` and the key handle first; else exactly one `.pub` from `~/.ssh/pub/` |
| YubiKey plugged in, but 1Password asks anyway | `which ssh` must be `/run/current-system/sw/bin/ssh`; `~/.ssh/yubikey/id_ed25519_sk_rk_<name>` must exist (`ssh-keygen -K`) |
| YubiKey plugged in, login hangs or fails | touch it while it blinks; to use 1Password for once: `ssh -o IdentityAgent=~/.1password/agent.sock <host>` |
| Host key mismatch for a lab host | host reinstalled or key rotated: inventory updated? Then `just mac-switch` (known hosts are part of the system) |
| `sops`, `tofu` not found | not in the checkout, or `direnv allow` missing |
| sops: "failed to get the data key" | YubiKey plugged in: touched in time? `age-plugin-yubikey --list` must print the `age1yubikey1…` from `.sops.yaml`. Without it: `op read "op://<vault>/<item>/password" \| age-keygen -y` must print the workstation's `age1…` |
| `brew` installs nothing / tap missing | taps come only from `flake.lock` (`mutableTaps = false`); `brew tap` and `brew update` are not the way – add an input, `just mac-switch` |
| A setting did not apply | log out and in once (input sources, some Dock/Finder keys) |
| `.before-hm` files in the home directory | left by the first switch; compare and delete |
| An MCP server does not connect | run `mcp-run <server>` in a terminal: does it hang at Touch ID or sops, is a value missing in `mcp.yaml`, is the checkout missing? The desktop app logs to `~/Library/Logs/Claude/mcp-server-<name>.log` |
| `homeassistant` hangs | the URL's port must be 9583, the policy silently drops any other (timeout after 30 s): `sops decrypt --extract '["homeassistant"]["url"]' hosts/gusto/mcp.yaml \| cut -d/ -f3` shows only host and port; `nc -z homeassistant.peer.homelab.example 9583`; if `netbird status -d` shows HA as "Connected" but without a WireGuard handshake, Rosenpass in the NetBird app on HA is on (strict) – turn it off there (Rosenpass is off for good in the whole mesh) |
| SketchyBar shows "Accessibility?" instead of menus | SketchyBar needs Accessibility (System Settings > Privacy & Security > Accessibility); macOS asks on the first click on the Apple item. Its grant is tied to the binary, so after a SketchyBar update it is asked again |
| SketchyBar shows no CPU graph or rates | `pgrep -lx cpu_load network_load`; the network item restarts `network_load` when the default route's interface changes, `sketchybar --reload` restarts both |
| SketchyBar shows no workspaces or does not follow | `ls ~/Library/Application\ Support/HyprMac/state.json` (missing: HyprMac quit or tiling paused); `launchctl print gui/$(id -u)/org.nix-community.home.sketchybar`; `~/Library/Logs/sketchybar/`; `sketchybar --trigger hyprmac_change` |
| NetBird disconnected | menu-bar app → Connect; `netbird status -d`; daemon: `sudo launchctl print system/netbird` |

## gruffi – the home router

gruffi is the home network's router: a GL.iNet Flint 4 (GL-BE14000), running OpenWrt main instead of the GL firmware since 2026-11-02. It terminates the PPPoE line, routes and filters between the five home networks, hands out DHCP and router advertisements and is the switch for the servers. This page is its reference – what runs on it, where the image comes from, which port does what, what was measured and what is known to be broken. The network plan (zones, firewall matrix, WLANs, radio plan) is `docs/plan-heimnetze.md`; setting it up from scratch is in the private guide *Setting up gruffi*.

### Overview

| | |
| --- | --- |
| Hardware | GL.iNet Flint 4 (GL-BE14000): MT7988A (4 × Cortex-A73), 2 GiB RAM, 64 GB eMMC; MT7996/MT7990 Wi-Fi module on PCIe (Wi-Fi 7, 2.4/5/6 GHz) |
| System | OpenWrt main, built from PR [openwrt/openwrt#26215](https://github.com/openwrt/openwrt/pull/26215) (GL-BE14000 support, John Crispin) plus the netdev-name fix by Nilanka de Silva ([JiaY-shi/openwrt@89988effb0](https://github.com/JiaY-shi/openwrt/commit/89988effb028fce82ab943db5fd11b5a65a118a8)) and a kernel with `IPV6_ROUTER_PREF`/`IPV6_ROUTE_INFO` (Thread, `docs/thread-probe.md`) |
| Bootloader | GL's own U-Boot (the PR's "stock U-Boot" variant); its web recovery is the way back |
| Configuration | everything at first boot from `/etc/uci-defaults/90-gruffi`, generated from `inventory.json` by `openwrt/gruffi/uci.nix`; no hand-made configuration |
| Built | on ursalia in the container `openwrt-gruffi` (`openwrt/gruffi/build.sh`), checked with `openwrt/gruffi/dryrun.sh` |
| Installed | `sysupgrade -n` with the sysupgrade image (fresh, without the old configuration) |
| Live on top of the image | packages built from the image's own build tree and swapped with `apk add`; the next `sysupgrade -n` drops them, the next image has them from `config.seed` or main. `dnsmasq-full` since 2026-11-17; `libmbedtls21` 3.6.8 instead of the image's 3.6.7 since 2026-11-18 (upstream 2d7bcf13 cherry-picked, CVE fixes, nixlab#425), uhttpd and wpad restarted with it |
| Access | OpenSSH, gusto's key only (`hosts/gusto/ssh/gruffi.homelab.example.pub`), from the mgmt network, from gusto in the private network and over the mesh |
| WLAN | from gruffi itself since 2026-11-07, 2.4 and 5 GHz, no 6 GHz. ap-og (EAP660 HD, stock) on lan8 is cold standby: injector unplugged, plug it in to switch over |
| Display | from the next image [glinet-panel-ui](https://github.com/blogic/glinet-panel-ui) by John Crispin (LVGL, ucode; feed [blogic/feed-blogic](https://github.com/blogic/feed-blogic)), built from our forks with public and private mode, rotation and the limit on wrong PINs, until that is upstream. The running image draws nothing yet. Visible without the PIN: traffic, system and the guest network's QR code; pages and PIN are in `glinet_panel` (`uci.nix`, PIN from sops). The stock U-Boot is no obstacle: without a handover from the bootloader, `panel-mipi-dbi` initialises the panel itself. Only the boot display from BL2/U-Boot is missing |

### Files

| File | Content |
| --- | --- |
| `openwrt/gruffi/uci.nix` | Everything set at first boot: port roles, bridge and VLANs, networks, DHCP with all reservations, DNS, firewall zones and rules, PPPoE, SQM, WLANs, Thread sysctl, avahi; plus the expectations for the dry run (`dryrun`). Derives addresses, pools, prefixes and reservations from the inventory |
| `openwrt/gruffi/gen-files.sh` | Generates the image's `files/` from `uci.nix` and fills in the secrets (WLAN keys, root password hash from `secrets.yaml`, sops, workstation key from 1Password) |
| `openwrt/gruffi/secrets.yaml` | sops: WLAN keys, root password and its hash |
| `openwrt/gruffi/config.seed` | Package selection and options of the build |
| `openwrt/gruffi/inner.sh` | Runs in the build container: fetch the PR head, cherry-pick the fix, set kernel options, install our feeds (blogic, fancontrol) before the others and stop if another feed shadows one of their packages (the packages feed carries the unmodified panel since 2026-11-14, #425), build, write `BUILDINFO` |
| `openwrt/gruffi/kernel-patches/` | Our kernel patches, copied by `inner.sh` into `target/linux/generic/pending-<kernel>/`. `967-56`: the YT922x switch reports its maximum MTU (9190 instead of 1500 on `lan2`-`lan5` and `sfp`), until openwrt/openwrt#27103 is fixed (#777). RFC 4638 still gives nothing here: Telekom's BNG acks Max-Payload 1500 but asks for MRU 1492 in LCP |
| `openwrt/gruffi/build.sh`, `Containerfile` | Starts the build on ursalia (Debian container, incremental, state in `/var/lib/openwrt-build/gruffi`) |
| `openwrt/gruffi/node-exporter.init`, `node-exporter-modem.uc`, `node-exporter-dhcp-leases.uc` | The node exporter's own service, the modem collector and the lease collector (see [Metrics](#metrics)) |
| `openwrt/gruffi/ddns-home.sh`, `ddns-home-request.uc`, `ddns-home.hotplug`, `node-exporter-ddns-home.uc` | The home line's dyndns name, its request step, its hotplug trigger and its collector (see [Metrics](#metrics)) |
| `openwrt/gruffi/dryrun.sh`, `dryrun-guest.sh` | Dry run with real clients in a VM on ursalia (see [Changes](#changes)) |

### Ports and switches

Three paths lead into the SoC: the built-in 1G switch (MT7988, gmac0), the 2.5G switch YT9224 with the YT8824 quad PHY and the SFP+ cage (gmac1, fixed 10G USXGMII link, its own DSA tree) and the 10G copper port (RTL8261D, gmac2). The names follow the case labels.

| Port | Switch | Role (`uci.nix`) |
| --- | --- | --- |
| `wan` (WAN/LAN1, 10GBASE-T) | RTL8261D | mgmt untagged – the admin cable |
| `lan2` | YT9224/YT8824 | labelled WAN/LAN2, to the modem's Link port. Uplink: PPPoE on VLAN 7 (`lan2.7`); untagged the web interface of fiber modem 2 (gruffi `203.0.113.202`, modem `203.0.113.201`, zone `modem`, from mgmt only) |
| `lan3` | YT9224/YT8824 | server untagged (ursalia) |
| `lan4` | YT9224/YT8824 | server untagged (zorlock, after its move to the Mac mini M6) |
| `lan5` | YT9224/YT8824 | trunk: private untagged, the others tagged (Flint 2) |
| `lan6` | MT7988 | server untagged (SLZB-MR3U); with the PoE switch (#121) a trunk: mgmt untagged, the others tagged, behind it SLZB-MR3U, Home Assistant, Hue Bridge |
| `lan7` | MT7988 | server untagged (Home Assistant); with the PoE switch (#121) free, not in the bridge |
| `lan8` | MT7988 | trunk: private untagged, mgmt/IoT/guest tagged (Omada EAP660 HD on stock as cold standby, #96). It stays on stock Omada (2026-11-13). `sw-og-flur` `lan7` is ready for it |
| `lan9` | MT7988 | IoT untagged (Hue Bridge); with the PoE switch (#121) free, not in the bridge |
| `sfp` (SFP+) | YT9224 | trunk: all tagged |
| WDS | – | Hidden SSID `homelab-wds` (5 GHz, Multi-AP): one `phy0.1-apN.staN` per 4addr station in `br-lan`, 191 untagged, 193-195 tagged (`openwrt/wds.nix`; ap-dachboden, br-multy1). The VXLAN bridges and the backhaul network 196 are gone since 2026-11-13 (#284, #285) |

All LAN ports are in one VLAN-filtering bridge `br-lan`; every network is a VLAN on it (`br-lan.<VLAN>`), VLAN IDs and prefixes come from the inventory. STP is on with gruffi as root bridge (priority 4096, forward delay 4 s): a freshly plugged port forwards after about 8 s.

### Networks and services

- **DHCP and RA** in all five networks (dnsmasq, odhcpd); `dhcpv4=server` has to be set – dnsmasq on main leaves DHCPv4 off otherwise. The reservations are all inventory interfaces with `ipv4.mode = "reserved"`.
- **DNS:** mgmt gets gruffi itself, the other networks AdGuard Home on ursalia (IPv4 and its ULA ::53). The firewall allows both addresses; gruffi's dnsmasq answers `.lan` and the services' LAN names, AdGuard forwards them to it.
- **Two dnsmasq instances** (nixlab#105, option 4a′, `dnsGroups` in `uci.nix`):
  - `main` (the board's section, renamed): DHCP for every network, DNS for mgmt and gruffi itself, the LAN names. Upstreams: Freifunk München first (`resolvers.nix`), the PPPoE line's resolvers only when ffmuc does not answer (`strict-order`: `server=` entries before the resolv file). `strip-subnet`, so no ECS option leaves gruffi.
  - `agh`: DNS only, on the iot bridge on port 5300, for the DNS groups. It forwards to AdGuard Home with the client's address as ECS (`add-subnet=32,128`, `strip-subnet`), from gruffi's server address (`server=<AdGuard>@<gruffi>`, the address in AdGuard's `trusted_proxies`), so AdGuard logs and filters per device. When AdGuard does not answer, it falls back to `main` on `127.0.0.1#53`; during an outage every query costs the client one retry. It fills the groups' allowlist nftsets (`allow_<group>_v4/_v6`, entries expire after a day). dnsmasq answers nothing from its cache with `add-subnet`.
  - Every DHCP, domain and CNAME section carries `instance main`: OpenWrt gives a section without one to every instance, and `agh` must serve no DHCP.
  - A group's DNS reaches `agh` through an fw4 redirect by MAC (`d_dns_<group>`), whatever resolver the device asks; DHCP is unchanged. Later an extra gateway address per zone (decision 1b), which needs `main` off `--bind-dynamic`.
  - Groups: membership is the inventory's `dnsGroup` per host, the allowlist domains per group are in `openwrt/dns-groups.nix`; `uci.nix` refuses a group without devices and a device with an unknown group. dnsmasq adds set elements without a timeout of its own, and the kernel keeps an element's first expiry; a rule at the start of fw4's forward chain (`90-dns-groups.nft`, `update @set`) resets the expiry with every forwarded packet to an address in a set, so only unused addresses expire (decision 9a).
  - Pilot since 2026-11-17: group `ha-local` with `awtrix-ng-arbeitszimmer`, observe only. A counted rule per family (`<group> outside allowlist`) counts what the group reaches outside its allowlist; nothing is blocked. Panels "DNS groups through AdGuard" on "Homelab / gruffi DHCP" (`gruffi_fw4_set_elements`, `gruffi_fw4_rule_packets_total`).
  - `dnsmasq-full` (nftset) instead of `dnsmasq` since 2026-11-17 (`config.seed`).
- **IPv6 per host** (nixlab#221, the server network so far, `v6Zones` in `uci.nix`): every host keeps one interface id in the ULA and in the delegated prefix's /64 (the inventory's `ipv6Iid`). EUI-64 where the host forms it itself, `::<last IPv4 octet>` by DHCPv6 (`hostid`, M flag in the zone) where it cannot (macOS). A dnsmasq `dynamic-host` per host answers A and AAAA built from the bridge's current prefixes, so the records follow a new Telekom prefix by themselves (`extraconftext`, no uci option for it yet); the LAN service names are CNAMEs to their host. The per-host rules match the id alone (`dest_ip '::<id>/-64'`), one rule for the ULA and the global address. Home Assistant switched to EUI-64 with `ha network update end0 --ipv6-method auto --ipv6-addr-gen-mode eui64` (without `--ipv6-method` the Supervisor refuses: "method 'manual' requires at least an address").
- **Firewall** (fw4): zones = networks; forwardings and single rules are in `uci.nix` and follow the matrix in `docs/plan-heimnetze.md`. mgmt may reach the WAN (decision 5a on flash day).
- **PPPoE** on `lan2.7`, IPv6 by DHCPv6-PD (/56); SQM (cake) on `pppoe-wan`.
- **Offload:** flow offloading in software only. Hardware offloading (PPE) is off since 2026-11-07, as in the GL firmware: flows in the PPE bypassed cake on `pppoe-wan` and the netdev counters (node-exporter, panel), and 300/150 Mbit/s does not need it. `bridger` (a device package of the GL-BE14000 that puts bridge flows between the two switches and the WLAN into the PPE) was stopped and disabled live on 2026-11-07 for the same reason. `config.seed` leaves it out; the image lacks it only from the next build on, and `inner.sh` stops if it stays selected. The CPU bridges 2.8 Gbit/s in software, the clients have 2.5G at most.
- **LLDP** (nixlab#756): lldpd on the bridge ports lan3-lan9 and sfp, so `lldpcli show neighbors` lists the host, switch or AP behind each port; gruffi announces only its management address (`lldp_mgmt_ip`, else lldpd may pick the PPPoE or a global IPv6 address). Not on `lan2` (fibre modem) and not on the `wan` port (admin cable): the package's init script resolves `wan` as the PPPoE interface on `lan2.7`, not as the port. NixOS hosts send name and port through networkd (`EmitLLDP`) but no management address. The configuration reaches the daemon a few seconds after a restart; `lldpcli show configuration` right after it still shows `(none)`. The GS1900 switches and the OpenWrt APs run lldpd on their ports as well (`openwrt/gs1900-8hp/switch.nix`, `openwrt/ap/ap.nix`).

### Metrics

`prometheus-node-exporter-ucode` listens on `198.51.100.1:9100`, only ursalia gets there through the firewall rule `r_node_exporter`, and `r_node_exporter_mgmt` closes it for `mgmt`, whose zone accepts input otherwise. In the mesh the NetBird policies limit access (`terraform/netbird/gruffi.tf`), because NetBird accepts `wt0` ahead of the firewall zones; `r_node_exporter_mesh` has no effect while NetBird runs; vmagent on ursalia scrapes it as job `gruffi` (dashboard "Homelab / Fiber modem"). Since 2026-11-07, nixlab#178.

- **Own service:** `/etc/init.d/node-exporter`, adapted from the [package's init script by Andre Heider](https://github.com/openwrt/packages/blob/d4a4de8309c2462d29a48597c711116360a0e8fa/utils/prometheus-node-exporter-ucode/files/init). The package's service stays disabled, so an `apk upgrade` overwrites nothing.
- **Narrow jail:** own user `node-exporter` (UID 9100) instead of root, no `ubus`, only its own file from `/etc/config`. `/etc/config/wireless` is world-readable and holds the WLAN keys, and `network.wireless status` returns them too.
- **Way out:** `/usr/share/nftables.d/chain-pre/output/90-node-exporter.nft` allows this user new connections only to `203.0.113.201:80`; everything else is rejected and counted.
- **Modem collector:** `modem.uc` reads `/ONT/client/data/Status.json` (no login, needs browser-like headers, 3 s timeout) and takes only fields from a fixed list. The serial number is in the response as well and is never read. `link_status` is not read: firmware .001 showed 0 at 2500 Mbit/s, since .013 it shows 2500. The series carry `host="glasfasermodem-2"`, which is why the job needs `honor_labels`.
- **Stations:** `wifi_ap.uc` reads access points and stations through nl80211, without `ubus` (the feed's `wifi.uc` asks `network.wireless status`, whose answer holds the WLAN keys). Plus `gruffi_pci_devices`: 4 with the module working. The per-station series carry the clients' MAC and show who is home when, so the dashboard "Homelab / gruffi Wi-Fi" has no sharing link. Template: [`wifi.uc` in openwrt/packages](https://github.com/openwrt/packages/blob/85ba4cff22728b21527e4bf1e29411e7c68a4a3c/utils/prometheus-node-exporter-ucode/files/extra/wifi.uc).
- **Radios:** `wifi_ap.uc` also reads the survey of each channel in use (noise, active, busy, receive and transmit time), width and transmit power per access point, per station the last transmit rate (mode, MCS, spatial streams, width), its airtime and the expected throughput, and from the scan cache the foreign networks per primary channel, only their number and the strongest signal. It never triggers a scan. The driver's transmit counters live in debugfs, which only root reads: `/usr/sbin/mt76-stats` (cron, every minute) copies `tx_stats` and `xmit-queues` unchanged to `/var/run/mt76-stats/`, the jail mounts that directory read-only and `mt76.uc` parses it (attempts, successes, missed block acks, beamforming, multi-user, A-MPDU and A-MSDU sizes, DMA queues). The driver's own `Tx PER` line is wrong (93 % with 7 % failed), so the dashboard computes it. `cronloglevel=9`: crond logged every run as `cron.err`. Dashboard "Homelab / gruffi Wi-Fi radio", rebuilt after [mt7996app by Rudy Andram](https://github.com/rmandrad/mt7996app/tree/542392262043e4f165d70c6894603cf1ecf04b16): one tile per radio (channel, noise, busy time and neighbours belong to the radio, not to an SSID) with its stations per SSID below; no sharing link, it carries MACs. Alerts `GruffiWifiChannelBusy` (a channel busy above 70 % for 30 minutes) and `GruffiMt76StatsStale`. Kernel messages (DFS, firmware) do not reach VictoriaLogs, so the event panel shows hostapd only. nixlab#491; per-link metrics for MLO in nixlab#490.
- **Leases:** `dhcp_leases.uc` reads `/tmp/dhcp.leases`, the only file from `/tmp` in the jail, and needs neither `ubus` nor root. dnsmasq rewrites the file in place, so the mount stays valid. Networks and pools come from the uci section `collector dhcp_leases`, derived from the inventory. Client hostnames are not trusted: only letters, digits, `.`, `_` and `-`, at most 63 characters. The series carry MAC and hostname, so the dashboard "Homelab / gruffi DHCP" is not for public sharing. Alert `DhcpPoolFilling` above 80 % for 30 minutes. nixlab#115.
- **dyndns:** `/usr/sbin/ddns-home` keeps the home line's dyndns name (`uplinks.home.dyndnsName`) on the PPPoE IPv4 and gruffi's own global address in the `server` network, for CrowdSec's home exemption on the public hosts ([WAF](#home-line), nixlab#444). It runs from `/etc/hotplug.d/iface/95-ddns-home` when `wan` or `wan6` comes up and from cron every 15 minutes, and sends one request with both families only when something changed, compared with its state and the authoritative answer from `ns1.desec.io`. Settings in `/etc/config/ddns_home`, the token (it may write only the name's A and AAAA) in `/etc/ddns-home.token`, 0600. The request goes through `/usr/libexec/ddns-home-request` (ucode with the `uclient` module, packages `ucode-mod-uclient` and `ucode-mod-uloop`), which reads the token file itself, so the token is in no command line (nixlab#451). A gruffi flashed before that gets the two files by hand until the next image: first `apk add --simulate ucode-mod-uclient ucode-mod-uloop` (it must name only these two modules, no upgrade of `ucode`, `libucode` or `libuclient`), then `apk add` them, copy `openwrt/gruffi/ddns-home-request.uc` to `/usr/libexec/ddns-home-request` and `openwrt/gruffi/ddns-home.sh` to `/usr/sbin/ddns-home` (both `chmod 755`, the helper first). After a token rotation `just gruffi-ddns-token` puts the new token on. `ddns_home.uc` exports `gruffi_ddns_in_sync`, `gruffi_ddns_last_error` and timestamps from `/var/run/ddns-home/state`, never the addresses. Alerts `GruffiDyndnsOutOfSync`, `GruffiDyndnsNotRunning`.
- **Flows:** one `softflowd` per bridge `br-lan.191`-`195` exports IPFIX to ursalia, before NAT. goflow2 runs as a child of Vector there (`hosts/ursalia/flows.nix`), which adds the device from the inventory by MAC and AS and country from DB-IP Lite, then ships to VictoriaLogs on grammi, 30 days. Bytes match conntrack with offloading on (nixlab#59). softflowd sets `br-lan` to promiscuous mode. A flow appears when it ends, long ones every minute. Connections between two VLANs count once. Internal includes gruffi's delegated IPv6 prefix: `ipv6_prefix.uc` reports the one from DHCPv6-PD (its unreachable route in `/proc/net/ipv6_route`), Vector reads it back from VictoriaMetrics every 5 minutes; the inventory's prefix length is the fallback. Alerts `GruffiPrefixLengthMismatch` (live length differs from the inventory) and `GruffiNoDelegatedPrefix`. Connections inside one VLAN are mostly not visible. Multicast and broadcast are dropped. `/etc/hotplug.d/iface/90-softflowd` restarts it when a network comes up. Alert `FlowExportStopped`.
- **Log:** `logd` sends the system log, DHCP events included, by UDP to Vector on ursalia, which only takes it from gruffi. It appears in VictoriaLogs as `host=gruffi`. The dashboard "gruffi DHCP" shows the DHCP events.
- **Modem firmware:** .013 since 2026-11-07, installed by hand; the modem was still on .001 with automatic updates on. The weekly version check compares `modem_info` with the newest version in [Telekom's list](https://www.telekom.de/hilfe/downloads/firmware-aenderungen-glasfaser-modem-2). If Telekom changes the PDF's format, it reports "unknown".
- **No flash needed:** packages installed with `apk add`, files with `scp`. `config.seed` and `gen-files.sh` take everything along in the next build; `sysupgrade -n` removes live-installed packages. The dry run only checks who reaches the exporter's port, not the exporter itself.
- **Temperatures and fan:** `hwmon.uc` reads the CPU, the three mt7996 sensors, fan speed and PWM from `sysfs`, under the names of the upstream node_exporter. Dashboard "gruffi cooling". Live since 2026-11-09, nixlab#255.

### Fan

[fancontrol by JiaY-shi](https://github.com/JiaY-shi/fancontrol/commit/bdd72939b50a483333a6928f37bddce31259c002) (MIT) drives the fan continuously instead of the kernel's three levels. It reaches gruffi with the next image; until then the kernel is in charge. The curve is `fanSettings` in `openwrt/gruffi/uci.nix` (nixlab#255).

- **Curve:** off below 55 °C, then from PWM 40 (about 1430 RPM) linearly up to PWM 240 at 85 °C; off at 52 °C. No kick: from PWM 30 up the fan starts from standstill.
- **Sensor:** the CPU zone only. The dashboard shows the Wi-Fi sensors; if they stay well above the CPU, the curve should follow them too, which needs a patch.
- **Cap of 240:** also for sensor failure and exit, which default to 255. OpenWrt's device tree says 255 stalls this fan. Measured, it ran at 5370 RPM for 5 s, and [Tomato64](https://github.com/tomato64/tomato64/blob/8b144be1b07c406abada39a4a7d4c75e031f587d/tomato64/board/arm64/be14000/linux-patches/00002-mt7988a-glinet-gl-be14000.dts.patch) measures no stall on stock firmware either. There was no long run; 240 costs about 5 % of the speed.
- **Kernel as fallback:** `step_wise` stays active and writes its level at every trip crossing, until the daemon corrects it within 2 s. So that this does not disturb while cooling down, `fan-trip` moves the lowest trip from 60 °C to `start_temp` at boot. `user_space` would be calmer, but without the daemon nothing would react to heat.
- **Measuring:** a write to `pwm1` also moves the cooling device's `cur_state`, so tests must not read the old value from it.
- **Load:** full CPU load without the fan reached only 54.8 °C in 4 minutes, from 51 °C. Traffic and Wi-Fi were not part of this.

### Changes

Nothing on the device is changed by hand for good – changes go into `uci.nix` (or the inventory), then:

1. `nix develop -c openwrt/gruffi/build.sh` – build on ursalia (needs 1Password for sops).
2. `nix develop -c openwrt/gruffi/dryrun.sh` – runs the last build's `90-gruffi` in an OpenWrt x86 VM on ursalia (QEMU/KVM without a network device or watchdog device, the clients as namespaces inside the VM on veth ports named like gruffi's) and checks per network: DHCPv4 lease (pool, router, DNS), the first reservation, the RA (ULA prefix, DNS) with `rdisc6`, IPv6 per host (M flag, hostids, AAAA from the ULA and from a stand-in for the delegated prefix added after dnsmasq started, CNAMEs, fw4 rules by interface id), plus `fw4 check`, the number of DHCP ranges, the modem's access per zone, that only ursalia reaches the node exporter's port, and the DNS groups (`agh`'s and `main`'s settings, no DHCP in `agh`, the sets, the redirect by MAC, an answer through the fallback to `main`, no redirect for other MACs). With `--no-dhcpv4` it has to fail. Until nixlab#181 the dry run used privileged containers, which could reset ursalia through its hardware watchdog. The dry runs of ap-og and sw-og-flur still work that way; the WLAN bridges' runs in two VMs (`openwrt/bridge/dryrun.sh`).
3. Image to gusto and gruffi, compare SHA-256, `sysupgrade -T`, then `sysupgrade -n`.
4. Join gruffi to the mesh again: `sysupgrade -n` drops the registration and the old peer stays behind, so delete it in the NetBird dashboard first. `just netbird-key-gruffi` puts a new setup key on the clipboard, the join command is in `terraform/netbird/gruffi.tf`. Without `--management-url`, `netbird up` goes to NetBird's cloud.

For changes on the running device (test rules, reservations until the next build): set uci, `uci commit`, then `fw4 reload` or `/etc/init.d/dnsmasq restart` where that is enough. `/etc/init.d/network reload` is allowed (`wifi up`, `wifi down` and `wifi reload` trigger it too), but check afterwards that `lan2` receives, for example with a ping to the modem. On 2026-11-02 `lan2` stopped receiving after several reloads until a reboot; on 2026-11-06 that did not recur in 11 reloads on a newer image (nixlab#94). Changes to `lan2.7` or `wan` and to ports with a device attached are untested there, so prefer a reboot for those.

### Measured performance

Measured on 2026-11-03 on the image from PR head `e3d333fa67` (xfr and iperf3, 8 s per run, 1/4/8 streams):

| Path | Link | Result |
| --- | --- | --- |
| lan4 → lan3, switched | 2.5G | 2.35 Gbit/s both ways, 0 retransmits |
| lan5 → lan3, routed | 2.5G | 2.31–2.34 Gbit/s |
| wan → lan3, routed | 10G | 2.34 Gbit/s (the 2.5G peer is the limit) |
| sfp → lan3 with Cisco SFP-H10GB-CU1M= or MikroTik S+RJ10 | 10G | 2.2–2.35 Gbit/s; the S+RJ10 gets 1.5 W and runs at 48–55 °C |
| iperf3 to gruffi itself via wan or sfp | 10G | 9.39 or 9.31 Gbit/s from gruffi, 4–4.6 Gbit/s to gruffi (its CPU as the receiver) |
| two 10G clients between wan and sfp, one VLAN (tagged on sfp) | 10G | ~2.8 Gbit/s – bridged in software (no flow in the PPE) |

So the ports are clean up to what the peers can do; details in nixlab#94 and in the [report in the PR](https://github.com/openwrt/openwrt/pull/26215#issuecomment-6609794789).

### Known issues

- **Wi-Fi module can go missing** (nixlab#93): from 2026-11-02 to 2026-11-06 both PCIe controllers got no link at boot (`PCIe link down, current LTSSM state: detect.quiet`, probe -110), reboots included. The first 30 s power cut cleared it; since then the module has come up on every boot, warm and after 2 s without power too. The trigger is unknown. If it returns: save `dmesg`, then 30 s without power. Without the module the power strip is unreachable, so press its button on site and plug in ap-og. Since 2026-11-07 the alert GruffiWifiMissing reports it, and Home Assistant also sends a push when the strip is out of reach (nixlab#191).
- **`network reload` with a check afterwards** (nixlab#94, see [Changes](#changes)).
- **lan4/lan5** received nothing on older images – fixed in the PR by the MDI swap patch (`967-54`); from head `e3d333fa67` on, `ethtool -S lanN` also shows the YT9224 hardware counters (`967-55`).
- **First boot after a power cut:** PPPoE often needs one or two PADO timeouts (35 s each) because the old session still hangs at the ISP; after a warm reboot PPPoE is up at once.

### Power watchdog

`gruffi-power-watchdog` on ursalia notices that gruffi is dead, and reaches the strip that powers it over Bluetooth LE, because ursalia has no network path to `shelly-strip-og-flur` without gruffi. **It is a dry run: it logs when it would power-cycle gruffi and cannot switch.** Code: `pkgs/gruffi-power-watchdog`, `hosts/ursalia/gruffi-power-watchdog.nix`; state and next steps in nixlab#177.

ursalia (`lan3`), zorlock (`lan4`) and homeassistant (`lan7`) are wired directly to gruffi, so a cable link or another LAN device says nothing about gruffi. The second sign is the strip's own Wi-Fi state, read over BLE, since the strip joins gruffi's WLAN:

| gruffi answers ping in the LAN | Strip's Wi-Fi | Meaning | Decision |
| --- | --- | --- | --- |
| no, for 10 min | disconnected, for 10 min | gruffi off or dead | `would-cycle` |
| no | connected | cable, NIC, or gruffi half alive | `lan-down-wifi-up`, nothing |
| yes | any | gruffi is alive | `healthy`, nothing |

Brakes: nothing in the first 10 minutes after ursalia boots, at most one action in 30 minutes and 3 in all, then it stops until `gruffi-power-watchdog reset`. BLE without an answer never counts as evidence. A BLE read once a day keeps the path checked (alert `GruffiWatchdogBleStale`).

**Before planned work on gruffi** (sysupgrade, a flash, long maintenance), in a root shell on ursalia:

```bash
gruffi-power-watchdog hold 2h "sysupgrade"
```

```bash
gruffi-power-watchdog release
```

A hold lasts at most 24 hours and ends by itself. `gruffi-power-watchdog status` shows the hold and the count.

**Pairing the strip**, once, while gruffi works. Until then every BLE read fails and the decision stays `lan-down-witness-unknown`. Enable BLE RPC, open pairing, then on ursalia pair with `bluetoothctl` (`agent NoInputNoOutput`, `default-agent`, `scan le`, `pair 00:00:5E:00:53:19`). The BLE address is the strip's Wi-Fi MAC plus 2.

```bash
ssh gruffi "wget -qO- 'http://203.0.113.19/rpc/BLE.SetConfig?config=%7B%22rpc%22%3A%7B%22enable%22%3Atrue%7D%7D'"
```

```bash
ssh gruffi "wget -qO- 'http://203.0.113.19/rpc/BLE.StartPairing?timeout=180'"
```

BLE needs the kernel's supervision timeout raised: with the default 420 ms, 6 of 10 connections dropped at -84 dBm with `Connection Timeout (0x08)`, with 6 s none did (`ConnectionSupervisionTimeout=600`). BlueZ reports such a drop as ATT error `0x0e`; the strip does not send it. The strip's RPC runs over GATT as described in Mongoose OS' [rpc-gatts](https://github.com/mongoose-os-libs/rpc-gatts/blob/fa706f66f4bf3632c042248dbf0bf98b5dd60f73/README.md) (Cesanta) and Shelly's [BLE documentation](https://shelly-api-docs.shelly.cloud/gen2/ComponentsAndServices/BLE/).

### Troubleshooting

| Symptom | Cause and fix |
| --- | --- |
| SSH to gruffi: "Permission denied (publickey)" with "communication with agent failed" | The 1Password SSH agent wants the key `gruffi.homelab.example` approved (again) – confirm the dialog in 1Password |
| "Host key verification failed" after an upgrade | `sysupgrade -n` creates new host keys; compare the new fingerprint with the one from the upgrade check and put it into the inventory (`hosts.gruffi.sshHostKeys`) |
| "No route to host" to LAN addresses from the Claude app's terminal pane | The app lacks the macOS "Local Network" permission; Terminal.app works |
| From gusto on a cable into the server network "Connection refused" although the peer runs | `netbird down` removes the server network's route including the direct route over the cable; traffic then goes via gruffi, which rejects forwards within one zone. After `netbird down`, switch the network interface off and on once |
| A USB adapter only does ~300 Mbit/s | It is attached at USB 2.0 (`ioreg -r -c IOUSBHostDevice -l -w0`, `UsbLinkSpeed` = 480000000) – another cable or straight into the Mac |
| No DHCP in a network | `grep dhcp-range /var/etc/dnsmasq.conf.*` – missing ranges mean `dhcpv4=server` is missing |

## Inventory

`inventory.json` lists every machine of the lab, whether this flake configures it or not: what kind of device it is (vendor, model, serial), where it stands, how that place reaches the internet, what it runs on or is built into, where its power comes from, how its disk gets unlocked after a reboot, its networks, interfaces and addresses, and its SSH host keys. On top of the machines: the services they run and the ones bought from outside, what each service needs, where its data is backed up to, and the providers and contracts behind hosts, lines and services. These are the facts a NixOS config does not hold. Today the host keys are used: every host's known_hosts comes from here, and `nix flake check` ties them to the age keys in `.sops.yaml`. Later the rest is meant for grouping in the topology and for alert dependencies (an uplink is down, so don't page for every host behind it).

What it holds today is drawn on the [lab map](#lab-map): every host and every service by site, with clickable dependencies.

| File | Role |
| --- | --- |
| `inventory.json` | The data. JSON, so Nix (`builtins.fromJSON`) and OpenTofu (`jsondecode`) can both read it without help. |
| [`lib/inventory.nix`](https://github.com/tioan/nixos-homelab-inventory/blob/v0.1.0/lib/inventory.nix) of [nixos-homelab-inventory](https://github.com/tioan/nixos-homelab-inventory) | Format (`spec`), validation, derived view, JSON Schema generator (`mkInventory`, the flake input `homelab-inventory`). |
| `lib/inventory-lab.nix` | The lab's part: mesh domain, the OpenWrt hosts, the fields `dnsGroup` and `web`, the gruffi uplink rule and the web rules. With it, `flake.nix` exposes `lib.inventory`. |
| `inventory.schema.json` | JSON Schema for the editor (completion, hover help, inline errors). Generated, never edited. |
| [`tests/inventory.nix`](https://github.com/tioan/nixos-homelab-inventory/blob/v0.1.0/tests/inventory.nix) of the input, `tests/inventory-lab.nix` | Tests for the validator: a complete example inventory and one case per rule; the lab's fields and rules on the same base. |
| [`lib/software.nix`](https://github.com/tioan/nixos-homelab-inventory/blob/v0.1.0/lib/software.nix) of the input | What the services run, read from the host configurations (`lib.software`, `just services`). |
| `flake.nix` | `lib.inventory`, the checks, and `programs.ssh.knownHosts` for every host (NixOS and nix-darwin). |

Rule of thumb for what goes in: **only what cannot be derived from a config.** OS, architecture, CPU/RAM, mesh address and exporters stay out; `topology.nix` reads those from `nixosConfigurations`. A service's version, license and language are read from its package, not written down. What a service *needs* and where its data *should* go is intent, not config – that is in here (`dependsOn`, `backup`). Every relation is stored in **one direction only**; the reverse is derived, so the two cannot disagree.

### Structure

Nine sections, each an object of entries keyed by id. Ids are lower-case letters, digits and dashes (usable unchanged as Graphviz node or label values).

```
owners    ◄──────── hosts.owner
providers ◄──────── uplinks.provider, sites.provider, services.provider, contracts.provider
contracts ◄──────── hosts.contracts[], uplinks.contracts[], services.contracts[]
uplinks   ◄──────── sites.uplinks[]
sites     ◄──────── hosts.site, networks.site
networks  ◄──────── hosts.interfaces.<name>.network
overlays
hosts     ◄──────── hosts.runsOn / inside / power / manages[] / unlock.tang[], networks.dhcpServer, services.hosts[]
services  ◄──────── services.dependsOn[] / uses[] / endpoints[].via / backup[].to
```

A `"$schema": "./inventory.schema.json"` key at the top is allowed and ignored; it tells the editor where the schema is.

#### owners

Who administers a device: it decides whom to call and what may be changed.

All fields with type, default and meaning: [Inventory schema → owners](#owners-1).

#### uplinks

An internet line. Several sites may share one (rarely), one site may have several (primary and backup).

All fields with type, default and meaning: [Inventory schema → uplinks](#uplinks-1).

All fields are optional, so a line can be entered before its details are known.

#### sites

A place where devices stand.

All fields with type, default and meaning: [Inventory schema → sites](#sites-1).

#### hosts

Every device with an address that matters: servers, VMs, routers, APs, KVMs, PDUs, appliances.

All fields with type, default and meaning: [Inventory schema → hosts](#hosts-2).

##### Kinds

| Kind | For |
| --- | --- |
| `server` | Physical machine running services |
| `hypervisor` | Physical machine running VMs/containers for others |
| `vm`, `container` | Virtual; the only kinds that may have `runsOn` |
| `router`, `switch`, `ap` | Network (`ap` = WLAN access point) |
| `pdu`, `ups` | Power |
| `kvm` | IP-KVM, external or as a card inside its host; the only kind that may have `manages` |
| `nas`, `workstation`, `laptop` | As named |
| `phone`, `tablet`, `watch` | Mobile devices: iPhone, iPad, Apple Watch; usually with `availability: intermittent` |
| `appliance` | Anything else with an address: Apple TV, printer, … |

**Web interface.** `web` records how an unmanaged device's own web interface stands against the web baseline the NixOS hosts follow (`modules/web-baseline.nix`): `redirect` – port 80 only redirects to https, probed from ursalia like the lab's own port 80 (`modules/public-probes-targets.nix`, unless `availability: intermittent`); `plain` – pages over plain HTTP, an accepted gap whose reason goes into `gap`; `none` – no web interface. Without a `web` entry a device counts as `none`. `gap` also holds what a redirecting device still lacks, such as headers or a trusted certificate.

Whether a host is virtual follows from `kind` (`vm`, `container`) – not from `runsOn`. A rented VM is a `vm` without `runsOn`: the provider's hypervisor is not in the inventory.

##### Operating system

`osFamily` says what a host runs, without the version: a family stays true after the next upgrade, a version in the inventory goes stale unnoticed. The field narrows down which hosts a vulnerability or an update can affect; what exactly is installed (OpenSSH or Dropbear, which libc) it does not say.

| Value | For |
| --- | --- |
| `nixos`, `macos` | For flake configurations read from `nixosConfigurations` or `darwinConfigurations`, not to be entered there; by hand only outside the flake (a NixOS container, a Mac managed by someone else) |
| `ios`, `ipados`, `watchos`, `tvos`, `android` | Mobile devices and Apple TV |
| `openwrt` | OpenWrt |
| `glinet` | GL.iNet's firmware: based on OpenWrt, but it comes from the vendor. To find "everything based on OpenWrt", query both values |
| `haos`, `proxmox` | Home Assistant OS, Proxmox VE |
| `esphome`, `wled`, `awtrix`, `openepaperlink` | Open firmware on small devices |
| `vendor` | The manufacturer's firmware, nothing more to say; which one follows from `vendor` and `model` |

Outside the flake the field stays out until it is known: the host is then listed in `pending`. Two places check values kept by hand, so that a reflashed device shows up:

- **In the repository** (`just inventory-test`, no network): every host with an `openwrt/<id>/uci.nix` must be `openwrt`.
- **On the device** (`just inventory-collect`): for devices with `openwrt`, `glinet`, `haos`, `proxmox`, `nixos` or no value yet it logs in over SSH – through the entry in `~/.ssh/config`, else as root at the fixed address – and reads `/etc/os-release`; `/etc/glversion` means `glinet`, `/etc/pve` means `proxmox`. A missing value is filled in, a differing one printed (taken with `--force`). Without a login or with an unknown `ID` the value stays unchecked; for `openwrt/<id>/` only the repository check holds then. Home Assistant's SSH access lands in a container, so `haos` can mostly not be confirmed this way.

#### networks

A layer-2 network with its IPv4 prefix: the home LAN, a VLAN in the hackerspace.

All fields with type, default and meaning: [Inventory schema → networks](#networks-1).

A network without any interface is allowed – it can be entered before its devices are.

#### overlays

A network that is not at any site: the NetBird mesh every peer joins wherever it is. Kept apart from `networks`, which are layer-2 networks at a site (and which Tofu filters by site). The hosts read the mesh's ranges as `lab.mesh` (`modules/lab.nix`, set in `flake.nix`) instead of repeating them in their allow lists.

All fields with type, default and meaning: [Inventory schema → overlays](#overlays-1).

#### providers

A company or club the lab depends on: an ISP, a hoster, a service bought from outside, the hackerspace.

All fields with type, default and meaning: [Inventory schema → providers](#providers-1).

#### contracts

What is paid to a provider. One provider may have several – two VMs and an extra IPv4 at one hoster are three contracts. Hosts, lines and services name their contracts (`contracts: [...]`); what a contract covers is derived.

All fields with type, default and meaning: [Inventory schema → contracts](#contracts-1). The cost is in whole cents per month, per year – with the month it is charged in – or once, in its own currency; totals are kept per currency and never converted.

Customer and contract numbers do **not** go into `inventory.json`: they are in `inventory.secrets.yaml` (sops, workstation and admin key), keyed by contract id. Nothing reads that file automatically.

```yaml
realtox-grammi:
  customer: "…"
  contract: "…"
```

#### services

What the hosts run, and what is bought from outside. Per-host plumbing (sshd, exporters, vmagent, Vector, CrowdSec, the mesh client) is not a service here – it is the same on every host and lives in the modules.

All fields with type, default and meaning: [Inventory schema → services](#services-1).

**Dependencies.** `dependsOn` and every `via` are the hard ones: together they must be free of cycles, and a service may not hard-depend on a less critical one (a `core` service on a `lab` one) – raise the other or move it to `uses`. `uses` is not part of the chain: when Pocket ID is gone, NetBird keeps its tunnels and only refuses new logins.

**Backups.** A copy counts as *off-host* when its target runs on none of the service's own hosts, or is a service from outside. A `stateful` service on hosts without an off-host copy is not an error but is listed in `gaps` – local snapshots on the same disk are no backup.

### Interfaces

`hosts.<id>.interfaces` maps interface names to their data. The name is what the OS calls it (`eno1`, `wlp2s0f0`, `en0`); for an appliance any label (`lan`, `wan`). A VLAN interface on a trunk (`eno1.20`) is an entry of its own; its VLAN id comes from its network.

```json
"interfaces": {
  "eno1":    { "mac": "52:54:00:12:34:56", "medium": "ethernet", "speed": 10000,
               "connector": "sfp-plus", "module": { "kind": "mm", "standard": "10gbase-sr" }, "linkLocal": "eui64",
               "network": "lan", "ipv4": { "mode": "reserved", "address": "192.0.2.10" } },
  "eno1.20": { "network": "iot", "linkLocal": "fe80::1234", "ipv4": { "mode": "dhcp" } }
}
```

All fields with type, default and meaning: [Inventory schema → hosts](#hosts-2).

**Link-local.** Only with EUI-64 does the address follow from the MAC (`fe80::` + MAC with the U/L bit flipped and `ff:fe` in the middle); the derived `ipv6LinkLocal` is computed then. Many systems use `stable-privacy` instead (RFC 7217: stable, but not computable), macOS and tvOS do not derive it from the MAC either. When the address is stable and known, enter it directly (`"fe80::…"`); `just inventory-collect` does exactly that when it does not match EUI-64. `eui64` needs a `mac`; with a *locally administered* Wi-Fi MAC (private Wi-Fi address) it is an error, because that MAC – and with it the address – is usually random. A locally administered Ethernet MAC is fine (QEMU's `52:54:00:…` is one).

**Link.** What an interface can do at most, not what it negotiates – that comes from the metrics (`node_network_speed_bytes`), see [Monitoring → Alerting](#alerting). Ethernet: `speed` in Mbit/s (`1000`, `2500`, `10000` …, only the usual steps), `connector` (`rj45`, `sfp`, `sfp-plus`, `sfp28`, `qsfp-plus`, `qsfp28`), and for a cage `module`: `kind` (`dac`/`aoc` a fixed cable, `sm`/`mm` a transceiver for singlemode/multimode fibre, `copper` an RJ45 transceiver) and optionally the `standard` printed on it (`10gbase-sr`, `1000base-lx` …). `speed` is what works with what is plugged in: at most what the connector and the standard carry. The standard fixes the kind (SR/SX/LRM multimode, LR/ER/BX singlemode, `-t` copper; 1000BASE-LX both, with a mode-conditioning cord over multimode); a DAC/AOC has none. Wi-Fi: `wifiStandard` (`wifi4` … `wifi7`, `wifi6e` on its own). All optional – filled in for our own servers and routers, not for VMs and appliances.

**IPv4 – `ipv4.mode`:**

| Mode | Meaning | Rules |
| --- | --- | --- |
| `reserved` | Fixed DHCP lease by MAC (reservation on `dhcpServer`) | `address` and `mac` required; the network needs a `dhcpServer`. MAC not looked up yet: the placeholder `aa:bb:cc:dd:ee:ff` - never passed on (`mac` null in the derived view, not in `reservations`), listed under `pending` |
| `static` | Configured on the device itself | `address` required; outside `dhcpPool` |
| `dhcp` | Dynamic | no `address` |

Every `address` lies inside the network's `ipv4` prefix, is neither network nor broadcast address (except /31, /32) and occurs once per network. A network without `ipv4` cannot take addresses.

**IPv6** is in here only as link-local and as a fixed prefix per network: DHCPv6 reservations hang on the DUID, not the MAC, and an ISP prefix (SLAAC) changes.

### SSH host keys

`sshHostKeys` holds a device's public host keys – for managed and unmanaged devices alike – as `"<type> <base64>"` without the comment: `ssh-ed25519`, `ecdsa-sha2-nistp256/384/521` or `ssh-rsa`. One ed25519 key is enough; others only when the device has no ed25519 (Dropbear, KVMs). Checked: the format, that the key data matches its type (the base64 starts with the encoded type name), and that no key occurs twice – a cloned VM that kept its host key would show up that way.

Where they go:

| Consumer | How |
| --- | --- |
| Every NixOS host and zorlock | `programs.ssh.knownHosts` from `lib.inventory.knownHosts` (`profiles/known-hosts.nix`, in the common and darwin profiles). Deploys and ursalia's unattended push to cuckoosegg need no trust-on-first-use |
| gusto (workstation) | `programs.ssh.knownHosts` like every host – `/etc/ssh/ssh_known_hosts` after the next `just mac-switch` |
| A workstation outside this repo | `just known-hosts` writes `~/.ssh/known_hosts.nixlab`; ssh reads it with `UserKnownHostsFile ~/.ssh/known_hosts ~/.ssh/known_hosts.nixlab` under `Host *` in `~/.ssh/config` |
| `.sops.yaml` | `checks.inventory-sops`: for every managed host, `ssh-to-age` of its ed25519 key must give the age recipient `&<host>` in `.sops.yaml`. Catches a host key that changed (reinstall, rotation) without `sops updatekeys`, and a mistyped key. Hosts without a key yet are skipped |

Names per key: the host's id, for managed hosts `<host>.peer.homelab.example` (the mesh name), and every fixed IPv4 address of its interfaces (`static`/`reserved`). One entry per key, named `<host>` or `<host>-<n>` with several keys.

### Collecting from the devices

`just inventory-collect` fetches what is tedious to type:

- **Managed hosts**, over the mesh (root, zorlock as `admin`):
    - host keys via `ssh-keyscan` (only the ed25519 one when there is one);
    - per interface name, MAC, `ethernet`/`wifi` and link-local – `eui64` when the address matches the MAC, otherwise the address itself. On Linux every interface with a device behind it (hardware or virtio; no `lo`, mesh, tunnels, bridges, veths), on macOS the hardware ports without Thunderbolt;
    - for hardware that is not virtual: `vendor`, `model`, `productId`, `serial`. On Linux from `/sys/class/dmi/id` (Lenovo: model from `product_version`, machine type from `product_name`; everybody else: model from `product_name`), on macOS from `system_profiler` (model as "Mac mini (M4, 16 GB)", the model identifier as `productId`). Placeholders like "To be filled by O.E.M." are dropped.
- **Unmanaged devices**: host keys, at their first fixed IPv4 address – enter `network`/`ipv4` first; for devices with a Linux shell also `osFamily` (see [hosts](#hosts-1) above).

| Call | Effect |
| --- | --- |
| `just inventory-collect` | All devices; **adds** only what is missing, a differing value is printed and kept |
| `just inventory-collect ursalia beryl` | Only these devices |
| `just inventory-collect --force ursalia` | Takes the device's value where it differs, and prints each value it overwrote |

A changed host key should be a decision, hence `--force` – best with the host named. Even `--force` never touches what the device does not report: `network`, `ipv4`, notes, and interfaces it no longer has (remove those by hand).

### Relations

| Field | Meaning | May point at | Derived reverse |
| --- | --- | --- | --- |
| `runsOn` | Virtualisation | `vm` → `hypervisor`; `container` → `hypervisor`, `server`, `nas`, `vm` | `guests` |
| `inside` | Physical installation (PCIe card, module) | any host | `contains` |
| `power` | Power supply | any host | `powers` |
| `manages` | Out-of-band access (on the KVM) | any host but itself | `managedBy` |
| `unlock.tang` | Tang server for NBDE | any host but itself | `tangClients` |
| `interfaces.*.network` | Network membership | a network at the host's site | `networks.<id>.interfaces` |
| `networks.dhcpServer` | DHCP for a network | a host with an interface in it | – |

`runsOn`, `inside` and `power` together form the dependency graph: what a host cannot work without. It must be free of cycles; the derived `upstream` of a host is its transitive closure. `runsOn` and `inside` exclude each other.

`inside` says nothing about power: whether a PCIe KVM card lives off its host's slot (standby power) or off PoE/USB is what `power` says. A card that only draws from the slot gets `"power"` set to its host. Then "host and KVM both gone" points at power or network, "host gone, KVM still there" at the OS – and the KVM is the way in.

### Disk unlock

```json
"unlock": { "methods": ["tpm", "nbde"], "threshold": 1, "tang": ["nas"], "fallback": "remote-ssh" }
```

All fields with type, default and meaning: [Inventory schema → hosts](#hosts-2).

| Case | `unlock` |
| --- | --- |
| Unencrypted | leave out |
| TPM, passphrase at the console as fallback | `{"methods": ["tpm"], "fallback": "console"}` |
| Only a human, over SSH (e.g. FileVault) | `{"methods": [], "fallback": "remote-ssh"}` |
| TPM **or** Tang | `{"methods": ["tpm", "nbde"], "tang": ["a"]}` |
| TPM **and** Tang (disk only unlocks in its own network) | `{"methods": ["tpm", "nbde"], "threshold": 2, "tang": ["a"]}` |
| Only Tang, two servers | `{"methods": ["nbde"], "tang": ["a", "b"], "fallback": "console"}` |

NBDE is a dependency of its own: a host that **needs** Tang (`nbde` without `tpm`, or `threshold` 2) only comes back once one of its Tang servers is up unattended itself. The validator follows these chains. Is there a host that would never come up without a human – two hosts that are each other's only Tang server, or a Tang server that itself waits at a passphrase prompt – that is an error. The derived `unattendedBoot` says per host whether it comes back after a reboot or power cut on its own.

Not checked: whether a Tang server actually runs Tang. That lives in its config, not here.

### Validation

`nix flake check` (or just the inventory part: `just inventory-test`) validates in three stages. Each stage only runs when the one before found nothing, so a typo does not turn into twenty follow-up errors. Every error names the path:

**1. Structure** – top level first, on its own, then every entry:

- only `$schema` and the nine sections at the top, all of them present
- valid ids and interface names, no unknown fields (catches typos), required fields present
- types, enums, minimums/maximums, formats (MAC, IPv4 address and prefix, IPv6 prefix, ULA /48, link-local, SSH key), no duplicates in lists
- references point at an existing entry of the right section

```
hosts.vps.critcality: unknown field (known: availability, contracts, criticality, inside, interfaces, kind, managed, manages, model, note, osFamily, owner, power, productId, runsOn, serial, site, sshHostKeys, unlock, vendor, web)
hosts.nas.interfaces.eno1.mac: "52-54-00-12-34-56" is not a lower-case MAC address like aa:bb:cc:dd:ee:ff
hosts.app.runsOn: "pve2" is not in hosts
uplinks.fiber-home.asn: expected a whole number, got "AS64496"
```

**2. Rules between entries:**

- `runsOn` only for `vm`/`container` and only on an allowed kind; not together with `inside`
- `manages` only for `kvm`; nothing points at itself
- `runsOn`/`inside`/`power` without cycles
- `site` present or inheritable; an explicit `site` matches the inherited one
- every site has an uplink; no uplink, site or owner without use; IPv6 details of an uplink only with `ipv6`
- `unlock`: at least a method or a fallback; `threshold` ≤ number of methods; `tang` exactly when `nbde`
- `web` only on unmanaged devices; `web.gap` required with `http: plain`
- `managed` agrees with `flake.nix`: every `nixosConfigurations`/`darwinConfigurations` entry is in here as managed, and every managed entry has a configuration
- `osFamily` is not set by hand on a flake configuration; a host with `openwrt/<id>/uci.nix` is `openwrt`
- hardware: `vendor`/`productId`/`serial` not on `vm`/`container`; no serial twice
- SSH keys: key data matches the type, no key on two devices
- interfaces: network at the host's site; `ipv4` needs a network, `address` according to the mode, inside the prefix, not network/broadcast, static outside the pool, unique per network; `reserved` needs `mac` and a `dhcpServer`; MAC unique and not multicast; a locally administered MAC only with `macLocal` (a provider's VM, a device with a fixed local MAC), `macLocal` only on such a MAC, private Wi-Fi addresses do not belong in the inventory; `eui64` needs a MAC and no private Wi-Fi MAC; `speed`/`connector`/`module` only on ethernet, `wifiStandard` only on wifi; `speed` within connector and standard; `module` only in a cage, `kind` matching the standard, no standard on a DAC/AOC
- networks: prefix without host bits; pool inside the prefix, start ≤ end, only with `ipv4` and `dhcpServer`; `dhcpServer` at the site and with an interface in the network; VLAN id unique per site; `ipv6SubnetId` unique per site and inside the primary uplink's delegated prefix
- services: exactly one of `hosts`/`provider`; `package` only on managed hosts and not with `version`; no `core`/`service` service on an `intermittent` host; no reference to itself, nothing in both `dependsOn` and `uses`, no hard dependency on a less critical service; `dependsOn`/`via` without cycles; `via` with `proxy`, not with `loopback`; every `fqdn` once per port; `backup` only for `stateful`, `to` required with `restic`/`arq`, optional with `ha-backup`, not with the others, and at a `stateful` target; `contracts` only with `provider`
- contracts: `dueMonth` exactly with `year`; `renews` not before `since`; a contract named by a host, line or service is with that one's provider (a host: the provider of its site); no provider nothing refers to

```
hosts.app.runsOn: a vm cannot run on nas (kind nas; allowed: hypervisor)
hosts: runsOn/inside/power form a cycle through pve, ups1
hosts.laptop.managed: true, but flake.nix has no configuration of that name
hosts.router.interfaces.lan.ipv4.address: 192.0.2.150 is static but inside the DHCP pool of network lan
networks.lan.vlan: 20 is also used by networks.iot at site home
hosts.router.sshHostKeys[0]: same key as hosts.nas.sshHostKeys[0] - a cloned machine that kept its host key?
services.auth.dependsOn: docs is lab, less critical than this core service - raise it or move it to uses
services.proxy: a core service cannot run on laptop (availability intermittent) - make it lab or move it
services: dependsOn/via form a cycle through notes, proxy
hosts.vps.contracts: isp-fiber is with isp, the site dc with hoster
contracts.vps-plan.cost.dueMonth: required with period year - the month it is charged in
```

**3. Unlock chains** – see [Disk unlock](#disk-unlock):

```
hosts.nas.unlock: never unlocks unattended - none of its Tang servers (vps) comes up without a human
```

**Separately**, as its own check because it needs `ssh-to-age`: `checks.inventory-sops` (see [SSH host keys](#ssh-host-keys)).

```
hosts.cuckoosegg: host key gives age1z9rt…, .sops.yaml has age1z8uz… - host key changed without sops updatekeys, or a wrong key in inventory.json
```

The schema in `inventory.schema.json` only covers stage 1 (without references) and is there for the editor; the validation (`mkInventory`) is what counts.

### Derived view

`lib.inventory.inventory` (on the console: `just inventory`) is the validated inventory with everything derived. Every section gets its `id`; additionally:

| Section | Derived |
| --- | --- |
| `owners.<id>` | `hosts` – the hosts it administers |
| `uplinks.<id>` | `sites` – the sites on this line |
| `sites.<id>` | `hosts` – everything there, inherited sites included |
| `hosts.<id>` | `site` (effective, inherited along `runsOn`/`inside`), `osFamily` (from the flake for its configurations), `virtual`, `uplinks` (of its site, primary first), `guests`, `contains`, `powers`, `managedBy`, `tangClients`, `upstream` (transitive, nearest first), `unattendedBoot`, `services` (running on it) |
| `hosts.<id>.interfaces.<name>` | `name`, `vlan` (from its network), `ipv6LinkLocal` (computed for `eui64`, as given for a fixed address, otherwise `null`); in a network with `ipv6SubnetId` at a site with `ipv6Ula`: `ipv6Assign`, `ipv6Iid`, `ipv6UlaAddress` – the interface id the host keeps in the ULA and the delegated prefix alike: `eui64` (from the MAC) with `linkLocal = "eui64"`, `dhcpv6` (`::<last IPv4 octet>`) for a reserved lease with any other `linkLocal`, otherwise `null` (nixlab#221) |
| `pending` | every placeholder MAC still to replace, every contract without `cost`, every host outside the flake without `osFamily`; `just inventory-test` prints the list |
| `gaps` | allowed, but worth a look: `stateful` services without an off-host backup, contracts nothing refers to; printed by `just inventory-test` |
| `services.<id>` | `external` (has a `provider`), `sites` (of its hosts), `requires` (`dependsOn` + `via`), `upstream` (transitive over `requires`, nearest first), `upstreamHosts` (its hosts, those of its upstream, and what all of them run on / sit in / draw power from – the input for alert dependencies), `neededBy`, `usedBy`, `backup[].offsite`, `offsiteBackup` |
| `providers.<id>` | `services`, `contracts`, `sites`, `uplinks`, `affects` (what stops with it: services on hosts at a site it runs or behind lines that are all its, and everything that hard-depends on those or on its own services), `degrades` (what keeps working, but degraded: services that are neither its own nor in `affects` and whose `uses` name one of its services or a service in `affects`), `monthly` (per currency) |
| `contracts.<id>` | `monthly` (a yearly amount divided by 12, rounded down to the cent; `null` for `once` or without cost), `covers` (`hosts`, `uplinks`, `services` naming it) |
| `costs` | `monthly` – the lab per month, per currency; `byMonth` – twelve entries, what is charged in each calendar month (monthly amounts every month, yearly ones in their `dueMonth`). One-off payments are left out |
| `networks.<id>` | `interfaces` – every interface in it (`host`, `interface`, `mac`, `address`, `mode`); `reservations` – what `dhcpServer` has to hand out by MAC (`host`, `interface`, `mac`, `address`), sorted by address; `ipv6SubnetHex` – `ipv6SubnetId` in hex (OpenWrt `ip6hint`); `ipv6Ula` – the network's `/64` in the site's `ipv6Ula` |

Besides `inventory`: `lib.inventory.knownHosts` (the `programs.ssh.knownHosts` value) and `lib.inventory.knownHostsFile` (the same as known_hosts text).

Optional fields are always present in the derived view: defaults filled in (`criticality`, `availability`, `unlock.threshold`), otherwise `null` or `[]`. A consumer never has to write `or`.

If the inventory is invalid, `inventory` throws with **all** errors at once; `lib.inventory.errors` is the list itself (empty when valid).

### Software view

`lib.software.services` (on the console: `just services`, everything with `just services --json`) follows every service's `package` path into the configurations of its hosts and reports what is there – nothing is written down, nothing is built:

| Field | Meaning |
| --- | --- |
| `name`, `version` | Of the package (the first host's; `perHost` has each host's) |
| `license` | SPDX ids from `meta.license` |
| `language` | Guessed from how it was built: `goModules` → Go, `cargoDeps` → Rust, the JS builders' caches → JavaScript, a `dist` output → Python, a C compiler in its stdenv → C/C++ (`languageGuessed` true), otherwise `null` (a static site) |
| `dependencies` | Direct dependencies as the package declares them (`name`, `version`): Python packages of a Python application, libraries of a C/C++ program. Go and Rust modules are fetched in one piece and do not show up – the SBOM per host has the full closure |
| `perHost` | The same per host, without dependencies – hosts on different pins differ here |

`checks.inventory-packages` fails when a `package` path leads to no package on one of the service's hosts (a renamed option, a host that lost the service). Unlike the other inventory checks it evaluates the hosts, so it is not part of `just inventory-test`.

**SBOM per host.** `just sbom [host …]` (without hosts: every managed host) writes the full runtime closure of what a host runs – `/run/current-system` – as CycloneDX (`sbom/<host>.cdx.json`), SPDX and CSV, made by sbomnix. It runs where the system is: on gusto itself, on the others over the mesh, pinned to the host's own nixpkgs (the first run fetches it there, about 180 MB, until the next GC); a Linux system cannot be read on the Mac. `sbom/` is ignored by git – the files change with every upgrade. Not in it: nixpkgs metadata such as licenses (sbomnix only has that for a flake reference, not for a running system – the services' licenses are in the software view) and the Go and Rust modules inside a package.

### Examples

The examples are the test inventory from the input's `tests/inventory.nix`, written as JSON. It covers every field and relation.

**Rented VM** – virtual, the provider's hypervisor is not in the inventory:

```json
"vps": { "kind": "vm", "site": "dc", "owner": "lab", "managed": true, "criticality": "core" }
```

**VM on a hypervisor of others, which hangs on a UPS** – `site` is inherited from `pve`:

```json
"pve":  { "kind": "hypervisor", "site": "home", "owner": "club", "managed": false, "power": "ups1" },
"ups1": { "kind": "ups", "site": "home", "owner": "lab", "managed": false },
"app":  { "kind": "vm", "runsOn": "pve", "owner": "lab", "managed": true,
          "unlock": { "methods": ["nbde"], "tang": ["nas"] } }
```

Derived for `app`: `site` = `home`, `upstream` = `["pve", "ups1"]`, `unattendedBoot` = `true` (via the chain app → nas → vps).

**NAS with TPM and Tang required together, plus a PCIe KVM card inside it:**

```json
"nas": { "kind": "nas", "vendor": "Example Corp", "model": "Example NAS", "productId": "EX-1000",
         "serial": "NAS0001", "site": "home", "owner": "lab", "managed": true,
         "unlock": { "methods": ["tpm", "nbde"], "threshold": 2, "tang": ["vps"] } },
"kvmcard": { "kind": "kvm", "inside": "nas", "power": "nas", "manages": ["nas"],
             "owner": "lab", "managed": false }
```

Derived for `nas`: `contains`, `powers` and `managedBy` = `["kvmcard"]`, `tangClients` = `["app"]`.

**Laptop** – offline is normal, only a human unlocks it:

```json
"laptop": { "kind": "laptop", "site": "home", "owner": "lab", "managed": true,
            "availability": "intermittent", "unlock": { "methods": [], "fallback": "console" } }
```

**Networks, a reservation and a router** – the router hands out `nas`'s address by MAC; its own address is static, outside the pool:

```json
"networks": {
  "lan": { "name": "Home LAN", "site": "home", "ipv4": "192.0.2.0/24", "ipv6": "2001:db8:1::/64",
           "dhcpServer": "router", "dhcpPool": { "start": "192.0.2.100", "end": "192.0.2.199" } },
  "iot": { "name": "IoT", "site": "home", "vlan": 20, "ipv4": "198.51.100.0/24" }
},
"router": { "kind": "router", "site": "home", "owner": "lab", "managed": false,
            "sshHostKeys": ["ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI…"],
            "interfaces": { "lan": { "network": "lan", "ipv4": { "mode": "static", "address": "192.0.2.1" } } } }
```

Derived: `networks.lan.reservations` = `nas/eno1` (192.0.2.10) and `app/ens18` (192.0.2.11); `nas.interfaces.eno1.ipv6LinkLocal` = `fe80::5054:ff:fe12:3456`, its `ipv6Iid` = `5054:ff:fe12:3456`; known_hosts names for `nas` = `nas`, `nas.peer.example`, `192.0.2.10`.

**Site with primary line and LTE backup:**

```json
"uplinks": {
  "fiber-home": { "provider": "isp", "contracts": ["isp-fiber"], "asn": 64496, "medium": "fiber",
                  "bandwidth": { "down": 1000, "up": 500 }, "ipv4": "cgnat", "ipv6": true },
  "lte-backup": { "medium": "lte" }
},
"sites": {
  "home": { "city": "Exampletown", "kind": "residential", "uplinks": ["fiber-home", "lte-backup"] }
}
```

**A provider with two contracts on one VM, a yearly one charged in March:**

```json
"providers": { "hoster": { "name": "Example Hosting", "url": "https://hosting.example" } },
"contracts": {
  "vps-plan": { "provider": "hoster", "product": "VPS M", "since": "2025-03-01", "renews": "2027-03-01",
                "cost": { "amount": 12000, "currency": "EUR", "period": "year", "dueMonth": 3 } },
  "vps-ipv4": { "provider": "hoster", "cost": { "amount": 150, "currency": "EUR", "period": "month" } }
},
"vps": { "kind": "vm", "site": "dc", "contracts": ["vps-plan", "vps-ipv4"], … }
```

Derived: `contracts.vps-plan.monthly` = `1000`, `providers.hoster.monthly` = `{"EUR": 1150}`; in `costs.byMonth` March carries the 120.00.

**Services: a login, a reverse proxy, something behind it, a backup target and mail from outside:**

```json
"auth":    { "name": "Login", "hosts": ["vps"], "criticality": "core", "package": "services.auth.package",
             "endpoints": [{ "fqdn": "auth.example.org", "exposure": "public" }], "uses": ["mail"],
             "data": "stateful", "backup": [{ "method": "restic", "to": "storage" }] },
"proxy":   { "name": "Reverse proxy", "hosts": ["vps"], "criticality": "core", "data": "stateless", … },
"docs":    { "name": "Docs", "hosts": ["app", "nas"], "criticality": "lab", "uses": ["auth"], "data": "stateless",
             "endpoints": [{ "fqdn": "docs.example.org", "exposure": "proxy", "via": "proxy" }] },
"notes":   { "name": "Notes", "hosts": ["app"], "dependsOn": ["auth"], "data": "stateful",
             "backup": [{ "method": "pgdump" }, { "method": "restic", "to": "storage" }] },
"storage": { "name": "S3", "hosts": ["nas"], "version": "2.1", "data": "stateful", "backup": [{ "method": "btrbk" }] },
"mail":    { "name": "Mail", "provider": "mail", "contracts": ["mail-plan"], "data": "stateful" }
```

Derived: `docs.upstreamHosts` = `app, nas, pve, ups1, vps`; `auth.neededBy` = `notes`, `auth.usedBy` = `docs`; `providers.mail.degrades` = `auth`; `gaps` lists `storage` (only btrbk on its own disk).

**Reading it elsewhere.** In Nix, another flake output reads `self.lib.inventory`; every host and its modules get the same validated value as the module argument `inventory` – never `builtins.readFile` on `inventory.json` (`checks.inventory-direct-reads`):

```nix
self.lib.inventory.inventory.hosts.app.upstream   # flake output: [ "pve" "ups1" ]
{ inventory, ... }: { … inventory.hosts.app.upstream … }   # host or module
```

In OpenTofu – the raw data, without derived values and without validation (that stays with `nix flake check`):

```hcl
locals {
  inventory = jsondecode(file("${path.module}/../../inventory.json"))
  servers   = [for id, h in local.inventory.hosts : id if h.managed]
}
```

### Tests

The input's `tests/inventory.nix` holds a complete, fictional inventory (the examples above) and one case per rule; `tests/inventory-lab.nix` adds the lab's own. Each case changes exactly one thing and states the expected errors – exact wording and order – or, for valid variants, values of the derived view. A case also fails if a broken inventory does not make `.inventory` throw.

| Group | Covers |
| --- | --- |
| valid | Base inventory with all derived values; container on a VM; Tang loop broken by `threshold` 1; flake check switched off |
| uplinks | IPv6 prefix length out of range, IPv6 details without IPv6 |
| structure | Unknown/missing top-level key, typo in a field, enum, required field, type, minimum, dangling and wrong-section references, invalid id, duplicates |
| rules | `runsOn` on non-virtual and on a wrong kind, `runsOn` + `inside`, `manages` outside a KVM and on itself, self reference, cycle, missing/non-inheritable/contradicting `site`, site without uplink, unused entries, inventory ≠ flake |
| unlock | No way to unlock, `threshold` too high or without methods, `nbde` without `tang` and the reverse, own Tang server, Tang loop, Tang server waiting for a human |
| operating system | Value with a version, by hand on a flake configuration, not known yet (`pending`); value read from the flake |
| hardware | `vendor`/`serial` on a VM, `model` on a VM allowed, serial twice; derived hardware fields and defaults |
| SSH keys | Wrong format, with comment, key data of another type, same key on two hosts; derived known_hosts entries and file |
| interfaces | MAC format, interface name, link-local value, MAC twice, multicast MAC, `eui64` from a private Wi-Fi MAC and without MAC, network at another site, `ipv4` without network, address per mode, reserved without MAC or DHCP server, address outside/broadcast/in pool/without prefix/twice; derived link-local (EUI-64 of a QEMU MAC, fixed, random) and VLAN |
| networks | Prefix format, VLAN range and duplicate per site (same id at another site allowed), host bits, pool outside/backwards/without server, DHCP server without interface or at another site, subnet id beyond the delegated prefix and twice per site, ULA format; derived reservations, subnet hex and ULA `/64` |
| services | Neither/both of `hosts` and `provider`, empty `hosts`, `package` with `version`/without hosts/on an unmanaged host, critical service on an intermittent host (a `lab` one allowed), self references, `uses` doubling `dependsOn`, weaker hard dependency, cycles over `dependsOn` and `via`, endpoint rules and duplicate names, domain format, every backup rule; derived dependencies, upstream hosts, off-host backups, `gaps` |
| providers, contracts | Contract with the wrong provider on a host, line and service, on a line without provider, on a service on hosts; `dueMonth`, `renews` before `since`, amount not in whole cents, date format; unused and unknown provider; derived totals per currency and per month, `pending` for a missing cost |

```
just inventory-test
```

builds `checks.<system>.inventory` (the real file is valid), `inventory-tests` (all cases pass), `inventory-schema` (schema fresh), `inventory-diagram` (the [schema diagram](#all-fields-at-a-glance) fresh) and `inventory-sops` (host keys ↔ `.sops.yaml`). On failure the message lists each failing case with "want" and "got".

**A new rule** gets a case in the same commit: change one thing in `base` with `set`/`del`, paste the exact message. **Changed wording** of an error fails the tests – adjust case and this page together.

### Workflows

| What | Steps |
| --- | --- |
| New host / device | Add an entry to `inventory.json` (for a flake host `"managed": true` – otherwise `nix flake check` fails anyway; otherwise `osFamily`), `just inventory-collect`, `network`/`ipv4` by hand, `just inventory-test` |
| Host key changed (reinstall) | `just inventory-collect --force <host>`, `.sops.yaml` + `sops updatekeys` (see [Rotate keys](#rotate-keys)), deploy, `just known-hosts` |
| New DHCP reservation | Interface with `mac`, `network`, `ipv4.mode: reserved` + `address`; the list for the router: `networks.<id>.reservations` in `just inventory` |
| Fill in a line's details | Fields in `uplinks.<id>`, nothing else to do |
| New service | Entry in `services` with `hosts` (and `package` on a managed host) or `provider`, `endpoints`, `dependsOn`/`uses`, `data`, `backup`; `just inventory-test` – a missing off-host backup shows up under "worth a look" |
| New contract | Entry in `contracts`, the id into `contracts` of the host, line or service it pays for; customer/contract number into `inventory.secrets.yaml` (`sops inventory.secrets.yaml`) |
| New field or kind | A lab-only field: `extraSpec` in `lib/inventory-lab.nix`, a case in `tests/inventory-lab.nix`. A general one: in [nixos-homelab-inventory](https://github.com/tioan/nixos-homelab-inventory) (`lib/inventory.nix`, a test case, `examples/inventory.json` if the [schema page](#inventory-schema)'s example should show it), a new tag, `just bump homelab-inventory`. Then `just inventory-schema` and `just inventory-diagram`, this page (de/en) |
| Look at it | `just inventory` |

## Inventory schema

`inventory.json` follows a fixed format: nine sections, each an object of entries keyed by id, every field with a type, some of them references into another section. This page is the complete reference of that format – every field with its type, whether it is required, its default and its meaning, an example per section and a whole example inventory. *What* the inventory is for, how it is validated and what is derived from it is on [Inventory](#inventory).

The format is defined once, in `spec` of `mkInventory` (the input `homelab-inventory`) plus the lab's fields in `lib/inventory-lab.nix`. Everything on this page that describes a field is generated from it, so it cannot drift from what the validator checks:

| Generated | From | Kept fresh by |
| --- | --- | --- |
| `inventory.schema.json` – JSON Schema for the editor | `spec` | `just inventory-schema`, `checks.inventory-schema` |
| The field tables below | `inventory.schema.json` | the docs build (`docs/gen-reference.py`) |
| The diagram of all fields | `spec` | `just inventory-diagram`, `checks.inventory-diagram` |
| The examples below | [`examples/inventory.json`](https://github.com/tioan/nixos-homelab-inventory/blob/v0.1.0/examples/inventory.json) of the input | the docs build; a test of the input keeps the file valid |

### Overview

The arrows point from the field that holds the reference to the section it names. A section's references into itself are noted in its box (↺). Each box leads to its section below.

<figure class="nx-diagram">
<svg viewBox="0 0 680 416" role="img" aria-label="Eight of the nine sections of inventory.json (overlays is not shown) and the fields that refer from one to another" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-purple rect{fill:#eeedfe;stroke:#534ab7}.nx-purple .nx-t{fill:#26215c}.nx-purple .nx-s{fill:#534ab7}.nx-coral rect{fill:#faece7;stroke:#993c1d}.nx-coral .nx-t{fill:#4a1b0c}.nx-coral .nx-s{fill:#993c1d}</style>
<path class="nx-line" d="M260 48 H180"/><path class="nx-line" d="M186 44 L180 48 L186 52"/>
<text class="nx-s" x="220" y="42" text-anchor="middle">owner</text>
<path class="nx-line" d="M500 40 H420"/><path class="nx-line" d="M426 36 L420 40 L426 44"/>
<text class="nx-s" x="460" y="34" text-anchor="middle">hosts[]</text>
<path class="nx-line" d="M420 66 H450 V198 H500"/><path class="nx-line" d="M494 194 L500 198 L494 202"/>
<text class="nx-s" x="456" y="130" text-anchor="start">contracts[]</text>
<path class="nx-line" d="M340 76 V170"/><path class="nx-line" d="M336 164 L340 170 L344 164"/>
<text class="nx-s" x="346" y="128" text-anchor="start">site</text>
<path class="nx-line" d="M290 76 V130 H120 V170"/><path class="nx-line" d="M116 164 L120 170 L124 164"/>
<text class="nx-s" x="205" y="147" text-anchor="middle">interfaces.*.network</text>
<path class="nx-line" d="M80 170 V110 H275 V76"/><path class="nx-line" d="M271 82 L275 76 L279 82"/>
<text class="nx-s" x="178" y="104" text-anchor="middle">dhcpServer</text>
<path class="nx-line" d="M180 198 H260"/><path class="nx-line" d="M254 194 L260 198 L254 202"/>
<text class="nx-s" x="220" y="192" text-anchor="middle">site</text>
<path class="nx-line" d="M300 226 V270 H100 V320"/><path class="nx-line" d="M96 314 L100 320 L104 314"/>
<text class="nx-s" x="200" y="264" text-anchor="middle">uplinks[]</text>
<path class="nx-line" d="M340 226 V320"/><path class="nx-line" d="M336 314 L340 320 L344 314"/>
<text class="nx-s" x="346" y="290" text-anchor="start">provider</text>
<path class="nx-line" d="M180 348 H260"/><path class="nx-line" d="M254 344 L260 348 L254 352"/>
<text class="nx-s" x="220" y="342" text-anchor="middle">provider</text>
<path class="nx-line" d="M580 226 V348 H420"/><path class="nx-line" d="M426 344 L420 348 L426 352"/>
<text class="nx-s" x="574" y="290" text-anchor="end">provider</text>
<path class="nx-line" d="M560 76 V170"/><path class="nx-line" d="M556 164 L560 170 L564 164"/>
<text class="nx-s" x="566" y="128" text-anchor="start">contracts[]</text>
<path class="nx-line" d="M660 48 H670 V364 H420"/><path class="nx-line" d="M426 360 L420 364 L426 368"/>
<text class="nx-s" x="540" y="380" text-anchor="middle">provider</text>
<path class="nx-line" d="M100 376 V400 H610 V226"/><path class="nx-line" d="M606 232 L610 226 L614 232"/>
<text class="nx-s" x="360" y="395" text-anchor="middle">contracts[]</text>
<a data-target="owners" tabindex="0" role="link" class="nx-gray"><rect x="20" y="20" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="100" y="44" text-anchor="middle">owners</text><text class="nx-s" x="100" y="62" text-anchor="middle">who administers</text></a>
<a data-target="hosts" tabindex="0" role="link" class="nx-gray"><rect x="260" y="20" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="44" text-anchor="middle">hosts</text><text class="nx-s" x="340" y="62" text-anchor="middle">↺ runsOn, power …</text></a>
<a data-target="services" tabindex="0" role="link" class="nx-purple"><rect x="500" y="20" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="580" y="44" text-anchor="middle">services</text><text class="nx-s" x="580" y="62" text-anchor="middle">↺ dependsOn, uses …</text></a>
<a data-target="networks" tabindex="0" role="link" class="nx-gray"><rect x="20" y="170" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="100" y="194" text-anchor="middle">networks</text><text class="nx-s" x="100" y="212" text-anchor="middle">layer 2 + prefix</text></a>
<a data-target="sites" tabindex="0" role="link" class="nx-gray"><rect x="260" y="170" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="194" text-anchor="middle">sites</text><text class="nx-s" x="340" y="212" text-anchor="middle">where things stand</text></a>
<a data-target="contracts" tabindex="0" role="link" class="nx-coral"><rect x="500" y="170" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="580" y="194" text-anchor="middle">contracts</text><text class="nx-s" x="580" y="212" text-anchor="middle">what is paid</text></a>
<a data-target="uplinks" tabindex="0" role="link" class="nx-gray"><rect x="20" y="320" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="100" y="344" text-anchor="middle">uplinks</text><text class="nx-s" x="100" y="362" text-anchor="middle">internet lines</text></a>
<a data-target="providers" tabindex="0" role="link" class="nx-coral"><rect x="260" y="320" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="344" text-anchor="middle">providers</text><text class="nx-s" x="340" y="362" text-anchor="middle">companies, clubs</text></a>
</svg>
</figure>

### All fields at a glance

Every section with all its fields – **bold** ones are required, nested objects are spelled out (`unlock.methods`, `endpoints[].fqdn`, `interfaces.<name>.mac`), and every reference field has its arrow (references inside a section only in the type column: `→ hosts`).

<figure class="nx-diagram nx-diagram-wide">
<svg
 viewBox="0.00 0.00 1389.00 1390.21" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
<g id="graph0" class="graph" transform="scale(1 1) rotate(0) translate(4 1386.21)">
<title>inventory</title>
<g id="node1" class="node">
<title>contracts</title>
<polygon fill="#f1efe8" stroke="none" points="1243.75,-779.71 1110.75,-779.71 1110.75,-547.21 1243.75,-547.21 1243.75,-779.71"/>
<polygon fill="#f1efe8" stroke="none" points="1110.75,-547.21 1110.75,-779.71 1243.75,-779.71 1243.75,-547.21 1110.75,-547.21"/>
<g id="a_node1_0"><a data-target="contracts" tabindex="0" role="link"><title>contracts</title>
<polygon fill="#d3d1c7" stroke="none" points="1110.75,-760.46 1110.75,-779.71 1243.75,-779.71 1243.75,-760.46 1110.75,-760.46"/>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-760.46 1110.75,-779.71 1243.75,-779.71 1243.75,-760.46 1110.75,-760.46"/>
<text text-anchor="start" x="1155.88" y="-767.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">contracts</text>
</a>
</g>
<g id="a_node1_1"><a data-target="contracts-cost" tabindex="0" role="link"><title>contracts.cost</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-741.21 1110.75,-760.46 1183.25,-760.46 1183.25,-741.21 1110.75,-741.21"/>
<text text-anchor="start" x="1114.75" y="-746.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">cost</text>
</a>
</g>
<g id="a_node1_2"><a data-target="contracts-cost" tabindex="0" role="link"><title>contracts.cost</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-741.21 1183.25,-760.46 1243.75,-760.46 1243.75,-741.21 1183.25,-741.21"/>
<text text-anchor="start" x="1187.25" y="-746.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node1_3"><a data-target="contracts-cost-amount" tabindex="0" role="link"><title>contracts.cost.amount</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-721.96 1110.75,-741.21 1183.25,-741.21 1183.25,-721.96 1110.75,-721.96"/>
<text text-anchor="start" x="1114.75" y="-728.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">cost.amount</text>
</a>
</g>
<g id="a_node1_4"><a data-target="contracts-cost-amount" tabindex="0" role="link"><title>contracts.cost.amount</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-721.96 1183.25,-741.21 1243.75,-741.21 1243.75,-721.96 1183.25,-721.96"/>
<text text-anchor="start" x="1187.25" y="-727.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node1_5"><a data-target="contracts-cost-currency" tabindex="0" role="link"><title>contracts.cost.currency</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-702.71 1110.75,-721.96 1183.25,-721.96 1183.25,-702.71 1110.75,-702.71"/>
<text text-anchor="start" x="1114.75" y="-709.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">cost.currency</text>
</a>
</g>
<g id="a_node1_6"><a data-target="contracts-cost-currency" tabindex="0" role="link"><title>contracts.cost.currency</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-702.71 1183.25,-721.96 1243.75,-721.96 1243.75,-702.71 1183.25,-702.71"/>
<text text-anchor="start" x="1187.25" y="-708.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node1_7"><a data-target="contracts-cost-duemonth" tabindex="0" role="link"><title>contracts.cost.dueMonth</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-683.46 1110.75,-702.71 1183.25,-702.71 1183.25,-683.46 1110.75,-683.46"/>
<text text-anchor="start" x="1114.75" y="-689.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">cost.dueMonth</text>
</a>
</g>
<g id="a_node1_8"><a data-target="contracts-cost-duemonth" tabindex="0" role="link"><title>contracts.cost.dueMonth</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-683.46 1183.25,-702.71 1243.75,-702.71 1243.75,-683.46 1183.25,-683.46"/>
<text text-anchor="start" x="1187.25" y="-689.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node1_9"><a data-target="contracts-cost-period" tabindex="0" role="link"><title>contracts.cost.period</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-664.21 1110.75,-683.46 1183.25,-683.46 1183.25,-664.21 1110.75,-664.21"/>
<text text-anchor="start" x="1114.75" y="-670.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">cost.period</text>
</a>
</g>
<g id="a_node1_10"><a data-target="contracts-cost-period" tabindex="0" role="link"><title>contracts.cost.period</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-664.21 1183.25,-683.46 1243.75,-683.46 1243.75,-664.21 1183.25,-664.21"/>
<text text-anchor="start" x="1187.25" y="-669.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node1_11"><a data-target="contracts-note" tabindex="0" role="link"><title>contracts.note</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-644.96 1110.75,-664.21 1183.25,-664.21 1183.25,-644.96 1110.75,-644.96"/>
<text text-anchor="start" x="1114.75" y="-650.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node1_12"><a data-target="contracts-note" tabindex="0" role="link"><title>contracts.note</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-644.96 1183.25,-664.21 1243.75,-664.21 1243.75,-644.96 1183.25,-644.96"/>
<text text-anchor="start" x="1187.25" y="-650.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node1_13"><a data-target="contracts-notice" tabindex="0" role="link"><title>contracts.notice</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-625.71 1110.75,-644.96 1183.25,-644.96 1183.25,-625.71 1110.75,-625.71"/>
<text text-anchor="start" x="1114.75" y="-631.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">notice</text>
</a>
</g>
<g id="a_node1_14"><a data-target="contracts-notice" tabindex="0" role="link"><title>contracts.notice</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-625.71 1183.25,-644.96 1243.75,-644.96 1243.75,-625.71 1183.25,-625.71"/>
<text text-anchor="start" x="1187.25" y="-631.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node1_15"><a data-target="contracts-product" tabindex="0" role="link"><title>contracts.product</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-606.46 1110.75,-625.71 1183.25,-625.71 1183.25,-606.46 1110.75,-606.46"/>
<text text-anchor="start" x="1114.75" y="-612.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">product</text>
</a>
</g>
<g id="a_node1_16"><a data-target="contracts-product" tabindex="0" role="link"><title>contracts.product</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-606.46 1183.25,-625.71 1243.75,-625.71 1243.75,-606.46 1183.25,-606.46"/>
<text text-anchor="start" x="1187.25" y="-612.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node1_17"><a data-target="contracts-provider" tabindex="0" role="link"><title>contracts.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-585.71 1110.75,-606.46 1183.25,-606.46 1183.25,-585.71 1110.75,-585.71"/>
<text text-anchor="start" x="1114.75" y="-593.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">provider</text>
</a>
</g>
<g id="a_node1_18"><a data-target="contracts-provider" tabindex="0" role="link"><title>contracts.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-585.71 1183.25,-606.46 1243.75,-606.46 1243.75,-585.71 1183.25,-585.71"/>
<text text-anchor="start" x="1187.25" y="-592.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ providers</text>
</a>
</g>
<g id="a_node1_19"><a data-target="contracts-renews" tabindex="0" role="link"><title>contracts.renews</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-566.46 1110.75,-585.71 1183.25,-585.71 1183.25,-566.46 1110.75,-566.46"/>
<text text-anchor="start" x="1114.75" y="-572.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">renews</text>
</a>
</g>
<g id="a_node1_20"><a data-target="contracts-renews" tabindex="0" role="link"><title>contracts.renews</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-566.46 1183.25,-585.71 1243.75,-585.71 1243.75,-566.46 1183.25,-566.46"/>
<text text-anchor="start" x="1187.25" y="-572.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node1_21"><a data-target="contracts-since" tabindex="0" role="link"><title>contracts.since</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-547.21 1110.75,-566.46 1183.25,-566.46 1183.25,-547.21 1110.75,-547.21"/>
<text text-anchor="start" x="1114.75" y="-552.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">since</text>
</a>
</g>
<g id="a_node1_22"><a data-target="contracts-since" tabindex="0" role="link"><title>contracts.since</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-547.21 1183.25,-566.46 1243.75,-566.46 1243.75,-547.21 1183.25,-547.21"/>
<text text-anchor="start" x="1187.25" y="-552.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
</g>
<g id="node6" class="node">
<title>providers</title>
<polygon fill="#f1efe8" stroke="none" points="1381,-324.59 1308.75,-324.59 1308.75,-228.34 1381,-228.34 1381,-324.59"/>
<polygon fill="#f1efe8" stroke="none" points="1308.75,-228.34 1308.75,-324.59 1381,-324.59 1381,-228.34 1308.75,-228.34"/>
<g id="a_node6_23"><a data-target="providers" tabindex="0" role="link"><title>providers</title>
<polygon fill="#d3d1c7" stroke="none" points="1308.75,-305.34 1308.75,-324.59 1381,-324.59 1381,-305.34 1308.75,-305.34"/>
<polygon fill="none" stroke="#b4b2a9" points="1308.75,-305.34 1308.75,-324.59 1381,-324.59 1381,-305.34 1308.75,-305.34"/>
<text text-anchor="start" x="1322.75" y="-312.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">providers</text>
</a>
</g>
<g id="a_node6_24"><a data-target="providers-contact" tabindex="0" role="link"><title>providers.contact</title>
<polygon fill="none" stroke="#b4b2a9" points="1308.75,-286.09 1308.75,-305.34 1349,-305.34 1349,-286.09 1308.75,-286.09"/>
<text text-anchor="start" x="1312.75" y="-291.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">contact</text>
</a>
</g>
<g id="a_node6_25"><a data-target="providers-contact" tabindex="0" role="link"><title>providers.contact</title>
<polygon fill="none" stroke="#b4b2a9" points="1349,-286.09 1349,-305.34 1381,-305.34 1381,-286.09 1349,-286.09"/>
<text text-anchor="start" x="1353" y="-291.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node6_26"><a data-target="providers-name" tabindex="0" role="link"><title>providers.name</title>
<polygon fill="none" stroke="#b4b2a9" points="1308.75,-266.84 1308.75,-286.09 1349,-286.09 1349,-266.84 1308.75,-266.84"/>
<text text-anchor="start" x="1312.75" y="-273.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">name</text>
</a>
</g>
<g id="a_node6_27"><a data-target="providers-name" tabindex="0" role="link"><title>providers.name</title>
<polygon fill="none" stroke="#b4b2a9" points="1349,-266.84 1349,-286.09 1381,-286.09 1381,-266.84 1349,-266.84"/>
<text text-anchor="start" x="1353" y="-272.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node6_28"><a data-target="providers-note" tabindex="0" role="link"><title>providers.note</title>
<polygon fill="none" stroke="#b4b2a9" points="1308.75,-247.59 1308.75,-266.84 1349,-266.84 1349,-247.59 1308.75,-247.59"/>
<text text-anchor="start" x="1312.75" y="-253.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node6_29"><a data-target="providers-note" tabindex="0" role="link"><title>providers.note</title>
<polygon fill="none" stroke="#b4b2a9" points="1349,-247.59 1349,-266.84 1381,-266.84 1381,-247.59 1349,-247.59"/>
<text text-anchor="start" x="1353" y="-253.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node6_30"><a data-target="providers-url" tabindex="0" role="link"><title>providers.url</title>
<polygon fill="none" stroke="#b4b2a9" points="1308.75,-228.34 1308.75,-247.59 1349,-247.59 1349,-228.34 1308.75,-228.34"/>
<text text-anchor="start" x="1312.75" y="-234.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">url</text>
</a>
</g>
<g id="a_node6_31"><a data-target="providers-url" tabindex="0" role="link"><title>providers.url</title>
<polygon fill="none" stroke="#b4b2a9" points="1349,-228.34 1349,-247.59 1381,-247.59 1381,-228.34 1349,-228.34"/>
<text text-anchor="start" x="1353" y="-234.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
</g>
<g id="edge1" class="edge">
<title>contracts:e&#45;&gt;providers:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M1243.75,-596.09C1369.36,-596.09 1188.23,-326.38 1301.26,-315.31"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1301.19,-317.42 1307.09,-315.04 1301,-313.22 1301.19,-317.42"/>
</g>
<g id="node2" class="node">
<title>hosts</title>
<polygon fill="#f1efe8" stroke="none" points="474.25,-966.96 239.25,-966.96 239.25,-67.96 474.25,-67.96 474.25,-966.96"/>
<polygon fill="#f1efe8" stroke="none" points="239.25,-67.96 239.25,-966.96 474.25,-966.96 474.25,-67.96 239.25,-67.96"/>
<g id="a_node2_32"><a data-target="hosts" tabindex="0" role="link"><title>hosts</title>
<polygon fill="#d3d1c7" stroke="none" points="239.25,-947.71 239.25,-966.96 474.25,-966.96 474.25,-947.71 239.25,-947.71"/>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-947.71 239.25,-966.96 474.25,-966.96 474.25,-947.71 239.25,-947.71"/>
<text text-anchor="start" x="344" y="-954.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">hosts</text>
</a>
</g>
<g id="a_node2_33"><a data-target="hosts-availability" tabindex="0" role="link"><title>hosts.availability</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-928.46 239.25,-947.71 404,-947.71 404,-928.46 239.25,-928.46"/>
<text text-anchor="start" x="243.25" y="-934.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">availability</text>
</a>
</g>
<g id="a_node2_34"><a data-target="hosts-availability" tabindex="0" role="link"><title>hosts.availability</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-928.46 404,-947.71 474.25,-947.71 474.25,-928.46 404,-928.46"/>
<text text-anchor="start" x="408" y="-934.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_35"><a data-target="hosts-contracts" tabindex="0" role="link"><title>hosts.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-907.71 239.25,-928.46 404,-928.46 404,-907.71 239.25,-907.71"/>
<text text-anchor="start" x="243.25" y="-914.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">contracts</text>
</a>
</g>
<g id="a_node2_36"><a data-target="hosts-contracts" tabindex="0" role="link"><title>hosts.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-907.71 404,-928.46 474.25,-928.46 474.25,-907.71 404,-907.71"/>
<text text-anchor="start" x="408" y="-914.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ contracts]</text>
</a>
</g>
<g id="a_node2_37"><a data-target="hosts-criticality" tabindex="0" role="link"><title>hosts.criticality</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-888.46 239.25,-907.71 404,-907.71 404,-888.46 239.25,-888.46"/>
<text text-anchor="start" x="243.25" y="-894.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">criticality</text>
</a>
</g>
<g id="a_node2_38"><a data-target="hosts-criticality" tabindex="0" role="link"><title>hosts.criticality</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-888.46 404,-907.71 474.25,-907.71 474.25,-888.46 404,-888.46"/>
<text text-anchor="start" x="408" y="-894.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_39"><a data-target="hosts-description" tabindex="0" role="link"><title>hosts.description</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-869.21 239.25,-888.46 404,-888.46 404,-869.21 239.25,-869.21"/>
<text text-anchor="start" x="243.25" y="-874.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">description</text>
</a>
</g>
<g id="a_node2_40"><a data-target="hosts-description" tabindex="0" role="link"><title>hosts.description</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-869.21 404,-888.46 474.25,-888.46 474.25,-869.21 404,-869.21"/>
<text text-anchor="start" x="408" y="-874.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_41"><a data-target="hosts-dnsgroup" tabindex="0" role="link"><title>hosts.dnsGroup</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-849.96 239.25,-869.21 404,-869.21 404,-849.96 239.25,-849.96"/>
<text text-anchor="start" x="243.25" y="-855.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">dnsGroup</text>
</a>
</g>
<g id="a_node2_42"><a data-target="hosts-dnsgroup" tabindex="0" role="link"><title>hosts.dnsGroup</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-849.96 404,-869.21 474.25,-869.21 474.25,-849.96 404,-849.96"/>
<text text-anchor="start" x="408" y="-855.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_43"><a data-target="hosts-inside" tabindex="0" role="link"><title>hosts.inside</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-829.21 239.25,-849.96 404,-849.96 404,-829.21 239.25,-829.21"/>
<text text-anchor="start" x="243.25" y="-835.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">inside</text>
</a>
</g>
<g id="a_node2_44"><a data-target="hosts-inside" tabindex="0" role="link"><title>hosts.inside</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-829.21 404,-849.96 474.25,-849.96 474.25,-829.21 404,-829.21"/>
<text text-anchor="start" x="408" y="-836.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ hosts</text>
</a>
</g>
<g id="a_node2_45"><a data-target="hosts-interfaces" tabindex="0" role="link"><title>hosts.interfaces</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-809.96 239.25,-829.21 404,-829.21 404,-809.96 239.25,-809.96"/>
<text text-anchor="start" x="243.25" y="-815.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces</text>
</a>
</g>
<g id="a_node2_46"><a data-target="hosts-interfaces" tabindex="0" role="link"><title>hosts.interfaces</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-809.96 404,-829.21 474.25,-829.21 474.25,-809.96 404,-809.96"/>
<text text-anchor="start" x="408" y="-815.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">{name: object}</text>
</a>
</g>
<g id="a_node2_47"><a data-target="hosts-interfaces-name-connector" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.connector</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-790.71 239.25,-809.96 404,-809.96 404,-790.71 239.25,-790.71"/>
<text text-anchor="start" x="243.25" y="-796.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.connector</text>
</a>
</g>
<g id="a_node2_48"><a data-target="hosts-interfaces-name-connector" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.connector</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-790.71 404,-809.96 474.25,-809.96 474.25,-790.71 404,-790.71"/>
<text text-anchor="start" x="408" y="-796.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_49"><a data-target="hosts-interfaces-name-dhcpv6duid" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.dhcpv6Duid</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-771.46 239.25,-790.71 404,-790.71 404,-771.46 239.25,-771.46"/>
<text text-anchor="start" x="243.25" y="-777.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.dhcpv6Duid</text>
</a>
</g>
<g id="a_node2_50"><a data-target="hosts-interfaces-name-dhcpv6duid" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.dhcpv6Duid</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-771.46 404,-790.71 474.25,-790.71 474.25,-771.46 404,-771.46"/>
<text text-anchor="start" x="408" y="-777.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_51"><a data-target="hosts-interfaces-name-ipv4" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-752.21 239.25,-771.46 404,-771.46 404,-752.21 239.25,-752.21"/>
<text text-anchor="start" x="243.25" y="-757.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.ipv4</text>
</a>
</g>
<g id="a_node2_52"><a data-target="hosts-interfaces-name-ipv4" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-752.21 404,-771.46 474.25,-771.46 474.25,-752.21 404,-752.21"/>
<text text-anchor="start" x="408" y="-757.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node2_53"><a data-target="hosts-interfaces-name-ipv4-address" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4.address</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-732.96 239.25,-752.21 404,-752.21 404,-732.96 239.25,-732.96"/>
<text text-anchor="start" x="243.25" y="-738.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.ipv4.address</text>
</a>
</g>
<g id="a_node2_54"><a data-target="hosts-interfaces-name-ipv4-address" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4.address</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-732.96 404,-752.21 474.25,-752.21 474.25,-732.96 404,-732.96"/>
<text text-anchor="start" x="408" y="-738.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_55"><a data-target="hosts-interfaces-name-ipv4-mode" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4.mode</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-713.71 239.25,-732.96 404,-732.96 404,-713.71 239.25,-713.71"/>
<text text-anchor="start" x="243.25" y="-720.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.ipv4.mode</text>
</a>
</g>
<g id="a_node2_56"><a data-target="hosts-interfaces-name-ipv4-mode" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4.mode</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-713.71 404,-732.96 474.25,-732.96 474.25,-713.71 404,-713.71"/>
<text text-anchor="start" x="408" y="-719.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_57"><a data-target="hosts-interfaces-name-linklocal" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.linkLocal</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-694.46 239.25,-713.71 404,-713.71 404,-694.46 239.25,-694.46"/>
<text text-anchor="start" x="243.25" y="-700.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.linkLocal</text>
</a>
</g>
<g id="a_node2_58"><a data-target="hosts-interfaces-name-linklocal" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.linkLocal</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-694.46 404,-713.71 474.25,-713.71 474.25,-694.46 404,-694.46"/>
<text text-anchor="start" x="408" y="-700.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_59"><a data-target="hosts-interfaces-name-mac" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.mac</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-675.21 239.25,-694.46 404,-694.46 404,-675.21 239.25,-675.21"/>
<text text-anchor="start" x="243.25" y="-680.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.mac</text>
</a>
</g>
<g id="a_node2_60"><a data-target="hosts-interfaces-name-mac" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.mac</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-675.21 404,-694.46 474.25,-694.46 474.25,-675.21 404,-675.21"/>
<text text-anchor="start" x="408" y="-680.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_61"><a data-target="hosts-interfaces-name-maclocal" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.macLocal</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-655.96 239.25,-675.21 404,-675.21 404,-655.96 239.25,-655.96"/>
<text text-anchor="start" x="243.25" y="-661.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.macLocal</text>
</a>
</g>
<g id="a_node2_62"><a data-target="hosts-interfaces-name-maclocal" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.macLocal</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-655.96 404,-675.21 474.25,-675.21 474.25,-655.96 404,-655.96"/>
<text text-anchor="start" x="408" y="-661.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node2_63"><a data-target="hosts-interfaces-name-medium" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.medium</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-636.71 239.25,-655.96 404,-655.96 404,-636.71 239.25,-636.71"/>
<text text-anchor="start" x="243.25" y="-642.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.medium</text>
</a>
</g>
<g id="a_node2_64"><a data-target="hosts-interfaces-name-medium" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.medium</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-636.71 404,-655.96 474.25,-655.96 474.25,-636.71 404,-636.71"/>
<text text-anchor="start" x="408" y="-642.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_65"><a data-target="hosts-interfaces-name-module" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-617.46 239.25,-636.71 404,-636.71 404,-617.46 239.25,-617.46"/>
<text text-anchor="start" x="243.25" y="-623.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.module</text>
</a>
</g>
<g id="a_node2_66"><a data-target="hosts-interfaces-name-module" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-617.46 404,-636.71 474.25,-636.71 474.25,-617.46 404,-617.46"/>
<text text-anchor="start" x="408" y="-623.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node2_67"><a data-target="hosts-interfaces-name-module-kind" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-598.21 239.25,-617.46 404,-617.46 404,-598.21 239.25,-598.21"/>
<text text-anchor="start" x="243.25" y="-604.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.module.kind</text>
</a>
</g>
<g id="a_node2_68"><a data-target="hosts-interfaces-name-module-kind" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-598.21 404,-617.46 474.25,-617.46 474.25,-598.21 404,-598.21"/>
<text text-anchor="start" x="408" y="-603.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_69"><a data-target="hosts-interfaces-name-module-standard" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module.standard</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-578.96 239.25,-598.21 404,-598.21 404,-578.96 239.25,-578.96"/>
<text text-anchor="start" x="243.25" y="-584.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.module.standard</text>
</a>
</g>
<g id="a_node2_70"><a data-target="hosts-interfaces-name-module-standard" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module.standard</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-578.96 404,-598.21 474.25,-598.21 474.25,-578.96 404,-578.96"/>
<text text-anchor="start" x="408" y="-584.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_71"><a data-target="hosts-interfaces-name-network" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.network</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-558.21 239.25,-578.96 404,-578.96 404,-558.21 239.25,-558.21"/>
<text text-anchor="start" x="243.25" y="-564.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.network</text>
</a>
</g>
<g id="a_node2_72"><a data-target="hosts-interfaces-name-network" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.network</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-558.21 404,-578.96 474.25,-578.96 474.25,-558.21 404,-558.21"/>
<text text-anchor="start" x="408" y="-565.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ networks</text>
</a>
</g>
<g id="a_node2_73"><a data-target="hosts-interfaces-name-note" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.note</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-538.96 239.25,-558.21 404,-558.21 404,-538.96 239.25,-538.96"/>
<text text-anchor="start" x="243.25" y="-544.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.note</text>
</a>
</g>
<g id="a_node2_74"><a data-target="hosts-interfaces-name-note" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.note</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-538.96 404,-558.21 474.25,-558.21 474.25,-538.96 404,-538.96"/>
<text text-anchor="start" x="408" y="-544.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_75"><a data-target="hosts-interfaces-name-speed" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.speed</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-519.71 239.25,-538.96 404,-538.96 404,-519.71 239.25,-519.71"/>
<text text-anchor="start" x="243.25" y="-525.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.speed</text>
</a>
</g>
<g id="a_node2_76"><a data-target="hosts-interfaces-name-speed" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.speed</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-519.71 404,-538.96 474.25,-538.96 474.25,-519.71 404,-519.71"/>
<text text-anchor="start" x="408" y="-525.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_77"><a data-target="hosts-interfaces-name-wifistandard" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.wifiStandard</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-500.46 239.25,-519.71 404,-519.71 404,-500.46 239.25,-500.46"/>
<text text-anchor="start" x="243.25" y="-506.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.wifiStandard</text>
</a>
</g>
<g id="a_node2_78"><a data-target="hosts-interfaces-name-wifistandard" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.wifiStandard</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-500.46 404,-519.71 474.25,-519.71 474.25,-500.46 404,-500.46"/>
<text text-anchor="start" x="408" y="-506.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_79"><a data-target="hosts-kind" tabindex="0" role="link"><title>hosts.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-481.21 239.25,-500.46 404,-500.46 404,-481.21 239.25,-481.21"/>
<text text-anchor="start" x="243.25" y="-487.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">kind</text>
</a>
</g>
<g id="a_node2_80"><a data-target="hosts-kind" tabindex="0" role="link"><title>hosts.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-481.21 404,-500.46 474.25,-500.46 474.25,-481.21 404,-481.21"/>
<text text-anchor="start" x="408" y="-486.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_81"><a data-target="hosts-managed" tabindex="0" role="link"><title>hosts.managed</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-461.96 239.25,-481.21 404,-481.21 404,-461.96 239.25,-461.96"/>
<text text-anchor="start" x="243.25" y="-468.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">managed</text>
</a>
</g>
<g id="a_node2_82"><a data-target="hosts-managed" tabindex="0" role="link"><title>hosts.managed</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-461.96 404,-481.21 474.25,-481.21 474.25,-461.96 404,-461.96"/>
<text text-anchor="start" x="408" y="-467.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node2_83"><a data-target="hosts-manages" tabindex="0" role="link"><title>hosts.manages</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-441.21 239.25,-461.96 404,-461.96 404,-441.21 239.25,-441.21"/>
<text text-anchor="start" x="243.25" y="-447.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">manages</text>
</a>
</g>
<g id="a_node2_84"><a data-target="hosts-manages" tabindex="0" role="link"><title>hosts.manages</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-441.21 404,-461.96 474.25,-461.96 474.25,-441.21 404,-441.21"/>
<text text-anchor="start" x="408" y="-448.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ hosts]</text>
</a>
</g>
<g id="a_node2_85"><a data-target="hosts-model" tabindex="0" role="link"><title>hosts.model</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-421.96 239.25,-441.21 404,-441.21 404,-421.96 239.25,-421.96"/>
<text text-anchor="start" x="243.25" y="-427.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">model</text>
</a>
</g>
<g id="a_node2_86"><a data-target="hosts-model" tabindex="0" role="link"><title>hosts.model</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-421.96 404,-441.21 474.25,-441.21 474.25,-421.96 404,-421.96"/>
<text text-anchor="start" x="408" y="-427.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_87"><a data-target="hosts-note" tabindex="0" role="link"><title>hosts.note</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-402.71 239.25,-421.96 404,-421.96 404,-402.71 239.25,-402.71"/>
<text text-anchor="start" x="243.25" y="-408.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node2_88"><a data-target="hosts-note" tabindex="0" role="link"><title>hosts.note</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-402.71 404,-421.96 474.25,-421.96 474.25,-402.71 404,-402.71"/>
<text text-anchor="start" x="408" y="-408.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_89"><a data-target="hosts-osfamily" tabindex="0" role="link"><title>hosts.osFamily</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-383.46 239.25,-402.71 404,-402.71 404,-383.46 239.25,-383.46"/>
<text text-anchor="start" x="243.25" y="-389.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">osFamily</text>
</a>
</g>
<g id="a_node2_90"><a data-target="hosts-osfamily" tabindex="0" role="link"><title>hosts.osFamily</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-383.46 404,-402.71 474.25,-402.71 474.25,-383.46 404,-383.46"/>
<text text-anchor="start" x="408" y="-389.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_91"><a data-target="hosts-owner" tabindex="0" role="link"><title>hosts.owner</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-362.71 239.25,-383.46 404,-383.46 404,-362.71 239.25,-362.71"/>
<text text-anchor="start" x="243.25" y="-370.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">owner</text>
</a>
</g>
<g id="a_node2_92"><a data-target="hosts-owner" tabindex="0" role="link"><title>hosts.owner</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-362.71 404,-383.46 474.25,-383.46 474.25,-362.71 404,-362.71"/>
<text text-anchor="start" x="408" y="-369.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ owners</text>
</a>
</g>
<g id="a_node2_93"><a data-target="hosts-power" tabindex="0" role="link"><title>hosts.power</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-341.96 239.25,-362.71 404,-362.71 404,-341.96 239.25,-341.96"/>
<text text-anchor="start" x="243.25" y="-348.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">power</text>
</a>
</g>
<g id="a_node2_94"><a data-target="hosts-power" tabindex="0" role="link"><title>hosts.power</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-341.96 404,-362.71 474.25,-362.71 474.25,-341.96 404,-341.96"/>
<text text-anchor="start" x="408" y="-349.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ hosts</text>
</a>
</g>
<g id="a_node2_95"><a data-target="hosts-productid" tabindex="0" role="link"><title>hosts.productId</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-322.71 239.25,-341.96 404,-341.96 404,-322.71 239.25,-322.71"/>
<text text-anchor="start" x="243.25" y="-328.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">productId</text>
</a>
</g>
<g id="a_node2_96"><a data-target="hosts-productid" tabindex="0" role="link"><title>hosts.productId</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-322.71 404,-341.96 474.25,-341.96 474.25,-322.71 404,-322.71"/>
<text text-anchor="start" x="408" y="-328.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_97"><a data-target="hosts-runson" tabindex="0" role="link"><title>hosts.runsOn</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-301.96 239.25,-322.71 404,-322.71 404,-301.96 239.25,-301.96"/>
<text text-anchor="start" x="243.25" y="-308.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">runsOn</text>
</a>
</g>
<g id="a_node2_98"><a data-target="hosts-runson" tabindex="0" role="link"><title>hosts.runsOn</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-301.96 404,-322.71 474.25,-322.71 474.25,-301.96 404,-301.96"/>
<text text-anchor="start" x="408" y="-309.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ hosts</text>
</a>
</g>
<g id="a_node2_99"><a data-target="hosts-serial" tabindex="0" role="link"><title>hosts.serial</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-282.71 239.25,-301.96 404,-301.96 404,-282.71 239.25,-282.71"/>
<text text-anchor="start" x="243.25" y="-288.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">serial</text>
</a>
</g>
<g id="a_node2_100"><a data-target="hosts-serial" tabindex="0" role="link"><title>hosts.serial</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-282.71 404,-301.96 474.25,-301.96 474.25,-282.71 404,-282.71"/>
<text text-anchor="start" x="408" y="-288.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_101"><a data-target="hosts-site" tabindex="0" role="link"><title>hosts.site</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-261.96 239.25,-282.71 404,-282.71 404,-261.96 239.25,-261.96"/>
<text text-anchor="start" x="243.25" y="-268.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">site</text>
</a>
</g>
<g id="a_node2_102"><a data-target="hosts-site" tabindex="0" role="link"><title>hosts.site</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-261.96 404,-282.71 474.25,-282.71 474.25,-261.96 404,-261.96"/>
<text text-anchor="start" x="408" y="-269.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ sites</text>
</a>
</g>
<g id="a_node2_103"><a data-target="hosts-sshhostkeys" tabindex="0" role="link"><title>hosts.sshHostKeys</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-242.71 239.25,-261.96 404,-261.96 404,-242.71 239.25,-242.71"/>
<text text-anchor="start" x="243.25" y="-248.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">sshHostKeys</text>
</a>
</g>
<g id="a_node2_104"><a data-target="hosts-sshhostkeys" tabindex="0" role="link"><title>hosts.sshHostKeys</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-242.71 404,-261.96 474.25,-261.96 474.25,-242.71 404,-242.71"/>
<text text-anchor="start" x="408" y="-248.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[string]</text>
</a>
</g>
<g id="a_node2_105"><a data-target="hosts-unlock" tabindex="0" role="link"><title>hosts.unlock</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-223.46 239.25,-242.71 404,-242.71 404,-223.46 239.25,-223.46"/>
<text text-anchor="start" x="243.25" y="-229.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">unlock</text>
</a>
</g>
<g id="a_node2_106"><a data-target="hosts-unlock" tabindex="0" role="link"><title>hosts.unlock</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-223.46 404,-242.71 474.25,-242.71 474.25,-223.46 404,-223.46"/>
<text text-anchor="start" x="408" y="-229.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node2_107"><a data-target="hosts-unlock-fallback" tabindex="0" role="link"><title>hosts.unlock.fallback</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-204.21 239.25,-223.46 404,-223.46 404,-204.21 239.25,-204.21"/>
<text text-anchor="start" x="243.25" y="-209.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">unlock.fallback</text>
</a>
</g>
<g id="a_node2_108"><a data-target="hosts-unlock-fallback" tabindex="0" role="link"><title>hosts.unlock.fallback</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-204.21 404,-223.46 474.25,-223.46 474.25,-204.21 404,-204.21"/>
<text text-anchor="start" x="408" y="-209.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_109"><a data-target="hosts-unlock-methods" tabindex="0" role="link"><title>hosts.unlock.methods</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-184.96 239.25,-204.21 404,-204.21 404,-184.96 239.25,-184.96"/>
<text text-anchor="start" x="243.25" y="-191.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">unlock.methods</text>
</a>
</g>
<g id="a_node2_110"><a data-target="hosts-unlock-methods" tabindex="0" role="link"><title>hosts.unlock.methods</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-184.96 404,-204.21 474.25,-204.21 474.25,-184.96 404,-184.96"/>
<text text-anchor="start" x="408" y="-190.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[enum]</text>
</a>
</g>
<g id="a_node2_111"><a data-target="hosts-unlock-tang" tabindex="0" role="link"><title>hosts.unlock.tang</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-164.21 239.25,-184.96 404,-184.96 404,-164.21 239.25,-164.21"/>
<text text-anchor="start" x="243.25" y="-170.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">unlock.tang</text>
</a>
</g>
<g id="a_node2_112"><a data-target="hosts-unlock-tang" tabindex="0" role="link"><title>hosts.unlock.tang</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-164.21 404,-184.96 474.25,-184.96 474.25,-164.21 404,-164.21"/>
<text text-anchor="start" x="408" y="-171.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ hosts]</text>
</a>
</g>
<g id="a_node2_113"><a data-target="hosts-unlock-threshold" tabindex="0" role="link"><title>hosts.unlock.threshold</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-144.96 239.25,-164.21 404,-164.21 404,-144.96 239.25,-144.96"/>
<text text-anchor="start" x="243.25" y="-150.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">unlock.threshold</text>
</a>
</g>
<g id="a_node2_114"><a data-target="hosts-unlock-threshold" tabindex="0" role="link"><title>hosts.unlock.threshold</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-144.96 404,-164.21 474.25,-164.21 474.25,-144.96 404,-144.96"/>
<text text-anchor="start" x="408" y="-150.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node2_115"><a data-target="hosts-vendor" tabindex="0" role="link"><title>hosts.vendor</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-125.71 239.25,-144.96 404,-144.96 404,-125.71 239.25,-125.71"/>
<text text-anchor="start" x="243.25" y="-131.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">vendor</text>
</a>
</g>
<g id="a_node2_116"><a data-target="hosts-vendor" tabindex="0" role="link"><title>hosts.vendor</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-125.71 404,-144.96 474.25,-144.96 474.25,-125.71 404,-125.71"/>
<text text-anchor="start" x="408" y="-131.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_117"><a data-target="hosts-web" tabindex="0" role="link"><title>hosts.web</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-106.46 239.25,-125.71 404,-125.71 404,-106.46 239.25,-106.46"/>
<text text-anchor="start" x="243.25" y="-112.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">web</text>
</a>
</g>
<g id="a_node2_118"><a data-target="hosts-web" tabindex="0" role="link"><title>hosts.web</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-106.46 404,-125.71 474.25,-125.71 474.25,-106.46 404,-106.46"/>
<text text-anchor="start" x="408" y="-112.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node2_119"><a data-target="hosts-web-gap" tabindex="0" role="link"><title>hosts.web.gap</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-87.21 239.25,-106.46 404,-106.46 404,-87.21 239.25,-87.21"/>
<text text-anchor="start" x="243.25" y="-92.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">web.gap</text>
</a>
</g>
<g id="a_node2_120"><a data-target="hosts-web-gap" tabindex="0" role="link"><title>hosts.web.gap</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-87.21 404,-106.46 474.25,-106.46 474.25,-87.21 404,-87.21"/>
<text text-anchor="start" x="408" y="-92.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_121"><a data-target="hosts-web-http" tabindex="0" role="link"><title>hosts.web.http</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-67.96 239.25,-87.21 404,-87.21 404,-67.96 239.25,-67.96"/>
<text text-anchor="start" x="243.25" y="-73.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">web.http</text>
</a>
</g>
<g id="a_node2_122"><a data-target="hosts-web-http" tabindex="0" role="link"><title>hosts.web.http</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-67.96 404,-87.21 474.25,-87.21 474.25,-67.96 404,-67.96"/>
<text text-anchor="start" x="408" y="-73.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
</g>
<g id="edge2" class="edge">
<title>hosts:e&#45;&gt;contracts:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M474.25,-918.09C762.13,-918.09 819.32,-772.68 1103.15,-770.12"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1103.09,-772.22 1109.09,-770.1 1103.08,-768.02 1103.09,-772.22"/>
</g>
<g id="node3" class="node">
<title>networks</title>
<polygon fill="#f1efe8" stroke="none" points="660.25,-709.46 539.25,-709.46 539.25,-475.46 660.25,-475.46 660.25,-709.46"/>
<polygon fill="#f1efe8" stroke="none" points="539.25,-475.46 539.25,-709.46 660.25,-709.46 660.25,-475.46 539.25,-475.46"/>
<g id="a_node3_123"><a data-target="networks" tabindex="0" role="link"><title>networks</title>
<polygon fill="#d3d1c7" stroke="none" points="539.25,-690.21 539.25,-709.46 660.25,-709.46 660.25,-690.21 539.25,-690.21"/>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-690.21 539.25,-709.46 660.25,-709.46 660.25,-690.21 539.25,-690.21"/>
<text text-anchor="start" x="578.75" y="-696.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">networks</text>
</a>
</g>
<g id="a_node3_124"><a data-target="networks-dhcppool" tabindex="0" role="link"><title>networks.dhcpPool</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-670.96 539.25,-690.21 615.5,-690.21 615.5,-670.96 539.25,-670.96"/>
<text text-anchor="start" x="543.25" y="-676.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">dhcpPool</text>
</a>
</g>
<g id="a_node3_125"><a data-target="networks-dhcppool" tabindex="0" role="link"><title>networks.dhcpPool</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-670.96 615.5,-690.21 660.25,-690.21 660.25,-670.96 615.5,-670.96"/>
<text text-anchor="start" x="619.5" y="-676.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node3_126"><a data-target="networks-dhcppool-end" tabindex="0" role="link"><title>networks.dhcpPool.end</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-651.71 539.25,-670.96 615.5,-670.96 615.5,-651.71 539.25,-651.71"/>
<text text-anchor="start" x="543.25" y="-658.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">dhcpPool.end</text>
</a>
</g>
<g id="a_node3_127"><a data-target="networks-dhcppool-end" tabindex="0" role="link"><title>networks.dhcpPool.end</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-651.71 615.5,-670.96 660.25,-670.96 660.25,-651.71 615.5,-651.71"/>
<text text-anchor="start" x="619.5" y="-657.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_128"><a data-target="networks-dhcppool-start" tabindex="0" role="link"><title>networks.dhcpPool.start</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-632.46 539.25,-651.71 615.5,-651.71 615.5,-632.46 539.25,-632.46"/>
<text text-anchor="start" x="543.25" y="-639.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">dhcpPool.start</text>
</a>
</g>
<g id="a_node3_129"><a data-target="networks-dhcppool-start" tabindex="0" role="link"><title>networks.dhcpPool.start</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-632.46 615.5,-651.71 660.25,-651.71 660.25,-632.46 615.5,-632.46"/>
<text text-anchor="start" x="619.5" y="-638.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_130"><a data-target="networks-dhcpserver" tabindex="0" role="link"><title>networks.dhcpServer</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-611.71 539.25,-632.46 615.5,-632.46 615.5,-611.71 539.25,-611.71"/>
<text text-anchor="start" x="543.25" y="-618.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">dhcpServer</text>
</a>
</g>
<g id="a_node3_131"><a data-target="networks-dhcpserver" tabindex="0" role="link"><title>networks.dhcpServer</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-611.71 615.5,-632.46 660.25,-632.46 660.25,-611.71 615.5,-611.71"/>
<text text-anchor="start" x="619.5" y="-618.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ hosts</text>
</a>
</g>
<g id="a_node3_132"><a data-target="networks-ipv4" tabindex="0" role="link"><title>networks.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-592.46 539.25,-611.71 615.5,-611.71 615.5,-592.46 539.25,-592.46"/>
<text text-anchor="start" x="543.25" y="-598.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv4</text>
</a>
</g>
<g id="a_node3_133"><a data-target="networks-ipv4" tabindex="0" role="link"><title>networks.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-592.46 615.5,-611.71 660.25,-611.71 660.25,-592.46 615.5,-592.46"/>
<text text-anchor="start" x="619.5" y="-598.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_134"><a data-target="networks-ipv6" tabindex="0" role="link"><title>networks.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-573.21 539.25,-592.46 615.5,-592.46 615.5,-573.21 539.25,-573.21"/>
<text text-anchor="start" x="543.25" y="-578.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6</text>
</a>
</g>
<g id="a_node3_135"><a data-target="networks-ipv6" tabindex="0" role="link"><title>networks.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-573.21 615.5,-592.46 660.25,-592.46 660.25,-573.21 615.5,-573.21"/>
<text text-anchor="start" x="619.5" y="-578.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_136"><a data-target="networks-ipv6subnetid" tabindex="0" role="link"><title>networks.ipv6SubnetId</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-553.96 539.25,-573.21 615.5,-573.21 615.5,-553.96 539.25,-553.96"/>
<text text-anchor="start" x="543.25" y="-559.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6SubnetId</text>
</a>
</g>
<g id="a_node3_137"><a data-target="networks-ipv6subnetid" tabindex="0" role="link"><title>networks.ipv6SubnetId</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-553.96 615.5,-573.21 660.25,-573.21 660.25,-553.96 615.5,-553.96"/>
<text text-anchor="start" x="619.5" y="-559.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node3_138"><a data-target="networks-name" tabindex="0" role="link"><title>networks.name</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-534.71 539.25,-553.96 615.5,-553.96 615.5,-534.71 539.25,-534.71"/>
<text text-anchor="start" x="543.25" y="-541.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">name</text>
</a>
</g>
<g id="a_node3_139"><a data-target="networks-name" tabindex="0" role="link"><title>networks.name</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-534.71 615.5,-553.96 660.25,-553.96 660.25,-534.71 615.5,-534.71"/>
<text text-anchor="start" x="619.5" y="-540.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_140"><a data-target="networks-note" tabindex="0" role="link"><title>networks.note</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-515.46 539.25,-534.71 615.5,-534.71 615.5,-515.46 539.25,-515.46"/>
<text text-anchor="start" x="543.25" y="-521.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node3_141"><a data-target="networks-note" tabindex="0" role="link"><title>networks.note</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-515.46 615.5,-534.71 660.25,-534.71 660.25,-515.46 615.5,-515.46"/>
<text text-anchor="start" x="619.5" y="-521.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_142"><a data-target="networks-site" tabindex="0" role="link"><title>networks.site</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-494.71 539.25,-515.46 615.5,-515.46 615.5,-494.71 539.25,-494.71"/>
<text text-anchor="start" x="543.25" y="-502.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">site</text>
</a>
</g>
<g id="a_node3_143"><a data-target="networks-site" tabindex="0" role="link"><title>networks.site</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-494.71 615.5,-515.46 660.25,-515.46 660.25,-494.71 615.5,-494.71"/>
<text text-anchor="start" x="619.5" y="-501.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ sites</text>
</a>
</g>
<g id="a_node3_144"><a data-target="networks-vlan" tabindex="0" role="link"><title>networks.vlan</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-475.46 539.25,-494.71 615.5,-494.71 615.5,-475.46 539.25,-475.46"/>
<text text-anchor="start" x="543.25" y="-481.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">vlan</text>
</a>
</g>
<g id="a_node3_145"><a data-target="networks-vlan" tabindex="0" role="link"><title>networks.vlan</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-475.46 615.5,-494.71 660.25,-494.71 660.25,-475.46 615.5,-475.46"/>
<text text-anchor="start" x="619.5" y="-481.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
</g>
<g id="edge3" class="edge">
<title>hosts:e&#45;&gt;networks:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M474.25,-568.59C536.67,-568.59 479.28,-689.29 531.88,-699.19"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="531.43,-701.26 537.59,-699.69 531.8,-697.08 531.43,-701.26"/>
</g>
<g id="node5" class="node">
<title>owners</title>
<polygon fill="#f1efe8" stroke="none" points="635.88,-383.96 563.62,-383.96 563.62,-306.96 635.88,-306.96 635.88,-383.96"/>
<polygon fill="#f1efe8" stroke="none" points="563.62,-306.96 563.62,-383.96 635.88,-383.96 635.88,-306.96 563.62,-306.96"/>
<g id="a_node5_146"><a data-target="owners" tabindex="0" role="link"><title>owners</title>
<polygon fill="#d3d1c7" stroke="none" points="563.62,-364.71 563.62,-383.96 635.88,-383.96 635.88,-364.71 563.62,-364.71"/>
<polygon fill="none" stroke="#b4b2a9" points="563.62,-364.71 563.62,-383.96 635.88,-383.96 635.88,-364.71 563.62,-364.71"/>
<text text-anchor="start" x="582.88" y="-371.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">owners</text>
</a>
</g>
<g id="a_node5_147"><a data-target="owners-contact" tabindex="0" role="link"><title>owners.contact</title>
<polygon fill="none" stroke="#b4b2a9" points="563.62,-345.46 563.62,-364.71 603.88,-364.71 603.88,-345.46 563.62,-345.46"/>
<text text-anchor="start" x="567.62" y="-351.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">contact</text>
</a>
</g>
<g id="a_node5_148"><a data-target="owners-contact" tabindex="0" role="link"><title>owners.contact</title>
<polygon fill="none" stroke="#b4b2a9" points="603.88,-345.46 603.88,-364.71 635.88,-364.71 635.88,-345.46 603.88,-345.46"/>
<text text-anchor="start" x="607.88" y="-351.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node5_149"><a data-target="owners-name" tabindex="0" role="link"><title>owners.name</title>
<polygon fill="none" stroke="#b4b2a9" points="563.62,-326.21 563.62,-345.46 603.88,-345.46 603.88,-326.21 563.62,-326.21"/>
<text text-anchor="start" x="567.62" y="-332.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">name</text>
</a>
</g>
<g id="a_node5_150"><a data-target="owners-name" tabindex="0" role="link"><title>owners.name</title>
<polygon fill="none" stroke="#b4b2a9" points="603.88,-326.21 603.88,-345.46 635.88,-345.46 635.88,-326.21 603.88,-326.21"/>
<text text-anchor="start" x="607.88" y="-331.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node5_151"><a data-target="owners-note" tabindex="0" role="link"><title>owners.note</title>
<polygon fill="none" stroke="#b4b2a9" points="563.62,-306.96 563.62,-326.21 603.88,-326.21 603.88,-306.96 563.62,-306.96"/>
<text text-anchor="start" x="567.62" y="-312.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node5_152"><a data-target="owners-note" tabindex="0" role="link"><title>owners.note</title>
<polygon fill="none" stroke="#b4b2a9" points="603.88,-306.96 603.88,-326.21 635.88,-326.21 635.88,-306.96 603.88,-306.96"/>
<text text-anchor="start" x="607.88" y="-312.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
</g>
<g id="edge4" class="edge">
<title>hosts:e&#45;&gt;owners:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M474.25,-373.09C510.92,-373.09 521.91,-374.18 555.17,-374.32"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="554.96,-376.42 560.96,-374.34 554.96,-372.22 554.96,-376.42"/>
</g>
<g id="node8" class="node">
<title>sites</title>
<polygon fill="#f1efe8" stroke="none" points="828.25,-515.34 725.25,-515.34 725.25,-377.59 828.25,-377.59 828.25,-515.34"/>
<polygon fill="#f1efe8" stroke="none" points="725.25,-377.59 725.25,-515.34 828.25,-515.34 828.25,-377.59 725.25,-377.59"/>
<g id="a_node8_153"><a data-target="sites" tabindex="0" role="link"><title>sites</title>
<polygon fill="#d3d1c7" stroke="none" points="725.25,-496.09 725.25,-515.34 828.25,-515.34 828.25,-496.09 725.25,-496.09"/>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-496.09 725.25,-515.34 828.25,-515.34 828.25,-496.09 725.25,-496.09"/>
<text text-anchor="start" x="765.88" y="-502.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">sites</text>
</a>
</g>
<g id="a_node8_154"><a data-target="sites-city" tabindex="0" role="link"><title>sites.city</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-476.84 725.25,-496.09 767.75,-496.09 767.75,-476.84 725.25,-476.84"/>
<text text-anchor="start" x="729.25" y="-483.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">city</text>
</a>
</g>
<g id="a_node8_155"><a data-target="sites-city" tabindex="0" role="link"><title>sites.city</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-476.84 767.75,-496.09 828.25,-496.09 828.25,-476.84 767.75,-476.84"/>
<text text-anchor="start" x="771.75" y="-482.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node8_156"><a data-target="sites-ipv6ula" tabindex="0" role="link"><title>sites.ipv6Ula</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-457.59 725.25,-476.84 767.75,-476.84 767.75,-457.59 725.25,-457.59"/>
<text text-anchor="start" x="729.25" y="-463.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6Ula</text>
</a>
</g>
<g id="a_node8_157"><a data-target="sites-ipv6ula" tabindex="0" role="link"><title>sites.ipv6Ula</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-457.59 767.75,-476.84 828.25,-476.84 828.25,-457.59 767.75,-457.59"/>
<text text-anchor="start" x="771.75" y="-463.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node8_158"><a data-target="sites-kind" tabindex="0" role="link"><title>sites.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-438.34 725.25,-457.59 767.75,-457.59 767.75,-438.34 725.25,-438.34"/>
<text text-anchor="start" x="729.25" y="-445.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">kind</text>
</a>
</g>
<g id="a_node8_159"><a data-target="sites-kind" tabindex="0" role="link"><title>sites.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-438.34 767.75,-457.59 828.25,-457.59 828.25,-438.34 767.75,-438.34"/>
<text text-anchor="start" x="771.75" y="-444.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node8_160"><a data-target="sites-note" tabindex="0" role="link"><title>sites.note</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-419.09 725.25,-438.34 767.75,-438.34 767.75,-419.09 725.25,-419.09"/>
<text text-anchor="start" x="729.25" y="-424.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node8_161"><a data-target="sites-note" tabindex="0" role="link"><title>sites.note</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-419.09 767.75,-438.34 828.25,-438.34 828.25,-419.09 767.75,-419.09"/>
<text text-anchor="start" x="771.75" y="-424.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node8_162"><a data-target="sites-provider" tabindex="0" role="link"><title>sites.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-398.34 725.25,-419.09 767.75,-419.09 767.75,-398.34 725.25,-398.34"/>
<text text-anchor="start" x="729.25" y="-404.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">provider</text>
</a>
</g>
<g id="a_node8_163"><a data-target="sites-provider" tabindex="0" role="link"><title>sites.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-398.34 767.75,-419.09 828.25,-419.09 828.25,-398.34 767.75,-398.34"/>
<text text-anchor="start" x="771.75" y="-405.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ providers</text>
</a>
</g>
<g id="a_node8_164"><a data-target="sites-uplinks" tabindex="0" role="link"><title>sites.uplinks</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-377.59 725.25,-398.34 767.75,-398.34 767.75,-377.59 725.25,-377.59"/>
<text text-anchor="start" x="729.25" y="-385.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">uplinks</text>
</a>
</g>
<g id="a_node8_165"><a data-target="sites-uplinks" tabindex="0" role="link"><title>sites.uplinks</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-377.59 767.75,-398.34 828.25,-398.34 828.25,-377.59 767.75,-377.59"/>
<text text-anchor="start" x="771.75" y="-384.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ uplinks]</text>
</a>
</g>
</g>
<g id="edge5" class="edge">
<title>hosts:e&#45;&gt;sites:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M474.25,-272.34C557.61,-272.34 596.46,-242.81 660.25,-296.46 732.74,-357.43 633.58,-497.76 717.71,-505.39"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="717.5,-507.48 723.59,-505.64 717.68,-503.29 717.5,-507.48"/>
</g>
<g id="edge6" class="edge">
<title>networks:e&#45;&gt;hosts:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M661.25,-622.09C700.09,-622.09 675.1,-673.58 660.25,-709.46 630.81,-780.62 584.5,-771.16 539.25,-833.46 504.28,-881.61 533.66,-951.06 481.75,-956.94"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="481.79,-954.83 475.91,-957.25 482.02,-959.03 481.79,-954.83"/>
</g>
<g id="edge7" class="edge">
<title>networks:e&#45;&gt;sites:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M660.25,-505.09C686.43,-505.09 694.82,-505.6 717.66,-505.7"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="717.58,-507.8 723.59,-505.71 717.59,-503.6 717.58,-507.8"/>
</g>
<g id="node4" class="node">
<title>overlays</title>
<polygon fill="#f1efe8" stroke="none" points="125.88,-1382.21 48.38,-1382.21 48.38,-1266.71 125.88,-1266.71 125.88,-1382.21"/>
<polygon fill="#f1efe8" stroke="none" points="48.38,-1266.71 48.38,-1382.21 125.88,-1382.21 125.88,-1266.71 48.38,-1266.71"/>
<g id="a_node4_166"><a data-target="overlays" tabindex="0" role="link"><title>overlays</title>
<polygon fill="#d3d1c7" stroke="none" points="48.38,-1362.96 48.38,-1382.21 125.88,-1382.21 125.88,-1362.96 48.38,-1362.96"/>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1362.96 48.38,-1382.21 125.88,-1382.21 125.88,-1362.96 48.38,-1362.96"/>
<text text-anchor="start" x="67.62" y="-1369.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">overlays</text>
</a>
</g>
<g id="a_node4_167"><a data-target="overlays-ipv4" tabindex="0" role="link"><title>overlays.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1343.71 48.38,-1362.96 93.88,-1362.96 93.88,-1343.71 48.38,-1343.71"/>
<text text-anchor="start" x="52.38" y="-1350.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">ipv4</text>
</a>
</g>
<g id="a_node4_168"><a data-target="overlays-ipv4" tabindex="0" role="link"><title>overlays.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="93.88,-1343.71 93.88,-1362.96 125.88,-1362.96 125.88,-1343.71 93.88,-1343.71"/>
<text text-anchor="start" x="97.88" y="-1349.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node4_169"><a data-target="overlays-ipv6" tabindex="0" role="link"><title>overlays.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1324.46 48.38,-1343.71 93.88,-1343.71 93.88,-1324.46 48.38,-1324.46"/>
<text text-anchor="start" x="52.38" y="-1330.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6</text>
</a>
</g>
<g id="a_node4_170"><a data-target="overlays-ipv6" tabindex="0" role="link"><title>overlays.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="93.88,-1324.46 93.88,-1343.71 125.88,-1343.71 125.88,-1324.46 93.88,-1324.46"/>
<text text-anchor="start" x="97.88" y="-1330.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node4_171"><a data-target="overlays-name" tabindex="0" role="link"><title>overlays.name</title>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1305.21 48.38,-1324.46 93.88,-1324.46 93.88,-1305.21 48.38,-1305.21"/>
<text text-anchor="start" x="52.38" y="-1311.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">name</text>
</a>
</g>
<g id="a_node4_172"><a data-target="overlays-name" tabindex="0" role="link"><title>overlays.name</title>
<polygon fill="none" stroke="#b4b2a9" points="93.88,-1305.21 93.88,-1324.46 125.88,-1324.46 125.88,-1305.21 93.88,-1305.21"/>
<text text-anchor="start" x="97.88" y="-1310.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node4_173"><a data-target="overlays-note" tabindex="0" role="link"><title>overlays.note</title>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1285.96 48.38,-1305.21 93.88,-1305.21 93.88,-1285.96 48.38,-1285.96"/>
<text text-anchor="start" x="52.38" y="-1291.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node4_174"><a data-target="overlays-note" tabindex="0" role="link"><title>overlays.note</title>
<polygon fill="none" stroke="#b4b2a9" points="93.88,-1285.96 93.88,-1305.21 125.88,-1305.21 125.88,-1285.96 93.88,-1285.96"/>
<text text-anchor="start" x="97.88" y="-1291.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node4_175"><a data-target="overlays-software" tabindex="0" role="link"><title>overlays.software</title>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1266.71 48.38,-1285.96 93.88,-1285.96 93.88,-1266.71 48.38,-1266.71"/>
<text text-anchor="start" x="52.38" y="-1272.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">software</text>
</a>
</g>
<g id="a_node4_176"><a data-target="overlays-software" tabindex="0" role="link"><title>overlays.software</title>
<polygon fill="none" stroke="#b4b2a9" points="93.88,-1266.71 93.88,-1285.96 125.88,-1285.96 125.88,-1266.71 93.88,-1266.71"/>
<text text-anchor="start" x="97.88" y="-1272.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
</g>
<g id="node7" class="node">
<title>services</title>
<polygon fill="#f1efe8" stroke="none" points="174.25,-1244.46 0,-1244.46 0,-656.46 174.25,-656.46 174.25,-1244.46"/>
<polygon fill="#f1efe8" stroke="none" points="0,-656.46 0,-1244.46 174.25,-1244.46 174.25,-656.46 0,-656.46"/>
<g id="a_node7_177"><a data-target="services" tabindex="0" role="link"><title>services</title>
<polygon fill="#d3d1c7" stroke="none" points="0,-1225.21 0,-1244.46 174.25,-1244.46 174.25,-1225.21 0,-1225.21"/>
<polygon fill="none" stroke="#b4b2a9" points="0,-1225.21 0,-1244.46 174.25,-1244.46 174.25,-1225.21 0,-1225.21"/>
<text text-anchor="start" x="68" y="-1231.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">services</text>
</a>
</g>
<g id="a_node7_178"><a data-target="services-backup" tabindex="0" role="link"><title>services.backup</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1205.96 0,-1225.21 107,-1225.21 107,-1205.96 0,-1205.96"/>
<text text-anchor="start" x="4" y="-1211.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup</text>
</a>
</g>
<g id="a_node7_179"><a data-target="services-backup" tabindex="0" role="link"><title>services.backup</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1205.96 107,-1225.21 174.25,-1225.21 174.25,-1205.96 107,-1205.96"/>
<text text-anchor="start" x="111" y="-1211.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[object]</text>
</a>
</g>
<g id="a_node7_180"><a data-target="services-backup-interval" tabindex="0" role="link"><title>services.backup[].interval</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1186.71 0,-1205.96 107,-1205.96 107,-1186.71 0,-1186.71"/>
<text text-anchor="start" x="4" y="-1192.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].interval</text>
</a>
</g>
<g id="a_node7_181"><a data-target="services-backup-interval" tabindex="0" role="link"><title>services.backup[].interval</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1186.71 107,-1205.96 174.25,-1205.96 174.25,-1186.71 107,-1186.71"/>
<text text-anchor="start" x="111" y="-1192.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node7_182"><a data-target="services-backup-keep" tabindex="0" role="link"><title>services.backup[].keep</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1167.46 0,-1186.71 107,-1186.71 107,-1167.46 0,-1167.46"/>
<text text-anchor="start" x="4" y="-1173.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep</text>
</a>
</g>
<g id="a_node7_183"><a data-target="services-backup-keep" tabindex="0" role="link"><title>services.backup[].keep</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1167.46 107,-1186.71 174.25,-1186.71 174.25,-1167.46 107,-1167.46"/>
<text text-anchor="start" x="111" y="-1173.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node7_184"><a data-target="services-backup-keep-all" tabindex="0" role="link"><title>services.backup[].keep.all</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1148.21 0,-1167.46 107,-1167.46 107,-1148.21 0,-1148.21"/>
<text text-anchor="start" x="4" y="-1153.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep.all</text>
</a>
</g>
<g id="a_node7_185"><a data-target="services-backup-keep-all" tabindex="0" role="link"><title>services.backup[].keep.all</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1148.21 107,-1167.46 174.25,-1167.46 174.25,-1148.21 107,-1148.21"/>
<text text-anchor="start" x="111" y="-1153.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node7_186"><a data-target="services-backup-keep-daily" tabindex="0" role="link"><title>services.backup[].keep.daily</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1128.96 0,-1148.21 107,-1148.21 107,-1128.96 0,-1128.96"/>
<text text-anchor="start" x="4" y="-1134.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep.daily</text>
</a>
</g>
<g id="a_node7_187"><a data-target="services-backup-keep-daily" tabindex="0" role="link"><title>services.backup[].keep.daily</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1128.96 107,-1148.21 174.25,-1148.21 174.25,-1128.96 107,-1128.96"/>
<text text-anchor="start" x="111" y="-1134.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node7_188"><a data-target="services-backup-keep-last" tabindex="0" role="link"><title>services.backup[].keep.last</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1109.71 0,-1128.96 107,-1128.96 107,-1109.71 0,-1109.71"/>
<text text-anchor="start" x="4" y="-1115.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep.last</text>
</a>
</g>
<g id="a_node7_189"><a data-target="services-backup-keep-last" tabindex="0" role="link"><title>services.backup[].keep.last</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1109.71 107,-1128.96 174.25,-1128.96 174.25,-1109.71 107,-1109.71"/>
<text text-anchor="start" x="111" y="-1115.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node7_190"><a data-target="services-backup-keep-monthly" tabindex="0" role="link"><title>services.backup[].keep.monthly</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1090.46 0,-1109.71 107,-1109.71 107,-1090.46 0,-1090.46"/>
<text text-anchor="start" x="4" y="-1096.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep.monthly</text>
</a>
</g>
<g id="a_node7_191"><a data-target="services-backup-keep-monthly" tabindex="0" role="link"><title>services.backup[].keep.monthly</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1090.46 107,-1109.71 174.25,-1109.71 174.25,-1090.46 107,-1090.46"/>
<text text-anchor="start" x="111" y="-1096.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node7_192"><a data-target="services-backup-keep-weekly" tabindex="0" role="link"><title>services.backup[].keep.weekly</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1071.21 0,-1090.46 107,-1090.46 107,-1071.21 0,-1071.21"/>
<text text-anchor="start" x="4" y="-1076.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep.weekly</text>
</a>
</g>
<g id="a_node7_193"><a data-target="services-backup-keep-weekly" tabindex="0" role="link"><title>services.backup[].keep.weekly</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1071.21 107,-1090.46 174.25,-1090.46 174.25,-1071.21 107,-1071.21"/>
<text text-anchor="start" x="111" y="-1076.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node7_194"><a data-target="services-backup-method" tabindex="0" role="link"><title>services.backup[].method</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1051.96 0,-1071.21 107,-1071.21 107,-1051.96 0,-1051.96"/>
<text text-anchor="start" x="4" y="-1058.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">backup[].method</text>
</a>
</g>
<g id="a_node7_195"><a data-target="services-backup-method" tabindex="0" role="link"><title>services.backup[].method</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1051.96 107,-1071.21 174.25,-1071.21 174.25,-1051.96 107,-1051.96"/>
<text text-anchor="start" x="111" y="-1057.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node7_196"><a data-target="services-backup-note" tabindex="0" role="link"><title>services.backup[].note</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1032.71 0,-1051.96 107,-1051.96 107,-1032.71 0,-1032.71"/>
<text text-anchor="start" x="4" y="-1038.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].note</text>
</a>
</g>
<g id="a_node7_197"><a data-target="services-backup-note" tabindex="0" role="link"><title>services.backup[].note</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1032.71 107,-1051.96 174.25,-1051.96 174.25,-1032.71 107,-1032.71"/>
<text text-anchor="start" x="111" y="-1038.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_198"><a data-target="services-backup-to" tabindex="0" role="link"><title>services.backup[].to</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1011.96 0,-1032.71 107,-1032.71 107,-1011.96 0,-1011.96"/>
<text text-anchor="start" x="4" y="-1018.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].to</text>
</a>
</g>
<g id="a_node7_199"><a data-target="services-backup-to" tabindex="0" role="link"><title>services.backup[].to</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1011.96 107,-1032.71 174.25,-1032.71 174.25,-1011.96 107,-1011.96"/>
<text text-anchor="start" x="111" y="-1019.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ services</text>
</a>
</g>
<g id="a_node7_200"><a data-target="services-contracts" tabindex="0" role="link"><title>services.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-991.21 0,-1011.96 107,-1011.96 107,-991.21 0,-991.21"/>
<text text-anchor="start" x="4" y="-997.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">contracts</text>
</a>
</g>
<g id="a_node7_201"><a data-target="services-contracts" tabindex="0" role="link"><title>services.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-991.21 107,-1011.96 174.25,-1011.96 174.25,-991.21 107,-991.21"/>
<text text-anchor="start" x="111" y="-998.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ contracts]</text>
</a>
</g>
<g id="a_node7_202"><a data-target="services-criticality" tabindex="0" role="link"><title>services.criticality</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-971.96 0,-991.21 107,-991.21 107,-971.96 0,-971.96"/>
<text text-anchor="start" x="4" y="-977.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">criticality</text>
</a>
</g>
<g id="a_node7_203"><a data-target="services-criticality" tabindex="0" role="link"><title>services.criticality</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-971.96 107,-991.21 174.25,-991.21 174.25,-971.96 107,-971.96"/>
<text text-anchor="start" x="111" y="-977.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node7_204"><a data-target="services-data" tabindex="0" role="link"><title>services.data</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-952.71 0,-971.96 107,-971.96 107,-952.71 0,-952.71"/>
<text text-anchor="start" x="4" y="-959.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">data</text>
</a>
</g>
<g id="a_node7_205"><a data-target="services-data" tabindex="0" role="link"><title>services.data</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-952.71 107,-971.96 174.25,-971.96 174.25,-952.71 107,-952.71"/>
<text text-anchor="start" x="111" y="-958.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node7_206"><a data-target="services-dependson" tabindex="0" role="link"><title>services.dependsOn</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-931.96 0,-952.71 107,-952.71 107,-931.96 0,-931.96"/>
<text text-anchor="start" x="4" y="-938.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">dependsOn</text>
</a>
</g>
<g id="a_node7_207"><a data-target="services-dependson" tabindex="0" role="link"><title>services.dependsOn</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-931.96 107,-952.71 174.25,-952.71 174.25,-931.96 107,-931.96"/>
<text text-anchor="start" x="111" y="-939.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ services]</text>
</a>
</g>
<g id="a_node7_208"><a data-target="services-endpoints" tabindex="0" role="link"><title>services.endpoints</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-912.71 0,-931.96 107,-931.96 107,-912.71 0,-912.71"/>
<text text-anchor="start" x="4" y="-918.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">endpoints</text>
</a>
</g>
<g id="a_node7_209"><a data-target="services-endpoints" tabindex="0" role="link"><title>services.endpoints</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-912.71 107,-931.96 174.25,-931.96 174.25,-912.71 107,-912.71"/>
<text text-anchor="start" x="111" y="-918.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[object]</text>
</a>
</g>
<g id="a_node7_210"><a data-target="services-endpoints-exposure" tabindex="0" role="link"><title>services.endpoints[].exposure</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-893.46 0,-912.71 107,-912.71 107,-893.46 0,-893.46"/>
<text text-anchor="start" x="4" y="-900.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">endpoints[].exposure</text>
</a>
</g>
<g id="a_node7_211"><a data-target="services-endpoints-exposure" tabindex="0" role="link"><title>services.endpoints[].exposure</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-893.46 107,-912.71 174.25,-912.71 174.25,-893.46 107,-893.46"/>
<text text-anchor="start" x="111" y="-899.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node7_212"><a data-target="services-endpoints-fqdn" tabindex="0" role="link"><title>services.endpoints[].fqdn</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-874.21 0,-893.46 107,-893.46 107,-874.21 0,-874.21"/>
<text text-anchor="start" x="4" y="-880.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">endpoints[].fqdn</text>
</a>
</g>
<g id="a_node7_213"><a data-target="services-endpoints-fqdn" tabindex="0" role="link"><title>services.endpoints[].fqdn</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-874.21 107,-893.46 174.25,-893.46 174.25,-874.21 107,-874.21"/>
<text text-anchor="start" x="111" y="-879.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_214"><a data-target="services-endpoints-note" tabindex="0" role="link"><title>services.endpoints[].note</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-854.96 0,-874.21 107,-874.21 107,-854.96 0,-854.96"/>
<text text-anchor="start" x="4" y="-860.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">endpoints[].note</text>
</a>
</g>
<g id="a_node7_215"><a data-target="services-endpoints-note" tabindex="0" role="link"><title>services.endpoints[].note</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-854.96 107,-874.21 174.25,-874.21 174.25,-854.96 107,-854.96"/>
<text text-anchor="start" x="111" y="-860.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_216"><a data-target="services-endpoints-port" tabindex="0" role="link"><title>services.endpoints[].port</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-835.71 0,-854.96 107,-854.96 107,-835.71 0,-835.71"/>
<text text-anchor="start" x="4" y="-841.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">endpoints[].port</text>
</a>
</g>
<g id="a_node7_217"><a data-target="services-endpoints-port" tabindex="0" role="link"><title>services.endpoints[].port</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-835.71 107,-854.96 174.25,-854.96 174.25,-835.71 107,-835.71"/>
<text text-anchor="start" x="111" y="-841.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node7_218"><a data-target="services-endpoints-via" tabindex="0" role="link"><title>services.endpoints[].via</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-814.96 0,-835.71 107,-835.71 107,-814.96 0,-814.96"/>
<text text-anchor="start" x="4" y="-821.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">endpoints[].via</text>
</a>
</g>
<g id="a_node7_219"><a data-target="services-endpoints-via" tabindex="0" role="link"><title>services.endpoints[].via</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-814.96 107,-835.71 174.25,-835.71 174.25,-814.96 107,-814.96"/>
<text text-anchor="start" x="111" y="-822.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ services</text>
</a>
</g>
<g id="a_node7_220"><a data-target="services-hosts" tabindex="0" role="link"><title>services.hosts</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-794.21 0,-814.96 107,-814.96 107,-794.21 0,-794.21"/>
<text text-anchor="start" x="4" y="-800.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">hosts</text>
</a>
</g>
<g id="a_node7_221"><a data-target="services-hosts" tabindex="0" role="link"><title>services.hosts</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-794.21 107,-814.96 174.25,-814.96 174.25,-794.21 107,-794.21"/>
<text text-anchor="start" x="111" y="-801.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ hosts]</text>
</a>
</g>
<g id="a_node7_222"><a data-target="services-name" tabindex="0" role="link"><title>services.name</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-774.96 0,-794.21 107,-794.21 107,-774.96 0,-774.96"/>
<text text-anchor="start" x="4" y="-781.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">name</text>
</a>
</g>
<g id="a_node7_223"><a data-target="services-name" tabindex="0" role="link"><title>services.name</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-774.96 107,-794.21 174.25,-794.21 174.25,-774.96 107,-774.96"/>
<text text-anchor="start" x="111" y="-780.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_224"><a data-target="services-note" tabindex="0" role="link"><title>services.note</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-755.71 0,-774.96 107,-774.96 107,-755.71 0,-755.71"/>
<text text-anchor="start" x="4" y="-761.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node7_225"><a data-target="services-note" tabindex="0" role="link"><title>services.note</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-755.71 107,-774.96 174.25,-774.96 174.25,-755.71 107,-755.71"/>
<text text-anchor="start" x="111" y="-761.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_226"><a data-target="services-package" tabindex="0" role="link"><title>services.package</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-736.46 0,-755.71 107,-755.71 107,-736.46 0,-736.46"/>
<text text-anchor="start" x="4" y="-742.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">package</text>
</a>
</g>
<g id="a_node7_227"><a data-target="services-package" tabindex="0" role="link"><title>services.package</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-736.46 107,-755.71 174.25,-755.71 174.25,-736.46 107,-736.46"/>
<text text-anchor="start" x="111" y="-742.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_228"><a data-target="services-provider" tabindex="0" role="link"><title>services.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-715.71 0,-736.46 107,-736.46 107,-715.71 0,-715.71"/>
<text text-anchor="start" x="4" y="-722.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">provider</text>
</a>
</g>
<g id="a_node7_229"><a data-target="services-provider" tabindex="0" role="link"><title>services.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-715.71 107,-736.46 174.25,-736.46 174.25,-715.71 107,-715.71"/>
<text text-anchor="start" x="111" y="-722.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ providers</text>
</a>
</g>
<g id="a_node7_230"><a data-target="services-software" tabindex="0" role="link"><title>services.software</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-696.46 0,-715.71 107,-715.71 107,-696.46 0,-696.46"/>
<text text-anchor="start" x="4" y="-702.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">software</text>
</a>
</g>
<g id="a_node7_231"><a data-target="services-software" tabindex="0" role="link"><title>services.software</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-696.46 107,-715.71 174.25,-715.71 174.25,-696.46 107,-696.46"/>
<text text-anchor="start" x="111" y="-702.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_232"><a data-target="services-uses" tabindex="0" role="link"><title>services.uses</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-675.71 0,-696.46 107,-696.46 107,-675.71 0,-675.71"/>
<text text-anchor="start" x="4" y="-682.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">uses</text>
</a>
</g>
<g id="a_node7_233"><a data-target="services-uses" tabindex="0" role="link"><title>services.uses</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-675.71 107,-696.46 174.25,-696.46 174.25,-675.71 107,-675.71"/>
<text text-anchor="start" x="111" y="-682.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ services]</text>
</a>
</g>
<g id="a_node7_234"><a data-target="services-version" tabindex="0" role="link"><title>services.version</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-656.46 0,-675.71 107,-675.71 107,-656.46 0,-656.46"/>
<text text-anchor="start" x="4" y="-662.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">version</text>
</a>
</g>
<g id="a_node7_235"><a data-target="services-version" tabindex="0" role="link"><title>services.version</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-656.46 107,-675.71 174.25,-675.71 174.25,-656.46 107,-656.46"/>
<text text-anchor="start" x="111" y="-662.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
</g>
<g id="edge8" class="edge">
<title>services:e&#45;&gt;contracts:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M174.25,-1001.59C362.92,-1001.59 410.08,-1001.46 598.75,-1001.46 598.75,-1001.46 598.75,-1001.46 777.75,-1001.46 820.78,-1001.46 1044.27,-790.41 1103.52,-771.45"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1103.6,-773.57 1109.11,-770.4 1102.83,-769.44 1103.6,-773.57"/>
</g>
<g id="edge9" class="edge">
<title>services:e&#45;&gt;hosts:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M174.25,-804.59C245.29,-804.59 171.38,-946.21 231.67,-956.72"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="231.44,-958.81 237.59,-957.2 231.78,-954.63 231.44,-958.81"/>
</g>
<g id="edge10" class="edge">
<title>services:e&#45;&gt;providers:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M174.25,-726.09C323.75,-726.09 131.81,-160.43 239.25,-56.46 354.31,54.87 438.65,-33.46 598.75,-33.46 598.75,-33.46 598.75,-33.46 970.5,-33.46 1099.67,-33.46 1152.66,-40.88 1243.75,-132.46 1302.57,-191.61 1227.62,-307.43 1301.16,-314.61"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1301,-316.71 1307.09,-314.89 1301.19,-312.51 1301,-316.71"/>
</g>
<g id="edge11" class="edge">
<title>sites:e&#45;&gt;providers:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M828.25,-408.71C924.92,-408.71 950.52,-426.05 1045.75,-409.46 1165.6,-388.59 1183.83,-317.94 1301.24,-315.06"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1301.11,-317.16 1307.09,-314.98 1301.06,-312.96 1301.11,-317.16"/>
</g>
<g id="node9" class="node">
<title>uplinks</title>
<polygon fill="#f1efe8" stroke="none" points="1045.75,-398.34 893.25,-398.34 893.25,-106.59 1045.75,-106.59 1045.75,-398.34"/>
<polygon fill="#f1efe8" stroke="none" points="893.25,-106.59 893.25,-398.34 1045.75,-398.34 1045.75,-106.59 893.25,-106.59"/>
<g id="a_node9_236"><a data-target="uplinks" tabindex="0" role="link"><title>uplinks</title>
<polygon fill="#d3d1c7" stroke="none" points="893.25,-379.09 893.25,-398.34 1045.75,-398.34 1045.75,-379.09 893.25,-379.09"/>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-379.09 893.25,-398.34 1045.75,-398.34 1045.75,-379.09 893.25,-379.09"/>
<text text-anchor="start" x="952.25" y="-385.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">uplinks</text>
</a>
</g>
<g id="a_node9_237"><a data-target="uplinks-asn" tabindex="0" role="link"><title>uplinks.asn</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-359.84 893.25,-379.09 978.5,-379.09 978.5,-359.84 893.25,-359.84"/>
<text text-anchor="start" x="897.25" y="-365.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">asn</text>
</a>
</g>
<g id="a_node9_238"><a data-target="uplinks-asn" tabindex="0" role="link"><title>uplinks.asn</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-359.84 978.5,-379.09 1045.75,-379.09 1045.75,-359.84 978.5,-359.84"/>
<text text-anchor="start" x="982.5" y="-365.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node9_239"><a data-target="uplinks-bandwidth" tabindex="0" role="link"><title>uplinks.bandwidth</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-340.59 893.25,-359.84 978.5,-359.84 978.5,-340.59 893.25,-340.59"/>
<text text-anchor="start" x="897.25" y="-346.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">bandwidth</text>
</a>
</g>
<g id="a_node9_240"><a data-target="uplinks-bandwidth" tabindex="0" role="link"><title>uplinks.bandwidth</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-340.59 978.5,-359.84 1045.75,-359.84 1045.75,-340.59 978.5,-340.59"/>
<text text-anchor="start" x="982.5" y="-346.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node9_241"><a data-target="uplinks-bandwidth-down" tabindex="0" role="link"><title>uplinks.bandwidth.down</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-321.34 893.25,-340.59 978.5,-340.59 978.5,-321.34 893.25,-321.34"/>
<text text-anchor="start" x="897.25" y="-328.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">bandwidth.down</text>
</a>
</g>
<g id="a_node9_242"><a data-target="uplinks-bandwidth-down" tabindex="0" role="link"><title>uplinks.bandwidth.down</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-321.34 978.5,-340.59 1045.75,-340.59 1045.75,-321.34 978.5,-321.34"/>
<text text-anchor="start" x="982.5" y="-327.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node9_243"><a data-target="uplinks-bandwidth-up" tabindex="0" role="link"><title>uplinks.bandwidth.up</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-302.09 893.25,-321.34 978.5,-321.34 978.5,-302.09 893.25,-302.09"/>
<text text-anchor="start" x="897.25" y="-308.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">bandwidth.up</text>
</a>
</g>
<g id="a_node9_244"><a data-target="uplinks-bandwidth-up" tabindex="0" role="link"><title>uplinks.bandwidth.up</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-302.09 978.5,-321.34 1045.75,-321.34 1045.75,-302.09 978.5,-302.09"/>
<text text-anchor="start" x="982.5" y="-307.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node9_245"><a data-target="uplinks-contracts" tabindex="0" role="link"><title>uplinks.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-281.34 893.25,-302.09 978.5,-302.09 978.5,-281.34 893.25,-281.34"/>
<text text-anchor="start" x="897.25" y="-287.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">contracts</text>
</a>
</g>
<g id="a_node9_246"><a data-target="uplinks-contracts" tabindex="0" role="link"><title>uplinks.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-281.34 978.5,-302.09 1045.75,-302.09 1045.75,-281.34 978.5,-281.34"/>
<text text-anchor="start" x="982.5" y="-288.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ contracts]</text>
</a>
</g>
<g id="a_node9_247"><a data-target="uplinks-dyndnsname" tabindex="0" role="link"><title>uplinks.dyndnsName</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-262.09 893.25,-281.34 978.5,-281.34 978.5,-262.09 893.25,-262.09"/>
<text text-anchor="start" x="897.25" y="-267.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">dyndnsName</text>
</a>
</g>
<g id="a_node9_248"><a data-target="uplinks-dyndnsname" tabindex="0" role="link"><title>uplinks.dyndnsName</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-262.09 978.5,-281.34 1045.75,-281.34 1045.75,-262.09 978.5,-262.09"/>
<text text-anchor="start" x="982.5" y="-267.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node9_249"><a data-target="uplinks-ipv4" tabindex="0" role="link"><title>uplinks.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-242.84 893.25,-262.09 978.5,-262.09 978.5,-242.84 893.25,-242.84"/>
<text text-anchor="start" x="897.25" y="-248.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv4</text>
</a>
</g>
<g id="a_node9_250"><a data-target="uplinks-ipv4" tabindex="0" role="link"><title>uplinks.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-242.84 978.5,-262.09 1045.75,-262.09 1045.75,-242.84 978.5,-242.84"/>
<text text-anchor="start" x="982.5" y="-248.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node9_251"><a data-target="uplinks-ipv4static" tabindex="0" role="link"><title>uplinks.ipv4Static</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-223.59 893.25,-242.84 978.5,-242.84 978.5,-223.59 893.25,-223.59"/>
<text text-anchor="start" x="897.25" y="-229.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv4Static</text>
</a>
</g>
<g id="a_node9_252"><a data-target="uplinks-ipv4static" tabindex="0" role="link"><title>uplinks.ipv4Static</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-223.59 978.5,-242.84 1045.75,-242.84 1045.75,-223.59 978.5,-223.59"/>
<text text-anchor="start" x="982.5" y="-229.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node9_253"><a data-target="uplinks-ipv6" tabindex="0" role="link"><title>uplinks.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-204.34 893.25,-223.59 978.5,-223.59 978.5,-204.34 893.25,-204.34"/>
<text text-anchor="start" x="897.25" y="-210.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6</text>
</a>
</g>
<g id="a_node9_254"><a data-target="uplinks-ipv6" tabindex="0" role="link"><title>uplinks.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-204.34 978.5,-223.59 1045.75,-223.59 1045.75,-204.34 978.5,-204.34"/>
<text text-anchor="start" x="982.5" y="-210.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node9_255"><a data-target="uplinks-ipv6prefixlength" tabindex="0" role="link"><title>uplinks.ipv6PrefixLength</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-185.09 893.25,-204.34 978.5,-204.34 978.5,-185.09 893.25,-185.09"/>
<text text-anchor="start" x="897.25" y="-190.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6PrefixLength</text>
</a>
</g>
<g id="a_node9_256"><a data-target="uplinks-ipv6prefixlength" tabindex="0" role="link"><title>uplinks.ipv6PrefixLength</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-185.09 978.5,-204.34 1045.75,-204.34 1045.75,-185.09 978.5,-185.09"/>
<text text-anchor="start" x="982.5" y="-190.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node9_257"><a data-target="uplinks-ipv6static" tabindex="0" role="link"><title>uplinks.ipv6Static</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-165.84 893.25,-185.09 978.5,-185.09 978.5,-165.84 893.25,-165.84"/>
<text text-anchor="start" x="897.25" y="-171.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6Static</text>
</a>
</g>
<g id="a_node9_258"><a data-target="uplinks-ipv6static" tabindex="0" role="link"><title>uplinks.ipv6Static</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-165.84 978.5,-185.09 1045.75,-185.09 1045.75,-165.84 978.5,-165.84"/>
<text text-anchor="start" x="982.5" y="-171.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node9_259"><a data-target="uplinks-medium" tabindex="0" role="link"><title>uplinks.medium</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-146.59 893.25,-165.84 978.5,-165.84 978.5,-146.59 893.25,-146.59"/>
<text text-anchor="start" x="897.25" y="-152.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">medium</text>
</a>
</g>
<g id="a_node9_260"><a data-target="uplinks-medium" tabindex="0" role="link"><title>uplinks.medium</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-146.59 978.5,-165.84 1045.75,-165.84 1045.75,-146.59 978.5,-146.59"/>
<text text-anchor="start" x="982.5" y="-152.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node9_261"><a data-target="uplinks-note" tabindex="0" role="link"><title>uplinks.note</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-127.34 893.25,-146.59 978.5,-146.59 978.5,-127.34 893.25,-127.34"/>
<text text-anchor="start" x="897.25" y="-133.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node9_262"><a data-target="uplinks-note" tabindex="0" role="link"><title>uplinks.note</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-127.34 978.5,-146.59 1045.75,-146.59 1045.75,-127.34 978.5,-127.34"/>
<text text-anchor="start" x="982.5" y="-133.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node9_263"><a data-target="uplinks-provider" tabindex="0" role="link"><title>uplinks.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-106.59 893.25,-127.34 978.5,-127.34 978.5,-106.59 893.25,-106.59"/>
<text text-anchor="start" x="897.25" y="-113.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">provider</text>
</a>
</g>
<g id="a_node9_264"><a data-target="uplinks-provider" tabindex="0" role="link"><title>uplinks.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-106.59 978.5,-127.34 1045.75,-127.34 1045.75,-106.59 978.5,-106.59"/>
<text text-anchor="start" x="982.5" y="-113.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ providers</text>
</a>
</g>
</g>
<g id="edge12" class="edge">
<title>sites:e&#45;&gt;uplinks:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M828.25,-387.96C854.43,-387.96 862.82,-388.58 885.66,-388.7"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="885.58,-390.8 891.59,-388.71 885.59,-386.6 885.58,-390.8"/>
</g>
<g id="edge13" class="edge">
<title>uplinks:e&#45;&gt;contracts:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M1045.75,-291.71C1257.7,-291.71 904.99,-758.48 1103.15,-769.88"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1103.03,-771.97 1109.09,-770.04 1103.15,-767.78 1103.03,-771.97"/>
</g>
<g id="edge14" class="edge">
<title>uplinks:e&#45;&gt;providers:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M1045.75,-116.96C1189.49,-116.96 1163.43,-308.06 1301.2,-314.78"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1301.04,-316.88 1307.09,-314.92 1301.14,-312.68 1301.04,-316.88"/>
</g>
</g>
</svg>
</figure>

A click on a section's head leads to its section below, a click on a field to its row in the field table; anywhere else the diagram opens enlarged. On its own: [inventory-schema.svg](site/en/assets/diagrams/inventory-schema.svg).

### Conventions

**Ids.** Entries are keyed by id: lower-case letters, digits and dashes, starting with a letter or digit (`grammi`, `realtox-dus`, `home-private`). A reference field holds such an id and must name an existing entry of the right section.

**Required and optional.** A field is optional unless the table says *required*. Optional fields left out are filled in by the derived view – with the default the table gives, otherwise `null` or `[]` – so a consumer never has to write `or`.

**Unknown fields are errors.** A typo (`critcality`) is reported with the list of the known fields, in the editor right away and in `nix flake check`.

**One direction.** Every relation is stored where it starts (`hosts.runsOn`, `services.dependsOn`, `hosts.contracts`); the reverse (`guests`, `neededBy`, `covers`) is derived.

**Formats.** Strings with a format are checked against it:

| Format | Example | Used by |
| --- | --- | --- |
| IPv4 address | `192.0.2.10` | `interfaces.<name>.ipv4.address`, `dhcpPool` |
| IPv4 prefix (no host bits) | `192.0.2.0/24` | `networks.ipv4` |
| IPv6 prefix | `2001:db8:1::/64` | `networks.ipv6` |
| ULA /48 (in `fd00::/8`) | `fd12:3456:789a::/48` | `sites.ipv6Ula` |
| MAC address, lower case | `52:54:00:12:34:56` | `interfaces.<name>.mac` |
| Link-local | `eui64`, `stable-privacy`, `random` or `fe80::1234` | `interfaces.<name>.linkLocal` |
| SSH public key without comment | `ssh-ed25519 AAAAC3Nz…` | `hosts.sshHostKeys` |
| Date | `2026-10-22` | `contracts.since`, `contracts.renews` |
| Domain name, lower case | `cloud.example.org` | `services.endpoints[].fqdn` |
| Interface name | `eno1`, `eno1.20`, `wlp2s0f0` | keys of `hosts.interfaces` |

**Money** is in whole cents (`899` = 8.99) – no floating point, no rounding.

**What the schema cannot say.** A JSON Schema checks one entry at a time. Everything between entries – references, cycles, addresses inside a prefix, a contract with the right provider – is checked by `inventory.nix` only; each section below lists those rules briefly, [Validation](#validation) has them all.

### owners

Who administers a device – whom to call and what may be changed.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="owners-contact"></span>`contact` | string |  | Who to talk to when this owner's devices are affected. |
| <span id="owners-name"></span>`name` | string | required | Display name. |
| <span id="owners-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |

```json
{
  "owners": {
    "lab": {
      "name": "Example lab",
      "contact": "admin@example.org"
    },
    "club": {
      "name": "Example hackerspace",
      "note": "Root on their hypervisor is root on our VM there."
    }
  }
}
```

Rule beyond the schema: every owner owns at least one host.

### providers

A company or club the lab depends on: an ISP, a hoster, a service bought from outside, the hackerspace.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="providers-contact"></span>`contact` | string |  | How to reach them (support address, phone, ticket system). |
| <span id="providers-name"></span>`name` | string | required | Display name of the company or club. |
| <span id="providers-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="providers-url"></span>`url` | string |  | Website or customer portal. |

```json
{
  "providers": {
    "isp": {
      "name": "Example ISP",
      "url": "https://isp.example"
    },
    "hoster": {
      "name": "Example Hosting",
      "url": "https://hosting.example",
      "contact": "support@hosting.example"
    },
    "club": {
      "name": "Example hackerspace"
    },
    "mailco": {
      "name": "Example Mail"
    }
  }
}
```

Rule beyond the schema: something refers to every provider – a site, a line, a service or a contract.

### contracts

What is paid to a provider. A provider can have several; a host, line or service names the ones it is paid by.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="contracts-cost"></span>`cost` | object |  | What it costs. Leave it out until known - the contract is then listed in pending. |
| <span id="contracts-cost-amount"></span>`cost.amount` | integer ≥ 0 | required | Amount per period in cents (899 = 8.99) - whole numbers only. |
| <span id="contracts-cost-currency"></span>`cost.currency` | one of `EUR` `USD` `CHF` `GBP` | required | Currency of amount. Totals are kept per currency, never converted. |
| <span id="contracts-cost-duemonth"></span>`cost.dueMonth` | integer 1–12 |  | Only with period year, and required there: the month (1-12) the yearly amount is charged in. |
| <span id="contracts-cost-period"></span>`cost.period` | one of `month` `year` `once` | required | How often amount is charged. |
| <span id="contracts-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="contracts-notice"></span>`notice` | string |  | Notice period, as the contract words it. |
| <span id="contracts-product"></span>`product` | string |  | Product or plan name as the provider calls it. |
| <span id="contracts-provider"></span>`provider` | id from [providers](#providers-1) | required | Who the contract is with. |
| <span id="contracts-renews"></span>`renews` | string: a date like 2026-10-22 |  | Next date the contract renews or ends unless cancelled. |
| <span id="contracts-since"></span>`since` | string: a date like 2026-10-22 |  | Start of the contract. |

```json
{
  "contracts": {
    "fiber": {
      "provider": "isp",
      "product": "Fiber 600",
      "cost": {
        "amount": 4995,
        "currency": "EUR",
        "period": "month"
      },
      "since": "2024-05-01",
      "notice": "1 month"
    },
    "vps": {
      "provider": "hoster",
      "product": "VPS M",
      "cost": {
        "amount": 12000,
        "currency": "EUR",
        "period": "year",
        "dueMonth": 3
      },
      "since": "2025-03-01",
      "renews": "2027-03-01"
    },
    "vps-ipv4": {
      "provider": "hoster",
      "product": "Additional IPv4",
      "cost": {
        "amount": 150,
        "currency": "EUR",
        "period": "month"
      }
    },
    "mail": {
      "provider": "mailco",
      "cost": {
        "amount": 3000,
        "currency": "USD",
        "period": "year",
        "dueMonth": 11
      }
    }
  }
}
```

Rules beyond the schema: `cost.dueMonth` exactly with `period` `year`; `renews` not before `since`; a contract named by a host, line or service is with that one's provider (for a host: the provider of its site). A contract without `cost` is listed under `pending`, one nothing names under `gaps`.

### uplinks

An internet line. All fields are optional, so a line can be entered before its details are known.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="uplinks-asn"></span>`asn` | integer ≥ 1 |  | Autonomous system number of the provider's network, without the AS prefix. |
| <span id="uplinks-bandwidth"></span>`bandwidth` | object |  | Booked bandwidth in Mbit/s. |
| <span id="uplinks-bandwidth-down"></span>`bandwidth.down` | integer ≥ 1 | required | Downstream in Mbit/s. |
| <span id="uplinks-bandwidth-up"></span>`bandwidth.up` | integer ≥ 1 | required | Upstream in Mbit/s. |
| <span id="uplinks-contracts"></span>`contracts` | list of id from [contracts](#contracts-1), no duplicates |  | The contracts this is paid for by (a rented VM, its extra IPv4, a line, a plan). |
| <span id="uplinks-dyndnsname"></span>`dyndnsName` | string: a lower-case domain name like home-ip.example.org |  | DNS name kept on the line's current public addresses: A the IPv4, AAAA one address from the delegated prefix. Its parent is a zone of its own at the DNS provider (low minimum TTL), the name its first label. Only for a dynamic line. |
| <span id="uplinks-ipv4"></span>`ipv4` | one of `public` `cgnat` `none` |  | What the line gives for IPv4. |
| <span id="uplinks-ipv4static"></span>`ipv4Static` | boolean |  | Whether the public IPv4 address is fixed. Only meaningful with ipv4 = public. |
| <span id="uplinks-ipv6"></span>`ipv6` | boolean |  | Whether the line has native IPv6. |
| <span id="uplinks-ipv6prefixlength"></span>`ipv6PrefixLength` | integer 1–128 |  | Size of the IPv6 prefix the provider delegates (e.g. 56 for a /56). Only with ipv6. |
| <span id="uplinks-ipv6static"></span>`ipv6Static` | boolean |  | Whether the delegated IPv6 prefix is fixed. Only with ipv6. |
| <span id="uplinks-medium"></span>`medium` | one of `fiber` `dsl` `cable` `lte` `satellite` `datacenter` |  | Kind of line. |
| <span id="uplinks-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="uplinks-provider"></span>`provider` | id from [providers](#providers-1) |  | Internet provider (for a data centre: the hoster). |

```json
{
  "uplinks": {
    "home-fiber": {
      "provider": "isp",
      "contracts": [
        "fiber"
      ],
      "asn": 64496,
      "medium": "fiber",
      "bandwidth": {
        "down": 600,
        "up": 300
      },
      "ipv4": "public",
      "ipv4Static": false,
      "ipv6": true,
      "ipv6PrefixLength": 56,
      "ipv6Static": false
    },
    "home-lte": {
      "medium": "lte",
      "ipv4": "cgnat",
      "note": "Backup line, USB stick on the router."
    },
    "club-line": {
      "medium": "cable",
      "ipv4": "public",
      "ipv4Static": true,
      "ipv6": true
    },
    "dc": {
      "provider": "hoster",
      "asn": 64497,
      "medium": "datacenter",
      "ipv4": "public",
      "ipv4Static": true,
      "ipv6": true
    }
  }
}
```

Rules beyond the schema: `ipv6PrefixLength` and `ipv6Static` only with `ipv6`; every line is used by a site; `contracts` are with the line's `provider`.

### sites

A place where devices stand.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="sites-city"></span>`city` | string | required | City the site is in. |
| <span id="sites-ipv6ula"></span>`ipv6Ula` | string: a ULA /48 like fd12:3456:789a::/48 |  | Unique local IPv6 prefix of the site (RFC 4193, random 40 bits). Only where the lab runs the network; its networks take their /64 by ipv6SubnetId. |
| <span id="sites-kind"></span>`kind` | one of `residential` `hackerspace` `club` `datacenter` | required | Kind of place. club: a club's premises the lab connects to. |
| <span id="sites-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="sites-provider"></span>`provider` | id from [providers](#providers-1) |  | Who runs the place (hoster, club); empty for a home. |
| <span id="sites-uplinks"></span>`uplinks` | list of id from [uplinks](#uplinks-1), no duplicates | required | Internet lines of the site, the primary one first, backups after it. |

```json
{
  "sites": {
    "home": {
      "city": "Exampletown",
      "kind": "residential",
      "uplinks": [
        "home-fiber",
        "home-lte"
      ],
      "ipv6Ula": "fd12:3456:789a::/48"
    },
    "club": {
      "city": "Exampletown",
      "kind": "hackerspace",
      "provider": "club",
      "uplinks": [
        "club-line"
      ]
    },
    "dc": {
      "city": "Exampleburg",
      "kind": "datacenter",
      "provider": "hoster",
      "uplinks": [
        "dc"
      ]
    }
  }
}
```

Rules beyond the schema: at least one uplink, the primary first; something stands at every site. `ipv6Ula` only where the lab runs the network itself – random once (RFC 4193), never changed afterwards.

### networks

A layer-2 network with its IPv4 prefix.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="networks-dhcppool"></span>`dhcpPool` | object |  | Range the DHCP server hands out dynamically; static addresses must lie outside it. |
| <span id="networks-dhcppool-end"></span>`dhcpPool.end` | string: an IPv4 address | required | Last address of the pool. |
| <span id="networks-dhcppool-start"></span>`dhcpPool.start` | string: an IPv4 address | required | First address of the pool. |
| <span id="networks-dhcpserver"></span>`dhcpServer` | id from [hosts](#hosts-2) |  | The host serving DHCP for IPv4 here; it needs an interface in this network. |
| <span id="networks-ipv4"></span>`ipv4` | string: an IPv4 prefix like 192.0.2.0/24 |  | IPv4 prefix. |
| <span id="networks-ipv6"></span>`ipv6` | string: an IPv6 prefix like 2001:db8::/64 |  | IPv6 prefix, when it is fixed (static GUA). A ULA from the site's ipv6Ula is derived, not entered. |
| <span id="networks-ipv6subnetid"></span>`ipv6SubnetId` | integer 0–65535 |  | Subnet id of the network, decimal (192, often the VLAN id): its /64 inside the site's ipv6Ula and inside the prefix the primary uplink delegates. The hex form is derived. |
| <span id="networks-name"></span>`name` | string | required | Display name. |
| <span id="networks-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="networks-site"></span>`site` | id from [sites](#sites-1) | required | Where the network is. |
| <span id="networks-vlan"></span>`vlan` | integer 1–4094 |  | 802.1Q VLAN id. Leave out for an untagged network. |

```json
{
  "networks": {
    "lan": {
      "name": "Home LAN",
      "site": "home",
      "ipv4": "192.0.2.0/24",
      "vlan": 192,
      "ipv6": "2001:db8:1::/64",
      "ipv6SubnetId": 192,
      "dhcpServer": "router",
      "dhcpPool": {
        "start": "192.0.2.100",
        "end": "192.0.2.199"
      }
    },
    "club-v10": {
      "name": "Hackerspace LAN",
      "site": "club",
      "vlan": 10,
      "ipv4": "198.51.100.0/24"
    }
  }
}
```

Rules beyond the schema: the prefix has no host bits; the pool lies inside it, start before end, and needs `ipv4` and `dhcpServer`; the DHCP server is at the site and has an interface in the network; a VLAN id once per site; `ipv6SubnetId` once per site and small enough for the prefix the primary uplink delegates (0–255 for a /56). It is decimal; the derived view adds `ipv6SubnetHex` and the network's ULA `/64`.

### overlays

A network that is not at any site, such as the mesh every peer joins.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="overlays-ipv4"></span>`ipv4` | string: an IPv4 prefix like 100.64.0.0/10 | required | IPv4 range the peers get their addresses from. |
| <span id="overlays-ipv6"></span>`ipv6` | string: an IPv6 prefix like fd12:3456:789a:1::/64 |  | IPv6 range of the overlay, when it has one. |
| <span id="overlays-name"></span>`name` | string | required | Display name. |
| <span id="overlays-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="overlays-software"></span>`software` | string |  | What builds the overlay (NetBird, Tailscale). |

```json
{
  "overlays": {
    "mesh": {
      "name": "Mesh",
      "software": "NetBird",
      "ipv4": "100.64.0.0/22",
      "ipv6": "fd12:3456:789a:1::/64"
    }
  }
}
```

Rules beyond the schema: the IPv4 prefix has no host bits.

### hosts

Every device with an address that matters – managed by this flake or not.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="hosts-availability"></span>`availability` | one of `always-on` `intermittent` | default `"always-on"` | intermittent: being offline is normal (a laptop) and is not an incident. |
| <span id="hosts-contracts"></span>`contracts` | list of id from [contracts](#contracts-1), no duplicates |  | The contracts this is paid for by (a rented VM, its extra IPv4, a line, a plan). |
| <span id="hosts-criticality"></span>`criticality` | one of `core` `service` `lab` | default `"service"` | core: the lab stops working without it; service: a service is down; lab: nothing depends on it. |
| <span id="hosts-description"></span>`description` | string |  | One short line (about 45 characters at most): what the device is for. Shown next to the host name in shell completion; anything longer goes in note. |
| <span id="hosts-dnsgroup"></span>`dnsGroup` | string: a DNS group name like ha-local |  | Only IoT devices: the device's DNS group on gruffi (openwrt/dns-groups.nix, nixlab#105). Its DNS goes through gruffi's second dnsmasq instance to AdGuard Home, and the group's allowlist applies. |
| <span id="hosts-inside"></span>`inside` | id from [hosts](#hosts-2) |  | Physically built into another device, e.g. a PCIe KVM card in its host. |
| <span id="hosts-interfaces"></span>`interfaces` | object: name → object |  | Network interfaces by name (as the OS calls them; for an appliance any label like lan/wan). A VLAN interface (eno1.10) is an entry of its own. |
| <span id="hosts-interfaces-name-connector"></span>`interfaces.<name>.connector` | one of `qsfp-plus` `qsfp28` `rj45` `sfp` `sfp-plus` `sfp28` |  | Only ethernet: the port - rj45 or an SFP/QSFP cage. |
| <span id="hosts-interfaces-name-dhcpv6duid"></span>`interfaces.<name>.dhcpv6Duid` | string: the DUID in lower-case hex, no separators |  | Only where the DHCPv6 client's DUID carries no MAC (type 4, DUID-UUID, as Home Assistant OS sends it): the DUID itself, so the router's reservation finds the host by it. Changes with a reinstall. |
| <span id="hosts-interfaces-name-ipv4"></span>`interfaces.<name>.ipv4` | object |  | IPv4 addressing of this interface in its network. |
| <span id="hosts-interfaces-name-ipv4-address"></span>`interfaces.<name>.ipv4.address` | string: an IPv4 address |  | The address - required for reserved and static. |
| <span id="hosts-interfaces-name-ipv4-mode"></span>`interfaces.<name>.ipv4.mode` | one of `reserved` `static` `dhcp` | required | reserved: fixed DHCP lease by MAC; static: configured on the device; dhcp: dynamic. |
| <span id="hosts-interfaces-name-linklocal"></span>`interfaces.<name>.linkLocal` | string: eui64, stable-privacy, random or an fe80:: address |  | How the IPv6 link-local address is formed: eui64 (computed from mac), stable-privacy (RFC 7217), random - or the fixed fe80:: address itself. |
| <span id="hosts-interfaces-name-mac"></span>`interfaces.<name>.mac` | string: a lower-case MAC address like aa:bb:cc:dd:ee:ff |  | Hardware address, lower case. |
| <span id="hosts-interfaces-name-maclocal"></span>`interfaces.<name>.macLocal` | boolean |  | The mac is locally administered on purpose and expected to stay: a provider's VM NIC, or a device that ships with one. Required for such a mac, wrong for any other. Not for a private (random) Wi-Fi address, which does not belong in here at all. |
| <span id="hosts-interfaces-name-medium"></span>`interfaces.<name>.medium` | one of `ethernet` `wifi` |  | Physical medium. |
| <span id="hosts-interfaces-name-module"></span>`interfaces.<name>.module` | object |  | Only a cage (not rj45): what is plugged into it. |
| <span id="hosts-interfaces-name-module-kind"></span>`interfaces.<name>.module.kind` | one of `dac` `aoc` `sm` `mm` `copper` | required | dac/aoc: a fixed cable; sm/mm: a transceiver for singlemode/multimode fibre; copper: an RJ45 transceiver. |
| <span id="hosts-interfaces-name-module-standard"></span>`interfaces.<name>.module.standard` | one of `1000base-bx` `1000base-lx` `1000base-sx` `1000base-t` `10gbase-bx` `10gbase-er` `10gbase-lr` `10gbase-lrm` `10gbase-sr` `10gbase-t` `2.5gbase-t` `25gbase-lr` `25gbase-sr` |  | Only a transceiver (not dac/aoc): the standard printed on it, e.g. 10gbase-sr. |
| <span id="hosts-interfaces-name-network"></span>`interfaces.<name>.network` | id from [networks](#networks-1) |  | The network this interface is in. |
| <span id="hosts-interfaces-name-note"></span>`interfaces.<name>.note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="hosts-interfaces-name-speed"></span>`interfaces.<name>.speed` | one of `10` `100` `1000` `2500` `5000` `10000` `25000` `40000` `100000` |  | Only ethernet: the most this interface can do, in Mbit/s (2500 = 2.5G) - with what sits in its cage, not what the link partner negotiates. |
| <span id="hosts-interfaces-name-wifistandard"></span>`interfaces.<name>.wifiStandard` | one of `wifi4` `wifi5` `wifi6` `wifi6e` `wifi7` |  | Only wifi: the newest Wi-Fi generation the interface supports. |
| <span id="hosts-kind"></span>`kind` | one of `server` `hypervisor` `vm` `container` `router` `switch` `ap` `pdu` `ups` `kvm` `nas` `workstation` `laptop` `phone` `tablet` `watch` `appliance` | required | What the device is. |
| <span id="hosts-managed"></span>`managed` | boolean | required | Configured by this flake (nixosConfigurations/darwinConfigurations). Must match the flake. |
| <span id="hosts-manages"></span>`manages` | list of id from [hosts](#hosts-2), no duplicates |  | Only kvm: the machines this KVM gives out-of-band access to. |
| <span id="hosts-model"></span>`model` | string |  | Hardware model without the vendor (ThinkCentre M720q), or for a VM the provider's product or plan name. |
| <span id="hosts-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="hosts-osfamily"></span>`osFamily` | one of `nixos` `macos` `ios` `ipados` `watchos` `tvos` `android` `openwrt` `glinet` `haos` `proxmox` `esphome` `wled` `awtrix` `openepaperlink` `vendor` |  | What it runs, without the version. vendor: the manufacturer's firmware. Read from the flake for its configurations - leave it out there. Elsewhere leave it out until known - the host is then listed in pending. |
| <span id="hosts-owner"></span>`owner` | id from [owners](#owners-1) | required | Who administers the device. |
| <span id="hosts-power"></span>`power` | id from [hosts](#hosts-2) |  | Where the power comes from: a PDU/UPS, a PoE switch, or the host a card sits in. |
| <span id="hosts-productid"></span>`productId` | string |  | The vendor's product id for drivers and firmware: Lenovo machine type (10T7...), Apple model identifier (Mac16,10). Not for vm/container. |
| <span id="hosts-runson"></span>`runsOn` | id from [hosts](#hosts-2) |  | Only vm/container: the machine it runs on. Optional - a rented VM's host is not in the inventory. |
| <span id="hosts-serial"></span>`serial` | string |  | Serial number. Unique lab-wide. Not for vm/container. |
| <span id="hosts-site"></span>`site` | id from [sites](#sites-1) |  | Where the device is. Optional for entries with runsOn or inside - they inherit it. |
| <span id="hosts-sshhostkeys"></span>`sshHostKeys` | list of string: an OpenSSH public key "<type> <base64>" without comment, no duplicates |  | The device's SSH host public keys (/etc/ssh/ssh_host_*_key.pub without the comment). Feeds known_hosts. |
| <span id="hosts-unlock"></span>`unlock` | object |  | Disk unlock after a reboot. Leave it out for an unencrypted disk. |
| <span id="hosts-unlock-fallback"></span>`unlock.fallback` | one of `remote-ssh` `console` |  | How a human unlocks when the methods fail: over SSH (initrd, FileVault) or at the console/KVM. |
| <span id="hosts-unlock-methods"></span>`unlock.methods` | list of one of `tpm` `nbde`, no duplicates | required | Automatic unlock methods. Empty when only a human can unlock. |
| <span id="hosts-unlock-tang"></span>`unlock.tang` | list of id from [hosts](#hosts-2), no duplicates |  | Tang servers for nbde; any one of them is enough. |
| <span id="hosts-unlock-threshold"></span>`unlock.threshold` | integer ≥ 1 | default `1` | How many of the methods must succeed (Clevis sss threshold). Defaults to 1. |
| <span id="hosts-vendor"></span>`vendor` | string |  | Hardware manufacturer (Lenovo, Apple, GL.iNet). Not for vm/container. |
| <span id="hosts-web"></span>`web` | object |  | Only unmanaged devices: their own web interface against the web baseline (nixlab#372). Optional; the NixOS hosts follow modules/web-baseline.nix. |
| <span id="hosts-web-gap"></span>`web.gap` | string |  | What does not meet the web baseline (headers, certificate, plain HTTP) and why it is accepted. Required for plain. |
| <span id="hosts-web-http"></span>`web.http` | one of `redirect` `plain` `none` | default `"none"` | redirect: port 80 only redirects to https (probed from ursalia, modules/public-probes-targets.nix); plain: pages over plain HTTP, on 80 or a port of its own - an accepted gap; none (the default, also without a web entry): no web interface answers. |

```json
{
  "hosts": {
    "router": {
      "kind": "router",
      "osFamily": "openwrt",
      "vendor": "Example Networks",
      "model": "R1",
      "site": "home",
      "owner": "lab",
      "managed": false,
      "criticality": "core",
      "interfaces": {
        "lan": {
          "network": "lan",
          "ipv4": {
            "mode": "static",
            "address": "192.0.2.1"
          }
        }
      }
    },
    "nas": {
      "kind": "nas",
      "vendor": "Example Corp",
      "model": "NAS 4",
      "productId": "EX-1000",
      "serial": "NAS0001",
      "site": "home",
      "owner": "lab",
      "managed": true,
      "unlock": {
        "methods": [
          "tpm"
        ],
        "fallback": "console"
      },
      "sshHostKeys": [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINasNasNasNasNasNasNasNasNasNasNasNasNas"
      ],
      "interfaces": {
        "eno1": {
          "mac": "52:54:00:12:34:56",
          "macLocal": true,
          "medium": "ethernet",
          "speed": 10000,
          "connector": "sfp-plus",
          "module": {
            "kind": "mm",
            "standard": "10gbase-sr"
          },
          "linkLocal": "eui64",
          "network": "lan",
          "ipv4": {
            "mode": "reserved",
            "address": "192.0.2.10"
          }
        }
      }
    },
    "kvm": {
      "kind": "kvm",
      "osFamily": "vendor",
      "inside": "nas",
      "power": "nas",
      "manages": [
        "nas"
      ],
      "owner": "lab",
      "managed": false,
      "criticality": "lab"
    },
    "laptop": {
      "kind": "laptop",
      "vendor": "Example Corp",
      "model": "Book 14",
      "site": "home",
      "owner": "lab",
      "managed": true,
      "criticality": "lab",
      "availability": "intermittent",
      "unlock": {
        "methods": [],
        "fallback": "console"
      },
      "interfaces": {
        "wlan0": {
          "mac": "aa:bb:cc:dd:ee:02",
          "macLocal": true,
          "medium": "wifi",
          "wifiStandard": "wifi6",
          "linkLocal": "stable-privacy",
          "network": "lan",
          "ipv4": {
            "mode": "dhcp"
          }
        }
      }
    },
    "pve": {
      "kind": "hypervisor",
      "osFamily": "proxmox",
      "site": "club",
      "owner": "club",
      "managed": false,
      "interfaces": {
        "vmbr0": {
          "network": "club-v10",
          "ipv4": {
            "mode": "static",
            "address": "198.51.100.2"
          }
        }
      }
    },
    "club-vm": {
      "kind": "vm",
      "model": "Proxmox VM",
      "runsOn": "pve",
      "owner": "lab",
      "managed": true,
      "unlock": {
        "methods": [
          "nbde"
        ],
        "tang": [
          "nas"
        ],
        "fallback": "remote-ssh"
      },
      "interfaces": {
        "ens18": {
          "mac": "bc:24:11:aa:bb:cc",
          "medium": "ethernet",
          "network": "club-v10",
          "ipv4": {
            "mode": "dhcp"
          }
        }
      }
    },
    "vps": {
      "kind": "vm",
      "model": "VPS M",
      "site": "dc",
      "owner": "lab",
      "managed": true,
      "criticality": "core",
      "contracts": [
        "vps",
        "vps-ipv4"
      ],
      "sshHostKeys": [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVps"
      ]
    }
  }
}
```

Rules beyond the schema (the most important ones – [Validation](#validation) has all):

- `site` is required unless it can be inherited along `runsOn` or `inside`, and an explicit one matches the inherited one.
- `runsOn` only for `vm`/`container`, on an allowed kind; `manages` only for `kvm`; `vendor`/`productId`/`serial` not on a `vm`/`container`.
- `runsOn`, `inside` and `power` free of cycles; every host with `nbde` reaches a Tang server that comes up without a human.
- `managed` matches `flake.nix` in both directions.
- Addresses: inside the network's prefix, by mode (`reserved` needs `mac` and a DHCP server, `static` outside the pool), each once per network; MACs and host keys once lab-wide.

### services

What the hosts run, and what is bought from outside.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="services-backup"></span>`backup` | list of object, no duplicates |  | How its data is backed up. Only for stateful. |
| <span id="services-backup-interval"></span>`backup[].interval` | one of `hourly` `daily` `weekly` `monthly` |  | How often it runs. |
| <span id="services-backup-keep"></span>`backup[].keep` | object |  | Which versions are kept - at the target, or on the machine without to. Left out: unknown. |
| <span id="services-backup-keep-all"></span>`backup[].keep.all` | boolean |  | Only true, and only alone: every version is kept, nothing is ever pruned. |
| <span id="services-backup-keep-daily"></span>`backup[].keep.daily` | integer ≥ 1 |  | One per day for the last n days. |
| <span id="services-backup-keep-last"></span>`backup[].keep.last` | integer ≥ 1 |  | The newest n versions. |
| <span id="services-backup-keep-monthly"></span>`backup[].keep.monthly` | integer ≥ 1 |  | One per month for the last n months. |
| <span id="services-backup-keep-weekly"></span>`backup[].keep.weekly` | integer ≥ 1 |  | One per week for the last n weeks. |
| <span id="services-backup-method"></span>`backup[].method` | one of `restic` `arq` `btrbk` `pgdump` `provider-snapshot` `ha-backup` | required | restic/arq copy to another service (to); btrbk, pgdump and provider-snapshot stay on the same machine or provider; ha-backup (Home Assistant's own backup) stays on the machine without to, or goes to an upload target with to. |
| <span id="services-backup-note"></span>`backup[].note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="services-backup-to"></span>`backup[].to` | id from [services](#services-1) |  | The service the copy goes to - required with restic/arq, optional with ha-backup. |
| <span id="services-contracts"></span>`contracts` | list of id from [contracts](#contracts-1), no duplicates |  | The contracts this is paid for by (a rented VM, its extra IPv4, a line, a plan). |
| <span id="services-criticality"></span>`criticality` | one of `core` `service` `lab` | default `"service"` | core: the lab stops working without it; service: a service is down; lab: nothing depends on it. |
| <span id="services-data"></span>`data` | one of `stateful` `stateless` | required | stateful: it keeps data that is lost with it; stateless: it can be rebuilt from the repository. |
| <span id="services-dependson"></span>`dependsOn` | list of id from [services](#services-1), no duplicates |  | Services it cannot work without. |
| <span id="services-endpoints"></span>`endpoints` | list of object, no duplicates |  | How the service is reached. |
| <span id="services-endpoints-exposure"></span>`endpoints[].exposure` | one of `public` `proxy` `mesh` `lan` `loopback` | required | public: open on the internet from its own host; proxy: through a reverse proxy (name it in via); mesh: only inside the overlay network; lan: only in a local network; loopback: only on the host itself. |
| <span id="services-endpoints-fqdn"></span>`endpoints[].fqdn` | string: a lower-case domain name like cloud.example.org | required | Name it is reached by. |
| <span id="services-endpoints-note"></span>`endpoints[].note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="services-endpoints-port"></span>`endpoints[].port` | integer 1–65535 |  | Port, when it is not the protocol's default. |
| <span id="services-endpoints-via"></span>`endpoints[].via` | id from [services](#services-1) |  | The service it is reached through - the reverse proxy for exposure proxy (required there). Counts as a dependency. |
| <span id="services-hosts"></span>`hosts` | list of id from [hosts](#hosts-2), no duplicates |  | The machines it runs on. Exactly one of hosts and provider. |
| <span id="services-name"></span>`name` | string | required | Display name. |
| <span id="services-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="services-package"></span>`package` | string |  | Only on managed hosts: option path of the package in the host's configuration (services.paperless.package) - version, license and language are read from there. |
| <span id="services-provider"></span>`provider` | id from [providers](#providers-1) |  | For a service bought from outside: who runs it. Exactly one of hosts and provider. |
| <span id="services-software"></span>`software` | string |  | The software it is (Paperless-ngx, Garage) - the version comes from package or version. |
| <span id="services-uses"></span>`uses` | list of id from [services](#services-1), no duplicates |  | Services it works without, but degraded (new logins fail, one feature is missing). |
| <span id="services-version"></span>`version` | string |  | Version, by hand - only where there is no package to read it from. |

```json
{
  "services": {
    "login": {
      "name": "Login",
      "software": "Example IdP",
      "hosts": [
        "vps"
      ],
      "package": "services.example-idp.package",
      "criticality": "core",
      "endpoints": [
        {
          "fqdn": "auth.example.org",
          "exposure": "public"
        }
      ],
      "uses": [
        "mail"
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "restic",
          "to": "storage",
          "note": "Bucket vps-backups."
        }
      ]
    },
    "proxy": {
      "name": "Reverse proxy",
      "hosts": [
        "vps"
      ],
      "criticality": "core",
      "endpoints": [
        {
          "fqdn": "proxy.example.org",
          "exposure": "public"
        }
      ],
      "data": "stateless"
    },
    "storage": {
      "name": "S3 storage",
      "software": "Example S3",
      "hosts": [
        "nas"
      ],
      "endpoints": [
        {
          "fqdn": "s3.example.org",
          "exposure": "lan",
          "port": 3900
        },
        {
          "fqdn": "s3-console.example.org",
          "exposure": "proxy",
          "via": "proxy"
        }
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "btrbk",
          "note": "Hourly snapshots on the same disk."
        }
      ]
    },
    "docs": {
      "name": "Documents",
      "hosts": [
        "club-vm"
      ],
      "dependsOn": [
        "login"
      ],
      "endpoints": [
        {
          "fqdn": "docs.example.org",
          "exposure": "proxy",
          "via": "proxy"
        }
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "pgdump"
        },
        {
          "method": "restic",
          "to": "storage"
        }
      ]
    },
    "route": {
      "name": "Route into the hackerspace",
      "software": "Overlay routing peer",
      "hosts": [
        "club-vm"
      ],
      "data": "stateless"
    },
    "mail": {
      "name": "Mail",
      "provider": "mailco",
      "contracts": [
        "mail"
      ],
      "data": "stateful"
    }
  }
}
```

Rules beyond the schema: exactly one of `hosts` and `provider`; `package` only on managed hosts and not together with `version`; no `core`/`service` service on an `intermittent` host; no hard dependency (`dependsOn`, `via`) on a less critical service, and none in a cycle; `via` required with `exposure` `proxy`; every `fqdn` once; `backup` only for `stateful`, `to` exactly with `restic`/`arq`. A `stateful` service whose backups all stay on its own hosts – `storage` above – is listed under `gaps`.

### A complete example

A valid inventory with every section – the source of the examples above, `examples/inventory.json` of the input. Copy it as a start; `"$schema": "./inventory.schema.json"` at the top gives the editor its completion.

```json
{
  "owners": {
    "lab": {
      "name": "Example lab",
      "contact": "admin@example.org"
    },
    "club": {
      "name": "Example hackerspace",
      "note": "Root on their hypervisor is root on our VM there."
    }
  },
  "providers": {
    "isp": {
      "name": "Example ISP",
      "url": "https://isp.example"
    },
    "hoster": {
      "name": "Example Hosting",
      "url": "https://hosting.example",
      "contact": "support@hosting.example"
    },
    "club": {
      "name": "Example hackerspace"
    },
    "mailco": {
      "name": "Example Mail"
    }
  },
  "contracts": {
    "fiber": {
      "provider": "isp",
      "product": "Fiber 600",
      "cost": {
        "amount": 4995,
        "currency": "EUR",
        "period": "month"
      },
      "since": "2024-05-01",
      "notice": "1 month"
    },
    "vps": {
      "provider": "hoster",
      "product": "VPS M",
      "cost": {
        "amount": 12000,
        "currency": "EUR",
        "period": "year",
        "dueMonth": 3
      },
      "since": "2025-03-01",
      "renews": "2027-03-01"
    },
    "vps-ipv4": {
      "provider": "hoster",
      "product": "Additional IPv4",
      "cost": {
        "amount": 150,
        "currency": "EUR",
        "period": "month"
      }
    },
    "mail": {
      "provider": "mailco",
      "cost": {
        "amount": 3000,
        "currency": "USD",
        "period": "year",
        "dueMonth": 11
      }
    }
  },
  "uplinks": {
    "home-fiber": {
      "provider": "isp",
      "contracts": [
        "fiber"
      ],
      "asn": 64496,
      "medium": "fiber",
      "bandwidth": {
        "down": 600,
        "up": 300
      },
      "ipv4": "public",
      "ipv4Static": false,
      "ipv6": true,
      "ipv6PrefixLength": 56,
      "ipv6Static": false
    },
    "home-lte": {
      "medium": "lte",
      "ipv4": "cgnat",
      "note": "Backup line, USB stick on the router."
    },
    "club-line": {
      "medium": "cable",
      "ipv4": "public",
      "ipv4Static": true,
      "ipv6": true
    },
    "dc": {
      "provider": "hoster",
      "asn": 64497,
      "medium": "datacenter",
      "ipv4": "public",
      "ipv4Static": true,
      "ipv6": true
    }
  },
  "sites": {
    "home": {
      "city": "Exampletown",
      "kind": "residential",
      "uplinks": [
        "home-fiber",
        "home-lte"
      ],
      "ipv6Ula": "fd12:3456:789a::/48"
    },
    "club": {
      "city": "Exampletown",
      "kind": "hackerspace",
      "provider": "club",
      "uplinks": [
        "club-line"
      ]
    },
    "dc": {
      "city": "Exampleburg",
      "kind": "datacenter",
      "provider": "hoster",
      "uplinks": [
        "dc"
      ]
    }
  },
  "networks": {
    "lan": {
      "name": "Home LAN",
      "site": "home",
      "ipv4": "192.0.2.0/24",
      "vlan": 192,
      "ipv6": "2001:db8:1::/64",
      "ipv6SubnetId": 192,
      "dhcpServer": "router",
      "dhcpPool": {
        "start": "192.0.2.100",
        "end": "192.0.2.199"
      }
    },
    "club-v10": {
      "name": "Hackerspace LAN",
      "site": "club",
      "vlan": 10,
      "ipv4": "198.51.100.0/24"
    }
  },
  "overlays": {
    "mesh": {
      "name": "Mesh",
      "software": "NetBird",
      "ipv4": "100.64.0.0/22",
      "ipv6": "fd12:3456:789a:1::/64"
    }
  },
  "hosts": {
    "router": {
      "kind": "router",
      "osFamily": "openwrt",
      "vendor": "Example Networks",
      "model": "R1",
      "site": "home",
      "owner": "lab",
      "managed": false,
      "criticality": "core",
      "interfaces": {
        "lan": {
          "network": "lan",
          "ipv4": {
            "mode": "static",
            "address": "192.0.2.1"
          }
        }
      }
    },
    "nas": {
      "kind": "nas",
      "vendor": "Example Corp",
      "model": "NAS 4",
      "productId": "EX-1000",
      "serial": "NAS0001",
      "site": "home",
      "owner": "lab",
      "managed": true,
      "unlock": {
        "methods": [
          "tpm"
        ],
        "fallback": "console"
      },
      "sshHostKeys": [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINasNasNasNasNasNasNasNasNasNasNasNasNas"
      ],
      "interfaces": {
        "eno1": {
          "mac": "52:54:00:12:34:56",
          "macLocal": true,
          "medium": "ethernet",
          "speed": 10000,
          "connector": "sfp-plus",
          "module": {
            "kind": "mm",
            "standard": "10gbase-sr"
          },
          "linkLocal": "eui64",
          "network": "lan",
          "ipv4": {
            "mode": "reserved",
            "address": "192.0.2.10"
          }
        }
      }
    },
    "kvm": {
      "kind": "kvm",
      "osFamily": "vendor",
      "inside": "nas",
      "power": "nas",
      "manages": [
        "nas"
      ],
      "owner": "lab",
      "managed": false,
      "criticality": "lab"
    },
    "laptop": {
      "kind": "laptop",
      "vendor": "Example Corp",
      "model": "Book 14",
      "site": "home",
      "owner": "lab",
      "managed": true,
      "criticality": "lab",
      "availability": "intermittent",
      "unlock": {
        "methods": [],
        "fallback": "console"
      },
      "interfaces": {
        "wlan0": {
          "mac": "aa:bb:cc:dd:ee:02",
          "macLocal": true,
          "medium": "wifi",
          "wifiStandard": "wifi6",
          "linkLocal": "stable-privacy",
          "network": "lan",
          "ipv4": {
            "mode": "dhcp"
          }
        }
      }
    },
    "pve": {
      "kind": "hypervisor",
      "osFamily": "proxmox",
      "site": "club",
      "owner": "club",
      "managed": false,
      "interfaces": {
        "vmbr0": {
          "network": "club-v10",
          "ipv4": {
            "mode": "static",
            "address": "198.51.100.2"
          }
        }
      }
    },
    "club-vm": {
      "kind": "vm",
      "model": "Proxmox VM",
      "runsOn": "pve",
      "owner": "lab",
      "managed": true,
      "unlock": {
        "methods": [
          "nbde"
        ],
        "tang": [
          "nas"
        ],
        "fallback": "remote-ssh"
      },
      "interfaces": {
        "ens18": {
          "mac": "bc:24:11:aa:bb:cc",
          "medium": "ethernet",
          "network": "club-v10",
          "ipv4": {
            "mode": "dhcp"
          }
        }
      }
    },
    "vps": {
      "kind": "vm",
      "model": "VPS M",
      "site": "dc",
      "owner": "lab",
      "managed": true,
      "criticality": "core",
      "contracts": [
        "vps",
        "vps-ipv4"
      ],
      "sshHostKeys": [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVps"
      ]
    }
  },
  "services": {
    "login": {
      "name": "Login",
      "software": "Example IdP",
      "hosts": [
        "vps"
      ],
      "package": "services.example-idp.package",
      "criticality": "core",
      "endpoints": [
        {
          "fqdn": "auth.example.org",
          "exposure": "public"
        }
      ],
      "uses": [
        "mail"
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "restic",
          "to": "storage",
          "note": "Bucket vps-backups."
        }
      ]
    },
    "proxy": {
      "name": "Reverse proxy",
      "hosts": [
        "vps"
      ],
      "criticality": "core",
      "endpoints": [
        {
          "fqdn": "proxy.example.org",
          "exposure": "public"
        }
      ],
      "data": "stateless"
    },
    "storage": {
      "name": "S3 storage",
      "software": "Example S3",
      "hosts": [
        "nas"
      ],
      "endpoints": [
        {
          "fqdn": "s3.example.org",
          "exposure": "lan",
          "port": 3900
        },
        {
          "fqdn": "s3-console.example.org",
          "exposure": "proxy",
          "via": "proxy"
        }
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "btrbk",
          "note": "Hourly snapshots on the same disk."
        }
      ]
    },
    "docs": {
      "name": "Documents",
      "hosts": [
        "club-vm"
      ],
      "dependsOn": [
        "login"
      ],
      "endpoints": [
        {
          "fqdn": "docs.example.org",
          "exposure": "proxy",
          "via": "proxy"
        }
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "pgdump"
        },
        {
          "method": "restic",
          "to": "storage"
        }
      ]
    },
    "route": {
      "name": "Route into the hackerspace",
      "software": "Overlay routing peer",
      "hosts": [
        "club-vm"
      ],
      "data": "stateless"
    },
    "mail": {
      "name": "Mail",
      "provider": "mailco",
      "contracts": [
        "mail"
      ],
      "data": "stateful"
    }
  }
}
```

What `just inventory` derives from it, for instance: `hosts.club-vm.site` is `club` (inherited from `pve`); `services.docs.upstreamHosts` is `club-vm`, `pve`, `vps`; `providers.hoster.affects` is `docs`, `login`, `proxy`; `costs.monthly` is `{"EUR": 6145, "USD": 250}`, and November carries the 30.00 USD of the mail contract in `costs.byMonth`.

### In the editor

`inventory.json` starts with `"$schema": "./inventory.schema.json"`. Editors that read JSON Schema (VS Code, Zed, IntelliJ, Neovim with a JSON language server) then offer the fields as completion, show the descriptions of the tables above on hover, and underline wrong types, unknown fields and malformed values while typing. References and every rule between entries are only checked by `nix flake check` (or `just inventory-test`).

After changing the format (a new input tag or `lib/inventory-lab.nix`): `just inventory-schema` and `just inventory-diagram`, and a test case in the input or in `tests/inventory-lab.nix`. The checks fail until all of it is in step.

## Lab map

Every machine and every service of the [inventory](#inventory), by site: at the top each site's line with its networks, below it the hosts with the services they run, at the bottom the services bought in, by provider. A click on a service or a host draws what it depends on, what it uses, where it is backed up to and what it is reached through, and shows its entry next to the map; the names there can be clicked again. On the right of a service, one tag per endpoint tells how it is reached: `pub` public, `prox` through a proxy, `mesh` mesh only, `lan` LAN only; a click on one selects the service with that endpoint. A click on an empty spot of the map enlarges it.

<figure class="nx-labmap" data-default="mail">
<div class="stats"><div><b>7</b><span>hosts</span></div><div><b>4</b><span>managed by the flake</span></div><div><b>5</b><span>services run here</span></div><div><b>1</b><span>bought in</span></div><div><b>3</b><span>sites</span></div><div><b>4</b><span>providers</span></div></div>
<div class="nx-lm-layout">
<div class="nx-lm-map"><svg class="nx-lm-edges" aria-hidden="true"></svg>
<div class="nx-lm-sites">
<section class="site" style="flex: 1 1 200px"><div class="site-head"><div class="row"><span class="site-code">dc</span><span class="site-city">Exampleburg · data centre · Example Hosting</span></div><div class="uplink">Example Hosting · AS64497 · DC uplink · IPv4 static · IPv6</div></div><div class="hosts one"><div class="host" data-hostcard="vps" tabindex="0" role="button" aria-label="Host vps"><div class="host-top"><span class="host-name">vps</span></div><div class="host-kind">VM · VPS M</div><div class="pills"><span class="pill core">core</span><span class="pill managed">flake</span></div><div class="chips"><span class="svc stateful c-core" data-svc="login" data-host="vps"><button type="button" class="nm" title="Example IdP">Login</button><span class="x"><button type="button" class="tg" data-ep="0" title="auth.example.org · public">pub</button></span></span><span class="svc c-core" data-svc="proxy" data-host="vps"><button type="button" class="nm" title="Reverse proxy">Reverse proxy</button><span class="x"><button type="button" class="tg" data-ep="0" title="proxy.example.org · public">pub</button></span></span></div></div></div></section>
<section class="site" style="flex: 1 1 200px"><div class="site-head"><div class="row"><span class="site-code">club</span><span class="site-city">Exampletown · hackerspace · Example hackerspace</span></div><div class="uplink">None · cable · IPv4 static · IPv6</div><div class="nets"><span class="net" title="Hackerspace LAN">198.51.100.0/24 · VLAN 10</span></div></div><div class="hosts one"><div class="host" data-hostcard="pve" tabindex="0" role="button" aria-label="Host pve"><div class="host-top"><span class="host-name">pve</span><span class=ip>198.51.100.2</span></div><div class="host-kind">hypervisor</div><div class="pills"><span class="pill ext">owned by Example hackerspace</span></div><div class="guest"><div class="host" data-hostcard="club-vm" tabindex="0" role="button" aria-label="Host club-vm"><div class="host-top"><span class="host-name">club-vm</span></div><div class="host-kind">VM · Proxmox VM</div><div class="pills"><span class="pill managed">flake</span></div><div class="chips"><span class="svc stateful" data-svc="docs" data-host="club-vm"><button type="button" class="nm" title="Documents">Documents</button><span class="x"><button type="button" class="tg" data-ep="0" title="docs.example.org · through a proxy">prox</button></span></span><span class="svc" data-svc="route" data-host="club-vm"><button type="button" class="nm" title="Overlay routing peer">Route into the hackerspace</button></span></div></div></div></div></div></section>
<section class="site" style="flex: 3 1 600px"><div class="site-head"><div class="row"><span class="site-code">home</span><span class="site-city">Exampletown · home</span></div><div class="uplink">Example ISP · AS64496 · fibre · ↓600 ↑300 Mbit/s · IPv4 dynamic · IPv6 /56 dyn.<br>None · LTE · IPv4 dynamic</div><div class="nets"><span class="net" title="Home LAN">192.0.2.0/24 · VLAN 192 · DHCP router</span></div></div><div class="hosts"><div class="host" data-hostcard="router" tabindex="0" role="button" aria-label="Host router"><div class="host-top"><span class="host-name">router</span><span class=ip>192.0.2.1</span></div><div class="host-kind">router · Example Networks R1</div><div class="pills"><span class="pill core">core</span></div></div><div class="host" data-hostcard="laptop" tabindex="0" role="button" aria-label="Host laptop"><div class="host-top"><span class="host-name">laptop</span></div><div class="host-kind">laptop · Example Corp Book 14</div><div class="pills"><span class="pill lab">lab</span><span class="pill managed">flake</span><span class="pill ext">intermittent</span></div></div><div class="host" data-hostcard="nas" tabindex="0" role="button" aria-label="Host nas"><div class="host-top"><span class="host-name">nas</span><span class=ip>192.0.2.10</span></div><div class="host-kind">NAS · Example Corp NAS 4</div><div class="pills"><span class="pill managed">flake</span></div><div class="chips"><span class="svc stateful" data-svc="storage" data-host="nas"><button type="button" class="nm" title="Example S3">S3 storage</button><span class="x"><button type="button" class="tg" data-ep="0" title="s3.example.org:3900 · LAN only">lan</button><button type="button" class="tg" data-ep="1" title="s3-console.example.org · through a proxy">prox</button></span></span></div><div class="guest"><div class="host" data-hostcard="kvm" tabindex="0" role="button" aria-label="Host kvm"><div class="host-top"><span class="host-name">kvm</span></div><div class="host-kind">KVM</div><div class="pills"><span class="pill lab">lab</span></div></div></div></div></div></section>
<section class="site" style="flex: 1 1 100%"><div class="site-head"><div class="row"><span class="site-code">External</span><span class="site-city">services bought in or hosted elsewhere</span></div></div><div class="ext-groups"><div class="prov"><div class="prov-name">Example Mail</div><div class="chips"><span class="svc stateful" data-svc="mail"><button type="button" class="nm" title="Mail">Mail</button></span></div><div class="contract">30 USD/year</div></div></div></section>
</div></div>
<div class="nx-lm-aside"><div class="box nx-lm-detail"><div class="box-title">Selection</div><p class="hint">Click a service or a host to see its dependencies and details.</p></div><div class="box legend-box"><div class="box-title">Legend</div><div class="legend"><div><svg width="34" height="8" aria-hidden="true"><path d="M1 4H33" class="e-dep"/></svg>depends on</div><div><svg width="34" height="8" aria-hidden="true"><path d="M1 4H33" class="e-use"/></svg>uses (optional)</div><div><svg width="34" height="8" aria-hidden="true"><path d="M1 4H33" class="e-bak"/></svg>backed up to</div><div><svg width="34" height="8" aria-hidden="true"><path d="M1 4H33" class="e-via"/></svg>reached through</div><div><span class="svc stateful demo"><span class="nm">service</span></span> holds data <span class="svc demo"><span class="nm">service</span></span> stateless</div><div class="abbr"><span class="tg">pub</span> public · <span class="tg">prox</span> through a proxy · <span class="tg">mesh</span> mesh only · <span class="tg">lan</span> LAN only</div><div><span class="pill core">core</span><span class="pill service">service</span><span class="pill">lab</span><span class="pill managed">flake</span> criticality, managed by the flake</div></div><label class="toggle"><input type="checkbox" class="nx-lm-all"> Show every relation</label><button type="button" class="nx-lm-zoom">Enlarge</button></div></div>
</div>
</figure>

The map is generated from `inventory.json` on every docs build (`lab-map` of [nixos-homelab-inventory](https://github.com/tioan/nixos-homelab-inventory)), so it cannot go stale. SSH host keys, serials and MAC addresses are not in it. The PDF shows sites, hosts and services without the lines.

## Services

Services are named by function, not by product. There are three kinds of reachability: public directly, public behind the NetBird reverse proxy with SSO, or mesh only.

| Name (`.homelab.example`) | App | Host | Reachable |
| --- | --- | --- | --- |
| `auth` | Pocket ID | zummi | public (nginx) |
| `mesh` | NetBird management/dashboard | grammi | public (Traefik terminates TLS) |
| `s3.aldrin` | Garage S3 API | aldrin | public (nginx) |
| `cloud` | OpenCloud | aldrin | public (nginx), login via Pocket ID; not behind the reverse proxy, its SSO would stop the sync clients |
| `short.homelab.example` | URL shortener (Chhoto URL) | aldrin | public (nginx), codes without login, management at `/admin/manage/` via Pocket ID |
| `rezepte` | Mealie | grammi | reverse proxy + SSO |
| `grist` | Grist | grammi | reverse proxy + SSO |
| `logs` | logchef | grammi | reverse proxy + SSO |
| `metrics` | Grafana | grammi | reverse proxy + SSO |
| `dash` | Grafana, public dashboards only | grammi | reverse proxy without login, Traefik passes only the public-dashboard paths ([why](#grafana-public-dashboards-through-dash)) |
| `victoriametrics` / `victorialogs` | VictoriaMetrics / VictoriaLogs UI | grammi | reverse proxy + SSO |
| `alertmanager` / `alerts` | Alertmanager UI (alerts, silences) | grammi | reverse proxy + SSO, `homelab_admins` only ([Alerting](#alerting)) |
| `garage-ui` | garage-ui | aldrin | mesh only |
| `dokumente` | Paperless + paperless-gpt (`/paperless-gpt/`) | ursalia | in the mesh directly; from outside, through the reverse proxy, share links without login and the app via SSO ([why](#paperless-from-outside-share-links-public-and-the-app-sso)) |
| `ollama` | Ollama (behind Caddy) | zorlock | mesh only |
| `healthlog` | [HealthLog](https://github.com/MBombeck/HealthLog) ([`0497d60`](https://github.com/MBombeck/HealthLog/tree/0497d60a893784e709899cdb6fbdf155ef29e3e3) by Marc Bombeck) | ursalia | mesh only (the iOS app needs NetBird too), login via Pocket ID only (group `healthlog_users`); its own encrypted off-host copies in Garage on aldrin (bucket `healthlog-backups`, 30 days) |
| `bambuddy` | [Bambuddy](https://github.com/maziggy/bambuddy) ([`98ecaf5`](https://github.com/maziggy/bambuddy/tree/98ecaf5020e3a20a5de49859b8ad5a754d5ad85c) by MartinNYHC) | ursalia | through the reverse proxy with SSO (groups `bambuddy_user` / `bambuddy_admin`), then Bambuddy's own login via Pocket ID; printers by IP in LAN mode; virtual printer for Bambu Studio on ursalia's LAN address (ports in the home LAN only, from outside via the NetBird route into the home LAN) |
| `inv` | [OpenInvento](https://github.com/openinvento/openinvento) (mrtncode), test system from upstream `main` and unreleased branches | ursalia | through the reverse proxy with SSO (groups `inventar_users` / `inventar_admins`), then login via Pocket ID without another prompt; the finder's page of the publicpage module (`/i/…` and `/api/publicpage/scan/…`; the owner's `/api/publicpage/entries/…` stays behind SSO) is public (`openinvento_publicpage` in `reverse-proxy.tf`, on since 2026-11-20; the contact limit counts per worker, so up to 10 messages an hour per IP, openinvento#168); image built locally with `just openinvento-image` |
| `karakeep` | [Karakeep](https://github.com/karakeep-app/karakeep) (bookmarks, smart lists, AI tags) | ursalia | in the mesh directly (app, browser extension, floccus with their API keys); from outside through the reverse proxy: the web UI after SSO (`karakeep_users`), the REST API `/api/v1/` without the proxy's login (API keys); login via Pocket ID only |
| `readeck` | [Readeck](https://codeberg.org/readeck/readeck) (read-later, OPDS) | ursalia | in the mesh directly; from outside through the reverse proxy: the web UI after SSO (`readeck_users` / `readeck_admins`), the apps' paths (`/api/`, `/opds/`, `/bm/`, `/.well-known/`, share links under `/@b/`) without the proxy's login, Readeck checks its own tokens |
| `fotos` | [Immich](https://github.com/immich-app/immich) (photos and videos) | ursalia | in the mesh directly, browser and app, login via Pocket ID only (groups `immich_users` / `immich_admins`); from outside only shared links, through the reverse proxy without login to [Immich Public Proxy](https://github.com/alangrainger/immich-public-proxy) (Alan Grainger) on aldrin, with WAF and CrowdSec there; visitor uploads into shares that allow them |
| `dns` | [AdGuard Home](https://github.com/AdguardTeam/AdGuardHome) | ursalia | DNS for the home LAN (53, DoT/DoQ 853, DoH) and people's devices in the mesh (NetBird nameserver group) ([why](#dns-with-adguard-home)) |
| `adguard` | AdGuard Home, admin UI | ursalia | through the reverse proxy with SSO (`homelab_admins`), then AdGuard's own login ([why](#dns-with-adguard-home)) |
| `intercept` | [ph-intercept](https://github.com/m00grin/ph-intercept) (m00grin) | ursalia | through the reverse proxy with SSO (`homelab`); the app drops each query's client before it reaches the browser (`HIDE_CLIENT`), domains stay visible; view only: the app refuses changes (`READ_ONLY`) and nginx passes GET only, so its buttons cannot pause blocking |
| `home` | [Home Assistant](https://www.home-assistant.io/) (Home Assistant OS) | homeassistant (home LAN, NetBird peer) | from outside through Nabu Casa Remote, not through the reverse proxy; MQTT and DNS-01 are the next two rows |
| `mqtt` | Mosquitto (Home Assistant add-on) | Home Assistant (home LAN, NetBird peer) | port 8883, MQTT over TLS: at home straight to HA (home router (Flint 4) answers the name locally), from outside through the reverse proxy as TLS passthrough to the peer, no SSO ([why](#mqtt-from-outside-tls-passthrough-to-home-assistant)) |
| `acme` | dns01proxy (DNS-01 for Home Assistant) | grammi | mesh only, port 8446; HA resolves it through the home router (Flint 4) ([why](#mqtt-from-outside-tls-passthrough-to-home-assistant)) |
| `doku` | This documentation (private version) | aldrin + ursalia | in the mesh admin devices only ([why](#private-docs-admin-devices-home-lan-login)), one A record per host; in the home LAN through a record of the router's own to ursalia, except a deny list; from outside a redirect to the public docs through the reverse proxy, `/login` to `doku-login` |
| `doku-login` | This documentation (private version) from the internet | aldrin | through the reverse proxy with SSO (group `docs-readers`), only with the proxy's secret header |

**Reverse proxy:** Traefik on grammi owns port 443. It terminates `mesh.homelab.example` itself and hands everything else via TCP passthrough with PROXY protocol v2 to `netbird-proxy`, which does TLS and ACME (tls-alpn-01) on its own. Login at the proxy is SSO against Pocket ID, limited to the NetBird groups of the respective app; on `dokumente` the share links (`/share/`) need no login. The proxy reaches every service on grammi through the Traefik entrypoint `apps` (port 8090), which puts the maintenance switch and error pages in front ([maintenance mode](#maintenance-mode)).

**Mesh-only names:** Every name is its own NetBird DNS zone with one A record pointing at the mesh address (192.0.2.x). Public DNS does not know them; the certificate comes via DNS-01 through deSEC.

**Across all Linux hosts:** vmagent ships metrics, Vector ships journald and nginx logs to grammi. CrowdSec reads the nginx/Traefik logs on the public hosts. restic backups go to Garage buckets on aldrin, for Paperless additionally append-only to BorgBase.
**SMB and exit nodes:** Samba for the mesh only (`modules/samba-mesh.nix`) serves the share "Paperless" (paperless' consume directory) on ursalia and "Daten" on tummi. aldrin and zummi are NetBird exit nodes (`modules/netbird-exit-node.nix`).

## Modules

The modules under `modules/` carry the configuration shared by all hosts; every file explains in its header comment why it is the way it is. The public version contains them anonymised under `modules/` – as a reference, not directly importable: some read `hosts/<host>/*.yaml` and assume sops-nix. Several have options of their own.

| Module | Purpose | Options / notes |
| --- | --- | --- |
| [agent-read.nix](modules/agent-read.nix) | Read-only SSH user for an AI agent: metrics, alerts and allowlisted journal units through one forced command, nothing that writes | `services.agentRead`: `enable`, `user`, `authorizedKeys`, `from`, `timeout`, `queryMaxBytes`, `outputMaxBytes`, `metrics.url`, `metrics.maxPoints`, `alerts.urls`, `logs.url`, `logs.hosts`, `logs.units`, `logs.maxLines`, `logs.maxAge` |
| [agent-test.nix](modules/agent-test.nix) | SSH user an AI agent runs tests on: VM tests as an untrusted Nix client, rootless container smoke tests, throwaway VMs of the hosts; internet-only network rules, CPU/memory caps, a scratch image | `services.agentTest`: `enable`, `user`, `uid`, `authorizedKeys`, `from`, `cpuQuota`, `memoryMax`, `scratchSize`, `maxRuntime`, `maxVms`, `ports.first`, `allowLoopbackPorts`, `hiddenPaths`, `outputMaxBytes`, `ctest.*`, `vm.*` |
| [auto-upgrade.nix](https://github.com/tioan/nixos-git-deploy/blob/v0.2.1/modules/auto-upgrade.nix) | Input `git-deploy`: nightly `nixos-rebuild switch` of the checkout, fast-forwarded to a signed `main` first (signature-checked pull, trusted signers plus lock-only signers for flake.lock commits); never commits or pushes | `services.gitDeploy.autoUpgrade`: `enable`, `flakeDir`, `flakeAttr`, `updateInputs`, `dates`, `allowReboot`, `rebootWindow`, `rebootDueCommand`, `deployKeyFile`, `gitAuthorEmail`, `pull`, `verifySignatures` (`enable`, `trustedSigners`, `lockOnlySigners`, `package`); the lab's part in `modules/deploy.nix`, signers in `git-signers.nix` |
| [log-shipping.nix](modules/log-shipping.nix) | journald and nginx logs to VictoriaLogs via Vector | `services.logShipping`: `enable`, `victoriaLogsUrl`, `httpRetryStrategy`, `httpAuth`, `basicAuth.username`, `basicAuth.passwordFile` |
| [metrics-shipping.nix](modules/metrics-shipping.nix) | vmagent scrapes the local exporters and remote-writes to VictoriaMetrics | `services.metricsShipping`: `enable`, `remoteWriteUrl`, `basicAuth.username`, `basicAuth.passwordFile`, `exporterPorts`, `defaultExporters`, `exporterAddresses`, `extraScrapeConfigs` |
| [disk-health.nix](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/disk-health.nix) | SMART of physical disks: smartd self-tests (short weekly, extended monthly, staggered per disk), smartctl_exporter, `smart_selftest_*` textfile metrics, dashboard Disk Health | `services.diskHealth.devices` (by-id paths; the order decides the test slot); on ursalia and tummi |
| [home-wifi.nix](modules/home-wifi.nix) | WLAN on the home network "homelab": 5 GHz preferred, all bands as fallback, passphrase from sops, optionally a wired port with a higher metric as fallback, WLAN metrics (`wifi_link_*`) | `services.homeWifi`: `enable`, `interface`, `wiredFallback`; on tummi |
| [public-probes.nix](modules/public-probes.nix) | Probes the public endpoints from `inventory.json` from outside with the blackbox exporter, over IPv4 and IPv6 separately; what each endpoint must answer and which host probes it is in `public-probes-targets.nix` (a public endpoint without an entry stops the evaluation). Job `<host>-public-probes` | `services.publicProbes.enable`, `heartbeat.sopsFile` (ping to healthchecks.io while all of the host's probes succeed); #169 |
| [samba-mesh.nix](modules/samba-mesh.nix) | Samba for the mesh only: SMB3, macOS friendly, no guests, no NetBIOS; passwords of the Samba accounts from sops | `services.sambaMesh`: `enable`, `users`; shares, accounts and ACLs stay with the host; on ursalia and tummi |
| [hold.nix](https://github.com/tioan/nixos-git-deploy/blob/v0.2.1/modules/hold.nix) | Input `git-deploy`: hold for `just try`: `nixos-hold`, metric `nixlab_deploy_hold_since_seconds`, warning in the login shell | `services.gitDeploy.hold`: `enable`, `file`, `commands`, `package`; the lab's part in [git-deploy-lab.nix](modules/git-deploy-lab.nix); on cuckoosegg too – [Test a branch before merging](#test-a-branch-on-a-host-before-merging) |
| [try-confirm-watchdog.nix](https://github.com/tioan/nixos-git-deploy/blob/v0.2.1/modules/try-confirm-watchdog.nix) | Input `git-deploy`: second net of `just try-confirm`: while a try is open, takes its way back early when neither the mesh targets nor the default gateways have answered for a few minutes; armed only by the arm script | `services.gitDeploy.tryConfirm.watchdog`: `enable`, `targets`, `defaultGateways`, `checkInterval`, `pingTimeout`, `cutOffAfter`; on every NixOS host, two mesh servers as targets (`profiles/common.nix`) – [Second net: the watchdog](#second-net-the-watchdog), #664 |
| [deploy.nix](modules/deploy.nix) | The lab's policy for the nightly upgrade (input `git-deploy`): GitHub deploy key, pinned host key, reboot window 04:00–06:00 | kept apart from the mechanism so that stays reusable |
| [planned-reboot.nix](modules/planned-reboot.nix) | Planned reboot on one weekday once the boot is old enough (`planned-reboot-due`, the script in `planned-reboot-due.nix`), metric `nixlab_reboot_pending`; the days are in `profiles/planned-reboot.nix` | `services.plannedReboot`: `weekday`, `minAgeDays`, `window.lower`, `window.upper`; every NixOS host |
| [nix-cache-lab.nix](modules/nix-cache-lab.nix) | The lab's own binary cache in Garage (`s3://nix-cache`): endpoint, bucket, public key and read key on every host; on ursalia the upload of the nightly prebuild and its keys | the prebuild itself: `services.gitDeploy.prebuild` ([input git-deploy](https://github.com/tioan/nixos-git-deploy/blob/v0.2.1/modules/prebuild.nix): `enable`, `updateInputs`, `hosts`, `dates`, `flakeCheck`, `uploadCommand`, `signingKeyFile`); secrets from `just nix-cache-secrets` |
| [s3-binary-cache.nix](https://github.com/tioan/nixos-s3-binary-cache/blob/v0.1.0/modules/s3-binary-cache.nix) | Input `s3-binary-cache`: an S3 bucket as substituter with its credentials, left out of the nightly upgrade when the endpoint does not answer; the upload tool that skips what cache.nixos.org has signed | `services.s3BinaryCache`: `endpoint`, `bucket`, `region`, `profile`, `credentialsFile`, `publicKey`, `alwaysAllowSubstitutes`, `skipWhenUnreachable` |
| [acme.nix](modules/acme.nix) | ACME defaults for every TLS host: DNS-01 against deSEC | token from `hosts/<host>/desec.yaml` (from Tofu) |
| [netbird.nix](modules/netbird.nix) | NetBird client in the mesh, registration via setup key, local metrics | setup key from `hosts/<host>/netbird.yaml` (from Tofu) |
| [netbird-exit-node.nix](modules/netbird-exit-node.nix), [forwarding.nix](modules/forwarding.nix) | The lab's part of the exit node (aldrin, zummi) and of the forward filter (every routing host); the modules themselves come from the input [netbird-extras](https://github.com/tioan/nixos-netbird-extras) (#763): filtered forwarding, traffic counters `netbird_exit_node_*` (without `nixlab_`, the dashboard reads them so), `accept_ra` guard | `services.netbirdExitNode`: `enable`, `wanInterface`, `client` (`mesh`), `metricPrefix` (`""`); `networking.forwardFilter`: `enable`, `ipv6`, `allow`, `overlayInterfaces`; VM tests `forwarding`, `netbird-exit-counters` |
| [netbird-group-sync.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/netbird-group-sync.nix) | grammi's part of the Pocket ID → NetBird group sync (`services.netbirdGroupSync` from the input [netbird-extras](https://github.com/tioan/nixos-netbird-extras), #763): config from `terraform/netbird/group-sync.json`, credentials from sops, Pocket ID over zummi's mesh name, metrics `nixlab_netbird_group_sync_*` | `netbirdApiUrl`, `pocketId.{url,connectAddress}`, `netbirdTokenFile`, `pocketIdApiKeyFile`, `configFile`/`settings`, `tokenUsers`, `peopleSource`, `userAgent`, `interval`, `connectRetrySeconds`, `metricPrefix`; check `netbird-group-sync` |
| [netbird.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/netbird.nix), [netbird-proxy.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/netbird-proxy.nix), [netbird-debug-upload.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/netbird-debug-upload.nix), [netbird-geolite.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/netbird-geolite.nix) | grammi's part of the NetBird control plane; the modules come from the input [netbird-server](https://github.com/tioan/nixos-netbird-server) (#763): combined server on local PostgreSQL with secrets from sops, Traefik routers `mesh-*` with the lab's middlewares, reverse proxy behind Traefik's SNI passthrough, debug bundle upload server, GeoLite age `nixlab_netbird_geolite_*` | `services.netbirdCombined` (`domain`, ports, `secretFiles`, `store.engine`, `database.createLocally`, `settings`, `setupPat`, `traefik.*`, `geoliteMetrics.*`), `services.netbirdProxy`, `services.netbirdUpload` (`name` = `netbird-debug-upload`); VM tests `netbird-server-combined`, `netbird-server-proxy`, `netbird-server-upload`, check `netbird-server-eval` |
| [ssh.nix](modules/ssh.nix) | Who may log in from where: root only on the mesh address (admin jump as break-glass) | keys stay per host |
| [firewall.nix](modules/firewall.nix) | 22/80/443 public by default; hosts override it: grammi also opens 8883 (MQTT, rate-limited), ursalia and tummi only 22, cuckoosegg only 22 while bootstrapping, remote-collector nothing | the mesh interface is trusted in netbird.nix |
| [crowdsec.nix](modules/crowdsec.nix) | CrowdSec engine and firewall bouncer, whitelist for the lab hosts and for nix cache lookups | workarounds for bugs in the nixpkgs modules, documented in the header |
| [crowdsec-dynamic-allow.nix](modules/crowdsec-dynamic-allow.nix) | Postoverflow whitelist (`LookupHost`) for the configured scenarios only: no bans from the A address of a DNS name or from the AAAA's prefix; plus a writer that checks the name resolves | the home line's dyndns name, set in `crowdsec.nix` (#444) |
| [networking.nix](modules/networking.nix) | Baseline of the rented VMs: systemd-resolved with DNS over TLS, no fallback resolvers, router advertisements off in the kernel through networkd.nix | via `profiles/public-vm.nix`; the links come from host-network.nix |
| [host-network.nix](modules/host-network.nix) | A host's network described once and configured by systemd-networkd (aldrin, grammi, zummi, tummi, ursalia; ifstate and dhcpcd until #664); links other daemons own (NetBird, containers, podman) stay unmanaged | `nixlab.networking`: `interfaces.<name>` (schema of networkd.nix; empty leaves the network to the host: remote-collector, cuckoosegg), `unmanaged`; `backend` is removed (#664 stage 5); `emitLLDP` derived from `inventory.json` – on for `medium: ethernet` interfaces of hosts whose `kind` is not `vm` (#662), a host's own value wins |
| [networkd.nix](modules/networkd.nix) | systemd-networkd per interface: static (/32 with on-link gateway, IPv6 via `fe80::1`) or DHCP with the MAC as client id (DHCPv4) and as DUID-LL (DHCPv6); foreign routes, rules and the listed links untouched (`ManageForeign* = false`, `Unmanaged`) | `networking.networkdHost`: `enable`, `keepForeignState` (default: wherever networkd runs, also without `enable` – remote-collector, cuckoosegg), `kernelRouterAdvertisements` (default off: `accept_ra`/`autoconf` 0 for `all` and `default` on every networkd host, so the NetBird client cannot raise unmanaged links to 2), `unmanaged`, `interfaces.<name>`: `addresses`, `gateways` (`address`, `onLink`), `dhcp.enable`, `dhcp.routeMetric`, `acceptRA`, `useDNS`, `emitLLDP` (`EmitLLDP = "nearest-bridge"`), `requiredForOnline`; VM test `networking-networkd` |
| [metrics.nix](modules/metrics.nix) | Prometheus exporters per host | protected by the firewall instead of bind addresses |
| [textfile-metrics.nix](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/textfile-metrics.nix) | node_exporter's textfile collector; every writer runs as its own user and may write only `<dir>/writers/<name>/` (#320) | `services.textfileMetrics`: `directory`, `metricPrefix`, `writers.<name>` (script, timer, exceptions as `hardening`), `directories.<name>` for units defined elsewhere; root jobs (upgrade, backup) keep the root directory |
| [hardening.nix](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/hardening.nix) | One systemd sandbox profile for services, levels base/standard/strict, network none/netlink/loopback/any (#18) | `systemd.services.<name>.hardening`; every exception (capabilities, devices, system calls, writable paths) is an argument, the header says what each directive breaks |
| [logging.nix](modules/logging.nix) | Bounds journald, which otherwise grows up to 4 GB | |
| [qemu-guest.nix](modules/qemu-guest.nix) | QEMU guest agent with an RPC deny list: snapshots yes, shell and file access over the channel no | |
| [container-pins.nix](modules/container-pins.nix) | Podman images pinned by digest; refuses unpinned images and the auto-update label. Not in the shared list: imported by each container's file (ursalia) | `services.containerPins`: `images.<name>` (`image`, `tag`, `digest`, `source`, read-only `ref`), `enforce`; pins in `hosts/<host>/container-images.json`, bump with `just container-bump` ([Update a container image](#update-a-container-image)) |
| [hardware-watchdog.nix](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/hardware-watchdog.nix) | Hardware watchdog held by systemd: PID 1 opens the device and pings it every half timeout; if PID 1 or the kernel hangs, the hardware resets the host. Holding it also keeps any other process (procd in a container, #117) from arming it. Marker metric `nixlab_hardware_watchdog_enabled`, alert `HardwareWatchdogInactive` | `services.hardwareWatchdog`: `enable`, `device` (default `/dev/watchdog0`), `softdog`, `blacklistedModules` (other watchdog drivers, so there is exactly one); timeout = the device's own (`RuntimeWatchdogSec=default`); on ursalia and tummi (`iTCO_wdt` blacklisted), aldrin and grammi (QEMU iTCO), cuckoosegg (i6300esb from Proxmox); `softdog` (kernel software watchdog, plus `kernel.panic=10` and `softlockup_panic`) on zummi |
| [nix.nix](modules/nix.nix) | Nix daemon, garbage collection, store optimisation | |
| [docs-site.nix](modules/docs-site.nix) | The private docs site (flake package `docs-site`) under `doku` on the mesh | `services.docsSite`: `enable`, `package`, `fqdn`, `allow` (default: the whole mesh; in the lab only the admin devices from `admin-peers.json`), `redirectPort`, `redirectTo`, `login.{port,fqdn,secret}`, `lan.{networks,deny,interfaces}`; on aldrin and ursalia |
| [lab.nix](modules/lab.nix) | Lab constants, declared once; the values come from `inventory.json` (`profiles/services.nix`) | `lab.mesh`: `ipv4`, `ipv6`, `networks` (read-only list of both); `lab.oidc.issuer` (Pocket ID), `lab.s3.endpoint` (Garage) |
| [web-baseline.nix](modules/web-baseline.nix) | Security headers, default servers (444 / redirect) and the vhost helper for every nginx, see [Web baseline](#web-baseline-headers-default-servers-vhosts) | `lab.web.securityHeaders`, `lab.web.nginx.headers` (read-only), `lab.vhosts.<name>`: `port`, `websockets`, `meshOnly`, `allow`, `proxyListener`, `realip`, `maintenance`, `waf`, `serverName`, `extraConfig`, `nginx`; on aldrin, ursalia, zummi and grammi (headers for Traefik) |
| [maintenance-lab.nix](modules/maintenance-lab.nix) | Maintenance mode for nginx and Traefik: a flag file switches a name to a 503 page, the same page on 502/504 | `services.maintenanceMode` (machinery in the input [nixos-maintenance-mode](https://github.com/tioan/nixos-maintenance-mode)), see [Maintenance mode](#maintenance-mode) |
| [hotfixes.nix](modules/hotfixes.nix) | Package hotfixes that switch themselves off and warn once nixpkgs has the fix | module argument `hotfix`, overlays from `modules/hotfixes/`, see [Hotfix a package](#hotfix-a-package) |
| [base.nix](modules/base.nix) | Locale, console, time and tools for debugging | |
| [acme-caa.nix](modules/acme-caa.nix), [acme-caa-options.nix](modules/acme-caa-options.nix) | The ACME clients of a host, their accounts, and a check that the CAA records still let each account renew (#411); the options are shared with the Mac side | `services.acmeCaa`; a sandboxed textfile writer |
| [adguardhome-notify.nix](modules/adguardhome-notify.nix) | AdGuard Home as a `Type=notify` unit: started only once its DNS and HTTP listeners are bound; needs a package that sends `READY=1` (`pkgs.nixlab.adguardhome-ecs`) | `lab.adguardhome.sdNotify` |
| [dns01-names.nix](modules/dns01-names.nix) | Names a host answers ACME DNS-01 challenges for outside `security.acme.certs` (a Caddy of its own, a DNS-01 proxy); only a declaration, read by `lib.dns01Names` and `terraform/desec-tokens` | works on NixOS and nix-darwin |
| [pinned-releases.nix](modules/pinned-releases.nix), [flake-input-tags.nix](modules/flake-input-tags.nix), [flake-input-lag.nix](modules/flake-input-lag.nix), [github-api.nix](modules/github-api.nix) | How long a newer upstream release of a pinned package, a newer tag of a tag-pinned flake input, or a newer revision of a branch-locked input has been waiting (#553); `github-api.nix` is the shared GitHub setup of the three writers | `services.pinnedReleases`, `services.flakeInputTags`, `services.flakeInputLag`; alerts in [monitoring](#monitoring-2) |
| [loopback-v6-proxy.nix](modules/loopback-v6-proxy.nix) | Answers on `[::1]` for a service that only listens on `127.0.0.1`, through a socket-activated `systemd-socket-proxyd` | so a loopback-only endpoint is dual stack |
| [no-redirects.nix](modules/no-redirects.nix) | No ICMP redirects in either direction (#310) | imported by `base.nix` for every host and by the gw-remote container |
| [push-deploy.nix](modules/push-deploy.nix) | Nightly push deploys from one host to hosts that must not pull their own configuration (cuckoosegg, remote-collector): built on the pushing host and switched over SSH | trust runs one way: the pusher holds a key for root on each target |
| [restic-lab.nix](modules/restic-lab.nix), [restic-data.nix](modules/restic-data.nix), [restic-sqlite.nix](modules/restic-sqlite.nix), [restic-sqlite-steps.nix](modules/restic-sqlite-steps.nix) | The lab's part of the restic jobs (target Garage on aldrin, per-host secrets); `restic-data` backs up a whole data disk on its own bucket (tummi, ursalia); `restic-sqlite` backs up SQLite databases as consistent copies instead of the live files | `services.resticS3.jobs.<name>` from the input `restic-verified` |
| [telemetry-ingest.nix](modules/telemetry-ingest.nix), [telemetry-sender.nix](modules/telemetry-sender.nix) | vmauth as the one way in for metrics and logs from other hosts (ingest on grammi, `:8427`), and the senders: once `hosts/<host>/telemetry.yaml` exists, vmagent and Vector ship to it with a user of their own | one user per sender, only the write paths it needs |
| [textfile-metrics-lab.nix](modules/textfile-metrics-lab.nix), [intel-gpu-metrics-lab.nix](modules/intel-gpu-metrics-lab.nix) | The lab side of the inputs `textfile-metrics` and `intel-gpu-metrics`: the sandbox profile, the textfile collector with its sandboxed writers, the single writers, and the Intel GPU bridge on ursalia | the lab's own metrics keep the prefix `nixlab_` |
| [v64-measure.nix](modules/v64-measure.nix) | Measures what ipv64.net's v64 blocklist would add on top of CrowdSec without blocking anything (#171, about 30 days) | then: block with guardrails, or drop the module |
| [waf-lab.nix](modules/waf-lab.nix) | The lab's glue for `waf.nix`: where the bouncer key lives (`hosts/<host>/waf.yaml`, written by `just waf-key <host>`) | until that file exists the AppSec engine runs but no proxy asks it |

## just recipes

| Recipe | Purpose |
| --- | --- |
| `just try <host>` | Deploy the current topic branch to a host and hold it there until the branch is merged ([Test a branch before merging](#test-a-branch-on-a-host-before-merging)) |
| `just try-confirm <host> [minutes] [via]` | Like `try`, but rolls itself back unless the host is reached and confirmed within the deadline ([with automatic rollback](#with-automatic-rollback-just-try-confirm)) |
| `just net-snapshot <host> [label]` / `net-diff <host> [before] [after]` | Snapshot of a host's network state (addresses, routes, rules, DNS, NetBird allowlist) under `.net-snapshots/`, and its normalised diff ([snapshot before and after](#snapshot-before-and-after-just-net-snapshot)) |
| `just release <host>` / `holds` | Drop a hold without merging / list every hold |
| `just reboot-zorlock` / `zorlock-authrestart-password` | Restart zorlock now with an authenticated restart (from the home LAN) / store the password for it in sops |
| `just test-vm [name …]` | The NixOS VM tests (`checks.x86_64-linux`, one per `tests/*.nix` with a test driver), built on ursalia: all of them, or only the ones named; the rows below are the ones with a page of their own |
| `just test-vm restic-verified` | Forced backup failures in a throwaway VM on ursalia ([When a backup counts as successful](#when-a-backup-counts-as-successful)) |
| `just test-vm gw-remote-private-users` | gw-remote in a user namespace in a throwaway VM on ursalia: OpenVPN, nftables, WireGuard inside, then the switch back without one |
| `just test-vm forwarding` | The forward filter in throwaway VMs on ursalia: nothing from a neighbour into the overlay or onto a container bridge ([Exit nodes](#secrets-network--access)) |
| `just forward-probe <host>` | Live check on a routing host: a namespace neighbour must not reach the mesh; runtime only, cleans up |
| `just restore-test <host> [isolation]` | Restore grammi or zummi from restic into a throwaway VM on ursalia without network and measure the RTO ([Test a restore](#test-a-restore)) |
| `just check <host>` | `git pull` + `nixos-rebuild dry-activate` |
| `just secrets <host>` / `pull-secrets <host>` | Edit host secrets on the host and fetch them back |
| `just topology` | Regenerate the topology dashboard (otherwise `nix flake check` fails) |
| `just inventory` | Show the validated inventory with everything derived ([Inventory](#inventory)) |
| `just inventory-test` | Check `inventory.json`, run the validator tests, check the schema is fresh |
| `just inventory-schema` | Regenerate `inventory.schema.json` after a format change |
| `just inventory-diagram` | Regenerate the diagram of all fields on [Inventory schema](#inventory-schema) after a format change |
| `just inventory-collect [--force] [host …]` | Fetch SSH host keys, interfaces (MAC, medium, link-local) and hardware (vendor, model, product id, serial) from the devices into `inventory.json` – fills gaps and reports differences; `--force` takes the device values |
| `just services [--json]` | What the inventory's services run, from the host configurations: version, license, language ([Software view](#software-view)) |
| `just sbom [host …]` | SBOM (CycloneDX, SPDX, CSV) of the running system of each host into `sbom/` ([Software view](#software-view)) |
| `just wifi-qr [ssid]` | A WLAN of gruffi: SSID, PSK, encryption and a QR code to join it, from `openwrt/gruffi/uci.nix` and its `secrets.yaml` (prints the PSK); without an SSID the list of WLANs |
| `just known-hosts` | Write `~/.ssh/known_hosts.nixlab` from the inventory – for a workstation outside this repo; gusto gets the keys system-wide |
| `just netbird-plan` / `netbird-apply` | Change the NetBird account; apply also rewrites `expected-peers.json` (commit it, deploy grammi) and `admin-peers.json` (commit it, deploy aldrin and ursalia) |
| `just netbird-proxy-certs` | Get proxy services without a certificate one and bring the dashboard up to date (NetBird #7118); runs at the end of `netbird-apply` |
| `just netbird-key <host>` | New setup key for a host, 24 h to deploy – a targeted `tofu apply` of that one key; tofu shows the plan and asks first, like every `netbird-key*` recipe |
| `just netbird-key-techo5` | Setup key for a TECHO5 device (Echo Show 8) onto the Mac's clipboard, never printed; valid 24 h, steps in `terraform/netbird/techo5.tf` |
| `just netbird-import` | Rebuild the Tofu state from the account – only needed when git does not have it either ([Tofu state](#tofu-state)) |
| `just netbird-renew-token` | Renew the service user token (valid 90 days; alert NetbirdTokenExpiring three weeks before) |
| `just tf-state-passphrase` | Once: the passphrase for the Tofu states into `terraform/secrets.yaml` (never overwrites) |
| `just tf-state-rekey` | New random state passphrase, every state rewritten with it and committed together with `terraform/secrets.yaml`; in the main checkout on main, then push. The old ciphertexts stay in git history |
| `just telemetry-credentials [user]` | Passwords for grammi's metrics/log ingest (vmauth, one user per sender in `hosts/grammi/telemetry-ingest.json`): adds the missing ones, or a new one for `user`; written into `hosts/grammi/telemetry-ingest.yaml` and the sender's `telemetry.yaml`, never printed |
| `just github-key <host>` | New GitHub deploy key for a host (key via sops, registration via Tofu) |
| `just github-plan` / `github-apply` | Change the repositories and deploy keys on GitHub |
| `just garage-plan` / `garage-apply` | Change the buckets, keys and permissions in Garage on aldrin (`terraform/garage`) |
| `just host-backup-secrets <host>` | Copy the Garage key of the bucket `<host>-backups` (aldrin, zorlock) from Tofu state and a new repository password into `hosts/<host>/backup.yaml`, the password also onto the clipboard for 1Password – once, after `garage-apply` |
| `just data-backup-secrets <host>` | The same for the bucket `<host>-data-backups` into `hosts/<host>/backup-data.yaml` (`modules/restic-data.nix`) – once per host, after `garage-apply` |
| `just garage-admin-token` | Copy Garage's admin token from aldrin into `terraform/secrets.yaml` over SSH – once per workstation key, and again after rotating it |
| `just desec-key <host>` / `desec-verify` | Rotate a deSEC token, or check the scopes from every host |
| `just desec-ddns-key` | Mint the home line's dyndns token (only its A and AAAA) into `openwrt/gruffi/secrets.yaml` |
| `just gruffi-ddns-token` | Put the dyndns token on the running gruffi after a rotation with `just desec-ddns-key` (from gusto, LAN or mesh) |
| `just desec-names` | Rewrite `terraform/desec-tokens/acme-names.json` from the flake (the names each token may write); then `desec-apply` |
| `just nanokvm-mcp-key` | Store the NanoKVM Go+ MCP API key encrypted for ursalia (then commit, deploy ursalia) |
| `just nanokvm-cert` | Fetch the NanoKVM Go+'s self-signed certificate as ursalia sees it and pin it after comparing (then commit, deploy ursalia) |
| `just kvm-bridge setup\|start\|stop\|status\|log` | Claude Code bridge to the NanoKVM Go+ on ursalia: set up once, start, stop, state, log |
| `just mac-diff [host]` / `mac-switch [host]` | Macs (default gusto, or zorlock over SSH): show what a switch would change (nvd, Homebrew removals/installs), or switch with a summary – see [macOS hosts](#macos-hosts) |
| `just apps [term] [--host h]` / `just apps install\|uninstall <name>…` / `apps-list [host]` / `apps-rm <name> [host]` | Software of a Mac (`hosts/<host>/apps.json`): a round of searching nixpkgs, Homebrew and the App Store, adding (after a pin check) and removing, then one switch and one commit; install or uninstall exact names like brew; list; remove one entry – on gusto also as `apps`, `apps-list`, `apps-rm` from any directory, see [Software on the Macs](#software-on-the-macs) |
| `just mac-upgrade` | On gusto: update the Homebrew pins, switch, `brew upgrade`, NetBird version next to the mesh pin; commit `flake.lock` |
| `just builder-status` / `builder-up` / `builder-down` | zorlock's aarch64-linux builder VM: show its state, start it ahead of builds, stop it now – optional, builds start it and it stops after 15 idle minutes; see [Build for aarch64-linux](#build-for-aarch64-linux) |
| `just upgrade-macos [host]` | Install a Mac's pending macOS updates and restart (default gusto, or zorlock over SSH); asks for the owner's password and `[y/N]` first. For zorlock only when its LAN address answers from here, then waits until zorlock is back in the mesh – see [macOS hosts](#macos-hosts) |
| `just container-bump <host> <name> [tag]` | Pin a container image to the newest release tag's digest (or the given tag's) in `hosts/<host>/container-images.json`; then commit and deploy ([Update a container image](#update-a-container-image)) |
| `just gc <host>` | Run the nightly garbage collection now (keeps the last 10 generations) |
| `just docs` | Build this documentation: private PDFs (de/en, local only, gitignored) and the anonymised public version (README, PDFs, site sources, modules) in `public-docs/` (gitignored clone of `nixlab-docs`), committed and pushed there; GitHub builds the site from it |
| `just docs-serve` | Build the private site with real values locally and serve it at `http://127.0.0.1:8000` |

Recipes that need sops get the workstation's age key from 1Password through `SOPS_AGE_KEY_CMD`. On gusto home-manager sets it and `op` unlocks through the 1Password app (Touch ID); sops, tofu and age come from the devShell (direnv in the checkout). Without that setup:

```bash
eval $(op signin) && export SOPS_AGE_KEY_CMD='op read "op://<vault>/<item>/password"' && just netbird-plan
```

## Troubleshooting

- After a `nixos-rebuild`, `systemctl --failed` says nothing about the past – the switch clears failed states. Use `journalctl -u <unit>` instead.
- Mesh down (grammi gone, gusto off the mesh): root on aldrin, grammi and zummi (public address) via the admin jump, `ssh -i ~/.ssh/pub/<host>.homelab.example.pub -J admin@<host>.homelab.example root@<own nb-mesh address>`; after a reboot during the outage only the provider console with `just root-password-show <host>` – see [break-glass](#secrets-network--access).
- Network of a NixOS host (systemd-networkd since #664): `networkctl` lists the links – managed ones `routable (configured)`, `nb-mesh`, `ve-*`, `podman*` `unmanaged` on purpose; `networkctl status <if>` shows addresses, routes and the `.network` file, `journalctl -u systemd-networkd` the history. Routes and policy rules of NetBird are foreign state networkd leaves alone (`ManageForeign* = false`). Change the network only with `just try-confirm <host> 10 rollback=reboot` ([Test a branch on a host before merging](#test-a-branch-on-a-host-before-merging)); if a host does not come back, the boot menu's previous generation, then the provider console (VMs) or the local console (NUCs).
- Tofu recipes refuse to run against an empty state, so no second `servers` group or set of tokens gets created.
- WLAN on tummi: `iw dev wlo1 link` shows band, signal and PHY mode. The router's 5 GHz radio is on channel 36-48 (no DFS) with a 100 TU beacon interval; band, signal, rates and PHY mode also go to VictoriaMetrics (node_exporter `wifi` collector plus `wifi_link_*`), Grafana dashboard "Homelab / Wi-Fi".
- After a network change NetBird can keep a dead P2P path for minutes while still showing `Connected` (seen on ursalia, 2026-10-19). Fix: `systemctl restart netbird-mesh` on the host; if the mesh is down, via the admin jump on aldrin, grammi and zummi, on the home hosts (ursalia, tummi) only from the home LAN or on site.
- A proxy service hangs at "Issuing certificate…" in the NetBird dashboard or fails the TLS handshake from outside ("internal error"): `just netbird-proxy-certs` – requests the names without a certificate from outside and restarts `netbird-proxy` on grammi (NetBird discussion #7118). Also runs at the end of `just netbird-apply`.
- A host restarted with no shutdown in the journal: look for the hardware watchdog in the previous boot, `journalctl -b -1 -k | grep -i watchdog` ("watchdog did not stop!" means some process armed it and let go without the magic close). Where `services.hardwareWatchdog` is on, systemd holds the device and any other process gets EBUSY; `fuser -v /dev/watchdog0` shows who holds it, `wdctl` the timeout. Test: `kill -SEGV 1` must reset the host within one timeout (#117).

## Conventions

- One git worktree per topic (`.worktrees/<topic>`), removed and its branch deleted when done. Tofu state always stays in the main checkout (encrypted and committed, see [Tofu state](#tofu-state)).
- Plan first, implement after approval.
- Subdomains by function (`rezepte`, not `mealie`).
- New web services on grammi use PostgreSQL instead of SQLite.
- Dual stack wherever possible.
- Code comments explain the *why*, including the mistakes that led to a decision, with a date.
- Code comments, commit messages and changelogs in English; the project documentation exists in German and English.
- The docs site loads nothing from third parties: the fonts and glightbox ship with the site (`docs/assets.nix`) instead of coming from Google Fonts or unpkg.com. Why: GDPR, and private docs that work without internet access.
- Infrastructure that mainly fills a role at one place (gateways, access points, switches) is named `<role>-<site>`: `gw-hq`, `ap-flur`. The role comes first so devices of the same role sit next to each other in lists and dashboards; the site is in the inventory anyway. The lab's own servers keep their Gummi Bears names.
- Interface names are limited to 15 characters on Linux. For `tun-<site>-uplink<n>` (`tun-hq-uplink1`) that means a site code of at most three characters.
- Whenever a flow, a structure or a relationship is quicker to grasp as a picture than as text (traffic flows, dependencies, layers), the page gets a diagram, and always a zoomable, clickable one like the inventory schema: boxes jump to their section, a click elsewhere enlarges it. No diagram as an `<img>` or as a plain picture without jumps when the page has sections it can point to.
- Diagrams in the docs are inline SVG in `<figure class="nx-diagram">` (viewBox 680 wide, no `width`/`height`), so boxes can link to sections of the page and a click elsewhere on the diagram enlarges it (in the site's lightbox): `<a data-target="<heading id>" tabindex="0" role="link">` around the box, without `href` – the theme throws on SVG links with one, and `site/common/javascripts/diagrams.js` does the jump (click and Enter). No markers for arrowheads, but paths in the line's colour, since WeasyPrint cannot do `context-stroke` in the PDF. Light colours sit in the SVG's own `<style>`, the dark scheme in `site/common/stylesheets/diagrams.css`, which only the site loads. Check with `just docs-serve` (both colour schemes) and in the PDF.
- The exception is the [lab map](#lab-map): HTML rather than SVG, generated from `inventory.json` (`lab-map` of the input `homelab-inventory`), because it shows every host and service and must not go stale. Clickable there means: a click on a service or host selects it and draws its relations (`lab-map.js` of the input); a click on an empty spot enlarges it in the lightbox. The PDF shows it without the lines (`doc.css`).
- Every page of the site is also there as plain Markdown, at its source path (`how-to/new-host.md` next to `how-to/new-host/`), with an index `llms.txt` and all pages in one file `llms-full.txt` ([llms.txt](https://llmstxt.org)) – English at the root, German under `de/`. For language models: Markdown costs them far fewer tokens than the HTML pages. `docs/gen-llms.py` writes them after the Zensical build, on both sites. A diagram is replaced there by its `aria-label`, so every diagram needs one that says in a sentence what it shows; the lab map becomes its JSON data block. The description in `llms.txt` is the first sentence of the page's first paragraph.

## Open items

- [ ] NetBird provider: replace the build from PR #215 (IPv6 overlay) with the registry version again once it is released ([exit nodes & IPv6](#provider-from-pr-215))
- [ ] Home Assistant: check whether `trusted_proxies`/`trusted_networks` know only `192.0.2.0/24` and add `2001:db8:203:0::/64` (not in the repo)
- [ ] Upstream PRs to the NetBird provider (#247 `direct_upstream`/cluster targets, #248 `crowdsec_mode`); then switch the proxy targets on grammi to `localhost`
- [ ] NetBird: feature request for ICMP types in policies ([netbird#8447](https://github.com/netbirdio/netbird/discussions/8447)); until then `icmp-own`/`icmp-foreign` allow every ICMP type, not just ping ([Who reaches the servers](#who-reaches-the-servers))
- [ ] Grafana alerting (contact point still missing) for SMART, fwupd, Paperless, NetBird expected ≠ known, ursalia's WLAN (not associated, stuck on 2.4 GHz, weak signal)
- [ ] Update notifications for the inputs pinned by hand (NetBird, Pocket ID)
- [ ] Declarative root passwords via sops
- [ ] Keep the host list in one place instead of `flake.nix`, the Tofu modules and `justfile`
- [ ] gusto: after the first switch check whether the NetBird app updates itself (or follows the dashboard's auto-update) and switch that off, so the version comes from `netbirdio-tap` only
- [ ] gusto: default git address `admin@homelab.example` instead of `mail@personal.example`, together with a new layout of `~/Projects`
- [ ] Inventory: a field for a device's DNS name (arkkvm answers as `arkkvm01`, today only in its note), and public addresses for the managed hosts – then `hosts/gusto/ssh.nix` derives its fallback names from them
- [ ] Docs site: `<link rel="alternate" type="text/markdown">` in every HTML page, pointing to its Markdown version (`docs/gen-llms.py`) – needs a theme override, so only once Zensical is at 1.0
