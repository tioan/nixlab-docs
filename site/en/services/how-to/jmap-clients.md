# Connect a mail client over JMAP

Stalwart on sunni speaks JMAP next to IMAP and SMTP. This page says where the JMAP server is, how a client finds it, how it signs in, and what to change for a new app. The facts come from setting up the iOS app Plume (admin/nixlab#1189, admin/nixlab#1195). IMAP and SMTP settings are in [Connect a mail client over IMAP and SMTP](mail-clients.md).

## Server

JMAP lives at `https://mail.homelab.example` (`services.stalwart.url`, `hosts/sunni/stalwart-web.nix`). It does not live at `sunni.homelab.example`: nginx there rejects unknown SNI on port 443 (admin/nixlab#234), so a client given that host name reports a TLS error. `/.well-known/jmap` redirects to `/jmap/session`.

## Autodiscovery

Every mail domain publishes an SRV record (RFC 8620, section 2.2; `hosts/sunni/mail-dns.nix`, admin/nixlab#1189):

```text
_jmap._tcp.<domain>  SRV  0 1 443 mail.homelab.example.
```

A client that looks up SRV finds the server from the mail address alone. Plume does not (report to its developer pending, admin/nixlab#1195): enter the server `https://mail.homelab.example` by hand there.

## Sign-in

Since the switch to Pocket ID (admin/nixlab#1945), OAuth sign-ins go to `https://auth.homelab.example`; Stalwart's own OAuth no longer takes the account's main password. The webmail signs in there and lands in `mail@family.example`, which sees the other mailboxes as shared folders. A native app needs a client in Pocket ID (`terraform/pocket-id/`) and support for an external provider; whether Plume can do that is not tested. App passwords (`just mail-app-password`) stay for IMAP and SMTP. They also work for JMAP with Basic auth: `mail-resort` uses them that way on loopback (`http://127.0.0.1:8080`, checked 2026-12-13); through `https://mail.homelab.example` this is not checked.

## OAuth client per app

A native app signs in under a fixed client id. Stalwart only accepts ids it knows, so each app needs an `OAuthClient` in the provision (`provision.objects.OAuthClient`, reconciled):

| App | Entry | File |
| --- | --- | --- |
| Bulwark (webmail) | `bulwark` | `hosts/sunni/webmail.nix` |
| Plume (iOS) | `plume`, client id `dev.kler.plume` | `hosts/sunni/stalwart-web.nix` (admin/nixlab#1197) |

To find client id, redirect URI and scopes of a new app, start its sign-in once and read the `/login` request in sunni's nginx access log. Copy only those three fields. Never copy `state`, `code` or PKCE values; they are secrets for that one sign-in.

## Sender identities

On the first `Identity/get`, Stalwart creates one JMAP identity per address of the account (`crates/jmap/src/identity/get.rs` in Stalwart). The identity name is the account's description. Our accounts have none, so the stored name is empty; Bulwark shows the address in its place.

To change the name of one address, use the webmail: Settings → Account → Email addresses → Edit address.

Next: [Snooze mail until a date](mail-snooze.md).
