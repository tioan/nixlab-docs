# Services

Dienste sind nach Funktion benannt, nicht nach Produkt. Es gibt drei Arten der Erreichbarkeit: direkt öffentlich, öffentlich hinter dem NetBird-Reverse-Proxy mit SSO, oder nur im Mesh.

| Name (`.homelab.example`) | App | Host | Erreichbar |
| --- | --- | --- | --- |
| `auth` | Pocket ID | zummi | öffentlich (nginx) |
| `mesh` | NetBird Management/Dashboard | grammi | öffentlich (Traefik terminiert TLS) |
| `s3.aldrin` | Garage S3-API | aldrin | öffentlich (nginx) |
| `cloud` | OpenCloud | aldrin | öffentlich (nginx), Login über Pocket ID; nicht hinter dem Reverse Proxy, dessen SSO würde die Sync-Clients aufhalten |
| `short.homelab.example` | Kurz-URL-Dienst (Chhoto URL) | aldrin | öffentlich (nginx), Codes und Namen ohne Login, Verwaltung unter `/admin/manage/` über Pocket ID. Codes (Crockford Base32) und Namen gehen in jeder Groß-/Kleinschreibung; einen Namen klein eintragen, bei gleichen Buchstaben gewinnt der Code (`hosts/aldrin/shortener-nginx.nix`) |
| `mealie` | Mealie | grammi | Reverse Proxy + SSO, API für die techo5-Shows im Mesh ([Anleitung](../how-to/mealie-techo5.md)); `rezepte` leitet bis zum Ende des Übergangs dorthin weiter (#603) |
| `traccar` | Traccar | grammi | nur Mesh (die App Traccar Manager kommt nicht durch das SSO des Proxys); Geräte-Eingang für Teltonika-Tracker direkt öffentlich unter `teltonika-obd.homelab.example:5027` (TLS) |
| `grist` | Grist | grammi | Reverse Proxy + SSO |
| `opentodo` | OpenTodo | grammi | Reverse Proxy + SSO, [Anleitung](../how-to/opentodo.md); Nummer `*031` in der Übersicht von #603 |
| `opentodofamily` | OpenTodoFamily | grammi | Reverse Proxy + SSO, [Anleitung](../how-to/opentodofamily.md); Nummer `*032` in der Übersicht von #603 |
| `logchef` | logchef | grammi | Reverse Proxy + SSO |
| `grafana` | Grafana | grammi | Reverse Proxy + SSO |
| `metrics`, `logs` | Aliase von `grafana` und `logchef` (dauerhaft) | grammi | 301-Weiterleitung auf den neuen Namen, Pfad und Query bleiben erhalten (Traefik); vor der Umbenennung verschickte Links öffentlicher Dashboards enden dort |
| `dash` | Grafana, nur öffentliche Dashboards | grammi | Reverse Proxy ohne Login, Traefik lässt nur die Pfade öffentlicher Dashboards durch ([warum](../../network/explanation/access.md#grafana-offentliche-dashboards-uber-dash)) |
| `victoriametrics` / `victorialogs` | VictoriaMetrics / VictoriaLogs UI | grammi | Reverse Proxy + SSO |
| `alertmanager` / `alerts` | Alertmanager UI (Alarme, Silences) | grammi | Reverse Proxy + SSO, nur `homelab_admins` ([Alerting](../../operate/explanation/monitoring.md#alerting)) |
| `garage-ui` | garage-ui | aldrin | nur Mesh |
| `paperless` | Paperless + paperless-gpt (`/paperless-gpt/`) | ursalia | im Mesh direkt; von außen über den Reverse Proxy Freigabelinks ohne Anmeldung und die App per SSO; `dokumente` und `documents` leiten hierher weiter ([warum](../../network/explanation/access.md#paperless-von-auen-freigabelinks-offen-und-app-sso)) |
| `ollama` | Ollama (hinter Caddy) | zorlock | nur Mesh |
| `healthlog` | [HealthLog](https://github.com/MBombeck/HealthLog) ([`0497d60`](https://github.com/MBombeck/HealthLog/tree/0497d60a893784e709899cdb6fbdf155ef29e3e3) von Marc Bombeck) | ursalia | nur Mesh (auch die iOS-App braucht NetBird), Login nur über Pocket ID (Gruppe `healthlog_users`); eigene verschlüsselte Off-host-Kopien in Garage auf aldrin (Bucket `healthlog-backups`, 30 Tage) |
| `bambuddy` | [Bambuddy](https://github.com/maziggy/bambuddy) ([`98ecaf5`](https://github.com/maziggy/bambuddy/tree/98ecaf5020e3a20a5de49859b8ad5a754d5ad85c) von MartinNYHC) | ursalia | über den Reverse Proxy mit SSO (Gruppen `bambuddy_user` / `bambuddy_admin`), danach Bambuddys eigener Login über Pocket ID; Drucker per IP im LAN-Modus; virtueller Drucker für Bambu Studio auf der LAN-Adresse von ursalia (Ports nur im Heimnetz, von außen über die NetBird-Route ins Heimnetz) |
| `openinvento` | [OpenInvento](https://github.com/openinvento/openinvento) (mrtncode), das echte Inventar | ursalia | über den Reverse Proxy mit SSO (Gruppen `inventar_users` / `inventar_admins`), danach Login über Pocket ID ohne weitere Abfrage; die Finderseite des Moduls publicpage (`/i/…`, `/api/publicpage/scan/…` und `/api/publicpage/label/…`; öffentliche Kollektionen und die Verkaufsseite, `/public/collections/…` und `/public/sales/…` mit ihren API-Pfaden, haben eigene Schalter, an seit 2026-12-22, #2277; die Eigentümer-Pfade `/api/publicpage/entries/…` bleiben hinter SSO) ist öffentlich (`openinvento_publicpage` in `reverse-proxy.tf`, an seit 2026-11-20; das Kontakt-Limit zählt pro Worker, also bis zu 10 Nachrichten pro Stunde und IP, openinvento#168); `inventar` leitet hierher weiter; Image auf dem Host gebaut, kommt nur mit `just openinvento-release <sha>` vom Testsystem hierher |
| `openinvento-dev` | OpenInvento, Testsystem aus upstream `main` und unveröffentlichten Branches, mit erfundenen Daten (`just openinvento-dev-reset`) und ohne Backup | ursalia | wie `openinvento`, auch die öffentlichen Seiten; eigener Container, eigene Datenbank, Secrets und eigener Pocket-ID-Client; `just openinvento-image` baut und rollt nur hier aus |
| `karakeep` | [Karakeep](https://github.com/karakeep-app/karakeep) (Lesezeichen, Smart Lists, KI-Tags) | ursalia | im Mesh direkt (App, Browser-Erweiterung, floccus mit ihren API-Schlüsseln); von außen über den Reverse Proxy: die Weboberfläche nach SSO (`karakeep_users`), die REST-API `/api/v1/` ohne den Login des Proxys (API-Schlüssel); Login nur über Pocket ID |
| `readeck` | [Readeck](https://codeberg.org/readeck/readeck) (Später-Lesen, OPDS) | ursalia | im Mesh direkt; von außen über den Reverse Proxy: die Weboberfläche nach SSO (`readeck_users` / `readeck_admins`), die Pfade der Apps (`/api/`, `/opds/`, `/bm/`, `/.well-known/`, Freigabelinks unter `/@b/`) ohne Login am Proxy, Readeck prüft seine eigenen Token |
| `miniflux` | [Miniflux](https://miniflux.app) (Feed-Reader, Google-Reader-API für Reeder Classic) | ursalia | im Mesh direkt; von außen über den Reverse Proxy: die Weboberfläche nach SSO (`miniflux_users` / `miniflux_admins`), die Client-APIs (`/v1/`, `/reader/`, `/accounts/`) ohne Login am Proxy, Miniflux prüft seine eigenen Zugangsdaten; Login über Pocket ID ([RSS mit Miniflux](../how-to/miniflux-rss.md)) |
| `atuin` | [Atuin](https://github.com/atuinsh/atuin)-Sync-Server (Shell-History) | ursalia | nur im Mesh, keine Weboberfläche; die Clients melden sich mit Benutzer und Passwort an und verschlüsseln die History selbst ([admin/nixlab#1123](https://github.com/admin/nixlab/issues/1123)) |
| `languagetool` | [LanguageTool](https://languagetool.org)-Server (Grammatik- und Stilprüfung, Deutsch und Englisch) | ursalia | nur im Mesh, ohne Login; `lt.homelab.example` ist ein kürzerer zweiter Name; für LTeX+ und die Browser-Erweiterung ([Anleitung](../how-to/languagetool.md), [admin/nixlab#1559](https://github.com/admin/nixlab/issues/1559)) |
| `fotos` | [Immich](https://github.com/immich-app/immich) (Fotos und Videos) | ursalia | im Mesh direkt, Browser und App, Login nur über Pocket ID (Gruppen `immich_users` / `immich_admins`); von außen nur Freigabelinks, über den Reverse Proxy ohne Login zum [Immich Public Proxy](https://github.com/alangrainger/immich-public-proxy) (Alan Grainger) auf aldrin, dort mit WAF und CrowdSec; Uploads von Besuchern in Freigaben, die es erlauben |
| `dns` | [AdGuard Home](https://github.com/AdguardTeam/AdGuardHome) | ursalia | DNS für Heim-LAN (53, DoT/DoQ 853, DoH) und Personengeräte im Mesh (NetBird-Nameserver-Gruppe) ([warum](../../network/explanation/network.md#adguard)) |
| `adguard` | AdGuard Home, Admin-UI | ursalia | über den Reverse Proxy mit SSO (`homelab_admins`), danach AdGuards eigener Login ([warum](../../network/explanation/network.md#adguard)) |
| `intercept` | [ph-intercept](https://github.com/m00grin/ph-intercept) (m00grin) | ursalia | über den Reverse Proxy mit SSO (`homelab`); die App entfernt den Client jeder Anfrage, bevor sie den Browser erreicht (`HIDE_CLIENT`), Domains bleiben sichtbar; nur Anzeige: die App lehnt Änderungen ab (`READ_ONLY`) und nginx lässt nur GET durch, die Knöpfe können das Blocken also nicht pausieren |
| `home` | [Home Assistant](https://www.home-assistant.io/) (Home Assistant OS) | homeassistant (Heim-LAN, NetBird-Peer) | von außen über Nabu Casa Remote, nicht über den Reverse Proxy; MQTT und DNS-01 stehen in den nächsten beiden Zeilen |
| `mqtt` | Mosquitto (Home-Assistant-Add-on) | Home Assistant (Heim-LAN, NetBird-Peer) | Port 8883, MQTT über TLS: zu Hause direkt zu HA (der Heimrouter (Flint 4) beantwortet den Namen lokal), von außen über den Reverse Proxy als TLS-Passthrough zum Peer, ohne SSO ([warum](../../network/explanation/access.md#mqtt-von-auen-tls-passthrough-zu-home-assistant)) |
| `bark` | [bark-server](https://github.com/Finb/bark-server) | grammi | nur Mesh; Push-Server der iOS-App Bark, zweiter Kanal des Alertings ([wie](../../operate/explanation/monitoring.md#bark)); kein Basic Auth, ein Push braucht den Geräteschlüssel |
| `acme` | dns01proxy (DNS-01 für Home Assistant) | grammi | nur Mesh, Port 8446; HA löst ihn über AdGuard auf, der den Namen an den Heimrouter (Flint 4) weitergibt ([warum](../../network/explanation/access.md#mqtt-von-auen-tls-passthrough-zu-home-assistant)) |
| `doku` | Diese Dokumentation (private Fassung) | aldrin + ursalia | im Mesh nur Admin-Geräte ([warum](../../network/explanation/access.md#private-doku-admin-gerate-heimnetz-login)), ein A-Record je Host; im Heimnetz über einen eigenen Eintrag des Routers ursalia, außer einer Deny-Liste; von außen über den Reverse Proxy eine Weiterleitung auf die öffentliche Doku, `/login` auf `doku-login` |
| `doku-login` | Diese Dokumentation (private Fassung) aus dem Internet | aldrin | über den Reverse Proxy mit SSO (Gruppe `docs-readers`), nur mit dem geheimen Header des Proxys |

**Reverse Proxy:** Traefik auf grammi besitzt Port 443. `mesh.homelab.example` terminiert es selbst, alles andere reicht es per TCP-Passthrough mit PROXY-Protokoll v2 an `netbird-proxy` weiter, das TLS und ACME (tls-alpn-01) selbst macht. Login am Proxy ist SSO gegen Pocket ID, begrenzt auf die NetBird-Gruppen der jeweiligen App; bei `paperless` brauchen die Freigabelinks (`/share/`) keine Anmeldung. Die Dienste auf grammi erreicht der Proxy alle über den Traefik-Entrypoint `apps` (Port 8090), der Wartungsschalter und Fehlerseiten davorsetzt ([Wartungsmodus](../../operate/how-to/maintenance.md)).

**Mesh-only-Namen:** Jeder Name ist eine eigene NetBird-DNS-Zone mit einem A-Record auf die Mesh-Adresse (192.0.2.x). Öffentliches DNS kennt sie nicht; das Zertifikat kommt per DNS-01 über deSEC.

**Querschnitt auf allen Linux-Hosts:** vmagent schickt Metriken, Vector schickt journald- und nginx-Logs an grammi. CrowdSec liest die nginx/Traefik-Logs auf den öffentlichen Hosts. restic-Backups gehen in Garage-Buckets auf aldrin, für Paperless zusätzlich append-only zu BorgBase.
**SMB und Exit-Nodes:** Samba nur für das Mesh (`modules/samba-mesh.nix`) stellt die Freigabe „Paperless“ (Paperless' Consume-Verzeichnis) auf ursalia und „Daten“ auf tummi bereit. aldrin und zummi sind NetBird-Exit-Nodes (`modules/netbird-exit-node.nix`).

## Alle Dienste des Inventars { #inventory-services }

Erzeugt aus `inventory.json`, wie die Host-Tabelle unter [Hosts & Rollen](../../hosts/reference/hosts.md#inventory-hosts): jeder Dienst mit Hosts, Kritikalität und Endpunkten. Die Tabelle oben erklärt die Dienste in Worten. Die öffentliche Seite zeigt hier das Beispiel-Lab.

| Dienst | Name | Hosts | Kritikalität | Endpunkte (Erreichbarkeit) |
| --- | --- | --- | --- | --- |
| <span id="inv-service-docs"></span>`docs` | Documents | `club-vm` |  | `docs.example.org` (proxy) |
| <span id="inv-service-login"></span>`login` | Login | `vps` | core | `auth.example.org` (public) |
| <span id="inv-service-mail"></span>`mail` | Mail |  |  |  |
| <span id="inv-service-proxy"></span>`proxy` | Reverse proxy | `vps` | core | `proxy.example.org` (public) |
| <span id="inv-service-route"></span>`route` | Route into the hackerspace | `club-vm` |  |  |
| <span id="inv-service-storage"></span>`storage` | S3 storage | `nas` |  | `s3.example.org` (lan), `s3-console.example.org` (proxy) |

Weiter mit: [Module](modules.md).
