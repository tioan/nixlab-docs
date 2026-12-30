# Update a container image

The few services that run as Podman containers (on ursalia: Bambuddy, HealthLog, Mail-Archiver, miniflux-ai, ph-intercept, Vaultwarden, the ESPHome builder; on grammi: Intruvia) pull their images by digest, not by tag. A tag such as `latest` or `1.3.1` is whatever the registry says it is today; a digest is the content itself, just as a fetcher's hash is in Nix. Nothing updates on its own: there is no `podman auto-update` and no auto-update label. [`modules/container-pins.nix`](https://github.com/tioan/nixlab-docs/blob/main/modules/container-pins.nix) refuses to evaluate a host that has either (admin/nixlab#305).

## Where the pins are

`hosts/<host>/container-images.json`, one entry per container:

```json
"healthlog": {
  "image": "ghcr.io/mbombeck/healthlog",
  "tag": "v1.47.6",
  "digest": "sha256:2f88…",
  "source": "https://github.com/MBombeck/HealthLog"
}
```

`tag` only says which tag the digest was read from. What gets pulled is `image@digest`. `source` is where the version check looks for releases.

## How a new version shows up

The weekly version check on zorlock lists every pin as a target of kind `container`, with the tag as the pinned version, and compares it with the newest stable GitHub release of `source`. A newer release appears there as `update`, with its release notes.

Every pin with a GitHub `source` is also watched by [`modules/pinned-releases.nix`](https://github.com/tioan/nixlab-docs/blob/main/modules/pinned-releases.nix) as `container-<name>`: once a newer stable release has been out for a week, `PinnedPackageNewerRelease` fires ([#553](https://github.com/admin/nixlab/issues/553)). Once a day the same module (writer `pinned-advisories`) also compares the tag with the published GitHub security advisories of `source`; an affected tag fires `PinnedPackageAdvisory` without a waiting period ([#649](https://github.com/admin/nixlab/issues/649)). OpenInvento is built on the host from upstream's main and has no release to compare with.

## Weekly pull requests { #pull-requests }

Every Sunday at 10:00 ursalia's `bump-prs` job ([`modules/bump-prs.nix`](https://github.com/tioan/nixlab-docs/blob/main/modules/bump-prs.nix), [#837](https://github.com/admin/nixlab/issues/837)) looks at every pin of `hosts/*/container-images.json`. For each one with a newer release tag it pushes a branch `bump/container-<host>-<name>-<tag>` with tag and digest moved, builds that host, runs `nix flake check --no-build` and opens a pull request. The pull request quotes the GitHub release notes of every stable version since the pinned one; they are upstream's text, shown in code blocks so that nothing in them turns into a link or a mention.

Nothing is merged automatically. Read the notes, then `just merge bump/container-<host>-<name>-<tag>`. The build does not pull the image, so it does not show that the new container starts: check the service after the deploy. A newer tag, a moved `main`, a failed build and a branch with someone else's commit are handled as for the [flake inputs](../../hosts/reference/inputs.md). Two containers of one host change the same file: after merging one, `systemctl start bump-prs` on ursalia rebuilds the other.

Renovate was considered and left out: it could move tag and digest with a custom manager, but needs an app or a service of its own with write access to the repository, and would not build the host.

## Bump by hand { #bump }

```bash
just container-bump ursalia healthlog
```

It takes the newest release tag of the image (the same choice as the weekly job, [`modules/container-bump.sh`](https://github.com/tioan/nixlab-docs/blob/main/modules/container-bump.sh)) (`1.2.3` or `v1.2.3`: no betas, dev builds or per-architecture tags), reads its digest with skopeo and writes both into the JSON. It prints the old and new tag and where the release notes are. To pin a particular tag, give it as the third argument: `just container-bump ursalia bambuddy 1.3.0`. Nothing on the host changes yet.

Then read the release notes, commit and deploy:

```bash
just deploy ursalia
```

Per service, before deploying:

- **HealthLog**: migrations are forward-only. The container writes a pg_dump to `/var/lib/healthlog/backups` before migrating, so the way back is reverting the bump and restoring that dump.
- **Mail-Archiver**: forward-only too, and no dump of its own. Make a backup right before the deploy, see [Mail archive](mail-archive.md#bump).
- **Bambuddy**: also migrates on start; the way back is reverting the bump plus the nightly pg_dump.
- **Intruvia** (grammi): a bump also needs the new `bundleSha256` in `hosts/grammi/intruvia.json`, from the release asset `intruvia-deployment-<version>.tar.gz.sha256`; until then the build fails and the weekly pull request stays a draft. Accounts and settings are in `/var/lib/intruvia/runtime`, in grammi's restic job. Version 0.6.0 converts the account store once and 0.3.0 cannot read the result: the way back is the restic snapshot from before.
- **ESPHome builder**: the Home Assistant add-on updates itself and runs ahead until the next bump. Its version-match policy has to stay at "release" (Settings > Send builds), which accepts any stable release on the builder's side.

## A new container

Add an entry to the host's `container-images.json` (the recipe needs `image` and `source` in it; take `tag` and `digest` from `just container-bump`), import `modules/container-pins.nix` in the container's file, and set `image = config.services.containerPins.images.<name>.ref`. An image built on the host itself sets `pull = "never"` instead (OpenInvento).

Next: [Set up mail sorting for an account](mail-filters.md).
