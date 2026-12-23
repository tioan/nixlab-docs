# Services

Services are named by function, not by product. There are three kinds of reachability: public directly, public behind the NetBird reverse proxy with SSO, or mesh only.

| Name (`.homelab.example`) | App | Host | Reachable |
| --- | --- | --- | --- |
| `auth` | Pocket ID | zummi | public (nginx) |
| `mesh` | NetBird management/dashboard | grammi | public (Traefik terminates TLS) |
| `s3.aldrin` | Garage S3 API | aldrin | public (nginx) |
| `cloud` | OpenCloud | aldrin | public (nginx), login via Pocket ID; not behind the reverse proxy, its SSO would stop the sync clients |
| `short.homelab.example` | URL shortener (Chhoto URL) | aldrin | public (nginx), codes and names without login, management at `/admin/manage/` via Pocket ID. Codes (Crockford Base32) and names work in any upper/lower case; enter a name in lower case, a code with the same letters wins (`hosts/aldrin/shortener-nginx.nix`) |
| `mealie` | Mealie | grammi | reverse proxy + SSO, API for the techo5 Shows on the mesh ([how-to](../how-to/mealie-techo5.md)); `rezepte` redirects to it until the end of the transition (#603) |
| `traccar` | Traccar | grammi | mesh only (the Traccar Manager app cannot pass the proxy's SSO); device ingest for Teltonika trackers directly public at `teltonika-obd.homelab.example:5027` (TLS) |
| `grist` | Grist | grammi | reverse proxy + SSO |
| `opentodo` | OpenTodo | grammi | reverse proxy + SSO, [how-to](../how-to/opentodo.md); number `*031` in the overview of #603 |
| `opentodofamily` | OpenTodoFamily | grammi | reverse proxy + SSO, [how-to](../how-to/opentodofamily.md); number `*032` in the overview of #603 |
| `logchef` | logchef | grammi | reverse proxy + SSO |
| `grafana` | Grafana | grammi | reverse proxy + SSO |
| `metrics`, `logs` | aliases of `grafana` and `logchef` (permanent) | grammi | 301 redirect to the new name, path and query kept (Traefik); public dashboard links sent before the rename end there |
| `dash` | Grafana, public dashboards only | grammi | reverse proxy without login, Traefik passes only the public-dashboard paths ([why](../../network/explanation/access.md#grafana-public-dashboards-through-dash)) |
| `victoriametrics` / `victorialogs` | VictoriaMetrics / VictoriaLogs UI | grammi | reverse proxy + SSO |
| `alertmanager` / `alerts` | Alertmanager UI (alerts, silences) | grammi | reverse proxy + SSO, `homelab_admins` only ([Alerting](../../operate/explanation/monitoring.md#alerting)) |
| `garage-ui` | garage-ui | aldrin | mesh only |
| `paperless` | Paperless + paperless-gpt (`/paperless-gpt/`) | ursalia | in the mesh directly; from outside, through the reverse proxy, share links without login and the app via SSO; `dokumente` and `documents` redirect here ([why](../../network/explanation/access.md#paperless-from-outside-share-links-public-and-the-app-sso)) |
| `ollama` | Ollama (behind Caddy) | zorlock | mesh only |
| `healthlog` | [HealthLog](https://github.com/MBombeck/HealthLog) ([`0497d60`](https://github.com/MBombeck/HealthLog/tree/0497d60a893784e709899cdb6fbdf155ef29e3e3) by Marc Bombeck) | ursalia | mesh only (the iOS app needs NetBird too), login via Pocket ID only (group `healthlog_users`); its own encrypted off-host copies in Garage on aldrin (bucket `healthlog-backups`, 30 days) |
| `bambuddy` | [Bambuddy](https://github.com/maziggy/bambuddy) ([`98ecaf5`](https://github.com/maziggy/bambuddy/tree/98ecaf5020e3a20a5de49859b8ad5a754d5ad85c) by MartinNYHC) | ursalia | through the reverse proxy with SSO (groups `bambuddy_user` / `bambuddy_admin`), then Bambuddy's own login via Pocket ID; printers by IP in LAN mode; virtual printer for Bambu Studio on ursalia's LAN address (ports in the home LAN only, from outside via the NetBird route into the home LAN) |
| `openinvento` | [OpenInvento](https://github.com/openinvento/openinvento) (mrtncode), the real inventory | ursalia | through the reverse proxy with SSO (groups `inventar_users` / `inventar_admins`), then login via Pocket ID without another prompt; the finder's page of the publicpage module (`/i/…`, `/api/publicpage/scan/…` and `/api/publicpage/label/…`; public collections and the sales page, `/public/collections/…` and `/public/sales/…` with their API paths, have flags of their own, on since 2026-12-22, #2277; the owner's `/api/publicpage/entries/…` stays behind SSO) is public (`openinvento_publicpage` in `reverse-proxy.tf`, on since 2026-11-20; the contact limit counts per worker, so up to 10 messages an hour per IP, openinvento#168); `inventar` redirects here; image built on the host, gets there only with `just openinvento-release <sha>` from the test system |
| `openinvento-dev` | OpenInvento, test system from upstream `main` and unreleased branches, with invented data (`just openinvento-dev-reset`) and without a backup | ursalia | the same as `openinvento`, public pages included; container, database, secrets and Pocket ID client of its own; `just openinvento-image` builds and rolls out here only |
| `karakeep` | [Karakeep](https://github.com/karakeep-app/karakeep) (bookmarks, smart lists, AI tags) | ursalia | in the mesh directly (app, browser extension, floccus with their API keys); from outside through the reverse proxy: the web UI after SSO (`karakeep_users`), the REST API `/api/v1/` without the proxy's login (API keys); login via Pocket ID only |
| `readeck` | [Readeck](https://codeberg.org/readeck/readeck) (read-later, OPDS) | ursalia | in the mesh directly; from outside through the reverse proxy: the web UI after SSO (`readeck_users` / `readeck_admins`), the apps' paths (`/api/`, `/opds/`, `/bm/`, `/.well-known/`, share links under `/@b/`) without the proxy's login, Readeck checks its own tokens |
| `miniflux` | [Miniflux](https://miniflux.app) (feed reader, Google Reader API for Reeder Classic) | ursalia | in the mesh directly; from outside through the reverse proxy: the web UI after SSO (`miniflux_users` / `miniflux_admins`), the client APIs (`/v1/`, `/reader/`, `/accounts/`) without the proxy's login, Miniflux checks its own credentials; login via Pocket ID ([RSS with Miniflux](../how-to/miniflux-rss.md)) |
| `atuin` | [Atuin](https://github.com/atuinsh/atuin) sync server (shell history) | ursalia | mesh only, no web interface; the clients log in with username and password and encrypt the history themselves ([admin/nixlab#1123](https://github.com/admin/nixlab/issues/1123)) |
| `languagetool` | [LanguageTool](https://languagetool.org) server (grammar and style checks, German and English) | ursalia | mesh only, no login; `lt.homelab.example` is a shorter second name; for LTeX+ and the browser extension ([how to](../how-to/languagetool.md), [admin/nixlab#1559](https://github.com/admin/nixlab/issues/1559)) |
| `fotos` | [Immich](https://github.com/immich-app/immich) (photos and videos) | ursalia | in the mesh directly, browser and app, login via Pocket ID only (groups `immich_users` / `immich_admins`); from outside only shared links, through the reverse proxy without login to [Immich Public Proxy](https://github.com/alangrainger/immich-public-proxy) (Alan Grainger) on aldrin, with WAF and CrowdSec there; visitor uploads into shares that allow them |
| `dns` | [AdGuard Home](https://github.com/AdguardTeam/AdGuardHome) | ursalia | DNS for the home LAN (53, DoT/DoQ 853, DoH) and people's devices in the mesh (NetBird nameserver group) ([why](../../network/explanation/network.md#adguard)) |
| `adguard` | AdGuard Home, admin UI | ursalia | through the reverse proxy with SSO (`homelab_admins`), then AdGuard's own login ([why](../../network/explanation/network.md#adguard)) |
| `intercept` | [ph-intercept](https://github.com/m00grin/ph-intercept) (m00grin) | ursalia | through the reverse proxy with SSO (`homelab`); the app drops each query's client before it reaches the browser (`HIDE_CLIENT`), domains stay visible; view only: the app refuses changes (`READ_ONLY`) and nginx passes GET only, so its buttons cannot pause blocking |
| `home` | [Home Assistant](https://www.home-assistant.io/) (Home Assistant OS) | homeassistant (home LAN, NetBird peer) | from outside through Nabu Casa Remote, not through the reverse proxy; MQTT and DNS-01 are the next two rows |
| `mqtt` | Mosquitto (Home Assistant add-on) | Home Assistant (home LAN, NetBird peer) | port 8883, MQTT over TLS: at home straight to HA (home router (Flint 4) answers the name locally), from outside through the reverse proxy as TLS passthrough to the peer, no SSO ([why](../../network/explanation/access.md#mqtt-from-outside-tls-passthrough-to-home-assistant)) |
| `bark` | [bark-server](https://github.com/Finb/bark-server) | grammi | mesh only; push server of the Bark iOS app, the alerting's second channel ([how](../../operate/explanation/monitoring.md#bark)); no basic auth, a push needs the device key |
| `acme` | dns01proxy (DNS-01 for Home Assistant) | grammi | mesh only, port 8446; HA resolves it through AdGuard, which passes the name on to the home router (Flint 4) ([why](../../network/explanation/access.md#mqtt-from-outside-tls-passthrough-to-home-assistant)) |
| `doku` | This documentation (private version) | aldrin + ursalia | in the mesh admin devices only ([why](../../network/explanation/access.md#private-docs-admin-devices-home-lan-login)), one A record per host; in the home LAN through a record of the router's own to ursalia, except a deny list; from outside a redirect to the public docs through the reverse proxy, `/login` to `doku-login` |
| `doku-login` | This documentation (private version) from the internet | aldrin | through the reverse proxy with SSO (group `docs-readers`), only with the proxy's secret header |

**Reverse proxy:** Traefik on grammi owns port 443. It terminates `mesh.homelab.example` itself and hands everything else via TCP passthrough with PROXY protocol v2 to `netbird-proxy`, which does TLS and ACME (tls-alpn-01) on its own. Login at the proxy is SSO against Pocket ID, limited to the NetBird groups of the respective app; on `paperless` the share links (`/share/`) need no login. The proxy reaches every service on grammi through the Traefik entrypoint `apps` (port 8090), which puts the maintenance switch and error pages in front ([maintenance mode](../../operate/how-to/maintenance.md)).

**Mesh-only names:** Every name is its own NetBird DNS zone with one A record pointing at the mesh address (192.0.2.x). Public DNS does not know them; the certificate comes via DNS-01 through deSEC.

**Across all Linux hosts:** vmagent ships metrics, Vector ships journald and nginx logs to grammi. CrowdSec reads the nginx/Traefik logs on the public hosts. restic backups go to Garage buckets on aldrin, for Paperless additionally append-only to BorgBase.
**SMB and exit nodes:** Samba for the mesh only (`modules/samba-mesh.nix`) serves the share "Paperless" (paperless' consume directory) on ursalia and "Daten" on tummi. aldrin and zummi are NetBird exit nodes (`modules/netbird-exit-node.nix`).

## All services of the inventory { #inventory-services }

Generated from `inventory.json`, like the host table on [Hosts & roles](../../hosts/reference/hosts.md#inventory-hosts): every service with its hosts, criticality and endpoints. The table above explains the services in prose. The public site shows the example lab here.

| Service | Name | Hosts | Criticality | Endpoints (exposure) |
| --- | --- | --- | --- | --- |
| <span id="inv-service-docs"></span>`docs` | Documents | `club-vm` |  | `docs.example.org` (proxy) |
| <span id="inv-service-login"></span>`login` | Login | `vps` | core | `auth.example.org` (public) |
| <span id="inv-service-mail"></span>`mail` | Mail |  |  |  |
| <span id="inv-service-proxy"></span>`proxy` | Reverse proxy | `vps` | core | `proxy.example.org` (public) |
| <span id="inv-service-route"></span>`route` | Route into the hackerspace | `club-vm` |  |  |
| <span id="inv-service-storage"></span>`storage` | S3 storage | `nas` |  | `s3.example.org` (lan), `s3-console.example.org` (proxy) |

Next: [Modules](modules.md).
