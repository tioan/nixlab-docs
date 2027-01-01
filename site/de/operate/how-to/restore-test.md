# Restore testen

Ein Backup ist nur so gut wie der letzte Restore, der funktioniert hat. `just restore-test <host>` holt grammi, zummi oder sunni aus dem restic-Backup in eine Wegwerf-VM auf ursalia zurück und misst, wie lange das dauert – von der leeren Disk, bis die Dienste antworten. Es braucht nichts als dieses Repository und den Post-Quanten-Recovery-Key `admin-pq`, genau wie nach dem echten Verlust des Hosts.

## Ausführen { #run }

Aus einem Checkout, in einem Terminal, in dem `op` angemeldet ist (`op whoami`; sonst `eval "$(op signin)"`):

```bash
just restore-test grammi isolation
just restore-test grammi
just restore-test zummi
just restore-test sunni
```

- `isolation` ist der Probelauf: Die VM bootet und muss beweisen, dass sie nichts erreicht. Kein Secret ist beteiligt. Zuerst laufen lassen, wenn sich `tests/restore/vm.nix` geändert hat.
- `just restore-test sunni oidc` macht nach dem Restore weiter: Es probt die Umstellung auf die Anmeldung über Pocket ID (`lab.stalwart.oidc`, #1945) mit den zurückgeholten Mails und einem Wegwerf-Pocket-ID in derselben isolierten VM. Es gibt die Postfächer frei, schaltet um und prüft, dass Mails, Ordner, Sieve-Skripte und App-Passwörter bleiben und eine Anmeldung als alle vier Adressen senden kann.
- Ohne Modus ist es der Restore. 1Password fragt gleich am Anfang nach dem `admin-pq`-Key (`op://<vault>/<item>/password`, andere Referenz per `NIXLAB_ADMIN_AGE_KEY`).
- Etwa zwei Minuten pro Host. Wiederholen, wenn sich Backup-Pfade, Datenbanken oder das Datenverzeichnis eines Dienstes ändern, sonst alle paar Monate.

## Was passiert { #flow }

1. **Build:** `lib.restoreTest.<host>` – die eigene Konfiguration des Hosts plus `tests/restore/vm.nix` – wird auf ursalia als QEMU-VM gebaut.
2. **T0:** Die VM startet mit leerer Disk. Ihre Dienste kommen leer hoch oder scheitern an fehlenden Secrets, wie nach einer Neuinstallation.
3. **Während sie bootet**, auf ursalia: Der `admin-pq`-Key entschlüsselt `restic_password` und den S3-Key aus `hosts/<host>/backup.yaml` (wo der Host eine hat, sunni) oder `hosts/<host>/secrets.yaml` des Repositorys; restic stellt den neuesten Snapshot wieder her. Der `admin-pq`-Key wird gleich danach gelöscht.
4. **Isolation:** Die VM darf weder ursalia noch das Internet noch das S3 auf aldrin erreichen, und weder NetBird noch die restic-Timer dürfen laufen – geprüft, bevor irgendein Secret in die VM kommt. Die Prüfung beweist sich selbst am eigenen sshd der VM.
5. **Secrets:** Der zurückgeholte SSH-Host-Key muss zu `inventory.json` passen, der zurückgeholte Post-Quanten-age-Key `/var/lib/sops-nix/key.txt` (modules/sops-age-pq.nix) zum Empfänger `&<host>-pq` in `.sops.yaml`. In der VM entschlüsselt sops-nix dann jedes Secret des Hosts allein mit dem age-Key (`sops.age.sshKeyPaths = [ ]`, tests/restore/vm.nix) – so, wie jeder Host entschlüsselt, sobald die klassischen Empfänger weg sind (#950). Ein Snapshot ohne `key.txt` scheitert hier.
6. **Daten:** grammi – frischer Postgres-Cluster, `pg_dumpall`-Dump eingespielt, Zustand von mealie, Grist, Grafana, logchef und NetBird an Ort und Stelle. zummi – die pocket-id-Datenbank aus der konsistenten `.backup`-Kopie und der Let's-Encrypt-Account. sunni – Stalwarts RocksDB aus dem schreibgeschützten btrfs-Snapshot von `@stalwart` (absturzkonsistent, RocksDB spielt beim Start sein Log nach) und der Let's-Encrypt-Account.
7. **Prüfungen:** Jeder Dienst muss per HTTP antworten; die JWKS von pocket-id muss einen Schlüssel enthalten (beweist, dass der Encryption-Key zur Datenbank passt); Stalwart muss `/healthz/ready` melden. Dann Anzahlen (User, Peers, Dokumente, OIDC-Clients, Stalwarts Domains und Konten über `stalwart-admin`, mit dem API-Schlüssel des Hosts) in der VM neben denselben Anzahlen auf dem echten Host – dort nur lesend.
8. **Aufräumen:** VM und tmpfs werden gelöscht. Stirbt das Rezept mittendrin, beendet sich die VM nach 2 h selbst, und ein Timer löscht das tmpfs nach 3 h.

## Isolation { #isolation }

Die VM fährt die echte Konfiguration des Hosts mit echten Secrets. Sicher ist das nur, weil sie kein einziges Paket verschicken kann: QEMUs User-Netz mit `restrict=on` (`virtualisation.restrictNetwork`). Der einzige Weg hinein ist SSH auf dem Loopback von ursalia, mit einem Schlüssel, den es nur für diesen Lauf gibt. Ihre Disk, die zurückgeholten Host-Keys und jedes entschlüsselte Secret liegen unter `/run/restore-test/<host>` auf ursalia, einem tmpfs – sie berühren nie eine Disk. Der Hostname bleibt der echte, weil die Module daran die sops-Dateien festmachen; ohne Netz taucht er nirgends auf.

## Ergebnis 2026-11-02 { #result }

| | grammi | zummi |
| --- | --- | --- |
| Build (aus dem Cache) | 17–24 s | 14–20 s |
| VM läuft | 12 s | 13 s |
| Backup geholt | 2 s (65,7 MiB) | 2 s (5,2 MiB) |
| Secrets entschlüsselt | 22 s (29/29) | 19 s (13/13) |
| Daten am Platz | 29 s | 48 s |
| **RTO: Dienste antworten** | **38 s** | **48 s** |
| Anzahlen wiederhergestellt / live | NetBird-Peers 15/15, User 6/6; mealie-User 3/3; Grafana-User 3/3; Grist-Dokumente 6/6 | User 4/4, OIDC-Clients 13/13, ACME-Dateien 3/3 |

Nicht gemessen: eine Ersatzmaschine mieten, NixOS darauf installieren, DNS umstellen. Die RTO oben ist der Teil danach.

## Ergebnis sunni 2026-12-05 { #result-sunni }

Erster Lauf für sunni (Stalwart, #853), Snapshot aus dem ersten Backup: Build 13 s (beim allerersten Mal 207 s, nixos-26.11 war noch nicht im Cache), VM oben 8 s, Backup geholt 2 s (2,9 MiB), Secrets 19 s (19/19), Benutzer 31 s, Daten 33 s, **RTO 33 s**: Stalwart meldet `/healthz/ready`. Anzahlen wiederhergestellt / live: Domains 4/4, Konten 4/4, ACME-Dateien 2/2.

Lauf vom 2026-12-23 (Snapshot 6,3 GiB, #1418, bestanden): Build 20 s, VM oben 13 s, geholt 266 s, Secrets 423 s (35/35), Benutzer 597 s, Daten 599 s, **RTO 599 s**. Anzahlen wiederhergestellt / live: Domains 4/4, Konten 8/8, ACME-Dateien 2/2. Der Lauf zeigte zwei Probleme (#2345): Der wiederhergestellte Baum lag doppelt in `/run` (13 von 16 GB), und die beiden Schritte mit `switch-to-configuration test` dauerten lange. Seitdem werden reine Daten-Snapshots beim Senden in die VM aus `/run` entfernt, und der Test bricht vor dem Holen ab, wenn der Snapshot nicht in `/run` (das 1,3-Fache seiner Größe) oder auf die Platte der VM passt.

## Was der Test gefunden hat { #gaps }

1. **Im zummi-Backup war keine pocket-id-Datenbank** – in keinem der 22 Snapshots vom 2026-08-10 bis 2026-11-02. Das nicht verankerte Exclude `"*.db"` traf auch die `.backup`-Kopie. Am selben Tag behoben (auf das Datenverzeichnis verankert).
2. **grist braucht pocket-id zum Start** (OIDC-Discovery bei `auth.homelab.example`): Sind grammi und zummi beide weg, kommt zummi zuerst zurück.
3. **netbird-server brauchte `pkgs.netbird.io` zum Start** – er fragte jedes Mal nach der aktuellen GeoLite-Datei, obwohl die Dateien im Backup sind. Seit 2026-11-22 (#82) startet er mit den Dateien auf der Disk (`disableGeoliteUpdate` in `hosts/grammi/netbird.nix`), und der Test führt ihn nicht mehr als blockiert: Antwortet der Server ohne Netz nicht, scheitert der Lauf. Nachgewiesen am 2026-11-22: netbird-server antwortete in der VM ohne Netz 50 s nach T0, Peers und Nutzer vollständig. Ob upstream neuere Dateien hat, prüft ein täglicher Job (`hosts/grammi/netbird-geolite.nix`, Alarme `NetbirdGeolite*`); seit #1401 frischt grammi sie wöchentlich selbst auf (`netbird-geolite-refresh.timer`, sonntags 00:30, Neustart von netbird-server nur, wenn upstream neuer ist); `just netbird-geolite-refresh` tut es sofort.
4. **Nur numerische Besitzer:** restic hält UIDs, keine Namen, und `/var/lib/nixos` (die UID-Zuordnung) war in keinem Backup; ein neu installierter Host vergab UIDs neu, und der Test chownte die Dateien jedes Dienstes nach Namen. Seit 2026-11 (#81) sichern grammi, zummi und ursalia `/var/lib/nixos`. Es **vor der ersten Aktivierung des Hosts** zurückspielen: NixOS liest `uid-map`/`gid-map` nur, wenn es einen Benutzer anlegt; einer, der schon in `/etc/passwd` steht, behält seine Nummer. Die VM des Tests ist schon gebootet, deshalb entfernt sie die abweichend nummerierten Benutzer, lässt die Aktivierung sie aus den zurückgespielten Zuordnungen neu anlegen und prüft danach jede Nummer. Die zurückgespielten Dateien werden nicht mehr gechownt; nur was der erste Boot der VM unter ihren eigenen Nummern angelegt hat, geht an die neuen über – das gibt es bei einer echten Neuinstallation nicht.
5. **Wohin die pocket-id-Datenbank gehört** (`data/` im Arbeitsverzeichnis), steht in keinem Backup; die Kopie behält nur ihren Dateinamen.
6. **Ein Benutzer, den nur die VM hat, belegte eine Nummer aus der Zuordnung** (sunni, 2026-12-05): Die VM holt ihre Adresse per DHCP, ihr erster Boot legte deshalb `dhcpcd` an, den der Host nie hatte, auf UID 994 – die Nummer von node-exporter in der zurückgespielten Zuordnung. Der Lauf scheiterte mit „still numbered unlike sunni“. Seitdem werden auch Benutzer und Gruppen neu angelegt, die es nur in der VM gibt und die auf einer Nummer sitzen, die die Zuordnung einem anderen Namen gibt. Eine echte Neuinstallation spielt `/var/lib/nixos` vor der ersten Aktivierung zurück und kennt das nicht.

## Der Nachweis hat ein Datum { #proof }

Ein bestandenes `just restore-test <host>` schreibt `nixlab_restore_test_last_pass_timestamp_seconds{target="<host>"}` in das Textfile-Verzeichnis von ursalia (`hosts/ursalia/restore-test-metrics.nix`). Ein gescheiterter Lauf lässt den alten Wert stehen, das Datum ist also immer das des letzten Bestehens. `RestoreTestStale` (`hosts/grammi/alerting/backups.nix`, Unit-Test `tests/restore-test-alert-rules.nix`) feuert, wenn der Wert eines Targets älter als 90 Tage ist. Ein Target, das nie bestanden hat, hat keine Serie und löst keinen Alarm aus; diese Tabelle ist die Liste, die gepflegt werden muss:

| Backup | Test | Stand |
| --- | --- | --- |
| grammi, zummi, sunni | `just restore-test <host>` | abgedeckt (2026-11-02, 2026-12-05) |
| ursalia (Paperless, Immich, Karakeep, Readeck, Atuin, HealthLog, Mail-Archiver, OpenInvento, Bambuddy) | VM-Restore, je Dienst: Datenbank öffnet, Zeilenzahlen gegen den Live-Host | offen, #1746 |
| tummi `/data` | Stichproben-Restore | offen, #1746 |
| aldrin (shortener, OpenCloud über btrbk) | Stichproben-Restore | offen, #1746 |
| zorlock, BorgBase-Kopie | noch nicht geplant | offen, #1746 |
| Home Assistant | manuelle Prüfung unten | offen, #1746 |

Große Datenmengen werden stichprobenartig geprüft, nicht ganz zurückgespielt, und kein Admin-Schlüssel bleibt als Kopie auf einem Host (#1724).

### Home Assistant, manuelle Prüfung { #home-assistant }

Home Assistant OS legt täglich ein Backup an (Nabu Casa). Einmal pro Quartal:

1. In Home Assistant unter Einstellungen, System, Backups das neueste Backup herunterladen. Datum und Größe notieren.
2. Auf dem Admin-Rechner eine Wegwerf-Instanz starten (`podman run --rm -p 8123:8123 ghcr.io/home-assistant/home-assistant:stable`, ohne Volume der Live-Instanz) und das Backup im Einrichtungsbildschirm zurückspielen.
3. Prüfen, dass der Restore durchlief, die Zahl der Entitäten unter Entwicklerwerkzeuge, Zustände nur wenige Prozent von der Live-Instanz abweicht und die Pocket-ID-Anmeldung sowie die Integrationen MQTT und Prometheus ihre Konfiguration laden.
4. Container stoppen und löschen.
5. Datum, Backup-Datum und Zahlen ins zuständige Issue schreiben. Diese Prüfung schreibt keine Metrik.

Weiter mit: [Deployment & Betrieb](../explanation/deployment.md).
