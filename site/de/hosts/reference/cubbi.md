# cubbi – der Fallback-Router

cubbi ist Homelabs Fallback-Gerät (entschieden am 2026-12-11, admin/nixlab#1412): ein Teltonika RUTX50 mit 5G-Modem, mit OpenWrt statt RutOS. Ein Image, zwei Rollen, zur Laufzeit umgeschaltet: In der **Uplink**-Rolle ist er gruffis Ersatzleitung, in der **Router**-Rolle vertritt er gruffi mit den Heimnetzen und WLANs. Das Rezept liegt in `openwrt/cubbi/` (admin/nixlab#1444). Seit dem 2026-12-21 läuft OpenWrt darauf, und er steht dauerhaft neben gruffi, in der Uplink-Rolle; gruffis Seite des Failovers fehlt noch (#1445). Bis zum 2026-12-16 hieß der Host `rutx50`; damals fiel die Wahl auf den Namen cubbi (#1444).

## Überblick

| | |
| --- | --- |
| Hardware | Teltonika RUTX50: Qualcomm IPQ4018 (4 × Cortex-A7), 256 MiB RAM, NOR- und NAND-Flash; Wi-Fi 5 (2,4 und 5 GHz, ath10k); 5G-Modem Quectel RG501Q-EU an USB; 5 Ethernet-Ports (WAN, LAN1–LAN4); 4-poliger I/O-Stecker (DIN1, DOUT1) |
| System | OpenWrt, gebaut vom Kopf von [openwrt/openwrt#27165](https://github.com/openwrt/openwrt/pull/27165) („ipq40xx: add Teltonika RUTX series and fix booting with U-Boot v2.27“), so wie er ist: kein Cherry-Pick auf main, kein eigener DTS-Patch. `BUILDINFO` neben den Images hält den PR-Kopf und seine Basis auf main fest |
| Bootloader | Teltonikas U-Boot, unverändert (siehe [U-Boot v2.27](#u-boot-v227)) |
| Konfiguration | alles beim ersten Start aus `/etc/uci-defaults/90-cubbi`, erzeugt von `openwrt/cubbi/uci.nix` aus dem Inventar und den gemeinsamen Modulen (`openwrt/wlans.nix`, `openwrt/luci.nix`, `openwrt/sshd-admin-exempt.sh`, `os_release.lua` des Node Exporters) |
| Gebaut | auf ursalia im Container `openwrt-cubbi` (`openwrt/cubbi/build.sh`, gruffis Build-Umgebung) |
| Geprüft | `checks.x86_64-linux.openwrt-cubbi` (`tests/openwrt-cubbi.nix`): erster Start, dann Router, dann wieder Uplink, in einer VM |
| Installiert | am 2026-12-21 aus RutOS mit dem Factory-Image (siehe [Flashen](#flashen)); spätere Images mit `sysupgrade -n` |
| Gerät | hwver 0202, Teltonikas U-Boot 3.0 r16279, RutOS 7.21.3 liegt weiter auf dem zweiten Firmware-Satz (`rootfs_1`, mtd17) |
| Zugang | OpenSSH, nur gustos Schlüssel (`hosts/gusto/ssh/cubbi.homelab.example.pub`, `ssh cubbi`), aus der lan-Zone: der Port zu gruffi und in der Router-Rolle das private Netz. LuCI über HTTPS von dort; sein Let's-Encrypt-Zertifikat gilt für den Mesh-Namen `cubbi.peer.homelab.example`. Beides auch über das Mesh für die Admin-Geräte, siehe [Notfallzugang](#notfallzugang-netbird) |
| Secrets | die WLAN-Schlüssel (`wifi_psk_*`) aus `openwrt/gruffi/secrets.yaml`, geteilt mit gruffi und den APs; `root_password_hash` und `sim_pin` (die PIN der SIM) aus `openwrt/cubbi/secrets.yaml` (sops) – angelegt von Claude Code (#1412); ohne sie bricht `gen-files.sh` ab. Das Root-Passwort ist das 1Password-Login „cubbi root“, roots SSH-Schlüssel der 1Password-Schlüssel „cubbi.homelab.example“ |

## Dateien

| Datei | Inhalt |
| --- | --- |
| `openwrt/cubbi/uci.nix` | Die Einstellungen beider Rollen: Ports, Transfernetz, Modem, die Netze der Router-Rolle mit gruffis Adressen und Pools, Zonen, die WLANs (bis zur Router-Rolle aus), die Einstellungen von `travelctl role` |
| `openwrt/travelctl/files/travelctl` | Der Rollen-Schalter (`travelctl role`), installiert als `/usr/sbin/travelctl`: nur das Skript, ohne Daemon, Hotplug-Hook und DNS-Pakete von travelctl |
| `openwrt/cubbi/gen-files.sh` | `files/` des Images: SSH-Schlüssel und sshd-Drop-in, das Erststart-Skript mit den Secrets aus sops, travelctl, der Collector |
| `openwrt/cubbi/config.seed` | Target, Paketauswahl (OpenSSH statt Dropbear, LuCI, QMI, Node Exporter, NetBird) |
| `openwrt/cubbi/build.sh`, `inner.sh` | Startet den Build auf ursalia (losgelöst, inkrementell, Stand in `/var/lib/openwrt-build/cubbi`); `build.sh log`, `build.sh fetch` |
| `openwrt/cubbi/quick-inner.sh` | `build.sh quick`, siehe [Bauen](#bauen) |
| `openwrt/cubbi/modem-watchdog`, `modem-watchdog.init` | siehe [Modem-Watchdog](#modem-watchdog) |
| `terraform/netbird/fallback-router.tf` | cubbis NetBird-Gruppe, Setup-Key und Policies |
| `openwrt/boardctl/` | das Paket `boardctl`, mit dem Baum gebaut (`config.seed`, `inner.sh`): LEDs für Netzart, Signal und SIM aus uqmi (OpenWrt hat keinen Auslöser dafür), dazu die Zustandsdatei für die [Empfangsmetriken](#metriken-und-zertifikat); seine Einstellungen (`modem`, je LED ein `led`) kommen aus `uci.nix`. Bis #2177 war das das Geräteskript `mobile-leds`; der Testbericht für openwrt/openwrt#27165 ist seit 2026-12-21 gepostet |
| `openwrt/uplink-speed/`, `openwrt/cubbi/uplink-speed.init` | Latenz jede Minute und der stündliche Speedtest, derselbe auf gruffi ([Geschwindigkeit und Latenz](#metriken-und-zertifikat)), beim ersten Start aktiviert |

## Rollen

Beide Rollen behalten das Modem als WAN (`wwan`, QMI auf `/dev/cdc-wdm0`; SIM mit PIN, der APN steht in `uci.nix`, nur IPv4 hinter CGNAT). Der WAN-Port behält das `wan`/`wan6` des Boards (DHCP) mit höherer Metrik, für einen Kabel-Uplink hinter dem Modem.

| | Uplink (Standard nach dem Flashen) | Router |
| --- | --- | --- |
| LAN1 | `uplink`: Transfernetz zu gruffi, das Inventar-Netz `home-uplink-backup` (`203.0.113.1/29`, gruffi `.2`), kein DHCP; NAT zum Modem | in der Bridge `br-private` |
| LAN2–LAN4 | ungenutzt | in `br-private` |
| Netze | – | `private`, `iot`, `guest` (die Zonen aus `openwrt/wlans.nix`) mit gruffis Adressen (`198.51.100.101`, `.194.1`, `.195.1`) und DHCP-Pools aus dem Inventar; nur IPv4 |
| WLAN | aus | die Heim-WLANs aus `openwrt/wlans.nix` auf 2,4 GHz (Kanal 6) und 5 GHz (Kanal 36) |
| Firewall | lan-Zone: `uplink` (und `private`, unten) | lan-Zone `private`; `iot` und `guest` nur DHCP und DNS zum Router und hinaus ins WAN |
| Node Exporter | auf allen Interfaces; die Zonen lassen nur `lan` und `mesh` herein | ebenso |

Die Router-Rolle übernimmt gruffis Gateway-Adressen, damit die Clients ihre Konfiguration behalten. Sie ist für den Fall gedacht, dass gruffi ausgefallen ist: Mit gruffi im selben Netz gäbe es zwei Gateways mit einer Adresse. Die Antworten des Nutzers vom 2026-12-16 (#1444) erweitern das: alle Netze von gruffi mit einem Trunk-Port und gruffis DHCP-Reservierungen, und VRRP zwischen gruffi und cubbi, damit die Gateway-Adressen von selbst wandern. Beides ist noch nicht gebaut; siehe [Offen](#offen).

## Umschalten

```
travelctl role status
travelctl role router
travelctl role uplink
```

Ein Wechsel ändert nur uci (`disabled` der Interfaces, die Ports von `br-private`, `disabled` der WLANs) und lädt netifd, WLAN, dnsmasq, fw4 und den Exporter neu: kein Flashen, kein Neustart. Die Rolle steht in `travelctl.role.mode` und übersteht einen Neustart. Der Schalter gehört seit dem 2026-12-16 zu `travelctl` (`openwrt/travelctl`, das Werkzeug des Reiserouters chummi; Antwort 1b in #1444); bis dahin war er ein eigenes `fallbackctl`. Das Board hat keinen Modus-Schalter; DIN1 könnte später einer werden (#1412: erst messen).

## Notfallzugang (NetBird)

cubbi ist ein eigener NetBird-Peer (`cubbi`, admin/nixlab#2178), in beiden Rollen. Mit seinem eigenen 5G-Uplink bleibt er erreichbar, wenn gruffi oder die Glasfaser ausfällt, also genau dann, wenn die Router-Rolle eingeschaltet wird. Die Admin-Geräte erreichen ihn mit SSH, LuCI und Ping, ursalia für [Metriken und Zertifikat](#metriken-und-zertifikat), sonst niemand (`terraform/netbird/fallback-router.tf`). cubbi selbst erreicht nichts im Mesh, leitet nichts zwischen dem Mesh und seinen Netzen weiter und nutzt das DNS des Mesh nicht (`--disable-dns`).

NetBird nimmt Verkehr auf `wt0` vor den Firewall-Zonen von OpenWrt an, also entscheiden seine Policies, wer hineinkommt; die Zone `mesh` in `uci.nix` hält dieselben Grenzen als zweite Linie. Beigetreten und getestet am 2026-12-22 über die 5G-Leitung: direkt (Peer-to-Peer) von gusto mit rund 45 ms, nach einem Neustart in unter 2 Minuten wieder im Mesh, NetBird belegt etwa 54 MB der 256 MB RAM.

Der Beitritt geschieht von Hand, einmal pro Flash: `sysupgrade -n` löscht NetBirds Zustand. `just netbird-key-cubbi` ausführen (Setup-Key in der Zwischenablage, einmalig, 24 h gültig), dann den Beitrittsbefehl aus `terraform/netbird/fallback-router.tf`; den alten Peer vorher in NetBird löschen, sonst bekommt der neue einen anderen Namen.

## Metriken und Zertifikat

Beides kommt von ursalia über das Mesh (Policy `ursalia-to-cubbi`: tcp 9100, 443 und 22), braucht also keinen Port an gruffi und läuft weiter, wenn gruffi ausfällt.

- **Metriken:** vmagent fragt den Node Exporter einmal pro Minute ab (`hosts/ursalia/scrape-openwrt.nix`), etwa 1 GB im Monat über die SIM, die eine Flatrate hat. cubbi steht im Dashboard „Hosts Overview“; `TargetDown` meldet es nach 15 Minuten ohne Antwort.
- **Empfang:** die Modem-Schleife von boardctl (`boardctl daemon modem`, Dienst `boardctl`) fragt das Modem einmal pro Minute (nur solange `wwan` oben ist) und legt RSRP, RSRQ, RSSI, SNR, Funktechnik, Anbieter, Registrierung, die LTE-Zelle (eNodeB, Zelle, Tracking Area) und den Zustand der SIM in `/var/run/boardctl/modem` ab, dazu die Rolle von `travelctl`; `openwrt/cubbi/cellular.lua` exportiert sie als `nixlab_cellular_*` (die Zelle als `nixlab_cellular_cell_global_id`, eNodeB × 256 + Zelle). Das Dashboard „Mobile connection“ zeigt sie zusammen mit SIM 1/2 (welchen Slot das Board mit dem Modem verbindet; den anderen sieht es nicht) und dem Verkehr von `wwan0` pro Tag und über 30 Tage. Alarme: `CellularDown` (nur in der Uplink-Rolle), `CellularNotRegistered`, `CellularSignalWeak`, `CellularSignalNoisy`, `CellularReadStale` ([Monitoring](../../operate/explanation/monitoring.md)). In der Router-Rolle ist das Modem cubbis einziger Weg nach draußen, daher zeigt sich ein Ausfall dort als `TargetDown`, weil die Metriken über dieselbe Leitung laufen.
- **Geschwindigkeit und Latenz:** `uplink-speed` (`openwrt/uplink-speed`, dasselbe auf [gruffi](gruffi.md#metriken)) pingt einmal pro Minute `speed.ffmuc.net` (Freifunk München) und misst dort einmal pro Stunde die Geschwindigkeit, zu einer zufälligen Minute von 5 bis 24 (gruffi: 35 bis 54, die beiden testen also nie gleichzeitig): 10 s Download, 5 s Upload, mit 4 Verbindungen über `wwan0`. Bei 168 Mbit/s Download und 91 Mbit/s Upload (2026-12-22) bewegt ein Test 246 MB, rund 177 GB im Monat, über eine Flatrate. In der Routerrolle misst es nicht. Anhalten mit `/etc/init.d/uplink-speed stop`, dauerhaft mit `disable`. Die Metriken heißen `nixlab_uplink_ping_*` und `nixlab_uplink_speedtest_*` und stehen auf den Dashboards „Mobile connection“ und „Internet lines“.
- **LuCI-Zertifikat:** `luci-cert-push` auf ursalia, siehe [Zertifikat für das LuCI eines OpenWrt-Geräts](../../network/how-to/luci-certificate.md). Der SSH-Schlüssel dafür darf nur `/usr/libexec/luci-cert-install` ausführen. Nach dem Flashen ist bis zum nächsten Lauf (alle 6 Stunden) wieder das selbstsignierte Zertifikat da; der Lauf braucht den NetBird-Beitritt und die neuen `sshHostKeys` im Inventar, ausgerollt auf ursalia.

## Modem-Watchdog

`/usr/sbin/modem-watchdog` (Dienst `modem-watchdog`) pingt einmal pro Minute `1.1.1.1` und `9.9.9.9` über das Interface des Modems; eine Antwort genügt. Nach 3 erfolglosen Runden startet er `wwan` neu, nach 5 weiteren löst er die Reset-Leitung des Modems (`modem_reset`) aus und startet `wwan` wieder, danach wartet er eine Stunde, bevor er von vorn beginnt. Am Gerät ausprobiert am 2026-12-22: Nach dem Reset verschwindet das Steuergerät des Modems und ist nach etwa 12 Sekunden wieder da; nach `ifdown wwan` stand die Verbindung nach knapp 4 Minuten wieder, und netifd allein brachte sie nach einem Reset innerhalb einer Minute nicht zurück. Jeden Schritt schreibt er ins Log (`logread -e modem-watchdog`), und er ruft nie `uqmi` auf, das das Modem während des Verbindungsaufbaus blockieren würde. Soll `wwan` absichtlich unten bleiben, vorher `/etc/init.d/modem-watchdog stop` ausführen.

## Bauen

| Befehl | Ergebnis |
| --- | --- |
| `PR_HEAD_EXPECTED=<commit> openwrt/cubbi/build.sh` | der volle Build auf ursalia, inkrementell; hinterlässt auch einen Image Builder dieses Baums |
| `openwrt/cubbi/build.sh quick` | ein Image aus diesem Image Builder mit den aktuellen `files/` und der aktuellen Paketliste, in Minuten. Kernel, PR-Kopf und Paketversionen bleiben die des vollen Builds |
| `openwrt/cubbi/build.sh fetch`, `fetch-quick` | die Images des einen oder des anderen nach `~/Downloads/cubbi` |

Einen offiziellen Image Builder für das Gerät gibt es nicht, solange openwrt/openwrt#27165 offen ist. Der eigene enthält nur Pakete aus dem vollen Build: Ein neues Paket in `config.seed` braucht erst einen vollen Build.

## Flashen

Spätere Images: `sysupgrade -n` mit dem Sysupgrade-Image, danach der NetBird-Beitritt. Ohne `-n` liefe das Erststart-Skript über die behaltene Konfiguration.

Die erste Installation aus RutOS, wie am 2026-12-21 gemacht (#1412):

1. In RutOS `mnf_info` (hwver, Seriennummer, MACs) und die U-Boot-Version lesen, die Konfiguration sichern. RutOS nicht aktualisieren.
2. OpenWrt kommt auf den ersten Firmware-Satz (mtd16), RutOS muss also vom zweiten laufen (`primaryboot` 1). Tut es das nicht, dieselbe RutOS-Version noch einmal über die Weboberfläche installieren, die den anderen Satz beschreibt (`sysupgrade` in der Shell lehnt Teltonikas Image ab).
3. Das Factory-Image ist ein rohes UBI-Image, das die Weboberfläche nicht annimmt. In der RutOS-Shell: `ubiformat /dev/mtd16 -y -f factory.ubi`, `primaryboot` auf 0 setzen und die Bootconfig-Blobs nach mtd2 und mtd3 schreiben, wie in [openwrt/openwrt@844bb4bf](https://github.com/openwrt/openwrt/commit/844bb4bfad84) beschrieben. Neu starten.
4. Dieses erste Image war ein reiner Build von openwrt/openwrt#27165; cubbis eigenes Image folgte mit `sysupgrade -n`.
5. Erster Start: Uplink-Rolle, `203.0.113.1` an LAN1, kein DHCP. Der Rechner braucht eine Adresse aus `203.0.113.0/29`.

### Hardware-Revisionen

Teltonikas Geräte unterscheiden sich nach `tlt-mnf,hwver`: unter 400 und ab 400. Ab 400 wandern Modem-Reset und -Strom auf shift_io 16/17, die SIM-Auswahl auf 20, die SIM-LEDs auf 18/19, die Power-LED auf 1, DOUT1 von shift_io 10 auf 0. openwrt/openwrt#27165 hat einen Device Tree; ein Kernel-Fixup schaltet die Knoten der anderen Revision nach `tlt-mnf,hwver` ab, gelesen aus dem `hwver=` von U-Boot. Das Rezept ist also für beide gleich. Dieses Gerät hat hwver 0202, die Belegung unter 400.

### U-Boot v2.27

Teltonikas U-Boot v2.27 startet ein FIT-Image nur über eine `conf_mdtb@N`-Konfiguration; ein Image ohne sie startet nicht ([openwrt/openwrt#25916](https://github.com/openwrt/openwrt/issues/25916)). openwrt/openwrt#27165 baut sie. Images von vor diesem PR oder von main ohne ihn können ein Gerät mit U-Boot v2.27 in der Recovery-Schleife lassen. Der U-Boot dieses Geräts nennt sich 3.0 (r16279, 2026-03-20) und hat die Auswahl `conf_mdtb@N` ebenfalls, obwohl er mit RutOS 7.21.3 kam: Nur ein Image aus openwrt/openwrt#27165 startet darauf.

## Zurück zu RutOS

- RutOS 7.21.3 liegt noch auf dem zweiten Firmware-Satz (mtd17); um es zu wählen, muss die Bootconfig wieder auf diesen Satz zeigen.
- Teltonikas U-Boot hat eine Web-Recovery: den Reset-Knopf beim Einschalten länger als 5 Sekunden halten (es gibt auch eine Obergrenze), an einem LAN-Port eine feste Adresse aus `192.168.1.0/24` setzen und unter `http://192.168.1.1` ein RutOS-Image hochladen. Aus der U-Boot-Binärdatei gelesen, noch nicht ausprobiert.
- Sicherungen liegen auf gusto in `~/.local/share/rutx50/`: die RutOS-Konfiguration und ein roher Abzug der MTD-Partitionen ohne die beiden Firmware-Sätze, beide vom 2026-12-21. Sie enthalten Geheimnisse und existieren nur dort.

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

- gruffis Seite von VRRP: keepalived, der Trunk auf `lan8`, echte Adressen neben den virtuellen (#1445).
- IPv6 zum LAN in der Router-Rolle.
