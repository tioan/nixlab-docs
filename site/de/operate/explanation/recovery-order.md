# Wiederherstellungsreihenfolge

In welcher Reihenfolge das Lab nach einem Totalverlust neu aufgebaut wird, was jeder Schritt braucht und was verloren ist, wenn auch das Backup-Ziel fehlt. Die Seite fasst Fakten von anderen Seiten zusammen und bringt kein eigenes Verfahren mit. Nichts davon wurde als Ganzes geübt. Der Restore eines einzelnen Hosts ist getestet ([Restore testen](../how-to/restore-test.md)); eine Maschine mieten, NixOS installieren und DNS umstellen nicht.

## Voraussetzungen { #prerequisites }

Ohne diese vier startet nichts von dem, was folgt.

| Voraussetzung | Wofür | Wo sie liegt |
| --- | --- | --- |
| Recovery-Schlüssel `admin-pq` | Entschlüsselt die Secrets jedes Hosts (jede Host-Datei ist für den Host-Schlüssel und diesen Schlüssel verschlüsselt) und `terraform/secrets.yaml`, damit auch die Passphrase des OpenTofu-State | 1Password und eine Papierkopie offline ([Secrets](../../secrets/explanation/secrets.md)) |
| GitHub | Das Repository (Konfiguration, `inventory.json`, eingecheckter verschlüsselter OpenTofu-State) und die Alarm-Issues | github.com/admin/nixlab; ein Klon auf der Workstation reicht zum Start |
| deSEC | Öffentliches DNS, Zertifikatsprüfung (DNS-01) | Zugangsdaten in `dns/creds.sops.json`, für `admin-pq` verschlüsselt |
| Garage S3 auf aldrin | Das restic-Ziel jedes Hosts | Wird als Erstes aufgebaut (Schritt 3), siehe [aldrin verloren](#aldrin-lost) |

## Reihenfolge { #order }

1. **Workstation.** Repository klonen, den sops-Schlüssel aus `admin-pq` einrichten ([Rezepte](../reference/recipes.md)). Der OpenTofu-State kommt mit dem Checkout ([OpenTofu](../../hosts/explanation/nixos-opentofu.md)).
2. **DNS.** deSEC-Einträge aus `dns/dnsconfig.js` mit `just/dns.just`. Spätere Schritte brauchen auflösbare Namen.
3. **aldrin.** Installieren und zuerst Garage S3 hochbringen: Es ist das restic-Ziel, also kann kein anderer Host zurückspielen, bevor es antwortet. Die eigenen Daten (S3-Buckets, OpenCloud) haben keine restic-Kopie, siehe [aldrin verloren](#aldrin-lost). Danach OpenCloud, shortener, gw-remote und die Doku-Seite.
4. **zummi** (Pocket ID), aus restic. Grist auf grammi braucht es zum Start, und jeder Login hängt daran.
5. **grammi**, aus restic. NetBird-Management, Traefik, Monitoring und Alerting. Bis es zurück ist, können keine neuen Mesh-Peers beitreten.
6. **sunni.** Mail (Stalwart), aus restic. Der Backup-MX auf aldrin hat inzwischen Mails zwischengespeichert; Absender versuchen es begrenzte Zeit erneut.
7. **ursalia, tummi, zorlock, cuckoosegg, remote-collector.** Zu Hause und vor Ort. ursalia, tummi und zorlock kommen aus restic. cuckoosegg und remote-collector haben keinen restic-Job: Sie werden aus der Konfiguration neu aufgebaut, und die lokalen Metriken und Logs von remote-collector gehen mit der Maschine verloren.
8. **gruffi und die übrigen Appliances.** OpenWrt- und Hersteller-Geräte liegen nicht in restic; ihre Konfiguration steht in diesem Repository.

Für jeden NixOS-Host: installieren, `/var/lib/nixos` **vor der ersten Aktivierung** zurückspielen (uid-Maps, siehe [Befund 4 des Restore-Tests](../how-to/restore-test.md#gaps)), den neuesten Snapshot zurückspielen, prüfen, dass Host-Schlüssel und age-Schlüssel `/var/lib/sops-nix/key.txt` zu `inventory.json` und `.sops.yaml` passen, dann aktivieren.

!!! note "Reihenfolge der Schritte 4 und 5"
    Der Start von grammi braucht keinen Login, aber grist-core auf grammi braucht Pocket ID. Der Restore-Test fand das am 2026-11-02 ([Befunde](../how-to/restore-test.md#gaps)). zummi zuerst zurückspielen.

## aldrin verloren, die restic-Quelle ist weg { #aldrin-lost }

Das restic-Repository jedes Hosts liegt in Garage auf aldrin. Gehen aldrin und sein `/data` verloren, sind die Backups von grammi, zummi, sunni, ursalia, tummi und zorlock in Garage mit weg, bis auf den Paperless-Export, den ursalia zusätzlich nach BorgBase schreibt (siehe unten). aldrin hat kein Provider-Backup; die btrbk-Snapshots liegen lokal auf derselben Platte ([Ausfallverhalten](failure-modes.md), nixlab#22).

Was ohne Garage überlebt: die Konfiguration (GitHub), die Secrets (verschlüsselt im Repository, mit `admin-pq` lesbar), das DNS (Repository), der nächtliche Paperless-Export, den ursalia nach BorgBase schreibt (restic-Job `borgbase`, append-only; Restore-Schritte im Kopf von `hosts/ursalia/backup.nix`), und alles, was ein Host noch auf der eigenen Platte hat.

Was nicht: die Historie jedes restic-Repositorys. Ein Host, der noch läuft, behält seine Daten, und sein nächstes Backup kann ein neues Repository beginnen, sobald es ein neues Garage gibt. Ein Host, der zugleich mit aldrin verloren geht, verliert seine Daten.

Entschieden am 2026-12-21: Es wird eine zweite Kopie der Repositories außerhalb von aldrin geben. Sie wird in [nixlab#1745](https://github.com/admin/nixlab/issues/1745) verfolgt (zweite Backup-Kopie bei einem anderen Anbieter) und ist noch nicht eingerichtet.

## Probelauf { #rehearsal }

Die Seite soll einmal im Jahr durchgegangen werden, am besten mit einem Host, der auf einer Ersatzmaschine neu aufgebaut wird. Das Datum des ersten Probelaufs kommt in nixlab#1742. Befunde fließen in diese Seite zurück.

Weiter mit: [just-Rezepte](../reference/recipes.md).
