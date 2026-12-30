# Repository-Struktur

Ein Flake, `nixosConfigurations` für sieben Hosts plus `darwinConfigurations` für die beiden Macs (zorlock, gusto) und eine `devShell` zum Arbeiten am Repo. Jeder Host entsteht über `mkHost` bzw. `mkDarwin` (`lib/hosts.nix`) aus seinen Profilen (`profiles/*.nix`) und den Modulen, die nur er hat; ein Profil, das er nicht importiert, fehlt mit Begründung im Kommentar daneben.

| Pfad | Inhalt |
| --- | --- |
| `flake.nix` / `flake.lock` | Inputs, Host-Definitionen, Pakete |
| `lib/outputs/` | Die `lib.*`-Outputs des Flakes (`lib.inventory`, `lib.topology`, `lib.hostRoles`, …), je eine Datei |
| `checks/` | Die `checks` des Flakes nach Kosten: `eval.nix` (reine Auswertung), `builds.nix` (kleine Builds), `vm.nix` (NixOS-VM-Tests) |
| `lib/hosts.nix` | `mkHost` und `mkDarwin`: Profile + eigene Module + `hosts/<host>/configuration.nix`, Modul-Argumente `inputs` und `inventory` |
| `profiles/` | Modullisten, die mehrere Hosts teilen: `common`, `pulled`, `public-vm`, `services`, `home-nuc`, `docs-site`, `darwin` |
| `modules/` | Die von den Hosts geteilten Module, je eine Datei; was jedes tut und welche Optionen es hat: [Module](../../services/reference/modules.md) |
| `modules/darwin/` | Für die Macs: `apps-lab.nix` (der Lab-Teil des Inputs `darwin-apps`: Homebrew-Richtlinie und Apps-Datei) und `sounds.nix` für beide, auf zorlock dazu `acme-caa.nix` und `restic-lab.nix` |
| `hosts/gusto/` | Die Workstation: `configuration.nix` (System, Casks, macOS-Einstellungen), `home.nix` und `ssh.nix` (home-manager), `ssh/*.pub` (öffentliche Hälften der 1Password-SSH-Schlüssel) |
| `.envrc` | direnv: lädt die devShell des Flakes (sops, age, tofu, …) im Checkout |
| `hosts/<host>/` | `configuration.nix`, Hardware, Dienst-Module, sops-Dateien (`secrets.yaml`, `netbird.yaml`, `desec.yaml`) |
| `pkgs/` | Eigene Pakete, einmal in `pkgs/default.nix` aufgeführt: auf jedem Host als `pkgs.nixlab.<name>` (`overlays.default` des Flakes), am Arbeitsplatz als `nix build .#<name>`. Hosts rufen keine Paketdatei selbst auf (`checks.own-packages`) |
| `terraform/netbird/` | OpenTofu: NetBird-Account, Policies, DNS-Zonen, Reverse-Proxy-Dienste, Personen/Gruppen (inkl. Pocket ID) |
| `terraform/desec-tokens/` | OpenTofu: eng gescopte deSEC-Tokens pro Host für DNS-01 |
| `terraform/github/` | OpenTofu: die Repos `nixlab` (privat) und `nixlab-docs` (öffentlich), Deploy-Keys pro Host |
| `terraform/garage/` | OpenTofu: Buckets, Keys und Rechte in Garage auf aldrin (Lifecycle-Regeln von Hand) |
| `topology.nix` | Generiert das Topologie-Dashboard für Grafana aus den Host-Configs |
| `inventory.json` / `lib/inventory-lab.nix` | Lab-Inventar (jede Maschine: Art, Site, Uplink, Beziehungen, Entsperren) und seine Prüfung, siehe [Inventar](../../hosts/reference/inventory.md) |
| `inventory.schema.json` | JSON-Schema zum Bearbeiten von `inventory.json`, generiert |
| `tests/` | Tests, die `nix flake check` auswertet (`inventory-lab.nix`) |
| `justfile` / `just/` | Alle Bedienabläufe (`just --list`): das `justfile` hält die gemeinsamen Einstellungen (`hosts`, `mesh`) und importiert `just/<Bereich>.just` – deploy, mac, inventory, docs, tests, tofu (desec-\*, …), netbird-\*, secrets, dns-\*; längere Shell steht in `scripts/` |
| `docs/` | Diese Projektdokumentation: Seiten unter `site/{de,en}/`, Zensical-Konfiguration, Build (`build.sh`, `site-src.sh`, `assemble.py`, `gen-reference.py`, `gen-llms.py`), Paket der privaten Site (`package.nix`) und was sie sonst von Dritten laden würde – Schriften, glightbox (`assets.nix`), Installationsanleitungen (ursalia, cuckoosegg, gusto), Upstream-Issue-Entwürfe |
| `dns/` | Öffentliche DNS-Zonen für DNSControl (`dnsconfig.js`) und die sops-verschlüsselten Zugangsdaten der Provider, siehe `dns/README.md` |
| `.sops.yaml` | age-Empfänger pro Host, `admin` (Offline-Recovery) und `workstation` (1Password) |

Weiter mit: [Wo ändere ich was?](where-to-change.md).
