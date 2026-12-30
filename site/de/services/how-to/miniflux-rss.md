# RSS mit Miniflux

Miniflux ist der Feed-Reader des Labs auf ursalia unter `https://miniflux.homelab.example` und ersetzt den gehosteten Feedbin-Account (admin/nixlab#1556). Reeder Classic auf macOS und iOS bleibt der Client, über Minifluxs Google-Reader-API. Diese Seite sagt, wie es verdrahtet ist, wie du dich zum ersten Mal anmeldest, wie die Feeds aus Feedbin herüberkommen und wie du die Clients einrichtest.

## Wo was liegt

| Was | Wo |
| --- | --- |
| Host-Teil (Dienst, nginx, WAF, Metriken, Backup) und die Begründungen | `hosts/ursalia/miniflux.nix` |
| ReactFlux, die Web-Oberfläche mit drei Spalten (statische Dateien) | `pkgs/reactflux.nix`, ausgeliefert von `hosts/ursalia/miniflux.nix` |
| VM-Test | `tests/miniflux.nix` (`just test-vm miniflux`) |
| Pocket-ID-Client | `terraform/pocket-id/miniflux.tf` |
| OIDC-Client-Secret (sops, `just miniflux-oidc-secret`) | `hosts/ursalia/miniflux-oidc.yaml` |
| Notfall-Admin-Passwort (sops, `just miniflux-secrets`) | `hosts/ursalia/miniflux.yaml` |
| Reverse-Proxy-Dienst, Zugriff pro Pfad | `terraform/netbird/reverse-proxy.tf` (`local.path_services.miniflux`) |
| SSO-Gruppen `miniflux_users`, `miniflux_admins` | `terraform/netbird/people.tf` |
| Dashboard | `hosts/grammi/dashboards/apps/miniflux.json` |

Miniflux lauscht nur auf `127.0.0.1:8150`. Im Mesh beantwortet nginx auf ursalia `miniflux.homelab.example`; aus dem Internet erreicht der NetBird-Proxy einen nginx-Listener auf Port 8101. Die Datenbank ist PostgreSQL auf ursalia, im nächtlichen Dump, den der restic-Job nach aldrin mitnimmt.

## Wer ohne die Anmeldung des Proxys hineinkommt

Die Web-Oberfläche liegt hinter der SSO des Proxys (`miniflux_users`, `miniflux_admins`). Drei Pfad-Präfixe gehen ohne sie durch, weil die Clients kein SSO können und Miniflux dort die eigenen Zugangsdaten prüft:

| Präfix | Was | Zugangsdaten |
| --- | --- | --- |
| `/v1/` | REST-API | API-Schlüssel (Einstellungen > API-Schlüssel) |
| `/reader/` | Google-Reader-API (Reeder Classic, NetNewsWire) | Integrations-Benutzername und -Passwort |
| `/accounts/` | `/accounts/ClientLogin` der Google-Reader-API | Integrations-Benutzername und -Passwort |

Der Proxy-Listener begrenzt die Anfragen auf diese Präfixe (429 über 10 pro Sekunde je Client-Adresse und über 10 pro Minute auf `/accounts/ClientLogin`), weil Miniflux kein eigenes Limit für Anmeldeversuche hat. Die Fever-API steht nicht in der Liste; sie geht nur im Mesh.

Wiederholte falsche Passwörter auf `/accounts/ClientLogin` (sechs Antworten `401`) lassen CrowdSec den Aufrufer mit `LePresidente/http-generic-401-bf` auf allen Bypass-Pfaden von ursalia sperren. Der Heimanschluss ist von diesem Szenario ausgenommen, jede andere Adresse nicht. Wer von anderswo testet, schickt wenige Anfragen statt zwanzig und hebt eine Sperre auf ursalia mit `cscli decisions delete --ip <Adresse>` auf.

`/metrics` liefert nginx nicht aus. Alles andere, auch die OIDC-Anmeldung unter `/oauth2/`, braucht die SSO des Proxys oder das Mesh.

## Erste Anmeldung

1. Nach dem Merge, von `main` aus: `just netbird-apply`, `just pocketid-apply`, `just desec-names`, `just dns-push`. Danach `just miniflux-secrets` und `just miniflux-oidc-secret`, die beiden sops-Dateien in einem Folge-Commit auf `main` einchecken und ursalia mit `just try-confirm` ausrollen.
2. Das Notfall-Passwort in 1Password ablegen: `sops decrypt --extract '["miniflux_admin_password"]' hosts/ursalia/miniflux.yaml`. Das Konto heißt `breakglass`.
3. `https://miniflux.homelab.example` öffnen, die Schaltfläche „Homelab SSO“ drücken und mit Pocket ID anmelden. Miniflux legt einen normalen Benutzer mit deinem Pocket-ID-Benutzernamen an.
4. Sobald das klappt, `disableLocalAuth = true` in `hosts/ursalia/miniflux.nix` setzen und ausrollen. Das Passwortformular verschwindet, das Notfallkonto mit ihm. Zurück kommst du mit `miniflux -reset-password` auf ursalia oder mit dem Schalter auf `false` für ein Deploy.

Miniflux kennt keine Gruppenzuordnung: Mitglieder von `miniflux_users` und `miniflux_admins` sind alle normale Benutzer. Adminrechte (Benutzerverwaltung) hat das Notfallkonto, bis du sie einem Benutzer unter Einstellungen > Benutzer gibst.

Endet der Callback in einem 403 (Upstream-Issue miniflux/v2#4259), notiere die Uhrzeit und sieh ins nginx-Journal auf ursalia. Callback-URL und `BASE_URL` müssen genau `https://miniflux.homelab.example/oauth2/oidc/callback` und `https://miniflux.homelab.example` sein.

## Feeds aus Feedbin übernehmen

1. In Feedbin: Einstellungen > Konto > Abonnements exportieren (OPML).
2. In Miniflux: Feeds > Import, die OPML-Datei wählen.

Die OPML-Datei enthält Feeds und Ordner, aber weder den Gelesen-Status noch die markierten Artikel. Beides lässt sich über die APIs übernehmen: Feedbin listet ungelesene und markierte Artikel, und Miniflux nimmt alte Artikel samt Status und Stern über `POST /v1/feeds/{feedID}/entries/import` an. Das ist am 2026-12-19 mit einem einmaligen Skript geschehen (admin/nixlab#1556). Markierte Artikel aus nicht mehr abonnierten Feeds liegen im deaktivierten Feed „Feedbin-Archiv“; wer ihn löscht, löscht auch sie. Behalte den Feedbin-Account, bis die Clients unten laufen, und kündige ihn dann.

## Drei Spalten im Browser: ReactFlux

[ReactFlux](https://github.com/electh/ReactFlux) zeigt links Ordner und Feeds, in der Mitte die Artikelliste und rechts den Artikel, auf denselben Daten wie die eigene Oberfläche von Miniflux. Es liegt unter `https://miniflux.homelab.example/ReactFlux/`; von außen kommt zuerst die SSO des Proxys.

1. ReactFlux öffnen und „Mit Pocket ID anmelden“ wählen. Nach der Anmeldung legt ReactFlux für diesen Browser einen eigenen API-Schlüssel an.
2. Der Browser behält den Schlüssel in seinem lokalen Speicher, jeder Browser braucht das also einmal. Um ein Gerät abzumelden, den Schlüssel in Miniflux unter Einstellungen > API-Schlüssel löschen; im Namen stehen „ReactFlux“, das Gerät und die Uhrzeit.
3. Einstellungen > Erscheinungsbild: „Layout der Artikelliste“ = Spalte für die drei Spalten, „Titelbild-Anzeigemodus“ = Miniaturbild für kleine Bilder in der Liste.

Die Seite darf nur die eigene Adresse ansprechen (Content-Security-Policy); Bilder und eingebettete Player in Artikeln laden weiterhin von ihren Seiten. Feeds ohne Symbol in Miniflux zeigen ein Standardsymbol, weil die App sonst DuckDuckGo danach fragen würde. Ihre Update-Prüfung und HLS-Videostreams gehen aus demselben Grund nicht.

## Reeder Classic

Reeder Classic kann kein OIDC. Es meldet sich mit einem Integrations-Passwort an, das du in der Miniflux-Oberfläche setzt:

1. Einstellungen > Integrationen > Google Reader: einschalten, einen Benutzernamen und ein langes Passwort wählen, speichern. Beides kommt in 1Password. Das ist nicht deine SSO-Anmeldung.
2. In Reeder Classic (Mac und iPhone): ein Konto vom Typ Google Reader anlegen (oder „Miniflux“, falls deine Version den Eintrag hat), Server `https://miniflux.homelab.example`, Integrations-Benutzername und -Passwort.
3. NetNewsWire und Reeder Classic nutzen beide die Google-Reader-API; die Fever-API ist von außen nicht erreichbar.

Ob das Serverfeld die reine URL oder den Endpunkt `https://miniflux.homelab.example/reader/api/0/` will, hängt von der Reeder-Version ab; beide führen auf die oben genannten Pfade. Auf einem Gerät ist das beim Schreiben der Seite nicht ausprobiert.

## NetNewsWire

NetNewsWire ist die offene Alternative: ein Konto vom Typ „FreshRSS“ anlegen (es spricht die Google-Reader-API), Server `https://miniflux.homelab.example`, derselbe Integrations-Benutzername und dasselbe Passwort.

## Später lesen in Readeck, Links merken in Karakeep

„Speichern“ in Miniflux schickt einen Artikel an alle aktivierten Integrationen. Deshalb ist nur Readeck als Integration eingetragen, Karakeep hat in ReactFlux einen eigenen Knopf.

- **Readeck:** dort einen API-Schlüssel erzeugen, der Lesezeichen anlegen darf. In Miniflux unter Einstellungen > Integrationen die URL `https://readeck.homelab.example` und den Schlüssel eintragen. Das automatische Senden neuer Artikel bleibt aus, sonst landet jeder Artikel dort. In ReactFlux heißt der Knopf „In Readeck speichern“. Von ursalia aus löst sich der Name zu einer Mesh-Adresse auf, deshalb setzt der Host `INTEGRATION_ALLOW_PRIVATE_NETWORKS`.
- **Karakeep:** dort unter Einstellungen > API-Schlüssel einen Schlüssel mit dem Recht `bookmarks:readwrite` erzeugen, `just miniflux-karakeep-key` ausführen, die Datei committen und ursalia deployen. Der Knopf „In Karakeep merken“ legt die Adresse des Artikels als Lesezeichen an. nginx setzt den Schlüssel ein, der Browser sieht ihn nicht. Wer den Knopf benutzt, speichert in das Karakeep-Konto, zu dem der Schlüssel gehört.

## KI-Zusammenfassungen (Probe)

[miniflux-ai](https://github.com/Qetesh/miniflux-ai) setzt deutsche Zusammenfassungen über neue ungelesene Artikel einiger Feeds. Es fragt alle 15 Minuten nach und nutzt das Modell `qwen3:14b` auf zorlock, kein Artikel geht in eine Cloud. Die Feeds stehen in `hosts/ursalia/miniflux-ai.nix`.

- **Feed hinzufügen:** die Adresse der Website in `feeds` eintragen und in Miniflux beim Feed entweder den Volltext einschalten oder „Updates ignorieren“. Sonst überschreibt der nächste Abruf die Zusammenfassung.
- **Schlüssel:** in Miniflux unter Einstellungen > API-Schlüssel einen Schlüssel erzeugen, `just miniflux-ai-key` ausführen, die Datei committen und ursalia deployen.
- **Abschalten:** `systemctl stop podman-miniflux-ai` hält es bis zum nächsten Deploy oder Neustart an. Die Zusammenfassungen stehen im gespeicherten Artikel und bleiben dort.

## Optionales Theme

Einstellungen > Darstellung > Eigenes CSS nimmt eingefügtes CSS. Ein Theme wie [modernflux](https://github.com/ryanccn/modernflux) lässt sich dort einfügen (das Stylesheet in das Feld kopieren, kein `@import` einer externen URL, das hält das Lab aus seinen Seiten heraus). Prüfe die Lizenz des Themes, bevor du es in eine Datei dieses Repos kopierst.

## Betrieb

- **Metriken:** `miniflux_*` und Go-Laufzeitmetriken auf Loopback, von victoria auf grammi abgefragt (Job `ursalia-miniflux`), Dashboard Apps / Miniflux.
- **Aktualisieren:** Das Paket kommt aus nixpkgs. `PinnedPackageNewerRelease` meldet sich, wenn Upstream eine Woche ein Release hat und nixpkgs hinterherhinkt. Miniflux migriert seine Datenbank beim Start, nur vorwärts. ReactFlux wird aus einem Versions-Tag gebaut. Eine neuere Version meldet kein Alert, weil Upstream keine GitHub-Releases veröffentlicht; überwacht werden nur die Sicherheitshinweise. Die Schritte stehen in `pkgs/reactflux.nix`.
- **Wiederherstellen:** der Dump in `/var/backup/postgresql` (restic-Job nach aldrin); die Hinweise stehen in `hosts/ursalia/backup.nix`.
- **Entfernen:** die Schritte stehen am Ende des Kopfes von `hosts/ursalia/miniflux.nix`.
