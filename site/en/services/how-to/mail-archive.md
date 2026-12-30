# Mail archive

[Mail-Archiver](https://github.com/s1t5/mail-archiver) on ursalia keeps a searchable copy of the receiving mailboxes on sunni at `https://mail-archiver.homelab.example`, mesh only, with login through Pocket ID (admin/nixlab#879). This page covers the first setup, finding and restoring mail, restoring the archive itself, and updates.

## What it keeps { #scope }

- Every mail in every folder except `Junk Mail` and `Drafts`, for good. The trash (`Deleted Items`) is archived too.
- `Shared Folders` is left out: the other mailboxes are shared to `mail@family.example` (`hosts/sunni/mail-shares.nix`) and are archived from their own accounts.
- Mail deleted on the server stays in the archive. The archive deletes nothing on the server, and its own delete buttons are locked.
- New mail arrives every 5 minutes. Once a day a full sync goes through everything; only that one picks up mail that was taken out of Junk.
- Each mail is there twice: taken apart in PostgreSQL (search, view, attachments) and as the original message in `/var/lib/mail-archiver/raw-messages`.
- One entry per mail and mailbox: a moved mail changes its folder in the archive, a copy in a second folder adds nothing.

Everything about the service is in `hosts/ursalia/mail-archiver.nix`; only the accounts are entered in the web interface.

## First setup { #setup }

On the admin machine, in this order:

1. `just pocketid-apply` creates the login client and the group `mail_archiver_users`.
2. `just mail-archiver-secrets`, once only. It leaves the encryption key on the clipboard: store it in 1Password. Without this key the app passwords in the database are unreadable.
3. `just mail-archiver-oidc-secret` copies the client secret into sops.
4. In Pocket ID's admin UI, add `calla@homelab.example` to the group `mail_archiver_users`. Anyone else in the group waits for the admin's approval after the first login and sees only the mailboxes given to them.
5. `just netbird-apply` publishes the name in the mesh, `just desec-apply` allows its certificate, `just dns-push` writes its CAA record.
6. Commit both sops files and merge, then `just deploy ursalia`, `just deploy sunni` and `just deploy grammi` (alerts and dashboard).
7. Open `https://mail-archiver.homelab.example` and sign in as `calla@homelab.example`. This account becomes the admin.

### Add the mailboxes { #accounts }

Four mailboxes: `admin@homelab.example`, `ops@homelab.example`, `mail@personal.example` and `mail@family.example`. For each one:

1. Create an app password. It ends up in 1Password as `<address> – Mail-Archiver` and is not shown:

    ```bash
    just mail-app-password admin@homelab.example Mail-Archiver
    ```

2. In the archive: Mail Accounts → Add Account, with these values:

    | Field | Value |
    | --- | --- |
    | Email Address, Username | the mailbox's own address, no alias |
    | Provider | IMAP |
    | IMAP Server | `sunni.homelab.example` |
    | IMAP Port | `993` |
    | Password | the app password |
    | Use SSL or STARTTLS | on |
    | Account Enabled | off for now |
    | Delete After Days | **empty**: a number deletes mail on the server |
    | Local Retention Days | **empty**: a number deletes mail in the archive |

3. Edit the account and choose "Load Available Folders". Folders whose names end in `Junk Mail` or `Drafts` are left out everywhere. If the mailbox has a junk or drafts folder under another name (`Spam`, `Entwürfe`), enter it under "Excluded Folders".
4. Turn "Account Enabled" on and save. The first sync takes everything and may run for hours.

The next day the dashboard Mail / Mail archive should show a full sync for each mailbox, no mail without its original, and nothing missing.

## Find and download a mail { #find }

Archive in the menu searches all mailboxes; `subject:`, `from:`, `to:` and quotes narrow it down. "Export as EML" on the mail's page downloads the original, byte for byte. For several mails, use Selection Mode and "Export Selected".

If the page says "Original missing", the export is only a reconstruction.

## Put mail back into a mailbox { #restore-mail }

- **One mail:** open it, "Copy to Mailbox", choose account and folder, "Copy Email".
- **Several:** in the list, Selection Mode, select, "Copy Selected". "Preserve Folder Structure" puts them into subfolders named like the original ones, below the chosen folder.

The archive puts the stored original back, with its old date. Flags and tags are lost, and every mail is marked as read. Only a mail without its original is rebuilt from the database and differs from what once arrived.

## Restore the archive after data loss { #restore }

The dump of the database and the originals have to come from the **same** restic snapshot. The files are named after the database's ids, and an older database gives out the same ids again.

Everything runs on ursalia, as root. NixOS has already created the PostgreSQL roles, also on a new host. Do not deploy meanwhile, it would start the container.

1. Stop the archive, its dump and its metrics:

    ```bash
    systemctl stop mail-archiver-db-dump.timer state-metrics-mail-archiver.timer
    systemctl stop podman-mail-archiver.service
    ```

2. Choose the snapshot. The first command shows the newest verified one, the second all of them; leave out those tagged `unverified`:

    ```bash
    grep -rh '^nixlab_backup_verified_snapshot_info' /var/lib/prometheus-node-exporter-text-files
    restic-aldrin snapshots
    ```

3. Fetch dump and originals, here from snapshot `1a2b3c4d`:

    ```bash
    restic-aldrin restore 1a2b3c4d --target /root/restore \
      --include /snapshots/restic-ursalia-root/var/backup/postgresql/mailarchiver.sql.zst \
      --include /snapshots/restic-ursalia-root/var/lib/mail-archiver
    ```

4. Replace the database. The dump creates it itself, so the existing one has to go first, even if it is empty:

    ```bash
    runuser -u postgres -- dropdb --if-exists --force mailarchiver
    zstd -dc /root/restore/snapshots/restic-ursalia-root/var/backup/postgresql/mailarchiver.sql.zst \
      | runuser -u postgres -- psql --no-psqlrc -q -v ON_ERROR_STOP=1 -d postgres
    ```

5. Replace the files:

    ```bash
    cd /var/lib/mail-archiver
    mv raw-messages raw-messages.old
    mv data-protection data-protection.old
    mv /root/restore/snapshots/restic-ursalia-root/var/lib/mail-archiver/raw-messages raw-messages
    mv /root/restore/snapshots/restic-ursalia-root/var/lib/mail-archiver/data-protection data-protection
    ```

6. Compare: there must be at least as many files as the database names.

    ```bash
    runuser -u postgres -- psql --no-psqlrc -At -d mailarchiver -c 'SELECT count(*) FROM mail_archiver."RawMessages"'
    find /var/lib/mail-archiver/raw-messages -type f | wc -l
    ```

7. Start everything and read the metrics:

    ```bash
    systemctl start podman-mail-archiver.service
    systemctl start mail-archiver-db-dump.timer state-metrics-mail-archiver.timer
    systemctl start state-metrics-mail-archiver.service
    grep -rh '^mail_archiver_' /var/lib/prometheus-node-exporter-text-files
    ```

8. Open an old mail in the web interface and export it. Only then delete the leftovers:

    ```bash
    rm -r /root/restore /var/lib/mail-archiver/raw-messages.old /var/lib/mail-archiver/data-protection.old
    ```

Nothing has to be entered again: the accounts are in the database, and the key for their app passwords is in sops. The next syncs bring in what arrived since the snapshot, as long as it is still in the mailbox.

## Update the container { #bump }

The pin moves as described in [Update a container image](container-images.md#bump) (`just container-bump ursalia mail-archiver`). Migrations run at the start and only go forward, so make a fresh backup on ursalia right before the deploy:

```bash
systemctl start mail-archiver-db-dump.service
systemctl start restic-backups-aldrin.service
```

The way back is the old pin plus [the restore](#restore) from that snapshot. After the deploy, check that a sync runs and that the metrics keep coming: a migration that renames a column shows up as `StateMetricsStale`.

Release 2612.1 runs script in HTML and SVG attachments in the preview. Upstream fixed that afterwards ([`9846209`](https://github.com/s1t5/mail-archiver/commit/9846209)); until then nginx confines the preview. Once the pinned release is newer than 2612.1 and contains that commit, the location `Attachment(Calendar)?Preview` and the map `$mail_archiver_preview_csp` in `hosts/ursalia/mail-archiver.nix` are no longer needed. They may stay as a second barrier.

## How the count comparison works { #counts }

The archive cannot say itself what it missed, so sunni counts the mailboxes independently, once an hour over JMAP (`hosts/sunni/mail-mailbox-count.nix`): all messages, and the different ones with a Date in the last seven full UTC days, both without Junk and Drafts. ursalia exports the same two numbers from the archive's database.

Deleting mail lowers only the mailbox's number. So the archive may hold more, but never less:

| Alert | Fires when |
| --- | --- |
| `MailArchiveMissesRecentMail` | the mailbox has had more recent mails than the archive for over a day |
| `MailArchiveSmallerThanMailbox` | the archive has been over 2 % smaller than the mailbox for over a day (up to 2 % may be duplicates, which it keeps once) |
| `MailArchiveMailboxMissing` | a receiving mailbox is not in the archive at all |
| `MailArchiveSyncStale`, `MailArchiveFullSyncStale` | no clean sync for over 6 hours, no full sync for over 50 hours |
| `MailArchiveOriginalsMissing` | a mail was archived without its original |


Next: [Run and update OpenTodo](opentodo.md).
