# macOS-Hosts

Zwei Maschinen in diesem Repo laufen mit macOS und nix-darwin statt NixOS: **zorlock**, der Mac mini mit Ollama, und **gusto**, das MacBook, die Admin-Workstation. Beide sind `darwinConfigurations` im selben Flake und nutzen dasselbe für macOS getestete nixpkgs (`nixpkgs-darwin`). Ansonsten sind sie Gegensätze – der eine ein Server, an dem niemand sitzt, der andere ein Laptop, der nur von einem Menschen benutzt wird – und manches ist deshalb bewusst unterschiedlich gelöst. Diese Seite erklärt, was beide teilen, wo sie sich unterscheiden und warum.

| | zorlock | gusto |
| --- | --- | --- |
| Rolle | LLM-Server (Ollama für paperless-gpt), aarch64-linux-Builder des Labs ([How-to](../how-to/aarch64-builds.md)) | Admin-Workstation: Deploys, Secrets, Tofu, Doku |
| Konfiguration | `hosts/zorlock/` | `hosts/gusto/` (System) + `home.nix`, `ssh.nix` (home-manager) |
| Gebaut und geschaltet | auf zorlock, aus `/etc/nixos` (`just mac-switch zorlock`) | auf gusto, aus der Arbeitskopie (`just mac-switch`) |
| Homebrew | aus | an – die Apps sind Casks |
| Softwareliste | in `configuration.nix` | `hosts/gusto/apps.json` – `apps`, `apps-rm` |
| home-manager | nein | ja, für admins Dotfiles |
| NetBird-Client | nix-darwin `services.netbird`, Client aus `nixpkgs-netbird` | Homebrew-Cask `netbird-ui` aus NetBirds Tap |
| NetBird-Anmeldung | Setup-Key aus sops, unbeaufsichtigt | SSO (Pocket ID) in der App |
| SSH hinein | ja, als admin, nur Schlüssel | nur der Forced-Command-Schlüssel des Agenten (`agent-gate`), sonst nichts |
| sops-Secrets | ja (Deploy-Key, deSEC-Token, NetBird-Key, WLAN) | nur der Leseschlüssel des Lab-Caches |
| Monitoring, Logs | vmagent, Vector → grammi | keins – nicht in der Topologie |
| Verfügbarkeit | immer an (`criticality: service`) | zeitweise (`kind: laptop`) |

Fast keins der `modules/*.nix` gilt für die Macs – diese Module sind für NixOS geschrieben (systemd, networkd, nginx); Ausnahmen sind `hotfixes.nix` (beide, über `profiles/darwin.nix`) und `dns01-names.nix` (zorlock). Was sich übertragen lässt, steht in der `configuration.nix` des jeweiligen Hosts in nix-darwin-Form. Gemeinsam haben beide `modules/darwin/apps-lab.nix`: die Homebrew-Richtlinie und die Apps-Datei aus unserem eigenen öffentlichen Flake [admin/nix-darwin-apps](https://github.com/tioan/nix-darwin-apps) (Input `darwin-apps`, per Tag gepinnt).

## Homebrew: eine Richtlinie für beide Macs

Manche macOS-Software gibt es nur als Homebrew-Cask, oder sie soll vom Hersteller signiert kommen: 1Password, Vivaldi, Arq, Ghostty, die NetBird-App. Die Homebrew-Richtlinie aus [admin/nix-darwin-apps](https://github.com/tioan/nix-darwin-apps) (`darwinApps.homebrew`, in `modules/darwin/apps-lab.nix` für jede `darwinConfiguration` eingeschaltet) legt sie fest (entschieden am 2026-10-21). Sie greift nur, wo ein Host `homebrew.enable = true` setzt – heute gusto; auf zorlock ändert das Modul nichts, seine System-Closure ist mit und ohne es identisch.

**Homebrew und seine Taps sind in `flake.lock` festgeschrieben.** Homebrew selbst wird nicht mit dem `curl | bash`-Skript installiert, sondern über den Input `nix-homebrew`. `homebrew-core`, `homebrew-cask` und jeder Drittanbieter-Tap sind Flake-Inputs (`flake = false`), dazu `mutableTaps = false`. Es gibt keinen Git-Checkout, den `brew update` verschieben könnte: Welche Version eines Casks ein Switch installiert, hängt allein an `flake.lock` – dieselbe Logik wie bei nixpkgs. Ein Host fügt einen Tap mit einer Zeile hinzu,

```nix
nix-homebrew.taps."netbirdio/homebrew-tap" = inputs.netbirdio-tap;
```

und `homebrew.taps` (die Liste, die nix-darwin in den Brewfile schreibt) ergibt sich daraus automatisch.

**Homebrews eigene Version kommt aus dem Pin von nix-homebrew.** nix-homebrew pinnt Homebrew selbst (7.0.11, Stand 2026-11-25), und das Lab nutzt diesen Pin: Ihn zu verschieben heißt, den Input `nix-homebrew` zu aktualisieren. Kurze Zeit hat dieses Repo Homebrew per eigenem Tag gepinnt, weil der Pin von nix-homebrew (7.0.4) hinter den Casks zurückblieb: Seit [Homebrew/brew#24369](https://github.com/Homebrew/brew/pull/24369) (2026-10-27) schreibt homebrew-cask `zap :not_required`, das erst Homebrew 7.0.11 versteht ([Homebrew/brew#24315](https://github.com/Homebrew/brew/pull/24315)) – mit 7.0.4 brach `brew bundle` bei `android-platform-tools` ab. Dieses Override ist weg, seit nix-homebrew selbst 7.0.11 pinnt (admin/nixlab#8). Braucht ein Cask wieder ein neueres Homebrew, ist der Rückweg ein Input auf einem Release-Tag plus `nix-homebrew.inputs.brew-src.follows`.

**Ein Switch tut, was in der Konfig steht – und sonst nichts.**

- `onActivation.autoUpdate = false`: kein `brew update` beim Switch.
- `onActivation.upgrade = false`: auch kein `brew upgrade` beim Switch; ein installierter Cask bleibt auf seiner Version, bis er gezielt aktualisiert wird.
- `onActivation.cleanup = "zap"`: Was installiert, aber nicht deklariert ist, wird entfernt, Casks samt ihren App-Daten (`brew uninstall --zap`). Einen Cask aus der Konfiguration (`apps.json`) zu löschen, deinstalliert die App also wirklich mit ihren Einstellungen. Das gilt auch für Mac-App-Store-Apps (früher ließ Homebrew sie in Ruhe). `just mac-diff` zeigt das, bevor es passiert, und `just mac-switch` hält davor an: Würde der Switch etwas entfernen, zeigt er die Liste und fragt `[y/N]`, ohne Terminal bricht er ab. `MAC_SWITCH_ALLOW_REMOVALS=1 just mac-switch` geht ohne Frage weiter. Meist ist die Lösung aber, das Fehlende in `apps.json` einzutragen (entschieden am 2026-10-23, nachdem ein Switch drei von Hand installierte App-Store-Apps entfernt hätte).
- Ein Downgrade hält `just mac-switch` genauso an: Meldet `nvd` ein Paket mit älterer Version (`[D.]`, etwa ein Switch aus einem Branch ohne einen neueren Pin wie eine Beta), zeigt er die Liste und fragt `[y/N]`, ohne Terminal bricht er ab. `MAC_SWITCH_ALLOW_DOWNGRADES=1 just mac-switch` geht ohne Frage weiter (darwin-rebuild-guard 0.2.0, seit 2026-12-05, nachdem zwei Switches aus `main` HyprMac von der Beta auf 0.29.0 zurückgesetzt hatten).
- Die eigenen Namen des Guards, `DARWIN_REBUILD_ALLOW_REMOVALS` und `DARWIN_REBUILD_ALLOW_DOWNGRADES`, die sein Hinweis nennt, wirken auch über `just`. Sind beide Namen gesetzt, gilt der `MAC_SWITCH_*`-Name.
- `global.autoUpdate = false` und `global.brewfile = true`: dasselbe für `brew` von Hand, und `HOMEBREW_BUNDLE_FILE` zeigt auf den erzeugten Brewfile, sodass ein einfaches `brew bundle check` gegen die Konfig vergleicht.

Apps mit eigenem Updater und Mac-App-Store-Apps aktualisieren sich weiter selbst; die Richtlinie betrifft nur, was Homebrew tut.

**Kein `brew shellenv`.** Weder die Shell-Integration von nix-darwin noch die von nix-homebrew wird genutzt – beide würden in jeder neuen Shell `brew shellenv` ausführen und Homebrew *vor* Nix in den `PATH` stellen. Stattdessen kommen `/opt/homebrew/bin` und `sbin` direkt in den System-`PATH`, hinter die Nix-Profile und vor die macOS-eigenen Verzeichnisse:

```text
~/.nix-profile/bin : /etc/profiles/per-user/$USER/bin : /run/current-system/sw/bin : /nix/var/nix/profiles/default/bin : /opt/homebrew/bin : /opt/homebrew/sbin : /usr/local/bin : /usr/bin : …
```

Ein Tool aus Nix gewinnt immer gegen dasselbe Tool aus Homebrew, Homebrew gegen Apples Platzhalter, und beim Öffnen einer Shell läuft kein `brew`.

### Die mac-*-Rezepte

| Rezept | Was es tut |
| --- | --- |
| `just mac-diff [host]` | Baut die Konfig und zeigt, was ein Switch ändern würde: die Nix-Closure (`nvd diff`), die Casks und Formulae, die **entfernt** würden (`brew bundle cleanup --zap` ohne `--force`), und die, die **installiert** würden. Ändert nichts. |
| `just mac-switch [host]` | Baut, hält an, falls Homebrew etwas entfernen würde (siehe oben), schaltet und endet mit einer kompakten Zusammenfassung: Nix-Pakete neu/entfernt/aktualisiert (nvd) und Homebrew `- entfernt` / `+ neu`. |
| `just mac-upgrade` | Aktualisiert nur die Homebrew-Pins (`nix-homebrew` und jeder Input aus einem Repo `github:<owner>/homebrew-<name>` – `homebrew-core`, `homebrew-cask`, `netbirdio-tap`, `stablyai-orca-tap`, gefunden in `flake.lock`), schaltet, führt `brew upgrade` aus und zeigt `alt -> neu` je aktualisiertem Paket, dazu die NetBird-Client-Version auf gusto neben dem Pin des Mesh. Ergebnis ist eine Änderung an `flake.lock`, die committet wird. |

Standard-Host ist `gusto`, gebaut aus der Arbeitskopie (auch mit nicht committeten Änderungen – nix sieht aber nur Dateien, die git kennt, neue also erst `git add`). `zorlock` wird per SSH erreicht: `git pull` in `/etc/nixos`, dann dasselbe Skript mit sudo. `deploy-zorlock` und `check-zorlock` sind jetzt Kurzformen von `mac-switch zorlock` und `mac-diff zorlock`. Die eigentliche Arbeit macht `darwin-rebuild-guard` aus [admin/nix-darwin-apps](https://github.com/tioan/nix-darwin-apps) auf dem Mac (`nix run .#darwin-rebuild-guard`).

`mac-upgrade` gibt es nur für gusto: Es ändert `flake.lock`, und das wird auf der Workstation committet; zorlock hat kein Homebrew.

### Software als Daten: apps.json

Was ein Mac installiert – Casks, Homebrew-Formeln, Mac-App-Store-Apps und nixpkgs-Pakete – steht nicht in seiner `configuration.nix`, sondern in `hosts/<host>/apps.json` (entschieden 2026-10-22; heute gusto, zorlock nutzt es nicht). Das Apps-Modul aus [admin/nix-darwin-apps](https://github.com/tioan/nix-darwin-apps) (`darwinApps.file`) macht daraus `homebrew.casks`, `homebrew.brews`, `homebrew.masApps`, `environment.systemPackages`, die `home.packages` des Benutzers und `fonts.packages`. Jeder Eintrag heißt so wie in seiner Quelle und trägt eine `note` (warum er da ist) und das Datum `added`; nixpkgs-Einträge zusätzlich einen `scope` (`system`, `user`, `font`). Taps bleiben Nix, in der Konfiguration des Hosts – sie sind Flake-Inputs; `apps` kann einen anlegen (unten).

Die Datei ist mit Absicht Daten: Ein Werkzeug kann Einträge hinzufügen und entfernen, ohne Nix zu parsen, und die Konfiguration prüft sie bei jeder Auswertung – unbekannte Quellen oder Felder, ein nixpkgs-Attribut, das es nicht gibt, ein Eintrag aus einem Tap, den der Host nicht pinnt – und listet alle Probleme auf einmal (`checks.darwin-apps`). Sein `apps.schema.json` (von `apps.json` per URL eingebunden) liefert im Editor Vervollständigung und Hover-Hilfe.

`apps` ist dieses Werkzeug (Paket `darwin-apps` aus [admin/nix-darwin-apps](https://github.com/tioan/nix-darwin-apps), seine Einstellungen für dieses Repo in `.darwin-apps.json`): eine Runde aus Suchen, Hinzufügen und Entfernen, dann ein Switch und ein Commit. Es sucht online in nixpkgs, Homebrew und dem Mac App Store, fasst Treffer derselben Software zusammen und markiert die empfohlene Quelle – für eine GUI-App Cask vor App Store vor nixpkgs (signiert, in `/Applications`, aktualisiert sich selbst), für ein Kommandozeilenwerkzeug nixpkgs vor einer Formel. Die Auswahl wird dann gegen den **Pin** geprüft, denn ein Switch installiert, was in `flake.lock` steht, nicht was die Suche gezeigt hat: Ein nixpkgs-Paket muss in `nixpkgs-darwin` auswertbar sein (verfügbar, nicht unfree), ein Cask oder eine Formel muss im gepinnten Tap liegen. Fehlt ein Cask oder eine Formel, kann das Werkzeug `homebrew-cask` / `homebrew-core` in einem eigenen Commit aktualisieren – harmlos, `upgrade = false` lässt installierte Casks in Ruhe. `nixpkgs-darwin` wird dort nie angefasst: Das ist das ganze System beider Macs. Die gepinnten Drittanbieter-Taps durchsucht es ebenfalls, offline aus ihrem Pin; einen Cask aus einem noch nicht gepinnten Tap findet es über den vollen Namen (`apps stablyai/orca/orca`), und die Auswahl pinnt den Tap – Flake-Input, Zeile in `nix-homebrew.taps`, `nix flake lock`, eigener Commit –, nachdem es gezeigt hat, wer ihn veröffentlicht, und gefragt hat. Diese Frage ist die Vertrauensentscheidung: Jedem gepinnten Tap wird vertraut (entschieden 2026-10-23, mit Orca als erstem solchen Tap). Schritte: [Software auf den Macs](../../operate/how-to/software.md).

## NetBird auf den beiden Macs

Beide Macs sind Peers im NetBird-Mesh, bekommen ihren Client aber auf zwei verschiedenen Wegen. Das ist Absicht.

### zorlock: nix-darwin-Modul, Client aus dem Mesh-Pin

`hosts/zorlock/netbird.nix` schaltet nix-darwins `services.netbird` ein. Das Modul startet nur den Daemon – `netbird service run` als launchd-Daemon, als root, Zustand in `/var/lib/netbird` – und überlässt Anmeldung und Einstellungen dem Benutzer. Den Rest erledigt ein zweiter launchd-Job, `netbird-login`, nach demselben Muster wie auf den Linux-Hosts:

- Das **Client-Binary** kommt aus dem Input `nixpkgs-netbird`, dem Pin, den der NetBird-Server auf grammi und alle NixOS-Clients nutzen. Das ganze Mesh zieht gemeinsam mit `nix flake update nixpkgs-netbird` um – Server zuerst, dann die Clients.
- Die **Anmeldung** läuft unbeaufsichtigt: `netbird-login` registriert sich einmal mit einem Einmal-Setup-Key aus `hosts/zorlock/netbird.yaml` (sops, `just netbird-key zorlock`). Danach ist der Key verbraucht, die Identität des Peers liegt in `/var/lib/netbird/config.json`.
- **Rosenpass** schaltet derselbe Job aus (seit 2026-10-24 im ganzen Mesh dauerhaft aus, siehe unten), den lokalen Prometheus-Endpunkt des Clients (`127.0.0.1:9191`, von vmagent abgefragt) ein – das nix-darwin-Modul hat kein `config.d` wie das NixOS-Modul.
- **Verkehr pro Peer:** Dieser Endpunkt hat keine Verkehrszähler, deshalb macht ein dritter launchd-Job, `netbird-status-metrics`, jede Minute aus `netbird status --json` Reihen `nixlab_netbird_peer_*` (Bytes pro Peer und Pfad, letzter Handshake) und schreibt sie in das Textfile-Verzeichnis von node_exporter. Es ist dasselbe jq-Programm wie im State-Metrics-Job `netbird-status` der Linux-Hosts (`lib/netbird-status-metrics.nix`); der Alarm `NetbirdStatusMetricsStale` meldet, wenn er stehen bleibt.
- Nach einem Neustart kommt zorlock erst ins Mesh, wenn FileVault entsperrt ist (per SSH auf seiner Adresse im Heim-LAN), weil der Daemon auf dem Datenvolume liegt. Der Weg ist `ssh zorlock` auf gusto und das Passwort von admin: Antwortet zorlock nicht im Mesh, versucht es Ethernet, WLAN und von unterwegs den Sprung über gruffi (`hosts/gusto/zorlock-connect.nix`) und sagt, welchen Weg es nimmt. Das Entsperren beendet die Verbindung, danach neu verbinden. `zorlock-lan`, `zorlock-wlan` und `zorlock-away` erzwingen einen Weg; Ethernet antwortet erst, wenn das Kabel zu gruffi lan4 steckt. Über WLAN klappte das Entsperren im Test vom 2026-11-06 mit „Limit IP Address Tracking“ und „Private Wi-Fi Address“ aus, mit beiden an nicht. Beide wurden zusammen geändert; ob es eine davon allein tut, ist nicht bekannt.
- **macOS-Updates** installiert `just upgrade-macos zorlock` (nie unbeaufsichtigt). `softwareupdate --restart` startet mit einem Authenticated Restart neu: Beim Update 27.2 → 27.2.1 am 2026-11-25 kam zorlock ohne FileVault-Abfrage von selbst wieder ins Mesh, 234 s nach dem Wegfallen. Falls das einmal nicht klappt, bleibt das Entsperren aus dem Heim-LAN; das Rezept startet deshalb nur, wenn zorlocks aktuelle LAN-Adresse von hier antwortet, und nennt den Befehl dafür.
- **Apple-Inhaltscaching** (`hosts/zorlock/content-caching.nix`): zorlock behält Downloads von macOS, iOS, App Store und iCloud (zusammen bis 40 GB) und gibt sie an Geräte im eigenen Subnetz weiter. Er füllt sich bei Bedarf, ein Vorladen gibt es nicht. Limit und Inhalte kommen aus einem Konfigurationsprofil, `/etc/nixlab/content-caching.mobileconfig`, das auf zorlock von Hand installiert wird (nach einer Änderung erneut). `AssetCacheLocatorUtil` zeigt auf einem Mac, ob er den Cache findet.
- **Wöchentlicher Neustart:** samstags um 04:30, sobald der Boot zwei Tage alt ist, startet zorlock sich selbst mit `fdesetup authrestart` und dem Kennwort aus `hosts/zorlock/authrestart.yaml` neu (`hosts/zorlock/reboot.nix`, Log `/var/log/planned-reboot.log`). Ohne diese Datei gibt es den Job nicht. Bleibt er doch einmal am FileVault-Bildschirm stehen, entsperrt man ihn wie oben aus dem Heimnetz.

Das braucht ein Server: keine GUI-Sitzung (zorlock soll abgemeldet bleiben, Ollama zählt freien Arbeitsspeicher), von selbst wiederkommen, dieselbe Client-Version wie der Rest des Mesh und Metriken.

### gusto: die offizielle App als Homebrew-Cask

gusto installiert `netbirdio/homebrew-tap/netbird-ui`, den Cask aus NetBirds eigenem Tap, festgeschrieben als Flake-Input `netbirdio-tap` (entschieden am 2026-10-21). Der Cask ist die signierte Menüleisten-App; er hängt von der Formula `netbird` aus demselben Tap ab (CLI und Daemon), und sein Installer registriert den Daemon als `/Library/LaunchDaemons/netbird.plist`. Das ist dieselbe Software, die auch das offizielle `.pkg`-Installationspaket auf einen Mac bringt, nur über die Konfig installiert und entfernt. Die Formula steht zusätzlich einzeln in der Konfig (`homebrew.brews`), damit `cleanup = "zap"` den Daemon nie als verwaist ansieht und unter der App wegzieht.

- Die **Anmeldung** ist interaktiv: in der App, per SSO über Pocket ID – der Peer gehört dann zum Benutzer des Admins und seinen Gruppen, wie es sich für das Gerät eines Menschen gehört. Es gibt für gusto keinen Setup-Key und keine sops-Datei für NetBird.
- **Rosenpass** wird einmal in den Einstellungen der App gesetzt (Quantum-Resistance); der Daemon behält das in seiner eigenen Konfig. Seit 2026-10-21 ist es auf der Workstation **aus** – ein Test gegen Tunnel, die nach dem Ablauf des Rosenpass-Schlüssels ohne WireGuard-Handshake auf „Connected“ stehen blieben (upstream #3107, #3121); gusto startet genauso, aus. Die toten Tunnel kamen trotzdem wieder, zwischen zwei Peers, die beide Rosenpass sprachen (ursalia↔zorlock, 2026-10-23: Schlüssel ohne Erneuerung abgelaufen, danach verschiedene Pre-Shared-Keys auf beiden Seiten, kein Handshake mehr – und Rosenpass läuft selbst durch diesen Tunnel). Deshalb ist Rosenpass seit 2026-10-24 im **ganzen Mesh aus**; die Apps (iPhone, Apple TVs, Home Assistant) von Hand. Mit NetBird 0.82.0 hat upstream Rosenpass abgekündigt, es bleibt deshalb dauerhaft aus (Entscheidung vom 2026-11-03, #6).
- **Version**: das, was der festgeschriebene Tap enthält. Sie ändert sich nur mit `just mac-upgrade`, das die Client-Version von gusto neben der von `nixpkgs-netbird` anzeigt, damit die beiden nicht weit auseinanderlaufen. Die übliche Regel gilt weiter: Zuerst wird der Server (grammi) aktualisiert, die Clients folgen.
- **Updates von anderswo**: Der eigene Update-Hinweis der App und das über das Dashboard gesteuerte Auto-Update von NetBird dürfen die Version nicht an der Konfig vorbei verschieben; das wird beim ersten Switch geprüft und abgeschaltet, falls die App es anbietet.
- Kein Metrik-Endpunkt und kein Log-Versand – gusto wird nicht überwacht.

### Warum nicht auf beiden gleich?

| Frage | Antwort |
| --- | --- |
| Warum nutzt gusto nicht das nix-darwin-Modul wie zorlock? | Das Modul hat keine Menüleisten-App; alles liefe über die Kommandozeile. Auf einem Laptop, der ständig das Netz wechselt, sieht man über die App auf einen Blick, ob das Mesh steht, wechselt Profile und meldet sich neu an. Die Anmeldung ist auf gusto ohnehin SSO, und dafür braucht es einen Browser und einen Menschen – der unbeaufsichtigte Setup-Key-Job, der zorlocks Variante lohnend macht, entfällt. |
| Warum nutzt zorlock nicht den Cask? | Ein Server muss nach einem Neustart von selbst wiederkommen, ohne dass sich jemand anmeldet, mit derselben Client-Version wie das Mesh und mit Metriken. Die App des Casks braucht eine GUI-Sitzung, und ihre Version folgt dem Tap, nicht dem Mesh-Pin. |
| Warum nicht `netbird-ui` aus nixpkgs auf gusto? | nixpkgs paketiert die UI in erster Linie für Linux; ob sie auf macOS sauber baut und läuft (Signatur, Menüleiste), ist nicht geprüft, und es wäre nicht das signierte Binary, das NetBird ausliefert. |
| Mac App Store? | NetBird bietet keine Version im Mac App Store an (nur für iOS). |
| Was kostet es? | Die Client-Version von gusto ist getrennt von der des Mesh festgeschrieben (`netbirdio-tap` statt `nixpkgs-netbird`). `just mac-upgrade` macht den Abstand sichtbar; geschlossen wird er von Hand. |

### Der Peer in Tofu

`terraform/netbird/hackspace.tf` holt sich die Admin-Workstation über den Peer-Namen (`data "netbird_peer"`) für die Gruppe `admin-workstations` – die Gruppe, die die Hackspace-Geräte und die Doku-Site erreichen darf. Ein Wechsel der Workstation (altes MacBook → gusto) läuft mit beiden Peers kurz parallel in der Gruppe: zweiter data source `gusto`, `just netbird-apply`, aldrin und ursalia deployen (Freigabeliste der Doku-Site), testen, erst dann den alten Peer entfernen.

## zorlock: Backup und Zertifikat { #zorlock-backup }

Seit 2026-11-20 (admin/nixlab#516) sichert zorlock wie die Server mit restic in den Bucket `zorlock-backups` in Garage auf aldrin: [`modules/darwin/restic-s3.nix`](https://github.com/tioan/nixos-restic-verified/blob/main/modules/darwin/restic-s3.nix), ein launchd-Job um 03:45, der die Verifikation der Server ausführt (`modules/restic-verified.sh`, siehe [Wann ein Backup als erfolgreich gilt](../../operate/explanation/monitoring.md#backup-verified)). Gesichert wird, was sich aus der Konfiguration nicht wiederherstellen lässt:

- Caddys Let's-Encrypt-Konten (Produktion und Staging) unter `/opt/caddy/data/acme/*/users` – `ollama.homelab.example` ist per CAA an sie gebunden ([Zertifikate: deSEC-Tokens und CAA](../../network/explanation/access.md#acme-caa)), ein verlorenes Konto würde die Erneuerung stoppen,
- der Post-Quantum-age-Schlüssel `/var/lib/sops-nix/key.txt`, mit dem zorlocks sops-Dateien entschlüsselt werden, und der SSH-Host-Schlüssel,
- die nächtlichen Ergebnisse von version-check (`/opt/version-check/runs`, mit `known.json`).

Nicht die Ollama-Modelle (38 GB, werden neu geladen), NetBirds State (ein Setup-Key registriert den Peer neu), Nix-Caches oder Claudes Sitzungsdaten. Secrets: `just host-backup-secrets zorlock` (Bucket-Schlüssel und ein neues Repository-Passwort nach `hosts/zorlock/backup.yaml`, das Passwort zusätzlich in die Zwischenablage für 1Password); von Hand als root: `restic-zorlock snapshots`, einmalig `restic-zorlock init`. Die CAA-Prüfung (`modules/darwin/acme-caa.nix`) läuft stündlich aus launchd, mit denselben Clients und Metriken wie auf den Servern.

## gusto im Einzelnen

Hier die Gründe hinter gustos Aufbau; die vollständige Liste, was darauf ist, jede Einstellung und die Abläufe im Alltag stehen unter [gusto – die Admin-Workstation](../reference/gusto.md).

### Nackt starten

gusto wurde bewusst schlank aufgesetzt (2026-10-21): keine App-Liste aus der alten Installation übernommen, nur eine kleine Grundausstattung. Alles Weitere kommt dazu, sobald es gebraucht wird – `apps` (in `hosts/gusto/apps.json`, Switch, Commit), und falls es Daten gibt, kommen sie aus dem Backup zurück.

| Wo | Was |
| --- | --- |
| Casks | 1Password + `1password-cli`, Vivaldi, Arq, Claude, Ghostty, NetBird |
| System (`environment.systemPackages`) | git, gh, just, jq, neovim (`EDITOR`), curl, wget, rsync |
| admin (home-manager) | zsh, atuin, fzf, zoxide, direnv + nix-direnv, bat, eza, ripgrep, fd, tree, lazygit, btop, yazi, tmux, nvd, nix-output-monitor, uv, typst |
| Schrift | Maple Mono NF (Nerd Font) für Ghostty und die TUIs |
| Repo-Werkzeuge | sops, age, opentofu, dnscontrol, nvd – aus der devShell des Flakes, siehe unten |

`op` kommt als Cask und nicht aus nixpkgs, weil die CLI über die 1Password-App mit Touch ID entsperrt – das geht nur mit dem signierten Binary des Herstellers.

### XDG und home-manager

Projektregel: Konfiguration liegt unter `~/.config/<tool>`, wo immer das Tool es unterstützt – zsh (`ZDOTDIR=~/.config/zsh`), git (`~/.config/git/config`), Ghostty, tmux, direnv. Ein Tool ohne XDG-Unterstützung behält die echte Datei am klassischen Ort und bekommt einen Link `~/.config/<tool>` darauf, z. B. `~/.config/ssh → ~/.ssh`. Daten landen in `~/.local/share`, Zustand (zsh-Verlauf) in `~/.local/state`. Seit 2026-12-12 gilt die strengere Regel aus den [Konventionen](../../project/conventions.md): XDG ist verbindlich, der Link ist nur der Ausweg für Tools, die sich nicht umlenken lassen.

Dokumentierte Ausnahme, HyprMac (2026-12-17, #1433): HyprMac legt seinen Ordner fest auf `~/Library/Application Support/HyprMac` (`ConfigStore.configDir`, geprüft gegen main bei 40df20a, v0.30.1); es gibt keine Umgebungsvariable, kein Flag und keinen defaults-Schlüssel, und auch `state.json` liegt dort. Eine wählbare Trennung von Konfiguration und Zustand hat Upstream am 2026-12-24 abgelehnt ([zacharytgray/HyprMac#134](https://github.com/zacharytgray/HyprMac/issues/134)): Release- und Debug-Builds teilen sich den Ordner und seine Sperrdatei, Statusleisten-Skripte lesen dort `state.json`, und `$XDG_STATE_HOME` ist bei Apps, die aus dem Finder oder beim Anmelden starten, meist nicht gesetzt. Der Ordner bleibt. gusto verlinkt `config.json` und `monitor-config.json` einzeln (Home Manager), echte Dateien darin sind also nur die erzeugten. Alternative: Der ganze Ordner darf ein Link sein, z. B. der echte Ordner unter `$XDG_CONFIG_HOME/hyprmac` und `~/Library/Application Support/HyprMac` zeigt darauf. Links auf einzelne Dateien gehen nur für `config.json` und `monitor-config.json`, nicht für `state.json` und `layout-snapshots.json`, weil HyprMac sie atomar neu schreibt und der Link dabei verloren geht.

Der `PATH` bekommt genau ein persönliches Verzeichnis, `~/.local/bin`: `GOBIN` zeigt dorthin, `CARGO_INSTALL_ROOT` ist `~/.local`, und `uv tool install` nutzt es von sich aus. `GOPATH` und `CARGO_HOME` liegen unter `~/.local/share`. Kein `~/go/bin`, `~/.cargo/bin` oder pnpm-Pfad mehr.

git: Name `admin`, Standardadresse `mail@personal.example`; für alles unter `~/Projects/homelab/` schaltet ein `includeIf gitdir:` auf `admin@homelab.example` um.

### SSH: zuerst YubiKey, 1Password als Fallback

Für die Lab-Hosts und GitHub meldet sich gusto mit residenten FIDO-Schlüsseln auf einem YubiKey an (ein Schlüssel pro Ziel und YubiKey, nur antippen), solange einer steckt; sonst, und für alle anderen Ziele, mit den Schlüsseln aus 1Password (admin/nixlab#651). Es gibt zwei YubiKeys (beide 5C NFC, dieselben Schlüssel): den primären mit Seriennummer 41184579 und schwarzem Gehäuse (Dateien und Handles mit Suffix `-s`) und den Ersatz mit Seriennummer 40723684 und rotem Gehäuse (`-r`). Die 1Password-Schlüssel bleiben als Rückfall auf den Hosts eingetragen. PINs und PUK stehen in 1Password, eine Notiz je Key. Die privaten 1Password-Schlüssel gibt es nur in 1Password; dessen Agent bietet sie an. Zwei Links machen den Agent unter einem Pfad ohne Leerzeichen erreichbar: `~/.1password/agent.sock` (home-manager) und `SSH_AUTH_SOCK` – in jeder Shell (home-manager) und für GUI-Apps über `launchd.user.envVariables`.

`~/.ssh/config` erzeugt home-manager (`hosts/gusto/ssh.nix`):

- **Globale Zeilen zuerst**, vor jedem `Host`-Block (`extraOptionOverrides`): `IdentitiesOnly`, `Compression`, `SendEnv`. Der erste Wert, den ssh findet, gewinnt – kein späterer Block und keine eingebundene Datei kann sie ändern. Genau daran war die alte Konfig gescheitert: Ein `Host *` in einer eingebundenen Datei schickte IdentityAgent zum Agent eines anderen Benutzers. `IdentityAgent` selbst steht ganz am Ende in `Host *`, damit die YubiKey-Blöcke ihn abschalten können.
- **YubiKey-Blöcke zuerst** (`ykBlocks`): Ein `Match originalhost … exec`-Block pro Ziel mit YubiKey-Schlüssel setzt `IdentityAgent none` und nennt nur die beiden Schlüsseldateien `~/.ssh/yubikey/id_ed25519_sk_rk_<name>-s` und `-r` (die, deren YubiKey nicht steckt, scheitert ohne Antippen). Er greift nur, wenn eine davon existiert, das aufrufende ssh das aus nixpkgs ist (Apples `/usr/bin/ssh` kann keine FIDO-Schlüssel; GUI-Apps bleiben bei 1Password) und der YubiKey steckt (`~/.ssh/yubikey-usable`). Ein Match-Block statt einer `IdentityFile`-Reihenfolge, weil ssh Agent-Schlüssel immer vor Schlüsseldateien probiert. ControlMaster hält es bei einem Antippen pro Host und Stunde. Auf einem anderen Rechner: `cd ~/.ssh/yubikey && ssh-keygen -K` mit der FIDO2-PIN.
- **Ein Schlüssel pro Ziel**: `IdentityFile` nennt die *öffentliche* Hälfte (`hosts/gusto/ssh/*.pub`, verlinkt nach `~/.ssh/pub/`). Daran erkennt der Agent, welchen Schlüssel er anbieten soll; die private Hälfte liegt nie auf der Platte.
- **Lab-Hosts werden erzeugt** aus `inventory.json` – jeder verwaltete Host außer gusto: `<host>` / `<host>.peer.homelab.example` über das Mesh als root (zorlock als admin); und für Hosts mit öffentlicher Adresse (aldrin, grammi, zummi) `<host>.homelab.example` als admin – root ist auf öffentlichen Adressen gesperrt (`modules/ssh.nix`), so funktioniert dieser Ausweg, wenn das Mesh nicht geht. Die öffentlichen Namen nutzen `HostKeyAlias <host>.peer.homelab.example`, damit alle gegen den einen Host-Key aus dem Inventar geprüft werden.
- **Host-Keys** kommen aus dem Inventar (`/etc/ssh/ssh_known_hosts`, wie auf jedem Host); GitHubs Schlüssel ist in `configuration.nix` festgeschrieben. `just known-hosts` braucht es auf gusto nicht.
- Von Hand: `zorlock-lan`/`zorlock-wlan`/`zorlock-away` (FileVault entsperren über Ethernet, WLAN oder von unterwegs über gruffi, Adressen aus dem Inventory), `gruffi`/`gruffi-mesh`, `arkkvm`/`arkkvm01`, der Hackspace-Router als Jumphost (mit seinen Portweiterleitungen), vogon, amnesia, unifi, git.hackspace.example, edi, ein Block für alte Switches, der Legacy-Algorithmen nur *ergänzt* (`+…`), und GitHub (mit 60 s ControlMaster).

### devShell und direnv

Die Werkzeuge des Repos werden nicht global installiert. `flake.nix` hat `devShells.aarch64-darwin.default` mit sops, age, opentofu, dnscontrol und nvd aus den Pins des Flakes; `.envrc` (`use flake`) lässt direnv sie laden, sobald eine Shell den Checkout betritt – einmal pro Checkout `direnv allow`. nix-direnv cacht die Shell und schützt sie vor der Garbage Collection. Die Doku-Werkzeuge sind nicht drin: `just docs` und `just docs-serve` holen sich ihre eigenen per `nix shell`.

sops nimmt auf gusto den post-quanten-sicheren age-Schlüssel der Workstation (`workstation-pq`, #857) über `SOPS_AGE_KEY_CMD` (`sops-age-key`, `hosts/gusto/sops-yubikey.nix`): Mit gestecktem YubiKey entschlüsselt dieser seine eigene Kopie (`~/.config/sops/age/workstation-pq.age` beim primären, `workstation-pq-40723684.age` beim Ersatz; ein Antippen), sonst liest `op` den Schlüssel aus 1Password (`op://<vault>/<item>/password`), per Touch ID über die App – kein `op signin`, keine Klartext-Schlüsseldatei. Einzelheiten: [gusto](../reference/gusto.md).

### DNSControl

Die öffentlichen DNS-Records liegen in `dns/dnsconfig.js` in diesem Repo (bis 2026-12-05 im separaten lokalen Repo `DNSControl`, dessen Historie als Git-Bundle in `~/Projects/homelab/archive/DNSControl.bundle` liegt). dnscontrol kommt aus der devShell des Flakes, also aus denselben Pins wie alles andere.

Die Zugangsdaten der Provider (deSEC, OVH, hosting.de) liegen sops-verschlüsselt in `dns/creds.sops.json`, nie im Klartext auf der Platte. Die Regel in `.sops.yaml` nennt dieselben Empfänger wie die Tofu-Module: den PQ-Workstation-Schlüssel `workstation-pq` (1Password und YubiKey) und den Recovery-Key `admin-pq`.

Aufgerufen wird dnscontrol über `just/dns.just`:

- `just dns-check` prüft `dnsconfig.js` offline, ohne Zugangsdaten.
- `just dns-preview` zeigt, was ein Push ändern würde; `just dns-push` zeigt die Vorschau, fragt nach und pusht.
- Beide hängen `--creds '!sops -d creds.sops.json --output-type json'` an: sops entschlüsselt (`SOPS_AGE_KEY_CMD`), dnscontrol liest das JSON aus der Ausgabe, nichts landet auf der Platte. `--output-type` steht absichtlich am Ende: Einen `--creds`-Wert, der auf `.json` endet, hält dnscontrol auch hinter dem `!` für einen Dateinamen.

Ein Token wechseln heißt: `sops dns/creds.sops.json` und committen. Eine `dns/creds.json` sperrt die `.gitignore`, damit nie Klartext hineingerät. Eine ausführbare `creds.json` statt des `!`-Befehls geht nicht: dnscontrol prüft das Ausführbar-Bit bei Namen auf `.json` nicht.

Weiter mit: [Hosts & Rollen](../reference/hosts.md).
