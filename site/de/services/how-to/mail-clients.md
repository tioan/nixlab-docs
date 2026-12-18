# Mail-Client per IMAP und SMTP verbinden

Stalwart auf sunni bietet Mail-Programmen IMAP und SMTP-Submission an. Diese Seite nennt die Servereinstellungen, sagt, wie ein Gerät ein eigenes App-Passwort bekommt, und listet, was nach der Einrichtung zu prüfen ist. Apps, die JMAP statt IMAP sprechen, brauchen andere Einstellungen: siehe [Mail-Client per JMAP verbinden](jmap-clients.md).

## Einstellungen

Die Einstellungen sind für jedes Postfach gleich:

| | Server | Port | Sicherheit | Benutzer |
| --- | --- | --- | --- | --- |
| Eingang (IMAP) | `sunni.homelab.example` | 993 | SSL/TLS | die Adresse |
| Ausgang (SMTP) | `sunni.homelab.example` | 465 | SSL/TLS | die Adresse |

Jede Mail-Domain veröffentlicht SRV-Records für diese beiden Dienste (`hosts/sunni/mail-dns.nix`). Clients, die sie abfragen, brauchen nur die Adresse.

## App-Passwort pro Gerät

Jedes Gerät bekommt ein eigenes App-Passwort. Das Hauptpasswort bleibt in 1Password und kommt in keinen Client; so trifft der Verlust eines Geräts nur ein Geheimnis, das sich widerrufen lässt. Vom Arbeitsplatz aus, wenn der 1Password-Eintrag des Postfachs mit dem Tag `stalwart` vorhanden ist (siehe `just mail-password`):

```bash
just mail-app-password admin@homelab.example iPhone
```

Stalwart erzeugt das Geheimnis. Das Rezept legt es direkt in einem neuen 1Password-Login `<Adresse> – <Gerät>` ab (Tresor Private, Tag `stalwart-app`) und gibt es nie aus.

- `just mail-app-passwords <Adresse>` listet die App-Passwörter eines Postfachs, ohne die Geheimnisse.
- `just mail-app-password-revoke <Adresse> <Gerät oder ID>` widerruft eines und archiviert seinen 1Password-Eintrag. Das gilt für ein verlorenes Gerät oder einen alten Mac.
- Stalwarts Weboberfläche (nur im Mesh) zeigt sie ebenfalls.

## Gerät einrichten

- Mac: Systemeinstellungen → Internetaccounts → Account hinzufügen → Weiteren Account hinzufügen… → Mail-Account. Wählt Mail andere Einstellungen, in Mail → Einstellungen → Accounts „Verbindungseinstellungen automatisch verwalten“ ausschalten und die Werte oben von Hand eintragen.
- iPhone: Einstellungen → Apps → Mail → Mail-Accounts → Account hinzufügen → Andere → Mail-Account hinzufügen, Typ IMAP, die Werte oben.

## Prüfen

Von jedem Gerät senden und empfangen. Eine Antwort muss die richtige Absenderadresse zeigen. Gesendet, Entwürfe und Papierkorb müssen in den Ordnern des Servers landen, nicht unter „Auf meinem Mac“ oder „Auf meinem iPhone“.

Weiter mit: [Mail-Client per JMAP verbinden](jmap-clients.md).
