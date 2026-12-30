# Neuen Dienst veröffentlichen

Dienste hinter SSO und reine Mesh-Dienste heißen nach dem Produkt (`mealie`, `grafana`), öffentliche Dienste ohne SSO bekommen einen neutralen Namen oder behalten den, an dem ihre Links hängen (#603); neue Webdienste auf grammi nutzen PostgreSQL. Zuerst entscheiden, wie der Dienst erreichbar sein soll – davon hängt ab, welche Dateien sich ändern.

| Erreichbarkeit | Für | Beispiele |
| --- | --- | --- |
| Nur im Mesh | Admin-Oberflächen, Dienste für die eigenen Geräte | `garage-ui`, `ollama` |
| Öffentlich hinter dem Reverse Proxy mit SSO | Web-Apps, die auch von unterwegs ohne NetBird-App erreichbar sein sollen | `mealie`, `grist`, `grafana`, `paperless` |
| Direkt öffentlich | Dienste mit eigenem Login für Maschinen oder alle | `auth`, `s3.aldrin` |

## Nur im Mesh

1. Auf dem Host einen vHost mit `lab.vhosts.<name> = { port = …; meshOnly = true; }` – Zertifikat über DNS-01 (deSEC), Allow-Liste nur fürs Mesh, Security-Header und Wartungsschalter kommen mit ([Web-Grundlage](../../network/explanation/web-baseline.md#der-vhost-helfer)). `meshOnly` trägt den Namen auch in `lab.meshNames` ein (`modules/mesh-names.nix`); ein Dienst ohne `lab.vhosts` (ein Caddy, Traefik) setzt `lab.meshNames` selbst.
2. `just host-roles` – der Name landet in `lib/host-roles.json` (`meshNames`), daraus macht `terraform/netbird/mesh-services.tf` eine eigene NetBird-DNS-Zone mit A/AAAA-Record(s) auf die Mesh-Adresse(n) jedes Hosts, der ihn bedient; öffentliches DNS kennt den Namen nicht. `nix flake check` schlägt fehl, solange die Datei veraltet ist.
3. `just netbird-apply` – neue Zonen kommen seit NetBird 0.81 ohne Neustart bei den Clients an.
4. Braucht der Dienst ein Zertifikat per DNS-01: `just desec-names` und `just desec-apply` – jeder deSEC-Token darf nur die `_acme-challenge`-Records der Namen seines Hosts schreiben (`terraform/desec-tokens/acme-names.json`, abgeleitet aus `security.acme.certs`). `nix flake check` schlägt fehl, solange die Datei fehlt.
5. Host deployen, `just topology` (neuer vHost).

## Öffentlich hinter dem Reverse Proxy

Für Dienste auf grammi:

1. Eintrag in `hosts/grammi/proxy-services.json`: Name → App, Port, Pocket-ID-Gruppen, optional `start` (wohin `/` weiterleitet). Tofu (`reverse-proxy.tf`), Traefik und `topology.nix` lesen dieselbe Datei; der Proxy erreicht jede App über Traefik `:8090`.
2. Der Dienst lauscht nur auf `127.0.0.1` – Traefik verbindet sich über Loopback, mehr braucht es nicht ([Apps auf grammi](../../network/explanation/access.md#apps-auf-grammi-nur-uber-traefik-8090)).
3. `just dns-gen`, `just dns-push`: Der CNAME `<name>` → `netbird-proxy.homelab.example` entsteht aus derselben Datei (`hosts/grammi/netbird-proxy.nix`) – einige Minuten vor dem Apply pushen, sonst cacht der Resolver NXDOMAIN.
4. Erst grammi deployen, dann `just netbird-apply`. Das ruft am Ende `just netbird-proxy-certs` auf: Es fragt jeden neuen Namen einmal von außen ab, damit der Proxy sein Zertifikat holt, und startet `netbird-proxy` danach einmal neu – sonst hängt das Dashboard bei „Issuing certificate…“ (NetBird-Diskussion #7118).

Dienste auf anderen Hosts bekommen eine eigene Ressource in `terraform/netbird/reverse-proxy.tf` mit dem Host als Peer-Ziel (Beispiele: `paperless` auf ursalia – SSO für die App, Freigabelinks unter `/share/` ohne Anmeldung –, `doku` auf aldrin). Ihr Name kommt in `terraform/netbird/proxy-names.json` (Ressourcenname → Name), die Ressource nimmt ihn von dort (`domain = local.proxy_names.services.<ressource>`) und kommt in den `check`-Block am Ende der Datei. Auch hier: erst `just dns-gen` und `just dns-push`, `just netbird-apply` erledigt die Zertifikate.

Host und Port des Ziels werden nicht in der Ressource getippt: Das Modul, das den Listener öffnet, setzt `lab.proxyBackends.<dienst>.port` aus derselben Bindung wie sein nginx-vhost (`<dienst>` ist der Schlüssel der Ressource in `reverse-proxy.tf`; das Modul prüft, dass auf dem Port ein TLS-Listener an einer Nicht-Loopback-Adresse lauscht). `just proxy-backends` schreibt `terraform/netbird/proxy-backends.json`, die Ressource nimmt Peer und Port aus `local.backend.<dienst>`, und der Flake-Check `proxy-backends` schlägt fehl, solange die Datei veraltet ist. Der Check belegt, dass die Datei aktuell ist, nicht dass sie angewendet wurde: Die Hosts deployen per Pull, also `just netbird-apply` gleich mit dem Merge einer Port-Änderung ausführen, sonst antwortet der Name nach dem nächtlichen Pull mit 502.

**Ein Name, mehrere Pfade** (öffentlich und SSO nebeneinander, oder ein Pfad gesperrt): den Dienst in `local.path_services` in `reverse-proxy.tf` eintragen – Pfad, `access_action` (`inherit` = SSO, `bypass` = ohne Anmeldung, `block` = 403), Optionen – und die Targets aus `local.path_targets` nehmen. Der Helper baut ein Target je Pfad, schaltet alle gemeinsam auf die Wartungsseite und prüft beim Plan die Regeln: bypass-/block-Pfade enden auf `/`, das Catch-all `/` ist `inherit`, ein Target mit Secret-Header bleibt `inherit`. Danach die Pfade in `just netbird-proxy-smoke` ergänzen (Prüfung von außen per `curl --resolve`) und es nach dem Apply laufen lassen, auch im Wartungsmodus.

## Direkt öffentlich

nginx-vHost auf dem Host (ACME per DNS-01), der Name als `lab.dnsAliases."<name>"` in der Konfiguration des Hosts (CNAME auf den Host, `modules/dns-lab.nix`; danach `just dns-gen`, `just dns-push`), CrowdSec liest die nginx-Logs mit. Nur für Dienste, die ohnehin eine eigene Anmeldung haben. Weitere Records: [Öffentliche DNS-Records anlegen](../../network/how-to/dns-records.md).

## Danach

- Doku: [Services](../reference/services.md), bei neuem Host-Verzeichnis-Inhalt auch [Inhalt von hosts/&lt;host&gt;/](../../hosts/reference/host-directory.md).
- Dual-Stack, wo es geht (A und AAAA).
- Wartungsschalter und Fehlerseiten: [Wartungsmodus](../../operate/how-to/maintenance.md#new-service) – auf grammi automatisch, auf anderen Hosts ein Eintrag im Host.

Weiter mit: [Container-Image aktualisieren](container-images.md).
