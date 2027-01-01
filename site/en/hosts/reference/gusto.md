# gusto – the admin workstation

gusto is the MacBook Pro everything in this repo is run from: deploys, secrets, Tofu, the docs. It is the second nix-darwin host next to zorlock, and the only machine in the lab a person sits at. This page is the complete reference for it – what is on it, where each part is configured, how it is used day to day and what to check when something does not work. *Why* it is built this way (Homebrew policy, NetBird as an app, the differences to zorlock) is on [macOS hosts](../explanation/macos-hosts.md).

## At a glance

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
| Secrets | `hosts/gusto/mcp.yaml` (the [Claude app's MCP servers](#the-claude-apps-mcp-servers)) and `atuin.yaml`, encrypted for the workstation age key, not for the machine; gusto's own host key opens only the lab cache's read key (`secrets/nix-cache.yaml`) and the agent gate's SSH keys (`hosts/gusto/agent-gate-fetch.yaml`, `agent-gate-ssh.yaml`), all through sops-nix |
| Monitoring | none; not in the topology, nothing in the lab depends on it (`criticality: lab`) |
| Backup | Arq 7 to Garage on aldrin, plus Time Machine |

## Files

| File | Content |
| --- | --- |
| `hosts/gusto/configuration.nix` | System: host name, Nix settings, Touch ID for sudo, taps, SSH known hosts, `SSH_AUTH_SOCK` for GUI apps, macOS settings, home-manager wiring |
| `hosts/gusto/home.nix` | admin's home: environment, links, zsh and its helpers, CLI/TUI tools, Ghostty, git |
| `hosts/gusto/ssh.nix` | `~/.ssh/config` and `~/.ssh/pub/` |
| `hosts/gusto/mcp.nix`, `mcp.yaml` | The Claude app's MCP servers: `mcp-run` and their entries in Claude's config files; their credentials (sops) |
| `hosts/gusto/claude-skills.nix`, `claude-skills/` | Claude Code skills, linked to `~/.claude/skills/<name>` so every session on gusto has them: `upstream-scan` ("prüfe upstream": reactions on issues, PRs and comments outside admin/*, forum threads, releases; scripts and thread list in `scripts/upstream-scan`, shared with Kiro; result in `~/.local/state/upstream-scan`). Skills made by hand in `~/.claude/skills` stay |
| `hosts/gusto/kiro-settings.nix` | Kiro CLI's notification and terminal title settings (#1483): every switch merges `chat.enableNotifications = true`, `chat.notificationMethod = "auto"` and `chat.terminalTitle = true` with `jq` into `~/.kiro/settings/cli.json` and leaves every other key as it is; the file stays writable for `kiro-cli settings`, and a second switch changes nothing. `~/.kiro` is a documented exception to XDG: it is the path kiro-cli reads |
| `hosts/gusto/sketchybar.nix` | SketchyBar in place of the menu bar: items, plugin scripts, HyprMac's status export |
| `pkgs/sketchybar-menus.nix` | `menus`, the helper that lists and opens the front app's menus for SketchyBar ([by Felix Kratz](https://github.com/FelixKratz/dotfiles/blob/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/helpers/menus/menus.c), GPL-3.0) |
| `pkgs/sketchybar-event-providers.nix` | `cpu_load` and `network_load`, which push the CPU load and an interface's rates to SketchyBar every two seconds ([by Felix Kratz](https://github.com/FelixKratz/dotfiles/tree/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/helpers/event_providers), GPL-3.0) |
| `hosts/gusto/dracula.nix` | the Dracula palette for `home.nix`, SketchyBar and HyprMac's focus border |
| `hosts/gusto/ssh/*.pub` | Public halves of the SSH keys (one per target), linked to `~/.ssh/pub/` |
| `hosts/gusto/agent-gate.nix`, `agent-gate.pub` | Remote Login, the key line, `from=`, the lab's commands and the `agent-gate-ula` daemon around the `agent-gate` module of the input `nixos-agent-gate`, for the AI agent's one forced-command key; that key's public half |
| `hosts/gusto/apps.json` | All software: casks, formulae, Mac App Store, nixpkgs (system, user, font), each with a note – `apps-list` |
| `modules/darwin/apps-lab.nix`, `.darwin-apps.json` | The lab's part of [admin/nix-darwin-apps](https://github.com/tioan/nix-darwin-apps): policy on, taps; the `apps` tool's settings |
| `darwin-apps` (input) | Module and schema for `apps.json`, the Homebrew policy, the tool behind `apps` (`install`, `uninstall`, `list`, `search`), `apps-list`, `apps-rm` |
| `darwin-rebuild-guard` (input) | The engine of the `mac-*` recipes |
| `.envrc` | `use flake` – direnv loads the devShell in the checkout |
| `docs/install-gusto.md` | Setting gusto up from scratch (private docs only) |

Flake inputs used only by gusto: `home-manager`, `nix-homebrew`, `homebrew-core`, `homebrew-cask`, `netbirdio-tap`, `stablyai-orca-tap`, `admin-formulae-tap`, `yetidevworks-drydock-tap`, `hyprmac`, `proxmark5`, `phos5gui`, and for the MCP servers `pyproject-nix`, `uv2nix`, `pyproject-build-systems`, and `arkkvm-mcp-src` – see [Flake inputs](inputs.md). The Homebrew policy (`darwin-apps`) applies to zorlock as well.

## What is installed

gusto was set up deliberately bare on 2026-10-21: no app list taken over from the previous installation, only a base. Anything else is added when it is needed (see [Day to day](#day-to-day)), so the list has grown since. The tables describe the main apps and are not complete; the complete, current list is `hosts/gusto/apps.json` – `apps-list`.

### Apps (Homebrew casks)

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

From the Mac App Store (`homebrew.masApps`, through `mas`; needs the App Store sign-in): **1Blocker**, **1Password for Safari**, **Ivory**, **TestFlight**, **Xcode** (for building HyprMac changes for upstream; the Command Line Tools stay the active developer directory, a build sets `DEVELOPER_DIR` itself). `zap` also removes App Store apps that are not declared; `just mac-switch` stops and asks first (see [macOS hosts](../explanation/macos-hosts.md)).

Before removing a cask that registers its own background services or a driver extension (Karabiner-Elements, for example), run the app's own uninstaller first. `zap` deletes the files but leaves those services registered; launchd keeps trying to start the missing app, and every attempt opens a "The file can't be found" dialog – about one every 10 seconds (happened 2026-11-21 after Karabiner was removed). Leftovers show up in `launchctl list | grep <vendor>` and `sudo launchctl list | grep <vendor>`; remove them with `launchctl bootout gui/$(id -u)/<label>` or `sudo launchctl bootout system/<label>`, and turn off the driver extension under System Settings > General > Login Items & Extensions.

### System-wide (nix-darwin)

`git`, `gh`, `just`, `jq`, `neovim` (`EDITOR`/`VISUAL`, kept across sudo), `curl`, `wget`, `rsync`; zsh as the system shell (`programs.zsh`); the font **Maple Mono NF** (Nerd Font) for Ghostty and the TUIs.

### admin (home-manager)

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
| GnuPG | `programs.gpg`, homedir `~/.local/share/gnupg` (`GNUPGHOME`, admin/nixlab#1225); the agent asks through `pinentry_mac`. `gpg.conf` and `gpg-agent.conf` are declared in `home.nix`; only keys and trust are restored by hand (admin/nixlab#76) |
| HyprMac | tiling window manager (Hyprland-style, chosen over AeroSpace on 2026-11-21). From its own flake (input `hyprmac`): the signed release DMG and the home-manager module `programs.hyprmac` the project ships ([module](https://github.com/zacharytgray/HyprMac/blob/f8f9c8e500d61653d4fec00e34504f5e735ee83e/nix/hm-module.nix) by Emil Nymann Sølyst, reworked by Zachary Gray). Started by launchd at login; Caps Lock held is the Hypr key, Hypr+Return opens Ghostty, Ghostty's quick terminal is ⌃⌥⌘T. Updates only with `just mac-upgrade` – HyprMac's own updater stays off for a Nix install. |
| Trickpad | trackpad gestures: three fingers left/right switch HyprMac workspaces, four fingers left/right step the focus through the tiles (`hyprmac://` links), resting one finger and tapping beside it sends Return/Escape. Own package `pkgs/trickpad.nix` (built from source without its updater, [after Eric Kuck's dotfiles](https://github.com/EricKuck/dotfiles/blob/c01ea776f1e8/packages/trickpad/default.nix)), real copy in Home Manager Apps for Accessibility, launchd agent, read-only `~/.config/trickpad/config.toml` |
| DockPin | keeps the Dock on the Dell instead of letting it jump to the LG at the bottom edge; Option held while pushing moves it on purpose. Own package `pkgs/dockpin.nix` (built from source with SwiftPM, without its Sparkle updater), real copy in Home Manager Apps for Accessibility, launchd agent; the allowed display is set in the app (only DELL U4021QW) |

### Repo tools (devShell)

`sops`, `age`, `opentofu`, `dnscontrol`, `nvd` – from `devShells.aarch64-darwin.default`, at the versions in `flake.lock`. They are there in every shell inside the checkout (direnv), not elsewhere. `dnscontrol` runs through `just dns-*`, which decrypts the credentials with sops – see [macOS hosts](../explanation/macos-hosts.md#dnscontrol). The docs tools (pandoc, WeasyPrint, Zensical) are not in it; `just docs` and `just docs-serve` fetch their own.

## Environment

| Variable / path | Value | Why |
| --- | --- | --- |
| `PATH` | Nix profiles, then `/opt/homebrew/bin:sbin`, then macOS' directories; `~/.local/bin` in front for admin | Nix wins over Homebrew, Homebrew over Apple's stubs; no `brew shellenv` anywhere |
| `SSH_AUTH_SOCK` | `~/.1password/agent.sock` | every SSH client talks to 1Password – in shells (home-manager) and GUI apps (`launchd.user.envVariables`) |
| `SOPS_AGE_KEY_CMD` | `sops-age-key` (`hosts/gusto/sops-yubikey.nix`) | sops gets the post-quantum workstation key (#857), decrypted by the YubiKey while one is plugged in (`~/.config/sops/age/workstation-pq.age` for the primary 41184579, `workstation-pq-40723684.age` for the backup) (one touch, cached for 15 s), else the PQ key from 1Password (`sops-age-workstation-pq`); `NIXLAB_SOPS_1PASSWORD=1` forces 1Password; never on disk in plain text |
| `EDITOR`, `VISUAL` | `nvim` | |
| `GOPATH` / `GOBIN` | `~/.local/share/go` / `~/.local/bin` | XDG; binaries into the one personal PATH directory |
| `CARGO_HOME` / `CARGO_INSTALL_ROOT` | `~/.local/share/cargo` / `~/.local` | same; `cargo install` writes to `<root>/bin` |
| `ZDOTDIR` | `~/.config/zsh` | set by the stub `~/.zshenv` home-manager writes |

### Files and links home-manager manages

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

## macOS settings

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
| | three- and four-finger horizontal swipe off (Trickpad's); full-screen apps via Control+Left/Right | `trackpad.TrackpadThreeFingerHorizSwipeGesture`, `TrackpadFourFingerHorizSwipeGesture = 0` |
| Windows | click on the wallpaper does not reveal the desktop, macOS edge-drag tiling off, Stage Manager off; Spaces in fixed order, one per display – for HyprMac | `WindowManager.EnableStandardClickToShowDesktop`, `EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag`, `EnableTilingOptionAccelerator`, `GloballyEnabled`; `dock.mru-spaces`, `spaces.spans-displays` |
| HyprMac | workspaces 1–6 on the Dell, 7–0 on the LG (names and pinned apps in `home.nix`, Crest on 1); with the AirPanel 16, 1–6 on the built-in display and 7–0 on the AirPanel (`workspaceMonitorsPerDisplaySet`, 1b, 2026-12-02); otherwise on the road HyprMac spreads them over the connected screens; Spotify (Hypr+M), Home Assistant (Hypr+H), NeoHtop (Hypr+A) and Bloom (Hypr+B) and the 1Password main window (Hypr+Ctrl+P) each in their own scratchpad, Hypr+Cmd+P opens 1Password Quick Access (sends its shortcut ⌘⌥\), Hypr+P pauses tiling (HyprMac default), Hypr+S keeps the main one (custom scratchpads, HyprMac 0.30.0 and later); 1Password, Shottr, Raycast, Alfred never tiled; saved layout per display set restored at login; HyprMac's own focus border in Dracula purple, floating windows outlined pink, inactive windows dimmed (1a, 2026-11-21, admin/nixlab#540 – in place of JankyBorders, which would outline the 1 px HyprMac leaves of hidden workspaces in the bottom-right corner) | `programs.hyprmac.settings`, `monitorSettings` (home-manager) |
| SketchyBar | bar at the top of every display (decided 2026-11-21, admin/nixlab#540): left the Apple item – a click swaps the workspaces for the front app's menus and back (after Felix Kratz' dotfiles; a click on a menu opens the real one, the menus follow the front app until the next click on the Apple item) – then the HyprMac workspaces of that display with their app icons – empty ones dimmed, the shown one framed, the focused one purple; a click focuses the workspace (`hyprmac://focus`) – then the active app; right Spotify (only while playing, click: play/pause), a CPU graph (click: Activity Monitor), upload and download rates of the default route's interface, network (click: port, hostname, IP, subnet mask, router – a click on a row copies it; right click: Network settings), volume (click: slider and output devices; right click: Sound settings; scroll: volume), battery, date and time (click: Calendar). CPU graph, rates and the two popups are after Felix Kratz' widgets ([dotfiles](https://github.com/FelixKratz/dotfiles/tree/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/items/widgets)), on trial since 2026-11-21 (2a–2c). Started by launchd as admin's agent. HyprMac writes `state.json` and triggers `hyprmac_change` on every change, and keeps 40 px at the top of the Dell, the LG, the AirPanel and the built-in display free; Sidecar needs its name in `maxSplitsPerMonitor` first. No metrics or dashboard: nothing to watch from the lab | `programs.sketchybar` (home-manager), `hosts/gusto/sketchybar.nix`; font `sketchybar-app-font` (`apps.json`) |
| Network names | `gusto` as computer, local host and SMB NetBIOS name | `networking.*Name`, `smb.NetBIOSName` |
| Language, region | English, Germany | not in Nix – set during macOS setup |

After each switch `activateSettings -u` runs as admin, so most settings apply without logging out.

## Nix

Experimental features `nix-command flakes`; only root is a trusted user; no channels; `min-free` 5 GiB / `max-free` 20 GiB; store optimisation on; garbage collection Sundays 12:15, everything older than 30 days. The only extra binary cache is the lab's (`modules/darwin/nix-cache-lab.nix`, #1083): it holds what ursalia's nightly prebuild built for gusto. Its read key comes through sops-nix, decrypted with gusto's post-quantum key `/var/lib/sops-nix/key.txt` only (not with the SSH host key); after a reinstall it is new, so update `.sops.yaml` and run `sops updatekeys secrets/nix-cache.yaml`. No community caches: every input follows nixpkgs, they would have no hits.

## Security

- **FileVault** on (macOS setup).
- **sudo with Touch ID** (`/etc/pam.d/sudo_local`, which macOS updates leave alone), working inside tmux too (`pam_reattach`).
- **Remote Login only for the agent gate**: sshd accepts keys only, no root, only admin, and only the one key declared in `hosts/gusto/agent-gate.nix` (`AuthorizedKeysFile none`) – see [Agent gate](#agent-gate). gusto's host key in the inventory and `.sops.yaml` is a recipient of the lab cache's read key only.
- **Keys only in 1Password**: SSH keys (agent), the sops age key (`op read`), the Arq credentials. Nothing private under `~/.ssh`. The MCP servers' credentials are in sops (`hosts/gusto/mcp.yaml`), readable only with that age key. One exception: the agent gate's three SSH keys (read-only deploy key, `agent-test`, `agent-read`) come through sops-nix, so that the gate works with nobody at the Mac.

## SSH

`~/.ssh/config` is generated (`hosts/gusto/ssh.nix`). At the very top, before any `Host` block: `IdentitiesOnly yes`, `Compression yes`, `SendEnv LANG LC_*` – first value wins in ssh_config, so nothing below can change them. Then one YubiKey `Match` block per lab host and GitHub (`IdentityAgent none`, the key handle from `~/.ssh/yubikey/`), applied only while the YubiKey is plugged in and nixpkgs' ssh is asking; `IdentityAgent ~/.1password/agent.sock` comes last, in `Host *`. Every `IdentityFile` names a **public** key in `~/.ssh/pub/`; that is how the agent knows which single key to offer.

Host keys: lab hosts from `inventory.json` (`/etc/ssh/ssh_known_hosts`), GitHub pinned; the rest goes to `~/.ssh/known_hosts` on first use.

| `ssh …` | Goes to | User | Key (`~/.ssh/pub/`) | Notes |
| --- | --- | --- | --- | --- |
| `aldrin`, `grammi`, `zummi`, `ursalia`, `cuckoosegg` (also `<host>.peer.homelab.example`) | `<host>.peer.homelab.example` (NetBird) | root | `<host>.homelab.example.pub` | generated from the inventory: every managed host except gusto |
| `zorlock` | `zorlock.peer.homelab.example` | admin | `zorlock.homelab.example.pub` | no root on macOS; when the mesh does not answer (FileVault screen), the short name tries Ethernet, Wi-Fi and a jump through gruffi by itself |
| `aldrin.homelab.example`, `grammi.homelab.example`, `sunni.homelab.example`, `zummi.homelab.example` | public address | admin | as above | fallback when the mesh is down – a direct root login is refused on public addresses (`modules/ssh.nix`), and TCP forwarding is off there, so it is no jump host to root |
| `ursalia-lan`, `tummi-wlan` | their home network address (cable, Wi-Fi), from the inventory | admin | `<host>.homelab.example.pub` | when the mesh is down, from the home LAN; `su -` with `just root-password-show <host>`, as sshd refuses root outside the mesh; from away `ssh -J gruffi-mesh …` |
| `remote-collector-unlock` | its site network address, port 2222 (its initrd) | root | `remote-collector.homelab.example.pub` | only while it waits for the disk passphrase: `netbird networks select -a remote-infrastruktur`, log in, `systemd-tty-ask-password-agent`, then `netbird networks deselect remote-infrastruktur`; the initrd's host key is pinned from the inventory |
| `zorlock-lan` | 198.51.100.86 (en0, Ethernet) | admin | `zorlock.homelab.example.pub` | forces Ethernet, from the home LAN; no cable yet; address from the inventory |
| `zorlock-wlan` | 198.51.100.112 (en1, Wi-Fi `homelab`) | admin | `zorlock.homelab.example.pub` | forces Wi-Fi |
| `zorlock-away` | 198.51.100.112 via `gruffi-mesh` | admin | `zorlock.homelab.example.pub` | forces the jump through gruffi, for away: the mesh does not route the Wi-Fi's network |
| `gruffi-mesh` | `gruffi.peer.homelab.example` (NetBird) | root | `gruffi.homelab.example.pub` | the home router over the mesh, jump host for `zorlock` and `zorlock-away` |
| `gruffi` | 198.51.100.1 | root | `gruffi.homelab.example.pub` | home router (Flint 4, OpenWrt, OpenSSH) |
| `homeassistant` (also `homeassistant.peer.homelab.example`) | `homeassistant.peer.homelab.example` (NetBird) | root | `homeassistant.homelab.example.pub` | the "Terminal & SSH" app on Home Assistant OS, [the way back in](../../network/explanation/access.md#home-assistant-ssh) |
| `homeassistant-lan` | 198.51.100.168 | root | `homeassistant.homelab.example.pub` | the same from the private home network, for when NetBird is down |
| `arkkvm`, `arkkvm01` | `arkkvm01` (DHCP name) | root | `arkkvm.pub` | |
| `hackspace-router` | jump.hackspace.example | admin | `hackspace.example.pub` | jump host; forwards 8006 → Proxmox, 8080/8081 → Home Assistant |
| `vogon`, `amnesia`, `unifi` | `<name>.internal.hackspace.example` via `hackspace-router` | root | `<name>.internal.hackspace.example.pub` | |
| `git.hackspace.example` | | git | `git.hackspace.example.pub` | |
| `edi` | | admin | – | `HostKeyAlgorithms +ssh-rsa` |
| `switch-*`, `172.31.64.*`, `172.31.65.*` | | bernd (switches) | – | old switches: *adds* SHA-1 KEX, `ssh-rsa`, CBC ciphers |
| `github.com` | | git | `github.com.pub` | ControlMaster, 60 s |
| `github-443` | ssh.github.com:443 | git | `github.com.pub` | for networks that block port 22 |
| `agent-read` | `grammi.peer.homelab.example` | agent-read | sops: `agent-gate-ssh.yaml` | the agent gate's metrics, alerts and logs (`hosts/grammi/agent-read.nix`) |
| `github-agent-gate` | github.com | git | sops: `agent-gate-fetch.yaml` | the agent gate's `fetch`: deploy key, read-only, admin/nixlab only (`terraform/github`), no agent, so it works unattended; block in `hosts/gusto/agent-gate.nix` |
| `agent-test` | `tummi.peer.homelab.example` | agent-test | sops: `agent-gate-ssh.yaml` | the agent gate's tests on tummi: VM tests (`ssh-ng://agent-test`), containers, VMs (`hosts/tummi/agent-test.nix`) |

The public names carry `HostKeyAlias <host>.peer.homelab.example`, so all of them are checked against the one host key in the inventory. A new managed host appears here by itself after `just mac-switch` – only its public key file has to be added to `hosts/gusto/ssh/`.

## Agent gate

An AI coding agent works from a checkout on the work Mac and has no Nix and no access to the lab. For evaluation, builds, `nix fmt` and read-only questions to the hosts it uses gusto through one SSH key whose line in `authorized_keys` is `restrict,command="…/agent-gate" <key>`: whatever the client asks for, `agent-gate` runs a command from a fixed list or refuses. The gate itself – dispatcher, word check, built-in commands, limits, log – is the `agent-gate` module of the input [nixos-agent-gate](https://github.com/tioan/nixos-agent-gate/blob/v0.1.0/README.md), described in its README; `hosts/gusto/agent-gate.nix` holds the key, `from=`, the fetch settings and the lab's commands.

- **Key**: a Secure Enclave key on the work Mac (`sc_auth create-ctk-identity -k p-256-ne -t none`, type `sk-ecdsa-sha2-nistp256@openssh.com`), not exportable, but usable by any process of that user without Touch ID or Apple Watch. `-t bio` does not work: the signatures Apple's provider makes for it fail verification (tested 2026-11-24 on macOS 27.2, with sshd and `ssh-keygen -Y verify`). Public half: `hosts/gusto/agent-gate.pub`.
- **Commands**: the built-in ones (`selftest`, `sync <name>`, `fetch <name> <branch> [repo]`, `clean <name>`, `cleanall`; what they check and refuse is in the module's README) and the lab's, in `hosts/gusto/agent-gate.nix`. The sender of `sync`, on a Mac: `git ls-files -z | COPYFILE_DISABLE=1 tar -czf - --no-mac-metadata --no-xattrs --null -T - | ssh gusto-agent sync <name>`, otherwise macOS adds `._*` files, which the gate drops. `fetch` exists because the agent's own safety layer refuses an upload (admin/nixlab#617): without `repo` gusto fetches from admin/nixlab with a read-only deploy key (`github-agent-gate`), with `repo` from a public repository on the gate's list (`nixos-agent-gate`, `nixos-testbed`), over HTTPS. The lab's commands: `check <name>` (`nix flake check`, aarch64-darwin), `xcheck <name> <check> […]` (the named `checks.x86_64-linux` of the tree, at least one, built on tummi as the untrusted user `agent-test` – for any tree), `fmt <name>` (the formatter of the configuration gusto runs, not of the tree, prints the diff), `testbed <name> <app> [combo …]` (the test bed's combinations of the tree's `legacyPackages.x86_64-linux.testbed.<app>`, all or the ones named, built on tummi as `agent-test` as for `xcheck`; [test bed](../../operate/how-to/testbed.md)), `vmtest <name> [check …]` (the tree's VM tests, all of `lib.vmTests` or the ones named, built on ursalia; the tree's justfile is not run; `vmtest <name> tummi [check …]` builds on tummi instead), `ctest <name> <host> <container> [port [segment …]]` (the image pinned in the tree's `hosts/<host>/container-images.json`, by digest, as a smoke test on tummi: state, HTTP status of `/<segment>/…`, newest log lines), `vm start <name> <id> <host>`, `vm stop <id>`, `vm list`, `vm <id> version|failed|active <unit>|container <name>|journal <unit>|http <port> [segment …]|console` (a throwaway VM of a NixOS host on tummi, see below), `tummi status|clean`, `host <host> version|failed|active <unit>|container <name>` (read-only questions to the NixOS hosts; `container gw-remote` asks for `container@gw-remote.service`), `query` and `query_range <range> <step>` (stdin: a PromQL/MetricsQL expression for VictoriaMetrics, range and step like `30m`, `6h`, `7d`), `alerts` (vmalert's current alerts), `journal <host> <unit>` (newest 200 lines of the last 7 days from VictoriaLogs, only for units on the allowlist in `hosts/grammi/agent-read.nix`). Every argument is a plain word.
- **No code of the tree as admin** (admin/nixlab#1720): Nix evaluates the tree only inside a `sandbox-exec` jail that reads the Nix store, the system and `~/.cache/agent-gate`, with an empty environment, its own HOME and no agent socket (so no other file of admin's and no SSH key, also through a `path:` flake input; sops-nix's `/run/secrets.d` is denied explicitly). Builds on tummi and ursalia get the resulting `.drv` files only. What remains: the tree's derivations are still built, on gusto by the Nix build users with `sandbox = false` (the macOS default), so with gusto's network; evaluation may fetch flake inputs from any URL gusto reaches; ursalia builds them for `root`, a trusted client.
- **Log**: `~/.local/state/agent-gate/gate.log`, one line per call; the trees and fetch mirrors are in `~/.cache/agent-gate`.
- **Limit**: whoever can use the key can have gusto build a tree of their choosing, but no program of the tree runs as admin (admin/nixlab#1720): Nix evaluates it only inside a `sandbox-exec` jail that reads the Nix store, the system and `~/.cache/agent-gate`, with an empty environment, its own HOME and no agent socket, and builds on tummi and ursalia get the resulting `.drv` files only. What remains: derivations are built by the Nix build users on gusto with `sandbox = false` (the macOS default), so with gusto's network; evaluation may fetch flake inputs from any URL gusto reaches; ursalia builds for `root`, a trusted client. The key's protection is still a boundary - it cannot be copied, but nothing asks before it signs.
- **`from=`** (admin/nixlab#1229): the work Mac's reserved IPv4 address and the ULA `/64` of its network, both from the inventory (`hosts.work-mac`). Not a single IPv6 address: macOS sends from temporary addresses, and the delegated prefix changes. The agent connects to `gusto-agent.homelab.example`, which gruffi answers with gusto's IPv4 and ULA address (`fd12:3456:789a:c1::10`, `ipv6UlaOnHost`, set on `en0` by the launchd daemon `agent-gate-ula` while gusto is at home), so the work Mac sends from a ULA address when it uses IPv6; `gusto.local` would end on link-local, which `from=` refuses. A work Mac that asks another resolver by default (its employer's DNS, no NetBird) does not resolve that name; it asks gruffi only for `lan`. Its `~/.ssh/config` entry for `gusto-agent` then has `HostName gusto.lan`; its `HostKeyAlias` stays, so the host key already pinned keeps being checked (tested 2026-12-14). By default ssh takes the A record first (RFC 6724 ranks IPv4 above a ULA) and does not fall back to IPv6 when the key is refused: the work Mac has to hold its reserved address before `from=` is live. While both Macs are in home-private this is an extra hurdle, not a boundary: a device in the same segment can forge a source address. A move of the work Mac into its own segment is an inventory change.
- **Away from home** (admin/nixlab#2208): when gusto and the work Mac are not both at home, `ssh gusto-agent` and the mailbox go through `gate.homelab.example:22022`, an L4 service (mode `tcp`) of the NetBird reverse proxy on grammi that passes the connection to gusto's port 22 over the mesh. The work Mac is not in the mesh. `scripts/kiro-dispatch/gate_path.py` writes the choice into the ssh configuration: `gusto.lan` if its port 22 answers within 4 s, else the proxy; the pinned host key stays the same. `from=` therefore also holds the mesh's ranges, not the proxy's address, because the proxy gets a new random one at every start. NetBird lets only the proxy reach gusto's port 22. From outside, the protection is the Secure Enclave key, the forced command and the command list, plus a rate limit per source on grammi (30 new connections a minute after a burst of 60, alert `GateConnectionFlood`); mTLS is planned (admin/nixlab#2209). sshd exempts these addresses from its penalties (`PerSourcePenaltyExemptList`): behind the proxy every client has the same address, and a scanner would lock out the work Mac.
- **Host questions** use the 1Password agent through `~/.ssh/config`; 1Password may ask for an approval on gusto.
- **Tests on tummi** (`vmtest … tummi`, `ctest`, `vm`, `tummi`) go on to the user `agent-test` there (`ssh agent-test`, key `agent-test (tummi)` from sops (`agent-gate-ssh.yaml`), public half `hosts/gusto/ssh/agent-test.pub`; key line `restrict,from="<mesh ranges>",command="…/agent-test"`). agent-test (the `agent-test` module of the input `nixos-agent-gate`, lab values in `hosts/tummi/agent-test.nix`) checks every word again and logs each request (`journalctl -t agent-test` on tummi). VM tests build in tummi's nix-daemon as an *untrusted* client. Containers and VMs run as the user, rootless; its traffic reaches the internet only (no private or CGNAT range, no mesh, no LAN, none of tummi's own addresses, no IPv6), `/data` is closed to it by an ACL. Limits: 8 of 16 threads and 24 GB for everything of the user and for the nix-daemon, a 100 GB scratch image for home, Podman storage and VM disks, one container test at a time (and none while a VM test builds), at most two VMs, each stopped after 2 h. The VMs (`lib.agentVms.<host>`: the input's `agent-vm` module and `modules/agent-vm-lab.nix`) are the host's own configuration without secrets: a fresh host key, so sops-nix decrypts nothing and units that need a secret fail – expected; no Secure Boot, LUKS, watchdog, NetBird or nightly pull. `tummi clean` stops all VMs and empties the scratch. The same rules hold for the nix-daemon's build users (group nixbld): a fixed-output build runs in tummi's network and its hash is checked only afterwards. Still open: containers and VMs leave through the home line's address – a test against the lab's public vhosts can get the home line banned by CrowdSec (only the noise scenarios are exempt); DNS through resolved also resolves internal names.
- **Metrics, alerts, logs** go on to the user `agent-read` on grammi (`ssh agent-read`, key `agent-read (grammi)` from sops (`agent-gate-ssh.yaml`), public half `hosts/gusto/ssh/agent-read.pub`). Its key line is `restrict,from="<mesh ranges>",command="…/agent-read"`; agent-read (the `agent-read` module of the input `nixos-agent-gate`, lab values in `hosts/grammi/agent-read.nix`) checks every word again, sends requests only to the read paths (`/api/v1/query`, `/api/v1/query_range`, `/api/v1/alerts`, `/select/logsql/query`, never VictoriaMetrics' admin endpoints on the same port) and logs each request with its expression to grammi's journal (`journalctl -t agent-read`). Journal units: allowlist, not denylist – a unit is added only after checking that its log holds no secrets; containers, nginx/Traefik, NetBird, Pocket ID, paperless and restic stay out.

## git

`~/.config/git/config`: name `admin`, address `mail@personal.example`; below `~/Projects/homelab/` (`includeIf gitdir:`) `admin@homelab.example`. `init.defaultBranch = main`, `pull.rebase = true`, alias `lg = log --oneline`. GitHub over SSH with the key `github.com SSH (admin)` from 1Password; `gh` for the API.

## NetBird

The official app from NetBird's tap (cask `netbird-ui`, formula `netbird` for the daemon), pinned as the input `netbirdio-tap`. Sign-in by SSO (Pocket ID) in the app, peer name `gusto`, group `admin-workstations` (Hackspace devices, docs site). Rosenpass is **off** on the workstation (since 2026-10-21) and mesh-wide for good (since 2026-10-24; deprecated upstream). The version follows the tap, not `nixpkgs-netbird`; `just mac-upgrade` prints both. Details and the comparison with zorlock: [macOS hosts](../explanation/macos-hosts.md#netbird-on-the-two-macs).

## The Claude app's MCP servers

The desktop app and Claude Code start their local MCP servers as stdio processes through `mcp-run <server>` (`hosts/gusto/mcp.nix`, set up on 2026-10-23). On every start `mcp-run` decrypts only that server's section of `hosts/gusto/mcp.yaml` (`moneymoney` has none and starts without sops). The file is encrypted with sops for the keys `workstation-pq` and `admin-pq`; the YubiKey (one touch) or `op` (Touch ID) supplies the key while doing so. Then `mcp-run` starts the server. No credential is in any of Claude's config files.

Once the agent's own key `agent-gusto-pq` exists (`~/.config/sops/age/agent-gusto-pq.age`, encrypted to the YubiKeys, admin/nixlab#1966), `mcp-run` decrypts through `lab-secret` first (`scripts/lab-secret`). A small daemon on a Unix socket (`$XDG_RUNTIME_DIR/lab-secret`, or a 0700 directory under `$TMPDIR`) asks for one YubiKey touch, keeps the key only in memory and decrypts `mcp.yaml` for every call in the next 30 minutes without asking. The window is fixed, not sliding. After it the daemon drops the key and exits, and the next call asks again. Only `hosts/gusto/mcp.yaml` is decrypted this way; any process of the same user may ask. If `lab-secret` fails (no YubiKey, touch missed), `mcp-run` falls back to the workstation key described above. Each call appends one JSON line (schema version `v`, time, result, file, calling process and its parent, the caller's label) to `$XDG_STATE_HOME/lab-secret/calls.jsonl`. `lab-secret stop` drops the key at once.

| Server | What | Start | Credentials in `mcp.yaml` | Desktop | Claude Code |
| --- | --- | --- | --- | --- | --- |
| `homeassistant` | [ha-mcp](https://github.com/homeassistant-ai/ha-mcp) as an app (add-on) on the Raspberry Pi, port 9583 | `mcp-proxy` (nixpkgs), bridges stdio to streamable HTTP | `homeassistant.url`: the app's secret URL, host `homeassistant.peer.homelab.example` | yes | yes |
| `arkkvm` | [arkkvm-mcp](https://github.com/tioan/arkkvm-mcp) | `arkkvm-mcp`, built from its `uv.lock` (`pkgs/uv-mcp.nix`, source pinned in `flake.lock`), host `arkkvm01`, keyboard layout `de` | `arkkvm.password` | yes | yes |
| `moneymoney` | [moneymoney-mcp](https://github.com/pipamann/moneymoney-mcp) by Leon Heuser, read-only, through AppleScript to the running, unlocked app | `moneymoney-mcp`, built from tag [v0.4.0](https://github.com/pipamann/moneymoney-mcp/tree/3266505c450ff92ceaa79df3d59965f8ea28f22f) (`pkgs/moneymoney-mcp.nix`) | none | yes | no |

- **ha-mcp rather than the built-in "Model Context Protocol Server" integration:** the built-in one only sees what is exposed to Assist and has no device registry. ha-mcp can handle automations, dashboards, registries, history and more, with write access. That is deliberate: Claude asks before every tool call, and ha-mcp takes a backup before it changes anything. The app talks to HA through the Supervisor, so no long-lived token is needed. Its secret URL is in the app's log at start.
- **Reached over the mesh:** the same URL works at home and away. The NetBird policy `home-assistant-mcp` (`terraform/netbird/home-assistant.tf`) allows `admin-workstations` → HA, TCP 9583 only. Outside the LAN and the mesh the URL alone is of no use.
- **No MoneyMoney in Claude Code:** transaction texts are text from strangers (anyone sending money picks the reference), so a way in for prompt injection, and Claude Code has a shell and sops on gusto.
- **Configuration:** every switch merges the servers with `jq` into `mcpServers` of `~/Library/Application Support/Claude/claude_desktop_config.json` and `~/.claude.json`, by name. Servers added by hand stay; one removed here has to be deleted there by hand. The apps read the file at start, so restart them after a switch.
- **Changing credentials:** `cd ~/Projects/homelab/nixlab && sops hosts/gusto/mcp.yaml`. The change applies from the next server start, without a switch, because `mcp-run` reads the file in the working copy. The HA URL can be taken straight from the clipboard, with its host replaced by the mesh name:
  `cd ~/Projects/homelab/nixlab && sops set hosts/gusto/mcp.yaml '["homeassistant"]["url"]' "\"$(pbpaste | sed -E 's#^http://[^/]+#http://homeassistant.peer.homelab.example:9583#')\""`
- **arkkvm built from its `uv.lock`, not `uv run` from a checkout** (since 2026-11-15, admin/nixlab#313): the code sits read-only in the store and every dependency is the exact wheel the lock names, checked against its hash. The password reaches the server as `ARKKVM_PASSWORD_FILE` pointing at a pipe (process substitution): read once at start, not in the process environment, which other processes of the same user can read, and never on disk. Updating: push in the server's repo (with `uv.lock`), then `nix flake update arkkvm-mcp-src`, `just mac-switch`, restart the app.
- **Feedbin removed** (2026-12-07, admin/nixlab#1005): Feedbin is replaced by Karakeep + Readeck; the `feedbin` server (admin/FeedbinMCP, archived) is gone.
- **MoneyMoney built from the tag, not `npx -y moneymoney-mcp`:** upstream's `npx` resolves the newest release and its dependency ranges from npm on every start; for a server that reads the bank accounts the build from `package-lock.json` is pinned and fetches nothing at start. An update means bumping version and hashes (see the package file). Read-only on purpose: without `--enable-transfers` the `create_bank_transfer` tool does not exist. At the first access macOS asks under Automation whether Claude may control MoneyMoney (System Settings → Privacy & Security → Automation). Error `DATABASE_LOCKED`: unlock MoneyMoney.

## Proxmark5 and Phos5GUI

gusto carries the Proxmark5 tools from two own flakes: `proxmark3-pm5` (client and firmware) and `pm5-ble-bridge` from admin/nix-proxmark5, and `phos5gui` (the desktop GUI, start it with `phosphor`) from admin/nix-phos5gui. Wireless access to the PM5 BWM was built in admin/nixlab#1216. The pins are in [Flake inputs](inputs.md).

### Connect wirelessly

Ports are not found by scanning. Add them to `PHOSPHOR_TCP_PORTS` or to the file `$XDG_CONFIG_HOME/phos5gui/tcp-ports` (else `~/.config/phos5gui/tcp-ports`); the GUI only offers what detection finds there and on USB.

| Link | Port entry | Notes |
| --- | --- | --- |
| USB | detected | The only link for flashing firmware, bootrom and FPGA. Over `tcp:` and `ble:` the GUI refuses it. |
| Wi-Fi | `tcp:Proxmark5.local:18888` | 18888 is the default of `pm5 bwm wifi on --port`; use the port you set on the BWM. The mDNS name works: the GUI resolves it once per app start and hands the address to the client, so not every command waits for a new lookup (admin/nix-phos5gui#35). Timeouts are three times longer. |
| Bluetooth LE | `ble:Proxmark5` | The BWM's default name, or the peripheral UUID from `proxmark3 --list`. The native `proxmark3` client opens the port itself, no `pm5-ble-bridge`. One client at a time, so everything on BLE is serialized. |

### Set up Wi-Fi

The "WI-FI SETUP" button in the BWM panel runs `pm5 bwm wifi on|status|off` over the active link and offers to switch to the `tcp:<ip>:<port>` it finds. The switch lasts until the GUI exits; put the address into `tcp-ports` to keep it.

- **No Wi-Fi setup over unpaired BLE.** Without pairing the BLE link is not encrypted, so the password would go out in clear. Over `ble:` the GUI asks the BWM (`pm5 bwm ble status`); if pairing is off or unknown, it refuses `pm5 bwm wifi on` and has no override. Status and stopping Wi-Fi still work. Set Wi-Fi up over USB, over `tcp:`, or turn pairing on first.
- The Wi-Fi password is not stored: the GUI runs the command as its own one-shot client with `--incognito`, so it does not reach the client's history or log.

### Pair over BLE

The "BLE PAIRING" button in the BWM panel (admin/nix-phos5gui#25) shows BLE on/off, the pairing state, whether the PIN is still the factory `123456`, and the number of bonded devices. It turns pairing on with a PIN (`pm5 bwm ble pairing --on -k <pin>`), changes the PIN, turns pairing off, and forgets all bonds (`pm5 bwm ble forget --all`).

- The PIN has exactly 6 digits and must not be `123456`.
- Over USB and `tcp:` everything is allowed. Over `ble:` with pairing required you may change the PIN; turning pairing off and forgetting bonds need a confirmation. Over `ble:` without pairing, setting the PIN and turning pairing on are refused.
- **First connect:** macOS shows the PIN prompt during the first `ble:` connect. The probe waits up to 45 s for it (admin/nix-phos5gui#33), so enter the PIN of the BWM there instead of cancelling.
- macOS asks for Bluetooth access at the first `ble:` use. Allow it for the app that started the GUI; if you declined, switch it on under System Settings → Privacy & Security → Bluetooth. The app bundle carries `NSBluetoothAlwaysUsageDescription` for this.

### Command line and card blink

- `--port <port>` (repeatable) on the command line is tried before everything else (admin/nix-phos5gui#29), e.g. `open -n "…/Phosphor 2.2 GUI.app" --args --port /dev/cu.usbmodem1101`.
- **Card blink (opt-in):** the PM5 LED flashes green three times when a scan finds a card (admin/nix-phos5gui#14, #36). Off by default; write `on` into `$XDG_CONFIG_HOME/phos5gui/card-blink` (else `~/.config/phos5gui/card-blink`) to switch it on. It works over USB, `tcp:` and `ble:`.

### Pins and status

- gusto pins `proxmark5` v0.2.2 (client and firmware) and `phos5gui` v0.1.10. The client has native `ble:` on macOS and the `pm5 bwm` command tree since v0.2.0 (proxmark3 `df01f8a`).
- The code is merged in admin/nix-phos5gui: [#3](https://github.com/tioan/nix-phos5gui/pull/3) (`tcp:` transport), [#5](https://github.com/tioan/nix-phos5gui/pull/5) (`ble:` through the client), [#6](https://github.com/tioan/nix-phos5gui/pull/6) (Wi-Fi setup), [#7](https://github.com/tioan/nix-phos5gui/pull/7) (README), [#25](https://github.com/tioan/nix-phos5gui/pull/25) (BLE pairing), and the follow-ups [#14](https://github.com/tioan/nix-phos5gui/pull/14) (card blink), [#29](https://github.com/tioan/nix-phos5gui/pull/29) to [#36](https://github.com/tioan/nix-phos5gui/pull/36) and [#39](https://github.com/tioan/nix-phos5gui/pull/39) (scan runs `hf 14a info` once, one capabilities probe per connection).
- Hardware-tested on gusto: the native `ble:` transport on 2026-12-12; BLE with pairing, Wi-Fi over `tcp:Proxmark5.local:18888` and the follow-up stack on 2026-12-13; the #37 fix over Wi-Fi on 2026-12-14. The Wi-Fi setting survives a power cycle of the BWM (2026-12-14: PM5 off and back on, battery only without USB; the app connected over `tcp:Proxmark5.local:18888` on its own and a scan worked).
- **Open:** `client_ng` does not yet refuse NG payloads over 512 bytes: the client cuts the hex string at 1024 characters, so a longer frame gets no reply. It should fail with a clear error instead. The panel queries stay below the limit. Tracked in [admin/nix-phos5gui#40](https://github.com/tioan/nix-phos5gui/issues/40).

## Backup

- **Arq 7** backs up the whole disk to the Garage bucket on aldrin, with its own backup plan for gusto (the previous MacBook's plan is kept for restores only). Encryption password and Garage credentials are in 1Password.
- **Time Machine** in addition.
- Nothing on gusto needs a backup to be rebuilt: the system and the dotfiles are this repo, the keys are in 1Password. A backup is for data.

## Day to day

| Task | How |
| --- | --- |
| Add or remove apps and CLI tools | `apps [term]` (any directory; `just apps` in the checkout) – one round: search, pick, change the search, pick again …, then one switch and one commit ([how-to](../../operate/how-to/software.md)); a tool with configuration: `programs.<tool>` in `hosts/gusto/home.nix` |
| Install / uninstall like brew | `apps install <name>…` / `apps uninstall <name>…` (also `remove`, `rm`, `apps-rm`): switch and commit without a round; casks go with their data (`zap`) |
| See what is declared | `apps-list` |
| Update apps (Homebrew) | `just mac-upgrade` – bumps only the tap inputs, switches, `brew upgrade`, summary; then commit `flake.lock` |
| Update the system (Nix) | `git pull` (ursalia moves `nixpkgs-darwin`, `nix-darwin` and `home-manager` every night once both Macs build on zorlock) → `just mac-switch` → also `just mac-switch zorlock` (same inputs) |
| Deploy a NixOS host | `just ship <host> "<message>"` or `just deploy <host>` – over the mesh as root |
| Edit secrets | `just secrets <host>` (Touch ID for `op`) |
| Docs | `just docs-serve` (preview), `just docs` (PDFs + public repo) |
| New checkout or worktree | `direnv allow` once inside it |

All `mac-*` recipes take the host as an optional parameter (default `gusto`; `zorlock` runs over SSH after a `git pull` there). New files must be known to git (`git add`) before a switch sees them.

## Troubleshooting

| Symptom | Check |
| --- | --- |
| `ssh-add -L`: "The agent has no identities" / "Could not open a connection" | 1Password running and unlocked, Settings → Developer → *Use the SSH agent*; `ls -l ~/.1password/agent.sock`; `echo $SSH_AUTH_SOCK` |
| ssh offers the wrong key / "Too many authentication failures" | `ssh -G <host> \| grep -E 'identityfile\|identityagent'` – YubiKey plugged in: `identityagent none` and the key handle first; else exactly one `.pub` from `~/.ssh/pub/` |
| YubiKey plugged in, but 1Password asks anyway | `which ssh` must be `/run/current-system/sw/bin/ssh`; `~/.ssh/yubikey/id_ed25519_sk_rk_<name>-s` (primary) or `-r` (backup) must exist (`ssh-keygen -K`, then add the suffix) |
| YubiKey plugged in, login hangs or fails | touch it while it blinks; to use 1Password for once: `ssh -o IdentityAgent=~/.1password/agent.sock <host>` |
| Host key mismatch for a lab host | host reinstalled or key rotated: inventory updated? Then `just mac-switch` (known hosts are part of the system) |
| `sops`, `tofu` not found | not in the checkout, or `direnv allow` missing |
| sops: "failed to get the data key" | YubiKey plugged in: touched in time? `age-plugin-yubikey --list` must print the PIV key in slot 2 (it encrypts `workstation-pq.age` but is no sops recipient). Without it: `op read "op://<vault>/<item>/password" \| age-keygen -y` must print the `age1pq1…` of `&workstation-pq` in `.sops.yaml` |
| MCP server asks for a touch on every start, or `mcp-run: lab-secret failed` in Claude's MCP log | the agent key window: `lab-secret` must be on the PATH, `~/.config/sops/age/agent-gusto-pq.age` must exist and the YubiKey must be touched in time; the reason is in the log line, the calls in `~/.local/state/lab-secret/calls.jsonl`. `lab-secret stop` forces a new touch. Meanwhile `mcp-run` uses the workstation key |
| `brew` installs nothing / tap missing | taps come only from `flake.lock` (`mutableTaps = false`); `brew tap` and `brew update` are not the way – add an input, `just mac-switch` |
| A setting did not apply | log out and in once (input sources, some Dock/Finder keys) |
| `.before-hm` files in the home directory | left by the first switch; compare and delete |
| An MCP server does not connect | run `mcp-run <server>` in a terminal: does it hang at Touch ID or sops, is a value missing in `mcp.yaml`, is the checkout missing? The desktop app logs to `~/Library/Logs/Claude/mcp-server-<name>.log` |
| `homeassistant` hangs | the URL's port must be 9583, the policy silently drops any other (timeout after 30 s): `sops decrypt --extract '["homeassistant"]["url"]' hosts/gusto/mcp.yaml \| cut -d/ -f3` shows only host and port; `nc -z homeassistant.peer.homelab.example 9583`; if `netbird status -d` shows HA as "Connected" but without a WireGuard handshake, Rosenpass in the NetBird app on HA is on (strict) – turn it off there (Rosenpass is off for good in the whole mesh) |
| SketchyBar shows "Accessibility?" instead of menus | SketchyBar needs Accessibility (System Settings > Privacy & Security > Accessibility); macOS asks on the first click on the Apple item. Its grant is tied to the binary, so after a SketchyBar update it is asked again |
| SketchyBar shows no CPU graph or rates | `pgrep -lx cpu_load network_load`; the network item restarts `network_load` when the default route's interface changes, `sketchybar --reload` restarts both |
| SketchyBar shows no workspaces or does not follow | `ls ~/Library/Application\ Support/HyprMac/state.json` (missing: HyprMac quit or tiling paused); `launchctl print gui/$(id -u)/org.nix-community.home.sketchybar`; `~/Library/Logs/sketchybar/`; `sketchybar --trigger hyprmac_change` |
| NetBird disconnected | menu-bar app → Connect; `netbird status -d`; daemon: `sudo launchctl print system/netbird` |

Next: [gruffi – the home router](gruffi.md).
