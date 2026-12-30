# Mailarchiv

[Mail-Archiver](https://github.com/s1t5/mail-archiver) auf ursalia hält eine durchsuchbare Kopie der empfangenden Postfächer auf sunni bereit, unter `https://mail-archiver.homelab.example`, nur im Mesh, Login über Pocket ID (admin/nixlab#879). Diese Seite beschreibt die Ersteinrichtung, das Finden und Zurückholen von Mail, die Wiederherstellung des Archivs selbst und Updates.

## Was es aufhebt { #scope }

- Jede Mail aus jedem Ordner außer `Junk Mail` und `Drafts`, für immer. Der Papierkorb (`Deleted Items`) wird mitarchiviert.
- `Shared Folders` bleibt außen vor: Die anderen Postfächer sind für `mail@family.example` freigegeben (`hosts/sunni/mail-shares.nix`) und werden über ihre eigenen Konten archiviert.
- Auf dem Server gelöschte Mail bleibt im Archiv. Das Archiv löscht nichts auf dem Server, und seine eigenen Löschknöpfe sind gesperrt.
- Neue Mail kommt alle 5 Minuten. Einmal am Tag geht ein voller Abgleich alles durch; nur er erfasst Mail, die aus dem Junk-Ordner geholt wurde.
- Jede Mail ist doppelt da: zerlegt in PostgreSQL (Suche, Ansicht, Anhänge) und als Originalnachricht in `/var/lib/mail-archiver/raw-messages`.
- Ein Eintrag je Mail und Postfach: Eine verschobene Mail wechselt im Archiv den Ordner, eine Kopie in einem zweiten Ordner fügt nichts hinzu.

Alles zum Dienst steht in `hosts/ursalia/mail-archiver.nix`; nur die Konten werden in der Weboberfläche eingetragen.

## Ersteinrichtung { #setup }

Auf dem Admin-Rechner, in dieser Reihenfolge:

1. `just pocketid-apply` legt den Login-Client und die Gruppe `mail_archiver_users` an.
2. `just mail-archiver-secrets`, nur einmal. Danach liegt der Schlüssel in der Zwischenablage: in 1Password speichern. Ohne ihn sind die App-Passwörter in der Datenbank unlesbar.
3. `just mail-archiver-oidc-secret` kopiert das Client-Secret nach sops.
4. In der Admin-Oberfläche von Pocket ID `calla@homelab.example` in die Gruppe `mail_archiver_users` aufnehmen. Alle anderen in der Gruppe warten nach dem ersten Login auf die Freigabe des Admins und sehen nur die Postfächer, die ihnen zugeteilt sind.
5. `just netbird-apply` veröffentlicht den Namen im Mesh, `just desec-apply` erlaubt sein Zertifikat, `just dns-push` schreibt seinen CAA-Record.
6. Beide sops-Dateien committen und mergen, dann `just deploy ursalia`, `just deploy sunni` und `just deploy grammi` (Alarme und Dashboard).
7. `https://mail-archiver.homelab.example` öffnen und als `calla@homelab.example` anmelden. Dieses Konto wird der Admin.

### Postfächer eintragen { #accounts }

Vier Postfächer: `admin@homelab.example`, `ops@homelab.example`, `mail@personal.example` und `mail@family.example`. Für jedes:

1. Ein App-Passwort anlegen. Es landet in 1Password als `<Adresse> – Mail-Archiver` und wird nicht angezeigt:

    ```bash
    just mail-app-password admin@homelab.example Mail-Archiver
    ```

2. Im Archiv: „E-Mail Konten“ → „Account hinzufügen“, mit diesen Werten:

    | Feld | Wert |
    | --- | --- |
    | E-Mail Adresse, Benutzername | die eigene Adresse des Postfachs, kein Alias |
    | Anbieter | IMAP |
    | IMAP Server | `sunni.homelab.example` |
    | IMAP Port | `993` |
    | Passwort | das App-Passwort |
    | SSL oder STARTTLS nutzen | an |
    | Account Aktiviert | vorerst aus |
    | Lösche nach Tagen | **leer**: Eine Zahl löscht Mail auf dem Server |
    | Lokale Aufbewahrungstage | **leer**: Eine Zahl löscht Mail im Archiv |

3. Das Konto bearbeiten und „Verfügbare Ordner laden“ wählen. Ordner, deren Name auf `Junk Mail` oder `Drafts` endet, bleiben überall außen vor. Hat das Postfach einen Junk- oder Entwurfsordner mit anderem Namen (`Spam`, `Entwürfe`), gehört er unter „ausgeschlossene Ordner“.
4. Das Konto aktivieren und speichern. Der erste Abgleich holt alles und kann Stunden laufen.

Am nächsten Tag sollte das Dashboard Mail / Mail archive für jedes Postfach einen vollen Abgleich zeigen, keine Mail ohne Original und keine fehlende.

## Eine Mail finden und herunterladen { #find }

„Archiv“ im Menü durchsucht alle Postfächer; `subject:`, `from:`, `to:` und Anführungszeichen grenzen ein. „Export als EML“ auf der Seite der Mail lädt das Original herunter, Byte für Byte. Für mehrere Mails den „Auswahlmodus“ und „Ausgewählte exportieren“ nehmen.

Steht auf der Seite „Original fehlt“, ist der Export nur eine Rekonstruktion.

## Mail in ein Postfach zurückholen { #restore-mail }

- **Eine Mail:** öffnen, „in Postfach kopieren“, Konto und Ordner wählen, „E-Mail kopieren“.
- **Mehrere:** in der Liste „Auswahlmodus“, auswählen, „Auswahl kopieren“. „Ordnerstruktur beibehalten“ legt sie in Unterordner mit den Namen der ursprünglichen, unterhalb des gewählten Ordners.

Das Archiv legt das gespeicherte Original mit seinem alten Datum zurück. Markierungen und Tags sind weg, und jede Mail gilt als gelesen. Nur eine Mail ohne Original wird aus der Datenbank nachgebaut und weicht von der einst eingegangenen ab.

## Das Archiv nach Datenverlust wiederherstellen { #restore }

Der Dump der Datenbank und die Originale müssen aus **demselben** restic-Snapshot stammen. Die Dateien heißen nach den IDs der Datenbank, und eine ältere Datenbank vergibt dieselben IDs noch einmal.

Alles läuft auf ursalia, als root. Die PostgreSQL-Rollen hat NixOS schon angelegt, auch auf einem neuen Host. Währenddessen nicht deployen, das würde den Container starten.

1. Das Archiv, seinen Dump und seine Metriken anhalten:

    ```bash
    systemctl stop mail-archiver-db-dump.timer state-metrics-mail-archiver.timer
    systemctl stop podman-mail-archiver.service
    ```

2. Den Snapshot wählen. Der erste Befehl zeigt den neuesten verifizierten, der zweite alle; die mit dem Tag `unverified` auslassen:

    ```bash
    grep -rh '^nixlab_backup_verified_snapshot_info' /var/lib/prometheus-node-exporter-text-files
    restic-aldrin snapshots
    ```

3. Dump und Originale holen, hier aus dem Snapshot `1a2b3c4d`:

    ```bash
    restic-aldrin restore 1a2b3c4d --target /root/restore \
      --include /snapshots/restic-ursalia-root/var/backup/postgresql/mailarchiver.sql.zst \
      --include /snapshots/restic-ursalia-root/var/lib/mail-archiver
    ```

4. Die Datenbank ersetzen. Der Dump legt sie selbst an, deshalb muss die vorhandene zuerst weg, auch wenn sie leer ist:

    ```bash
    runuser -u postgres -- dropdb --if-exists --force mailarchiver
    zstd -dc /root/restore/snapshots/restic-ursalia-root/var/backup/postgresql/mailarchiver.sql.zst \
      | runuser -u postgres -- psql --no-psqlrc -q -v ON_ERROR_STOP=1 -d postgres
    ```

5. Die Dateien ersetzen:

    ```bash
    cd /var/lib/mail-archiver
    mv raw-messages raw-messages.old
    mv data-protection data-protection.old
    mv /root/restore/snapshots/restic-ursalia-root/var/lib/mail-archiver/raw-messages raw-messages
    mv /root/restore/snapshots/restic-ursalia-root/var/lib/mail-archiver/data-protection data-protection
    ```

6. Vergleichen: Es müssen mindestens so viele Dateien da sein, wie die Datenbank nennt.

    ```bash
    runuser -u postgres -- psql --no-psqlrc -At -d mailarchiver -c 'SELECT count(*) FROM mail_archiver."RawMessages"'
    find /var/lib/mail-archiver/raw-messages -type f | wc -l
    ```

7. Alles starten und die Metriken lesen:

    ```bash
    systemctl start podman-mail-archiver.service
    systemctl start mail-archiver-db-dump.timer state-metrics-mail-archiver.timer
    systemctl start state-metrics-mail-archiver.service
    grep -rh '^mail_archiver_' /var/lib/prometheus-node-exporter-text-files
    ```

8. Eine alte Mail in der Weboberfläche öffnen und exportieren. Erst dann die Reste löschen:

    ```bash
    rm -r /root/restore /var/lib/mail-archiver/raw-messages.old /var/lib/mail-archiver/data-protection.old
    ```

Neu einzutragen ist nichts: Die Konten stehen in der Datenbank, der Schlüssel für ihre App-Passwörter in sops. Was seit dem Snapshot ankam, holen die nächsten Abgleiche, solange es noch im Postfach liegt.

## Den Container aktualisieren { #bump }

Der Pin wird bewegt wie unter [Container-Image aktualisieren](container-images.md#bump) beschrieben (`just container-bump ursalia mail-archiver`). Migrationen laufen beim Start und gehen nur vorwärts, deshalb unmittelbar vor dem Deploy auf ursalia ein frisches Backup anlegen:

```bash
systemctl start mail-archiver-db-dump.service
systemctl start restic-backups-aldrin.service
```

Der Weg zurück ist der alte Pin plus [die Wiederherstellung](#restore) aus diesem Snapshot. Nach dem Deploy prüfen, dass ein Abgleich läuft und die Metriken weiter kommen: Eine Migration, die eine Spalte umbenennt, zeigt sich als `StateMetricsStale`.

Release 2612.1 führt in der Vorschau Skripte aus HTML- und SVG-Anhängen aus. Upstream hat das danach behoben ([`9846209`](https://github.com/s1t5/mail-archiver/commit/9846209)); bis dahin sperrt nginx die Vorschau ein. Sobald das gepinnte Release neuer als 2612.1 ist und diesen Commit enthält, sind die Location `Attachment(Calendar)?Preview` und die Map `$mail_archiver_preview_csp` in `hosts/ursalia/mail-archiver.nix` nicht mehr nötig. Als zweite Barriere dürfen sie bleiben.

## So funktioniert der Zählvergleich { #counts }

Das Archiv kann nicht selbst sagen, was ihm fehlt. Deshalb zählt sunni die Postfächer unabhängig davon, einmal pro Stunde über JMAP (`hosts/sunni/mail-mailbox-count.nix`): alle Nachrichten, und die verschiedenen mit einem Datum in den letzten sieben vollen UTC-Tagen, beides ohne Junk und Entwürfe. ursalia exportiert dieselben zwei Zahlen aus der Datenbank des Archivs.

Gelöschte Mail senkt nur die Zahl des Postfachs. Das Archiv darf also mehr enthalten, aber nie weniger:

| Alert | Feuert, wenn |
| --- | --- |
| `MailArchiveMissesRecentMail` | das Postfach seit über einem Tag mehr neue Mails hat als das Archiv |
| `MailArchiveSmallerThanMailbox` | das Archiv seit über einem Tag mehr als 2 % kleiner ist als das Postfach (bis 2 % können Dubletten sein, die es nur einmal behält) |
| `MailArchiveMailboxMissing` | ein empfangendes Postfach gar nicht im Archiv ist |
| `MailArchiveSyncStale`, `MailArchiveFullSyncStale` | seit über 6 Stunden kein fehlerfreier Abgleich lief, seit über 50 Stunden kein voller |
| `MailArchiveOriginalsMissing` | eine Mail ohne ihr Original archiviert wurde |


Weiter mit: [OpenTodo betreiben und aktualisieren](opentodo.md).
