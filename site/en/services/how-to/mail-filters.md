# Set up mail sorting for an account

Stalwart on sunni sorts and tags incoming mail with Sieve (admin/nixlab#1124). The rules are one global script, `homelab-sort`, from `hosts/sunni/stalwart-sieve-scripts.nix`; each account switches it on once by including it in its own filter script. Changes to the rules go through Nix, never through the account.

## What the rules do

New mail lands in the Inbox first, so you see everything (decision 24b, admin/nixlab#1132). At delivery only the tags are set and reports filed. **Archiving sorts:** whatever you archive (Bulwark's archive button, a swipe in Apple Mail, any client) is checked within a minute by the archive sort on sunni with every rule below; mail a rule matches moves to its folder, the rest stays in `Archive`. Stalwart cannot run Sieve when a message is moved, so `mail-archive-sort` (`hosts/sunni/mail-resort.nix`, the Go tool `jmap-archive-sort` since admin/nixlab#1292) replays the rules with Stalwart's own interpreter. Its logs (`/var/lib/mail-archive-sort`, one per run that moved something) are removed after 14 days, so a revert of the archive sort is possible for 14 days only.

| Mail | Result | When |
| --- | --- | --- |
| with a virus ([virus scan](mail-virus-scan.md)) | tag `virus`, folder Junk, no other rule | delivery |
| received without TLS | tag `ohne-tls` | delivery |
| received with TLS 1.2 | tag `tls12` | delivery |
| received over IPv6 | tag `ipv6` | delivery |
| to a DMARC/TLS-RPT report address (`dns.reports`, `reportsAddress` in `lib/mail.nix`) | folder `Reports` | delivery |
| GitHub or Codeberg notification | folder `Inbox/GitHub/<owner>/<repo>` (from `List-ID`) | archiving |
| discussion list (has `List-Post`) | folder `Inbox/Mailing lists/<list address>` | archiving |
| to `<user>+<detail>@…` | folder `Inbox/<Detail>` (or under a category), only if it exists | archiving |
| from a known service | folder `Inbox/<category>/<service>` | archiving |
| newsletter (`List-Id` without `List-Post`) | folder `Inbox/Newsletter` | archiving |
| GitHub or Codeberg notification about your own action (`X-GitHub-Sender` / `X-Forgejo-Sender` is your login, not GitHub CI results) | read, folder `Inbox/<forge>/<owner>/<repo>` at once (without a `List-ID`: `Archive`, then sorted) | delivery |

Services, categories and what sorts at delivery are in `hosts/sunni/mail-service-folders.nix`: a service is a line with its sender domains, `ownActivity` the forge logins counted as yours (Sieve patterns: `*[bot]` adds every GitHub bot such as CodeRabbit, whose mail is then read and filed like your own, CI results excepted); `atDelivery` names the rule groups (or single services such as `"DHL"`) that sort at delivery instead of on archiving.

The tags come from the header `X-Homelab-Transport`, which a system script writes for every message received over SMTP (`tls=…; ip=…`, plus `via=aldrin` for mail through the backup MX; then the values describe aldrin's hop). Mail sent by our own clients gets no header and no tag.

## Once per account, in Bulwark

1. Create the tags `virus`, `ohne-tls`, `tls12` and `ipv6` (as for the flag colours, #1094).
2. Open the filter settings and switch to the raw Sieve editor.
3. Add, below the line `# --- External rules (managed outside Bulwark) ---` (create the line if it is not there):

   ```sieve
   require ["include"];
   include :global "homelab-sort";
   ```

4. Validate and save. Bulwark's visual rules stay as they are; the section below the marker is kept when the visual builder saves.

Accounts: `admin@homelab.example`, `ops@homelab.example`, `mail@personal.example`, `mail@family.example`. Send-only accounts receive nothing and need nothing.

## Undo a faulty archive sort run

A run that moved something writes its own log, `/var/lib/mail-archive-sort/archive-sort-YYYYMMDDTHHMMSSZ.jsonl` (time in UTC). A revert covers exactly one such file. On sunni:

1. **Stop the timer and the push trigger first:** `systemctl stop mail-archive-sort.timer mail-archive-sort-listen.path`. A revert puts the mail back into `Archive`; with one of the two still on, the next run sorts it again.
2. `systemctl start mail-archive-sort-run@revert-archive-sort-20261220T100000Z.jsonl`, then read the report: `journalctl -u 'mail-archive-sort-run@*' -o cat --since -5min`.
3. Fix the cause. Only then `systemctl start mail-archive-sort.timer mail-archive-sort-listen.path`.

The revert **leaves a message alone** that is not where the logged run put it any more, and lists it as skipped.

## Alerts of the archive sort

- `MailArchiveSortErrors`: the server keeps refusing moves of an account for 10 minutes. A single failed run does not alert.
- `MailArchiveSortStalled`: no run in which every account succeeded for 10 minutes: the timer is off (also during a long revert) or an account keeps failing. The journal names the account: `journalctl -u mail-archive-sort`.
- `MailArchiveSortReplayErrors`: messages the rules could not be replayed on; they stay in `Archive`.
- `MailArchiveSortListenerDown`: the push trigger has no connection; the timer still sorts every minute.

## Check

Send a mail from outside and look at its headers: `X-Homelab-Transport: tls=TLSv1.3; ip=…`. Stalwart's log shows the Sieve result (`journalctl -u stalwart` on sunni). The VM test `just test-vm stalwart-sieve` runs the same scripts.

Next: [Connect a mail client over IMAP and SMTP](mail-clients.md).
