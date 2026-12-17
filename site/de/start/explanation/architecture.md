# Architektur in 5 Minuten

## Die Teile

- **Hosts:** Drei gemietete VMs tragen die öffentlichen Dienste (grammi, zummi, aldrin), ursalia, tummi und zorlock stehen zu Hause, cuckoosegg im Hack- / Makespace Hackspace, remote-collector am Standort Remote; gusto, ein MacBook, ist die Admin-Workstation. → [Hosts & Rollen](../../hosts/reference/hosts.md)
- **Ein Repo für alles:** NixOS- und nix-darwin-Konfigurationen, Module, OpenTofu, DNS und diese Doku liegen in diesem Flake. → [Repository-Struktur](../reference/repository.md)
- **Mesh:** Jeder Server hängt in einem NetBird-Mesh; root-SSH gibt es nur dort. Die Steuerung läuft auf grammi, angemeldet wird über Pocket ID auf zummi. → [Netzwerk](../../network/explanation/network.md), [Zugriff](../../network/explanation/access.md)
- **Eingang:** Öffentlich offen sind nur 22/80/443; der Reverse Proxy auf grammi veröffentlicht die Dienste, hinter SSO, wo sie es brauchen. → [Neuen Dienst veröffentlichen](../../services/how-to/new-service.md)
- **Secrets:** sops-nix mit age-Schlüsseln; jeder Host kann nur seine eigenen Dateien entschlüsseln. → [Secrets](../../secrets/explanation/secrets.md)

## NixOS und OpenTofu

*„Hast du NixOS und OpenTofu irgendwie miteinander verdrahtet?“* **Ja, aber bewusst lose – über Dateien im Repo, nicht über ein gemeinsames Tool.** OpenTofu schreibt sops-verschlüsselte Dateien in `hosts/<host>/`, die NixOS-Module beim Build lesen, und beide Seiten lesen dieselbe Dienstliste `hosts/grammi/proxy-services.json`. Kein terranix, kein Tofu-Lauf aus Nix heraus. → [NixOS & OpenTofu](../../hosts/explanation/nixos-opentofu.md)

## Wie eine Änderung hinauskommt

1. Das Repo auf gusto ändern, prüfen (`nix flake check`), einen Pull Request öffnen.
2. Bei Bedarf den Branch vor dem Merge auf einem Host ausprobieren (`just try-confirm`, rollt von selbst zurück, wenn nicht bestätigt). → [Branch vor dem Merge auf einem Host testen](../../operate/how-to/try-branch.md)
3. Nach dem Merge holen sich die Pull-Hosts `main` selbst: ursalia aktualisiert nachts die Inputs und baut alle Hosts, die anderen ziehen und schalten in ihrem Neustartfenster; Push-Hosts werden von ursalia aus deployt. → [Deployment & Betrieb](../../operate/explanation/deployment.md)

## Wie das Lab sich selbst überwacht

Metriken und Logs aller Hosts gehen an grammi (VictoriaMetrics, VictoriaLogs, Grafana); Alerts werden zu GitHub-Issues. Backups gehen nach Garage S3 auf aldrin, und ein Restore-Test spielt sie in einer VM zurück. → [Monitoring](../../operate/explanation/monitoring.md), [Restore testen](../../operate/how-to/restore-test.md)

Weiter mit: [Der Testaufbau](../tutorial/test-setup.md), dem Anfang des Lernpfads.
