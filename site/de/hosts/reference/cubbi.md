# cubbi – der Fallback-Router

cubbi ist Homelabs Fallback-Gerät (entschieden am 2026-12-11, admin/nixlab#1412): ein Teltonika RUTX50 mit 5G-Modem, mit OpenWrt statt RutOS. Ein Image, zwei Rollen, zur Laufzeit umgeschaltet: In der **Uplink**-Rolle ist er gruffis Ersatzleitung, in der **Router**-Rolle vertritt er gruffi mit den Heimnetzen und WLANs. Das Rezept liegt in `openwrt/cubbi/` (admin/nixlab#1444). Stand: Rezept geschrieben, noch nicht gebaut oder geflasht; Hardware-Revision, U-Boot- und RutOS-Version des Geräts sind noch zu lesen (#1412). Bis zum 2026-12-16 hieß der Host `rutx50`; damals fiel die Wahl auf den Namen cubbi (#1444).

## Überblick

| | |
| --- | --- |
| Hardware | Teltonika RUTX50: Qualcomm IPQ4018 (4 × Cortex-A7), 256 MiB RAM, NOR- und NAND-Flash; Wi-Fi 5 (2,4 und 5 GHz, ath10k); 5G-Modem Quectel RG501Q-EU an USB; 5 Ethernet-Ports (WAN, LAN1–LAN4); 4-poliger I/O-Stecker (DIN1, DOUT1) |
| System | OpenWrt, gebaut vom Kopf von [openwrt/openwrt#27165](https://github.com/openwrt/openwrt/pull/27165) („ipq40xx: add Teltonika RUTX series and fix booting with U-Boot v2.27“), so wie er ist: kein Cherry-Pick auf main, kein eigener DTS-Patch. `BUILDINFO` neben den Images hält den PR-Kopf und seine Basis auf main fest |
| Bootloader | Teltonikas U-Boot, unverändert (siehe [U-Boot v2.27](#u-boot-v227)) |
| Konfiguration | alles beim ersten Start aus `/etc/uci-defaults/90-cubbi`, erzeugt von `openwrt/cubbi/uci.nix` aus dem Inventar und den gemeinsamen Modulen (`openwrt/wlans.nix`, `openwrt/luci.nix`, `openwrt/sshd-admin-exempt.sh`, `os_release.lua` des Node Exporters) |
| Gebaut | auf ursalia im Container `openwrt-cubbi` (`openwrt/cubbi/build.sh`, gruffis Build-Umgebung) |
| Geprüft | `checks.x86_64-linux.openwrt-cubbi` (`tests/openwrt-cubbi.nix`): erster Start, dann Router, dann wieder Uplink, in einer VM |
| Installiert | erste Installation mit dem Factory-Image (siehe [Flashen](#flashen)), danach `sysupgrade -n` mit dem Sysupgrade-Image |
| Zugang | OpenSSH, nur gustos Schlüssel (`hosts/gusto/ssh/cubbi.homelab.example.pub`, noch anzulegen), aus der lan-Zone: der Port zu gruffi und in der Router-Rolle das private Netz. LuCI über HTTPS (selbstsigniert) von dort |
| Secrets | die WLAN-Schlüssel (`wifi_psk_*`) aus `openwrt/gruffi/secrets.yaml`, geteilt mit gruffi und den APs; `root_password_hash` und `sim_pin` (die PIN der SIM) aus `openwrt/cubbi/secrets.yaml` (sops) – angelegt von Claude Code (#1412); ohne sie bricht `gen-files.sh` ab. Das Root-Passwort ist das 1Password-Login „cubbi root“, roots SSH-Schlüssel der 1Password-Schlüssel „cubbi.homelab.example“ |

## Dateien

| Datei | Inhalt |
| --- | --- |
| `openwrt/cubbi/uci.nix` | Die Einstellungen beider Rollen: Ports, Transfernetz, Modem, die Netze der Router-Rolle mit gruffis Adressen und Pools, Zonen, die WLANs (bis zur Router-Rolle aus), die Einstellungen von `travelctl role` |
| `openwrt/travelctl/files/travelctl` | Der Rollen-Schalter (`travelctl role`), installiert als `/usr/sbin/travelctl`: nur das Skript, ohne Daemon, Hotplug-Hook und DNS-Pakete von travelctl |
| `openwrt/cubbi/gen-files.sh` | `files/` des Images: SSH-Schlüssel und sshd-Drop-in, das Erststart-Skript mit den Secrets aus sops, travelctl, der Collector |
| `openwrt/cubbi/config.seed` | Target, Paketauswahl (OpenSSH statt Dropbear, LuCI, QMI, Node Exporter) |
| `openwrt/cubbi/build.sh`, `inner.sh` | Startet den Build auf ursalia (losgelöst, inkrementell, Stand in `/var/lib/openwrt-build/cubbi`); `build.sh log`, `build.sh fetch` |
| `openwrt/cubbi/mobile-leds`, `mobile-leds.init` | LEDs für Netzart, Signal und SIM aus uqmi (OpenWrt hat keinen Auslöser dafür), beim ersten Start eingeschaltet; der Testbericht für openwrt/openwrt#27165 ist seit 2026-12-21 gepostet |

## Rollen

Beide Rollen behalten das Modem als WAN (`wwan`, QMI auf `/dev/cdc-wdm0`, IPv4 und IPv6, Standard-APN der SIM; welche SIM, ist noch offen). Der WAN-Port behält das `wan`/`wan6` des Boards (DHCP) mit höherer Metrik, für einen Kabel-Uplink hinter dem Modem.

| | Uplink (Standard nach dem Flashen) | Router |
| --- | --- | --- |
| LAN1 | `uplink`: Transfernetz zu gruffi, das Inventar-Netz `home-uplink-backup` (`203.0.113.1/29`, gruffi `.2`), kein DHCP; NAT zum Modem | in der Bridge `br-private` |
| LAN2–LAN4 | ungenutzt | in `br-private` |
| Netze | – | `private`, `iot`, `guest` (die Zonen aus `openwrt/wlans.nix`) mit gruffis Adressen (`198.51.100.101`, `.194.1`, `.195.1`) und DHCP-Pools aus dem Inventar; nur IPv4 |
| WLAN | aus | die Heim-WLANs aus `openwrt/wlans.nix` auf 2,4 GHz (Kanal 6) und 5 GHz (Kanal 36) |
| Firewall | lan-Zone: `uplink` (und `private`, unten) | lan-Zone `private`; `iot` und `guest` nur DHCP und DNS zum Router und hinaus ins WAN |
| Node Exporter | auf `uplink` | auf `private` |

Die Router-Rolle übernimmt gruffis Gateway-Adressen, damit die Clients ihre Konfiguration behalten. Sie ist für den Fall gedacht, dass gruffi ausgefallen ist: Mit gruffi im selben Netz gäbe es zwei Gateways mit einer Adresse. Die Antworten des Nutzers vom 2026-12-16 (#1444) erweitern das: alle Netze von gruffi mit einem Trunk-Port und gruffis DHCP-Reservierungen, und VRRP zwischen gruffi und cubbi, damit die Gateway-Adressen von selbst wandern. Beides ist noch nicht gebaut; siehe [Offen](#offen).

## Umschalten

```
travelctl role status
travelctl role router
travelctl role uplink
```

Ein Wechsel ändert nur uci (`disabled` der Interfaces, die Ports von `br-private`, `disabled` der WLANs, das Interface des Node Exporters) und lädt netifd, WLAN, dnsmasq, fw4 und den Exporter neu: kein Flashen, kein Neustart. Die Rolle steht in `travelctl.role.mode` und übersteht einen Neustart. Der Schalter gehört seit dem 2026-12-16 zu `travelctl` (`openwrt/travelctl`, das Werkzeug des Reiserouters chummi; Antwort 1b in #1444); bis dahin war er ein eigenes `fallbackctl`. Das Board hat keinen Modus-Schalter; DIN1 könnte später einer werden (#1412: erst messen).

## Flashen

Noch nicht geschehen. Die Schritte, am Gerät zu bestätigen (#1412):

1. In RutOS `mnf_info` (hwver, Seriennummer, MACs) und die U-Boot-Version lesen; die Konfiguration sichern.
2. Das Factory-Image `*-teltonika_rutx50-squashfs-factory.ubi` installieren. Am Head von openwrt/openwrt#27165 ist es ein rohes UBI-Image (`IMAGE/factory.ubi := append-ubi`) ohne Teltonikas Firmware-Metadaten, die RutOS-Weboberfläche nimmt es also vermutlich nicht an: mit `ubiformat` von einer Shell auf dem Gerät oder über die Recovery von U-Boot schreiben. Welcher Weg geht, ist am Gerät zu bestätigen.
3. Erster Start: Uplink-Rolle; SSH von gruffis Seite auf `203.0.113.1`.
4. Spätere Images: `sysupgrade -n` mit dem Sysupgrade-Image. Ohne `-n` liefe das Erststart-Skript über die behaltene Konfiguration.

### Hardware-Revisionen

Teltonikas Geräte unterscheiden sich nach `tlt-mnf,hwver`: unter 400 und ab 400. Ab 400 wandern Modem-Reset und -Strom auf shift_io 16/17, die SIM-Auswahl auf 20, die SIM-LEDs auf 18/19, die Power-LED auf 1, DOUT1 von shift_io 10 auf 0. openwrt/openwrt#27165 hat einen Device Tree; ein Kernel-Fixup schaltet die Knoten der anderen Revision nach `tlt-mnf,hwver` ab, gelesen aus dem `hwver=` von U-Boot. Das Rezept ist also für beide gleich; welche das Gerät hat, kommt hierher, sobald sie gelesen ist.

### U-Boot v2.27

Teltonikas U-Boot v2.27 startet ein FIT-Image nur über eine `conf_mdtb@N`-Konfiguration; ein Image ohne sie startet nicht ([openwrt/openwrt#25916](https://github.com/openwrt/openwrt/issues/25916)). openwrt/openwrt#27165 baut sie. Images von vor diesem PR oder von main ohne ihn können ein Gerät mit U-Boot v2.27 in der Recovery-Schleife lassen. Vor dem ersten Flashen die U-Boot-Version prüfen.

## Zurück zu RutOS

Teltonikas U-Boot behält seine Web-Recovery: den Reset-Knopf beim Einschalten halten, bis die LEDs die Recovery anzeigen, an einem LAN-Port eine feste Adresse aus `192.168.1.0/24` setzen und unter `http://192.168.1.1` ein RutOS-Image (aus Teltonikas Wiki) hochladen. Die genaue Knopffolge ist am Gerät zu bestätigen.

## VRRP mit gruffi (Schalter, standardmäßig aus)

Gebaut hinter `vrrp` in `openwrt/cubbi/uci.nix` (`VRRP=1 openwrt/cubbi/build.sh`, `CUBBI_VRRP=true` für `gen-files.sh`); das Standard-Image bleibt unverändert. Entscheidungen 3, 4, 8a, 9a, 10a in #1444. Mit dem Schalter an:

- **Trunk:** `lan1` trägt die fünf Heim-VLANs (191–195) und das Transfernetz (VLAN 148) getaggt, nichts ungetaggt. Das Uplink-Interface wird `lan1.148`. `lan2`–`lan4` sind in der Router-Rolle die ungetaggten Ports von `br-private`.
- **Adressen:** cubbi ist in jedem Heimnetz (`server`, `mgmt`, `private`, `iot`, `guest`) dauerhaft mit der letzten Host-Adresse des Netzes (`.254` in einem /24; aus dem Inventar abgeleitet, nie gruffis Adresse und nie im DHCP-Pool), in beiden Rollen. gruffis `.253` und die virtuelle Gateway-Adresse `.1` gehören zu gruffis Seite.
- **keepalived:** pro Netz eine `BACKUP`-Instanz auf `br-<zone>`, Priorität 100 (gruffi muss höher sein), VRID = VLAN-ID des Netzes, gruffis Gateway-Adresse aus dem Inventar als virtuelle Adresse, gesetzt über eine `ipaddress`-Sektion pro Netz. Jede Instanz hat einen `name`, sonst überspringt sie das Init-Skript von OpenWrt. Nur IPv4.
- **DHCP:** `/etc/init.d/cubbi-vrrp-guard` legt vor dem Start von dnsmasq eine nft-Tabelle an, die DHCP-Anfragen auf jeder Heimnetz-Bridge verwirft; der Hotplug-Handler `/etc/hotplug.d/keepalived/10-cubbi-vrrp` (vom keepalived-Init-Skript von OpenWrt bei jedem Zustandswechsel aufgerufen) nimmt eine Bridge nur bei `NOTIFY_MASTER` heraus (Tabelle im Speicher, keine Flash-Schreibzugriffe). cubbi antwortet also nie auf DHCP, solange es nicht Master ist, auch wenn keepalived nicht startet. Clients bekommen die virtuelle Adresse als Gateway und DNS (DHCP-Optionen 3 und 6). DNS ist das einfache dnsmasq.
- **Firewall:** Jedes abgeschottete Heimnetz lässt VRRP (IP-Protokoll 112) am Input zu, damit cubbi gruffi hört; `private` über die lan-Zone. `server` und `mgmt` sind Zonen wie auf gruffi (Input abgelehnt außer DHCP, DNS und VRRP, Weiterleitung ins WAN); nur `mgmt` erreicht SSH und LuCI des Routers (22, 80, 443), wie in `docs/plan-heimnetze.md`. Die Dienste von `private` nach `server` und gruffis Regeln je Gerät sind noch nicht auf cubbi (siehe die Frage im PR).
- **Transfer-VLAN:** kommt aus dem Inventar-Netz `home-uplink-backup` (`vlan: 148`), nicht fest aus dem Rezept.
- **`travelctl role router`** bleibt als manuelle Übersteuerung; die Heimnetze schaltet es mit VRRP nicht.

Nicht abgedeckt: gruffis keepalived und der Trunk auf `lan8` (#1445), die Firewall-Regeln für `server` und `mgmt` auf cubbi (vorerst nur WAN sowie DHCP und DNS), DHCP-Reservierungen, die ID des Transfer-VLANs im Inventar, Tests in der VM (nur eine Auswertungsprüfung, `tests/openwrt-cubbi.nix`).

## Offen

- hwver, U-Boot- und RutOS-Version des Geräts (#1412).
- Welche SIM und welchen APN das Modem nutzt (#1444).
- gruffis Seite von VRRP: keepalived, der Trunk auf `lan8`, echte Adressen neben den virtuellen (#1445).
- IPv6 zum LAN in der Router-Rolle.
- Der Scrape-Job auf ursalia, der SSH-Host-Key im Inventar.
