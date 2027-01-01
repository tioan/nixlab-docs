# Hosts & roles

Four rented VMs (grammi, zummi, aldrin, sunni) carry the public services, ursalia, tummi and zorlock sit at home, cuckoosegg in the Hackspace, remote-collector at the remote site; gusto is the admin workstation (a MacBook). All servers are reachable in the NetBird mesh as `<host>.peer.homelab.example`; root SSH exists only there. Kind, site, uplink and disk unlock of every machine – including the routers, KVM and appliances – are in the [inventory](inventory.md), all of it at a glance on the [lab map](../../network/reference/lab-map.md).

| Host | Platform | Role | Notes |
| --- | --- | --- | --- |
| grammi | NixOS, rented VM | NetBird server (`mesh.homelab.example`) + reverse proxy, Traefik, monitoring (VictoriaMetrics/-Logs, Grafana, logchef), Mealie, Grist, OpenTodo, OpenTodoFamily, PostgreSQL | Central sink for metrics and logs of all hosts; Secure Boot with lanzaboote: UEFI (Proxmox OVMF at realtox), own PK/KEK kept offline in sops (`hosts/grammi/secureboot-{pk,kek}.yaml`) and only the host's db key enrolled, no Microsoft keys; enabled (user) since 2026-12-15, Setup Mode off, checked over SSH (#418) |
| zummi | NixOS, rented VM | Pocket ID (`auth.homelab.example`) – login for all services and NetBird | pocket-id from nixos-unstable, updated nightly within 3.x; legacy BIOS with GRUB, no Secure Boot (#418) |
| aldrin | NixOS, rented VM | Garage S3 (`s3.aldrin.homelab.example`), `garage-ui`, backup target for restic, docs site (`doku`), Immich Public Proxy (`fotos` from outside), OpenCloud (`cloud`), Chhoto URL (`short.homelab.example`) | Own garage-ui package built from upstream (`pkgs/garage-ui.nix`, no fork since 0.13.0); Secure Boot with lanzaboote: UEFI (Proxmox OVMF at realtox), own PK/KEK kept offline in sops (`hosts/aldrin/secureboot-{pk,kek}.yaml`) and only the host's db key enrolled, no Microsoft keys; enabled (user) since 2026-12-15, Setup Mode off, checked over SSH (#418) |
| sunni | NixOS, rented VM (eth-fra) | Mail: Stalwart for homelab.example, personal.example and family.example (replaces mailbox.org, #853) | The backup MX is Postfix on aldrin; vTPM present but unused, no LUKS (decision 2026-12-05); see the [inventory](inventory.md) for the contract |
| gw-remote | NixOS container in aldrin's configuration (`containers.gw-remote`, `hosts/gw-remote/`) | OpenVPN server for the remote site's ER7206 router, NetBird routing peer into its networks (#84) | Not a flake configuration of its own; down whenever aldrin is down |
| ursalia | NixOS, bare metal (ASRock NUC BOX-1260P) | Paperless-ngx 3 + paperless-gpt (`paperless`), HealthLog (`healthlog`), Mail-Archiver (`mail-archiver`), Vaultwarden pilot (`vaultwarden`), Immich (`fotos`), Karakeep (`karakeep`), Readeck (`readeck`), Atuin sync (`atuin`), OpenInvento (`openinvento`, test system `openinvento-dev`), Bambuddy (`bambuddy`), AdGuard Home (`dns`, `adguard`), ph-intercept (`intercept`), docs site (`doku`), Samba for the scanner, routing peer into the home LAN, build host for cuckoosegg and remote-collector, ESPHome build server for Home Assistant (home LAN only, port 6055), Claude Code bridge to the NanoKVM Go+ (on demand) | LUKS + btrfs via disko, TPM unlock, Secure Boot (lanzaboote), cable only (no WLAN since 2026-11-02; the AX211 stays for Bluetooth), its own CrowdSec engine only for the NetBird proxy listeners with public paths (#503) |
| tummi | NixOS, bare metal (ASRock NUC BOX-1260P) | Copying and sorting files: 8 TB on `/data`, SMB share "Daten" on the mesh, all of `/data` backed up to Garage on aldrin; the AI agent's tests (VM tests, containers, VMs – user `agent-test`, see [gusto](gusto.md#agent-gate)) | Built like ursalia (disko, TPM unlock, Secure Boot), WLAN with a wired fallback, nothing exposed |
| cuckoosegg | NixOS, VM on the Hackspace Proxmox | NetBird routing peer into the Hackspace networks | Group `hackspace-devices` instead of `servers`, no repo/deploy key, deployed by push; legacy BIOS with GRUB (as of the audit of 2026-11-17), no Secure Boot (#418) |
| remote-collector | NixOS, bare metal (Acer Veriton N4680GT) at the remote site | Syslog and metrics of the remote site's Omada router and Synology, kept on the box: its own VictoriaMetrics, VictoriaLogs, Grafana (#622) | Built like tummi (disko, TPM unlock, Secure Boot with lanzaboote), plus SSH in the initrd as unlock fallback; NetBird group `remote-appliances`, reaches nothing in the mesh; no repo/deploy key, pushed from ursalia; nothing sent to grammi, its own disk alerting to ntfy.sh ([monitoring](../../operate/explanation/monitoring.md#remote-collector-alerting), #804) |
| zorlock | macOS + nix-darwin, Mac mini M6 | Ollama on the Apple GPU (`ollama`), used by paperless-gpt | Of `modules/*.nix` only `hotfixes.nix` (through `profiles/darwin.nix`) and `dns01-names.nix`, plus `modules/darwin/*` (CAA check, restic, Homebrew policy, system sounds, Linux builder VM only on demand); FileVault unlock after reboot via LAN SSH |
| gusto | macOS + nix-darwin + home-manager, MacBook Pro | Admin workstation: deploys, secrets, Tofu, docs | Laptop, sshd only for the agent's forced-command key, not monitored; the only secrets are the credentials of the Claude app's MCP servers (`mcp.yaml`); apps as Homebrew casks, NetBird as the official app – see [gusto](gusto.md) and [macOS hosts](../explanation/macos-hosts.md) |

## All hosts of the inventory { #inventory-hosts }

Generated from `inventory.json`, so a host that is added there shows up here (the docs check fails when one is missing). The table above says what the hosts that this flake configures do; this one lists every device of the inventory, including routers, access points and appliances. The public site shows the example lab here, as it does on the [lab map](../../network/reference/lab-map.md).

| Host | Kind | What for | Criticality | Managed |
| --- | --- | --- | --- | --- |
| <span id="inv-host-club-vm"></span>`club-vm` | `vm` |  |  | yes |
| <span id="inv-host-kvm"></span>`kvm` | `kvm` |  | lab | no |
| <span id="inv-host-laptop"></span>`laptop` | `laptop` |  | lab | yes |
| <span id="inv-host-nas"></span>`nas` | `nas` |  |  | yes |
| <span id="inv-host-pve"></span>`pve` | `hypervisor` |  |  | no |
| <span id="inv-host-router"></span>`router` | `router` |  | core | no |
| <span id="inv-host-vps"></span>`vps` | `vm` |  | core | yes |

Next: [Contents of hosts/&lt;host&gt;/](host-directory.md).
