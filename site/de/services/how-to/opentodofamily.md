# OpenTodoFamily betreiben

OpenTodoFamily ist die Haushaltsseite von [OpenTodo](opentodo.md): Aufgaben im Haushalt, Einkauf, Essen, Termine und Kalender, mit einem gemeinsamen Bildschirm für ein Küchentablet. Es läuft auf grammi neben OpenTodo unter `https://opentodofamily.homelab.example` (admin/nixlab#1637). Die Daten des Haushalts bleiben in OpenTodo, in einem Workspace; OpenTodoFamily hält in seiner eigenen SQLite-Datei nur Anmeldungen, das OpenTodo-Token jeder Person (versiegelt), Fotos und ein paar IDs.

## Wo was liegt

| Was | Wo |
| --- | --- |
| Paket (Quell-Build des Tags) | `pkgs/opentodofamily.nix` |
| Modul (Dienst, Härtung, Einstellungen) | `modules/opentodofamily.nix` |
| Host-Teil, Entscheidungen, Probe, Metriken | `hosts/grammi/opentodofamily.nix` |
| Token-Schlüssel (sops, `just opentodofamily-key`) | `hosts/grammi/opentodofamily.yaml` |
| Name im Reverse Proxy, SSO-Gruppen, Traefik-Port | `hosts/grammi/proxy-services.json` |
| DNS-Eintrag (CNAME auf `netbird-proxy.homelab.example`) | `dns/generated.js` (`just dns-gen`) |
| Backup | `hosts/grammi/backup.nix` |
| Dashboard (mit OpenTodo) | `hosts/grammi/dashboards/opentodo.json`, Homelab / OpenTodo |
| VM-Test | `tests/opentodofamily.nix` (`just test-vm opentodofamily`) |

Der Dienst lauscht nur auf `127.0.0.1:7620`, hinter dem NetBird-Reverse-Proxy mit SSO für die Gruppen `homelab` und `homelab_admins`, wie OpenTodo. Das Datenverzeichnis ist `/var/lib/private/opentodofamily` (`DynamicUser`, `StateDirectory`, Modus 0700).

## Einstellungen und warum

| Einstellung | Wert | Grund |
| --- | --- | --- |
| `OTF_PUBLIC_URL` | `https://opentodofamily.homelab.example` | Anfragen an jede andere Adresse werden abgewiesen. Nur über https lässt sich die App auf Handys installieren, offline nutzen und schickt Benachrichtigungen. |
| `OTF_OPENTODO_URL` | `http://127.0.0.1:7610` | OpenTodo über Loopback; einfaches http ist upstream für eine lokale Adresse erlaubt. Hier gesetzt, kann die App es nicht ändern. |
| `OTF_OPENTODO_LINK` | `https://opentodo.homelab.example` | Was „Open OpenTodo“ auf dem Handy öffnet. |
| `OTF_SECRET_KEY_FILE` | der sops-Schlüssel, als Credential | Versiegelt die gespeicherten Tokens. Liegt nicht im Datenverzeichnis und damit nicht im Backup, wie upstream es verlangt. |
| `OTF_SETUP_CODE` | nicht gesetzt | Der Code kommt aus dem Journal (Entscheidung 3a, 2026-12-16): nichts Dauerhaftes aufzuheben. |
| `TZ` | `Europe/Berlin` | Bestimmt, wann ein Tag vorbei ist. |

## Anmelden unter SSO-only

OpenTodo läuft mit SSO-only (`OPENTODO_OIDC_SSO_ONLY=true`, siehe [Single Sign-on](opentodo.md#single-sign-on)), und OpenTodoFamily meldet mit einem OpenTodo-Passwort an; die Anmeldung über OpenTodos SSO ist [OpenTodoApp/OpenTodoFamily#1](https://github.com/OpenTodoApp/OpenTodoFamily/issues/1), noch offen. Entschieden am 2026-12-16 (1a):

- **Der Owner** („Calla“) hat ein Passwort, von SSO-only ausgenommen. Damit verbindet er das Zuhause und nimmt Personen auf (Home, Add, With an account), weil OpenTodoFamily die Listen des Zuhauses mit ihnen teilt, was ein Workspace-Token nicht kann.
- **Mitglieder** haben ihr Konto bei der ersten Pocket-ID-Anmeldung bekommen und kein Passwort. Jedes erstellt in OpenTodo unter Settings, API tokens ein Token: auf den Workspace des Zuhauses beschränkt, mit vollem Zugriff (nicht nur lesen). In OpenTodoFamily wählt es die Anmeldung mit Token und fügt es ein, einmal pro Gerät. OpenTodoFamily weist ein Token ab, das weiter reicht als der Workspace des Zuhauses oder nicht schreiben darf. Wer das Token „OpenTodoFamily“ in OpenTodo widerruft, meldet dieses Gerät ab.
- **Das Küchentablet** meldet der Owner einmal an und markiert es als gemeinsamen Bildschirm.

## Erster Start

1. `just dns-gen` ist im PR; den Eintrag vor dem Deploy mit `just dns-push` setzen.
2. Zuerst OpenTodo sichern, wenn der Deploy es mit aktualisiert (seine Migrationen gehen nur vorwärts), dann grammi deployen.
3. `just netbird-apply` für den Proxy-Dienst.
4. `just opentodofamily-setup-code` legt den Setup-Code des laufenden Starts in 1Password ab (Eintrag „OpenTodoFamily setup code“, Tresor Private), nie auf dem Bildschirm. Ein Neustart erzeugt einen neuen.
5. In OpenTodo legt der Owner einen Workspace für das Zuhause an (Settings, Workspaces, New workspace) und lädt per E-Mail ein, wer dort wohnt. OpenTodoFamily bietet nur einen Workspace an, der dem Owner gehört, nie den persönlichen Standard-Workspace; ohne einen meldet es „You do not own a workspace yet“. Ohne ausgehende E-Mail erscheint die Einladung nur in den Benachrichtigungen des Mitglieds (die Glocke neben seinem Namen), wo es sie annimmt.
6. Den Namen öffnen, über den Proxy anmelden, den Code eingeben. Der Owner meldet sich mit dem OpenTodo-Passwort an und wählt den Workspace. Den Code bald nach Schritt 4 eingeben: Ein Neustart dazwischen (das nächtliche Upgrade, eine sops-Änderung) macht ihn ungültig.
7. Home, Add, With an account nimmt die Mitglieder auf; es fragt nach dem OpenTodo-Passwort des Owners. Bietet 1Password einen Login an, den es für `opentodofamily.homelab.example` gespeichert hat, ist das nicht das OpenTodo-Passwort („The password is not right.“): den OpenTodo-Login des Owners nehmen.

Melden OpenTodo oder OpenTodoFamily nach Ablauf der SSO-Sitzung des Proxys, sie erreichen den Server nicht, einmal am Cache vorbei neu laden (Umschalt+Cmd+R oder ein privates Fenster). Der Service Worker der App beantwortet die Adresse mit `?session_token=` aus seinem Cache, sodass der Proxy sein Cookie nie setzt.

## Backup

Der restic-Job von grammi sichert `/var/lib/private/opentodofamily` aus dem btrfs-Snapshot, wie OpenTodo. Darin liegt `family.db` mit seinem WAL. Der Schlüssel ist nicht dabei: Er liegt in `hosts/grammi/opentodofamily.yaml`, und ohne ihn ist eine Kopie der Datenbank wertlos. Alles, was der Haushalt eingibt, steht in OpenTodo und dessen Backup. Geht `family.db` verloren, das Zuhause mit demselben Workspace neu verbinden und für jede Liste „Use it“ wählen; Fotos sind neu zu wählen, und alle melden sich neu an.

Den Schlüssel zu wechseln heißt, dass sich alle neu anmelden: Dienst stoppen, `family.db` wegschieben, die sops-Datei entfernen, `just opentodofamily-key`, committen, deployen.

## Überwachung

- `GET /healthz` antwortet ohne Anmeldung mit `{"ok":true}`; der Blackbox-Exporter auf grammi fragt es über Loopback (`services.publicProbes.local.opentodofamily`, Alarm `LocalProbeDown`).
- `services.stateMetrics.jobs.opentodofamily` liest `family.db` alle 5 Minuten nur lesend: `opentodofamily_people`, `opentodofamily_devices{kind}` (phone, shared, helper), `opentodofamily_notification_devices`, dazu `opentodofamily_data_bytes{app}` und `opentodofamily_build_info{app,version}` für beide Apps. Nur Zahlen, keine Namen.
- Das Dashboard Homelab / OpenTodo zeigt beide Apps.
- `services.pinnedReleases` meldet ein Release, das älter als eine Woche ist (`PinnedPackageNewerRelease`), und veröffentlichte Advisories.

## Aktualisieren

Upstream veröffentlicht oft. Zuerst `CHANGELOG.md` lesen: Bis 1.0 kann ein neues 0.x einen Schritt brauchen.

1. In `pkgs/opentodofamily.nix` `version` und `commit` setzen, die drei Hashes auf `lib.fakeHash` setzen und je eine Runde bauen (`nix build .#packages.x86_64-linux.opentodofamily`), dabei einsetzen, was nix meldet. Die Schritte stehen im Kopf der Datei.
2. `just test-vm opentodofamily`, dann grammi deployen.
3. Die Version in der App unter Settings, OpenTodo prüfen, oder im Dashboard unter Versions.

Weiter mit: [Mealie-Rezepte auf einer techo5-Show](mealie-techo5.md).
