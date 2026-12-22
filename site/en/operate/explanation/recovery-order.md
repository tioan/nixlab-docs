# Recovery order

The order in which to rebuild the lab after a total loss, what each step needs, and what is lost if the backup target is gone too. It joins facts that live on other pages; it adds no procedure of its own. Nothing here has been rehearsed as a whole. The single-host restore is tested ([Test a restore](../how-to/restore-test.md)); renting a machine, installing NixOS and pointing DNS are not.

## Prerequisites { #prerequisites }

Without these four, nothing below starts.

| Prerequisite | What it is for | Where it is kept |
| --- | --- | --- |
| Recovery key `admin-pq` | Decrypts every host's secrets (each host file is encrypted for the host key and this key) and `terraform/secrets.yaml`, so also the OpenTofu state passphrase | 1Password and an offline paper copy ([Secrets](../../secrets/explanation/secrets.md)) |
| GitHub | The repository (configuration, `inventory.json`, committed encrypted OpenTofu state) and the alert issues | github.com/admin/nixlab; a clone on the workstation is enough to start |
| deSEC | Public DNS, certificate validation (DNS-01) | Credentials in `dns/creds.sops.json`, encrypted for `admin-pq` |
| Garage S3 on aldrin | The restic target of every host | Itself brought up first (step 3), see [aldrin lost](#aldrin-lost) |

## Order { #order }

1. **Workstation.** Clone the repository, set up the sops key from `admin-pq` ([Recipes](../reference/recipes.md)). OpenTofu state comes with the checkout ([OpenTofu](../../hosts/explanation/nixos-opentofu.md)).
2. **DNS.** deSEC records from `dns/dnsconfig.js` with `just/dns.just`. Later steps need names that resolve.
3. **aldrin.** Install and bring up Garage S3 first: it is the restic target, so no other host can restore before it answers. Its own data (S3 buckets, OpenCloud) has no restic copy, see [aldrin lost](#aldrin-lost). Then OpenCloud, shortener, gw-remote and the docs site.
4. **zummi** (Pocket ID), restored from restic. Grist on grammi needs it to start, and every login depends on it.
5. **grammi**, restored from restic. NetBird management, Traefik, monitoring and alerting. Until it is back, new mesh peers cannot join.
6. **sunni.** Mail (Stalwart), restored from restic. The backup MX on aldrin has queued mail meanwhile; senders retry for a limited time.
7. **ursalia, tummi, zorlock, cuckoosegg, remote-collector.** At home and on site. ursalia, tummi and zorlock are restored from restic. cuckoosegg and remote-collector have no restic job: they are rebuilt from the configuration, and remote-collector's local metrics and logs are lost with the machine.
8. **gruffi and the other appliances.** OpenWrt and vendor devices are not in restic; their configuration lives in this repository.

For each NixOS host: install, restore `/var/lib/nixos` **before the first activation** (uid maps, see [restore test finding 4](../how-to/restore-test.md#gaps)), restore the newest snapshot, check that the host key and the age key `/var/lib/sops-nix/key.txt` match `inventory.json` and `.sops.yaml`, then activate.

!!! note "Order of steps 4 and 5"
    grammi's own start needs no login, but grist-core on grammi needs Pocket ID. The restore test found this on 2026-11-02 ([findings](../how-to/restore-test.md#gaps)). Restore zummi first.

## aldrin lost, so the restic source is gone { #aldrin-lost }

Every host's restic repository lives in Garage on aldrin. If aldrin and its `/data` are lost, the backups of grammi, zummi, sunni, ursalia, tummi and zorlock in Garage are gone with it, except the Paperless export that ursalia also writes to BorgBase (see below). aldrin has no provider backup; btrbk snapshots are local on the same disk ([Failure modes](failure-modes.md), nixlab#22).

What survives without Garage: the configuration (GitHub), the secrets (encrypted in the repository, readable with `admin-pq`), the DNS (repository), the nightly Paperless export that ursalia writes to BorgBase (restic job `borgbase`, append-only; restore steps in the header of `hosts/ursalia/backup.nix`), and whatever each host still holds on its own disk.

What does not: the history of every restic repository. A host that is still running keeps its data, and its next backup can start a new repository once a new Garage exists. A host lost at the same time as aldrin loses its data.

Decided on 2026-12-21: a second copy of the repositories outside aldrin will exist. It is tracked in [nixlab#1745](https://github.com/admin/nixlab/issues/1745) (second backup copy at another provider) and is not in place yet.

## Rehearsal { #rehearsal }

The page is meant to be walked through once a year, ideally with one host rebuilt on a spare machine. The date of the first rehearsal goes into nixlab#1742. Findings go back into this page.

Next: [just recipes](../reference/recipes.md).
