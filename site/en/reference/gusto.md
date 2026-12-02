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
| Secrets | only `hosts/gusto/mcp.yaml` (the [Claude app's MCP servers](#the-claude-apps-mcp-servers)), encrypted for the workstation age key from 1Password; gusto has no host key of its own |
| Monitoring | none; not in the topology, nothing in the lab depends on it (`criticality: lab`) |
| Backup | Arq 7 to Garage on aldrin, plus Time Machine |

## Files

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

Flake inputs used only by gusto: `home-manager`, `nix-homebrew`, `homebrew-core`, `homebrew-cask`, `netbirdio-tap`, `stablyai-orca-tap`, `yetidevworks-drydock-tap`, `hyprmac`, `proxmark5`, and for the MCP servers `pyproject-nix`, `uv2nix`, `pyproject-build-systems`, `arkkvm-mcp-src`, `feedbin-mcp-src` – see [Flake inputs](inputs.md). The Homebrew policy (`darwin-apps`) applies to zorlock as well.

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
| HyprMac | tiling window manager (Hyprland-style, chosen over AeroSpace on 2026-11-21). From its own flake (input `hyprmac`): the signed release DMG and the home-manager module `programs.hyprmac` the project ships ([module](https://github.com/zacharytgray/HyprMac/blob/f8f9c8e500d61653d4fec00e34504f5e735ee83e/nix/hm-module.nix) by Emil Nymann Sølyst, reworked by Zachary Gray). Started by launchd at login; Caps Lock held is the Hypr key, Hypr+Return opens Ghostty, Ghostty's quick terminal is ⌃⌥⌘T. Updates only with `just mac-upgrade` – HyprMac's own updater stays off for a Nix install. |
| Trickpad | trackpad gestures: three fingers left/right switch HyprMac workspaces (`hyprmac://` links), resting one finger and tapping beside it sends Return/Escape. Own package `pkgs/trickpad.nix` (built from source without its updater, [after Eric Kuck's dotfiles](https://github.com/EricKuck/dotfiles/blob/c01ea776f1e8/packages/trickpad/default.nix)), real copy in Home Manager Apps for Accessibility, launchd agent, read-only `~/.config/trickpad/config.toml` |
| DockPin | keeps the Dock on the Dell instead of letting it jump to the LG at the bottom edge; Option held while pushing moves it on purpose. Own package `pkgs/dockpin.nix` (built from source with SwiftPM, without its Sparkle updater), real copy in Home Manager Apps for Accessibility, launchd agent; the allowed display is set in the app (only DELL U4021QW) |

### Repo tools (devShell)

`sops`, `age`, `ssh-to-age`, `opentofu`, `nvd` – from `devShells.aarch64-darwin.default`, at the versions in `flake.lock`. They are there in every shell inside the checkout (direnv), not elsewhere. `dnscontrol` comes from `devShells.aarch64-darwin.dns` and is only there in the DNSControl folder, behind a wrapper that decrypts the credentials with sops – see [macOS hosts](../explanation/macos-hosts.md#dnscontrol). The docs tools (pandoc, WeasyPrint, Zensical) are not in it; `just docs` and `just docs-serve` fetch their own.

## Environment

| Variable / path | Value | Why |
| --- | --- | --- |
| `PATH` | Nix profiles, then `/opt/homebrew/bin:sbin`, then macOS' directories; `~/.local/bin` in front for admin | Nix wins over Homebrew, Homebrew over Apple's stubs; no `brew shellenv` anywhere |
| `SSH_AUTH_SOCK` | `~/.1password/agent.sock` | every SSH client talks to 1Password – in shells (home-manager) and GUI apps (`launchd.user.envVariables`) |
| `SOPS_AGE_KEY_CMD` | `sops-age-key` (`hosts/gusto/sops-yubikey.nix`) | sops gets the YubiKey identity while the YubiKey is plugged in (one touch, cached for 15 s), else the workstation key from 1Password; `NIXLAB_SOPS_1PASSWORD=1` forces 1Password; never on disk |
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
| | three-finger horizontal swipe off (Trickpad's), four fingers swipe between full-screen apps | `trackpad.TrackpadThreeFingerHorizSwipeGesture = 0` |
| Windows | click on the wallpaper does not reveal the desktop, macOS edge-drag tiling off, Stage Manager off; Spaces in fixed order, one per display – for HyprMac | `WindowManager.EnableStandardClickToShowDesktop`, `EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag`, `EnableTilingOptionAccelerator`, `GloballyEnabled`; `dock.mru-spaces`, `spaces.spans-displays` |
| HyprMac | workspaces 1–6 on the Dell, 7–0 on the LG (names and pinned apps in `home.nix`, Crest on 1); with the AirPanel 16, 1–6 on the built-in display and 7–0 on the AirPanel (`workspaceMonitorsPerDisplaySet`, 1b, 2026-12-02); otherwise on the road HyprMac spreads them over the connected screens; Spotify, Home Assistant, NeoHtop in the scratchpad; 1Password, Shottr, Raycast, Alfred never tiled; saved layout per display set restored at login; HyprMac's own focus border in Dracula purple, floating windows outlined pink, inactive windows dimmed (1a, 2026-11-21, admin/nixlab#540 – in place of JankyBorders, which would outline the 1 px HyprMac leaves of hidden workspaces in the bottom-right corner) | `programs.hyprmac.settings`, `monitorSettings` (home-manager) |
| SketchyBar | bar at the top of every display (decided 2026-11-21, admin/nixlab#540): left the Apple item – a click swaps the workspaces for the front app's menus and back (after Felix Kratz' dotfiles; a click on a menu opens the real one, the menus follow the front app until the next click on the Apple item) – then the HyprMac workspaces of that display with their app icons – empty ones dimmed, the shown one framed, the focused one purple; a click focuses the workspace (`hyprmac://focus`) – then the active app; right Spotify (only while playing, click: play/pause), a CPU graph (click: Activity Monitor), upload and download rates of the default route's interface, network (click: port, hostname, IP, subnet mask, router – a click on a row copies it; right click: Network settings), volume (click: slider and output devices; right click: Sound settings; scroll: volume), battery, date and time (click: Calendar). CPU graph, rates and the two popups are after Felix Kratz' widgets ([dotfiles](https://github.com/FelixKratz/dotfiles/tree/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/items/widgets)), on trial since 2026-11-21 (2a–2c). Started by launchd as admin's agent. HyprMac writes `state.json` and triggers `hyprmac_change` on every change, and keeps 40 px at the top of the Dell, the LG, the AirPanel and the built-in display free; Sidecar needs its name in `maxSplitsPerMonitor` first. No metrics or dashboard: nothing to watch from the lab | `programs.sketchybar` (home-manager), `hosts/gusto/sketchybar.nix`; font `sketchybar-app-font` (`apps.json`) |
| Network names | `gusto` as computer, local host and SMB NetBIOS name | `networking.*Name`, `smb.NetBIOSName` |
| Language, region | English, Germany | not in Nix – set during macOS setup |

After each switch `activateSettings -u` runs as admin, so most settings apply without logging out.

## Nix

Experimental features `nix-command flakes`; `admin` is a trusted user; no channels; `min-free` 5 GiB / `max-free` 20 GiB; store optimisation on; garbage collection Sundays 12:15, everything older than 30 days. No extra binary caches – every input follows nixpkgs, a community cache would have no hits.

## Security

- **FileVault** on (macOS setup).
- **sudo with Touch ID** (`/etc/pam.d/sudo_local`, which macOS updates leave alone), working inside tmux too (`pam_reattach`).
- **Remote Login only for the agent gate**: sshd accepts keys only, no root, only admin, and only the one key declared in `hosts/gusto/agent-gate.nix` (`AuthorizedKeysFile none`) – see [Agent gate](#agent-gate). Nothing in the inventory or in `.sops.yaml` has a key for gusto, so no secret is ever encrypted to it.
- **Keys only in 1Password**: SSH keys (agent), the sops age key (`op read`), the Arq credentials. Nothing private under `~/.ssh`. The MCP servers' credentials are in sops (`hosts/gusto/mcp.yaml`), readable only with that age key.

## SSH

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

## Agent gate

An AI coding agent works from a checkout on the work Mac and has no Nix and no access to the lab. For evaluation, builds, `nix fmt` and read-only questions to the hosts it uses gusto through one SSH key whose line in `authorized_keys` is `restrict,command="…/agent-gate" <key>`: whatever the client asks for, `agent-gate` runs a command from a fixed list (`hosts/gusto/agent-gate.nix`) or refuses.

- **Key**: a Secure Enclave key on the work Mac (`sc_auth create-ctk-identity -k p-256-ne -t none`, type `sk-ecdsa-sha2-nistp256@openssh.com`), not exportable, but usable by any process of that user without Touch ID or Apple Watch. `-t bio` does not work: the signatures Apple's provider makes for it fail verification (tested 2026-11-24 on macOS 27.2, with sshd and `ssh-keygen -Y verify`). Public half: `hosts/gusto/agent-gate.pub`.
- **Commands**: `selftest`, `sync <name>` (stdin: tar.gz of the tree, plain files only, unpacked to `~/agent-scratch/<name>`; the sender, on a Mac: `git ls-files -z | COPYFILE_DISABLE=1 tar -czf - --no-mac-metadata --no-xattrs --null -T - | ssh gusto-agent sync <name>`, otherwise macOS adds `._*` files, which the gate drops), `fetch <name> <branch>` (gusto fetches any branch whose name is a plain word from GitHub itself with a read-only deploy key and unpacks it like `sync`; prints the commit – no upload from the work Mac, which the agent's own safety layer refuses, see admin/nixlab#617), `check <name>` (`nix flake check`), `fmt <name>` (`nix fmt`, prints the diff), `vmtest <name> [check …]` (`just test-vm`, builds on ursalia; `vmtest <name> tummi [check …]` builds on tummi instead), `ctest <name> <host> <container> [port [segment …]]` (the image pinned in the tree's `hosts/<host>/container-images.json`, by digest, as a smoke test on tummi: state, HTTP status of `/<segment>/…`, newest log lines), `vm start <name> <id> <host>`, `vm stop <id>`, `vm list`, `vm <id> version|failed|active <unit>|container <name>|journal <unit>|http <port> [segment …]|console` (a throwaway VM of a NixOS host on tummi, see below), `tummi status|clean`, `host <host> version|failed|active <unit>|container <name>` (read-only questions to the NixOS hosts; `container gw-remote` asks for `container@gw-remote.service`), `query` and `query_range <range> <step>` (stdin: a PromQL/MetricsQL expression for VictoriaMetrics, range and step like `30m`, `6h`, `7d`), `alerts` (vmalert's current alerts), `journal <host> <unit>` (newest 200 lines of the last 7 days from VictoriaLogs, only for units on the allowlist in `hosts/grammi/agent-read.nix`). Every argument is a plain word.
- **Log**: `~/agent-scratch/gate.log`, one line per call.
- **Limit**: whoever can use the key can have gusto build a tree of their choosing – code execution as admin within Nix's sandbox, and builds on ursalia. The key's protection is the boundary – it cannot be copied, but nothing asks before it signs; the command list limits mistakes, not a holder of the key. Not set yet: `from=` with the work Mac's mesh address – until then the key is the only gate on every network the laptop is in.
- **Host questions** use the 1Password agent through `~/.ssh/config`; 1Password may ask for an approval on gusto.
- **Tests on tummi** (`vmtest … tummi`, `ctest`, `vm`, `tummi`) go on to the user `agent-test` there (`ssh agent-test`, key `agent-test (tummi)` from 1Password, public half `hosts/gusto/ssh/agent-test.pub`; key line `restrict,from="<mesh ranges>",command="…/agent-test"`). agent-test (`modules/agent-test.nix`) checks every word again and logs each request (`journalctl -t agent-test` on tummi). VM tests build in tummi's nix-daemon as an *untrusted* client. Containers and VMs run as the user, rootless; its traffic reaches the internet only (no private or CGNAT range, no mesh, no LAN, none of tummi's own addresses, no IPv6), `/data` is closed to it by an ACL. Limits: 8 of 16 threads and 24 GB for everything of the user and for the nix-daemon, a 100 GB scratch image for home, Podman storage and VM disks, one container test at a time (and none while a VM test builds), at most two VMs, each stopped after 2 h. The VMs (`lib.agentVms.<host>`, `tests/agent-vm.nix`) are the host's own configuration without secrets: a fresh host key, so sops-nix decrypts nothing and units that need a secret fail – expected; no Secure Boot, LUKS, watchdog, NetBird or nightly pull. `tummi clean` stops all VMs and empties the scratch. The same rules hold for the nix-daemon's build users (group nixbld): a fixed-output build runs in tummi's network and its hash is checked only afterwards. Still open: containers and VMs leave through the home line's address – a test against the lab's public vhosts can get the home line banned by CrowdSec (only the noise scenarios are exempt); DNS through resolved also resolves internal names.
- **Metrics, alerts, logs** go on to the user `agent-read` on grammi (`ssh agent-read`, key `agent-read (grammi)` from 1Password, public half `hosts/gusto/ssh/agent-read.pub`). Its key line is `restrict,from="<mesh ranges>",command="…/agent-read"`; agent-read (`modules/agent-read.nix`) checks every word again, sends requests only to the read paths (`/api/v1/query`, `/api/v1/query_range`, `/api/v1/alerts`, `/select/logsql/query`, never VictoriaMetrics' admin endpoints on the same port) and logs each request with its expression to grammi's journal (`journalctl -t agent-read`). Journal units: allowlist, not denylist – a unit is added only after checking that its log holds no secrets; containers, nginx/Traefik, NetBird, Pocket ID, paperless and restic stay out.

## git

`~/.config/git/config`: name `admin`, address `mail@personal.example`; below `~/Projects/homelab/` (`includeIf gitdir:`) `admin@homelab.example`. `init.defaultBranch = main`, `pull.rebase = true`, alias `lg = log --oneline`. GitHub over SSH with the key `github.com SSH (admin)` from 1Password; `gh` for the API.

## NetBird

The official app from NetBird's tap (cask `netbird-ui`, formula `netbird` for the daemon), pinned as the input `netbirdio-tap`. Sign-in by SSO (Pocket ID) in the app, peer name `gusto`, group `admin-workstations` (Subraum devices, docs site). Rosenpass is **off** on the workstation (since 2026-10-21) and mesh-wide for good (since 2026-10-24; deprecated upstream). The version follows the tap, not `nixpkgs-netbird`; `just mac-upgrade` prints both. Details and the comparison with zorlock: [macOS hosts](../explanation/macos-hosts.md#netbird-on-the-two-macs).

## The Claude app's MCP servers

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

## Backup

- **Arq 7** backs up the whole disk to the Garage bucket on aldrin, with its own backup plan for gusto (the previous MacBook's plan is kept for restores only). Encryption password and Garage credentials are in 1Password.
- **Time Machine** in addition.
- Nothing on gusto needs a backup to be rebuilt: the system and the dotfiles are this repo, the keys are in 1Password. A backup is for data.

## Day to day

| Task | How |
| --- | --- |
| Add or remove apps and CLI tools | `apps [term]` (any directory; `just apps` in the checkout) – one round: search, pick, change the search, pick again …, then one switch and one commit ([how-to](../how-to/software.md)); a tool with configuration: `programs.<tool>` in `hosts/gusto/home.nix` |
| Install / uninstall like brew | `apps install <name>…` / `apps uninstall <name>…` (also `remove`, `rm`, `apps-rm`): switch and commit without a round; casks go with their data (`zap`) |
| See what is declared | `apps-list` |
| Update apps (Homebrew) | `just mac-upgrade` – bumps only the tap inputs, switches, `brew upgrade`, summary; then commit `flake.lock` |
| Update the system (Nix) | `nix flake update nixpkgs-darwin nix-darwin home-manager` → `just mac-switch` → also `just mac-switch zorlock` (same inputs) |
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
