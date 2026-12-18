# Netzwerk

- **NetBird-Mesh** (`192.0.2.0/24` und `2001:db8:203:0::/64`, Peer-Namen unter `peer.homelab.example`): Control Plane auf grammi, Login über Pocket ID. Private Range (RFC 1918) statt CGNAT, weil tailscaled Pakete aus 100.64/10 verwarf, solange beide Clients parallel liefen; ein Umnummerieren würde heute jeden Peer verschieben.
- **Gruppen:** `servers` (alle Hosts außer cuckoosegg), `hackspace-devices`, `remote-devices` (gw-remote, [Standort-Gateway](site-gateway.md)), `admin-workstations` (MacBook), dazu Personengruppen aus Pocket ID.
- **Heim-LAN** (`198.51.100.0/24`): Route über ursalia (Metrik 100), die beiden Apple TVs als Rückfall (Gruppe `home-routers`, Metrik 200, eigener Setup-Key per `just netbird-router-key`, keiner Person zugeordnet, in keiner Policy); für Gruppe `home-lan`, nicht für Geräte, die schon zu Hause sind (Posture-Check `not-at-home`). Rosenpass ist im ganzen Mesh dauerhaft aus (seit 2026-10-24, upstream abgekündigt, siehe [macOS-Hosts](../../hosts/explanation/macos-hosts.md#netbird-auf-den-beiden-macs)); „Quantum-Resistance“ in der App der Apple TVs gehört ebenfalls aus.
- **Reiserouter** (Mudi 7, GL.iNet GL-E5800): Peer `mudi7`, Gruppe `travel-routers`, eigener Setup-Key per `just netbird-key-mudi7`, keiner Person zugeordnet und vorerst in keiner Policy. Das OpenWrt-Paket liefert nur NetBird 0.24.3; das Binary wird von Hand gegen das `linux_arm64`-Release in der Mesh-Version getauscht (`terraform/netbird/travel-router.tf`).
- **TECHO5** (Echo Show 8 mit der TECHO5-Firmware, vorerst das Testgerät „TECHO5 Test“): Gruppe `techo5`, eigener Setup-Key per `just netbird-key-techo5`, einzufügen auf der Setup-Seite des Geräts (Network → NetBird), keiner Person zugeordnet. Home Assistant erreicht die ESPHome-API (TCP 6053), `admin-workstations` Setup-Seite (TCP 8181), SSH und Ping; mehr lässt die Firewall von TECHO5 aus dem Mesh ohnehin nicht herein, DNS und Routen aus dem Mesh nimmt das Gerät nicht an. Als oft ausgeschaltetes Testgerät nicht in den erwarteten Peers gezählt (`terraform/netbird/techo5.tf`).
- **Anbindung von ursalia:** seit 2026-11-02 per 2,5G-Kabel (`enp46s0`, `hosts/ursalia/lan.nix`) ins Hauptnetz des Heim-LANs, DHCP ohne Reservierung. Das WLAN (Intel AX211, `modules/home-wifi.nix`) ist aus: Am Flint 4 scheiterte die Anmeldung, weil das 5-GHz-Netz SAE H2E ankündigt und wpa_supplicant dafür die Passphrase in der eigenen Konfiguration braucht, die per `ext_password` aber nicht dort steht („SAE: Could not find PT for group 19“). Ein WLAN als Reserve neben dem Kabel ist bewusst weggelassen: Beide Verbindungen gleichzeitig aktiv hat NetBird auf der M720q schlecht vertragen.
- **Anbindung von zorlock:** ebenfalls WLAN (`en1`, Broadcom); `hosts/zorlock/wifi.nix` stellt sicher, dass `homelab` als bevorzugtes Netz eingetragen ist (`networksetup`, fügt nur hinzu, Passwort per sops in `hosts/zorlock/wifi.yaml`). nix-darwin hat kein WLAN-Modul; die Bandwahl bleibt bei macOS.
- **Exit-Nodes und IPv6:** aldrin und zummi als Exit-Nodes für die Gruppe `exit-nodes`; das Mesh ist Dualstack (`2001:db8:203:0::/64`) – siehe [Exit-Nodes & IPv6](#exit-nodes).
- **Hackspace:** Route über cuckoosegg für `hackspace-access`. cuckoosegg selbst darf nur grammis Ingest (TCP 8437, vmauth: nur schreiben, nur als es selbst) erreichen und nur vom MacBook per SSH erreicht werden.
- **Hackspace-Namen pro Gerät:** Die Domain-Resource `hackspace-names` (`*.internal.hackspace.example`, seit 2026-11-13) gibt `hackspace-access`-Geräten außerhalb des Hackspaces die interne Sicht des Hackspace-Routers: A-Records und ULAs statt nur öffentlicher GUAs. Der NetBird-Client schickt die Anfragen an den DNS-Forwarder auf cuckoosegg und routet jede Antwort-Adresse, IPv4 wie IPv6, über cuckoosegg. Standardmäßig ausgewählt; abschalten im Networks-Menü oder mit `netbird networks deselect hackspace-names`, dann gilt wieder die öffentliche Sicht. Im Hackspace selbst greift der Posture-Check `not-in-hackspace`. Die Apex `internal.hackspace.example` bleibt öffentlich. cuckoosegg nimmt DNS nur per DHCPv4 vom Hackspace-Router an, nicht aus Router Advertisements – ein zweites Gerät in VLAN 10 kündigt sich dort als DNS-Server an und liefert keine A-Records.
- **Notzugang bei totem Mesh** (grammi weg, gusto aus dem Mesh): für die Hosts mit öffentlicher Adresse (aldrin, grammi, zummi) über admin auf dem öffentlichen Namen des Hosts zu seiner eigenen Mesh-Adresse springen, `ssh -i ~/.ssh/pub/<host>.homelab.example.pub -J admin@<host>.homelab.example root@<eigene nb-mesh-Adresse>` (die Adresse: `ip -4 -o addr show dev nb-mesh` als admin). root kommt hinein, weil die Verbindung auf der Mesh-Adresse ankommt (`modules/ssh.nix`); ein funktionierendes Mesh braucht es nicht, nur die Adresse noch auf `nb-mesh` – also nicht nach einem Neustart während des Ausfalls. Dann: Provider-Konsole (realtox: aldrin, grammi; IONOS: zummi) mit dem root-Passwort aus `just root-password-show <host>`. Beides am 2026-11-15 geprobt. Tailscale, der frühere Notzugang, ist seit [nixlab#360](https://github.com/admin/nixlab/issues/360) weg.

## Exit-Nodes & IPv6 { #exit-nodes }

aldrin und zummi sind Exit-Nodes: Ein Client kann seinen gesamten Verkehr, IPv4 und IPv6, durch einen der beiden schicken und erscheint im Internet dann mit dessen öffentlicher Adresse. Die beiden stehen bei verschiedenen Providern (realtox in Düsseldorf, IONOS in Berlin), daher zwei getrennte Routen statt einer HA-Route – der Client wählt den Ausgang. Konfiguration: `terraform/netbird/exit-nodes.tf` (Routen, Policy) und `modules/netbird-exit-node.nix` (Hosts); welche Hosts Routen bekommen, folgt aus `services.netbirdExitNode.enable` über `lib/host-roles.json`.

<figure class="nx-diagram">
<svg viewBox="0 0 680 420" role="img" aria-label="Ein Client der Gruppe exit-nodes schickt seinen gesamten IPv4- und IPv6-Verkehr durch den NetBird-Tunnel entweder an aldrin oder an zummi; der Exit-Node maskiert ihn auf seine öffentlichen Adressen bei realtox bzw. IONOS" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-teal rect{fill:#e1f5ee;stroke:#0f6e56}.nx-teal .nx-t{fill:#04342c}.nx-teal .nx-s{fill:#0f6e56}.nx-blue rect{fill:#e6f1fb;stroke:#185fa5}.nx-blue .nx-t{fill:#042c53}.nx-blue .nx-s{fill:#185fa5}.nx-coral rect{fill:#faece7;stroke:#993c1d}.nx-coral .nx-t{fill:#4a1b0c}.nx-coral .nx-s{fill:#993c1d}</style>
<text class="nx-t" x="16" y="24">Exit-Nodes: ein Client, zwei Ausgänge</text>
<text class="nx-s" x="16" y="42">Der Client wählt einen der beiden, v4 und v6 immer zusammen</text>
<text class="nx-s" x="86" y="72" text-anchor="middle">Client</text>
<text class="nx-s" x="266" y="72" text-anchor="middle">NetBird-Mesh</text>
<text class="nx-s" x="446" y="72" text-anchor="middle">Exit-Node</text>
<text class="nx-s" x="596" y="72" text-anchor="middle">Internet als</text>
<path class="nx-line" d="M156 180 H176"/><path class="nx-line" d="M170 176 L176 180 L170 184"/>
<path class="nx-line" d="M356 180 H366 V120 H376"/><path class="nx-line" d="M370 116 L376 120 L370 124"/>
<path class="nx-line" d="M366 180 V240 H376"/><path class="nx-line" d="M370 236 L376 240 L370 244"/>
<path class="nx-line" d="M516 120 H528"/><path class="nx-line" d="M522 116 L528 120 L522 124"/>
<path class="nx-line" d="M516 240 H528"/><path class="nx-line" d="M522 236 L528 240 L522 244"/>
<a data-target="exit-nodes-use" tabindex="0" role="link" class="nx-teal"><rect x="16" y="145" width="140" height="70" rx="8" stroke-width="1"/><text class="nx-t" x="86" y="168" text-anchor="middle">Client</text><text class="nx-s" x="86" y="185" text-anchor="middle">Gruppe exit-nodes</text><text class="nx-s" x="86" y="202" text-anchor="middle">App oder CLI</text></a>
<a data-target="mesh-ipv6" tabindex="0" role="link" class="nx-gray"><rect x="176" y="135" width="180" height="90" rx="8" stroke-width="1"/><text class="nx-t" x="266" y="159.5" text-anchor="middle">WireGuard-Tunnel</text><text class="nx-s" x="266" y="176.5" text-anchor="middle">192.0.2.0/24</text><text class="nx-s" x="266" y="193.5" text-anchor="middle">2001:db8:203:0::/64</text><text class="nx-s" x="266" y="210.5" text-anchor="middle">0.0.0.0/0 + ::/0</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-blue"><rect x="376" y="90" width="140" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="446" y="108" text-anchor="middle">aldrin</text><text class="nx-s" x="446" y="125" text-anchor="middle">exit-aldrin</text><text class="nx-s" x="446" y="142" text-anchor="middle">NAT44 + NAT66</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-blue"><rect x="376" y="210" width="140" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="446" y="228" text-anchor="middle">zummi</text><text class="nx-s" x="446" y="245" text-anchor="middle">exit-zummi</text><text class="nx-s" x="446" y="262" text-anchor="middle">NAT44 + NAT66</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-coral"><rect x="528" y="90" width="136" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="596" y="108" text-anchor="middle">realtox</text><text class="nx-s" x="596" y="125" text-anchor="middle">203.0.113.11</text><text class="nx-s" x="596" y="142" text-anchor="middle">2001:db8:11::2</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-coral"><rect x="528" y="210" width="136" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="596" y="228" text-anchor="middle">IONOS</text><text class="nx-s" x="596" y="245" text-anchor="middle">203.0.113.10</text><text class="nx-s" x="596" y="262" text-anchor="middle">2001:db8:10::1</text></a>
<a data-target="exit-nodes-who" tabindex="0" role="link" class="nx-gray"><rect x="16" y="300" width="204" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="118" y="318" text-anchor="middle">Wer darf</text><text class="nx-s" x="118" y="335" text-anchor="middle">Pocket-ID-Gruppe exit-nodes</text><text class="nx-s" x="118" y="352" text-anchor="middle">Policy → exit-node-access</text></a>
<a data-target="exit-nodes-use" tabindex="0" role="link" class="nx-gray"><rect x="238" y="300" width="204" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="318" text-anchor="middle">Auswahl im Client</text><text class="nx-s" x="340" y="335" text-anchor="middle">skip_auto_apply: aus, bis gewählt</text><text class="nx-s" x="340" y="352" text-anchor="middle">ein Schalter für v4 und v6</text></a>
<a data-target="exit-nodes-monitoring" tabindex="0" role="link" class="nx-gray"><rect x="460" y="300" width="204" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="562" y="318" text-anchor="middle">Zähler → Grafana</text><text class="nx-s" x="562" y="335" text-anchor="middle">nftables, postrouting</text><text class="nx-s" x="562" y="352" text-anchor="middle">Homelab / NetBird</text></a>
<text class="nx-s" x="16" y="390">Ohne Auswahl ändert sich nichts: der Client geht wie bisher über seinen eigenen Anschluss ins Internet.</text>
<text class="nx-s" x="16" y="406">Das Overlay ist ULA; die öffentlichen Adressen kommen erst per Masquerade auf dem Exit-Node dazu.</text>
</svg>
</figure>

### Wer darf { #exit-nodes-who }

Die Pocket-ID-Gruppe `exit-nodes`. Jemand kommt dazu, indem man ihn in Pocket ID (auth.homelab.example) in die Gruppe aufnimmt; der [Gruppensync](access.md#group-sync) überträgt die Mitgliedschaft innerhalb einer Minute auf die NetBird-Gruppe gleichen Namens und damit auf alle Geräte der Person. Die Policy `exit-nodes` erlaubt nur dieser Gruppe den Weg in die Zugriffsgruppe `exit-node-access` der Routen. Bewusst nicht alle: Wer den Exit-Node nutzt, tritt mit der Adresse des Servers auf.

### Benutzen { #exit-nodes-use }

Die Routen sind auf jedem Gerät der Gruppe vorhanden, aber aus (`skip_auto_apply`), bis man eine auswählt – in der NetBird-App unter „Exit Node“ bzw. „Networks“, oder per CLI:

```bash
netbird networks select exit-aldrin
```

```bash
netbird networks deselect exit-aldrin
```

Pro Exit-Node gibt es zwei Routen, `exit-aldrin` (`0.0.0.0/0`) und `exit-aldrin-v6` (`::/0`). Ein Client ab 0.81 koppelt sie über den Namen und zeigt sie als einen Eintrag „0.0.0.0/0, ::/0“: Ein Schalter verlegt v4 und v6, kein IPv6 läuft am Exit-Node vorbei über den eigenen Anschluss. Prüfen lässt sich das mit `curl -4 ifconfig.co` und `curl -6 ifconfig.co`.

### Auf den Hosts { #exit-nodes-hosts }

Routing und NAT richtet der NetBird-Client selbst ein: Masquerade für v4 (NAT44) und v6 (NAT66) auf die öffentlichen Adressen des Hosts, die ACL der Policy in seiner eigenen nftables-Tabelle. `modules/netbird-exit-node.nix` schaltet zusätzlich das Forwarding für beide Familien ein, damit es nicht vom Client abhängt. Reverse-Path-Filter bleibt „strict“.

**Forwarding wird gefiltert** (`modules/forwarding.nix`, #311), auf jedem Host, der routet – aldrin, zummi, ursalia, cuckoosegg: Die Forward-Kette der NixOS-Firewall verwirft standardmäßig und lässt neue Verbindungen entlang der Paare durch, die die jeweilige Rolle nennt, dazu DNAT-Portweiterleitungen und ICMPv6 (außer ins nb-mesh, siehe die Sperrkette unten) (Exit-Node: nb-mesh → öffentliche Schnittstelle; Routing-Peer: nb-mesh → LAN; dazu auf aldrin der gw-remote-Container ins Internet und auf ursalia die Podman-Bridge). Eine eigene Sperrkette verwirft alles Neue *ins* nb-mesh von jeder anderen Schnittstelle, ICMPv6 eingeschlossen. Warum: NetBirds Forward-Kette prüft nur Verkehr, der aus dem Mesh kommt, und NetBird maskiert Verkehr von außen ins Mesh als den routenden Host – vor dem Filter erreichte ein Gerät im Heimnetz, im Hackspace oder direkt im Provider-Netz mit einer einzigen Route die Mesh-Peers als dieser Host (mit einem Namespace-Nachbarn auf allen vier Hosts gezeigt). `just test-vm forwarding` prüft das Modul in VMs, `just forward-probe <host>` wiederholt den Nachbar-Test auf dem laufenden Host.

Warum NAT66 und keine öffentlichen Adressen für die Clients: Die Overlay-Adresse eines Clients gilt im ganzen Mesh, unabhängig vom Exit-Node – eine GUA aus aldrins Netz würde über zummi mit fremder Absenderadresse hinausgehen. Außerdem hat keiner der beiden ein geroutetes Präfix: aldrins /64 ist on-link, zummi hat eine /128.

### Dualstack im Mesh { #mesh-ipv6 }

Seit 2026-10-25 ist das ganze Mesh Dualstack. Jeder Peer bekommt neben seiner Adresse aus `192.0.2.0/24` eine aus der ULA `2001:db8:203:0::/64` (`ipv6_enabled_groups` = All, `terraform/netbird/main.tf`). Peer-Namen unter `peer.homelab.example` und die Dienstnamen (`garage-ui`, `dokumente`, `doku`, `ollama`, `acme`, `terraform/netbird/mesh-services.tf`) haben AAAA neben A; NetBird liefert AAAA nur an Peers, die selbst v6 haben. Die Apple TVs (Client 0.66) bleiben bei v4.

Die Range steht überall neben `192.0.2.0/24`: root-SSH (`modules/ssh.nix`), CrowdSec-Whitelist, Doku-Site, garage-ui auf aldrin, Paperless und Samba auf ursalia, Traefiks `trustedIPs` auf grammi, Caddy auf zorlock. `admin-peers.json` führt pro Gerät v4 und v6. Wer eine neue Allowlist für das Mesh anlegt, trägt beide Ranges ein.

Wechseln die Gruppen in `ipv6_enabled_groups`, vergibt NetBird neue v6-Adressen. Die AAAA-Einträge der Dienste liest Tofu beim Plan; nach so einem Wechsel oder für einen neu registrierten Peer braucht es deshalb ein zweites `just netbird-apply`.

### Monitoring { #exit-nodes-monitoring }

Jeder Exit-Node zählt den weitergeleiteten Verkehr je Familie und Richtung in einer eigenen nftables-Tabelle und gibt ihn als `netbird_exit_node_bytes_total` / `netbird_exit_node_packets_total` an den node_exporter. Im Dashboard „Homelab / NetBird“ zeigt der Abschnitt „Exit nodes“ Durchsatz und Volumen. Die Zähler hängen an `postrouting`, nicht an `forward`: Der NetBird-Client setzt `iifname nb-mesh accept` an den Anfang jeder fremden Forward-Chain, Zähler dahinter würden nie erreicht.

### Provider aus PR #215 { #netbird-provider-pr215 }

Der veröffentlichte NetBird-Provider (bis v0.0.11) kennt `ipv6_enabled_groups` und `network_range_v6` nicht und setzt sie bei jedem Apply der Account-Settings zurück ([#243](https://github.com/netbirdio/terraform-provider-netbird/issues/243)). Bis [PR #215](https://github.com/netbirdio/terraform-provider-netbird/pull/215) veröffentlicht ist, baut `pkgs/terraform-provider-netbird.nix` den Provider aus v0.0.11 plus diesem PR, und `terraform/netbird/env.sh` setzt ihn per `dev_overrides` ein; Tofu warnt deshalb bei jedem Lauf. Rückbau: Paketdatei, ihre Zeilen in `pkgs/default.nix` und in `ownPlatforms` (`flake.nix`) und Block in `env.sh` entfernen, `tofu init -upgrade` ([offener Punkt](../../project/open-items.md)).

## DNS mit AdGuard Home { #adguard }

AdGuard Home auf ursalia (`hosts/ursalia/adguardhome.nix`, seit 2026-11-01) filtert DNS für das Heim-LAN und für alle Personengeräte im Mesh. Upstream ist dieselbe DoT-Verbindung zu Freifunk München wie auf allen Hosts. Ausgewählt gegen Pi-hole (kann kein DoT zum Upstream ohne Zusatzdienst) und Technitium (Konfiguration nur über UI/API, liegt in `/var/lib` statt in der Flake).

| Wer | Wie | Protokoll |
| --- | --- | --- |
| Heim-LAN | gruffi verteilt sich per DHCP selbst und leitet an ursalia weiter (außer mgmt, [gruffi](../../hosts/reference/gruffi.md)) | DNS auf 53 (per nftables auf 5354 umgeleitet), DoT/DoQ auf 853 (`dns.homelab.example`), DoH über nginx (`https://dns.homelab.example/dns-query`) |
| Personengeräte im Mesh (`homelab`, `homelab_admins`) | NetBird-Nameserver-Gruppe `adguard`, primär (`terraform/netbird/nameservers.tf`) | DNS auf 5354 über die Mesh-Adresse (Policies `to-dns-udp`/`to-dns-tcp`, nur ursalia); die Strecke läuft in WireGuard |
| Server, Apple TVs, cuckoosegg, Home Assistant | gar nicht – eigene Resolver-Policy bzw. der Router | – |

- **Port 5354 statt 53:** resolveds Stub belegt `127.0.0.53:53`, AdGuard kann daneben kein TCP auf `0.0.0.0:53` öffnen. Den Stub abschalten geht nicht (NixOS lässt `/etc/resolv.conf` auf ihn zeigen), feste Adressen bräuchten die Mesh-IP im Repo und `ip_nonlocal_bind` für den ganzen Host. Darum: AdGuard auf 5354, im LAN leitet nftables 53 dorthin um, die NetBird-Gruppe nutzt 5354 direkt. Auf ursalia selbst testen mit `dig @127.0.0.1 -p 5354`.
- **Mesh-Namen** (`peer.homelab.example`, die Zonen aus `mesh-services.tf`) beantwortet der NetBird-Client selbst, sie erreichen AdGuard nie.
- **Hackspace-Namen** (`*.internal.hackspace.example`) gehen, solange die Resource `hackspace-names` ausgewählt ist, an den Forwarder auf cuckoosegg statt an AdGuard – siehe oben.
- **Namen des Routers:** `doku.homelab.example`, `mqtt.homelab.example` und `.lan` gibt AdGuard an den Flint 4 weiter, nur für das LAN – siehe [unten](#adguard-router-names).
- **ursalia selbst** löst nicht über AdGuard auf, sondern direkt über den Router (DHCP-DNS ignoriert): ein Ausfall von AdGuard darf ursalias NetBird und die Route ins Heim-LAN nicht mitnehmen.
- **Konfiguration nur aus Nix** (`mutableSettings = false`): Änderungen in der UI sind nach einem Neustart weg. Die UI ist für Abfrageprotokoll (7 Tage), Statistik und kurzfristiges Freischalten.
- **Admin-UI** über `adguard.homelab.example`: Reverse Proxy mit SSO für `homelab_admins`, danach AdGuards eigener Login (Benutzer `admin`). Beides: Den Listener auf ursalia (Port 8096) erreichen außer dem Proxy auch die Admin-Workstations (alle Ports), und AdGuard soll nicht davon abhängen, dass die Policies so eng bleiben – ohne eigenen Login stünde es jedem offen, der den Port direkt anspricht.
- **Passwort:** Klartext nur in 1Password, ursalia bekommt nur den bcrypt-Hash (`hosts/ursalia/adguardhome.yaml`), den AdGuard beim Start in seine Konfiguration einsetzt. Neues Passwort: `just adguardhome-password`, in 1Password ablegen, committen, ursalia deployen.
- **Break-Glass** ohne Pocket ID und Proxy: `ssh -L 3020:127.0.0.1:3020 root@ursalia.peer.homelab.example`, dann `http://127.0.0.1:3020` mit dem Passwort aus 1Password.
- **Ausfall von ursalia im Mesh:** Die Nameserver-Gruppe hat FFMUC (`5.1.66.255`) als zweiten Server. NetBird fragt ihn, wenn AdGuard fehlschlägt oder nicht innerhalb von 2,5 s antwortet, ein Ausfall kostet also das Filtern, nicht die Namensauflösung. Von selbst weicht NetBird nicht auf das DNS des Geräts aus (macOS-Client 0.85.2, 2026-12-18). Ein ausgefallener Server rückt ans Ende der Liste, ein Client kann also nach der Rückkehr von ursalia ungefiltert bleiben, bis sich seine DNS-Konfiguration ändert oder NetBird neu startet. Im LAN übernimmt gruffi: Er leitet an AdGuard weiter und löst selbst auf, wenn es nicht antwortet (nixlab#105).
- **gruffi** verteilt sich selbst als DNS-Server und leitet an AdGuard weiter, mit der Client-Adresse als ECS (`openwrt/gruffi/uci.nix`). Für IPv6 hat ursalia eine feste Adresse im ULA des Heimnetzes, `<ULA-/64>::53` auf dem Kabel (aus `sites.home.ipv6Ula` und `ipv6SubnetId` abgeleitet, `hosts/ursalia/adguardhome.nix`). ursalia selbst übernimmt angekündigte DNS-Server weder per DHCPv4 noch per RA/DHCPv6.

### Namen des Routers: bedingte Weiterleitung { #adguard-router-names }

Manche Namen beantwortet der Router selbst mit einer LAN-Adresse (lokaler Eintrag), damit sie zu Hause direkt und auch ohne Internet funktionieren – etwa `mqtt.homelab.example` → Home Assistant. Seit AdGuard der DNS-Server im LAN ist, fragt kein Gerät mehr den Router direkt. AdGuard reicht diese Namen deshalb an den Router weiter (*Conditional Forwarding*), statt die Adressen selbst zu kennen:

```nix
upstream_dns = [
  "tls://dot.ffmuc.net"                                   # alles andere
  "[/doku.homelab.example/mqtt.homelab.example/lan/]198.51.100.1"  # diese Namen: der Router
];
```

- **Syntax:** `[/name1/name2/]server` gilt für die genannten Namen *und alle Unternamen*; der spezifischste Treffer gewinnt. `[/sub.name/]#` nimmt einen Unternamen wieder aus (zurück zum normalen Upstream).
- **Reihenfolge einer Anfrage:** Rewrites in AdGuard (hier nur `dns.homelab.example`) → Blocklisten → Cache → passender Upstream. Gefiltert wird also auch, was zum Router geht.
- **Warum Weiterleiten statt Rewrite:** Die Einträge bleiben an *einer* Stelle, im Router. Keine IP doppelt im Repo, Änderungen am Router wirken sofort – bis auf den Cache: AdGuard hält die Antwort für ihre TTL; ungeduldig: UI → Settings → DNS settings → Clear cache.
- **Nur fürs LAN:** Für die Mesh-Bereiche (`192.0.2.0/24`, `2001:db8:203:0::/64`) gibt es in AdGuard einen festen Client „NetBird mesh“ mit eigenen Upstreams – nur ffmuc. Eigene Upstreams eines Clients *ersetzen* die globale Liste ganz, die Weiterleitungszeile fehlt dort also. Ein Handy unterwegs bekommt für `mqtt.homelab.example` die öffentliche Antwort (Reverse Proxy) statt 198.51.100.168, das es dort nicht erreicht.
- **Reverse-Lookups** (PTR für private Adressen) gehen per `local_ptr_upstreams` ebenfalls an den Router, der die DHCP-Namen kennt; private PTR-Anfragen verlassen das Haus nie.

**Einen neuen lokalen Namen anlegen:**

1. Eintrag am Router (Flint 4) anlegen.
2. Den Namen in die Weiterleitungszeile in `hosts/ursalia/adguardhome.nix` aufnehmen, ursalia deployen. AdGuard weiß nicht von selbst, welche Namen der Router überschreibt – ohne diesen Schritt kommt im LAN die öffentliche Antwort.
3. Prüfen, im LAN und im Mesh:

```bash
dig +short mqtt.homelab.example @ursalia.peer.homelab.example -p 5354
```

Das Gegenstück in NetBird sind Nameserver-Gruppen mit `domains` (Match-Domains): dieselbe Idee eine Ebene höher, pro Peer-Gruppe statt pro Client-Adresse.

### Clients hinter gruffi: Client-Erkennung per ECS { #adguard-ecs }

Fragt ein Forwarder AdGuard im Auftrag seiner Clients, sieht AdGuard nur den Forwarder: Query-Log, Statistik, Regeln und Upstreams pro Client gelten dann für ihn. Für die Heimnetze, die über gruffis dnsmasq auflösen (nixlab#105, Option 4a′), nimmt AdGuard die Client-Adresse deshalb aus einem EDNS-Client-Subnet-Feld (ECS), das dnsmasq anhängt (`add-subnet=32,128`).

- **Gepatchtes AdGuard Home:** `use_client_addr_from_ecs` gibt es noch in keinem Release. ursalia betreibt AdGuard Home aus nixpkgs mit acht Patches (`pkgs/adguardhome-ecs/`, `pkgs.nixlab.adguardhome-ecs`). Das ist ein dauerhaftes Override, kein [Hotfix](../../operate/how-to/hotfix.md); nixlab#416 verfolgt, es zu entfernen, sobald AdGuard Home die Option selbst hat.
- **Nur von vertrauenswürdigen Absendern:** AdGuard glaubt ECS nur von `trusted_proxies` (Loopback für nginx und gruffis Adresse im Server-Netz) und nur mit Host-Präfix (`/32`, `/128`). ECS von allen anderen wird ignoriert und entfernt, ein Client kann sich also nicht als ein anderer ausgeben. gruffi muss genau von der vertrauenswürdigen Adresse aus senden (`server=<AdGuard>@<Adresse>`): Von jeder anderen Adresse erscheinen seine Anfragen als gruffi, nicht als die Geräte. gruffis dnsmasq braucht dazu `strip-subnet`, sonst reicht er ein ECS-Feld weiter, das der Client selbst mitgeschickt hat.
- **Nicht weitergereicht:** AdGuard entfernt das genutzte ECS-Feld vor dem Weiterleiten, LAN-Adressen kommen also nie bei ffmuc an. Ohne diesen Patch reicht AdGuard ECS unverändert weiter, auch bei ausgeschaltetem `edns_client_subnet` (gemessen, nixlab#105).
- **dnsmasq-Cache:** Mit `add-subnet` beantwortet dnsmasq 2.93 nichts aus seinem Cache. Zwischen Clients wird also keine Antwort geteilt, und jede Anfrage landet in AdGuards Log. `cachesize=0` ist nicht nötig.
- **Ratelimit je Client:** AdGuards `ratelimit` zählt den Absender, alles hinter gruffi teilte sich also ein Limit. Unser Patch 0008 zählt stattdessen den ECS-Client. Über dem Limit wird eine solche Anfrage nicht verworfen, sondern mit *truncated* (TC) beantwortet: Das Gerät fragt per TCP erneut, das nicht begrenzt ist, und bekommt eine gefilterte Antwort. Stilles Verwerfen sähe für gruffis dnsmasq wie ein Ausfall aus, die Wiederholung ginge an seinen ungefilterten Rückfall (gemessen 2026-12-10: bei einem Limit von 5 pro Sekunde 25 von 30 gleichzeitigen Anfragen). Das Limit bremst ein lautes Gerät also, sperrt es aber nicht aus.
- **Direkte Clients** (das Mesh, DoT/DoH, im Servernetz Anfragen an AdGuards Adresse) sind nicht betroffen.

**Credits:** Die Option stammt von elkrammer (Mauricio Massa), AdguardTeam/AdGuardHome#8571 ([0ebb59f](https://github.com/elkrammer/AdGuardHome/commit/0ebb59f02e9aa4593b2c64c61d34255beb6d2a0c), [1d449c0](https://github.com/elkrammer/AdGuardHome/commit/1d449c0460489a3affda5df80f6451bf6caf6b5f), [19e67b4](https://github.com/elkrammer/AdGuardHome/commit/19e67b4a25e6f92955551bfbddaffbc00fda4e1e)). Die Prüfung auf vertrauenswürdige Absender, die Host-Präfix-Regel und die Upstreams pro Client ([709e201](https://github.com/admin/AdGuardHome/commit/709e201890bdf0ea18516c422e224c265be0c78f), in #8571 gemergt) sowie das Entfernen vor dem Weiterleiten ([b18395b](https://github.com/admin/AdGuardHome/commit/b18395bd9b0ef862ec3dfd1303f77c7a3699ea68)) und von ECS nicht vertrauenswürdiger Absender ([7891212](https://github.com/admin/AdGuardHome/commit/7891212c64491928a488be88bd5c61ba470ee073)), beide elkrammer/AdGuardHome#2, sind von uns.

Weiter mit: [Zugriff](access.md).
