# Virenprüfung der Mail

ClamAV auf sunni prüft jede Nachricht, die Stalwart annimmt oder verschickt (`hosts/sunni/clamav.nix`, admin/nixlab#967). Geprüft wird bei der Annahme, nicht das, was schon in einem Postfach liegt.

## Was mit einem Fund passiert

| Mail | Ergebnis |
| --- | --- |
| eingehend (aus dem Internet oder über das Backup-MX) | angenommen, Tag `virus`, im Junk-Ordner |
| ausgehend, aus einem Mailprogramm | beim Senden abgelehnt: `550 5.7.1 Not sent, virus found: <Name>` |
| ausgehend, aus dem Webmail | genauso abgelehnt; die Nachricht bleibt in den Entwürfen |

Eingehende Mail wird nie abgelehnt oder gelöscht, ein Fehlalarm lässt sich also aus dem Junk-Ordner zurückholen. Das Ergebnis steht im Header `X-Virus-Status` (`Clean` oder `Infected (<Name>)`); einen vom Absender mitgebrachten ersetzt die Prüfung. Mail, die wir verschicken, trägt keinen Header des Scanners.

Junk-Ordner und Tag kommen aus dem globalen Skript `homelab-sort`, dafür braucht es den einen Schritt aus [Mail-Sortierung für ein Konto einrichten](mail-filters.md). Ein Konto ohne ihn bekommt nur den Header. Eigene Regeln über dem `include` laufen zuerst.

## Wenn der Scanner ausfällt

Mail läuft weiter, ungeprüft und ohne den Header. Nachgeholt wird die Prüfung nicht. Während clamd seine Signaturen neu lädt (einige Sekunden, etwa einmal am Tag), wartet eine Nachricht stattdessen, höchstens zwei Minuten.

## Bestandteile

- `clamav-daemon` hält die Signaturen im Speicher, etwa 1 GB von sunnis 4 GB, begrenzt auf 2 GiB. Wird der Speicher knapp, trifft es ihn vor Stalwart.
- `clamav-milter` sitzt zwischen Stalwart und dem Daemon, auf `127.0.0.1:7357`.
- `clamav-freshclam` holt jede Nacht nach 02:20 neue Signaturen.
- `mail-virus-scan` schreibt alle 5 Minuten die Metriken; dafür schickt er clamd die EICAR-Testdatei.

## Alarme und Metriken

- `MailVirusScannerDown`: Seit 15 Minuten findet clamd die Testdatei nicht oder der Milter antwortet nicht. `systemctl status clamav-daemon clamav-milter`, dann `journalctl -u clamav-daemon -u clamav-milter`.
- `MailVirusSignaturesOld`: Die Signaturen sind über 3 Tage alt. `journalctl -u clamav-freshclam`; von Hand holen mit `systemctl start clamav-freshclam`.
- Dashboard Mail / Stalwart, Abschnitt Virus scan: Zustand, Alter der Signaturen, Funde der letzten 24 Stunden, Speicher. Welche Mail es war: `journalctl -u clamav-milter | grep 'infected by'` (Absender, Empfänger, Betreff).

## Prüfen

`just test-vm stalwart-sieve` schickt die EICAR-Testdatei in jede Richtung und hält den Scanner an. Für eine echte Prüfung die EICAR-Datei aus einem fremden Postfach schicken, das sie herauslässt: Sie muss mit dem Tag `virus` im Junk-Ordner ankommen.

Weiter mit: [Mail-Client per IMAP und SMTP verbinden](mail-clients.md).
