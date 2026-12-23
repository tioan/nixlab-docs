# Web Application Firewall

CrowdSec liest auf jedem Host die Access-Logs von nginx und Traefik und sperrt Adressen, die auffallen (`modules/crowdsec.nix`). Das geschieht im Nachhinein: Der eine Request, der eine Lücke ausnutzt, ist dann schon beim Dienst angekommen. Die WAF (Input `crowdsec-waf`, seit 2026-10-25) prüft jeden Request, bevor der Proxy ihn weiterreicht – mit CrowdSecs AppSec-Komponente, also derselben Engine, denselben Alerts und denselben Bans. Seit #4 (2026-11-16) läuft sie auf jedem Host mit öffentlicher Front Door (nginx auf zummi und aldrin, Traefik auf grammi) und, für die Listener des NetBird-Proxys mit öffentlichen Pfaden, auf ursalia.

## Aufbau

| Teil | Was es tut |
| --- | --- |
| AppSec (Teil von CrowdSec) | wertet die Regeln auf `127.0.0.1:7422` aus, erzeugt Alerts |
| nginx: OpenResty + Lua-Bouncer (`crowdsec-lua-bouncer`) | zummi, aldrin, ursalia: schickt in der Access-Phase jeden Request der gelisteten vhosts an AppSec und setzt die Antwort um; OpenResty ersetzt nginx (dasselbe NixOS-Modul, Lua eingebaut) |
| Traefik: CrowdSec-Plugin (`crowdsec-traefik-plugin`) | grammi: Middleware `waf` an den Routern, die sie nennen, als lokales Plugin geladen |
| Firewall-Bouncer | setzt Bans wie bisher in nftables um, auf allen Ports |

Das WAF-Modul (`services.crowdsecWaf`) und seine beiden Pakete kommen aus unserem öffentlichen Flake [admin/nixos-crowdsec-waf](https://github.com/tioan/nixos-crowdsec-waf) (Input `crowdsec-waf`, #327 Punkt 9), per Tag gepinnt und mit `just bump crowdsec-waf <tag>` angehoben. Es enthält keine Lab-Werte; der Host sagt, welche Namen hindurchgehen und wie. Seine neutralen Standards: die eigenen Regeln im Namensraum `local` (`ruleNamespace`), einzeln abschaltbar (`ownRules.noServerSideScripts.enable`, `ownRules.foreignStackProbing.enable`), Metriknamen ohne Präfix (`metricPrefix`), die Loopback-Whitelist (`neverBanLoopback`) und seine eigenen Pakete. `modules/waf-lab.nix` ergänzt den Lab-Teil: Namensraum `homelab` und Präfix `nixlab_` (Regelnamen, Ausnahmen, Alarme und Dashboards bleiben damit, wie sie waren), die Pakete über das Overlay des Flakes (`pkgs.nixlab.*`, aus den Dateien des Inputs gebaut, per `hotfix` erreichbar), den Bouncer-Schlüssel aus `hosts/<host>/waf.yaml` (sops) und die Metrik „AppSec antwortet“.

## Regeln

| Regeln | Phase | Folge (Block) |
| --- | --- | --- |
| `crowdsecurity/appsec-virtual-patching` – rund 200 Regeln für bekannte CVEs | in-band | 403 |
| `crowdsecurity/appsec-generic-rules` – `.env`, `.git`, SSTI, … | in-band | 403 |
| `homelab/no-server-side-scripts` – `.php`, `.asp(x)`, `.jsp`, `.cgi`, `/cgi-bin/` | in-band | 403 |
| `homelab/foreign-stack-probing` – `/wp-admin`, `/phpmyadmin`, `/actuator`, `/owa`, `.aws`, `.ssh`, … | in-band | 403 |
| Methoden-Allowlist pro Name (`allowedMethods`) | in-band | 403 |
| `crowdsecurity/appsec-crs` – OWASP Core Rule Set | out-of-band | kein Block; Ban, wenn der Bucket überläuft (Kapazität 5, alle 30 s leert sich ein Token) |

Die IP wird gesperrt, sobald zwei *verschiedene* In-Band-Regeln innerhalb von 60 s anschlagen (`crowdsecurity/appsec-vpatch`). Die beiden eigenen Regeln sind das grobe Netz unter den CVE-Regeln: Kein öffentlicher Dienst hier läuft mit PHP, ASP, JSP oder CGI.

## Modi, pro Name

`services.crowdsecWaf.mode` ist der Standard, `services.crowdsecWaf.hosts."<name>".mode` überschreibt ihn:

- **`block`**: In-Band-Treffer bekommen eine 403, Treffer füttern die Ban-Szenarien.
- **`detect`**: In-Band-Treffer werden mit „allow“ beantwortet und ihre Events verworfen – nichts wird blockiert, kein Ban-Szenario sieht sie; die Alerts bleiben (`cscli alerts list`). Jeder neue Name beginnt hier für eine Woche.

Die log-basierten HTTP-Szenarien aus `modules/crowdsec.nix` hängen nicht vom Modus ab.

Als welcher Name ein Request zählt: auf nginx der Server-Block, der ihn bedient (sein `server_name`) – für Modus, Ausnahmen und Zähler gleichermaßen. nginx wählt diesen Block ohne Rücksicht auf Groß- und Kleinschreibung, einen Punkt am Ende und den Port, und bleibt bei einem unbekannten Host (eine IP, ein erfundener Name) beim Block aus dem TLS-Servernamen; das Modul gibt AppSec den Namen dieses Blocks statt des Host-Headers, wie er kam. Bis #788 verglich AppSec den rohen Header, solche Requests an einen Namen in `detect` wurden also im Standardmodus des Hosts beurteilt – auf aldrin `block` – und ihre 403 unter dem Detect-Namen gezählt (#4). Bei Traefik passt ein Router nur auf seine eigenen Namen, die Frage stellt sich dort nicht.

Weder WAF-Treffer noch Log-Szenarien sperren die eigenen Adressen des Labs, die Mesh-Netze oder Loopback (Parser-Whitelists `homelab/lab-hosts` in `modules/crowdsec.nix` und, aus dem WAF-Modul, `homelab/loopback`; auf einem Host ohne WAF trägt `homelab/lab-hosts` Loopback selbst). Loopback zählt, weil der Firewall-Bouncer auch auf `lo` nach Quelladresse verwirft: Eine Sperre von `127.0.0.1` würde die Dienste des Hosts voneinander trennen.

## Ausnahmen

Alle pro Name, unter `services.crowdsecWaf.hosts."<name>"`:

- `exclusions = [ { rules = [ … ]; crsIds = [ … ]; paths/pathPrefixes/methods = [ … ]; } ]` – In-Band-Regeln (per Name) oder CRS-Regeln (per ID) nur für die passenden Requests abschalten.
- `allowedMethods = [ … ]` – jede andere Methode zählt wie ein Regeltreffer.
- `skipInspection = [ { pathPrefixes = [ … ]; methods = [ … ]; } ]` – nur nginx: Der Request geht gar nicht an AppSec (große Upload-Bodies; der Bouncer würde sie sonst ganz puffern). Bans gelten weiter.

| Name / Pfad | Behandlung | Grund |
| --- | --- | --- |
| `auth.homelab.example` (Pocket ID) | Block; CRS 931100 aus auf `/authorize` und `/api/oidc/token`; Methoden-Allowlist | native OIDC-Clients melden sich mit `redirect_uri=http://127.0.0.1:<port>` an; drei Wochen ohne Treffer auf einen echten Client |
| `mesh.homelab.example` Dashboard und `/oauth2/` (NetBird) | Block seit 2026-12-03, davor Detect ab 2026-11-16 | eine falsche Sperre trennt alle hinter dieser Adresse vom Mesh |
| NetBird API, gRPC, Relay | nie hinter der WAF | authentifizierter Maschinenverkehr |
| `s3.aldrin.homelab.example` (S3, `/nix-cache/`), `garage-ui`, `doku` | nicht hinter der WAF | signierte oder binäre Bodies bzw. nur im Mesh; Bucket-Whitelist aus #307 |
| `cloud.homelab.example` (OpenCloud) | Block; `no-server-side-scripts` aus auf `/remote.php`, `/status.php`, `/ocs/`; CRS 911100 aus für WebDAV-Methoden, PUT, PATCH und DELETE, CRS 942290 aus auf `/graph/`; POST/PUT/PATCH-Bodies auf `/remote.php/dav/`, `/remote.php/webdav/`, `/dav/`, `/data/` ungeprüft | die Sync-Clients nutzen ownClouds Pfade und WebDAV; Uploads mit `proxy_request_buffering off` |
| `mail.homelab.example` (Stalwart: OAuth-Login, JMAP) und `webmail.homelab.example` (Bulwark) | Detect ab dem ersten Deploy (mit #911), danach Block; webmail: CRS 911100 aus für PUT und DELETE unter `/api/auth/` (Bulwarks Session- und Token-Routen) und auf `/api/plugin-secrets` (Plugin-Zugangsdaten), POST-Bodies unter `/api/plugin-proxy` ungeprüft (Paperless-Uploads, #1169); mail: `no-server-side-scripts` und `foreign-stack-probing` aus auf `/jmap/download/`; POST-Bodies unter `/jmap` ungeprüft | Downloads tragen den Dateinamen des Anhangs im Pfad; Uploads bis 50 MB und Entwürfe mit HTML, das die Out-of-Band-CRS als XSS liest (#853, #695); Fehlalarme des CRS (out-of-band) abgeschaltet (#968): webmail 930120 unter `/api/auth/` (Refresh-Token im Cookie); mail 932115 bei `POST /api/auth`, 930120 bei `POST /auth/token`, 941370 unter `/jmap/download/`, 911100 für die DAV-Methoden unter `/dav/` |
| `karakeep.homelab.example` (Proxy-Listener von Karakeep) | Block; CRS 911100 aus für PUT, PATCH und DELETE unter `/api/v1/` | die REST-API (floccus, Apps) nutzt sie; sechs in einem Sync sperrten die Heimleitung (#544) |
| `openinvento.homelab.example` und `openinvento-dev.homelab.example` (Proxy-Listener von OpenInvento) | Block; CRS 911100 aus für PUT, PATCH und DELETE unter `/api/` | die App ändert und löscht über ihre REST-API |
| `readeck.homelab.example` (Proxy-Listener von Readeck) | Block, CRS in Band (siehe Hosts); CRS 911100 aus für PATCH und DELETE | Labels, Markierungen und Löschen nutzen sie; die Methoden-Allowlist gilt weiter (#571) |
| `miniflux.homelab.example` (Proxy-Listener von Miniflux) | Block; CRS 911100 aus für PUT und DELETE unter `/v1/` | die REST-API ändert und löscht damit Feeds, Einträge und Kategorien (#1556) |
| `short.homelab.example`, `fotos.homelab.example`, `grafana.homelab.example` (nur die Pfade öffentlicher Dashboards) | Block | öffentlich, ohne Login, in den Detect-Daten nur Scanner |
| ACME, MQTT 8883, Home-Assistant-App | nichts zu tun | DNS-01 / tls-alpn, reines TCP, und HA läuft über den NetBird-Proxy, nicht über diese Front Doors |

## Große Requests

Das Modul begrenzt die Arbeit, die AppSec pro Request leistet:

| Schutz (Input `crowdsec-waf`) | Wirkung |
| --- | --- |
| `crsMaxBodySize` (32 KiB) | die Out-of-Band-Regeln lesen größere Bodies nicht; Request-Zeile und Header werden weiter bewertet, und die In-Band-Regeln sehen den Body weiterhin |
| `alertMaxMatchedZones` (500) | trifft ein Request mehr Felder, entsteht kein Alert; er wird trotzdem abgewiesen (In-Band) bzw. zählt für eine Sperre. In den Regel-Metriken (`cs_appsec_rule_hits`) bleibt er sichtbar |
| Traefik `maxHeaderBytes` 32 KiB (`hosts/grammi/traefik.nix`) | Header so groß, wie nginx sie standardmäßig annimmt, statt Traefiks 1 MB |

Die In-Band-Regeln (Virtual Patching und generische Regeln) haben keine Body-Grenze unterhalb von AppSecs eigener von 10 MiB.

Ein Body über 10 MiB wird anhand seiner ersten 10 MiB beurteilt (`SetBodySizeExceededAction("partial")`). AppSec lehnt ihn standardmäßig ab, womit im Modus `block` jeder größere Upload über nginx eine 403 bekam – Fotos und Videos auf `fotos`, Importe in Readeck; im VM-Test mit 11, 40 und 150 MiB gemessen. Traefiks Plugin kürzt selbst auf 10 MiB, dort wurde nichts abgelehnt. Der Preis: Was hinter 10 MiB Füllbytes steht, wird nicht gesehen.

## Heimanschluss

Der Heimanschluss hat eine dynamische Adresse und wurde schon gesperrt: `http-crawl-non_statics` und `http-probing` erwischten eine Workstation bei `tofu apply` und den ersten nächtlichen Prebuild. Seit #444 (sobald ausgerollt) verwirft CrowdSec die Sperre für diese Szenarien (und `homelab/http-malformed-request`, dazu `http-admin-interface-probing`, seit der Test des öffentlichen Pfads der Webmail den Anschluss auf sunni gesperrt hat, #853, und `LePresidente/http-generic-401-bf`, seit sechs falsche Passwörter auf `/accounts/ClientLogin` von Miniflux den Anschluss auf ursalia gesperrt haben, #2003), wenn die Quelle die aufgelöste IPv4-Adresse ist oder im aufgelösten IPv6-Präfix liegt:

- gruffi hält einen dyndns-Namen auf den Adressen des Anschlusses (`uplinks.home.dyndnsName` in `inventory.json`; A die IPv4, AAAA gruffis eigene Adresse im delegierten Präfix). Der Name liegt in einer eigenen Zone `dyn.homelab.example`, delegiert per DNSControl: deSECs Mindest-TTL gilt pro Zone, 900 s für `homelab.example`, die dyndns-Zone bekommt eine niedrigere. Das Skript `openwrt/gruffi/ddns-home.sh` läuft, wenn die Leitung hochkommt, und alle 15 Minuten; sein deSEC-Token darf nur diese beiden Records schreiben (`terraform/desec-tokens`).
- Auf den öffentlichen Hosts löst eine Postoverflow-Whitelist (`modules/crowdsec-dynamic-allow.nix`) den Namen auf, wenn ein Szenario auslöst, und verwirft die Sperre, wenn die Quelle die A-Adresse ist oder im Präfix des AAAA liegt (`ipv6PrefixLength` aus dem Inventar). Scheitert der Lookup, gibt es keine Ausnahme.
- Die WAF weist schädliche Requests von zu Hause weiter mit 403 ab; nur die Sperre entfällt. Brute-Force-, CVE- und WAF-Szenarien sperren den Heimanschluss weiterhin, ein kompromittiertes Gerät zu Hause fällt also trotzdem auf. Keine LAPI-Allowlist: Die prüft in CrowdSec 1.7.8 auch AppSec und würde die Adresse dann gar nicht mehr in-band blocken.
- Nicht abgedeckt: die Community-Blocklist und von Hand gesetzte Sperren.
- Stalwart auf sunni sperrt selbst (Fehlanmeldungen, Scanner-Pfade wie `*.php*`), standardmäßig für immer. Seit #1019 hält dort ein Timer (`modules/stalwart-dynamic-allow.nix`) `AllowedIp`-Einträge für denselben Namen und dasselbe Präfix, je einen Tag gültig und verlängert, solange der Name auflöst. Stalwart kann nicht nach Grund ausnehmen: Fehlanmeldungen von zu Hause sperrt es also auch nicht. Ein Test von zu Hause mit `/jmap/x.php` sperrt den Anschluss nicht mehr aus Webmail, IMAP und Submission aus.

Metriken: `cs_node_wl_hits_ok_total{name="homelab/home-line"}` (verworfene Sperren), `nixlab_crowdsec_dynamic_allow_addresses{family}` pro Host, `nixlab_stalwart_dynamic_allow_entries{family}` auf sunni, `gruffi_ddns_in_sync` und Verwandte von gruffi. Alarme `CrowdsecHomeExemptionUnresolved`, `CrowdsecHomeExemptionStale`, `StalwartHomeExemptionMissing`, `StalwartHomeExemptionStale`, `GruffiDyndnsOutOfSync`, `GruffiDyndnsNotRunning`. Dashboard: Web & Security, Zeile „Home line exemption“.

## Ausfall

`services.crowdsecWaf.failOpen = true` (Standard): Ist AppSec nicht erreichbar oder antwortet nicht rechtzeitig, gehen Requests ungeprüft durch – Pocket ID, der NetBird-Login und die Sync-Clients sollen nicht mit CrowdSec ausfallen. Keiner der beiden Bouncer kann das pro Name entscheiden. Das Traefik-Plugin würde von sich aus blockieren, wenn AppSec oder die LAPI nicht erreichbar sind, und bis zum ersten Abruf der Sperren; das Modul schaltet all das ab.

Wie lange „rechtzeitig“ ist: `services.crowdsecWaf.appsecTimeout` (500 ms, das `APPSEC_PROCESS_TIMEOUT` des Bouncers) beim nginx-Bouncer; das Traefik-Plugin wartet `httpTimeoutSeconds` (10 s). Den teilt es mit dem vollen Abruf der Sperrliste, der mit 2 s auf grammi jede Minute scheiterte (2026-11-19); er bleibt deshalb beim Plugin-Standard, ein crowdsec-Neustart antwortet ohnehin sofort mit `connection refused`. Traefik hat keinen Zähler pro Request; es loggt `appsecQuery:unreachable` (ohne Router) für jeden Request, den es ungeprüft durchließ, und eine VictoriaLogs-Regel zählt das. Ein Request, zu dem AppSec kein Urteil abgab, zählt auf nginx als `result="unchecked"` (#413): Das Modul umhüllt den AppSec-Aufruf des Bouncers und wertet dessen Fehler-Rückgabe aus. Das deckt Zeitüberschreitung, nicht lauschendes AppSec (`connection refused`) und ein AppSec ab, das bei zu großem Body die Verbindung schließt. Eine 401 oder 5xx von AppSec liefert keinen Fehler und sieht bei fail open aus wie eine 200; die deckt die Probe ab. Mit `failOpen = false` werden dieselben Requests abgewiesen und zählen trotzdem als unchecked. Gemessen 2026-11-05..19: fast alle kamen, während crowdsec neu startete (nächtliches Hub-Index-Update um 00:01, Deploys) – meist `connection refused`, ein längerer Timeout hätte also nicht geholfen; AppSecs eigene Verarbeitung blieb auf jedem Host bei p99,9 unter 25 ms.

## Metriken und Alarme

| Metrik | Quelle |
| --- | --- |
| `nixlab_waf_requests_total{vhost, result="refused"\|"unchecked"\|"passed"}` | nginx, pro vhost, in der Log-Phase gezählt (`127.0.0.1:9932/metrics`, von vmagent abgeholt) |
| `nixlab_waf_appsec_duration_seconds` (Histogramm) | nginx, pro Host: wie lange der Bouncer auf AppSec wartete, Request-Body eingeschlossen; eine Zeitüberschreitung zählt mit ihrer vollen Wartezeit |
| `traefik_router_requests_total{code="403"}` auf `metrics-public`, `mesh-oauth2`, `mesh-oauth2-meta`, `mesh-dashboard` | Traefik auf grammi |
| `nixlab_waf_appsec_up` | Textfile-Writer `waf-appsec-up`, einmal pro Minute: AppSec antwortet auf seinem Port |
| `nixlab_waf_appsec_probe_ok` | derselbe Writer: eine harmlose Anfrage mit dem Bouncer-Key bekam eine 200 |
| `cs_appsec_reqs_total`, `cs_appsec_block_total`, `cs_appsec_rule_hits` | CrowdSec selbst |

Die Probe (`services.crowdsecWaf.probe.package`) schickt ihre Anfrage von `127.0.0.2` (`services.crowdsecWaf.probe.address`) mit dem Bouncer-Key des Hosts, den der Writer als systemd-Credential bekommt. CrowdSec versieht seine AppSec-Zähler mit der Absenderadresse der Verbindung (`source`), bei allem, was ein Bouncer weiterreicht, also `127.0.0.1`; vmagent verwirft die Serien mit der Adresse der Probe (`services.crowdsecWaf.probe.metricRelabelConfigs`), die Zähler zeigen also nur Bouncer-Traffic. Die Laufzeit-Histogramme tragen `source` ebenfalls und werden genauso gefiltert. Ohne Key (ein Host vor `just waf-key` oder eine nicht lesbare Key-Datei) öffnet die Probe nur eine TCP-Verbindung; `nixlab_waf_appsec_up` heißt dann „der Port nimmt Verbindungen an“, nicht „AppSec antwortet per HTTP“. Bei nicht lesbarem Key ist `nixlab_waf_appsec_probe_ok` 0. Bis #452 fragte die Probe ohne Key, und CrowdSec loggte einmal pro Minute „missing API key“ als Fehler.

Alarme (`hosts/grammi/alerting/security.nix`): `WafAppsecDown` (5 Minuten keine Antwort), `WafAppsecProbeFailed` (antwortet, aber die Anfrage mit Key scheitert 10 Minuten lang: Key gesperrt oder Regeln kaputt; auch wenn `nixlab_waf_appsec_key_configured` 0 ist, ein Host mit WAF und noch ohne `just waf-key`, bei dem die Probe allein `up=1` meldet), `CrowdsecFirewallBouncerSilent` (kritisch: der Firewall-Bouncer eines CrowdSec-Hosts hat 15 Minuten lang keine angenommene LAPI-Anfrage gestellt, sein Key fehlt also, ist falsch oder widerrufen – auf jedem Host in `cs_info`), `WafBlocksHigh` (mehr als 100 abgewiesene Requests pro Stunde auf einem Namen), `WafUncheckedHigh` (mehr als 10 ungeprüfte Requests in 15 Minuten auf einem Namen, 30 Minuten lang – ein Neustart-Schub löst ihn nicht aus; für Traefik pro Host aus dem Journal, `hosts/grammi/alerting/journal.nix`). Dashboard: Web & Security, Zeile „AppSec WAF“.

## Hosts

| Host | Namen | Modus |
| --- | --- | --- |
| zummi | `auth.homelab.example` | Block (seit 2026-11-08) |
| aldrin | `short.homelab.example`, `fotos.homelab.example` | Block (#4) |
| ursalia | `openinvento.homelab.example` und `openinvento-dev.homelab.example` (Proxy-Listener von OpenInvento, vor den öffentlichen Pfaden: Fundseite, öffentliche Kollektionen und die Verkaufsseite, #2277) | Block (#503); Ausnahme unter `/api/` siehe oben |
| ursalia | `karakeep.homelab.example` (Proxy-Listener) | Block (Standard des Hosts); Ausnahme unter `/api/v1/` siehe oben |
| ursalia | `readeck.homelab.example` (Proxy-Listener) | Block, mit Methoden-Allowlist (GET, HEAD, POST, PATCH, DELETE, OPTIONS); CRS in Band im Modus `detect` seit dem Deploy von #571 (Treffer alarmiert, nicht abgewiesen; `block` folgt nach ein, zwei Tagen ohne Fehlalarme; Option `crsInBand`, reine CRS-Treffer füttern keinen Ban) |
| ursalia | `miniflux.homelab.example` (Proxy-Listener) | Block, mit Methoden-Allowlist (GET, HEAD, POST, PUT, DELETE, OPTIONS); Ausnahme unter `/v1/` siehe oben |
| aldrin | `cloud.homelab.example` | Block (seit 2026-11-30, #4) |
| grammi | `grafana.homelab.example` (nur die Pfade öffentlicher Dashboards) | Block (#4) |
| grammi | `mesh.homelab.example` (Dashboard, `/oauth2/`) | Block (seit 2026-12-03) |

ursalia hat seit #503 eine eigene CrowdSec-Engine (`modules/crowdsec.nix`, dasselbe Modul wie auf den öffentlichen VMs; seine `secrets.yaml` braucht `crowdsec_enroll_token` und `crowdsec_bouncer_api_key`), nur für NetBird-Proxy-Listener mit öffentlichen Pfaden. Diese Listener nutzen `lab.vhosts.<name>.realip`; WAF und Anwendung sehen so den Besucher und nicht die Mesh-Adresse des Proxys.

Ein Traefik-Plugin auf grammi schützt die Dienste anderer Hosts nicht: Traefik reicht diese Namen als TCP an den NetBird-Proxy durch, der seine Ziele direkt erreicht.

## Einen Host oder Namen hinzufügen

1. `services.crowdsecWaf.enable = true;` und `./modules/waf-lab.nix` in die Module des Hosts in `flake.nix` (die öffentlichen VMs haben es über das Profil `public-vm`); `waf` in die Zeile des Hosts in `.sops.yaml`. nginx: `lab.vhosts."<name>".waf = true;` (oder `services.crowdsecWaf.nginx.vhosts`). Traefik: Der Router nennt `config.services.crowdsecWaf.traefik.middleware`.
2. Neue Namen in `detect`: `services.crowdsecWaf.hosts."<name>".mode = "detect";`.
3. Deployen. Die AppSec-Engine läuft dann; noch fragt sie kein Proxy.
4. `just waf-key <host>` – registriert `nginx-appsec` bzw. `traefik-appsec` bei der LAPI des Hosts und schreibt den Schlüssel nach `hosts/<host>/waf.yaml`. Committen, deployen.
5. Prüfen: `cscli bouncers list` zeigt den Bouncer mit frischem Abruf; `curl -I https://<name>/crowdsec-test-NtktlJHV4TfBSK3wvlhiOBnl` löst einen Test-Alert aus.
6. Nach einer Woche ohne Fehlalarme: `mode = "detect"` entfernen.

Test: `just test-vm waf` (der VM-Test des Inputs, dort `tests/vm.nix`; seine Auswertungsprüfungen laufen als `crowdsec-waf-eval` in `just flake-check`) – bösartiger Request über nginx und Traefik blockiert, Ausnahmen gehen durch, Detect alarmiert nur, bei gestopptem CrowdSec fail open, und ein AppSec, das nie antwortet: Der Request wartet `appsecTimeout`, geht durch und zählt als unchecked; große Requests bekommen jenseits der Grenzen keine Out-of-Band-Prüfung des Bodys und keinen Alert (eine eigene Regel vertritt die CRS). Ein Body über 10 MiB wird nicht abgelehnt, und die In-Band-Regeln sehen seinen Anfang. Modus, Ausnahmen und Zähler folgen dem nginx-Server-Block, wie auch immer der Host-Header aussieht, über HTTP/1.1 und HTTP/2 (#788). Loopback wird nie gesperrt, derselbe Treffer von einer anderen Adresse schon. Der Test fährt das Modul mit seinen eigenen Standards (Pakete, kein Metrik-Präfix) und einem eigenen Namensraum; die Auswertungsprüfungen stellen sicher, dass eine abgeschaltete eigene Regel weder Regeldatei noch Neustart-Auslöser noch In-Band-Glob hinterlässt.

Quellen: Die nginx-Anbindung folgt CrowdSecs [`crowdsec_nginx.conf`](https://github.com/crowdsecurity/cs-nginx-bouncer/blob/067541cdfff4b650182d819e92c04a207aa2fbb5/nginx/crowdsec_nginx.conf) aus cs-nginx-bouncer v1.2.3 (MIT); die Lua-Bibliothek ist CrowdSecs [lua-cs-bouncer v1.0.19](https://github.com/crowdsecurity/lua-cs-bouncer/tree/ec94d512927cf70be865686e4eb928d128189633) (MIT); das Traefik-Plugin ist maxlerebourgs [crowdsec-bouncer-traefik-plugin v1.8.1](https://github.com/maxlerebourg/crowdsec-bouncer-traefik-plugin/tree/f9c85b1472d618e9188a025c9b2308d0b27e5321) (Apache-2.0).

Weiter mit: [Web-Grundlage: Header, Standard-Server, vHosts](web-baseline.md).
