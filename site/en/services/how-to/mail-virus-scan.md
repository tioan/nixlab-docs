# Virus scan of mail

ClamAV on sunni scans every message Stalwart takes in or sends (`hosts/sunni/clamav.nix`, admin/nixlab#967). It scans at receipt, not mail that is already in a mailbox.

## What happens to a hit

| Mail | Result |
| --- | --- |
| incoming (from the internet or through the backup MX) | accepted, tag `virus`, filed into Junk |
| outgoing, from a mail program | refused while sending: `550 5.7.1 Not sent, virus found: <name>` |
| outgoing, from the webmail | refused the same way; the message stays in Drafts |

Incoming mail is never refused or deleted, so a false positive can be fetched back from Junk. The verdict is in the header `X-Virus-Status` (`Clean` or `Infected (<name>)`); one the sender wrote is replaced. Mail we send carries no header of the scanner.

Junk and the tag come from the global script `homelab-sort`, so they need the one step of [Set up mail sorting for an account](mail-filters.md). An account without it gets the header only. Your own rules above the `include` run first.

## When the scanner is down

Mail keeps flowing, unscanned and without the header. Nothing is scanned later. While clamd reloads its signatures (some seconds, about once a day) a message waits instead, up to two minutes.

## Parts

- `clamav-daemon` holds the signatures in memory, about 1 GB of sunni's 4 GB, limited to 2 GiB. If memory runs out it goes before Stalwart.
- `clamav-milter` sits between Stalwart and the daemon, on `127.0.0.1:7357`.
- `clamav-freshclam` fetches new signatures every night after 02:20.
- `mail-virus-scan` writes the metrics every 5 minutes; it sends clamd the EICAR test file.

## Alerts and metrics

- `MailVirusScannerDown`: for 15 minutes clamd has not found the test file or the milter has not answered. `systemctl status clamav-daemon clamav-milter`, then `journalctl -u clamav-daemon -u clamav-milter`.
- `MailVirusSignaturesOld`: the signatures are over 3 days old. `journalctl -u clamav-freshclam`; fetch by hand with `systemctl start clamav-freshclam`.
- Dashboard Mail / Stalwart, section Virus scan: state, age of the signatures, hits of the last 24 hours, memory. Which mail was hit: `journalctl -u clamav-milter | grep 'infected by'` (sender, recipient, subject).

## Check

`just test-vm stalwart-sieve` sends the EICAR test file in every direction and stops the scanner. For a real check, send the EICAR file from an outside mailbox that lets it out: it has to arrive in Junk with the tag `virus`.

Next: [Connect a mail client over IMAP and SMTP](mail-clients.md).
