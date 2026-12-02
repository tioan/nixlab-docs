# Inputs und ihre Pins

Nur `nixpkgs` und `nixpkgs-unstable` laufen im nächtlichen Auto-Upgrade mit (`services.gitDeploy.prebuild.updateInputs` in `modules/deploy.nix`, aktualisiert von ursalia für alle Hosts). Alles, was bei einem kaputten Release das ganze Lab aussperren würde, ist separat gepinnt und wird von Hand gebumpt.

Jeder von Hand gebumpte Pin hat einen Alarm, der sagt, wann er dran ist ([#553](https://github.com/admin/nixlab/issues/553)), siehe [Monitoring](../explanation/monitoring.md):

- `PinnedPackageNewerRelease`, eine Woche nach einem neueren Upstream-Release: die Pakete der nixpkgs-Pins einzelner Dienste (außer Pocket ID), die Container-Pins und die OpenTofu-Provider (`modules/pinned-releases.nix`).
- `PinnedPackageBranchNewer`, eine Woche nachdem der gepinnte Zweig eine neuere Version bekommen hat: Pocket ID, das bewusst dem Stable-Zweig folgt; Upstream ist ihm daher fast den ganzen Release-Zyklus voraus.
- `FlakeInputNewerTag`, eine Woche nach einem neueren Tag: die per Tag gepinnten Inputs (`modules/flake-input-tags.nix`).
- `FlakeInputBehind`, nach 14 Tagen: die an einem Zweig festgeschriebenen Inputs, während der Zweig weitergegangen ist (`modules/flake-input-lag.nix`).

| Input | Branch / Tag | Wer nutzt es | Nachts mit? | Ablauf |
| --- | --- | --- | --- | --- |
| `nixpkgs` | nixos-26.05 | alle NixOS-Hosts | ja | – |
| `nixpkgs-unstable` | nixos-unstable | grammi (Grist), ursalia (Paperless 3.x, claude-code), aldrin (Immich Public Proxy), zorlock (mactop), docs-site (Zensical) | ja | pro Paket mit dem Release-Wechsel, der es liefert (erwartet: 26.11) |
| `sops-nix` | main | alle | nein – von Hand, Diff gelesen (läuft als root mit allen Secrets) | – |
| `nixpkgs-netbird` | nixos-unstable | NetBird-Server und die Clients der NixOS-Hosts und von zorlock (gusto: `netbirdio-tap`) | nein – Server zuerst, dann Clients | sobald Stable `netbird-server` und das Dashboard jeweils mindestens in der laufenden Version liefert (beim Wechsel auf 26.11 prüfen); dann Server und diese Clients zusammen |
| `nixpkgs-pocketid` | nixos-26.05 | zummi (pocket-id-Paket) | nein | keiner – der IdP bleibt absichtlich aus dem nächtlichen Update; der Pin folgt `nixpkgs` zu jedem neuen Release-Zweig, und der zummi-Build schlägt fehl, solange er auf einem anderen Release steht |
| `nixpkgs-opencloud` | nixos-unstable | aldrin (OpenCloud-Paket) | nein – OpenCloud lässt sich nicht downgraden | sobald Stable die laufende Version erreicht (der aldrin-Build warnt) |
| `nixpkgs-immich` | nixos-unstable | ursalia (Immich-Modul und -Paket) | nein – Migrationen gehen nur vorwärts, Release-Notes lesen | sobald Stable Immich 3.x mindestens in der laufenden Version liefert (erwartet: 26.11) |
| `nixpkgs-karakeep` | nixos-unstable | ursalia (Karakeep-Paket) | nein – SQLite-Migrationen gehen nur vorwärts, Release-Notes lesen | sobald Stable mindestens die laufende Version liefert (erwartet: 26.11) |
| `nixpkgs-readeck` | nixos-unstable | ursalia (Readeck-Paket) | nein – SQLite-Migrationen gehen nur vorwärts, Changelog lesen | sobald Stable mindestens die laufende Version liefert (erwartet: 26.11) |
| `disko` | main | ursalia, tummi, remote-collector (alle Mounts) | nein | – |
| `lanzaboote` | v1.2.0 | ursalia, tummi, remote-collector (Secure Boot) | nein | – |
| `textfile-metrics` | v0.1.0 (eigener öffentlicher Flake) | alle NixOS-Hosts: die abgeschotteten Textfile-Writer, ihr Sandbox-Profil und die einzelnen Writer; die anderen eigenen Flakes unten bauen darauf auf | nein – per Tag, `just bump textfile-metrics <tag>`, signierter Commit | – |
| `restic-verified` | v0.2.0 (eigener öffentlicher Flake) | restic-Module der NixOS-Hosts und von zorlock: Prüfung, S3-Jobs, btrfs-Snapshots | nein – per Tag, `just bump restic-verified <tag>` | – |
| `git-deploy` | v0.2.1 (eigener öffentlicher Flake) | das Pull-Deploy jedes Hosts: das signaturgeprüfte nächtliche Update, sein Prebuild und der Weg zurück | nein – per Tag, `just bump git-deploy <tag>`; nie in den nächtlichen `updateInputs` | – |
| `maintenance-mode` | v0.1.0 (eigener öffentlicher Flake) | Hosts mit nginx oder Traefik: Wartungsmodus und Fehlerseiten | nein – per Tag, `just bump maintenance-mode <tag>` | – |
| `s3-binary-cache` | v0.1.0 (eigener öffentlicher Flake) | Hosts, die den S3-Binary-Cache nutzen: Substituter, Zugangsdaten, Upload-Werkzeug | nein – per Tag, `just bump s3-binary-cache <tag>` | – |
| `netbird-extras` | v0.1.0 (eigener öffentlicher Flake) | die Exit-Nodes (aldrin, zummi), der Forward-Filter und grammis Gruppen-Sync | nein – per Tag, `just bump netbird-extras <tag>` | – |
| `netbird-server` | v0.1.0 (eigener öffentlicher Flake) | grammi: der kombinierte NetBird-Server, der Reverse Proxy und der Upload-Server für Debug-Bundles (`hosts/grammi/netbird*.nix`); die NetBird-Pakete bleiben aus `nixpkgs-netbird` | nein – per Tag, `just bump netbird-server <tag>` | – |
| `homelab-inventory` | v0.1.0 (eigener öffentlicher Flake) | Validator des Inventars, Software-Sicht, `inventory-collect` und die Lab-Karte, bei der Auswertung von jedem Host gelesen | nein – per Tag, `just bump homelab-inventory <tag>` | – |
| `intel-gpu-metrics` | v0.1.0 (eigener öffentlicher Flake) | ursalia: Intel-GPU-Last aus `intel_gpu_top` als Textfile-Metriken | nein – per Tag, `just bump intel-gpu-metrics <tag>` | – |
| `disk-rescue` | v0.1.0 (eigener öffentlicher Flake) | tummi: bildet alte Platten einmal mit ddrescue ab und hängt die Abbilder schreibgeschützt ein | nein – per Tag, `just bump disk-rescue <tag>` | – |
| `nixpkgs-darwin`, `nix-darwin` | 26.05-darwin | zorlock, gusto | nein (kein Auto-Upgrade) | – |
| `home-manager` | release-26.05 | gusto (Dotfiles) | nein – zusammen mit `nix-darwin` | – |
| `nix-homebrew` | main | Macs mit Homebrew (gusto): das Modul, das Homebrew installiert | nein – `just mac-upgrade` | – |
| `homebrew-core`, `homebrew-cask` | main (`flake = false`) | Macs mit Homebrew: die festgeschriebenen Taps | nein – `just mac-upgrade` | – |
| `netbirdio-tap` | main (`flake = false`) | gusto: NetBird-App (Cask `netbird-ui`) | nein – `just mac-upgrade` | – |
| `stablyai-orca-tap` | main (`flake = false`) | gusto: Orca (Cask `orca`), gepinnt von `apps` | nein – `just mac-upgrade` | – |
| `darwin-apps` | v0.1.0 (eigener öffentlicher Flake) | die Macs: Software als Daten (`apps.json`), die Homebrew-Regeln, das Werkzeug `apps`, `darwin-rebuild-guard` | nein – per Tag, `just bump darwin-apps <tag>` | – |
| `yetidevworks-drydock-tap` | main (`flake = false`) | gusto: drydock (Homebrew-Tap), gepinnt von `apps` | nein – `just mac-upgrade` | – |
| `hyprmac` | main | gusto: der Tiling-Fenstermanager HyprMac und sein home-manager-Modul; die App aktualisiert sich nur über `just mac-upgrade` | nein – `just mac-upgrade` | – |
| `proxmark5` | v0.1.0 (eigener öffentlicher Flake) | gusto: Client und Firmware für den Proxmark5 (`proxmark3-pm5`) und die BLE-Brücke für macOS (`pm5-ble-bridge`), über `pkgs/default.nix` | nein – per Tag, `just bump proxmark5 <tag>`; neue Firmware muss danach geflasht werden | – |
| `pyproject-nix`, `uv2nix`, `pyproject-build-systems` | main | gusto: bauen die Python-MCP-Server der Claude-App aus ihrer `uv.lock` (`pkgs/uv-mcp.nix`) | nein – von Hand mit Blick auf den Diff (`nix flake update pyproject-nix uv2nix pyproject-build-systems`) | – |
| `arkkvm-mcp-src`, `feedbin-mcp-src` | main (`flake = false`) | gusto: Quellen der MCP-Server für ArkKVM und Feedbin (öffentliche Forks) | nein – von Hand (`nix flake update arkkvm-mcp-src feedbin-mcp-src`) | – |

Die absichtlich von Hand gebumpten unstable-Pins (`nixpkgs-netbird`, `-opencloud`, `-immich`) bewegen sich jeweils an ihrem eigenen Tag; ein Bump landet, wo die gewünschte Version dort vorhanden ist, auf einer Revision, die ein anderer von ihnen schon hat – eine Revision weniger auszuwerten, eine Kopie jeder Bibliothek weniger in den Closures. Hosts und Module lesen einen Pin als `inputs.<pin>.legacyPackages.${system}` ([#17](https://github.com/admin/nixlab/issues/17), [#315](https://github.com/admin/nixlab/issues/315)).

Die Homebrew-Inputs sind der Grund, warum ein Cask eine feste Version hat: Mit `mutableTaps = false` kann Homebrew seine Taps nicht selbst aktualisieren, siehe [macOS-Hosts](../explanation/macos-hosts.md).

`nix flake check` prüft zusätzlich, dass `hosts/grammi/dashboards/topology.json` zu dem passt, was `topology.nix` gerade erzeugt – ein neuer Exporter ohne `just topology` lässt den Check fehlschlagen.
