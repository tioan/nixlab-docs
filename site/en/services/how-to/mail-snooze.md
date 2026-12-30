# Snooze mail until a date

A message can be put aside until a date and time and comes back to the Inbox then, unread (admin/nixlab#1287). The folder is `Wiedervorlage`, one per account. A job on sunni looks at it every minute. Nothing here depends on the mail program: the plugin for Bulwark makes it easy, any other program can file a message into a folder named after a date.

## How a message is snoozed

Two ways, and a message may use either:

| Way | What you do | Comes back |
| --- | --- | --- |
| **Date folder** (any mail program) | Move the message into `Wiedervorlage/2026-12-20`. Make the folder first; the name is the date as `YYYY-MM-DD` | on that date at 08:00 Berlin time |
| **Keyword** (the Bulwark plugin `snooze`) | The plugin moves the message into `Wiedervorlage` and gives it a keyword with the time | at the time you chose, to the minute |

The keyword is `snooze-` and the time in UTC, lower case: `snooze-20261220t0900` is 20 December 2026, 09:00 UTC (10:00 in Berlin). Servers may change the case, so the job ignores it. There is no `$` in front: that namespace belongs to IANA. The plugin is `admin/bulwark-snooze`; it is built into Bulwark on sunni in `hosts/sunni/webmail.nix` (see the page on webmail plugins). Without it, use date folders or set the keyword by hand.

A message in `Wiedervorlage` without a keyword and outside a date folder is left alone and counted (`unscheduled_messages`). A message that carries several snooze keywords comes back at the latest one.

## What the job does

Every minute, for each account (`hosts/sunni/mail-snooze.nix`, unit `mail-snooze`, timer `mail-snooze.timer`):

1. It makes `Wiedervorlage` if the account has none.
2. Every message that is due moves to the Inbox. It is unread again, and its snooze keyword is gone; other flags and tags stay. A message that is also in another folder keeps that one.
3. The empty date folder of a day that is over is removed. The removal never takes messages with it: a folder that got a message in the meantime stays.

Messages in other subfolders of `Wiedervorlage` are not touched. Nothing else in the mailbox is: the delivery rules of `stalwart-sieve-scripts.nix` file into the Inbox and `Archive`, and `mail-archive-sort` reads only `Archive`.

The accounts, the folder name, the time zone, the hour of the date folders and the pruning are in `hosts/sunni/mail-snooze.nix`. Each account logs in with its app password from `hosts/sunni/mail-resort.yaml`, only from loopback. `just mail-resort-passwords` makes new ones and removes the old ones; commit the file and deploy sunni right after, since this job and the archive sort cannot log in until then.

## By hand

On sunni, as root. The report is in the journal and names only folders and counts, never message content.

```bash
systemctl start mail-snooze-run@dryrun
journalctl -u mail-snooze-run@dryrun -o cat --since -1min
```

- `dryrun` shows what would come back now and changes nothing.
- `systemctl start mail-snooze` is a real run at once.

### Undo a faulty run

Every run that brings mail back writes its own log, `/var/lib/mail-snooze/snooze-YYYYMMDDTHHMMSSZ.jsonl` (account, message id, folders, keywords); a run that moves nothing writes none. A revert covers exactly one such file, and only for 14 days: older logs are removed (systemd-tmpfiles), the counters in `state.json` stay.

1. **Stop the timer first:** `systemctl stop mail-snooze.timer`. A revert puts the mail back into `Wiedervorlage` with its due keyword, and that time is in the past: with the timer running, the next run (a minute later) brings it to the Inbox again.
2. `systemctl start mail-snooze-run@revert-snooze-20261220T100000Z.jsonl`, then read the report in the journal.
3. Fix the cause. Only then `systemctl start mail-snooze.timer`.

The revert puts the message back where it was and gives it its keywords and unread state again. It **leaves a message alone** that is not where the logged run put it any more (you filed or archived it since, or deleted it) and lists it as skipped. Folders the job made stay.

## Monitoring

- Metrics `nixlab_mail_snooze_*` (`waiting_messages`, `unscheduled_messages`, `returned_total`, `errors_total`, `last_success_timestamp_seconds`), dashboard Mail / Stalwart, row "Snooze".
- `MailSnoozeErrors`: the job keeps failing for an account, or the server keeps refusing a move, for 10 minutes. A single failed run (Stalwart restarting during a deploy) does not alert.
- `MailSnoozeStalled`: no run in which every account succeeded for 10 minutes. Snoozed mail is late while it lasts.

A run in which an account failed still ends well for systemd (the metrics must arrive); a broken config or an unwritable state directory fails the unit (`UnitFailed`).

## Check

Put a message into `Wiedervorlage/<today>` where the hour has passed (or give it a keyword of a minute ago by hand), and watch it arrive in the Inbox within a minute, unread. The code, the contract and its tests are in [admin/jmap-core](https://github.com/admin/jmap-core) (`cmd/jmap-snooze`, MIT); the tests run against an in-memory JMAP server, not against Stalwart.

Next: [Webmail plugins (Bulwark)](webmail-plugins.md).
