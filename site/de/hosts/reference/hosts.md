# Hosts & Rollen

Vier gemietete VMs (grammi, zummi, aldrin, sunni) tragen die öffentlichen Dienste, ursalia, tummi und zorlock stehen zu Hause, cuckoosegg im Hackspace, remote-collector am Remote-Standort; gusto ist die Admin-Workstation (ein MacBook). Alle Server sind über `<host>.peer.homelab.example` im NetBird-Mesh erreichbar; root-SSH gibt es nur dort. Art, Site, Uplink und Entsperren jeder Maschine – auch von Routern, KVM und Appliances – stehen im [Inventar](inventory.md), alles zusammen auf einen Blick in der [Lagekarte](../../network/reference/lab-map.md).

| Host | Plattform | Rolle | Besonderheiten |
| --- | --- | --- | --- |
| grammi | NixOS, gemietete VM | NetBird-Server (`mesh.homelab.example`) + Reverse Proxy, Traefik, Monitoring (VictoriaMetrics/-Logs, Grafana, logchef), Mealie, Grist, OpenTodo, OpenTodoFamily, PostgreSQL | Zentrale Senke für Metriken und Logs aller Hosts; Secure Boot mit lanzaboote: UEFI (Proxmox-OVMF bei realtox), eigener PK/KEK offline in sops (`hosts/grammi/secureboot-{pk,kek}.yaml`), nur der db-Schlüssel des Hosts eingerollt, keine Microsoft-Schlüssel; seit 2026-12-15 an (user), Setup Mode aus, per SSH geprüft (#418) |
| zummi | NixOS, gemietete VM | Pocket ID (`auth.homelab.example`) – Login für alle Dienste und NetBird | pocket-id aus nixos-unstable, nachts aktualisiert innerhalb von 3.x; Legacy-BIOS mit GRUB, kein Secure Boot (#418) |
| aldrin | NixOS, gemietete VM | Garage S3 (`s3.aldrin.homelab.example`), `garage-ui`, Backup-Ziel für restic, Doku-Site (`doku`), Immich Public Proxy (`fotos` von außen), OpenCloud (`cloud`), Chhoto URL (`short.homelab.example`) | Eigenes garage-ui-Paket aus dem Upstream (`pkgs/garage-ui.nix`, seit 0.13.0 kein Fork mehr); Secure Boot mit lanzaboote: UEFI (Proxmox-OVMF bei realtox), eigener PK/KEK offline in sops (`hosts/aldrin/secureboot-{pk,kek}.yaml`), nur der db-Schlüssel des Hosts eingerollt, keine Microsoft-Schlüssel; seit 2026-12-15 an (user), Setup Mode aus, per SSH geprüft (#418) |
| sunni | NixOS, gemietete VM (eth-fra) | Mail: Stalwart für homelab.example, personal.example und family.example (ersetzt mailbox.org, #853) | Der Backup-MX ist Postfix auf aldrin; vTPM vorhanden, aber ungenutzt, kein LUKS (Entscheidung 2026-12-05); den Vertrag nennt das [Inventar](inventory.md) |
| gw-remote | NixOS-Container in der Konfiguration von aldrin (`containers.gw-remote`, `hosts/gw-remote/`) | OpenVPN-Server für den Router ER7206 am Remote-Standort, NetBird-Routing-Peer in dessen Netze (#84) | Keine eigene Flake-Konfiguration; fällt aus, wenn aldrin ausfällt |
| ursalia | NixOS, Bare Metal (ASRock NUC BOX-1260P) | Paperless-ngx 3 + paperless-gpt (`paperless`), HealthLog (`healthlog`), Mail-Archiver (`mail-archiver`), Vaultwarden-Pilot (`vaultwarden`), Immich (`fotos`), Karakeep (`karakeep`), Readeck (`readeck`), Atuin-Sync (`atuin`), OpenInvento (`openinvento`, Testsystem `openinvento-dev`), Bambuddy (`bambuddy`), AdGuard Home (`dns`, `adguard`), ph-intercept (`intercept`), Doku-Site (`doku`), Samba für den Scanner, Routing-Peer ins Heim-LAN, Build-Host für cuckoosegg und remote-collector, ESPHome-Build-Server für Home Assistant (nur Heim-LAN, Port 6055), Claude-Code-Brücke zum NanoKVM Go+ (nur bei Bedarf) | LUKS + btrfs via disko, TPM-Unlock, Secure Boot (lanzaboote), nur Kabel (kein WLAN seit 2026-11-02; die AX211 bleibt für Bluetooth), eigene CrowdSec-Engine nur für die NetBird-Proxy-Listener mit öffentlichen Pfaden (#503) |
| tummi | NixOS, Bare Metal (ASRock NUC BOX-1260P) | Dateien kopieren und sortieren: 8 TB auf `/data`, SMB-Freigabe „Daten“ im Mesh, ganz `/data` gesichert nach Garage auf aldrin; die Tests des KI-Agenten (VM-Tests, Container, VMs – Benutzer `agent-test`, siehe [gusto](gusto.md#agent-gate)) | Aufbau wie ursalia (disko, TPM-Unlock, Secure Boot), WLAN mit Kabel als Fallback, keine Dienste nach außen |
| cuckoosegg | NixOS, VM auf dem Hackspace-Proxmox | NetBird-Routing-Peer in die Hackspace-Netze | Gruppe `hackspace-devices` statt `servers`, kein Repo/Deploy-Key, wird per Push deployed; Legacy-BIOS mit GRUB (Stand der Prüfung vom 2026-11-17), kein Secure Boot (#418) |
| remote-collector | NixOS, Bare Metal (Acer Veriton N4680GT) am Remote-Standort | Syslog und Metriken von Omada-Router und Synology der Remote, bleiben auf der Box: eigenes VictoriaMetrics, VictoriaLogs, Grafana (#622) | Aufbau wie tummi (disko, TPM-Entsperrung, Secure Boot mit lanzaboote), dazu SSH im initrd als Entsperr-Rückfall; NetBird-Gruppe `remote-appliances`, erreicht nichts im Mesh; kein Repo/Deploy-Key, wird von ursalia gepusht; nichts geht an grammi, eigenes Disk-Alerting an ntfy.sh ([Monitoring](../../operate/explanation/monitoring.md#remote-collector-alerting), #804) |
| zorlock | macOS + nix-darwin, Mac mini M6 | Ollama auf der Apple-GPU (`ollama`), genutzt von paperless-gpt | Von `modules/*.nix` nur `hotfixes.nix` (über `profiles/darwin.nix`) und `dns01-names.nix`, dazu `modules/darwin/*` (CAA-Prüfung, restic, Homebrew-Regeln, Systemtöne, Linux-Builder-VM nur bei Bedarf); FileVault-Unlock nach Reboot per LAN-SSH |
| gusto | macOS + nix-darwin + home-manager, MacBook Pro | Admin-Workstation: Deploys, Secrets, Tofu, Doku | Laptop, sshd nur für den Forced-Command-Schlüssel des Agenten, nicht überwacht; Secrets nur die Zugangsdaten der MCP-Server der Claude-App (`mcp.yaml`); Apps als Homebrew-Casks, NetBird als offizielle App – siehe [gusto](gusto.md) und [macOS-Hosts](../explanation/macos-hosts.md) |

## Alle Hosts des Inventars { #inventory-hosts }

Erzeugt aus `inventory.json`: Ein Host, der dort dazukommt, erscheint hier (die Doku-Prüfung scheitert, wenn einer fehlt). Die Tabelle oben sagt, was die Hosts tun, die dieser Flake konfiguriert; diese hier listet jedes Gerät des Inventars, auch Router, Access Points und Appliances. Die öffentliche Seite zeigt hier das Beispiel-Lab, wie in der [Lagekarte](../../network/reference/lab-map.md).

| Host | Art | Wofür | Kritikalität | Verwaltet |
| --- | --- | --- | --- | --- |
| <span id="inv-host-club-vm"></span>`club-vm` | `vm` |  |  | ja |
| <span id="inv-host-kvm"></span>`kvm` | `kvm` |  | lab | nein |
| <span id="inv-host-laptop"></span>`laptop` | `laptop` |  | lab | ja |
| <span id="inv-host-nas"></span>`nas` | `nas` |  |  | ja |
| <span id="inv-host-pve"></span>`pve` | `hypervisor` |  |  | nein |
| <span id="inv-host-router"></span>`router` | `router` |  | core | nein |
| <span id="inv-host-vps"></span>`vps` | `vm` |  | core | ja |

Weiter mit: [Inhalt von hosts/&lt;host&gt;/](host-directory.md).
