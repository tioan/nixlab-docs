# Inputs and their pins

Only `nixpkgs` and `nixpkgs-unstable` move with the nightly auto-upgrade (`services.gitDeploy.prebuild.updateInputs` in `modules/deploy.nix`, updated by ursalia for every host). The Darwin inputs and Pocket ID's follow in the same run, each group on its own and only if its builds pass (below). Everything else that could lock the whole lab out on a broken release is pinned separately and bumped by hand.

Every pin bumped by hand has an alert that says when it is due (#553), see [monitoring](../../operate/explanation/monitoring.md):

- `PinnedPackageNewerRelease`, a week after a newer upstream release: the packages of the single-service nixpkgs pins (except Pocket ID), the container pins and the OpenTofu providers (`modules/pinned-releases.nix`).
- `PinnedPackageBranchNewer`, a week after nixos-unstable got a newer Pocket ID that the nightly update does not take: a new major version, or a release that fails its tests (below).
- `FlakeInputNewerTag`, a week after a newer tag: the inputs pinned by tag (`modules/flake-input-tags.nix`). By then ursalia has usually opened a pull request for it, see below; the alert stays as the net for one left lying.
- `FlakeInputBehind`, after 14 days: the inputs locked to a branch, while the branch has moved on (`modules/flake-input-lag.nix`).

| Input | Branch / tag | Used by | Nightly? | Expiry |
| --- | --- | --- | --- | --- |
| `nixpkgs` | nixos-26.11 | all NixOS hosts | yes | – |
| `nixpkgs-unstable` | nixos-unstable | ursalia (claude-code for the KVM bridge) | yes | none while the bridge needs a current claude-code (stable lags far behind) |
| `sops-nix` | main | all | no – by hand, diff read (runs as root with every secret) | – |
| `nixpkgs-netbird` | nixos-unstable | NetBird server and the clients of the NixOS hosts and zorlock (gusto: `netbirdio-tap`) | no – on a security advisory, for a needed feature or two minor versions behind, otherwise at most monthly; NetBird VM tests, Postgres dump, server first, then clients (#293) | none – stable branches never get a newer NetBird after branch-off |
| `nixpkgs-pocketid` | nixos-unstable | zummi (pocket-id package) | yes – as a group of its own, only within the released major version and only if zummi and its tests build (below) | none |
| `nixpkgs-stalwart` | nixos-unstable | sunni: `stalwart-cli` and the base of the Stalwart package (`pkgs/stalwart-sendas.nix`) | no – by hand; sunni's server version moves in `pkgs/stalwart-sendas.nix`, after reading the release notes | back to the release branch once it ships at least the running version |
| `stalwart-module` | commit of an open nixpkgs PR (`flake = false`) | sunni: the NixOS module for Stalwart 1.x from [NixOS/nixpkgs#552103](https://github.com/NixOS/nixpkgs/pull/552103); nixpkgs' own still writes the 0.15 configuration | no | once the PR is in the release branch `nixpkgs` follows |
| `disko` | main | ursalia, tummi, remote-collector (all mounts) | no | – |
| `lanzaboote` | tag | ursalia, tummi, aldrin, grammi, remote-collector (Secure Boot) | no | – |
| `textfile-metrics` | tag (own public flake) | all NixOS hosts: the sandboxed textfile writers, their sandbox profile and the single writers; the other own flakes below build on it | no – by tag, `just bump textfile-metrics <tag>`, signed commit | – |
| `restic-verified` | tag (own public flake) | restic modules of the NixOS hosts and zorlock: verification, S3 jobs, btrfs snapshots | no – by tag, `just bump restic-verified <tag>` | – |
| `git-deploy` | tag (own public flake) | every host's pull deploy: the signature-checked nightly update, its prebuild and the way back | no – by tag, `just bump git-deploy <tag>`; never in the nightly `updateInputs` | – |
| `maintenance-mode` | tag (own public flake) | hosts with nginx or Traefik: maintenance mode and error pages | no – by tag, `just bump maintenance-mode <tag>` | – |
| `crowdsec-waf` | tag (own public flake) | the public hosts: the CrowdSec AppSec WAF for nginx and Traefik (`modules/waf-lab.nix`) | no – by tag, `just bump crowdsec-waf <tag>` | – |
| `s3-binary-cache` | tag (own public flake) | hosts that use the S3 binary cache: substituter, credentials, upload tool | no – by tag, `just bump s3-binary-cache <tag>` | – |
| `netbird-extras` | tag (own public flake) | the exit nodes (aldrin, zummi), the forward filter and grammi's group sync | no – by tag, `just bump netbird-extras <tag>` | – |
| `netbird-server` | tag (own public flake) | grammi: the combined NetBird server, the reverse proxy and the upload server for debug bundles (`hosts/grammi/netbird*.nix`); the NetBird packages stay from `nixpkgs-netbird` | no – by tag, `just bump netbird-server <tag>` | – |
| `nixos-agent-gate` | tag (own public flake) | tummi and grammi: the agent's test and read-only users and the VM module (`hosts/tummi/agent-test.nix`, `hosts/grammi/agent-read.nix`, `modules/agent-vm-lab.nix`); gusto: the agent gate (`hosts/gusto/agent-gate.nix`); its darwin inputs follow `nixpkgs-darwin` and `nix-darwin` | no – by tag, `just bump nixos-agent-gate <tag>` | – |
| `homelab-inventory` | tag (own public flake) | the inventory's validator, the software view, `inventory-collect` and the lab map, read at evaluation by every host | no – by tag, `just bump homelab-inventory <tag>` | – |
| `dnscontrol` | tag (own public flake) | all NixOS hosts: DNS records declared in the host configurations, rendered to `dns/generated.js` for DNSControl | no – by tag, `just bump dnscontrol <tag>` | – |
| `intel-gpu-metrics` | tag (own public flake) | ursalia: Intel GPU load from `intel_gpu_top` as textfile metrics | no – by tag, `just bump intel-gpu-metrics <tag>` | – |
| `bitkasten-fetch` | tag (own public flake) | ursalia: fetches documents into Paperless (`hosts/ursalia/bitkasten.nix`) | no – by tag, `just bump bitkasten-fetch <tag>` | – |
| `shelly-cert-push` | tag (own public flake) | ursalia: Let's Encrypt certificates for the Shelly devices (`hosts/ursalia/shelly-cert-push.nix`) | no – by tag, `just bump shelly-cert-push <tag>` | – |
| `disk-rescue` | tag (own public flake) | tummi: images old disks once with ddrescue and mounts the images read-only | no – by tag, `just bump disk-rescue <tag>` | – |
| `testbed` | tag (own public flake) | checks only, no host: OIDC providers, reverse proxies, databases and a browser as NixOS VM tests (`tests/testbed/`) | no – by tag, `just bump testbed <tag>` | – |
| `nixpkgs-darwin`, `nix-darwin` | nixpkgs-26.11, nix-darwin-26.11 | zorlock, gusto | yes – ursalia's prebuild, optional group `darwin`: only once both Macs' systems built on zorlock | – |
| `home-manager` | release-26.11 | gusto (dotfiles) | yes – in the group `darwin`, with `nix-darwin` | – |
| `nix-homebrew` | main | Macs with Homebrew (gusto): the module that installs Homebrew | no – `just mac-upgrade` | – |
| `homebrew-core`, `homebrew-cask` | main (`flake = false`) | Macs with Homebrew: the pinned taps | no – `just mac-upgrade` | – |
| `netbirdio-tap` | main (`flake = false`) | gusto: NetBird app (cask `netbird-ui`) | no – `just mac-upgrade` | – |
| `stablyai-orca-tap` | main (`flake = false`) | gusto: Orca (cask `orca`), pinned by `apps` | no – `just mac-upgrade` | – |
| `darwin-apps` | tag (own public flake) | the Macs: software as data (`apps.json`), the Homebrew policy, the `apps` tool, `darwin-rebuild-guard` | no – by tag, `just bump darwin-apps <tag>` | – |
| `admin-formulae-tap` | main (`flake = false`) | gusto: universal-clipboard-doctor (own Homebrew tap) | no – `just mac-upgrade` | – |
| `timothefcn-tap` | main (`flake = false`) | gusto: rbw-ng, the client of the Vaultwarden pilot (Homebrew tap) | no – `just mac-upgrade` | – |
| `yetidevworks-drydock-tap` | main (`flake = false`) | gusto: drydock (Homebrew tap), pinned by `apps` | no – `just mac-upgrade` | – |
| `hyprmac` | main | gusto: the HyprMac tiling window manager and its home-manager module; the app updates only through `just mac-upgrade` | no – `just mac-upgrade` | – |
| `proxmark5` | tag (own public flake) | gusto: client and firmware for the Proxmark5 (`proxmark3-pm5`) and the BLE bridge for macOS (`pm5-ble-bridge`), through `pkgs/default.nix` | no – by tag, `just bump proxmark5 <tag>`; a new firmware needs flashing afterwards | – |
| `phos5gui` | tag (own public flake) | gusto: Phos5GUI, the Proxmark5 desktop GUI (`phos5gui`), on `proxmark3-pm5` from `proxmark5`, through `pkgs/default.nix` | no – by tag, `just bump phos5gui <tag>` | – |
| `pyproject-nix`, `uv2nix`, `pyproject-build-systems` | main | gusto: build the Claude app's Python MCP servers from their `uv.lock` (`pkgs/uv-mcp.nix`) | no – by hand with a look at the diff (`nix flake update pyproject-nix uv2nix pyproject-build-systems`) | – |
| `arkkvm-mcp-src` | main (`flake = false`) | gusto: source of the ArkKVM MCP server (public repo) | no – by hand (`nix flake update arkkvm-mcp-src`) | – |

An input pinned by tag has no version here: it is in `flake.nix` only, where a bump moves it.

The deliberately bumped pins (`nixpkgs-netbird` and `nixpkgs-stalwart`, both on nixos-unstable, onto `nixpkgs-unstable`'s revision where possible) move on their own days; the pins for OpenCloud, Karakeep and Readeck, `nixpkgs-next` and `nixpkgs-immich` ended with the move to 26.11 (#434, #1093); a bump lands on a revision another of them already has where the wanted version is there – one revision fewer to evaluate, one copy less of every library in the closures. Hosts and modules read a pin as `inputs.<pin>.legacyPackages.${system}` (#17, #315).

**Bump pull requests for the inputs pinned by tag** (#837): every Sunday at 10:00, after the night's prebuild, ursalia's `bump-prs` job (`modules/bump-prs.nix`) looks at every input of `admin` or `nix-community` pinned by a version tag. For each one with a newer tag it pushes a branch `bump/<input>-<tag>` – the tag edited in `flake.nix`, `nix flake update <input>`, every NixOS host built, `nix flake check --no-build` – and opens a pull request with the upstream commits and files. Nothing is merged automatically: read the diff and merge with `just merge bump/<input>-<tag>` (lanzaboote touches Secure Boot, our own tags change code).

- Our own tags must be annotated and signed with a key GitHub verified, as with `just bump`; otherwise there is no PR and `BumpPrFailed` fires. lanzaboote's tags are not signed: an annotated tag is enough, and the PR says the signature is not verified.
- If `main` has moved on, the next run rebuilds the branch on it and updates the same PR – but only while every commit on the branch is the job's own; a branch someone pushed to is left alone. Before a merge, `systemctl start bump-prs` on ursalia refreshes it at once.
- A newer tag closes the older tag's PR and deletes its branch. A host or check that fails opens the PR as a draft; it becomes ready again once a rebuild passes.
- The job builds on a verified `main` only (the same signature check as the nightly upgrade). Its token (`hosts/ursalia/bump-prs.yaml`) is fine-grained, for `admin/nixlab` only: Contents and Pull requests, read and write. Create it with the pre-filled form in the comment of `just bump-prs-token`, copy it, `just bump-prs-token`, commit the file, deploy ursalia.
- The same job opens pull requests for the [container image pins](../../services/how-to/container-images.md#pull-requests).
- Metrics and alerts: `BumpPrsStale` (no complete run for 15 days), `BumpPrFailed`; panels "Bump pull requests" on the hosts overview.

**The Darwin inputs move with the nightly prebuild** (#837): `nixpkgs-darwin`, `nix-darwin` and `home-manager` are the optional group `darwin` of ursalia's prebuild (`services.gitDeploy.prebuild.optionalGroups`, git-deploy v0.3.0). After the NixOS hosts are built and checked, ursalia updates these three and builds `darwinConfigurations.<mac>.system` for every Mac on zorlock, as zorlock's user `nix-builder` – not trusted by its daemon, its one key (`just darwin-builder-key`, `hosts/ursalia/darwin-builder.yaml`) only runs `nix-daemon --stdio` and only from the mesh (`modules/darwin/nix-build-user.nix`). The outputs are copied back and go into the lab cache with the rest. If zorlock does not answer or a Mac does not build, only these three inputs stay where they were and the rest of the lock moves on; `GitDeployPrebuildGroupBehind` fires after 3 days (or on the first failed night of a group that never built), panel "Prebuild input groups" on the hosts overview. On the Macs that means: `git pull`, then `just mac-switch`, no more `nix flake update` by hand. zorlock substitutes from the lab cache too (`modules/darwin/nix-cache-lab.nix`, the read key from `secrets/nix-cache.yaml` via sops), and so does gusto (#1083).

**Pocket ID's input moves the same way** (#2547, decided 2026-12-31; before that it was bumped by hand, #17): `nixpkgs-pocketid` is the optional group `pocket-id`, separate from `nixpkgs-unstable`. ursalia updates it last and keeps the update only if zummi builds with it and the VM tests with zummi's Pocket ID pass (`pocket-id-rename`: sign-in with a passkey and a code flow behind zummi's nginx rules; `stalwart-oidc` and `stalwart-sendas`: sign-in to Stalwart). zummi refuses to build with another major version than the released one (`pocketIdMajor` in `hosts/zummi/pocket-id.nix`). On 4.0, or on a release that fails the tests, only this input stays where it is, so zummi keeps the last good version, and all other updates go on. `GitDeployPrebuildGroupBehind` reports it after 3 days, `PinnedPackageBranchNewer` after 7, with both versions. The check `pocket-id-hold` makes sure these parts fit together.

- **To release a new major version:** read upstream's release notes, raise `pocketIdMajor`, `nix flake update nixpkgs-pocketid`, run the group's tests, back up Pocket ID on zummi, then deploy.
- **A release that nixos-unstable does not have yet**, for example a security fix: raise the `hotfix` in `pkgs/default.nix` ([hotfix](../../operate/how-to/hotfix.md)). That is also the way to a 3.x fix while nixos-unstable is already on 4.0.
- **If a night brought a broken release anyway:** `nixos-rebuild switch --rollback` on zummi. Within one major version the older release starts on the newer database. Before the next night, on `main`: add the version to `pocketIdRefused` in `hosts/zummi/pocket-id.nix` and put the input back with `nix flake lock --override-input nixpkgs-pocketid github:NixOS/nixpkgs/<revision before>`. The nightly update then waits for the next release.

The Homebrew inputs are the reason a cask has a fixed version: with `mutableTaps = false` Homebrew cannot update its taps itself, see [macOS hosts](../explanation/macos-hosts.md).

`nix flake check` additionally verifies that `hosts/grammi/dashboards/hosts/topology.json` matches what `topology.nix` currently generates – a new exporter without `just topology` fails the check – and that the table above has a row for every root input of `flake.nix`, in both languages, and none for an input that is gone (`inputs-docs` in `checks/eval.nix`).

Next: [gusto – the admin workstation](gusto.md).
