# Inputs and their pins

Only `nixpkgs` and `nixpkgs-unstable` move with the nightly auto-upgrade (`services.gitDeploy.prebuild.updateInputs` in `modules/deploy.nix`, updated by ursalia for every host). Anything that would lock the whole lab out on a broken release is pinned separately and bumped by hand.

Every pin bumped by hand has an alert that says when it is due ([#553](https://github.com/admin/nixlab/issues/553)), see [monitoring](../../operate/explanation/monitoring.md):

- `PinnedPackageNewerRelease`, a week after a newer upstream release: the packages of the single-service nixpkgs pins (except Pocket ID), the container pins and the OpenTofu providers (`modules/pinned-releases.nix`).
- `PinnedPackageBranchNewer`, a week after the pinned branch got a newer version: Pocket ID, which follows the stable branch on purpose, so upstream is ahead of it most of a release cycle.
- `FlakeInputNewerTag`, a week after a newer tag: the inputs pinned by tag (`modules/flake-input-tags.nix`). By then ursalia has usually opened a pull request for it, see below; the alert stays as the net for one left lying.
- `FlakeInputBehind`, after 14 days: the inputs locked to a branch, while the branch has moved on (`modules/flake-input-lag.nix`).

| Input | Branch / tag | Used by | Nightly? | Expiry |
| --- | --- | --- | --- | --- |
| `nixpkgs` | nixos-26.11 | all NixOS hosts | yes | – |
| `nixpkgs-unstable` | nixos-unstable | ursalia (claude-code for the KVM bridge) | yes | none while the bridge needs a current claude-code (stable lags far behind) |
| `nixpkgs-immich` | release-26.11 at `4d21241` | ursalia (Immich package; the module is nixpkgs') | no – migrations only go forward, read the release notes | nixos-26.11 has 3.4.3 or newer and its `immich-machine-learning` is in the cache ([NixOS/nixpkgs#599382](https://github.com/NixOS/nixpkgs/issues/599382)); then `pkgs.immich` ([#1093](https://github.com/admin/nixlab/issues/1093)) |
| `sops-nix` | main | all | no – by hand, diff read (runs as root with every secret) | – |
| `nixpkgs-netbird` | nixos-unstable | NetBird server and the clients of the NixOS hosts and zorlock (gusto: `netbirdio-tap`) | no – on a security advisory, for a needed feature or two minor versions behind, otherwise at most monthly; NetBird VM tests, Postgres dump, server first, then clients ([#293](https://github.com/admin/nixlab/issues/293)) | none – stable branches never get a newer NetBird after branch-off |
| `nixpkgs-pocketid` | nixos-26.11 | zummi (pocket-id package) | no | none – the IdP stays off the nightly update on purpose; the pin follows `nixpkgs` to each new release branch, and the zummi build fails while it is on another release |
| `disko` | main | ursalia, tummi, remote-collector (all mounts) | no | – |
| `lanzaboote` | v1.2.0 | ursalia, tummi, aldrin, grammi, remote-collector (Secure Boot) | no | – |
| `textfile-metrics` | v0.1.0 (own public flake) | all NixOS hosts: the sandboxed textfile writers, their sandbox profile and the single writers; the other own flakes below build on it | no – by tag, `just bump textfile-metrics <tag>`, signed commit | – |
| `restic-verified` | v0.2.0 (own public flake) | restic modules of the NixOS hosts and zorlock: verification, S3 jobs, btrfs snapshots | no – by tag, `just bump restic-verified <tag>` | – |
| `git-deploy` | v0.3.0 (own public flake) | every host's pull deploy: the signature-checked nightly update, its prebuild and the way back | no – by tag, `just bump git-deploy <tag>`; never in the nightly `updateInputs` | – |
| `maintenance-mode` | v0.1.0 (own public flake) | hosts with nginx or Traefik: maintenance mode and error pages | no – by tag, `just bump maintenance-mode <tag>` | – |
| `s3-binary-cache` | v0.1.0 (own public flake) | hosts that use the S3 binary cache: substituter, credentials, upload tool | no – by tag, `just bump s3-binary-cache <tag>` | – |
| `netbird-extras` | v0.1.0 (own public flake) | the exit nodes (aldrin, zummi), the forward filter and grammi's group sync | no – by tag, `just bump netbird-extras <tag>` | – |
| `netbird-server` | v0.1.0 (own public flake) | grammi: the combined NetBird server, the reverse proxy and the upload server for debug bundles (`hosts/grammi/netbird*.nix`); the NetBird packages stay from `nixpkgs-netbird` | no – by tag, `just bump netbird-server <tag>` | – |
| `nixos-agent-gate` | v0.1.0 (own public flake) | tummi and grammi: the agent's test and read-only users and the VM module (`hosts/tummi/agent-test.nix`, `hosts/grammi/agent-read.nix`, `modules/agent-vm-lab.nix`); gusto: the agent gate (`hosts/gusto/agent-gate.nix`); its darwin inputs follow `nixpkgs-darwin` and `nix-darwin` | no – by tag, `just bump nixos-agent-gate <tag>` | – |
| `homelab-inventory` | v0.1.0 (own public flake) | the inventory's validator, the software view, `inventory-collect` and the lab map, read at evaluation by every host | no – by tag, `just bump homelab-inventory <tag>` | – |
| `intel-gpu-metrics` | v0.1.0 (own public flake) | ursalia: Intel GPU load from `intel_gpu_top` as textfile metrics | no – by tag, `just bump intel-gpu-metrics <tag>` | – |
| `disk-rescue` | v0.1.0 (own public flake) | tummi: images old disks once with ddrescue and mounts the images read-only | no – by tag, `just bump disk-rescue <tag>` | – |
| `nixpkgs-darwin`, `nix-darwin` | nixpkgs-26.11, nix-darwin-26.11 | zorlock, gusto | yes – ursalia's prebuild, optional group `darwin`: only once both Macs' systems built on zorlock | – |
| `home-manager` | release-26.11 | gusto (dotfiles) | yes – in the group `darwin`, with `nix-darwin` | – |
| `nix-homebrew` | main | Macs with Homebrew (gusto): the module that installs Homebrew | no – `just mac-upgrade` | – |
| `homebrew-core`, `homebrew-cask` | main (`flake = false`) | Macs with Homebrew: the pinned taps | no – `just mac-upgrade` | – |
| `netbirdio-tap` | main (`flake = false`) | gusto: NetBird app (cask `netbird-ui`) | no – `just mac-upgrade` | – |
| `stablyai-orca-tap` | main (`flake = false`) | gusto: Orca (cask `orca`), pinned by `apps` | no – `just mac-upgrade` | – |
| `darwin-apps` | v0.1.0 (own public flake) | the Macs: software as data (`apps.json`), the Homebrew policy, the `apps` tool, `darwin-rebuild-guard` | no – by tag, `just bump darwin-apps <tag>` | – |
| `admin-formulae-tap` | main (`flake = false`) | gusto: universal-clipboard-doctor (own Homebrew tap) | no – `just mac-upgrade` | – |
| `yetidevworks-drydock-tap` | main (`flake = false`) | gusto: drydock (Homebrew tap), pinned by `apps` | no – `just mac-upgrade` | – |
| `hyprmac` | main | gusto: the HyprMac tiling window manager and its home-manager module; the app updates only through `just mac-upgrade` | no – `just mac-upgrade` | – |
| `proxmark5` | v0.2.2 (own public flake) | gusto: client and firmware for the Proxmark5 (`proxmark3-pm5`) and the BLE bridge for macOS (`pm5-ble-bridge`), through `pkgs/default.nix` | no – by tag, `just bump proxmark5 <tag>`; a new firmware needs flashing afterwards | – |
| `phos5gui` | v0.1.10 (own public flake) | gusto: Phos5GUI, the Proxmark5 desktop GUI (`phos5gui`), on `proxmark3-pm5` from `proxmark5`, through `pkgs/default.nix` | no – by tag, `just bump phos5gui <tag>` | – |
| `pyproject-nix`, `uv2nix`, `pyproject-build-systems` | main | gusto: build the Claude app's Python MCP servers from their `uv.lock` (`pkgs/uv-mcp.nix`) | no – by hand with a look at the diff (`nix flake update pyproject-nix uv2nix pyproject-build-systems`) | – |
| `arkkvm-mcp-src` | main (`flake = false`) | gusto: source of the ArkKVM MCP server (public repo) | no – by hand (`nix flake update arkkvm-mcp-src`) | – |

The deliberately bumped pins (`nixpkgs-netbird` and `nixpkgs-stalwart`, both on nixos-unstable, onto `nixpkgs-unstable`'s revision where possible; `nixpkgs-immich` on a fixed release-26.11 revision until the channel catches up) move on their own days; the pins for OpenCloud, Karakeep and Readeck, and `nixpkgs-next`, ended with the move to 26.11 ([#434](https://github.com/admin/nixlab/issues/434)); a bump lands on a revision another of them already has where the wanted version is there – one revision fewer to evaluate, one copy less of every library in the closures. Hosts and modules read a pin as `inputs.<pin>.legacyPackages.${system}` ([#17](https://github.com/admin/nixlab/issues/17), [#315](https://github.com/admin/nixlab/issues/315)).

**Bump pull requests for the inputs pinned by tag** ([#837](https://github.com/admin/nixlab/issues/837)): every Sunday at 10:00, after the night's prebuild, ursalia's `bump-prs` job (`modules/bump-prs.nix`) looks at every input of `admin` or `nix-community` pinned by a version tag. For each one with a newer tag it pushes a branch `bump/<input>-<tag>` – the tag edited in `flake.nix`, `nix flake update <input>`, every NixOS host built, `nix flake check --no-build` – and opens a pull request with the upstream commits and files. Nothing is merged automatically: read the diff and merge with `just merge bump/<input>-<tag>` (lanzaboote touches Secure Boot, our own tags change code).

- Our own tags must be annotated and signed with a key GitHub verified, as with `just bump`; otherwise there is no PR and `BumpPrFailed` fires. lanzaboote's tags are not signed: an annotated tag is enough, and the PR says the signature is not verified.
- If `main` has moved on, the next run rebuilds the branch on it and updates the same PR – but only while every commit on the branch is the job's own; a branch someone pushed to is left alone. Before a merge, `systemctl start bump-prs` on ursalia refreshes it at once.
- A newer tag closes the older tag's PR and deletes its branch. A host or check that fails opens the PR as a draft; it becomes ready again once a rebuild passes.
- The job builds on a verified `main` only (the same signature check as the nightly upgrade). Its token (`hosts/ursalia/bump-prs.yaml`) is fine-grained, for `admin/nixlab` only: Contents and Pull requests, read and write. Create it with the pre-filled form in the comment of `just bump-prs-token`, copy it, `just bump-prs-token`, commit the file, deploy ursalia.
- The same job opens pull requests for the [container image pins](../../services/how-to/container-images.md#pull-requests).
- Metrics and alerts: `BumpPrsStale` (no complete run for 15 days), `BumpPrFailed`; panels "Bump pull requests" on the hosts overview.

**The Darwin inputs move with the nightly prebuild** ([#837](https://github.com/admin/nixlab/issues/837)): `nixpkgs-darwin`, `nix-darwin` and `home-manager` are the optional group `darwin` of ursalia's prebuild (`services.gitDeploy.prebuild.optionalGroups`, git-deploy v0.3.0). After the NixOS hosts are built and checked, ursalia updates these three and builds `darwinConfigurations.<mac>.system` for every Mac on zorlock, as zorlock's user `nix-builder` – not trusted by its daemon, its one key (`just darwin-builder-key`, `hosts/ursalia/darwin-builder.yaml`) only runs `nix-daemon --stdio` and only from the mesh (`modules/darwin/nix-build-user.nix`). The outputs are copied back and go into the lab cache with the rest. If zorlock does not answer or a Mac does not build, only these three inputs stay where they were and the rest of the lock moves on; `GitDeployPrebuildGroupBehind` fires after 3 days (or on the first failed night of a group that never built), panel "Prebuild input groups" on the hosts overview. On the Macs that means: `git pull`, then `just mac-switch`, no more `nix flake update` by hand. zorlock substitutes from the lab cache too (`modules/darwin/nix-cache-lab.nix`, the read key from `secrets/nix-cache.yaml` via sops), and so does gusto ([#1083](https://github.com/admin/nixlab/issues/1083)).

The Homebrew inputs are the reason a cask has a fixed version: with `mutableTaps = false` Homebrew cannot update its taps itself, see [macOS hosts](../explanation/macos-hosts.md).

`nix flake check` additionally verifies that `hosts/grammi/dashboards/topology.json` matches what `topology.nix` currently generates – a new exporter without `just topology` fails the check.

Next: [gusto – the admin workstation](gusto.md).
