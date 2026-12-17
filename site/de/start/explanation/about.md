# Über diese Dokumentation

> Diese Dokumentation beschreibt ein privates Repo. Domain und interne Adressen sind durch Beispielwerte ersetzt: die Domain durch `homelab.example` ([RFC 2606](https://www.rfc-editor.org/rfc/rfc2606)), IPv4 nach [RFC 5737](https://www.rfc-editor.org/rfc/rfc5737) (`192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24`), IPv6 nach [RFC 3849](https://www.rfc-editor.org/rfc/rfc3849) (`2001:db8::/32`), der Tailnet-Name durch `example-tailnet.ts.net`. Die echte Mesh-Range ist ein /22 aus RFC 1918. Module, Dokumentation und Build-Werkzeuge sind zusammen mit Claude (Anthropic) entstanden. Lizenz: [MIT](https://github.com/tioan/nixlab-docs/blob/main/LICENSE).

Zielgruppe: Leute, die NixOS-Flakes, sops-nix und Terraform/OpenTofu lesen können. Die Tutorials setzen weniger voraus: Sie beginnen bei einem Checkout und erklären jeden Schritt.

## Wie sie gegliedert ist

Ein Tab je Thema (Betrieb, Netzwerk & Zugriff, Secrets & Schlüssel, Dienste, Hosts & Inventar). Jedes Thema hat bis zu vier Abschnitte, nach [Diátaxis](https://diataxis.fr/):

| Abschnitt | Art der Seite | Beantwortet |
| --- | --- | --- |
| Lernen | Tutorial | „Zeig es mir Schritt für Schritt.“ Die Tutorials bauen aufeinander auf und laufen als NixOS-VM-Tests. |
| Machen | Anleitung | „Wie erledige ich diese eine Aufgabe?“ |
| Verstehen | Erklärung | „Warum ist es so gebaut?“ |
| Nachschlagen | Referenz | „Was genau gibt es?“ |

Ein Abschnitt, den ein Thema noch nicht hat, steht auf der Themenseite als „fehlt“ und wird nicht mit einer Platzhalterseite gefüllt.

## Zwei Sprachen, zwei Builds

Jede Seite gibt es auf Englisch und Deutsch. Die Seite wird zweimal gebaut: privat mit den echten Werten und ein paar Seiten, die privat bleiben (Hostnamen, Standard-Subnetze, die KVM-Bridge, die Installationsanleitungen), und öffentlich mit Beispielwerten statt Domain und Adressen. `nix flake check` prüft, dass keine private Seite und kein Link auf eine in den öffentlichen Build gelangt.

Die Quellen sind die Markdown-Dateien unter `docs/site/<sprache>/<thema>/<abschnitt>/`; die Navigation steht in `docs/zensical.<sprache>.toml`.

Weiter mit: [Repository-Struktur](../reference/repository.md).
