# Webmail-Plugins (Bulwark)

Bulwark auf sunni betreibt zehn Plugins (admin/nixlab#1169, #1287, #1413). Sie stehen in `hosts/sunni/webmail.nix` (`services.bulwark.plugins`), nie im Admin-Dashboard von Bulwark, das aus ist. Änderungen gehen über Nix und ein Deploy.

## Was läuft

| Plugin | Wirkung hier |
| --- | --- |
| spam-score | zeigt Stalwarts Score und Header einer Nachricht. Das Verdikt ist unzuverlässig: das Plugin erwartet SpamAssassin-Header, Stalwart schreibt `X-Spam-Score: ham\|spam, score=…` |
| send-checks | warnt vor dem Senden bei IBAN, Kartennummer, Stichwort oder Muster im Text und bei Anhängen gesperrter Typen. Warnt nur, blockiert nie |
| reply-all-guardrail | fragt vor „Allen antworten“ an mehr als 5 Empfänger. Erzwungen (`forceEnabled`), die eigene Schwelle der Nutzer kann nicht über 5 steigen |
| calendar-agenda | Agenda-Widget |
| timezones | Zeitzonen neben der Uhr; Einstellungen je Nutzer |
| paperless | Suche, Vorschau und Upload zu Paperless auf ursalia |
| snooze | legt eine Nachricht bis zu einem Datum beiseite (Ordner `Wiedervorlage`, Schlagwort `snooze-…`); der Job auf sunni holt sie zurück, siehe [Wiedervorlage](mail-snooze.md). Das eigene Plugin aus `admin/bulwark-snooze`, gebaut in `hosts/sunni/webmail.nix`, nicht in der Hotfix-Datei |
| smime | signiert, prüft, verschlüsselt und entschlüsselt S/MIME-Mail im Browser (1.7.0). Privilegiert, nur angeboten: jeder Nutzer schaltet es selbst ein. Siehe [Ende-zu-Ende-Verschlüsselung](#e2e) |
| pgp-true-end-to-end | dasselbe für OpenPGP (2.1.0, `paulhenry46/pgp-plugin`). Privilegiert, nur angeboten. Siehe [Ende-zu-Ende-Verschlüsselung](#e2e) |
| calendar-true-end-to-end | verschlüsselt und entschlüsselt Kalendereinträge mit den Schlüsseln des PGP-Plugins (1.1.1, `paulhenry46/calendar-plugin`). Privilegiert, nur angeboten |

Bewusst nicht: external-recipient-warning, nextcloud, gravatar, ai-assistant, translate, languagetool, block-domain, quarantine-release, impersonation-notice, mail-memory, birthdays.

## Ende-zu-Ende-Verschlüsselung (S/MIME, OpenPGP) { #e2e }

Beide Plugins sind privilegiert (`crypto:full`; PGP zusätzlich `email:raw-send`, `http:fetch`, `contacts:write`). Bulwark führt sie in einem Frame auf einer eigenen Origin aus, ihr Code teilt also weder Speicher noch Cookies mit dem Webmail.

- Die Origin ist `plugins.webmail.homelab.example` (`settings.pluginFrameSubdomain = "plugins"`; Bulwark nimmt nur `<Label>.<Webmail-Host>`). Sie hat einen DNS-Alias auf sunni, ein Zertifikat (DNS-01, `acme-names.json`), einen vhost mit der AppSec-WAF in Detect und eine eigene öffentliche Probe. Der vhost proxyt die ganze App wie der Webmail-Name, Login-, JMAP-Proxy- und Session-Routen sind dort also ebenfalls erreichbar; nur `/admin` und `/api/admin` antworten mit 404, außer den signierten Bundles und öffentlichen Einstellungen der Plugins (nur lesend). Die eigene Origin trennt Speicher und Cookies; sie schränkt keine Routen ein.
- Es läuft nur das signierte Bundle des Admins: kein unsignierter und kein vom Nutzer installierter Weg (`pluginsUploadEnabled = false`).
- Schlüssel erreichen weder den Server noch das Repo. S/MIME: eine PKCS#12-Datei, mit der Passphrase des Nutzers verschlüsselt, in IndexedDB des Browsers. PGP: der Schlüssel des Nutzers im Browser.
- Angeboten, nicht erzwungen (Entscheidung 3a): Jeder Nutzer schaltet das Plugin in den Einstellungen ein und importiert ein Zertifikat oder einen Schlüssel.
- Testzertifikate für den ersten Lauf kommen von einer Wegwerf-CA, nie von einer Lab-CA (Entscheidung 7b). Die öffentliche CA wird nach dem Test gewählt.
- Reihenfolge beim Ausrollen: zuerst `just desec-apply` (der Token darf dann DNS-01 für den neuen Namen beantworten), `just dns-push`, dann sunni deployen.

## Aufbau

- Pakete und Modul stammen aus NixOS/nixpkgs#574920 (offen), als Hotfix, bis es im Channel ist: `modules/hotfixes/bulwark-plugins.nix` (die sechs Plugins) und `modules/bulwark-plugins-module.nix` (Kopie des PR-Moduls, per `disabledModules` eingesetzt). Eine Warnung bei der Auswertung meldet, wann `pkgs.bulwark-plugins` die Lab-Markierung nicht mehr trägt: dann Kopie und `disabledModules`-Zeile entfernen.
- Zwei Abweichungen vom PR: Der Signing-Key kommt als systemd-Credential (der Dienst ist ein DynamicUser und kann die sops-Datei nicht lesen), und die Plugin-Registry entsteht mit `jq` statt mit `importJSON` (Import from derivation bricht die Auswertung auf den Macs).
- Plugin-Einstellungen werden zu `plugin-config/<name>.json` im Nix-Store. **Dort keine Secrets.**
- Jedes Plugin-Bundle wird beim Start (`preStart`) mit dem Ed25519-Key `bulwark_plugin_signing_key` aus `hosts/sunni/bulwark.yaml` signiert. Ab Bulwark 1.23 sind zusätzlich ML-DSA-65-Signaturen möglich; ohne Schlüssel dafür (`PLUGIN_SIGNING_PQ_KEY_FILE`) und mit schreibgeschützter Admin-Konfiguration, wie hier, zählt Ed25519 allein. Das Journal meldet das bei jedem Start, das ist erwartet.
- Der Browser lädt Bundles, Signaturen und Einstellungen von `/api/admin/plugins/<id>/bundle`, `…/bundle/signature` und `…/config`. nginx öffnet genau diese drei Pfade, nur GET und HEAD; der Rest von `/api/admin` bleibt 404.
- „Außerhalb der Organisation“ für send-checks: die Domains aus `lib/mail.nix` (`policies.organisation.externalMail.domains`, abgeleitet) plus die Domains der eigenen Adressen des Nutzers. Absenderkennzeichnung und Empfängerwarnung von Bulwark bleiben aus.

## Plugin hinzufügen oder entfernen

1. Eintrag in `services.bulwark.plugins` ergänzen oder entfernen (`{ package = pkgs.bulwark-plugins.<name>; config = { … }; }`). Neue Plugins brauchen zusätzlich ein Rezept in der Hotfix-Datei, bis nixpkgs es hat.
2. `just try sunni`, im Browser prüfen, `just merge <branch>`, von `main` deployen.
3. Ein Deploy startet `bulwark.service` neu: alle Webmail-Konten melden sich neu an.

## Paperless

Das Plugin spricht den Mesh-Namen `paperless.*` von ursalia über Bulwarks serverseitigen Proxy an.

- Der Proxy lehnt private Adressen ab; die Origin ist per Name erlaubt (`PLUGIN_PROXY_PRIVATE_ORIGINS`, aus `lib/host-roles.json`). Der Weg sunni nach ursalia ist durch die Policy `servers-to-servers` (TCP 443) gedeckt.
- ursalia puffert Uploads auf `= /api/documents/post_document/` (`proxy_request_buffering on`): Der Proxy streamt chunked, und Django läse das als leer („No file was submitted“).
- **Jeder Nutzer verbindet seinen eigenen API-Token** in Bulwarks Einstellungen. Er steht nicht im Repo. Der Token liegt mit dem Session-Secret verschlüsselt, das monatlich rotiert: **nach jeder Rotation neu eingeben.** Auch nach einem Restore von sunnis Zustand ist er neu einzugeben; `/var/lib/bulwark/` ist nicht im Backup.
- Der Paperless-Nutzer hinter dem Token ist kein Superuser und braucht: UI Settings view; Documents view und add; Tags, Correspondents, Document Types, Storage Paths view; Tasks view.

## Signing-Key rotieren

1. Schlüssel erzeugen: `openssl genpkey -algorithm ed25519`, mit `scripts/sops-write.sh` in `hosts/sunni/bulwark.yaml` schreiben (nie ausgeben).
2. Deployen. Die Bundles werden beim Start neu signiert.

## WAF

`webmail.homelab.example` bleibt in Detect. Ausnahmen für die Plugin-Routen sind gesetzt: CRS 911100 aus für PUT und DELETE auf `/api/plugin-secrets`, und POST-Bodies von `/api/plugin-proxy` werden nicht geprüft (Uploads bis 100 MB). Vor dem Wechsel auf Block das AppSec-Log auf Treffer dieser Pfade ansehen. Siehe [WAF](../../network/explanation/waf.md).

## Prüfen nach einer Änderung

- `just test-vm bulwark-plugins`: Bundle, Signatur und Einstellungen jedes Plugins durch sunnis nginx-Locations. Vor jedem Bulwark-Update laufen lassen: 1.23 hat die Signaturen auf einen neuen Pfad gelegt, und ohne ihn in nginx lädt kein Plugin.
- `https://webmail.homelab.example/api/admin/plugins/<id>/bundle` antwortet ohne Login mit 401, `/api/admin`, `/api/admin/plugins` und `/api/admin/config` mit 404, PUT und DELETE auf `…/config` mit 404.
- Im Browser: die Plugins sind gelistet, die Konsole zeigt keine CSP- oder Frame-Fehler, send-checks warnt bei einer Test-IBAN an eine externe Adresse (nicht senden), reply-all-guardrail fragt ab 6 Empfängern.

Weiter mit: [OpenTodo betreiben und aktualisieren](opentodo.md).
