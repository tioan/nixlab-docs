# Wo ändere ich was?

Welche Datei für welche Änderung zuständig ist, wie oft das vorkommt und was danach zu tun ist.

| Was | Wo | Wie oft | Danach |
| --- | --- | --- | --- |
| Dienst, Paket oder Option auf einem Host | `hosts/<host>/*.nix` | häufig | `just ship <host> "…"` |
| Etwas für alle Hosts | `modules/*.nix` | gelegentlich | `just ship-all "…"`; neues Modul: öffentlich oder in `docs/modules-private.txt`? |
| Name hinter dem Reverse Proxy (grammi) | `hosts/grammi/proxy-services.json`; auf einem anderen Host `terraform/netbird/proxy-names.json`, eine Ressource in `reverse-proxy.tf` und `lab.proxyBackends.<dienst>.port` neben dem Listener (`modules/proxy-backends.nix`) | selten | `just proxy-backends`, `just dns-gen`, `just dns-push`, grammi deployen, `just netbird-apply` |
| Port eines Proxy-Listeners außerhalb von grammi | das Modul des Hosts (`listenPort` o. Ä., das `lab.proxyBackends` setzt) | sehr selten | `just proxy-backends` (bis dahin scheitert der Flake-Check `proxy-backends`), Host deployen, `just netbird-apply` |
| Name nur im Mesh | die Konfiguration des Hosts: `lab.vhosts.<name>.meshOnly`, sonst `lab.meshNames` (`modules/mesh-names.nix`) | selten | `just host-roles`, `just netbird-apply`, Host deployen |
| Wer die private Doku lesen darf | Gruppe `admin-workstations` (`terraform/netbird/hackspace.tf`, Peer-Namen) | selten | `just netbird-apply`, `admin-peers.json` committen, aldrin und ursalia deployen |
| NetBird-Policies, Gruppen, Personen, Routen | `terraform/netbird/*.tf` | selten | `just netbird-plan`, `just netbird-apply` |
| Wer die Exit-Nodes nutzen darf | Pocket-ID-Gruppe `exit-nodes` (auth.homelab.example) | selten | `just netbird-apply` |
| Welche Hosts Exit-Nodes sind | `services.netbirdExitNode` in der Konfiguration des Hosts (`modules/netbird-exit-node.nix`) | sehr selten | `just host-roles`, Host deployen, `just netbird-apply` |
| Ein Host mit Push-Deploy | `services.pushDeploy.targets` in `hosts/ursalia/push-deploy.nix` (Zeitfenster je Host); `checks.push-targets` schlägt fehl, solange ein Push-Host fehlt | sehr selten | `just push-key <host>`, ursalia deployen |
| Öffentliche Adresse einer VM | `lab.publicAddress` in `hosts/<host>/configuration.nix` | sehr selten | `just public-addresses` und `just dns-gen`, committen; öffentliche VMs deployen (CrowdSec-Allowlist), `just desec-apply`, `just dns-push` |
| Öffentliche DNS-Records ([Anleitung](../../network/how-to/dns-records.md)) | die eines Hosts: `lab.dnsAliases` oder `services.dnscontrol` in seiner Konfiguration (`modules/dns-lab.nix`); die Namen des Reverse Proxys: `proxy-services.json`, `terraform/netbird/proxy-names.json`; der Rest: `dns/dnsconfig.js` | selten | `just dns-gen` (erzeugter Teil), `just dns-preview`, `just dns-push`, committen |
| Was ein deSEC-Token darf | `terraform/modules/desec-acme-tokens/` (ACME), `terraform/modules/desec-zone-token/` (DNSControl), `terraform/desec-tokens/main.tf`, `terraform/desec-remote/main.tf`; Zonen je Konto in `terraform/desec-accounts.json` | selten | `just desec-apply [konto]` |
| Repos, Deploy-Keys | `terraform/github/` | selten | `just github-plan`, `just github-apply` |
| Version eines automatisch aktualisierten Inputs | `flake.lock` | nachts automatisch | – |
| Version eines separat gepinnten Inputs | `flake.lock` (`nix flake update <input>`) | von Hand | Hosts deployen, die ihn nutzen |
| Eine Paketversion, die nixpkgs noch nicht hat (Sicherheitsfix) | `modules/hotfixes/` oder `hotfix` im Host-Modul | bei Bedarf | deployen; entfernen, sobald der Build warnt – [Paket per Hotfix fixen](../../operate/how-to/hotfix.md) |
| Ein Thema vor dem Merge auf einem Host testen | Worktree des Themas | bei Bedarf | `just try <host>`, nach dem Merge `just deploy <host>` – [Branch vor dem Merge testen](../../operate/how-to/try-branch.md) |
| Grafana-Dashboard | `hosts/grammi/dashboards/<Ordner>/*.json` | gelegentlich | grammi deployen |
| Metrik anlegen, umbenennen oder streichen | der Writer, dazu `tests/metrics/fixtures/<slug>.prom` und `tests/metrics/exceptions.nix` ([Metriknamen](../../operate/explanation/monitoring.md#metric-names)) | gelegentlich | Gate `fmt` und `check` (`metrics-lint`, `metrics-names`) |
| Topologie (neuer Host, Exporter, vHost) | `topology.nix` erzeugt sie | bei Bedarf | `just topology`, committen |
| Maschinendaten: Art, Hardware, Site, Uplink, Strom, Entsperren, Netze, Interfaces, Host-Keys | `inventory.json` | mit jedem neuen Gerät | `just inventory-collect`, `just inventory-test` ([Inventar](../../hosts/reference/inventory.md)) |
| Eine App oder ein CLI-Tool auf der Workstation | `hosts/gusto/configuration.nix` (Cask) oder `hosts/gusto/home.nix` (CLI) | bei Bedarf | `just mac-diff`, `just mac-switch` |
| Homebrew-Richtlinie der Macs | [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) (Input `darwin-apps`, `just bump darwin-apps <tag>`), eingeschaltet in `modules/darwin/apps-lab.nix` | selten | `just mac-switch` auf jedem Mac mit Homebrew |
| Versionen der Casks | `flake.lock` (Homebrew-Inputs) | von Hand | `just mac-upgrade`, committen |
| Inventar-Format (Felder, Gerätearten) | `extraSpec` in `lib/inventory-lab.nix` oder der Input `homelab-inventory` | selten | `just inventory-schema`, Testfall, Doku |
| Secrets eines Hosts | `hosts/<host>/secrets.yaml` | selten | [Secrets eintragen](../../secrets/how-to/secrets.md) |
| Diese Dokumentation | `docs/site/{de,en}/` | mit jeder Änderung | `just docs` |

Weiter mit: [Betrieb](../../operate/index.md).
