# OpenTodo betreiben und aktualisieren

OpenTodo ist eine Local-first-Aufgabenverwaltung: ein Go-Binary mit eingebetteter Web-App und eine SQLite-Datei. Es läuft auf grammi neben Mealie und Grist unter `https://opentodo.homelab.example` (admin/nixlab#1296). Diese Seite sagt, wie es verdrahtet ist, was zu Push und Karten entschieden wurde, wie es gesichert und überwacht wird und wie man es aktualisiert.

## Wo was liegt

| Was | Wo |
| --- | --- |
| Paket (Release-Binary, Linux amd64 und arm64) | `pkgs/opentodo.nix` |
| Modul (Dienst, Härtung, Einstellungen) | `modules/opentodo.nix` |
| Host-Teil, Entscheidungen, Prüfung, Single Sign-on | `hosts/grammi/opentodo.nix` |
| Pocket-ID-Client | `terraform/pocket-id/opentodo.tf` |
| OIDC-Client-Secret (sops, `just opentodo-oidc-secret`) | `hosts/grammi/opentodo-oidc.yaml` |
| SMTP-Passwort (sops, `just opentodo-smtp-secret`) | `hosts/grammi/opentodo-smtp.yaml` |
| Name am Reverse Proxy, SSO-Gruppen, Traefik-Port | `hosts/grammi/proxy-services.json` |
| DNS-Eintrag (CNAME auf `netbird-proxy.homelab.example`) | `dns/generated.js` (`just dns-gen`) |
| Backup | `hosts/grammi/backup.nix` |

Der Dienst lauscht nur auf `127.0.0.1:7610`. Der NetBird-Reverse-Proxy erreicht ihn über den Traefik-Entrypoint `apps` und erzwingt SSO für die Gruppen `homelab` und `homelab_admins` ([Dienst veröffentlichen](new-service.md)). Das Datenverzeichnis ist `/var/lib/private/opentodo` (`DynamicUser`, `StateDirectory`, Modus 0700).

**Kurzname:** `todo.homelab.example` antwortet auf jede Anfrage mit einer permanenten Weiterleitung (301 bei GET, 308 bei anderen Methoden) auf denselben Pfad und dieselbe Query unter `https://opentodo.homelab.example`, wie `rezepte` auf `mealie` (Eintrag `todo` mit `redirectTo` in `hosts/grammi/proxy-services.json`, admin/nixlab#1869). `opentodo.homelab.example` bleibt der kanonische Name: `OPENTODO_BASE_URL`, der Pocket-ID-Client und der Entrypoint `opentodo-api` ändern sich nicht. Prüfung auf grammi: `curl -s -o /dev/null -w '%{http_code} %{redirect_url}\n' -H 'Host: todo.homelab.example' 'http://127.0.0.1:8090/x?y=1'` gibt `301 https://opentodo.homelab.example/x?y=1` aus. Nimm ein GET: Eine HEAD-Anfrage (`curl -I`) bekommt ein 308.

## Einstellungen und Gründe

| Einstellung | Wert | Grund |
| --- | --- | --- |
| `OPENTODO_BASE_URL` | `https://opentodo.homelab.example` | Cookies bekommen `Secure`, die Origin-Prüfung passt, Web-Push wird daraus gebaut. Eine Anfrage für einen anderen Host wird abgelehnt. |
| `OPENTODO_ALLOW_SIGNUP` | `false` | Leute kommen per Einladung dazu. |
| `OPENTODO_SETUP_CODE` | `required` | Niemand kann den leeren Server vor dir übernehmen. Der Wert ist ein Schalter, kein Geheimnis, deshalb gibt es keinen sops-Eintrag. |
| `OPENTODO_PUSH` | an | Web-Push geht an den Push-Dienst, den der Browser des Nutzers gewählt hat, verschlüsselt und nur mit IDs, solange das Gerät die Titel nicht freischaltet. |
| `OPENTODO_APPLE_RELAY` | nicht gesetzt | Kein iOS-Push-Relay (entschieden am 13.12.2026, Folge-Issue #1306). Die iOS-App plant ihre Erinnerungen lokal. |
| `OPENTODO_MAPS` | an | Der Server holt Tiles von OpenFreeMap und fragt Photon (komoot.io) für die Adresssuche, ohne Cookies, Tokens oder die Adresse des Betrachters. Die Anbieter sehen angesehene Bereiche und getippten Suchtext, nie Konten oder Aufgabeninhalte. |

## Erster Start

1. grammi ausrollen, dann `just dns-push` und `just netbird-apply` wie unter [Dienst veröffentlichen](new-service.md).
2. `just opentodo-setup-code` legt den Setup-Code des laufenden Starts in 1Password ab (Eintrag „OpenTodo setup code“, Tresor Private), nie auf dem Bildschirm. Er gilt einmal; ein Neustart ohne Owner druckt einen neuen, dann das Rezept erneut ausführen.
3. Den Namen öffnen, über den Proxy anmelden, den Code eingeben und den Owner anlegen.
4. Prüfen, dass das iOS-Relay aus ist: In den Einstellungen muss die Owner-Einstellung `push.apple_relay` leer sein. Laut Doku schaltet diese Einstellung das Relay ein, nicht die Variable; auf einem laufenden Server ist das noch nicht geprüft.
5. Das lokale Backup unter Einstellungen, Server, Backups einschalten (siehe [Backup](#backup)).

Ausgehende Mail steht unter [Ausgehende Mail](#ausgehende-mail).

## Single Sign-on

OpenTodo meldet Personen mit Pocket ID an, hinter der SSO des Proxys (admin/nixlab#1662). Der Client `opentodo` steht in `terraform/pocket-id/opentodo.tf`: vertraulich, PKCE, Redirect-URI `https://opentodo.homelab.example/api/v1/auth/oidc/callback`, Gruppen `homelab` und `homelab_admins` wie beim Proxy. Der Host setzt `OPENTODO_OIDC_ISSUER`, `_CLIENT_ID`, `_DISPLAY_NAME` und `_SSO_ONLY`, das Secret über ein sops-Template; so gesetzt, sind die Felder unter Settings, People, Single sign-on gesperrt.

- **Neue Personen** (entschieden 2026-12-16): Sie bekommen beim ersten „Sign in with Pocket ID“ ein Mitgliedskonto, ohne Einladung („Allow new accounts via SSO“, an unter Settings, People, Single sign-on). OpenTodo macht das nur bei bestätigter E-Mail, und Pocket ID sendet `email_verified` aus dem Feld „Email verified“ der Person: Beim Anlegen der Person in der Admin-Oberfläche von Pocket ID (Users, die Person) anhaken. Standardmäßig ist es absichtlich aus (`EMAILS_VERIFIED` ist auf zummi nicht gesetzt): Personen können dort ihre Adresse selbst ändern, und eine geänderte Adresse verliert das Häkchen. Ohne das Häkchen endet die Anmeldung mit „did not confirm a verified email address“. Wer sich überhaupt anmelden darf, entscheidet die Gruppenprüfung des Clients (`homelab`, `homelab_admins`).
- **Bestehende Konten verknüpfen:** OpenTodo verknüpft Owner und Admins nie über die E-Mail; sie melden sich einmal mit dem Passwort an und verbinden Pocket ID unter Settings, Account, Security, Linked accounts (der Owner „Calla“ am 2026-12-16). „Link Pocket ID“ verknüpft das Pocket-ID-Konto, mit dem der Browser gerade bei Pocket ID angemeldet ist: Vorher bei Pocket ID als dieselbe Person anmelden oder ein privates Fenster nehmen. Am 2026-12-16 bekam das Owner-Konto so die Identität einer zweiten Person; danach die Liste unter Linked accounts prüfen und trennen, was nicht dir gehört. Die Daten bleiben beim Konto; danach erkennt OpenTodo die Identität an Issuer und `sub`, nicht an der E-Mail.
- **Nur SSO** (`OPENTODO_OIDC_SSO_ONLY=true`): lehnt Anmeldung mit Passwort und Passkey für alle außer dem Owner ab. An seit 2026-12-16; ein nicht verknüpfter Admin kommt danach nicht mehr mit dem Passwort hinein. API-Tokens funktionieren weiter; OpenTodoFamily (#1637) braucht dann ein Workspace-Token statt des Passworts eines Mitglieds ([OpenTodoFamily betreiben](opentodofamily.md#anmelden-unter-sso-only)).
- **Notzugang:** Der Owner behält das Passwortformular unter `/?owner=1`. Ist Pocket ID ausgefallen, `OPENTODO_OIDC_SSO_ONLY = "false"` in `hosts/grammi/opentodo.nix` setzen und deployen: Die Umgebung gewinnt gegen den gespeicherten Schalter.
- **Owner-Passwort verloren:** `just opentodo-owner-reset-link` führt `opentodo reset-owner-password` auf grammi aus (als Benutzer des Dienstes, in seinem Mount-Namespace) und legt den einmaligen, 24 Stunden gültigen Link im 1Password-Eintrag „OpenTodo owner reset link“ ab, nie auf dem Bildschirm. Öffnen, Passwort setzen, als Login-Eintrag aufheben, den Link-Eintrag löschen.
- **Secret rotieren:** `tofu apply -replace=pocketid_client.opentodo` in `terraform/pocket-id`, dann `just opentodo-oidc-secret`, committen, grammi deployen.

## Test der Anmeldung { #testbed }

`tests/testbed/opentodo.nix` testet die Anmeldung gegen Pocket ID und Keycloak, hinter nginx und Traefik, in Chromium, Firefox und WebKit ([Testumgebung](../../operate/how-to/testbed.md), admin/nixlab#1653). Es nutzt `modules/opentodo.nix` unverändert, in der Version, die `pkgs/opentodo.nix` festlegt (1.21.1).

```bash
just testbed opentodo
```

Was es über die Einstellungen zeigt:

- **Nötig für OIDC:** `OPENTODO_BASE_URL` auf https (die Redirect-URI ist `<Basis-URL>/api/v1/auth/oidc/callback`), `OPENTODO_OIDC_ISSUER`, `_CLIENT_ID` und `_CLIENT_SECRET`. Der Server holt das Discovery-Dokument des Issuers selbst, ohne Proxy, und vertraut dem CA-Speicher des Systems.
- **Neue Konten:** Eine erste Anmeldung legt nur dann ein Mitgliedskonto an, wenn „Allow new accounts via SSO“ (Panel) an ist oder `OPENTODO_ALLOW_SIGNUP=true` gesetzt ist. Der Test nutzt die Variable, weil der Schalter in der Datenbank liegt; grammi nutzt den Schalter.
- **Gruppen:** OpenTodo kennt weder eine Gruppenzuordnung noch eine Beschränkung nach Gruppe. Wer keine Gruppe hat (carol), hält nur der Anbieter fern: Pocket ID weist sie über die erlaubten Gruppen des Clients ab, wie auf grammi; Keycloak prüft die Gruppen des Clients so, wie die Testumgebung es einrichtet, nicht, und carol bekommt ein Mitgliedskonto. bob aus der Viewer-Gruppe bekommt dasselbe Mitgliedskonto wie alice.
- **Unbestätigte Mail-Adresse** (dave): abgewiesen mit `oidc_email_unverified`.
- **Nur SSO an:** Passwort-Anmeldung und Registrierung mit Passwort werden mit 403 `sso_required` abgewiesen; der Owner behält das Passwort, OIDC funktioniert wie vorher. **Aus:** Ein lokales Konto registriert sich und meldet sich neben OIDC mit Passwort an. Mit offener Registrierung und ausgehender Mail antwortet die Registrierung mit 202 `verificationRequired` und schickt einen Link `<Basis-URL>/verify/<Token>`; `POST /api/v1/auth/verify/<Token>` legt das Konto an.
- **Abmelden** beendet nur die OpenTodo-Sitzung. Die Sitzung beim Anbieter endet nur mit dem Panel-Schalter „Sign out of … too“, bei Pocket ID wie bei Keycloak.
- **Mail:** Ein Passwort-Reset kommt über `OPENTODO_SMTP_HOST` und `_FROM` an.
- **Rate-Limits:** Pocket ID beantwortet den Tausch des Einmalcodes nach etwa acht Anmeldungen in Folge von einer Adresse mit 429, und OpenTodo beantwortet `/api/v1/auth/oidc/start` nach etwa zwölf schnellen Anmeldungen mit 429 `rate_limited`. Das Skript wartet vor jeder Anmeldung 12 Sekunden. Ein Lauf aller vier Kombinationen dauert etwa 15 Minuten.

## Ausgehende Mail

Einladungen, Passwort-Resets und die Wochenübersicht gehen über Stalwart auf sunni hinaus: `sunni.homelab.example`, Port 465, TLS, als eigenes Absenderkonto `opentodo@homelab.example` (nur Senden, `lib/mail.nix`). Der Absender ist `OpenTodo <opentodo@homelab.example>`. Der Host setzt die `OPENTODO_SMTP_*`-Variablen erst, wenn `hosts/grammi/opentodo-smtp.yaml` existiert, weil OpenTodo bei einer unvollständigen Konfiguration beim Start abbricht; bis dahin meldet eine Build-Warnung, dass keine Mail rausgeht.

1. `just mail-app-password opentodo@homelab.example OpenTodo` legt ein App-Passwort auf sunni an und hebt es in 1Password auf.
2. `just opentodo-smtp-secret` kopiert es nur über Pipes in die sops-Datei. Datei committen, grammi ausrollen.
3. Als Owner unter Einstellungen, Server, Ausgehende E-Mail „Test-E-Mail senden“ drücken. Das Panel nennt die Stufe, die scheitert; die Felder sind dort schreibgeschützt, weil die Variablen gewinnen.

Das App-Passwort lässt sich einzeln widerrufen (`just mail-app-password-revoke opentodo@homelab.example OpenTodo`), ohne andere Dienste zu berühren. Zum Rotieren widerrufen, ein neues anlegen und das Rezept erneut ausführen.

## Backup

Der restic-Job von grammi sichert `/var/lib/private/opentodo` aus dem schreibgeschützten btrfs-Snapshot von `/`, wie bei Grist und Grafana. Der Snapshot entsteht in einem Augenblick, SQLite sieht ihn also als Stromausfall und spielt beim nächsten Start sein WAL ein. Er enthält `opentodo.db`, `push_vapid.pem` und die Anhänge. Der Karten-Cache `cache/` (höchstens 200 MB) bleibt draußen.
Zusätzlich zur Snapshot-Kopie wird OpenTodos eigenes lokales Backup eingeschaltet (entschieden 2026-12-14, Review von #1307). Es ist eine Owner-Einstellung in der Datenbank, keine Umgebungsvariable, Nix kann sie also nicht setzen: Nach dem ersten Start öffnet der Owner Einstellungen, Server, Backups, wählt das lokale Ziel (das Datenverzeichnis, damit restic die Archive mit dem Rest sichert; ausgenommen ist nur `cache/`) und behält einige Tage (etwa 7). Die Namen der Einstellungen an der laufenden Version prüfen.

Woraus wiederherstellen: Der restic-Snapshot ist der Standard, er enthält alles (Datenbank, `push_vapid.pem`, Anhänge) und hat den Restore-Test des Hosts. OpenTodos eigenes Archiv ist der schnelle Weg zurück bei beschädigter Datenbank oder versehentlichem Löschen, wiederhergestellt in der Web-App (der Prozess endet dann mit Status 75 und systemd startet ihn neu, `Restart=on-failure`), und der Rückfall, wenn sich die Snapshot-Kopie der SQLite-Datei nicht öffnen lässt.
`push_vapid.pem` gehört zusammen mit der Datenbank ins Backup. Ohne sie muss jedes Gerät, das Benachrichtigungen eingeschaltet hat, neu abonnieren.
Wiederherstellen bei gestopptem Dienst (Pfade wie in `hosts/grammi/backup.nix`):

```sh
systemctl stop opentodo
restic restore latest --target /root/restore --include /snapshots/restic-grammi/var/lib/private/opentodo
# Dateien nach /var/lib/private/opentodo verschieben, veraltete opentodo.db-wal und opentodo.db-shm entfernen
systemctl start opentodo
```

Geräte führen ihre neueren Änderungen beim nächsten Sync wieder zusammen ([Upstream: nach einer Wiederherstellung](https://github.com/OpenTodoApp/OpenTodo/blob/main/docs/backups.md#after-a-restore-devices)).

## Überwachung

OpenTodo hat keinen Prometheus-Endpunkt. `GET /healthz` braucht keine Anmeldung und liefert `{"status":"ok","version":…}`; seit 1.21.1 ist die Version ohne Sitzung oder API-Token leer. Die SSO des Proxys verbirgt ihn vor den öffentlichen Prüfungen, deshalb fragt der Blackbox-Exporter auf grammi ihn über Loopback ab (`services.publicProbes.local.opentodo`). Der Alarm `LocalProbeDown` feuert nach 5 Minuten; die Dashboard-Zeile heißt „Services on their own host“ in Homelab / Public endpoints. Release-Alter und veröffentlichte Advisories kommen aus `services.pinnedReleases` (`PinnedPackageNewerRelease`).

## Aktualisieren

Nichts bewegt das Paket von selbst, und `just bump` bewegt nur unsere eigenen Flake-Inputs. `PinnedPackageNewerRelease` meldet, wenn ein Release eine Woche alt ist. Vorher die Release Notes lesen: Migrationen gehen nur vorwärts, und der Server legt vor ihnen ein Backup an.

1. `version` in `pkgs/opentodo.nix` setzen und beide Hashes aus der `SHA256SUMS` des Releases übernehmen, gegen die geladenen Dateien geprüft (das Rezept steht im Kopf der Datei).
2. `nix build .#opentodo`, dann grammi ausrollen.
3. Die Version unter Einstellungen, Über prüfen, oder im Dashboard Homelab / OpenTodo (Versions); `/healthz` nennt sie seit 1.21.1 nur mit Token. `journalctl -u opentodo` zeigt die Zeile `opentodo listening`.

Ein Build aus den Quellen (Go und der npm-Build in `web/`) ersetzt das Release-Binary in einem späteren Schritt.

## Home Assistant und techo5

Die OpenTodo-Integration für Home Assistant ([OpenTodoApp/opentodo-homeassistant](https://github.com/OpenTodoApp/opentodo-homeassistant), HACS) macht aus den Listen `todo.`-Entitäten und einen Kalender „Tasks“; die techo5-Shows zeigen sie im eingebauten To-do-Tab und unter Next up auf der Uhr (admin/nixlab#1463).

- **Weg, nur Mesh:** Home Assistant bekommt kein DNS aus dem Mesh, und die SSO des Proxys würde `opentodo.homelab.example` mit ihrer Anmeldeseite beantworten. Deshalb wählt es grammis Mesh-IP auf einem eigenen Traefik-Entrypoint `opentodo-api` an (Port in `hosts/grammi/opentodo-api.json`, 8093), der `/api/` und `/healthz` durchlässt (die Integration prüft es vor dem Token) und sonst nichts (alles andere ist Traefiks 404). Die NetBird-Policy `home-assistant-opentodo-api` (`terraform/netbird/opentodo-api.tf`) lässt nur die Gruppe `home-assistant` hin, `techo5-opentodo-api` die Gruppe `techo5` für das Add-on der Shows `techo5-opentodo`, das je Show ein eigenes API-Token nutzt; die Admin-Arbeitsplätze erreichen ohnehin jeden Port auf grammi (`admin-to-servers`). Klartext-HTTP im WireGuard-Tunnel; am Reverse Proxy gibt es keinen Bypass-Pfad, die API bleibt aus dem Internet heraus.
- **Adresse:** `tofu output opentodo_api_address` (`http://<grammi Mesh-IP>:8093`), die Server-URL der Integration.
- **Host-Prüfung:** nicht nötig. `OPENTODO_BASE_URL` weist nur Schreibzugriffe mit Cookie von einer Browserseite unter anderem Namen ab (`Origin`); die Integration schickt einen Bearer-Token ohne `Origin`.
- **Token:** ein OpenTodo-API-Token „Home Assistant“ mit Full access, damit ein Tipp auf der Show die Aufgabe erledigt (entschieden 2026-12-14). Er liegt nur in 1Password und in Home Assistant, nie auf den Shows.
- **Listen auf der Show:** Today, Inbox und eine Auswahl von Projekten (`esphome.<node>_todo_lists` oder der Reiter Screen der Setup-Seite); Home Assistant darf trotzdem jedes Projekt bekommen. Der Kalender „Tasks“ ist eine Kalenderquelle der Show.
- **Kein Webhook:** Die Integration fragt alle 2 Minuten ab, so bleibt OpenTodos Schutz gegen Anfragen in private Netze an.

Prüfen vom Host von Home Assistant (Mesh): `curl -s -H "Authorization: Bearer <token>" http://<grammi Mesh-IP>:8093/api/v1/me` antwortet 200 mit JSON; von einem Server-Peer (ursalia) kommt keine Verbindung zustande.

## Offen

- Apps, CalDAV, MCP und Kalender-Feeds von außerhalb des Mesh kommen nicht durch die SSO des Proxys (Home Assistant hat einen eigenen Weg, siehe oben). Sie brauchen Bypass-Pfade in `terraform/netbird/reverse-proxy.tf` (`/api/`, `/dav/`, `/.well-known/caldav`, `/mcp`, `/feeds/`), sobald sie genutzt werden; `/healthz` selbst kann dort kein Bypass sein, weil der Helfer nur Pfade nimmt, die auf `/` oder einen Dateinamen enden.

Weiter mit: [OpenTodoFamily betreiben](opentodofamily.md).
