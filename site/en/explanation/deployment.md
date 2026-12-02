# Deployment & operations

The pull hosts (zummi, aldrin, grammi, ursalia, tummi) keep `/etc/nixos` as a checkout of the private GitHub repo and build themselves. cuckoosegg and remote-collector are pushed to, zorlock and gusto are switched on the Mac itself with `darwin-rebuild` ([macOS hosts](macos-hosts.md)).

| Host | Manual deploy | Automatic |
| --- | --- | --- |
| zummi, aldrin, grammi, ursalia, tummi | `just ship <host> "<message>"` = commit, push, `git pull` + `nixos-rebuild switch` on the host | nightly auto-upgrade, reboot window 04:00–06:00 |
| cuckoosegg, remote-collector | `just deploy-push <host>` (from a committed tree, built on ursalia, copied to the target) | ursalia pushes daily, cuckoosegg at 06:30, remote-collector at 07:00 |
| zorlock | `just mac-switch zorlock` (= `deploy-zorlock`: `git pull` + `darwin-rebuild switch` with sudo, with a summary) | none |
| gusto | `just mac-switch` on gusto, from the working copy | none – `just mac-upgrade` for the Homebrew pins |

## Nightly upgrade

Since 2026-10-31 only ursalia updates the inputs: `git-deploy-prebuild` (`services.gitDeploy.prebuild` from [git-deploy](https://github.com/tioan/nixos-git-deploy/blob/v0.2.1/modules/prebuild.nix); its upload in `modules/nix-cache-lab.nix`, with the input [s3-binary-cache](https://github.com/tioan/nixos-s3-binary-cache)) pulls `main` at 02:30, updates `nixpkgs` and `nixpkgs-unstable`, builds every host, uploads everything not on cache.nixos.org, signed, to the nix cache (bucket `nix-cache` in Garage on aldrin) and only then pushes the new `flake.lock` with its deploy key, in a commit signed with its own key. `sops-nix` is bumped by hand with the diff read: its activation code runs as root with every secret. If one host does not build, the lock is held back for all. If the push fails after the lock commit, the run resets the checkout to the verified commit it built on, so the next pull there still fast-forwards (nixlab#762). From 04:00 the nightly upgrade from the input [git-deploy](https://github.com/tioan/nixos-git-deploy) on every host resets `flake.lock` to HEAD, fast-forwards `main` if its tip is signed (see below), builds and switches – with the cache as a second substituter after cache.nixos.org, so even small hosts like zummi no longer build anything themselves. Since 2026-11-18 that includes the hundreds of small configuration derivations (units, `etc` files) that nixpkgs marks `allowSubstitutes = false`: `always-allow-substitutes` lets Nix fetch them from the cache too (nixlab#326). Before the rebuild the upgrade checks that aldrin's S3 answers; if it does not, that run goes without the lab cache instead of waiting on its lookups (nixlab#460). An aborted run no longer leaves a modified `flake.lock` behind (reset at the start and in `ExecStopPost`; `just sync` discards it too). The GitHub host key is pinned because nobody is watching. A configuration error that only shows up on a cold boot therefore takes the host down at 04:00 – for the VMs there is the provider's console for that.

While `just try` holds a host on a topic branch, the upgrade skips it until the branch is merged ([Test a branch before merging](../how-to/try-branch.md)).

## Planned reboot

`nixos-upgrade` reboots on its own only when kernel, initrd or kernel modules changed; everything else is switched live, and a configuration error that only a cold boot shows can then sit there for weeks (#708). So each host also reboots once a week on its own day, if its last boot is at least six days old: Mon tummi, Tue aldrin and cuckoosegg, Wed zummi and remote-collector, Thu grammi, Fri ursalia (`profiles/planned-reboot.nix`). The unit that has just switched the host asks `planned-reboot-due`: `nixos-upgrade` within 04:00–06:00, ursalia's push to cuckoosegg and remote-collector within 06:00–09:00. A failed or held upgrade does not reboot. As with a new kernel there is no automatic way back to the previous generation, and the alerts are muted until 06:00.

zorlock restarts on Saturdays at 04:30 under the same rule (`hosts/zorlock/reboot.nix`), with an authenticated restart so that FileVault does not stop it. The password for that is a sops secret of zorlock (`just zorlock-authrestart-password`): whoever is root there can read it. `just reboot-zorlock` does the same by hand, from the home LAN.

## Signed main

Every pull of `/etc/nixos` – the nightly upgrade, ursalia's prebuild, `just sync`/`deploy`/`check` – goes through `auto-upgrade-git-pull` (Input `git-deploy`, [`pkgs/auto-upgrade-git-pull.nix`](https://github.com/tioan/nixos-git-deploy/blob/v0.1.0/pkgs/auto-upgrade-git-pull.nix)): it fetches, checks the SSH signature of the tip of `main` against `/etc/auto-upgrade-git/allowed-signers` from the running system, and fast-forwards only to that checked commit. Who may sign is in `git-signers.nix`:

- **trusted** – the workstation keys: the YubiKey's resident key `admin-yubikey` while it is plugged in, else "nixlab commit signing" in 1Password through `op-ssh-sign` (both through gusto's `git-ssh-sign`; gusto signs every commit, `just merge`/`seal`/`bump` too; `NIXLAB_SIGN_1PASSWORD=1` forces 1Password). A commit signed by either vouches for everything below it.
- **lock-only** – ursalia's prebuild key. Accepted only for a commit with one parent that changes `flake.lock` and nothing else, on top of an accepted commit; so it cannot carry anything else onto `main`.

Anything else – unsigned, unknown key, a lock-only commit that changes more – fails the run before it builds; the host keeps running what it has, and `NixosUpgradeStale` reports it after a while. The deploy keys of all hosts except ursalia are read-only (`terraform/github/main.tf`), so a compromised host cannot push either.

GitHub's own merge commits are unsigned. PRs are therefore merged with `just merge <branch>` (signed merge commit, push; GitHub marks the PR merged). If an unsigned commit ends up as the tip anyway, `just seal` shows the last commits and puts a signed empty commit on top. A host can always be updated by hand: `ssh root@<host>`, then `cd /etc/nixos && git pull --ff-only && nixos-rebuild switch --flake .#<host>`.
