# rutx50 – der Fallback-Router

rutx50 ist Homelabs Fallback-Gerät (entschieden am 2026-12-11, admin/nixlab#1412): ein Teltonika RUTX50 mit 5G-Modem, mit OpenWrt statt RutOS. Ein Image, zwei Modi, zur Laufzeit umgeschaltet: Im **Uplink**-Modus ist er gruffis Ersatzleitung, im **Router**-Modus vertritt er gruffi mit den Heimnetzen und WLANs. Das Rezept liegt in `openwrt/rutx50/` (admin/nixlab#1444). Stand: Rezept geschrieben, noch nicht gebaut oder geflasht; Hardware-Revision, U-Boot- und RutOS-Version des Geräts sind noch zu lesen (#1412).

## Überblick

| | |
| --- | --- |
| Hardware | Teltonika RUTX50: Qualcomm IPQ4018 (4 × Cortex-A7), 256 MiB RAM, NOR- und NAND-Flash; Wi-Fi 5 (2,4 und 5 GHz, ath10k); 5G-Modem Quectel RG501Q-EU an USB; 5 Ethernet-Ports (WAN, LAN1–LAN4); 4-poliger I/O-Stecker (DIN1, DOUT1) |
| System | OpenWrt, gebaut vom Kopf von [openwrt/openwrt#27165](https://github.com/openwrt/openwrt/pull/27165) („ipq40xx: add Teltonika RUTX series and fix booting with U-Boot v2.27“), so wie er ist: kein Cherry-Pick auf main, kein eigener DTS-Patch. `BUILDINFO` neben den Images hält den PR-Kopf und seine Basis auf main fest |
| Bootloader | Teltonikas U-Boot, unverändert (siehe [U-Boot v2.27](#u-boot-v227)) |
| Konfiguration | alles beim ersten Start aus `/etc/uci-defaults/90-rutx50`, erzeugt von `openwrt/rutx50/uci.nix` aus dem Inventar und den gemeinsamen Modulen (`openwrt/wlans.nix`, `openwrt/luci.nix`, `openwrt/sshd-admin-exempt.sh`, `os_release.lua` des Node Exporters) |
| Gebaut | auf ursalia im Container `openwrt-rutx50` (`openwrt/rutx50/build.sh`, gruffis Build-Umgebung) |
| Geprüft | `checks.x86_64-linux.openwrt-rutx50` (`tests/openwrt-rutx50.nix`): erster Start, dann Router, dann wieder Uplink, in einer VM |
| Installiert | erste Installation mit dem Factory-Image (siehe [Flashen](#flashen)), danach `sysupgrade -n` mit dem Sysupgrade-Image |
| Zugang | OpenSSH, nur gustos Schlüssel (`hosts/gusto/ssh/rutx50.homelab.example.pub`, noch anzulegen), aus der lan-Zone: der Port zu gruffi und im Router-Modus das private Netz. LuCI über HTTPS (selbstsigniert) von dort |
| Secrets | die WLAN-Schlüssel (`wifi_psk_*`) aus `openwrt/gruffi/secrets.yaml`, geteilt mit gruffi und den APs; allein `root_password_hash` aus `openwrt/rutx50/secrets.yaml` (sops) – legt Claude Code mit dem YubiKey an (#1412); ohne sie bricht `gen-files.sh` ab |

## Dateien

| Datei | Inhalt |
| --- | --- |
| `openwrt/rutx50/uci.nix` | Die Einstellungen beider Modi: Ports, Transfernetz, Modem, die Netze des Router-Modus mit gruffis Adressen und Pools, Zonen, die WLANs (bis zum Router-Modus aus), die Einstellungen von fallbackctl |
| `openwrt/rutx50/fallbackctl` | Der Modus-Schalter, installiert als `/usr/sbin/fallbackctl` |
| `openwrt/rutx50/gen-files.sh` | `files/` des Images: SSH-Schlüssel und sshd-Drop-in, das Erststart-Skript mit den Secrets aus sops, fallbackctl, der Collector |
| `openwrt/rutx50/config.seed` | Target, Paketauswahl (OpenSSH statt Dropbear, LuCI, QMI, Node Exporter) |
| `openwrt/rutx50/build.sh`, `inner.sh` | Startet den Build auf ursalia (losgelöst, inkrementell, Stand in `/var/lib/openwrt-build/rutx50`); `build.sh log`, `build.sh fetch` |
| `openwrt/rutx50/upstream-test-report.md` | Entwurf des Testberichts für openwrt/openwrt#27165, nach dem Flashen auszufüllen; gepostet nur von Claude Code nach dem OK des Nutzers |

## Modi

Beide Modi behalten das Modem als WAN (`wwan`, QMI auf `/dev/cdc-wdm0`, IPv4 und IPv6, Standard-APN der SIM). Der WAN-Port behält das `wan`/`wan6` des Boards (DHCP) mit höherer Metrik, für einen Kabel-Uplink hinter dem Modem.

| | Uplink (Standard nach dem Flashen) | Router |
| --- | --- | --- |
| LAN1 | `uplink`: Transfernetz zu gruffi, `203.0.113.1/29` (Vorschlag, gruffi `.2`), kein DHCP; NAT zum Modem | in der Bridge `br-private` |
| LAN2–LAN4 | ungenutzt | in `br-private` |
| Netze | – | `private`, `iot`, `guest` (die Zonen aus `openwrt/wlans.nix`) mit gruffis Adressen (`198.51.100.101`, `.194.1`, `.195.1`) und DHCP-Pools aus dem Inventar; nur IPv4 |
| WLAN | aus | die Heim-WLANs aus `openwrt/wlans.nix` auf 2,4 GHz (Kanal 6) und 5 GHz (Kanal 36) |
| Firewall | lan-Zone: `uplink` (und `private`, unten) | lan-Zone `private`; `iot` und `guest` nur DHCP und DNS zum Router und hinaus ins WAN |
| Node Exporter | auf `uplink` | auf `private` |

Der Router-Modus übernimmt gruffis Gateway-Adressen, damit die Clients ihre Konfiguration behalten. Er ist für den Fall gedacht, dass gruffi ausgefallen ist: Mit gruffi im selben Netz gäbe es zwei Gateways mit einer Adresse.

## Umschalten

```
fallbackctl status
fallbackctl router
fallbackctl uplink
```

Ein Wechsel ändert nur uci (`disabled` der Interfaces, die Ports von `br-private`, `disabled` der WLANs, das Interface des Node Exporters) und lädt netifd, WLAN, dnsmasq, fw4 und den Exporter neu: kein Flashen, kein Neustart. Der Modus steht in `fallbackctl.main.mode` und übersteht einen Neustart. `travelctl` (chummi) passt hier nicht: Es schaltet DNS und das Privatsphäre-Profil eines Reiserouters, nicht, welche Netze es gibt; fallbackctl ist das kleinere Werkzeug. Das Board hat keinen Modus-Schalter; DIN1 könnte später einer werden (#1412: erst messen).

## Flashen

Noch nicht geschehen. Die Schritte, am Gerät zu bestätigen (#1412):

1. In RutOS `mnf_info` (hwver, Seriennummer, MACs) und die U-Boot-Version lesen; die Konfiguration sichern.
2. Das Factory-Image `*-teltonika_rutx50-squashfs-factory.ubi` installieren. Am Head von openwrt/openwrt#27165 ist es ein rohes UBI-Image (`IMAGE/factory.ubi := append-ubi`) ohne Teltonikas Firmware-Metadaten, die RutOS-Weboberfläche nimmt es also vermutlich nicht an: mit `ubiformat` von einer Shell auf dem Gerät oder über die Recovery von U-Boot schreiben. Welcher Weg geht, ist am Gerät zu bestätigen.
3. Erster Start: Uplink-Modus; SSH von gruffis Seite auf `203.0.113.1`.
4. Spätere Images: `sysupgrade -n` mit dem Sysupgrade-Image. Ohne `-n` liefe das Erststart-Skript über die behaltene Konfiguration.

### Hardware-Revisionen

Teltonikas Geräte unterscheiden sich nach `tlt-mnf,hwver`: unter 400 und ab 400. Ab 400 wandern Modem-Reset und -Strom auf shift_io 16/17, die SIM-Auswahl auf 20, die SIM-LEDs auf 18/19, die Power-LED auf 1, DOUT1 von shift_io 10 auf 0. openwrt/openwrt#27165 hat einen Device Tree; ein Kernel-Fixup schaltet die Knoten der anderen Revision nach `tlt-mnf,hwver` ab, gelesen aus dem `hwver=` von U-Boot. Das Rezept ist also für beide gleich; welche das Gerät hat, kommt hierher, sobald sie gelesen ist.

### U-Boot v2.27

Teltonikas U-Boot v2.27 startet ein FIT-Image nur über eine `conf_mdtb@N`-Konfiguration; ein Image ohne sie startet nicht ([openwrt/openwrt#25916](https://github.com/openwrt/openwrt/issues/25916)). openwrt/openwrt#27165 baut sie. Images von vor diesem PR oder von main ohne ihn können ein Gerät mit U-Boot v2.27 in der Recovery-Schleife lassen. Vor dem ersten Flashen die U-Boot-Version prüfen.

## Zurück zu RutOS

Teltonikas U-Boot behält seine Web-Recovery: den Reset-Knopf beim Einschalten halten, bis die LEDs die Recovery anzeigen, an einem LAN-Port eine feste Adresse aus `192.168.1.0/24` setzen und unter `http://192.168.1.1` ein RutOS-Image (aus Teltonikas Wiki) hochladen. Die genaue Knopffolge ist am Gerät zu bestätigen.

## Offen

- hwver, U-Boot- und RutOS-Version des Geräts (#1412).
- gruffis Failover (mwan3, das Schwester-Issue) und damit die Transferadressen im Inventar.
- IPv6 zum LAN im Router-Modus; DHCP-Reservierungen; Server- und mgmt-Netz; getaggte VLANs auf einem Trunk-Port.
- Der Scrape-Job auf ursalia, der SSH-Host-Key im Inventar.
