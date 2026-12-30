# Mail bis zu einem Datum zurückstellen

Eine Nachricht lässt sich bis zu einem Datum und einer Uhrzeit beiseitelegen und kommt dann ungelesen in den Posteingang zurück (admin/nixlab#1287). Der Ordner heißt `Wiedervorlage`, einer je Konto. Ein Job auf sunni schaut jede Minute hinein. Nichts davon hängt vom Mailprogramm ab: Das Plugin für Bulwark macht es bequem, jedes andere Programm kann eine Nachricht in einen Ordner mit einem Datum als Namen legen.

## So wird eine Nachricht zurückgestellt

Zwei Wege, eine Nachricht darf beide nutzen:

| Weg | Was du tust | Kommt zurück |
| --- | --- | --- |
| **Datumsordner** (jedes Mailprogramm) | Die Nachricht in `Wiedervorlage/2026-12-20` verschieben. Den Ordner vorher anlegen; der Name ist das Datum als `JJJJ-MM-TT` | an diesem Datum um 08:00 Uhr deutscher Zeit |
| **Schlagwort** (das Bulwark-Plugin `snooze`) | Das Plugin verschiebt die Nachricht nach `Wiedervorlage` und gibt ihr ein Schlagwort mit der Zeit | zu der gewählten Zeit, auf die Minute |

Das Schlagwort ist `snooze-` und die Zeit in UTC, klein geschrieben: `snooze-20261220t0900` ist der 20. Dezember 2026, 09:00 UTC (10:00 Uhr in Berlin). Server dürfen die Schreibweise ändern, deshalb ignoriert der Job sie. Davor steht kein `$`: Dieser Namensraum gehört der IANA. Das Plugin ist `admin/bulwark-snooze`; es ist in `hosts/sunni/webmail.nix` in Bulwark auf sunni eingebaut (siehe die Seite zu den Webmail-Plugins). Ohne es bleiben Datumsordner oder ein von Hand gesetztes Schlagwort.

Eine Nachricht in `Wiedervorlage` ohne Schlagwort und außerhalb eines Datumsordners bleibt liegen und wird gezählt (`unscheduled_messages`). Trägt eine Nachricht mehrere solcher Schlagwörter, kommt sie beim spätesten zurück.

## Was der Job tut

Jede Minute, für jedes Konto (`hosts/sunni/mail-snooze.nix`, Dienst `mail-snooze`, Timer `mail-snooze.timer`):

1. Er legt `Wiedervorlage` an, wenn das Konto keinen hat.
2. Jede fällige Nachricht wandert in den Posteingang. Sie ist wieder ungelesen, das Schlagwort ist weg; andere Markierungen und Tags bleiben. Liegt sie noch in einem anderen Ordner, bleibt sie dort auch.
3. Der leere Datumsordner eines vergangenen Tages wird entfernt. Das Entfernen nimmt nie Nachrichten mit: Ein Ordner, in den inzwischen etwas gelegt wurde, bleibt.

Nachrichten in anderen Unterordnern von `Wiedervorlage` fasst er nicht an. Sonst im Postfach auch nichts: Die Zustellregeln aus `stalwart-sieve-scripts.nix` sortieren in den Posteingang und nach `Archive`, und `mail-archive-sort` liest nur `Archive`.

Konten, Ordnername, Zeitzone, Stunde der Datumsordner und das Aufräumen stehen in `hosts/sunni/mail-snooze.nix`. Jedes Konto meldet sich mit seinem App-Passwort aus `hosts/sunni/mail-resort.yaml` an, nur von Loopback. `just mail-resort-passwords` legt neue an und entfernt die alten; danach die Datei gleich committen und sunni deployen, denn bis dahin können sich dieser Dienst und die Archiv-Sortierung nicht anmelden.

## Von Hand

Auf sunni, als root. Der Bericht steht im Journal und nennt nur Ordner und Anzahlen, nie Nachrichteninhalt.

```bash
systemctl start mail-snooze-run@dryrun
journalctl -u mail-snooze-run@dryrun -o cat --since -1min
```

- `dryrun` zeigt, was jetzt zurückkäme, und ändert nichts.
- `systemctl start mail-snooze` ist ein echter Lauf sofort.

### Einen fehlerhaften Lauf rückgängig machen

Jeder Lauf, der Mail zurückholt, schreibt sein eigenes Log, `/var/lib/mail-snooze/snooze-JJJJMMTTTHHMMSSZ.jsonl` (Konto, Nachrichten-Id, Ordner, Schlagwörter); ein Lauf ohne Verschiebung schreibt keins. Ein Revert betrifft genau eine solche Datei, und nur 14 Tage lang: ältere Logs werden entfernt (systemd-tmpfiles), die Zähler in `state.json` bleiben.

1. **Zuerst den Timer anhalten:** `systemctl stop mail-snooze.timer`. Ein Revert legt die Mail mit ihrem Fälligkeits-Schlagwort zurück in `Wiedervorlage`, und diese Zeit liegt in der Vergangenheit: Bei laufendem Timer holt der nächste Lauf (eine Minute später) sie wieder in den Posteingang.
2. `systemctl start mail-snooze-run@revert-snooze-20261220T100000Z.jsonl`, dann den Bericht im Journal lesen.
3. Die Ursache beheben. Erst dann `systemctl start mail-snooze.timer`.

Der Revert legt die Nachricht dorthin zurück, wo sie war, und gibt ihr Schlagwörter und den ungelesenen Zustand wieder. Eine Nachricht, die nicht mehr dort liegt, wohin der Lauf sie gelegt hat (du hast sie inzwischen einsortiert, archiviert oder gelöscht), **lässt er in Ruhe** und führt sie als übersprungen auf. Ordner, die der Job angelegt hat, bleiben.

## Überwachung

- Metriken `nixlab_mail_snooze_*` (`waiting_messages`, `unscheduled_messages`, `returned_total`, `errors_total`, `last_success_timestamp_seconds`), Dashboard Mail / Stalwart, Zeile „Snooze“.
- `MailSnoozeErrors`: Der Job scheitert 10 Minuten lang immer wieder für ein Konto, oder der Server lehnt immer wieder eine Verschiebung ab. Ein einzelner fehlgeschlagener Lauf (Stalwart startet beim Deploy neu) alarmiert nicht.
- `MailSnoozeStalled`: Seit 10 Minuten kein Lauf, in dem jedes Konto klappte. Zurückgestellte Mail kommt in dieser Zeit zu spät.

Ein Lauf, in dem ein Konto scheiterte, endet für systemd trotzdem gut (die Metriken müssen ankommen); eine kaputte Konfiguration oder ein nicht beschreibbares Zustandsverzeichnis lässt die Einheit fehlschlagen (`UnitFailed`).

## Prüfen

Leg eine Nachricht in `Wiedervorlage/<heute>`, wenn die Stunde vorbei ist (oder gib ihr von Hand ein Schlagwort von vor einer Minute), und sieh zu, wie sie innerhalb einer Minute ungelesen im Posteingang ankommt. Code, Vertrag und Tests stehen in [admin/jmap-core](https://github.com/admin/jmap-core) (`cmd/jmap-snooze`, MIT); die Tests laufen gegen einen JMAP-Server im Speicher, nicht gegen Stalwart.

Weiter mit: [Webmail-Plugins (Bulwark)](webmail-plugins.md).
