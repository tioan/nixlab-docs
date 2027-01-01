# Test a restore

A backup is only as good as the last restore that worked. `just restore-test <host>` brings grammi, zummi or sunni back from its restic backup into a throwaway VM on ursalia and measures how long that takes – from an empty disk until the services answer. It needs nothing but this repository and the post-quantum recovery key `admin-pq`, the same as after losing the host for real.

## Run it { #run }

From a checkout, in a terminal where `op` is signed in (`op whoami`; otherwise `eval "$(op signin)"`):

```bash
just restore-test grammi isolation
just restore-test grammi
just restore-test zummi
just restore-test sunni
```

- `isolation` is the rehearsal: the VM boots and has to prove it reaches nothing. No secret is involved. Run it first after changing `tests/restore/vm.nix`.
- `just restore-test sunni oidc` goes on after the restore: it rehearses the rollout of sign-in through Pocket ID (`lab.stalwart.oidc`, #1945) over the restored mail, with a throwaway Pocket ID inside the same isolated VM. It shares the mailboxes, switches, and checks that mail, folders, Sieve scripts and app passwords stay and that one sign-in sends as all four addresses.
- Without a mode it is the restore. 1Password asks for the `admin-pq` key right at the start (`op://<vault>/<item>/password`, other reference via `NIXLAB_ADMIN_AGE_KEY`).
- About two minutes per host. Repeat after changing a host's backup paths, its databases, or a service's data directory, and otherwise every few months.

## What happens { #flow }

1. **Build:** `lib.restoreTest.<host>` – the host's own configuration plus `tests/restore/vm.nix` – is built on ursalia as a QEMU VM.
2. **T0:** the VM starts with an empty disk. Its services come up empty or fail on missing secrets, like after a reinstall.
3. **While it boots**, on ursalia: the `admin-pq` key decrypts `restic_password` and the S3 key from the repository's `hosts/<host>/backup.yaml` (where the host has one, sunni) or `hosts/<host>/secrets.yaml`; restic restores the newest snapshot. The `admin-pq` key is deleted again right after.
4. **Isolation:** the VM must reach neither ursalia, the internet nor aldrin's S3, and neither NetBird nor the restic timers may run – checked before any secret goes into the VM. The check proves itself on the VM's own sshd.
5. **Secrets:** the restored SSH host key must match `inventory.json`, the restored post-quantum age key `/var/lib/sops-nix/key.txt` (modules/sops-age-pq.nix) the recipient `&<host>-pq` in `.sops.yaml`. In the VM, sops-nix then decrypts every secret of the host with the age key alone (`sops.age.sshKeyPaths = [ ]`, tests/restore/vm.nix) – the way every host decrypts once the classic recipients are gone (#950). A snapshot without `key.txt` fails here.
6. **Data:** grammi – fresh Postgres cluster, `pg_dumpall` dump loaded, mealie, Grist, Grafana, logchef and NetBird state in place. zummi – the pocket-id database from the consistent `.backup` copy and the Let's Encrypt account. sunni – Stalwart's RocksDB from the read-only btrfs snapshot of `@stalwart` (crash-consistent, RocksDB replays its log on start) and the Let's Encrypt account.
7. **Checks:** every service has to answer over HTTP; pocket-id's JWKS must hold a key (proves the encryption key fits the database); Stalwart has to report `/healthz/ready`. Then counts (users, peers, documents, OIDC clients, Stalwart's domains and accounts through `stalwart-admin`, with the host's own API key) in the VM next to the same counts on the live host – read-only there.
8. **Cleanup:** VM and tmpfs are deleted. Should the recipe die halfway, the VM stops itself after 2 h and a timer deletes the tmpfs after 3 h.

## Isolation { #isolation }

The VM runs the host's real configuration with real secrets. That is safe only because it cannot send a single packet: QEMU's user network with `restrict=on` (`virtualisation.restrictNetwork`). The only way in is SSH on ursalia's loopback, with a key that exists only for this run. Its disk, the restored host keys and every decrypted secret live under `/run/restore-test/<host>` on ursalia, a tmpfs – they never touch a disk. The hostname stays the real one, because the modules pick the sops files by it; without a network it shows up nowhere.

## Result 2026-11-02 { #result }

| | grammi | zummi |
| --- | --- | --- |
| Build (from the cache) | 17–24 s | 14–20 s |
| VM up | 12 s | 13 s |
| Backup fetched | 2 s (65.7 MiB) | 2 s (5.2 MiB) |
| Secrets decrypted | 22 s (29/29) | 19 s (13/13) |
| Data in place | 29 s | 48 s |
| **RTO: services answer** | **38 s** | **48 s** |
| Counts restored / live | NetBird peers 15/15, users 6/6; mealie users 3/3; Grafana users 3/3; Grist documents 6/6 | users 4/4, OIDC clients 13/13, ACME files 3/3 |

Not measured: renting a replacement machine, installing NixOS on it, pointing DNS to it. The RTO above is the part after that.

## Result sunni 2026-12-05 { #result-sunni }

First run for sunni (Stalwart, #853), snapshot from the first backup: build 13 s (207 s the very first time, nixos-26.11 was not in the cache yet), VM up 8 s, backup fetched 2 s (2.9 MiB), secrets 19 s (19/19), users 31 s, data 33 s, **RTO 33 s**: Stalwart answers `/healthz/ready`. Counts restored / live: domains 4/4, accounts 4/4, ACME files 2/2.

Run of 2026-12-23 (snapshot 6.3 GiB, #1418, passed): build 20 s, VM up 13 s, fetched 266 s, secrets 423 s (35/35), users 597 s, data 599 s, **RTO 599 s**. Counts restored / live: domains 4/4, accounts 8/8, ACME files 2/2. The run showed two problems (#2345): the restored tree was in `/run` twice (13 GB of 16 GB), and the two `switch-to-configuration test` steps took long. Since then the data-only snapshots are freed from `/run` while they are sent into the VM, and the test stops before the fetch when the snapshot does not fit into `/run` (1.3 times its size) or the VM's disk.

## What the test found { #gaps }

1. **zummi's backup held no pocket-id database** – in none of the 22 snapshots from 2026-08-10 to 2026-11-02. The unanchored `"*.db"` exclude also matched the `.backup` copy. Fixed the same day (anchored to the data directory).
2. **grist needs pocket-id to start** (OIDC discovery at `auth.homelab.example`): with grammi and zummi both gone, zummi comes back first.
3. **netbird-server needed `pkgs.netbird.io` to start** – it asked for the current GeoLite file every time, although the files are in the backup. Since 2026-11-22 (#82) it starts from the files on disk (`disableGeoliteUpdate` in `hosts/grammi/netbird.nix`), and the test no longer lists it as blocked: a server that does not answer offline fails the run. Proven on 2026-11-22: netbird-server answered in the network-less VM, 50 s after T0, with peers and users complete. Whether upstream has newer files is checked daily (`hosts/grammi/netbird-geolite.nix`, alerts `NetbirdGeolite*`); since #1401 grammi refreshes them weekly by itself (`netbird-geolite-refresh.timer`, Sunday 00:30, restarting netbird-server only when upstream is newer); `just netbird-geolite-refresh` does it at once.
4. **Only numeric owners:** restic keeps uids, not names, and `/var/lib/nixos` (the uid map) was in no backup, so a reinstalled host handed out uids anew and the test chowned each service's files by name. Since 2026-11 (#81) grammi, zummi and ursalia back up `/var/lib/nixos`. Restore it **before the host's first activation**: NixOS reads `uid-map`/`gid-map` only when it creates a user, one already in `/etc/passwd` keeps its number. The test's VM has booted already, so it drops the users numbered differently and lets the activation create them again from the restored maps, then checks every number. The restored files are not chowned any more; only what the VM's first boot created under its own numbers is handed over to the new ones, which a real reinstall never has.
5. **Where pocket-id's database goes** (`data/` in its working directory) is in no backup; the copy keeps its file name only.
6. **A user only the VM has took a mapped number** (sunni, 2026-12-05): the VM takes its address by DHCP, so its first boot created `dhcpcd`, which the host never had, on uid 994, node-exporter's number in the restored map. The run failed with "still numbered unlike sunni". Since then users and groups that exist only in the VM and sit on a number the map gives to another name are created again as well. A real reinstall restores `/var/lib/nixos` before the first activation and never has this.

## The proof has a date { #proof }

A passed `just restore-test <host>` writes `nixlab_restore_test_last_pass_timestamp_seconds{target="<host>"}` into ursalia's textfile directory (`hosts/ursalia/restore-test-metrics.nix`). A failed run leaves the old value, so the date is always that of the last pass. `RestoreTestStale` (`hosts/grammi/alerting/backups.nix`, unit-tested by `tests/restore-test-alert-rules.nix`) fires when a target's value is older than 90 days. A target that never passed has no series and raises no alert, so this table is the list to keep:

| Backup | Test | State |
| --- | --- | --- |
| grammi, zummi, sunni | `just restore-test <host>` | covered (2026-11-02, 2026-12-05) |
| ursalia (Paperless, Immich, Karakeep, Readeck, Atuin, HealthLog, Mail-Archiver, OpenInvento, Bambuddy) | VM restore, per service: database opens, row counts against the live host | open, #1746 |
| tummi `/data` | sampled restore | open, #1746 |
| aldrin (shortener, OpenCloud via btrbk) | sampled restore | open, #1746 |
| zorlock, BorgBase copy | not planned yet | open, #1746 |
| Home Assistant | manual check below | open, #1746 |

Large sets are sampled, not restored whole, and no copy of the admin key stays on a host (#1724).

### Home Assistant, manual check { #home-assistant }

Home Assistant OS makes a daily backup (Nabu Casa). Once per quarter:

1. In Home Assistant, open Settings, System, Backups and download the newest backup. Note its date and size.
2. Start a throwaway Home Assistant on the admin machine (`podman run --rm -p 8123:8123 ghcr.io/home-assistant/home-assistant:stable`, no volume of the live instance) and restore the backup in its onboarding screen.
3. Check that the restore finished, that the entity count under Developer tools, States is within a few percent of the live one, and that the Pocket ID login and the MQTT and Prometheus integrations load their config.
4. Stop and delete the container.
5. Write the date, backup date and counts into the issue that tracks it. This check writes no metric.

Next: [Deployment & operations](../explanation/deployment.md).
