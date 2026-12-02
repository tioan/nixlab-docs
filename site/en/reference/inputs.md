# Inputs and their pins

Only `nixpkgs` and `nixpkgs-unstable` move with the nightly auto-upgrade (`services.gitDeploy.prebuild.updateInputs` in `modules/deploy.nix`, updated by ursalia for every host). Anything that would lock the whole lab out on a broken release is pinned separately and bumped by hand.

Every pin bumped by hand has an alert that says when it is due ([#553](https://github.com/admin/nixlab/issues/553)), see [monitoring](../explanation/monitoring.md):

- `PinnedPackageNewerRelease`, a week after a newer upstream release: the packages of the single-service nixpkgs pins (except Pocket ID), the container pins and the OpenTofu providers (`modules/pinned-releases.nix`).
- `PinnedPackageBranchNewer`, a week after the pinned branch got a newer version: Pocket ID, which follows the stable branch on purpose, so upstream is ahead of it most of a release cycle.
- `FlakeInputNewerTag`, a week after a newer tag: the inputs pinned by tag (`modules/flake-input-tags.nix`).
- `FlakeInputBehind`, after 14 days: the inputs locked to a branch, while the branch has moved on (`modules/flake-input-lag.nix`).

| Input | Branch / tag | Used by | Nightly? | Expiry |
| --- | --- | --- | --- | --- |
| `nixpkgs` | nixos-26.05 | all NixOS hosts | yes | – |
| `nixpkgs-unstable` | nixos-unstable | grammi (Grist), ursalia (Paperless 3.x, claude-code), aldrin (Immich Public Proxy), zorlock (mactop), docs-site (Zensical) | yes | per package, with the release bump that ships it (expected: 26.11) |
| `sops-nix` | main | all | no – by hand, diff read (runs as root with every secret) | – |
| `nixpkgs-netbird` | nixos-unstable | NetBird server and the clients of the NixOS hosts and zorlock (gusto: `netbirdio-tap`) | no – server first, then clients | once stable ships `netbird-server` and the dashboard, each at least at the running version (check at 26.11); then server and these clients together |
| `nixpkgs-pocketid` | nixos-26.05 | zummi (pocket-id package) | no | none – the IdP stays off the nightly update on purpose; the pin follows `nixpkgs` to each new release branch, and the zummi build fails while it is on another release |
| `nixpkgs-opencloud` | nixos-unstable | aldrin (OpenCloud package) | no – OpenCloud cannot be downgraded | once stable reaches the running version (the aldrin build warns) |
| `nixpkgs-immich` | nixos-unstable | ursalia (Immich module and package) | no – migrations only go forward, read the release notes | once stable ships Immich 3.x at least at the running version (expected: 26.11) |
| `nixpkgs-karakeep` | nixos-unstable | ursalia (Karakeep package) | no – SQLite migrations only go forward, read the release notes | once stable ships at least the running version (expected: 26.11) |
| `nixpkgs-readeck` | nixos-unstable | ursalia (Readeck package) | no – SQLite migrations only go forward, read the changelog | once stable ships at least the running version (expected: 26.11) |
| `disko` | main | ursalia, tummi, remote-collector (all mounts) | no | – |
| `lanzaboote` | v1.2.0 | ursalia, tummi, remote-collector (Secure Boot) | no | – |
| `textfile-metrics` | v0.1.0 (own public flake) | all NixOS hosts: the sandboxed textfile writers, their sandbox profile and the single writers; the other own flakes below build on it | no – by tag, `just bump textfile-metrics <tag>`, signed commit | – |
| `restic-verified` | v0.2.0 (own public flake) | restic modules of the NixOS hosts and zorlock: verification, S3 jobs, btrfs snapshots | no – by tag, `just bump restic-verified <tag>` | – |
| `git-deploy` | v0.2.1 (own public flake) | every host's pull deploy: the signature-checked nightly update, its prebuild and the way back | no – by tag, `just bump git-deploy <tag>`; never in the nightly `updateInputs` | – |
| `maintenance-mode` | v0.1.0 (own public flake) | hosts with nginx or Traefik: maintenance mode and error pages | no – by tag, `just bump maintenance-mode <tag>` | – |
| `s3-binary-cache` | v0.1.0 (own public flake) | hosts that use the S3 binary cache: substituter, credentials, upload tool | no – by tag, `just bump s3-binary-cache <tag>` | – |
| `netbird-extras` | v0.1.0 (own public flake) | the exit nodes (aldrin, zummi), the forward filter and grammi's group sync | no – by tag, `just bump netbird-extras <tag>` | – |
| `netbird-server` | v0.1.0 (own public flake) | grammi: the combined NetBird server, the reverse proxy and the upload server for debug bundles (`hosts/grammi/netbird*.nix`); the NetBird packages stay from `nixpkgs-netbird` | no – by tag, `just bump netbird-server <tag>` | – |
| `homelab-inventory` | v0.1.0 (own public flake) | the inventory's validator, the software view, `inventory-collect` and the lab map, read at evaluation by every host | no – by tag, `just bump homelab-inventory <tag>` | – |
| `intel-gpu-metrics` | v0.1.0 (own public flake) | ursalia: Intel GPU load from `intel_gpu_top` as textfile metrics | no – by tag, `just bump intel-gpu-metrics <tag>` | – |
| `disk-rescue` | v0.1.0 (own public flake) | tummi: images old disks once with ddrescue and mounts the images read-only | no – by tag, `just bump disk-rescue <tag>` | – |
| `nixpkgs-darwin`, `nix-darwin` | 26.05-darwin | zorlock, gusto | no (no auto-upgrade) | – |
| `home-manager` | release-26.05 | gusto (dotfiles) | no – together with `nix-darwin` | – |
| `nix-homebrew` | main | Macs with Homebrew (gusto): the module that installs Homebrew | no – `just mac-upgrade` | – |
| `homebrew-core`, `homebrew-cask` | main (`flake = false`) | Macs with Homebrew: the pinned taps | no – `just mac-upgrade` | – |
| `netbirdio-tap` | main (`flake = false`) | gusto: NetBird app (cask `netbird-ui`) | no – `just mac-upgrade` | – |
| `stablyai-orca-tap` | main (`flake = false`) | gusto: Orca (cask `orca`), pinned by `apps` | no – `just mac-upgrade` | – |
| `darwin-apps` | v0.1.0 (own public flake) | the Macs: software as data (`apps.json`), the Homebrew policy, the `apps` tool, `darwin-rebuild-guard` | no – by tag, `just bump darwin-apps <tag>` | – |
| `yetidevworks-drydock-tap` | main (`flake = false`) | gusto: drydock (Homebrew tap), pinned by `apps` | no – `just mac-upgrade` | – |
| `hyprmac` | main | gusto: the HyprMac tiling window manager and its home-manager module; the app updates only through `just mac-upgrade` | no – `just mac-upgrade` | – |
| `proxmark5` | v0.1.0 (own public flake) | gusto: client and firmware for the Proxmark5 (`proxmark3-pm5`) and the BLE bridge for macOS (`pm5-ble-bridge`), through `pkgs/default.nix` | no – by tag, `just bump proxmark5 <tag>`; a new firmware needs flashing afterwards | – |
| `pyproject-nix`, `uv2nix`, `pyproject-build-systems` | main | gusto: build the Claude app's Python MCP servers from their `uv.lock` (`pkgs/uv-mcp.nix`) | no – by hand with a look at the diff (`nix flake update pyproject-nix uv2nix pyproject-build-systems`) | – |
| `arkkvm-mcp-src`, `feedbin-mcp-src` | main (`flake = false`) | gusto: sources of the ArkKVM and Feedbin MCP servers (public forks) | no – by hand (`nix flake update arkkvm-mcp-src feedbin-mcp-src`) | – |

The deliberately bumped unstable pins (`nixpkgs-netbird`, `-opencloud`, `-immich`) move on their own days; a bump lands on a revision another of them already has where the wanted version is there – one revision fewer to evaluate, one copy less of every library in the closures. Hosts and modules read a pin as `inputs.<pin>.legacyPackages.${system}` ([#17](https://github.com/admin/nixlab/issues/17), [#315](https://github.com/admin/nixlab/issues/315)).

The Homebrew inputs are the reason a cask has a fixed version: with `mutableTaps = false` Homebrew cannot update its taps itself, see [macOS hosts](../explanation/macos-hosts.md).

`nix flake check` additionally verifies that `hosts/grammi/dashboards/topology.json` matches what `topology.nix` currently generates – a new exporter without `just topology` fails the check.
