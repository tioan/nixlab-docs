# Mail-Client per JMAP verbinden

Stalwart auf sunni spricht JMAP neben IMAP und SMTP. Diese Seite sagt, wo der JMAP-Server liegt, wie ein Client ihn findet, wie er sich anmeldet und was für eine neue App zu ändern ist. Die Fakten stammen aus der Einrichtung der iOS-App Plume (admin/nixlab#1189, admin/nixlab#1195). Die IMAP- und SMTP-Einstellungen stehen in [Mail-Client per IMAP und SMTP verbinden](mail-clients.md).

## Server

JMAP liegt unter `https://mail.homelab.example` (`services.stalwart.url`, `hosts/sunni/stalwart-web.nix`). Es liegt nicht unter `sunni.homelab.example`: nginx lehnt dort unbekannte SNI auf Port 443 ab (admin/nixlab#234), ein Client mit diesem Hostnamen meldet also einen TLS-Fehler. `/.well-known/jmap` leitet auf `/jmap/session` um.

## Automatische Erkennung

Jede Mail-Domain veröffentlicht einen SRV-Eintrag (RFC 8620, Abschnitt 2.2; `hosts/sunni/mail-dns.nix`, admin/nixlab#1189):

```text
_jmap._tcp.<domain>  SRV  0 1 443 mail.homelab.example.
```

Ein Client mit SRV-Abfrage findet den Server allein aus der Mail-Adresse. Plume nicht (Bericht an den Entwickler offen, admin/nixlab#1195): dort den Server `https://mail.homelab.example` von Hand eintragen.

## Anmeldung

Seit der Umstellung auf Pocket ID (admin/nixlab#1945) laufen OAuth-Anmeldungen über `https://auth.homelab.example`; Stalwarts eigenes OAuth nimmt das Hauptpasswort des Kontos nicht mehr an. Das Webmail meldet sich dort an und landet in `mail@family.example`, das die anderen Postfächer als freigegebene Ordner sieht. Eine native App braucht einen Client in Pocket ID (`terraform/pocket-id/`) und muss einen externen Anbieter unterstützen; ob Plume das kann, ist nicht getestet. App-Passwörter (`just mail-app-password`) bleiben für IMAP und SMTP. Auch für JMAP mit Basic-Auth funktionieren sie: `mail-resort` nutzt sie so über Loopback (`http://127.0.0.1:8080`, geprüft 2026-12-13); über `https://mail.homelab.example` ist das nicht geprüft.

## OAuth-Client je App

Eine native App meldet sich mit fester Client-ID an. Stalwart akzeptiert nur ihm bekannte IDs, deshalb braucht jede App einen eigenen `OAuthClient` in der Provision (`provision.objects.OAuthClient`, abgeglichen):

| App | Eintrag | Datei |
| --- | --- | --- |
| Bulwark (Webmail) | `bulwark` | `hosts/sunni/webmail.nix` |
| Plume (iOS) | `plume`, Client-ID `dev.kler.plume` | `hosts/sunni/stalwart-web.nix` (admin/nixlab#1197) |

Client-ID, Redirect-URI und Scopes einer neuen App findest du so: die Anmeldung der App einmal starten und die `/login`-Anfrage im nginx-Access-Log auf sunni lesen. Nur diese drei Felder übernehmen. Nie `state`, `code` oder PKCE-Werte kopieren; sie sind Geheimnisse dieser einen Anmeldung.

## Absender-Identitäten

Beim ersten `Identity/get` legt Stalwart je Adresse des Kontos eine JMAP-Identität an (`crates/jmap/src/identity/get.rs` in Stalwart). Der Identitätsname ist die Beschreibung des Kontos. Unsere Konten haben keine, der gespeicherte Name ist also leer; Bulwark zeigt an seiner Stelle die Adresse.

Den Namen einer Adresse änderst du im Webmail: Settings → Account → Email addresses → Edit address.

Weiter mit: [Mail bis zu einem Datum zurückstellen](mail-snooze.md).
