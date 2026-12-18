# Connect a mail client over IMAP and SMTP

Stalwart on sunni serves IMAP and SMTP submission to mail programs. This page gives the server settings, says how a device gets its own app password, and lists what to check after the setup. Apps that speak JMAP instead use other settings: see [Connect a mail client over JMAP](jmap-clients.md).

## Settings

The settings are the same for every mailbox:

| | Server | Port | Security | User |
| --- | --- | --- | --- | --- |
| Incoming (IMAP) | `sunni.homelab.example` | 993 | SSL/TLS | the address |
| Outgoing (SMTP) | `sunni.homelab.example` | 465 | SSL/TLS | the address |

Every mail domain publishes SRV records for these two services (`hosts/sunni/mail-dns.nix`), so clients that look them up need only the address.

## App password per device

Each device gets its own app password. The main password stays in 1Password and goes into no client; this also limits the damage of a lost device to one revocable secret. From the workstation, with the mailbox's 1Password item tagged `stalwart` in place (see `just mail-password`):

```bash
just mail-app-password admin@homelab.example iPhone
```

Stalwart generates the secret. The recipe stores it straight in a new 1Password login `<address> – <device>` (vault Private, tag `stalwart-app`) and never prints it.

- `just mail-app-passwords <address>` lists a mailbox's app passwords, without the secrets.
- `just mail-app-password-revoke <address> <device or id>` revokes one and archives its 1Password item. Use it for a lost device or an old Mac.
- Stalwart's web UI (mesh only) shows them too.

## Set up a device

- Mac: System Settings → Internet Accounts → Add Account → Add Other Account… → Mail account. If Mail picks other settings, turn off "Automatically manage connection settings" in Mail → Settings → Accounts and enter the values above by hand.
- iPhone: Settings → Apps → Mail → Mail Accounts → Add Account → Other → Add Mail Account, type IMAP, the values above.

## Check

Send and receive from each device. A reply must show the right sender address. Sent, Drafts and Trash must land in the server's folders, not in "On My Mac" or "On My iPhone".

Next: [Connect a mail client over JMAP](jmap-clients.md).
