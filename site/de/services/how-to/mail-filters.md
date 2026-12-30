# Mail-Sortierung für ein Konto einrichten

Stalwart auf sunni sortiert und markiert eingehende Mail mit Sieve (admin/nixlab#1124). Die Regeln sind ein globales Skript, `homelab-sort`, aus `hosts/sunni/stalwart-sieve-scripts.nix`; jedes Konto schaltet es einmal ein, indem es dieses Skript in sein eigenes Filterskript einbindet. Änderungen an den Regeln laufen über Nix, nie über das Konto.

## Was die Regeln tun

Neue Mail landet zuerst im Posteingang, du siehst also alles (Entscheidung 24b, admin/nixlab#1132). Bei der Zustellung werden nur die Tags gesetzt und Berichte abgelegt. **Archivieren sortiert:** Was du archivierst (Archivieren-Knopf in Bulwark, Wischen in Apple Mail, jeder Client), prüft der Archiv-Dienst auf sunni innerhalb einer Minute mit allen Regeln unten; Mail, auf die eine Regel passt, wandert in ihren Ordner, der Rest bleibt in `Archive`. Stalwart kann Sieve beim Verschieben nicht ausführen, deshalb spielt `mail-archive-sort` (`hosts/sunni/mail-resort.nix`, seit admin/nixlab#1292 das Go-Werkzeug `jmap-archive-sort`) die Regeln mit Stalwarts eigenem Interpreter nach. Seine Logs (`/var/lib/mail-archive-sort`, eines pro Lauf, der etwas verschoben hat) werden nach 14 Tagen entfernt, ein Revert der Archiv-Sortierung geht also nur 14 Tage lang.

| Mail | Ergebnis | Wann |
| --- | --- | --- |
| mit Virus ([Virenprüfung](mail-virus-scan.md)) | Tag `virus`, Junk-Ordner, keine weitere Regel | Zustellung |
| ohne TLS empfangen | Tag `ohne-tls` | Zustellung |
| mit TLS 1.2 empfangen | Tag `tls12` | Zustellung |
| über IPv6 empfangen | Tag `ipv6` | Zustellung |
| an eine Adresse für DMARC-/TLS-RPT-Berichte (`dns.reports`, `reportsAddress` in `lib/mail.nix`) | Ordner `Reports` | Zustellung |
| GitHub- oder Codeberg-Benachrichtigung | Ordner `Inbox/GitHub/<owner>/<repo>` (aus `List-ID`) | Archivieren |
| Diskussionsliste (mit `List-Post`) | Ordner `Inbox/Mailing lists/<Listenadresse>` | Archivieren |
| an `<user>+<detail>@…` | Ordner `Inbox/<Detail>` (oder unter einer Kategorie), nur wenn es ihn gibt | Archivieren |
| von einem bekannten Dienst | Ordner `Inbox/<Kategorie>/<Dienst>` | Archivieren |
| Newsletter (`List-Id` ohne `List-Post`) | Ordner `Inbox/Newsletter` | Archivieren |
| GitHub- oder Codeberg-Benachrichtigung über deine eigene Aktion (`X-GitHub-Sender` / `X-Forgejo-Sender` ist dein Login, nicht GitHub-CI-Ergebnisse) | gelesen, sofort Ordner `Inbox/<Forge>/<owner>/<repo>` (ohne `List-ID`: `Archive`, dann einsortiert) | Zustellung |

Dienste, Kategorien und was schon bei der Zustellung sortiert, stehen in `hosts/sunni/mail-service-folders.nix`: Ein Dienst ist eine Zeile mit seinen Absender-Domains; `ownActivity` die Forge-Logins, die als deine gelten (Sieve-Muster: `*[bot]` nimmt jeden GitHub-Bot wie CodeRabbit dazu, dessen Mails dann wie deine eigenen gelesen einsortiert werden, CI-Ergebnisse ausgenommen); `atDelivery` nennt die Regelgruppen (oder einzelne Dienste wie `"DHL"`), die schon bei der Zustellung statt beim Archivieren sortieren.

Die Tags kommen aus dem Header `X-Homelab-Transport`, den ein Systemskript für jede über SMTP empfangene Nachricht schreibt (`tls=…; ip=…`, dazu `via=aldrin` für Mail über das Backup-MX; dann beschreiben die Werte den Abschnitt von aldrin). Mail, die unsere eigenen Clients verschicken, bekommt keinen Header und keinen Tag.

## Einmal je Konto, in Bulwark

1. Die Tags `virus`, `ohne-tls`, `tls12` und `ipv6` anlegen (wie für die Flaggenfarben, #1094).
2. Die Filter-Einstellungen öffnen und in den Raw-Sieve-Editor wechseln.
3. Unter der Zeile `# --- External rules (managed outside Bulwark) ---` (fehlt sie, anlegen) eintragen:

   ```sieve
   require ["include"];
   include :global "homelab-sort";
   ```

4. Prüfen und speichern. Bulwarks grafische Regeln bleiben, wie sie sind; den Abschnitt unter der Markierung behält der Editor beim Speichern.

Konten: `admin@homelab.example`, `ops@homelab.example`, `mail@personal.example`, `mail@family.example`. Reine Sendekonten empfangen nichts und brauchen nichts.

## Einen fehlerhaften Lauf der Archiv-Sortierung rückgängig machen

Ein Lauf, der etwas verschoben hat, schreibt sein eigenes Log, `/var/lib/mail-archive-sort/archive-sort-JJJJMMTTTHHMMSSZ.jsonl` (Zeit in UTC). Ein Revert betrifft genau eine solche Datei. Auf sunni:

1. **Zuerst Timer und Push-Auslöser anhalten:** `systemctl stop mail-archive-sort.timer mail-archive-sort-listen.path`. Ein Revert legt die Mail zurück in `Archive`; läuft eines von beiden weiter, sortiert der nächste Lauf sie wieder ein.
2. `systemctl start mail-archive-sort-run@revert-archive-sort-20261220T100000Z.jsonl`, dann den Bericht lesen: `journalctl -u 'mail-archive-sort-run@*' -o cat --since -5min`.
3. Die Ursache beheben. Erst dann `systemctl start mail-archive-sort.timer mail-archive-sort-listen.path`.

Eine Nachricht, die nicht mehr dort liegt, wohin der Lauf sie gelegt hat, **lässt der Revert in Ruhe** und führt sie als übersprungen auf.

## Alarme der Archiv-Sortierung

- `MailArchiveSortErrors`: Der Server lehnt 10 Minuten lang immer wieder Verschiebungen eines Kontos ab. Ein einzelner fehlgeschlagener Lauf alarmiert nicht.
- `MailArchiveSortStalled`: Seit 10 Minuten kein Lauf, in dem jedes Konto klappte: Der Timer steht (auch während eines langen Reverts) oder ein Konto scheitert immer wieder. Das Konto steht im Journal: `journalctl -u mail-archive-sort`.
- `MailArchiveSortReplayErrors`: Nachrichten, auf die sich die Regeln nicht anwenden ließen; sie bleiben in `Archive`.
- `MailArchiveSortListenerDown`: Der Push-Auslöser hat keine Verbindung; der Timer sortiert weiter jede Minute.

## Prüfen

Eine Mail von außen schicken und ihre Header ansehen: `X-Homelab-Transport: tls=TLSv1.3; ip=…`. Stalwarts Log zeigt das Sieve-Ergebnis (`journalctl -u stalwart` auf sunni). Der VM-Test `just test-vm stalwart-sieve` führt dieselben Skripte aus.

Weiter mit: [Mail-Client per IMAP und SMTP verbinden](mail-clients.md).
