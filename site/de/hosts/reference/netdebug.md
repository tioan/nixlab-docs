---
title: netdebug – die Netzwerk-Testbox
---

# netdebug – die Netzwerk-Testbox

Diese Seite beschreibt die Netzwerk-Testbox: einen NanoPi R5S, der NixOS ohne Bildschirm zum Fehlersuchen und Testen in Netzen betreibt (admin/nixlab#1861). Sie zeigt den Aufbau, die Portnamen, den Notzugang, was bei Verlust der Box zu tun ist und wie du aus der Ferne mitschneidest. Das Verhalten steht in `modules/netdebug/SPEC.md`; das Modul liegt in `modules/netdebug/`, die Programme in `pkgs/netdebug/`.

## Aufbau

Die Box hat zwei Seiten, getrennt durch einen Netzwerk-Namespace.

- Die **Testseite** ist der Standard-Namespace. Dort liegen die beiden 2,5G-Ports `t1` und `t2`. Eine Shell, auch eine über SSH, landet hier.
- Die **Verwaltungsseite** ist der Namespace `mgmt`. Dort liegen nur der 1G-Port `mgmt` und ein erklärter Verwaltungs-Uplink (Handy oder USB-Adapter). DHCP, IPv4-Link-Local, mDNS, Zeitabgleich, `nix-daemon` und, falls eingeschaltet, NetBird laufen hier.
- SSH lauscht nur in `mgmt`. `sshd` selbst läuft auf der Testseite, daher sieht eine Login-Shell die Testports.
- Zwischen den Seiten wird nichts geroutet. Ein Namespace schützt nicht gegen root.

```mermaid
flowchart LR
  admin[Admin-Mac] -- SSH, mDNS --> mgmt
  subgraph box[netdebug-Box]
    subgraph ns[Namespace mgmt]
      mgmt[mgmt 1G]
    end
    subgraph test[Testseite]
      t1[t1 2,5G]
      t2[t2 2,5G]
      shell[Login-Shell]
    end
  end
  t1 --- dut[getestetes Netz]
  t2 --- dut
```

Die Testports starten **passiv**: Link oben, keine Adresse, kein einziges Frame gesendet. `netdebug-settings` ändert ihren Modus zur Laufzeit; `netdebug-fw` öffnet die Test-Firewall für begrenzte Zeit.

## Portnamen und Gehäusebeschriftung

Die Namen kommen aus systemd-`.link`-Dateien, die auf den Hardwarepfad passen. Sie hängen daher nicht von der Reihenfolge beim Erkennen ab.

| Name | Geschwindigkeit | Beschriftung am Gehäuse | Seite |
| --- | --- | --- | --- |
| `mgmt` | 1G | wird an der Hardware bestätigt | Verwaltung |
| `t1` | 2,5G | wird an der Hardware bestätigt | Test |
| `t2` | 2,5G | wird an der Hardware bestätigt | Test |

Die Board-Schicht setzt die Zuordnung. Die Beschriftungen trägt der Hardwaretest von #1861 nach.

## Notzugang

- **Statusbild:** Die erste Konsole (HDMI) zeigt Hostnamen, Image-Version, mDNS-Namen und jeden Port mit seinem Link-Zustand. Die Verwaltungsadressen stehen darauf, du liest also ab, wohin du dich verbindest. Es braucht keinen Login und zeigt kein Geheimnis.
- **Direktes Kabel:** Der Port `mgmt` nimmt ohne DHCP-Server eine IPv4-Link-Local-Adresse (169.254.0.0/16). Ein Mac am direkten Kabel erreicht ihn als `<hostname>.local`.
- **Serielle Konsole:** Der serielle Port behält ein getty. Wie dort ein Login geht, ist noch offen (siehe `SPEC.md`, „Open questions“): Der Login-Benutzer hat kein Passwort.

## Nur-Lese-System

Die Systempartition wird im Betrieb nie beschrieben. Root ist ein tmpfs, der Nix-Store ein nur lesbares squashfs-Image unter einem tmpfs-Overlay, und das Journal bleibt im RAM. Nur die Partition `persist` übersteht einen Neustart: SSH-Hostschlüssel, Machine-ID, gespeicherte Uhrzeit, gespeicherte Einstellungen und, falls eingeschaltet, der NetBird-Zustand. Ein Stromausfall zu jedem Zeitpunkt hinterlässt ein startfähiges System.

Ein Update heißt, das Image neu zu schreiben (SD-Karte oder Rettungsstart), bis #2045 A/B-Updates bringt.

## Wenn die Box verloren geht

Der Hostschlüssel und, falls eingeschaltet, der NetBird-Zustand liegen **unverschlüsselt** auf `persist`. Das Board hat kein TPM. Ist die Box verloren oder gestohlen:

1. Entferne ihren NetBird-Peer in der NetBird-Verwaltung (nur wenn NetBird eingeschaltet war).
2. Entferne ihren SSH-Hostschlüssel aus den Known Hosts der Admin-Rechner.
3. Sonst nichts: Die autorisierten Schlüssel auf der Box sind nur öffentliche Schlüssel, und das Image enthält keinen Setup-Key.

## Mitschnitt mit Wireshark aus der Ferne

Wireshark läuft auf dem Mac, nicht auf der Box. Schneide über SSH mit `dumpcap` mit; der Login-Benutzer darf es ohne root:

```sh
ssh netdebug@<hostname>.local dumpcap -i t1 -w - -q | wireshark -k -i -
```

Ein Filter gegen SSH ist nicht nötig: SSH läuft über `mgmt`, nicht über den Testport.

## Virtuelle Box

`just netdebug-vm` gibt es noch nicht. Bis dahin liefert der interaktive Testtreiber denselben Aufbau mit zwei Boxen:

```sh
nix build .#legacyPackages.x86_64-linux.netdebug-tests.isolation.driverInteractive
result/bin/nixos-test-driver
```
