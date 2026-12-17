# nixlab – Projektdokumentation

Stand: 15.12.2026

nixlab ist das Flake-Monorepo für das Homelab **homelab.example**: fünf NixOS-Hosts, ein Mac mini mit nix-darwin und die Admin-Workstation gusto (ein MacBook, nix-darwin + home-manager), dazu drei OpenTofu-Module für den NetBird-Account, die deSEC-API-Tokens und die GitHub-Repos samt Deploy-Keys. Bedient wird alles über ein `justfile` von gusto aus; die Hosts ziehen ihre Konfiguration selbst aus dem privaten GitHub-Repo und aktualisieren sich nachts.

Neu hier? Zuerst [Architektur in 5 Minuten](start/explanation/architecture.md) lesen. Was diese Dokumentation ist und was die öffentliche Fassung weglässt: [Über diese Dokumentation](start/explanation/about.md).

## Lernpfad

Die Tutorials bauen aufeinander auf und laufen in einem NixOS-VM-Test, nicht auf den echten Hosts; jedes sagt, welche Schritte es nur nachstellt.

0. [Der Testaufbau](start/tutorial/test-setup.md)
1. [Das Lab verstehen und auschecken](start/tutorial/check-out.md)
2. [Den ersten Host hinzufügen und deployen](hosts/tutorial/first-host.md)
3. [Den ersten Dienst nur im Mesh veröffentlichen](services/tutorial/first-service.md)
4. [Den Dienst hinter SSO und Proxy stellen](network/tutorial/sso-proxy.md)
5. [Ein Secret anlegen und rotieren](secrets/tutorial/first-secret.md)
6. [Monitoring, Backup und Restore-Test](operate/tutorial/monitoring-restore.md)

## Ich will …

<div class="grid cards" markdown>

-   **… einen Host aufnehmen**

    ---

    [Neuen Host aufnehmen](hosts/how-to/new-host.md) · [Hosts & Rollen](hosts/reference/hosts.md) · [Inventar](hosts/reference/inventory.md)

-   **… einen Dienst veröffentlichen**

    ---

    [Neuen Dienst veröffentlichen](services/how-to/new-service.md) · [Services](services/reference/services.md) · [Öffentliche DNS-Records anlegen](network/how-to/dns-records.md)

-   **… ein Secret eintragen oder rotieren**

    ---

    [Secrets eintragen](secrets/how-to/secrets.md) · [Schlüssel rotieren](secrets/how-to/key-rotation.md)

-   **… eine Änderung deployen**

    ---

    [Deployment & Betrieb](operate/explanation/deployment.md) · [Branch vor dem Merge auf einem Host testen](operate/how-to/try-branch.md)

-   **… herausfinden, was kaputt ist**

    ---

    [Troubleshooting](operate/reference/troubleshooting.md) · [Ausfallverhalten](operate/explanation/failure-modes.md) · [Monitoring](operate/explanation/monitoring.md)

-   **… finden, wo etwas konfiguriert ist**

    ---

    [Wo ändere ich was?](start/reference/where-to-change.md) · [Repository-Struktur](start/reference/repository.md)

</div>
