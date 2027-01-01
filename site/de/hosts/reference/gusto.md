# gusto – die Admin-Workstation

gusto ist das MacBook Pro, von dem aus alles in diesem Repo läuft: Deploys, Secrets, Tofu, die Doku. Es ist der zweite nix-darwin-Host neben zorlock und das einzige Gerät im Lab, an dem ein Mensch sitzt. Diese Seite ist die vollständige Referenz dafür – was darauf ist, wo jeder Teil konfiguriert wird, wie es im Alltag benutzt wird und was zu prüfen ist, wenn etwas nicht geht. *Warum* es so gebaut ist (Homebrew-Richtlinie, NetBird als App, die Unterschiede zu zorlock), steht unter [macOS-Hosts](../explanation/macos-hosts.md).

## Überblick

| | |
| --- | --- |
| Hardware | Apple MacBook Pro (Apple Silicon), im Inventar `kind: laptop`, `availability: intermittent` |
| System | macOS (Englisch, Region Deutschland), FileVault an |
| Konfiguration | `darwinConfigurations.gusto` in `flake.nix`: nix-darwin + home-manager (Benutzer `admin`) |
| Gebaut und geschaltet | auf gusto selbst, aus dem Arbeitsklon `~/Projects/homelab/nixlab` – `just mac-switch` |
| Apps | Homebrew-Casks; Homebrew und seine Taps in `flake.lock` festgeschrieben (Homebrew-Richtlinie des Inputs `darwin-apps`); alle Software steht in `hosts/gusto/apps.json` |
| Repo-Werkzeuge | aus der devShell des Flakes, von direnv im Repo-Ordner geladen |
| SSH | Client, Schlüssel nur in 1Password; Remote Login nur für den Forced-Command-Schlüssel des Agenten ([Agent-Gate](#agent-gate)) |
| Mesh | NetBird-Peer `gusto` (Cask `netbird-ui`), Gruppe `admin-workstations` |
| Secrets | `hosts/gusto/mcp.yaml` (die [MCP-Server der Claude-App](#mcp-server-der-claude-app)) und `atuin.yaml`, verschlüsselt für den Workstation-age-Schlüssel, nicht für das Gerät; gustos eigener Host-Schlüssel öffnet nur den Leseschlüssel des Lab-Caches (`secrets/nix-cache.yaml`) und die SSH-Schlüssel des Agent-Gates (`hosts/gusto/agent-gate-fetch.yaml`, `agent-gate-ssh.yaml`), alle über sops-nix |
| Monitoring | keins; nicht in der Topologie, nichts im Lab hängt davon ab (`criticality: lab`) |
| Sicherung | Arq 7 nach Garage auf aldrin, dazu Time Machine |

## Dateien

| Datei | Inhalt |
| --- | --- |
| `hosts/gusto/configuration.nix` | System: Hostname, Nix-Einstellungen, Touch ID für sudo, Taps, SSH-Hostkeys, `SSH_AUTH_SOCK` für GUI-Apps, macOS-Einstellungen, Einbindung von home-manager |
| `hosts/gusto/home.nix` | admins Home: Umgebung, Links, zsh und Helfer, CLI-/TUI-Werkzeuge, Ghostty, git |
| `hosts/gusto/ssh.nix` | `~/.ssh/config` und `~/.ssh/pub/` |
| `hosts/gusto/mcp.nix`, `mcp.yaml` | Die MCP-Server der Claude-App: `mcp-run` und ihre Einträge in den Konfigs von Claude; ihre Zugangsdaten (sops) |
| `hosts/gusto/claude-skills.nix`, `claude-skills/` | Claude-Code-Skills, verlinkt nach `~/.claude/skills/<name>`, damit jede Session auf gusto sie hat: `upstream-scan` („prüfe upstream“: Reaktionen auf Issues, PRs und Kommentare außerhalb von admin/*, Forenthreads, Releases; Skripte und Threadliste in `scripts/upstream-scan`, gemeinsam mit Kiro; Ergebnis in `~/.local/state/upstream-scan`). Von Hand angelegte Skills in `~/.claude/skills` bleiben |
| `hosts/gusto/kiro-settings.nix` | Benachrichtigungs- und Terminaltitel-Einstellungen der Kiro CLI (#1483): Jeder Switch mischt `chat.enableNotifications = true`, `chat.notificationMethod = "auto"` und `chat.terminalTitle = true` mit `jq` in `~/.kiro/settings/cli.json` und lässt jeden anderen Schlüssel unverändert; die Datei bleibt für `kiro-cli settings` beschreibbar, und ein zweiter Switch ändert nichts. `~/.kiro` ist eine dokumentierte XDG-Ausnahme: Es ist der Pfad, den kiro-cli liest |
| `hosts/gusto/sketchybar.nix` | SketchyBar statt der Menüleiste: Items, Plugin-Skripte, HyprMacs Status-Export |
| `pkgs/sketchybar-menus.nix` | `menus`, der Helfer, der die Menüs der aktiven App für SketchyBar auflistet und öffnet ([von Felix Kratz](https://github.com/FelixKratz/dotfiles/blob/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/helpers/menus/menus.c), GPL-3.0) |
| `pkgs/sketchybar-event-providers.nix` | `cpu_load` und `network_load`, die alle zwei Sekunden die CPU-Last und die Raten einer Schnittstelle an SketchyBar schicken ([von Felix Kratz](https://github.com/FelixKratz/dotfiles/tree/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/helpers/event_providers), GPL-3.0) |
| `hosts/gusto/dracula.nix` | die Dracula-Palette für `home.nix`, SketchyBar und HyprMacs Fokusrahmen |
| `hosts/gusto/agent-gate.nix`, `agent-gate.pub` | Entfernte Anmeldung, Schlüsselzeile, `from=`, die Lab-Befehle und der Daemon `agent-gate-ula` um das Modul `agent-gate` des Inputs `nixos-agent-gate`, für den einen Forced-Command-Schlüssel des KI-Agenten; dessen öffentlicher Teil |
| `hosts/gusto/ssh/*.pub` | Öffentliche Hälften der SSH-Schlüssel (einer pro Ziel), verlinkt nach `~/.ssh/pub/` |
| `hosts/gusto/apps.json` | Alle Software: Casks, Formeln, Mac App Store, nixpkgs (System, Benutzer, Schrift), jeweils mit Notiz – `apps-list` |
| `modules/darwin/apps-lab.nix`, `.darwin-apps.json` | Der Lab-Teil von [admin/nix-darwin-apps](https://github.com/tioan/nix-darwin-apps): Richtlinie an, Taps; Einstellungen des Werkzeugs `apps` |
| `darwin-apps` (Input) | Modul und Schema für `apps.json`, die Homebrew-Richtlinie, das Werkzeug hinter `apps` (`install`, `uninstall`, `list`, `search`), `apps-list`, `apps-rm` |
| `darwin-rebuild-guard` (Input) | Die Mechanik hinter den `mac-*`-Rezepten |
| `.envrc` | `use flake` – direnv lädt die devShell im Repo-Ordner |
| `docs/install-gusto.md` | gusto von Grund auf aufsetzen (nur in der privaten Doku) |

Flake-Inputs nur für gusto: `home-manager`, `nix-homebrew`, `homebrew-core`, `homebrew-cask`, `netbirdio-tap`, `stablyai-orca-tap`, `admin-formulae-tap`, `yetidevworks-drydock-tap`, `hyprmac`, `proxmark5`, `phos5gui` und für die MCP-Server `pyproject-nix`, `uv2nix`, `pyproject-build-systems` und `arkkvm-mcp-src` – siehe [Flake-Inputs](inputs.md). Die Homebrew-Regeln (`darwin-apps`) gelten auch für zorlock.

## Was installiert ist

gusto wurde am 2026-10-21 bewusst „nackt“ aufgesetzt: keine App-Liste aus der vorherigen Installation übernommen, nur eine Grundausstattung. Alles andere kommt dazu, wenn es gebraucht wird (siehe [Im Alltag](#im-alltag)), die Liste ist seitdem gewachsen. Die Tabellen beschreiben die wichtigsten Apps und sind nicht vollständig; die vollständige, aktuelle Liste ist `hosts/gusto/apps.json` – `apps-list`.

### Apps (Homebrew-Casks)

| Cask | Wofür |
| --- | --- |
| `1password`, `1password-cli` | Passwörter, der SSH-Agent mit allen SSH-Schlüsseln, `op` für Skripte (age-Schlüssel für sops). Die CLI als Cask, nicht aus nixpkgs: Sie entsperrt über die App mit Touch ID, und das geht nur mit dem signierten Binary des Herstellers. |
| `vivaldi` | Browser |
| `arq` | Sicherung nach Garage auf aldrin |
| `claude` | Claude-Desktop-App; ihre lokalen MCP-Server: [MCP-Server der Claude-App](#mcp-server-der-claude-app) |
| `ghostty` | Terminal |
| `netbirdio/homebrew-tap/netbird-ui` (+ Formula `netbird`) | NetBird-Menüleisten-App und Daemon – siehe [NetBird](#netbird) |
| `stablyai/homebrew-orca/orca` | Orca – IDE, um mehrere KI-Coding-Agenten nebeneinander in Terminals und Worktrees laufen zu lassen; aus Stablys eigenem Tap (Input `stablyai-orca-tap`), aktualisiert sich selbst. Entfernen löscht per zap auch `~/.orca` |
| `shottr` | Screenshots |
| `telegram`, `whatsapp` | Messenger |
| `spotify` | Musik |
| `alfred` | KI-Chat gegen Ollama auf zorlock, nur im Mesh: offizieller ChatGPT-Workflow mit eigener Adresse und Patch für Ollamas letzten Stream-Chunk (`apps.json`); Powerpack und Workflow liegen in der App |
| Continue (kein Cask) | KI-Assistent in VS Code gegen Ollama auf zorlock, nur im Mesh: Erweiterung aus nixpkgs und `~/.continue/config.yaml` in `hosts/gusto/continue.nix`; Telemetrie aus, die Konfiguration ist schreibgeschützt |
| `visual-studio-code` | Editor (Microsofts Build wegen Remote-SSH und Pylance); Telemetrie aus, `settings.json` kommt aus home-manager und ist schreibgeschützt |

Aus dem Mac App Store (`homebrew.masApps`, über `mas`; braucht die App-Store-Anmeldung): **1Blocker**, **1Password for Safari**, **Ivory**, **TestFlight**, **Xcode** (zum Bauen von HyprMac-Änderungen für upstream; die Command Line Tools bleiben das aktive Developer-Verzeichnis, ein Build setzt `DEVELOPER_DIR` selbst). `zap` entfernt auch App-Store-Apps, die nicht deklariert sind; `just mac-switch` hält vorher an und fragt (siehe [macOS-Hosts](../explanation/macos-hosts.md)).

Bevor ein Cask entfernt wird, das eigene Hintergrunddienste oder eine Treibererweiterung registriert (etwa Karabiner-Elements), zuerst den Uninstaller der App ausführen. `zap` löscht die Dateien, lässt diese Dienste aber registriert; launchd versucht dann weiter, die fehlende App zu starten, und jeder Versuch öffnet einen Dialog „The file can't be found“ – etwa einen alle 10 Sekunden (passiert am 2026-11-21 nach dem Entfernen von Karabiner). Reste zeigen `launchctl list | grep <hersteller>` und `sudo launchctl list | grep <hersteller>`; entfernen mit `launchctl bootout gui/$(id -u)/<label>` bzw. `sudo launchctl bootout system/<label>`, die Treibererweiterung unter System Settings > General > Login Items & Extensions ausschalten.

### Systemweit (nix-darwin)

`git`, `gh`, `just`, `jq`, `neovim` (`EDITOR`/`VISUAL`, bleibt auch unter sudo erhalten), `curl`, `wget`, `rsync`; zsh als Systemshell (`programs.zsh`); die Schrift **Maple Mono NF** (Nerd Font) für Ghostty und die TUIs.

### admin (home-manager)

| Werkzeug | Hinweise |
| --- | --- |
| zsh | Konfig in `~/.config/zsh`, Autosuggestions, Syntax-Hervorhebung, Verlauf in `~/.local/state/zsh/history` |
| atuin | Shell-Verlauf in SQLite, Suche mit Ctrl-R / ↑; Update-Prüfung aus |
| fzf | Ctrl-T (Dateien), Alt-C (cd) |
| zoxide | `z <Teil eines Pfads>` |
| direnv + nix-direnv | Umgebungen pro Ordner; hält Flake-Shells im Cache und schützt sie vor der GC |
| bat, eza, ripgrep, fd, tree | Ersatz für `cat`/`ls`/`grep`/`find`; eza bringt `ls`, `ll`, `la`, `lt` mit |
| lazygit, btop, yazi, tmux | TUIs; yazi als `y` (wechselt beim Beenden in den letzten Ordner), tmux mit Maus, `tmux-256color` |
| nvd, nix-output-monitor | Closure-Vergleiche, lesbare Build-Ausgabe (`nom`) |
| uv | Python-Werkzeuge (`uv tool install` → `~/.local/bin`) |
| typst | Dokumente (real-fast-document) |
| GnuPG | `programs.gpg`, Homedir `~/.local/share/gnupg` (`GNUPGHOME`, admin/nixlab#1225); der Agent fragt über `pinentry_mac`. `gpg.conf` und `gpg-agent.conf` sind in `home.nix` deklariert; nur Schlüssel und Vertrauen werden von Hand zurückgespielt (admin/nixlab#76) |
| HyprMac | Tiling-Fenstermanager (im Stil von Hyprland, am 2026-11-21 statt AeroSpace gewählt). Aus seinem eigenen Flake (Input `hyprmac`): das signierte Release-DMG und das home-manager-Modul `programs.hyprmac`, das das Projekt mitliefert ([Modul](https://github.com/zacharytgray/HyprMac/blob/f8f9c8e500d61653d4fec00e34504f5e735ee83e/nix/hm-module.nix) von Emil Nymann Sølyst, überarbeitet von Zachary Gray). Startet per launchd bei der Anmeldung; gehaltenes Caps Lock ist die Hypr-Taste, Hypr+Return öffnet Ghostty, Ghosttys Quick Terminal ist ⌃⌥⌘T. Updates nur mit `just mac-upgrade` – HyprMacs eigener Updater bleibt bei einer Nix-Installation aus. |
| Trickpad | Trackpad-Gesten: drei Finger nach links/rechts wechseln den HyprMac-Workspace, vier Finger nach links/rechts schalten den Fokus durch die Kacheln (`hyprmac://`-Links), einen Finger ablegen und daneben tippen sendet Return/Escape. Eigenes Paket `pkgs/trickpad.nix` (aus dem Quellcode ohne Updater gebaut, [nach Eric Kucks Dotfiles](https://github.com/EricKuck/dotfiles/blob/c01ea776f1e8/packages/trickpad/default.nix)), echte Kopie in Home Manager Apps für Accessibility, launchd-Agent, schreibgeschützte `~/.config/trickpad/config.toml` |
| DockPin | hält das Dock auf dem Dell, statt es an der Unterkante zum LG springen zu lassen; mit gehaltener ⌥-Taste lässt es sich bewusst versetzen. Eigenes Paket `pkgs/dockpin.nix` (mit SwiftPM aus dem Quellcode ohne den Sparkle-Updater gebaut), echte Kopie in Home Manager Apps für Accessibility, launchd-Agent; der erlaubte Bildschirm ist in der App eingestellt (nur DELL U4021QW) |

### Repo-Werkzeuge (devShell)

`sops`, `age`, `opentofu`, `dnscontrol`, `nvd` – aus `devShells.aarch64-darwin.default`, in den Versionen aus `flake.lock`. Sie sind in jeder Shell im Repo-Ordner da (direnv), sonst nicht. `dnscontrol` läuft über `just dns-*`, das die Zugangsdaten mit sops entschlüsselt – siehe [macOS-Hosts](../explanation/macos-hosts.md#dnscontrol). Die Doku-Werkzeuge (pandoc, WeasyPrint, Zensical) gehören nicht dazu; `just docs` und `just docs-serve` holen sich ihre eigenen.

## Umgebung

| Variable / Pfad | Wert | Warum |
| --- | --- | --- |
| `PATH` | Nix-Profile, dann `/opt/homebrew/bin:sbin`, dann die macOS-Ordner; für admin `~/.local/bin` davor | Nix vor Homebrew, Homebrew vor Apples Platzhaltern; nirgends `brew shellenv` |
| `SSH_AUTH_SOCK` | `~/.1password/agent.sock` | jeder SSH-Client spricht mit 1Password – in Shells (home-manager) und GUI-Apps (`launchd.user.envVariables`) |
| `SOPS_AGE_KEY_CMD` | `sops-age-key` (`hosts/gusto/sops-yubikey.nix`) | sops bekommt den post-quanten-sicheren Workstation-Schlüssel (#857), den der YubiKey entschlüsselt, solange einer steckt (`~/.config/sops/age/workstation-pq.age` beim primären 41184579, `workstation-pq-40723684.age` beim Ersatz) (ein Antippen gilt 15 s), sonst den PQ-Schlüssel aus 1Password (`sops-age-workstation-pq`); `NIXLAB_SOPS_1PASSWORD=1` erzwingt 1Password; nie im Klartext auf der Platte |
| `EDITOR`, `VISUAL` | `nvim` | |
| `GOPATH` / `GOBIN` | `~/.local/share/go` / `~/.local/bin` | XDG; Programme in den einen persönlichen PATH-Ordner |
| `CARGO_HOME` / `CARGO_INSTALL_ROOT` | `~/.local/share/cargo` / `~/.local` | ebenso; `cargo install` schreibt nach `<root>/bin` |
| `ZDOTDIR` | `~/.config/zsh` | gesetzt vom Platzhalter `~/.zshenv`, den home-manager schreibt |

### Von home-manager verwaltete Dateien und Links

| Pfad | |
| --- | --- |
| `~/.zshenv` → `~/.config/zsh/.zshenv`, `.zshrc` | zsh |
| `~/.config/git/config` | git |
| `~/.config/ghostty/config` | Ghostty |
| `~/Library/Application Support/HyprMac/config.json` | HyprMac – schreibgeschützt: eine Änderung im Einstellungsfenster gilt bis zum nächsten Neuladen und gehört in `home.nix` |
| `~/Applications/Home Manager Apps/HyprMac.app` | echte Kopie (`targets.darwin.copyApps`) – die App, der macOS Accessibility erlaubt |
| `~/Library/Application Support/HyprMac/monitor-config.json` | HyprMac pro Mac: Workspaces pro Monitor, Teilungsgrenzen, Platz für SketchyBar, Status-Export, `hyprmac://`-Links – schreibgeschützt wie `config.json` |
| `~/.config/sketchybar/sketchybarrc` | SketchyBar – schreibgeschützt; nach einem Switch `sketchybar --reload` |
| `~/.config/tmux/tmux.conf`, `~/.config/atuin/config.toml`, `~/.config/direnv/…`, `~/.config/lazygit/config.yml` | die Werkzeuge |
| `~/.ssh/config`, `~/.ssh/pub/` | SSH |
| `~/.1password/agent.sock` → `~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock` | Pfad ohne Leerzeichen für den Agent; 1Password legt ihn nicht selbst an |
| `~/.config/ssh` → `~/.ssh` | XDG-Regel: Werkzeuge ohne XDG-Unterstützung bekommen einen Link unter `~/.config` |

Findet home-manager eine Datei schon vor, die es schreiben will (erster Switch auf frischem macOS), wird sie in `<Name>.before-hm` umbenannt, statt den Switch abzubrechen.

## macOS-Einstellungen

Am 2026-10-21 einzeln entschieden; alles nicht Genannte ist macOS-Standard.

| Bereich | Einstellung | nix-darwin-Option |
| --- | --- | --- |
| Menüleiste | ausgeblendet, erscheint, wenn der Zeiger den oberen Rand berührt – SketchyBar nimmt ihren Platz ein | `NSGlobalDomain._HIHideMenuBar` |
| Menüleisten-Uhr | 24 h, Wochentag, kein Datum | `menuExtraClock.Show24Hour`, `ShowDayOfWeek`, `ShowDate = 2` |
| Dock | immer sichtbar, keine Vergrößerung, Symbolgröße 66 | `dock.autohide`, `magnification`, `tilesize` |
| | keine Startanimation, kein Hüpfen | `dock.launchanim`, `CustomUserPreferences."com.apple.dock"."no-bouncing"` |
| | ins App-Symbol minimieren, Effekt „Skalieren“, keine zuletzt benutzten Apps | `minimize-to-application`, `mineffect`, `show-recents` |
| | aktive Ecke unten rechts: Schnelle Notiz | `dock.wvous-br-corner = 14` |
| | Dock-Inhalt | (noch) nicht verwaltet |
| Finder | Pfadleiste an, Statusleiste aus, Symbole auf dem Schreibtisch, Listenansicht, Ordner zuerst (Fenster und Schreibtisch) | `finder.ShowPathbar`, `ShowStatusBar`, `CreateDesktop`, `FXPreferredViewStyle = "Nlsv"`, `_FXSortFoldersFirst`, `_FXSortFoldersFirstOnDesktop` |
| Allgemein | dunkles Erscheinungsbild, alle Dateiendungen, automatische Großschreibung, Punkt nach doppeltem Leerzeichen | `NSGlobalDomain.AppleInterfaceStyle`, `AppleShowAllExtensions`, `NSAutomaticCapitalizationEnabled`, `NSAutomaticPeriodSubstitutionEnabled` |
| Trackpad | Force Click an, Zeigergeschwindigkeit 1 | `NSGlobalDomain."com.apple.trackpad.forceClick"`, `"com.apple.trackpad.scaling"` |
| Tastatur | Eingabequellen Deutsch (Haupt) und U.S. | `CustomUserPreferences."com.apple.HIToolbox".AppleEnabledInputSources` – U.S. für KVM-Sitzungen (NanoKVM Go+ und ArkKVM tippen PC-Scancodes); wirkt nach einmal Ab- und Anmelden |
| | Caps Lock ist HyprMacs Hypr-Taste (von HyprMac per `hidutil` auf F18 gelegt); allein angetippt tut sie nichts | nicht über Nix: Unter Modifier Keys muss Caps Lock für jede Tastatur „Caps Lock“ bleiben |
| | Wischen mit drei und vier Fingern horizontal aus (gehört Trickpad); Vollbild-Apps über Control+Links/Rechts | `trackpad.TrackpadThreeFingerHorizSwipeGesture`, `TrackpadFourFingerHorizSwipeGesture = 0` |
| Fenster | Klick auf den Schreibtisch zeigt ihn nicht frei, macOS-Kacheln per Ziehen an den Rand aus, Stage Manager aus; Spaces in fester Reihenfolge, einer pro Display – für HyprMac | `WindowManager.EnableStandardClickToShowDesktop`, `EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag`, `EnableTilingOptionAccelerator`, `GloballyEnabled`; `dock.mru-spaces`, `spaces.spans-displays` |
| HyprMac | Workspaces 1–6 auf dem Dell, 7–0 auf dem LG (Namen und feste Apps in `home.nix`, Crest auf 1); mit dem AirPanel 16 1–6 auf dem eingebauten Display, 7–0 auf dem AirPanel (`workspaceMonitorsPerDisplaySet`, 1b, 2026-12-02); sonst verteilt HyprMac sie unterwegs auf die angeschlossenen Bildschirme; Spotify (Hypr+M), Home Assistant (Hypr+H), NeoHtop (Hypr+A) und Bloom (Hypr+B) und das 1Password-Hauptfenster (Hypr+Ctrl+P) je in einem eigenen Scratchpad, Hypr+Cmd+P öffnet 1Password Quick Access (sendet dessen Kürzel ⌘⌥\), Hypr+P pausiert das Tiling (HyprMac-Standard), Hypr+S behält das Haupt-Scratchpad (eigene Scratchpads, ab HyprMac 0.30.0); 1Password, Shottr, Raycast, Alfred nie gekachelt; gespeichertes Layout pro Monitorkombination beim Login zurück; HyprMacs eigener Fokusrahmen in Dracula-Lila, schwebende Fenster pink umrandet, inaktive Fenster abgedunkelt (1a, 2026-11-21, admin/nixlab#540 – statt JankyBorders, das die 1 px umranden würde, die HyprMac von versteckten Workspaces unten rechts stehen lässt) | `programs.hyprmac.settings`, `monitorSettings` (home-manager) |
| SketchyBar | Leiste oben auf jedem Display (am 2026-11-21 entschieden, admin/nixlab#540): links das Apfel-Item – ein Klick tauscht die Workspaces gegen die Menüs der aktiven App und zurück (nach Felix Kratz' Dotfiles; ein Klick auf ein Menü öffnet das echte, die Menüs folgen der aktiven App bis zum nächsten Klick auf den Apfel) – danach die HyprMac-Workspaces dieses Displays mit ihren App-Icons – leere gedimmt, der angezeigte umrahmt, der fokussierte lila; ein Klick fokussiert den Workspace (`hyprmac://focus`) – danach die aktive App; rechts Spotify (nur während etwas läuft, Klick: Play/Pause), eine CPU-Kurve (Klick: Aktivitätsanzeige), Upload- und Download-Rate der Schnittstelle der Default-Route, Netzwerk (Klick: Anschluss, Hostname, IP, Subnetzmaske, Router – ein Klick auf eine Zeile kopiert sie; Rechtsklick: Netzwerk-Einstellungen), Lautstärke (Klick: Regler und Ausgabegeräte; Rechtsklick: Ton-Einstellungen; Scrollen: Lautstärke), Akku, Datum und Uhrzeit (Klick: Calendar). CPU-Kurve, Raten und die beiden Popups nach Felix Kratz' Widgets ([Dotfiles](https://github.com/FelixKratz/dotfiles/tree/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/items/widgets)), seit 2026-11-21 zum Ausprobieren (2a–2c). Startet per launchd als admins Agent. HyprMac schreibt bei jeder Änderung `state.json`, löst `hyprmac_change` aus und hält oben auf dem Dell, dem LG, dem AirPanel und dem eingebauten Display 40 px frei; Sidecar braucht dafür erst seinen Namen in `maxSplitsPerMonitor`. Keine Metriken und kein Dashboard: aus dem Lab gibt es nichts zu beobachten | `programs.sketchybar` (home-manager), `hosts/gusto/sketchybar.nix`; Schrift `sketchybar-app-font` (`apps.json`) |
| Netzwerknamen | `gusto` als Computer-, lokaler Host- und SMB-NetBIOS-Name | `networking.*Name`, `smb.NetBIOSName` |
| Sprache, Region | Englisch, Deutschland | nicht über Nix – bei der macOS-Einrichtung |

Nach jedem Switch läuft `activateSettings -u` als admin, damit die meisten Einstellungen ohne Abmelden greifen.

## Nix

Experimentelle Features `nix-command flakes`; nur root ist trusted user; keine Channels; `min-free` 5 GiB / `max-free` 20 GiB; Store-Optimierung an; Garbage Collection sonntags 12:15, alles älter als 30 Tage. Der einzige zusätzliche Binary-Cache ist der des Labs (`modules/darwin/nix-cache-lab.nix`, #1083): Er enthält, was ursalias nächtlicher Prebuild für gusto gebaut hat. Sein Leseschlüssel kommt über sops-nix, entschlüsselt nur mit gustos Post-Quantum-Schlüssel `/var/lib/sops-nix/key.txt` (nicht mit dem SSH-Host-Schlüssel); nach einer Neuinstallation ist er neu, dann `.sops.yaml` anpassen und `sops updatekeys secrets/nix-cache.yaml` ausführen. Keine Community-Caches: Alle Inputs folgen nixpkgs, sie hätten keine Treffer.

## Sicherheit

- **FileVault** an (macOS-Einrichtung).
- **sudo mit Touch ID** (`/etc/pam.d/sudo_local`, das macOS-Updates in Ruhe lassen), auch in tmux (`pam_reattach`).
- **Remote Login nur für das Agent-Gate**: sshd nimmt nur Schlüssel an, kein root, nur admin und nur den einen Schlüssel aus `hosts/gusto/agent-gate.nix` (`AuthorizedKeysFile none`) – siehe [Agent-Gate](#agent-gate). gustos Host-Schlüssel aus Inventar und `.sops.yaml` ist nur für den Leseschlüssel des Lab-Caches Empfänger.
- **Schlüssel nur in 1Password**: SSH-Schlüssel (Agent), der age-Schlüssel für sops (`op read`), die Arq-Zugangsdaten. Nichts Privates unter `~/.ssh`. Die Zugangsdaten der MCP-Server liegen in sops (`hosts/gusto/mcp.yaml`), lesbar nur mit diesem age-Schlüssel. Eine Ausnahme: Die drei SSH-Schlüssel des Agent-Gates (nur lesender Deploy-Key, `agent-test`, `agent-read`) kommen über sops-nix, damit das Gate auch ohne jemanden am Mac läuft.

## SSH

`~/.ssh/config` wird erzeugt (`hosts/gusto/ssh.nix`). Ganz oben, vor jedem `Host`-Block: `IdentitiesOnly yes`, `Compression yes`, `SendEnv LANG LC_*` – in ssh_config gewinnt der erste Wert, also kann nichts weiter unten sie ändern. Danach ein YubiKey-`Match`-Block pro Lab-Host und GitHub (`IdentityAgent none`, die Schlüsseldatei aus `~/.ssh/yubikey/`), der nur greift, solange der YubiKey steckt und das nixpkgs-ssh fragt; `IdentityAgent ~/.1password/agent.sock` steht zuletzt in `Host *`. Jedes `IdentityFile` nennt einen **öffentlichen** Schlüssel in `~/.ssh/pub/`; daran erkennt der Agent, welchen einen Schlüssel er anbieten soll.

Hostkeys: Lab-Hosts aus `inventory.json` (`/etc/ssh/ssh_known_hosts`), GitHub fest hinterlegt; der Rest landet beim ersten Kontakt in `~/.ssh/known_hosts`.

| `ssh …` | Ziel | Benutzer | Schlüssel (`~/.ssh/pub/`) | Hinweise |
| --- | --- | --- | --- | --- |
| `aldrin`, `grammi`, `zummi`, `ursalia`, `cuckoosegg` (auch `<host>.peer.homelab.example`) | `<host>.peer.homelab.example` (NetBird) | root | `<host>.homelab.example.pub` | aus dem Inventar erzeugt: jeder verwaltete Host außer gusto |
| `zorlock` | `zorlock.peer.homelab.example` | admin | `zorlock.homelab.example.pub` | kein root auf macOS; antwortet das Mesh nicht (FileVault-Bildschirm), versucht der Kurzname selbst Ethernet, WLAN und den Sprung über gruffi |
| `aldrin.homelab.example`, `grammi.homelab.example`, `sunni.homelab.example`, `zummi.homelab.example` | öffentliche Adresse | admin | wie oben | Ausweichweg, wenn das Mesh nicht geht – direkte root-Anmeldung ist auf öffentlichen Adressen gesperrt (`modules/ssh.nix`), und TCP-Weiterleitung ist dort aus, also kein Sprunghost zu root |
| `ursalia-lan`, `tummi-wlan` | ihre Adresse im Heimnetz (Kabel, WLAN), aus dem Inventory | admin | `<host>.homelab.example.pub` | wenn das Mesh nicht geht, aus dem Heimnetz; dort `su -` mit `just root-password-show <host>`, weil sshd root außerhalb des Mesh ablehnt; von unterwegs `ssh -J gruffi-mesh …` |
| `remote-collector-unlock` | seine Adresse im Netz des Standorts, Port 2222 (sein initrd) | root | `remote-collector.homelab.example.pub` | nur solange die Box auf die Plattenpassphrase wartet: `netbird networks select -a remote-infrastruktur`, anmelden, `systemd-tty-ask-password-agent`, danach `netbird networks deselect remote-infrastruktur`; der Hostkey des initrd kommt fest aus dem Inventory |
| `zorlock-lan` | 198.51.100.86 (en0, Ethernet) | admin | `zorlock.homelab.example.pub` | erzwingt Ethernet, aus dem Heimnetz; noch ohne Kabel; Adresse aus dem Inventory |
| `zorlock-wlan` | 198.51.100.112 (en1, WLAN `homelab`) | admin | `zorlock.homelab.example.pub` | erzwingt WLAN |
| `zorlock-away` | 198.51.100.112 über `gruffi-mesh` | admin | `zorlock.homelab.example.pub` | erzwingt den Sprung über gruffi, für unterwegs: Das Mesh routet das Netz des WLANs nicht |
| `gruffi-mesh` | `gruffi.peer.homelab.example` (NetBird) | root | `gruffi.homelab.example.pub` | der Heimrouter über das Mesh, Jumphost für `zorlock` und `zorlock-away` |
| `gruffi` | 198.51.100.1 | root | `gruffi.homelab.example.pub` | Heimrouter (Flint 4, OpenWrt, OpenSSH) |
| `homeassistant` (auch `homeassistant.peer.homelab.example`) | `homeassistant.peer.homelab.example` (NetBird) | root | `homeassistant.homelab.example.pub` | die App „Terminal & SSH“ auf Home Assistant OS, [der Weg zurück](../../network/explanation/access.md#home-assistant-ssh) |
| `homeassistant-lan` | 198.51.100.168 | root | `homeassistant.homelab.example.pub` | dasselbe aus dem privaten Heimnetz, falls NetBird ausfällt |
| `arkkvm`, `arkkvm01` | `arkkvm01` (DHCP-Name) | root | `arkkvm.pub` | |
| `hackspace-router` | jump.hackspace.example | admin | `hackspace.example.pub` | Jumphost; Weiterleitungen 8006 → Proxmox, 8080/8081 → Home Assistant |
| `vogon`, `amnesia`, `unifi` | `<name>.internal.hackspace.example` über `hackspace-router` | root | `<name>.internal.hackspace.example.pub` | |
| `git.hackspace.example` | | git | `git.hackspace.example.pub` | |
| `edi` | | admin | – | `HostKeyAlgorithms +ssh-rsa` |
| `switch-*`, `172.31.64.*`, `172.31.65.*` | | bernd (Switches) | – | alte Switches: *ergänzt* SHA-1-KEX, `ssh-rsa`, CBC-Ciphers |
| `github.com` | | git | `github.com.pub` | ControlMaster, 60 s |
| `github-443` | ssh.github.com:443 | git | `github.com.pub` | für Netze, die Port 22 sperren |
| `agent-read` | `grammi.peer.homelab.example` | agent-read | sops: `agent-gate-ssh.yaml` | Metriken, Alarme und Logs für das Agent-Gate (`hosts/grammi/agent-read.nix`) |
| `github-agent-gate` | github.com | git | sops: `agent-gate-fetch.yaml` | `fetch` des Agent-Gates: Deploy-Key, nur lesend, nur admin/nixlab (`terraform/github`), ohne Agent, läuft also auch unbeaufsichtigt; Block in `hosts/gusto/agent-gate.nix` |
| `agent-test` | `tummi.peer.homelab.example` | agent-test | sops: `agent-gate-ssh.yaml` | Tests des Agent-Gates auf tummi: VM-Tests (`ssh-ng://agent-test`), Container, VMs (`hosts/tummi/agent-test.nix`) |

Die öffentlichen Namen tragen `HostKeyAlias <host>.peer.homelab.example`, werden also alle gegen den einen Hostkey aus dem Inventar geprüft. Ein neuer verwalteter Host erscheint nach `just mac-switch` von selbst – nur seine öffentliche Schlüsseldatei muss nach `hosts/gusto/ssh/`.

## Agent-Gate

Ein KI-Coding-Agent arbeitet an einem Checkout auf dem Arbeits-Mac und hat weder Nix noch Zugang zum Lab. Für Evaluation, Builds, `nix fmt` und lesende Fragen an die Hosts nutzt er gusto über einen SSH-Schlüssel, dessen Zeile in `authorized_keys` `restrict,command="…/agent-gate" <Schlüssel>` lautet: Was der Client auch verlangt, `agent-gate` führt einen Befehl aus einer festen Liste aus oder lehnt ab. Das Gate selbst – Dispatcher, Wortprüfung, eingebaute Befehle, Grenzen, Protokoll – ist das Modul `agent-gate` des Inputs [nixos-agent-gate](https://github.com/tioan/nixos-agent-gate/blob/v0.1.0/README.md) und steht in dessen README; `hosts/gusto/agent-gate.nix` enthält den Schlüssel, `from=`, die Fetch-Einstellungen und die Lab-Befehle.

- **Schlüssel**: ein Secure-Enclave-Schlüssel auf dem Arbeits-Mac (`sc_auth create-ctk-identity -k p-256-ne -t none`, Typ `sk-ecdsa-sha2-nistp256@openssh.com`), nicht exportierbar, aber von jedem Prozess dieses Benutzers ohne Touch ID oder Apple Watch nutzbar. `-t bio` funktioniert nicht: Die Signaturen, die Apples Provider dafür erzeugt, bestehen die Prüfung nicht (getestet am 2026-11-24 auf macOS 27.2, mit sshd und `ssh-keygen -Y verify`). Öffentlicher Teil: `hosts/gusto/agent-gate.pub`.
- **Befehle**: die eingebauten (`selftest`, `sync <name>`, `fetch <name> <branch> [repo]`, `clean <name>`, `cleanall`; was sie prüfen und ablehnen, steht in der README des Moduls) und die des Labs in `hosts/gusto/agent-gate.nix`. Der Absender von `sync` auf einem Mac: `git ls-files -z | COPYFILE_DISABLE=1 tar -czf - --no-mac-metadata --no-xattrs --null -T - | ssh gusto-agent sync <name>`, sonst legt macOS `._*`-Dateien dazu, die das Gate verwirft. `fetch` gibt es, weil die eigene Sicherheitsschicht des Agenten einen Upload ablehnt (admin/nixlab#617): Ohne `repo` holt gusto aus admin/nixlab mit einem lesenden Deploy-Key (`github-agent-gate`), mit `repo` aus einem öffentlichen Repository auf der Liste des Gates (`nixos-agent-gate`, `nixos-testbed`), per HTTPS. Die Lab-Befehle: `check <name>` (`nix flake check`, aarch64-darwin), `xcheck <name> <check> […]` (die genannten `checks.x86_64-linux` des Baums, mindestens einer, gebaut auf tummi als nicht vertrauenswürdiger Benutzer `agent-test` – für jeden Baum), `fmt <name>` (der Formatter der Konfiguration, die gusto fährt, nicht der des Baums; gibt den Diff aus), `testbed <name> <app> [combo …]` (die Kombinationen des Teststands aus `legacyPackages.x86_64-linux.testbed.<app>` des Baums, alle oder die genannten, auf tummi als `agent-test` gebaut wie bei `xcheck`; [Teststand](../../operate/how-to/testbed.md)), `vmtest <name> [check …]` (die VM-Tests des Baums, alle aus `lib.vmTests` oder die genannten, auf ursalia gebaut; das Justfile des Baums läuft nicht; `vmtest <name> tummi [check …]` baut stattdessen auf tummi), `ctest <name> <host> <container> [port [segment …]]` (das in `hosts/<host>/container-images.json` des Baums gepinnte Image, per Digest, als Smoke-Test auf tummi: Zustand, HTTP-Status von `/<segment>/…`, neueste Logzeilen), `vm start <name> <id> <host>`, `vm stop <id>`, `vm list`, `vm <id> version|failed|active <unit>|container <name>|journal <unit>|http <port> [segment …]|console` (eine Wegwerf-VM eines NixOS-Hosts auf tummi, siehe unten), `tummi status|clean`, `host <host> version|failed|active <unit>|container <name>` (lesende Fragen an die NixOS-Hosts; `container gw-remote` fragt `container@gw-remote.service` ab), `query` und `query_range <Zeitraum> <Schritt>` (stdin: ein PromQL-/MetricsQL-Ausdruck für VictoriaMetrics, Zeitraum und Schritt wie `30m`, `6h`, `7d`), `alerts` (aktuelle Alarme von vmalert), `journal <host> <unit>` (die neuesten 200 Zeilen der letzten 7 Tage aus VictoriaLogs, nur für Units auf der Allowlist in `hosts/grammi/agent-read.nix`). Jedes Argument ist ein einfaches Wort.
- **Protokoll**: `~/.local/state/agent-gate/gate.log`, eine Zeile pro Aufruf; die Bäume und Fetch-Mirrors liegen in `~/.cache/agent-gate`.
- **Grenze**: Wer den Schlüssel nutzen kann, kann gusto einen beliebigen Baum bauen lassen, aber kein Programm des Baums läuft als admin (admin/nixlab#1720): Nix wertet ihn nur in einem `sandbox-exec`-Käfig aus, der den Nix-Store, das System und `~/.cache/agent-gate` lesen darf, mit leerer Umgebung, eigenem HOME und ohne Agent-Socket, und Builds auf tummi und ursalia bekommen nur die entstandenen `.drv`-Dateien. Was bleibt: Derivationen bauen auf gusto die Nix-Build-Benutzer mit `sandbox = false` (macOS-Standard), also mit gustos Netz; die Auswertung darf Flake-Inputs von jeder URL holen, die gusto erreicht; auf ursalia baut `root`, ein vertrauenswürdiger Client. Der Schutz des Schlüssels bleibt eine Grenze - er lässt sich nicht kopieren, aber nichts fragt, bevor er signiert.
- **`from=`** (admin/nixlab#1229): die reservierte IPv4-Adresse des Arbeits-Macs und der ULA-`/64` seines Netzes, beide aus dem Inventar (`hosts.work-mac`). Keine einzelne IPv6-Adresse: macOS sendet von temporären Adressen, und der delegierte Präfix wechselt. Der Agent verbindet sich mit `gusto-agent.homelab.example`; gruffi beantwortet den Namen mit gustos IPv4- und ULA-Adresse (`fd12:3456:789a:c1::10`, `ipv6UlaOnHost`, auf `en0` gesetzt vom launchd-Daemon `agent-gate-ula`, solange gusto zu Hause ist), also sendet der Arbeits-Mac über IPv6 von einer ULA-Adresse; `gusto.local` landete auf Link-Local, und das weist `from=` ab. Ein Arbeits-Mac, der standardmäßig einen anderen Resolver fragt (den DNS des Arbeitgebers, kein NetBird), löst den Namen nicht auf; gruffi fragt er nur für `lan`. Sein Eintrag für `gusto-agent` in `~/.ssh/config` hat dann `HostName gusto.lan`; sein `HostKeyAlias` bleibt, so wird weiter der schon festgehaltene Hostschlüssel geprüft (getestet 2026-12-14). Ohne Vorgabe nimmt ssh zuerst den A-Eintrag (RFC 6724 stellt IPv4 vor eine ULA) und fällt nicht auf IPv6 zurück, wenn der Schlüssel abgewiesen wird: Der Arbeits-Mac muss seine reservierte Adresse haben, bevor `from=` greift. Solange beide Macs in home-private sind, ist das eine zusätzliche Hürde, keine Grenze: Ein Gerät im selben Segment kann eine Absenderadresse fälschen. Ein Umzug des Arbeits-Macs in ein eigenes Segment ist eine Änderung im Inventar.
- **Unterwegs** (admin/nixlab#2208): Sind gusto und der Arbeits-Mac nicht beide zu Hause, laufen `ssh gusto-agent` und die Mailbox über `gate.homelab.example:22022`. Das ist ein L4-Service (Modus `tcp`) des NetBird-Reverse-Proxys auf grammi, der die Verbindung durchs Mesh an gustos Port 22 reicht. Der Arbeits-Mac ist nicht im Mesh. `scripts/kiro-dispatch/gate_path.py` schreibt die Wahl in die SSH-Konfiguration: `gusto.lan`, wenn dort Port 22 innerhalb von 4 s antwortet, sonst der Proxy; der festgehaltene Hostschlüssel bleibt derselbe. `from=` enthält deshalb auch die Mesh-Bereiche. Die Adresse des Proxys allein geht nicht, weil er bei jedem Start eine neue zufällige bekommt. NetBird lässt nur den Proxy an gustos Port 22. Von außen schützen der Secure-Enclave-Schlüssel, der erzwungene Befehl und die Befehlsliste, dazu eine Ratenbegrenzung pro Quelle auf grammi (30 neue Verbindungen pro Minute nach 60 auf einmal, Alarm `GateConnectionFlood`); mTLS ist geplant (admin/nixlab#2209). sshd nimmt diese Adressen von seinen Strafzeiten aus (`PerSourcePenaltyExemptList`): Hinter dem Proxy haben alle Clients dieselbe Adresse, ein Scanner würde sonst den Arbeits-Mac aussperren.
- **Host-Fragen** nutzen über `~/.ssh/config` den 1Password-Agenten; 1Password kann auf gusto um eine Freigabe bitten.
- **Tests auf tummi** (`vmtest … tummi`, `ctest`, `vm`, `tummi`) gehen weiter an den Benutzer `agent-test` dort (`ssh agent-test`, Schlüssel `agent-test (tummi)` aus sops (`agent-gate-ssh.yaml`), öffentlicher Teil `hosts/gusto/ssh/agent-test.pub`; Schlüsselzeile `restrict,from="<Mesh-Bereiche>",command="…/agent-test"`). agent-test (das Modul `agent-test` des Inputs `nixos-agent-gate`, Lab-Werte in `hosts/tummi/agent-test.nix`) prüft jedes Wort erneut und protokolliert jede Anfrage (`journalctl -t agent-test` auf tummi). VM-Tests bauen im nix-daemon von tummi als *nicht vertrauenswürdiger* Client. Container und VMs laufen rootless als dieser Benutzer; sein Verkehr erreicht nur das Internet (keine privaten oder CGNAT-Bereiche, kein Mesh, kein LAN, keine eigene Adresse von tummi, kein IPv6), `/data` ist ihm per ACL verschlossen. Grenzen: 8 von 16 Threads und 24 GB für alles des Benutzers und für den nix-daemon, ein 100-GB-Scratch-Image für Home, Podman-Speicher und VM-Disks, ein Container-Test zur Zeit (und keiner, solange ein VM-Test baut), höchstens zwei VMs, jede stoppt nach 2 h. Die VMs (`lib.agentVms.<host>`: das Modul `agent-vm` des Inputs und `modules/agent-vm-lab.nix`) sind die Konfiguration des Hosts ohne Secrets: ein neuer Host-Schlüssel, also entschlüsselt sops-nix nichts und Units, die ein Secret brauchen, scheitern – erwartet; kein Secure Boot, LUKS, Watchdog, NetBird und kein nächtlicher Pull. `tummi clean` stoppt alle VMs und leert den Scratch. Dieselben Regeln gelten für die Build-Benutzer des nix-daemon (Gruppe nixbld): Ein Fixed-Output-Build läuft im Netz von tummi, sein Hash wird erst danach geprüft. Bleibt zu beachten: Container und VMs gehen mit der Adresse der Heimleitung raus – ein Test gegen die öffentlichen vhosts des Labs kann die Heimleitung in CrowdSec sperren lassen (ausgenommen sind nur die Rausch-Szenarien); DNS über resolved löst auch interne Namen auf.
- **Metriken, Alarme, Logs** gehen weiter an den Benutzer `agent-read` auf grammi (`ssh agent-read`, Schlüssel `agent-read (grammi)` aus sops (`agent-gate-ssh.yaml`), öffentlicher Teil `hosts/gusto/ssh/agent-read.pub`). Seine Schlüsselzeile lautet `restrict,from="<Mesh-Bereiche>",command="…/agent-read"`; agent-read (das Modul `agent-read` des Inputs `nixos-agent-gate`, Lab-Werte in `hosts/grammi/agent-read.nix`) prüft jedes Wort erneut, schickt Anfragen nur an die lesenden Pfade (`/api/v1/query`, `/api/v1/query_range`, `/api/v1/alerts`, `/select/logsql/query`, nie an die Admin-Endpunkte von VictoriaMetrics auf demselben Port) und protokolliert jede Anfrage samt Ausdruck im Journal von grammi (`journalctl -t agent-read`). Journal-Units: Allowlist, keine Denylist – eine Unit kommt erst dazu, wenn geprüft ist, dass ihr Log keine Secrets enthält; Container, nginx/Traefik, NetBird, Pocket ID, paperless und restic bleiben draußen.

## git

`~/.config/git/config`: Name `admin`, Adresse `mail@personal.example`; unterhalb von `~/Projects/homelab/` (`includeIf gitdir:`) `admin@homelab.example`. `init.defaultBranch = main`, `pull.rebase = true`, Alias `lg = log --oneline`. GitHub per SSH mit dem Schlüssel `github.com SSH (admin)` aus 1Password; `gh` für die API.

## NetBird

Die offizielle App aus NetBirds Tap (Cask `netbird-ui`, Formula `netbird` für den Daemon), festgeschrieben als Input `netbirdio-tap`. Anmeldung per SSO (Pocket ID) in der App, Peer-Name `gusto`, Gruppe `admin-workstations` (Hackspace-Geräte, Doku-Site). Rosenpass ist auf der Workstation **aus** (seit 2026-10-21) und im ganzen Mesh dauerhaft aus (seit 2026-10-24; upstream abgekündigt). Die Version folgt dem Tap, nicht `nixpkgs-netbird`; `just mac-upgrade` zeigt beide an. Details und der Vergleich mit zorlock: [macOS-Hosts](../explanation/macos-hosts.md#netbird-auf-den-beiden-macs).

## MCP-Server der Claude-App

Die Desktop-App und Claude Code starten ihre lokalen MCP-Server als stdio-Prozesse über `mcp-run <server>` (`hosts/gusto/mcp.nix`, eingerichtet am 2026-10-23). Bei jedem Start entschlüsselt `mcp-run` nur den Abschnitt dieses Servers aus `hosts/gusto/mcp.yaml` (`moneymoney` hat keinen und startet ohne sops). Die Datei ist mit sops für die Schlüssel `workstation-pq` und `admin-pq` verschlüsselt; dabei liefert der YubiKey (ein Antippen) oder `op` (Touch ID) den Schlüssel. Danach startet `mcp-run` den Server. In keiner Konfigdatei von Claude steht ein Zugangsdatum.

Sobald der eigene Schlüssel des Agenten `agent-gusto-pq` existiert (`~/.config/sops/age/agent-gusto-pq.age`, an die YubiKeys verschlüsselt, admin/nixlab#1966), entschlüsselt `mcp-run` zuerst über `lab-secret` (`scripts/lab-secret`). Ein kleiner Daemon auf einem Unix-Socket (`$XDG_RUNTIME_DIR/lab-secret` oder ein 0700-Ordner unter `$TMPDIR`) verlangt ein Antippen des YubiKeys, hält den Schlüssel nur im Speicher und entschlüsselt `mcp.yaml` für jeden Aufruf der nächsten 30 Minuten, ohne zu fragen. Das Fenster ist fest, nicht gleitend. Danach verwirft der Daemon den Schlüssel und beendet sich; der nächste Aufruf fragt wieder. Nur `hosts/gusto/mcp.yaml` wird so entschlüsselt; jeder Prozess desselben Nutzers darf fragen. Scheitert `lab-secret` (kein YubiKey, Antippen verpasst), fällt `mcp-run` auf den oben beschriebenen Workstation-Schlüssel zurück. Jeder Aufruf hängt eine JSON-Zeile (Schemaversion `v`, Zeit, Ergebnis, Datei, aufrufender Prozess und sein Elternprozess, Bezeichnung des Aufrufers) an `$XDG_STATE_HOME/lab-secret/calls.jsonl`. `lab-secret stop` verwirft den Schlüssel sofort.

| Server | Was | Start | Zugangsdaten in `mcp.yaml` | Desktop | Claude Code |
| --- | --- | --- | --- | --- | --- |
| `homeassistant` | [ha-mcp](https://github.com/homeassistant-ai/ha-mcp) als App (Add-on) auf dem Raspberry Pi, Port 9583 | `mcp-proxy` (nixpkgs), Brücke von stdio auf Streamable HTTP | `homeassistant.url`: die geheime URL der App, Host `homeassistant.peer.homelab.example` | ja | ja |
| `arkkvm` | [arkkvm-mcp](https://github.com/tioan/arkkvm-mcp) | `arkkvm-mcp`, gebaut aus seiner `uv.lock` (`pkgs/uv-mcp.nix`, Quelle in `flake.lock` gepinnt), Host `arkkvm01`, Tastaturlayout `de` | `arkkvm.password` | ja | ja |
| `moneymoney` | [moneymoney-mcp](https://github.com/pipamann/moneymoney-mcp) von Leon Heuser, nur lesend, per AppleScript an die laufende, entsperrte App | `moneymoney-mcp`, gebaut aus dem Tag [v0.4.0](https://github.com/pipamann/moneymoney-mcp/tree/3266505c450ff92ceaa79df3d59965f8ea28f22f) (`pkgs/moneymoney-mcp.nix`) | keine | ja | nein |

- **ha-mcp statt der eingebauten Integration „Model Context Protocol Server“:** Die eingebaute Integration sieht nur, was für Assist freigegeben ist, und keine Geräte-Registry. ha-mcp kann Automationen, Dashboards, Registries, Verlauf und mehr, mit Schreibrechten. Das ist bewusst so: Claude fragt vor jedem Werkzeugaufruf, und ha-mcp legt vor Änderungen ein Backup an. Die App spricht über den Supervisor mit HA, es braucht also kein Long-lived Token. Ihre geheime URL steht beim Start im Log der App.
- **Erreichbar über das Mesh:** Zu Hause und unterwegs gilt dieselbe URL. Die NetBird-Policy `home-assistant-mcp` (`terraform/netbird/home-assistant.tf`) erlaubt `admin-workstations` → HA, nur TCP 9583. Außerhalb von LAN und Mesh nützt die URL allein nichts.
- **MoneyMoney nicht in Claude Code:** Umsatztexte sind fremder Text (den Verwendungszweck bestimmt, wer überweist), also ein Weg für Prompt Injection, und Claude Code hat auf gusto eine Shell und sops.
- **Konfig:** Jeder Switch trägt die Server per `jq` in `mcpServers` von `~/Library/Application Support/Claude/claude_desktop_config.json` bzw. `~/.claude.json` ein, nach Namen. Von Hand ergänzte Server bleiben erhalten; einen hier entfernten Server musst du dort von Hand löschen. Die Apps lesen die Datei beim Start, nach einem Switch also neu starten.
- **Zugangsdaten ändern:** `cd ~/Projects/homelab/nixlab && sops hosts/gusto/mcp.yaml`. Die Änderung gilt ab dem nächsten Serverstart, ohne Switch, denn `mcp-run` liest die Datei im Arbeitsklon. Die HA-URL lässt sich direkt aus der Zwischenablage übernehmen, dabei wird der Host durch den Mesh-Namen ersetzt:
  `cd ~/Projects/homelab/nixlab && sops set hosts/gusto/mcp.yaml '["homeassistant"]["url"]' "\"$(pbpaste | sed -E 's#^http://[^/]+#http://homeassistant.peer.homelab.example:9583#')\""`
- **arkkvm aus seiner `uv.lock` gebaut, nicht per `uv run` aus einem Checkout** (seit 2026-11-15, admin/nixlab#313): Der Code liegt schreibgeschützt im Store, jede Abhängigkeit ist genau das Wheel aus dem Lock, geprüft gegen dessen Hash. Das Passwort erreicht den Server als `ARKKVM_PASSWORD_FILE`, das auf eine Pipe zeigt (Process Substitution): einmal beim Start gelesen, nicht in der Prozessumgebung, die andere Prozesse desselben Nutzers lesen können, und nie auf der Platte. Aktualisieren: im Repo des Servers pushen (mit `uv.lock`), dann `nix flake update arkkvm-mcp-src`, `just mac-switch`, App neu starten.
- **Feedbin entfernt** (2026-12-07, admin/nixlab#1005): Feedbin ist durch Karakeep + Readeck ersetzt; der Server `feedbin` (admin/FeedbinMCP, archiviert) ist weg.
- **MoneyMoney aus dem Tag gebaut, nicht `npx -y moneymoney-mcp`:** Das `npx` von Upstream holt bei jedem Start die neueste Version samt Abhängigkeits-Bereichen von npm. Für einen Server, der die Bankkonten liest, ist der Bau aus `package-lock.json` fest und lädt beim Start nichts. Ein Update heißt: Version und Hashes anheben (siehe Paketdatei). Bewusst nur lesend: Ohne `--enable-transfers` gibt es das Tool `create_bank_transfer` nicht. Beim ersten Zugriff fragt macOS unter Automation, ob Claude MoneyMoney steuern darf (System Settings → Privacy & Security → Automation). Fehler `DATABASE_LOCKED`: MoneyMoney entsperren.

## Proxmark5 und Phos5GUI

gusto trägt die Proxmark5-Werkzeuge aus zwei eigenen Flakes: `proxmark3-pm5` (Client und Firmware) und `pm5-ble-bridge` aus admin/nix-proxmark5 sowie `phos5gui` (die Desktop-GUI, Start mit `phosphor`) aus admin/nix-phos5gui. Der drahtlose Zugriff auf die PM5 BWM wurde in admin/nixlab#1216 gebaut. Die Pins stehen in den [Flake-Inputs](inputs.md).

### Drahtlos verbinden

Ports werden nicht gescannt. Sie kommen in `PHOSPHOR_TCP_PORTS` oder in die Datei `$XDG_CONFIG_HOME/phos5gui/tcp-ports` (sonst `~/.config/phos5gui/tcp-ports`); die GUI bietet nur an, was die Erkennung dort und per USB findet.

| Verbindung | Port-Eintrag | Hinweise |
| --- | --- | --- |
| USB | erkannt | Der einzige Weg zum Flashen von Firmware, Bootrom und FPGA. Über `tcp:` und `ble:` lehnt die GUI es ab. |
| WLAN | `tcp:Proxmark5.local:18888` | 18888 ist die Vorgabe von `pm5 bwm wifi on --port`; nimm den Port, den du an der BWM gesetzt hast. Der mDNS-Name funktioniert: Die GUI löst ihn einmal pro App-Start auf und gibt dem Client die Adresse, sodass nicht jeder Befehl auf eine neue Namensauflösung wartet (admin/nix-phos5gui#35). Die Timeouts sind dreimal so lang. |
| Bluetooth LE | `ble:Proxmark5` | Der Standardname der BWM oder die Peripheral-UUID aus `proxmark3 --list`. Der native `proxmark3`-Client öffnet den Port selbst, ohne `pm5-ble-bridge`. Nur ein Client zugleich, darum läuft alles über BLE nacheinander. |

### WLAN einrichten

Der Knopf „WI-FI SETUP" im BWM-Panel führt `pm5 bwm wifi on|status|off` über die aktive Verbindung aus und bietet an, auf die gefundene Adresse `tcp:<ip>:<port>` zu wechseln. Der Wechsel gilt, bis die GUI beendet wird; trag die Adresse in `tcp-ports` ein, um sie zu behalten.

- **Keine WLAN-Einrichtung über BLE ohne Pairing.** Ohne Pairing ist die BLE-Verbindung nicht verschlüsselt, das Passwort ginge im Klartext raus. Über `ble:` fragt die GUI die BWM (`pm5 bwm ble status`); steht Pairing auf aus oder ist es unbekannt, lehnt sie `pm5 bwm wifi on` ab, ohne Ausnahme. Status und WLAN beenden gehen weiter. Richte das WLAN per USB oder `tcp:` ein, oder schalte zuerst Pairing ein.
- Das WLAN-Passwort wird nicht gespeichert: Die GUI führt den Befehl als eigenen Einmal-Client mit `--incognito` aus, es landet also weder in der History noch im Log des Clients.

### Per BLE koppeln

Der Knopf „BLE PAIRING" im BWM-Panel (admin/nix-phos5gui#25) zeigt BLE an/aus, den Pairing-Zustand, ob die PIN noch die Werks-PIN `123456` ist, und die Zahl der gekoppelten Geräte. Er schaltet Pairing mit einer PIN ein (`pm5 bwm ble pairing --on -k <pin>`), ändert die PIN, schaltet Pairing aus und vergisst alle Kopplungen (`pm5 bwm ble forget --all`).

- Die PIN hat genau 6 Ziffern und darf nicht `123456` sein.
- Über USB und `tcp:` ist alles erlaubt. Über `ble:` mit Pairing darfst du die PIN ändern; Pairing ausschalten und Kopplungen vergessen brauchen eine Bestätigung. Über `ble:` ohne Pairing sind PIN setzen und Pairing einschalten abgelehnt.
- **Erste Verbindung:** macOS zeigt die PIN-Abfrage beim ersten `ble:`-Connect. Die Probe wartet dafür bis zu 45 s (admin/nix-phos5gui#33); gib dort die PIN der BWM ein, statt abzubrechen.
- macOS fragt beim ersten `ble:`-Zugriff nach Bluetooth. Erlaube es für die App, die die GUI gestartet hat; falls du abgelehnt hast, schalte es unter System Settings → Privacy & Security → Bluetooth wieder ein. Dafür trägt das App-Bundle `NSBluetoothAlwaysUsageDescription`.

### Kommandozeile und Karten-Blinken

- `--port <port>` (wiederholbar) auf der Kommandozeile wird vor allem anderen probiert (admin/nix-phos5gui#29), z. B. `open -n "…/Phosphor 2.2 GUI.app" --args --port /dev/cu.usbmodem1101`.
- **Karten-Blinken (zum Einschalten):** Die LED der PM5 blinkt dreimal grün, wenn ein Scan eine Karte findet (admin/nix-phos5gui#14, #36). Standardmäßig aus; schreib `on` in `$XDG_CONFIG_HOME/phos5gui/card-blink` (sonst `~/.config/phos5gui/card-blink`), um es einzuschalten. Es läuft über USB, `tcp:` und `ble:`.

### Pins und Stand

- gusto pinnt `proxmark5` v0.2.2 (Client und Firmware) und `phos5gui` v0.1.10. Der Client hat natives `ble:` auf macOS und den Befehlsbaum `pm5 bwm` seit v0.2.0 (proxmark3 `df01f8a`).
- Der Code ist in admin/nix-phos5gui gemergt: [#3](https://github.com/tioan/nix-phos5gui/pull/3) (`tcp:`-Transport), [#5](https://github.com/tioan/nix-phos5gui/pull/5) (`ble:` über den Client), [#6](https://github.com/tioan/nix-phos5gui/pull/6) (WLAN-Einrichtung), [#7](https://github.com/tioan/nix-phos5gui/pull/7) (README), [#25](https://github.com/tioan/nix-phos5gui/pull/25) (BLE-Pairing) und die Folgearbeiten [#14](https://github.com/tioan/nix-phos5gui/pull/14) (Karten-Blinken), [#29](https://github.com/tioan/nix-phos5gui/pull/29) bis [#36](https://github.com/tioan/nix-phos5gui/pull/36) sowie [#39](https://github.com/tioan/nix-phos5gui/pull/39) (Scan führt `hf 14a info` einmal aus, eine Capabilities-Probe pro Verbindung).
- Auf gusto per Hardware getestet: der native `ble:`-Transport am 2026-12-12; BLE mit Pairing, WLAN über `tcp:Proxmark5.local:18888` und der Folgestapel am 2026-12-13; der Fix für #37 über WLAN am 2026-12-14. Die WLAN-Einstellung übersteht einen Neustart der BWM (2026-12-14: PM5 aus und wieder an, nur Akku ohne USB; die App verband sich von selbst über `tcp:Proxmark5.local:18888`, ein Scan klappte).
- **Offen:** `client_ng` lehnt NG-Nutzdaten über 512 Bytes noch nicht ab: Der Client schneidet den Hex-String bei 1024 Zeichen ab, ein längerer Frame bekommt keine Antwort. Stattdessen soll ein klarer Fehler kommen. Die Panel-Abfragen bleiben unter der Grenze. Verfolgt in [admin/nix-phos5gui#40](https://github.com/tioan/nix-phos5gui/issues/40).

## Sicherung

- **Arq 7** sichert die ganze Platte in das Garage-Bucket auf aldrin, mit einem eigenen Backup-Plan für gusto (der Plan des vorigen MacBooks bleibt nur zum Wiederherstellen). Verschlüsselungspasswort und Garage-Zugangsdaten liegen in 1Password.
- **Time Machine** zusätzlich.
- Zum Neuaufbau braucht gusto keine Sicherung: System und Dotfiles sind dieses Repo, die Schlüssel liegen in 1Password. Die Sicherung ist für Daten.

## Im Alltag

| Aufgabe | Wie |
| --- | --- |
| Apps und CLI-Werkzeuge hinzufügen oder entfernen | `apps [suche]` (in jedem Ordner; im Repo auch `just apps`) – eine Runde: suchen, auswählen, Suche ändern, wieder auswählen …, dann ein Switch und ein Commit ([Anleitung](../../operate/how-to/software.md)); ein Werkzeug mit Konfiguration: `programs.<tool>` in `hosts/gusto/home.nix` |
| Installieren / deinstallieren wie brew | `apps install <name>…` / `apps uninstall <name>…` (auch `remove`, `rm`, `apps-rm`): Switch und Commit ohne Runde; Casks gehen samt Daten (`zap`) |
| Sehen, was deklariert ist | `apps-list` |
| Apps aktualisieren (Homebrew) | `just mac-upgrade` – aktualisiert nur die Tap-Inputs, Switch, `brew upgrade`, Zusammenfassung; danach `flake.lock` committen |
| System aktualisieren (Nix) | `git pull` (ursalia bewegt `nixpkgs-darwin`, `nix-darwin` und `home-manager` jede Nacht, sobald beide Macs auf zorlock bauen) → `just mac-switch` → auch `just mac-switch zorlock` (gleiche Inputs) |
| NixOS-Host deployen | `just ship <host> "<Nachricht>"` oder `just deploy <host>` – übers Mesh als root |
| Secrets bearbeiten | `just secrets <host>` (Touch ID für `op`) |
| Doku | `just docs-serve` (Vorschau), `just docs` (PDFs + öffentliches Repo) |
| Neuer Klon oder Worktree | einmal `direnv allow` darin |

Alle `mac-*`-Rezepte nehmen den Host als optionalen Parameter (Standard `gusto`; `zorlock` läuft per SSH nach einem `git pull` dort). Neue Dateien muss git kennen (`git add`), bevor ein Switch sie sieht.

## Fehlersuche

| Symptom | Prüfen |
| --- | --- |
| `ssh-add -L`: „The agent has no identities“ / „Could not open a connection“ | 1Password läuft und ist entsperrt, Settings → Developer → *Use the SSH agent*; `ls -l ~/.1password/agent.sock`; `echo $SSH_AUTH_SOCK` |
| ssh bietet den falschen Schlüssel an / „Too many authentication failures“ | `ssh -G <host> \| grep -E 'identityfile\|identityagent'` – YubiKey gesteckt: `identityagent none` und zuerst die Schlüsseldatei; sonst genau eine `.pub` aus `~/.ssh/pub/` |
| YubiKey steckt, aber 1Password fragt trotzdem | `which ssh` muss `/run/current-system/sw/bin/ssh` sein; `~/.ssh/yubikey/id_ed25519_sk_rk_<name>-s` (primär) oder `-r` (Ersatz) muss existieren (`ssh-keygen -K`, dann das Suffix anhängen) |
| YubiKey steckt, Anmeldung hängt oder scheitert | antippen, solange er blinkt; einmalig über 1Password: `ssh -o IdentityAgent=~/.1password/agent.sock <host>` |
| Hostkey passt nicht bei einem Lab-Host | Host neu installiert oder Schlüssel getauscht: Inventar aktualisiert? Dann `just mac-switch` (die Hostkeys gehören zum System) |
| `sops`, `tofu` nicht gefunden | nicht im Repo-Ordner, oder `direnv allow` fehlt |
| sops: „failed to get the data key“ | YubiKey gesteckt: rechtzeitig angetippt? `age-plugin-yubikey --list` muss den PIV-Schlüssel in Slot 2 ausgeben (er verschlüsselt `workstation-pq.age`, ist aber kein sops-Empfänger). Ohne YubiKey: `op read "op://<vault>/<item>/password" \| age-keygen -y` muss das `age1pq1…` von `&workstation-pq` in `.sops.yaml` ausgeben |
| MCP-Server verlangt bei jedem Start ein Antippen, oder `mcp-run: lab-secret failed` im MCP-Log von Claude | das Fenster des Agentenschlüssels: `lab-secret` muss im PATH sein, `~/.config/sops/age/agent-gusto-pq.age` muss existieren und der YubiKey rechtzeitig angetippt werden; den Grund nennt die Logzeile, die Aufrufe stehen in `~/.local/state/lab-secret/calls.jsonl`. `lab-secret stop` erzwingt ein neues Antippen. Solange nimmt `mcp-run` den Workstation-Schlüssel |
| `brew` installiert nichts / Tap fehlt | Taps kommen nur aus `flake.lock` (`mutableTaps = false`); `brew tap` und `brew update` sind nicht der Weg – Input anlegen, `just mac-switch` |
| Eine Einstellung greift nicht | einmal ab- und anmelden (Eingabequellen, manche Dock-/Finder-Schlüssel) |
| `.before-hm`-Dateien im Home | Reste vom ersten Switch; vergleichen und löschen |
| Ein MCP-Server verbindet nicht | im Terminal `mcp-run <server>` starten: hängt es an Touch ID oder sops, fehlt ein Wert in `mcp.yaml`, fehlt der Checkout? Die Desktop-App protokolliert nach `~/Library/Logs/Claude/mcp-server-<name>.log` |
| `homeassistant` hängt | Port in der URL muss 9583 sein, die Policy verwirft jeden anderen still (Timeout nach 30 s): `sops decrypt --extract '["homeassistant"]["url"]' hosts/gusto/mcp.yaml \| cut -d/ -f3` zeigt nur Host und Port; `nc -z homeassistant.peer.homelab.example 9583`; zeigt `netbird status -d` HA als „Connected“, aber ohne WireGuard-Handshake, steht Rosenpass in der NetBird-App auf HA auf an (strikt) – dort ausschalten (Rosenpass ist im ganzen Mesh dauerhaft aus) |
| SketchyBar zeigt „Accessibility?“ statt der Menüs | SketchyBar braucht Accessibility (System Settings > Privacy & Security > Accessibility); macOS fragt beim ersten Klick auf den Apfel. Die Erlaubnis hängt am Programm, nach einem SketchyBar-Update fragt macOS erneut |
| SketchyBar zeigt keine CPU-Kurve oder Raten | `pgrep -lx cpu_load network_load`; das Netzwerk-Item startet `network_load` neu, wenn die Schnittstelle der Default-Route wechselt, `sketchybar --reload` startet beide neu |
| SketchyBar zeigt keine Workspaces oder folgt nicht | `ls ~/Library/Application\ Support/HyprMac/state.json` (fehlt: HyprMac beendet oder Tiling pausiert); `launchctl print gui/$(id -u)/org.nix-community.home.sketchybar`; `~/Library/Logs/sketchybar/`; `sketchybar --trigger hyprmac_change` |
| NetBird getrennt | Menüleisten-App → Connect; `netbird status -d`; Daemon: `sudo launchctl print system/netbird` |

Weiter mit: [gruffi – der Heimrouter](gruffi.md).
