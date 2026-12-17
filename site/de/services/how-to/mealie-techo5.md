# Mealie-Rezepte auf einer techo5-Show
Das Katalog-Add-on **techo5-mealie** (nachtschatt3n/techo5-mealie) zeigt Mealies Einkaufsliste, Essensplan und Rezepte auf einem Echo Show mit techo5: eine Seite je Schritt mit den Zutaten dieses Schritts in Fett, ein Timer je Zeitangabe im Schritt, der Bildschirm bleibt beim Kochen an, und „nächster Schritt“ per Sprache über Home Assistant (admin/nixlab#1544, #1545). Diese Seite sagt, wie die Show Mealie erreicht und wie man es einrichtet.
## Wo was liegt
| Was | Wo |
| --- | --- |
| Port des API-Entrypoints | `hosts/grammi/mealie-api.json` |
| Traefik-Entrypoint `mealie-api` und Router | `hosts/grammi/traefik.nix` |
| Warum es einen zweiten Weg hinein gibt | `hosts/grammi/mealie.nix` (Kommentar oben) |
| NetBird-Gruppe `mealie-api` und Policy `techo5 -> mealie-api` | `terraform/netbird/mealie-api.tf` |
| NetBird-Gruppe `techo5` der Shows | `terraform/netbird/techo5.tf` |
| Token für ein Konto, das sich nicht selbst anmelden kann | `scripts/mealie-api-token.sh` |
## Wie die Show Mealie erreicht
Das Add-on ruft nur Pfade unter `/api/` auf und schickt ein Mealie-API-Token als `Authorization: Bearer`. `mealie.homelab.example` geht dafür nicht: Das SSO des Reverse Proxys antwortet mit seiner Anmeldeseite, und der Entrypoint `apps` (:8090) routet nach Host-Namen, den die Show nicht senden kann, weil sie kein DNS aus dem Mesh übernimmt. Deshalb hat grammi einen eigenen Traefik-Entrypoint, `mealie-api` auf Port 8092, mit einem Router, `PathPrefix(/api/)` zu Mealie, ohne Host-Bedingung. Alles andere auf diesem Port antwortet 404.

Dieser Port umgeht das SSO, deshalb lässt die NetBird-Policy `techo5-mealie-api` nur die Gruppe `techo5` hin, TCP 8092, nur zu grammi. Die Admin-Workstations erreichen ihn auch, über `admin-to-servers`, wie jeden Port auf grammi. Die Firewall von grammi öffnet außerhalb des Mesh nur 80 und 443, der Port ist also nicht im Internet. Er spricht unverschlüsseltes HTTP, innerhalb von WireGuard. Die Anmeldung ist Mealies Token-Prüfung.
## Einrichten
1. grammi deployen, dann `just netbird-apply`. Die Ausgabe `mealie_api_address` von `terraform/netbird` ist die Adresse für das Add-on, `http://<Mesh-IP von grammi>:8092`.
2. Von einem Peer in `techo5` (oder einer Admin-Workstation) prüfen: `curl -s http://<Mesh-IP von grammi>:8092/api/app/about` liefert Mealies JSON mit der Version; `curl -s -o /dev/null -w '%{http_code}' http://<Mesh-IP von grammi>:8092/` ist `404`.
3. Mealie-Tokens haben keine Scopes und tragen alle Rechte ihres Nutzers. Deshalb kommt das Token von einem eigenen Mealie-Nutzer, `kitchen-show`, im Haushalt, dessen Essensplan und Einkaufslisten die Show zeigen soll (Homelab, Entscheidung 15a in #1545). Es ist ein Mealie-Konto ohne Pocket ID: Die Anmeldung bei Mealie läuft über das SSO des Reverse Proxys, das nur `homelab` und `homelab_admins` hereinlässt. Ein Mealie-Admin legt es unter Admin, Users, Create an (Anmeldeart Mealie, ein zufälliges Passwort, das niemand aufhebt, keine Rechte). Danach erzeugt `scripts/mealie-api-token.sh kitchen-show techo5-kitchen "Mealie kitchen-show (techo5)" "<Notiz>"` das Token auf grammi mit Mealies eigenem Code und legt es als Login-Eintrag in 1Password ab, ohne Anzeige. Das Token liegt nicht im Repository und nicht in sops: Kein Host liest es, nur das Add-on, das es als `secret`-Einstellung auf dem Gerät hält (Entscheidung 2b). Widerrufen heißt: das Token oder den Nutzer in Mealie löschen.
4. Auf der Setup-Seite der Show: System, Add-ons, Mealie. Zustimmen, Adresse und Token eintragen, Test drücken. Dort sollte „Mealie 3.31.0, signed in“ stehen (oder die aktuelle Version).
5. Home Assistant: der Sprach-Blueprint des Add-ons `blueprints/automation/techo5_mealie_by_voice.yaml` und eine Tessera-Kachel, die die Aktion `esphome.<node>_addon_command` mit `addon: techo5-mealie`, `command: show`, `args: {"page": "today"}` ausführt (#1545).
## Fehlersuche
- Test meldet „a sign-in page in front of it“: Die Adresse ist `mealie.homelab.example`, stattdessen Mesh-IP und Port 8092 nehmen.
- Test kann nicht verbinden: Die Show ist nicht in der NetBird-Gruppe `techo5`, oder `just netbird-apply` ist noch nicht gelaufen.
- 401: Das Token wurde widerrufen, oder sein Nutzer wurde gelöscht oder aus `mealie_user` genommen.

Weiter mit: [Services](../reference/services.md).
