# just-Rezepte

| Rezept | Zweck |
| --- | --- |
| `just try <host>` | Aktuellen Themen-Branch auf einen Host deployen und ihn dort halten, bis der Branch gemergt ist ([Branch vor dem Merge testen](../how-to/try-branch.md)) |
| `just try-confirm <host> [minutes] [via]` | Wie `try`, rollt aber von selbst zurück, wenn der Host nicht innerhalb der Frist erreicht und bestätigt wird ([mit automatischem Zurückrollen](../how-to/try-branch.md#confirm)) |
| `just net-snapshot <host> [label]` / `net-diff <host> [vorher] [nachher]` | Snapshot des Netzzustands eines Hosts (Adressen, Routen, Regeln, DNS, NetBird-Allowlist) unter `.net-snapshots/` und sein normalisierter Diff ([Snapshot vorher und nachher](../how-to/try-branch.md#net-snapshot)) |
| `just release <host>` / `holds` | Halt ohne Merge aufheben / alle Halte anzeigen |
| `just reboot-zorlock` / `zorlock-authrestart-password` | zorlock jetzt mit Authenticated Restart neu starten (aus dem Heimnetz) / das Kennwort dafür in sops ablegen |
| `just test-vm [Name …]` | Die NixOS-VM-Tests (`checks.x86_64-linux`, je einer pro `tests/*.nix` mit Test-Driver), auf ursalia gebaut: alle oder nur die genannten; die Zeilen darunter sind die mit eigener Seite |
| `just test-vm restic-verified` | Erzwungene Backup-Fehler in einer Wegwerf-VM auf ursalia ([Wann ein Backup als erfolgreich gilt](../explanation/monitoring.md#backup-verified)) |
| `just test-vm gw-remote-private-users` | gw-remote im User-Namespace in einer Wegwerf-VM auf ursalia: OpenVPN, nftables, WireGuard im Container, dann der Switch zurück ohne |
| `just test-vm forwarding` | Der Forward-Filter in Wegwerf-VMs auf ursalia: nichts von einem Nachbarn ins Overlay oder auf eine Container-Bridge ([Exit-Nodes](../../network/explanation/network.md)) |
| `just testbed <App> [Kombination …]` | Die Kombinationen des Teststands für eine App (`legacyPackages.x86_64-linux.testbed.<app>`), auf tummi als `agent-test` gebaut: alle oder die genannten; jede Ausgabe hat eine `report.md` ([Eine App gegen OIDC-Provider, Proxies und Datenbanken testen](../how-to/testbed.md)) |
| `just forward-probe <host>` | Live-Prüfung auf einem routenden Host: ein Namespace-Nachbar darf das Mesh nicht erreichen; nur zur Laufzeit, räumt auf |
| `just restore-test <host> [isolation]` | grammi, zummi oder sunni aus restic in eine Wegwerf-VM ohne Netz auf ursalia zurückholen und die RTO messen ([Restore testen](../how-to/restore-test.md)) |
| `just check <host>` | `git pull` + `nixos-rebuild dry-activate` |
| `just secrets <host>` / `pull-secrets <host>` | Host-Secrets auf dem Host editieren und zurückholen |
| `just topology` | Topologie-Dashboard neu erzeugen (sonst schlägt `nix flake check` fehl) |
| `just inventory` | Das geprüfte Inventar mit allem Abgeleiteten anzeigen ([Inventar](../../hosts/reference/inventory.md)) |
| `just inventory-test` | `inventory.json` prüfen, die Tests der Validierung laufen lassen, Schema auf Aktualität prüfen |
| `just inventory-schema` | `inventory.schema.json` nach einer Formatänderung neu erzeugen |
| `just inventory-diagram` | Das Diagramm aller Felder auf [Inventar-Schema](../../hosts/reference/inventory-schema.md) nach einer Formatänderung neu erzeugen |
| `just inventory-collect [--force] [host …]` | SSH-Host-Keys, Interfaces (MAC, Medium, Link-Local) und Hardware (Hersteller, Modell, Produkt-ID, Seriennummer) von den Geräten in `inventory.json` holen – füllt Lücken und meldet Abweichungen; `--force` übernimmt die Werte des Geräts |
| `just services [--json]` | Was die Dienste des Inventars betreiben, aus den Host-Konfigurationen: Version, Lizenz, Sprache ([Software-Sicht](../../hosts/reference/inventory.md#software)) |
| `just sbom [host …]` | SBOM (CycloneDX, SPDX, CSV) des laufenden Systems jedes Hosts nach `sbom/` ([Software-Sicht](../../hosts/reference/inventory.md#software)) |
| `just wifi-qr [ssid]` | Ein WLAN von gruffi: SSID, PSK, Verschlüsselung und ein QR-Code zum Verbinden, aus `openwrt/gruffi/uci.nix` und dessen `secrets.yaml` (gibt den PSK aus); ohne SSID die Liste der WLANs |
| `just known-hosts` | `~/.ssh/known_hosts.nixlab` aus dem Inventar schreiben – für eine Workstation außerhalb dieses Repos; gusto bekommt die Schlüssel systemweit |
| `just netbird-plan` / `netbird-apply` | NetBird-Account ändern; apply schreibt auch `expected-peers.json` (committen, grammi deployen) und `admin-peers.json` (committen, aldrin und ursalia deployen) neu |
| `just netbird-proxy-certs` | Proxy-Diensten ohne Zertifikat eins holen und das Dashboard nachziehen (NetBird #7118); läuft am Ende von `netbird-apply` |
| `just netbird-key <host>` | Neuer Setup-Key für einen Host, 24 h Zeit zum Deployen – ein gezieltes `tofu apply` nur dieses Keys; Tofu zeigt den Plan und fragt vorher, wie bei jedem `netbird-key*`-Rezept |
| `just netbird-key-techo5` | Setup-Key für ein TECHO5-Gerät (Echo Show 8) in die Zwischenablage des Macs, nie ausgegeben; 24 h gültig, Schritte in `terraform/netbird/techo5.tf` |
| `just netbird-import` | Tofu-State aus dem Account neu aufbauen – nur nötig, wenn auch git ihn nicht hat ([Tofu-State](../../hosts/explanation/nixos-opentofu.md#state)) |
| `just netbird-renew-token` | Service-User-Token erneuern (90 Tage gültig; Alarm NetbirdTokenExpiring drei Wochen vorher) |
| `just tf-state-passphrase` | Einmalig: Passphrase für die Tofu-States nach `terraform/secrets.yaml` (überschreibt nie) |
| `just tf-state-rekey` | Neue zufällige State-Passphrase, alle States damit neu verschlüsselt und mit `terraform/secrets.yaml` in einem Commit; im Haupt-Checkout auf main, danach pushen. Die alten Chiffrate bleiben in der git-Historie |
| `just telemetry-credentials [user]` | Passwörter für grammis Metrik-/Log-Eingang (vmauth, ein Benutzer pro Absender in `hosts/grammi/telemetry-ingest.json`): ergänzt fehlende, oder ein neues für `user`; landet in `hosts/grammi/telemetry-ingest.yaml` und in der `telemetry.yaml` des Absenders, wird nie ausgegeben |
| `just github-key <host>` | Neuer GitHub-Deploy-Key für einen Host (Schlüssel per sops, Registrierung per Tofu) |
| `just github-plan` / `github-apply` | Repos und Deploy-Keys auf GitHub ändern |
| `just garage-plan` / `garage-apply` | Buckets, Keys und Rechte in Garage auf aldrin ändern (`terraform/garage`) |
| `just host-backup-secrets <host>` | Den Garage-Schlüssel des Buckets `<host>-backups` aus dem Tofu-State (Output `backup_keys`; nur dort angelegte Schlüssel, ein importierter wird abgelehnt) und ein neues Repository-Passwort nach `hosts/<host>/backup.yaml` schreiben, das Passwort zusätzlich in die Zwischenablage für 1Password – einmal, nach `garage-apply` |
| `just data-backup-secrets <host>` | Dasselbe für den Bucket `<host>-data-backups` nach `hosts/<host>/backup-data.yaml` (`modules/restic-data.nix`) – einmal pro Host, nach `garage-apply` |
| `just garage-admin-token` | Garages Admin-Token per SSH von aldrin nach `terraform/secrets.yaml` kopieren – einmal, und wieder nach jeder Rotation |
| `just spamhaus-dqs-key` | Spamhaus-DQS-Key für aldrins Backup-MX (`hosts/aldrin/backup-mx.nix`), ohne Echo eingelesen und auf aldrin gesetzt (die Workstation kann dessen `secrets.yaml` nicht öffnen), dann zurückgeholt; auch zum Rotieren. Danach committen und aldrin deployen |
| `just desec-key <host>` / `desec-verify` | deSEC-Token tauschen (Konto nach den Namen des Hosts) bzw. Scopes von jedem Host aus prüfen |
| `just desec-expiry` | Ablaufdaten der Tokens mit Laufzeit schreiben: ACME-Tokens (ursalia, zorlock) nach `terraform/desec-tokens/acme-expiry.json`, DNSControl-Tokens und dyndns-Token nach `token-expiry.json`; läuft nach `desec-apply`, `desec-key`, `desec-dnscontrol-key` und `desec-ddns-key` (committen, grammi deployen; Alarm DesecTokenExpiring 30 Tage vorher) |
| `just pocketid-api-key` / `pocketid-api-key-expiry` | Tofus Pocket-ID-API-Key in `terraform/secrets.yaml` ablegen und sein Ablaufdatum nach `terraform/pocket-id/api-key-expiry.json` schreiben (das zweite Rezept allein aktualisiert nur das Datum, von einem Admin-Gerät; `pocketid-plan` und `pocketid-apply` rufen es zuerst auf). Beide Dateien committen, grammi deployen; Alarm PocketIdApiKeyExpiring 30 Tage vorher |
| `just mdm-ca` | Root-CA, Geräte-CA, Webhook-Zertifikat und API-Schlüssel des Apple-MDM-Servers, einmalig (`secrets/mdm-*`, `hosts/grammi/nanohub.yaml`); läuft kein zweites Mal, eine neue CA sperrt alle registrierten Geräte aus |
| `just desec-plan [konto]` / `desec-apply [konto]` | Tofu für die Tokens eines deSEC-Kontos aus `terraform/desec-accounts.json` (Standard `homelab`, sonst `remote`) |
| `just desec-remote-adopt` | Einmal: die Tokens im deSEC-Konto des Remote anlegen (nur bei leerem State) |
| `just desec-dnscontrol-key [konto]` | DNSControl-Token eines deSEC-Kontos (nur dessen Zonen, `terraform/modules/desec-zone-token`) nach `dns/creds.sops.json`, unter dem Schlüssel `dnscontrolCreds` aus `terraform/desec-accounts.json` (`desec` für `homelab`, `desec_remote` für `remote`) |
| `just desec-ddns-key` | dyndns-Token des Heimanschlusses (nur dessen A und AAAA) nach `openwrt/gruffi/secrets.yaml` |
| `just gruffi-ddns-token` | Den dyndns-Token nach einer Rotation mit `just desec-ddns-key` auf das laufende gruffi bringen (von gusto, LAN oder Mesh) |
| `just dns-gen` | `dns/generated.js` aus den Host-Konfigurationen (`services.dnscontrol`) neu schreiben; danach `dns-preview`, `dns-push` |
| `just dns-check`, `just dns-preview`, `just dns-push` | DNSControl auf `dns/`: Offline-Prüfung, Vorschau, Push nach Rückfrage (Zugangsdaten per sops) |
| `just host-roles` | `lib/host-roles.json` aus den Host-Konfigurationen neu schreiben (Deploy-Art für `hosts`/`push_hosts` im `justfile`, NetBird-Setup-Key-Gruppe, Exit-Nodes und Namen nur im Mesh für `terraform/netbird`, Deploy-Key für `terraform/github`, Wartungsmodus für `maintenance_hosts`: `maintenance`, `maintenance-token`); bei einem neuen Host danach `netbird-plan` und `github-key <host>` |
| `just proxy-backends` | `terraform/netbird/proxy-backends.json` aus den Host-Konfigurationen neu schreiben (`lab.proxyBackends`: Host und Port jedes Listeners, den der NetBird-Proxy außerhalb von grammi anwählt, gelesen von `reverse-proxy.tf`); danach `netbird-plan` |
| `just public-addresses` | `lib/public-addresses.json` aus `lab.publicAddress` der Hosts neu schreiben (CrowdSec-Allowlist, Pinning der deSEC-Tokens); danach öffentliche VMs deployen und `desec-apply` |
| `just desec-names` | `terraform/desec-tokens/acme-names.json` aus der Flake neu schreiben (Namen, die jeder Token schreiben darf); danach `desec-apply` |
| `just nanokvm-mcp-key` | MCP-API-Key des NanoKVM Go+ verschlüsselt für ursalia ablegen (danach committen, ursalia deployen) |
| `just nanokvm-cert` | CA des NanoKVM Go+ (Rigel-Firmware) so holen, wie ursalia sie sieht, und nach dem Vergleich pinnen (danach committen, ursalia deployen) |
| `just kvm-bridge setup\|start\|stop\|status\|log` | Claude-Code-Brücke zum NanoKVM Go+ auf ursalia: einmal einrichten, starten, stoppen, Zustand, Log |
| `just mac-diff [host]` / `mac-switch [host]` | Macs (Standard gusto, oder zorlock per SSH): zeigen, was ein Switch ändern würde (nvd, Homebrew entfernt/installiert), oder schalten mit Zusammenfassung – siehe [macOS-Hosts](../../hosts/explanation/macos-hosts.md) |
| `just atuin-key-save` / `atuin-key-restore` | gustos Atuin-Schlüssel nach `hosts/gusto/atuin.yaml` (einmal, nach `atuin register`) bzw. nach einer Neuinstallation zurück nach `~/.local/share/atuin/key` (Modus 0600, überschreibt nichts); wird nie ausgegeben |
| `just apps [suche] [--host h]` / `just apps install\|uninstall <name>…` / `apps-list [host]` / `apps-rm <name> [host]` | Software eines Macs (`hosts/<host>/apps.json`): eine Runde aus Suchen in nixpkgs, Homebrew und App Store, Hinzufügen (nach Pin-Prüfung) und Entfernen, dann ein Switch und ein Commit; exakte Namen wie brew installieren oder deinstallieren; auflisten; einen Eintrag entfernen – auf gusto auch als `apps`, `apps-list`, `apps-rm` in jedem Ordner, siehe [Software auf den Macs](../how-to/software.md) |
| `just mac-upgrade` | Auf gusto: Homebrew-Pins aktualisieren, schalten, `brew upgrade`, NetBird-Version neben dem Mesh-Pin; `flake.lock` committen |
| `just builder-status` / `builder-up` / `builder-down` | aarch64-linux-Builder-VM auf zorlock: Zustand zeigen, vor Builds starten, sofort stoppen – optional, Builds starten sie und nach 15 Minuten Leerlauf stoppt sie; siehe [Für aarch64-linux bauen](../../hosts/how-to/aarch64-builds.md) |
| `just upgrade-macos [host]` | Offene macOS-Updates eines Macs (Standard gusto, oder zorlock per SSH) installieren und neu starten; fragt nach dem Passwort des Eigentümers und vorher `[y/N]`. Bei zorlock nur, wenn seine LAN-Adresse von hier antwortet, danach wartet es, bis zorlock wieder im Mesh ist – siehe [macOS-Hosts](../../hosts/explanation/macos-hosts.md) |
| `just container-bump <host> <name> [tag]` | Container-Image auf den Digest des neuesten Release-Tags (oder des angegebenen) in `hosts/<host>/container-images.json` pinnen; dann committen und deployen ([Container-Image aktualisieren](../../services/how-to/container-images.md)) |
| `just gc <host>` | Nächtliche Garbage Collection jetzt starten (behält die letzten 10 Generationen) |
| `just docs` | Diese Doku bauen: private PDFs (de/en, nur lokal, gitignored) und die anonymisierte öffentliche Fassung (README, PDFs, Site-Quellen, Module) in `public-docs/` (Clone von `nixlab-docs`, gitignored), dort committet und gepusht; GitHub baut daraus die Site |
| `just docs-serve` | Private Site mit echten Werten lokal bauen und unter `http://127.0.0.1:8000` zeigen |

Rezepte, die sops brauchen, bekommen den age-Key der Workstation über `SOPS_AGE_KEY_CMD` aus 1Password. Auf gusto setzt home-manager die Variable, und `op` entsperrt über die 1Password-App (Touch ID); sops, tofu und age kommen aus der devShell (direnv im Checkout). Ist die Variable nicht gesetzt, greifen die Tofu-Rezepte und `_dns01proxy-key` auf den einen `secret-read`-Aufruf in der Variable `sops_workstation_key_cmd` des `justfile` zurück. Ohne diese Einrichtung:

```bash
eval $(op signin) && export SOPS_AGE_KEY_CMD='op read "op://<vault>/<item>/password"' && just netbird-plan
```

Weiter mit: [Troubleshooting](troubleshooting.md).
