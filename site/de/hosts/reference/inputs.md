# Inputs und ihre Pins

Nur `nixpkgs` und `nixpkgs-unstable` laufen im nächtlichen Auto-Upgrade mit (`services.gitDeploy.prebuild.updateInputs` in `modules/deploy.nix`, aktualisiert von ursalia für alle Hosts). Alles, was bei einem kaputten Release das ganze Lab aussperren würde, ist separat gepinnt und wird von Hand gebumpt.

Jeder von Hand gebumpte Pin hat einen Alarm, der sagt, wann er dran ist ([#553](https://github.com/admin/nixlab/issues/553)), siehe [Monitoring](../../operate/explanation/monitoring.md):

- `PinnedPackageNewerRelease`, eine Woche nach einem neueren Upstream-Release: die Pakete der nixpkgs-Pins einzelner Dienste (außer Pocket ID), die Container-Pins und die OpenTofu-Provider (`modules/pinned-releases.nix`).
- `PinnedPackageBranchNewer`, eine Woche nachdem der gepinnte Zweig eine neuere Version bekommen hat: Pocket ID, das bewusst dem Stable-Zweig folgt; Upstream ist ihm daher fast den ganzen Release-Zyklus voraus.
- `FlakeInputNewerTag`, eine Woche nach einem neueren Tag: die per Tag gepinnten Inputs (`modules/flake-input-tags.nix`). Bis dahin hat ursalia meist schon einen Pull Request dafür geöffnet, siehe unten; der Alarm bleibt das Netz für einen liegengebliebenen.
- `FlakeInputBehind`, nach 14 Tagen: die an einem Zweig festgeschriebenen Inputs, während der Zweig weitergegangen ist (`modules/flake-input-lag.nix`).

| Input | Branch / Tag | Wer nutzt es | Nachts mit? | Ablauf |
| --- | --- | --- | --- | --- |
| `nixpkgs` | nixos-26.11 | alle NixOS-Hosts | ja | – |
| `nixpkgs-unstable` | nixos-unstable | ursalia (claude-code für die KVM-Brücke) | ja | keiner, solange die Brücke ein aktuelles claude-code braucht (Stable hinkt weit hinterher) |
| `sops-nix` | main | alle | nein – von Hand, Diff gelesen (läuft als root mit allen Secrets) | – |
| `nixpkgs-netbird` | nixos-unstable | NetBird-Server und die Clients der NixOS-Hosts und von zorlock (gusto: `netbirdio-tap`) | nein – bei einem Sicherheitshinweis, für eine benötigte Funktion oder zwei Minor-Versionen Rückstand, sonst höchstens monatlich; NetBird-VM-Tests, Postgres-Dump, Server zuerst, dann Clients ([#293](https://github.com/admin/nixlab/issues/293)) | keins – stabile Branches bekommen nach der Abzweigung kein neueres NetBird |
| `nixpkgs-pocketid` | nixos-26.11 | zummi (pocket-id-Paket) | nein | keiner – der IdP bleibt absichtlich aus dem nächtlichen Update; der Pin folgt `nixpkgs` zu jedem neuen Release-Zweig, und der zummi-Build schlägt fehl, solange er auf einem anderen Release steht |
| `nixpkgs-stalwart` | nixos-unstable | sunni: `stalwart-cli` und die Basis des Stalwart-Pakets (`pkgs/stalwart-sendas.nix`) | nein – von Hand; die Server-Version von sunni wechselt in `pkgs/stalwart-sendas.nix`, nach Lesen der Release Notes | zurück auf den Release-Zweig, sobald er mindestens die laufende Version hat |
| `stalwart-module` | Commit eines offenen nixpkgs-PRs (`flake = false`) | sunni: das NixOS-Modul für Stalwart 1.x aus [NixOS/nixpkgs#552103](https://github.com/NixOS/nixpkgs/pull/552103); das von nixpkgs schreibt noch die Konfiguration von 0.15 | nein | sobald der PR im Release-Zweig ist, dem `nixpkgs` folgt |
| `disko` | main | ursalia, tummi, remote-collector (alle Mounts) | nein | – |
| `lanzaboote` | Tag | ursalia, tummi, aldrin, grammi, remote-collector (Secure Boot) | nein | – |
| `textfile-metrics` | Tag (eigener öffentlicher Flake) | alle NixOS-Hosts: die abgeschotteten Textfile-Writer, ihr Sandbox-Profil und die einzelnen Writer; die anderen eigenen Flakes unten bauen darauf auf | nein – per Tag, `just bump textfile-metrics <tag>`, signierter Commit | – |
| `restic-verified` | Tag (eigener öffentlicher Flake) | restic-Module der NixOS-Hosts und von zorlock: Prüfung, S3-Jobs, btrfs-Snapshots | nein – per Tag, `just bump restic-verified <tag>` | – |
| `git-deploy` | Tag (eigener öffentlicher Flake) | das Pull-Deploy jedes Hosts: das signaturgeprüfte nächtliche Update, sein Prebuild und der Weg zurück | nein – per Tag, `just bump git-deploy <tag>`; nie in den nächtlichen `updateInputs` | – |
| `maintenance-mode` | Tag (eigener öffentlicher Flake) | Hosts mit nginx oder Traefik: Wartungsmodus und Fehlerseiten | nein – per Tag, `just bump maintenance-mode <tag>` | – |
| `crowdsec-waf` | Tag (eigener öffentlicher Flake) | die öffentlichen Hosts: die CrowdSec-AppSec-WAF für nginx und Traefik (`modules/waf-lab.nix`) | nein – per Tag, `just bump crowdsec-waf <tag>` | – |
| `s3-binary-cache` | Tag (eigener öffentlicher Flake) | Hosts, die den S3-Binary-Cache nutzen: Substituter, Zugangsdaten, Upload-Werkzeug | nein – per Tag, `just bump s3-binary-cache <tag>` | – |
| `netbird-extras` | Tag (eigener öffentlicher Flake) | die Exit-Nodes (aldrin, zummi), der Forward-Filter und grammis Gruppen-Sync | nein – per Tag, `just bump netbird-extras <tag>` | – |
| `netbird-server` | Tag (eigener öffentlicher Flake) | grammi: der kombinierte NetBird-Server, der Reverse Proxy und der Upload-Server für Debug-Bundles (`hosts/grammi/netbird*.nix`); die NetBird-Pakete bleiben aus `nixpkgs-netbird` | nein – per Tag, `just bump netbird-server <tag>` | – |
| `nixos-agent-gate` | Tag (eigener öffentlicher Flake) | tummi und grammi: die Benutzer des Agenten zum Testen und Lesen und das VM-Modul (`hosts/tummi/agent-test.nix`, `hosts/grammi/agent-read.nix`, `modules/agent-vm-lab.nix`); gusto: das Agent-Gate (`hosts/gusto/agent-gate.nix`); seine Darwin-Inputs folgen `nixpkgs-darwin` und `nix-darwin` | nein – per Tag, `just bump nixos-agent-gate <tag>` | – |
| `homelab-inventory` | Tag (eigener öffentlicher Flake) | Validator des Inventars, Software-Sicht, `inventory-collect` und die Lab-Karte, bei der Auswertung von jedem Host gelesen | nein – per Tag, `just bump homelab-inventory <tag>` | – |
| `dnscontrol` | Tag (eigener öffentlicher Flake) | alle NixOS-Hosts: DNS-Einträge aus den Host-Konfigurationen, für DNSControl nach `dns/generated.js` geschrieben | nein – per Tag, `just bump dnscontrol <tag>` | – |
| `intel-gpu-metrics` | Tag (eigener öffentlicher Flake) | ursalia: Intel-GPU-Last aus `intel_gpu_top` als Textfile-Metriken | nein – per Tag, `just bump intel-gpu-metrics <tag>` | – |
| `bitkasten-fetch` | Tag (eigener öffentlicher Flake) | ursalia: holt Dokumente nach Paperless (`hosts/ursalia/bitkasten.nix`) | nein – per Tag, `just bump bitkasten-fetch <tag>` | – |
| `shelly-cert-push` | Tag (eigener öffentlicher Flake) | ursalia: Let's-Encrypt-Zertifikate für die Shelly-Geräte (`hosts/ursalia/shelly-cert-push.nix`) | nein – per Tag, `just bump shelly-cert-push <tag>` | – |
| `disk-rescue` | Tag (eigener öffentlicher Flake) | tummi: bildet alte Platten einmal mit ddrescue ab und hängt die Abbilder schreibgeschützt ein | nein – per Tag, `just bump disk-rescue <tag>` | – |
| `testbed` | Tag (eigener öffentlicher Flake) | nur Checks, kein Host: OIDC-Provider, Reverse Proxies, Datenbanken und ein Browser als NixOS-VM-Tests (`tests/testbed/`) | nein – per Tag, `just bump testbed <tag>` | – |
| `nixpkgs-darwin`, `nix-darwin` | nixpkgs-26.11, nix-darwin-26.11 | zorlock, gusto | ja – ursalias Prebuild, optionale Gruppe `darwin`: erst wenn die Systeme beider Macs auf zorlock gebaut haben | – |
| `home-manager` | release-26.11 | gusto (Dotfiles) | ja – in der Gruppe `darwin`, mit `nix-darwin` | – |
| `nix-homebrew` | main | Macs mit Homebrew (gusto): das Modul, das Homebrew installiert | nein – `just mac-upgrade` | – |
| `homebrew-core`, `homebrew-cask` | main (`flake = false`) | Macs mit Homebrew: die festgeschriebenen Taps | nein – `just mac-upgrade` | – |
| `netbirdio-tap` | main (`flake = false`) | gusto: NetBird-App (Cask `netbird-ui`) | nein – `just mac-upgrade` | – |
| `stablyai-orca-tap` | main (`flake = false`) | gusto: Orca (Cask `orca`), gepinnt von `apps` | nein – `just mac-upgrade` | – |
| `darwin-apps` | Tag (eigener öffentlicher Flake) | die Macs: Software als Daten (`apps.json`), die Homebrew-Regeln, das Werkzeug `apps`, `darwin-rebuild-guard` | nein – per Tag, `just bump darwin-apps <tag>` | – |
| `admin-formulae-tap` | main (`flake = false`) | gusto: universal-clipboard-doctor (eigener Homebrew-Tap) | nein – `just mac-upgrade` | – |
| `timothefcn-tap` | main (`flake = false`) | gusto: rbw-ng, der Client des Vaultwarden-Piloten (Homebrew-Tap) | nein – `just mac-upgrade` | – |
| `yetidevworks-drydock-tap` | main (`flake = false`) | gusto: drydock (Homebrew-Tap), gepinnt von `apps` | nein – `just mac-upgrade` | – |
| `hyprmac` | main | gusto: der Tiling-Fenstermanager HyprMac und sein home-manager-Modul; die App aktualisiert sich nur über `just mac-upgrade` | nein – `just mac-upgrade` | – |
| `proxmark5` | Tag (eigener öffentlicher Flake) | gusto: Client und Firmware für den Proxmark5 (`proxmark3-pm5`) und die BLE-Brücke für macOS (`pm5-ble-bridge`), über `pkgs/default.nix` | nein – per Tag, `just bump proxmark5 <tag>`; neue Firmware muss danach geflasht werden | – |
| `phos5gui` | Tag (eigener öffentlicher Flake) | gusto: Phos5GUI, die Desktop-GUI für den Proxmark5 (`phos5gui`), auf `proxmark3-pm5` aus `proxmark5`, über `pkgs/default.nix` | nein – per Tag, `just bump phos5gui <tag>` | – |
| `pyproject-nix`, `uv2nix`, `pyproject-build-systems` | main | gusto: bauen die Python-MCP-Server der Claude-App aus ihrer `uv.lock` (`pkgs/uv-mcp.nix`) | nein – von Hand mit Blick auf den Diff (`nix flake update pyproject-nix uv2nix pyproject-build-systems`) | – |
| `arkkvm-mcp-src` | main (`flake = false`) | gusto: Quelle des MCP-Servers für ArkKVM (öffentliches Repo) | nein – von Hand (`nix flake update arkkvm-mcp-src`) | – |

Bei einem per Tag gepinnten Input steht hier keine Version: Sie steht nur in `flake.nix`, wo ein Bump sie ändert.

Die absichtlich von Hand gebumpten Pins (`nixpkgs-netbird` und `nixpkgs-stalwart`, beide auf nixos-unstable, wo möglich auf der Revision von `nixpkgs-unstable`) bewegen sich jeweils an ihrem eigenen Tag; die Pins für OpenCloud, Karakeep und Readeck sowie `nixpkgs-next` und `nixpkgs-immich` endeten mit dem Wechsel auf 26.11 ([#434](https://github.com/admin/nixlab/issues/434), [#1093](https://github.com/admin/nixlab/issues/1093)); ein Bump landet, wo die gewünschte Version dort vorhanden ist, auf einer Revision, die ein anderer von ihnen schon hat – eine Revision weniger auszuwerten, eine Kopie jeder Bibliothek weniger in den Closures. Hosts und Module lesen einen Pin als `inputs.<pin>.legacyPackages.${system}` ([#17](https://github.com/admin/nixlab/issues/17), [#315](https://github.com/admin/nixlab/issues/315)).

**Bump-Pull-Requests für die per Tag gepinnten Inputs** ([#837](https://github.com/admin/nixlab/issues/837)): Jeden Sonntag um 10:00, nach dem nächtlichen Prebuild, sieht sich ursalias Job `bump-prs` (`modules/bump-prs.nix`) jeden Input von `admin` oder `nix-community` an, der per Versions-Tag gepinnt ist. Für jeden mit neuerem Tag pusht er einen Branch `bump/<input>-<tag>` – Tag in `flake.nix` geändert, `nix flake update <input>`, alle NixOS-Hosts gebaut, `nix flake check --no-build` – und öffnet einen Pull Request mit den Upstream-Commits und -Dateien. Nichts wird automatisch gemergt: Diff lesen und mit `just merge bump/<input>-<tag>` mergen (lanzaboote berührt Secure Boot, eigene Tags ändern Code).

- Eigene Tags müssen annotiert und mit einem Schlüssel signiert sein, den GitHub verifiziert hat, wie bei `just bump`; sonst gibt es keinen PR und `BumpPrFailed` meldet sich. lanzabootes Tags sind nicht signiert: Ein annotierter Tag reicht, der PR sagt, dass die Signatur nicht verifiziert ist.
- Ist `main` weitergelaufen, baut der nächste Lauf den Branch darauf neu und aktualisiert denselben PR – aber nur, solange jeder Commit darauf vom Job selbst stammt; ein Branch, auf den jemand gepusht hat, bleibt unangetastet. Vor einem Merge frischt `systemctl start bump-prs` auf ursalia ihn sofort auf.
- Ein neuerer Tag schließt den PR des älteren und löscht dessen Branch. Scheitert ein Host oder ein Check, wird der PR als Entwurf geöffnet; er wird wieder bereit, sobald ein Neubau durchgeht.
- Der Job baut nur auf einem verifizierten `main` (dieselbe Signaturprüfung wie das nächtliche Upgrade). Sein Token (`hosts/ursalia/bump-prs.yaml`) ist fein abgestimmt, nur für `admin/nixlab`: Contents und Pull requests, Lesen und Schreiben. Anlegen über das vorausgefüllte Formular im Kommentar von `just bump-prs-token`, kopieren, `just bump-prs-token`, Datei committen, ursalia deployen.
- Derselbe Job öffnet Pull Requests für die [Container-Image-Pins](../../services/how-to/container-images.md#pull-requests).
- Metriken und Alarme: `BumpPrsStale` (15 Tage kein vollständiger Lauf), `BumpPrFailed`; Panels „Bump pull requests“ in der Host-Übersicht.

**Die Darwin-Inputs ziehen mit dem nächtlichen Prebuild mit** ([#837](https://github.com/admin/nixlab/issues/837)): `nixpkgs-darwin`, `nix-darwin` und `home-manager` sind die optionale Gruppe `darwin` von ursalias Prebuild (`services.gitDeploy.prebuild.optionalGroups`, git-deploy v0.3.0). Nachdem die NixOS-Hosts gebaut und geprüft sind, aktualisiert ursalia diese drei und baut `darwinConfigurations.<mac>.system` für jeden Mac auf zorlock, als zorlocks Benutzer `nix-builder` – für dessen Daemon nicht vertrauenswürdig, sein einziger Schlüssel (`just darwin-builder-key`, `hosts/ursalia/darwin-builder.yaml`) startet nur `nix-daemon --stdio` und nur aus dem Mesh (`modules/darwin/nix-build-user.nix`). Die Ergebnisse kommen zurück und mit dem Rest in den Lab-Cache. Antwortet zorlock nicht oder baut ein Mac nicht, bleiben nur diese drei Inputs stehen, der Rest des Locks zieht weiter; `GitDeployPrebuildGroupBehind` meldet sich nach 3 Tagen (bei einer Gruppe, die noch nie gebaut hat, schon in der ersten fehlgeschlagenen Nacht), Panel „Prebuild input groups“ im Hosts-Überblick. Auf den Macs heißt das: `git pull`, dann `just mac-switch`, kein `nix flake update` mehr von Hand. zorlock substituiert auch aus dem Lab-Cache (`modules/darwin/nix-cache-lab.nix`, der Leseschlüssel aus `secrets/nix-cache.yaml` über sops), gusto ebenso ([#1083](https://github.com/admin/nixlab/issues/1083)).

Die Homebrew-Inputs sind der Grund, warum ein Cask eine feste Version hat: Mit `mutableTaps = false` kann Homebrew seine Taps nicht selbst aktualisieren, siehe [macOS-Hosts](../explanation/macos-hosts.md).

`nix flake check` prüft zusätzlich, dass `hosts/grammi/dashboards/hosts/topology.json` zu dem passt, was `topology.nix` gerade erzeugt – ein neuer Exporter ohne `just topology` lässt den Check fehlschlagen – und dass die Tabelle oben für jeden Root-Input aus `flake.nix` eine Zeile hat, in beiden Sprachen, und keine für einen Input, den es nicht mehr gibt (`inputs-docs` in `checks/eval.nix`).

Weiter mit: [gusto – die Admin-Workstation](gusto.md).
