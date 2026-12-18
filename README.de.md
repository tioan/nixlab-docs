# nixlab – Projektdokumentation

Stand: 15.12.2026 · [English](README.md) · [PDF](nixlab-documentation.de.pdf) · [Website](https://tioan.github.io/nixlab-docs/de/)

nixlab ist das Flake-Monorepo für das Homelab **homelab.example**: fünf NixOS-Hosts, ein Mac mini mit nix-darwin und die Admin-Workstation gusto (ein MacBook, nix-darwin + home-manager), dazu drei OpenTofu-Module für den NetBird-Account, die deSEC-API-Tokens und die GitHub-Repos samt Deploy-Keys. Bedient wird alles über ein `justfile` von gusto aus; die Hosts ziehen ihre Konfiguration selbst aus dem privaten GitHub-Repo und aktualisieren sich nachts.

Neu hier? Zuerst [Architektur in 5 Minuten](#architektur-in-5-minuten) lesen. Was diese Dokumentation ist und was die öffentliche Fassung weglässt: [Über diese Dokumentation](#über-diese-dokumentation).

## Lernpfad

Die Tutorials bauen aufeinander auf und laufen in einem NixOS-VM-Test, nicht auf den echten Hosts; jedes sagt, welche Schritte es nur nachstellt.

0. [Der Testaufbau](#tutorial-0-der-testaufbau)
1. [Das Lab verstehen und auschecken](#tutorial-1-das-lab-verstehen-und-auschecken)
2. [Den ersten Host hinzufügen und deployen](#tutorial-2-den-ersten-host-hinzufügen-und-deployen)
3. [Den ersten Dienst nur im Mesh veröffentlichen](#tutorial-3-den-ersten-dienst-nur-im-mesh-veröffentlichen)
4. [Den Dienst hinter SSO und Proxy stellen](#tutorial-4-den-dienst-hinter-sso-und-proxy-stellen)
5. [Ein Secret anlegen und rotieren](#tutorial-5-ein-secret-anlegen-und-rotieren)
6. [Monitoring, Backup und Restore-Test](#tutorial-6-monitoring-backup-und-restore-test)

## Ich will …

<div class="grid cards" markdown>

-   **… einen Host aufnehmen**

    ---

    [Neuen Host aufnehmen](#neuen-host-aufnehmen) · [Hosts & Rollen](#hosts--rollen) · [Inventar](#inventar)

-   **… einen Dienst veröffentlichen**

    ---

    [Neuen Dienst veröffentlichen](#neuen-dienst-veröffentlichen) · [Services](#services) · [Öffentliche DNS-Records anlegen](#öffentliche-dns-records-anlegen)

-   **… ein Secret eintragen oder rotieren**

    ---

    [Secrets eintragen](#secrets-eintragen) · [Schlüssel rotieren](#schlüssel-rotieren)

-   **… eine Änderung deployen**

    ---

    [Deployment & Betrieb](#deployment--betrieb) · [Branch vor dem Merge auf einem Host testen](#branch-vor-dem-merge-auf-einem-host-testen)

-   **… herausfinden, was kaputt ist**

    ---

    [Troubleshooting](#troubleshooting) · [Ausfallverhalten](#ausfallverhalten) · [Monitoring](#monitoring)

-   **… finden, wo etwas konfiguriert ist**

    ---

    [Wo ändere ich was?](#wo-ändere-ich-was) · [Repository-Struktur](#repository-struktur)

</div>

## Tutorial 0: Der Testaufbau

Die Tutorials fassen das echte Lab nicht an. Jedes läuft in einem NixOS-VM-Test mit zwei Maschinen, gegen ein kleines *Übungs-Lab*, das wie nixlab aufgebaut ist:

| Maschine | Steht für | Hat |
| --- | --- | --- |
| `admin` | gusto, die Admin-Workstation | einen Checkout des Übungs-Labs, git, sops, age, `nixos-rebuild` |
| `demo` | einen neuen Host | ein nacktes NixOS mit SSH, sonst nichts |

Die Tutorials bauen aufeinander auf: Tutorial 3 beginnt, wo Tutorial 2 aufgehört hat. Der Test `tutorial-<n>` spielt die Tutorials 0 bis *n* der Reihe nach durch, so wird jedes Tutorial mit allem geprüft, worauf es aufbaut.

### Die Codeblöcke lesen

Der Titel eines Codeblocks sagt, wo er läuft:

- **`admin`** oder **`demo`**: ein Befehl auf dieser Maschine. Der Test führt genau diese Blöcke aus, in dieser Reihenfolge; sie beginnen in `~/lab`, sobald der Checkout da ist.
- **`lab/…`**: eine Datei im Übungs-Lab; mit diesem Inhalt anlegen.
- **`gusto`**: was man im echten Lab tippen würde. Diese Blöcke führt der Test nicht aus.

> **Im Test nachgestellt**
>
> Der Test hat kein Internet, kein GitHub, keinen YubiKey und kein NetBird. Das Übungs-Lab kommt aus einem lokalen Git-Repository, der Admin-Schlüssel ist eine einfache age-Schlüsseldatei, und das Testnetz steht für das Mesh. Jedes Tutorial sagt, wo es etwas nachstellt.

### Ein Tutorial ausführen

Auf gusto, die Tests bauen auf ursalia:

```bash title="gusto"
just test-vm tutorial-0
```

`just test-vm tutorial-6` führt alle aus. Das Log zeigt jedes Tutorial als Subtest mit der Ausgabe jedes Blocks.

### Der erste Schritt

Von `admin` aus `demo` per SSH erreichen. Den Admin-Schlüssel legt der Test an, wie er auf gusto schon da ist:

```bash title="admin"
ssh root@demo hostname
```

Die Antwort ist `demo`.

Weiter mit: [Tutorial 1: Das Lab verstehen und auschecken](#tutorial-1-das-lab-verstehen-und-auschecken).

## Tutorial 1: Das Lab verstehen und auschecken

Alles über das Lab liegt in einem Git-Repository: Host-Konfigurationen, gemeinsame Module, das Inventar der Maschinen. Dieses Tutorial checkt das Übungs-Lab aus und findet dieselben Stellen, die nixlab hat.

### Auschecken

```bash title="admin"
git clone /srv/lab.git lab
```

> **Im Test nachgestellt**
>
> Im echten Lab liegt das Repository privat auf GitHub, und gusto hat es schon:
>
> ```bash title="gusto"
> git clone git@github.com:admin/nixlab.git
> ```

### Umsehen

```bash title="admin"
ls -A
git log --oneline
```

| Im Übungs-Lab | In nixlab | Was es ist |
| --- | --- | --- |
| `flake.nix` | `flake.nix` | der Einstieg: welche Hosts es gibt und woraus sie gebaut werden |
| `inventory.json` | `inventory.json` | jede Maschine, verwaltet oder nicht ([Inventar](#inventar)) |
| `hosts/<host>/` | `hosts/<host>/` | die Konfiguration eines Hosts ([Inhalt von hosts/&lt;host&gt;/](#inhalt-von-hostshost)) |
| `modules/` | `modules/`, `profiles/` | was mehrere Hosts teilen |
| `keys/admin.pub` | die Schlüssel in `modules/ssh.nix` | wer sich als root anmelden darf |

Das Inventar listet die Maschinen. Nur Hosts mit `"managed": true` bekommen eine NixOS-Konfiguration; bisher ist das keiner, `admin` ist die Workstation:

```bash title="admin"
jq -r '.hosts | to_entries[] | "\(.key): managed=\(.value.managed)"' inventory.json
nix eval .#nixosConfigurations --apply builtins.attrNames
```

Der zweite Befehl gibt `[ ]` aus. Er schreibt dabei `flake.lock`, das die Inputs festhält; in nixlab hält es nixpkgs und jeden anderen Input genauso fest ([Inputs und ihre Pins](#inputs-und-ihre-pins)).

Weiter mit: [Tutorial 2: Den ersten Host hinzufügen und deployen](#tutorial-2-den-ersten-host-hinzufügen-und-deployen).

## Architektur in 5 Minuten

### Die Teile

- **Hosts:** Drei gemietete VMs tragen die öffentlichen Dienste (grammi, zummi, aldrin), ursalia, tummi und zorlock stehen zu Hause, cuckoosegg im Hack- / Makespace Hackspace, remote-collector am Standort Remote; gusto, ein MacBook, ist die Admin-Workstation. → [Hosts & Rollen](#hosts--rollen)
- **Ein Repo für alles:** NixOS- und nix-darwin-Konfigurationen, Module, OpenTofu, DNS und diese Doku liegen in diesem Flake. → [Repository-Struktur](#repository-struktur)
- **Mesh:** Jeder Server hängt in einem NetBird-Mesh; root-SSH gibt es nur dort. Die Steuerung läuft auf grammi, angemeldet wird über Pocket ID auf zummi. → [Netzwerk](#netzwerk), [Zugriff](#zugriff)
- **Eingang:** Öffentlich offen sind nur 22/80/443; der Reverse Proxy auf grammi veröffentlicht die Dienste, hinter SSO, wo sie es brauchen. → [Neuen Dienst veröffentlichen](#neuen-dienst-veröffentlichen)
- **Secrets:** sops-nix mit age-Schlüsseln; jeder Host kann nur seine eigenen Dateien entschlüsseln. → [Secrets](#secrets-sops-nix-age)

### NixOS und OpenTofu

*„Hast du NixOS und OpenTofu irgendwie miteinander verdrahtet?“* **Ja, aber bewusst lose – über Dateien im Repo, nicht über ein gemeinsames Tool.** OpenTofu schreibt sops-verschlüsselte Dateien in `hosts/<host>/`, die NixOS-Module beim Build lesen, und beide Seiten lesen dieselbe Dienstliste `hosts/grammi/proxy-services.json`. Kein terranix, kein Tofu-Lauf aus Nix heraus. → [NixOS & OpenTofu](#nixos--opentofu)

### Wie eine Änderung hinauskommt

1. Das Repo auf gusto ändern, prüfen (`nix flake check`), einen Pull Request öffnen.
2. Bei Bedarf den Branch vor dem Merge auf einem Host ausprobieren (`just try-confirm`, rollt von selbst zurück, wenn nicht bestätigt). → [Branch vor dem Merge auf einem Host testen](#branch-vor-dem-merge-auf-einem-host-testen)
3. Nach dem Merge holen sich die Pull-Hosts `main` selbst: ursalia aktualisiert nachts die Inputs und baut alle Hosts, die anderen ziehen und schalten in ihrem Neustartfenster; Push-Hosts werden von ursalia aus deployt. → [Deployment & Betrieb](#deployment--betrieb)

### Wie das Lab sich selbst überwacht

Metriken und Logs aller Hosts gehen an grammi (VictoriaMetrics, VictoriaLogs, Grafana); Alerts werden zu GitHub-Issues. Backups gehen nach Garage S3 auf aldrin, und ein Restore-Test spielt sie in einer VM zurück. → [Monitoring](#monitoring), [Restore testen](#restore-testen)

Weiter mit: [Der Testaufbau](#tutorial-0-der-testaufbau), dem Anfang des Lernpfads.

## Über diese Dokumentation

> Diese Dokumentation beschreibt ein privates Repo. Domain und interne Adressen sind durch Beispielwerte ersetzt: die Domain durch `homelab.example` ([RFC 2606](https://www.rfc-editor.org/rfc/rfc2606)), IPv4 nach [RFC 5737](https://www.rfc-editor.org/rfc/rfc5737) (`192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24`), IPv6 nach [RFC 3849](https://www.rfc-editor.org/rfc/rfc3849) (`2001:db8::/32`), der Tailnet-Name durch `example-tailnet.ts.net`. Die echte Mesh-Range ist ein /22 aus RFC 1918. Module, Dokumentation und Build-Werkzeuge sind zusammen mit Claude (Anthropic) entstanden. Lizenz: [MIT](LICENSE).

Zielgruppe: Leute, die NixOS-Flakes, sops-nix und Terraform/OpenTofu lesen können. Die Tutorials setzen weniger voraus: Sie beginnen bei einem Checkout und erklären jeden Schritt.

### Wie sie gegliedert ist

Ein Tab je Thema (Betrieb, Netzwerk & Zugriff, Secrets & Schlüssel, Dienste, Hosts & Inventar). Jedes Thema hat bis zu vier Abschnitte, nach [Diátaxis](https://diataxis.fr/):

| Abschnitt | Art der Seite | Beantwortet |
| --- | --- | --- |
| Lernen | Tutorial | „Zeig es mir Schritt für Schritt.“ Die Tutorials bauen aufeinander auf und laufen als NixOS-VM-Tests. |
| Machen | Anleitung | „Wie erledige ich diese eine Aufgabe?“ |
| Verstehen | Erklärung | „Warum ist es so gebaut?“ |
| Nachschlagen | Referenz | „Was genau gibt es?“ |

Ein Abschnitt, den ein Thema noch nicht hat, steht auf der Themenseite als „fehlt“ und wird nicht mit einer Platzhalterseite gefüllt.

### Zwei Sprachen, zwei Builds

Jede Seite gibt es auf Englisch und Deutsch. Die Seite wird zweimal gebaut: privat mit den echten Werten und ein paar Seiten, die privat bleiben (Hostnamen, Standard-Subnetze, die KVM-Bridge, die Installationsanleitungen), und öffentlich mit Beispielwerten statt Domain und Adressen. `nix flake check` prüft, dass keine private Seite und kein Link auf eine in den öffentlichen Build gelangt.

Die Quellen sind die Markdown-Dateien unter `docs/site/<sprache>/<thema>/<abschnitt>/`; die Navigation steht in `docs/zensical.<sprache>.toml`.

Weiter mit: [Repository-Struktur](#repository-struktur).

## Repository-Struktur

Ein Flake, `nixosConfigurations` für sieben Hosts plus `darwinConfigurations` für die beiden Macs (zorlock, gusto) und eine `devShell` zum Arbeiten am Repo. Jeder Host entsteht über `mkHost` bzw. `mkDarwin` (`lib/hosts.nix`) aus seinen Profilen (`profiles/*.nix`) und den Modulen, die nur er hat; ein Profil, das er nicht importiert, fehlt mit Begründung im Kommentar daneben.

| Pfad | Inhalt |
| --- | --- |
| `flake.nix` / `flake.lock` | Inputs, Host-Definitionen, Pakete, `lib.topology`, `lib.inventory`, `checks` |
| `lib/hosts.nix` | `mkHost` und `mkDarwin`: Profile + eigene Module + `hosts/<host>/configuration.nix`, Modul-Argumente `inputs` und `inventory` |
| `profiles/` | Modullisten, die mehrere Hosts teilen: `common`, `pulled`, `public-vm`, `services`, `home-nuc`, `docs-site`, `darwin` |
| `modules/` | Die von den Hosts geteilten Module, je eine Datei; was jedes tut und welche Optionen es hat: [Module](#module) |
| `modules/darwin/` | Für die Macs: `apps-lab.nix` (der Lab-Teil des Inputs `darwin-apps`: Homebrew-Richtlinie und Apps-Datei) und `sounds.nix` für beide, auf zorlock dazu `acme-caa.nix` und `restic-lab.nix` |
| `hosts/gusto/` | Die Workstation: `configuration.nix` (System, Casks, macOS-Einstellungen), `home.nix` und `ssh.nix` (home-manager), `ssh/*.pub` (öffentliche Hälften der 1Password-SSH-Schlüssel) |
| `.envrc` | direnv: lädt die devShell des Flakes (sops, age, tofu, …) im Checkout |
| `hosts/<host>/` | `configuration.nix`, Hardware, Dienst-Module, sops-Dateien (`secrets.yaml`, `netbird.yaml`, `desec.yaml`) |
| `pkgs/` | Eigene Pakete, einmal in `pkgs/default.nix` aufgeführt: auf jedem Host als `pkgs.nixlab.<name>` (`overlays.default` des Flakes), am Arbeitsplatz als `nix build .#<name>`. Hosts rufen keine Paketdatei selbst auf (`checks.own-packages`) |
| `terraform/netbird/` | OpenTofu: NetBird-Account, Policies, DNS-Zonen, Reverse-Proxy-Dienste, Personen/Gruppen (inkl. Pocket ID) |
| `terraform/desec-tokens/` | OpenTofu: eng gescopte deSEC-Tokens pro Host für DNS-01 |
| `terraform/github/` | OpenTofu: die Repos `nixlab` (privat) und `nixlab-docs` (öffentlich), Deploy-Keys pro Host |
| `terraform/garage/` | OpenTofu: Buckets, Keys und Rechte in Garage auf aldrin (Lifecycle-Regeln von Hand) |
| `topology.nix` | Generiert das Topologie-Dashboard für Grafana aus den Host-Configs |
| `inventory.json` / `lib/inventory-lab.nix` | Lab-Inventar (jede Maschine: Art, Site, Uplink, Beziehungen, Entsperren) und seine Prüfung, siehe [Inventar](#inventar) |
| `inventory.schema.json` | JSON-Schema zum Bearbeiten von `inventory.json`, generiert |
| `tests/` | Tests, die `nix flake check` auswertet (`inventory-lab.nix`) |
| `justfile` / `just/` | Alle Bedienabläufe (`just --list`): das `justfile` hält die gemeinsamen Einstellungen (`hosts`, `mesh`) und importiert `just/<Bereich>.just` – deploy, mac, inventory, docs, tests, tofu (desec-\*, …), netbird-\*, secrets, dns-\*; längere Shell steht in `scripts/` |
| `docs/` | Diese Projektdokumentation: Seiten unter `site/{de,en}/`, Zensical-Konfiguration, Build (`build.sh`, `site-src.sh`, `assemble.py`, `gen-reference.py`, `gen-llms.py`), Paket der privaten Site (`package.nix`) und was sie sonst von Dritten laden würde – Schriften, glightbox (`assets.nix`), Installationsanleitungen (ursalia, cuckoosegg, gusto), Upstream-Issue-Entwürfe |
| `dns/` | Öffentliche DNS-Zonen für DNSControl (`dnsconfig.js`) und die sops-verschlüsselten Zugangsdaten der Provider, siehe `dns/README.md` |
| `.sops.yaml` | age-Empfänger pro Host, `admin` (Offline-Recovery) und `workstation` (1Password) |

Weiter mit: [Wo ändere ich was?](#wo-ändere-ich-was).

## Wo ändere ich was?

Welche Datei für welche Änderung zuständig ist, wie oft das vorkommt und was danach zu tun ist.

| Was | Wo | Wie oft | Danach |
| --- | --- | --- | --- |
| Dienst, Paket oder Option auf einem Host | `hosts/<host>/*.nix` | häufig | `just ship <host> "…"` |
| Etwas für alle Hosts | `modules/*.nix` | gelegentlich | `just ship-all "…"`; neues Modul: öffentlich oder in `docs/modules-private.txt`? |
| Name hinter dem Reverse Proxy (grammi) | `hosts/grammi/proxy-services.json`; auf einem anderen Host `terraform/netbird/proxy-names.json` und eine Ressource in `reverse-proxy.tf` | selten | `just dns-gen`, `just dns-push`, grammi deployen, `just netbird-apply` |
| Name nur im Mesh | die Konfiguration des Hosts: `lab.vhosts.<name>.meshOnly`, sonst `lab.meshNames` (`modules/mesh-names.nix`) | selten | `just host-roles`, `just netbird-apply`, Host deployen |
| Wer die private Doku lesen darf | Gruppe `admin-workstations` (`terraform/netbird/hackspace.tf`, Peer-Namen) | selten | `just netbird-apply`, `admin-peers.json` committen, aldrin und ursalia deployen |
| NetBird-Policies, Gruppen, Personen, Routen | `terraform/netbird/*.tf` | selten | `just netbird-plan`, `just netbird-apply` |
| Wer die Exit-Nodes nutzen darf | Pocket-ID-Gruppe `exit-nodes` (auth.homelab.example) | selten | `just netbird-apply` |
| Welche Hosts Exit-Nodes sind | `services.netbirdExitNode` in der Konfiguration des Hosts (`modules/netbird-exit-node.nix`) | sehr selten | `just host-roles`, Host deployen, `just netbird-apply` |
| Ein Host mit Push-Deploy | `services.pushDeploy.targets` in `hosts/ursalia/push-deploy.nix` (Zeitfenster je Host); `checks.push-targets` schlägt fehl, solange ein Push-Host fehlt | sehr selten | `just push-key <host>`, ursalia deployen |
| Öffentliche Adresse einer VM | `lab.publicAddress` in `hosts/<host>/configuration.nix` | sehr selten | `just public-addresses` und `just dns-gen`, committen; öffentliche VMs deployen (CrowdSec-Allowlist), `just desec-apply`, `just dns-push` |
| Öffentliche DNS-Records ([Anleitung](#öffentliche-dns-records-anlegen)) | die eines Hosts: `lab.dnsAliases` oder `services.dnscontrol` in seiner Konfiguration (`modules/dns-lab.nix`); die Namen des Reverse Proxys: `proxy-services.json`, `terraform/netbird/proxy-names.json`; der Rest: `dns/dnsconfig.js` | selten | `just dns-gen` (erzeugter Teil), `just dns-preview`, `just dns-push`, committen |
| Was ein deSEC-Token darf | `terraform/modules/desec-acme-tokens/` (ACME), `terraform/modules/desec-zone-token/` (DNSControl), `terraform/desec-tokens/main.tf`, `terraform/desec-remote/main.tf`; Zonen je Konto in `terraform/desec-accounts.json` | selten | `just desec-apply [konto]` |
| Repos, Deploy-Keys | `terraform/github/` | selten | `just github-plan`, `just github-apply` |
| Version eines automatisch aktualisierten Inputs | `flake.lock` | nachts automatisch | – |
| Version eines separat gepinnten Inputs | `flake.lock` (`nix flake update <input>`) | von Hand | Hosts deployen, die ihn nutzen |
| Eine Paketversion, die nixpkgs noch nicht hat (Sicherheitsfix) | `modules/hotfixes/` oder `hotfix` im Host-Modul | bei Bedarf | deployen; entfernen, sobald der Build warnt – [Paket per Hotfix fixen](#paket-per-hotfix-fixen) |
| Ein Thema vor dem Merge auf einem Host testen | Worktree des Themas | bei Bedarf | `just try <host>`, nach dem Merge `just deploy <host>` – [Branch vor dem Merge testen](#branch-vor-dem-merge-auf-einem-host-testen) |
| Grafana-Dashboard | `hosts/grammi/dashboards/*.json` | gelegentlich | grammi deployen |
| Metrik anlegen, umbenennen oder streichen | der Writer, dazu `tests/metrics/fixtures/<slug>.prom` und `tests/metrics/exceptions.nix` ([Metriknamen](#metriknamen-und-der-lint-check)) | gelegentlich | Gate `fmt` und `check` (`metrics-lint`, `metrics-names`) |
| Topologie (neuer Host, Exporter, vHost) | `topology.nix` erzeugt sie | bei Bedarf | `just topology`, committen |
| Maschinendaten: Art, Hardware, Site, Uplink, Strom, Entsperren, Netze, Interfaces, Host-Keys | `inventory.json` | mit jedem neuen Gerät | `just inventory-collect`, `just inventory-test` ([Inventar](#inventar)) |
| Eine App oder ein CLI-Tool auf der Workstation | `hosts/gusto/configuration.nix` (Cask) oder `hosts/gusto/home.nix` (CLI) | bei Bedarf | `just mac-diff`, `just mac-switch` |
| Homebrew-Richtlinie der Macs | [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) (Input `darwin-apps`, `just bump darwin-apps <tag>`), eingeschaltet in `modules/darwin/apps-lab.nix` | selten | `just mac-switch` auf jedem Mac mit Homebrew |
| Versionen der Casks | `flake.lock` (Homebrew-Inputs) | von Hand | `just mac-upgrade`, committen |
| Inventar-Format (Felder, Gerätearten) | `extraSpec` in `lib/inventory-lab.nix` oder der Input `homelab-inventory` | selten | `just inventory-schema`, Testfall, Doku |
| Secrets eines Hosts | `hosts/<host>/secrets.yaml` | selten | [Secrets eintragen](#secrets-eintragen) |
| Diese Dokumentation | `docs/site/{de,en}/` | mit jeder Änderung | `just docs` |

Weiter mit: [Betrieb](#betrieb).

## Betrieb

Wie Änderungen auf die Hosts kommen, wie das Lab sich selbst überwacht und was zu tun ist, wenn etwas ausfällt.

<div class="grid cards" markdown>

-   **Lernen**: Schritt für Schritt, baut auf dem vorigen Tutorial auf

    ---

    - [6. Monitoring, Backup und Restore-Test](#tutorial-6-monitoring-backup-und-restore-test)

-   **Machen**: eine Aufgabe, ihre Schritte

    ---

    - [Wartungsmodus](#wartungsmodus)
    - [Software auf den Macs](#software-auf-den-macs)
    - [Paket per Hotfix fixen](#paket-per-hotfix-fixen)
    - [Branch vor dem Merge auf einem Host testen](#branch-vor-dem-merge-auf-einem-host-testen)
    - [Restore testen](#restore-testen)
    - [Eine App gegen OIDC-Provider, Proxies und Datenbanken testen](#eine-app-gegen-oidc-provider-proxies-und-datenbanken-testen)

-   **Verstehen**: warum es so gebaut ist

    ---

    - [Deployment & Betrieb](#deployment--betrieb)
    - [Monitoring](#monitoring)
    - [Ausfallverhalten](#ausfallverhalten)

-   **Nachschlagen**: Fakten zum Nachschlagen

    ---

    - [just-Rezepte](#just-rezepte)
    - [Troubleshooting](#troubleshooting)

</div>

Weiter mit: [Tutorial 6: Monitoring, Backup und Restore-Test](#tutorial-6-monitoring-backup-und-restore-test).

## Tutorial 6: Monitoring, Backup und Restore-Test

Das letzte Tutorial macht `demo` betriebsfähig: Der Host liefert Metriken, sichert seine Daten jede Nacht, und ein Restore beweist das Backup.

### Metriken und Backup

```nix title="lab/hosts/demo/monitoring.nix"
# Host metrics for the monitoring, mesh only.
{
  services.prometheus.exporters.node.enable = true;
  networking.firewall.interfaces.eth1.allowedTCPPorts = [ 9100 ];
}
```

```nix title="lab/hosts/demo/backup.nix"
# A nightly restic backup of demo's data, its password a sops secret.
{ config, ... }:
{
  sops.secrets.restic.sopsFile = ./secrets.yaml;
  services.restic.backups.local = {
    repository = "/var/backup/restic";
    passwordFile = config.sops.secrets.restic.path;
    paths = [ "/var/lib/demo-data" ];
    initialize = true;
    timerConfig.OnCalendar = "daily";
  };
}
```

```nix title="lab/hosts/demo/default.nix"
# demo: the first host of the practice lab.
{
  imports = [
    ./hardware-configuration.nix
    ./backup.nix
    ./hello.nix
    ./keys.nix
    ./monitoring.nix
    ./proxy.nix
  ];
  networking.hostName = "demo";
  environment.etc."lab-release".text = "demo, deployed from the practice lab\n";
  system.stateVersion = "26.11";
}
```

Das Passwort des Backups ist ein weiteres Secret in der Datei von `demo`:

```bash title="admin"
sops set hosts/demo/secrets.yaml '["restic"]' "\"$(openssl rand -hex 24)\""
git add hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
git commit -qm "demo: metrics and backup"
```

### Metriken

Der Node Exporter antwortet im Mesh:

```bash title="admin"
curl -fsS http://demo:9100/metrics | grep '^node_boot_time_seconds'
```

> **Im Test nachgestellt**
>
> Im Test sammelt niemand die Metriken ein. In nixlab schickt vmagent auf jedem Host seine Metriken über das Mesh an VictoriaMetrics auf grammi (über vmauth, nur schreibend), Grafana zeigt die Werte, und Alerts werden zu GitHub-Issues ([Monitoring](#monitoring)).

### Sichern

Ein paar Daten, ein Backup von Hand statt in der Nacht, und der Snapshot, der dabei entstand:

```bash title="demo"
mkdir -p /var/lib/demo-data
echo "keep me" > /var/lib/demo-data/note.txt
systemctl start restic-backups-local.service
restic-local snapshots
```

`restic-local` ist der Wrapper, den NixOS für das Backup `local` anlegt: restic mit seinem Repository und Passwort.

### Wiederherstellen

Ein Backup zählt erst, wenn ein Restore geklappt hat. Die Datei verlieren und zurückholen:

```bash title="demo"
rm /var/lib/demo-data/note.txt
restic-local restore latest --target /
cat /var/lib/demo-data/note.txt
```

> **Im Test nachgestellt**
>
> Das Repository ist ein Verzeichnis auf `demo` selbst, was kein echtes Backup sein sollte. In nixlab schreibt restic nach Garage S3 auf aldrin, und `just restore-test <host>` holt einen ganzen Host (heute grammi, zummi oder sunni) daraus in eine Wegwerf-VM zurück und misst, wie lange das dauert ([Restore testen](#restore-testen)).

Damit endet der Lernpfad. Wie es weitergeht: die Abschnitte **Machen** und **Verstehen** jedes Themas, angefangen bei [Deployment & Betrieb](#deployment--betrieb).

## Wartungsmodus

Ein Dienst lässt sich für eine Wartung abschalten, ohne ihn anzuhalten: Wer ihn aufruft, bekommt eine Seite mit Status 503, dem Grund und `Retry-After`; der Dienst selbst läuft weiter und ist für Tests erreichbar. Dieselbe Seite erscheint mit 502 oder 504, wenn der Dienst gerade nicht antwortet – etwa während eines `switch`. Modul: der Flake-Input [nixos-maintenance-mode](https://github.com/tioan/nixos-maintenance-mode) (die Mechanik), die Lab-Einstellungen in `modules/maintenance-lab.nix`.

### Wie es funktioniert

Jeder HTTP-Weg zu einem Dienst endet an nginx oder Traefik auf dem Host, auf dem der Dienst läuft – auch der Weg über den NetBird-Reverse-Proxy, der nur weiterreicht. Dort sitzen Wartungsschalter und Fehlerseiten; die Software davor ist ein Detail pro Host.

<figure class="nx-diagram">
<svg viewBox="0 0 680 530" role="img" aria-label="Wege zu den Diensten: jeder HTTP-Weg endet an nginx oder Traefik auf dem Ziel-Host, dort sitzen Wartungsschalter und Fehlerseiten" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-teal rect{fill:#e1f5ee;stroke:#0f6e56}.nx-teal .nx-t{fill:#04342c}.nx-teal .nx-s{fill:#0f6e56}</style>
<text class="nx-s" x="62" y="30" text-anchor="middle">Quelle</text>
<text class="nx-s" x="172" y="30" text-anchor="middle">Eingang grammi</text>
<text class="nx-s" x="298" y="30" text-anchor="middle">Proxy</text>
<text class="nx-s" x="432" y="30" text-anchor="middle">Front am Ziel</text>
<text class="nx-s" x="584" y="30" text-anchor="middle">Dienste</text>
<g class="nx-gray"><rect x="20" y="48" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="78" text-anchor="middle">Internet</text></g>
<path class="nx-line" d="M104 73 H368"/><path class="nx-line" d="M362 69 L368 73 L362 77"/>
<a data-target="nginx" tabindex="0" role="link" class="nx-teal"><rect x="370" y="48" width="124" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="432" y="70" text-anchor="middle">nginx</text><text class="nx-s" x="432" y="87" text-anchor="middle">aldrin, zummi</text></a>
<path class="nx-line" d="M494 73 H506"/><path class="nx-line" d="M500 69 L506 73 L500 77"/>
<g class="nx-gray"><rect x="508" y="48" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="69" text-anchor="middle">s3.aldrin, cloud,</text><text class="nx-s" x="584" y="85" text-anchor="middle">auth</text></g>
<g class="nx-gray"><rect x="20" y="110" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="140" text-anchor="middle">Internet</text></g>
<path class="nx-line" d="M104 135 H116"/><path class="nx-line" d="M110 131 L116 135 L110 139"/>
<g class="nx-gray"><rect x="118" y="110" width="108" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="172" y="140" text-anchor="middle">Traefik :443</text></g>
<path class="nx-line" d="M226 135 H238"/><path class="nx-line" d="M232 131 L238 135 L232 139"/>
<g class="nx-gray"><rect x="240" y="110" width="116" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="298" y="140" text-anchor="middle">netbird-proxy</text></g>
<path class="nx-line" d="M356 135 H368"/><path class="nx-line" d="M362 131 L368 135 L362 139"/>
<a data-target="nginx" tabindex="0" role="link" class="nx-teal"><rect x="370" y="110" width="124" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="432" y="132" text-anchor="middle">nginx</text><text class="nx-s" x="432" y="149" text-anchor="middle">ursalia :8092</text></a>
<path class="nx-line" d="M494 135 H506"/><path class="nx-line" d="M500 131 L506 135 L500 139"/>
<g class="nx-gray"><rect x="508" y="110" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="140" text-anchor="middle">dokumente</text></g>
<g class="nx-gray"><rect x="20" y="172" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="202" text-anchor="middle">Internet</text></g>
<path class="nx-line" d="M104 197 H116"/><path class="nx-line" d="M110 193 L116 197 L110 201"/>
<g class="nx-gray"><rect x="118" y="172" width="108" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="172" y="202" text-anchor="middle">Traefik :443</text></g>
<path class="nx-line" d="M226 197 H238"/><path class="nx-line" d="M232 193 L238 197 L232 201"/>
<g class="nx-gray"><rect x="240" y="172" width="116" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="298" y="202" text-anchor="middle">netbird-proxy</text></g>
<path class="nx-line" d="M356 197 H368"/><path class="nx-line" d="M362 193 L368 197 L362 201"/>
<a data-target="traefik" tabindex="0" role="link" class="nx-teal"><rect x="370" y="172" width="124" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="432" y="194" text-anchor="middle">Traefik :8090</text><text class="nx-s" x="432" y="211" text-anchor="middle">alle grammi-Apps</text></a>
<path class="nx-line" d="M494 197 H506"/><path class="nx-line" d="M500 193 L506 197 L500 201"/>
<g class="nx-gray"><rect x="508" y="172" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="193" text-anchor="middle">vm, vl, rezepte,</text><text class="nx-s" x="584" y="209" text-anchor="middle">grist, logs, metrics</text></g>
<g class="nx-gray"><rect x="20" y="234" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="264" text-anchor="middle">Mesh</text></g>
<path class="nx-line" d="M104 259 H368"/><path class="nx-line" d="M362 255 L368 259 L362 263"/>
<a data-target="nginx" tabindex="0" role="link" class="nx-teal"><rect x="370" y="234" width="124" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="432" y="256" text-anchor="middle">nginx</text><text class="nx-s" x="432" y="273" text-anchor="middle">ursalia :443</text></a>
<path class="nx-line" d="M494 259 H506"/><path class="nx-line" d="M500 255 L506 259 L500 263"/>
<g class="nx-gray"><rect x="508" y="234" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="264" text-anchor="middle">dokumente</text></g>
<g class="nx-gray"><rect x="20" y="296" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="326" text-anchor="middle">Internet</text></g>
<path class="nx-line" d="M104 321 H238"/><path class="nx-line" d="M232 317 L238 321 L232 325"/>
<g class="nx-gray"><rect x="240" y="296" width="116" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="298" y="318" text-anchor="middle">netbird-proxy</text><text class="nx-s" x="298" y="335" text-anchor="middle">:8883, nur TCP</text></g>
<path class="nx-line" d="M356 321 H368"/><path class="nx-line" d="M362 317 L368 321 L362 325"/>
<g class="nx-gray"><rect x="370" y="296" width="124" height="50" rx="8" stroke-width="1" stroke-dasharray="5 4"/><text class="nx-t" x="432" y="326" text-anchor="middle">keine</text></g>
<path class="nx-line" d="M494 321 H506"/><path class="nx-line" d="M500 317 L506 321 L500 325"/>
<g class="nx-gray"><rect x="508" y="296" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="326" text-anchor="middle">mqtt (Home Assistant)</text></g>
<g class="nx-gray"><rect x="20" y="358" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="388" text-anchor="middle">Internet</text></g>
<path class="nx-line" d="M104 383 H116"/><path class="nx-line" d="M110 379 L116 383 L110 387"/>
<g class="nx-gray"><rect x="118" y="358" width="108" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="172" y="388" text-anchor="middle">Traefik :443</text></g>
<path class="nx-line" d="M226 383 H238"/><path class="nx-line" d="M232 379 L238 383 L232 387"/>
<g class="nx-gray"><rect x="240" y="358" width="116" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="298" y="380" text-anchor="middle">netbird-proxy</text><text class="nx-s" x="298" y="397" text-anchor="middle">Ziel umgestellt</text></g>
<path class="nx-line" d="M356 383 H368" stroke-dasharray="5 4"/><path class="nx-line" d="M362 379 L368 383 L362 387"/>
<a data-target="proxy-maintenance" tabindex="0" role="link" class="nx-teal"><rect x="370" y="358" width="124" height="50" rx="8" stroke-width="1" stroke-dasharray="5 4"/><text class="nx-t" x="432" y="380" text-anchor="middle">Wartungsseite</text><text class="nx-s" x="432" y="397" text-anchor="middle">grammi :8090</text></a>
<g class="nx-gray"><rect x="508" y="358" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="379" text-anchor="middle">wenn der Ziel-Host</text><text class="nx-s" x="584" y="395" text-anchor="middle">ganz aus ist</text></g>
<a data-target="switching" tabindex="0" role="link" class="nx-teal"><rect x="20" y="430" width="640" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="453" text-anchor="middle">Gemeinsam auf jedem Host mit Front</text><text class="nx-s" x="340" y="472" text-anchor="middle">Flag in /var/lib/maintenance · Seite 503/502/504 · Bypass-Cookie</text></a>
<g class="nx-teal"><rect x="20" y="504" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="42" y="515">Wartungs-Check und Fehlerseiten</text>
<g class="nx-gray"><rect x="340" y="504" width="14" height="14" rx="3" stroke-width="1" stroke-dasharray="3 2"/></g><text class="nx-s" x="362" y="515">gestrichelt: Proxy-Wartung, nur bei Bedarf</text>
</svg>
</figure>

- **Flag**: `/var/lib/maintenance/<fqdn>` (oder `all` für den ganzen Host). Der Inhalt der Datei ist der Grund auf der Seite. Die Flags überstehen einen Neustart – eine Wartung bleibt zu, bis sie jemand beendet.
- **Seite**: ein kleines Programm auf jedem Host (`maintenance-responder`, nur 127.0.0.1:8089, startet bei Bedarf über systemd). Es entscheidet für nginx und Traefik gleich zwischen Wartung (503) und Störung (502/504).
- **Bypass**: ein Cookie für alle Namen unter `homelab.example`, mit dem der Dienst trotz Wartung im Browser erreichbar bleibt.

### Ein- und ausschalten

Vom Arbeitsrechner; der Host wird über `inventory.json` gefunden:

```bash
just maintenance dokumente on "Paperless-Upgrade, bis ca. 22 Uhr"
```

```bash
just maintenance dokumente off
```

```bash
just maintenance-list
```

Die Rezepte erreichen nur Hosts mit Wartungsmodus (`services.maintenanceMode.enable`, in `lib/host-roles.json` als `maintenance`); `just maintenance-list` fragt genau diese ab, andere Hosts überspringt `just maintenance` mit einer Meldung. Ein Name ohne Punkt bekommt `.homelab.example` angehängt. Ein ganzer Host (alle Namen mit Wartungsschalter dort):

```bash
just maintenance all on "Umzug auf neue Hardware" aldrin
```

```bash
just maintenance all off "" aldrin
```

Auf dem Host selbst geht dasselbe mit `maintenance on|off|status`. Ein Neuladen von nginx oder Traefik ist nicht nötig; nginx prüft das Flag bei jeder Anfrage, Traefik übernimmt die Änderung nach zwei bis vier Sekunden.

Welche Namen einen Wartungsschalter haben:

| Host | Namen | Front |
| --- | --- | --- |
| aldrin | `s3.aldrin`, `cloud` | nginx |
| zummi | `auth` | nginx |
| ursalia | `dokumente` (443 und der Proxy-Listener 8092) | nginx |
| grammi | alle Namen aus `hosts/grammi/proxy-services.json` | Traefik `:8090` |

Nebenwirkungen: `s3.aldrin` in Wartung heißt, dass die nächtlichen restic-Backups aller Hosts scheitern; `auth` in Wartung heißt, dass sich niemand neu per Pocket ID anmelden kann. `garage-ui` hat nur die Fehlerseiten: Sein 443 ist öffentlich offen, und die Wartungsprüfung liefe vor dessen Mesh-Sperre (`allow`/`deny`).

### Dienst trotzdem sehen

1. Token in die Zwischenablage holen (wird nie angezeigt):

    ```bash
    just maintenance-key
    ```

2. `https://<name>/_maintenance/bypass` öffnen, z. B. `https://dokumente.homelab.example/_maintenance/bypass`, Token einfügen.

Das Cookie gilt 12 Stunden für alle Namen unter `homelab.example`, auch für den Rückweg nach dem Login bei Pocket ID. Löschen: `https://<name>/_maintenance/clear`. Der Bypass ist Komfort, keine Sicherheitsgrenze – Login, SSO am Proxy und Mesh-Sperren gelten weiter. Das Token liegt per sops in `hosts/<host>/maintenance.yaml` (gleiches Token auf allen Hosts mit Wartungsmodus); neu erzeugen: alle diese Dateien löschen, `just maintenance-token`, committen, diese Hosts deployen.

Der Schlüssel wird per Formular geschickt, nicht als `?key=` in der Adresse: Adressen stehen in den Zugriffsprotokollen, und die landen in VictoriaLogs.

### Hinter der Wartung testen mit ssh -L

Für Prüfungen ohne Browser – Healthcheck, API, Versionsabfrage – reicht ein Tunnel direkt zum Dienst, an nginx und Traefik vorbei:

```bash
ssh -L 8000:127.0.0.1:8000 root@ursalia.peer.homelab.example
```

```bash
curl -sI http://localhost:8000/api/
```

Weitere Beispiele: Grafana `ssh -L 3000:127.0.0.1:3000 root@grammi.peer.homelab.example`, Garage-S3 `ssh -L 3900:127.0.0.1:3900 root@aldrin.peer.homelab.example` (dann ein S3-Client gegen `http://localhost:3900`).

Für einen Test im Browser taugt das meist nicht: Dienste, die ihre eigene Adresse prüfen, lehnen `localhost` ab. paperless vergleicht beim Login den `Origin` mit `PAPERLESS_URL` (CSRF), OpenCloud und alles mit OIDC leiten nach der Anmeldung auf ihre echte Adresse zurück – die gerade in Wartung ist. Für den Browser ist der [Bypass](#dienst-trotzdem-sehen) da.

### Wenn der Host ganz aus ist

Ist der Ziel-Host selbst aus (Neustart, Umzug), fehlt auch seine Wartungsseite, und der NetBird-Proxy zeigt seinen eigenen Fehler. Für die Dienste außerhalb von grammi (`dokumente`, `doku`) lässt sich das Proxy-Ziel deshalb auf grammi umstellen, wo Traefik jeden Namen, den es nicht selbst bedient, mit der Wartungsseite beantwortet:

```bash
just proxy-maintenance dokumente on "ursalia wird neu installiert"
```

```bash
just proxy-maintenance dokumente off
```

Das schreibt `terraform/netbird/proxy-maintenance.json`, ruft `just netbird-apply` auf und setzt bzw. löscht das Flag auf grammi. Danach `proxy-maintenance.json` und `expected-peers.json` committen (solange umgestellt ist, fällt der Host aus den Zielen des Proxys). Der Login (SSO) bleibt davor, offene Pfade bleiben offen; aus dem Mesh direkt bleibt der Host natürlich unerreichbar.

### Fehlerseiten bei 502 und 504

Ohne Schalter: Antwortet der Dienst nicht (502) oder zu langsam (504), zeigt die Front dieselbe Seite mit „Gerade nicht erreichbar“ und dem echten Statuscode.

#### nginx

nginx ersetzt nur seine eigenen Fehler (`error_page`). Fehlerantworten des Dienstes selbst kommen unverändert durch – `proxy_intercept_errors` bleibt aus, damit S3-Clients ihr XML und OIDC-Clients ihr JSON bekommen.

#### Traefik

Traefik ersetzt mit der `errors`-Middleware auch Antworten des Dienstes, deshalb nur 502 und 504, nicht 503. Die Wartungs-Router erzeugt `maintenance-traefik-sync` aus den Flags in `/run/traefik-dynamic/`, das Traefik beobachtet. Der Kontroll-Endpunkt `mesh.homelab.example` bekommt nie einen Wartungsschalter.

### Neuen Dienst aufnehmen

- **nginx**: Ein vHost in `lab.vhosts` ist automatisch dabei (`maintenance = "errorPages"` oder `"none"` ändert das, [Web-Grundlage](#web-grundlage-header-standard-server-vhosts)). Jeden anderen (Attributname) in `services.maintenanceMode.nginx.vhosts` des Hosts eintragen, oder in `nginx.errorPagesOnly` für nur die Fehlerseiten. Nicht für vHosts mit `allow`/`deny`, deren Port auch Abgewiesene erreichen – die Wartungsprüfung läuft vor `allow`/`deny`.
- **grammi**: jeder Eintrag in `hosts/grammi/proxy-services.json` ist automatisch dabei.
- **Neuer Host**: ihm das Profil `services` geben (`profiles/services.nix`, importiert `modules/maintenance-lab.nix`), `services.maintenanceMode.enable = true`, den Host in `.sops.yaml` (`maintenance`) und in `just maintenance-token` aufnehmen und das Token neu erzeugen.

Weiter mit: [Software auf den Macs](#software-auf-den-macs).

## Software auf den Macs

Alles, was auf gusto installiert ist – Casks, Homebrew-Formeln, Mac-App-Store-Apps, nixpkgs-Pakete und Schriften – steht in `hosts/gusto/apps.json`. `apps` verwaltet sie und verhält sich wie `brew`: `apps install`, `apps uninstall`, `apps list`, `apps search` und `apps` allein (oder mit Suchbegriff) für die Suchrunde; `apps-list` und `apps-rm` sind Kurzformen. Auf gusto installiert und in jedem Ordner nutzbar; im Repo-Ordner tun `just apps …`, `just apps-list` und `just apps-rm` dasselbe. Den Hintergrund (warum eine Datendatei, warum die Pin-Prüfung) erklärt [macOS-Hosts](#software-als-daten-appsjson).

### Installieren und deinstallieren, wie brew

```bash
apps install neohtop
```

```bash
apps uninstall neohtop
```

`apps install` nimmt einen oder mehrere exakte Namen – das Token eines Casks oder einer Formel (oder `<owner>/<tap>/<name>`), ein nixpkgs-Attribut, den Namen einer App-Store-App – und tut, was eine Auswahl in der Runde tut: Pin-Prüfung, bei Bedarf Tap-Bump oder Tap-Pin, Eintrag in `apps.json`. Dann switcht es ohne Nachfrage und committet. `--cask`, `--formula`, `--nix` oder `--mas` legen die Quelle fest; ohne sie kommt ein Name, der in mehreren Quellen steht, als kurze nummerierte Liste mit der empfohlenen Quelle zuerst (Enter nimmt sie, `s` überspringt). Ein Name ohne exakten Treffer öffnet die Suchrunde mit diesem Namen, die schon aufgelösten Namen im Korb. Nach einer Notiz wird nicht gefragt – `--note "…"` gibt eine mit (jedem Namen); ein nixpkgs-Paket fragt nach dem Scope, außer mit `--scope user|system|font`.

`apps uninstall` (auch `apps remove`, `apps rm`) nimmt einen oder mehrere deklarierte Namen – den Cask eines Taps auch nur über sein Token –, listet sie, fragt einmal (y/N), switcht ohne Nachfrage und committet. Ein **Cask wird gezappt**: App und Daten gehen; eine **Mac-App-Store**-App wird beim Switch deinstalliert. Ein aus zwei Quellen deklarierter Name braucht `--source`.

`--host` geht wie überall; auf einem anderen Mac ändert sich nur `apps.json` und wird committet (dort switchen).

### Eine Runde: hinzufügen und entfernen

```bash
apps obsidian
```

Der Suchbegriff ist optional (`apps` allein startet mit leerer Suche). Eine Runde sind beliebig viele Änderungen und endet mit einem Switch und einem Commit:

```
╭──────────── search: obsidian  filter: export ─╮   ← beide Felder
│ filter> export                                 │   ← das aktive
╰────────────────────────────────────────────────╯
  this round:  + ripgrep (nixpkgs, user)   − shottr (cask) ZAP
  enter: add / remove   tab: search ⇄ filter   ctrl-o / ctrl-y: open / copy homepage   ctrl-s: done   esc: cancel
  nixpkgs ✓ 12  Homebrew ✓ 2  App Store ✓ 10
   nixpkgs  obsidian-export   25.3.0   CLI  Rust library and CLI to export …
…
  [ Done · ctrl-s ]  [ Cancel · esc ]     shift-tab: buttons
```

- **Zwei Felder, `tab` wechselt.** `search>` sucht online; `filter>` (optional) grenzt die Treffer dieser Suche in fzf unscharf ein, ohne neu zu suchen (`'wort` für einen exakten Treffer). Ein neuer Suchbegriff leert den Filter – er gehörte zu den alten Treffern. Der Rahmen oben zeigt beide.
- **Die Suche** läuft beim Tippen (ab 2 Zeichen, nach einer kurzen Pause) gegen nixpkgs (search.nixos.org, Release von `nixpkgs-darwin`), Homebrew (formulae.brew.sh), den Mac App Store und die Drittanbieter-Taps, die gusto pinnt (offline, aus ihrem Pin). Ein voll qualifizierter Begriff – `owner/tap/name`, wie in `brew install --cask owner/tap/name` – schlägt diesen einen Cask oder diese Formel zusätzlich auf GitHub nach, wenn ihr Tap noch nicht gepinnt ist (siehe [Ein Cask aus einem Drittanbieter-Tap](#ein-cask-aus-einem-drittanbieter-tap)). Ist search.nixos.org nicht erreichbar, übernimmt `nix search` gegen den Pin – langsamer, aber immer verfügbar. Die Zeile über der Liste zeigt, was jede Quelle geliefert hat.
- **★** markiert die empfohlene Quelle, wenn es dieselbe Software mehrfach gibt: für eine GUI-App Cask vor App Store vor nixpkgs, für ein Kommandozeilenwerkzeug nixpkgs vor einer Homebrew-Formel. Die Vorschau unten zeigt Beschreibung, Version, Lizenz, Homepage – und bei einem deklarierten Eintrag seine Notiz. Ein Klick öffnet die Homepage; per Taste öffnet `ctrl-o` sie im Browser, `ctrl-y` kopiert sie.
- **Enter auf einen neuen Treffer fügt ihn hinzu.** Die Liste schließt sich für die Fragen:
    1. Die Pin-Prüfung –

        | Quelle | Prüfung | Wenn sie scheitert |
        | --- | --- | --- |
        | nixpkgs | auswertbar im gepinnten `nixpkgs-darwin`, verfügbar auf aarch64-darwin, nicht unfree | nicht hinzugefügt – kommt mit dem nächsten System-Update; unfree: den Cask nehmen |
        | Cask / Formel | die `.rb`-Datei liegt im gepinnten Tap | bietet an, `homebrew-cask` / `homebrew-core` zu aktualisieren (eigener Commit) |
        | Cask / Formel aus einem nicht gepinnten Tap | – (kommt vor der Prüfung) | zeigt, wer den Tap veröffentlicht und was er herunterlädt, und bietet dann an, ihn zu pinnen **und ihm zu vertrauen** (eigener Commit) |
        | App Store | – (kein Pin, der Store installiert die aktuelle Version) | – |

    2. bei nixpkgs der Scope: `user` (admins `home.packages`, Standard), `system` (root und jede Shell) oder `font`;
    3. eine Notiz – warum es da ist, auf Englisch, wie ein Kommentar in der Konfiguration; Enter lässt sie weg.

    Danach ist die Liste mit derselben Suche und demselben Filter wieder da, im Feld, in dem du warst, bereit für das Nächste. Ctrl-C während der Fragen überspringt diesen Treffer.
- **Enter auf einen deklarierten Eintrag (✓) merkt ihn zum Entfernen vor** (rot, durchgestrichen, `−`). Gelöscht wird noch nichts.
- **Enter auf etwas, das in dieser Runde dazukam oder vorgemerkt wurde, nimmt es zurück.**
- Die Kopfzeile listet die Runde: `+` grün, `−` rot, **ZAP** bei einem Cask – einen Cask zu entfernen löscht beim Switch die App *und ihre Daten* (Einstellungen, Caches, Container).

**Fertig** – `ctrl-s`, oder mit `shift-tab` auf den Button *Done* und Enter (ein Klick geht auch):

1. die Runde noch einmal, dann wird die Konfiguration ausgewertet; scheitert das, steht der Fehler da und du bist zurück in der Liste;
2. zu zappende Casks: `just mac-diff` zeigt sie, dann *Continue? [y/N]* – Nein führt zurück in die Liste;
3. auf gusto selbst: Switch? (Standard ja, nein wenn etwas gezappt wird);
4. der Commit folgt auf einen erfolgreichen Switch – oder einen abgelehnten; ein gescheiterter Switch lässt alles uncommittet.

Ein Commit pro Runde, nur `apps.json`: `gusto: add obsidian (cask), remove shottr (cask)`, mit einer Liste im Text; bei einer längeren Runde steht im Betreff die Anzahl (`gusto: add 3 and remove 1 apps`). Ein Tap-Bump ist ein eigener Commit davor (`flake.lock: bump homebrew-cask for …`), ebenso ein neuer Tap (`gusto: pin tap stablyai/homebrew-orca for orca`).

**Abbrechen** – `esc` oder der Button *Cancel*: Mit Änderungen in der Runde fragt es *Discard N change(s)?*, danach sind `apps.json` (und `flake.lock`, bei einem neuen Tap auch `flake.nix` und `configuration.nix`) wieder wie vorher. Hat `apps.json` beim Start von `apps` schon uncommittete Änderungen, bricht es ab, bevor es etwas ändert; für die anderen Dateien gilt das, sobald eine Runde sie ändern würde.

### Ein Cask aus einem Drittanbieter-Tap

Manche Hersteller veröffentlichen ihre Mac-App nur in einem eigenen Tap; ihre Installationszeile lautet dann `brew install --cask <owner>/<tap>/<name>`. Genau diesen Namen bekommt `apps`:

```bash
apps stablyai/orca/orca
```

- Ist der Tap gepinnt, erscheinen seine Casks und Formeln in jeder Suche wie die anderen; die Suche liest sie aus dem Pin, ohne Netz. In `apps.json` heißen sie `"<owner>/homebrew-<tap>/<name>"`, z. B. `stablyai/homebrew-orca/orca`.
- Einen noch nicht gepinnten Tap findet nur der voll qualifizierte Name; der Treffer ist mit *tap not pinned* markiert. Enter darauf zeigt, wer den Tap veröffentlicht (GitHub-Owner, verifiziert oder nicht, Alter des Repos, letzter Push) und von welchen URLs der Cask lädt, und fragt *Pin stablyai/homebrew-orca as flake input stablyai-orca-tap for gusto and trust it?*
- **Ja** trägt den Input in `flake.nix` ein (nach dem letzten Tap-Input, mit einem erzeugten Kommentar – umschreiben, wenn der Grund mehr verdient), die Zeile `nix-homebrew.taps."stablyai/homebrew-orca" = inputs.stablyai-orca-tap;` in `hosts/gusto/configuration.nix` und führt `nix flake lock` aus. Danach folgen die übliche Pin-Prüfung und die Notiz. Weil der Startbegriff genau diesen Cask genannt hat, endet die Runde dort – kein Zurück in die Liste, keine *Switch?*-Frage: Zusammenfassung, Auswertung, `just mac-switch`, dann der Tap als eigener Commit (`flake.nix`, `flake.lock`, `configuration.nix`) vor dem von `apps.json`. Dasselbe gilt für `apps owner/tap/name`, dessen Tap schon gepinnt ist. Eine Runde mit einer Entfernung fragt vor dem Switch weiterhin.
- **Jedem gepinnten Tap wird vertraut** (`brew trust`, [macOS-Hosts](#homebrew-eine-richtlinie-für-beide-macs)): Ein Cask führt seinen Installationscode als du aus. Vor dem Ja den Herausgeber prüfen.
- Ab dann aktualisiert `just mac-upgrade` den neuen Input mit den anderen – es findet jeden Tap-Input in `flake.lock` selbst.

Entfernen des letzten Casks eines Taps lässt den Tap gepinnt und vertraut; der kommt von Hand raus (Input, Zeile in `nix-homebrew.taps`, `nix flake lock`).

### Eins direkt entfernen

```bash
apps-rm shottr
```

Die Kurzform von `apps uninstall` (oben): einmal y/N, Switch, Commit; ein Cask wird gezappt. Ist ein Name aus zwei Quellen deklariert, mit `--source` wählen, z. B. `apps-rm obsidian --source nixpkgs`.

### Auflisten

```bash
apps-list
```

Nach Quelle, mit dem Datum, an dem es dazukam, und der Notiz.

### Von Hand

`apps.json` lässt sich direkt bearbeiten (der Editor ergänzt die Felder über das Schema, auf das die Datei verweist), danach `just mac-diff` und `just mac-switch`. Fehler zeigen sich bei der Auswertung mit der vollständigen Liste der Probleme; `nix build .#checks.aarch64-darwin.darwin-apps` prüft nur die Datei.

Nicht in `apps.json`:

- **Ein neuer Drittanbieter-Tap** – er ist ein Flake-Input: `apps <owner>/<tap>/<name>` legt ihn an (oben); von Hand den Input in `flake.nix` anlegen und `nix-homebrew.taps."<owner>/homebrew-<tap>" = inputs.<input>;` in `hosts/gusto/configuration.nix`, dann `nix flake lock`. Seine Casks und Formeln heißen in `apps.json` dann `"<owner>/homebrew-<tap>/<name>"`.
- **Ein Werkzeug mit Konfiguration** – `programs.<tool>` in `hosts/gusto/home.nix` (zsh, git, tmux, …).

### Welcher Checkout, welcher Mac

Die Befehle ändern den nixlab-Checkout (oder Worktree), in dem der aktuelle Ordner liegt; überall sonst den aus `DARWIN_APPS_REPO` (`~/Projects/homelab/nixlab`, gesetzt in `home.nix`), oder `--repo <pfad>`; ein Checkout zählt, wenn er `.darwin-apps.json` im Wurzelordner hat. Sie sind das Paket `darwin-apps` aus [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps), installiert über `home.nix` – eine Änderung am Werkzeug selbst kommt mit dem nächsten `just mac-switch`; `just apps*` nutzt immer die Version aus der Arbeitskopie.

Der Host ist standardmäßig gusto; `--host zorlock` geht, sofern der Host `darwinApps.file` setzt – zorlock tut das heute nicht. Für einen anderen Mac als den, an dem du sitzt, committet die Runde ohne Switch; danach `just push` und `just mac-switch <host>`.

Weiter mit: [Paket per Hotfix fixen](#paket-per-hotfix-fixen).

## Paket per Hotfix fixen

Wenn nixpkgs eine Version mit Sicherheitslücke oder Bug ausliefert und der Fix noch nicht in unserem Pin ist, pinnen wir das Paket selbst – aber über `hotfix` aus [`modules/hotfixes.nix`](modules/hotfixes.nix), nicht mit einem nackten `overrideAttrs`. Das ist Pflicht: Jede Überschreibung, deren Kommentar „entfernen, sobald nixpkgs … hat“ sagen würde, ist ein `hotfix`. `hotfix` wendet das Override nur an, solange nixpkgs es noch braucht, und warnt, sobald es das nicht mehr tut.

Warum: Der nächtliche Auto-Upgrade bewegt `nixpkgs` und `nixpkgs-unstable` von selbst. Ein handgeschriebener Pin veraltet unbemerkt und pinnt, sobald nixpkgs weiter ist, eine *ältere* Version. So geschehen beim paperless-3.3.2-Bump auf ursalia: unstable hatte 3.3.2 schon eine Weile, bevor es jemand bemerkte. Die Warnung ist unsere Ergänzung, der Rest ist snowballs Arbeit, siehe [Credits](#credits).

### Wann sich der Hotfix abschaltet

`hotfix` gibt das nixpkgs-Paket unverändert zurück und warnt, sobald eins davon gilt:

- `pkg.version` ≥ `fixedVersion` – nixpkgs hat aktualisiert, oder
- einer von `pkg.patches` hat `fixPatch` im Dateinamen – stable hat den Fix als Patch zurückportiert, ohne die Version anzuheben (bei CVEs auf einem stable Release der Normalfall), oder
- `fixedWhen` ist wahr – für einen Fix, den keine Versionsnummer markiert. Die Bedingung sollte im selben nixpkgs-Commit wie der Fix umspringen; zum Beispiel „die `pythonRelaxDeps` des Pakets nennen die Abhängigkeit, die der Hotfix lockert“.

Jeder Hotfix braucht `fixedVersion` oder `fixedWhen` (oder beides); `fixPatch` kommt nur hinzu.

Das Override selbst samt src-Hash wird dann gar nicht mehr ausgewertet.

### Paket aus dem nixpkgs des Hosts: Overlay in `modules/hotfixes/`

Für Pakete aus dem normalen `pkgs` eines NixOS-Hosts (sudo, openssh, nginx …). Jede Datei in `modules/hotfixes/` wird auf **jedem** NixOS-Host als Overlay geladen – nicht aber auf den Macs, die `modules/*.nix` nicht bekommen.

```nix
# modules/hotfixes/sudo.nix
# CVE-2025-32463: chroot option lets local users run code as root.
hotfix: final: prev: {
  sudo = hotfix {
    name = "sudo CVE-2025-32463";
    pkg = prev.sudo;
    fixedVersion = "1.9.17p1";
    fixPatch = "CVE-2025-32463";
    override = pkg: pkg.overrideAttrs (old: rec {
      version = "1.9.17p1";
      src = final.fetchurl {
        url = "https://www.sudo.ws/dist/sudo-${version}.tar.gz";
        hash = "sha256-…";
      };
    });
  };
}
```

`fixPatch` ist optional und nur sinnvoll, wo der nixpkgs-Patch absehbar einen erkennbaren Namen hat (CVE-Nummer). Hash eintragen: erst `lib.fakeHash` stehen lassen, dann den richtigen Wert aus dem Build-Fehler übernehmen.

Ein eigenes Paket (`pkgs.nixlab.<name>`, `pkgs/default.nix`) wird in seinem Scope überschrieben; das eigene Overlay kommt vor den Hotfix-Overlays:

```nix
hotfix: final: prev: {
  nixlab = prev.nixlab.overrideScope (f: p: {
    garage-ui = hotfix { name = "…"; pkg = p.garage-ui; fixedVersion = "…"; override = pkg: …; };
  });
}
```

### Paket aus einem anderen nixpkgs: `hotfix` im Host-Modul

Pakete aus einem anderen nixpkgs, `inputs.<pin>.legacyPackages.${system}` (NetBird, Stalwart, Pocket ID, claude-code), sehen die Overlays nicht. Dort wird `hotfix` als Modul-Argument benutzt:

```nix
{ pkgs, inputs, hotfix, ... }:
let
  nb = inputs.nixpkgs-netbird.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  netbird = hotfix {
    name = "netbird GHSA-…";
    pkg = nb.netbird;
    fixedVersion = "0.83.3";
    override = pkg: pkg.overrideAttrs (finalAttrs: prev: { version = "0.83.3"; src = …; });
  };
in
```

### Überschreibungen, die bleiben sollen

Nicht jede Überschreibung ist ein Hotfix. Ein lokaler Patch, den Upstream nicht nimmt, eine Build-Variante, abgeschaltete Tests – das bleiben normale Überschreibungen (`overrideAttrs`, `override`), und ihr Kommentar sagt, dass sie dauerhaft sind, statt „entfernen, sobald …“. Aktuelle Beispiele: paperless ohne Testsuiten (`hosts/ursalia/paperless-package.nix`), mactop nur auf localhost (`hosts/zorlock/monitoring.nix`), der Proxmark5-Build (`pkgs/proxmark3-pm5.nix` in admin/nix-proxmark5), der Crockford-Patch in `pkgs/chhoto-url.nix`.

Die Macs laden `modules/hotfixes.nix` nicht; für einen Hotfix dort müsste das Modul erst in ihre Konfiguration.

### Wo die Warnung erscheint

Es ist eine Evaluation-Warnung:

```
evaluation warning: hotfix "sudo CVE-2025-32463" is no longer needed: nixpkgs' sudo has version 1.9.17p1 (fix in 1.9.17p1) - remove it
```

Sie erscheint bei jedem `just ship`, `nixos-rebuild` und `nix eval` des Hosts – und auf den Pull-Hosts im Journal des nächtlichen Upgrades, wo sie niemand liest:

```bash
journalctl -u nixos-upgrade --since today | grep 'hotfix "'
```

Dann die Datei in `modules/hotfixes/` löschen bzw. das `hotfix { … }` aus dem Host-Modul entfernen und deployen.

### Credits

Das Muster – Versionsvergleich, Erkennung eines zurückportierten CVE-Patches, ein automatisch geladenes Overlay pro Datei – ist von snowball ([BBBSnowball](https://github.com/BBBSnowball)) und ausdrücklich zur Übernahme angeboten: [`hotfixes/` in BBBSnowball/nixcfg](https://github.com/BBBSnowball/nixcfg/tree/35264a74189686e8ce0231b4752f85225d0c9e00/hotfixes). Unsere Fassung ergänzt die Warnung und das Modul-Argument `hotfix` für Pakete aus einem anderen nixpkgs.

Weiter mit: [Branch vor dem Merge auf einem Host testen](#branch-vor-dem-merge-auf-einem-host-testen).

## Branch vor dem Merge auf einem Host testen

Ein Thema wird aus seinem Worktree auf einen Host deployt und erst nach erfolgreichem Test in main gemergt. Ohne Vorkehrung hielte das nur bis 04:00: Das nächtliche Upgrade baut `/etc/nixos` – also main – und schaltet den Host still zurück. Dasselbe passiert bei einem `just deploy` aus einem anderen Thema. `just try` setzt deshalb einen **Halt** auf dem Host, den alle Wege zurück zu main beachten ([`hold.nix`](https://github.com/tioan/nixos-git-deploy/blob/v0.1.0/modules/hold.nix) aus dem Input [git-deploy](https://github.com/tioan/nixos-git-deploy)).

### Ablauf

Aus dem Worktree des Themas, in einem echten Terminal – die Rezepte brauchen SSH und funktionieren nicht per `!` in der Claude-App:

```bash
cd .worktrees/<thema>
git rebase origin/main
just try ursalia
```

`just try <host>`:

1. bricht ab bei uncommitteten Änderungen (der Halt nennt einen Commit), auf main oder wenn der Branch nicht auf dem aktuellen `origin/main` aufsetzt – sonst würde der Test zurückdrehen, was andere inzwischen gemergt haben;
2. bricht ab, wenn ein **anderer** Branch den Host schon hält (derselbe Branch darf erneut deployen);
3. baut auf ursalia und schaltet um wie `just deploy-push`;
4. schreibt `/etc/nixos-hold` auf den Host: Branch, Commit, Zeitpunkt, von wo.

Läuft es, mergen und deployen:

```bash
git switch main && git merge --ff-only <thema> && git push
just deploy ursalia
```

`just deploy` (genauer `rebuild`) sieht, dass der gehaltene Commit jetzt in `/etc/nixos` enthalten ist, hebt den Halt auf und baut normal.

Läuft es nicht: zurück zu main mit

```bash
just release ursalia
just deploy ursalia
```

### Mit automatischem Zurückrollen: `just try-confirm`

Für Änderungen, die den Host abschneiden können – Netzwerk, NetBird, SSH, Firewall –, gibt es eine Variante mit Totmannschalter:

```bash
just try-confirm ursalia        # 5 Minuten zum Bestätigen
just try-confirm ursalia 10     # 10 Minuten
```

1. Dieselben Prüfungen und derselbe Build wie bei `just try`, aber nixos-rebuild schaltet nichts um.
2. Auf dem Host wird zuerst ein Timer gestellt: Nach Ablauf schaltet er zurück auf die Generation, die jetzt läuft.
3. Dann wird der Branch mit `switch-to-configuration test` aktiviert, als eigene Unit auf dem Host – die Aktivierung übersteht eine abgerissene SSH-Verbindung. `test` lässt den Boot-Eintrag in Ruhe: Auch ein Neustart oder ein Hänger landet in der alten Generation.
4. Die Workstation wartet, bis sie den Host wieder über das Mesh erreicht und die Aktivierung fertig ist, und fragt **Keep it? [y/N]**.
5. Erst `y` stoppt den Timer, setzt Systemprofil und Boot-Eintrag und schreibt den Halt wie `just try`. Alles andere – `n`, keine Antwort, keine Verbindung – und der Host rollt bei Ablauf von selbst zurück (`n` sofort).

Meldet sich der Host danach unter einem anderen Namen (Umbenennung), nennt `via` die Adresse, an die deployt wird; die Bestätigung geht immer an `<host>.peer.homelab.example`. So war es beim Cut-over von ursalia (2026-10-29), als sich die NUC noch als ursalia-next meldete:

```bash
just try-confirm ursalia 10 root@ursalia-next.peer.homelab.example   # oder via=root@…
```

#### Solange die Bestätigung offen ist

Bis zur Bestätigung gibt es keinen Halt, aber der scharfe Rollback schützt den Versuch ([`confirm-guard.sh`](modules/confirm-guard.sh)). Solange `nixos-confirm-rollback.timer` auf dem Host aktiv ist:

- `just sync`, `rebuild`, `deploy`, `check`, `try` und `deploy-push` verweigern und geben aus, wann der Rollback feuert. Den offenen `try-confirm` beantworten oder den Rollback abwarten.
- Das nächtliche `nixos-upgrade` und ursalias Push nach cuckoosegg überspringen ihren Lauf.

Vorher ersetzte ein `just deploy` von main einen unbestätigten Versuch kommentarlos, und der Rollback blieb scharf. Die Sperre schaut beim Start eines Befehls: Ein Versuch, der erst scharf wird, während ein Deploy schon baut, fällt nicht auf. Auch `nixos-rebuild` von Hand auf dem Host ist nicht abgedeckt.

#### Zurück per Neustart: `rollback=reboot`

Nach einem Wechsel des Netz-Stacks kann das Zurückschalten Reste beider Generationen hinterlassen – Adressen, Routen, Links, die der neue Verwalter angelegt hat. Dafür gibt es einen zweiten Rückweg ([#664](https://github.com/admin/nixlab/issues/664)):

```bash
just try-confirm tummi 10 rollback=reboot
```

Läuft die Frist ab (oder lautet die Antwort `n`), startet der Host neu, statt zurückzuschalten. Wie beim Zurückschalten wartet der Neustart, bis eine noch laufende Aktivierung fertig ist. Er landet nur deshalb in der alten Generation, weil die Aktivierung mit `switch-to-configuration test` den Boot-Standard nicht anfasst. Deshalb prüft der Host vor dem Scharfstellen, wohin ein Neustart führen würde, und lehnt ab, wenn es nicht die laufende Generation ist:

- `/nix/var/nix/profiles/system` muss die laufende Generation sein (sonst gab es seitdem ein `boot` oder `switch`).
- systemd-boot und lanzaboote (aldrin, grammi, tummi, ursalia): Der Standard-Eintrag laut `bootctl list` – einschließlich One-shot-Eintrag und `bootctl set-default` – muss `init=<laufende Generation>/init` haben.
- GRUB (zummi): `grub.cfg` bootet Eintrag 0, in `grubenv` steht kein `next_entry` (`grub-reboot`), und der erste Eintrag hat `init=<laufende Generation>/init`.
- Ein anderer Bootloader: Ablehnung.

Dass der Neustart ohne Mensch durchläuft, prüft das nicht: Die NUCs entsperren per TPM, die VMs haben kein LUKS. Nach `y` gilt dasselbe wie im Standardmodus – Timer aus, Systemprofil und Boot-Eintrag gesetzt, Halt geschrieben. Bestätigt wird nicht mehr, wenn der Host schon herunterfährt.

Für einen Wechsel des Netz-Stacks `rollback=reboot` nehmen, der Standardmodus reicht nicht. Auf tummi geübt (dhcpcd → networkd, [#664](https://github.com/admin/nixlab/issues/664), 2026-11-27): Zweimal hat das Zurückschalten networkd-Reste hinterlassen, zweimal startete der Neustart sauber.

- Einmal startete systemd `systemd-networkd` direkt nach dem Stoppen durch das Umschalten wieder über seinen Socket, aus einer Unit, die es nicht mehr gab. Dieser networkd läuft ohne `.network`-Datei und mit dem Standard-`networkd.conf`, das auch NetBirds Routen und Regeln verwalten würde.
- Beide Male blieb der Port ohne Kabel mit einer Link-local-Adresse oben, bis zum nächsten Boot.

Endete so ein Versuch versehentlich im Standardmodus, räumt ein normaler Neustart auf.

Die Antwort ist der Beweis, dass ein Mensch den Host nach der Änderung erreicht hat; deshalb startet `try-confirm` ohne Terminal an stdin gar nicht erst – ein durchgereichtes `y` würde blind bestätigen. Vor der Aktivierung und noch einmal vor dem Bestätigen prüft es, ob der Rollback-Timer scharf ist; läuft die neue Generation ohne ihn, bricht es laut ab und nennt den Befehl für den Weg zurück von Hand ([#368](https://github.com/admin/nixlab/issues/368)). Die Host-Seite ist in VMs getestet, der Neustart-Modus mit echtem Bootloader (systemd-boot und GRUB): `just test-vm try-confirm`.

Das Muster – einspielen, von außen prüfen, nur bei Bestätigung innerhalb einer Frist behalten, sonst zurück – stammt von snowball (BBBSnowball): [`firewall-update.sh`](https://github.com/BBBSnowball/nixcfg/blob/35264a74189686e8ce0231b4752f85225d0c9e00/hosts/sonline0/firewall-update.sh) macht das für iptables-Regeln, `try-confirm` für eine ganze NixOS-Generation.

#### Zweites Netz: der Watchdog

Der Timer greift erst zur Frist. Schneidet ein Versuch den Host ganz ab, nimmt ein zweites Netz denselben Weg zurück früher ([#664](https://github.com/admin/nixlab/issues/664), [`try-confirm-watchdog.nix`](https://github.com/tioan/nixos-git-deploy/blob/v0.1.0/modules/try-confirm-watchdog.nix)). Es steckt in jedem NixOS-Host und läuft nur, solange ein Versuch offen ist:

- **Was er beobachtet:** zwei Server im Mesh (grammi, ursalia, aldrin – nie den Host selbst) und die Next Hops der IPv4- und IPv6-Default-Routen (auf den VMs das On-Link-Gateway und `fe80::1`). Beim Scharfstellen werden die Mesh-Namen aufgelöst und jedes Ziel einmal angepingt. Was dann nicht antwortet, fällt weg (auf cuckoosegg und remote-collector, die im Mesh keinen Server erreichen, bleibt das Gateway); antwortet keins, gibt es keinen Watchdog. Danach pingt er nur noch die Adressen, ein kaputtes DNS allein zählt also nicht als abgeschnitten.
- **Wann er auslöst:** wenn 3 Minuten lang **keins** der Ziele geantwortet hat (alle 10 s eine Runde, 2 s pro Ping). Ein einzelner ausgefallener Peer oder ein kurzer Aussetzer ändert nichts. Ein Versuch mit weniger als 5 Minuten (Schwelle + 2 min) bekommt keinen Watchdog.
- **Was er tut:** eine Zeile im Journal (`journalctl -u nixos-confirm-watchdog`, nach dem Neustart mit `-b -1`) und dann dasselbe wie die Antwort `n`: Er startet `nixos-confirm-rollback.service` und stoppt den Timer. Mit `rollback=reboot` startet der Host in die alte Generation neu, sonst schaltet er zurück – beides erst, wenn eine noch laufende Aktivierung fertig ist.
- **Scharf und entschärft mit dem Timer:** Das Arm-Skript startet den Watchdog der **laufenden** (alten) Generation als transiente Unit `nixos-confirm-watchdog.service`, an den Timer gebunden (`BindsTo=`). Sie endet, wenn der Timer auslöst, bei `n` und bei `y` – das Keep-Skript stoppt sie vor dem Timer ausdrücklich und bestätigt nicht, wenn sie noch läuft. Ein Switch fasst sie nicht an, ein Neustart beendet sie.
- **Nur aus der laufenden Generation:** Ein Host hat ihn erst, wenn dort eine Generation mit dem Modul läuft (nach seinem Deploy); der Versuch eines Branches, der ihn erst mitbringt, läuft ohne.

`just try-confirm` zeigt ihn in seiner ersten Zeile, z. B. `armed (reboot): back to … at 14:02:10 unless confirmed - watchdog on <peer address> … after 180s`; ohne Watchdog sagt es, warum (`no watchdog: …`). Der VM-Test deckt einen offenen, abgeschnittenen Versuch ab (Neustart in die alte Generation vor dem Timer), einen bestätigten (kein Watchdog mehr) und einen Aussetzer unter der Schwelle (nichts passiert).

#### Snapshot vorher und nachher: `just net-snapshot`

Bei einem Wechsel des Netz-Stacks ([#664](https://github.com/admin/nixlab/issues/664)) den Netzzustand des Hosts vorher festhalten und mit dem Zustand danach vergleichen:

```bash
just net-snapshot tummi before        # vor try-confirm
just try-confirm tummi 10 rollback=reboot
just net-snapshot tummi after         # im zweiten Terminal, vor dem y
just net-diff tummi before after
```

Ein Snapshot enthält `ip -j addr`, die IPv4- und IPv6-Routen aller Tabellen, beide Regellisten, `resolvectl status` und den NetBird-Status. Er landet unter `.net-snapshots/<host>/<UTC-Zeit>[-label].json` im Haupt-Checkout, auch wenn das Rezept aus einem Worktree läuft. Das Verzeichnis ist per gitignore ausgeschlossen: Die Snapshots enthalten öffentliche Adressen und das IPv6-Präfix des Heimanschlusses.

Von NetBird verlässt nur eine Allowlist den Host: eigene Adresse, Name, Netze und DNS-Server, ob Management und Signal verbunden sind, und pro Peer Name, Adresse, Netze, Zustand und Verbindungsart. Keys, ICE-Endpunkte, Relay-Adressen, Handshake-Zeiten, Zähler, Events und Profilname fallen schon auf dem Host weg (`scripts/net-snapshot.sh`). Was ein neueres NetBird ergänzt, fällt ebenfalls weg.

`just net-diff` vergleicht die beiden Snapshots normalisiert (`scripts/net-snapshot-normalize.jq`). Ist nichts verschieden, gibt es `same state` aus und endet mit 0. Jedes Argument ist eine Datei, ein Dateiname im Verzeichnis des Hosts oder ein Label (der neueste Snapshot damit); ohne Argumente vergleicht es die beiden neuesten. Vor dem Diff steht für jeden Snapshot, wie viele NetBird-Peers verbunden sind. Ausgeblendet, weil es sich ändert, ohne dass sich der Zustand ändert:

- Zeit und Generation des Snapshots, Interface-Indizes (auch in resolvectls `Link N`)
- Lebensdauer und `protocol` der Adressen (`kernel_ll` erscheint, sobald networkd einen Link angefasst hat)
- temporäre IPv6-Adressen und ihre Routen in der Tabelle `local`
- `protocol` der Routen (static, dhcp, ra, kernel – laut #664 darf sich nur das ändern) und ihr `expires`
- das Gateway von Routen aus Router Advertisements (`ra`) außer der Default-Route: Kündigen mehrere Router dasselbe Präfix an (die Border-Router eines Thread-Netzes), ist es der, der zuletzt gesendet hat. Die Route selbst wird weiter verglichen; kurz nach dem Boot kann sie fehlen – dann etwas später noch einen Snapshot ziehen
- `Current DNS Server` von resolved, der zwischen den DoT-Servern wechselt
- Zustand und Verbindungsart der NetBird-Peers (Lazy Connections gehen in Idle)
- die Reihenfolge von Listen

Erwartete Unterschiede, die bleiben: Auf den Hosts, die von dhcpcd kommen (tummi, ursalia), kann sich die SLAAC-Adresse ändern, weil dhcpcd und der Kernel die stabile Adresse unterschiedlich erzeugen. Außerdem setzt dhcpcd `noprefixroute` auf seine Adressen, networkd nicht. Der Check `nix build .#checks.<system>.net-snapshot` lässt das Host-Skript gegen Attrappen laufen (kein NetBird-Feld außerhalb der Allowlist) und die Normalisierung gegen Beispiel-Snapshots.

### Abfragen des Sicherheitsschlüssels

Steckt der YubiKey, fragt `ssh` einmal pro Host nach dem Schlüssel und hält danach eine Master-Verbindung eine Stunde offen (`ControlPersist 1h` in `hosts/gusto/ssh.nix`). Seit git-deploy v0.3.5 läuft jeder Deploy darüber ([#1077](https://github.com/admin/nixlab/issues/1077)): Das CLI setzt `NIXOS_REBUILD_SSH_DEFAULT_OPTS` leer, damit nixos-rebuild-ng nicht pro Lauf einen eigenen Master öffnet. Ein `just try` oder `just deploy-push` fragt deshalb einmal für ursalia und einmal für das Ziel, innerhalb der Stunde nicht wieder. `just try-confirm` fragt direkt vor `Keep it?` noch einmal: Es loggt sich über eine eigene Verbindung ein, denn dass der alte Master die Änderung überlebt hat, beweist nicht, dass ein neuer Login noch klappt. Scheitert dieser Login (Schlüssel belegt oder nicht gefunden, Abfrage zu lange offen), bietet es einen neuen Versuch an, solange der Timer Zeit lässt. Eine Abfrage innerhalb von 2 Minuten beantworten – sshd schließt eine Verbindung, die bis dahin nicht angemeldet ist (`LoginGraceTime`), und das Antippen danach endet in „Connection closed“. Ein Master, dessen Verbindung abgerissen ist, merkt das nach spätestens 45 s (`ServerAliveInterval 15`, `ServerAliveCountMax 3`).

### Wer den Halt beachtet

| Weg | Verhalten bei Halt |
| --- | --- |
| nächtliches `nixos-upgrade` | übersprungen (`ExecCondition`, kein Fehlschlag): kein Flake-Update, kein Switch, kein Reboot. Ist der gehaltene Commit inzwischen in `/etc/nixos`, hebt es den Halt auf und läuft. |
| `just rebuild`/`deploy`/`ship`/`deploy-all` | Abbruch, außer der gehaltene Commit ist im frisch gepullten `/etc/nixos` – dann Halt weg und Deploy |
| `just deploy-push <host>` | dieselbe Regel gegen den `HEAD` des lokalen Checkouts; es lehnt uncommittete Änderungen ab, damit `HEAD` auch das ist, was deployt wird, und bricht ab, wenn es den Host nicht nach seinem Halt fragen kann (nur ein Host ganz ohne `nixos-hold`, ein frischer beim Bootstrap, gilt als ungehalten) |
| ursalias nächtlicher Push nach cuckoosegg | übersprungen, außer der gehaltene Commit ist in ursalias `/etc/nixos` |

Die Regel ist überall dieselbe: Ein Halt blockiert, solange das, was deployt werden soll, den gehaltenen Commit nicht enthält. Ein **Rebase-Merge** schreibt den Commit neu – dann erkennt nichts den Merge, und der Halt muss mit `just release <host>` weg.

### cuckoosegg

`just try cuckoosegg` funktioniert genauso, der Halt liegt auf cuckoosegg. Nach dem Merge gibt es kein `just deploy cuckoosegg`: Entweder ursalias Push um 06:30 übernimmt, sobald ursalias Checkout den Merge hat (`just deploy ursalia` oder `just sync ursalia`), oder sofort aus main mit `just deploy-push cuckoosegg`.

### Sehen, wer was hält

- `just holds` – alle NixOS-Hosts auf einmal
- Login-Shell auf dem Host – eine Warnzeile, ab 48 h mit Hinweis auf `just release`
- Grafana „Homelab / Hosts Overview“, Panel **Deploy holds (just try)** – Metrik `nixlab_deploy_hold_since_timestamp_seconds{branch,commit}`, orange solange ein Halt besteht, rot ab 48 h. Echte Alarmierung gibt es im Lab nicht; das Panel ist der Hinweis.

### Grenzen

- **Tofu** (`netbird-apply`, `desec-apply`, `pocketid-apply`) hat einen State und wird nur aus main angewandt. Ein Thema, das Tofu ändert, lässt sich damit nicht vorab testen.
- **Macs** (gusto, zorlock) sind nicht abgedeckt – sie haben kein nächtliches Upgrade, das zurückdrehen würde.
- **Zwei Themen auf einem Host** gleichzeitig gehen nicht: Das zweite `just try` bricht ab, bis das erste gemergt oder freigegeben ist.
- Ein Host vor dem Halt-Modul kennt keinen Halt; der erste `just try` darauf bringt das Modul mit.
- **`try-confirm` und das nächtliche Upgrade:** Bis zur Bestätigung gibt es keinen Halt. Ein Lauf, der bei scharfem Rollback startet, wird übersprungen ([die Sperre](#solange-die-bestätigung-offen-ist)); einer, der beim Scharfstellen schon läuft, wird nicht angehalten – also keinen Versuch um 04:00 starten.

Weiter mit: [Restore testen](#restore-testen).

## Restore testen

Ein Backup ist nur so gut wie der letzte Restore, der funktioniert hat. `just restore-test <host>` holt grammi, zummi oder sunni aus dem restic-Backup in eine Wegwerf-VM auf ursalia zurück und misst, wie lange das dauert – von der leeren Disk, bis die Dienste antworten. Es braucht nichts als dieses Repository und den Post-Quanten-Recovery-Key `admin-pq`, genau wie nach dem echten Verlust des Hosts.

### Ausführen

Aus einem Checkout, in einem Terminal, in dem `op` angemeldet ist (`op whoami`; sonst `eval "$(op signin)"`):

```bash
just restore-test grammi isolation
just restore-test grammi
just restore-test zummi
just restore-test sunni
```

- `isolation` ist der Probelauf: Die VM bootet und muss beweisen, dass sie nichts erreicht. Kein Secret ist beteiligt. Zuerst laufen lassen, wenn sich [`tests/restore/vm.nix`](https://github.com/admin/nixlab/blob/main/tests/restore/vm.nix) geändert hat.
- Ohne Modus ist es der Restore. 1Password fragt gleich am Anfang nach dem `admin-pq`-Key (`op://<vault>/<item>/password`, andere Referenz per `NIXLAB_ADMIN_AGE_KEY`).
- Etwa zwei Minuten pro Host. Wiederholen, wenn sich Backup-Pfade, Datenbanken oder das Datenverzeichnis eines Dienstes ändern, sonst alle paar Monate.

### Was passiert

1. **Build:** `lib.restoreTest.<host>` – die eigene Konfiguration des Hosts plus [`tests/restore/vm.nix`](https://github.com/admin/nixlab/blob/main/tests/restore/vm.nix) – wird auf ursalia als QEMU-VM gebaut.
2. **T0:** Die VM startet mit leerer Disk. Ihre Dienste kommen leer hoch oder scheitern an fehlenden Secrets, wie nach einer Neuinstallation.
3. **Während sie bootet**, auf ursalia: Der `admin-pq`-Key entschlüsselt `restic_password` und den S3-Key aus `hosts/<host>/backup.yaml` (wo der Host eine hat, sunni) oder `hosts/<host>/secrets.yaml` des Repositorys; restic stellt den neuesten Snapshot wieder her. Der `admin-pq`-Key wird gleich danach gelöscht.
4. **Isolation:** Die VM darf weder ursalia noch das Internet noch das S3 auf aldrin erreichen, und weder NetBird noch die restic-Timer dürfen laufen – geprüft, bevor irgendein Secret in die VM kommt. Die Prüfung beweist sich selbst am eigenen sshd der VM.
5. **Secrets:** Der zurückgeholte SSH-Host-Key muss zu `inventory.json` passen, der zurückgeholte Post-Quanten-age-Key `/var/lib/sops-nix/key.txt` (modules/sops-age-pq.nix) zum Empfänger `&<host>-pq` in `.sops.yaml`. In der VM entschlüsselt sops-nix dann jedes Secret des Hosts allein mit dem age-Key (`sops.age.sshKeyPaths = [ ]`, tests/restore/vm.nix) – so, wie jeder Host entschlüsselt, sobald die klassischen Empfänger weg sind (#950). Ein Snapshot ohne `key.txt` scheitert hier.
6. **Daten:** grammi – frischer Postgres-Cluster, `pg_dumpall`-Dump eingespielt, Zustand von mealie, Grist, Grafana, logchef und NetBird an Ort und Stelle. zummi – die pocket-id-Datenbank aus der konsistenten `.backup`-Kopie und der Let's-Encrypt-Account. sunni – Stalwarts RocksDB aus dem schreibgeschützten btrfs-Snapshot von `@stalwart` (absturzkonsistent, RocksDB spielt beim Start sein Log nach) und der Let's-Encrypt-Account.
7. **Prüfungen:** Jeder Dienst muss per HTTP antworten; die JWKS von pocket-id muss einen Schlüssel enthalten (beweist, dass der Encryption-Key zur Datenbank passt); Stalwart muss `/healthz/ready` melden. Dann Anzahlen (User, Peers, Dokumente, OIDC-Clients, Stalwarts Domains und Konten über `stalwart-cli` als Fallback-Admin) in der VM neben denselben Anzahlen auf dem echten Host – dort nur lesend.
8. **Aufräumen:** VM und tmpfs werden gelöscht. Stirbt das Rezept mittendrin, beendet sich die VM nach 2 h selbst, und ein Timer löscht das tmpfs nach 3 h.

### Isolation

Die VM fährt die echte Konfiguration des Hosts mit echten Secrets. Sicher ist das nur, weil sie kein einziges Paket verschicken kann: QEMUs User-Netz mit `restrict=on` (`virtualisation.restrictNetwork`). Der einzige Weg hinein ist SSH auf dem Loopback von ursalia, mit einem Schlüssel, den es nur für diesen Lauf gibt. Ihre Disk, die zurückgeholten Host-Keys und jedes entschlüsselte Secret liegen unter `/run/restore-test/<host>` auf ursalia, einem tmpfs – sie berühren nie eine Disk. Der Hostname bleibt der echte, weil die Module daran die sops-Dateien festmachen; ohne Netz taucht er nirgends auf.

### Ergebnis 2026-11-02

| | grammi | zummi |
| --- | --- | --- |
| Build (aus dem Cache) | 17–24 s | 14–20 s |
| VM läuft | 12 s | 13 s |
| Backup geholt | 2 s (65,7 MiB) | 2 s (5,2 MiB) |
| Secrets entschlüsselt | 22 s (29/29) | 19 s (13/13) |
| Daten am Platz | 29 s | 48 s |
| **RTO: Dienste antworten** | **38 s** | **48 s** |
| Anzahlen wiederhergestellt / live | NetBird-Peers 15/15, User 6/6; mealie-User 3/3; Grafana-User 3/3; Grist-Dokumente 6/6 | User 4/4, OIDC-Clients 13/13, ACME-Dateien 3/3 |

Nicht gemessen: eine Ersatzmaschine mieten, NixOS darauf installieren, DNS umstellen. Die RTO oben ist der Teil danach.

### Ergebnis sunni 2026-12-05

Erster Lauf für sunni (Stalwart, #853), Snapshot aus dem ersten Backup: Build 13 s (beim allerersten Mal 207 s, nixos-26.11 war noch nicht im Cache), VM oben 8 s, Backup geholt 2 s (2,9 MiB), Secrets 19 s (19/19), Benutzer 31 s, Daten 33 s, **RTO 33 s**: Stalwart meldet `/healthz/ready`. Anzahlen wiederhergestellt / live: Domains 4/4, Konten 4/4, ACME-Dateien 2/2.

### Was der Test gefunden hat

1. **Im zummi-Backup war keine pocket-id-Datenbank** – in keinem der 22 Snapshots vom 2026-08-10 bis 2026-11-02. Das nicht verankerte Exclude `"*.db"` traf auch die `.backup`-Kopie. Am selben Tag behoben (auf das Datenverzeichnis verankert).
2. **grist braucht pocket-id zum Start** (OIDC-Discovery bei `auth.homelab.example`): Sind grammi und zummi beide weg, kommt zummi zuerst zurück.
3. **netbird-server brauchte `pkgs.netbird.io` zum Start** – er fragte jedes Mal nach der aktuellen GeoLite-Datei, obwohl die Dateien im Backup sind. Seit 2026-11-22 (#82) startet er mit den Dateien auf der Disk (`disableGeoliteUpdate` in `hosts/grammi/netbird.nix`), und der Test führt ihn nicht mehr als blockiert: Antwortet der Server ohne Netz nicht, scheitert der Lauf. Nachgewiesen am 2026-11-22: netbird-server antwortete in der VM ohne Netz 50 s nach T0, Peers und Nutzer vollständig. Ob upstream neuere Dateien hat, prüft ein täglicher Job (`hosts/grammi/netbird-geolite.nix`, Alarme `NetbirdGeolite*`); seit #1401 frischt grammi sie wöchentlich selbst auf (`netbird-geolite-refresh.timer`, sonntags 00:30, Neustart von netbird-server nur, wenn upstream neuer ist); `just netbird-geolite-refresh` tut es sofort.
4. **Nur numerische Besitzer:** restic hält UIDs, keine Namen, und `/var/lib/nixos` (die UID-Zuordnung) war in keinem Backup; ein neu installierter Host vergab UIDs neu, und der Test chownte die Dateien jedes Dienstes nach Namen. Seit 2026-11 (#81) sichern grammi, zummi und ursalia `/var/lib/nixos`. Es **vor der ersten Aktivierung des Hosts** zurückspielen: NixOS liest `uid-map`/`gid-map` nur, wenn es einen Benutzer anlegt; einer, der schon in `/etc/passwd` steht, behält seine Nummer. Die VM des Tests ist schon gebootet, deshalb entfernt sie die abweichend nummerierten Benutzer, lässt die Aktivierung sie aus den zurückgespielten Zuordnungen neu anlegen und prüft danach jede Nummer. Die zurückgespielten Dateien werden nicht mehr gechownt; nur was der erste Boot der VM unter ihren eigenen Nummern angelegt hat, geht an die neuen über – das gibt es bei einer echten Neuinstallation nicht.
5. **Wohin die pocket-id-Datenbank gehört** (`data/` im Arbeitsverzeichnis), steht in keinem Backup; die Kopie behält nur ihren Dateinamen.
6. **Ein Benutzer, den nur die VM hat, belegte eine Nummer aus der Zuordnung** (sunni, 2026-12-05): Die VM holt ihre Adresse per DHCP, ihr erster Boot legte deshalb `dhcpcd` an, den der Host nie hatte, auf UID 994 – die Nummer von node-exporter in der zurückgespielten Zuordnung. Der Lauf scheiterte mit „still numbered unlike sunni“. Seitdem werden auch Benutzer und Gruppen neu angelegt, die es nur in der VM gibt und die auf einer Nummer sitzen, die die Zuordnung einem anderen Namen gibt. Eine echte Neuinstallation spielt `/var/lib/nixos` vor der ersten Aktivierung zurück und kennt das nicht.

Weiter mit: [Deployment & Betrieb](#deployment--betrieb).

## Eine App gegen OIDC-Provider, Proxies und Datenbanken testen

Der Teststand ([admin/nixos-testbed](https://github.com/tioan/nixos-testbed), #1552) führt den End-to-End-Test einer App als NixOS-VM-Tests aus: zwei OIDC-Provider (Pocket ID, Keycloak), zwei Reverse Proxies (nginx, Traefik) mit TLS aus einer Test-CA, zwei Datenbankserver (PostgreSQL, MariaDB), Mailpit und ein Headless-Browser in Chromium, Firefox und WebKit. Ein Test nennt, was die App braucht; es gibt einen VM-Test pro Kombination `<idp>-<proxy>[-<db>]`. Offline, gepinnt, ohne Geheimnisse, auf dem Builder bleiben nur Store-Pfade.

Im Lab läuft er über einen Wrapper, [`tests/testbed/`](https://github.com/admin/nixlab/blob/main/tests/testbed/default.nix), mit den eigenen Teilen des Labs statt der Vorgaben des Teststands:

| Teil | In den Tests des Labs |
|---|---|
| Pocket ID | das Paket von zummi (sein Pin `nixpkgs-pocketid`) |
| nginx | [`modules/web-baseline.nix`](modules/web-baseline.nix): Sicherheits-Header, Default-Server |
| Traefik | dieselben Sicherheits-Header (`lab.web.securityHeaders`), wie grammi sie sendet |
| PostgreSQL | die Major-Version von grammi |
| Keycloak, MariaDB, Mailpit, Browser | die des Teststands, aus unserem nixpkgs |

### Ausführen

```bash
just testbed selftest
```

```bash
just testbed selftest keycloak-traefik-postgresql
```

Ohne Kombination: alle der App (der Selbsttest hat acht). Gebaut auf tummi als unprivilegierter Benutzer `agent-test`, ein Paar Kombinationen in etwa 4½ Minuten, 8–9 GiB VM-Speicher pro Kombination. Jeder Ausgabepfad enthält eine `report.md`: nixpkgs-Revision, Revision der App, Versionen von Provider, Proxy, Datenbank, Mailpit und Browsern, bestanden/fehlgeschlagen pro Schritt. Sie kommt als „Tested against …“ in einen Upstream-PR.

Die Standard-Kombination jeder App (`pocket-id-nginx` mit der ersten Datenbank) steht auch in `checks.x86_64-linux`, damit `just test-vm`, das `xcheck` des Gates und der nächtliche Prebuild sie ausführen; die volle Matrix liegt in `legacyPackages.x86_64-linux.testbed.<app>` und gehört nie zu `checks`.

Über das Agent-Gate (Kiro): `testbed <name> <app> [combo …]`, ausgewertet auf gusto, gebaut auf tummi wie bei `xcheck` ([gusto](#gusto--die-admin-workstation)).

### Eine App anschließen

Eine neue Datei unter `tests/testbed/` (oder neben dem Paket der App) ruft `mkTest` des Wrappers auf, und `flake.nix` nimmt sie in `legacyPackages.x86_64-linux.testbed` auf und ihre Standard-Kombination in `checks`:

```nix
# tests/testbed/opentodo.nix
{ testbed, pkgs }:
testbed.mkTest {
  app = {
    name = "opentodo";
    package = pkgs.opentodo;
    command = "${pkgs.opentodo}/bin/opentodo";
    environment = ctx: {
      OIDC_ISSUER = ctx.oidc.issuer;
      OIDC_CLIENT_ID = ctx.oidc.clientId;
      OIDC_CLIENT_SECRET = ctx.oidc.clientSecret;
    };
  };
  needs = [ "mailpit" ];
  script = ''
    with tb.step("alice logs in"):
        tb.expect_status(tb.login("alice"), 200)
    with tb.step("carol is refused"):
        tb.expect_status(tb.login("carol"), 401)
  '';
}
```

Die App kommt als `module` (ein NixOS-Modul, das `config.testbed.app.context` liest), `package` (ein Paket und eine Befehlszeile, gestartet von einer generischen Unit) oder `image` (ein OCI-Image-Archiv, `dockerTools.pullImage` per Digest). Um eine Änderung zu testen, bevor Upstream sie mergt, baut man die Form `package` aus dem Upstream-Quelltext an einem gepinnten Commit mit den Patch-Dateien. Die Argumente, die Fixtures (Benutzer alice, bob, carol, dave, erin; Clients `<app>-confidential` und `<app>-public`) und der Skript-Helfer (`tb.login`, `tb.logout`, `tb.login_url`, `tb.expect_claim`, `tb.mail_last`) stehen in der [README](https://github.com/tioan/nixos-testbed#readme) des Teststands.

### Im echten Browser ausprobieren

```bash
run="${XDG_CACHE_HOME:-$HOME/.cache}/nixos-testbed/$(date +%s)"; mkdir -p "$run" && cd "$run" && nix run ~/Projects/homelab/nixlab#legacyPackages.x86_64-linux.testbed.selftest.keycloak-nginx-postgresql.driverInteractive; cd - && rm -rf "$run"
```

Auf einer x86_64-linux-Maschine mit KVM. Im Driver: `start_all()`, dann `proxy.forward_port(8443, 443)`; auf der Maschine mit dem Browser `idp.testbed.test` und `app.testbed.test` auf die Adresse dieses Ports zeigen lassen und `ca.crt` aus `nix build --print-out-paths ~/Projects/homelab/nixlab#legacyPackages.x86_64-linux.testbed.ca` auf derselben Maschine vertrauen (die CA entsteht beim Bauen, es ist also die im Store dieser Maschine).

### Den Teststand selbst ändern

Der Input ist per Tag gepinnt: `just bump testbed <tag>`, mit signiertem Commit. Gegen einen Checkout: `--override-input testbed path:../nixos-testbed`. Änderungen am Teststand gehen nach admin/nixos-testbed (öffentlich: neutrale Texte, siehe dort `AGENTS.md`).

## Deployment & Betrieb

Die Pull-Hosts (zummi, aldrin, grammi, ursalia, tummi) halten `/etc/nixos` als Checkout des privaten GitHub-Repos und bauen sich selbst. cuckoosegg und remote-collector werden gepusht, zorlock und gusto werden auf dem Mac selbst per `darwin-rebuild` umgestellt ([macOS-Hosts](#macos-hosts)).

| Host | Manueller Deploy | Automatisch |
| --- | --- | --- |
| zummi, aldrin, grammi, ursalia, tummi | `just ship <host> "<Nachricht>"` = commit, push, `git pull` + `nixos-rebuild switch` auf dem Host | nächtliches Auto-Upgrade, Reboot-Fenster 04:00–06:00 |
| cuckoosegg, remote-collector | `just deploy-push <host>` (aus einem committeten Stand, gebaut auf ursalia, kopiert zum Ziel) | ursalia pusht täglich, cuckoosegg um 06:30, remote-collector um 07:00 |
| zorlock | `just mac-switch zorlock` (= `deploy-zorlock`: `git pull` + `darwin-rebuild switch` mit sudo, mit Zusammenfassung) | keins |
| gusto | `just mac-switch` auf gusto, aus der Arbeitskopie | keins – `just mac-upgrade` für die Homebrew-Pins |

### Nächtliches Upgrade

Seit 2026-10-31 aktualisiert nur noch ursalia die Inputs: `git-deploy-prebuild` (`services.gitDeploy.prebuild` aus [git-deploy](https://github.com/tioan/nixos-git-deploy/blob/v0.3.0/modules/prebuild.nix); sein Upload in `modules/nix-cache-lab.nix`, mit dem Input [s3-binary-cache](https://github.com/tioan/nixos-s3-binary-cache)) zieht um 01:30 (nach den Backups von ursalia) `main`, aktualisiert `nixpkgs` und `nixpkgs-unstable`, baut jeden Host (eine Auswertung, ein Build für alle), führt alle Flake-Checks aus (höchstens 4 Builds gleichzeitig, damit die VM-Tests weder swappen noch ihre Zeit überschreiten; ein fehlgeschlagener Check wird einmal allein wiederholt, nixlab#326), lädt alles, was nicht auf cache.nixos.org liegt, signiert in den Nix-Cache (Bucket `nix-cache` in Garage auf aldrin) und pusht erst dann die neue `flake.lock` mit seinem Deploy-Key, in einem Commit mit eigenem Signaturschlüssel. Zwischen Bau und Upload zieht es außerdem `nixpkgs-darwin`, `nix-darwin` und `home-manager` als optionale Gruppe nach und baut die Macs auf zorlock; scheitert das, bleiben nur diese drei stehen ([Inputs](#inputs-und-ihre-pins), nixlab#837). `sops-nix` wird von Hand mit gelesenem Diff angehoben: sein Aktivierungscode läuft als root mit allen Secrets. Baut ein Host nicht, bleibt das Lock für alle liegen. Scheitert der Push nach dem Lock-Commit, setzt der Lauf den Checkout auf den geprüften Commit zurück, auf dem er gebaut hat, damit der nächste Pull dort weiter per Fast-Forward geht (nixlab#762). Das nächtliche Upgrade aus dem Input [git-deploy](https://github.com/tioan/nixos-git-deploy) setzt auf jedem Host ab 04:00 die `flake.lock` auf HEAD zurück, zieht `main` per Fast-Forward, wenn dessen Spitze signiert ist (siehe unten), baut und schaltet um – mit dem Cache als zweitem Substituter nach cache.nixos.org, sodass auch kleine Hosts wie zummi nichts mehr selbst bauen. Seit 2026-11-18 gilt das auch für die hunderten kleinen Konfigurations-Derivate (Units, `etc`-Dateien), die nixpkgs mit `allowSubstitutes = false` markiert: `always-allow-substitutes` lässt Nix auch sie aus dem Cache holen (nixlab#326). Vor dem Rebuild prüft das Upgrade, ob aldrins S3 antwortet; wenn nicht, läuft es diesmal ohne den Lab-Cache, statt auf dessen Abfragen zu warten (nixlab#460). Ein abgebrochener Lauf hinterlässt keine geänderte `flake.lock` mehr (Reset am Start und in `ExecStopPost`, `just sync` verwirft sie ebenfalls). Der GitHub-Host-Key ist gepinnt, weil niemand zusieht. Ein Konfigurationsfehler, der erst beim Kaltstart auffällt, legt den Host also um 04:00 lahm – bei den VMs gibt es dafür die Konsole des Anbieters. Der Lauf eines Hosts beginnt jede Nacht zur selben Minute zwischen 04:00 und 04:45 (eine pro Host feste Verzögerung); mit einer jedes Mal neu gewürfelten Verzögerung hat ein Deploy um 04:09 das Upgrade einmal mitten im eigenen Switch gestartet, und der Deploy endete mit Status 4 (nixlab#1215). Seit git-deploy v0.3.3 wartet das Upgrade auf einen bereits laufenden Switch, und `just sync`/`rebuild`/`deploy`/`check` verweigern, solange `nixos-upgrade` läuft.

Hält `just try` einen Host auf einem Themen-Branch, überspringt das Upgrade ihn, bis der Branch gemergt ist ([Branch vor dem Merge testen](#branch-vor-dem-merge-auf-einem-host-testen)).

### Planmäßiger Neustart

`nixos-upgrade` startet von sich aus nur neu, wenn sich Kernel, initrd oder Kernelmodule geändert haben; alles andere wird live umgeschaltet, und ein Konfigurationsfehler, den erst ein Kaltstart zeigt, kann wochenlang liegen bleiben (#708). Deshalb startet jeder Host zusätzlich einmal pro Woche an seinem Tag neu, wenn der letzte Boot mindestens zwei Tage alt ist: Mo tummi, Di aldrin und cuckoosegg, Mi zummi und remote-collector, Do grammi, Fr ursalia, So sunni (`profiles/planned-reboot.nix`). Zwei Tage und nicht mehr: Ein jüngerer Boot überspringt eine ganze Woche, die längste Lücke bleibt so knapp unter neun Tagen und unter den zehn von `RebootOverdue`. Die Unit, die den Host gerade umgeschaltet hat, fragt `planned-reboot-due`: `nixos-upgrade` zwischen 04:00 und 06:00, ursalias Push auf cuckoosegg und remote-collector zwischen 06:00 und 09:00. Nach einem gescheiterten oder gehaltenen Upgrade gibt es keinen Neustart. Wie bei einem neuen Kernel gibt es keinen automatischen Rückweg auf die vorige Generation, und die Alerts sind bis 06:00 stumm.

zorlock startet samstags um 04:30 nach derselben Regel neu (`hosts/zorlock/reboot.nix`), mit einem Authenticated Restart, damit FileVault ihn nicht aufhält. Das Kennwort dafür ist ein sops-Secret von zorlock (`just zorlock-authrestart-password`): Wer dort root ist, kann es lesen. `just reboot-zorlock` macht dasselbe von Hand, aus dem Heimnetz.

### Signiertes main

Jedes Ziehen von `/etc/nixos` – das nächtliche Upgrade, ursalias Prebuild, `just sync`/`deploy`/`check` – läuft über `auto-upgrade-git-pull` (Input `git-deploy`, [`pkgs/auto-upgrade-git-pull.nix`](https://github.com/tioan/nixos-git-deploy/blob/v0.1.0/pkgs/auto-upgrade-git-pull.nix)): Es holt, prüft die SSH-Signatur der Spitze von `main` gegen `/etc/auto-upgrade-git/allowed-signers` aus dem laufenden System und spult nur auf genau diesen geprüften Commit vor. Wer signieren darf, steht in `git-signers.nix`:

- **trusted** – die Workstation-Schlüssel: der residente Schlüssel `admin-yubikey` auf der YubiKey, solange sie steckt, sonst „nixlab commit signing“ in 1Password über `op-ssh-sign` (beides über gustos `git-ssh-sign`; gusto signiert jeden Commit, auch `just merge`/`seal`/`bump`; `NIXLAB_SIGN_1PASSWORD=1` erzwingt 1Password). Ein mit einem davon signierter Commit bürgt für alles darunter.
- **lock-only** – ursalias Prebuild-Schlüssel. Gilt nur für einen Commit mit einem Vorgänger, der allein `flake.lock` ändert und auf einem angenommenen Commit sitzt; so kann er nichts anderes nach `main` tragen.

Alles andere – unsigniert, unbekannter Schlüssel, ein Lock-only-Commit, der mehr ändert – lässt den Lauf vor dem Bauen scheitern; der Host behält, was er hat, und `NixosUpgradeStale` meldet es nach einer Weile. Die Deploy-Keys aller Hosts außer ursalia, dessen Prebuild `flake.lock` pusht, sind read-only (`terraform/github/main.tf`, aus `lib/host-roles.json`), ein übernommener Host kann also auch nicht pushen.

GitHubs eigene Merge-Commits sind unsigniert. PRs werden deshalb mit `just merge <branch>` gemergt (signierter Merge-Commit, Push; GitHub markiert den PR als gemergt). Vor dem Push baut das Rezept die Checks `formatting`, `deadnix` und `docs-public-check` (die öffentliche Doku, anonymisiert und geprüft) auf dem Merge-Ergebnis; ist einer rot, wird nichts gepusht. Landet trotzdem ein unsignierter Commit an der Spitze, zeigt `just seal` die letzten Commits und setzt einen signierten leeren Commit darauf. Von Hand lässt sich ein Host immer aktualisieren: `ssh root@<host>`, dann `cd /etc/nixos && git pull --ff-only && nixos-rebuild switch --flake .#<host>`.

Weiter mit: [Monitoring](#monitoring).

## Monitoring

Alles landet auf grammi: **vmagent** auf jedem Host schickt Metriken, **Vector** journald- und nginx-Logs, beides über das Mesh an **vmauth** auf grammi (`:8437`, TLS 1.3), das sie an VictoriaMetrics und VictoriaLogs auf Loopback weitergibt. Jeder Absender meldet sich als er selbst an (ein Benutzer und Passwort pro Host, `just telemetry-credentials`), darf nur schreiben, und vmauth setzt seinen `host` auf alles, was er schreibt – ein übernommener Host kann weder die Daten der anderen lesen noch in ihrem Namen schreiben. ursalia ist beim `host` die Ausnahme, weil es für gruffi und die OpenWrt-Geräte schreibt; es und der Version-Check auf zorlock dürfen außerdem Sofortabfragen stellen (`hosts/grammi/telemetry-ingest.json`). Zeitreihen löschen geht nur mit einem Admin-Schlüssel aus sops. Grafana (`metrics`) und logchef (`logs`) liegen hinter dem Reverse Proxy mit SSO. Die Exporter je Host kommen aus `modules/metrics.nix`; was keinen eigenen Endpunkt hat, geht über den textfile-Collector von node_exporter (`/var/lib/prometheus-node-exporter-text-files`), geschrieben von kleinen Timern oder Diensten. Jeder davon läuft in einer Sandbox als eigener Nutzer und kann nur sein eigenes Unterverzeichnis `writers/<name>/` schreiben ([`nixos-textfile-metrics: modules/textfile-metrics.nix`](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/textfile-metrics.nix), #320); nur die Root-Jobs nixos-upgrade und die restic-Backups schreiben ins Hauptverzeichnis. Jeder Writer mit periodischem Timer steht außerdem mit seinem Intervall in `textfile-writers.prom` (`nixlab_textfile_writer_interval_seconds{dir}`, aus `OnUnitActiveSec` oder der Option `interval`); `TextfileWriterStale` vergleicht es mit den Dateizeiten, `interval = null` nimmt einen Writer heraus (#499). Die Hosts-Übersicht zeigt das Alter gegen das Alarm-Limit in der Tabelle „Textfile writer freshness“. Die Writer:

| Textfile-Metrik | Host | Quelle |
| --- | --- | --- |
| `fwupd_updates_*` | ursalia | `fwupdmgr get-updates` nach jedem Metadaten-Refresh |
| `smart_selftest_*` | ursalia | Selbsttest-Log jeder Disk aus `services.diskHealth.devices` (`smartctl -l selftest`), stündlich (`nixos-textfile-metrics: modules/disk-health.nix`) |
| `wifi_link_*` | tummi | `iw dev wlo1 link` (PHY-Modus, Breite, MCS, NSS), alle 30 s |
| `node_wifi_*`, `wifi_link_*` | zorlock | `system_profiler SPAirPortDataType -json` alle 60 s, dieselben Namen wie auf tummi (unter macOS ohne Empfangsrate, Retries und eigenen PHY-Modus für den Empfang; SSID/BSSID schwärzt macOS ohne Ortungsdienste auch für root, im Dashboard „n/a“), dazu `wifi_link_noise_dbm` |
| `unit_cgroup_*` | alle Linux-Hosts | CPU-Zeit und Speicher je systemd-Dienst aus seiner cgroup, alle 15 s (`unit-metrics` in `modules/metrics.nix`); zählt alle Prozesse der Unit, Container mit `--cgroups=split` eingeschlossen |
| `esphome_builder_data_bytes` | ursalia | Größe von `/var/lib/esphome-builder` (Toolchain-Cache), stündlich |
| `gruffi_power_watchdog_*` | ursalia | Ob gruffi antwortet, das WLAN der Leiste über BLE, die Entscheidung und ihre Bremsen, alle 30 s ([gruffi](#power-watchdog)); Dashboard „Homelab / gruffi power watchdog“ |
| `shelly_cert_push_*` | ursalia | Pro Gerät: Ablauf des ausgelieferten Zertifikats, letzte erfolgreiche Erneuerung, Ergebnis des letzten Laufs; vom Tool selbst bei jedem täglichen Lauf in `writers/shelly-cert-push/` geschrieben (gruppenbeschreibbar für den Dynamic User) |
| `grafana_public_dashboard_info` | grammi | öffentliche Dashboards aus der Grafana-API mit den genutzten Template-Variablen, alle 10 s; ohne ihre Links, die den Zugangs-Token tragen (#408) |
| `netbird_expected_peers` | grammi | `terraform/netbird/expected-peers.json`, beim Bauen ins System übernommen; Label `netbird_host` (der Host, um den es geht), denn `host` ist seit 2026-11-02 auf jeder Serie der sendende Host |
| `nixlab_desec_token_expiry_seconds` | grammi | `terraform/desec-tokens/acme-expiry.json`, beim Bauen ins System übernommen; Label `acme_host` (der Host, dem der ACME-Token gehört) |
| `shortener_*`, `healthlog_healthkit_*`, `nixlab_state_metrics_*` | aldrin, ursalia | App-Zustand aus nur lesenden Abfragen ([`nixos-textfile-metrics: modules/state-metrics.nix`](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/state-metrics.nix), #268), alle 5 min: Links von short.homelab.example nach Zustand und Chhotos Hit-Summe (SQLite), von HealthLog nur die Zeitstempel des HealthKit-Syncs (Postgres-Rolle mit spaltenweisen GRANTs, keine Werte); jeder Job meldet außerdem seinen letzten Erfolg und sein Intervall |
| `nixlab_remote_uplink_*` | gw-remote | Status-Datei von OpenVPN je Uplink: verbunden, seit wann, Bytes der laufenden Sitzung, alle 30 s ([Standort-Gateway](#überwachung)) |
| `nixlab_netbird_group_sync_*` | grammi | Gruppensync Pocket ID → NetBird (`hosts/grammi/netbird-group-sync.nix`, Modul aus dem Input netbird-extras): letzter fehlerfreier Lauf, Ablauf von Token und Key, Pocket-ID-Nutzer außerhalb von `people.tf` |
| `nixlab_netbird_geolite_*` | grammi | GeoLite-Dateien von netbird-server (`hosts/grammi/netbird-geolite.nix`, Modul aus dem Input netbird-server): Dateien auf der Disk, ihr Datum, das Datum bei upstream, ob upstream geantwortet hat |
| `stalwart_*`, `nixlab_stalwart_queue_*` | sunni | Stalwarts eigener Prometheus-Endpunkt (`/metrics/prometheus` am Management-Listener auf Loopback, Basic Auth mit einem auf dem Host erzeugten Passwort; Zähler erscheinen erst nach ihrem ersten Ereignis und haben keine Labels) und die Mail-Queue, jede Minute über die Management-API gezählt, weil die Community-Edition keine Queue-Gauge hat (`hosts/sunni/stalwart-metrics.nix`); Dashboard „Homelab / Stalwart“ (nixlab#853) |
| `nixlab_nixos_upgrade_last_success_timestamp_seconds` | Hosts mit nächtlichem Upgrade | Zeitpunkt des letzten erfolgreichen `nixos-upgrade` (Input `git-deploy`), für den Alarm NixosUpgradeStale |
| `nixlab_reboot_pending`, `nixlab_planned_reboot_info` | alle NixOS-Hosts (die Info-Reihe auch auf zorlock) | ob Kernel, initrd oder Module des Systemprofils von den gebooteten abweichen, und der geplante Neustart-Tag (`modules/planned-reboot.nix`), alle 15 min; Dashboard „Homelab / Reboots“ |
| `nixlab_optional_mount_mounted` | Hosts mit `services.optionalMounts` (aldrin) | 1 oder 0 je Dateisystem, ohne das der Host bootet, aus `mountpoint`, jede Minute (`modules/optional-mounts.nix`, #1327) |
| `kiro_credits_total`, `kiro_turns_total`, `kiro_turn_seconds_total`, `kiro_usage_exporter_*`, `kiro_credits_plan_limit`, `kiro_credits_period`, `kiro_period_start_timestamp_seconds`, `kiro_usage_sleeping_since_timestamp_seconds` | Arbeits-Mac (gepusht) | Kiro-Credits je Turn aus den Session-Dateien `~/.kiro/sessions/*/*/messages.jsonl`, als Zähler nach Herkunft (Dispatcher oder Chat), Client (App, CLI, headless), Agent, Modell, Projekt und Turn-Status; alle 5 Minuten über vmauth mit den eigenen Zugangsdaten des Senders, nur Zahlen, nie Nachrichteninhalt (`scripts/kiro-usage`, #1370); Dashboard „Homelab / Kiro usage“ |
| `claude_tokens_total`, `claude_cost_usd_total`, `claude_messages_total`, `claude_turns_total`, `claude_sessions_total`, `claude_tool_calls_total`, `claude_usage_parse_skipped_total`, `claude_usage_exporter_*`, `claude_usage_sleeping_since_timestamp_seconds`, `claude_rate_limit_*` | gusto und Arbeits-Mac (gepusht) | Claude-Code-Verbrauch aus den Transcripts in `~/.claude/projects` (Haupt- und Subagent-Transcripts), als Zähler nach Modell, Projekt, Herkunft (Haupt oder Subagent) und Entrypoint (Desktop-App, CLI); alle 5 Minuten über vmauth mit den eigenen Zugangsdaten des Senders. Nur Zahlen, nie Prompts, Antworten, Tool-Eingaben oder Dateiinhalte: nur Tool-Namen (MCP-Connector-IDs werden zu `connector` zusammengefasst), Projektnamen nur aus der Allowlist `CLAUDE_PROJECTS`. `claude_cost_usd_total` ist eine Schätzung zu API-Listenpreisen: Der Plan ist ein Abo ohne Überschreitung, also gibt es keinen Kosten-Alarm. Das Wochenlimit (`claude_rate_limit_used_ratio`, `…_resets_at_timestamp_seconds`, `…_observed_timestamp_seconds`) kommt vom Statuszeilen-Befehl der CLI oder von `/claude-usage` (der Code-Tab der Desktop-App führt keinen Statuszeilen-Befehl aus); es gilt für das ganze Konto, aber jeder der beiden Macs kann es senden, und die Beobachtungszeit altert, weil jeder Lauf die letzte Messung unverändert erneut pusht. `~/.claude` ist eine dokumentierte XDG-Ausnahme: Es ist der eigene Ort von Claude Code, und der Exporter liest es nur; sein eigener Zustand und sein Log liegen unter `$XDG_STATE_HOME/claude-usage` (`scripts/claude-usage`, #1565); Dashboard „Homelab / Agent usage“ |
| `claude_code_lines_of_code_total`, `claude_code_edit_decisions_total`, `claude_code_active_seconds_total`, `otelcol_process_uptime` | gusto (OTLP, gepusht) | was die Transcripts nicht verraten, aus den eigenen OpenTelemetry-Metriken von Claude Code (#1376): hinzugefügte und entfernte Zeilen (`type`), Annahme- und Ablehnungsentscheidungen der Edit-Tools (`tool_name`, `decision`, `source`, `language`) und aktive Zeit (`type` user oder cli), nach `model` und `session_id`. Claude Code sendet jede Minute kumulatives OTLP an einen lokalen OpenTelemetry Collector (`hosts/gusto/claude-otel.nix`, launchd-Agent `org.nix-community.home.otelcol-claude`), der nur diese drei Metriken und eine Allowlist von Attributen behält (nie `user.email` oder die Konto- und Organisations-IDs), sie in Prometheus-Namen umbenennt und mit einer persistenten Warteschlange in `$XDG_STATE_HOME/otelcol-claude/queue` an `/opentelemetry/v1/metrics` von vmauth pusht (Sender `gusto`, `otlp = true`), sodass Daten aus Offline-Zeiten später ankommen. Nur Metriken: Die Logs- und Traces-Exporter von Claude Code bleiben aus. `otelcol_process_uptime` ist das Lebenszeichen des Collectors (ClaudeOtelCollectorStale); Dashboard „Homelab / Agent usage“ |
| `kiro_dispatch_*` | Arbeits-Mac (gepusht) | Die eigenen Metriken von kiro-dispatch nach jedem Lauf (alle 15 Minuten): letzter Lauf (Zeit, Dauer, Ergebnis), Läufe je Ergebnis, Kiros Items in Arbeit (ohne Status `Waiting`, und wie viele deshalb nicht zählen), offene Kiro-PRs und das WIP-Limit, auf den Dispatcher wartende Items (Rework, neu) und ob das Limit Platz hat, Worker-Token und Login, Exit-Code und Timeout des letzten Worker-Laufs. Auch in `$XDG_STATE_HOME/kiro-dispatch/metrics.prom`; gepusht mit Code und Zugangsdaten des Usage-Exporters (`scripts/kiro-dispatch`, #1375) |

| `security_alerts_*` | Arbeits-Mac (gepusht) | Die eigenen Metriken des Security-Alerts-Scans nach jedem Lauf (Login und alle 6 Stunden, [#1512](https://github.com/admin/nixlab/issues/1512)): Zeit und Exit-Code des letzten Scans, gescannte Repos, Repos mit offenen Alerts, Repos mit unbekanntem Zustand; nur Zahlen, keine Repo-Namen. Gepusht über `scripts/kiro-usage/vmpush.py` mit den Einstellungen der Kiro-Exporter; Dashboard „Homelab / security-alerts“ |

Die Dashboards liegen als JSON in `hosts/grammi/dashboards/` und werden aus dem Repo provisioniert (Änderungen nur per Commit + Deploy von grammi). `topology.json` erzeugt `just topology`. „Export als Bild“ rendert der Grafana Image Renderer auf grammi (Headless-Chromium, nur Loopback `127.0.0.1:8082`); Teilen nach außen siehe [Zugriff](#grafana-öffentliche-dashboards-über-dash).

| Dashboard | Zeigt |
| --- | --- |
| Overview | Netz und Lab auf einer Seite: WAN-Verkehr von gruffi, Protokolle, Top-Geräte, Remote-AS, Dienste und Länder aus den Flows, Auslastung des Home-Uplinks gegen `uplinks.*.bandwidth` in `inventory.json`, Exit-Nodes, Remote-Uplinks, aktive Alarme und ihr Verlauf. Flow-Panels enden 2 Minuten vor jetzt, weil Flows erst an ihrem Ende eintreffen. Der Aufbau folgt der Oberfläche von [Heimnull](https://heimnull.com/), übernommen ist nur das Layout; die Bewertung des Produkts steht in nixlab#259. Nicht zum Teilen |
| Hosts Overview | Scrape-Ziele, CPU/RAM/Platte/Netz je Host, fehlgeschlagene Units, Zertifikate und ihre CAA-Prüfung, Backups (btrbk, restic, Laufdauer je Phase), ausstehende Firmware, WLAN-Band/-Signal |
| Reboots | Tage seit dem letzten Boot, ausstehende Neustarts und geplanter Neustart-Tag je Host mit geplantem Neustart |
| Kiro usage | Kiro-Credits des Arbeits-Macs: dieser Abrechnungszeitraum (`kiro_credits_period`, ab dem 1. des Monats) gegen das Plan-Limit und die geschätzten Zusatzkosten, je Tag nach Modell, Herkunft (Dispatcher oder Chat), Client, Projekt und Turn-Status, Turns je Tag nach Agent, Alter des letzten Push |
| Agent usage | Kiro und Claude Code nebeneinander (#1565): Kiro-Credits je Tag und dieser Zeitraum als Anteil am Plan, Claude-Tokens je Tag (nach Typ, Modell, Projekt, Entrypoint) und das verbrauchte Wochenlimit mit Reset-Zeit und Alter der Messung; geschätzte USD je Tag für beide (Listenpreis-Äquivalente: Kiros Credits zum Überschreitungspreis, Claudes API-Listenpreis-Schätzung), Anteil der Subagent-Tokens, Anteil der Cache-Reads, häufigste Tool-Aufrufe, Alter des letzten Push jedes Exporters; aus den OpenTelemetry-Metriken von Claude Code auf gusto (#1376) Codezeilen je Tag, Edit-Entscheidungen und aktive Zeit je Tag |
| kiro-dispatch | Der Dispatcher auf dem Arbeits-Mac: Alter und Ergebnis des letzten Laufs, Läufe je Stunde nach Ergebnis, WIP gegen das Limit, wartende Items (Rework, neu), Token und Login, Exit-Code des Workers, Laufzeiten |
| security-alerts | Der Security-Alerts-Scan auf dem Arbeits-Mac: Alter und Exit-Code des letzten Scans, Repos mit offenen Alerts, Repos mit unbekanntem Zustand, Verlauf |
| Topology | Hosts, Exporter und Datenflüsse als Graphviz-Diagramm |
| NetBird | Erreichbarkeit der Control Plane je Host; Peers je Host als Soll (Tofu) / known (Network Map) / connected P2P / connected Relay, dazu Abweichungen; Verlauf der Verbindungen, P2P-Latenz, Sync- und Aufbauzeiten; netbird-server (Signal, Relay, gRPC, API); Durchsatz und Volumen der Exit-Nodes aldrin/zummi je IP-Familie ([Exit-Nodes](#monitoring-1)) |
| Wi-Fi | Band von ursalia und zorlock (2,4 / 5 / 6 GHz) über die Zeit, Kanal, Signal, PHY-Modus, Linkrate, Verkehr, MCS, Retries, Verbindungsdauer |
| Disk Health | SMART der Laufwerke in `services.diskHealth.devices` (ursalia, tummi): Status, kritische Warnungen, Verschleiß, Reserve, Temperatur, geschriebene Daten, ATA-Fehlerzähler, Ergebnis und Alter der letzten Selbsttests |
| Fiber modem | Modem auf gruffis `lan2`: optische Rx-/Tx-Leistung mit den Grenzen der Klasse B+, BiP/CRC-Fehler, Hardware-Status, Verkehr an der Link-Buchse; dazu gruffis Last, Speicher, Conntrack und `lan2` |
| Bambuddy | 3D-Drucker hinter Bambuddy: Verbindung, Status, Druckfortschritt, Schichten, Restzeit, Warteschlange, Düsen-, Bett- und Bauraumtemperatur gegen die Sollwerte, Druck- und Filamentsummen |
| gruffi Wi-Fi | gruffis APs: Stationen pro SSID und Band, Signal pro Client (mit MAC, nicht zum Teilen), Verkehr und Wiederholungen, PCI-Geräte |
| gruffi Wi-Fi radio | gruffis Radios nach mt7996app: Kanal, Noise und Belegung pro Radio, Stationen je SSID, Verkehr und Stationen mit Rate, MCS und Airtime (mit MAC, nicht zum Teilen), Nachbarnetze, mt76-Sendezähler |
| gruffi cooling | gruffis Temperaturen (CPU, WLAN-Sensoren), Drehzahl und PWM des Lüfters |
| gruffi DHCP | gruffis aktuelle DHCPv4-Leases mit ihrem Inventarnamen, die nicht im Inventar stehen (getrennt nach Geräten mit weltweit eindeutiger MAC und privaten, lokal vergebenen Adressen, nixlab#201), Leases und Pool-Auslastung je Netz, die DNS-Gruppen (nixlab#105) mit ihren Geräten (mit MAC und Hostname des Clients, nicht zum Teilen) |
| Matter & Thread | Matter-Geräte, die HA nicht erreicht (`sensor.matter_gerate_nicht_erreichbar`), von gruffi abgewiesene Matter-Reports je Regel, Zustand des HA-Scrapes |
| Zigbee | Zigbee2MQTT-Geräte, die HA nicht erreicht (`sensor.zigbee_gerate_nicht_erreichbar`), gegen alle Geräte (`sensor.zigbee_gerate_gesamt`) und die Schwelle von `ZigbeeDevicesUnavailable` (30 % aller, mindestens 3), Zustand des HA-Scrapes |
| Power meter | Der Netzzähler über den Tibber Pulse (nixlab#1460): Wirkleistung, kWh und Kosten je Tag und je 30 Tage, Strom, Leistung, Spannung und Frequenz je Phase mit ihren Bändern, Zustand des Pulse (Erreichbarkeit, Alter der Daten, Batterie, Temperatur, Laufzeit, WLAN und Funkstrecke, ungültige Messwerte), Preis sowie Kosten heute, diesen Monat und Prognose |
| Home network flows | Wer in den Heimnetzen mit wem redet: Verkehr je Gerät, Top-Geräte und -Ziele nach AS, Zustand von goflow2. Jeder Gerätename öffnet „Flow device“ mit Zielen, Ports und den letzten Datensätzen; dort listet ein Dropdown alle Geräte aus dem gewählten Zeitraum. Nicht zum Teilen |
| Paperless | Zustand (Celery, Redis, DB, Index, Classifier), Dokumente, Inbox, fehlgeschlagene Tasks, Speicher, Log-Warnungen |
| paperless-gpt | OCR- und Vorschlags-Rückstau, OCR-Zeit je Seite, LLM-Anfragen, -Dauern, -Tokens, -Fehler; GPU und Speicher von zorlock |
| ESPHome builds | Build-Server auf ursalia: Zustand, ESPHome-Version, Builds und Erfolgsquote, Dauer je Build und Gerät, CPU und Speicher neben Paperless, Größe des Toolchain-Caches, Warnungen. Builds und Dauern kommen per LogsQL aus den Log-Zeilen „Starting job …“ / „Job … completed/failed“, device-builder hat keinen Metrik-Endpunkt |
| Shared dashboards | Alle öffentlichen Dashboards mit dem Link für Gäste (live aus der Grafana-API), ob sie pausiert sind und welche Variablen sie nutzen (deren Panels bleiben für Gäste leer); jedes Dashboard verlinkt oben rechts hierher |
| Web & Security | Anfragen an nginx und Traefik, Statuscodes, Dauern; CrowdSec-Bans, -Alerts, Parser-Treffer; Zeile „Threat feeds (Q-Feeds)“: Einträge, Alter und Lizenz der Q-Feeds-Listen (#1455) |
| short.homelab.example | Kurzlinks nach Zustand, Code-Aufrufe nach Status (Weiterleitung oder unbekannter Code), OpenInvento-Scans über `/I/`, Anfragen nach Route, Antwortzeit, die externe Prüfung von zummi aus; Verkehr aus dem eigenen Log des vhosts `shortener.no-crowdsec.log` (nginxlog-Namespace `shortener`) |
| Public endpoints | Jeder öffentliche Endpunkt aus `inventory.json`, über IPv4 und IPv6 getrennt, von einem anderen Anbieter aus geprüft (zummi für aldrin, grammi für zummi): jetzt und Verlauf, Antwortzeit, letzter HTTP-Status, Restlaufzeit des ausgelieferten Zertifikats ([`modules/public-probes.nix`](modules/public-probes.nix), #169). Die Mail-Listener auf sunni (SMTP 25 mit STARTTLS, Submissions 465, IMAPS 993) werden genauso geprüft, nur Banner und Zertifikat: keine Mail, kein Login (#882); SMTP 25 kommt von grammi, weil IONOS ausgehenden Port 25 standardmäßig sperrt, die beiden anderen von zummi; ihre Zeile steht auf *Homelab / Stalwart* |
| Garage (S3 storage) | Garage auf aldrin: Cluster-Zustand, Platte, S3-Anfragen/-Fehler/-Dauer, Resync- und GC-Warteschlangen |
| VictoriaMetrics & VictoriaLogs | Ingest-Rate, Plattenbelegung, Abfragedauer, aktive Serien |
| zorlock (Mac mini) | mactop: Thermal State, CPU/GPU, Leistung, DRAM-Bandbreite, Temperaturen, Speicher, Lüfter (keine GPU-Frequenz: mactop meldet auf dem M6 0); Ollama-Anfragen, -Geschwindigkeit, Ladezeiten der Modelle |

**Soll gegen known (NetBird):** „expected“ berechnet OpenTofu aus den Policies mit der Gruppenmitgliedschaft beim letzten `just netbird-apply` (Beispiel: aldrin 6, grammi 8, cuckoosegg 4). „known“ ist, was der Management-Server tatsächlich verteilt. Ein später hinzukommendes Gerät erhöht known sofort, das Soll erst nach dem nächsten Apply + Deploy von grammi – gewollt, damit ein neuer Peer auffällt. Das Modell ignoriert Posture Checks; siehe Kopf von `expected-peers.tf`.

**Log-Level:** Vector macht aus journalds `PRIORITY` das Feld `level`. Python-Dienste schreiben ihr Log nach stderr, journald stuft dann jede Zeile als Fehler ein. Zeilen im Format `<Datum> <Zeit> INFO|WARNING|ERROR …` bekommen deshalb das Level aus dem Text, ohne Farbcodes (`modules/log-shipping.nix`).

**Grafana-Falle:** State-Timelines mit `mergeValues` und Farbmodus „thresholds“ machen aus Zahlen Schwellwert-Stufen („1+“, „< 1“), bevor die Wert-Zuordnungen greifen. Farbmodus „fixed“ verwenden und Text und Farbe in die Zuordnungen legen.

### Metriknamen und der Lint-Check

Zwei Flake-Checks halten die Metriknamen ehrlich, ohne einen einzigen Writer zu starten: `metrics-lint` fragt promtool, ob die Namen den Namensregeln von Prometheus folgen, `metrics-names` fragt, ob jeder Name, den ein Alert oder ein Dashboard benutzt, irgendwo erzeugt wird. Beide lesen `tests/metrics/` und laufen auf x86_64-linux und aarch64-darwin (#787).

#### Was geprüft wird

`tests/metrics/fixtures/<slug>.prom` ist ein Muster dessen, was ein Writer ausgibt, so wie er deployt ist, mit Präfix. Die erste Zeile nennt den Writer, `# source: <Repo-Pfad>[, <Repo-Pfad>]`; der Check schlägt fehl, wenn der Pfad nicht existiert, damit ein verschobener Writer keine verwaiste Fixture zurücklässt.

- `metrics-lint` lässt `promtool check metrics` über jede Fixture laufen. Eine Beanstandung ohne Eintrag in `lintExceptions` schlägt fehl, ebenso ein Eintrag, den promtool nicht mehr meldet.
- `metrics-names` sammelt jeden Namen mit eigenem Präfix aus `hosts/grammi/alerting/*.nix` (Kommentarzeilen abgezogen) und `hosts/grammi/dashboards/*.json`. Ein Name, der auf `_` endet, ist ein Präfix-Bruchstück und wird übersprungen. `_bucket`, `_sum` und `_count` gelten, wenn der Basisname erzeugt wird. Jeder andere Name muss von einer Fixture, einem `record =`- oder `metric =`-Literal in den Alerting-Dateien, von `inputMetrics` oder `externalNames` erzeugt werden. Der Fehler nennt Datei und Metrik.

Beide Checks zeigen nur, was die Fixtures behaupten. Eine Fixture, die nicht mehr zu ihrem Writer passt, fällt nicht auf: beides im selben Commit ändern.

#### Die Allowlist

`ownPrefixes` in `tests/metrics/exceptions.nix` listet die Präfixe, die dieses Repo besitzt (`nixlab_`, `gruffi_`, `wifi_`, `netbird_expected_`, `node_wifi_station_`, ...). Es ist absichtlich eine Allowlist: Namen von Upstream (`up`, `node_*`, `go_*`, `ALERTS*`) werden nie aus Versehen geprüft oder verlangt. Ein Präfix ist fein geschnitten, wo eine Familie die Wurzel mit einem Upstream-Exporter teilt. Eine Fixture-Familie außerhalb der Liste lässt `metrics-lint` fehlschlagen; ein Präfix, das kein erzeugter Name nutzt, lässt `metrics-names` fehlschlagen, die Liste kann also nicht veralten.

#### Ausnahmen-Datei und Spalten

`tests/metrics/exceptions.nix` ist die einzige von Hand gepflegte Liste. Jeder Eintrag hat einen `reason`; Einträge, die für eine Änderung stehen, haben auch `fixedBy`: `PR 2`, `PR 3`, `PR 4`, `unscheduled` oder `never`. Der PR, der einen Namen behebt, löscht seinen Eintrag.

| Abschnitt | Enthält | Spalten |
| --- | --- | --- |
| `lintExceptions` | Namen, die promtool heute beanstandet, nach Metrikname | `reason`, `fixedBy` |
| `documentedNames` | Namen, die promtool nicht beanstanden kann, die #787 aber nennt: Recording Rules, Zeitstempel mit `_seconds` | `reason`, `fixedBy` |
| `inputMetrics` | Metriken der Flake-Inputs, nach exaktem Namen | `tag`, `names` |
| `externalNames` | Namen mit eigenem Präfix, die ein Upstream-Exporter macht, etwa `shortener_http_response_*` von nginxlog | `reason` |
| `nameCheckExceptions` | Namen, die ein Alert oder Dashboard nutzt und die nichts ausgibt | `reason`, `fixedBy` |

Einträge in `documentedNames` müssen weiter in einer Fixture oder als `record =` vorkommen, Einträge in `nameCheckExceptions` weiter benutzt und weiter unerzeugt sein; sonst bittet der Check dich, sie zu entfernen.

#### Eine Writer-Fixture ergänzen

1. Den Writer lesen und `tests/metrics/fixtures/<slug>.prom` schreiben, mit der `# source:`-Zeile und genau den HELP-, TYPE- und Messwert-Zeilen, die der Code ausgibt. Wo der Code kein HELP ausgibt, hat die Fixture keins.
2. Den Namen so schreiben, wie er deployt ist. `metricPrefix = "nixlab_"` aus `modules/textfile-metrics-lab.nix` gehört in den Namen.
3. Das Präfix in `ownPrefixes` aufnehmen, wenn es neu ist.
4. Das Gate laufen lassen. Jede Beanstandung von promtool braucht einen Eintrag in `lintExceptions` mit `reason` und `fixedBy` oder eine Korrektur im Writer.

#### Eine Metrik eines Modul-Inputs umbenennen

Die Input-Repos haben eigene Checks. Hier führt `inputMetrics.<input>` ihre Namen, exakt und nicht als Präfixe, gelesen an dem Tag in `tag`. Ein Bump, der eine Metrik umbenennt, ändert die Liste deshalb im selben PR wie den Verbraucher. Ein Alert, der auf dem alten Namen stehen bleibt, lässt `metrics-names` fehlschlagen. `tag` hält fest, welche Version gelesen wurde; der Check vergleicht ihn nicht mit `flake.nix`, also beim Bump mit anpassen.

#### Was promtool nicht sieht

- Ein Unix-Zeitstempel mit `_seconds` im Namen sieht aus wie eine Dauer. Solche Namen kommen in `documentedNames`, zusammen mit dem PR, der sie umbenennt.
- Recording Rules sind keine Messwerte, keine Fixture enthält sie; der Namens-Check liest ihr `record =`-Literal.
- `hosts/grammi/alerting.nix` und zur Laufzeit zusammengesetzte Namen (`${issues.metricPrefix}`, Label-Werte) werden nicht gescannt. Der Umfang ist `alerting/*.nix` und die Dashboards.
- Die Werte in den Fixtures sind Platzhalter. Die Checks prüfen Namen, HELP und TYPE, nicht was ein Writer messen würde.

### Alerting

**vmalert** auf grammi wertet Regeln aus, eine Instanz gegen VictoriaMetrics, eine gegen VictoriaLogs. **Alertmanager** gruppiert, schaltet stumm und wiederholt. Jede Gruppe wird ein **GitHub-Issue** in `admin/nixlab` (siehe unten). Gruppen mit `severity="critical"` gehen zusätzlich an **Home Assistant**, das daraus eine Push-Meldung aufs iPhone und eine Benachrichtigung in der HA-Weboberfläche macht. Beide verschwinden wieder, sobald der Alarm behoben ist. Dieselben Gruppen gehen zusätzlich an die [Bark-App](#bark), die sie als Verlauf behält. Alles lauscht nur auf `127.0.0.1`. Wege hinaus sind der Issue-Empfänger (zu `api.github.com`), bark-server (zu Apples Push-Dienst) und der Webhook zu HA über das Mesh (Policy `alerting-home-assistant`, nur grammi → HA:8123). Alertmanagers Weboberfläche (Alarme, Silences) liegt unter `alertmanager.homelab.example` bzw. `alerts.homelab.example` hinter dem Reverse Proxy mit SSO, nur für `homelab_admins`. Code: `hosts/grammi/alerting.nix`, die Regeln in `hosts/grammi/alerting/`. remote-collector hat ein eigenes, siehe [unten](#remote-collector-eigenes-alerting).

| Alarm | Grundlage | Auslöser |
| --- | --- | --- |
| UnitFailed | Journal: systemds „unit failed“ (`MESSAGE_ID d9b373ed…`) je Host und Unit in 30 min (Fehlschläge im Ruhefenster: 3 h), dazu `node_systemd_unit_state{state="failed"}` seit 10 min | ein Fehlschlag reicht, die Meldung nennt die Anzahl |
| MacosUpdatePending, MacosUpdateCheckStale | `macos_updates_pending`, `macos_updates_last_check_timestamp_seconds` | macOS-Update seit über einer Woche offen, täglicher Check seit 3 Tagen ohne Erfolg (zorlock); installiert wird von Hand |
| NixosUpgradeStale | `nixlab_nixos_upgrade_last_success_timestamp_seconds` | kein Erfolg seit 26 h, außer bei Deploy-Hold |
| RebootPending | `nixlab_reboot_pending` | 26 h lang ausstehend, außer unter einem Deploy-Halt |
| RebootOverdue | `node_boot_time_seconds` | 10 Tage kein Neustart, außer unter einem Deploy-Halt |
| BackupRunFailed, BackupNotVerified, BackupMetricMissing | `nixlab_backup_last_run_failed`, `nixlab_backup_verified_timestamp_seconds` | letzter Lauf nicht bestätigt, letzter bestätigter Lauf älter als 26 h (0 = noch nie), Metrik verschwunden |
| BackupRunSlow | `nixlab_backup_last_run_duration_seconds{phase="backup"}` | `restic backup` des letzten Laufs mehr als doppelt so lang wie der 7-Tage-Median und über 15 Minuten |
| BackupBucketNoNewObject, HealthlogOffhostIncomplete | `nixlab_s3_last_new_object_timestamp_seconds`, `nixlab_s3_new_objects_24h` | Sicht von aldrin: seit 26 h nichts Neues im Bucket; HealthLog weniger als 3 Objekte in 24 h |
| StateMetricsStale, HealthLogSyncStale | `nixlab_state_metrics_last_success_timestamp_seconds`, `healthlog_healthkit_last_sync_timestamp_seconds` | ein State-Metrics-Job seit drei Intervallen ohne Erfolg (Schemaänderung, verlorener GRANT); seit 48 h kein HealthKit-Sync |
| ResticBackupStale, ResticCheckFailed | `restic_backup_timestamp`, `restic_check_success` | neuester Snapshot älter als 26 h, Check fehlgeschlagen |
| BtrbkSnapshotStale | `btrbk_last_snapshot_timestamp_seconds` | älter als 26 h |
| TextfileWriterStale | `node_textfile_mtime_seconds`, `nixlab_textfile_writer_interval_seconds` | seit drei Intervallen (mindestens 5 min, 10 min lang) keine Datei eines Textfile-Writers geschrieben: sein Timer ist gestoppt oder seine Läufe schlagen fehl; ein gestoppter Timer lässt die Unit inaktiv statt fehlgeschlagen und die Datei auf dem letzten Wert, `UnitFailed` schweigt dann. Geprüft werden nur Writer mit periodischem Timer (das Intervall kommt aus dem Modul, siehe unten), nicht ereignisgesteuerte (`netbird-expected-peers`, `fwupd`), die `v64`-Writer und die Root-Jobs |
| ShellyCertPushRunFailed, ShellyCertPushStale, ShellyCertExpiring | `shelly_cert_push_*`, `node_textfile_mtime_seconds` | shelly-cert-push auf ursalia (#386, #1158): der letzte Lauf ist fehlgeschlagen (bleibt bis zu einem erfolgreichen Lauf, anders als der failed-Zustand der Unit); die Metrikdatei ist älter als 3 Tage oder fehlt (stiller Timer; `last_success` bewegt sich nur bei einer Erneuerung, also dient das Dateialter als Herzschlag); das Zertifikat des Streifens läuft in weniger als 14 Tagen ab |
| CertExpiring | `ssl_certificate_expiry_seconds`, nur `/var/lib/acme/<domain>/cert.pem`, `node_systemd_unit_state` | weniger als 21 Tage, nur für Zertifikate, zu denen der Host noch eine `acme-<domain>.service` hat (ein Name, der aus der Konfiguration verschwindet, lässt sein Verzeichnis zurück); ein Host ohne Systemd-Unit-Metriken wird wie bisher geprüft |
| DiskFull | `node_filesystem_*` | über 85 % seit 15 min |
| BtrfsDeviceErrors | `node_btrfs_device_errors_total` | ein btrfs-Gerätezähler (corruption, read, write, flush, generation) seit 5 min über 0; der Zähler steckt im Dateisystem, der Alarm bleibt also, bis er nach der Ursachenprüfung mit `btrfs device stats -z <Mountpunkt>` zurückgesetzt wird (#276) |
| OptionalMountMissing | `nixlab_optional_mount_mounted` | ein Dateisystem, ohne das der Host bootet, ist 15 min nicht eingehängt (länger, als der Mount nach einem Boot dauern darf); ein Gerät, das nie erscheint, lässt die Mount-Unit inaktiv statt fehlgeschlagen, `UnitFailed` schweigt also |
| KiroUsageExporterStale | `kiro_usage_exporter_last_run_timestamp_seconds`, `kiro_usage_sleeping_since_timestamp_seconds` | seit 30 min kein Push des Usage-Exporters vom Arbeits-Mac (er läuft alle 5 min). Auch ein schlafender Laptop pusht nicht: vor dem Schlafen pusht er `kiro_usage_sleeping_since_timestamp_seconds` (sleepwatcher, `scripts/kiro-usage/sleep_notify.py`), und der Alarm schweigt, solange dieser Wert neuer ist als der letzte Lauf des Exporters; der erste Lauf nach dem Aufwachen schärft ihn wieder. Ohne Schlafmeldung (kein Netz, leerer Akku) feuert er; bei bekanntem Grund per `mute` in `inventory.json` stummschalten. Er feuert nur an Werktagen (Montag bis Freitag) von 06:00 bis 18:00 UTC |
| KiroDispatchNotRunning | `kiro_dispatch_last_run_timestamp_seconds`, `kiro_dispatch_pending_items`, `kiro_dispatch_wip_room`, `kiro_usage_exporter_last_run_timestamp_seconds` | kiro-dispatch ist seit 2 h nicht gelaufen, der Arbeits-Mac ist an (sein Usage-Exporter hat in den letzten 15 min gepusht) und es wartet Arbeit: Rework, oder neue Arbeit bei Platz unter dem WIP-Limit (die eigenen Zahlen des Dispatchers vom letzten Lauf; Arbeit, die nach seinem Ausfall dazukommt, sieht der Alarm nicht) |
| KiroDispatchRunsFailing | `kiro_dispatch_last_run_outcome` | drei Läufe hintereinander `failed` oder `refused` innerhalb von 100 min, keiner mit anderem Ergebnis |
| KiroDispatchTokenMissing, KiroDispatchLoginLost | `kiro_dispatch_token_ok`, `kiro_dispatch_login_ok` | das Worker-Token ist im Schlüsselbund nicht lesbar, oder kiro-cli ist abgemeldet, seit 30 min |
| SecurityAlertsFeedStale | `security_alerts_last_run_timestamp_seconds`, `kiro_usage_exporter_last_run_timestamp_seconds` | der Security-Alerts-Scan (launchd-Agent `de.admin.security-alerts`, [#1512](https://github.com/admin/nixlab/issues/1512)) ist seit 13 h nicht gelaufen (zwei verpasste 6-Stunden-Läufe plus eine Stunde Luft), 30 min lang, während der Arbeits-Mac an ist (sein Usage-Exporter hat in den letzten 15 min gepusht) |
| SecurityAlertsFeedFailing | `security_alerts_last_run_exit_code` | der letzte Scan endete mit Exit-Code 1 (Zustand eines Repos unbekannt, Issues nicht lesbar oder ein GitHub-Schreibzugriff fehlgeschlagen), 12 h lang |
| ClaudeUsageExporterStale | `claude_usage_exporter_last_run_timestamp_seconds`, `claude_usage_sleeping_since_timestamp_seconds`, `kiro_usage_sleeping_since_timestamp_seconds` | wie KiroUsageExporterStale für den Claude-Usage-Exporter (launchd-Agent `local.claude-usage`, Log `~/.local/state/claude-usage/exporter.log`): 30 min ohne Push, still, solange eine Schlafmeldung neuer ist als der letzte Lauf, nur an Werktagen von 06:00 bis 18:00 UTC. Ein Mac, auf dem auch kiro-usage läuft, pusht seine Schlafmeldung nur unter dem Namen `kiro_`, deshalb zählt jeder der beiden Namen |
| ClaudeOtelCollectorStale | `otelcol_process_uptime`, `claude_usage_exporter_last_run_timestamp_seconds` | der OpenTelemetry Collector für Claude Code auf gusto (`hosts/gusto/claude-otel.nix`, #1376) hat 30 min lang nichts gesendet, während der Usage-Exporter desselben Hosts in den letzten 15 min gepusht hat (der Mac ist also wach und online), 10 min lang. Nur für Hosts, auf denen der Collector in der letzten Woche lief; ein schlafender Mac stoppt beide und bleibt still. Log `~/.local/state/otelcol-claude/otelcol.log` |
| ClaudeWeeklyNearLimit | `claude_rate_limit_used_ratio`, `claude_rate_limit_resets_at_timestamp_seconds`, `claude_rate_limit_observed_timestamp_seconds` | die neueste Messung des Wochenlimits (vom Mac, der zuletzt gemessen hat) steht bei 80 % oder mehr und die Woche erneuert sich erst in mehr als 24 Stunden, 10 min lang: Zeit für `/rebalance` ([#1562](https://github.com/admin/nixlab/issues/1562)). Eine Messung aus einer früheren Woche hat ihre Reset-Zeit in der Vergangenheit und feuert nie. Eine Warnung: ein Issue, kein Anruf |
| SmartHealthFailed, SmartCriticalWarning | `smartctl_device_smart_status`, `smartctl_device_critical_warning` | das SMART-Gesamturteil des Laufwerks schlägt fehl; eine NVMe setzt Bits der kritischen Warnung (jeweils seit 15 min) |
| SmartMediaErrorsRising, SmartAtaErrorsRising | `smartctl_device_media_errors`, `smartctl_device_attribute` (raw: Ersatzsektoren, nicht korrigierbar, ausstehend, benutzte Reserveblöcke, Program/Erase Fail) | der Zähler ist innerhalb eines Tages gestiegen; feuert nur beim Anstieg, nie auf dem gespeicherten Wert (alter Schaden wie bei tummis 980 PRO bleibt still, #276), und löst sich einen Tag später |
| SmartSpareLow, SmartWearHigh | `smartctl_device_available_spare`, `…_available_spare_threshold`, `smartctl_device_percentage_used` | NVMe-Reserve in 7 Tagen gesunken oder höchstens doppelt so hoch wie die Schwelle des Laufwerks; Verschleiß ab 80 % (jeweils seit 1 h) |
| SmartLinkErrorsRising | `smartctl_device_attribute` (raw `UDMA_CRC_Error_Count`/`CRC_Error_Count`) | neue SATA-CRC-Fehler innerhalb von 7 Tagen: Kabel oder Stecker, nicht der Flash (#803) |
| SmartAttributeAtThreshold, SmartSelfTestFailed | `smartctl_device_attribute` (value/thresh), `smart_selftest_last_passed` | ein SATA-Attribut auf oder unter der Herstellerschwelle; der neueste Selbsttest einer Art fehlgeschlagen oder abgebrochen (jeweils seit 15 min) |
| HostGone, TargetDown | `up` | Host hat in den letzten 24 h geliefert, jetzt nicht mehr; Exporter seit 15 min down |
| TargetFlapping | `up` | Exporter ist in einer Stunde mindestens 3-mal ausgefallen; bleibt danach 15 min stehen |
| PublicServiceDown, PublicProbeMissing | `probe_success` (Blackbox-Exporter, [`modules/public-probes.nix`](modules/public-probes.nix)), `nixlab_public_probe_expected` | Ein öffentlicher Endpunkt antwortet über IPv4 oder IPv6 seit 5 min nicht wie erwartet (Status und Inhalt je Endpunkt in [`modules/public-probes-targets.nix`](modules/public-probes-targets.nix)); für eine Prüfung, die das Inventory erwartet, kommt seit 15 min kein Ergebnis, etwa weil der Exporter steht |
| LocalProbeDown | `probe_success{job=~".+-local-probes"}` (derselbe Exporter, [`modules/public-probes.nix`](modules/public-probes.nix), Option `services.publicProbes.local`) | Ein Dienst, der auf seinem eigenen Host über Loopback abgefragt wird, antwortet seit 5 min nicht wie erwartet; heute `/healthz` von OpenTodo auf grammi, das die SSO des Proxys vor den öffentlichen Prüfungen verbirgt (#1296) |
| ServedCertExpiring | `probe_ssl_earliest_cert_expiry` | Das tatsächlich ausgelieferte Zertifikat läuft in weniger als 14 Tagen ab; erneuert wird bei 30 Tagen, also hat die Erneuerung den Listener nicht erreicht (CertExpiring liest nur die Datei) |
| NetbirdGroupSyncStale | `nixlab_netbird_group_sync_last_success_timestamp_seconds` | kein fehlerfreier Lauf seit 1 h |
| SyncCredentialExpiring | `nixlab_netbird_group_sync_credential_expiry_timestamp_seconds` | Token oder Key des Gruppensyncs laufen in weniger als 30 Tagen ab |
| DesecTokenExpiring | `nixlab_desec_token_expiry_seconds` | der ACME-Token von ursalia oder zorlock (nicht an eine Adresse gebunden, 365 Tage) läuft in weniger als 30 Tagen ab |
| IntruviaDown | `nixlab_intruvia_ready` | Intruvia auf grammi beantwortet `/health/ready` seit 10 min nicht (Container gestoppt, Image fehlt oder kein PostgreSQL); Panel in Homelab / Intruvia |
| IntruviaTokenExpiring | `nixlab_intruvia_token_expiry_seconds` | der Ingest-Token eines Hosts für Intruvia (365 Tage, Daten in `hosts/grammi/intruvia-tokens.json`) läuft in weniger als 30 Tagen ab: danach erreichen seine CrowdSec-Sperren Intruvia nicht mehr; `just intruvia-crowdsec-token <host>` mit neuem Token |
| PersonNotManaged | `nixlab_netbird_group_sync_unmanaged_person` | Pocket-ID-Nutzer in `homelab`/`homelab_admins`, der nicht in `people.tf` steht, seit 1 h |
| NetbirdGeoliteMissing | `nixlab_netbird_geolite_files` | seit 15 min keine GeoLite-Datei einer Art auf der Disk: der nächste Start von netbird-server braucht `pkgs.netbird.io` |
| NetbirdGeoliteBehind | `nixlab_netbird_geolite_{upstream,local}_date_seconds` | die Datei bei upstream ist über 60 Tage neuer als die auf der Disk |
| NetbirdGeoliteUpstreamUnreachable | `nixlab_netbird_geolite_upstream_reachable` | die tägliche Prüfung bekam 7 Tage lang keine Antwort |
| MqttConnectionFlood | `nixlab_mqtt_ratelimit_packets_total` | die Ratenbegrenzung am öffentlichen MQTT-Port 8883 auf grammi hat in 15 min mehr als 50 Pakete neuer Verbindungen verworfen: Passwort-Raten oder ein Gerät, das in einer Wiederverbindungsschleife hängt (nixlab#309) |
| RemoteUplinkDown, RemoteSiteUnreachable | `nixlab_remote_uplink_connected` | ein Uplink des Remote-Standorts seit 30 min getrennt; keiner seit 10 min |
| RemoteUplinkFlapping | `nixlab_remote_uplink_connected_since_timestamp_seconds` | ein Uplink hat in 30 min mindestens 4 neue Sitzungen begonnen; bleibt danach 15 min stehen |
| ModemRxPowerOutOfSpec, ModemTxPowerOutOfSpec | `modem_pon_rx_power_dbm`, `modem_pon_tx_power_dbm` | Rx außerhalb von -27 bis -8 dBm, Tx außerhalb von +0,5 bis +5 dBm, je 5 min (ITU-T G.984.2, Tabelle A.1, Klasse B+; ob die Telekom-Leitung B+ hat, ist nicht bestätigt) |
| ModemRxPowerDropped, ModemBipErrors, ModemUnreachable | `modem_pon_rx_power_dbm`, `modem_pon_rx_bip_crc_total`, `modem_scrape_success` | Rx 3 dB unter dem 7-Tage-Schnitt für 1 h; BiP/CRC steigt 15 min; Modem antwortet 10 min nicht (alle drei Schwellen selbst gewählt) |
| ModemHardwareFault | `modem_hardware_ok` | das Modem meldet 5 min lang einen Hardware-Fehler |
| GruffiFanNotTurning, GruffiTooHot | `node_hwmon_temp_celsius`, `node_hwmon_fan_rpm` | CPU über 65 °C und Lüfter 5 min lang bei 0 RPM; CPU 10 min lang über 90 °C |
| GruffiWifiMissing | `up`, `node_network_info` | gruffi antwortet, aber 5 min lang ist kein AP-Interface `up`: das WLAN-Modul fehlt vielleicht (nixlab#93). Ein absichtliches `wifi down` löst das auch aus |
| GruffiPciDevicesLow | `gruffi_pci_devices` | der Kernel sieht 10 min lang weniger als 4 PCI-Geräte (4 ist der Wert mit funktionierendem WLAN-Modul): der PCIe-Link ist vielleicht aus (nixlab#93, #204). Ein absichtliches `wifi down` löst das nicht aus |
| ZigbeeDevicesUnavailable | `homeassistant_sensor_state` | mindestens 3 Zigbee-Geräte und mindestens 30 % aller sind 10 min lang in HA nicht erreichbar (`sensor.zigbee_gerate_nicht_erreichbar` gegen `sensor.zigbee_gerate_gesamt`, Template-Sensoren in HA; ein Gerät mit dem Label „Kein Zigbee-Alarm“ zählt in keinem): Zigbee2MQTT oder sein MQTT-Broker ist vielleicht ausgefallen (nixlab#253) |
| MatterReportsRejected, MatterDevicesUnavailable | `gruffi_fw4_rule_packets_total`, `homeassistant_sensor_state` | gruffi hat in den letzten 30 min mindestens einen Matter-Report an HA abgewiesen, 5 min lang - ein einzelner Report genügt, und der Alert bleibt, bis die 30 min um sind (gezählte Regeln `r_matter_reject_*`); ein Matter-Gerät ist 30 min in HA nicht erreichbar |
| TibberPulseStale | `homeassistant_binary_sensor_state`, `homeassistant_last_updated_time_seconds` | kritisch (HA-Push): 15 min ohne Unterbrechung ist `ltibber_available` 0, oder `ltibber_updating` ist 0, oder die Wirkleistung wurde 10 min nicht aktualisiert; die Annotation nennt, welches davon. Die Integration fällt ab und zu für ein paar Sekunden aus, das löst nichts aus (nixlab#1460) |
| TibberPulseBatteryLow, TibberPulseInvalidReadings | `homeassistant_sensor_battery_percent`, `homeassistant_sensor_state` | die geschätzte Batterie des Pulse liegt 6 h unter 20 %; der Zähler ungültiger Messwerte von Node oder Bridge ist in 1 h um mehr als 10 gestiegen |
| GridVoltageOutOfBand, GridFrequencyOutOfBand | `homeassistant_sensor_voltage_v`, `homeassistant_sensor_frequency_hz` | der 10-Minuten-Mittelwert einer Phase liegt außerhalb 207-253 V (EN 50160), oder der 5-Minuten-Mittelwert der Frequenz außerhalb 49,8-50,2 Hz (der Zähler meldet 0,1-Hz-Schritte), 5 min lang |
| PrinterDisconnected | `bambuddy_printer_connected`, `bambuddy_printer_state` | ein Drucker ist 10 min von Bambuddy getrennt und sein letzter Status bei bestehender Verbindung (innerhalb von 30 min) war running oder pause; der Alert endet nach etwa 30 min, auch wenn der Drucker weg bleibt. Einen unbeschäftigten Drucker auszuschalten löst ihn nicht aus |
| LinkSpeedDropped | `node_network_speed_bytes` | ein Ethernet-Link handelt weniger aus als in den letzten 7 Tagen, seit 30 min |
| LinkSlowerThanExpected | `node_network_speed_bytes`, `nixlab_inventory_link_expected_bytes` | ein Ethernet-Link mit bekanntem Kabel (`peer` in `inventory.json`) handelt weniger aus, als das langsamere seiner beiden Enden kann, seit 30 min |
| AddressNotInInventory, MacNotInInventory | `node_network_address_info`, `node_network_info` | ein Interface mit Adresse bzw. MAC im Inventory meldet eine andere, seit 30 min |
| VersionCheckCriticalUpdate | Journal: die „critical update“-Zeilen des Versionschecks auf zorlock (`hosts/zorlock/version-check.nix`) | ein Kerndienst (`criticality: core` in `inventory.json`) hat ein Upstream-Release, das noch kein Bericht abgedeckt hat; wartet bis 07:00, bleibt 12 h stehen; die Bewertung steht in `claude.md` dieser Nacht (`just version-check-fetch`) |
| PinnedPackageNewerRelease | `nixlab_pinned_newer_release_age_seconds` (`modules/pinned-releases.nix`, alle 6 h) | ein gepinntes Paket hat seit 7 Tagen ein neueres Upstream-Release: die Pakete der nixpkgs-Pins einzelner Dienste (netbird, mealie, opencloud, immich, karakeep, readeck, stalwart), die Container-Pins (`container-*`) und die OpenTofu-Provider (`tofu-*`) |
| PinnedPackageAdvisory | `nixlab_pinned_security_advisory` (`modules/pinned-releases.nix`, Writer `pinned-advisories`, einmal täglich) | ein veröffentlichtes GitHub-Security-Advisory des Projekts eines festgehaltenen Pakets oder eines nicht festgehaltenen Dienstes (`modules/advisory-watch.nix`: grafana, traefik, VictoriaMetrics und VictoriaLogs, alertmanager, CrowdSec, AdGuard Home, paperless-ngx, grist, immich-public-proxy, chhoto-url; dazu logchef aus `hosts/grammi/logchef.nix`) nennt die laufende Version als betroffen, ein Alarm je Paket und Schweregrad mit der Anzahl; `match="unparsed"` ist ein Bereich, der nicht verstanden wurde und als betroffen zählt; ein nach oben offener Bereich ohne gepatchte Version (`>=8.1`) zählt für jede spätere Version und wird mit Begründung quittiert; quittierte Advisories (`services.pinnedReleases.acknowledgedAdvisories`, je `reason` und Prüfdatum `checked`) bleiben draußen; eine Quittierung gilt 90 Tage ab der Prüfung (oder bis zum eigenen Datum `recheck`), danach zählt das Advisory wieder als offen und alarmiert, bis es erneut geprüft und das Datum erneuert ist (nixlab#1511). Panels *Security advisories: open* (rot, nur Offenes) und *Security advisories: acknowledged* (grau, mit Begründung, Prüfdatum und Ablauf). Nicht abgedeckt: Codeberg/Forgejo-Projekte (readeck, Garage), Projekte ohne GitHub-Advisories (nginx/OpenResty), Dienste ohne Versionsnummer (openinvento, lokal gebautes Image), Home-Assistant-Add-ons (Mosquitto), CVEs ohne GHSA-ID; bei nicht festgehaltenen Diensten kann nixpkgs hinter einem Fix liegen, der Alarm bleibt dann, bis ein Update ihn bringt (nixlab#649) |
| PinnedAdvisoryCheckFailing | `nixlab_pinned_advisory_check_success` | die Advisories eines Pakets ließen sich in zwei Tagesläufen nacheinander nicht prüfen (das Repository antwortet nach drei Versuchen im Minutenabstand nicht, oder die laufende Version ist keine Versionsnummer): kein Advisory heißt dann nichts; geht mit dem nächsten Lauf, der klappt. Panels *Security advisories: open* und *Security advisories: check* |
| PinnedPackageBranchNewer | `nixlab_pinned_branch_newer_version_age_seconds` (`modules/pinned-releases.nix`, alle 6 h) | der Stable-Zweig, dem Pocket ID folgt, hat seit 7 Tagen eine neuere Version als die laufende |
| FlakeInputNewerTag | `nixlab_flake_input_newer_tag_age_seconds` (`modules/flake-input-tags.nix` auf ursalia, alle 6 h) | ein per Tag gepinnter Flake-Input (eigene Flakes, lanzaboote) hat seit 7 Tagen einen neueren Tag |
| FlakeInputBehind | `nixlab_flake_input_behind_seconds` (`modules/flake-input-lag.nix` auf ursalia, täglich) | ein an einem Zweig festgeschriebener, von Hand aktualisierter Flake-Input ist 14 Tage alt, während sein Zweig weitergegangen ist |
| CrowdsecCacheFull | Journal: die „crowdsec cache) is full“-Zeilen des Lua-Bouncers (Input `crowdsec-waf`) | eine neue Entscheidung hat eine gültige aus `lua_shared_dict crowdsec_cache` verdrängt, Sperren können also fehlen; bleibt 6 h stehen |
| MailOutboundTlsFailed, MailOutboundBounced | Journal: die Ereignisse „STARTTLS error“, „Implicit TLS error“, „DANE authentication failure“ und „DSN permanent failure notification“ von Stalwart auf sunni, ohne die der eigenen ausgehenden DMARC- und TLS-Berichte (deren `QUEUEID` steht in einer Zeile „Queued report for delivery“ der letzten 14 Tage; Berichtsadressen Dritter bouncen und haben ständig ungültige Zertifikate, nixlab#1505) | Stalwart auf sunni hatte in der letzten Stunde einen TLS-Fehler beim Versand (ausgehendes TLS ist strikt, kein zweiter Versuch, der jedes Zertifikat annimmt: die Nachricht bleibt bis zum Ablauf zurückgestellt; `hosts/sunni/stalwart-outbound.nix`); hat in der letzten Stunde einen Bounce verschickt, beides für andere Post als Berichte. Die Queue-Größe ist eine Enterprise-Metrik, daher stehen diese beiden dafür (nixlab#853) |
| MailQueueStuck, MailQueueBacklog | `nixlab_stalwart_queue_oldest_message_timestamp_seconds`, `nixlab_stalwart_queue_messages` (`hosts/sunni/stalwart-metrics.nix`, jede Minute) | die älteste Nachricht in Stalwarts Queue auf sunni wartet seit über 4 h; mehr als 50 Nachrichten warten seit 30 min (nixlab#853) |
| BackupMxQueued, BackupMxMailExpired, BackupMxDown | `postfix_showq_queue_depth`, `postfix_qmgr_messages_expired_total`, `postfix_up` (Postfix-Exporter) | Der Backup-MX auf aldrin (`modules/backup-mx.nix`) hält seit über 2 h zurückgestellte Mail für sunni (sunni ist weg oder lehnt das Relay ab: `postqueue -p`); hat eine Nachricht verworfen, die die 14-Tage-Warteschlange überdauert hat; sein Exporter erreicht Postfix nicht. Dashboard „Backup MX“ (nixlab#853) |
| Watchdog | `vector(1)` | immer, als Heartbeat |

**GitHub-Rate-Limit:** Die Writer hinter PinnedPackageNewerRelease, PinnedPackageBranchNewer, PinnedPackageAdvisory, FlakeInputNewerTag und FlakeInputBehind fragen die GitHub-API, die ohne Token 60 Anfragen pro Stunde und Adresse erlaubt – geteilt mit allem anderen an dieser Adresse (`modules/github-api.nix`). Sie laufen zu eigenen Kalenderzeiten (pinned-releases 00/06/12/18 Uhr, flake-input-tags 03/09/15/21 Uhr, pinned-advisories 07:30 auf jedem Host mit Paketen, eine Anfrage je Paket und Lauf, flake-input-lag 10:30, jeweils bis zu 30 min später) und nie bei einem Switch: Bis 2026-11-29 hat jedes `switch-to-configuration` alle drei gleichzeitig gestartet, sie liefen ins Limit, und die fehlgeschlagenen Units ließen den Switch mit 4 enden. Ein Lauf ins Rate-Limit zählt jetzt als Erfolg und lässt die bisherige Metrikdatei stehen; ihr Alter zeigt *Textfile writer freshness*, und TextfileWriterStale feuert, wenn das Limit drei Intervalle überdauert; `journalctl -u <writer>` nennt die Reset-Zeit. `nixlab_github_api_ratelimit_remaining{writer}` (Panel *GitHub API: requests left after the last run*) zeigt, wie knapp das Budget ist. Mit `services.githubApi.tokenFile` liegt das Limit bei 5000 pro Stunde. ursalia hat einen (nixlab#697): `github_metrics_token` in `hosts/ursalia/github-metrics.yaml`, ein Fine-grained-Token für öffentliche Repositories, nur lesend, ohne Berechtigungen, höchstens 365 Tage gültig. GitHub nennt den Ablauf in jeder Antwort, die Writer exportieren ihn als `nixlab_github_api_token_expiry_seconds{writer}`, und GitHubMetricsTokenExpiring feuert 30 Tage vorher: neuen Token anlegen, kopieren, die Datei (ohne privaten Schlüssel) mit `pbpaste | jq -R '{github_metrics_token: .}' | sops encrypt --filename-override hosts/ursalia/github-metrics.yaml --input-type json --output-type yaml --output hosts/ursalia/github-metrics.yaml /dev/stdin` ersetzen, committen, ursalia deployen und `pinned-releases` starten.

**Thread/Matter:** Am 2026-11-14 hat gruffi tagelang jede Bewegungs- und Türmeldung der Thread-Sensoren verworfen, weil HA von einer DHCPv6-Adresse sendete, die die Matter-Regeln nicht kannten (nixlab#46); HA sah die Geräte die ganze Zeit als erreichbar. Deshalb zählen zwei Reject-Regeln am Ende der Forward-Regeln von `iot` und `private`, was keine Matter-Regel durchlässt: `nft-counters` (root) schreibt die Zähler der Regeln mit `(counted)` im Namen alle 30 s nach `/tmp/fw4-rules`, der Collector `fw4_rules` im Jail des Exporters liest sie. Den Ausfall eines Geräts (Mesh, Border Router) sieht nur HA: grammi holt `/api/prometheus` über das Mesh (`hosts/grammi/ha-metrics.nix`), HAs `prometheus:`-Filter (`packages/nixlab_metrics.yaml`) gibt dafür den Template-Sensor `sensor.matter_gerate_nicht_erreichbar` heraus, dazu die Heizungs- und Raumklimawerte unten. Ausnehmen lässt sich ein Gerät in HA mit dem Label „Kein Matter-Alarm“ (`kein_matter_alarm`), ohne Deploy; seit 2026-11-14 tragen es die beiden WLAN-Shellys (Flood, Presence) und die Esstisch-Lampe. Das Label allein rechnet den Sensor nicht neu: danach `homeassistant.update_entity` auf `sensor.matter_gerate_nicht_erreichbar` ausführen, sonst wartet er auf die nächste Zustandsänderung irgendeiner Matter-Entität. Das Token dafür legt `just ha-metrics-token` aus der Zwischenablage in `hosts/grammi/ha-metrics.yaml`.

**Heizung und Raumklima:** Derselbe Scrape trägt die Heizung (nixlab#253): die sechs HmIP-Heizgruppen `climate.*_heizungssteuerung` (Ist, Soll, `hvac_action`, Preset), die Ventilöffnung `sensor.*_heizkorperthermostat_level`, die `mold_indicator`-Helper `sensor.*_schimmelrisiko`, die Fenstergriffe `binary_sensor.*_fensterzustand`, Außentemperatur und -feuchte sowie die Modus-Helper. Raumklima kommt nur aus HA-Sensorgruppen, eine je Bereich und Messgröße, benannt `sensor.<raum>_<temperatur|luftfeuchtigkeit|co2|tvoc|pm25>`; seit 2026-11-23 hat jeder Bereich außer `Office` alle fünf, leere warten auf Mitglieder. Der Filter nimmt sie per Glob, `exclude_entities` wirft Einzelsensoren heraus, deren ID zufällig genauso endet (Awair, Luftreiniger, Drucker): HA prüft erst `include_entities`, dann `exclude_entities`, dann die Globs, ein Ausschluss-Glob käme also gegen einen Einschluss-Glob nicht an. Eine neue Gruppe landet ohne Änderung im Export; ein neues Gerät mit so einer ID auch, bis es in `exclude_entities` steht. Gewollt gilt das für die DWD-Station 10430 Bad Lippspringe (`dwd_weather`, `sensor.bad_lippspringe_temperatur`, `..._relative_luftfeuchtigkeit`, aktiviert 2026-11-23): die Außenwerte neben dem Carport-Fühler, der zwischen 2026-11-12 und 2026-11-23 zu 45 % nicht verfügbar war; das Dashboard hält die Station aus den Raumpanels heraus. Die Gruppen `sensor.aussentemperatur` und `sensor.aussenluftfeuchtigkeit` sind `first_available` mit `ignore_non_numeric` (Carport zuerst, Station dahinter), damit die `mold_indicator`-Helper weiterrechnen, solange der Carport-Fühler fehlt; `ignore_non_numeric` ist nötig, ohne die Option macht ein nicht verfügbares Mitglied die Gruppe `unknown`. Den Zustand von `input_select` lässt der Exporter aus, deshalb tragen Template-Sensoren `sensor.*_index` den Optionsindex von `input_select.heizung_abwesenheitsstufe` (0 zuhause … 3 verreist) und `input_select.arbeitsort_heute_*` (0 Homeoffice, 1 Büro); eine andere Reihenfolge der Optionen verschiebt den Index und die Wertzuordnung im Dashboard. Eine Filteränderung braucht einen HA-Neustart (`prometheus` hat kein Reload), und nach dem Neustart bleiben die Gruppen einige Minuten nicht verfügbar, bis die HmIP- und Awair-Integrationen laufen. Dashboard: „Heating & room climate“ (`dashboards/heating.json`); „Heating share“ ist der Zeitanteil mit `hvac_action=heating`, eine Ventilanforderung, keine Energie – einen Gas- oder Wärmezähler gibt es nicht.

**Netzzähler (Tibber Pulse):** Derselbe Scrape trägt den Netzzähler (nixlab#1460): Pulse+Bridge (HA-Integration `tibber_local`) mit einer ausdrücklichen Entitätsliste im `prometheus:`-Filter, ohne Glob. Messwerte sind Wirkleistung, der Zählerstand des Bezugs, Spannung, Strom und Phasenwinkel je Phase sowie die Netzfrequenz; zum Zustand gehören `binary_sensor.ltibber_available` (Node) und `ltibber_updating` (empfängt Daten vom Zähler), das Alter der letzten Daten, Batterie, Node-Temperatur, Laufzeit, WLAN-RSSI und LQI und die beiden Zähler ungültiger Messwerte; die Funkstrecke zur Bridge sind `sensor.ltibber_pdr` und `sensor.ltibber_average_rssi`. Die Metriknamen richten sich nach der Einheit (`homeassistant_sensor_power_w`, `..._energy_kwh`, `..._voltage_v` und so weiter, je ein Label `entity`); die Batteriespannung teilt sich `homeassistant_sensor_voltage_v` mit den Phasen, Abfragen filtern also nach Entität. Dashboard: „Power meter“ (`dashboards/power-meter.json`). Die Integration fällt ab und zu für ein paar Sekunden auf unavailable, deshalb braucht TibberPulseStale (kritisch) 15 Minuten ohne Unterbrechung; die Zustandszeitleiste im Dashboard zeigt die Aussetzer, wenn ein Scrape einen trifft. Die Tagesbalken sind 24-h-Fenster, die um 00:00 UTC enden, und weichen deshalb etwas vom HA-Energie-Dashboard ab; die Balken „je 30 Tage“ sind feste Fenster, keine Kalendermonate.

**Strompreise:** `input_number.arbeitspreis_strom` (EUR je kWh) und `input_number.grundpreis_strom_monat` (EUR je Monat) sind die einzige Quelle der Strompreise im Lab. Sie werden nur in Home Assistant gepflegt; jedes Grafana-Dashboard, das einen Preis braucht, liest sie aus VictoriaMetrics (`homeassistant_input_number_state_eur_per_kwh`, `homeassistant_input_number_state_u0x20ac_per_monat`). In Dashboards, Regeln und Nix stehen keine Preiswerte, und eine spätere Kostenrechnung je Gerät (etwa für die Shelly-Steckdosen) macht es genauso. Die Kostenpanels summieren je 5-Minuten-Schritt die kWh mal den Preis dieses Moments, eine Preisänderung schreibt die Vergangenheit also nicht um; die Monatswerte addieren den Grundpreis, der bis zur Eingabe als 0 zählt.

**Strom je Gerät:** Derselbe Scrape trägt die Energie- (kWh) und Leistungssensoren (W) aller Messsteckdosen (nixlab#1461): Shelly-Stecker und -Steckerleisten (`*_energie`, `*_leistung`), Zigbee2MQTT-Stecker (`*_energy`, `*_power`) und die Z-Wave-Mehrfachsteckdose, als `homeassistant_sensor_energy_kwh` und `homeassistant_sensor_power_w`. Der `prometheus:`-Filter führt sie als Globs und nimmt aus, was keine Steckdose oder ein Duplikat ist (iPhone-kcal-Sensoren, die Kopie des Saugroboters von seinem Stecker, ha_washdata-Leistung). Das Dashboard „Device energy“ (`dashboards/device-energy.json`) wählt nach Metrikname und gruppiert nach `friendly_name`; eine neue Steckdose, die auf einen Glob passt, erscheint von selbst. Euro ist nur der Arbeitspreis: je Stunde `increase(kWh[1h])` mal Preis dieser Stunde aus dem HA-Helper `input_number.arbeitspreis_strom`, fest über die Entität gewählt, damit ein zweiter EUR/kWh-Helper (etwa eine Einspeisevergütung) nichts ändert; eine spätere Preisänderung schreibt vergangene Tage nicht um. Der Grundpreis wird nicht auf Geräte verteilt; er bleibt im Stromzähler-Dashboard (#1460). „Not metered“ ist der Tibber-Pulse-Bezug minus die Summe aller Steckdosen. Die Tabellen „Today“, „This month“ und „Last 30 days“ fragen die Rohreihen ab. `increase()` zählt eine Reihe, die innerhalb des Fensters beginnt, ab 0; deshalb ist jedes stündliche `increase()` (Rules und Tabellen) auf Reihen begrenzt, die schon eine Stunde früher existierten (`and <Reihe> offset 1h`). Sonst würde eine neue Steckdose, oder eine nach langer Lücke zurückgekehrte, ihren ganzen Lebenszähler in eine Stunde buchen. Die erste Stunde einer neuen Steckdose fehlt dadurch. Die Tages- und Monatsbalken lesen die vmalert-Recording-Rules der Gruppe `nixlab-device-energy` (`hosts/grammi/alerting/device-energy-records.nix`), die zu jeder vollen Stunde die gerade beendete Stunde schreiben: `nixlab:device_energy_kwh:1h` und `nixlab:device_energy_cost_eur:1h` je `friendly_name`, dazu `nixlab:unmetered_energy_kwh:1h` und `nixlab:unmetered_energy_cost_eur:1h` für „Not metered“. Grafana liest sie mit 1h-Schritt und gruppiert sie mit den Transformationen „Format time“ (`YYYY-MM-DD` bzw. `YYYY-MM`, Zeitzone des Dashboards) und „Group by“ (Summe), Balken sind also lokale Tage und Kalendermonate. Ihre Historie beginnt mit dem Deploy. Ältere Stunden lassen sich auf grammi aus den Rohreihen der Steckdosen (exportiert seit 2026-12-14) nachtragen, mit dem vmalert-Binary von `vmalert-metrics` (Pfad zeigt `systemctl cat vmalert-metrics`): `vmalert -rule=/etc/vmalert/device-energy-rules.json -datasource.url=http://127.0.0.1:8428 -remoteWrite.url=http://127.0.0.1:8428 -replay.timeFrom=2026-12-14T00:00:00Z -replay.timeTo=<Deploy-Zeit, RFC 3339>`. Die Datei enthält nur diese Gruppe, ein Replay schreibt also keine Alert-Reihen; einmal ausführen, ein zweiter Lauf schreibt dieselben Stunden erneut.

**Linkgeschwindigkeit:** LinkSpeedDropped vergleicht einen Link mit seiner eigenen Vergangenheit, nicht mit `speed` in `inventory.json`: Das ist, was ein Ende kann, ein Link bekommt das langsamere beider Enden (tummis 2.5G-Port hinter dem 1G der Beryl). Nach einem bewussten Umstecken auf einen langsameren Port: stummschalten, es löst sich, sobald die schnellere Woche vorbei ist. WLAN und ausgesteckte Ports melden keine Geschwindigkeit. Es zählen nur Ports mit `speed` im Inventory: veths, taps und Bridges melden erfundene Geschwindigkeiten, und eine Bridge folgt ihren Ports. Ausgehandelt und Inventory-Fähigkeit nebeneinander: Tabelle „Links: negotiated vs. capability“ im Hosts Overview, gespeist aus `nixlab_inventory_link_speed_bytes` (vmalert-Gruppe `nixlab-inventory`, eine konstante Reihe je Interface mit `speed`). LinkSlowerThanExpected vergleicht stattdessen mit dem Kabel: `peer` in `inventory.json` nennt das Interface am anderen Ende, und das Inventory leitet `expectedSpeed` ab, den kleineren `speed` beider Enden; `nixlab_inventory_link_expected_bytes` trägt ihn, die Tabelle zeigt ihn als „Expected“. So fällt ein Link auf, der vom ersten Tag an zu langsam war, was LinkSpeedDropped nicht sehen kann. Ein Interface ohne bekanntes Kabel oder mit einem Ende ohne `speed` hat keinen Sollwert und bleibt still.

**Adressen:** node_exporter meldet die IPs je Interface (`--collector.netdev.address-info`) und unter Linux die MAC. Auf zorlock schreibt `mac-metrics` die MAC unter demselben Namen `node_network_info` in eine Textdatei, weil dort der netclass-Collector fehlt. Die Alerts vergleichen nur, was ein Host meldet, und nur Interfaces mit Adresse bzw. MAC im Inventory: Ein ausgesteckter Port mit Reservierung bleibt still, ebenso DHCP-Interfaces und Podman-Bridges. Vergleichswerte sind `nixlab_inventory_address` und `nixlab_inventory_mac` (vmalert-Gruppe `nixlab-inventory`). Korrigiert wird das Netz oder `inventory.json`. MacNotInInventory ergänzt seine Meldung, wenn die MAC lokal vergeben ist und das Interface kein `macLocal` hat, dann ist es vermutlich eine private Adresse. Das Bit allein reicht dafür nicht: Provider-VMs wie zummi haben es dauerhaft.

**Warum das Journal:** Den Failed-State einer Unit löscht der nächste Switch. `systemctl --failed` und eine einzelne Abfrage zeigen danach nichts mehr. Die Crash-Loops von paperless-secret-key (Oktober 2026, ~33 000 Fehlstarts) und grist-core (~22 000 am Tag) tauchten nie als „failed“ auf, jeder Start hinterließ aber die systemd-Meldung im Journal.

**Flapping (#170):** HostGone, TargetDown und die Remote-Alarme brauchen ein `for` von 10 bis 30 min und sehen kurze, wiederholte Abbrüche nie. TargetFlapping und RemoteUplinkFlapping zählen stattdessen Wechsel in einem Fenster und bleiben nach dem letzten noch 15 min stehen. Idee und Richtwerte (3 Wechsel in 15 min, 15 min Ruhe) stammen aus Node64 von Dennis Schröder (Apache-2.0, [scheduler.go in 68b0c62](https://github.com/ipv64net/node64/blob/68b0c62fe986b490168e5ea9bc990d71f72022cc/internal/scheduler/scheduler.go)); Code ist nicht übernommen. Die Schwellen sind an der eigenen Historie bis 2026-11-15 kalibriert: uplink1 des Remote-Standorts beginnt jede Nacht gegen 03:03 innerhalb von zwei Minuten 2–3 neue Sitzungen (#145), 3 in 15 min würde also jede Nacht feuern; 4 in 30 min kam nie vor. RemoteUplinkFlapping zählt Sitzungsbeginne, nicht `connected`: Ein Reconnect schneller als der 30-s-Timer lässt `connected` auf 1. TargetFlapping will drei Ausfälle in einer Stunde; in zwei Wochen hätte das zweimal gefeuert, beide Male bei Arbeiten am Netz. Was bei welchem Ausfall passiert, steht in [Ausfallverhalten](#ausfallverhalten).

**Ruhe:** Zwischen 04:00 und 06:00 (nächtliches Upgrade und Reboot-Fenster) ist alles außer dem Watchdog stumm. Was um 06:00 noch feuert, kommt danach an. Deshalb gilt für Fehlschläge zwischen 04:00 und 06:00 ein 3-h-Fenster, sonst 30 min, damit eine behobene Unit ihre Meldung bald wieder räumt. Gruppiert wird nach Alarm und Host, wiederholt alle 12 h. HostGone unterdrückt die übrigen Alarme desselben Hosts.

**Host stummschalten (nixlab#942):** Für ein Gerät, das bekanntermaßen länger ausfällt, `mute` in `inventory.json` (`until`, `reason`; siehe [Inventar](#inventar)) statt eines offenen Issues oder eines Alertmanager-Silence. grammi macht daraus `nixlab_host_mute_until_timestamp{host,reason}` (Gruppe `nixlab-inventory`), und `hosts/grammi/alerting/host-mute.nix` hängt an jede Metrik-Alarmregel `unless on (host) (nixlab_host_mute_until_timestamp > time())` an – auch an kritische, ein stummer Host löst keinen Push aus. Die Alarme gehen auf „resolved“, ihre Issues schließen sich; um 00:00 UTC nach `until` kommen sie ohne Deploy zurück, und `HostMuteExpired` (warning) feuert, bis der Eintrag entfernt oder verlängert ist. Nie stumm: die Regeln in `alerting/security.nix`, der Watchdog und `AlertIssuesFailing`. Die Journal-Regeln (LogsQL) können keine Metrik verknüpfen und bleiben, wie sie sind – ein ausgefallener Host loggt ohnehin nichts. Stumm wird alles, was das Host-Label trägt, auch eine Probe, die auf dem Host läuft. `LuciCertNotSynced` trägt den Host, der das Zertifikat überträgt, und beachtet deshalb zusätzlich die Stummschaltung des Geräts selbst. Dashboard: „Homelab / Alert issues“, Tabelle „Muted hosts“. Test: `just test-vm host-mute`.

**Totmann-Schaltung:** Der Watchdog erreicht HA alle 5 min und startet dort den Timer `timer.nixlab_alerting_heartbeat` (20 min) neu. Läuft er ab, meldet die HA-Automation „nixlab Alerting stumm“: grammi, vmalert, Alertmanager oder der Weg zu HA ist ausgefallen. Ohne Internet zu Hause kommt nichts an. Alertmanager versucht es weiter, ein Alarm, der dann noch feuert, kommt danach an.

**Totmann außerhalb des Labs (#169):** Weil HA selbst zu Hause steht, gehen drei Heartbeats zusätzlich an healthchecks.io, das auf eigenen Kanälen meldet (E-Mail und Push, nicht über HA), sobald einer ausbleibt: der Watchdog über eine zweite Alertmanager-Route; ein Ping von grammi alle 5 min, solange alle Prüfungen von Pocket ID bestehen (fragt den Blackbox-Exporter direkt, nicht VictoriaMetrics); und HAs eigene Automation. Die Ping-URLs setzt `just healthchecks-ping-url watchdog|probe` (sops, `hosts/grammi/healthchecks-*.yaml`); ohne diese Dateien bleiben die Heartbeats aus. Die Karenzzeit der Checks deckt das Reboot-Fenster 04:00–06:00 ab, ein Ausfall dort meldet sich also frühestens danach.

**Issues (nixlab#920):** Der Empfänger `alertmanager-github-issues` auf grammi (`modules/alertmanager-github-issues.nix`, nur `127.0.0.1:9098`) führt ein Issue je Gruppe, Titel `[alert] <Alarm> on <Host>`, Labels `alert` und `host:<Host>`, sofern es das Label gibt. Feuert die Gruppe, öffnet er das Issue. Ändern sich ihre Alarme, kommentiert er. Ist sie behoben, kommentiert er und schließt das Issue. Feuert sie erneut, öffnet er dasselbe Issue wieder. Die 12-Stunden-Wiederholung schreibt nichts. Eine Entwarnung, die in ein stummgeschaltetes Zeitfenster fällt (das Upgrade-Fenster 04:00–06:00), sendet Alertmanager nie nach. Deshalb gleicht der Empfänger alle 10 min mit Alertmanagers aktiven Alarmen ab (stummgeschaltete zählen als aktiv) und schließt das Issue einer Gruppe, die zweimal hintereinander fehlt, mit dem Kommentar „Resolved (no longer active in Alertmanager …)“. Zweimal, weil Alertmanager nach einem Neustart kurz leer ist. `POST http://127.0.0.1:9098/reconcile` auf grammi löst einen Abgleich sofort aus. Auf dem Board „nixlab alerts“ stehen die Issues mit `label:alert`, im Backlog blendet `-label:alert` sie aus. Eine Regel ohne `severity` gilt als `warning` und wird nur ein Issue. `critical` und damit auch ein Push sind: `HostGone`, `PublicServiceDown`, `DiskFull`, die SMART-Gesundheit und kritische NVMe-Warnungen, `BtrfsDeviceErrors`, `ResticCheckFailed`, `BackupMxDown`, `MailQueueStuck`, `RemoteSiteUnreachable`, `ModemUnreachable`, gruffis Temperatur, Lüfter und Strom-Watchdog, `WafAppsecDown`, `VersionCheckCriticalUpdate` und `AlertIssuesFailing`. Den Watchdog und den Testalarm `Test` bekommt nur HA. Scheitert die letzte Meldung an GitHub 15 min lang (Token abgelaufen, GitHub weg) oder antwortet der Empfänger nicht, meldet `AlertIssuesFailing` das an HA; Alertmanager versucht es weiter. Der Token ist ein Fine-grained-Token nur für `admin/nixlab` mit „Issues: Read and write“: kopieren, `just alert-issues-token`, Datei committen, grammi deployen. Ohne `hosts/grammi/alert-issues.yaml` geht alles wie früher an HA. Alertmanagers eigenes `/metrics` (`127.0.0.1:9093`, Job `grammi-alertmanager`, nixlab#1210) wird ebenfalls gescrapt: `alertmanager_notifications_total` und `alertmanager_notifications_failed_total` je `integration` (ein Empfänger-Label gibt es nicht, die Webhooks zu HA, healthchecks.io und zum Issue-Empfänger zählen alle als `webhook`). `AlertmanagerNotificationsFailing` (warning, damit auch bei ausgefallenem HA ein Issue entsteht) feuert, wenn über 15 min mehr als 2 Versuche in 30 min scheiterten; allein der Watchdog macht 6 Versuche je 30 min und Ziel. Dashboard: „Homelab / Alert issues“, Panel „Alertmanager notifications per hour“.

**In HA:** Automation „nixlab Alertmanager“ (Webhook, ein Ablauf je Gruppe; Tag `nixlab-<Alarm>-<Host>`, damit die Entwarnung Push und Weboberflächen-Benachrichtigung wieder entfernt), „nixlab Alerting stumm“ und der Timer. Die Push-Meldung geht über den alten Dienst `notify.mobile_app_…`, weil `notify.send_message` kein `data.tag` annimmt. Die Webhook-ID ist das einzige Geheimnis: `just alerting-webhook-key` legt eine neue in die Zwischenablage (für den Trigger der Automation) und die URL in `hosts/grammi/alerting.yaml`. Danach grammi deployen. „gruffi: Shelly-Leiste nicht erreichbar“ schickt einen Push, wenn der Schalter der Leiste 5 min `unavailable` ist, und eine Entwarnung; das braucht grammi nicht, aber den Internetweg über gruffi (nixlab#191).

**Bark, der zweite Push-Kanal:** <a id="bark"></a>[Bark](https://github.com/Finb/Bark) ist eine iOS-App, die empfangene Pushes in einer Liste behält, während der HA-Push nach einmaligem Antippen verschwindet. grammi betreibt ihren Server [bark-server](https://github.com/Finb/bark-server) (`modules/bark-server.nix`, `hosts/grammi/bark.nix`), nur im Mesh unter `bark.homelab.example`, und den Empfänger `alertmanager-bark` (`modules/alertmanager-bark.nix`, nur `127.0.0.1:9099`). Alertmanager schickt an Bark dieselben Gruppen wie an HA, mit denselben Stummzeiten, außer dem Watchdog: die Routen werden in `hosts/grammi/alerting.nix` für beide Empfänger erzeugt (`toPhone`). Eine Meldung je Gruppe: Titel `nixlab: <Alarm> · <Host>`, die ersten fünf Zusammenfassungen, Stufe `timeSensitive`. Die Entwarnung ersetzt sie (gleiche id) durch `Behoben: <Alarm> · <Host>` mit Stufe `passive`; gelöscht wird nichts. Ein gescheiterter Push wird mit 502 beantwortet, Alertmanager versucht es also erneut, und scheitert es weiter, wird `AlertmanagerNotificationsFailing` zum Issue. HA bleibt der Hauptkanal: es kann eine Meldung aus der Ferne löschen und führt den Dead man's switch.

Telefon einrichten: mit verbundenem NetBird in der App den Server `https://bark.homelab.example` hinzufügen, die angezeigte Test-URL kopieren und `just bark-device-key` ausführen; dann die neue Datei mit `git add` aufnehmen, `just topology`, committen und grammi deployen. Solange `hosts/grammi/bark.yaml` fehlt, ist der Empfänger aus; bark-server läuft auch ohne sie. NetBird braucht es nur zum Registrieren, die Pushes kommen über Apple. Der Geräteschlüssel reicht, um aufs Telefon zu pushen: deshalb liegt er in sops, steht in keinem Zugriffsprotokoll (Traefik protokolliert für diesen Namen nichts, und das Paket ist so gepatcht, dass sein eigenes Protokoll URL und Inhalt weglässt) und nie in den Meldungen des Empfängers. Die Daten des Servers (`/var/lib/bark-server`, nur Registrierungen) werden nicht gesichert: nach einem Verlust den Server neu hinzufügen und den neuen Schlüssel ablegen.

**Testen:** `just alert-test` schickt einen künstlichen Alarm `Test` über Alertmanagers API auf grammi (dort gibt es kein `amtool`). Er geht nur aufs Telefon (HA und Bark), wird kein Issue und verschwindet nach 5 min von selbst. `just alert-test TestIssue` prüft den Weg zu den Issues: nach etwa 1 min ein Issue `[alert] TestIssue on test`, das sich schließt, sobald der Alarm nach 5 min endet. Ende-zu-Ende: auf einem Host `systemd-run --unit=alerting-selftest false`, nach höchstens etwa 5 min kommt UnitFailed; die Entwarnung kommt, wenn der Fehlschlag aus dem 30-min-Fenster fällt.

#### remote-collector: eigenes Alerting

Die Metriken von remote-collector bleiben auf der Box, grammis vmalert sieht ihre Platte daher nie (#804). Die Box hat ein eigenes **vmalert** gegen ihre lokale VictoriaMetrics, mit grammis Disk-Regeln aus derselben Datei (`hosts/grammi/alerting/disk-health.nix`): DiskFull, BtrfsDeviceErrors und die Smart*-Regeln oben. Ihr eigener **Alertmanager** schickt jeden Alarm direkt an ein **ntfy.sh**-Topic, über das Internet statt über das Mesh (die Box erreicht dort weiterhin nichts); ntfys eingebaute Vorlage `alertmanager` macht daraus eine lesbare Meldung, auch das Auflösen wird gemeldet. Das Topic in der ntfy-App abonnieren. Kein HA, kein Bark, keine Ruhefenster, keine Oberfläche für Stummschaltungen. Code: `hosts/remote-collector/alerting.nix`.

- **Dead-Man's-Switch:** Der Watchdog der Box pingt alle 5 min einen eigenen healthchecks.io-Check. Bleiben die Pings aus (Box aus, ihr Alerting steht, Standort offline), meldet healthchecks.io das auf seinen eigenen Kanälen.
- **Dashboard:** Disk Health im Grafana der Box (Port 3000), mit grammis Panels plus einer Zeile „Alert delivery“: feuernde Alarme, gesendete und fehlgeschlagene Benachrichtigungen pro Tag, Fehler beim Auswerten der Regeln.
- **Einrichten:** Check bei healthchecks.io anlegen, Ping-URL kopieren, `just healthchecks-ping-url watchdog remote-collector`; dann `just ntfy-alerting remote-collector`, das Topic-URL und Access-Token des ntfy.sh-Kontos aus der Zwischenablage nimmt. Beide Dateien committen, `just deploy-push remote-collector`. Solange eine der Dateien fehlt, bleibt das Alerting aus.
- **Test:** `just test-vm remote-collector` spielt eine kaputte und eine gesunde Platte in die VictoriaMetrics der VM ein und prüft, dass nur die kaputte feuert, dass der Alarm mit Token bei einem ntfy-Ersatz ankommt und der Watchdog bei einem healthchecks-Ersatz.

### Verbrauch der IoT-SIMs

`hosts/grammi/iot-sim.nix` liest stündlich Daten- und SMS-Verbrauch, Status, Sitzung, letzte Nutzung und Vertragsende der IoT-SIMs (iot-sim.tech) aus der GraphQL-API des Anbieters und schreibt sie als `nixlab_iot_sim_*`. Das Dashboard heißt „Homelab / IoT SIMs“, die Alarme `IotSimDataMostlyUsed` (über 80 %), `IotSimNotActive` und `IotSimLowUsage` (unter 8 MB in 30 Tagen; nach sechs Monaten darf der Anbieter eine solche SIM sperren) stehen in `hosts/grammi/alerting/iot-sim.nix`.

Die API hat keine Schlüssel und keine Nur-Lese-Rolle. Der Collector meldet sich deshalb als eigener Portal-Benutzer an (Rolle Company User) und schickt nur eine Abfrage. Einrichten: den Benutzer im Portal unter Users anlegen, sein Passwort über die Einladung setzen, in 1Password als Login „iot-sim collector“ im Tresor Private speichern, `just iot-sim-credentials` ausführen, `hosts/grammi/iot-sim.yaml` committen und grammi deployen. Solange die Datei fehlt, läuft nichts.

### Wann ein Backup als erfolgreich gilt

Nicht, wenn die Unit `success` meldet: Der nächtliche Switch setzt gescheiterte Units zurück, und restic endet auch bei einem fehlenden Pfad mit Exit 0. Bei restic-Jobs auf ursalia, tummi, grammi, zummi, aldrin und zorlock zählt deshalb nur, was [`modules/restic-verified.nix`](https://github.com/tioan/nixos-restic-verified/blob/main/modules/restic-verified.nix) bestätigt:

- **Vorher:** Jeder Pfad hält Daten, und die Eingaben (Dumps, Paperless-Export) sind innerhalb von 26 h erfolgreich gelaufen. Scheitert das, wird trotzdem gespeichert, der Snapshot bekommt aber das Tag `unverified`.
- **Nachher:** Der Snapshot wird aus dem Repository zurückgelesen: vorhanden, aus diesem Lauf, Größe plausibel, Pflichtpfade drin, `restic check` besteht (sonntags mit 5 % der Daten, bei den `data`-Jobs 1 %). Scheitert davon etwas, bekommt der Snapshot dieses Laufs nachträglich das Tag `unverified`, bei Jobs, die aufräumen (nicht bei BorgBase: append-only). Bis das Tag bestätigt ist, wird nicht aufgeräumt.
- **Nur dann** bewegt sich `nixlab_backup_verified_timestamp_seconds`, und `forget --prune` läuft. Sonst bleibt `nixlab_backup_last_run_failed` auf 1, auch über Switches, bis ein Lauf bestätigt ist.
- **Aufräumen:** Die Aufbewahrungsregel des Jobs gilt pro Host, auch über Änderungen der Pfadliste hinweg, und nur für Snapshots ohne Tag. `unverified`-Snapshots belegen so keinen Tages- oder Wochenplatz eines bestätigten Snapshots. Stattdessen entfernt sie der erste bestätigte Lauf, nachdem sie älter als `keepUnverifiedDays` (Vorgabe 14 Tage) sind. Solange Läufe scheitern, wird nichts entfernt.
- **Dauer:** Jeder Lauf, auch ein gescheiterter, schreibt `nixlab_backup_last_run_duration_seconds{backup,phase}` für die Phasen, die er erreicht hat: `backup`, `verify` (Zurücklesen und `restic check`), `forget` (Aufräumen und Prune); ein mitten in einer Phase gestoppter Lauf zählt diese Phase bis zum Stopp, Prepare-Schritte sind nicht enthalten (v0.2.0, #536). Die Hosts-Übersicht zeigt 30 Tage davon, `BackupRunSlow` die Ausreißer der Backup-Phase.

Die restic-Module liegen im öffentlichen Flake [nixos-restic-verified](https://github.com/tioan/nixos-restic-verified), in `flake.nix` per Tag gepinnt und mit `just bump restic-verified <tag>` angehoben; ein neuerer Tag erscheint in den Flake-Inputs des Version-Checks und nach einer Woche als `FlakeInputNewerTag` ([`modules/flake-input-tags.nix`](modules/flake-input-tags.nix) auf ursalia). Die Jobs nach Garage entstehen mit [`modules/restic-s3.nix`](https://github.com/tioan/nixos-restic-verified/blob/main/modules/restic-s3.nix) (`services.resticS3.jobs.<name>`: Bucket, Pfade, Snapshots, Uhrzeit, Aufbewahrung; der restic-Exporter für einen Job pro Host), die Werte des Labs - Garage-Endpoint, Region, Secret-Namen pro Host, Textfile-Verzeichnis - kommen aus [`modules/restic-lab.nix`](modules/restic-lab.nix); BorgBase auf ursalia ist ein gewöhnlicher restic-Job. Auf dem Mac (zorlock) lässt [`modules/darwin/restic-s3.nix`](https://github.com/tioan/nixos-restic-verified/blob/main/modules/darwin/restic-s3.nix) dasselbe `restic-verified.sh` aus einem launchd-Job laufen, mit denselben Metriken und denselben Standardwerten (`modules/restic-policy.nix`); einen erneuten Start und einen Exporter gibt es dort nicht, eine gescheiterte Nacht meldet sich als `BackupRunFailed`/`BackupNotVerified`, und die nächste Nacht läuft wieder (`checks.<system>.restic-verified-darwin`). Nicht bestätigte Jobs starten um 05:15 und 07:15 erneut. Beim Restore die ID aus `nixlab_backup_verified_snapshot_info` statt `latest` nehmen, denn der neueste Snapshot kann `unverified` sein. `just test-vm restic-verified` prüft das Verhalten mit erzwungenen Fehlern. Der Exporter liest das Repository mit einem eigenen Schlüssel, der den Bucket nur lesen darf (`exporter.ownKey`, Schlüssel in `terraform/garage/restic-exporter.tf` für jeden Host mit `exporter.ownKey`, gelesen aus `lib/host-roles.json` (`resticExporterBucket`, `just host-roles`), nach sops mit `just restic-exporter-secrets`): Seine restic-Aufrufe laufen alle mit `--no-lock`, `restic check` eingeschlossen, ein übernommener Exporter kann die Backups also lesen, aber nicht löschen. `just test-vm restic-exporter-readonly` zeigt beides gegen ein echtes Garage.

Die `data`-Jobs auf tummi und ursalia ([`modules/restic-data.nix`](modules/restic-data.nix)) sichern die ganze `/data`-Platte und haben keinen restic-Exporter, im Hosts Overview stehen sie deshalb nur im Panel der bestätigten Backup-Alter. Ihre Größenprüfung ist minimal: Auf einer Kiste zum Sortieren sind große Löschungen normal. Ein erster Lauf dauert über die Heimleitung Tage; bis er endet, feuern `BackupNotVerified` und `BackupBucketNoNewObject` für diesen Job.

Weiter mit: [Ausfallverhalten](#ausfallverhalten).

## Ausfallverhalten

Was wirklich passiert, wenn ein Teil des Labs ausfällt: wer es wie schnell merkt, welchen Weg der Alarm nimmt, was nicht mehr geht und wie es zurückkommt. Die Zeilen beschreiben die Konfiguration, wie sie ist, nicht wie sie sein sollte. Wo nichts geprobt wurde, steht „nicht getestet“. Die Idee einer solchen Matrix stammt aus Node64 von Dennis Schröder (Apache-2.0, [AUSFALLVERHALTEN.md in 68b0c62](https://github.com/ipv64net/node64/blob/68b0c62fe986b490168e5ea9bc990d71f72022cc/docs/AUSFALLVERHALTEN.md)); übernommen ist nur die Idee (#170).

### Wie Alarme laufen

vmalert und Alertmanager auf **grammi** → Webhook über das **NetBird-Mesh** → **Home Assistant** zu Hause → Push aufs iPhone. Jedes Glied dieser Kette ist unten auch eine Zeile. Die Zeiten addieren sich: das `for` einer Regel, dann Alertmanagers `group_wait` von 1 min. Zwischen 04:00 und 06:00 ist alles außer dem Watchdog stumm und kommt um 06:00 an, wenn es dann noch feuert. HostGone unterdrückt die übrigen Alarme desselben Hosts. Details: [Monitoring](#alerting).

Zwei unabhängige Wege merken, wenn die Kette selbst reißt:

- **HAs Timer** (`timer.nixlab_alerting_heartbeat`, 20 min), den der Watchdog alle 5 min neu startet. Deckt grammi, vmalert, Alertmanager und den Mesh-Weg zu HA ab.
- **healthchecks.io** (#169), außerhalb des Labs, mit eigener E-Mail und eigenem Push: der Watchdog, grammis Ping, solange die Prüfungen von Pocket ID bestehen, und HAs eigener Ping. Deckt ab, was der Timer nicht kann: HA selbst und den Internetanschluss zu Hause.

### Matrix

| Fall | Wer merkt es, wie schnell | Alarmweg | Wirkung | Wiederherstellung | Zuletzt getestet |
| --- | --- | --- | --- | --- | --- |
| **grammi aus** | HA-Timer nach ≤ 20 min („nixlab Alerting stumm“); healthchecks.io (Watchdog und Probe-Ping bleiben aus, nach dessen Karenzzeit) | HA-Push; healthchecks.io E-Mail/Push | Kein Alerting, keine Sicht auf Grafana/Metriken/Logs; NetBird-Management, Traefik, der NetBird-Proxy (Mesh-Dienste im Internet) und der Gruppen-Sync stehen. Bestehende Tunnel laufen weiter, neue Peers und Logins scheitern. Metriken und Logs stauen sich auf den Hosts (vmagent-Plattenpuffer, Vector-Backpressure) | Restore aus restic auf eine neue Maschine, `docs/site/*/how-to/restore-test.md`. Der Hardware-Watchdog setzt einen hängenden Kernel oder PID 1 zurück (30 s, VM) | Restore 2026-11-02, RTO 38 s, sobald eine Maschine da ist. Ausfall des Alarmwegs selbst: nicht getestet |
| **Home Assistant aus** | healthchecks.io (HAs Ping bleibt aus) | nur healthchecks.io – der Push-Weg ist HA selbst | Kein Push für irgendeinen Alarm; Alertmanager versucht es weiter und liefert, was noch feuert, wenn HA zurück ist. Die Hausautomation steht | HA-OS-Backups (täglich, Nabu Casa) | nicht getestet |
| **Internet zu Hause oder gruffi aus** | healthchecks.io (HAs Ping bleibt aus); grammi löst HostGone für die Hosts zu Hause aus, kann es aber nicht zustellen | nur healthchecks.io | Alles zu Hause ist von außen unerreichbar: ursalia, tummi, zorlock, HA. Der Push-Weg ist weg, Alarme kommen danach an. Öffentliche Dienste auf aldrin und zummi laufen weiter | Vor Ort: gruffi stromlos machen; ohne WLAN mit dem Knopf der Leiste. Der Power-Watchdog auf ursalia ist ein **Trockenlauf** und schaltet nicht (nixlab#177). Erster Start nach Stromausfall: PPPoE braucht 1–2 × 35 s | nicht getestet; gruffis WLAN kam 2026-11-06 durch eine Stromtrennung zurück (Vorfall) |
| **gruffi an, WLAN-Modul fehlt** | GruffiWifiMissing nach 5 min; HA-Push, wenn die Leiste 5 min unerreichbar ist | grammi → HA, und HA allein | Kein WLAN zu Hause; die Leiste ist unerreichbar, also kein Kaltstart aus der Ferne | Vor Ort: `dmesg` sichern, 30 s stromlos, oder ap-og anstecken (nixlab#93) | Vorfall 2026-11-02 bis -06 |
| **NetBird-Mesh gestört** (Management oder Weg grammi → HA) | HA-Timer nach ≤ 20 min; healthchecks.io nur, wenn auch grammis Ping scheitert | HA-Push (aus HAs eigenem Timer) | Alarme erreichen HA nicht. Kein eigener Alarm für den Management-Server; TargetDown/HostGone sehen es nur indirekt | admin-Sprung auf die eigene Mesh-Adresse des Hosts (`modules/ssh.nix`), Provider-Konsole mit root-Passwort | geprobt 2026-11-15 |
| **zummi aus** | healthchecks.io (grammis Ping endet mit Pocket ID); HostGone nach 10 min | healthchecks.io; HA-Push | Pocket ID aus: nirgends ein neuer Login (Dienste, NetBird). Die Prüfungen von aldrin enden (PublicProbeMissing) | Restore, RTO 48 s, sobald eine Maschine da ist; softdog setzt einen hängenden Kernel zurück | Restore 2026-11-02; softdog-Reset 2026-11-03 (Login ~9 min weg) |
| **aldrin aus** | PublicServiceDown von zummi nach 5 min; HostGone nach 10 min | HA-Push | Garage S3 (restic-Ziel aller Hosts, Nix-Cache), OpenCloud, shortener, gw-remote und der Remote-Standort, ein Exit-Node. Backups laden nichts hoch, bis es zurück ist. Die nächtlichen Upgrades merken das vor dem Rebuild und laufen ohne den Lab-Cache: sie bauen, was nur er hat, ohne auf Abfragen zu warten (nixlab#460) | Provider-Konsole; aldrin hat kein Provider-Backup, btrbk ist lokal (nixlab#22) | nicht getestet |
| **aldrins `/data` nicht eingehängt** | OptionalMountMissing nach 15 min; PublicServiceDown für S3 und OpenCloud von zummi nach 5 min | HA-Push | Garage S3 (restic-Ziel aller Hosts, Nix-Cache), OpenCloud und die btrbk-Snapshots stehen: ihre Units brauchen den Mount und starten ohne ihn nicht, und auch die tmpfiles-Regeln für `/data` warten auf ihn, sodass nichts in den leeren Mountpoint auf der Root-Platte geschrieben wird. Alles andere kommt hoch: sshd, das Mesh, nginx/WAF, CrowdSec, Metriken, shortener, gw-remote, der Exit-Node. Der Boot wartet nicht auf den Mount, der bis zu 10 min dauern darf (`modules/optional-mounts.nix`, nixlab#1327) | `systemctl status /data` und das Kernel-Log über das Mesh; `systemctl start /data` startet die Dienste mit. Ist die Platte weg: der Provider | VM-Test `just test-vm optional-mounts` (2026-12-13); am 2026-12-13 ließ ein langsames `/data` nach dem nächtlichen Neustart aldrin im Emergency-Modus, vor diesem Modul (Vorfall) |
| **ursalia aus** | HostGone nach 10 min (auch für gruffis Metriken, die ursalia abholt) | HA-Push | paperless, Immich, HealthLog, Doku, AdGuard (das LAN löst ohne Filter über gruffi auf, Mesh-Clients fallen auf ihr eigenes DNS zurück), der nächtliche Prebuild und das flake.lock-Update, der gruffi-Power-Watchdog | Hardware-Watchdog (60 s) bei hängendem Kernel; sonst vor Ort | AdGuard-Rückfall 2026-11-01; Watchdog-Resets 2026-11-02/03 (Vorfall, kein Test) |
| **tummi aus** | HostGone nach 10 min | HA-Push | Samba-Freigabe „Daten“ und ihr restic-Job | Vor Ort | nicht getestet |
| **Ein Remote-Uplink aus** | RemoteUplinkDown nach 30 min | HA-Push | Der Verkehr wechselt nach ~20 s auf den anderen Uplink (`keepalive 2 10`); kein Failover mehr übrig | Meist von selbst. Bekanntes Muster (#145): bis 2026-11-26 fiel uplink1 jede Nacht 22:55–03:05 aus; seitdem zweimal am Tag für ein paar Minuten, etwa 22:53–23:05 und 05:02–05:05, beide Uplinks zusammen etwa 2 Minuten, unter dem `for` der Alarme | Failover 2026-11-02 |
| **Beide Remote-Uplinks aus** | RemoteSiteUnreachable nach 10 min | HA-Push | Der Remote-Standort ist unerreichbar | Am Standort (ER7206) | Isolationstest 2026-11-02; Totalausfall nicht getestet |
| **Remote-Uplink flappt** | RemoteUplinkFlapping bei 4 neuen Sitzungen in 30 min, bleibt danach 15 min stehen | HA-Push | Wiederholte kurze Abbrüche von je ein paar Sekunden | Leitung beim Provider oder den ER7206 prüfen | Rückblick auf 2026-11-02 bis -15: hätte nie gefeuert |
| **Exporter aus / flappt** | TargetDown nach 15 min; TargetFlapping bei 3 Ausfällen in einer Stunde | HA-Push | Fehlende Metriken dieses Exporters; der Dienst selbst kann in Ordnung sein | Exporter oder Scrape neu starten | Rückblick: TargetFlapping hätte in zwei Wochen zweimal gefeuert, beide Male bei Arbeiten am Netz |
| **Host liefert nichts mehr** | HostGone nach 10 min | HA-Push | Alle Metriken des Hosts; die übrigen Alarme des Hosts sind unterdrückt | Je nach Host, siehe dessen Zeile | nicht getestet |
| **Kernel oder PID 1 hängt** | niemand: der Hardware-Watchdog setzt den Host zurück (60 s NUCs, 30 s VMs, softdog auf zummi) | – danach HostGone, wenn er nicht zurückkommt | Kurzer Ausfall, Neustart | Automatisch; HardwareWatchdogInactive, wenn systemd das Gerät nicht hält | zummi 2026-11-03; Ablauf mit `kill -SEGV 1` nicht ausgeführt |
| **Unit schlägt fehl** | UnitFailed nach ~5 min (Journal), auch zwischen Switches | HA-Push | Dieser Dienst | Beheben und deployen; der Alarm geht, wenn der Fehlschlag aus dem 30-min-Fenster fällt | Selbsttest beschrieben, Datum nicht festgehalten |
| **Nächtliches Upgrade scheitert** | NixosUpgradeStale nach 26 h (nicht bei Deploy-Hold) | HA-Push | Der Host bleibt auf der alten Generation; ein kaputter Boot legt ihn um 04:00 lahm | Provider-Konsole oder vor Ort; Rückfall auf die vorige Generation | nicht getestet |
| **Backup scheitert** | BackupRunFailed nach 5 min, BackupNotVerified nach 26 h, BackupBucketNoNewObject (aldrins Sicht) | HA-Push (nachts erst ab 06:00) | Kein neuer verifizierter Snapshot | restic-verified versucht es um 05:15 und 07:15 erneut | `just test-vm restic-verified`, Datum nicht festgehalten |
| **Platte voll** | DiskFull über 85 % für 15 min | HA-Push | Je nach Mount | Platz schaffen | nicht getestet |
| **Zertifikat nicht erneuert** | CertExpiring unter 21 Tagen (Datei), ServedCertExpiring unter 14 Tagen (ausgeliefert) | HA-Push | Noch nichts – erneuert wird ab 30 Tagen | ACME/deSEC prüfen; den Listener neu laden | nicht getestet |
| **Matter-Meldungen verworfen** | MatterReportsRejected 5 min nach einem einzelnen abgewiesenen Report (bleibt 30 min); MatterDevicesUnavailable nach 30 min | HA-Push (über HA, also nicht, wenn HA aus ist) | Bewegungs- und Türmeldungen erreichen HA nicht | Adresse in gruffis Matter-Regeln korrigieren (nixlab#46) | Vorfall 2026-11-14 |

### Lücken

- Home Assistant und der Internetanschluss zu Hause sind nur über healthchecks.io abgedeckt. Dessen Karenzzeit ist dort eingestellt, nicht in diesem Repository.
- Keine der Zeilen zum Alarmweg (grammi, HA, Mesh, Internet) ist Ende zu Ende geprobt.
- Der gruffi-Power-Watchdog schaltet noch nicht; scharf geht er erst nach einer Woche Trockenlauf und einer Probe (nixlab#177).
- Für den NetBird-Management-Server gibt es keinen eigenen Alarm.

Weiter mit: [just-Rezepte](#just-rezepte).

## just-Rezepte

| Rezept | Zweck |
| --- | --- |
| `just try <host>` | Aktuellen Themen-Branch auf einen Host deployen und ihn dort halten, bis der Branch gemergt ist ([Branch vor dem Merge testen](#branch-vor-dem-merge-auf-einem-host-testen)) |
| `just try-confirm <host> [minutes] [via]` | Wie `try`, rollt aber von selbst zurück, wenn der Host nicht innerhalb der Frist erreicht und bestätigt wird ([mit automatischem Zurückrollen](#mit-automatischem-zurückrollen-just-try-confirm)) |
| `just net-snapshot <host> [label]` / `net-diff <host> [vorher] [nachher]` | Snapshot des Netzzustands eines Hosts (Adressen, Routen, Regeln, DNS, NetBird-Allowlist) unter `.net-snapshots/` und sein normalisierter Diff ([Snapshot vorher und nachher](#snapshot-vorher-und-nachher-just-net-snapshot)) |
| `just release <host>` / `holds` | Halt ohne Merge aufheben / alle Halte anzeigen |
| `just reboot-zorlock` / `zorlock-authrestart-password` | zorlock jetzt mit Authenticated Restart neu starten (aus dem Heimnetz) / das Kennwort dafür in sops ablegen |
| `just test-vm [Name …]` | Die NixOS-VM-Tests (`checks.x86_64-linux`, je einer pro `tests/*.nix` mit Test-Driver), auf ursalia gebaut: alle oder nur die genannten; die Zeilen darunter sind die mit eigener Seite |
| `just test-vm restic-verified` | Erzwungene Backup-Fehler in einer Wegwerf-VM auf ursalia ([Wann ein Backup als erfolgreich gilt](#wann-ein-backup-als-erfolgreich-gilt)) |
| `just test-vm gw-remote-private-users` | gw-remote im User-Namespace in einer Wegwerf-VM auf ursalia: OpenVPN, nftables, WireGuard im Container, dann der Switch zurück ohne |
| `just test-vm forwarding` | Der Forward-Filter in Wegwerf-VMs auf ursalia: nichts von einem Nachbarn ins Overlay oder auf eine Container-Bridge ([Exit-Nodes](#netzwerk)) |
| `just testbed <App> [Kombination …]` | Die Kombinationen des Teststands für eine App (`legacyPackages.x86_64-linux.testbed.<app>`), auf tummi als `agent-test` gebaut: alle oder die genannten; jede Ausgabe hat eine `report.md` ([Eine App gegen OIDC-Provider, Proxies und Datenbanken testen](#eine-app-gegen-oidc-provider-proxies-und-datenbanken-testen)) |
| `just forward-probe <host>` | Live-Prüfung auf einem routenden Host: ein Namespace-Nachbar darf das Mesh nicht erreichen; nur zur Laufzeit, räumt auf |
| `just restore-test <host> [isolation]` | grammi, zummi oder sunni aus restic in eine Wegwerf-VM ohne Netz auf ursalia zurückholen und die RTO messen ([Restore testen](#restore-testen)) |
| `just check <host>` | `git pull` + `nixos-rebuild dry-activate` |
| `just secrets <host>` / `pull-secrets <host>` | Host-Secrets auf dem Host editieren und zurückholen |
| `just topology` | Topologie-Dashboard neu erzeugen (sonst schlägt `nix flake check` fehl) |
| `just inventory` | Das geprüfte Inventar mit allem Abgeleiteten anzeigen ([Inventar](#inventar)) |
| `just inventory-test` | `inventory.json` prüfen, die Tests der Validierung laufen lassen, Schema auf Aktualität prüfen |
| `just inventory-schema` | `inventory.schema.json` nach einer Formatänderung neu erzeugen |
| `just inventory-diagram` | Das Diagramm aller Felder auf [Inventar-Schema](#inventar-schema) nach einer Formatänderung neu erzeugen |
| `just inventory-collect [--force] [host …]` | SSH-Host-Keys, Interfaces (MAC, Medium, Link-Local) und Hardware (Hersteller, Modell, Produkt-ID, Seriennummer) von den Geräten in `inventory.json` holen – füllt Lücken und meldet Abweichungen; `--force` übernimmt die Werte des Geräts |
| `just services [--json]` | Was die Dienste des Inventars betreiben, aus den Host-Konfigurationen: Version, Lizenz, Sprache ([Software-Sicht](#software-sicht)) |
| `just sbom [host …]` | SBOM (CycloneDX, SPDX, CSV) des laufenden Systems jedes Hosts nach `sbom/` ([Software-Sicht](#software-sicht)) |
| `just wifi-qr [ssid]` | Ein WLAN von gruffi: SSID, PSK, Verschlüsselung und ein QR-Code zum Verbinden, aus `openwrt/gruffi/uci.nix` und dessen `secrets.yaml` (gibt den PSK aus); ohne SSID die Liste der WLANs |
| `just known-hosts` | `~/.ssh/known_hosts.nixlab` aus dem Inventar schreiben – für eine Workstation außerhalb dieses Repos; gusto bekommt die Schlüssel systemweit |
| `just netbird-plan` / `netbird-apply` | NetBird-Account ändern; apply schreibt auch `expected-peers.json` (committen, grammi deployen) und `admin-peers.json` (committen, aldrin und ursalia deployen) neu |
| `just netbird-proxy-certs` | Proxy-Diensten ohne Zertifikat eins holen und das Dashboard nachziehen (NetBird #7118); läuft am Ende von `netbird-apply` |
| `just netbird-key <host>` | Neuer Setup-Key für einen Host, 24 h Zeit zum Deployen – ein gezieltes `tofu apply` nur dieses Keys; Tofu zeigt den Plan und fragt vorher, wie bei jedem `netbird-key*`-Rezept |
| `just netbird-key-techo5` | Setup-Key für ein TECHO5-Gerät (Echo Show 8) in die Zwischenablage des Macs, nie ausgegeben; 24 h gültig, Schritte in `terraform/netbird/techo5.tf` |
| `just netbird-import` | Tofu-State aus dem Account neu aufbauen – nur nötig, wenn auch git ihn nicht hat ([Tofu-State](#tofu-state)) |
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
| `just desec-expiry` | Ablaufdaten der ACME-Tokens mit Laufzeit (ursalia, zorlock) nach `terraform/desec-tokens/acme-expiry.json` schreiben; läuft nach `desec-apply` und `desec-key` (committen, grammi deployen; Alarm DesecTokenExpiring 30 Tage vorher) |
| `just desec-plan [konto]` / `desec-apply [konto]` | Tofu für die Tokens eines deSEC-Kontos aus `terraform/desec-accounts.json` (Standard `homelab`, sonst `remote`) |
| `just desec-remote-adopt` | Einmal: die Tokens im deSEC-Konto des Remote anlegen (nur bei leerem State) |
| `just desec-dnscontrol-key [konto]` | DNSControl-Token eines deSEC-Kontos (nur dessen Zonen, `terraform/modules/desec-zone-token`) nach `dns/creds.sops.json`, unter dem Schlüssel `dnscontrolCreds` aus `terraform/desec-accounts.json` (`desec` für `homelab`, `desec_remote` für `remote`) |
| `just desec-ddns-key` | dyndns-Token des Heimanschlusses (nur dessen A und AAAA) nach `openwrt/gruffi/secrets.yaml` |
| `just gruffi-ddns-token` | Den dyndns-Token nach einer Rotation mit `just desec-ddns-key` auf das laufende gruffi bringen (von gusto, LAN oder Mesh) |
| `just dns-gen` | `dns/generated.js` aus den Host-Konfigurationen (`services.dnscontrol`) neu schreiben; danach `dns-preview`, `dns-push` |
| `just dns-check`, `just dns-preview`, `just dns-push` | DNSControl auf `dns/`: Offline-Prüfung, Vorschau, Push nach Rückfrage (Zugangsdaten per sops) |
| `just host-roles` | `lib/host-roles.json` aus den Host-Konfigurationen neu schreiben (Deploy-Art für `hosts`/`push_hosts` im `justfile`, NetBird-Setup-Key-Gruppe, Exit-Nodes und Namen nur im Mesh für `terraform/netbird`, Deploy-Key für `terraform/github`, Wartungsmodus für `maintenance_hosts`: `maintenance`, `maintenance-list`, `maintenance-token`); bei einem neuen Host danach `netbird-plan` und `github-key <host>` |
| `just public-addresses` | `lib/public-addresses.json` aus `lab.publicAddress` der Hosts neu schreiben (CrowdSec-Allowlist, Pinning der deSEC-Tokens); danach öffentliche VMs deployen und `desec-apply` |
| `just desec-names` | `terraform/desec-tokens/acme-names.json` aus der Flake neu schreiben (Namen, die jeder Token schreiben darf); danach `desec-apply` |
| `just nanokvm-mcp-key` | MCP-API-Key des NanoKVM Go+ verschlüsselt für ursalia ablegen (danach committen, ursalia deployen) |
| `just nanokvm-cert` | Selbstsigniertes Zertifikat des NanoKVM Go+ so holen, wie ursalia es sieht, und nach dem Vergleich pinnen (danach committen, ursalia deployen) |
| `just kvm-bridge setup\|start\|stop\|status\|log` | Claude-Code-Brücke zum NanoKVM Go+ auf ursalia: einmal einrichten, starten, stoppen, Zustand, Log |
| `just mac-diff [host]` / `mac-switch [host]` | Macs (Standard gusto, oder zorlock per SSH): zeigen, was ein Switch ändern würde (nvd, Homebrew entfernt/installiert), oder schalten mit Zusammenfassung – siehe [macOS-Hosts](#macos-hosts) |
| `just atuin-key-save` / `atuin-key-restore` | gustos Atuin-Schlüssel nach `hosts/gusto/atuin.yaml` (einmal, nach `atuin register`) bzw. nach einer Neuinstallation zurück nach `~/.local/share/atuin/key` (Modus 0600, überschreibt nichts); wird nie ausgegeben |
| `just apps [suche] [--host h]` / `just apps install\|uninstall <name>…` / `apps-list [host]` / `apps-rm <name> [host]` | Software eines Macs (`hosts/<host>/apps.json`): eine Runde aus Suchen in nixpkgs, Homebrew und App Store, Hinzufügen (nach Pin-Prüfung) und Entfernen, dann ein Switch und ein Commit; exakte Namen wie brew installieren oder deinstallieren; auflisten; einen Eintrag entfernen – auf gusto auch als `apps`, `apps-list`, `apps-rm` in jedem Ordner, siehe [Software auf den Macs](#software-auf-den-macs) |
| `just mac-upgrade` | Auf gusto: Homebrew-Pins aktualisieren, schalten, `brew upgrade`, NetBird-Version neben dem Mesh-Pin; `flake.lock` committen |
| `just builder-status` / `builder-up` / `builder-down` | aarch64-linux-Builder-VM auf zorlock: Zustand zeigen, vor Builds starten, sofort stoppen – optional, Builds starten sie und nach 15 Minuten Leerlauf stoppt sie; siehe [Für aarch64-linux bauen](#für-aarch64-linux-bauen) |
| `just upgrade-macos [host]` | Offene macOS-Updates eines Macs (Standard gusto, oder zorlock per SSH) installieren und neu starten; fragt nach dem Passwort des Eigentümers und vorher `[y/N]`. Bei zorlock nur, wenn seine LAN-Adresse von hier antwortet, danach wartet es, bis zorlock wieder im Mesh ist – siehe [macOS-Hosts](#macos-hosts) |
| `just container-bump <host> <name> [tag]` | Container-Image auf den Digest des neuesten Release-Tags (oder des angegebenen) in `hosts/<host>/container-images.json` pinnen; dann committen und deployen ([Container-Image aktualisieren](#container-image-aktualisieren)) |
| `just gc <host>` | Nächtliche Garbage Collection jetzt starten (behält die letzten 10 Generationen) |
| `just docs` | Diese Doku bauen: private PDFs (de/en, nur lokal, gitignored) und die anonymisierte öffentliche Fassung (README, PDFs, Site-Quellen, Module) in `public-docs/` (Clone von `nixlab-docs`, gitignored), dort committet und gepusht; GitHub baut daraus die Site |
| `just docs-serve` | Private Site mit echten Werten lokal bauen und unter `http://127.0.0.1:8000` zeigen |

Rezepte, die sops brauchen, bekommen den age-Key der Workstation über `SOPS_AGE_KEY_CMD` aus 1Password. Auf gusto setzt home-manager die Variable, und `op` entsperrt über die 1Password-App (Touch ID); sops, tofu und age kommen aus der devShell (direnv im Checkout). Ohne diese Einrichtung:

```bash
eval $(op signin) && export SOPS_AGE_KEY_CMD='op read "op://<vault>/<item>/password"' && just netbird-plan
```

Weiter mit: [Troubleshooting](#troubleshooting).

## Troubleshooting

- Nach einem `nixos-rebuild` sagt `systemctl --failed` nichts über die Vergangenheit – der Switch räumt Failed-States ab. Stattdessen `journalctl -u <unit>`.
- Mesh weg (grammi ausgefallen, gusto nicht im Mesh): root auf aldrin, grammi und zummi (öffentliche Adresse) über den admin-Sprung, `ssh -i ~/.ssh/pub/<host>.homelab.example.pub -J admin@<host>.homelab.example root@<eigene nb-mesh-Adresse>`; nach einem Neustart während des Ausfalls nur die Provider-Konsole mit `just root-password-show <host>` – siehe [Notzugang](#netzwerk).
- Netz eines NixOS-Hosts (systemd-networkd seit #664): `networkctl` listet die Links – verwaltete `routable (configured)`, `nb-mesh`, `ve-*`, `podman*` absichtlich `unmanaged`; `networkctl status <if>` zeigt Adressen, Routen und die `.network`-Datei, `journalctl -u systemd-networkd` den Verlauf. Routen und Policy-Regeln von NetBird sind fremder Zustand, den networkd in Ruhe lässt (`ManageForeign* = false`). Das Netz nur mit `just try-confirm <host> 10 rollback=reboot` ändern ([Branch vor dem Merge testen](#branch-vor-dem-merge-auf-einem-host-testen)); kommt ein Host nicht zurück, im Boot-Menü die vorige Generation, dann Provider-Konsole (VMs) oder lokale Konsole (NUCs).
- Tofu-Rezepte verweigern den Lauf gegen leeren State, damit keine zweite `servers`-Gruppe oder Token-Garnitur entsteht.
- WLAN auf tummi: `iw dev wlo1 link` zeigt Band, Signal und PHY-Modus. Das 5-GHz-Netz des Routers liegt auf Kanal 36–48 ohne DFS mit 100 TU Beacon-Intervall; Band, Signal, Raten und PHY-Modus gehen auch an VictoriaMetrics (node_exporter-Collector `wifi` plus `wifi_link_*`), Grafana-Dashboard „Homelab / Wi-Fi“.
- Nach einem Netzwechsel kann NetBird minutenlang an einem toten P2P-Weg festhalten und trotzdem `Connected` zeigen (gesehen auf ursalia, 2026-10-19). Abhilfe: `systemctl restart netbird-mesh` auf dem Host; bei totem Mesh auf aldrin, grammi und zummi über den admin-Sprung, auf den Heim-Hosts (ursalia, tummi) nur aus dem Heim-LAN oder vor Ort.
- Ein Proxy-Dienst hängt im NetBird-Dashboard bei „Issuing certificate…“ oder liefert von außen einen TLS-Fehler („internal error“): `just netbird-proxy-certs` – fragt die Namen ohne Zertifikat von außen ab und startet `netbird-proxy` auf grammi neu (NetBird-Diskussion #7118). Läuft auch am Ende von `just netbird-apply`.
- Ein Host ist ohne Shutdown im Journal neu gestartet: im vorigen Boot nach dem Hardware-Watchdog suchen, `journalctl -b -1 -k | grep -i watchdog` („watchdog did not stop!“ heißt, ein Prozess hat ihn scharf geschaltet und ohne Magic Close losgelassen). Wo `services.hardwareWatchdog` an ist, hält systemd das Gerät, jeder andere Prozess bekommt EBUSY; `fuser -v /dev/watchdog0` zeigt den Halter, `wdctl` den Timeout. Test: `kill -SEGV 1` muss den Host innerhalb eines Timeouts zurücksetzen (#117).

Weiter mit: [Netzwerk & Zugriff](#netzwerk--zugriff).

## Netzwerk & Zugriff

Das NetBird-Mesh, DNS, der Reverse Proxy und wer was erreichen darf.

<div class="grid cards" markdown>

-   **Lernen**: Schritt für Schritt, baut auf dem vorigen Tutorial auf

    ---

    - [4. Den Dienst hinter SSO und Proxy stellen](#tutorial-4-den-dienst-hinter-sso-und-proxy-stellen)

-   **Machen**: eine Aufgabe, ihre Schritte

    ---

    - [Öffentliche DNS-Records anlegen](#öffentliche-dns-records-anlegen)
    - [Zertifikat für eine Shelly-Steckerleiste](#zertifikat-für-eine-shelly-steckerleiste)
    - [Zertifikat für das LuCI eines OpenWrt-Geräts](#zertifikat-für-das-luci-eines-openwrt-geräts)

-   **Verstehen**: warum es so gebaut ist

    ---

    - [Netzwerk](#netzwerk)
    - [Zugriff](#zugriff)
    - [Standort-Gateway: Remote](#standort-gateway-remote)
    - [Web Application Firewall](#web-application-firewall)
    - [Web-Grundlage: Header, Standard-Server, vHosts](#web-grundlage-header-standard-server-vhosts)
    - [Post-Quanten-Kryptografie](#post-quanten-kryptografie)

-   **Nachschlagen**: Fakten zum Nachschlagen

    ---

    - [---](#lagekarte)
    - [Mesh-Flüsse](#mesh-flüsse)

</div>

Weiter mit: [Tutorial 4: Den Dienst hinter SSO und Proxy stellen](#tutorial-4-den-dienst-hinter-sso-und-proxy-stellen).

## Tutorial 4: Den Dienst hinter SSO und Proxy stellen

Der Dienst aus Tutorial 3 ist nur fürs Mesh. Um ihn von außen zu erreichen, bekommt er einen öffentlichen Eingang: einen Reverse Proxy auf Port 80, der nach einer Anmeldung fragt, bevor er eine Anfrage weitergibt. Der Dienst selbst bleibt, wo er ist, auf Port 8080, nur im Mesh.

### Der Proxy

```nix title="lab/hosts/demo/proxy.nix"
# The public entrance: nginx on port 80 in front of the service, with a login.
{
  services.nginx.virtualHosts."demo.lab.example" = {
    default = true;
    listen = [
      {
        addr = "0.0.0.0";
        port = 80;
      }
    ];
    basicAuth.tutor = "practice-password";
    locations."/".proxyPass = "http://127.0.0.1:8080";
  };
  networking.firewall.allowedTCPPorts = [ 80 ];
}
```

```nix title="lab/hosts/demo/default.nix"
# demo: the first host of the practice lab.
{
  imports = [
    ./hardware-configuration.nix
    ./hello.nix
    ./proxy.nix
  ];
  networking.hostName = "demo";
  environment.etc."lab-release".text = "demo, deployed from the practice lab\n";
  system.stateVersion = "26.11";
}
```

```bash title="admin"
git add hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
git commit -qm "demo: public entrance with a login"
```

### Ausprobieren

Ohne Anmeldung antwortet der Proxy mit 401, mit Anmeldung gibt er die Anfrage an den Dienst weiter:

```bash title="admin"
test "$(curl -s -o /dev/null -w '%{http_code}' http://demo/)" = 401
curl -fsS -u tutor:practice-password http://demo/
```

> **Im Test nachgestellt**
>
> Der Test hat kein Pocket ID, deshalb steht ein Passwort (HTTP Basic Auth) für die Anmeldung, und es liegt im Klartext im Repository, was Tutorial 5 behebt. In nixlab ist der öffentliche Eingang der Reverse Proxy von NetBird auf grammi: Ein Dienst auf grammi bekommt einen Eintrag in `hosts/grammi/proxy-services.json` mit den Pocket-ID-Gruppen, die ihn nutzen dürfen, ein Dienst auf einem anderen Host eine Ressource in `terraform/netbird/reverse-proxy.tf`, und der Proxy schickt alle anderen zur Anmeldeseite von NetBird, die über Pocket ID anmeldet ([Neuen Dienst veröffentlichen](#neuen-dienst-veröffentlichen), [Zugriff](#zugriff)).

Weiter mit: [Tutorial 5: Ein Secret anlegen und rotieren](#tutorial-5-ein-secret-anlegen-und-rotieren).

## Öffentliche DNS-Records anlegen

Die öffentlichen Zonen (`homelab.example`, `personal.example`, `family.example`, `short.homelab.example`) liegen bei deSEC und werden aus `dns/` mit DNSControl geschrieben. Ein Teil der Records entsteht aus den Host-Konfigurationen (`dns/generated.js`, seit admin/nixlab#839), der Rest steht von Hand in `dns/dnsconfig.js`. Zuerst entscheiden, wohin ein neuer Record gehört.

### Wohin gehört der Record?

| Der Name … | Wohin | Beispiel |
| --- | --- | --- |
| ist ein Dienst auf einem Host, in dessen Domain | `lab.dnsAliases."<fqdn>"` in der Konfiguration des Hosts (CNAME auf den Host) | `s3.aldrin.homelab.example` in `hosts/aldrin/garage.nix` |
| gehört zu einem Host, ist aber kein CNAME in seiner Domain (Apex, andere Zone, TXT, MX …) | `services.dnscontrol.records` in der Konfiguration des Hosts | `short.homelab.example` A/AAAA in `hosts/aldrin/shortener.nix` |
| ist ein Dienst hinter dem NetBird-Reverse-Proxy | `hosts/grammi/proxy-services.json` bzw. `terraform/netbird/proxy-names.json` | siehe [Neuen Dienst veröffentlichen](#neuen-dienst-veröffentlichen) |
| gehört zu keinem Host (Verifizierungs-TXT, Delegation, fremder Dienst) | von Hand in `dns/dnsconfig.js` | Nabu Casa `home`, `dyn` |

Die A/AAAA-Records eines Hosts selbst kommen aus `lab.publicAddress` (`modules/dns-lab.nix`) und brauchen keinen eigenen Eintrag. CAA-Records ebenfalls nicht: Sie entstehen aus `services.acmeCaa.clients` (`modules/dns-caa.nix`).

Faustregel: Verschwindet der Record, wenn der Host oder Dienst verschwindet, gehört er in die Konfiguration des Hosts. Nur was zu keinem Host gehört, kommt in `dnsconfig.js`.

### Ein Name für einen Dienst auf einem Host

In der Konfiguration des Hosts, zum Beispiel `hosts/aldrin/garage.nix`:

```nix
lab.dnsAliases."s3.aldrin.homelab.example" = { };
# oder mit eigener TTL:
lab.dnsAliases."s3.aldrin.homelab.example".ttl = 3600;
```

Daraus wird `CNAME("s3.aldrin", "aldrin")` in `homelab.example`. Der Name muss in `networking.domain` des Hosts liegen, sonst schlägt eine Assertion fehl.

### Andere Records eines Hosts

Alles, was kein CNAME in der Domain des Hosts ist, über `services.dnscontrol.records` (Option aus `admin/nixos-dnscontrol`). Beispiel aus `hosts/aldrin/shortener.nix`, die Apex einer eigenen Zone auf die öffentliche Adresse des Hosts:

```nix
services.dnscontrol.records = [
  {
    zone = "short.homelab.example";
    name = "@";
    type = "A";
    value = config.lab.publicAddress.ipv4;
  }
];
```

Felder: `zone` (muss in `dnsconfig.js` mit `D()` angelegt sein), `name` (relativ zur Zone, `@` für die Apex), `type`, `value` (Ziel ohne Punkt am Ende ist relativ zur Zone), bei MX `priority`, optional `ttl`. Werte aus der Konfiguration ableiten, nicht abschreiben.

### Records, die zu keinem Host gehören

Direkt in `dns/dnsconfig.js`, im `D()`-Block der Zone, vor `END`:

```js
D("homelab.example", REG_HOSTINGDE,
	// ...
	TXT("_github-pages-challenge-admin", "abc123"),
	CNAME("status", "stats.uptimerobot.com."),
END);
```

Ein Ziel außerhalb der Zone braucht den Punkt am Ende. Kurzer Kommentar darüber, wofür der Record ist – bei Verifizierungs-TXTs vor allem, für welchen Dienst, damit er später gefunden und gelöscht werden kann.

### Zertifikate für Namen in der Zone eines anderen Kontos

Das deSEC-Token eines Hosts gehört zu einem Konto (`terraform/desec-accounts.json`); lego nimmt ein Token pro Host. Ein Zertifikatsname in einer Zone eines anderen Kontos – aldrins `mta-sts.remote.example` im Konto des Remote (admin/nixlab#623) – braucht keinen Handgriff: `modules/acme.nix` delegiert die Challenge in den eigenen Namen des Hosts (`dns01.delegation`, `modules/dns01-names.nix`):

```
_acme-challenge.mta-sts.remote.example  CNAME  _acme-challenge.mta-sts.remote.example.aldrin.homelab.example.
```

Den CNAME erzeugt `just dns-gen`, das TXT am Ziel kommt mit `just desec-names` und `just desec-apply` in den Bereich des Host-Tokens; lego folgt dem CNAME. Der CAA-Pin bleibt unberührt: Er sitzt am Ende der CNAME-Kette des Namens selbst (`aldrin.homelab.example`). Löscht der Inhaber des anderen Kontos den CNAME, scheitert die Erneuerung dieses Namens (der Alarm für ablaufende Zertifikate meldet das) – so sperrt er den Host auch aus.

### Ablauf

1. Record anlegen wie oben.
2. Nur bei Records aus der Konfiguration: `just dns-gen` schreibt `dns/generated.js` neu.
3. Prüfen: `just dns-check` (offline) und `nix build .#checks.aarch64-darwin.dnsconfig .#checks.aarch64-darwin.dns-records` – `dns-records` schlägt fehl, solange `generated.js` nicht aktuell ist.
4. Committen, PR, mergen (`just merge <branch>`).
5. Im Hauptcheckout auf `main`: `just dns-push`. Es zeigt erst die Vorschau (dieselbe wie `just dns-preview`) und fragt dann. Nur bestätigen, wenn die Vorschau genau die erwarteten Änderungen zeigt.

Ein Host-Deploy ist für DNS nicht nötig; die Records gehen nur über `just dns-push` raus.

### Wenn die Prüfung `dnsconfig` fehlschlägt

```text
nixos-dnscontrol: records written by hand break the CAA placement:
  healthlog.homelab.example CNAME …: … - assumed for CAA of …
```

Die CAA-Pins werden ans Ende der CNAME-Kette jedes Namens gelegt. Dafür nimmt der Generator an, dass unter den Namen, die er kennt, nichts von Hand steht. Ein handgeschriebener CNAME oder Wildcard auf einen solchen Namen würde die Pins an die falsche Stelle bringen und Zertifikate verhindern. Lösung: den Record nicht in `dnsconfig.js` schreiben, sondern in die Konfiguration des Hosts (`lab.dnsAliases` oder `services.dnscontrol.records`) – dann sieht der Generator ihn.

### Record entfernen

Zeile in `dnsconfig.js` bzw. Option in der Host-Konfiguration löschen, dann wie oben (`just dns-gen` bei Records aus der Konfiguration). `just dns-push` zeigt die Löschung als `DELETE …`. Beispiel: die alte `_tailscale-challenge`-TXT, entfernt mit admin/nixlab#854.

Weiter mit: [Zertifikat für eine Shelly-Steckerleiste](#zertifikat-für-eine-shelly-steckerleiste).

## Zertifikat für eine Shelly-Steckerleiste

`shelly-strip-og-flur` (Flur 1. OG, Name `shelly-strip-og-flur.homelab.example`) ist für ein Let's-Encrypt-Zertifikat von `services.shelly-cert-push` auf ursalia vorbereitet (nixlab#386), hat aber noch keins. **Jede Erneuerung startet die Leiste neu**, und ihre Ausgänge versorgen homeassistant, die Hue-Bridge, ursalia selbst (Ausgang 1), gruffi (2) und glasfasermodem-2 (3). Darum ein Wartungsfenster, von Hand gestartet: Der Geräteeintrag `og-flur` steht bis dahin **nicht** in `hosts/ursalia/shelly-cert-push.nix` (das Modul hat keinen Schalter pro Gerät, ein eingetragenes Gerät erneuert der nächste Timerlauf).

Entscheidung 2026-12-11: `enhanced_security` wird auch für diese Leiste eingeschaltet, wie bei der ersten (ohne Werksreset nicht rückgängig zu machen; zuerst blieb es wegen der Rolle der Leiste aus). Port 80 antwortet dann mit 307 auf `https://<Name>/`, und `web.http` wird `redirect`. Das Tool setzt es nur beim Einspielen eines Zertifikats, die Leiste bekommt es also mit einer erzwungenen Erneuerung (`renew -force -device og-flur`, ein zweiter Neustart).

### Schon vorbereitet

Inventar-Service `shelly-strip-og-flur-web` (der A-Record auf 203.0.113.19 auf gruffi, `just gruffi-dns-apply`), der Name in `terraform/desec-tokens/acme-names.json` (`just desec-apply`), die Allow-Liste des dns01proxy-Kontos `shelly` auf grammi, der CAA-Pin auf das Produktions-ACME-Konto (`just dns-push`), gruffis Firewall-Regel ursalia → Leiste auf tcp 80 und 443 (aus denselben Services abgeleitet, `lib/shelly-strip-services.nix`).

### Fenster

Vorher, im Terminal mit dem YubiKey (Ghostty):

```bash
ssh ursalia 'sudo systemctl stop shelly-cert-push.timer'
```

1. Den PR mergen, der den Geräteeintrag ergänzt (`name = "og-flur"`, Adresse aus dem Inventar, `hostnames = [ "shelly-strip-og-flur.homelab.example" ]`, `renew.enhanced_security` und `set-auth` bleiben aus), ursalia deployen. Der Timer bleibt gestoppt.
2. Zuerst nur lesen (kein Push, kein Neustart):

```bash
ssh ursalia 'sudo $(systemctl cat shelly-cert-push | sed -n "s/^ExecStart=//p") -dry-run -device og-flur'
```

   Der Befehl hängt die Flags an den `ExecStart` der Unit an (Binary und Konfig im Store) und läuft als root; ein Trockenlauf ändert nichts und fragt die CA nie.
3. In einem zweiten Fenster beobachten: `ping` auf ursalia, gruffi und homeassistant.
4. Der echte Lauf über `systemd-run`, damit er einen abgerissenen SSH-Zugang übersteht (ursalia hängt an Ausgang 1 dieser Leiste und kann beim Relais kurz weg sein):

```bash
ssh ursalia 'sudo systemd-run --unit=shelly-cert-og-flur --property=Type=oneshot systemctl start shelly-cert-push.service'
```

   Der Dienst erneuert jedes Gerät ohne gültiges Zertifikat; braucht nur diese Leiste eins, ist sie es. Mit `journalctl -u shelly-cert-push -f` mitlesen.
5. Danach: `shelly-cert-push status`, TLS über den Namen (`curl -sv https://shelly-strip-og-flur.homelab.example/rpc/Shelly.GetStatus` muss verifizieren), alle vier Ausgänge an, die Home-Assistant-Entitäten der Leiste verfügbar, die `ShellyCert*`-Alarme auf grammi ruhig.
6. Timer wieder starten: `ssh ursalia 'sudo systemctl start shelly-cert-push.timer'`.

Danach in einem Folge-PR: `web.http` von `shelly-strip-og-flur` auf `redirect` mit neuem `gap`-Text (wie bei der ersten Leiste). Fallstricke aus dem ersten Fenster: grammi **vor** dem ersten Lauf deployen (sonst antwortet die Allow-Liste mit 403, es wird nichts angefasst), und ein Deploy von ursalia startet den Timer wieder – gleich nach dem Switch erneut stoppen.

### Rückweg

`shelly-cert-push remove -device og-flur` nimmt das Zertifikat von der Leiste (zweiter Neustart), danach den Geräteeintrag wieder entfernen.

### Wenn ursalia nicht zurückkommt

Der Strom an Ausgang 1 bleibt über den Neustart an (`initial_state` restore_last, alle Ausgänge an). Ist ursalia nach einigen Minuten nicht wieder da: `gruffi-power-watchdog` ist nur ein Trockenlauf, also die Seite der Leiste selbst öffnen (`http://203.0.113.19/`, aus dem privaten Netz oder dem Mesh) und die Ausgänge von Hand schalten.

Weiter mit: [Netzwerk](#netzwerk).

## Zertifikat für das LuCI eines OpenWrt-Geräts

Das LuCI der OpenWrt-Geräte im Verwaltungsnetz (APs, Switches) bekommt ein Let's-Encrypt-Zertifikat von ursalia (nixlab#389). Die Geräte betreiben keinen ACME-Client: `hosts/ursalia/luci-cert-push.nix` bestellt je Gerät ein Zertifikat über dns01proxy auf grammi und schiebt es per SSH hinein. Die Namen sind die Gerätenamen unter der Lab-Domain (`ap-dachboden.homelab.example`), nur von gruffis dnsmasq beantwortet; sie stehen in den CT-Logs.

### So funktioniert es

- **Bestellung:** `security.acme.certs.<Name>` auf ursalia, mit legos `httpreq`-Provider gegen `https://acme.homelab.example:8446` (dns01proxy-Konto `luci`, nur für die Gerätenamen erlaubt). Es ist ursalias eigenes ACME-Konto, sein CAA-Pin deckt die Namen also schon ab. Ursalias deSEC-Token wird nicht größer: Die Zertifikate nutzen den Provider `desec` nicht.
- **Push:** Der Textfile-Writer `luci-cert-push` läuft alle 6 Stunden. Er vergleicht das Zertifikat, das ursalia hält, mit dem, das das Gerät auf 443 ausliefert. Weichen sie ab, schickt er Kette und Schlüssel per SSH an den erzwungenen Befehl `/usr/libexec/luci-cert-install` (`openwrt/luci-cert-install.sh`); der schreibt uhttpds Zertifikatsdateien (`uhttpd.main.cert` und `.key`, standardmäßig `/etc/uhttpd.crt` und `.key`) und startet uhttpd neu. Ein Werksreset oder ein neues Image wird vom nächsten Lauf repariert.
- **Der SSH-Schlüssel** ist in der `authorized_keys` des Geräts eingeschränkt (`restrict,command=...`, `openwrt/ap/gen-files.sh`): Er kann ein Zertifikat installieren und sonst nichts. Der Host-Key des Geräts ist aus dem Inventar festgenagelt.
- **Zugriff:** gruffis Firewall-Regeln ursalia → Gerät auf tcp 22 und 443 (aus denselben Inventar-Diensten). Der Proxy ist über die NetBird-Policy `shelly-runner-acme` erreichbar, die ursalia abdeckt.
- **Metriken und Alarme:** `nixlab_luci_cert_push_synced`, `_push_success`, `_not_after_timestamp_seconds`; Alarm `LuciCertNotSynced`. Die Erneuerung des Zertifikats selbst überwacht `CertExpiring`, einen stillen Timer `TextfileWriterStale`.

### Ein neues Gerät

1. Inventar: ein Dienst `luci-<Host>-web` mit einem `lan`-Endpunkt (dem Namen) und `"hosts": ["<Host>"]`; der Host braucht `sshHostKeys` und eine feste IPv4-Adresse.
2. `just desec-names` (der Name kommt in grammis Token), `just desec-apply`, `just dns-gen` (der CAA-Pin), `just dns-push`, `just gruffi-dns-apply` (der A-Record).
3. grammi (Allow-Liste des Kontos), gruffi (Firewall-Regeln) und ursalia ausrollen.
4. Das Gerät braucht den Installer und den öffentlichen Schlüssel des Runners: ein neues Image (nur für die Access Points: `openwrt/ap/gen-files.sh` legt `/usr/libexec/luci-cert-install` und die `authorized_keys`-Zeile an; `openwrt/gs1900-8hp/gen-files.sh` tut das nicht, Switches brauchen vorerst den manuellen Weg) oder von Hand: `openwrt/luci-cert-install.sh` nach `/usr/libexec/luci-cert-install` kopieren (Modus 755) und `restrict,command="/usr/libexec/luci-cert-install" <Inhalt von hosts/ursalia/luci-cert-push.pub>` in `/root/.ssh/authorized_keys` eintragen.
5. Prüfen: `systemctl start luci-cert-push` auf ursalia, dann verifiziert `curl -sv https://<Name>/`, und `nixlab_luci_cert_push_synced` ist 1.

### Erste Einrichtung

`just luci-cert-push-setup` erzeugt das Proxy-Passwort und den SSH-Schlüssel und schreibt `hosts/ursalia/luci-cert-push.yaml`, `hosts/ursalia/luci-cert-push.pub` und `hosts/grammi/dns01proxy-luci.yaml`. Solange die erste Datei fehlt, tut das ursalia-Modul nichts. Danach: grammi ausrollen (das Konto), `just dns-gen` und `just dns-push` (der CAA-Pin zuerst), ursalia ausrollen.

Weiter mit: [Netzwerk](#netzwerk).

## Netzwerk

- **NetBird-Mesh** (`192.0.2.0/24` und `2001:db8:203:0::/64`, Peer-Namen unter `peer.homelab.example`): Control Plane auf grammi, Login über Pocket ID. Private Range (RFC 1918) statt CGNAT, weil tailscaled Pakete aus 100.64/10 verwarf, solange beide Clients parallel liefen; ein Umnummerieren würde heute jeden Peer verschieben.
- **Gruppen:** `servers` (alle Hosts außer cuckoosegg), `hackspace-devices`, `remote-devices` (gw-remote, [Standort-Gateway](#standort-gateway-remote)), `admin-workstations` (MacBook), dazu Personengruppen aus Pocket ID.
- **Heim-LAN** (`198.51.100.0/24`): Route über ursalia (Metrik 100), die beiden Apple TVs als Rückfall (Gruppe `home-routers`, Metrik 200, eigener Setup-Key per `just netbird-router-key`, keiner Person zugeordnet, in keiner Policy); für Gruppe `home-lan`, nicht für Geräte, die schon zu Hause sind (Posture-Check `not-at-home`). Rosenpass ist im ganzen Mesh dauerhaft aus (seit 2026-10-24, upstream abgekündigt, siehe [macOS-Hosts](#netbird-auf-den-beiden-macs)); „Quantum-Resistance“ in der App der Apple TVs gehört ebenfalls aus.
- **Reiserouter** (Mudi 7, GL.iNet GL-E5800): Peer `mudi7`, Gruppe `travel-routers`, eigener Setup-Key per `just netbird-key-mudi7`, keiner Person zugeordnet und vorerst in keiner Policy. Das OpenWrt-Paket liefert nur NetBird 0.24.3; das Binary wird von Hand gegen das `linux_arm64`-Release in der Mesh-Version getauscht (`terraform/netbird/travel-router.tf`).
- **TECHO5** (Echo Show 8 mit der TECHO5-Firmware, vorerst das Testgerät „TECHO5 Test“): Gruppe `techo5`, eigener Setup-Key per `just netbird-key-techo5`, einzufügen auf der Setup-Seite des Geräts (Network → NetBird), keiner Person zugeordnet. Home Assistant erreicht die ESPHome-API (TCP 6053), `admin-workstations` Setup-Seite (TCP 8181), SSH und Ping; mehr lässt die Firewall von TECHO5 aus dem Mesh ohnehin nicht herein, DNS und Routen aus dem Mesh nimmt das Gerät nicht an. Als oft ausgeschaltetes Testgerät nicht in den erwarteten Peers gezählt (`terraform/netbird/techo5.tf`).
- **Anbindung von ursalia:** seit 2026-11-02 per 2,5G-Kabel (`enp46s0`, `hosts/ursalia/lan.nix`) ins Hauptnetz des Heim-LANs, DHCP ohne Reservierung. Das WLAN (Intel AX211, `modules/home-wifi.nix`) ist aus: Am Flint 4 scheiterte die Anmeldung, weil das 5-GHz-Netz SAE H2E ankündigt und wpa_supplicant dafür die Passphrase in der eigenen Konfiguration braucht, die per `ext_password` aber nicht dort steht („SAE: Could not find PT for group 19“). Ein WLAN als Reserve neben dem Kabel ist bewusst weggelassen: Beide Verbindungen gleichzeitig aktiv hat NetBird auf der M720q schlecht vertragen.
- **Anbindung von zorlock:** ebenfalls WLAN (`en1`, Broadcom); `hosts/zorlock/wifi.nix` stellt sicher, dass `homelab` als bevorzugtes Netz eingetragen ist (`networksetup`, fügt nur hinzu, Passwort per sops in `hosts/zorlock/wifi.yaml`). nix-darwin hat kein WLAN-Modul; die Bandwahl bleibt bei macOS.
- **Exit-Nodes und IPv6:** aldrin und zummi als Exit-Nodes für die Gruppe `exit-nodes`; das Mesh ist Dualstack (`2001:db8:203:0::/64`) – siehe [Exit-Nodes & IPv6](#exit-nodes--ipv6).
- **Hackspace:** Route über cuckoosegg für `hackspace-access`. cuckoosegg selbst darf nur grammis Ingest (TCP 8437, vmauth: nur schreiben, nur als es selbst) erreichen und nur vom MacBook per SSH erreicht werden.
- **Hackspace-Namen pro Gerät:** Die Domain-Resource `hackspace-names` (`*.internal.hackspace.example`, seit 2026-11-13) gibt `hackspace-access`-Geräten außerhalb des Hackspaces die interne Sicht des Hackspace-Routers: A-Records und ULAs statt nur öffentlicher GUAs. Der NetBird-Client schickt die Anfragen an den DNS-Forwarder auf cuckoosegg und routet jede Antwort-Adresse, IPv4 wie IPv6, über cuckoosegg. Standardmäßig ausgewählt; abschalten im Networks-Menü oder mit `netbird networks deselect hackspace-names`, dann gilt wieder die öffentliche Sicht. Im Hackspace selbst greift der Posture-Check `not-in-hackspace`. Die Apex `internal.hackspace.example` bleibt öffentlich. cuckoosegg nimmt DNS nur per DHCPv4 vom Hackspace-Router an, nicht aus Router Advertisements – ein zweites Gerät in VLAN 10 kündigt sich dort als DNS-Server an und liefert keine A-Records.
- **Notzugang bei totem Mesh** (grammi weg, gusto aus dem Mesh): für die Hosts mit öffentlicher Adresse (aldrin, grammi, zummi) über admin auf dem öffentlichen Namen des Hosts zu seiner eigenen Mesh-Adresse springen, `ssh -i ~/.ssh/pub/<host>.homelab.example.pub -J admin@<host>.homelab.example root@<eigene nb-mesh-Adresse>` (die Adresse: `ip -4 -o addr show dev nb-mesh` als admin). root kommt hinein, weil die Verbindung auf der Mesh-Adresse ankommt (`modules/ssh.nix`); ein funktionierendes Mesh braucht es nicht, nur die Adresse noch auf `nb-mesh` – also nicht nach einem Neustart während des Ausfalls. Dann: Provider-Konsole (realtox: aldrin, grammi; IONOS: zummi) mit dem root-Passwort aus `just root-password-show <host>`. Beides am 2026-11-15 geprobt. Tailscale, der frühere Notzugang, ist seit [nixlab#360](https://github.com/admin/nixlab/issues/360) weg.

### Exit-Nodes & IPv6

aldrin und zummi sind Exit-Nodes: Ein Client kann seinen gesamten Verkehr, IPv4 und IPv6, durch einen der beiden schicken und erscheint im Internet dann mit dessen öffentlicher Adresse. Die beiden stehen bei verschiedenen Providern (realtox in Düsseldorf, IONOS in Berlin), daher zwei getrennte Routen statt einer HA-Route – der Client wählt den Ausgang. Konfiguration: `terraform/netbird/exit-nodes.tf` (Routen, Policy) und `modules/netbird-exit-node.nix` (Hosts); welche Hosts Routen bekommen, folgt aus `services.netbirdExitNode.enable` über `lib/host-roles.json`.

<figure class="nx-diagram">
<svg viewBox="0 0 680 420" role="img" aria-label="Ein Client der Gruppe exit-nodes schickt seinen gesamten IPv4- und IPv6-Verkehr durch den NetBird-Tunnel entweder an aldrin oder an zummi; der Exit-Node maskiert ihn auf seine öffentlichen Adressen bei realtox bzw. IONOS" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-teal rect{fill:#e1f5ee;stroke:#0f6e56}.nx-teal .nx-t{fill:#04342c}.nx-teal .nx-s{fill:#0f6e56}.nx-blue rect{fill:#e6f1fb;stroke:#185fa5}.nx-blue .nx-t{fill:#042c53}.nx-blue .nx-s{fill:#185fa5}.nx-coral rect{fill:#faece7;stroke:#993c1d}.nx-coral .nx-t{fill:#4a1b0c}.nx-coral .nx-s{fill:#993c1d}</style>
<text class="nx-t" x="16" y="24">Exit-Nodes: ein Client, zwei Ausgänge</text>
<text class="nx-s" x="16" y="42">Der Client wählt einen der beiden, v4 und v6 immer zusammen</text>
<text class="nx-s" x="86" y="72" text-anchor="middle">Client</text>
<text class="nx-s" x="266" y="72" text-anchor="middle">NetBird-Mesh</text>
<text class="nx-s" x="446" y="72" text-anchor="middle">Exit-Node</text>
<text class="nx-s" x="596" y="72" text-anchor="middle">Internet als</text>
<path class="nx-line" d="M156 180 H176"/><path class="nx-line" d="M170 176 L176 180 L170 184"/>
<path class="nx-line" d="M356 180 H366 V120 H376"/><path class="nx-line" d="M370 116 L376 120 L370 124"/>
<path class="nx-line" d="M366 180 V240 H376"/><path class="nx-line" d="M370 236 L376 240 L370 244"/>
<path class="nx-line" d="M516 120 H528"/><path class="nx-line" d="M522 116 L528 120 L522 124"/>
<path class="nx-line" d="M516 240 H528"/><path class="nx-line" d="M522 236 L528 240 L522 244"/>
<a data-target="exit-nodes-use" tabindex="0" role="link" class="nx-teal"><rect x="16" y="145" width="140" height="70" rx="8" stroke-width="1"/><text class="nx-t" x="86" y="168" text-anchor="middle">Client</text><text class="nx-s" x="86" y="185" text-anchor="middle">Gruppe exit-nodes</text><text class="nx-s" x="86" y="202" text-anchor="middle">App oder CLI</text></a>
<a data-target="mesh-ipv6" tabindex="0" role="link" class="nx-gray"><rect x="176" y="135" width="180" height="90" rx="8" stroke-width="1"/><text class="nx-t" x="266" y="159.5" text-anchor="middle">WireGuard-Tunnel</text><text class="nx-s" x="266" y="176.5" text-anchor="middle">192.0.2.0/24</text><text class="nx-s" x="266" y="193.5" text-anchor="middle">2001:db8:203:0::/64</text><text class="nx-s" x="266" y="210.5" text-anchor="middle">0.0.0.0/0 + ::/0</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-blue"><rect x="376" y="90" width="140" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="446" y="108" text-anchor="middle">aldrin</text><text class="nx-s" x="446" y="125" text-anchor="middle">exit-aldrin</text><text class="nx-s" x="446" y="142" text-anchor="middle">NAT44 + NAT66</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-blue"><rect x="376" y="210" width="140" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="446" y="228" text-anchor="middle">zummi</text><text class="nx-s" x="446" y="245" text-anchor="middle">exit-zummi</text><text class="nx-s" x="446" y="262" text-anchor="middle">NAT44 + NAT66</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-coral"><rect x="528" y="90" width="136" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="596" y="108" text-anchor="middle">realtox</text><text class="nx-s" x="596" y="125" text-anchor="middle">203.0.113.11</text><text class="nx-s" x="596" y="142" text-anchor="middle">2001:db8:11::2</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-coral"><rect x="528" y="210" width="136" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="596" y="228" text-anchor="middle">IONOS</text><text class="nx-s" x="596" y="245" text-anchor="middle">203.0.113.10</text><text class="nx-s" x="596" y="262" text-anchor="middle">2001:db8:10::1</text></a>
<a data-target="exit-nodes-who" tabindex="0" role="link" class="nx-gray"><rect x="16" y="300" width="204" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="118" y="318" text-anchor="middle">Wer darf</text><text class="nx-s" x="118" y="335" text-anchor="middle">Pocket-ID-Gruppe exit-nodes</text><text class="nx-s" x="118" y="352" text-anchor="middle">Policy → exit-node-access</text></a>
<a data-target="exit-nodes-use" tabindex="0" role="link" class="nx-gray"><rect x="238" y="300" width="204" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="318" text-anchor="middle">Auswahl im Client</text><text class="nx-s" x="340" y="335" text-anchor="middle">skip_auto_apply: aus, bis gewählt</text><text class="nx-s" x="340" y="352" text-anchor="middle">ein Schalter für v4 und v6</text></a>
<a data-target="exit-nodes-monitoring" tabindex="0" role="link" class="nx-gray"><rect x="460" y="300" width="204" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="562" y="318" text-anchor="middle">Zähler → Grafana</text><text class="nx-s" x="562" y="335" text-anchor="middle">nftables, postrouting</text><text class="nx-s" x="562" y="352" text-anchor="middle">Homelab / NetBird</text></a>
<text class="nx-s" x="16" y="390">Ohne Auswahl ändert sich nichts: der Client geht wie bisher über seinen eigenen Anschluss ins Internet.</text>
<text class="nx-s" x="16" y="406">Das Overlay ist ULA; die öffentlichen Adressen kommen erst per Masquerade auf dem Exit-Node dazu.</text>
</svg>
</figure>

#### Wer darf

Die Pocket-ID-Gruppe `exit-nodes`. Jemand kommt dazu, indem man ihn in Pocket ID (auth.homelab.example) in die Gruppe aufnimmt; der [Gruppensync](#pocket-id--netbird-gruppensync) überträgt die Mitgliedschaft innerhalb einer Minute auf die NetBird-Gruppe gleichen Namens und damit auf alle Geräte der Person. Die Policy `exit-nodes` erlaubt nur dieser Gruppe den Weg in die Zugriffsgruppe `exit-node-access` der Routen. Bewusst nicht alle: Wer den Exit-Node nutzt, tritt mit der Adresse des Servers auf.

#### Benutzen

Die Routen sind auf jedem Gerät der Gruppe vorhanden, aber aus (`skip_auto_apply`), bis man eine auswählt – in der NetBird-App unter „Exit Node“ bzw. „Networks“, oder per CLI:

```bash
netbird networks select exit-aldrin
```

```bash
netbird networks deselect exit-aldrin
```

Pro Exit-Node gibt es zwei Routen, `exit-aldrin` (`0.0.0.0/0`) und `exit-aldrin-v6` (`::/0`). Ein Client ab 0.81 koppelt sie über den Namen und zeigt sie als einen Eintrag „0.0.0.0/0, ::/0“: Ein Schalter verlegt v4 und v6, kein IPv6 läuft am Exit-Node vorbei über den eigenen Anschluss. Prüfen lässt sich das mit `curl -4 ifconfig.co` und `curl -6 ifconfig.co`.

#### Auf den Hosts

Routing und NAT richtet der NetBird-Client selbst ein: Masquerade für v4 (NAT44) und v6 (NAT66) auf die öffentlichen Adressen des Hosts, die ACL der Policy in seiner eigenen nftables-Tabelle. `modules/netbird-exit-node.nix` schaltet zusätzlich das Forwarding für beide Familien ein, damit es nicht vom Client abhängt. Reverse-Path-Filter bleibt „strict“.

**Forwarding wird gefiltert** (`modules/forwarding.nix`, #311), auf jedem Host, der routet – aldrin, zummi, ursalia, cuckoosegg: Die Forward-Kette der NixOS-Firewall verwirft standardmäßig und lässt neue Verbindungen entlang der Paare durch, die die jeweilige Rolle nennt, dazu DNAT-Portweiterleitungen und ICMPv6 (außer ins nb-mesh, siehe die Sperrkette unten) (Exit-Node: nb-mesh → öffentliche Schnittstelle; Routing-Peer: nb-mesh → LAN; dazu auf aldrin der gw-remote-Container ins Internet und auf ursalia die Podman-Bridge). Eine eigene Sperrkette verwirft alles Neue *ins* nb-mesh von jeder anderen Schnittstelle, ICMPv6 eingeschlossen. Warum: NetBirds Forward-Kette prüft nur Verkehr, der aus dem Mesh kommt, und NetBird maskiert Verkehr von außen ins Mesh als den routenden Host – vor dem Filter erreichte ein Gerät im Heimnetz, im Hackspace oder direkt im Provider-Netz mit einer einzigen Route die Mesh-Peers als dieser Host (mit einem Namespace-Nachbarn auf allen vier Hosts gezeigt). `just test-vm forwarding` prüft das Modul in VMs, `just forward-probe <host>` wiederholt den Nachbar-Test auf dem laufenden Host.

Warum NAT66 und keine öffentlichen Adressen für die Clients: Die Overlay-Adresse eines Clients gilt im ganzen Mesh, unabhängig vom Exit-Node – eine GUA aus aldrins Netz würde über zummi mit fremder Absenderadresse hinausgehen. Außerdem hat keiner der beiden ein geroutetes Präfix: aldrins /64 ist on-link, zummi hat eine /128.

#### Dualstack im Mesh

Seit 2026-10-25 ist das ganze Mesh Dualstack. Jeder Peer bekommt neben seiner Adresse aus `192.0.2.0/24` eine aus der ULA `2001:db8:203:0::/64` (`ipv6_enabled_groups` = All, `terraform/netbird/main.tf`). Peer-Namen unter `peer.homelab.example` und die Dienstnamen (`garage-ui`, `dokumente`, `doku`, `ollama`, `acme`, `terraform/netbird/mesh-services.tf`) haben AAAA neben A; NetBird liefert AAAA nur an Peers, die selbst v6 haben. Die Apple TVs (Client 0.66) bleiben bei v4.

Die Range steht überall neben `192.0.2.0/24`: root-SSH (`modules/ssh.nix`), CrowdSec-Whitelist, Doku-Site, garage-ui auf aldrin, Paperless und Samba auf ursalia, Traefiks `trustedIPs` auf grammi, Caddy auf zorlock. `admin-peers.json` führt pro Gerät v4 und v6. Wer eine neue Allowlist für das Mesh anlegt, trägt beide Ranges ein.

Wechseln die Gruppen in `ipv6_enabled_groups`, vergibt NetBird neue v6-Adressen. Die AAAA-Einträge der Dienste liest Tofu beim Plan; nach so einem Wechsel oder für einen neu registrierten Peer braucht es deshalb ein zweites `just netbird-apply`.

#### Monitoring

Jeder Exit-Node zählt den weitergeleiteten Verkehr je Familie und Richtung in einer eigenen nftables-Tabelle und gibt ihn als `netbird_exit_node_bytes_total` / `netbird_exit_node_packets_total` an den node_exporter. Im Dashboard „Homelab / NetBird“ zeigt der Abschnitt „Exit nodes“ Durchsatz und Volumen. Die Zähler hängen an `postrouting`, nicht an `forward`: Der NetBird-Client setzt `iifname nb-mesh accept` an den Anfang jeder fremden Forward-Chain, Zähler dahinter würden nie erreicht.

#### Provider aus PR #215

Der veröffentlichte NetBird-Provider (bis v0.0.11) kennt `ipv6_enabled_groups` und `network_range_v6` nicht und setzt sie bei jedem Apply der Account-Settings zurück ([#243](https://github.com/netbirdio/terraform-provider-netbird/issues/243)). Bis [PR #215](https://github.com/netbirdio/terraform-provider-netbird/pull/215) veröffentlicht ist, baut `pkgs/terraform-provider-netbird.nix` den Provider aus v0.0.11 plus diesem PR, und `terraform/netbird/env.sh` setzt ihn per `dev_overrides` ein; Tofu warnt deshalb bei jedem Lauf. Rückbau: Paketdatei, ihre Zeilen in `pkgs/default.nix` und in `ownPlatforms` (`flake.nix`) und Block in `env.sh` entfernen, `tofu init -upgrade` ([offener Punkt](#offene-punkte)).

### DNS mit AdGuard Home

AdGuard Home auf ursalia (`hosts/ursalia/adguardhome.nix`, seit 2026-11-01) filtert DNS für das Heim-LAN und für alle Personengeräte im Mesh. Upstream ist dieselbe DoT-Verbindung zu Freifunk München wie auf allen Hosts. Ausgewählt gegen Pi-hole (kann kein DoT zum Upstream ohne Zusatzdienst) und Technitium (Konfiguration nur über UI/API, liegt in `/var/lib` statt in der Flake).

| Wer | Wie | Protokoll |
| --- | --- | --- |
| Heim-LAN | gruffi verteilt sich per DHCP selbst und leitet an ursalia weiter (außer mgmt, [gruffi](#gruffi--der-heimrouter)) | DNS auf 53 (per nftables auf 5354 umgeleitet), DoT/DoQ auf 853 (`dns.homelab.example`), DoH über nginx (`https://dns.homelab.example/dns-query`) |
| Personengeräte im Mesh (`homelab`, `homelab_admins`) | NetBird-Nameserver-Gruppe `adguard`, primär (`terraform/netbird/nameservers.tf`) | DNS auf 5354 über die Mesh-Adresse (Policies `to-dns-udp`/`to-dns-tcp`, nur ursalia); die Strecke läuft in WireGuard |
| Server, Apple TVs, cuckoosegg, Home Assistant | gar nicht – eigene Resolver-Policy bzw. der Router | – |

- **Port 5354 statt 53:** resolveds Stub belegt `127.0.0.53:53`, AdGuard kann daneben kein TCP auf `0.0.0.0:53` öffnen. Den Stub abschalten geht nicht (NixOS lässt `/etc/resolv.conf` auf ihn zeigen), feste Adressen bräuchten die Mesh-IP im Repo und `ip_nonlocal_bind` für den ganzen Host. Darum: AdGuard auf 5354, im LAN leitet nftables 53 dorthin um, die NetBird-Gruppe nutzt 5354 direkt. Auf ursalia selbst testen mit `dig @127.0.0.1 -p 5354`.
- **Mesh-Namen** (`peer.homelab.example`, die Zonen aus `mesh-services.tf`) beantwortet der NetBird-Client selbst, sie erreichen AdGuard nie.
- **Hackspace-Namen** (`*.internal.hackspace.example`) gehen, solange die Resource `hackspace-names` ausgewählt ist, an den Forwarder auf cuckoosegg statt an AdGuard – siehe oben.
- **Namen des Routers:** `doku.homelab.example`, `mqtt.homelab.example` und `.lan` gibt AdGuard an den Flint 4 weiter, nur für das LAN – siehe [unten](#namen-des-routers-bedingte-weiterleitung).
- **ursalia selbst** löst nicht über AdGuard auf, sondern direkt über den Router (DHCP-DNS ignoriert): ein Ausfall von AdGuard darf ursalias NetBird und die Route ins Heim-LAN nicht mitnehmen.
- **Konfiguration nur aus Nix** (`mutableSettings = false`): Änderungen in der UI sind nach einem Neustart weg. Die UI ist für Abfrageprotokoll (7 Tage), Statistik und kurzfristiges Freischalten.
- **Admin-UI** über `adguard.homelab.example`: Reverse Proxy mit SSO für `homelab_admins`, danach AdGuards eigener Login (Benutzer `admin`). Beides: Den Listener auf ursalia (Port 8096) erreichen außer dem Proxy auch die Admin-Workstations (alle Ports), und AdGuard soll nicht davon abhängen, dass die Policies so eng bleiben – ohne eigenen Login stünde es jedem offen, der den Port direkt anspricht.
- **Passwort:** Klartext nur in 1Password, ursalia bekommt nur den bcrypt-Hash (`hosts/ursalia/adguardhome.yaml`), den AdGuard beim Start in seine Konfiguration einsetzt. Neues Passwort: `just adguardhome-password`, in 1Password ablegen, committen, ursalia deployen.
- **Break-Glass** ohne Pocket ID und Proxy: `ssh -L 3020:127.0.0.1:3020 root@ursalia.peer.homelab.example`, dann `http://127.0.0.1:3020` mit dem Passwort aus 1Password.
- **Ausfall von ursalia im Mesh:** Die Nameserver-Gruppe hat FFMUC (`5.1.66.255`) als zweiten Server. NetBird fragt ihn, wenn AdGuard fehlschlägt oder nicht innerhalb von 2,5 s antwortet, ein Ausfall kostet also das Filtern, nicht die Namensauflösung. Von selbst weicht NetBird nicht auf das DNS des Geräts aus (macOS-Client 0.85.2, 2026-12-18). Ein ausgefallener Server rückt ans Ende der Liste, ein Client kann also nach der Rückkehr von ursalia ungefiltert bleiben, bis sich seine DNS-Konfiguration ändert oder NetBird neu startet. Im LAN übernimmt gruffi: Er leitet an AdGuard weiter und löst selbst auf, wenn es nicht antwortet (nixlab#105).
- **gruffi** verteilt sich selbst als DNS-Server und leitet an AdGuard weiter, mit der Client-Adresse als ECS (`openwrt/gruffi/uci.nix`). Für IPv6 hat ursalia eine feste Adresse im ULA des Heimnetzes, `<ULA-/64>::53` auf dem Kabel (aus `sites.home.ipv6Ula` und `ipv6SubnetId` abgeleitet, `hosts/ursalia/adguardhome.nix`). ursalia selbst übernimmt angekündigte DNS-Server weder per DHCPv4 noch per RA/DHCPv6.

#### Namen des Routers: bedingte Weiterleitung

Manche Namen beantwortet der Router selbst mit einer LAN-Adresse (lokaler Eintrag), damit sie zu Hause direkt und auch ohne Internet funktionieren – etwa `mqtt.homelab.example` → Home Assistant. Seit AdGuard der DNS-Server im LAN ist, fragt kein Gerät mehr den Router direkt. AdGuard reicht diese Namen deshalb an den Router weiter (*Conditional Forwarding*), statt die Adressen selbst zu kennen:

```nix
upstream_dns = [
  "tls://dot.ffmuc.net"                                   # alles andere
  "[/doku.homelab.example/mqtt.homelab.example/lan/]198.51.100.1"  # diese Namen: der Router
];
```

- **Syntax:** `[/name1/name2/]server` gilt für die genannten Namen *und alle Unternamen*; der spezifischste Treffer gewinnt. `[/sub.name/]#` nimmt einen Unternamen wieder aus (zurück zum normalen Upstream).
- **Reihenfolge einer Anfrage:** Rewrites in AdGuard (hier nur `dns.homelab.example`) → Blocklisten → Cache → passender Upstream. Gefiltert wird also auch, was zum Router geht.
- **Warum Weiterleiten statt Rewrite:** Die Einträge bleiben an *einer* Stelle, im Router. Keine IP doppelt im Repo, Änderungen am Router wirken sofort – bis auf den Cache: AdGuard hält die Antwort für ihre TTL; ungeduldig: UI → Settings → DNS settings → Clear cache.
- **Nur fürs LAN:** Für die Mesh-Bereiche (`192.0.2.0/24`, `2001:db8:203:0::/64`) gibt es in AdGuard einen festen Client „NetBird mesh“ mit eigenen Upstreams – nur ffmuc. Eigene Upstreams eines Clients *ersetzen* die globale Liste ganz, die Weiterleitungszeile fehlt dort also. Ein Handy unterwegs bekommt für `mqtt.homelab.example` die öffentliche Antwort (Reverse Proxy) statt 198.51.100.168, das es dort nicht erreicht.
- **Reverse-Lookups** (PTR für private Adressen) gehen per `local_ptr_upstreams` ebenfalls an den Router, der die DHCP-Namen kennt; private PTR-Anfragen verlassen das Haus nie.

**Einen neuen lokalen Namen anlegen:**

1. Eintrag am Router (Flint 4) anlegen.
2. Den Namen in die Weiterleitungszeile in `hosts/ursalia/adguardhome.nix` aufnehmen, ursalia deployen. AdGuard weiß nicht von selbst, welche Namen der Router überschreibt – ohne diesen Schritt kommt im LAN die öffentliche Antwort.
3. Prüfen, im LAN und im Mesh:

```bash
dig +short mqtt.homelab.example @ursalia.peer.homelab.example -p 5354
```

Das Gegenstück in NetBird sind Nameserver-Gruppen mit `domains` (Match-Domains): dieselbe Idee eine Ebene höher, pro Peer-Gruppe statt pro Client-Adresse.

#### Clients hinter gruffi: Client-Erkennung per ECS

Fragt ein Forwarder AdGuard im Auftrag seiner Clients, sieht AdGuard nur den Forwarder: Query-Log, Statistik, Regeln und Upstreams pro Client gelten dann für ihn. Für die Heimnetze, die über gruffis dnsmasq auflösen (nixlab#105, Option 4a′), nimmt AdGuard die Client-Adresse deshalb aus einem EDNS-Client-Subnet-Feld (ECS), das dnsmasq anhängt (`add-subnet=32,128`).

- **Gepatchtes AdGuard Home:** `use_client_addr_from_ecs` gibt es noch in keinem Release. ursalia betreibt AdGuard Home aus nixpkgs mit acht Patches (`pkgs/adguardhome-ecs/`, `pkgs.nixlab.adguardhome-ecs`). Das ist ein dauerhaftes Override, kein [Hotfix](#paket-per-hotfix-fixen); nixlab#416 verfolgt, es zu entfernen, sobald AdGuard Home die Option selbst hat.
- **Nur von vertrauenswürdigen Absendern:** AdGuard glaubt ECS nur von `trusted_proxies` (Loopback für nginx und gruffis Adresse im Server-Netz) und nur mit Host-Präfix (`/32`, `/128`). ECS von allen anderen wird ignoriert und entfernt, ein Client kann sich also nicht als ein anderer ausgeben. gruffi muss genau von der vertrauenswürdigen Adresse aus senden (`server=<AdGuard>@<Adresse>`): Von jeder anderen Adresse erscheinen seine Anfragen als gruffi, nicht als die Geräte. gruffis dnsmasq braucht dazu `strip-subnet`, sonst reicht er ein ECS-Feld weiter, das der Client selbst mitgeschickt hat.
- **Nicht weitergereicht:** AdGuard entfernt das genutzte ECS-Feld vor dem Weiterleiten, LAN-Adressen kommen also nie bei ffmuc an. Ohne diesen Patch reicht AdGuard ECS unverändert weiter, auch bei ausgeschaltetem `edns_client_subnet` (gemessen, nixlab#105).
- **dnsmasq-Cache:** Mit `add-subnet` beantwortet dnsmasq 2.93 nichts aus seinem Cache. Zwischen Clients wird also keine Antwort geteilt, und jede Anfrage landet in AdGuards Log. `cachesize=0` ist nicht nötig.
- **Ratelimit je Client:** AdGuards `ratelimit` zählt den Absender, alles hinter gruffi teilte sich also ein Limit. Unser Patch 0008 zählt stattdessen den ECS-Client. Über dem Limit wird eine solche Anfrage nicht verworfen, sondern mit *truncated* (TC) beantwortet: Das Gerät fragt per TCP erneut, das nicht begrenzt ist, und bekommt eine gefilterte Antwort. Stilles Verwerfen sähe für gruffis dnsmasq wie ein Ausfall aus, die Wiederholung ginge an seinen ungefilterten Rückfall (gemessen 2026-12-10: bei einem Limit von 5 pro Sekunde 25 von 30 gleichzeitigen Anfragen). Das Limit bremst ein lautes Gerät also, sperrt es aber nicht aus.
- **Direkte Clients** (das Mesh, DoT/DoH, im Servernetz Anfragen an AdGuards Adresse) sind nicht betroffen.

**Credits:** Die Option stammt von elkrammer (Mauricio Massa), AdguardTeam/AdGuardHome#8571 ([0ebb59f](https://github.com/elkrammer/AdGuardHome/commit/0ebb59f02e9aa4593b2c64c61d34255beb6d2a0c), [1d449c0](https://github.com/elkrammer/AdGuardHome/commit/1d449c0460489a3affda5df80f6451bf6caf6b5f), [19e67b4](https://github.com/elkrammer/AdGuardHome/commit/19e67b4a25e6f92955551bfbddaffbc00fda4e1e)). Die Prüfung auf vertrauenswürdige Absender, die Host-Präfix-Regel und die Upstreams pro Client ([709e201](https://github.com/admin/AdGuardHome/commit/709e201890bdf0ea18516c422e224c265be0c78f), in #8571 gemergt) sowie das Entfernen vor dem Weiterleiten ([b18395b](https://github.com/admin/AdGuardHome/commit/b18395bd9b0ef862ec3dfd1303f77c7a3699ea68)) und von ECS nicht vertrauenswürdiger Absender ([7891212](https://github.com/admin/AdGuardHome/commit/7891212c64491928a488be88bd5c61ba470ee073)), beide elkrammer/AdGuardHome#2, sind von uns.

Weiter mit: [Zugriff](#zugriff).

## Zugriff

Öffentlich offen sind nur 22/80/443. root-SSH lässt `modules/ssh.nix` nur auf der Mesh-Adresse des Hosts zu (auch über den admin-Sprung oben); jeder Host hat ein eigenes Login-Keypair. Mesh heißt dabei beide Ranges, `192.0.2.0/24` und `2001:db8:203:0::/64` ([Dualstack](#dualstack-im-mesh)).

### Wer erreicht die Server

`nb-mesh` ist auf jedem Host eine vertrauenswürdige Schnittstelle; was über das Mesh an einen Server darf, entscheiden allein die NetBird-Policies (`terraform/netbird/main.tf`). Seit 2026-11-01 (Risikoregister R9) sind sie nach Herkunft aufgeteilt – Policies können nur erlauben, also aufteilen statt abziehen:

| Policy | von | an | erlaubt |
|---|---|---|---|
| `to-servers` | Personen-Geräte (`homelab`, `homelab_admins`) | alle Server | TCP 80, 443 |
| `to-smb` | Personen-Geräte | ursalia (Gruppe `smb-servers`) | TCP 445 |
| `admin-to-servers` | `admin-workstations` (gusto) | alle Server | alles |
| `servers-to-servers` | `servers` | alle Server | TCP 443 |
| `servers-telemetry` | `servers` | grammi (Gruppe `telemetry-sink`) | TCP 8437 (vmauth, TLS) |
| `icmp-own` | jeder eigene Peer (Server, Personen-Geräte, gusto, Home Assistant, Apple TVs, gruffi, TECHO5, NanoKVM, Reiserouter) | dieselben, in beide Richtungen | ICMP |
| `icmp-foreign` | cuckoosegg, gw-remote | alle Server, in beide Richtungen | ICMP |

Personen-Geräte erreichen damit nur die Web-Eingänge (nginx, Traefik, Caddy mit ihren eigenen Regeln) und die Samba-Freigabe – nicht mehr SSH, Exporter, Garages Admin-API, VictoriaMetrics/-Logs oder Traefiks `apps`-Entrypoint. `homelab_admins` bekommt nicht mehr als `homelab`: Admin ist ein in `admin-workstations` benanntes Gerät, kein Login. Ping geht seit 2026-11-15 zwischen allen eigenen Peers, IPv4 und IPv6; cuckoosegg und gw-remote, die auf fremd administrierter Hardware laufen bzw. fremde Netze anbinden, pingen nur die Server und erfahren von keinem anderen Peer. ICMP ganz statt nur Ping, weil eine NetBird-Regel nicht nach ICMP-Typ filtern kann.

Der Reverse Proxy braucht keine dieser Policies: NetBird erlaubt seinen Peers den Port jedes Dienst-Ziels von selbst (`management/server/types/legacynmap/proxy_policies.go`, 0.81.0). Eigene Policies haben weiter cuckoosegg und gw-remote (nur 8437 auf grammi, dazu ICMP), Home Assistant und die Exit-Nodes. Zwischen den Servern ist seit 2026-11 nur offen, was sie nutzen ([nixlab#14](https://github.com/admin/nixlab/issues/14)): 443 für ursalia → zorlock (Ollama), aldrin → ursalia (Immich-Freigabelinks) und grammi → zummi (Pocket ID für den Gruppen-Sync), dazu der Ingest. Garage S3, die Pocket-ID-Logins und den NetBird-Management-Server erreichen die Server über deren öffentliche Adressen; Deploys kommen von den Admin-Arbeitsplätzen.

Prüfen von einem Gerät nur in `homelab` (MacBook Pro, iPhone): `nc -zv grammi.peer.homelab.example 443` verbindet, `nc -zv grammi.peer.homelab.example 8090` und `… 8437` laufen in den Timeout. Von einem Server, z. B. aldrin: 443 auf einem anderen Server und 8437 auf grammi verbinden, 22 und 8090 laufen in den Timeout.

### Apps auf grammi: nur über Traefik `:8090`

Mealie, Grist, OpenTodo, logchef und Grafana lauschen auf grammi nur auf `127.0.0.1`. Der Reverse Proxy erreicht sie über den Traefik-Entrypoint `apps` (Port 8090), der vor jede App Wartungsschalter und Fehlerseiten setzt ([Wartungsmodus](#wartungsmodus)). VictoriaMetrics und VictoriaLogs ebenso; die anderen Hosts erreichen sie nur über vmauth auf 8437, und nur zum Schreiben ([Monitoring](#monitoring)).

**Restlücke:** `:8090` selbst hat keine SSO. Von 2026-10-23 bis 2026-11-01 war das für jeden Mesh-Peer offen, auch für die Geräte aller Personen; seit [`to-servers`](#wer-erreicht-die-server) auf 80/443 eingeschränkt ist, erreichen den Port nur noch der Proxy, die Admin-Geräte und – bis [`servers-to-servers`](#wer-erreicht-die-server) 2026-11 auf 443 eingeschränkt wurde – die anderen Server. Ganz zu wird er erst, wenn der Proxy per `direct_upstream` auf Loopback zugreifen kann ([offener Punkt](#offene-punkte)).

### Private Doku: Admin-Geräte, Heimnetz, Login

Die private Fassung dieser Doku (`doku.homelab.example`, auf aldrin und ursalia) enthält jede interne Adresse und beschreibt, wie das Lab betrieben wird. Das ist mehr, als jedes Gerät im Mesh sehen muss. Deshalb liefert nginx sie nur an die Mesh-Adressen der Admin-Geräte aus; alle anderen bekommen 403 – mit einer eigenen Seite, die sagt, warum, von welcher Adresse die Anfrage kam und wie man ein Gerät freischaltet (ohne Navigation, damit die Seitentitel nicht sichtbar werden). Der Name selbst löst für alle Peers auf.

**Von außen** führt derselbe Name auf die öffentliche, anonymisierte Doku (GitHub Pages): Öffentlich ist `doku` ein CNAME auf den Reverse Proxy, dessen Dienst `doku` ohne Login an einen Listener auf aldrin (Port 8091, nur Mesh) weiterreicht, der nur eine Weiterleitung kennt. Wer im Mesh ist, kommt über die NetBird-Zone direkt zu aldrin und ursalia.

| Wer | Weg | Ergebnis |
| --- | --- | --- |
| Extern oder NetBird aus | Reverse Proxy (grammi) → aldrin:8091 | 301 auf die öffentliche Doku |
| Im Mesh, Gerät in `admin-workstations` | direkt aldrin/ursalia | private Doku |
| Im Mesh, anderes Gerät | direkt aldrin/ursalia | 403-Seite |
| Extern, `doku.homelab.example/login` | aldrin:8091 → 302 auf `doku-login.homelab.example` → Reverse Proxy mit SSO (`docs-readers`) → aldrin:8094 | private Doku |
| Heimnetz, über den eigenen Eintrag des Routers | direkt ursalias LAN-Adresse | private Doku, außer Geräten auf der Deny-Liste |

**Login aus dem Internet** (entschieden 2026-10-23): für ein Gerät ohne NetBird, etwa einen Firmenlaptop. `doku.homelab.example/login` führt auf `doku-login.homelab.example`, einen eigenen Dienst im Reverse Proxy mit SSO für die Pocket-ID-Gruppe `docs-readers` – ein eigener Name, weil der Proxy die Anmeldung je Dienst kennt, nicht je Pfad, und SSO auf `doku` selbst die öffentliche Doku dahinter stellen würde. Sein Ziel ist ein Listener auf aldrin (Port 8094), der die private Seite ausliefert. Weil die Admin-Geräte und die anderen Server diesen Port über das Mesh ebenfalls erreichen (bis 2026-11-01 auch die Geräte aller Personen, siehe [`to-servers`](#wer-erreicht-die-server)), schickt der Proxy einen geheimen Header (`X-Nixlab-Docs-Key`) mit, und aldrin liefert nur an Anfragen, die ihn tragen; neuer Schlüssel: `just docs-login-key`. Dieser Weg hängt an grammi und zummi – er ist eine Ergänzung, wenn das Mesh nicht zur Hand ist, kein Ersatz dafür.

**Heimnetz** (entschieden 2026-10-23): Der Router zu Hause beantwortet `doku.homelab.example` mit ursalias LAN-Adresse (ein eigener Eintrag, wie bei `mqtt.homelab.example`), und ursalia liefert die private Doku an das ganze Hauptnetz – außer an die Adressen auf einer bewussten Deny-Liste (`services.docsSite.lan` in `hosts/ursalia/configuration.nix`, Inventar-Geräte mit fester Adresse). Eine Deny-Liste nach Adresse erwischt nur Geräte mit reservierter Adresse; Gäste und alles mit wechselnder Adresse kommen hinein. Die Apple TVs gehören darauf, sobald sie eine Reservierung haben: Als NetBird-Ausweichrouter ins LAN maskieren sie Mesh-Peers auf ihre eigene Adresse. Mesh-Geräte betrifft das nicht – für sie löst der Name weiter auf die Mesh-Adressen auf.

**Warum über den Proxy:** So steht `doku` mit den anderen öffentlichen Namen im NetBird-Dashboard, statt als eigener öffentlicher vHost auf aldrin. Der Proxy selbst kann nicht umleiten, nur weiterreichen – daher der Weiterleitungs-Listener. Er hat einen eigenen Port, statt dass der Doku-vHost den Proxy an seiner Adresse erkennt: Der Proxy ist ein eigener Peer, dessen Mesh-Adresse Tofu nicht kennt. Die Verknüpfung von `homelab.example` mit der öffentlichen Doku ist dabei bewusst in Kauf genommen; die echten Adressen bleiben dort weiter ersetzt.

**Wer als Admin-Gerät zählt:** die Geräte der Gruppe `admin-workstations` (`terraform/netbird/hackspace.tf`), heute das MacBook – dasselbe Gerät, das auch per SSH an die Hackspace-Geräte darf. Bewusst nicht die Personengruppe `homelab_admins`: die füllt sich aus Pocket ID mit *allen* Geräten eines Admin-Users. Heute wären das keine (Calla hat keine eigenen Geräte), und ein Telefon, das sich unter einem Admin-User anmeldet, wäre sofort drin. Admin ist hier ein Gerät, das in Tofu mit Namen steht, nicht eine Anmeldung. Ein weiteres Gerät in `admin-workstations` bekommt damit auch SSH auf die Hackspace-Geräte – dasselbe Vertrauen. Tofu liest die Mitglieder bei jedem `just netbird-apply` und schreibt Name → Adresse nach `terraform/netbird/admin-peers.json`; `profiles/docs-site.nix` übergibt die Adressen an `services.docsSite.allow`. Ein neues Admin-Gerät kommt also nach `just netbird-apply`, Commit und Deploy von aldrin und ursalia hinein.

**Warum in nginx und nicht in einer NetBird-Policy:** [`to-servers`](#wer-erreicht-die-server) erlaubt den Geräten aller Personen (`homelab` und `homelab_admins`) Port 443 auf allen Servern, und die Doku teilt sich 443 mit allem anderen, was nginx dort ausliefert. Eine Policy wirkt je Port, nicht je vhost. Die Policy entscheidet also, welche Ports ein Gerät erreicht, und nginx, wer die Doku bekommt.

**Warum keine Anmeldung im Mesh (Pocket ID):** Die Doku liest man, wenn etwas kaputt ist. Ein Login hinge sie an zummi (Pocket ID) und, über den Reverse Proxy, an grammi – genau die Hosts, von denen sie unabhängig sein soll. Eine Adressliste braucht zur Laufzeit nichts außer nginx auf dem Host selbst. Der Login aus dem Internet oben ändert daran nichts: Mesh und Heimnetz funktionieren ohne ihn weiter.

**Was das bewusst in Kauf nimmt:**

- Die Liste ist so aktuell wie das letzte `just netbird-apply` mit anschließendem Deploy. Ein neues Admin-Gerät sieht bis dahin 403, ein entferntes Gerät kommt bis dahin noch hinein.
- Die Adresse steht für das Gerät, nicht für die Person: Wer ein Admin-Gerät benutzt, liest die Doku.
- Leer darf die Liste nicht werden – `just netbird-admin-peers` verweigert eine leere Ausgabe, und das Modul bricht den Build mit einer Assertion ab, statt still allen 403 zu geben.
- v4 und v6 je Gerät, wie das Mesh ([Dualstack](#dualstack-im-mesh)). Die v6-Adresse vergibt NetBird neu, wenn sich die Gruppen in `ipv6_enabled_groups` ändern – dann `just netbird-apply` und Deploy von aldrin und ursalia, sonst sieht das Gerät über v6 ein 403.

### Pocket ID: Admin-Bereich nur von Admin-Geräten

Seit 2026-10-25 beantwortet nginx auf zummi die Admin-Pfade von Pocket ID mit 403, außer die Anfrage kommt von einer Adresse aus `admin-peers.json` – derselben Liste wie bei der privaten Doku. Gesperrt ist alles, was eine Admin-Sitzung oder ein Admin-API-Key kann: `/settings/admin`, Nutzer, Gruppen, OIDC-Clients, APIs, API-Keys, Einstellungen, Audit-Log, Signup-Tokens, SCIM (Liste: `$pocketid_admin_path` in `hosts/zummi/pocket-id-nginx.nix`, nach den Berechtigungen der Routen in Pocket ID 2.19.2 – bei jedem Minor-Update prüfen). Login, Konto-Seiten (`/api/users/me…`), OIDC-Endpunkte und Logos bleiben öffentlich. Einzige weitere Ausnahme: lesende Zugriffe des [Gruppensyncs](#pocket-id--netbird-gruppensync) von grammi. Seit #441 gilt dasselbe für jede Anfrage mit API-Key (`X-API-Key`): Außer von den Admin-Geräten ist sie 403, die Lesezugriffe des Gruppensyncs ausgenommen – ein API-Key hat auch alle Konto-Rechte, und die Konto-Pfade sind öffentlich. Die Regeln prüfen den dekodierten Pfad (`$uri`), den auch Pocket IDs Router sieht; `%`-kodierte Varianten eines Pfads bekommen also dieselbe Antwort und dasselbe Rate-Limit. Test: `just test-vm pocket-id-nginx` (`tests/pocket-id-nginx.nix`), dieselben Regeln vor einem Stub.

Damit die Admin-Geräte mit ihrer Mesh-Adresse ankommen, zeigt eine NetBird-DNS-Zone `auth.homelab.example` nur für `admin-workstations` auf zummis Mesh-Adressen (`terraform/netbird/pocket-id-admin.tf`); der vhost lauscht dafür auf der Wildcard. Alle anderen Peers, auch NetBirds Server auf grammi, behalten den öffentlichen Eintrag.

- Ohne NetBird auf dem Gerät gilt der öffentliche Eintrag: Login geht, der Admin-Bereich antwortet 403. Ein Browser mit eigenem DNS-over-HTTPS umgeht NetBirds DNS ebenso.
- `just pocketid-plan`/`-apply` brauchen deshalb NetBird auf dem MacBook.
- Ein neues Admin-Gerät: in `admin-workstations`, `just netbird-apply`, dann zummi deployen (wie bei der Doku auch aldrin und ursalia).

### sshd: keine Strafen für Admin-Geräte

OpenSSH ab 9.8 zählt fehlgeschlagene und nicht angemeldete Verbindungen pro Quelladresse und lehnt jede neue Verbindung dieser Adresse bis zu 600 Sekunden lang ab, sobald das Konto 15 Sekunden überschreitet (`PerSourcePenalties`). gustos eigenes ssh und die Prüfungen von gusto teilen sich eine Mesh-Adresse; eine Prüfschleife ohne passenden Schlüssel (`nc -z`, ein BatchMode-ssh, ein nicht berührter YubiKey) sperrte so das nächste `ssh`, `rsync` oder `nix-copy-closure` aus (ursalia, 2026-11-29, admin/nixlab#1028).

Seitdem setzt `modules/ssh.nix` auf jedem NixOS-Host `PerSourcePenaltyExemptList` auf die Mesh-Adressen der Geräte in der Gruppe `admin-workstations` (v4 und v6), gelesen aus `terraform/netbird/admin-peers.json` über `lab.mesh.adminPeers`. Keine Adresse steht in Nix oder auf dieser Seite.

- **Warum diese Gruppe:** Es ist dieselbe Vertrauensgrenze wie bei der Doku-Seite, Garages Admin-API und den Admin-Pfaden von Pocket ID. Nicht der ganze Mesh-Bereich: Das nähme die Bremse für das Gerät jeder Person und für jeden Server weg.
- **Was entfällt:** die Brute-Force-Bremse für genau diese Adressen. Sie melden sich nur mit Schlüssel über das Mesh an und bestehen NetBirds Posture-Checks.
- **Ein neues oder geändertes Admin-Gerät:** `just netbird-apply`, danach deployen. Bis dahin wird das Gerät wie jede andere Quelle bestraft, nie härter als vorher ausgesperrt.
- **OpenWrt-Geräte** (gruffi, chummi, die APs, die Switches): `openwrt/sshd-admin-exempt.sh` schreibt dieselbe Zeile in die sshd-Drop-ins aus `openwrt/*/gen-files.sh`, mit den Mesh-Adressen aus `admin-peers.json` und zusätzlich gustos LAN-Adresse aus `inventory.json`. Ein Gerät bekommt sie mit seinem nächsten Image-Build (gruffi seit 2026-12-12 auch live). Über das Mesh wirkt sie nur auf gruffi und chummi, die selbst NetBird-Peers sind: Die APs und Switches sehen Mesh-Verkehr maskiert vom Routing-Peer (gruffi oder ursalia), dort gilt die Ausnahme nur aus dem LAN. Die Adressen der Routing-Peers stehen bewusst nicht in der Liste, sonst wäre jeder ausgenommen, der über das Mesh hereinkommt.

### Zertifikate: deSEC-Tokens und CAA

Jeder Host holt seine Zertifikate per DNS-01 mit einem eigenen deSEC-Token (`terraform/desec-tokens`). Seit 2026-11-15 darf jeder Token nur die `_acme-challenge`-TXT-Records der Namen seines Hosts schreiben (`acme-names.json`, von `just desec-names` aus `security.acme.certs` abgeleitet), sonst nichts; die Tokens der VMs sind zusätzlich an die öffentliche Adresse des Hosts gebunden (`lib/public-addresses.json`, von `just public-addresses` aus `lab.publicAddress` der Hosts). Kein Token kann ein Zertifikat für den Namen eines anderen Hosts oder eine Wildcard bekommen. Die beiden Tokens, die sich an keine Adresse binden lassen (ursalia, zorlock an der Heimleitung), laufen zusätzlich nach 365 Tagen ab (`max_age`, nixlab#359): Der Alarm DesecTokenExpiring warnt 30 Tage vorher, `just desec-key <host>` erneuert, und `terraform/desec-tokens/acme-expiry.json` (von `just desec-expiry` geschrieben) bringt das Datum zu grammi.

Dazu CAA (zummi seit 2026-11-15, alle anderen Namen seit 2026-11-20, admin/nixlab#411; seit 2026-12-05 erzeugt, admin/nixlab#839): Jeder Name, für den das Lab ein Zertifikat holt, darf nur von Let's Encrypt ausgestellt werden, an das Konto des Clients, der es holt, mit dessen Validierungsmethode (RFC 8657 `accounturi` + `validationmethods`). Selbst mit einem Token, der den `_acme-challenge`-Record eines Namens schreiben darf, braucht ein Zertifikat den Kontoschlüssel; ein fremdes Konto, das eine Adresse umbiegen kann, bekommt ebenfalls nichts.

Let's Encrypt sucht CAA am Namen, folgt einem CNAME und steigt, wenn dort nichts steht, Richtung Apex auf. Der Record steht also dort, wo diese Suche endet. Die Records werden erzeugt: Jeder Client in `services.acmeCaa.clients` nennt seine Namen, seine Methode und das Konto, auf das er gepinnt ist (`pinnedAccount`, neben dem Client in der Konfiguration des Hosts); `modules/dns-caa.nix` gibt sie an den Input dnscontrol, der den CNAMEs jedes Namens unter den erzeugten Records folgt (Wildcards eingeschlossen) und die Clients aller Namen, die an derselben Stelle enden, zu einem RRset zusammenführt (`dns/generated.js`). Der Flake-Check `dnsconfig` schlägt fehl, wenn ein von Hand in `dns/dnsconfig.js` geschriebener Record eine dieser Stellen verschieben würde. Heute ergibt das:

| Record an | Gilt für | Erlaubt (Konto, Methode) |
|---|---|---|
| `netbird-proxy.homelab.example` | jeden Namen mit CNAME auf `netbird-proxy` (die Dienste des NetBird-Reverse-Proxys: `dokumente`, `doku`, `fotos`, `mqtt`, `grist`, …) | NetBird-Proxy `3880222517` tls-alpn-01; ursalia `3915581512` dns-01 (`doku`, `dokumente`, `fotos` im Mesh); aldrin `3616075631` dns-01 (`doku`); das Add-on von Home Assistant `3887858217` dns-01 (`mqtt`) |
| `grammi.homelab.example` | grammi, `mesh`, `*.proxy` | grammi `3632644011` dns-01 (kein Dienst nutzt einen `<name>.proxy`-Namen; einer, der das tut, steht in `proxy-names.json`, und das Konto des Proxys kommt mit) |
| `aldrin.homelab.example` | aldrin, `cloud`, `s3.aldrin` | aldrin `3616075631` dns-01 |
| `zummi.homelab.example` | zummi, `auth` | zummi `3599937201` dns-01 |
| Apex `short.homelab.example` | die ganze Zone | aldrin `3616075631` dns-01 |
| am Namen selbst | Namen ohne öffentliche Adresse: `garage-ui` (aldrin), `debug-upload` (lego auf grammi), `intruvia` (lego auf grammi), `acme` (dns01proxy `3887855907`, dazu sein Staging-Konto `356071063`), `homeassistant` (das Add-on `3887858217`), `dns`, `healthlog` (ursalia), `ollama` (Caddy auf zorlock `3964019482`, dazu sein Staging-Konto `366412493`), `gruffi`, `gruffi.peer` (acme.sh auf gruffi `4077663431`, dazu sein Staging-Konto `383635894`) | der eine Client des Namens, dns-01 |

Die Records an `proxy` sind eine Vereinigung: Ein Name dort kann an jedes der vier Konten gehen. Das bleibt eng, weil jedes dns-01-Konto nur für die Namen antworten kann, die sein deSEC-Token schreiben darf (lego je Host, das Add-on über `allow_domains` von dns01proxy), und das Konto des Proxys nur per tls-alpn-01 auf grammis Adresse.

Offen bleibt: der Apex von `homelab.example` (`issue "letsencrypt.org"`) für Namen außerhalb des Labs, deren Konten nicht unsere sind – der Apex-Server, `home` (Nabu Casa, das über seinen CNAME auf unseren Apex zurückfällt) – sowie `personal.example`/`family.example`, wo kein Dienst ein Zertifikat hat.

- **Caddys Staging-Konto ist an `acme` erlaubt:** Nach einer gescheiterten Bestellung (deSEC-Propagation, siehe `modules/acme.nix`) versucht Caddy es gegen Let's Encrypt Staging und kehrt erst nach einem Erfolg dort zur Produktion zurück. Solange CAA Staging ablehnte, blockierte ein einziger Fehlversuch die Erneuerung dauerhaft (erzwungene Erneuerung, 2026-11-20). Staging-Zertifikaten vertraut niemand. Beide Konten liegen in grammis Backup und in der Prüfung (`dns01proxy`, `dns01proxy-staging`). Dasselbe gilt seit 2026-11-20 für Caddy auf zorlock an `ollama`: beide Konten gepinnt, in zorlocks restic-Backup und in seiner Prüfung ([macOS-Hosts](#zorlock-backup-und-zertifikat), admin/nixlab#516).
- **ECDSA-P-384-Schlüssel** (seit 2026-12-06, admin/nixlab#857, Übergang bis es Post-Quanten-Zertifikate gibt): lego bekommt `--key-type ec384` über `extraLegoFlags` (`modules/acme.nix`). `security.acme.defaults.keyType` bleibt absichtlich auf der Voreinstellung: Er ist Teil des Namens des Kontoverzeichnisses, eine Änderung würde neue Konten registrieren, die CAA ablehnt. Derselbe Schlüsseltyp ist für beide Caddys (zorlock, dns01proxy) und gruffis acme.sh gesetzt. Ausnahme: Die Zertifikate des NetBird-Proxys bleiben P-256, seine Bibliothek (`autocert`) hat keine Option dafür ([golang/go#83663](https://github.com/golang/go/issues/83663)). Kontoschlüssel behalten ihren Typ.
- **Keine Wildcards:** `issuewild ";"` am Apex aller vier Zonen; im Lab nutzt niemand eine.
- **Ein neues Konto bricht die Erneuerung:** Jeder Client hält sein Konto in einem State-Verzeichnis – lego unter `/var/lib/acme/.lego/accounts` (das Verzeichnis hängt an E-Mail, Schlüsseltyp und Server: eine geänderte `security.acme.defaults.email` registriert ein neues Konto), Caddy in seinem Datenverzeichnis, der NetBird-Proxy als `acme_account+key` in seinem Zertifikats-Cache. Ein neues Konto (verlorener State, geänderte E-Mail) lehnt CAA ab. Erst `pinnedAccount` (oder `accountUri`) des Clients ändern, `just dns-gen` und `just dns-push`, dann den Client registrieren lassen.
- **Ein neuer Host hat noch kein Konto:** lego registriert es mit der ersten Bestellung, vor der Installation gibt es also nichts zu pinnen. Der Client bekommt `pendingFirstOrder = true` (`modules/acme-caa-options.nix`): Seine Namen bekommen noch keinen Record, der offene `letsencrypt.org`-Record der Zone lässt die erste Bestellung durch, und jede Evaluation warnt. Nach der ersten Bestellung: die URI aus `account.json` (`registration.uri`, bei lego 5 `registration.accountURL`) in `pinnedAccount`, `just dns-gen` und `just dns-push`, das Flag entfernen. Zuerst für sunni (admin/nixlab#853).
- **Die Konten liegen im Backup:** `services.acmeCaa.clients` (`modules/acme-caa.nix`) nennt die Kontopfade jedes Clients; jeder Host nimmt `config.services.acmeCaa.backupPaths` in seinen restic-Job auf. aldrins Backup liegt auf aldrin selbst (admin/nixlab#22): Es hilft gegen ein gelöschtes Verzeichnis, nicht gegen einen verlorenen Host.
- **Die Prüfung:** `acme-caa-check` läuft stündlich auf jedem Host mit einem Client, löst für jeden Namen des Clients die CAA-Records auf, die gelten (CNAME, Aufsteigen), und vergleicht sie mit dem benutzten Konto – aus legos `account.json`, aus Caddys Kontodatei, beim NetBird-Proxy aus seinem Schlüssel abgeleitet (eine `newAccount`-Anfrage mit `onlyReturnExisting`; autocert speichert keine URI). Metriken `nixlab_acme_caa_allowed`, `nixlab_acme_caa_pinned`, `nixlab_acme_account_info`; Alarme `AcmeCaaRefusesAccount` (die nächste Erneuerung würde scheitern), `AcmeCaaNotPinned` (ein Name fällt auf einen offenen Record zurück – etwa ein neuer Name nur im Mesh ohne eigenen Record), `AcmeCaaCheckFailing`, `AcmeCaaCheckStale`. Grafana „Homelab / Hosts Overview“, unter dem Zertifikatsablauf: „CAA pin check“ (Zähler), „CAA per name“ (erlaubt, gepinnt, Lookup je Host, Client und Name) und „ACME accounts (CAA pin check)“ (Konto und Methode je Client, Zeit seit der letzten Prüfung; admin/nixlab#523). Das Konto von Home Assistant liegt auf keinem Lab-Host; seine URI steht in `hosts/grammi/dns01proxy.nix` und wird nur gegen das DNS geprüft.
- **Ein neuer Name:** nichts von Hand. Ein Zertifikatsname eines Clients (lego nimmt `security.acme.certs`) bekommt seinen Pin mit `just dns-gen` – am Ende seiner CNAME-Kette, oder am Namen selbst, wenn er keinen öffentlichen Record hat; vor der ersten Bestellung pushen, bis dahin meldet ihn `AcmeCaaNotPinned`.
- **Clients ohne E-Mail sind Absicht:** dns01proxy (Caddy) und der NetBird-Proxy auf grammi haben ihre Konten ohne E-Mail registriert. Let's Encrypt verschickt keine Ablauf-Mails mehr; den Ablauf überwacht der Zertifikats-Exporter (`modules/metrics.nix`), und eine E-Mail nachzutragen würde neue Konten anlegen.
- **Tokens, die CAA noch schreiben können:** `DNSControl` (Workstation, sops) und der Tofu-Bootstrap-Token (`OpenTofu API-Key Management`), der Tokens verwalten darf und damit faktisch Vollzugriff hat (sops, `terraform/desec-tokens/secrets.yaml`). Beide bleiben bewusst so.

### Pocket ID → NetBird: Gruppensync

Wer in welcher Personengruppe ist, steht nur in Pocket ID (`terraform/netbird/people.tf`). Bis 2026-11-01 kam eine Änderung erst mit dem nächsten `just netbird-apply` in NetBird an – und damit auch erst dann bei den SSO-Gruppenprüfungen des Reverse Proxys. Seitdem gleicht ein Timer auf grammi jede Minute ab (`hosts/grammi/netbird-group-sync.nix`): Für jede Person aus `local.people` setzt er `auto_groups` und `is_blocked` genau so, wie `netbird_user.person` sie berechnet (Personengruppen in Tofus Reihenfolge, in Pocket ID deaktiviert = in NetBird gesperrt). Der nächste Plan zeigt dafür also keine Drift. Andere Gruppen in `auto_groups` bleiben unangetastet. Wer in Pocket ID weder in `homelab` noch in `homelab_admins` ist, wird nicht angefasst, und der Lauf schlägt fehl (dieselbe Prüfung wie die Precondition in Tofu). Jede Änderung steht als Zeile im Journal (`member: +home-lan`); sofort statt nach bis zu einer Minute: `just netbird-group-sync`.

Entschieden 2026-11-01 (1b) gegen ein unbeaufsichtigtes `tofu apply` (wendet alles an, der State liegt auf der Workstation) und gegen bloße Drift-Erkennung. NetBirds eigener JWT-Gruppensync bleibt aus (Begründung im Kopf von `people.tf`). Ein SCIM-Empfänger, dem Pocket ID Änderungen sofort schickt, ist für später notiert.

**Zugangsdaten**, je eine eigene sops-Datei, damit sich jede einzeln erneuern lässt:

- **NetBird:** Token des Service-Users `group-sync` (`terraform/netbird/group-sync.tf`), Rolle admin – weniger erlaubt NetBird 0.81 für das Ändern von Nutzern nicht (`network_admin` darf Nutzer nur lesen). Wer grammi übernimmt, hat NetBirds Datenbank ohnehin. Ablegen: `just netbird-group-sync-token`, jährlich erneuern: `just netbird-group-sync-token renew`.
- **Pocket ID:** API-Key des eigenen Admin-Users `netbird-group-sync` (ohne Passkey, nur für diesen Key; im Audit-Log getrennt sichtbar, Deaktivieren des Users sperrt den Key sofort). Pocket ID 2.19.2 kann API-Keys nicht einschränken: Der Key kann alles, was ein Admin kann. Eingehegt wird er auf zummi: Von grammis Mesh-Adressen lässt nginx nur `GET` auf die Nutzerliste, einzelne Nutzer und die eigene Key-Liste durch (`$pocketid_sync_allowed`); jede andere Anfrage mit API-Key ist 403, von grammi wie aus dem Internet, der Key kann also auch sein eigenes Konto nicht ändern. Voll nutzbar wäre der Key nur von den Admin-Geräten, und zummi baut nicht, sollten grammis Adressen je unter ihnen auftauchen. Deshalb spricht der Sync Pocket ID über zummis Mesh-Namen an (TLS weiter für `auth.homelab.example`). Key anlegen: als `netbird-group-sync` per Login-Code aus der Admin-Oberfläche anmelden, API-Key „netbird-group-sync“ mit einem Jahr Laufzeit erzeugen, alte Keys dieses Users löschen, dann `just netbird-group-sync-pocketid-key`.

Danach jeweils Commit und Deploy von grammi. **Alarme** (`hosts/grammi/alerting/identity.nix`): NetbirdGroupSyncStale (eine Stunde ohne fehlerfreien Lauf), SyncCredentialExpiring (Token oder Key laufen in weniger als 30 Tagen ab), PersonNotManaged (jemand ist in Pocket ID in `homelab`/`homelab_admins`, steht aber nicht in `people.tf`); jeder Fehlschlag löst außerdem UnitFailed aus.

- Neue Person: nach `just netbird-apply` die neue `terraform/netbird/group-sync.json` committen und grammi deployen.
- `group-sync.json` enthält auch grammis Mesh-Adressen; ändern die sich (neue v6-Adresse), zummi deployen.

### Paperless: von außen Freigabelinks (offen) und App (SSO)

Im Mesh löst `dokumente.homelab.example` über die NetBird-Zone direkt zu ursalia auf (volle App, Login per Pocket ID).

**Von außen** ist `dokumente` ein CNAME auf den Reverse Proxy. Dessen Dienst `dokumente` hat drei Ziele, beide ein Listener auf ursalia (Port 8092, nur Mesh, HTTP durch den Tunnel), unterschieden nach Pfad (`access_action`, ab NetBird 0.81):

- **`/share/` ohne Anmeldung**, für Dritte mit einem Freigabelink: nur `share/<slug>` (Dokumente und Bündel, beides `SharedLinkView` in Paperless), sonst 404. Ein abgelaufener oder unbekannter Link führt in Paperless auf die Login-Seite; der Listener fängt diese Weiterleitung ab und antwortet mit einem kurzen Hinweistext.
- **`/admin/` gesperrt** (403): Paperless' regulärer Login ist abgeschaltet, aber das Break-glass `admin` meldet sich unter `/admin/login/` an, das sonst jeder SSO-Nutzer von außen erreichen würde. Im Mesh bleibt es erreichbar.
- **alles andere mit SSO** über Pocket ID (Gruppen `paperless-users`/`paperless-admins`): die volle App samt paperless-gpt wie im Mesh. Danach folgt noch der Pocket-ID-Login von Paperless selbst, meist ohne Eingabe.

| Wer | Weg | Ergebnis |
| --- | --- | --- |
| Extern ohne Anmeldung | Reverse Proxy (grammi) → ursalia:8092 | nur `/share/<slug>`; jeder andere Pfad führt zum SSO |
| Extern mit SSO | Reverse Proxy (grammi) → ursalia:8092 | volle App |
| Im Mesh | direkt ursalia:443 | volle App |

**Woran der Listener SSO erkennt:** am Header `X-NetBird-User`. Der Proxy löscht bei jeder Anfrage, was der Client unter diesem Namen schickt – auch auf dem offenen Pfad –, und setzt ihn nur bei SSO-Sitzungen auf die E-Mail-Adresse (`stampNetBirdIdentity` in NetBird, geprüft mit 0.81.0; ein gefälschter Header auf dem offenen Pfad mit 0.82.0 als entfernt getestet – bei NetBird-Updates erneut prüfen). Der Header wählt nur die Pfade, er meldet niemanden an: Paperless verlangt weiter seinen eigenen Login. Ein Mesh-Peer, der den Header direkt an Port 8092 schickt, bekommt nichts, was er über 443 nicht ohnehin bekäme.

**Warum derselbe Name:** Paperless baut den Freigabelink aus dem Origin der Oberfläche. Ein Link `https://dokumente.homelab.example/share/<slug>` funktioniert so für Dritte ohne Umschreiben – egal ob im Mesh oder per SSO erzeugt. Eine eigene Adresse für Freigabelinks kennt Paperless nicht (upstream abgelehnt, [paperless-ngx#14251](https://github.com/paperless-ngx/paperless-ngx/pull/14251)).

**Zwei Filter:** Der Proxy lässt nur `/share/` ohne Anmeldung durch (wörtliches Präfix mit Groß-/Kleinschreibung: `/share` ohne Schrägstrich und `/SHARE/` gehen zum SSO; Traversal wird abgewiesen). Dahinter liefert ursalias Listener einer Anfrage ohne `X-NetBird-User` nur `share/<slug>`. Jeder der beiden hielte die App allein schon zu.

**Terraform-Provider:** Das Release in der Registry kennt `access_action` noch nicht. `pkgs/terraform-provider-netbird.nix` baut ihn aus Upstream-PR #215 plus einem Patch mit `access_action` und PR #264 (zwei Ziele auf einem Peer), beides von Sebastien Baillet; er entfällt mit dem ersten Release, das beides enthält.

**Was das bewusst in Kauf nimmt:**

- Wer einen Link hat, bekommt das Dokument, ohne zweite Hürde – wie bei den geteilten Links von Immich (`fotos`). Der 50-stellige Slug ist das Geheimnis. Freigaben in Paperless deshalb mit Ablaufdatum anlegen und löschen, wenn sie nicht mehr gebraucht werden.
- Die Unterscheidung der Pfade im Listener hängt an einem Verhalten des Proxys, nicht an einer dokumentierten Schnittstelle.
- CrowdSec sieht keine Anfragen an die App oder die Freigabelinks (TCP-Passthrough, kein HTTP-Log auf grammi), wie bei allen Proxy-Namen; es bleiben die IP-/Geo-/CrowdSec-Regeln des Proxys und der Login von Paperless.
- ursalias nginx loggt als Absender die Mesh-Adresse des Proxys, nicht die des Besuchers (kein `realip`: es würde die Adresse vor `allow`/`deny` umschreiben).

### Grafana: öffentliche Dashboards über `dash`

Seit 2026-10-23 lassen sich Dashboards nach außen teilen („Share externally“, in Grafana „öffentliche Dashboards“). Das Recht dazu hat nur die Grafana-Rolle Admin. Die vergibt der SSO-Login an die Pocket-ID-Gruppe `grafana_admins` (eigens dafür, `terraform/netbird/people.tf`; Mitglieder in Pocket ID pflegen, wirksam beim nächsten Grafana-Login). Alle anderen sind seit #306 Viewer: Dashboards ja, Explore nein – Explore hieße beliebige Abfragen gegen das Journal aller Hosts. Aus demselben Grund lassen `victoriametrics.homelab.example` und `victorialogs.homelab.example` (die vmui von VictoriaMetrics und VictoriaLogs, ohne eigene Anmeldung) nur `homelab_admins` herein. Die Viewer-Rolle blendet Explore aus, ist aber keine harte Schranke: Grafana OSS kennt keine Rechte pro Datenquelle, ein Viewer kann über `/api/ds/query` weiter Abfragen schicken; die eigentliche Schranke ist die Proxy-Gruppe von `grafana`.

**Der Weg:** `grafana.homelab.example` hat drei Arten von Pfaden (je Target, `access_action`, siehe [Neuen Dienst veröffentlichen](#neuen-dienst-veröffentlichen)): `/public-dashboards/`, `/api/public/` und `/public/` (Assets) laufen **ohne Login** durch und in Traefik durch die AppSec-WAF; `/metrics` (Grafanas eigener Prometheus-Endpunkt, standardmäßig offen – VictoriaMetrics scrapt ihn auf Loopback) wird mit 403 gesperrt; alles andere geht in den SSO-Login. Bis 2026-11-20 trug ein eigener Name, `dash.homelab.example`, die öffentlichen Pfade; dessen Links gibt es nicht mehr. Der Bypass im Proxy lässt anonyme Besucher ein, der WAF-Router in Traefik prüft sie.

| Wer | Weg | Ergebnis |
| --- | --- | --- |
| Jeder mit Link | Reverse Proxy → Traefik `apps` (Host `grafana`, öffentliche Pfade) → Grafana | nur das freigegebene Dashboard, lesend |
| SSO | `grafana.homelab.example` | Dashboards; Explore und Freigaben nur `grafana_admins` |

**Link weitergeben:** Grafana baut den Link aus `root_url`, er lautet also `https://grafana.homelab.example/public-dashboards/<token>`, und genau den öffnen Gäste – seit 2026-11-20 ohne Tausch des Hosts. Die Liste aller Freigaben zeigt das Dashboard „Homelab / Shared dashboards“ (`hosts/grammi/grafana-shares.nix`). Sie hat zwei Quellen, verbunden über die uid des Dashboards: Ein Timer auf grammi fragt alle 10 Sekunden die Grafana-API ab und schreibt jede Freigabe mit Titel, Status und den genutzten Template-Variablen als Metrik `grafana_public_dashboard_info`; den Link selbst holt die Datenquelle „Grafana API“ (Infinity-Plugin) live aus derselben API, sobald jemand das Dashboard öffnet. Beide lesen als Service-Konto „public-shares“ (Rolle Viewer), dessen Token `just grafana-shares-token` per SSH auf grammi erzeugt und direkt nach `hosts/grammi/grafana-shares.yaml` schreibt; keiner braucht das Admin-Passwort (#407), und die Datenquelle erreicht nur den Listen-Endpunkt. Jedes Dashboard verlinkt oben rechts auf die Liste („Share externally“). Die Spalte „Manage“ öffnet den Freigabe-Dialog des jeweiligen Dashboards zum Pausieren und Widerrufen – ein Schalter direkt in der Tabelle geht nicht, weil Grafana Panel-Actions seine eigene API nur per POST/PUT aufrufen lässt und das Pausieren PATCH braucht.

**Was das bewusst in Kauf nimmt:**

- Der Token im Link ist das einzige Geheimnis, keine PIN davor. Ein öffentliches Dashboard ist nur lesbar, und in Grafana lässt es sich jederzeit pausieren oder löschen.
- Alle, die Grafana öffnen können, sehen in der Liste die Links aktiver und pausierter Freigaben – sie sind zum Weitergeben da. Aus VictoriaMetrics bleiben die Tokens aber heraus: Dort stünden sie 12 Monate, auch nach dem Widerruf, und eine pausierte Freigabe gilt nach dem Fortsetzen wieder (#408). Alle Freigaben bis 2026-11-20 wurden bei der Umstellung widerrufen; die toten Tokens in der alten Serie laufen mit der Aufbewahrung aus. Soll ein Link endgültig nicht mehr funktionieren, die Freigabe **widerrufen**, nicht pausieren.
- Dashboards mit Template-Variablen teilt Grafana zwar, aber Panels, die eine Variable nutzen (etwa `$job` in Hosts Overview), bleiben für Gäste leer; dafür braucht es eine Kopie ohne Variablen. Die Spalte „Variables“ in „Homelab / Shared dashboards“ zeigt, welche Freigabe das betrifft. Außerdem braucht jedes Panel die UID seiner Datenquelle; die UIDs sind deshalb in der Provisionierung festgelegt und in allen Dashboards eingetragen (`hosts/grammi/grafana.nix`).
- Wie bei allen Proxy-Namen sieht CrowdSec auf grammi nur, was Traefik im Entrypoint `apps` loggt, nicht den TLS-Teil davor.

### MQTT von außen: TLS-Passthrough zu Home Assistant

`mqtt.homelab.example:8883` ist das Mosquitto-Add-on auf Home Assistant, für MQTT-Geräte, die auch außerhalb der Wohnung laufen (AWTRIX NG auf einem Ulanzi TC002). Überall derselbe Name, derselbe Port und dasselbe Zertifikat, ein Gerät wird also einmal eingerichtet:

| Wo | Weg |
| --- | --- |
| Zu Hause | der Heimrouter (Flint 4) beantwortet `mqtt.homelab.example` mit HAs LAN-Adresse (lokaler DNS-Eintrag) → HA:8883 direkt, auch ohne Internet |
| Außen | öffentlicher CNAME auf den Reverse Proxy → `netbird-proxy` auf grammi, Port 8883 → durchs Mesh zu HA:8883 |

**HA ist ein NetBird-Peer** (NetBird-Add-on, `terraform/netbird/home-assistant.tf`), in einer eigenen Gruppe `home-assistant` – nicht in `servers`, es erreicht also genau zwei Dinge, und außer dem Proxy erreicht nichts HA. Die DNS-Verwaltung durch NetBird ist für die Gruppe aus: HA behält den Resolver des Heimnetzes, AdGuard auf ursalia, mit dem Heimrouter (Flint 4, gruffi) dahinter für die lokalen Namen (Conditional Forwarding, `hosts/ursalia/adguardhome.nix`); so löst es auch auf, wenn das Internet weg ist.

**TLS endet in Mosquitto, nicht am Proxy.** Der Service `mqtt` (`terraform/netbird/reverse-proxy.tf`) läuft im L4-Modus `tls` mit dem Peer HA als Ziel: Der Proxy liest nur die SNI und reicht die Verbindung unverändert durch. Für einen L4-Service mit eigenem Port bindet der Proxy diesen Port selbst auf allen Adressen (einen PROXY-Header muss dort nur 127.0.0.1 schicken); grammis Firewall öffnet 8883 in `hosts/grammi/netbird-proxy.nix`.

**Ratenbegrenzung statt Login** (nixlab#309). L4 hat kein SSO, die Mosquitto-Nutzer sind also die Schranke – und Mosquitto sieht für jede Verbindung von außen die Mesh-Adresse des Proxys, CrowdSec sieht von der Durchleitung nichts. Die echte Quelle kennt nur grammis Kernel: Die nftables-Tabelle `mqtt-ratelimit` (gleiche Datei) lässt jede Quelle (IPv4-Adresse, IPv6-/64) 20 neue Verbindungen auf einmal und danach 4 pro Minute aufbauen und verwirft den Rest; bestehende Verbindungen bleiben unberührt. Ein Gerät, das sich nach einem Stromausfall neu verbindet (AWTRIX: etwa 5 Versuche in 70 s), bleibt weit darunter. Verworfene und angenommene Verbindungen werden gezählt (`nixlab_mqtt_ratelimit_packets_total`, Dashboard *Homelab / MQTT edge*), und der Alarm `MqttConnectionFlood` schlägt bei mehr als 50 verworfenen in 15 Minuten an. Client-Zertifikate scheiden aus: Die AWTRIX-Uhr meldet sich nur mit Benutzer und Passwort an und kann keins vorlegen (nixlab#347). Eine ACL pro Benutzer sollte die zweite Schicht sein; sie greift derzeit nicht, siehe unten.

**Stand 2026-12-11: angelegt, aber nicht durchgesetzt.** Seit Version 7 (Mosquitto 2.1) ignoriert das Add-on die ACL-Datei: Sein Anmelde-Plugin go-auth erlaubt jedem angemeldeten Benutzer alles, bevor Mosquitto die Datei fragt ([app-mosquitto#5](https://github.com/home-assistant/app-mosquitto/issues/5), Fix offen in [app-mosquitto#6](https://github.com/home-assistant/app-mosquitto/pull/6)). Nachgeprüft: Eine Uhr konnte als `Awtrix` ein Topic lesen, das ihr die Datei nicht erlaubt. Bis zum Fix hat also jedes Login vollen Zugriff, auch jeder Home-Assistant-Benutzer, auch von außen über 8883.

**ACL pro Benutzer** (nixlab#347, Entscheidung vom 2026-12-09). Ein erratenes Login soll möglichst wenig erreichen, deshalb bekommt Mosquitto eine ACL-Datei. Die Dateien liegen auf dem HA-Host, nicht in diesem Repo; das Add-on liest sie über seinen `customize`-Ordner:

- Add-on-Option `customize.active: true`, und in `/share/mosquitto/acl.conf` die Zeile `acl_file /share/mosquitto/accesscontrollist`.
- In `/share/mosquitto/accesscontrollist` bekommen `addons`, `homeassistant` und `HomeAssistant` `readwrite #` (Home Assistant selbst meldet sich als `HomeAssistant` an, Groß- und Kleinschreibung zählt; `homeassistant` und `addons` sind Systembenutzer des Add-ons). Zigbee2MQTT, X-Sense und Allarise bekommen ihr eigenes Präfix und `homeassistant/#` für die Discovery; der AWTRIX-Benutzer bekommt nur, was die Uhren benutzen (Beispiel unten):
  - `readwrite <präfix>/#` für jede Uhr: Befehle, Zustände und Verfügbarkeit. Die Präfixe stehen im Inventar (Dienst `awtrix-clocks`). Eine Zeile je Uhr: Ein `+` muss in MQTT eine ganze Topic-Ebene sein, `awtrix_ng_+` passt auf nichts.
  - `read awair/#`: Die App „Awair“ auf den Uhren abonniert `awair/<raum>/…`, die Werte schickt eine Home-Assistant-Automation.
  - `write homeassistant/device/<uid>/config` für jede Uhr: darüber meldet sie sich per Discovery bei Home Assistant an. Die uid ist die MAC-Adresse ohne Doppelpunkte. Restrisiko: Wer das Passwort kennt, kann über diese Topics in Home Assistant eigene Entitäten anlegen, auch solche, die Home Assistant auf andere Topics senden lassen.
- **Jeder weitere Benutzer braucht einen Eintrag**, sobald die ACL greift, sonst verliert er jeden Zugriff. Die Liste unten sind alle Logins, die sich vom 2026-12-02 bis 2026-12-11 verbunden haben, und Allarise. Die Home-Assistant-Benutzer nutzen MQTT nicht und haben keinen Eintrag.
- Späterer Schritt: ein Benutzer pro Uhr statt des gemeinsamen `Awtrix`, jeder nur auf sein eigenes Präfix beschränkt.

```
user addons
topic readwrite #

user homeassistant
topic readwrite #

user HomeAssistant
topic readwrite #

user Zigbee2MQTT
topic readwrite zigbee2mqtt/#
topic readwrite homeassistant/#

user X-Sense
topic readwrite xsense/#
topic readwrite homeassistant/#

user Allarise_iPhone-example
topic readwrite allarise/#
topic readwrite homeassistant/#

user Awtrix
topic readwrite awtrix_ng_arbeitszimmer/#
topic readwrite awtrix_ng_kueche/#
topic readwrite awtrix_ng_schlafzimmer/#
topic read awair/#
topic write homeassistant/device/ccc4b2c7e819/config
topic write homeassistant/device/c4dee2d671ac/config
topic write homeassistant/device/c4dee2dd2948/config
```

Die Datei gilt für alle Listener (1883 zu Hause, 8883 von außen). `accesscontrollist` hat die Rechte `600`, sonst warnt Mosquitto. Beim Einschalten am 2026-12-11 blieben alle Clients verbunden; Allarise war nicht dabei. Nach einem Update des Add-ons mit dem Fix gilt die ACL ohne weiteres Zutun. Dann prüfen, dass Uhren, Zigbee und X-Sense funktionieren und `Awtrix` ein fremdes Topic nicht mehr lesen kann.

**Das Zertifikat** gilt für `homeassistant.homelab.example` und `mqtt.homelab.example`. HAs Let's-Encrypt-Add-on holt es per DNS-01 – aber ohne eigenen deSEC-Token (der ließe sich an keine Adresse binden, die Heimadresse wechselt). Es fragt stattdessen dns01proxy auf grammi (`hosts/grammi/dns01proxy.nix`, Provider `dns-httpreq`), unter `https://acme.homelab.example:8446`:

- Der Port ist nur im Mesh offen, und die Policy `home-assistant-acme` lässt nur HA hin. HA löst den Namen über AdGuard auf ursalia auf, der ihn an den Heimrouter (Flint 4) weitergibt (Conditional Forwarding, `hosts/ursalia/adguardhome.nix`) (lokaler Eintrag auf grammis Mesh-Adresse, `tofu output acme_proxy_address`), alle anderen Peers über die NetBird-Zone.
- Der Proxy schreibt die TXT-Records mit grammis an die Adresse gebundenem Token. HAs Account (Passwort im Add-on, bcrypt-Hash in `hosts/grammi/dns01proxy.yaml`, `just dns01proxy-key-homeassistant`) darf nur Challenges für die beiden Namen oben beantworten.
- dns01proxy spricht selbst HTTPS und holt sein eigenes Zertifikat für `acme.homelab.example` auf demselben Weg.
- shelly-cert-push (nixlab#386) hat einen eigenen Account `shelly` für das Let's-Encrypt-Zertifikat eines Shelly-Steckdosenleiste (`shelly-strip-dg-hobbyraum.homelab.example`, ein neutraler Name: das Zertifikat landet in den CT-Logs; ausgestellt am 2026-12-11, gültig bis 2027-03-11, sein ACME-Account ist als Client `shelly` per CAA gepinnt). Es läuft auf ursalia, daher lässt die Policy `shelly-runner-acme` (Gruppe `shelly-runner`, `terraform/netbird/shelly-cert-push.tf`) nur ursalia an den Proxy, und eine Regel auf gruffi lässt ursalia genau diesen Streifen auf den Ports 80 und 443 erreichen. Hash in `hosts/grammi/dns01proxy-shelly.yaml`, Passwort in einer Datei für den Runner (`just dns01proxy-key-shelly <Datei>`). Erneuert wird automatisch: auf ursalia läuft das NixOS-Modul `services.shelly-cert-push` (`hosts/ursalia/shelly-cert-push.nix`) als gehärtete systemd-Unit täglich per Timer und erneuert, wenn weniger als 30 Tage bleiben. Das Passwort liegt dort in sops (`hosts/ursalia/shelly-cert-push.yaml`, `just shelly-cert-push-password <Datei>`, dasselbe Passwort wie oben), der ACME-Account in `/var/lib/private/shelly-cert-push/` (von dort kommt der CAA-Pin; nicht löschen). Die Metriken gehen in ein eigenes Textfile-Verzeichnis und werden von grammi aus überwacht (ShellyCertPush*, ShellyCertExpiring, #1158).

**Die beiden lokalen DNS-Einträge** sind `domain`-Einträge in dnsmasq auf gruffi, von Hand per SSH gesetzt (`uci add dhcp domain`, dann `name` und `ip`, `uci commit dhcp`, dnsmasq neu starten). Die Seite „Hostnames“ fehlt in GL.iNets LuCI (404 auf `view/network/hosts.js`):

| Name | Adresse | Wozu |
| --- | --- | --- |
| `mqtt.homelab.example` | 198.51.100.168 (HAs LAN-Adresse) | MQTT bleibt im Heimnetz und läuft auch ohne Internet |
| `acme.homelab.example` | 192.0.2.122 (grammis Mesh-Adresse, `tofu output acme_proxy_address`) | HA erreicht dns01proxy; NetBird verwaltet HAs DNS nicht |

Ändert sich HAs Adresse oder grammis Mesh-Adresse (neue Lease, NetBird-Neuregistrierung), muss der Eintrag von Hand nachgezogen werden.

Das Add-on erneuert nicht von selbst: Eine HA-Automation startet es täglich und startet Mosquitto wöchentlich neu, damit das erneuerte Zertifikat geladen wird.

**Was das bewusst in Kauf nimmt:**

- Kein Login am Proxy – L4 hat keinen. Einzige Hürde sind die Benutzer von Mosquitto, und dazu gehört jeder Login, den das Add-on annimmt (seine eigene Liste und die Home-Assistant-Benutzer).
- Mosquitto sieht für jede Verbindung von außen die Mesh-Adresse des Proxys als Absender (das Add-on kann keinen PROXY-Header annehmen) – weder HA noch CrowdSec können also einzelne Clients per Adresse sperren. Der Proxy kann nach Land oder Adressbereich filtern (`access_restrictions`), vorerst nicht gesetzt.
- Die Erneuerung des Zertifikats braucht grammi und das Mesh – mit 30 Tagen Puffer vor Ablauf.
- Ein Gerät, das bei ausgefallenem Internet neu startet, braucht die Uhrzeit von woanders als aus dem Internet, um das Zertifikat zu prüfen.

Weiter mit: [Standort-Gateway: Remote](#standort-gateway-remote).

## Standort-Gateway: Remote

Der Remote-Standort (ein Verein, dessen Omada-Netz von hier aus mitbetreut wird) hängt über **gw-remote** am Lab: einen NixOS-Container auf aldrin, der OpenVPN-Server für den Router des Standorts und im Mesh der Routing-Peer in dessen vier VLANs ist. Nur das Admin-Gerät erreicht die Geräte dort, nichts hinter dem Router erreicht das Lab. Ein Klick auf einen Kasten springt zum passenden Abschnitt.

### Aufbau

<figure class="nx-diagram">
<svg viewBox="0 0 680 490" role="img" aria-labelledby="gw-remote-title gw-remote-desc" xmlns="http://www.w3.org/2000/svg">
<title id="gw-remote-title">Anbindung des Remote-Standorts über gw-remote</title>
<desc id="gw-remote-desc">gusto erreicht über NetBird den Container gw-remote auf aldrin. Der ER7206 am Remote-Standort baut zwei OpenVPN-Tunnel dorthin auf, einen pro Uplink. Andere Peers haben keinen Zugriff, aus dem Standort kommen nur Antworten.</desc>
<style>
.nx-t { font-size: 14px; font-weight: 500; fill: #1f1e1d; }
.nx-s { font-size: 12px; fill: #6b6965; }
.nx-line { stroke: #b4b2a9; stroke-width: 0.75; fill: none; }
.nx-frame { fill: none; stroke: #b4b2a9; stroke-width: 0.75; stroke-dasharray: 4 4; }
.nx-box { fill: #fbfaf7; stroke: #b4b2a9; stroke-width: 0.75; }
.nx-gray rect { fill: #f1efe8; stroke: #5f5e5a; stroke-width: 0.75; }
.nx-gray .nx-t { fill: #444441; } .nx-gray .nx-s { fill: #5f5e5a; }
.nx-purple rect { fill: #eeedfe; stroke: #534ab7; stroke-width: 0.75; }
.nx-purple .nx-t { fill: #3c3489; } .nx-purple .nx-s { fill: #534ab7; }
.nx-coral rect { fill: #faece7; stroke: #993c1d; stroke-width: 0.75; }
.nx-coral .nx-t { fill: #712b13; } .nx-coral .nx-s { fill: #993c1d; }
</style>
<g class="nx-gray"><rect x="40" y="60" width="120" height="56" rx="8"/><text class="nx-t" x="100" y="83" text-anchor="middle">grammi</text><text class="nx-s" x="100" y="102" text-anchor="middle">NetBird-Mgmt</text></g>
<a href="#access"><g class="nx-purple"><rect x="40" y="158" width="120" height="56" rx="8"/><text class="nx-t" x="100" y="181" text-anchor="middle">gusto</text><text class="nx-s" x="100" y="200" text-anchor="middle">MacBook, Mesh</text></g></a>
<a href="#access"><g class="nx-gray"><rect x="40" y="290" width="120" height="56" rx="8"/><text class="nx-t" x="100" y="313" text-anchor="middle">Andere Peers</text><text class="nx-s" x="100" y="332" text-anchor="middle">keine Policy</text></g></a>
<rect class="nx-frame" x="190" y="60" width="260" height="380" rx="16"/>
<text class="nx-t" x="210" y="88">aldrin</text><text class="nx-s" x="210" y="106">Realtox DUS, feste IPv4</text>
<rect class="nx-box" x="210" y="120" width="220" height="300" rx="12"/>
<text class="nx-t" x="225" y="144">gw-remote (Container)</text>
<a href="#access"><g class="nx-purple"><rect x="230" y="158" width="180" height="56" rx="8"/><text class="nx-t" x="320" y="181" text-anchor="middle">NetBird-Router</text><text class="nx-s" x="320" y="200" text-anchor="middle">Policy: nur gusto</text></g></a>
<a href="#isolation"><g class="nx-gray"><rect x="230" y="224" width="180" height="56" rx="8"/><text class="nx-t" x="320" y="247" text-anchor="middle">nftables</text><text class="nx-s" x="320" y="266" text-anchor="middle">vom Standort: nur Antworten</text></g></a>
<a href="#failover"><g class="nx-coral"><rect x="230" y="290" width="180" height="56" rx="8"/><text class="nx-t" x="320" y="313" text-anchor="middle">tun-remote-uplink1</text><text class="nx-s" x="320" y="332" text-anchor="middle">udp/1194</text></g></a>
<a href="#failover"><g class="nx-coral"><rect x="230" y="356" width="180" height="56" rx="8"/><text class="nx-t" x="320" y="379" text-anchor="middle">tun-remote-uplink2</text><text class="nx-s" x="320" y="398" text-anchor="middle">udp/1195</text></g></a>
<rect class="nx-frame" x="475" y="60" width="165" height="360" rx="16"/>
<text class="nx-t" x="490" y="88">Remote-Standort</text>
<g class="nx-coral"><rect x="485" y="100" width="145" height="56" rx="8"/><text class="nx-t" x="557" y="123" text-anchor="middle">LAN</text><text class="nx-s" x="557" y="142" text-anchor="middle">VLANs 1, 79, 80, 81</text></g>
<line class="nx-line" x1="557" y1="156" x2="557" y2="176"/>
<a href="#profiles"><g class="nx-coral"><rect x="485" y="176" width="145" height="56" rx="8"/><text class="nx-t" x="557" y="199" text-anchor="middle">ER7206</text><text class="nx-s" x="557" y="218" text-anchor="middle">OpenVPN-Client 2.3.8</text></g></a>
<g class="nx-coral"><rect x="485" y="296" width="122" height="44" rx="8"/><text class="nx-t" x="546" y="323" text-anchor="middle">SFP WAN</text></g>
<g class="nx-coral"><rect x="485" y="362" width="122" height="44" rx="8"/><text class="nx-t" x="546" y="389" text-anchor="middle">WAN (CGNAT)</text></g>
<path class="nx-line" d="M622 232 L622 384 L609 384"/>
<path class="nx-line" d="M622 318 L609 318"/>
<line x1="160" y1="186" x2="227" y2="186" stroke="#7F77DD" stroke-width="1.5"/><path d="M222 182 L228 186 L222 190" stroke="#7F77DD" stroke-width="1.5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
<line x1="485" y1="318" x2="413" y2="318" stroke="#D85A30" stroke-width="1.5"/><path d="M418 314 L412 318 L418 322" stroke="#D85A30" stroke-width="1.5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
<line x1="485" y1="384" x2="413" y2="384" stroke="#D85A30" stroke-width="1.5" stroke-dasharray="5 4"/><path d="M418 380 L412 384 L418 388" stroke="#D85A30" stroke-width="1.5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
<line x1="40" y1="462" x2="80" y2="462" stroke="#D85A30" stroke-width="1.5"/>
<text class="nx-s" x="90" y="466">Tunnel aktiv, Metrik 100</text>
<line x1="270" y1="462" x2="310" y2="462" stroke="#D85A30" stroke-width="1.5" stroke-dasharray="5 4"/>
<text class="nx-s" x="320" y="466">Reserve, Metrik 200</text>
<text class="nx-s" x="40" y="486">Pfeil = Richtung des Verbindungsaufbaus</text>
</svg>
</figure>

### Wer darf rein

Nur das Admin-Gerät: Die vier NetBird-Policies `remote-*` (`terraform/netbird/remote.tf`, eine je VLAN) haben `admin-workstations` als Quelle, also gusto, und keine Personengruppe. Alle anderen Peers bekommen die Route gar nicht erst. Ist gusto selbst am Standort, fällt die Route weg (Posture-Check `not-at-remote`), dann geht der Verkehr direkt.

gw-remote selbst steckt in der Gruppe `remote-devices`, nicht in `servers`: Es beendet Tunnel aus einem Netz, das andere betreiben, und erreicht deshalb nur, was ihm ausdrücklich erlaubt ist, nämlich grammis Metrik- und Log-Eingang (`remote-devices-telemetry`, TCP 8437 – vmauth, nur schreiben, nur als es selbst), wie cuckoosegg.

### Abschottung

Aus dem Standort kommt nichts ins Lab. Dafür sorgen drei Schichten:

- **Container mit eigenem Netz-Namespace** auf aldrin: `tun-remote-*` und ein eigenes `nb-mesh` treffen nie auf aldrins vertrauenswürdiges Mesh-Interface. Kein eigener Kernel – das war die bewusste Abwägung gegenüber einer VM (2026-10-22).
- **nftables im Container** (`hosts/gw-remote/container.nix`): Die Tunnel sind nicht trusted. In den Tunnel dürfen neue Verbindungen nur von den Mesh-Adressen der Admin-Geräte (`admin-peers.json`), aus dem Tunnel kommen nur Antworten (`established,related`), an den Container selbst gar nichts. Masquerade je Tunnel: Der Standort sieht nur die Tunneladresse von gw-remote und braucht keine Route zurück.
- **nftables auf aldrin** (`hosts/aldrin/gw-remote.nix`): Die OpenVPN-Ports werden nur von den Adressen der beiden Anschlüsse an den Container weitergeleitet, der Container erreicht nur das Internet, weder aldrin noch dessen Mesh.

Kein CrowdSec auf den Ports: Der Bouncer hängt nur am Input-Hook, die Ports werden aber weitergeleitet, und Community-Blocklisten führen CGNAT-Adressen. Schutz sind der Quellfilter und `tls-auth`.

Getestet am 2026-11-02: gusto erreicht die Geräte, ursalia und aldrin nicht; vom ER7206 aus bleiben gw-remote, aldrins Seite des Containers und Mesh-Adressen ohne Antwort.

### Tunnel und Failover

Ein OpenVPN-Server je Uplink, nicht einer für beide Clients: Mit einem Server würden beide Clients dieselben Netze per `iroute` anmelden, und OpenVPN statt des Kernels wählte, wer den Verkehr bekommt – ohne sauberen Rückweg, wenn der aktive wegfällt. Mit zwei Servern sind es zwei tun-Interfaces, und der Kernel wählt per Routen-Metrik.

| Uplink | Leitung am ER7206 | Port | Interface | Metrik |
| --- | --- | --- | --- | --- |
| uplink1 | SFP WAN, Vodafone, feste IPv4 | udp/1194 | `tun-remote-uplink1` | 100 |
| uplink2 | WAN, CGNAT | udp/1195 | `tun-remote-uplink2` | 200 |

`client-connect` setzt die Routen zu den VLANs, sobald der Client eines Uplinks verbunden ist, `client-disconnect` nimmt sie wieder heraus. OpenVPN läuft dafür ohne root, nur mit `CAP_NET_ADMIN`. Die VLANs kommen aus dem Inventar (Netze mit `site: "remote"`), die Ports, Transfernetze und Metriken aus `hosts/gw-remote/site.json`.

`keepalive 2 10`: Fällt ein Uplink aus, merkt gw-remote das nach 20 s. Im Test mit dem vorherigen `keepalive 10 60` war der Standort genau 120 s nicht erreichbar, das Zurückwechseln kostete 3 s. Verbindungen, die während des Ausfalls über uplink2 aufgebaut wurden, behalten nach dem Zurückwechseln dessen Masquerade-Adresse und können abbrechen.

### Profile am ER7206

Der ER7206 (Firmware 1.4.3) bringt **OpenVPN 2.3.8** mit. Daraus folgt:

- kein `tls-crypt`: Ein Profil damit verwirft er stillschweigend – kein Paket, kein Log, keine Sitzung. Deshalb `tls-auth`.
- kein Aushandeln des Ciphers: Der Server bietet GCM zuerst an und fällt für ihn auf `AES-256-CBC` mit `auth SHA256` zurück.
- Der Controller nimmt als Server nur eine IP, keinen Namen. `just gw-remote-ovpn` schreibt aldrins Adresse ins Profil.
- Die VPN-Statusseite des Controllers bleibt für diese Clients leer, auch wenn der Tunnel steht. Den Zustand zeigen die Metriken von gw-remote.

Neues Profil (braucht den Workstation-Key):

```bash
just gw-remote-ovpn uplink1 ~/Downloads/remote-uplink1.ovpn
```

Im Controller als VPN-Client vom Typ OpenVPN anlegen (Name `remote_uplink1`, Bindestriche nimmt er nicht), Modus Certificate, Interface SFP WAN (uplink1) bzw. WAN (uplink2), alle vier VLANs als lokale Netze. Danach die Datei löschen. `just gw-remote-pki` legt die CA, das Server- und die beiden Client-Zertifikate an; der CA-Schlüssel wird verworfen, ein neuer Client heißt neue CA und neue Profile.

### Überwachung

gw-remote schickt Metriken und Logs an grammi wie jeder Host. Dazu kommen je Uplink `nixlab_remote_uplink_connected`, `…_connected_since_timestamp_seconds` und die Bytes der laufenden Sitzung (`hosts/gw-remote/uplink-metrics.nix`, aus der Status-Datei von OpenVPN). Alarme: **RemoteUplinkDown** (ein Uplink seit 30 min getrennt – auch wenn eine Adresse aus dem Quellfilter gefallen ist) und **RemoteSiteUnreachable** (keiner seit 10 min). Dashboard: Zeile „Site tunnels“ in Homelab / NetBird.

### Betrieb

- **Befehle im Container:** `ssh root@aldrin.peer.homelab.example systemd-run -M gw-remote --wait --pipe -q -E PATH=/run/current-system/sw/bin /run/current-system/sw/bin/bash -c '…' </dev/null`. Nicht `nixos-container run` ohne Terminal: Das bleibt gestoppt hängen und hält das init des Containers am Leben (2026-11-02).
- **Erstes Deploy:** Die NetBird-Anmeldung im Container ist bewusst kein Boot-Job (`Type=exec`). aldrin bringt seine Seite der Container-Verbindung erst hoch, wenn der Container „gebootet“ meldet – eine wartende Anmeldung hatte das verklemmt.
- **Adresse von uplink2 geändert:** RemoteUplinkDown feuert, die neue Adresse steht in OpenVPNs Log oder per `tcpdump` auf aldrin; dann `sources.uplink2` in `hosts/aldrin/gw-remote.nix` anpassen. Ob die zusätzlich erlaubte Einzeladresse noch gebraucht wird, wird Ende November 2026 anhand der Logs geprüft.

Weiter mit: [Web Application Firewall](#web-application-firewall).

## Web Application Firewall

CrowdSec liest auf jedem Host die Access-Logs von nginx und Traefik und sperrt Adressen, die auffallen (`modules/crowdsec.nix`). Das geschieht im Nachhinein: Der eine Request, der eine Lücke ausnutzt, ist dann schon beim Dienst angekommen. Die WAF (Input `crowdsec-waf`, seit 2026-10-25) prüft jeden Request, bevor der Proxy ihn weiterreicht – mit CrowdSecs AppSec-Komponente, also derselben Engine, denselben Alerts und denselben Bans. Seit #4 (2026-11-16) läuft sie auf jedem Host mit öffentlicher Front Door (nginx auf zummi und aldrin, Traefik auf grammi) und, für die Listener des NetBird-Proxys mit öffentlichen Pfaden, auf ursalia.

### Aufbau

| Teil | Was es tut |
| --- | --- |
| AppSec (Teil von CrowdSec) | wertet die Regeln auf `127.0.0.1:7422` aus, erzeugt Alerts |
| nginx: OpenResty + Lua-Bouncer (`crowdsec-lua-bouncer`) | zummi, aldrin, ursalia: schickt in der Access-Phase jeden Request der gelisteten vhosts an AppSec und setzt die Antwort um; OpenResty ersetzt nginx (dasselbe NixOS-Modul, Lua eingebaut) |
| Traefik: CrowdSec-Plugin (`crowdsec-traefik-plugin`) | grammi: Middleware `waf` an den Routern, die sie nennen, als lokales Plugin geladen |
| Firewall-Bouncer | setzt Bans wie bisher in nftables um, auf allen Ports |

Das WAF-Modul (`services.crowdsecWaf`) und seine beiden Pakete kommen aus unserem öffentlichen Flake [admin/nixos-crowdsec-waf](https://github.com/tioan/nixos-crowdsec-waf) (Input `crowdsec-waf`, #327 Punkt 9), per Tag gepinnt und mit `just bump crowdsec-waf <tag>` angehoben. Es enthält keine Lab-Werte; der Host sagt, welche Namen hindurchgehen und wie. Seine neutralen Standards: die eigenen Regeln im Namensraum `local` (`ruleNamespace`), einzeln abschaltbar (`ownRules.noServerSideScripts.enable`, `ownRules.foreignStackProbing.enable`), Metriknamen ohne Präfix (`metricPrefix`), die Loopback-Whitelist (`neverBanLoopback`) und seine eigenen Pakete. `modules/waf-lab.nix` ergänzt den Lab-Teil: Namensraum `homelab` und Präfix `nixlab_` (Regelnamen, Ausnahmen, Alarme und Dashboards bleiben damit, wie sie waren), die Pakete über das Overlay des Flakes (`pkgs.nixlab.*`, aus den Dateien des Inputs gebaut, per `hotfix` erreichbar), den Bouncer-Schlüssel aus `hosts/<host>/waf.yaml` (sops) und die Metrik „AppSec antwortet“.

### Regeln

| Regeln | Phase | Folge (Block) |
| --- | --- | --- |
| `crowdsecurity/appsec-virtual-patching` – rund 200 Regeln für bekannte CVEs | in-band | 403 |
| `crowdsecurity/appsec-generic-rules` – `.env`, `.git`, SSTI, … | in-band | 403 |
| `homelab/no-server-side-scripts` – `.php`, `.asp(x)`, `.jsp`, `.cgi`, `/cgi-bin/` | in-band | 403 |
| `homelab/foreign-stack-probing` – `/wp-admin`, `/phpmyadmin`, `/actuator`, `/owa`, `.aws`, `.ssh`, … | in-band | 403 |
| Methoden-Allowlist pro Name (`allowedMethods`) | in-band | 403 |
| `crowdsecurity/appsec-crs` – OWASP Core Rule Set | out-of-band | kein Block; Ban, wenn der Bucket überläuft (Kapazität 5, alle 30 s leert sich ein Token) |

Die IP wird gesperrt, sobald zwei *verschiedene* In-Band-Regeln innerhalb von 60 s anschlagen (`crowdsecurity/appsec-vpatch`). Die beiden eigenen Regeln sind das grobe Netz unter den CVE-Regeln: Kein öffentlicher Dienst hier läuft mit PHP, ASP, JSP oder CGI.

### Modi, pro Name

`services.crowdsecWaf.mode` ist der Standard, `services.crowdsecWaf.hosts."<name>".mode` überschreibt ihn:

- **`block`**: In-Band-Treffer bekommen eine 403, Treffer füttern die Ban-Szenarien.
- **`detect`**: In-Band-Treffer werden mit „allow“ beantwortet und ihre Events verworfen – nichts wird blockiert, kein Ban-Szenario sieht sie; die Alerts bleiben (`cscli alerts list`). Jeder neue Name beginnt hier für eine Woche.

Die log-basierten HTTP-Szenarien aus `modules/crowdsec.nix` hängen nicht vom Modus ab.

Als welcher Name ein Request zählt: auf nginx der Server-Block, der ihn bedient (sein `server_name`) – für Modus, Ausnahmen und Zähler gleichermaßen. nginx wählt diesen Block ohne Rücksicht auf Groß- und Kleinschreibung, einen Punkt am Ende und den Port, und bleibt bei einem unbekannten Host (eine IP, ein erfundener Name) beim Block aus dem TLS-Servernamen; das Modul gibt AppSec den Namen dieses Blocks statt des Host-Headers, wie er kam. Bis #788 verglich AppSec den rohen Header, solche Requests an einen Namen in `detect` wurden also im Standardmodus des Hosts beurteilt – auf aldrin `block` – und ihre 403 unter dem Detect-Namen gezählt (#4). Bei Traefik passt ein Router nur auf seine eigenen Namen, die Frage stellt sich dort nicht.

Weder WAF-Treffer noch Log-Szenarien sperren die eigenen Adressen des Labs, die Mesh-Netze oder Loopback (Parser-Whitelists `homelab/lab-hosts` in `modules/crowdsec.nix` und, aus dem WAF-Modul, `homelab/loopback`; auf einem Host ohne WAF trägt `homelab/lab-hosts` Loopback selbst). Loopback zählt, weil der Firewall-Bouncer auch auf `lo` nach Quelladresse verwirft: Eine Sperre von `127.0.0.1` würde die Dienste des Hosts voneinander trennen.

### Ausnahmen

Alle pro Name, unter `services.crowdsecWaf.hosts."<name>"`:

- `exclusions = [ { rules = [ … ]; crsIds = [ … ]; paths/pathPrefixes/methods = [ … ]; } ]` – In-Band-Regeln (per Name) oder CRS-Regeln (per ID) nur für die passenden Requests abschalten.
- `allowedMethods = [ … ]` – jede andere Methode zählt wie ein Regeltreffer.
- `skipInspection = [ { pathPrefixes = [ … ]; methods = [ … ]; } ]` – nur nginx: Der Request geht gar nicht an AppSec (große Upload-Bodies; der Bouncer würde sie sonst ganz puffern). Bans gelten weiter.

| Name / Pfad | Behandlung | Grund |
| --- | --- | --- |
| `auth.homelab.example` (Pocket ID) | Block; CRS 931100 aus auf `/authorize` und `/api/oidc/token`; Methoden-Allowlist | native OIDC-Clients melden sich mit `redirect_uri=http://127.0.0.1:<port>` an; drei Wochen ohne Treffer auf einen echten Client |
| `mesh.homelab.example` Dashboard und `/oauth2/` (NetBird) | Block seit 2026-12-03, davor Detect ab 2026-11-16 | eine falsche Sperre trennt alle hinter dieser Adresse vom Mesh |
| NetBird API, gRPC, Relay | nie hinter der WAF | authentifizierter Maschinenverkehr |
| `s3.aldrin.homelab.example` (S3, `/nix-cache/`), `garage-ui`, `doku` | nicht hinter der WAF | signierte oder binäre Bodies bzw. nur im Mesh; Bucket-Whitelist aus #307 |
| `cloud.homelab.example` (OpenCloud) | Block; `no-server-side-scripts` aus auf `/remote.php`, `/status.php`, `/ocs/`; CRS 911100 aus für WebDAV-Methoden, PUT, PATCH und DELETE, CRS 942290 aus auf `/graph/`; POST/PUT/PATCH-Bodies auf `/remote.php/dav/`, `/remote.php/webdav/`, `/dav/`, `/data/` ungeprüft | die Sync-Clients nutzen ownClouds Pfade und WebDAV; Uploads mit `proxy_request_buffering off` |
| `mail.homelab.example` (Stalwart: OAuth-Login, JMAP) und `webmail.homelab.example` (Bulwark) | Detect ab dem ersten Deploy (mit #911), danach Block; webmail: CRS 911100 aus für PUT und DELETE unter `/api/auth/` (Bulwarks Session- und Token-Routen) und auf `/api/plugin-secrets` (Plugin-Zugangsdaten), POST-Bodies unter `/api/plugin-proxy` ungeprüft (Paperless-Uploads, #1169); mail: `no-server-side-scripts` und `foreign-stack-probing` aus auf `/jmap/download/`; POST-Bodies unter `/jmap` ungeprüft | Downloads tragen den Dateinamen des Anhangs im Pfad; Uploads bis 50 MB und Entwürfe mit HTML, das die Out-of-Band-CRS als XSS liest (#853, #695) |
| `karakeep.homelab.example` (Proxy-Listener von Karakeep) | Block; CRS 911100 aus für PUT, PATCH und DELETE unter `/api/v1/` | die REST-API (floccus, Apps) nutzt sie; sechs in einem Sync sperrten die Heimleitung (#544) |
| `inv.homelab.example` (Proxy-Listener von OpenInvento) | Block; CRS 911100 aus für PUT, PATCH und DELETE unter `/api/` | die App ändert und löscht über ihre REST-API |
| `readeck.homelab.example` (Proxy-Listener von Readeck) | Block, CRS in Band (siehe Hosts); CRS 911100 aus für PATCH und DELETE | Labels, Markierungen und Löschen nutzen sie; die Methoden-Allowlist gilt weiter (#571) |
| `short.homelab.example`, `fotos.homelab.example`, `grafana.homelab.example` (nur die Pfade öffentlicher Dashboards) | Block | öffentlich, ohne Login, in den Detect-Daten nur Scanner |
| ACME, MQTT 8883, Home-Assistant-App | nichts zu tun | DNS-01 / tls-alpn, reines TCP, und HA läuft über den NetBird-Proxy, nicht über diese Front Doors |

### Große Requests

Das Modul begrenzt die Arbeit, die AppSec pro Request leistet:

| Schutz (Input `crowdsec-waf`) | Wirkung |
| --- | --- |
| `crsMaxBodySize` (32 KiB) | die Out-of-Band-Regeln lesen größere Bodies nicht; Request-Zeile und Header werden weiter bewertet, und die In-Band-Regeln sehen den Body weiterhin |
| `alertMaxMatchedZones` (500) | trifft ein Request mehr Felder, entsteht kein Alert; er wird trotzdem abgewiesen (In-Band) bzw. zählt für eine Sperre. In den Regel-Metriken (`cs_appsec_rule_hits`) bleibt er sichtbar |
| Traefik `maxHeaderBytes` 32 KiB (`hosts/grammi/traefik.nix`) | Header so groß, wie nginx sie standardmäßig annimmt, statt Traefiks 1 MB |

Die In-Band-Regeln (Virtual Patching und generische Regeln) haben keine Body-Grenze unterhalb von AppSecs eigener von 10 MiB.

Ein Body über 10 MiB wird anhand seiner ersten 10 MiB beurteilt (`SetBodySizeExceededAction("partial")`). AppSec lehnt ihn standardmäßig ab, womit im Modus `block` jeder größere Upload über nginx eine 403 bekam – Fotos und Videos auf `fotos`, Importe in Readeck; im VM-Test mit 11, 40 und 150 MiB gemessen. Traefiks Plugin kürzt selbst auf 10 MiB, dort wurde nichts abgelehnt. Der Preis: Was hinter 10 MiB Füllbytes steht, wird nicht gesehen.

### Heimanschluss

Der Heimanschluss hat eine dynamische Adresse und wurde schon gesperrt: `http-crawl-non_statics` und `http-probing` erwischten eine Workstation bei `tofu apply` und den ersten nächtlichen Prebuild. Seit #444 (sobald ausgerollt) verwirft CrowdSec die Sperre für diese Szenarien (und `homelab/http-malformed-request`, dazu `http-admin-interface-probing`, seit der Test des öffentlichen Pfads der Webmail den Anschluss auf sunni gesperrt hat, #853), wenn die Quelle die aufgelöste IPv4-Adresse ist oder im aufgelösten IPv6-Präfix liegt:

- gruffi hält einen dyndns-Namen auf den Adressen des Anschlusses (`uplinks.home.dyndnsName` in `inventory.json`; A die IPv4, AAAA gruffis eigene Adresse im delegierten Präfix). Der Name liegt in einer eigenen Zone `dyn.homelab.example`, delegiert per DNSControl: deSECs Mindest-TTL gilt pro Zone, 900 s für `homelab.example`, die dyndns-Zone bekommt eine niedrigere. Das Skript `openwrt/gruffi/ddns-home.sh` läuft, wenn die Leitung hochkommt, und alle 15 Minuten; sein deSEC-Token darf nur diese beiden Records schreiben (`terraform/desec-tokens`).
- Auf den öffentlichen Hosts löst eine Postoverflow-Whitelist (`modules/crowdsec-dynamic-allow.nix`) den Namen auf, wenn ein Szenario auslöst, und verwirft die Sperre, wenn die Quelle die A-Adresse ist oder im Präfix des AAAA liegt (`ipv6PrefixLength` aus dem Inventar). Scheitert der Lookup, gibt es keine Ausnahme.
- Die WAF weist schädliche Requests von zu Hause weiter mit 403 ab; nur die Sperre entfällt. Brute-Force-, CVE- und WAF-Szenarien sperren den Heimanschluss weiterhin, ein kompromittiertes Gerät zu Hause fällt also trotzdem auf. Keine LAPI-Allowlist: Die prüft in CrowdSec 1.7.8 auch AppSec und würde die Adresse dann gar nicht mehr in-band blocken.
- Nicht abgedeckt: die Community-Blocklist und von Hand gesetzte Sperren.
- Stalwart auf sunni sperrt selbst (Fehlanmeldungen, Scanner-Pfade wie `*.php*`), standardmäßig für immer. Seit #1019 hält dort ein Timer (`modules/stalwart-dynamic-allow.nix`) `AllowedIp`-Einträge für denselben Namen und dasselbe Präfix, je einen Tag gültig und verlängert, solange der Name auflöst. Stalwart kann nicht nach Grund ausnehmen: Fehlanmeldungen von zu Hause sperrt es also auch nicht. Ein Test von zu Hause mit `/jmap/x.php` sperrt den Anschluss nicht mehr aus Webmail, IMAP und Submission aus.

Metriken: `cs_node_wl_hits_ok_total{name="homelab/home-line"}` (verworfene Sperren), `nixlab_crowdsec_dynamic_allow_addresses{family}` pro Host, `nixlab_stalwart_dynamic_allow_entries{family}` auf sunni, `gruffi_ddns_in_sync` und Verwandte von gruffi. Alarme `CrowdsecHomeExemptionUnresolved`, `CrowdsecHomeExemptionStale`, `StalwartHomeExemptionMissing`, `StalwartHomeExemptionStale`, `GruffiDyndnsOutOfSync`, `GruffiDyndnsNotRunning`. Dashboard: Web & Security, Zeile „Home line exemption“.

### Ausfall

`services.crowdsecWaf.failOpen = true` (Standard): Ist AppSec nicht erreichbar oder antwortet nicht rechtzeitig, gehen Requests ungeprüft durch – Pocket ID, der NetBird-Login und die Sync-Clients sollen nicht mit CrowdSec ausfallen. Keiner der beiden Bouncer kann das pro Name entscheiden. Das Traefik-Plugin würde von sich aus blockieren, wenn AppSec oder die LAPI nicht erreichbar sind, und bis zum ersten Abruf der Sperren; das Modul schaltet all das ab.

Wie lange „rechtzeitig“ ist: `services.crowdsecWaf.appsecTimeout` (500 ms, das `APPSEC_PROCESS_TIMEOUT` des Bouncers) beim nginx-Bouncer; das Traefik-Plugin wartet `httpTimeoutSeconds` (10 s). Den teilt es mit dem vollen Abruf der Sperrliste, der mit 2 s auf grammi jede Minute scheiterte (2026-11-19); er bleibt deshalb beim Plugin-Standard, ein crowdsec-Neustart antwortet ohnehin sofort mit `connection refused`. Traefik hat keinen Zähler pro Request; es loggt `appsecQuery:unreachable` (ohne Router) für jeden Request, den es ungeprüft durchließ, und eine VictoriaLogs-Regel zählt das. Ein Request, zu dem AppSec kein Urteil abgab, zählt auf nginx als `result="unchecked"` (#413): Das Modul umhüllt den AppSec-Aufruf des Bouncers und wertet dessen Fehler-Rückgabe aus. Das deckt Zeitüberschreitung, nicht lauschendes AppSec (`connection refused`) und ein AppSec ab, das bei zu großem Body die Verbindung schließt. Eine 401 oder 5xx von AppSec liefert keinen Fehler und sieht bei fail open aus wie eine 200; die deckt die Probe ab. Mit `failOpen = false` werden dieselben Requests abgewiesen und zählen trotzdem als unchecked. Gemessen 2026-11-05..19: fast alle kamen, während crowdsec neu startete (nächtliches Hub-Index-Update um 00:01, Deploys) – meist `connection refused`, ein längerer Timeout hätte also nicht geholfen; AppSecs eigene Verarbeitung blieb auf jedem Host bei p99,9 unter 25 ms.

### Metriken und Alarme

| Metrik | Quelle |
| --- | --- |
| `nixlab_waf_requests_total{vhost, result="refused"\|"unchecked"\|"passed"}` | nginx, pro vhost, in der Log-Phase gezählt (`127.0.0.1:9932/metrics`, von vmagent abgeholt) |
| `nixlab_waf_appsec_duration_seconds` (Histogramm) | nginx, pro Host: wie lange der Bouncer auf AppSec wartete, Request-Body eingeschlossen; eine Zeitüberschreitung zählt mit ihrer vollen Wartezeit |
| `traefik_router_requests_total{code="403"}` auf `metrics-public`, `mesh-oauth2`, `mesh-oauth2-meta`, `mesh-dashboard` | Traefik auf grammi |
| `nixlab_waf_appsec_up` | Textfile-Writer `waf-appsec-up`, einmal pro Minute: AppSec antwortet auf seinem Port |
| `nixlab_waf_appsec_probe_ok` | derselbe Writer: eine harmlose Anfrage mit dem Bouncer-Key bekam eine 200 |
| `cs_appsec_reqs_total`, `cs_appsec_block_total`, `cs_appsec_rule_hits` | CrowdSec selbst |

Die Probe (`services.crowdsecWaf.probe.package`) schickt ihre Anfrage von `127.0.0.2` (`services.crowdsecWaf.probe.address`) mit dem Bouncer-Key des Hosts, den der Writer als systemd-Credential bekommt. CrowdSec versieht seine AppSec-Zähler mit der Absenderadresse der Verbindung (`source`), bei allem, was ein Bouncer weiterreicht, also `127.0.0.1`; vmagent verwirft die Serien mit der Adresse der Probe (`services.crowdsecWaf.probe.metricRelabelConfigs`), die Zähler zeigen also nur Bouncer-Traffic. Die Laufzeit-Histogramme tragen `source` ebenfalls und werden genauso gefiltert. Ohne Key (ein Host vor `just waf-key` oder eine nicht lesbare Key-Datei) öffnet die Probe nur eine TCP-Verbindung; `nixlab_waf_appsec_up` heißt dann „der Port nimmt Verbindungen an“, nicht „AppSec antwortet per HTTP“. Bei nicht lesbarem Key ist `nixlab_waf_appsec_probe_ok` 0. Bis #452 fragte die Probe ohne Key, und CrowdSec loggte einmal pro Minute „missing API key“ als Fehler.

Alarme (`hosts/grammi/alerting/security.nix`): `WafAppsecDown` (5 Minuten keine Antwort), `WafAppsecProbeFailed` (antwortet, aber die Anfrage mit Key scheitert 10 Minuten lang: Key gesperrt oder Regeln kaputt; auch wenn `nixlab_waf_appsec_key_configured` 0 ist, ein Host mit WAF und noch ohne `just waf-key`, bei dem die Probe allein `up=1` meldet), `CrowdsecFirewallBouncerSilent` (kritisch: der Firewall-Bouncer eines CrowdSec-Hosts hat 15 Minuten lang keine angenommene LAPI-Anfrage gestellt, sein Key fehlt also, ist falsch oder widerrufen – auf jedem Host in `cs_info`), `WafBlocksHigh` (mehr als 100 abgewiesene Requests pro Stunde auf einem Namen), `WafUncheckedHigh` (mehr als 10 ungeprüfte Requests in 15 Minuten auf einem Namen, 30 Minuten lang – ein Neustart-Schub löst ihn nicht aus; für Traefik pro Host aus dem Journal, `hosts/grammi/alerting/journal.nix`). Dashboard: Web & Security, Zeile „AppSec WAF“.

### Hosts

| Host | Namen | Modus |
| --- | --- | --- |
| zummi | `auth.homelab.example` | Block (seit 2026-11-08) |
| aldrin | `short.homelab.example`, `fotos.homelab.example` | Block (#4) |
| ursalia | `inv.homelab.example` (Proxy-Listener von OpenInvento, vor den öffentlichen Fundseiten-Pfaden) | Block (#503); Ausnahme unter `/api/` siehe oben |
| ursalia | `karakeep.homelab.example` (Proxy-Listener) | Block (Standard des Hosts); Ausnahme unter `/api/v1/` siehe oben |
| ursalia | `readeck.homelab.example` (Proxy-Listener) | Block, mit Methoden-Allowlist (GET, HEAD, POST, PATCH, DELETE, OPTIONS); CRS in Band im Modus `detect` seit dem Deploy von #571 (Treffer alarmiert, nicht abgewiesen; `block` folgt nach ein, zwei Tagen ohne Fehlalarme; Option `crsInBand`, reine CRS-Treffer füttern keinen Ban) |
| aldrin | `cloud.homelab.example` | Block (seit 2026-11-30, #4) |
| grammi | `grafana.homelab.example` (nur die Pfade öffentlicher Dashboards) | Block (#4) |
| grammi | `mesh.homelab.example` (Dashboard, `/oauth2/`) | Block (seit 2026-12-03) |

ursalia hat seit #503 eine eigene CrowdSec-Engine (`modules/crowdsec.nix`, dasselbe Modul wie auf den öffentlichen VMs; seine `secrets.yaml` braucht `crowdsec_enroll_token` und `crowdsec_bouncer_api_key`), nur für NetBird-Proxy-Listener mit öffentlichen Pfaden. Diese Listener nutzen `lab.vhosts.<name>.realip`; WAF und Anwendung sehen so den Besucher und nicht die Mesh-Adresse des Proxys.

Ein Traefik-Plugin auf grammi schützt die Dienste anderer Hosts nicht: Traefik reicht diese Namen als TCP an den NetBird-Proxy durch, der seine Ziele direkt erreicht.

### Einen Host oder Namen hinzufügen

1. `services.crowdsecWaf.enable = true;` und `./modules/waf-lab.nix` in die Module des Hosts in `flake.nix` (die öffentlichen VMs haben es über das Profil `public-vm`); `waf` in die Zeile des Hosts in `.sops.yaml`. nginx: `lab.vhosts."<name>".waf = true;` (oder `services.crowdsecWaf.nginx.vhosts`). Traefik: Der Router nennt `config.services.crowdsecWaf.traefik.middleware`.
2. Neue Namen in `detect`: `services.crowdsecWaf.hosts."<name>".mode = "detect";`.
3. Deployen. Die AppSec-Engine läuft dann; noch fragt sie kein Proxy.
4. `just waf-key <host>` – registriert `nginx-appsec` bzw. `traefik-appsec` bei der LAPI des Hosts und schreibt den Schlüssel nach `hosts/<host>/waf.yaml`. Committen, deployen.
5. Prüfen: `cscli bouncers list` zeigt den Bouncer mit frischem Abruf; `curl -I https://<name>/crowdsec-test-NtktlJHV4TfBSK3wvlhiOBnl` löst einen Test-Alert aus.
6. Nach einer Woche ohne Fehlalarme: `mode = "detect"` entfernen.

Test: `just test-vm waf` (der VM-Test des Inputs, dort `tests/vm.nix`; seine Auswertungsprüfungen laufen als `crowdsec-waf-eval` in `just flake-check`) – bösartiger Request über nginx und Traefik blockiert, Ausnahmen gehen durch, Detect alarmiert nur, bei gestopptem CrowdSec fail open, und ein AppSec, das nie antwortet: Der Request wartet `appsecTimeout`, geht durch und zählt als unchecked; große Requests bekommen jenseits der Grenzen keine Out-of-Band-Prüfung des Bodys und keinen Alert (eine eigene Regel vertritt die CRS). Ein Body über 10 MiB wird nicht abgelehnt, und die In-Band-Regeln sehen seinen Anfang. Modus, Ausnahmen und Zähler folgen dem nginx-Server-Block, wie auch immer der Host-Header aussieht, über HTTP/1.1 und HTTP/2 (#788). Loopback wird nie gesperrt, derselbe Treffer von einer anderen Adresse schon. Der Test fährt das Modul mit seinen eigenen Standards (Pakete, kein Metrik-Präfix) und einem eigenen Namensraum; die Auswertungsprüfungen stellen sicher, dass eine abgeschaltete eigene Regel weder Regeldatei noch Neustart-Auslöser noch In-Band-Glob hinterlässt.

Quellen: Die nginx-Anbindung folgt CrowdSecs [`crowdsec_nginx.conf`](https://github.com/crowdsecurity/cs-nginx-bouncer/blob/067541cdfff4b650182d819e92c04a207aa2fbb5/nginx/crowdsec_nginx.conf) aus cs-nginx-bouncer v1.2.3 (MIT); die Lua-Bibliothek ist CrowdSecs [lua-cs-bouncer v1.0.19](https://github.com/crowdsecurity/lua-cs-bouncer/tree/ec94d512927cf70be865686e4eb928d128189633) (MIT); das Traefik-Plugin ist maxlerebourgs [crowdsec-bouncer-traefik-plugin v1.8.1](https://github.com/maxlerebourg/crowdsec-bouncer-traefik-plugin/tree/f9c85b1472d618e9188a025c9b2308d0b27e5321) (Apache-2.0).

Weiter mit: [Web-Grundlage: Header, Standard-Server, vHosts](#web-grundlage-header-standard-server-vhosts).

## Web-Grundlage: Header, Standard-Server, vHosts

Jede Web-Front des Labs verhält sich in drei Punkten gleich, einmal festgelegt in [`modules/web-baseline.nix`](modules/web-baseline.nix) (nginx auf aldrin, ursalia und zummi) und in `hosts/grammi/netbird.nix` (Traefik auf grammi). Entschieden am 2026-11-15 (Issues #308, #12, #234, #319).

### Security-Header

| Header | Wert |
| --- | --- |
| `Strict-Transport-Security` | `max-age=31536000` (ein Jahr) |
| `X-Content-Type-Options` | `nosniff` |
| `Referrer-Policy` | `strict-origin-when-cross-origin` |
| `X-Frame-Options` | `SAMEORIGIN` |

Die Werte stehen einmal in der Option `lab.web.securityHeaders`; nginx und Traefik erzeugen sie beide daraus.

- **nginx** setzt sie auf `http`-Ebene, also erben sie jeder Server und jede Location: die vHosts, die Doku-Seite, die Listener für den NetBird-Proxy (der Proxy reicht die Header über HTTPS an den Browser weiter) und jeder später hinzukommende vHost.
- **Sendet die Anwendung einen Header selbst, gilt ihrer.** Jeder Header läuft über eine `map` auf `$upstream_http_<name>`; ein leerer Wert lässt `add_header` ihn auslassen. OpenCloud, paperless und HealthLog senden eigene, teils strengere Werte (HealthLog: HSTS mit `includeSubDomains; preload`, `X-Frame-Options: DENY`) – die bleiben unverändert, ohne zweite Kopie daneben.
- **`always`**, damit auch die Wartungsseite und nginx' eigene Fehlerseiten sie tragen.
- **Vererbung in nginx:** Eine Ebene mit eigenem `add_header` erbt keinen von oben. Eine solche Location muss die gemeinsamen Zeilen wiederholen (`config.lab.web.nginx.headers`; heute nur die `@share`-Seite von paperless). Sonst schlägt die Evaluation fehl.
- **Traefik** auf grammi (die Router von `mesh.homelab.example` in `netbird.nix`, die Router des Apps-Entrypoints in `traefik.nix`): eine `headers`-Middleware, jeweils als erste in der Kette, damit auch die 429 der Rate-Limits und die Fehlerseiten sie tragen. Anders als nginx ersetzt sie einen Header, den das Backend gesendet hat. NetBird, Caddy, Mealie, Grist, logchef, VictoriaMetrics/-Logs und Alertmanager senden keinen davon; Grafana (`metrics`) sendet `X-Frame-Options: deny` und `nosniff`, deshalb bekommen seine Router eine Variante ohne diese beiden (`security-headers-grafana`) – `SAMEORIGIN` würde sein `deny` abschwächen. Die zur Laufzeit geschriebenen Wartungs-Router haben keine Header.

**Warum HSTS ohne `includeSubDomains` und `preload`:** Auf einem Dienstnamen wie `cloud.homelab.example` gilt der Zusatz nur für Namen *darunter*, und davon gibt es keine; nur auf `short.homelab.example` (eine Apex-Domain) würde er künftige Unternamen erfassen, die dann vom ersten Tag an HTTPS haben müssten. `preload` wird nur für Apex-Domains angenommen. HSTS auf `homelab.example` selbst wäre der Schritt mit Wirkung (er schließt das Unterschieben von Cookies über unverschlüsseltes HTTP von jedem `*.homelab.example`), träfe aber auch die Geräteseiten unter diesem Namen – eine eigene Entscheidung. Rückweg für jeden Namen: `max-age=0` über HTTPS senden, dann vergisst jeder Browser den Eintrag beim nächsten Besuch.

### Standard-Server

Eine Anfrage für einen Namen, den kein vHost bedient, landete bisher im ersten vHost auf dieser Adresse – pocket-id auf zummi und OpenCloud auf aldrin antworteten darauf mit 200. Jetzt hat jedes nginx Standard-Server auf jeder Adresse, auf der es 80 und 443 bedient (die Wildcard-Adresse und auf aldrin und zummi zusätzlich die öffentlichen Adressen – ein Standard-Server auf der Wildcard deckt keine konkrete Adresse ab; fehlt einer, schlägt die Evaluation fehl):

- **443:** Der TLS-Handshake wird bei unbekanntem oder fehlendem SNI abgelehnt (`ssl_reject_handshake`, ohne Zertifikat). Ein bekannter SNI mit unbekanntem `Host`-Header wird ohne Antwort geschlossen (444).
- **80:** Jeder `Host` bekommt ein 301 auf `https://$host` – Port 80 tut nichts anderes, egal welcher Name.

### Port-80-Proben

Ob Port 80 wirklich nur umleitet, wird laufend geprüft (`modules/public-probes-targets.nix`): jeder Web-Endpoint, den das Lab selbst bedient – öffentliche und Mesh-Endpoints auf ihrem eigenen Host, solche hinter dem Proxy auf dessen Host –, mit seinem Namen, und einmal pro Host und Adressart mit `Host: localhost` und einem unbekannten Namen. Erwartet wird 301 oder 308 mit einem `Location` auf `https://`, IPv4 und IPv6 getrennt. Mesh-Namen prüft grammi, den Rest die üblichen Prober; ein Fehlschlag löst `PublicServiceDown` aus und erscheint im Dashboard *Public endpoints*.

### Appliances

Geräte außerhalb von NixOS (LuCI auf den OpenWrt-Geräten, Kameras, das Modem, Geräte der ESP-Klasse) werden an derselben Regel gemessen und in `inventory.json` unter `web` festgehalten (nixlab#372). `redirect`: Port 80 leitet nur auf https um – LuCI bekommt `redirect_https` aus `openwrt/luci.nix`, und ursalia prüft diese Geräte per Adresse, nur IPv4, jeder Umleitungscode mit einem `Location` auf `https://` (*Appliances at home* im Dashboard *Public endpoints*); gruffi lässt ursalia genau an ihren Port 80 (`openwrt/web-probe-targets.nix`). `plain`: Die Firmware kann kein TLS oder die API des Geräts braucht reines HTTP – eine akzeptierte Lücke, die Begründung steht in `web.gap`. Security-Header kann kein Gerät selbst setzen (uhttpd hat keine Option dafür); diese Lücke steht genauso dort.

### Der vHost-Helfer

`lab.vhosts.<name>` für die Form, die sich immer wiederholte: DNS-01-Zertifikat, `forceSSL`, Proxy auf einen Loopback-Port, Websockets, `allow`/`deny` nur fürs Mesh, Eintrag in Wartungsmodus und WAF.

```nix
lab.vhosts."healthlog.homelab.example" = {
  port = 8000;          # location / -> http://127.0.0.1:8000
  websockets = true;
  meshOnly = true;      # allow lab.mesh (+ allow), deny all; Wildcard-Listen
  extraConfig = "client_max_body_size 0;";
};
```

| Option | Bedeutung |
| --- | --- |
| `port` | Loopback-Port, auf den `location /` weiterleitet; weglassen, wenn der vHost eigene Locations mitbringt. |
| `websockets` | Websockets auf `location /` durchreichen. |
| `meshOnly`, `allow` | Nur die Mesh-Netze (`lab.mesh`, aus `inventory.json`) plus `allow` zulassen. Ein HTTPS-vHost lauscht dann auf der Wildcard-Adresse – die Mesh-Adresse vergibt NetBird. |
| `proxyListener` | Statt HTTPS auf 443: ein Listener auf diesem Port für einen Reverse-Proxy-Dienst von NetBird, TLS 1.3 mit einem selbst signierten Zertifikat pro Host (`lab.web.proxyTls`), damit der hybride Schlüsselaustausch X25519MLKEM768 den Verkehr innerhalb von WireGuard schützt; immer nur Mesh, relative Weiterleitungen. Der Proxy prüft das Zertifikat nicht (er wählt die Mesh-Adresse ohne Namen an). |
| `realip` | Nur mit `proxyListener`: Adresse des Besuchers aus dem `X-Forwarded-For` des Proxys (rechtester Nicht-Mesh-Eintrag) statt der Mesh-Adresse des Proxys, für WAF, CrowdSec, Logs und die Anwendung. Die Mesh-Prüfung beurteilt dann den Peer vor realip. |
| `maintenance` | `switch` (Standard), `errorPages` oder `none` – Eintrag im [Wartungsmodus](#wartungsmodus). |
| `waf` | Anfragen durch die [AppSec-WAF](#web-application-firewall) schicken. |
| `serverName`, `extraConfig`, `nginx` | Servername, wenn zwei vHosts sich einen teilen; Direktiven auf Server-Ebene; alles Weitere, unverändert in `services.nginx.virtualHosts.<name>` übernommen. |

Die Mesh-Netze selbst stehen in `inventory.json` unter `overlays.mesh` und kommen als `lab.mesh.ipv4`, `lab.mesh.ipv6` und `lab.mesh.networks` auf die Hosts (`modules/lab.nix`). Andere Stellen wiederholen sie noch als Literal (sshd, CrowdSec, Samba, Traefiks `trustedIPs`, AdGuard, Caddy auf zorlock, `terraform/netbird/main.tf`); sie folgen nach und nach, die Liste steht in #319.

Weiter mit: [Post-Quanten-Kryptografie](#post-quanten-kryptografie).

## Post-Quanten-Kryptografie

Was das Lab nach dem NSA-Advisory vom 01.12.2026 geändert hat und wie es vorher aussah ([#857](https://github.com/admin/nixlab/issues/857)). Kurz: **Jeder Schlüsseltausch, den das Lab selbst steuert, ist jetzt post-quanten-sicher** (SSH, TLS, sops). Die Ausnahme ist WireGuard im NetBird-Mesh: NetBird 0.85.0 bringt einen post-quanten-sicheren Pre-Shared Key, der bisher auf vier Peers läuft; bis alle Peers ihn haben, bringen die Flüsse im Mesh eigenes TLS mit. Die Authentisierung (Signaturen, Zertifikate) bleibt vorerst klassisch, mit einem schriftlichen Notfallplan.

### Warum

Am 01.12.2026 hat die NSA ein Advisory veröffentlicht, das zum sofortigen Umstieg auf Post-Quanten-Kryptografie drängt ([PDF](https://media.defense.gov/2026/Dec/01/2004039413/-1/-1/0/CSA_Immediate_Actions_Push_Toward_PQC.PDF)). Filippo Valsorda liest daraus: 256-Bit-Kurven – P-256, X25519, Ed25519 – sind vermutlich durch einen *klassischen* Angriff geschwächt, RSA-3072 und P-384 taugen als Übergang, ML-KEM und ML-DSA sind das Ziel ([What to Make of the NSA Advisory](https://words.filippo.io/nsa-advisory/)). Das ist seine Deutung, keine Aussage der NSA; die gemeinsame Erklärung von ONCD, NSA und CISA spricht von keiner „immediate and widespread threat“.

Die Reihenfolge ergibt sich daraus, was ein gebrochenes Verfahren kostet:

| Gebrochener Teil | Folge | Vorrang |
| --- | --- | --- |
| **Schlüsseltausch** (X25519, P-256-ECDH) | Heute mitgeschnittener Verkehr und heute gespeicherter Geheimtext werden später lesbar („harvest now, decrypt later“) | zuerst |
| **Signaturen** (Ed25519, ECDSA P-256) | Nur Live-Angriffe: sich als Host oder Nutzer ausgeben, während man auf dem Weg sitzt | danach, vorbereitet |

Post-quanten-sicher heißt hier immer **hybrid**: ML-KEM-768 oder sntrup761 zusammen mit X25519 (ML-KEM-1024 im Pre-Shared Key von NetBird). Eine Verbindung bleibt sicher, solange *eines* der beiden hält.

### Vorher und nachher

Stand 11.12.2026. „Geprüft“ heißt: Handshake oder Entschlüsselung gegen das laufende System, nicht nur die Konfiguration gelesen.

| Bereich | Vorher (05.12.2026) | Nachher | Änderung |
| --- | --- | --- | --- |
| SSH-Client auf gusto | `ecdh-sha2-nistp256` zu jedem Server, der P-256 noch annimmt (gruffi, OpenWrt-Geräte, GitHub): macOS' `/etc/ssh/crypto.conf` setzt P-256 an die erste Stelle, und das ssh aus nixpkgs liest das mit | überall `mlkem768x25519-sha256`, geprüft gegen gruffi und GitHub | #858 |
| sshd auf OpenWrt (gruffi, ap-dachboden, sw-dachboden, sw-og-flur) | bot P-256 und klassisches curve25519 an | nur `mlkem768x25519-sha256` und `sntrup761x25519-sha512`; ein Client nur mit P-256 wird abgelehnt (geprüft) | #861 |
| sshd auf den NixOS-Hosts | NixOS-Voreinstellung: ML-KEM zuerst, aber klassisches curve25519 und DH-Group-Exchange als Rückfall | dieselbe Liste wie OpenWrt (`modules/ssh.nix`); ein Client nur mit curve25519 wird abgelehnt (geprüft auf den sieben Hosts vom 05.12.2026; sunni, später eingerichtet, nutzt dasselbe Modul). Der initrd-sshd auf remote-collector übernimmt die Einstellung von selbst (in der erzeugten Konfiguration geprüft) | #862 |
| sshd auf den Macs (gusto, zorlock) | Apples Voreinstellung: `ecdh-sha2-nistp256` an erster Stelle, ein Client mit Apples Voreinstellungen (der Arbeits-Mac am Agent-Gate) bekam also P-256; klassisches curve25519 war auch im Angebot | dieselbe Liste wie auf den NixOS-Hosts (`modules/darwin/sshd-pq.nix`), in einer Datei, die vor Apples `100-macos.conf` einsortiert wird | #1048 |
| TLS an den Web-Fronts (nginx, Traefik) | schon `X25519MLKEM768` (OpenSSL 3.5, Go) | unverändert, geprüft an den öffentlichen Namen | – |
| sops/age (149 Dateien) | 12 X25519-Empfänger, der PIV-Schlüssel des YubiKey (P-256), Host-Schlüssel aus den ed25519-SSH-Host-Schlüsseln abgeleitet; Geheimtext im GitHub-Repository | nur hybride ML-KEM-768-Empfänger: ein PQ-Schlüssel pro Host (`/var/lib/sops-nix/key.txt`), `admin-pq`, `workstation-pq` (vom YubiKey geschützt); die klassischen Empfänger sind entfernt, jede Datei hat einen neuen Datenschlüssel (`sops rotate`); sops-nix liest keine SSH-Host-Schlüssel mehr (`sops.age.sshKeyPaths = [ ]`), ssh-to-age wird nirgends mehr benutzt; geprüft pro Host und pro Datei | #924, #934, #949 (Phase A), #950 (Phase B) |
| Flüsse im NetBird-Mesh | WireGuard (X25519) trug Telemetrie, Journale, Basic-Auth-Passwörter und den Backend-Verkehr des Reverse Proxy als HTTP | Telemetrie-Ingest, die Backends des Reverse Proxy und der DNS-01-Proxy über TLS 1.3 mit `X25519MLKEM768`, Clients eingeschlossen; der Klartext-Port der Telemetrie ist zu; der Rest ist mit Begründung akzeptiert, siehe [Mesh](#mesh) | #929, #935, #980, #986, #998 |
| WireGuard-Handshake im NetBird-Mesh | nur X25519; Rosenpass aus, weil sein Re-Keying Tunnel lahmlegte | NetBird 0.85.0 auf allen NixOS- und macOS-Clients; sein hybrider ML-KEM-1024-Pre-Shared-Key (`services.netbirdMesh.pqMlkem`) läuft `permissive` auf ursalia, tummi, grammi und Home Assistant, stabil über die ersten 24 Stunden beim Testpaar | #1081, #1106, #1121 |
| ACME-Zertifikate | ECDSA P-256 | ECDSA **P-384** auf den NixOS-Hosts, dns01proxy, Caddy auf zorlock, gruffi und dem Home-Assistant-Add-on; geprüft über den öffentlichen Weg | #932 |
| SSH-Nutzerschlüssel, Git-Signaturen, Host-Schlüssel | Ed25519 (YubiKey FIDO, `sk-ssh-ed25519`) | unverändert; [Notfallplan](#post-quanten-authentisierung-notfallplan) geschrieben | #925 |
| DKIM auf sunni (neu) | – | nur RSA-3072, kein Ed25519-Selektor, Rotation alle sechs Monate | #853 |
| NetBird-Peer-Authentifizierung (geplant) | gemeinsames Relay-Secret | Ed25519-Tokens: Gewinn bei der Authentisierung, keine PQ-Option | #841 |

### Mesh

Das NetBird-Mesh ist WireGuard, und dessen Handshake kennt nur X25519. Die ältere Post-Quanten-Option, Rosenpass, ist seit 0.82 abgekündigt und bleibt hier aus (`modules/netbird.nix`). Die TLS-Hülle des Relays (`mesh.homelab.example`) handelt `X25519MLKEM768` aus, die WireGuard-Pakete darin bleiben aber X25519.

NetBird 0.85.0 bringt den Nachfolger (netbirdio/netbird#7098): Die beiden Peers leiten aus einem hybriden Austausch X25519 + ML-KEM-1024 einen Pre-Shared Key ab und geben ihn an WireGuard, der Tunnel hält also, solange eines der beiden hält. `services.netbirdMesh.pqMlkem` stellt das pro Host ein: `off` (Standard), `permissive` (ein PQ-Schlüssel mit jedem Peer, der einen anbietet, klassisches WireGuard mit den übrigen) oder `strict` (kein Tunnel ohne). Stand 11.12.2026 laufen ursalia und tummi mit `permissive`: In den ersten 24 Stunden nutzte ihr Tunnel durchgehend den PQ-Schlüssel, und kein anderer Peer wechselte von P2P auf Relay (#1081). Die Metriken `nixlab_netbird_pq_*` zeigen pro Host, ob der Austausch an ist und wie viele verbundene Peers ihn nutzen; sie kommen aus dem Status des Daemons, weil der Metrik-Endpunkt des Clients nichts davon enthält. Seit dem Abend des 11.12.2026 nutzen ihn auch grammi und Home Assistant, für die beiden Flüsse ohne eigenes TLS (#1121, #988); grammi beobachtet dieses Paar (`services.netbirdMesh.pqWatchPeers`), und der Alarm `NetbirdPeerNotQuantumResistant` schlägt an, wenn es auf klassisches WireGuard zurückfällt. `strict` wartet, bis jeder Peer es kann: gruffi braucht NetBird 0.85 in openwrt/packages, mudi7, der NanoKVM, die Telefone und der eingebettete Client des Reverse Proxy haben es noch nicht.

Bis dahin schützt das Lab, was durchs Mesh geht, zusätzlich eine Schicht höher: Ein Fluss, der nicht schon SSH oder TLS mit PQ-Hybrid ist, bekommt eigenes TLS 1.3 oder wird mit Begründung akzeptiert. Ausgangspunkt war eine Bestandsaufnahme aller Flüsse, die die NetBird-Policies erlauben (`terraform/netbird/`, standardmäßig gesperrt); jeder steht mit Quelle, Ziel, Port, Protokoll, Sensibilität und Stand in [Mesh-Flüsse](#mesh-flüsse).

| Art des Flusses | Vorher | Jetzt |
| --- | --- | --- |
| Telemetrie-Ingest: Metriken und Journale aller Hosts, mit Basic Auth | HTTP im Tunnel | TLS 1.3 mit `X25519MLKEM768`, Zertifikat P-384 (#929); Absender umgestellt (#935); der Klartext-Port ist zu (#980) |
| Reverse Proxy zu den Web-Apps (Dokumente, Fotos, Lesezeichen …) | HTTP im Tunnel | TLS 1.3 zwischen Proxy und Backend, selbstsigniertes Zertifikat pro Host (#986) |
| DNS-01-Proxy | HTTPS mit Basic Auth | schon TLS 1.3 mit `X25519MLKEM768`; für beide Clients geprüft, dass sie es aushandeln (#998, #999) |
| Monitoring und Alarme an Home Assistant | HTTP mit Token | NetBirds ML-KEM-Pre-Shared-Key zwischen grammi und Home Assistant, geprüft (#1121); TLS in Home Assistant später als zweite Schicht (#988) |
| Admin-Werkzeuge, Testgeräte, Port-80-Weiterleitungen | HTTP | akzeptiert: nur vom Admin-Rechner, keine Geheimnisse oder nur Weiterleitungen |
| SMB, ESPHome-API | eigene Verschlüsselung | akzeptiert: die Schlüssel hängen nicht an X25519 (SMB3 am Passwort, ESPHome an einem vorab verteilten Schlüssel) |
| Routen ins Heim- und Standortnetz, Exit-Nodes | Nutzerverkehr, meist TLS | akzeptiert: nicht schlechter als ohne Mesh |

Schon post-quanten-sicher und nicht betroffen: SSH überall, die Web-Fronts auf 443, das TLS des Relays und MQTT über TLS. Objektspeicher, Identity Provider und Nix-Cache laufen über öffentliches TLS, nicht übers Mesh.

### Was offen bleibt

| Lücke | Warum | Verfolgt in |
| --- | --- | --- |
| sops: Werte in der Git-Historie | bleiben dort mit den klassischen Empfängern verschlüsselt (Phase B hat nur die aktuellen Dateien umgestellt) | #951 (Phase C) |
| WireGuard im Mesh | NetBirds ML-KEM-Pre-Shared-Key läuft nur auf ursalia, tummi, grammi und Home Assistant; weitere Hosts, der Reverse Proxy, die accountweite Einstellung und `strict` sind eigene Entscheidungen; bis dahin bringen die Flüsse oben eigenes TLS mit | #1081, [Mesh-Flüsse](#mesh-flüsse) |
| Authentisierung: Ed25519 und ECDSA P-256 | noch kein Hardware-Token kann ML-DSA-Schlüssel halten; nicht rückwirkend | [Notfallplan](#post-quanten-authentisierung-notfallplan) |
| Zertifikate des NetBird-Reverse-Proxy bleiben P-256 | `autocert` hat keine Einstellung für den Schlüsseltyp | netbirdio/netbird#8856 |
| DKIM2 mit ML-DSA-44 | Entwurf, kein Empfänger prüft es | #857 |
| FileVault-Entsperrung vor der Anmeldung auf zorlock | ein eigener SSH-Dienst von macOS, den `sshd_config` nicht steuert; nur aus dem Heimnetz erreichbar | – |
| Alte Switches im Hackspace | sie können nur den Schlüsseltausch mit SHA-1; gustos Client ergänzt ihn nur für `switch-*` und deren Netze (`hosts/gusto/ssh.nix`) | – |
| ap-keller, br-multy1 | noch nicht eingerichtet; bekommen die sshd-Einstellung mit ihrem Image | #286, #285 |

### Selbst nachprüfen

SSH-Schlüsseltausch (`-o ControlPath=none`, sonst antwortet eine offene ControlMaster-Verbindung, und es wird kein Schlüsseltausch geloggt):

```bash
ssh -v -o ControlPath=none ursalia true 2>&1 | grep "kex: algorithm"
ssh -o ControlPath=none -o BatchMode=yes -o KexAlgorithms=curve25519-sha256 ursalia true
```

Der erste muss `mlkem768x25519-sha256` zeigen, der zweite „no matching key exchange method“.

TLS-Schlüsseltausch und Zertifikatsschlüssel:

```bash
nix shell nixpkgs#openssl -c openssl s_client -connect auth.homelab.example:443 -servername auth.homelab.example </dev/null 2>&1 | grep -E "Negotiated TLS1.3 group|Peer signature type"
```

Erwartet: `X25519MLKEM768` und `ecdsa_secp384r1_sha384`.

NetBirds Pre-Shared Key, auf einem Host mit gesetztem `pqMlkem` (Details pro Peer gibt der Daemon nur root):

```bash
sudo netbird-mesh status --json | jq -r '.peers.details[] | select(.status == "Connected") | "\(.fqdn) \(.quantumResistance)"'
```

`true` kennzeichnet einen Peer, dessen letzter WireGuard-Handshake den ML-KEM-Schlüssel genutzt hat.

sops: `checks.sops-recipients` verlangt für jeden Host einen Empfänger `&<host>-pq` in der passenden Regel und in jeder Datei, die er liest; `checks.inventory-sops` verlangt ihn für jeden installierten Host und lässt in `.sops.yaml` und in jeder sops-Datei nur `age1pq1`-Empfänger zu; `checks.sops-age-pq` testet den PQ-Schlüssel pro Host in einer VM.

### Lehren

- **macOS sortiert den SSH-Schlüsseltausch um.** `/etc/ssh/crypto.conf` (ein Link auf `crypto/apple.conf`) setzt `KexAlgorithms ^ecdh-sha2-nistp256` für jeden Host, und das ssh aus nixpkgs liest `/etc/ssh/ssh_config` ebenfalls. `~/.ssh/config` wird zuerst gelesen, und der erste Wert gilt; eine `KexAlgorithms`-Zeile im letzten `Host *`-Block von `hosts/gusto/ssh.nix` ersetzt es deshalb.
- **Die NixOS-Hosts haben das Problem verdeckt.** Ihr sshd bot P-256 nicht an, also bekam gusto dort trotzdem ML-KEM; sichtbar wurde es erst bei Servern, die P-256 annehmen.
- **`/etc/init.d/sshd restart` über SSH beendet sich auf OpenWrt selbst:** Das Stoppen von sshd beendet die Sitzung und damit das Skript, bevor der Start läuft. sshd auf gruffi blieb aus, bis es in LuCI gestartet wurde. `kill -HUP "$(cat /var/run/sshd.pid)"` lädt neu, ohne Sitzungen zu trennen; die GS1900-Switches brauchen danach etwa zehn Sekunden, bis sie neue Verbindungen annehmen.
- **Ein anderer `keyType` bei `security.acme` wechselt das Konto.** Das Kontoverzeichnis von lego hängt vom Schlüsseltyp ab; neue Let's-Encrypt-Konten würden an den CAA-Einträgen mit `accounturi` scheitern. `--key-type ec384` in `extraLegoFlags` ändert nur den Zertifikatsschlüssel.
- **NetBird 0.83 verbirgt den Peer-Status vor anderen Benutzern.** `netbird status` listet die Peers nur für den eigenen Benutzer des Daemons (hier root); jeder andere bekommt die Zusammenfassung ohne sie. Der Metrik-Job `netbird-pq` läuft deshalb als root, nur mit `CAP_DAC_READ_SEARCH`.
- **Der YubiKey schützt den PQ-Schlüssel der Workstation, statt ihn selbst zu halten.** Als die PQ-Empfänger eingerichtet wurden, kannte age-plugin-yubikey (0.5.1) keinen Post-Quanten-Schlüsseltyp; `workstation-pq` ist deshalb ein Software-Schlüssel, verschlüsselt an den PIV-Schlüssel des YubiKey. Stand 2026-12-11 hat sich das upstream geändert: age-plugin-yubikey 0.6.0 (2026-12-03) erzeugt standardmäßig hybride `age1tagpq1…`-Identitäten (ML-KEM-768 mit P-256). Nur die P-256-Hälfte liegt im YubiKey; der ML-KEM-Seed steht in einem PIV-Datenobjekt, versiegelt mit einem PIN-geschützten Schlüssel, und lässt sich anders als der P-256-Schlüssel aus dem YubiKey auslesen; die Touch-Policy schützt ihn nicht. age 1.4.0 (2026-12-01) erzeugt standardmäßig Post-Quanten-Schlüssel und warnt bei jeder Verwendung eines klassischen. gusto bleibt bei 0.5.1, bis nixpkgs 0.6.0 hat (#816); ob der YubiKey eine hybride Identität halten soll, wird in #950 entschieden.

Weiter mit: [---](#lagekarte).

## Lagekarte

Jede Maschine und jeder Dienst aus dem [Inventar](#inventar), nach Standort: oben der Anschluss jedes Standorts mit seinen Netzen, darunter die Hosts mit den Diensten, die auf ihnen laufen, ganz unten die eingekauften Dienste nach Anbieter. Ein Klick auf einen Dienst oder Host zeichnet ein, wovon er abhängt, was er nutzt, wohin er gesichert wird und worüber er erreichbar ist, und zeigt daneben seinen Eintrag; die Namen dort sind wieder anklickbar. Rechts an einem Dienst steht je Endpunkt ein Kürzel, wie er erreichbar ist: `pub` öffentlich, `prox` über einen Proxy, `mesh` nur im Mesh, `lan` nur im LAN; ein Klick darauf wählt den Dienst mit diesem Endpunkt. Ein Klick auf eine freie Stelle der Karte vergrößert sie.

<figure class="nx-labmap" data-default="mail">
<div class="stats"><div><b>7</b><span>Hosts</span></div><div><b>4</b><span>vom Flake verwaltet</span></div><div><b>5</b><span>Dienste selbst betrieben</span></div><div><b>1</b><span>eingekauft</span></div><div><b>3</b><span>Standorte</span></div><div><b>4</b><span>Anbieter</span></div></div>
<div class="nx-lm-layout">
<div class="nx-lm-map"><svg class="nx-lm-edges" aria-hidden="true"></svg>
<div class="nx-lm-sites">
<section class="site" style="flex: 1 1 200px"><div class="site-head"><div class="row"><span class="site-code">dc</span><span class="site-city">Exampleburg · Rechenzentrum · Example Hosting</span></div><div class="uplink">Example Hosting · AS64497 · RZ-Anbindung · IPv4 statisch · IPv6</div></div><div class="hosts one"><div class="host" data-hostcard="vps" tabindex="0" role="button" aria-label="Host vps"><div class="host-top"><span class="host-name">vps</span></div><div class="host-kind">VM · VPS M</div><div class="pills"><span class="pill core">core</span><span class="pill managed">Flake</span></div><div class="chips"><span class="svc stateful c-core" data-svc="login" data-host="vps"><button type="button" class="nm" title="Example IdP">Login</button><span class="x"><button type="button" class="tg" data-ep="0" title="auth.example.org · öffentlich">pub</button></span></span><span class="svc c-core" data-svc="proxy" data-host="vps"><button type="button" class="nm" title="Reverse proxy">Reverse proxy</button><span class="x"><button type="button" class="tg" data-ep="0" title="proxy.example.org · öffentlich">pub</button></span></span></div></div></div></section>
<section class="site" style="flex: 1 1 200px"><div class="site-head"><div class="row"><span class="site-code">club</span><span class="site-city">Exampletown · Hackerspace · Example hackerspace</span></div><div class="uplink">None · Kabel · IPv4 statisch · IPv6</div><div class="nets"><span class="net" title="Hackerspace LAN">198.51.100.0/24 · VLAN 10</span></div></div><div class="hosts one"><div class="host" data-hostcard="pve" tabindex="0" role="button" aria-label="Host pve"><div class="host-top"><span class="host-name">pve</span><span class=ip>198.51.100.2</span></div><div class="host-kind">Hypervisor</div><div class="pills"><span class="pill ext">gehört Example hackerspace</span></div><div class="guest"><div class="host" data-hostcard="club-vm" tabindex="0" role="button" aria-label="Host club-vm"><div class="host-top"><span class="host-name">club-vm</span></div><div class="host-kind">VM · Proxmox VM</div><div class="pills"><span class="pill managed">Flake</span></div><div class="chips"><span class="svc stateful" data-svc="docs" data-host="club-vm"><button type="button" class="nm" title="Documents">Documents</button><span class="x"><button type="button" class="tg" data-ep="0" title="docs.example.org · über Proxy">prox</button></span></span><span class="svc" data-svc="route" data-host="club-vm"><button type="button" class="nm" title="Overlay routing peer">Route into the hackerspace</button></span></div></div></div></div></div></section>
<section class="site" style="flex: 3 1 600px"><div class="site-head"><div class="row"><span class="site-code">home</span><span class="site-city">Exampletown · Zuhause</span></div><div class="uplink">Example ISP · AS64496 · Glasfaser · ↓600 ↑300 Mbit/s · IPv4 dynamisch · IPv6 /56 dyn.<br>None · LTE · IPv4 dynamisch</div><div class="nets"><span class="net" title="Home LAN">192.0.2.0/24 · VLAN 192 · DHCP router</span></div></div><div class="hosts"><div class="host" data-hostcard="router" tabindex="0" role="button" aria-label="Host router"><div class="host-top"><span class="host-name">router</span><span class=ip>192.0.2.1</span></div><div class="host-kind">Router · Example Networks R1</div><div class="pills"><span class="pill core">core</span></div></div><div class="host" data-hostcard="laptop" tabindex="0" role="button" aria-label="Host laptop"><div class="host-top"><span class="host-name">laptop</span></div><div class="host-kind">Laptop · Example Corp Book 14</div><div class="pills"><span class="pill lab">lab</span><span class="pill managed">Flake</span><span class="pill ext">zeitweise</span></div></div><div class="host" data-hostcard="nas" tabindex="0" role="button" aria-label="Host nas"><div class="host-top"><span class="host-name">nas</span><span class=ip>192.0.2.10</span></div><div class="host-kind">NAS · Example Corp NAS 4</div><div class="pills"><span class="pill managed">Flake</span></div><div class="chips"><span class="svc stateful" data-svc="storage" data-host="nas"><button type="button" class="nm" title="Example S3">S3 storage</button><span class="x"><button type="button" class="tg" data-ep="0" title="s3.example.org:3900 · nur LAN">lan</button><button type="button" class="tg" data-ep="1" title="s3-console.example.org · über Proxy">prox</button></span></span></div><div class="guest"><div class="host" data-hostcard="kvm" tabindex="0" role="button" aria-label="Host kvm"><div class="host-top"><span class="host-name">kvm</span></div><div class="host-kind">KVM</div><div class="pills"><span class="pill lab">lab</span></div></div></div></div></div></section>
<section class="site" style="flex: 1 1 100%"><div class="site-head"><div class="row"><span class="site-code">Extern</span><span class="site-city">eingekaufte und gehostete Dienste</span></div></div><div class="ext-groups"><div class="prov"><div class="prov-name">Example Mail</div><div class="chips"><span class="svc stateful" data-svc="mail"><button type="button" class="nm" title="Mail">Mail</button></span></div><div class="contract">30 USD/Jahr</div></div></div></section>
</div></div>
<div class="nx-lm-aside"><div class="box nx-lm-detail"><div class="box-title">Auswahl</div><p class="hint">Dienst oder Host anklicken, um Abhängigkeiten und Details zu sehen.</p></div><div class="box legend-box"><div class="box-title">Legende</div><div class="legend"><div><svg width="34" height="8" aria-hidden="true"><path d="M1 4H33" class="e-dep"/></svg>hängt ab von</div><div><svg width="34" height="8" aria-hidden="true"><path d="M1 4H33" class="e-use"/></svg>nutzt (optional)</div><div><svg width="34" height="8" aria-hidden="true"><path d="M1 4H33" class="e-bak"/></svg>Backup nach</div><div><svg width="34" height="8" aria-hidden="true"><path d="M1 4H33" class="e-via"/></svg>erreichbar über</div><div><span class="svc stateful demo"><span class="nm">Dienst</span></span> mit Daten <span class="svc demo"><span class="nm">Dienst</span></span> zustandslos</div><div class="abbr"><span class="tg">pub</span> öffentlich · <span class="tg">prox</span> über Proxy · <span class="tg">mesh</span> nur Mesh · <span class="tg">lan</span> nur LAN</div><div><span class="pill core">core</span><span class="pill service">service</span><span class="pill">lab</span><span class="pill managed">Flake</span> Kritikalität, vom Flake verwaltet</div></div><label class="toggle"><input type="checkbox" class="nx-lm-all"> Alle Beziehungen einblenden</label><button type="button" class="nx-lm-zoom">Vergrößern</button></div></div>
</div>
</figure>

Die Karte wird bei jedem Doku-Bau aus `inventory.json` erzeugt (`lab-map` aus [nixos-homelab-inventory](https://github.com/tioan/nixos-homelab-inventory)) und kann deshalb nicht veralten. SSH-Host-Keys, Seriennummern und MAC-Adressen stehen nicht darin. Im PDF stehen Standorte, Hosts und Dienste ohne die Linien.

Weiter mit: [Mesh-Flüsse](#mesh-flüsse).

## Mesh-Flüsse

Jeder Fluss, den die NetBird-Policies erlauben (`terraform/netbird/`, standardmäßig gesperrt), und wie er geschützt ist, nun da das Mesh selbst nur zum Teil post-quanten-sicher ist: Der Handshake von WireGuard kennt nur X25519, Rosenpass ist abgekündigt, und NetBirds Nachfolger, ein hybrider Pre-Shared Key aus X25519 + ML-KEM-1024 (NetBird 0.85), läuft bisher nur auf einigen Peers. Hintergrund: [Post-Quanten-Kryptografie](#mesh).

> **Beispieldaten**
>
> Diese Seite zeigt den Aufbau der Bestandsaufnahme mit erfundenen Hosts, Diensten und Ports. Die echte Liste des Labs (Hostnamen, Ports, genauer Stand jedes Flusses) steht nur in der privaten Fassung dieser Doku.

Stände: **erledigt** – PQ-Hybrid eine Schicht höher, geprüft; **in Arbeit** – Änderung gemergt oder im Deploy; **geplant** – nicht begonnen; **akzeptiert** – bleibt so, mit Begründung.

| | Quelle → Ziel | Port | Protokoll | Trägt | Sensibilität | Stand |
| --- | --- | --- | --- | --- | --- | --- |
| A | Reverse Proxy (`proxy`) → `apps`: Dokumentenarchiv 8100, Lesezeichen 8101, Später-lesen 8102, Inventar 8103; `media`: Fotobibliothek 8104 | siehe Ziel | HTTP (Backend des Mesh-Reverse-Proxy) → TLS 1.3 | Dokumente, Fotos, Sitzungs-Cookies | hoch | **erledigt**: TLS 1.3 zwischen Proxy und Backend, selbst signiertes Zertifikat pro Host; der Proxy wählt die Mesh-Adresse an und prüft es nicht, WireGuard authentifiziert den Peer |
| B | alle Hosts → Metrik-Ingest auf `metrics` | 8200 → 8201 | HTTP mit Basic Auth → TLS 1.3 | Metriken, Journale, die Basic-Auth-Passwörter | hoch | **erledigt**: TLS-1.3-Listener mit `X25519MLKEM768` und P-384-Zertifikat geprüft; Absender umgestellt; der Klartext-Port ist geschlossen |
| C | Zeitreihendatenbank auf `metrics` → Hausautomation `hub` | 8300 | HTTP mit Long-Lived-Token | Zustände der Hausautomation | mittel | **erledigt**: NetBirds ML-KEM-PSK (hybrid X25519 + ML-KEM-1024) auf dem Paar `metrics` ↔ `hub`, Modus permissive, mit Metrik pro Peer und Alarm bei stillem Rückfall auf klassisches WireGuard; später TLS am Hub selbst als zweite Schicht |
| D | Alertmanager auf `metrics` → Webhook des `hub` | 8300 | HTTP | Alarmtexte (nur kritische), die Webhook-ID | niedrig | **erledigt**, wie C: dasselbe Paar, derselbe PSK |
| E | `hub`, Router → DNS-01-Proxy auf `metrics` | 8400 | HTTPS mit Basic Auth | DNS-01-Anfragen, das Basic-Auth-Passwort | mittel | **erledigt**, Server und beide Clients: der DNS-01-Proxy spricht selbst TLS 1.3 mit `X25519MLKEM768` und geprüftem Zertifikat; der ACME-Client des Routers nutzt curl gegen OpenSSL 3.5 (nicht das Router-Standard-mbedTLS, das kein ML-KEM kann) und handelt `X25519MLKEM768` aus, auf der Leitung geprüft; die ACME-App des Hubs nutzt eine Go-Bibliothek, deren Voreinstellung es anbietet, mit dem Image der App gegen einen lokalen Testserver geprüft |
| F | Admin-Rechner → Automations-API des `hub` | 8500 | HTTP | Aktionen der Hausautomation | mittel | **akzeptiert**: nur vom Admin-Rechner |
| G | Admin → Dashboards am Collector eines entfernten Standorts | 3000 | HTTP | Dashboards, Login | mittel | **akzeptiert**, bis der Collector ein Zertifikat hat |
| H | Admin → Einrichtungsseite eines Testgeräts | 8600 | HTTP | Geräteeinrichtung | niedrig | **akzeptiert** |
| I | `hub` → MQTT-Broker an einem entfernten Standort | 1883 | MQTT ohne TLS | Sensorwerte | niedrig | **akzeptiert** |
| J | `metrics` → Port-80-Proben | 80 | HTTP | nur Weiterleitungen auf HTTPS | keine | **akzeptiert** |
| K | Geräte → SMB auf `apps` und `backup` | 445 | SMB3, Verschlüsselung erzwungen | Dateien | hoch | **akzeptiert**: Der Sitzungsschlüssel kommt aus NTLMv2, nicht aus X25519; eine mitgeschnittene NTLMv2-Antwort lässt sich offline nur bei einem schwachen Passwort knacken |
| L | `hub` → ESPHome-API eines Geräts | 6053 | Noise mit vorab verteiltem Schlüssel | Gerätezustand und Befehle | niedrig | **akzeptiert**: Der Schlüssel hängt nicht an X25519 |
| M | Routen ins Heim- und Standortnetz, Exit-Nodes | – | Nutzerverkehr, meist TLS | was der Nutzer sendet | unterschiedlich | **akzeptiert**: nicht schlechter als ohne Mesh |

### Schon post-quanten-sicher

- SSH überall: nur hybrider Schlüsseltausch (`mlkem768x25519-sha256`, `sntrup761x25519-sha512`).
- Die Web-Fronts auf 443, Relay und Signal von NetBird, MQTT über TLS: TLS 1.3 mit `X25519MLKEM768`.
- Objektspeicher, Identity Provider und Nix-Cache laufen über öffentliches TLS, nicht übers Mesh.
- WireGuard selbst zwischen `apps`, `backup`, `metrics` und `hub`: NetBirds ML-KEM-Pre-Shared-Key, permissive. Jeder Fluss zwischen diesen Peers ist damit auch auf der WireGuard-Schicht geschützt.

### Reihenfolge

1. Hausautomation (C, D): später TLS am Hub als zweite Schicht; der ML-KEM-PSK ist aktiv.

Weiter mit: [Secrets & Schlüssel](#secrets--schlüssel).

## Secrets & Schlüssel

sops-nix mit age-Schlüsseln: wo Secrets liegen, wie man sie einträgt und Schlüssel rotiert.

<div class="grid cards" markdown>

-   **Lernen**: Schritt für Schritt, baut auf dem vorigen Tutorial auf

    ---

    - [5. Ein Secret anlegen und rotieren](#tutorial-5-ein-secret-anlegen-und-rotieren)

-   **Machen**: eine Aufgabe, ihre Schritte

    ---

    - [Secrets eintragen](#secrets-eintragen)
    - [Schlüssel rotieren](#schlüssel-rotieren)
    - [Post-Quanten-Authentisierung: Notfallplan](#post-quanten-authentisierung-notfallplan)

-   **Verstehen**: warum es so gebaut ist

    ---

    - [Secrets (sops-nix, age)](#secrets-sops-nix-age)

-   **Nachschlagen**: Fakten zum Nachschlagen

    ---

    *Fehlt:* noch keine Seite.

</div>

Weiter mit: [Tutorial 5: Ein Secret anlegen und rotieren](#tutorial-5-ein-secret-anlegen-und-rotieren).

## Tutorial 5: Ein Secret anlegen und rotieren

Das Passwort aus Tutorial 4 liegt im Klartext im Repository und damit auch im für alle lesbaren Nix-Store. Secrets im Lab sind Dateien, die mit [sops](https://github.com/getsops/sops) für age-Schlüssel verschlüsselt sind: einen für den Admin, einen für jeden Host, der das Secret braucht. Das Repository enthält immer nur die verschlüsselte Datei; der Host entschlüsselt sie bei der Aktivierung nach `/run/secrets/`.

### Zwei Schlüssel

Der Schlüssel des Admins entschlüsselt und bearbeitet jede Datei:

```bash title="admin"
mkdir -p ~/.config/sops/age
age-keygen -pq -o ~/.config/sops/age/keys.txt
age-keygen -y ~/.config/sops/age/keys.txt
```

> **Im Test nachgestellt**
>
> In nixlab ist der Admin-Schlüssel der Wiederherstellungsschlüssel `admin-pq`, aufbewahrt in 1Password und auf Papier, nicht als Datei auf gusto: gusto kann Host-Secrets nicht lesen, und `just secrets <host>` bearbeitet sie auf dem Host und holt das Ergebnis zurück ([Secrets](#secrets-sops-nix-age)). Der Test legt eine einfache Schlüsseldatei dorthin, wo sops danach sucht, damit `admin` beide Seiten übernehmen kann.

Der Host erzeugt seinen eigenen Schlüssel bei der ersten Aktivierung mit `services.sopsAgePq` (`modules/sops-age-pq.nix`, dasselbe Modul wie in nixlab):

```nix title="lab/hosts/demo/keys.nix"
# demo's own post-quantum age key, made on demo at activation; sops-nix
# decrypts demo's secrets with it.
{
  services.sopsAgePq.enable = true;
  sops.useSystemdActivation = true;
  sops.age.sshKeyPaths = [ ];
}
```

```nix title="lab/hosts/demo/default.nix"
# demo: the first host of the practice lab.
{
  imports = [
    ./hardware-configuration.nix
    ./hello.nix
    ./keys.nix
    ./proxy.nix
  ];
  networking.hostName = "demo";
  environment.etc."lab-release".text = "demo, deployed from the practice lab\n";
  system.stateVersion = "26.11";
}
```

```bash title="admin"
git add hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
ssh root@demo cat /var/lib/sops-nix/key.txt.pub
```

Der letzte Befehl gibt den öffentlichen Schlüssel von `demo` aus, `age1pq1…`.

### Die verschlüsselte Datei

`.sops.yaml` sagt, für welche Schlüssel eine Datei verschlüsselt wird. Dann den Passwort-Hash schreiben und an Ort und Stelle verschlüsseln:

```bash title="admin"
admin_key=$(age-keygen -y ~/.config/sops/age/keys.txt)
demo_key=$(ssh root@demo cat /var/lib/sops-nix/key.txt.pub)
cat > .sops.yaml <<EOF
creation_rules:
  - path_regex: hosts/demo/secrets\.yaml$
    age: $admin_key,$demo_key
EOF
printf 'htpasswd: "tutor:%s"\n' "$(openssl passwd -apr1 first-password)" > hosts/demo/secrets.yaml
sops encrypt -i hosts/demo/secrets.yaml
grep -c ENC hosts/demo/secrets.yaml
sops decrypt --extract '["htpasswd"]' hosts/demo/secrets.yaml
```

Die Datei enthält jetzt `ENC[…]`-Werte und die Empfänger; nur der Admin und `demo` können sie lesen. Der Proxy liest die Anmeldung aus dem Secret statt aus dem Repository:

```nix title="lab/hosts/demo/proxy.nix"
# The public entrance: nginx on port 80 in front of the service, with a login.
{ config, ... }:
{
  sops.secrets.htpasswd = {
    sopsFile = ./secrets.yaml;
    owner = "nginx";
  };
  services.nginx.virtualHosts."demo.lab.example" = {
    default = true;
    listen = [
      {
        addr = "0.0.0.0";
        port = 80;
      }
    ];
    basicAuthFile = config.sops.secrets.htpasswd.path;
    locations."/".proxyPass = "http://127.0.0.1:8080";
  };
  networking.firewall.allowedTCPPorts = [ 80 ];
}
```

```bash title="admin"
git add .sops.yaml hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
test "$(curl -s -o /dev/null -w '%{http_code}' -u tutor:practice-password http://demo/)" = 401
curl -fsS -u tutor:first-password http://demo/
git commit -qm "demo: the login's password as a sops secret"
```

Auf `demo` ist das Secret eine Datei, die nur `nginx` lesen kann:

```bash title="demo"
ls -l /run/secrets/htpasswd
```

### Rotieren

Den Wert mit sops ändern und erneut deployen; das alte Passwort gilt nicht mehr:

```bash title="admin"
sops set hosts/demo/secrets.yaml '["htpasswd"]' "\"tutor:$(openssl passwd -apr1 second-password)\""
nixos-rebuild switch --flake .#demo --target-host root@demo
test "$(curl -s -o /dev/null -w '%{http_code}' -u tutor:first-password http://demo/)" = 401
curl -fsS -u tutor:second-password http://demo/
git commit -qam "demo: rotate the login's password"
```

In nixlab sind dieselben Schritte `just secrets <host>` (die Secrets eines Hosts bearbeiten) und [Schlüssel rotieren](#schlüssel-rotieren) für die Schlüssel selbst; wohin Secrets gehören: [Secrets eintragen](#secrets-eintragen).

Weiter mit: [Tutorial 6: Monitoring, Backup und Restore-Test](#tutorial-6-monitoring-backup-und-restore-test).

## Secrets eintragen

App-Passwörter, OIDC-Clients und Ähnliches liegen in `hosts/<host>/secrets.yaml`, verschlüsselt für den Host und den Recovery-Key `admin`. Das MacBook kann diese Dateien nicht entschlüsseln – deshalb wird auf dem Host editiert (Hintergrund: [Secrets, Netzwerk & Zugriff](#netzwerk)).

### Ablauf

1. `just sync <host>` – sonst liegt auf dem Host ein veralteter Stand von `secrets.yaml`, und `pull-secrets` holt ihn zurück ins Repo.
2. `just secrets <host>` – öffnet sops auf dem Host (mit dessen Host-Key, ohne 1Password-Anmeldung) und holt das Ergebnis danach per `pull-secrets` ins Repo.
3. Werte immer in Anführungszeichen: `key: "wert"`, einfache Anführungszeichen, wenn der Wert `"` oder `\` enthält. Ein unquotierter Wert kann von YAML als Zahl oder Bool gelesen werden; sops-nix bricht dann `setupSecrets` ab und **kein** Secret dieser Generation wird installiert.
4. Die NixOS-Seite (`sops.secrets."<name>"`) im Host-Modul ergänzen, committen, deployen: `just ship <host> "<nachricht>"`.

### Was nicht von Hand editiert wird

| Datei | Erzeugt von |
| --- | --- |
| `hosts/<host>/netbird.yaml` | `just netbird-key <host>` |
| `hosts/<host>/desec.yaml` | `just desec-key <host>` |
| `hosts/<host>/github.yaml` | `just github-key <host>` |
| `terraform/*/secrets.yaml` | sops auf dem MacBook mit dem Workstation-Key aus 1Password |

Alles, was auf dem MacBook sops braucht, läuft mit vorangestellter Anmeldung – siehe [just-Rezepte](#just-rezepte).

### Ein Rezept schreiben, das ein Secret anfasst

Die Befehlszeile eines Prozesses sieht jeder auf dem Rechner (`ps`), seine Umgebung derselbe Benutzer. Ein Secret steht deshalb nie in den Argumenten eines Kindprozesses und nie in einer Umgebungsvariable, die für ihn gesetzt wird: an `jq` über eine Pipe (`printf '%s' "$v" | jq -Rs …` oder `--rawfile k <(printf '%s' "$v")` – `printf` ist ein Shell-Builtin, kein eigener Prozess), an `curl` als Header-Datei (`-H @<(printf 'Authorization: Token %s' "$t")`) und Body-Datei (`--data-binary @<(…)`), an `sops` mit `set --value-stdin` oder `scripts/sops-write.sh`, an einen entfernten Host über stdin (nixlab#395, nixlab#401).

Weiter mit: [Schlüssel rotieren](#schlüssel-rotieren).

## Schlüssel rotieren

Was sich wie erneuern lässt und was danach zu tun ist. Die Rezepte ersetzen den alten Schlüssel jeweils sofort – deshalb direkt danach committen und deployen.

| Schlüssel | Rezept | Danach | Wann |
| --- | --- | --- | --- |
| NetBird-Setup-Key eines Hosts | `just netbird-key <host>` | Deploy innerhalb von 24 h | bei Neuinstallation oder verlorenem Client-State |
| deSEC-Token eines Hosts | `just desec-key <host>` | sofort deployen, dann `just desec-verify` | bei Verdacht, sonst nie |
| GitHub-Deploy-Key eines Hosts | `just github-key <host>` | commit + deploy | bei Verdacht |
| Signaturschlüssel der Workstation (1Password „nixlab commit signing“) | neuer SSH-Schlüssel in 1Password, öffentlicher Teil nach `hosts/gusto/git-signing.pub` | committen, mit dem **alten** Schlüssel signieren, alle Hosts deployen, dann `just mac-switch` | bei Verdacht |
| Prebuild-Signaturschlüssel von ursalia | `just prebuild-signing-key` | committen, alle Hosts vor 01:30 deployen | bei Verdacht |
| Tofu-Token für NetBird (Service-User `terraform`) | `just netbird-renew-token` | – | jährlich |
| App-Secrets | `just secrets <host>` (siehe [Secrets eintragen](#secrets-eintragen)) | deploy | bei Verdacht |

### SSH-Host-Key

Der SSH-Host-Key ist die Identität des Hosts und hat mit sops nichts mehr zu tun (admin/nixlab#950): sops-nix liest keine SSH-Schlüssel (`sops.age.sshKeyPaths = [ ]`), kein age-Schlüssel wird mehr daraus abgeleitet. Ein neuer Host-Key heißt deshalb nur:

1. Den neuen öffentlichen Key in `inventory.json` übernehmen: `just inventory-collect --force <host>`.
2. Committen und deployen, bevor der alte Key verschwindet – die known_hosts aller Hosts kommt aus dem Inventar. Auf gusto: `just mac-switch`.

### age-Schlüssel eines Hosts (sops-Empfänger)

Der age-Schlüssel eines Hosts ist post-quanten-sicher (`&<host>-pq`, `/var/lib/sops-nix/key.txt`, admin/nixlab#857) und unabhängig vom SSH-Host-Key. Ersetzen:

1. Neues `key.txt` auf dem Host anlegen: die alte Datei löschen und aktivieren (`modules/sops-age-pq.nix` macht ein neues), oder auf der Workstation mit `age-keygen -pq` erzeugen und nach `/var/lib/sops-nix/key.txt` kopieren (Modus 600, Eigentümer root). Der Empfänger steht in `/var/lib/sops-nix/key.txt.pub`.
2. Den neuen Empfänger als `&<host>-pq` in `.sops.yaml` eintragen.
3. Die Dateien des Hosts (auch gemeinsame wie `secrets/nix-cache.yaml`) mit `admin-pq` neu verschlüsseln: `sops updatekeys` und `sops rotate -i` (neuer Datenschlüssel).
4. Committen und deployen. `nix flake check` (`checks.inventory-sops`, `checks.sops-recipients`) schlägt fehl, bis `.sops.yaml` und jede Datei, die der Host liest, den neuen Schlüssel haben.

Solange der Host mit dem alten Schlüssel läuft und die Dateien noch für ihn verschlüsselt sind, entschlüsselt er weiter; nach dem Umschlüsseln braucht er den neuen `key.txt` vor dem Deploy, sonst scheitert `sops-install-secrets`.

### Nach einer Rotation

- Alte Schlüssel beim Gegenüber löschen (GitHub, deSEC und NetBird erledigt das Rezept per Tofu).
- `just docs`, falls sich Namen oder Abläufe geändert haben.

### Post-Quanten-Schlüssel

Was sich ändert, falls Ed25519 und P-256 weichen müssen: [Post-Quanten-Authentisierung: Notfallplan](#post-quanten-authentisierung-notfallplan).

Weiter mit: [Post-Quanten-Authentisierung: Notfallplan](#post-quanten-authentisierung-notfallplan).

## Post-Quanten-Authentisierung: Notfallplan

Was mit den **Anmelde- und Signaturschlüsseln** des Labs passiert (SSH-Nutzer- und Host-Schlüssel, Git-Signaturen, Deploy-Schlüssel, NetBird-Peer-Auth), falls Angriffe auf Ed25519 und P-256 praktisch werden. Nichts davon ist eingeschaltet; es ist der Plan für den Tag, an dem er gebraucht wird ([#857](https://github.com/admin/nixlab/issues/857), Punkt 6).

Der Schlüsseltausch ist bei SSH schon überall post-quanten-sicher (#858, #861, #862). Bei der Authentisierung liegt es anders: Eine gebrochene Signatur ermöglicht nur **Live**-Angriffe (sich als Host oder Nutzer ausgeben, während der Angreifer auf dem Weg sitzt); nichts, was heute mitgeschnitten wird, wird später lesbar. Deshalb behält das Lab vorerst seine klassischen Schlüssel und den YubiKey und bereitet nur diesen Plan vor.

### Stand (06.12.2026)

- **OpenSSH 10.6** hat den hybriden Signaturtyp `ssh-mldsa44-ed25519` standardmäßig eingeschaltet, für Nutzer- und Host-Schlüssel, aber mit der niedrigsten Präferenz ([Release-Notes 10.6](https://www.openssh.org/txt/release-10.6), [`myproposal.h`](https://github.com/openssh/openssh-portable/blob/V_10_6_P1/myproposal.h)). Erzeugen mit `ssh-keygen -t mldsa44-ed25519`. Zertifikate heißen `ssh-mldsa44-ed25519-cert`; eine CA dieses Typs braucht 10.6p2. ssh-agent kann ihn. Beide Seiten brauchen 10.6. Ein Hybrid-Schlüssel bleibt sicher, solange **eines** von ML-DSA-44 und Ed25519 hält.
- **Kein Hardware-Token kann ihn halten.** OpenSSH hat keine `-sk`-Variante (FIDO), und sein PKCS#11-Code kann nur RSA, ECDSA und EdDSA. Yubico hat eine PQC-Beta auf neuer Hardware, „not production use“, ohne Termin, ohne Aussage zu SSH; ein YubiKey 5 lässt sich nicht nachrüsten ([Yubico](https://www.yubico.com/pqc-beta-program/)).
- **Der Agent von 1Password** kennt nur Ed25519 und RSA ([1Password](https://www.1password.dev/ssh/manage-keys/)); ein [Feature-Request](https://www.1password.community/developers-69/feature-request-post-quantum-ssh-key-support-ml-dsa-26388) ist unbeantwortet. Secretive ebenso wenig ([#816](https://github.com/maxgoedjen/secretive/issues/816)).
- **YubiKey-PIV mit RSA-3072/4096**: braucht Firmware 5.7+ (unserer hat 5.8) und yubico-piv-tool 2.5+ ([Yubico PIV](https://docs.yubico.com/hardware/yubikey/yk-tech-manual/yk5-apps-piv.html)); nixpkgs liefert `libykcs11.dylib` auch für darwin. RSA-3072 gilt nur als Übergang. Hier nicht getestet: `rsa-sha2-512` durchgängig über ykcs11, und der ssh-agent aus nixpkgs lehnt eine Bibliothek aus dem nix store ab, solange sie nicht mit `-P` erlaubt ist ([ssh-agent(1)](https://man.openbsd.org/ssh-agent.1)).
- **Git-SSH-Signaturen** mit dem Hybrid-Schlüssel funktionieren (`ssh-keygen -Y sign`, auch über den Agent; `git log --show-signature` zeigt „Good … MLDSA44-ED25519“), solange `gpg.ssh.program` nicht `op-ssh-sign` von 1Password ist.
- **GitHub** nimmt nur RSA, ECDSA und Ed25519 an ([Doku](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/checking-for-existing-ssh-keys), [Discussion](https://github.com/orgs/community/discussions/214640)); neue RSA-Schlüssel brauchen ≥ 3072 Bit ([Changelog](https://github.blog/changelog/2026-09-22-security-improvements-for-ssh)). Der Schlüsseltausch dort ist schon `mlkem768x25519-sha256`.
- **NetBird**-Peer-Auth (#841) signiert nur mit Ed25519. Go hat `crypto/mldsa` seit 1.27 und `x/crypto/ssh` den Hybrid-Typ seit v0.60.0, NetBird ist aber noch auf Go 1.26 ([go.mod](https://github.com/netbirdio/netbird/blob/main/go.mod)).
- **Apples OpenSSH** (`/usr/bin/ssh`, sshd auf zorlock und gusto) ist 10.5p1: keine Hybrid-Schlüssel, bis macOS 10.6 ausliefert.
- Die NixOS-Hosts laufen auf 26.11 mit `hostKeys` RSA-4096 + Ed25519; den RSA-Host-Schlüssel gibt es, er steht aber nicht in `inventory.json`.
- Filippo Valsordas Folgebeitrag zu [What to Make of the NSA Advisory](https://words.filippo.io/nsa-advisory/) ist noch nicht erschienen.

### Stufen und Auslöser

| Stufe | Was passiert | Auslöser (einer genügt) |
| --- | --- | --- |
| **0 Beobachten** (jetzt) | nichts; die Quellen oben neu prüfen, wenn sich eine bewegt | – |
| **1 Vorbereiten** | neue Schlüssel kommen **dazu**; nichts wird bevorzugt oder entfernt | eine glaubwürdige Veröffentlichung eines klassischen Angriffs auf 256-Bit-Kurven; Filippos Folgebeitrag mit einer konkreten Empfehlung für die Authentisierung; NSA, BSI oder NIST setzen ein Datum für das Ende von Ed25519/P-256 bei Signaturen |
| **2 Umschalten** | die neuen Schlüssel werden **bevorzugt**, danach die klassischen **entfernt** | ein vorgeführtes Wiederherstellen eines Ed25519- oder P-256-Schlüssels, oder ein Angriff, der nicht mehr nur für Staaten bezahlbar ist |
| (Upgrade) | hardwaregestützte PQ-Schlüssel ersetzen die Datei-Schlüssel | ein YubiKey (oder anderer Token) mit ML-DSA für SSH in Produktion, 1Password mit dem Hybrid-Typ, GitHub nimmt ihn an |

Stufe 1 ist billig und vollständig umkehrbar; sie geht auch ohne Auslöser, sobald die Probe (unten) bestanden ist.

### Pro Schlüsselklasse

Reihenfolge: Host-Schlüssel vor Nutzerschlüsseln (Clients müssen den neuen Schlüssel eines Hosts kennen, bevor sie ihn bevorzugen), die Signer-Liste vor den Signaturschlüsseln, GitHub zuletzt (es kann den Zieltyp nicht).

#### 1. SSH-Host-Schlüssel und known_hosts

Ziel: `ssh-mldsa44-ed25519`; Übergang: der vorhandene RSA-4096-Host-Schlüssel.

1. **Stufe 1:** `{ type = "mldsa44-ed25519"; path = "/etc/ssh/ssh_host_mldsa44_ed25519_key"; }` zu `services.openssh.hostKeys` in `modules/ssh.nix` hinzufügen (NixOS 26.11 hat ihn in der Standardliste, 26.05 nicht). Deployen; sshd erzeugt den Schlüssel beim Start.
2. `just inventory-collect --force <host>` trägt den zweiten Schlüssel in `sshHostKeys` ein; `profiles/known-hosts.nix` verteilt beide an alle Hosts. Alle Hosts deployen und `just mac-switch`, bevor Schritt 3 kommt.
3. **Stufe 2:** Clients bevorzugen ihn: `HostKeyAlgorithms ^ssh-mldsa44-ed25519` im letzten `Host *` von gusto (`hosts/gusto/ssh.nix`) und in `programs.ssh.extraConfig` für die Deploy- und Push-Units. Später Ed25519 aus den `HostKeyAlgorithms` der Clients nehmen.
4. **Die Ed25519-Host-Schlüsseldatei bleibt** als Identität des Hosts (`inventory.json`, known_hosts); mit sops hat sie nichts mehr zu tun, seit dort nur noch die PQ-age-Schlüssel gelten (`sops.age.sshKeyPaths = [ ]` in `profiles/common.nix`, #950, siehe [Schlüssel rotieren](#schlüssel-rotieren)). Aus sshd und aus dem Inventar entfernen sind eigene Schritte.
5. **OpenWrt** (gruffi, Switches, APs; OpenSSH 10.6p2): `ssh-keygen -t mldsa44-ed25519 -f /etc/ssh/ssh_host_mldsa44_ed25519_key -N ''`, eine `HostKey`-Zeile in der sshd-Config (`openwrt/*/gen-files.sh` für neue Images), neu laden mit `kill -HUP` – nie `init.d/sshd restart` über SSH.
6. **macOS-Hosts** (zorlock): auf Apples OpenSSH 10.6 warten oder dort den sshd aus nixpkgs betreiben. Bis dahin RSA über `HostKeyAlgorithms ^rsa-sha2-512`, nachdem der RSA-Host-Schlüssel ins Inventar gekommen ist.
7. **initrd-sshd** auf remote-collector (`hosts/remote-collector/initrd-ssh.nix`): zweiter `hostKeys`-Eintrag, nur zum Entsperren – zuletzt.
8. **GitHubs Host-Schlüssel** liegen nicht in unserer Hand; mit PQ-Schlüsseltausch könnte nur ein Live-Mittelsmann einen gebrochenen nutzen.

Zurück: die Client-Präferenz entfernen (eine Zeile), neu deployen. Der alte Schlüssel war nie weg.

#### 2. SSH-Nutzerschlüssel (gusto → Lab)

Ziel: **zwei Schlüssel pro Anmeldung** – der FIDO-Schlüssel auf dem YubiKey (Besitz, Antippen) **und** ein `ssh-mldsa44-ed25519`-Datei-Schlüssel (post-quanten-sicher). sshd verlangt beide mit `AuthenticationMethods publickey,publickey` ([sshd_config(5)](https://man.openbsd.org/sshd_config.5)); eine Anmeldung mit nur einem Schlüssel scheitert. So bleibt der Hardware-Faktor, den ein Datei-Schlüssel allein verlieren würde.

1. **Stufe 1:** ein Hybrid-Schlüssel pro Ziel, auf gusto mit Passphrase erzeugt (`ssh-keygen -t mldsa44-ed25519 -f ~/.ssh/pq/<ziel>`), der private Teil in 1Password als Dokument gesichert (nicht als SSH-Eintrag, den es nicht halten kann). Geladen in den `ssh-agent` aus nixpkgs, nicht in den von 1Password.
2. Den öffentlichen Teil in `openssh.authorizedKeys.keys` des Hosts eintragen (neben `adminKeys`) und deployen. Noch ändert sich nichts: jeder Schlüssel allein meldet weiter an.
3. In `hosts/gusto/ssh.nix` bekommen die YubiKey-`Match`-Blöcke (`ykBlocks`) den Hybrid-Schlüssel als zweites `IdentityFile`; aus `IdentityAgent none` wird dann der Socket des nixpkgs-Agents, weil der Hybrid-Schlüssel nicht in 1Password liegt.
4. **Stufe 2:** `AuthenticationMethods publickey,publickey` in `modules/ssh.nix` – erst nur im Mesh-Block `Match LocalAddress` (root), dann für admin. Ab dann ist der Ed25519-Schlüssel aus 1Password kein Rückfall mehr; der Rückfall ist Hybrid-Schlüssel plus 1Password-Schlüssel, weiterhin zwei Schlüssel.
5. **Übergang, falls der Hybrid-Typ Ärger macht:** YubiKey-PIV mit RSA-3072 über `libykcs11` (`ssh-agent -P '/nix/store/*'`, `ssh-add -s`), vorher auf tummi getestet.

Zurück: `AuthenticationMethods` entfernen (eine Zeile), deployen. Die Schlüssel bleiben eingetragen.

#### 3. GitHub (git über SSH, Deploy-Schlüssel der Hosts)

Ziel: RSA-4096, bis GitHub den Hybrid-Typ annimmt.

- Der `github.com`-Schlüssel von gusto: ein RSA-4096-Schlüssel in 1Password (es kann RSA 4096) oder im PIV des YubiKeys, im Konto neben dem Ed25519-Schlüssel eingetragen; `IdentityFile` in `hosts/gusto/ssh.nix`.
- Deploy-Schlüssel der `/etc/nixos`-Checkouts: `just github-key <host>` mit `-t rsa -b 4096` statt `-t ed25519` (`just/tofu.just`). Niedrige Priorität: sie sind nur lesend, und git-deploy prüft ohnehin die Signatur jedes Commits.

Zurück: die Ed25519-Schlüssel bleiben eingetragen, bis Stufe 2 abgeschlossen ist.

#### 4. Git-Signaturen

Ziel: `ssh-mldsa44-ed25519`-Datei-Schlüssel, signiert über `ssh-keygen -Y` (gits Standard-`gpg.ssh.program`), nicht über `op-ssh-sign`.

1. Neuer Schlüssel auf gusto, öffentlicher Teil nach `hosts/gusto/git-signing-pq.pub`, Eintrag `admin-pq` unter `trusted` in `git-signers.nix`.
2. Alle Hosts deployen (und `just mac-switch`), **bevor** der Schlüssel einen Commit auf main signiert – ein Host mit der alten Liste lehnt die neue Signatur ab (dieselbe Regel wie in [Schlüssel rotieren](#schlüssel-rotieren)). Alle Hosts laufen mit OpenSSH 10.6p2, ihr `ssh-keygen -Y verify` kennt den Typ.
3. `user.signingKey` und das Signierprogramm in `hosts/gusto/home.nix` umstellen; der YubiKey-Schlüssel `git-signing` und der 1Password-Schlüssel bleiben bis Stufe 2 in der Liste.
4. Prebuild-Schlüssel von ursalia: `just prebuild-signing-key` mit `-t mldsa44-ed25519` (`just/secrets.just`), alle Hosts vor 01:30 deployen.
5. Folge: GitHub zeigt diese Commits als „Unverified“. Das Lab verlässt sich nicht auf dieses Abzeichen.

Zurück: `user.signingKey` auf den alten Schlüssel; die Liste behält beide.

#### 5. Weitere Deploy- und Dienstschlüssel

- Push-Schlüssel von ursalia zu cuckoosegg und remote-collector (`just/secrets.just`, Push-Deploy): `-t mldsa44-ed25519`, dann das Ziel neu deployen, bevor ursalia den neuen Schlüssel nutzt.
- Schlüssel des Agent-Gates (`agent-read`, `agent-test`, liegen in 1Password): wie die Nutzerschlüssel auf Hybrid-Datei-Schlüssel umziehen.
- Wegwerf-Schlüssel der agent-test-VMs (das Modul `agent-test` des Inputs `nixos-agent-gate`): Typ ändern; kein Rollout nötig.

#### 6. NetBird-Peer-Auth-Signaturschlüssel (#841)

Upstream nur Ed25519; es gibt nichts umzuschalten. Ein gebrochener Schlüssel ließe einen Angreifer sich gegenüber Signal und Relay als Peer ausgeben – so wie heute mit dem gemeinsamen Relay-Secret –, während der Tunnel selbst (WireGuard, X25519) ohnehin die größere Lücke ist (#857 Punkt 4). Zu tun: sobald NetBird auf Go ≥ 1.27 ist, upstream nach ML-DSA-Tokens fragen; `NB_PEER_AUTH_PUBLIC_KEYS` nimmt schon eine Liste, eine spätere Rotation kann alten und neuen Schlüssel nebeneinander betreiben.

### Probe

Bevor Stufe 1 gebraucht wird, einmal auf **tummi** proben (dort laufen schon die Agent-Tests, nichts ist öffentlich), mit dem Totmannschalter aus [Branch vor dem Merge testen](#mit-automatischem-zurückrollen-just-try-confirm):

1. Branch mit: dem Hybrid-Host-Schlüssel in `hostKeys`, einem Hybrid-Nutzerschlüssel in tummis `authorizedKeys` und `AuthenticationMethods publickey,publickey` für den Mesh-`Match`-Block.
2. `just try-confirm tummi 10` – klappt die neue Anmeldung nicht, nicht mit `y` antworten: tummi schaltet zur Frist von selbst zurück.
3. Von gusto prüfen: `ssh -o HostKeyAlgorithms=ssh-mldsa44-ed25519 -v root@tummi.peer.homelab.example true` (Host-Schlüssel), eine Anmeldung nur mit dem YubiKey (muss scheitern), mit beiden Schlüsseln (muss klappen), und ein mit dem Hybrid-Schlüssel signierter Commit, den tummis `ssh-keygen -Y verify` gegen die neue Signer-Liste prüft.
4. Danach einmal den Weg über PIV RSA-3072, genauso.
5. Rückgängig mit `just release tummi && just deploy tummi`, Ergebnis in #857 eintragen.

### Allgemein zurück

Jede Stufe fügt nur hinzu oder bevorzugt; gelöscht wird nichts, bevor Stufe 2 abgeschlossen ist und eine Weile gelaufen ist. Zurückrollen heißt eine Präferenzzeile entfernen (`HostKeyAlgorithms`, `AuthenticationMethods`, `user.signingKey`) und deployen. In Stufe 2 entfernte Schlüssel bleiben in 1Password (private Teile) und in der Git-Historie (öffentliche Teile).

Weiter mit: [Secrets (sops-nix, age)](#secrets-sops-nix-age).

## Secrets (sops-nix, age)

Jede Host-Datei ist für genau zwei Empfänger verschlüsselt: den post-quanten-sicheren age-Key des Hosts (`&<host>-pq`, `/var/lib/sops-nix/key.txt`) und den Recovery-Key `admin-pq` (1Password und eine Papierkopie offline). Das MacBook kann Host-Secrets also nicht lesen – `just secrets <host>` editiert sie auf dem Host und holt das Ergebnis zurück. Verschlüsseln für einen Host geht dagegen überall (nur der öffentliche Key ist nötig); genau das nutzen `netbird-key` und `desec-key`.

| Datei | Empfänger | Inhalt |
| --- | --- | --- |
| `hosts/<host>/secrets.yaml` | Host + admin | Deploy-Key, App-Passwörter, OIDC-Clients, restic |
| `hosts/<host>/netbird.yaml` | Host + admin | NetBird-Setup-Key (von Tofu) |
| `hosts/<host>/desec.yaml` | Host + admin | deSEC-Token (von Tofu) |
| `hosts/<host>/github.yaml` | Host + admin | GitHub-Deploy-Key (von `just github-key`) |
| `hosts/<host>/waf.yaml` | Host + admin | Schlüssel des WAF-Bouncers (von `just waf-key`, siehe [WAF](#web-application-firewall)) |
| `terraform/*/secrets.yaml` | workstation + admin | API-Tokens für die Provider |

Die Workstation entschlüsselt mit einem post-quanten-sicheren age-Schlüssel (`workstation-pq`, #857, #950): Solange der YubiKey steckt, entschlüsselt dessen PIV-Schlüssel (ein Antippen gilt 15 s, keine PIN) die verschlüsselte Schlüsseldatei, sonst kommt der Schlüssel aus 1Password; `SOPS_AGE_KEY_CMD` (`sops-age-key`) wählt den Weg, und der Schlüssel liegt nie im Klartext als Datei vor (admin/nixlab#651). `env.sh` in jedem Tofu-Modul entschlüsselt die Tokens in nicht exportierte Variablen der Shell des jeweiligen Rezepts: Nur der `tofu`-Prozess bekommt sie in seine Umgebung (`tf_env` und `tf_tofu` in `terraform/lib.sh`) und von ihm die Provider-Plugins des Moduls – nicht `jq`, `curl`, `git`, `ssh` oder `sops`, die das Rezept ebenfalls aufruft (admin/nixlab#474). Kein Modul hat einen `local-exec`-Provisioner oder eine `external`- oder `http`-Datenquelle, die sie weiterreichen würde.

Weiter mit: [Dienste](#dienste).

## Dienste

Dienste veröffentlichen und betreiben: Module, Container-Images, Mail.

<div class="grid cards" markdown>

-   **Lernen**: Schritt für Schritt, baut auf dem vorigen Tutorial auf

    ---

    - [3. Den ersten Dienst nur im Mesh veröffentlichen](#tutorial-3-den-ersten-dienst-nur-im-mesh-veröffentlichen)

-   **Machen**: eine Aufgabe, ihre Schritte

    ---

    - [Neuen Dienst veröffentlichen](#neuen-dienst-veröffentlichen)
    - [Container-Image aktualisieren](#container-image-aktualisieren)
    - [Mail-Sortierung für ein Konto einrichten](#mail-sortierung-für-ein-konto-einrichten)
    - [Mail-Client per IMAP und SMTP verbinden](#mail-client-per-imap-und-smtp-verbinden)
    - [Mail-Client per JMAP verbinden](#mail-client-per-jmap-verbinden)
    - [Mail bis zu einem Datum zurückstellen](#mail-bis-zu-einem-datum-zurückstellen)
    - [Webmail-Plugins (Bulwark)](#webmail-plugins-bulwark)
    - [OpenTodo betreiben und aktualisieren](#opentodo-betreiben-und-aktualisieren)
    - [OpenTodoFamily betreiben](#opentodofamily-betreiben)
    - [Mealie-Rezepte auf einer techo5-Show](#mealie-rezepte-auf-einer-techo5-show)

-   **Verstehen**: warum es so gebaut ist

    ---

    *Fehlt:* noch keine Seite.

-   **Nachschlagen**: Fakten zum Nachschlagen

    ---

    - [Services](#services)
    - [Module](#module)

</div>

Weiter mit: [Tutorial 3: Den ersten Dienst nur im Mesh veröffentlichen](#tutorial-3-den-ersten-dienst-nur-im-mesh-veröffentlichen).

## Tutorial 3: Den ersten Dienst nur im Mesh veröffentlichen

Ein Dienst auf einem Host ist ein NixOS-Modul im Verzeichnis des Hosts. Dieser hier ist eine kleine Webseite, und er ist nur für die eigenen Geräte des Labs gedacht: Sein Port ist auf der Mesh-Schnittstelle offen und sonst nirgends.

### Der Dienst

```nix title="lab/hosts/demo/hello.nix"
# A small web service, reachable only from the mesh.
{ pkgs, ... }:
{
  services.nginx = {
    enable = true;
    virtualHosts.hello = {
      listen = [
        {
          addr = "0.0.0.0";
          port = 8080;
        }
      ];
      root = pkgs.writeTextDir "index.html" "hello from demo\n";
    };
  };
  # The port is open on the mesh interface only, not on the public one.
  networking.firewall.interfaces.eth1.allowedTCPPorts = [ 8080 ];
}
```

`default.nix` bindet ihn ein:

```nix title="lab/hosts/demo/default.nix"
# demo: the first host of the practice lab.
{
  imports = [
    ./hardware-configuration.nix
    ./hello.nix
  ];
  networking.hostName = "demo";
  environment.etc."lab-release".text = "demo, deployed from the practice lab\n";
  system.stateVersion = "26.11";
}
```

### Deployen und ausprobieren

Von `admin` aus, das im Mesh ist:

```bash title="admin"
git add hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
curl -fsS http://demo:8080/
git commit -qm "demo: hello service, mesh only"
```

Auf `demo` lauscht der Dienst auf allen Adressen, aber die Firewall lässt Port 8080 nur auf `eth1` herein:

```bash title="demo"
ss -ltn | grep ':8080'
iptables -S nixos-fw | grep 'dport 8080'
```

> **Im Test nachgestellt**
>
> Das Testnetz (`eth1`) steht für das NetBird-Mesh. In nixlab heißt die Mesh-Schnittstelle `nb-mesh`, und welches Gerät welchen Port erreicht, ist zusätzlich eine NetBird-Policy (`terraform/netbird`, siehe [Netzwerk](#netzwerk)). Wohin ein Dienst gehört und wie er einen Namen bekommt: [Neuen Dienst veröffentlichen](#neuen-dienst-veröffentlichen).

Weiter mit: [Tutorial 4: Den Dienst hinter SSO und Proxy stellen](#tutorial-4-den-dienst-hinter-sso-und-proxy-stellen).

## Neuen Dienst veröffentlichen

Dienste hinter SSO und reine Mesh-Dienste heißen nach dem Produkt (`mealie`, `grafana`), öffentliche Dienste ohne SSO bekommen einen neutralen Namen oder behalten den, an dem ihre Links hängen (#603); neue Webdienste auf grammi nutzen PostgreSQL. Zuerst entscheiden, wie der Dienst erreichbar sein soll – davon hängt ab, welche Dateien sich ändern.

| Erreichbarkeit | Für | Beispiele |
| --- | --- | --- |
| Nur im Mesh | Admin-Oberflächen, Dienste für die eigenen Geräte | `garage-ui`, `ollama` |
| Öffentlich hinter dem Reverse Proxy mit SSO | Web-Apps, die auch von unterwegs ohne NetBird-App erreichbar sein sollen | `mealie`, `grist`, `grafana`, `dokumente` |
| Direkt öffentlich | Dienste mit eigenem Login für Maschinen oder alle | `auth`, `s3.aldrin` |

### Nur im Mesh

1. Auf dem Host einen vHost mit `lab.vhosts.<name> = { port = …; meshOnly = true; }` – Zertifikat über DNS-01 (deSEC), Allow-Liste nur fürs Mesh, Security-Header und Wartungsschalter kommen mit ([Web-Grundlage](#der-vhost-helfer)). `meshOnly` trägt den Namen auch in `lab.meshNames` ein (`modules/mesh-names.nix`); ein Dienst ohne `lab.vhosts` (ein Caddy, Traefik) setzt `lab.meshNames` selbst.
2. `just host-roles` – der Name landet in `lib/host-roles.json` (`meshNames`), daraus macht `terraform/netbird/mesh-services.tf` eine eigene NetBird-DNS-Zone mit A/AAAA-Record(s) auf die Mesh-Adresse(n) jedes Hosts, der ihn bedient; öffentliches DNS kennt den Namen nicht. `nix flake check` schlägt fehl, solange die Datei veraltet ist.
3. `just netbird-apply` – neue Zonen kommen seit NetBird 0.81 ohne Neustart bei den Clients an.
4. Braucht der Dienst ein Zertifikat per DNS-01: `just desec-names` und `just desec-apply` – jeder deSEC-Token darf nur die `_acme-challenge`-Records der Namen seines Hosts schreiben (`terraform/desec-tokens/acme-names.json`, abgeleitet aus `security.acme.certs`). `nix flake check` schlägt fehl, solange die Datei fehlt.
5. Host deployen, `just topology` (neuer vHost).

### Öffentlich hinter dem Reverse Proxy

Für Dienste auf grammi:

1. Eintrag in `hosts/grammi/proxy-services.json`: Name → App, Port, Pocket-ID-Gruppen, optional `start` (wohin `/` weiterleitet). Tofu (`reverse-proxy.tf`), Traefik und `topology.nix` lesen dieselbe Datei; der Proxy erreicht jede App über Traefik `:8090`.
2. Der Dienst lauscht nur auf `127.0.0.1` – Traefik verbindet sich über Loopback, mehr braucht es nicht ([Apps auf grammi](#apps-auf-grammi-nur-über-traefik-8090)).
3. `just dns-gen`, `just dns-push`: Der CNAME `<name>` → `netbird-proxy.homelab.example` entsteht aus derselben Datei (`hosts/grammi/netbird-proxy.nix`) – einige Minuten vor dem Apply pushen, sonst cacht der Resolver NXDOMAIN.
4. Erst grammi deployen, dann `just netbird-apply`. Das ruft am Ende `just netbird-proxy-certs` auf: Es fragt jeden neuen Namen einmal von außen ab, damit der Proxy sein Zertifikat holt, und startet `netbird-proxy` danach einmal neu – sonst hängt das Dashboard bei „Issuing certificate…“ (NetBird-Diskussion #7118).

Dienste auf anderen Hosts bekommen eine eigene Ressource in `terraform/netbird/reverse-proxy.tf` mit dem Host als Peer-Ziel (Beispiele: `dokumente` auf ursalia – SSO für die App, Freigabelinks unter `/share/` ohne Anmeldung –, `doku` auf aldrin). Ihr Name kommt in `terraform/netbird/proxy-names.json` (Ressourcenname → Name), die Ressource nimmt ihn von dort (`domain = local.proxy_names.services.<ressource>`) und kommt in den `check`-Block am Ende der Datei. Auch hier: erst `just dns-gen` und `just dns-push`, `just netbird-apply` erledigt die Zertifikate.

**Ein Name, mehrere Pfade** (öffentlich und SSO nebeneinander, oder ein Pfad gesperrt): den Dienst in `local.path_services` in `reverse-proxy.tf` eintragen – Pfad, `access_action` (`inherit` = SSO, `bypass` = ohne Anmeldung, `block` = 403), Optionen – und die Targets aus `local.path_targets` nehmen. Der Helper baut ein Target je Pfad, schaltet alle gemeinsam auf die Wartungsseite und prüft beim Plan die Regeln: bypass-/block-Pfade enden auf `/`, das Catch-all `/` ist `inherit`, ein Target mit Secret-Header bleibt `inherit`. Danach die Pfade in `just netbird-proxy-smoke` ergänzen (Prüfung von außen per `curl --resolve`) und es nach dem Apply laufen lassen, auch im Wartungsmodus.

### Direkt öffentlich

nginx-vHost auf dem Host (ACME per DNS-01), der Name als `lab.dnsAliases."<name>"` in der Konfiguration des Hosts (CNAME auf den Host, `modules/dns-lab.nix`; danach `just dns-gen`, `just dns-push`), CrowdSec liest die nginx-Logs mit. Nur für Dienste, die ohnehin eine eigene Anmeldung haben. Weitere Records: [Öffentliche DNS-Records anlegen](#öffentliche-dns-records-anlegen).

### Danach

- Doku: [Services](#services), bei neuem Host-Verzeichnis-Inhalt auch [Inhalt von hosts/&lt;host&gt;/](#inhalt-von-hostshost).
- Dual-Stack, wo es geht (A und AAAA).
- Wartungsschalter und Fehlerseiten: [Wartungsmodus](#neuen-dienst-aufnehmen) – auf grammi automatisch, auf anderen Hosts ein Eintrag im Host.

Weiter mit: [Container-Image aktualisieren](#container-image-aktualisieren).

## Container-Image aktualisieren

Die wenigen Dienste, die als Podman-Container laufen (auf ursalia: Bambuddy, HealthLog, ph-intercept, der ESPHome-Builder), ziehen ihre Images per Digest, nicht per Tag. Ein Tag wie `latest` oder `1.3.1` ist das, was die Registry heute dafür hält; ein Digest ist der Inhalt selbst, so wie der Hash eines Fetchers in Nix. Nichts aktualisiert sich von selbst: kein `podman auto-update` und kein Auto-Update-Label. [`modules/container-pins.nix`](modules/container-pins.nix) lässt einen Host mit einem davon nicht auswerten (admin/nixlab#305).

### Wo die Pins liegen

`hosts/<host>/container-images.json`, ein Eintrag je Container:

```json
"healthlog": {
  "image": "ghcr.io/mbombeck/healthlog",
  "tag": "v1.47.6",
  "digest": "sha256:2f88…",
  "source": "https://github.com/MBombeck/HealthLog"
}
```

`tag` sagt nur, von welchem Tag der Digest gelesen wurde. Gezogen wird `image@digest`. In `source` sucht der Version-Check nach Releases.

### Wie eine neue Version auffällt

Der wöchentliche Version-Check auf zorlock führt jeden Pin als Ziel der Art `container`, mit dem Tag als gepinnter Version, und vergleicht ihn mit dem neuesten stabilen GitHub-Release von `source`. Ein neueres Release erscheint dort als `update`, mit Release Notes.

Jeder Pin mit einer GitHub-`source` wird außerdem von [`modules/pinned-releases.nix`](modules/pinned-releases.nix) als `container-<name>` beobachtet: Ist ein neueres stabiles Release seit einer Woche draußen, schlägt `PinnedPackageNewerRelease` an ([#553](https://github.com/admin/nixlab/issues/553)). Einmal täglich vergleicht dasselbe Modul (Writer `pinned-advisories`) den Tag außerdem mit den veröffentlichten GitHub-Security-Advisories der `source`; ein betroffener Tag löst ohne Wartezeit `PinnedPackageAdvisory` aus ([#649](https://github.com/admin/nixlab/issues/649)). OpenInvento wird auf dem Host aus dem main-Zweig von Upstream gebaut und hat kein Release zum Vergleichen.

### Wöchentliche Pull Requests

Jeden Sonntag um 10:00 sieht sich ursalias Job `bump-prs` ([`modules/bump-prs.nix`](modules/bump-prs.nix), [#837](https://github.com/admin/nixlab/issues/837)) jeden Pin in `hosts/*/container-images.json` an. Für jeden mit neuerem Release-Tag pusht er einen Branch `bump/container-<host>-<name>-<tag>` mit geändertem Tag und Digest, baut diesen Host, lässt `nix flake check --no-build` laufen und öffnet einen Pull Request. Der Pull Request zitiert die GitHub-Release-Notes jeder stabilen Version seit der gepinnten; das ist Text von Upstream und steht in Codeblöcken, damit daraus weder Links noch Erwähnungen werden.

Nichts wird automatisch gemergt. Notes lesen, dann `just merge bump/container-<host>-<name>-<tag>`. Der Build zieht das Image nicht, er zeigt also nicht, dass der neue Container startet: nach dem Deploy den Dienst prüfen. Ein neuerer Tag, ein weitergelaufenes `main`, ein gescheiterter Build und ein Branch mit fremdem Commit werden behandelt wie bei den [Flake-Inputs](#inputs-und-ihre-pins). Zwei Container eines Hosts ändern dieselbe Datei: Nach dem Merge des einen baut `systemctl start bump-prs` auf ursalia den anderen neu.

Renovate wurde erwogen und verworfen: Es könnte Tag und Digest mit einem Custom Manager anheben, braucht aber eine App oder einen eigenen Dienst mit Schreibzugriff auf das Repository und würde den Host nicht bauen.

### Von Hand bumpen

```bash
just container-bump ursalia healthlog
```

Das Rezept nimmt den neuesten Release-Tag des Images (dieselbe Auswahl wie der wöchentliche Job, [`modules/container-bump.sh`](modules/container-bump.sh)) (`1.2.3` oder `v1.2.3`: keine Betas, Dev-Builds oder Tags je Architektur), liest dessen Digest mit skopeo und schreibt beides in die JSON-Datei. Es zeigt alten und neuen Tag und wo die Release Notes stehen. Einen bestimmten Tag gibt man als drittes Argument an: `just container-bump ursalia bambuddy 1.3.0`. Am Host ändert sich noch nichts.

Dann Release Notes lesen, committen und deployen:

```bash
just deploy ursalia
```

Je Dienst vor dem Deploy:

- **HealthLog**: Migrationen gehen nur vorwärts. Der Container schreibt vor dem Migrieren einen pg_dump nach `/var/lib/healthlog/backups`; der Weg zurück ist, den Bump zurückzunehmen und diesen Dump einzuspielen.
- **Bambuddy**: migriert ebenfalls beim Start; der Weg zurück ist, den Bump zurückzunehmen, plus der nächtliche pg_dump.
- **ESPHome-Builder**: Das Add-on in Home Assistant aktualisiert sich selbst und ist bis zum nächsten Bump voraus. Seine Version-Match-Policy muss auf „release“ bleiben (Settings > Send builds), dann nimmt es jedes stabile Release auf Builder-Seite an.

### Ein neuer Container

Einen Eintrag in `container-images.json` des Hosts anlegen (das Rezept braucht darin `image` und `source`; `tag` und `digest` liefert `just container-bump`), `modules/container-pins.nix` in der Datei des Containers importieren und `image = config.services.containerPins.images.<name>.ref` setzen. Ein auf dem Host selbst gebautes Image setzt stattdessen `pull = "never"` (OpenInvento).

Weiter mit: [Mail-Sortierung für ein Konto einrichten](#mail-sortierung-für-ein-konto-einrichten).

## Mail-Sortierung für ein Konto einrichten

Stalwart auf sunni sortiert und markiert eingehende Mail mit Sieve (admin/nixlab#1124). Die Regeln sind ein globales Skript, `homelab-sort`, aus `hosts/sunni/stalwart-sieve-scripts.nix`; jedes Konto schaltet es einmal ein, indem es dieses Skript in sein eigenes Filterskript einbindet. Änderungen an den Regeln laufen über Nix, nie über das Konto.

### Was die Regeln tun

Neue Mail landet zuerst im Posteingang, du siehst also alles (Entscheidung 24b, admin/nixlab#1132). Bei der Zustellung werden nur die Tags gesetzt und Berichte abgelegt. **Archivieren sortiert:** Was du archivierst (Archivieren-Knopf in Bulwark, Wischen in Apple Mail, jeder Client), prüft der Archiv-Dienst auf sunni innerhalb einer Minute mit allen Regeln unten; Mail, auf die eine Regel passt, wandert in ihren Ordner, der Rest bleibt in `Archive`. Stalwart kann Sieve beim Verschieben nicht ausführen, deshalb spielt `mail-archive-sort` (`hosts/sunni/mail-resort.nix`, seit admin/nixlab#1292 das Go-Werkzeug `jmap-archive-sort`) die Regeln mit Stalwarts eigenem Interpreter nach. Seine Logs (`/var/lib/mail-archive-sort`, eines pro Lauf, der etwas verschoben hat) werden nach 14 Tagen entfernt, ein Revert der Archiv-Sortierung geht also nur 14 Tage lang.

| Mail | Ergebnis | Wann |
| --- | --- | --- |
| ohne TLS empfangen | Tag `ohne-tls` | Zustellung |
| mit TLS 1.2 empfangen | Tag `tls12` | Zustellung |
| über IPv6 empfangen | Tag `ipv6` | Zustellung |
| an eine Adresse für DMARC-/TLS-RPT-Berichte (`dns.reports`, `reportsAddress` in `lib/mail.nix`) | Ordner `Reports` | Zustellung |
| GitHub- oder Codeberg-Benachrichtigung | Ordner `Inbox/GitHub/<owner>/<repo>` (aus `List-ID`) | Archivieren |
| Diskussionsliste (mit `List-Post`) | Ordner `Inbox/Mailing lists/<Listenadresse>` | Archivieren |
| an `<user>+<detail>@…` | Ordner `Inbox/<Detail>` (oder unter einer Kategorie), nur wenn es ihn gibt | Archivieren |
| von einem bekannten Dienst | Ordner `Inbox/<Kategorie>/<Dienst>` | Archivieren |
| Newsletter (`List-Id` ohne `List-Post`) | Ordner `Inbox/Newsletter` | Archivieren |
| GitHub- oder Codeberg-Benachrichtigung über deine eigene Aktion (`X-GitHub-Sender` / `X-Forgejo-Sender` ist dein Login, nicht GitHub-CI-Ergebnisse) | gelesen, sofort Ordner `Inbox/<Forge>/<owner>/<repo>` (ohne `List-ID`: `Archive`, dann einsortiert) | Zustellung |

Dienste, Kategorien und was schon bei der Zustellung sortiert, stehen in `hosts/sunni/mail-service-folders.nix`: Ein Dienst ist eine Zeile mit seinen Absender-Domains; `ownActivity` die Forge-Logins, die als deine gelten (Sieve-Muster: `*[bot]` nimmt jeden GitHub-Bot wie CodeRabbit dazu, dessen Mails dann wie deine eigenen gelesen einsortiert werden, CI-Ergebnisse ausgenommen); `atDelivery` nennt die Regelgruppen (oder einzelne Dienste wie `"DHL"`), die schon bei der Zustellung statt beim Archivieren sortieren.

Die Tags kommen aus dem Header `X-Homelab-Transport`, den ein Systemskript für jede über SMTP empfangene Nachricht schreibt (`tls=…; ip=…`, dazu `via=aldrin` für Mail über das Backup-MX; dann beschreiben die Werte den Abschnitt von aldrin). Mail, die unsere eigenen Clients verschicken, bekommt keinen Header und keinen Tag.

### Einmal je Konto, in Bulwark

1. Die Tags `ohne-tls`, `tls12` und `ipv6` anlegen (wie für die Flaggenfarben, #1094).
2. Die Filter-Einstellungen öffnen und in den Raw-Sieve-Editor wechseln.
3. Unter der Zeile `# --- External rules (managed outside Bulwark) ---` (fehlt sie, anlegen) eintragen:

   ```sieve
   require ["include"];
   include :global "homelab-sort";
   ```

4. Prüfen und speichern. Bulwarks grafische Regeln bleiben, wie sie sind; den Abschnitt unter der Markierung behält der Editor beim Speichern.

Konten: `admin@homelab.example`, `ops@homelab.example`, `mail@personal.example`, `mail@family.example`. Reine Sendekonten empfangen nichts und brauchen nichts.

### Prüfen

Eine Mail von außen schicken und ihre Header ansehen: `X-Homelab-Transport: tls=TLSv1.3; ip=…`. Stalwarts Log zeigt das Sieve-Ergebnis (`journalctl -u stalwart` auf sunni). Der VM-Test `just test-vm stalwart-sieve` führt dieselben Skripte aus.

Weiter mit: [Mail-Client per IMAP und SMTP verbinden](#mail-client-per-imap-und-smtp-verbinden).

## Mail-Client per IMAP und SMTP verbinden

Stalwart auf sunni bietet Mail-Programmen IMAP und SMTP-Submission an. Diese Seite nennt die Servereinstellungen, sagt, wie ein Gerät ein eigenes App-Passwort bekommt, und listet, was nach der Einrichtung zu prüfen ist. Apps, die JMAP statt IMAP sprechen, brauchen andere Einstellungen: siehe [Mail-Client per JMAP verbinden](#mail-client-per-jmap-verbinden).

### Einstellungen

Die Einstellungen sind für jedes Postfach gleich:

| | Server | Port | Sicherheit | Benutzer |
| --- | --- | --- | --- | --- |
| Eingang (IMAP) | `sunni.homelab.example` | 993 | SSL/TLS | die Adresse |
| Ausgang (SMTP) | `sunni.homelab.example` | 465 | SSL/TLS | die Adresse |

Jede Mail-Domain veröffentlicht SRV-Records für diese beiden Dienste (`hosts/sunni/mail-dns.nix`). Clients, die sie abfragen, brauchen nur die Adresse.

### App-Passwort pro Gerät

Jedes Gerät bekommt ein eigenes App-Passwort. Das Hauptpasswort bleibt in 1Password und kommt in keinen Client; so trifft der Verlust eines Geräts nur ein Geheimnis, das sich widerrufen lässt. Vom Arbeitsplatz aus, wenn der 1Password-Eintrag des Postfachs mit dem Tag `stalwart` vorhanden ist (siehe `just mail-password`):

```bash
just mail-app-password admin@homelab.example iPhone
```

Stalwart erzeugt das Geheimnis. Das Rezept legt es direkt in einem neuen 1Password-Login `<Adresse> – <Gerät>` ab (Tresor Private, Tag `stalwart-app`) und gibt es nie aus.

- `just mail-app-passwords <Adresse>` listet die App-Passwörter eines Postfachs, ohne die Geheimnisse.
- `just mail-app-password-revoke <Adresse> <Gerät oder ID>` widerruft eines und archiviert seinen 1Password-Eintrag. Das gilt für ein verlorenes Gerät oder einen alten Mac.
- Stalwarts Weboberfläche (nur im Mesh) zeigt sie ebenfalls.

### Gerät einrichten

- Mac: Systemeinstellungen → Internetaccounts → Account hinzufügen → Weiteren Account hinzufügen… → Mail-Account. Wählt Mail andere Einstellungen, in Mail → Einstellungen → Accounts „Verbindungseinstellungen automatisch verwalten“ ausschalten und die Werte oben von Hand eintragen.
- iPhone: Einstellungen → Apps → Mail → Mail-Accounts → Account hinzufügen → Andere → Mail-Account hinzufügen, Typ IMAP, die Werte oben.

### Prüfen

Von jedem Gerät senden und empfangen. Eine Antwort muss die richtige Absenderadresse zeigen. Gesendet, Entwürfe und Papierkorb müssen in den Ordnern des Servers landen, nicht unter „Auf meinem Mac“ oder „Auf meinem iPhone“.

Weiter mit: [Mail-Client per JMAP verbinden](#mail-client-per-jmap-verbinden).

## Mail-Client per JMAP verbinden

Stalwart auf sunni spricht JMAP neben IMAP und SMTP. Diese Seite sagt, wo der JMAP-Server liegt, wie ein Client ihn findet, wie er sich anmeldet und was für eine neue App zu ändern ist. Die Fakten stammen aus der Einrichtung der iOS-App Plume (admin/nixlab#1189, admin/nixlab#1195). Die IMAP- und SMTP-Einstellungen stehen in [Mail-Client per IMAP und SMTP verbinden](#mail-client-per-imap-und-smtp-verbinden).

### Server

JMAP liegt unter `https://mail.homelab.example` (`services.stalwart.url`, `hosts/sunni/stalwart-web.nix`). Es liegt nicht unter `sunni.homelab.example`: nginx lehnt dort unbekannte SNI auf Port 443 ab (admin/nixlab#234), ein Client mit diesem Hostnamen meldet also einen TLS-Fehler. `/.well-known/jmap` leitet auf `/jmap/session` um.

### Automatische Erkennung

Jede Mail-Domain veröffentlicht einen SRV-Eintrag (RFC 8620, Abschnitt 2.2; `hosts/sunni/mail-dns.nix`, admin/nixlab#1189):

```text
_jmap._tcp.<domain>  SRV  0 1 443 mail.homelab.example.
```

Ein Client mit SRV-Abfrage findet den Server allein aus der Mail-Adresse. Plume nicht (Bericht an den Entwickler offen, admin/nixlab#1195): dort den Server `https://mail.homelab.example` von Hand eintragen.

### Anmeldung

Clients melden sich per OAuth mit dem **Hauptpasswort** des Kontos an. App-Passwörter lehnt Stalwart für OAuth bewusst ab; das Journal sagt „App passwords and API keys cannot be used for OAuth sign-in.“ App-Passwörter (`just mail-app-password`) bleiben für IMAP und SMTP. Auch für JMAP mit Basic-Auth funktionieren sie: `mail-resort` nutzt sie so über Loopback (`http://127.0.0.1:8080`, geprüft 2026-12-13); über `https://mail.homelab.example` ist das nicht geprüft.

### OAuth-Client je App

Eine native App meldet sich mit fester Client-ID an. Stalwart akzeptiert nur ihm bekannte IDs, deshalb braucht jede App einen eigenen `OAuthClient` in der Provision (`provision.objects.OAuthClient`, abgeglichen):

| App | Eintrag | Datei |
| --- | --- | --- |
| Bulwark (Webmail) | `bulwark` | `hosts/sunni/webmail.nix` |
| Plume (iOS) | `plume`, Client-ID `dev.kler.plume` | `hosts/sunni/stalwart-web.nix` (admin/nixlab#1197) |

Client-ID, Redirect-URI und Scopes einer neuen App findest du so: die Anmeldung der App einmal starten und die `/login`-Anfrage im nginx-Access-Log auf sunni lesen. Nur diese drei Felder übernehmen. Nie `state`, `code` oder PKCE-Werte kopieren; sie sind Geheimnisse dieser einen Anmeldung.

### Absender-Identitäten

Beim ersten `Identity/get` legt Stalwart je Adresse des Kontos eine JMAP-Identität an (`crates/jmap/src/identity/get.rs` in Stalwart). Der Identitätsname ist die Beschreibung des Kontos. Unsere Konten haben keine, der gespeicherte Name ist also leer; Bulwark zeigt an seiner Stelle die Adresse.

Den Namen einer Adresse änderst du im Webmail: Settings → Account → Email addresses → Edit address.

Weiter mit: [Mail bis zu einem Datum zurückstellen](#mail-bis-zu-einem-datum-zurückstellen).

## Mail bis zu einem Datum zurückstellen

Eine Nachricht lässt sich bis zu einem Datum und einer Uhrzeit beiseitelegen und kommt dann ungelesen in den Posteingang zurück (admin/nixlab#1287). Der Ordner heißt `Wiedervorlage`, einer je Konto. Ein Job auf sunni schaut jede Minute hinein. Nichts davon hängt vom Mailprogramm ab: Das Plugin für Bulwark macht es bequem, jedes andere Programm kann eine Nachricht in einen Ordner mit einem Datum als Namen legen.

### So wird eine Nachricht zurückgestellt

Zwei Wege, eine Nachricht darf beide nutzen:

| Weg | Was du tust | Kommt zurück |
| --- | --- | --- |
| **Datumsordner** (jedes Mailprogramm) | Die Nachricht in `Wiedervorlage/2026-12-20` verschieben. Den Ordner vorher anlegen; der Name ist das Datum als `JJJJ-MM-TT` | an diesem Datum um 08:00 Uhr deutscher Zeit |
| **Schlagwort** (das Bulwark-Plugin `snooze`) | Das Plugin verschiebt die Nachricht nach `Wiedervorlage` und gibt ihr ein Schlagwort mit der Zeit | zu der gewählten Zeit, auf die Minute |

Das Schlagwort ist `snooze-` und die Zeit in UTC, klein geschrieben: `snooze-20261220t0900` ist der 20. Dezember 2026, 09:00 UTC (10:00 Uhr in Berlin). Server dürfen die Schreibweise ändern, deshalb ignoriert der Job sie. Davor steht kein `$`: Dieser Namensraum gehört der IANA. Das Plugin ist `admin/bulwark-snooze`; es ist in `hosts/sunni/webmail.nix` in Bulwark auf sunni eingebaut (siehe die Seite zu den Webmail-Plugins). Ohne es bleiben Datumsordner oder ein von Hand gesetztes Schlagwort.

Eine Nachricht in `Wiedervorlage` ohne Schlagwort und außerhalb eines Datumsordners bleibt liegen und wird gezählt (`unscheduled_messages`). Trägt eine Nachricht mehrere solcher Schlagwörter, kommt sie beim spätesten zurück.

### Was der Job tut

Jede Minute, für jedes Konto (`hosts/sunni/mail-snooze.nix`, Dienst `mail-snooze`, Timer `mail-snooze.timer`):

1. Er legt `Wiedervorlage` an, wenn das Konto keinen hat.
2. Jede fällige Nachricht wandert in den Posteingang. Sie ist wieder ungelesen, das Schlagwort ist weg; andere Markierungen und Tags bleiben. Liegt sie noch in einem anderen Ordner, bleibt sie dort auch.
3. Der leere Datumsordner eines vergangenen Tages wird entfernt. Das Entfernen nimmt nie Nachrichten mit: Ein Ordner, in den inzwischen etwas gelegt wurde, bleibt.

Nachrichten in anderen Unterordnern von `Wiedervorlage` fasst er nicht an. Sonst im Postfach auch nichts: Die Zustellregeln aus `stalwart-sieve-scripts.nix` sortieren in den Posteingang und nach `Archive`, und `mail-archive-sort` liest nur `Archive`.

Konten, Ordnername, Zeitzone, Stunde der Datumsordner und das Aufräumen stehen in `hosts/sunni/mail-snooze.nix`. Jedes Konto meldet sich mit seinem App-Passwort aus `hosts/sunni/mail-resort.yaml` an, nur von Loopback.

### Von Hand

Auf sunni, als root. Der Bericht steht im Journal und nennt nur Ordner und Anzahlen, nie Nachrichteninhalt.

```bash
systemctl start mail-snooze-run@dryrun
journalctl -u mail-snooze-run@dryrun -o cat --since -1min
```

- `dryrun` zeigt, was jetzt zurückkäme, und ändert nichts.
- `systemctl start mail-snooze` ist ein echter Lauf sofort.

#### Einen fehlerhaften Lauf rückgängig machen

Jeder Lauf, der Mail zurückholt, schreibt sein eigenes Log, `/var/lib/mail-snooze/snooze-JJJJMMTTTHHMMSSZ.jsonl` (Konto, Nachrichten-Id, Ordner, Schlagwörter); ein Lauf ohne Verschiebung schreibt keins. Ein Revert betrifft genau eine solche Datei, und nur 14 Tage lang: ältere Logs werden entfernt (systemd-tmpfiles), die Zähler in `state.json` bleiben.

1. **Zuerst den Timer anhalten:** `systemctl stop mail-snooze.timer`. Ein Revert legt die Mail mit ihrem Fälligkeits-Schlagwort zurück in `Wiedervorlage`, und diese Zeit liegt in der Vergangenheit: Bei laufendem Timer holt der nächste Lauf (eine Minute später) sie wieder in den Posteingang.
2. `systemctl start mail-snooze-run@revert-snooze-20261220T100000Z.jsonl`, dann den Bericht im Journal lesen.
3. Die Ursache beheben. Erst dann `systemctl start mail-snooze.timer`.

Der Revert legt die Nachricht dorthin zurück, wo sie war, und gibt ihr Schlagwörter und den ungelesenen Zustand wieder. Eine Nachricht, die nicht mehr dort liegt, wohin der Lauf sie gelegt hat (du hast sie inzwischen einsortiert, archiviert oder gelöscht), **lässt er in Ruhe** und führt sie als übersprungen auf. Ordner, die der Job angelegt hat, bleiben.

### Überwachung

- Metriken `nixlab_mail_snooze_*` (`waiting_messages`, `unscheduled_messages`, `returned_total`, `errors_total`, `last_success_timestamp_seconds`), Dashboard Homelab / Stalwart, Zeile „Snooze“.
- `MailSnoozeErrors`: Der Job scheitert 10 Minuten lang immer wieder für ein Konto, oder der Server lehnt immer wieder eine Verschiebung ab. Ein einzelner fehlgeschlagener Lauf (Stalwart startet beim Deploy neu) alarmiert nicht.
- `MailSnoozeStalled`: Seit 10 Minuten kein Lauf, in dem jedes Konto klappte. Zurückgestellte Mail kommt in dieser Zeit zu spät.

Ein Lauf, in dem ein Konto scheiterte, endet für systemd trotzdem gut (die Metriken müssen ankommen); eine kaputte Konfiguration oder ein nicht beschreibbares Zustandsverzeichnis lässt die Einheit fehlschlagen (`UnitFailed`).

### Prüfen

Leg eine Nachricht in `Wiedervorlage/<heute>`, wenn die Stunde vorbei ist (oder gib ihr von Hand ein Schlagwort von vor einer Minute), und sieh zu, wie sie innerhalb einer Minute ungelesen im Posteingang ankommt. Code, Vertrag und Tests stehen in [admin/jmap-core](https://github.com/admin/jmap-core) (`cmd/jmap-snooze`, MIT); die Tests laufen gegen einen JMAP-Server im Speicher, nicht gegen Stalwart.

Weiter mit: [Webmail-Plugins (Bulwark)](#webmail-plugins-bulwark).

## Webmail-Plugins (Bulwark)

Bulwark auf sunni betreibt neun Plugins (admin/nixlab#1169, #1287, #1413). Sie stehen in `hosts/sunni/webmail.nix` (`services.bulwark.plugins`), nie im Admin-Dashboard von Bulwark, das aus ist. Änderungen gehen über Nix und ein Deploy.

### Was läuft

| Plugin | Wirkung hier |
| --- | --- |
| spam-score | zeigt Stalwarts Score und Header einer Nachricht. Das Verdikt ist unzuverlässig: das Plugin erwartet SpamAssassin-Header, Stalwart schreibt `X-Spam-Score: ham\|spam, score=…` |
| send-checks | warnt vor dem Senden bei IBAN, Kartennummer, Stichwort oder Muster im Text und bei Anhängen gesperrter Typen. Warnt nur, blockiert nie |
| reply-all-guardrail | fragt vor „Allen antworten“ an mehr als 5 Empfänger. Erzwungen (`forceEnabled`), die eigene Schwelle der Nutzer kann nicht über 5 steigen |
| calendar-agenda | Agenda-Widget |
| timezones | Zeitzonen neben der Uhr; Einstellungen je Nutzer |
| paperless | Suche, Vorschau und Upload zu Paperless auf ursalia |
| snooze | legt eine Nachricht bis zu einem Datum beiseite (Ordner `Wiedervorlage`, Schlagwort `snooze-…`); der Job auf sunni holt sie zurück, siehe [Wiedervorlage](#mail-bis-zu-einem-datum-zurückstellen). Das eigene Plugin aus `admin/bulwark-snooze`, gebaut in `hosts/sunni/webmail.nix`, nicht in der Hotfix-Datei |
| smime | signiert, prüft, verschlüsselt und entschlüsselt S/MIME-Mail im Browser (1.6.0). Privilegiert, nur angeboten: jeder Nutzer schaltet es selbst ein. Siehe [Ende-zu-Ende-Verschlüsselung](#ende-zu-ende-verschlüsselung-smime-openpgp) |
| pgp-true-end-to-end | dasselbe für OpenPGP (2.1.0, `paulhenry46/pgp-plugin`). Privilegiert, nur angeboten. Siehe [Ende-zu-Ende-Verschlüsselung](#ende-zu-ende-verschlüsselung-smime-openpgp) |

Bewusst nicht: external-recipient-warning, nextcloud, gravatar, ai-assistant, translate, languagetool, block-domain, quarantine-release, impersonation-notice, mail-memory, birthdays. calendar-true-end-to-end folgt eine Woche nach den beiden oben (admin/nixlab#1413, Entscheidung 2a).

### Ende-zu-Ende-Verschlüsselung (S/MIME, OpenPGP)

Beide Plugins sind privilegiert (`crypto:full`; PGP zusätzlich `email:raw-send`, `http:fetch`, `contacts:write`). Bulwark führt sie in einem Frame auf einer eigenen Origin aus, ihr Code teilt also weder Speicher noch Cookies mit dem Webmail.

- Die Origin ist `plugins.webmail.homelab.example` (`settings.pluginFrameSubdomain = "plugins"`; Bulwark nimmt nur `<Label>.<Webmail-Host>`). Sie hat einen DNS-Alias auf sunni, ein Zertifikat (DNS-01, `acme-names.json`), einen vhost mit der AppSec-WAF in Detect und eine eigene öffentliche Probe. Der vhost proxyt die ganze App wie der Webmail-Name, Login-, JMAP-Proxy- und Session-Routen sind dort also ebenfalls erreichbar; nur `/admin` und `/api/admin` antworten mit 404, außer den signierten Bundles und öffentlichen Einstellungen der Plugins (nur lesend). Die eigene Origin trennt Speicher und Cookies; sie schränkt keine Routen ein.
- Es läuft nur das signierte Bundle des Admins: kein unsignierter und kein vom Nutzer installierter Weg (`pluginsUploadEnabled = false`).
- Schlüssel erreichen weder den Server noch das Repo. S/MIME: eine PKCS#12-Datei, mit der Passphrase des Nutzers verschlüsselt, in IndexedDB des Browsers. PGP: der Schlüssel des Nutzers im Browser.
- Angeboten, nicht erzwungen (Entscheidung 3a): Jeder Nutzer schaltet das Plugin in den Einstellungen ein und importiert ein Zertifikat oder einen Schlüssel.
- Testzertifikate für den ersten Lauf kommen von einer Wegwerf-CA, nie von einer Lab-CA (Entscheidung 7b). Die öffentliche CA wird nach dem Test gewählt.
- Reihenfolge beim Ausrollen: zuerst `just desec-apply` (der Token darf dann DNS-01 für den neuen Namen beantworten), `just dns-push`, dann sunni deployen.

### Aufbau

- Pakete und Modul stammen aus NixOS/nixpkgs#574920 (offen), als Hotfix, bis es im Channel ist: `modules/hotfixes/bulwark-plugins.nix` (die sechs Plugins) und `modules/bulwark-plugins-module.nix` (Kopie des PR-Moduls, per `disabledModules` eingesetzt). Eine Warnung bei der Auswertung meldet, wann `pkgs.bulwark-plugins` die Lab-Markierung nicht mehr trägt: dann Kopie und `disabledModules`-Zeile entfernen.
- Zwei Abweichungen vom PR: Der Signing-Key kommt als systemd-Credential (der Dienst ist ein DynamicUser und kann die sops-Datei nicht lesen), und die Plugin-Registry entsteht mit `jq` statt mit `importJSON` (Import from derivation bricht die Auswertung auf den Macs).
- Plugin-Einstellungen werden zu `plugin-config/<name>.json` im Nix-Store. **Dort keine Secrets.**
- Jedes Plugin-Bundle wird beim Start (`preStart`) mit dem Ed25519-Key `bulwark_plugin_signing_key` aus `hosts/sunni/bulwark.yaml` signiert.
- Der Browser lädt Bundles und Einstellungen von `/api/admin/plugins/<id>/bundle` und `…/config`. nginx öffnet genau diese zwei Pfade, nur GET und HEAD; der Rest von `/api/admin` bleibt 404.
- „Außerhalb der Organisation“ für send-checks: die Domains aus `lib/mail.nix` (`policies.organisation.externalMail.domains`, abgeleitet) plus die Domains der eigenen Adressen des Nutzers. Absenderkennzeichnung und Empfängerwarnung von Bulwark bleiben aus.

### Plugin hinzufügen oder entfernen

1. Eintrag in `services.bulwark.plugins` ergänzen oder entfernen (`{ package = pkgs.bulwark-plugins.<name>; config = { … }; }`). Neue Plugins brauchen zusätzlich ein Rezept in der Hotfix-Datei, bis nixpkgs es hat.
2. `just try sunni`, im Browser prüfen, `just merge <branch>`, von `main` deployen.
3. Ein Deploy startet `bulwark.service` neu: alle Webmail-Konten melden sich neu an.

### Paperless

Das Plugin spricht den Mesh-Namen `dokumente.*` von ursalia über Bulwarks serverseitigen Proxy an.

- Der Proxy lehnt private Adressen ab; die Origin ist per Name erlaubt (`PLUGIN_PROXY_PRIVATE_ORIGINS`, aus `lib/host-roles.json`). Der Weg sunni nach ursalia ist durch die Policy `servers-to-servers` (TCP 443) gedeckt.
- ursalia puffert Uploads auf `= /api/documents/post_document/` (`proxy_request_buffering on`): Der Proxy streamt chunked, und Django läse das als leer („No file was submitted“).
- **Jeder Nutzer verbindet seinen eigenen API-Token** in Bulwarks Einstellungen. Er steht nicht im Repo. Der Token liegt mit dem Session-Secret verschlüsselt, das monatlich rotiert: **nach jeder Rotation neu eingeben.** Auch nach einem Restore von sunnis Zustand ist er neu einzugeben; `/var/lib/bulwark/` ist nicht im Backup.
- Der Paperless-Nutzer hinter dem Token ist kein Superuser und braucht: UI Settings view; Documents view und add; Tags, Correspondents, Document Types, Storage Paths view; Tasks view.

### Signing-Key rotieren

1. Schlüssel erzeugen: `openssl genpkey -algorithm ed25519`, mit `scripts/sops-write.sh` in `hosts/sunni/bulwark.yaml` schreiben (nie ausgeben).
2. Deployen. Die Bundles werden beim Start neu signiert.

### WAF

`webmail.homelab.example` bleibt in Detect. Ausnahmen für die Plugin-Routen sind gesetzt: CRS 911100 aus für PUT und DELETE auf `/api/plugin-secrets`, und POST-Bodies von `/api/plugin-proxy` werden nicht geprüft (Uploads bis 100 MB). Vor dem Wechsel auf Block das AppSec-Log auf Treffer dieser Pfade ansehen. Siehe [WAF](#web-application-firewall).

### Prüfen nach einer Änderung

- `https://webmail.homelab.example/api/admin/plugins/<id>/bundle` antwortet ohne Login mit 401, `/api/admin`, `/api/admin/plugins` und `/api/admin/config` mit 404, PUT und DELETE auf `…/config` mit 404.
- Im Browser: die Plugins sind gelistet, die Konsole zeigt keine CSP- oder Frame-Fehler, send-checks warnt bei einer Test-IBAN an eine externe Adresse (nicht senden), reply-all-guardrail fragt ab 6 Empfängern.

Weiter mit: [OpenTodo betreiben und aktualisieren](#opentodo-betreiben-und-aktualisieren).

## OpenTodo betreiben und aktualisieren

OpenTodo ist eine Local-first-Aufgabenverwaltung: ein Go-Binary mit eingebetteter Web-App und eine SQLite-Datei. Es läuft auf grammi neben Mealie und Grist unter `https://opentodo.homelab.example` (admin/nixlab#1296). Diese Seite sagt, wie es verdrahtet ist, was zu Push und Karten entschieden wurde, wie es gesichert und überwacht wird und wie man es aktualisiert.

### Wo was liegt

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

Der Dienst lauscht nur auf `127.0.0.1:7610`. Der NetBird-Reverse-Proxy erreicht ihn über den Traefik-Entrypoint `apps` und erzwingt SSO für die Gruppen `homelab` und `homelab_admins` ([Dienst veröffentlichen](#neuen-dienst-veröffentlichen)). Das Datenverzeichnis ist `/var/lib/private/opentodo` (`DynamicUser`, `StateDirectory`, Modus 0700).

### Einstellungen und Gründe

| Einstellung | Wert | Grund |
| --- | --- | --- |
| `OPENTODO_BASE_URL` | `https://opentodo.homelab.example` | Cookies bekommen `Secure`, die Origin-Prüfung passt, Web-Push wird daraus gebaut. Eine Anfrage für einen anderen Host wird abgelehnt. |
| `OPENTODO_ALLOW_SIGNUP` | `false` | Leute kommen per Einladung dazu. |
| `OPENTODO_SETUP_CODE` | `required` | Niemand kann den leeren Server vor dir übernehmen. Der Wert ist ein Schalter, kein Geheimnis, deshalb gibt es keinen sops-Eintrag. |
| `OPENTODO_PUSH` | an | Web-Push geht an den Push-Dienst, den der Browser des Nutzers gewählt hat, verschlüsselt und nur mit IDs, solange das Gerät die Titel nicht freischaltet. |
| `OPENTODO_APPLE_RELAY` | nicht gesetzt | Kein iOS-Push-Relay (entschieden am 13.12.2026, Folge-Issue #1306). Die iOS-App plant ihre Erinnerungen lokal. |
| `OPENTODO_MAPS` | an | Der Server holt Tiles von OpenFreeMap und fragt Photon (komoot.io) für die Adresssuche, ohne Cookies, Tokens oder die Adresse des Betrachters. Die Anbieter sehen angesehene Bereiche und getippten Suchtext, nie Konten oder Aufgabeninhalte. |

### Erster Start

1. grammi ausrollen, dann `just dns-push` und `just netbird-apply` wie unter [Dienst veröffentlichen](#neuen-dienst-veröffentlichen).
2. `just opentodo-setup-code` legt den Setup-Code des laufenden Starts in 1Password ab (Eintrag „OpenTodo setup code“, Tresor Private), nie auf dem Bildschirm. Er gilt einmal; ein Neustart ohne Owner druckt einen neuen, dann das Rezept erneut ausführen.
3. Den Namen öffnen, über den Proxy anmelden, den Code eingeben und den Owner anlegen.
4. Prüfen, dass das iOS-Relay aus ist: In den Einstellungen muss die Owner-Einstellung `push.apple_relay` leer sein. Laut Doku schaltet diese Einstellung das Relay ein, nicht die Variable; auf einem laufenden Server ist das noch nicht geprüft.
5. Das lokale Backup unter Einstellungen, Server, Backups einschalten (siehe [Backup](#backup)).

Ausgehende Mail steht unter [Ausgehende Mail](#ausgehende-mail).

### Single Sign-on

OpenTodo meldet Personen mit Pocket ID an, hinter der SSO des Proxys (admin/nixlab#1662). Der Client `opentodo` steht in `terraform/pocket-id/opentodo.tf`: vertraulich, PKCE, Redirect-URI `https://opentodo.homelab.example/api/v1/auth/oidc/callback`, Gruppen `homelab` und `homelab_admins` wie beim Proxy. Der Host setzt `OPENTODO_OIDC_ISSUER`, `_CLIENT_ID`, `_DISPLAY_NAME` und `_SSO_ONLY`, das Secret über ein sops-Template; so gesetzt, sind die Felder unter Settings, People, Single sign-on gesperrt.

- **Neue Personen** (entschieden 2026-12-16): Sie bekommen beim ersten „Sign in with Pocket ID“ ein Mitgliedskonto, ohne Einladung („Allow new accounts via SSO“, an unter Settings, People, Single sign-on). OpenTodo macht das nur bei bestätigter E-Mail, und Pocket ID sendet `email_verified` aus dem Feld „Email verified“ der Person: Beim Anlegen der Person in der Admin-Oberfläche von Pocket ID (Users, die Person) anhaken. Standardmäßig ist es absichtlich aus (`EMAILS_VERIFIED` ist auf zummi nicht gesetzt): Personen können dort ihre Adresse selbst ändern, und eine geänderte Adresse verliert das Häkchen. Ohne das Häkchen endet die Anmeldung mit „did not confirm a verified email address“. Wer sich überhaupt anmelden darf, entscheidet die Gruppenprüfung des Clients (`homelab`, `homelab_admins`).
- **Bestehende Konten verknüpfen:** OpenTodo verknüpft Owner und Admins nie über die E-Mail; sie melden sich einmal mit dem Passwort an und verbinden Pocket ID unter Settings, Account, Security, Linked accounts (der Owner „Calla“ am 2026-12-16). „Link Pocket ID“ verknüpft das Pocket-ID-Konto, mit dem der Browser gerade bei Pocket ID angemeldet ist: Vorher bei Pocket ID als dieselbe Person anmelden oder ein privates Fenster nehmen. Am 2026-12-16 bekam das Owner-Konto so die Identität einer zweiten Person; danach die Liste unter Linked accounts prüfen und trennen, was nicht dir gehört. Die Daten bleiben beim Konto; danach erkennt OpenTodo die Identität an Issuer und `sub`, nicht an der E-Mail.
- **Nur SSO** (`OPENTODO_OIDC_SSO_ONLY=true`): lehnt Anmeldung mit Passwort und Passkey für alle außer dem Owner ab. An seit 2026-12-16; ein nicht verknüpfter Admin kommt danach nicht mehr mit dem Passwort hinein. API-Tokens funktionieren weiter; OpenTodoFamily (#1637) braucht dann ein Workspace-Token statt des Passworts eines Mitglieds ([OpenTodoFamily betreiben](#anmelden-unter-sso-only)).
- **Notzugang:** Der Owner behält das Passwortformular unter `/?owner=1`. Ist Pocket ID ausgefallen, `OPENTODO_OIDC_SSO_ONLY = "false"` in `hosts/grammi/opentodo.nix` setzen und deployen: Die Umgebung gewinnt gegen den gespeicherten Schalter.
- **Owner-Passwort verloren:** `just opentodo-owner-reset-link` führt `opentodo reset-owner-password` auf grammi aus (als Benutzer des Dienstes, in seinem Mount-Namespace) und legt den einmaligen, 24 Stunden gültigen Link im 1Password-Eintrag „OpenTodo owner reset link“ ab, nie auf dem Bildschirm. Öffnen, Passwort setzen, als Login-Eintrag aufheben, den Link-Eintrag löschen.
- **Secret rotieren:** `tofu apply -replace=pocketid_client.opentodo` in `terraform/pocket-id`, dann `just opentodo-oidc-secret`, committen, grammi deployen.

### Ausgehende Mail

Einladungen, Passwort-Resets und die Wochenübersicht gehen über Stalwart auf sunni hinaus: `sunni.homelab.example`, Port 465, TLS, als eigenes Absenderkonto `opentodo@homelab.example` (nur Senden, `lib/mail.nix`). Der Absender ist `OpenTodo <opentodo@homelab.example>`. Der Host setzt die `OPENTODO_SMTP_*`-Variablen erst, wenn `hosts/grammi/opentodo-smtp.yaml` existiert, weil OpenTodo bei einer unvollständigen Konfiguration beim Start abbricht; bis dahin meldet eine Build-Warnung, dass keine Mail rausgeht.

1. `just mail-app-password opentodo@homelab.example OpenTodo` legt ein App-Passwort auf sunni an und hebt es in 1Password auf.
2. `just opentodo-smtp-secret` kopiert es nur über Pipes in die sops-Datei. Datei committen, grammi ausrollen.
3. Als Owner unter Einstellungen, Server, Ausgehende E-Mail „Test-E-Mail senden“ drücken. Das Panel nennt die Stufe, die scheitert; die Felder sind dort schreibgeschützt, weil die Variablen gewinnen.

Das App-Passwort lässt sich einzeln widerrufen (`just mail-app-password-revoke opentodo@homelab.example OpenTodo`), ohne andere Dienste zu berühren. Zum Rotieren widerrufen, ein neues anlegen und das Rezept erneut ausführen.

### Backup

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

### Überwachung

OpenTodo hat keinen Prometheus-Endpunkt. `GET /healthz` braucht keine Anmeldung und liefert `{"status":"ok","version":…}`; seit 1.21.1 ist die Version ohne Sitzung oder API-Token leer. Die SSO des Proxys verbirgt ihn vor den öffentlichen Prüfungen, deshalb fragt der Blackbox-Exporter auf grammi ihn über Loopback ab (`services.publicProbes.local.opentodo`). Der Alarm `LocalProbeDown` feuert nach 5 Minuten; die Dashboard-Zeile heißt „Services on their own host“ in Homelab / Public endpoints. Release-Alter und veröffentlichte Advisories kommen aus `services.pinnedReleases` (`PinnedPackageNewerRelease`).

### Aktualisieren

Nichts bewegt das Paket von selbst, und `just bump` bewegt nur unsere eigenen Flake-Inputs. `PinnedPackageNewerRelease` meldet, wenn ein Release eine Woche alt ist. Vorher die Release Notes lesen: Migrationen gehen nur vorwärts, und der Server legt vor ihnen ein Backup an.

1. `version` in `pkgs/opentodo.nix` setzen und beide Hashes aus der `SHA256SUMS` des Releases übernehmen, gegen die geladenen Dateien geprüft (das Rezept steht im Kopf der Datei).
2. `nix build .#opentodo`, dann grammi ausrollen.
3. Die Version unter Einstellungen, Über prüfen, oder im Dashboard Homelab / OpenTodo (Versions); `/healthz` nennt sie seit 1.21.1 nur mit Token. `journalctl -u opentodo` zeigt die Zeile `opentodo listening`.

Ein Build aus den Quellen (Go und der npm-Build in `web/`) ersetzt das Release-Binary in einem späteren Schritt.

### Home Assistant und techo5

Die OpenTodo-Integration für Home Assistant ([OpenTodoApp/opentodo-homeassistant](https://github.com/OpenTodoApp/opentodo-homeassistant), HACS) macht aus den Listen `todo.`-Entitäten und einen Kalender „Tasks“; die techo5-Shows zeigen sie im eingebauten To-do-Tab und unter Next up auf der Uhr (admin/nixlab#1463).

- **Weg, nur Mesh:** Home Assistant bekommt kein DNS aus dem Mesh, und die SSO des Proxys würde `opentodo.homelab.example` mit ihrer Anmeldeseite beantworten. Deshalb wählt es grammis Mesh-IP auf einem eigenen Traefik-Entrypoint `opentodo-api` an (Port in `hosts/grammi/opentodo-api.json`, 8093), der `/api/` und `/healthz` durchlässt (die Integration prüft es vor dem Token) und sonst nichts (alles andere ist Traefiks 404). Die NetBird-Policy `home-assistant-opentodo-api` (`terraform/netbird/opentodo-api.tf`) lässt nur die Gruppe `home-assistant` hin, `techo5-opentodo-api` die Gruppe `techo5` für das Add-on der Shows `techo5-opentodo`, das je Show ein eigenes API-Token nutzt; die Admin-Arbeitsplätze erreichen ohnehin jeden Port auf grammi (`admin-to-servers`). Klartext-HTTP im WireGuard-Tunnel; am Reverse Proxy gibt es keinen Bypass-Pfad, die API bleibt aus dem Internet heraus.
- **Adresse:** `tofu output opentodo_api_address` (`http://<grammi Mesh-IP>:8093`), die Server-URL der Integration.
- **Host-Prüfung:** nicht nötig. `OPENTODO_BASE_URL` weist nur Schreibzugriffe mit Cookie von einer Browserseite unter anderem Namen ab (`Origin`); die Integration schickt einen Bearer-Token ohne `Origin`.
- **Token:** ein OpenTodo-API-Token „Home Assistant“ mit Full access, damit ein Tipp auf der Show die Aufgabe erledigt (entschieden 2026-12-14). Er liegt nur in 1Password und in Home Assistant, nie auf den Shows.
- **Listen auf der Show:** Today, Inbox und eine Auswahl von Projekten (`esphome.<node>_todo_lists` oder der Reiter Screen der Setup-Seite); Home Assistant darf trotzdem jedes Projekt bekommen. Der Kalender „Tasks“ ist eine Kalenderquelle der Show.
- **Kein Webhook:** Die Integration fragt alle 2 Minuten ab, so bleibt OpenTodos Schutz gegen Anfragen in private Netze an.

Prüfen vom Host von Home Assistant (Mesh): `curl -s -H "Authorization: Bearer <token>" http://<grammi Mesh-IP>:8093/api/v1/me` antwortet 200 mit JSON; von einem Server-Peer (ursalia) kommt keine Verbindung zustande.

### Offen

- Apps, CalDAV, MCP und Kalender-Feeds von außerhalb des Mesh kommen nicht durch die SSO des Proxys (Home Assistant hat einen eigenen Weg, siehe oben). Sie brauchen Bypass-Pfade in `terraform/netbird/reverse-proxy.tf` (`/api/`, `/dav/`, `/.well-known/caldav`, `/mcp`, `/feeds/`), sobald sie genutzt werden; `/healthz` selbst kann dort kein Bypass sein, weil der Helfer nur Pfade nimmt, die auf `/` oder einen Dateinamen enden.

Weiter mit: [OpenTodoFamily betreiben](#opentodofamily-betreiben).

## OpenTodoFamily betreiben

OpenTodoFamily ist die Haushaltsseite von [OpenTodo](#opentodo-betreiben-und-aktualisieren): Aufgaben im Haushalt, Einkauf, Essen, Termine und Kalender, mit einem gemeinsamen Bildschirm für ein Küchentablet. Es läuft auf grammi neben OpenTodo unter `https://opentodofamily.homelab.example` (admin/nixlab#1637). Die Daten des Haushalts bleiben in OpenTodo, in einem Workspace; OpenTodoFamily hält in seiner eigenen SQLite-Datei nur Anmeldungen, das OpenTodo-Token jeder Person (versiegelt), Fotos und ein paar IDs.

### Wo was liegt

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

### Einstellungen und warum

| Einstellung | Wert | Grund |
| --- | --- | --- |
| `OTF_PUBLIC_URL` | `https://opentodofamily.homelab.example` | Anfragen an jede andere Adresse werden abgewiesen. Nur über https lässt sich die App auf Handys installieren, offline nutzen und schickt Benachrichtigungen. |
| `OTF_OPENTODO_URL` | `http://127.0.0.1:7610` | OpenTodo über Loopback; einfaches http ist upstream für eine lokale Adresse erlaubt. Hier gesetzt, kann die App es nicht ändern. |
| `OTF_OPENTODO_LINK` | `https://opentodo.homelab.example` | Was „Open OpenTodo“ auf dem Handy öffnet. |
| `OTF_SECRET_KEY_FILE` | der sops-Schlüssel, als Credential | Versiegelt die gespeicherten Tokens. Liegt nicht im Datenverzeichnis und damit nicht im Backup, wie upstream es verlangt. |
| `OTF_SETUP_CODE` | nicht gesetzt | Der Code kommt aus dem Journal (Entscheidung 3a, 2026-12-16): nichts Dauerhaftes aufzuheben. |
| `TZ` | `Europe/Berlin` | Bestimmt, wann ein Tag vorbei ist. |

### Anmelden unter SSO-only

OpenTodo läuft mit SSO-only (`OPENTODO_OIDC_SSO_ONLY=true`, siehe [Single Sign-on](#single-sign-on)), und OpenTodoFamily meldet mit einem OpenTodo-Passwort an; die Anmeldung über OpenTodos SSO ist [OpenTodoApp/OpenTodoFamily#1](https://github.com/OpenTodoApp/OpenTodoFamily/issues/1), noch offen. Entschieden am 2026-12-16 (1a):

- **Der Owner** („Calla“) hat ein Passwort, von SSO-only ausgenommen. Damit verbindet er das Zuhause und nimmt Personen auf (Home, Add, With an account), weil OpenTodoFamily die Listen des Zuhauses mit ihnen teilt, was ein Workspace-Token nicht kann.
- **Mitglieder** haben ihr Konto bei der ersten Pocket-ID-Anmeldung bekommen und kein Passwort. Jedes erstellt in OpenTodo unter Settings, API tokens ein Token: auf den Workspace des Zuhauses beschränkt, mit vollem Zugriff (nicht nur lesen). In OpenTodoFamily wählt es die Anmeldung mit Token und fügt es ein, einmal pro Gerät. OpenTodoFamily weist ein Token ab, das weiter reicht als der Workspace des Zuhauses oder nicht schreiben darf. Wer das Token „OpenTodoFamily“ in OpenTodo widerruft, meldet dieses Gerät ab.
- **Das Küchentablet** meldet der Owner einmal an und markiert es als gemeinsamen Bildschirm.

### Erster Start

1. `just dns-gen` ist im PR; den Eintrag vor dem Deploy mit `just dns-push` setzen.
2. Zuerst OpenTodo sichern, wenn der Deploy es mit aktualisiert (seine Migrationen gehen nur vorwärts), dann grammi deployen.
3. `just netbird-apply` für den Proxy-Dienst.
4. `just opentodofamily-setup-code` legt den Setup-Code des laufenden Starts in 1Password ab (Eintrag „OpenTodoFamily setup code“, Tresor Private), nie auf dem Bildschirm. Ein Neustart erzeugt einen neuen.
5. In OpenTodo legt der Owner einen Workspace für das Zuhause an (Settings, Workspaces, New workspace) und lädt per E-Mail ein, wer dort wohnt. OpenTodoFamily bietet nur einen Workspace an, der dem Owner gehört, nie den persönlichen Standard-Workspace; ohne einen meldet es „You do not own a workspace yet“. Ohne ausgehende E-Mail erscheint die Einladung nur in den Benachrichtigungen des Mitglieds (die Glocke neben seinem Namen), wo es sie annimmt.
6. Den Namen öffnen, über den Proxy anmelden, den Code eingeben. Der Owner meldet sich mit dem OpenTodo-Passwort an und wählt den Workspace. Den Code bald nach Schritt 4 eingeben: Ein Neustart dazwischen (das nächtliche Upgrade, eine sops-Änderung) macht ihn ungültig.
7. Home, Add, With an account nimmt die Mitglieder auf; es fragt nach dem OpenTodo-Passwort des Owners. Bietet 1Password einen Login an, den es für `opentodofamily.homelab.example` gespeichert hat, ist das nicht das OpenTodo-Passwort („The password is not right.“): den OpenTodo-Login des Owners nehmen.

Melden OpenTodo oder OpenTodoFamily nach Ablauf der SSO-Sitzung des Proxys, sie erreichen den Server nicht, einmal am Cache vorbei neu laden (Umschalt+Cmd+R oder ein privates Fenster). Der Service Worker der App beantwortet die Adresse mit `?session_token=` aus seinem Cache, sodass der Proxy sein Cookie nie setzt.

### Backup

Der restic-Job von grammi sichert `/var/lib/private/opentodofamily` aus dem btrfs-Snapshot, wie OpenTodo. Darin liegt `family.db` mit seinem WAL. Der Schlüssel ist nicht dabei: Er liegt in `hosts/grammi/opentodofamily.yaml`, und ohne ihn ist eine Kopie der Datenbank wertlos. Alles, was der Haushalt eingibt, steht in OpenTodo und dessen Backup. Geht `family.db` verloren, das Zuhause mit demselben Workspace neu verbinden und für jede Liste „Use it“ wählen; Fotos sind neu zu wählen, und alle melden sich neu an.

Den Schlüssel zu wechseln heißt, dass sich alle neu anmelden: Dienst stoppen, `family.db` wegschieben, die sops-Datei entfernen, `just opentodofamily-key`, committen, deployen.

### Überwachung

- `GET /healthz` antwortet ohne Anmeldung mit `{"ok":true}`; der Blackbox-Exporter auf grammi fragt es über Loopback (`services.publicProbes.local.opentodofamily`, Alarm `LocalProbeDown`).
- `services.stateMetrics.jobs.opentodofamily` liest `family.db` alle 5 Minuten nur lesend: `opentodofamily_people`, `opentodofamily_devices{kind}` (phone, shared, helper), `opentodofamily_notification_devices`, dazu `opentodofamily_data_bytes{app}` und `opentodofamily_build_info{app,version}` für beide Apps. Nur Zahlen, keine Namen.
- Das Dashboard Homelab / OpenTodo zeigt beide Apps.
- `services.pinnedReleases` meldet ein Release, das älter als eine Woche ist (`PinnedPackageNewerRelease`), und veröffentlichte Advisories.

### Aktualisieren

Upstream veröffentlicht oft. Zuerst `CHANGELOG.md` lesen: Bis 1.0 kann ein neues 0.x einen Schritt brauchen.

1. In `pkgs/opentodofamily.nix` `version` und `commit` setzen, die drei Hashes auf `lib.fakeHash` setzen und je eine Runde bauen (`nix build .#packages.x86_64-linux.opentodofamily`), dabei einsetzen, was nix meldet. Die Schritte stehen im Kopf der Datei.
2. `just test-vm opentodofamily`, dann grammi deployen.
3. Die Version in der App unter Settings, OpenTodo prüfen, oder im Dashboard unter Versions.

Weiter mit: [Mealie-Rezepte auf einer techo5-Show](#mealie-rezepte-auf-einer-techo5-show).

## Mealie-Rezepte auf einer techo5-Show
Das Katalog-Add-on **techo5-mealie** (nachtschatt3n/techo5-mealie) zeigt Mealies Einkaufsliste, Essensplan und Rezepte auf einem Echo Show mit techo5: eine Seite je Schritt mit den Zutaten dieses Schritts in Fett, ein Timer je Zeitangabe im Schritt, der Bildschirm bleibt beim Kochen an, und „nächster Schritt“ per Sprache über Home Assistant (admin/nixlab#1544, #1545). Diese Seite sagt, wie die Show Mealie erreicht und wie man es einrichtet.
### Wo was liegt
| Was | Wo |
| --- | --- |
| Port des API-Entrypoints | `hosts/grammi/mealie-api.json` |
| Traefik-Entrypoint `mealie-api` und Router | `hosts/grammi/traefik.nix` |
| Warum es einen zweiten Weg hinein gibt | `hosts/grammi/mealie.nix` (Kommentar oben) |
| NetBird-Gruppe `mealie-api` und Policy `techo5 -> mealie-api` | `terraform/netbird/mealie-api.tf` |
| NetBird-Gruppe `techo5` der Shows | `terraform/netbird/techo5.tf` |
| Token für ein Konto, das sich nicht selbst anmelden kann | `scripts/mealie-api-token.sh` |
### Wie die Show Mealie erreicht
Das Add-on ruft nur Pfade unter `/api/` auf und schickt ein Mealie-API-Token als `Authorization: Bearer`. `mealie.homelab.example` geht dafür nicht: Das SSO des Reverse Proxys antwortet mit seiner Anmeldeseite, und der Entrypoint `apps` (:8090) routet nach Host-Namen, den die Show nicht senden kann, weil sie kein DNS aus dem Mesh übernimmt. Deshalb hat grammi einen eigenen Traefik-Entrypoint, `mealie-api` auf Port 8092, mit einem Router, `PathPrefix(/api/)` zu Mealie, ohne Host-Bedingung. Alles andere auf diesem Port antwortet 404.

Dieser Port umgeht das SSO, deshalb lässt die NetBird-Policy `techo5-mealie-api` nur die Gruppe `techo5` hin, TCP 8092, nur zu grammi. Die Admin-Workstations erreichen ihn auch, über `admin-to-servers`, wie jeden Port auf grammi. Die Firewall von grammi öffnet außerhalb des Mesh nur 80 und 443, der Port ist also nicht im Internet. Er spricht unverschlüsseltes HTTP, innerhalb von WireGuard. Die Anmeldung ist Mealies Token-Prüfung.
### Einrichten
1. grammi deployen, dann `just netbird-apply`. Die Ausgabe `mealie_api_address` von `terraform/netbird` ist die Adresse für das Add-on, `http://<Mesh-IP von grammi>:8092`.
2. Von einem Peer in `techo5` (oder einer Admin-Workstation) prüfen: `curl -s http://<Mesh-IP von grammi>:8092/api/app/about` liefert Mealies JSON mit der Version; `curl -s -o /dev/null -w '%{http_code}' http://<Mesh-IP von grammi>:8092/` ist `404`.
3. Mealie-Tokens haben keine Scopes und tragen alle Rechte ihres Nutzers. Deshalb kommt das Token von einem eigenen Mealie-Nutzer, `kitchen-show`, im Haushalt, dessen Essensplan und Einkaufslisten die Show zeigen soll (Homelab, Entscheidung 15a in #1545). Es ist ein Mealie-Konto ohne Pocket ID: Die Anmeldung bei Mealie läuft über das SSO des Reverse Proxys, das nur `homelab` und `homelab_admins` hereinlässt. Ein Mealie-Admin legt es unter Admin, Users, Create an (Anmeldeart Mealie, ein zufälliges Passwort, das niemand aufhebt, keine Rechte). Danach erzeugt `scripts/mealie-api-token.sh kitchen-show techo5-kitchen "Mealie kitchen-show (techo5)" "<Notiz>"` das Token auf grammi mit Mealies eigenem Code und legt es als Login-Eintrag in 1Password ab, ohne Anzeige. Das Token liegt nicht im Repository und nicht in sops: Kein Host liest es, nur das Add-on, das es als `secret`-Einstellung auf dem Gerät hält (Entscheidung 2b). Widerrufen heißt: das Token oder den Nutzer in Mealie löschen.
4. Auf der Setup-Seite der Show: System, Add-ons, Mealie. Zustimmen, Adresse und Token eintragen, Test drücken. Dort sollte „Mealie 3.31.0, signed in“ stehen (oder die aktuelle Version).
5. Home Assistant: der Sprach-Blueprint des Add-ons `blueprints/automation/techo5_mealie_by_voice.yaml` und eine Tessera-Kachel, die die Aktion `esphome.<node>_addon_command` mit `addon: techo5-mealie`, `command: show`, `args: {"page": "today"}` ausführt (#1545).
### Fehlersuche
- Test meldet „a sign-in page in front of it“: Die Adresse ist `mealie.homelab.example`, stattdessen Mesh-IP und Port 8092 nehmen.
- Test kann nicht verbinden: Die Show ist nicht in der NetBird-Gruppe `techo5`, oder `just netbird-apply` ist noch nicht gelaufen.
- 401: Das Token wurde widerrufen, oder sein Nutzer wurde gelöscht oder aus `mealie_user` genommen.

Weiter mit: [Services](#services).

## Services

Dienste sind nach Funktion benannt, nicht nach Produkt. Es gibt drei Arten der Erreichbarkeit: direkt öffentlich, öffentlich hinter dem NetBird-Reverse-Proxy mit SSO, oder nur im Mesh.

| Name (`.homelab.example`) | App | Host | Erreichbar |
| --- | --- | --- | --- |
| `auth` | Pocket ID | zummi | öffentlich (nginx) |
| `mesh` | NetBird Management/Dashboard | grammi | öffentlich (Traefik terminiert TLS) |
| `s3.aldrin` | Garage S3-API | aldrin | öffentlich (nginx) |
| `cloud` | OpenCloud | aldrin | öffentlich (nginx), Login über Pocket ID; nicht hinter dem Reverse Proxy, dessen SSO würde die Sync-Clients aufhalten |
| `short.homelab.example` | Kurz-URL-Dienst (Chhoto URL) | aldrin | öffentlich (nginx), Codes ohne Login, Verwaltung unter `/admin/manage/` über Pocket ID |
| `mealie` | Mealie | grammi | Reverse Proxy + SSO, API für die techo5-Shows im Mesh ([Anleitung](#mealie-rezepte-auf-einer-techo5-show)); `rezepte` leitet bis zum Ende des Übergangs dorthin weiter (#603) |
| `traccar` | Traccar | grammi | nur Mesh (die App Traccar Manager kommt nicht durch das SSO des Proxys); Geräte-Eingang für Teltonika-Tracker direkt öffentlich unter `teltonika-obd.homelab.example:5027` (TLS) |
| `grist` | Grist | grammi | Reverse Proxy + SSO |
| `opentodo` | OpenTodo | grammi | Reverse Proxy + SSO, [Anleitung](#opentodo-betreiben-und-aktualisieren); Nummer `*031` in der Übersicht von #603 |
| `opentodofamily` | OpenTodoFamily | grammi | Reverse Proxy + SSO, [Anleitung](#opentodofamily-betreiben); Nummer `*032` in der Übersicht von #603 |
| `logchef` | logchef | grammi | Reverse Proxy + SSO |
| `grafana` | Grafana | grammi | Reverse Proxy + SSO |
| `metrics`, `logs` | Aliase von `grafana` und `logchef` (dauerhaft) | grammi | 301-Weiterleitung auf den neuen Namen, Pfad und Query bleiben erhalten (Traefik); vor der Umbenennung verschickte Links öffentlicher Dashboards enden dort |
| `dash` | Grafana, nur öffentliche Dashboards | grammi | Reverse Proxy ohne Login, Traefik lässt nur die Pfade öffentlicher Dashboards durch ([warum](#grafana-öffentliche-dashboards-über-dash)) |
| `victoriametrics` / `victorialogs` | VictoriaMetrics / VictoriaLogs UI | grammi | Reverse Proxy + SSO |
| `alertmanager` / `alerts` | Alertmanager UI (Alarme, Silences) | grammi | Reverse Proxy + SSO, nur `homelab_admins` ([Alerting](#alerting)) |
| `garage-ui` | garage-ui | aldrin | nur Mesh |
| `dokumente` | Paperless + paperless-gpt (`/paperless-gpt/`) | ursalia | im Mesh direkt; von außen über den Reverse Proxy Freigabelinks ohne Anmeldung und die App per SSO ([warum](#paperless-von-außen-freigabelinks-offen-und-app-sso)) |
| `ollama` | Ollama (hinter Caddy) | zorlock | nur Mesh |
| `healthlog` | [HealthLog](https://github.com/MBombeck/HealthLog) ([`0497d60`](https://github.com/MBombeck/HealthLog/tree/0497d60a893784e709899cdb6fbdf155ef29e3e3) von Marc Bombeck) | ursalia | nur Mesh (auch die iOS-App braucht NetBird), Login nur über Pocket ID (Gruppe `healthlog_users`); eigene verschlüsselte Off-host-Kopien in Garage auf aldrin (Bucket `healthlog-backups`, 30 Tage) |
| `bambuddy` | [Bambuddy](https://github.com/maziggy/bambuddy) ([`98ecaf5`](https://github.com/maziggy/bambuddy/tree/98ecaf5020e3a20a5de49859b8ad5a754d5ad85c) von MartinNYHC) | ursalia | über den Reverse Proxy mit SSO (Gruppen `bambuddy_user` / `bambuddy_admin`), danach Bambuddys eigener Login über Pocket ID; Drucker per IP im LAN-Modus; virtueller Drucker für Bambu Studio auf der LAN-Adresse von ursalia (Ports nur im Heimnetz, von außen über die NetBird-Route ins Heimnetz) |
| `inv` | [OpenInvento](https://github.com/openinvento/openinvento) (mrtncode), Testsystem aus upstream `main` und unveröffentlichten Branches | ursalia | über den Reverse Proxy mit SSO (Gruppen `inventar_users` / `inventar_admins`), danach Login über Pocket ID ohne weitere Abfrage; die Finderseite des Moduls publicpage (`/i/…` und `/api/publicpage/scan/…`; die Eigentümer-Pfade `/api/publicpage/entries/…` bleiben hinter SSO) ist öffentlich (`openinvento_publicpage` in `reverse-proxy.tf`, an seit 2026-11-20; das Kontakt-Limit zählt pro Worker, also bis zu 10 Nachrichten pro Stunde und IP, openinvento#168); Image lokal gebaut mit `just openinvento-image` |
| `karakeep` | [Karakeep](https://github.com/karakeep-app/karakeep) (Lesezeichen, Smart Lists, KI-Tags) | ursalia | im Mesh direkt (App, Browser-Erweiterung, floccus mit ihren API-Schlüsseln); von außen über den Reverse Proxy: die Weboberfläche nach SSO (`karakeep_users`), die REST-API `/api/v1/` ohne den Login des Proxys (API-Schlüssel); Login nur über Pocket ID |
| `readeck` | [Readeck](https://codeberg.org/readeck/readeck) (Später-Lesen, OPDS) | ursalia | im Mesh direkt; von außen über den Reverse Proxy: die Weboberfläche nach SSO (`readeck_users` / `readeck_admins`), die Pfade der Apps (`/api/`, `/opds/`, `/bm/`, `/.well-known/`, Freigabelinks unter `/@b/`) ohne Login am Proxy, Readeck prüft seine eigenen Token |
| `atuin` | [Atuin](https://github.com/atuinsh/atuin)-Sync-Server (Shell-History) | ursalia | nur im Mesh, keine Weboberfläche; die Clients melden sich mit Benutzer und Passwort an und verschlüsseln die History selbst ([admin/nixlab#1123](https://github.com/admin/nixlab/issues/1123)) |
| `fotos` | [Immich](https://github.com/immich-app/immich) (Fotos und Videos) | ursalia | im Mesh direkt, Browser und App, Login nur über Pocket ID (Gruppen `immich_users` / `immich_admins`); von außen nur Freigabelinks, über den Reverse Proxy ohne Login zum [Immich Public Proxy](https://github.com/alangrainger/immich-public-proxy) (Alan Grainger) auf aldrin, dort mit WAF und CrowdSec; Uploads von Besuchern in Freigaben, die es erlauben |
| `dns` | [AdGuard Home](https://github.com/AdguardTeam/AdGuardHome) | ursalia | DNS für Heim-LAN (53, DoT/DoQ 853, DoH) und Personengeräte im Mesh (NetBird-Nameserver-Gruppe) ([warum](#dns-mit-adguard-home)) |
| `adguard` | AdGuard Home, Admin-UI | ursalia | über den Reverse Proxy mit SSO (`homelab_admins`), danach AdGuards eigener Login ([warum](#dns-mit-adguard-home)) |
| `intercept` | [ph-intercept](https://github.com/m00grin/ph-intercept) (m00grin) | ursalia | über den Reverse Proxy mit SSO (`homelab`); die App entfernt den Client jeder Anfrage, bevor sie den Browser erreicht (`HIDE_CLIENT`), Domains bleiben sichtbar; nur Anzeige: die App lehnt Änderungen ab (`READ_ONLY`) und nginx lässt nur GET durch, die Knöpfe können das Blocken also nicht pausieren |
| `home` | [Home Assistant](https://www.home-assistant.io/) (Home Assistant OS) | homeassistant (Heim-LAN, NetBird-Peer) | von außen über Nabu Casa Remote, nicht über den Reverse Proxy; MQTT und DNS-01 stehen in den nächsten beiden Zeilen |
| `mqtt` | Mosquitto (Home-Assistant-Add-on) | Home Assistant (Heim-LAN, NetBird-Peer) | Port 8883, MQTT über TLS: zu Hause direkt zu HA (der Heimrouter (Flint 4) beantwortet den Namen lokal), von außen über den Reverse Proxy als TLS-Passthrough zum Peer, ohne SSO ([warum](#mqtt-von-außen-tls-passthrough-zu-home-assistant)) |
| `bark` | [bark-server](https://github.com/Finb/bark-server) | grammi | nur Mesh; Push-Server der iOS-App Bark, zweiter Kanal des Alertings ([wie](#bark)); kein Basic Auth, ein Push braucht den Geräteschlüssel |
| `acme` | dns01proxy (DNS-01 für Home Assistant) | grammi | nur Mesh, Port 8446; HA löst ihn über AdGuard auf, der den Namen an den Heimrouter (Flint 4) weitergibt ([warum](#mqtt-von-außen-tls-passthrough-zu-home-assistant)) |
| `doku` | Diese Dokumentation (private Fassung) | aldrin + ursalia | im Mesh nur Admin-Geräte ([warum](#private-doku-admin-geräte-heimnetz-login)), ein A-Record je Host; im Heimnetz über einen eigenen Eintrag des Routers ursalia, außer einer Deny-Liste; von außen über den Reverse Proxy eine Weiterleitung auf die öffentliche Doku, `/login` auf `doku-login` |
| `doku-login` | Diese Dokumentation (private Fassung) aus dem Internet | aldrin | über den Reverse Proxy mit SSO (Gruppe `docs-readers`), nur mit dem geheimen Header des Proxys |

**Reverse Proxy:** Traefik auf grammi besitzt Port 443. `mesh.homelab.example` terminiert es selbst, alles andere reicht es per TCP-Passthrough mit PROXY-Protokoll v2 an `netbird-proxy` weiter, das TLS und ACME (tls-alpn-01) selbst macht. Login am Proxy ist SSO gegen Pocket ID, begrenzt auf die NetBird-Gruppen der jeweiligen App; bei `dokumente` brauchen die Freigabelinks (`/share/`) keine Anmeldung. Die Dienste auf grammi erreicht der Proxy alle über den Traefik-Entrypoint `apps` (Port 8090), der Wartungsschalter und Fehlerseiten davorsetzt ([Wartungsmodus](#wartungsmodus)).

**Mesh-only-Namen:** Jeder Name ist eine eigene NetBird-DNS-Zone mit einem A-Record auf die Mesh-Adresse (192.0.2.x). Öffentliches DNS kennt sie nicht; das Zertifikat kommt per DNS-01 über deSEC.

**Querschnitt auf allen Linux-Hosts:** vmagent schickt Metriken, Vector schickt journald- und nginx-Logs an grammi. CrowdSec liest die nginx/Traefik-Logs auf den öffentlichen Hosts. restic-Backups gehen in Garage-Buckets auf aldrin, für Paperless zusätzlich append-only zu BorgBase.
**SMB und Exit-Nodes:** Samba nur für das Mesh (`modules/samba-mesh.nix`) stellt die Freigabe „Paperless“ (Paperless' Consume-Verzeichnis) auf ursalia und „Daten“ auf tummi bereit. aldrin und zummi sind NetBird-Exit-Nodes (`modules/netbird-exit-node.nix`).

Weiter mit: [Module](#module).

## Module

Die Module unter `modules/` tragen die gemeinsame Konfiguration aller Hosts; jede Datei erklärt im Kopfkommentar, warum sie so ist. Die öffentliche Fassung enthält sie anonymisiert unter `modules/` – als Referenz, nicht direkt importierbar: einige lesen `hosts/<host>/*.yaml` und setzen sops-nix voraus. Mehrere haben eigene Optionen.

| Modul | Zweck | Optionen / Besonderheiten |
| --- | --- | --- |
| [agent-read.nix](https://github.com/tioan/nixos-agent-gate/blob/v0.1.0/modules/agent-read.nix) | Input `nixos-agent-gate`: Lesender SSH-Benutzer für einen KI-Agenten: Metriken, Alarme und Journal freigegebener Units über einen Forced Command, nichts Schreibendes | `services.agentRead`: `enable`, `user`, `authorizedKeys`, `from`, `timeout`, `queryMaxBytes`, `outputMaxBytes`, `metrics.url`, `metrics.maxPoints`, `alerts.urls`, `logs.url`, `logs.hosts`, `logs.units`, `logs.maxLines`, `logs.maxAge` |
| [agent-test.nix](https://github.com/tioan/nixos-agent-gate/blob/v0.1.0/modules/agent-test.nix) | Input `nixos-agent-gate`: SSH-Benutzer, auf dem ein KI-Agent testet: VM-Tests als nicht vertrauenswürdiger Nix-Client, rootless Container-Smoke-Tests, Wegwerf-VMs der Hosts; Netzregeln nur ins Internet, CPU-/Speichergrenzen, ein Scratch-Image | `services.agentTest`: `enable`, `user`, `uid`, `authorizedKeys`, `from`, `cpuQuota`, `memoryMax`, `scratchSize`, `maxRuntime`, `maxVms`, `ports.first`, `allowLoopbackPorts`, `hiddenPaths`, `outputMaxBytes`, `ctest.*`, `vm.*` |
| `agent-vm-lab.nix` | Der Lab-Teil der Wegwerf-VMs des Agenten (`lib.agentVms.<host>`), aufbauend auf dem Modul `agent-vm` des Inputs: ohne LUKS, btrfs-Scrub, Initrd-Netz und -Secrets, ifstate, timesyncd, NetBird, nächtlichen Upgrade-Timer, Reboot-Metriken, Lanzaboote und Hardware-Watchdog | – |
| [auto-upgrade.nix](https://github.com/tioan/nixos-git-deploy/blob/v0.2.1/modules/auto-upgrade.nix) | Input `git-deploy`: nächtliches `nixos-rebuild switch` des Checkouts, vorher Fast-Forward auf ein signiertes `main` (Pull mit Signaturprüfung, trusted und lock-only für flake.lock-Commits); committet und pusht nie | `services.gitDeploy.autoUpgrade`: `enable`, `flakeDir`, `flakeAttr`, `updateInputs`, `dates`, `allowReboot`, `rebootWindow`, `rebootDueCommand`, `deployKeyFile`, `gitAuthorEmail`, `pull`, `verifySignatures` (`enable`, `trustedSigners`, `lockOnlySigners`, `package`); Lab-Teil in `modules/deploy.nix`, Signierer in `git-signers.nix` |
| [log-shipping.nix](modules/log-shipping.nix) | journald- und nginx-Logs per Vector an VictoriaLogs | `services.logShipping`: `enable`, `victoriaLogsUrl`, `httpRetryStrategy`, `httpAuth`, `basicAuth.username`, `basicAuth.passwordFile` |
| [metrics-shipping.nix](modules/metrics-shipping.nix) | vmagent scrapt die lokalen Exporter und schreibt per remote_write an VictoriaMetrics | `services.metricsShipping`: `enable`, `remoteWriteUrl`, `basicAuth.username`, `basicAuth.passwordFile`, `exporterPorts`, `defaultExporters`, `exporterAddresses`, `extraScrapeConfigs` |
| [disk-health.nix](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/disk-health.nix) | SMART physischer Disks: smartd-Selbsttests (kurz wöchentlich, lang monatlich, je Disk versetzt), smartctl_exporter, Textfile-Metriken `smart_selftest_*`, Dashboard Disk Health | `services.diskHealth.devices` (by-id-Pfade; die Reihenfolge bestimmt den Testtermin); auf ursalia und tummi |
| [home-wifi.nix](modules/home-wifi.nix) | WLAN im Heimnetz „homelab“: 5 GHz bevorzugt, alle Bänder als Fallback, Passphrase aus sops, optional ein Kabel-Port mit höherer Metrik als Fallback, WLAN-Metriken (`wifi_link_*`) | `services.homeWifi`: `enable`, `interface`, `wiredFallback`; auf tummi |
| [public-probes.nix](modules/public-probes.nix) | Prüft die öffentlichen Endpunkte aus `inventory.json` von außen mit dem Blackbox-Exporter, über IPv4 und IPv6 getrennt; was jeder Endpunkt antworten muss und welcher Host ihn prüft, steht in `public-probes-targets.nix` (ein öffentlicher Endpunkt ohne Eintrag bricht die Auswertung ab). Job `<host>-public-probes` | `services.publicProbes.enable`, `heartbeat.sopsFile` (Ping an healthchecks.io, solange alle Prüfungen des Hosts bestehen), `local` (Dienste, die auf dem Host selbst über Loopback abgefragt werden, Job `<host>-local-probes`, Alarm LocalProbeDown); #169, #1296 |
| [opentodo.nix](modules/opentodo.nix) | OpenTodo-Aufgabenverwaltung: systemd-Dienst mit DynamicUser und `StateDirectory`, nur Loopback, Registrierung geschlossen, Setup-Code Pflicht, Web-Push und Karten an; Paket `pkgs/opentodo.nix` (Release-Binary) | `services.opentodo`: `enable`, `package`, `address`, `port`, `baseUrl`, `allowSignup`, `setupCode`, `push`, `maps`, `settings`, `environmentFiles`; #1296 |
| [opentodofamily.nix](modules/opentodofamily.nix) | OpenTodoFamily-Haushalts-App auf OpenTodo: systemd-Dienst mit DynamicUser und `StateDirectory`, nur Loopback, der Token-Schlüssel als Credential; Paket `pkgs/opentodofamily.nix` (Quell-Build) | `services.opentodofamily`: `enable`, `package`, `address`, `port`, `publicUrl`, `opentodoUrl`, `opentodoLink`, `timeZone`, `secretKeyFile`, `environmentFiles`; #1637 |
| [samba-mesh.nix](modules/samba-mesh.nix) | Samba nur fürs Mesh: SMB3, macOS-tauglich, keine Gäste, kein NetBIOS; Passwörter der Samba-Konten aus sops | `services.sambaMesh`: `enable`, `users`; Freigaben, Konten und ACLs bleiben beim Host; auf ursalia und tummi |
| [hold.nix](https://github.com/tioan/nixos-git-deploy/blob/v0.2.1/modules/hold.nix) | Input `git-deploy`: Halt für `just try`: `nixos-hold`, Metrik `nixlab_deploy_hold_since_timestamp_seconds`, Warnung in der Login-Shell | `services.gitDeploy.hold`: `enable`, `file`, `commands`, `package`; Lab-Teil in [git-deploy-lab.nix](modules/git-deploy-lab.nix); auch auf cuckoosegg – [Branch vor dem Merge testen](#branch-vor-dem-merge-auf-einem-host-testen) |
| [try-confirm-watchdog.nix](https://github.com/tioan/nixos-git-deploy/blob/v0.2.1/modules/try-confirm-watchdog.nix) | Input `git-deploy`: zweites Netz von `just try-confirm`: Solange ein Versuch offen ist, nimmt es dessen Weg zurück früher, wenn einige Minuten weder die Mesh-Ziele noch die Default-Gateways geantwortet haben; scharf gestellt nur vom Arm-Skript | `services.gitDeploy.tryConfirm.watchdog`: `enable`, `targets`, `defaultGateways`, `checkInterval`, `pingTimeout`, `cutOffAfter`; auf jedem NixOS-Host, zwei Mesh-Server als Ziele (`profiles/common.nix`) – [Zweites Netz: der Watchdog](#zweites-netz-der-watchdog), #664 |
| [deploy.nix](modules/deploy.nix) | Die Lab-Policy für das nächtliche Upgrade (Input `git-deploy`): GitHub-Deploy-Key, gepinnter Hostkey, Reboot-Fenster 04:00–06:00 | getrennt vom Mechanismus, damit der wiederverwendbar bleibt |
| [planned-reboot.nix](modules/planned-reboot.nix) | Planmäßiger Neustart an einem Wochentag, sobald der Boot alt genug ist (`planned-reboot-due`, das Skript in `planned-reboot-due.nix`), Metrik `nixlab_reboot_pending`; die Tage stehen in `profiles/planned-reboot.nix` | `services.plannedReboot`: `weekday`, `minAgeDays`, `window.lower`, `window.upper`; jeder NixOS-Host |
| [nix-cache-lab.nix](modules/nix-cache-lab.nix) | Eigener Binary-Cache in Garage (`s3://nix-cache`): Endpoint, Bucket, Public Key und Read-Key auf jedem Host; auf ursalia der Upload des nächtlichen Prebuilds und seine Schlüssel | der Prebuild selbst: `services.gitDeploy.prebuild` ([Input git-deploy](https://github.com/tioan/nixos-git-deploy/blob/v0.2.1/modules/prebuild.nix): `enable`, `updateInputs`, `hosts`, `dates`, `flakeCheck`, `uploadCommand`, `signingKeyFile`); Secrets aus `just nix-cache-secrets` |
| [s3-binary-cache.nix](https://github.com/tioan/nixos-s3-binary-cache/blob/v0.1.0/modules/s3-binary-cache.nix) | Input `s3-binary-cache`: ein S3-Bucket als Substituter mit seinen Credentials, vom nächtlichen Upgrade weggelassen, wenn der Endpoint nicht antwortet; das Upload-Werkzeug, das auslässt, was cache.nixos.org signiert hat | `services.s3BinaryCache`: `endpoint`, `bucket`, `region`, `profile`, `credentialsFile`, `publicKey`, `alwaysAllowSubstitutes`, `skipWhenUnreachable` |
| [acme.nix](modules/acme.nix) | ACME-Defaults für jeden TLS-Host: DNS-01 gegen deSEC | Token aus `hosts/<host>/desec.yaml` (von Tofu) |
| [netbird.nix](modules/netbird.nix) | NetBird-Client im Mesh, Registrierung per Setup-Key, lokale Metriken | Setup-Key aus `hosts/<host>/netbird.yaml` (von Tofu) |
| [netbird-exit-node.nix](modules/netbird-exit-node.nix), [forwarding.nix](modules/forwarding.nix) | Lab-Teil der Exit-Node (aldrin, zummi) und des Forward-Filters (jeder routende Host); die Module selbst kommen aus dem Input [netbird-extras](https://github.com/tioan/nixos-netbird-extras) (#763): gefiltertes Forwarding, Verkehrszähler `netbird_exit_node_*` (ohne `nixlab_`, so liest sie das Dashboard), Schutz für `accept_ra` | `services.netbirdExitNode`: `enable`, `wanInterface`, `client` (`mesh`), `metricPrefix` (`""`); `networking.forwardFilter`: `enable`, `ipv6`, `allow`, `overlayInterfaces`; VM-Tests `forwarding`, `netbird-exit-counters` |
| [netbird-group-sync.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/netbird-group-sync.nix) | grammis Teil des Gruppen-Syncs Pocket ID → NetBird (`services.netbirdGroupSync` aus dem Input [netbird-extras](https://github.com/tioan/nixos-netbird-extras), #763): Konfiguration aus `terraform/netbird/group-sync.json`, Credentials aus sops, Pocket ID über zummis Mesh-Namen, Metriken `nixlab_netbird_group_sync_*` | `netbirdApiUrl`, `pocketId.{url,connectAddress}`, `netbirdTokenFile`, `pocketIdApiKeyFile`, `configFile`/`settings`, `tokenUsers`, `peopleSource`, `userAgent`, `interval`, `connectRetrySeconds`, `metricPrefix`; Check `netbird-group-sync` |
| [bark-server.nix](modules/bark-server.nix), [bark.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/bark.nix) | bark-server auf grammi (nur Mesh, hinter Traefik, ohne Zugriffsprotokoll) |
| [alertmanager-bark.nix](modules/alertmanager-bark.nix) | der Alarm-Empfänger für die Bark-App: ein Push je Gruppe, bei Entwarnung ersetzt |
| [intruvia.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/intruvia.nix) | Intruvia auf grammi, ein Viewer für die CrowdSec-Alarme des Labs: OCI-Container aus einem auf dem Host gebauten Image, PostgreSQL-Rolle mit Passwort über Loopback, Traefik-Router für einen Namen, den es nur im Mesh gibt | Version, Commit und Basis-Images in `hosts/grammi/intruvia.json`; Datenbankpasswort aus `hosts/grammi/intruvia.yaml` (`just intruvia-secret`); `just intruvia-image`, `just intruvia-password`; Ablaufdaten der Ingest-Tokens der Hosts in `hosts/grammi/intruvia-tokens.json` (Alarm IntruviaTokenExpiring) |
| [netbird.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/netbird.nix), [netbird-proxy.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/netbird-proxy.nix), [netbird-debug-upload.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/netbird-debug-upload.nix), [netbird-geolite.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/netbird-geolite.nix) | grammis Teil der NetBird-Steuerebene; die Module kommen aus dem Input [netbird-server](https://github.com/tioan/nixos-netbird-server) (#763): Combined-Server auf lokalem PostgreSQL mit Secrets aus sops, Traefik-Router `mesh-*` mit den Middlewares des Labs, Reverse-Proxy hinter Traefiks SNI-Durchreichung, Upload-Server für Debug-Bundles, GeoLite-Alter `nixlab_netbird_geolite_*` | `services.netbirdCombined` (`domain`, Ports, `secretFiles`, `store.engine`, `database.createLocally`, `settings`, `setupPat`, `traefik.*`, `geoliteMetrics.*`), `services.netbirdProxy`, `services.netbirdUpload` (`name` = `netbird-debug-upload`); VM-Tests `netbird-server-combined`, `netbird-server-proxy`, `netbird-server-upload`, Check `netbird-server-eval` |
| [ssh.nix](modules/ssh.nix) | Wer sich von wo anmelden darf: root nur auf der Mesh-Adresse (admin-Sprung als Notzugang); keine sshd-Strafen für die Admin-Geräte | Schlüssel bleiben pro Host |
| [firewall.nix](modules/firewall.nix) | Standardmäßig öffentlich 22/80/443; Hosts überschreiben es: grammi öffnet zusätzlich 8883 (MQTT, ratenbegrenzt), ursalia und tummi nur 22, cuckoosegg nur 22 während des Aufsetzens, remote-collector nichts | das Mesh-Interface ist in netbird.nix vertrauenswürdig |
| [crowdsec.nix](modules/crowdsec.nix) | CrowdSec-Engine und Firewall-Bouncer, Whitelist für die Lab-Hosts und für Abfragen an den Nix-Cache | Umgehungen für Fehler in den nixpkgs-Modulen, im Kopf dokumentiert |
| [crowdsec-dynamic-allow.nix](modules/crowdsec-dynamic-allow.nix) | Postoverflow-Whitelist (`LookupHost`) nur für die konfigurierten Szenarien: keine Sperren für die A-Adresse eines DNS-Namens und das Präfix seines AAAA; dazu ein Writer, der prüft, ob der Name auflöst | der dyndns-Name des Heimanschlusses, gesetzt in `crowdsec.nix` (#444) |
| [crowdsec-intruvia.nix](modules/crowdsec-intruvia.nix) | CrowdSecs IP-Sperren über das HTTP-Notification-Plugin an Intruvia auf grammi; nur aktiv auf einem Host mit seinem Token und solange Intruvia eingeschaltet ist (`enabled` in `hosts/grammi/intruvia.json`) | Token aus `hosts/<host>/crowdsec-intruvia.yaml` (`just intruvia-crowdsec-token <host>`), in die Plugin-Konfiguration als `${INTRUVIA_TOKEN}` aus der Umgebung von crowdsec.service, nie im Store |
| [networking.nix](modules/networking.nix) | Grundlage der gemieteten VMs: systemd-resolved mit DNS-over-TLS, keine Fallback-Resolver, Router Advertisements im Kernel aus über networkd.nix | über `profiles/public-vm.nix`; die Links kommen aus host-network.nix |
| [host-network.nix](modules/host-network.nix) | Das Netz eines Hosts einmal beschrieben und von systemd-networkd eingerichtet (aldrin, grammi, zummi, tummi, ursalia; bis #664 ifstate und dhcpcd); Links anderer Dienste (NetBird, Container, Podman) bleiben unverwaltet | `nixlab.networking`: `interfaces.<name>` (Schema aus networkd.nix; leer überlässt das Netz dem Host: remote-collector, cuckoosegg), `unmanaged`; `backend` ist entfernt (#664, Stufe 5); `emitLLDP` aus `inventory.json` abgeleitet – an für Interfaces mit `medium: ethernet` auf Hosts, deren `kind` nicht `vm` ist (#662), ein eigener Wert des Hosts gewinnt |
| [networkd.nix](modules/networkd.nix) | systemd-networkd pro Interface: statisch (/32 mit onlink-Gateway, IPv6 über `fe80::1`) oder DHCP mit der MAC als Client-ID (DHCPv4) und als DUID-LL (DHCPv6); fremde Routen, Regeln und die gelisteten Links bleiben unberührt (`ManageForeign* = false`, `Unmanaged`) | `networking.networkdHost`: `enable`, `keepForeignState` (Standard: überall, wo networkd läuft, auch ohne `enable` – remote-collector, cuckoosegg), `kernelRouterAdvertisements` (Standard aus: `accept_ra`/`autoconf` 0 für `all` und `default` auf jedem networkd-Host, damit der NetBird-Client unverwaltete Links nicht auf 2 hebt), `unmanaged`, `interfaces.<name>`: `addresses`, `gateways` (`address`, `onLink`), `dhcp.enable`, `dhcp.routeMetric`, `acceptRA`, `useDNS`, `emitLLDP` (`EmitLLDP = "nearest-bridge"`), `requiredForOnline`; VM-Test `networking-networkd` |
| [metrics.nix](modules/metrics.nix) | Prometheus-Exporter pro Host | Schutz über die Firewall statt über Bind-Adressen |
| [stalwart-dynamic-allow.nix](modules/stalwart-dynamic-allow.nix) | Hält Stalwarts `AllowedIp`-Einträge für einen DNS-Namen aktuell (Timer, `stalwart-cli`): die A-Adresse und das Präfix des AAAA sperrt Stalwart nie, auch ein bestehender `BlockedIp` greift nicht; die Einträge laufen nach `lifetime` ab, wenn kein Lauf sie verlängert; Metriken für aufgelöste Adressen, gültige Einträge und den letzten Lauf | der dyndns-Name des Heimanschlusses auf sunni, `hosts/sunni/stalwart-home-line.nix` (#1019) |
| [qfeeds.nix](modules/qfeeds.nix) | Holt die Threat-Intelligence-Feeds von Q-Feeds für jede Lizenzstufe (Timer `qfeeds-fetch`, höchstens eine Abfrage alle 20 Minuten): jeden lizenzierten Feed, sobald sein `next_update` vorbei ist, jede Zeile als IP/Netz oder Domain geprüft, eine Liste abgelehnt, wenn sie leer ist oder um mehr als `maxShrink` schrumpft, bei jedem Fehler bleibt die letzte gute Liste; der Schlüssel als Credential nur im `Authorization`-Header; Metriken `nixlab_qfeeds_*`, Alarme `QfeedsAuthRefused`, `QfeedsFetchFailing`, `QfeedsListStale`, Zeile „Threat feeds (Q-Feeds)“ im Dashboard Web & Security. Nur Zählen, nichts sperrt anhand der Listen; Lizenz: nur interne Nutzung | `services.qfeeds`: `enable`, `apiKeyFile`, `apiUrl`, `interval`, `query`, `maxShrink`, `maxListAge`, `listDirectory` und `group` (nur lesbar); auf ursalia, Schlüssel in `hosts/ursalia/qfeeds.yaml` (#1455); VM-Test `qfeeds` |
| [textfile-metrics.nix](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/textfile-metrics.nix) | Textfile-Collector von node_exporter; jeder Schreiber läuft als eigener Nutzer und darf nur `<dir>/writers/<name>/` schreiben (#320) | `services.textfileMetrics`: `directory`, `metricPrefix`, `writers.<name>` (Skript, Timer, Ausnahmen als `hardening`), `directories.<name>` für anderswo definierte Units; Root-Jobs (Upgrade, Backup) behalten das Hauptverzeichnis |
| [hardening.nix](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/hardening.nix) | Ein systemd-Sandbox-Profil für Dienste, Stufen base/standard/strict, Netz none/netlink/loopback/any (#18) | `systemd.services.<name>.hardening`; jede Ausnahme (Capabilities, Geräte, Systemaufrufe, schreibbare Pfade) ist ein Argument, der Kopf sagt, was jede Direktive bricht |
| [logging.nix](modules/logging.nix) | Begrenzt journald, das sonst bis 4 GB wächst | |
| [qemu-guest.nix](modules/qemu-guest.nix) | QEMU Guest Agent mit gesperrter RPC-Liste: Snapshots ja, Shell und Dateizugriff über den Kanal nein. Über einen echten Kanal in einer Agent-VM von sunni geprüft (#853): `guest-info` führt die 19 RPCs als gesperrt, sie antworten mit `CommandNotFound`, auch im eingefrorenen Zustand; `guest-fsfreeze-freeze`/`-thaw`, `guest-fstrim`, `guest-network-get-interfaces` und `guest-shutdown` funktionieren. Im Journal stehen nur Freeze, Thaw, Fstrim und Shutdown. Das Panel von eth-services (Virtualizor) startet sunni über `guest-shutdown` neu (Modus powerdown, danach Start); Plattenbelegung und IPs liest es nicht über den Agent, Snapshots bietet es nicht an | |
| [container-pins.nix](modules/container-pins.nix) | Podman-Images per Digest gepinnt; lehnt ungepinnte Images und das Auto-Update-Label ab. Nicht in der gemeinsamen Liste: von der Datei des jeweiligen Containers importiert (ursalia) | `services.containerPins`: `images.<name>` (`image`, `tag`, `digest`, `source`, nur lesbar `ref`), `enforce`; Pins in `hosts/<host>/container-images.json`, Bump mit `just container-bump` oder den wöchentlichen Pull Requests von `bump-prs.nix` ([Container-Image aktualisieren](#container-image-aktualisieren)); Tag-Auswahl in `container-bump.sh` |
| [hardware-watchdog.nix](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/hardware-watchdog.nix) | Hardware-Watchdog, gehalten von systemd: PID 1 öffnet das Gerät und pingt es alle halbe Timeout-Zeit; hängt PID 1 oder der Kernel, setzt die Hardware den Host zurück. Weil systemd ihn hält, kann kein anderer Prozess ihn scharf schalten (procd im Container, #117). Marker-Metrik `nixlab_hardware_watchdog_enabled`, Alert `HardwareWatchdogInactive` | `services.hardwareWatchdog`: `enable`, `device` (Standard `/dev/watchdog0`), `softdog`, `blacklistedModules` (weitere Watchdog-Treiber, damit es genau einen gibt); Timeout = der des Geräts (`RuntimeWatchdogSec=default`); auf ursalia und tummi (`iTCO_wdt` gesperrt), aldrin, grammi und sunni (QEMU-iTCO), cuckoosegg (i6300esb aus Proxmox); `softdog` (Software-Watchdog des Kernels, dazu `kernel.panic=10` und `softlockup_panic`) auf zummi |
| [nix.nix](modules/nix.nix) | Nix-Daemon, Garbage Collection, Store-Optimierung | |
| [docs-site.nix](modules/docs-site.nix) | Die private Doku-Site (Flake-Paket `docs-site`) unter `doku` im Mesh | `services.docsSite`: `enable`, `package`, `fqdn`, `allow` (Standard: das ganze Mesh; im Lab nur die Admin-Geräte aus `admin-peers.json`), `redirectPort`, `redirectTo`, `login.{port,fqdn,secret}`, `lan.{networks,deny,interfaces}`; auf aldrin und ursalia |
| [lab.nix](modules/lab.nix) | Lab-Konstanten, einmal deklariert; die Werte kommen aus `inventory.json` (`profiles/services.nix`) | `lab.mesh`: `ipv4`, `ipv6`, `networks` (nur lesbare Liste beider); `lab.oidc.issuer` (Pocket ID), `lab.s3.endpoint` (Garage) |
| [web-baseline.nix](modules/web-baseline.nix) | Security-Header, Standard-Server (444 / Weiterleitung) und der vHost-Helfer für jedes nginx, siehe [Web-Grundlage](#web-grundlage-header-standard-server-vhosts) | `lab.web.securityHeaders`, `lab.web.nginx.headers` (nur lesbar), `lab.vhosts.<name>`: `port`, `websockets`, `meshOnly`, `allow`, `proxyListener`, `realip`, `maintenance`, `waf`, `serverName`, `extraConfig`, `nginx`; auf aldrin, ursalia, zummi und grammi (Header für Traefik) |
| [maintenance-lab.nix](modules/maintenance-lab.nix) | Wartungsmodus für nginx und Traefik: eine Flag-Datei schaltet einen Namen auf eine 503-Seite, dieselbe Seite bei 502/504 | `services.maintenanceMode` (Mechanik im Input [nixos-maintenance-mode](https://github.com/tioan/nixos-maintenance-mode)), siehe [Wartungsmodus](#wartungsmodus) |
| [hotfixes.nix](modules/hotfixes.nix) | Paket-Hotfixes, die sich selbst abschalten und warnen, sobald nixpkgs den Fix hat | Modul-Argument `hotfix`, Overlays aus `modules/hotfixes/`, siehe [Paket per Hotfix fixen](#paket-per-hotfix-fixen) |
| [base.nix](modules/base.nix) | Locale, Konsole, Zeit und Werkzeuge zum Debuggen | |
| [acme-caa.nix](modules/acme-caa.nix), [acme-caa-options.nix](modules/acme-caa-options.nix) | Die ACME-Clients eines Hosts, ihre Accounts und eine Prüfung, dass die CAA-Einträge jedem Account das Erneuern noch erlauben (#411); die Optionen teilen sich NixOS- und Mac-Seite | `services.acmeCaa`; ein abgeschotteter Textfile-Writer |
| [adguardhome-notify.nix](modules/adguardhome-notify.nix) | AdGuard Home als `Type=notify`-Unit: gilt erst als gestartet, wenn DNS- und HTTP-Listener gebunden sind; braucht ein Paket, das `READY=1` sendet (`pkgs.nixlab.adguardhome-ecs`) | `lab.adguardhome.sdNotify` |
| [mesh-names.nix](modules/mesh-names.nix) | Namen, die ein Host nur im Mesh bedient (`lab.meshNames`); gesetzt von `lab.vhosts` mit `meshOnly` und der Doku-Seite, sonst von Hand; nur eine Deklaration, gelesen von `lib.hostRoles` und `terraform/netbird/mesh-services.tf` | läuft auf NixOS und nix-darwin |
| [dns01-names.nix](modules/dns01-names.nix) | Namen, für die ein Host ACME-DNS-01-Challenges außerhalb von `security.acme.certs` beantwortet (ein eigener Caddy, ein DNS-01-Proxy); nur eine Deklaration, gelesen von `lib.dns01Names` und `terraform/desec-tokens` | läuft auf NixOS und nix-darwin |
| [pinned-releases.nix](modules/pinned-releases.nix), [flake-input-tags.nix](modules/flake-input-tags.nix), [flake-input-lag.nix](modules/flake-input-lag.nix), [github-api.nix](modules/github-api.nix) | Wie lange ein neueres Upstream-Release eines festgehaltenen Pakets, ein neueres Tag eines per Tag gepinnten Flake-Inputs oder eine neuere Revision eines auf einen Branch gelockten Inputs wartet (#553); `github-api.nix` ist die gemeinsame GitHub-Einrichtung der drei Writer | `services.pinnedReleases`, `services.flakeInputTags`, `services.flakeInputLag`; Alarme in [Monitoring](#monitoring) |
| [backup-mx.nix](modules/backup-mx.nix) | Reiner Relay-Backup-MX mit Postfix: nimmt Mail nur für deklarierte Empfänger an (550 für den Rest, kein Backscatter), hält sie in der Warteschlange, solange der Hauptserver weg ist, und gibt sie nur an ihn weiter, mit geprüftem TLS; postscreen, Ratenlimits, optionale DNSBL mit Zugangsschlüssel aus einer Datei, optionale SPF-Prüfung, die ein Fail zurückstellt (450) statt ablehnt; Postfix-Exporter, CrowdSec-Collection `crowdsecurity/postfix`, Dashboard „Backup MX“, Alarme `BackupMxQueued`, `BackupMxMailExpired`, `BackupMxDown` (#853) | `services.backupMx`: `hostname`, `domains`, `recipients`, `primary.{host,port}`, `queueLifetime` (14 Tage), `retryInterval`, `listenAddresses`, `tls.{certFile,keyFile}`, `rateLimits.*`, `dnsbl.{sites,threshold,keyFile}`, `spf.enable`, `metrics.*`; auf aldrin für sunni, Empfänger aus `lib/mail.nix`, DNSBL Spamhaus ZEN über das kostenlose DQS (Key: `just spamhaus-dqs-key`; DBL/ZRD in #905/#906); sunni lässt für aldrin die eigene SPF-Prüfung aus und nimmt es von fail2ban aus (`hosts/sunni/stalwart-inbound.nix`) |
| [loopback-v6-proxy.nix](modules/loopback-v6-proxy.nix) | Antwortet auf `[::1]` für einen Dienst, der nur auf `127.0.0.1` lauscht, über einen socket-aktivierten `systemd-socket-proxyd` | damit ein Loopback-Endpunkt dual-stack ist |
| [no-redirects.nix](modules/no-redirects.nix) | Keine ICMP-Redirects, in keiner Richtung (#310) | von `base.nix` für jeden Host und vom gw-remote-Container importiert |
| [push-deploy.nix](modules/push-deploy.nix) | Nächtliche Push-Deploys von einem Host auf Hosts, die ihre Konfiguration nicht selbst ziehen dürfen (cuckoosegg, remote-collector): auf dem Push-Host gebaut und per SSH eingespielt | das Vertrauen läuft nur in eine Richtung: der Push-Host hält einen Schlüssel für root auf jedem Ziel |
| [restic-lab.nix](modules/restic-lab.nix), [restic-data.nix](modules/restic-data.nix), [restic-sqlite.nix](modules/restic-sqlite.nix), [restic-sqlite-steps.nix](modules/restic-sqlite-steps.nix) | Der Lab-Teil der restic-Jobs (Ziel Garage auf aldrin, Secrets je Host); `restic-data` sichert eine ganze Datenplatte mit eigenem Bucket (tummi, ursalia); `restic-sqlite` sichert SQLite-Datenbanken als konsistente Kopien statt der Live-Dateien | `services.resticS3.jobs.<name>` aus dem Input `restic-verified` |
| [telemetry-ingest.nix](modules/telemetry-ingest.nix), [telemetry-sender.nix](modules/telemetry-sender.nix) | vmauth als einziger Weg für Metriken und Logs anderer Hosts (Ingest auf grammi, `:8437`, TLS) und die Sender: sobald `hosts/<host>/telemetry.yaml` existiert, schicken vmagent und Vector damit mit einem eigenen Benutzer | ein Benutzer je Sender, nur die nötigen Schreibpfade |
| [textfile-metrics-lab.nix](modules/textfile-metrics-lab.nix), [intel-gpu-metrics-lab.nix](modules/intel-gpu-metrics-lab.nix) | Die Lab-Seite der Inputs `textfile-metrics` und `intel-gpu-metrics`: Sandbox-Profil, Textfile-Collector mit abgeschotteten Writern, die einzelnen Writer und die Intel-GPU-Brücke auf ursalia | die eigenen Metriken des Labs behalten das Präfix `nixlab_` |
| [v64-measure.nix](modules/v64-measure.nix) | Misst, was die v64-Blockliste von ipv64.net zusätzlich zu CrowdSec brächte, ohne etwas zu blocken (#171, etwa 30 Tage) | danach: mit Leitplanken blocken oder das Modul entfernen |
| [waf-lab.nix](modules/waf-lab.nix) | Der Lab-Kleber für `waf.nix`: wo der Bouncer-Schlüssel liegt (`hosts/<host>/waf.yaml`, geschrieben von `just waf-key <host>`) | bis die Datei existiert, läuft die AppSec-Engine, aber kein Proxy fragt sie |

Weiter mit: [Hosts & Inventar](#hosts--inventar).

## Hosts & Inventar

Die Maschinen des Labs, wie NixOS und OpenTofu sie beschreiben, und das Inventar.

<div class="grid cards" markdown>

-   **Lernen**: Schritt für Schritt, baut auf dem vorigen Tutorial auf

    ---

    - [2. Den ersten Host hinzufügen und deployen](#tutorial-2-den-ersten-host-hinzufügen-und-deployen)

-   **Machen**: eine Aufgabe, ihre Schritte

    ---

    - [Neuen Host aufnehmen](#neuen-host-aufnehmen)
    - [Für aarch64-linux bauen](#für-aarch64-linux-bauen)

-   **Verstehen**: warum es so gebaut ist

    ---

    - [NixOS & OpenTofu](#nixos--opentofu)
    - [macOS-Hosts](#macos-hosts)

-   **Nachschlagen**: Fakten zum Nachschlagen

    ---

    - [Hosts & Rollen](#hosts--rollen)
    - [Inhalt von hosts/&lt;host&gt;/](#inhalt-von-hostshost)
    - [Inventar](#inventar)
    - [Inventar-Schema](#inventar-schema)
    - [Inputs und ihre Pins](#inputs-und-ihre-pins)
    - [gusto – die Admin-Workstation](#gusto--die-admin-workstation)
    - [gruffi – der Heimrouter](#gruffi--der-heimrouter)

</div>

Weiter mit: [Tutorial 2: Den ersten Host hinzufügen und deployen](#tutorial-2-den-ersten-host-hinzufügen-und-deployen).

## Tutorial 2: Den ersten Host hinzufügen und deployen

`demo` läuft mit NixOS, aber nichts im Lab beschreibt es bisher. Dieses Tutorial gibt ihm eine Konfiguration im Repository, trägt es ins Inventar ein und deployt es von `admin` aus. Danach bestimmt das Repository, was auf `demo` läuft.

### Die Hardware der Maschine

Auf einer neuen Maschine schreibt `nixos-generate-config` die Datei `hardware-configuration.nix`: Platten, Kernel-Module, Netzwerkkarten. In das Verzeichnis des Hosts kopieren:

```bash title="admin"
mkdir -p hosts/demo
scp root@demo:/etc/nixos/hardware-configuration.nix root@demo:/etc/nixos/network.json hosts/demo/
```

> **Im Test nachgestellt**
>
> `demo` ist eine Test-VM: Ihre Hardware-Datei beschreibt die VM und das Testnetz (`network.json`), und sie muss bleiben, sonst verliert der Test die Maschine. In nixlab kommt die Datei aus der Installation ([Neuen Host aufnehmen](#neuen-host-aufnehmen), Schritt 1).

### Die Konfiguration

Die Konfiguration eines Hosts beginnt bei `hosts/<host>/default.nix`:

```nix title="lab/hosts/demo/default.nix"
# demo: the first host of the practice lab.
{
  imports = [ ./hardware-configuration.nix ];
  networking.hostName = "demo";
  environment.etc."lab-release".text = "demo, deployed from the practice lab\n";
  system.stateVersion = "26.11";
}
```

Was jeder Host bekommt (SSH mit dem Admin-Schlüssel, nix mit Flakes), kommt aus `modules/common.nix`, das `flake.nix` jedem Host hinzufügt.

### Das Inventar

`flake.nix` baut für jeden Host, der in `inventory.json` als verwaltet markiert ist, eine Konfiguration. `demo` eintragen und git die neuen Dateien mitteilen, denn ein Flake sieht nur Dateien, die git kennt:

```bash title="admin"
jq '.hosts.demo = {"kind": "vm", "site": "test", "managed": true}' inventory.json > inventory.json.new
mv inventory.json.new inventory.json
git add flake.lock inventory.json hosts/demo
nix eval .#nixosConfigurations --apply builtins.attrNames
```

Jetzt lautet die Antwort `[ "demo" ]`.

### Deployen

`nixos-rebuild` baut die Konfiguration auf `admin`, kopiert sie nach `demo` und schaltet um:

```bash title="admin"
nixos-rebuild switch --flake .#demo --target-host root@demo
ssh root@demo cat /etc/lab-release
git commit -qm "demo: first host"
```

> **Im Test nachgestellt**
>
> `admin` hat keinen Cache, aus dem es laden könnte; der Test gibt ihm alles mit, was die Konfigurationen der Tutorials brauchen. In nixlab steht ein Host an mehr Stellen (`nixosConfigurations` in `flake.nix`, `lib/host-roles.json`, die OpenTofu-Module, `.sops.yaml`, siehe [Neuen Host aufnehmen](#neuen-host-aufnehmen)), und ein Pull-Host holt sich seine Konfiguration selbst von GitHub: `just ship` committet und pusht, dann lässt es den Host pullen und umschalten (`just deploy`):
>
> ```bash title="gusto"
> just ship demo "demo: first host"
> ```

Weiter mit: [Tutorial 3: Den ersten Dienst nur im Mesh veröffentlichen](#tutorial-3-den-ersten-dienst-nur-im-mesh-veröffentlichen).

## Neuen Host aufnehmen

Ein Host steht an mehreren Stellen im Repo, weil NixOS und OpenTofu bewusst keine gemeinsame Host-Liste haben (siehe [Was bewusst nicht verdrahtet ist](#was-bewusst-nicht-verdrahtet-ist)). Diese Anleitung geht sie der Reihe nach durch.

### 1. Maschine bereitstellen

Gemietete VMs werden beim Anbieter von Hand angelegt; Bare Metal und die Hackspace-VM folgen den Installationsanleitungen unter `docs/install-*.md`. Am Ende steht ein NixOS mit SSH-Host-Key (der Identität des Hosts) und einem post-quanten-sicheren age-Schlüssel (`/var/lib/sops-nix/key.txt`, siehe Schritt 4); beide müssen vor der Installation feststehen und gehen etwa über `--extra-files` an nixos-anywhere.

### 2. Konfiguration anlegen

- `hosts/<host>/configuration.nix` und `hardware-configuration.nix` anlegen.
- Netz: die Links in `nixlab.networking.interfaces.<name>` beschreiben (statische Adressen und Gateways oder `dhcp.enable` und `acceptRA`), systemd-networkd richtet sie ein – siehe [Module](#module) (`host-network.nix`, `networkd.nix`). `networking.useDHCP` aus der erzeugten `hardware-configuration.nix` entfernen oder beim `mkDefault` lassen; networkd schaltet es ab.
- In `flake.nix` unter `nixosConfigurations` eintragen: die Profile des Hosts mit ihren Namen aus `lib/hosts.nix` (`pulled`, `publicVm`, `services`, `homeNuc`, `docsSite`, aus den Dateien `profiles/pulled.nix`, `public-vm.nix`, … – `common` kommt immer dazu) und die Module, die nur er hat. `mkHost` hängt `hosts/<host>/configuration.nix` selbst an. Ein Profil, das der Host nicht importiert, bekommt einen Kommentar mit Begründung („importiert Profil X nicht, weil …“). Ein anderes nixpkgs liest ein Modul als `inputs.<pin>.legacyPackages.${system}`, nie als eigenes Argument und nie als Eintrag in `specialArgs`, auch nicht in dem eines Containers (`checks.no-pin-args`).

### 3. Überall eintragen, wo Hosts aufgezählt sind

| Datei | Eintrag |
| --- | --- |
| `flake.nix` | `nixosConfigurations.<host>` (Profile und eigene Module) |
| `inventory.json` | `hosts.<host>` mit `"managed": true` – Art, Site, Owner, Entsperren (siehe [Inventar](#inventar)) |
| `lib/host-roles.json` | nicht von Hand: `just host-roles` erzeugt sie aus den Konfigurationen, `checks.host-roles` schlägt fehl, solange sie veraltet ist. Daraus lesen das `justfile` (`hosts` für Pull-, `push_hosts` für Push-Hosts, `maintenance_hosts` für Hosts mit `services.maintenanceMode.enable`), `terraform/netbird` (ein Setup-Key pro Host, Exit-Nodes, Namen nur im Mesh) und `terraform/github` (ein Deploy-Key pro Host). Ein Push-Host braucht außerdem ein Ziel mit Zeitfenster in `hosts/ursalia/push-deploy.nix` (`checks.push-targets`). Die NetBird-Gruppe ist `servers`; ein Host, der nicht dazugehört, setzt `services.netbirdMesh.setupKeyGroup` in seiner Konfiguration. Einen Deploy-Key bekommt ein Host, dessen Konfiguration das sops-Secret `github_deploy_key` liest (Profil `pulled` über `modules/deploy.nix`); Schreibrecht nur mit `services.gitDeploy.prebuild.enable` (pusht `flake.lock`), sonst nur lesend. |
| `terraform/desec-tokens`, `terraform/desec-remote` | nicht von Hand: einen deSEC-Token bekommt jeder Host mit Namen in `acme-names.json` (`just desec-names`). Er wird auf `lab.publicAddress` gepinnt (`just public-addresses`); ungepinnt nur, wenn die Leitung seiner Site in `inventory.json` keine statische Adresse hat (ursalia, zorlock: `home`). Ein Host ohne beides lässt `just desec-plan` fehlschlagen. |

### 4. sops-Empfänger

Jeder Host hat einen post-quanten-sicheren age-Schlüssel (`modules/sops-age-pq.nix`, admin/nixlab#857, #950), und nur den: sops-nix liest keine SSH-Schlüssel (`sops.age.sshKeyPaths = [ ]`), ssh-to-age wird nicht benutzt. Der Schlüssel muss vor der Installation feststehen, weil `sops-install-secrets` ihn beim ersten Aktivieren braucht. Deshalb entsteht er auf der Workstation neben dem SSH-Host-Key, im selben Temp-Verzeichnis `$d`, und geht mit `--extra-files` an nixos-anywhere:

```bash
age-keygen -pq -o "$d/key.txt" 2>/dev/null && age-keygen -y "$d/key.txt"
```

Die Ausgabe ist der Empfänger für `&<host>-pq`. Dann:

```bash
install -d -m 700 "$d/root/var/lib/sops-nix" && install -m 600 "$d/key.txt" "$d/root/var/lib/sops-nix/"
```

Der SSH-Host-Key (neben dem Schlüssel in `$d/root/etc/ssh/`) bleibt die Identität des Hosts und kommt in `inventory.json` (`sshHostKeys`, oder später per `just inventory-collect`); aus ihm wird kein age-Schlüssel abgeleitet. Nach der Installation `rm -rf "$d"`.

In `.sops.yaml` den Empfänger als Anker `&<host>-pq` unter `keys` eintragen und eine `creation_rule` für `hosts/<host>/(secrets|netbird|desec|github)\.yaml$` mit `*<host>-pq` und `*admin-pq` als Empfängern anlegen. `checks.inventory-sops` verlangt `&<host>-pq` für jeden installierten Host (einer mit `sshHostKeys` im Inventar) und lässt in `.sops.yaml` und in jeder sops-Datei nur `age1pq1`-Empfänger zu; `checks.sops-recipients` schlägt fehl, bis jede Datei, die der Host liest, seinen Schlüssel hat. Den Schlüssel überall mitsichern, wo der SSH-Host-Key gesichert wird (`config.services.sopsAgePq.keyFile`); ein Host ohne Sicherung des Schlüssels bekommt nach einer Neuinstallation einen neuen, und seine Dateien werden mit `admin-pq` neu verschlüsselt (`sops updatekeys`).

Ein Host mit dem Profil `pulled` liest außerdem den gemeinsamen Schlüssel des Lab-Caches `secrets/nix-cache.yaml` (`modules/nix-cache-lab.nix`): `*<host>-pq` in die Regel `secrets/nix-cache\.yaml$` eintragen und `sops updatekeys secrets/nix-cache.yaml` ausführen (braucht `admin-pq` oder `workstation-pq`). `checks.sops-recipients` schlägt fehl, solange ein Host eine Datei nicht entschlüsseln kann, die seine Konfiguration liest (`sops.secrets.*.sopsFile`): Er nennt Host, Datei und Regel.

### 5. Schlüssel und Tokens erzeugen

| Rezept | Ergebnis | Hinweis |
| --- | --- | --- |
| `just netbird-key <host>` | `hosts/<host>/netbird.yaml` | Einmal-Setup-Key, **24 h gültig** – direkt danach deployen; vorher `just host-roles`, sonst kennt Tofu den Host nicht |
| `just desec-key <host>` | `hosts/<host>/desec.yaml` | nur für Hosts mit eigenen Zertifikaten |
| `just github-key <host>` | `hosts/<host>/github.yaml` + `github-deploy.pub` | nur für Pull-Hosts; vorher `just host-roles`, sonst kennt Tofu den Host nicht |

Rezepte, die sops brauchen, nehmen den Workstation-Key (`workstation-pq`) aus 1Password (auf gusto von home-manager eingerichtet, siehe [just-Rezepte](#just-rezepte)).

### 6. Deployen und prüfen

- Erster Deploy innerhalb von 24 h nach `netbird-key`. Der Host registriert sich beim Start selbst im Mesh; Tofu findet ihn über `data "netbird_peer"` am Namen.
- `just host-roles` und `just topology` ausführen und das Ergebnis committen – sonst schlägt `nix flake check` fehl.
- `just inventory-collect` (Host-Key, Interfaces), `network`/`ipv4` von Hand ergänzen, dann `just inventory-test`; auf gusto `just mac-switch` (dessen known_hosts kommt aus dem Inventar) – ein neuer verwalteter Host bekommt dort auch automatisch seinen SSH-Block, dazu `hosts/gusto/ssh/<host>.homelab.example.pub`.
- App-Secrets erst eintragen, wenn der Host läuft: [Secrets eintragen](#secrets-eintragen).
- Doku nachziehen: [Hosts & Rollen](#hosts--rollen), [Services](#services).

Weiter mit: [Für aarch64-linux bauen](#für-aarch64-linux-bauen).

## Für aarch64-linux bauen

Das Lab hat keinen ARM-Server. Builds für `aarch64-linux` – ein Paket für ein ARM-Board, `nixpkgs-review` auf aarch64, ein Image – laufen in einer NixOS-VM auf **zorlock**: dem Linux-Builder von nix-darwin (`nix.linux-builder`) in der VZ-Variante `darwin.linux-builder-vz`: nativ aarch64 auf Apples Virtualization.framework, 6 Kerne, 8 GiB RAM (admin/nixlab#793). Am 2026-12-02 statt neuer Hardware gewählt: Ein Raspberry Pi oder ein RK3588-Board ist um eine Größenordnung langsamer als der M6.

### Bauen

Von gusto aus, in einem echten Terminal (SSH zu zorlock mit dem YubiKey):

```bash
nix build --eval-store auto --store ssh-ng://zorlock <installable>
```

zum Beispiel `nixpkgs#legacyPackages.aarch64-linux.hello`. Die Flake wird auf gusto ausgewertet, gebaut wird auf zorlock: Dessen nix-daemon reicht jede `aarch64-linux`-Ableitung an die VM weiter. Das klappt als normaler, nicht vertrauenswürdiger Client – an `trusted-users` ändert sich nichts. Das Ergebnis bleibt in zorlocks Store; `nix copy --from ssh-ng://zorlock <pfad>` holt es, wenn es auf gusto gebraucht wird.

Große `nixpkgs-review`-Läufe gehören weiter auf gusto, nicht auf zorlock: Ihre Ergebnisse würden die Platte füllen, die Ollama und paperless-gpt brauchen.

### Die VM läuft nur, solange sie gebraucht wird

Ollama braucht den Großteil von zorlocks 32 GB und wirft Modelle raus, wenn freier RAM knapp wird. Deshalb läuft die VM nicht dauerhaft – der VZ-Builder aus nixpkgs erledigt das selbst, ohne Lab-Modul:

- **Start:** `vzvm`, der kleine launchd-Dienst, der die VM betreibt, lauscht auf `127.0.0.1:31022`, wohin sich der nix-daemon für `linux-builder` verbindet. Die erste Verbindung bootet den Gast und wird gehalten, bis sein sshd antwortet, etwa 12 Sekunden.
- **Stopp:** Nach 15 Minuten ohne Verbindung schaltet `vzvm` den Gast ab (`virtualisation.vz.idleTimeout`; Voreinstellung von nixpkgs: 10 Minuten). Der nächste Build bootet ihn wieder.
- **Disk:** ephemeral – geleert, wenn der launchd-Job startet (Switch, Neustart, `just builder-down`), nicht zwischen zwei Starts bei Bedarf; dazwischen hält die Garbage Collection im Gast sie im Rahmen.

`vzvm` schreibt ins Systemprotokoll von macOS (Subsystem `systems.applicative.vzvm`: `incoming connection; booting guest`, `no connections for 900s; stopping guest`). Das Gastsystem ist das, das cache.nixos.org gebaut hat; Kerne, RAM, Plattengröße und Leerlaufzeit liest nur der Host. Rosetta bleibt an (Voreinstellung): Abschalten würde den Gast ändern, und ohne Rosetta auf zorlock startet die VM nicht.

Bis 2026-12 war das QEMU plus ein eigener Proxy mit Socket-Aktivierung (`modules/darwin/linux-builder-on-demand.nix`); dieselbe Idee als Option für nix-darwin (nix-darwin/nix-darwin#1922) wurde zugunsten des VZ-Builders geschlossen.

| Rezept | Was es tut |
| --- | --- |
| `just builder-status` | Ob `vzvm` läuft, seine PID und seine letzten Ereignisse (Gast bootet oder stoppt) |
| `just builder-up` | VM vor einer Reihe von Builds booten (zählt als Aktivität) |
| `just builder-down` | VM sofort stoppen statt nach 15 Minuten (leert die Disk) |

Die Rezepte sind optional; ein Build startet die VM von selbst.

### Fallen

**Nie mit `--rebuild` oder `--check` testen.** Nix baut im Check-Modus auf der Maschine, die den Build ausführt, und fragt nie einen Remote-Builder – zorlock antwortet dann:

```text
error: Cannot build '…-hello-2.12.3.drv'.
       Reason: platform mismatch
       Required system: 'aarch64-linux'
       Current system: 'aarch64-darwin'
```

Ohne `--rebuild` käme `hello` nur aus dem Cache und würde die VM auch nicht prüfen. Zum Testen etwas bauen, das kein Cache hat:

```bash
nix build --eval-store auto --store ssh-ng://zorlock --print-out-paths --impure --expr 'derivation { name = "builder-test-${toString builtins.currentTime}"; system = "aarch64-linux"; builder = "/bin/sh"; args = [ "-c" "echo ok > $out" ]; }'
```

**Die Warnung `ignoring the client-specified setting 'store'`** kommt von zorlocks Daemon, der gustos Client-Einstellungen zurückmeldet, und ist harmlos. Dasselbe gilt für `builders`: Die Einstellung ist gesperrt, gustos leeres `builders =` kommt also nicht bei zorlock an.

**`--builders` von gusto aus hilft auch nicht** – für einen nicht vertrauenswürdigen Client ebenfalls gesperrt. Die VM wird genutzt, weil zorlocks eigene `/etc/nix/machines` sie aufführt.

Weiter mit: [NixOS & OpenTofu](#nixos--opentofu).

## NixOS & OpenTofu

Ja, beides ist verdrahtet – über das Repo als gemeinsame Schnittstelle. OpenTofu verwaltet das, was außerhalb der Maschinen per API existiert (NetBird-Account, deSEC-Tokens, Pocket-ID-Gruppen); NixOS verwaltet die Maschinen. Die beiden reden nie direkt miteinander: Tofu läuft nur auf dem MacBook über `just`, Nix wertet nie Tofu-State aus.

<figure class="nx-diagram">
<svg viewBox="0 0 680 452" role="img" aria-label="Tofu und NixOS teilen sich nur Dateien im Repo: OpenTofu spricht mit den APIs, seine Ergebnisse landen als Dateien im Repo, und der Nix-Flake liest diese Dateien" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-ts{font-size:12px}.nx-tx{font-size:11px}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-coral rect{fill:#faece7;stroke:#993c1d}.nx-coral .nx-t{fill:#4a1b0c}.nx-coral .nx-s{fill:#993c1d}.nx-blue rect{fill:#e6f1fb;stroke:#185fa5}.nx-blue .nx-t{fill:#042c53}.nx-blue .nx-s{fill:#185fa5}</style>
<text class="nx-t" x="16" y="24">Tofu und NixOS teilen sich nur Dateien im Repo</text>
<text class="nx-s" x="16" y="42">Pfeile zeigen, wohin Daten fließen</text>
<text class="nx-s" x="76" y="78" text-anchor="middle">API (per Netz)</text>
<text class="nx-s" x="224" y="78" text-anchor="middle">OpenTofu auf dem MacBook</text>
<text class="nx-s" x="387" y="78" text-anchor="middle">Repo-Dateien</text>
<text class="nx-s" x="571" y="78" text-anchor="middle">Nix-Flake</text>
<path class="nx-line" d="M152 114.0 H136"/><path class="nx-line" d="M142 110.0 L136 114.0 L142 118.0"/><path class="nx-line" d="M146 110.0 L152 114.0 L146 118.0"/>
<path class="nx-line" d="M152 174.0 H136"/><path class="nx-line" d="M142 170.0 L136 174.0 L142 178.0"/><path class="nx-line" d="M146 170.0 L152 174.0 L146 178.0"/>
<path class="nx-line" d="M152 234.0 H136"/><path class="nx-line" d="M142 230.0 L136 234.0 L142 238.0"/><path class="nx-line" d="M146 230.0 L152 234.0 L146 238.0"/>
<path class="nx-line" d="M296 114.0 H312"/><path class="nx-line" d="M306 110.0 L312 114.0 L306 118.0"/>
<path class="nx-line" d="M312 174.0 H296"/><path class="nx-line" d="M302 170.0 L296 174.0 L302 178.0"/>
<path class="nx-line" d="M296 234.0 H312"/><path class="nx-line" d="M306 230.0 L312 234.0 L306 238.0"/>
<path class="nx-line" d="M462 114.0 H478"/><path class="nx-line" d="M472 110.0 L478 114.0 L472 118.0"/>
<path class="nx-line" d="M462 174.0 H478"/><path class="nx-line" d="M472 170.0 L478 174.0 L472 178.0"/>
<path class="nx-line" d="M462 234.0 H478"/><path class="nx-line" d="M472 230.0 L478 234.0 L472 238.0"/>
<path class="nx-line" d="M462 294.0 H478"/><path class="nx-line" d="M472 290.0 L478 294.0 L472 298.0"/>
<path class="nx-line" d="M296 186 H304 V294.0 H312"/><path class="nx-line" d="M306 290.0 L312 294.0 L306 298.0"/>
<a data-target="nixos-to-tofu" tabindex="0" role="link" class="nx-coral"><rect x="16" y="90" width="120" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="76" y="112" text-anchor="middle">NetBird API</text><text class="nx-s" x="76" y="129" text-anchor="middle">mesh.homelab.example</text></a>
<a data-target="nixos-to-tofu" tabindex="0" role="link" class="nx-coral"><rect x="16" y="150" width="120" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="76" y="172" text-anchor="middle">Pocket ID API</text><text class="nx-s" x="76" y="189" text-anchor="middle">auth.homelab.example</text></a>
<a data-target="desec-token" tabindex="0" role="link" class="nx-gray"><rect x="16" y="210" width="120" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="76" y="232" text-anchor="middle">deSEC API</text><text class="nx-s" x="76" y="249" text-anchor="middle">Token-Verwaltung</text></a>
<a data-target="netbird-setup-key" tabindex="0" role="link" class="nx-gray"><rect x="152" y="90" width="144" height="108" rx="8" stroke-width="1"/><text class="nx-t" x="224" y="142" text-anchor="middle">netbird</text><text class="nx-s" x="224" y="159" text-anchor="middle">terraform/netbird</text></a>
<a data-target="desec-token" tabindex="0" role="link" class="nx-gray"><rect x="152" y="210" width="144" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="224" y="232" text-anchor="middle">desec-tokens</text><text class="nx-s" x="224" y="249" text-anchor="middle">terraform/desec-tokens</text></a>
<a data-target="netbird-setup-key" tabindex="0" role="link" class="nx-gray"><rect x="312" y="90" width="150" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="387" y="112" text-anchor="middle">netbird.yaml</text><text class="nx-s" x="387" y="129" text-anchor="middle">hosts/host/, sops</text></a>
<a data-target="proxy-services" tabindex="0" role="link" class="nx-blue"><rect x="312" y="150" width="150" height="48" rx="8" stroke-width="1"/><text class="nx-t nx-ts" x="387" y="172" text-anchor="middle">proxy-services.json</text><text class="nx-s" x="387" y="189" text-anchor="middle">hosts/grammi/, Klartext</text></a>
<a data-target="desec-token" tabindex="0" role="link" class="nx-gray"><rect x="312" y="210" width="150" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="387" y="232" text-anchor="middle">desec.yaml</text><text class="nx-s" x="387" y="249" text-anchor="middle">hosts/host/, sops</text></a>
<a data-target="peers" tabindex="0" role="link" class="nx-gray"><rect x="312" y="270" width="150" height="48" rx="8" stroke-width="1"/><text class="nx-t nx-ts" x="387" y="292" text-anchor="middle">expected-peers.json</text><text class="nx-s" x="387" y="309" text-anchor="middle">terraform/netbird/</text></a>
<a data-target="netbird-setup-key" tabindex="0" role="link" class="nx-gray"><rect x="478" y="90" width="186" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="571" y="112" text-anchor="middle">netbird.nix</text><text class="nx-s" x="571" y="129" text-anchor="middle">modules/, Setup-Key</text></a>
<a data-target="proxy-services" tabindex="0" role="link" class="nx-gray"><rect x="478" y="150" width="186" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="571" y="172" text-anchor="middle">topology.nix</text><text class="nx-s" x="571" y="189" text-anchor="middle">Grafana-Topologie</text></a>
<a data-target="desec-token" tabindex="0" role="link" class="nx-gray"><rect x="478" y="210" width="186" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="571" y="232" text-anchor="middle">acme.nix</text><text class="nx-s" x="571" y="249" text-anchor="middle">modules/, DNS-01-Token</text></a>
<a data-target="peers" tabindex="0" role="link" class="nx-gray"><rect x="478" y="270" width="186" height="48" rx="8" stroke-width="1"/><text class="nx-t nx-tx" x="571" y="292" text-anchor="middle">netbird-expected-peers.nix</text><text class="nx-s" x="571" y="309" text-anchor="middle">hosts/grammi/, Metrik</text></a>
<text class="nx-s" x="16" y="346">tofu apply legt Account, Policies und Tokens an und bekommt Setup-Keys und Tokens zurück;</text>
<text class="nx-s" x="16" y="363">just netbird-key und desec-key verschlüsseln sie per sops für den Ziel-Host ins Repo.</text>
<a data-target="proxy-services" tabindex="0" role="link" class="nx-blue"><rect x="16" y="382" width="316" height="52" rx="8" stroke-width="1"/><text class="nx-t nx-ts" x="174" y="406" text-anchor="middle">Beide Seiten lesen proxy-services.json</text><text class="nx-s" x="174" y="423" text-anchor="middle">von Hand gepflegt, Klartext im Repo</text></a>
<a data-target="nixos-to-tofu" tabindex="0" role="link" class="nx-coral"><rect x="348" y="382" width="316" height="52" rx="8" stroke-width="1"/><text class="nx-t nx-ts" x="506" y="406" text-anchor="middle">Läuft selbst auf NixOS (grammi, zummi)</text><text class="nx-s" x="506" y="423" text-anchor="middle">Gegenrichtung: ohne diese Hosts kein tofu apply</text></a>
</svg>
</figure>

Tofu schreibt nie direkt auf einen Host: jedes Ergebnis landet als Datei im Repo und erreicht den Host erst mit dem nächsten Deploy.

### Die Berührungspunkte

#### NetBird-Setup-Key

| Richtung | Datei | Erzeugt von | Gelesen von | Inhalt |
| --- | --- | --- | --- | --- |
| Tofu → NixOS | `hosts/<host>/netbird.yaml` | `just netbird-key <host>` (`tofu output setup_keys` → `sops encrypt`) | `modules/netbird.nix` (`sopsFile`) | Einmal-Setup-Key, 24 h gültig |

Der Ablauf für einen neuen Host: Tofu legt den Setup-Key an, `just netbird-key` schreibt ihn verschlüsselt für genau diesen Host (age-Key aus seinem SSH-Host-Key) nach `hosts/<host>/netbird.yaml`, Commit, Deploy innerhalb von 24 h. Der Host registriert sich beim Start selbst; Peers selbst verwaltet Tofu nicht, es findet sie per `data "netbird_peer"` über den Namen.

#### deSEC-Token

| Richtung | Datei | Erzeugt von | Gelesen von | Inhalt |
| --- | --- | --- | --- | --- |
| Tofu → NixOS | `hosts/<host>/desec.yaml` | `just desec-key <host>` (`tofu output acme_tokens` → `sops encrypt`) | `modules/acme.nix` (`sopsFile`) | deSEC-Token nur für die `_acme-challenge`-TXT-Records der eigenen Namen, VMs auf ihre IP gepinnt |

#### Soll- und Admin-Peers

| Richtung | Datei | Erzeugt von | Gelesen von | Inhalt |
| --- | --- | --- | --- | --- |
| Tofu → NixOS | `terraform/netbird/expected-peers.json` | `just netbird-apply` (`tofu output expected_peers`, aus den Policies in `expected-peers.tf` berechnet) | `hosts/grammi/netbird-expected-peers.nix` (`builtins.readFile`) | Soll-Anzahl NetBird-Peers je Host als Metrik `netbird_expected_peers`, im NetBird-Dashboard neben der echten Network Map (z. B. aldrin 6, grammi 8) |
| Tofu → NixOS | `terraform/netbird/admin-peers.json` | `just netbird-apply` (`tofu output admin_peers`, aus der Gruppe `admin-workstations`, `admin-peers.tf`) | `profiles/docs-site.nix` (`builtins.readFile`, Option `services.docsSite.allow`) | Mesh-Adressen der Admin-Geräte (v4 und v6 je Gerät) – wer die private Doku lesen darf |

#### proxy-services.json

| Richtung | Datei | Erzeugt von | Gelesen von | Inhalt |
| --- | --- | --- | --- | --- |
| gemeinsam | `hosts/grammi/proxy-services.json` | von Hand | `terraform/netbird/reverse-proxy.tf` (`jsondecode(file(...))`) und `topology.nix` | Name → App, Port, Gruppen der Reverse-Proxy-Dienste |

#### GitHub-Deploy-Key

| Richtung | Datei | Erzeugt von | Gelesen von | Inhalt |
| --- | --- | --- | --- | --- |
| Repo → beide | `hosts/<host>/github.yaml` + `github-deploy.pub` | `just github-key <host>` (`ssh-keygen` → `sops encrypt`) | privat: `modules/deploy.nix` (`sopsFile`); öffentlich: `terraform/github` (`file(...)`) | Deploy-Key für `/etc/nixos`; Tofu sieht nur den öffentlichen Teil |

#### NixOS → Tofu

| Richtung | Datei | Erzeugt von | Gelesen von | Inhalt |
| --- | --- | --- | --- | --- |
| NixOS → Tofu | NetBird-Server auf grammi | `hosts/grammi/netbird.nix` | Provider über `https://mesh.homelab.example` | Die API, gegen die Tofu überhaupt erst läuft |
| NixOS → Tofu | Bootstrap-Tokens | `just netbird-setup-owner`, `netbird-proxy-token` (SSH auf grammi, Server-API) | `terraform/netbird/secrets.yaml` bzw. `hosts/grammi/netbird-proxy.yaml` | Owner-PAT, Proxy-Token |
| NixOS → Tofu | Garage-Admin-Token | `hosts/aldrin/secrets.yaml` (`garage_admin_token`), kopiert von `just garage-admin-token` (SSH auf aldrin) | `terraform/secrets.yaml`, `terraform/lib.sh` (`garage_env`) für `terraform/garage` und `just healthlog-offhost` | Volle Admin-API unter `http://aldrin.peer.homelab.example:3903` (nur Admin-Geräte im Mesh, `admin-peers.json`); nach einer Rotation das Recipe erneut ausführen |

### Tofu-State

Jedes Modul hat genau eine State-Datei im Haupt-Checkout (`terraform/<modul>/<name>.tfstate`), auch wenn ein Rezept aus einem Worktree läuft. Sie hält Setup-Keys und Tokens und ist deshalb mit OpenTofus State-Verschlüsselung verschlüsselt (AES-GCM, Schlüssel per PBKDF2) und **committet**. Die Passphrase ist `tf_state_passphrase` in `terraform/secrets.yaml`, per sops für den Workstation- und den Admin-Key verschlüsselt, eine für alle Module. `terraform/lib.sh` baut daraus `TF_ENCRYPTION`, die Passphrase steht nie in einer Datei. Rezepte, deren Tofu-Aufruf den State geändert hat, committen genau diese Datei sofort danach (andere gestagte Änderungen bleiben unberührt); pushen bleibt Handarbeit. Ein Klartext-State wird nie committet – `tf_init` und der Commit verweigern ihn.

**Wiederherstellen** nach verlorener Workstation: Repo klonen, sops-Key einrichten (siehe [Rezepte](#just-rezepte)), fertig – die Rezepte lesen den State aus dem Checkout. Ohne Workstation-Key entschlüsselt der Admin-Recovery-Key `terraform/secrets.yaml`. `just netbird-import` braucht es nur noch, wenn auch git den State nicht hat. Seit 2026-10-24; davor war der State gitignored und lag nur auf der Workstation (am 2026-10-22 nur noch im Time-Machine-Backup des alten MacBooks).

### Was bewusst nicht verdrahtet ist

- **Nur teilweise eine gemeinsame Host-Liste.** Die Quelle sind `nixosConfigurations`/`darwinConfigurations` in `flake.nix`. `just host-roles` schreibt, was andere Werkzeuge brauchen, nach `lib/host-roles.json` (Deploy-Art, NetBird-Setup-Key-Gruppe, GitHub-Deploy-Key nur lesend oder mit Schreibrecht, Exit-Node, Namen nur im Mesh, Wartungsmodus); das `justfile` (`hosts`, `push_hosts`, `maintenance_hosts`), `terraform/netbird` (Setup-Keys, Exit-Nodes, Mesh-DNS-Zonen) und `terraform/github` lesen es dort; `checks.host-roles` schlägt fehl, solange die Datei veraltet ist. Die deSEC-Tokens (`terraform/desec-tokens`, `terraform/desec-remote`) folgen aus `acme-names.json`, `lib/public-addresses.json` und den Leitungen in `inventory.json` (Modul `terraform/modules/lab-facts`). Weiter von Hand gepflegt: die Regeln pro Host in `.sops.yaml` (`checks.sops-recipients` prüft sie) und die Push-Ziele in `hosts/ursalia/push-deploy.nix`, jedes mit eigenem Zeitfenster (`checks.push-targets` schlägt fehl, solange ein Push-Host fehlt).
- **Kein terranix / kein Tofu im Nix-Build.** Tofu läuft nur auf der Workstation; der State liegt verschlüsselt im Repo ([Tofu-State](#tofu-state)), und Nix wertet ihn nie aus.
- **Kein Provisioning der Maschinen.** Die VMs werden beim Anbieter von Hand angelegt, ursalia/cuckoosegg nach `docs/install-*.md`.
- **Öffentliches DNS** liegt in DNSControl (`dns/dnsconfig.js`), nicht in Tofu.

Die Grenze ist also: Was Nix aus dem Repo heraus deterministisch bauen kann, macht Nix. Was nur einmal per API erzeugt wird und ein Geheimnis zurückgibt, macht Tofu – und übergibt es verschlüsselt als Datei.

Weiter mit: [macOS-Hosts](#macos-hosts).

## macOS-Hosts

Zwei Maschinen in diesem Repo laufen mit macOS und nix-darwin statt NixOS: **zorlock**, der Mac mini mit Ollama, und **gusto**, das MacBook, die Admin-Workstation. Beide sind `darwinConfigurations` im selben Flake und nutzen dasselbe für macOS getestete nixpkgs (`nixpkgs-darwin`). Ansonsten sind sie Gegensätze – der eine ein Server, an dem niemand sitzt, der andere ein Laptop, der nur von einem Menschen benutzt wird – und manches ist deshalb bewusst unterschiedlich gelöst. Diese Seite erklärt, was beide teilen, wo sie sich unterscheiden und warum.

| | zorlock | gusto |
| --- | --- | --- |
| Rolle | LLM-Server (Ollama für paperless-gpt), aarch64-linux-Builder des Labs ([How-to](#für-aarch64-linux-bauen)) | Admin-Workstation: Deploys, Secrets, Tofu, Doku |
| Konfiguration | `hosts/zorlock/` | `hosts/gusto/` (System) + `home.nix`, `ssh.nix` (home-manager) |
| Gebaut und geschaltet | auf zorlock, aus `/etc/nixos` (`just mac-switch zorlock`) | auf gusto, aus der Arbeitskopie (`just mac-switch`) |
| Homebrew | aus | an – die Apps sind Casks |
| Softwareliste | in `configuration.nix` | `hosts/gusto/apps.json` – `apps`, `apps-rm` |
| home-manager | nein | ja, für admins Dotfiles |
| NetBird-Client | nix-darwin `services.netbird`, Client aus `nixpkgs-netbird` | Homebrew-Cask `netbird-ui` aus NetBirds Tap |
| NetBird-Anmeldung | Setup-Key aus sops, unbeaufsichtigt | SSO (Pocket ID) in der App |
| SSH hinein | ja, als admin, nur Schlüssel | nur der Forced-Command-Schlüssel des Agenten (`agent-gate`), sonst nichts |
| sops-Secrets | ja (Deploy-Key, deSEC-Token, NetBird-Key, WLAN) | nur der Leseschlüssel des Lab-Caches |
| Monitoring, Logs | vmagent, Vector → grammi | keins – nicht in der Topologie |
| Verfügbarkeit | immer an (`criticality: service`) | zeitweise (`kind: laptop`) |

Fast keins der `modules/*.nix` gilt für die Macs – diese Module sind für NixOS geschrieben (systemd, networkd, nginx); Ausnahmen sind `hotfixes.nix` (beide, über `profiles/darwin.nix`) und `dns01-names.nix` (zorlock). Was sich übertragen lässt, steht in der `configuration.nix` des jeweiligen Hosts in nix-darwin-Form. Gemeinsam haben beide `modules/darwin/apps-lab.nix`: die Homebrew-Richtlinie und die Apps-Datei aus unserem eigenen öffentlichen Flake [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) (Input `darwin-apps`, per Tag gepinnt).

### Homebrew: eine Richtlinie für beide Macs

Manche macOS-Software gibt es nur als Homebrew-Cask, oder sie soll vom Hersteller signiert kommen: 1Password, Vivaldi, Arq, Ghostty, die NetBird-App. Die Homebrew-Richtlinie aus [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) (`darwinApps.homebrew`, in `modules/darwin/apps-lab.nix` für jede `darwinConfiguration` eingeschaltet) legt sie fest (entschieden am 2026-10-21). Sie greift nur, wo ein Host `homebrew.enable = true` setzt – heute gusto; auf zorlock ändert das Modul nichts, seine System-Closure ist mit und ohne es identisch.

**Homebrew und seine Taps sind in `flake.lock` festgeschrieben.** Homebrew selbst wird nicht mit dem `curl | bash`-Skript installiert, sondern über den Input `nix-homebrew`. `homebrew-core`, `homebrew-cask` und jeder Drittanbieter-Tap sind Flake-Inputs (`flake = false`), dazu `mutableTaps = false`. Es gibt keinen Git-Checkout, den `brew update` verschieben könnte: Welche Version eines Casks ein Switch installiert, hängt allein an `flake.lock` – dieselbe Logik wie bei nixpkgs. Ein Host fügt einen Tap mit einer Zeile hinzu,

```nix
nix-homebrew.taps."netbirdio/homebrew-tap" = inputs.netbirdio-tap;
```

und `homebrew.taps` (die Liste, die nix-darwin in den Brewfile schreibt) ergibt sich daraus automatisch.

**Homebrews eigene Version kommt aus dem Pin von nix-homebrew.** nix-homebrew pinnt Homebrew selbst (7.0.11, Stand 2026-11-25), und das Lab nutzt diesen Pin: Ihn zu verschieben heißt, den Input `nix-homebrew` zu aktualisieren. Kurze Zeit hat dieses Repo Homebrew per eigenem Tag gepinnt, weil der Pin von nix-homebrew (7.0.4) hinter den Casks zurückblieb: Seit [Homebrew/brew#24369](https://github.com/Homebrew/brew/pull/24369) (2026-10-27) schreibt homebrew-cask `zap :not_required`, das erst Homebrew 7.0.11 versteht ([Homebrew/brew#24315](https://github.com/Homebrew/brew/pull/24315)) – mit 7.0.4 brach `brew bundle` bei `android-platform-tools` ab. Dieses Override ist weg, seit nix-homebrew selbst 7.0.11 pinnt (admin/nixlab#8). Braucht ein Cask wieder ein neueres Homebrew, ist der Rückweg ein Input auf einem Release-Tag plus `nix-homebrew.inputs.brew-src.follows`.

**Ein Switch tut, was in der Konfig steht – und sonst nichts.**

- `onActivation.autoUpdate = false`: kein `brew update` beim Switch.
- `onActivation.upgrade = false`: auch kein `brew upgrade` beim Switch; ein installierter Cask bleibt auf seiner Version, bis er gezielt aktualisiert wird.
- `onActivation.cleanup = "zap"`: Was installiert, aber nicht deklariert ist, wird entfernt, Casks samt ihren App-Daten (`brew uninstall --zap`). Einen Cask aus der Konfiguration (`apps.json`) zu löschen, deinstalliert die App also wirklich mit ihren Einstellungen. Das gilt auch für Mac-App-Store-Apps (früher ließ Homebrew sie in Ruhe). `just mac-diff` zeigt das, bevor es passiert, und `just mac-switch` hält davor an: Würde der Switch etwas entfernen, zeigt er die Liste und fragt `[y/N]`, ohne Terminal bricht er ab. `MAC_SWITCH_ALLOW_REMOVALS=1 just mac-switch` geht ohne Frage weiter. Meist ist die Lösung aber, das Fehlende in `apps.json` einzutragen (entschieden am 2026-10-23, nachdem ein Switch drei von Hand installierte App-Store-Apps entfernt hätte).
- Ein Downgrade hält `just mac-switch` genauso an: Meldet `nvd` ein Paket mit älterer Version (`[D.]`, etwa ein Switch aus einem Branch ohne einen neueren Pin wie eine Beta), zeigt er die Liste und fragt `[y/N]`, ohne Terminal bricht er ab. `MAC_SWITCH_ALLOW_DOWNGRADES=1 just mac-switch` geht ohne Frage weiter (darwin-rebuild-guard 0.2.0, seit 2026-12-05, nachdem zwei Switches aus `main` HyprMac von der Beta auf 0.29.0 zurückgesetzt hatten).
- `global.autoUpdate = false` und `global.brewfile = true`: dasselbe für `brew` von Hand, und `HOMEBREW_BUNDLE_FILE` zeigt auf den erzeugten Brewfile, sodass ein einfaches `brew bundle check` gegen die Konfig vergleicht.

Apps mit eigenem Updater und Mac-App-Store-Apps aktualisieren sich weiter selbst; die Richtlinie betrifft nur, was Homebrew tut.

**Kein `brew shellenv`.** Weder die Shell-Integration von nix-darwin noch die von nix-homebrew wird genutzt – beide würden in jeder neuen Shell `brew shellenv` ausführen und Homebrew *vor* Nix in den `PATH` stellen. Stattdessen kommen `/opt/homebrew/bin` und `sbin` direkt in den System-`PATH`, hinter die Nix-Profile und vor die macOS-eigenen Verzeichnisse:

```text
~/.nix-profile/bin : /etc/profiles/per-user/$USER/bin : /run/current-system/sw/bin : /nix/var/nix/profiles/default/bin : /opt/homebrew/bin : /opt/homebrew/sbin : /usr/local/bin : /usr/bin : …
```

Ein Tool aus Nix gewinnt immer gegen dasselbe Tool aus Homebrew, Homebrew gegen Apples Platzhalter, und beim Öffnen einer Shell läuft kein `brew`.

#### Die mac-*-Rezepte

| Rezept | Was es tut |
| --- | --- |
| `just mac-diff [host]` | Baut die Konfig und zeigt, was ein Switch ändern würde: die Nix-Closure (`nvd diff`), die Casks und Formulae, die **entfernt** würden (`brew bundle cleanup --zap` ohne `--force`), und die, die **installiert** würden. Ändert nichts. |
| `just mac-switch [host]` | Baut, hält an, falls Homebrew etwas entfernen würde (siehe oben), schaltet und endet mit einer kompakten Zusammenfassung: Nix-Pakete neu/entfernt/aktualisiert (nvd) und Homebrew `- entfernt` / `+ neu`. |
| `just mac-upgrade` | Aktualisiert nur die Homebrew-Pins (`nix-homebrew` und jeder Input aus einem Repo `github:<owner>/homebrew-<name>` – `homebrew-core`, `homebrew-cask`, `netbirdio-tap`, `stablyai-orca-tap`, gefunden in `flake.lock`), schaltet, führt `brew upgrade` aus und zeigt `alt -> neu` je aktualisiertem Paket, dazu die NetBird-Client-Version auf gusto neben dem Pin des Mesh. Ergebnis ist eine Änderung an `flake.lock`, die committet wird. |

Standard-Host ist `gusto`, gebaut aus der Arbeitskopie (auch mit nicht committeten Änderungen – nix sieht aber nur Dateien, die git kennt, neue also erst `git add`). `zorlock` wird per SSH erreicht: `git pull` in `/etc/nixos`, dann dasselbe Skript mit sudo. `deploy-zorlock` und `check-zorlock` sind jetzt Kurzformen von `mac-switch zorlock` und `mac-diff zorlock`. Die eigentliche Arbeit macht `darwin-rebuild-guard` aus [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) auf dem Mac (`nix run .#darwin-rebuild-guard`).

`mac-upgrade` gibt es nur für gusto: Es ändert `flake.lock`, und das wird auf der Workstation committet; zorlock hat kein Homebrew.

#### Software als Daten: apps.json

Was ein Mac installiert – Casks, Homebrew-Formeln, Mac-App-Store-Apps und nixpkgs-Pakete – steht nicht in seiner `configuration.nix`, sondern in `hosts/<host>/apps.json` (entschieden 2026-10-22; heute gusto, zorlock nutzt es nicht). Das Apps-Modul aus [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) (`darwinApps.file`) macht daraus `homebrew.casks`, `homebrew.brews`, `homebrew.masApps`, `environment.systemPackages`, die `home.packages` des Benutzers und `fonts.packages`. Jeder Eintrag heißt so wie in seiner Quelle und trägt eine `note` (warum er da ist) und das Datum `added`; nixpkgs-Einträge zusätzlich einen `scope` (`system`, `user`, `font`). Taps bleiben Nix, in der Konfiguration des Hosts – sie sind Flake-Inputs; `apps` kann einen anlegen (unten).

Die Datei ist mit Absicht Daten: Ein Werkzeug kann Einträge hinzufügen und entfernen, ohne Nix zu parsen, und die Konfiguration prüft sie bei jeder Auswertung – unbekannte Quellen oder Felder, ein nixpkgs-Attribut, das es nicht gibt, ein Eintrag aus einem Tap, den der Host nicht pinnt – und listet alle Probleme auf einmal (`checks.darwin-apps`). Sein `apps.schema.json` (von `apps.json` per URL eingebunden) liefert im Editor Vervollständigung und Hover-Hilfe.

`apps` ist dieses Werkzeug (Paket `darwin-apps` aus [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps), seine Einstellungen für dieses Repo in `.darwin-apps.json`): eine Runde aus Suchen, Hinzufügen und Entfernen, dann ein Switch und ein Commit. Es sucht online in nixpkgs, Homebrew und dem Mac App Store, fasst Treffer derselben Software zusammen und markiert die empfohlene Quelle – für eine GUI-App Cask vor App Store vor nixpkgs (signiert, in `/Applications`, aktualisiert sich selbst), für ein Kommandozeilenwerkzeug nixpkgs vor einer Formel. Die Auswahl wird dann gegen den **Pin** geprüft, denn ein Switch installiert, was in `flake.lock` steht, nicht was die Suche gezeigt hat: Ein nixpkgs-Paket muss in `nixpkgs-darwin` auswertbar sein (verfügbar, nicht unfree), ein Cask oder eine Formel muss im gepinnten Tap liegen. Fehlt ein Cask oder eine Formel, kann das Werkzeug `homebrew-cask` / `homebrew-core` in einem eigenen Commit aktualisieren – harmlos, `upgrade = false` lässt installierte Casks in Ruhe. `nixpkgs-darwin` wird dort nie angefasst: Das ist das ganze System beider Macs. Die gepinnten Drittanbieter-Taps durchsucht es ebenfalls, offline aus ihrem Pin; einen Cask aus einem noch nicht gepinnten Tap findet es über den vollen Namen (`apps stablyai/orca/orca`), und die Auswahl pinnt den Tap – Flake-Input, Zeile in `nix-homebrew.taps`, `nix flake lock`, eigener Commit –, nachdem es gezeigt hat, wer ihn veröffentlicht, und gefragt hat. Diese Frage ist die Vertrauensentscheidung: Jedem gepinnten Tap wird vertraut (entschieden 2026-10-23, mit Orca als erstem solchen Tap). Schritte: [Software auf den Macs](#software-auf-den-macs).

### NetBird auf den beiden Macs

Beide Macs sind Peers im NetBird-Mesh, bekommen ihren Client aber auf zwei verschiedenen Wegen. Das ist Absicht.

#### zorlock: nix-darwin-Modul, Client aus dem Mesh-Pin

`hosts/zorlock/netbird.nix` schaltet nix-darwins `services.netbird` ein. Das Modul startet nur den Daemon – `netbird service run` als launchd-Daemon, als root, Zustand in `/var/lib/netbird` – und überlässt Anmeldung und Einstellungen dem Benutzer. Den Rest erledigt ein zweiter launchd-Job, `netbird-login`, nach demselben Muster wie auf den Linux-Hosts:

- Das **Client-Binary** kommt aus dem Input `nixpkgs-netbird`, dem Pin, den der NetBird-Server auf grammi und alle NixOS-Clients nutzen. Das ganze Mesh zieht gemeinsam mit `nix flake update nixpkgs-netbird` um – Server zuerst, dann die Clients.
- Die **Anmeldung** läuft unbeaufsichtigt: `netbird-login` registriert sich einmal mit einem Einmal-Setup-Key aus `hosts/zorlock/netbird.yaml` (sops, `just netbird-key zorlock`). Danach ist der Key verbraucht, die Identität des Peers liegt in `/var/lib/netbird/config.json`.
- **Rosenpass** schaltet derselbe Job aus (seit 2026-10-24 im ganzen Mesh dauerhaft aus, siehe unten), den lokalen Prometheus-Endpunkt des Clients (`127.0.0.1:9191`, von vmagent abgefragt) ein – das nix-darwin-Modul hat kein `config.d` wie das NixOS-Modul.
- Nach einem Neustart kommt zorlock erst ins Mesh, wenn FileVault entsperrt ist (per SSH aus dem Heim-LAN), weil der Daemon auf dem Datenvolume liegt. Über WLAN klappte das Entsperren im Test vom 2026-11-06 mit „Limit IP Address Tracking“ und „Private Wi-Fi Address“ aus, mit beiden an nicht. Beide wurden zusammen geändert; ob es eine davon allein tut, ist nicht bekannt.
- **macOS-Updates** installiert `just upgrade-macos zorlock` (nie unbeaufsichtigt). `softwareupdate --restart` startet mit einem Authenticated Restart neu: Beim Update 27.2 → 27.2.1 am 2026-11-25 kam zorlock ohne FileVault-Abfrage von selbst wieder ins Mesh, 234 s nach dem Wegfallen. Falls das einmal nicht klappt, bleibt das Entsperren aus dem Heim-LAN; das Rezept startet deshalb nur, wenn zorlocks aktuelle LAN-Adresse von hier antwortet, und nennt den Befehl dafür.
- **Wöchentlicher Neustart:** samstags um 04:30, sobald der Boot zwei Tage alt ist, startet zorlock sich selbst mit `fdesetup authrestart` und dem Kennwort aus `hosts/zorlock/authrestart.yaml` neu (`hosts/zorlock/reboot.nix`, Log `/var/log/planned-reboot.log`). Ohne diese Datei gibt es den Job nicht. Bleibt er doch einmal am FileVault-Bildschirm stehen, entsperrt man ihn wie oben aus dem Heimnetz.

Das braucht ein Server: keine GUI-Sitzung (zorlock soll abgemeldet bleiben, Ollama zählt freien Arbeitsspeicher), von selbst wiederkommen, dieselbe Client-Version wie der Rest des Mesh und Metriken.

#### gusto: die offizielle App als Homebrew-Cask

gusto installiert `netbirdio/homebrew-tap/netbird-ui`, den Cask aus NetBirds eigenem Tap, festgeschrieben als Flake-Input `netbirdio-tap` (entschieden am 2026-10-21). Der Cask ist die signierte Menüleisten-App; er hängt von der Formula `netbird` aus demselben Tap ab (CLI und Daemon), und sein Installer registriert den Daemon als `/Library/LaunchDaemons/netbird.plist`. Das ist dieselbe Software, die auch das offizielle `.pkg`-Installationspaket auf einen Mac bringt, nur über die Konfig installiert und entfernt. Die Formula steht zusätzlich einzeln in der Konfig (`homebrew.brews`), damit `cleanup = "zap"` den Daemon nie als verwaist ansieht und unter der App wegzieht.

- Die **Anmeldung** ist interaktiv: in der App, per SSO über Pocket ID – der Peer gehört dann zum Benutzer des Admins und seinen Gruppen, wie es sich für das Gerät eines Menschen gehört. Es gibt für gusto keinen Setup-Key und keine sops-Datei für NetBird.
- **Rosenpass** wird einmal in den Einstellungen der App gesetzt (Quantum-Resistance); der Daemon behält das in seiner eigenen Konfig. Seit 2026-10-21 ist es auf der Workstation **aus** – ein Test gegen Tunnel, die nach dem Ablauf des Rosenpass-Schlüssels ohne WireGuard-Handshake auf „Connected“ stehen blieben (upstream #3107, #3121); gusto startet genauso, aus. Die toten Tunnel kamen trotzdem wieder, zwischen zwei Peers, die beide Rosenpass sprachen (ursalia↔zorlock, 2026-10-23: Schlüssel ohne Erneuerung abgelaufen, danach verschiedene Pre-Shared-Keys auf beiden Seiten, kein Handshake mehr – und Rosenpass läuft selbst durch diesen Tunnel). Deshalb ist Rosenpass seit 2026-10-24 im **ganzen Mesh aus**; die Apps (iPhone, Apple TVs, Home Assistant) von Hand. Mit NetBird 0.82.0 hat upstream Rosenpass abgekündigt, es bleibt deshalb dauerhaft aus (Entscheidung vom 2026-11-03, #6).
- **Version**: das, was der festgeschriebene Tap enthält. Sie ändert sich nur mit `just mac-upgrade`, das die Client-Version von gusto neben der von `nixpkgs-netbird` anzeigt, damit die beiden nicht weit auseinanderlaufen. Die übliche Regel gilt weiter: Zuerst wird der Server (grammi) aktualisiert, die Clients folgen.
- **Updates von anderswo**: Der eigene Update-Hinweis der App und das über das Dashboard gesteuerte Auto-Update von NetBird dürfen die Version nicht an der Konfig vorbei verschieben; das wird beim ersten Switch geprüft und abgeschaltet, falls die App es anbietet.
- Kein Metrik-Endpunkt und kein Log-Versand – gusto wird nicht überwacht.

#### Warum nicht auf beiden gleich?

| Frage | Antwort |
| --- | --- |
| Warum nutzt gusto nicht das nix-darwin-Modul wie zorlock? | Das Modul hat keine Menüleisten-App; alles liefe über die Kommandozeile. Auf einem Laptop, der ständig das Netz wechselt, sieht man über die App auf einen Blick, ob das Mesh steht, wechselt Profile und meldet sich neu an. Die Anmeldung ist auf gusto ohnehin SSO, und dafür braucht es einen Browser und einen Menschen – der unbeaufsichtigte Setup-Key-Job, der zorlocks Variante lohnend macht, entfällt. |
| Warum nutzt zorlock nicht den Cask? | Ein Server muss nach einem Neustart von selbst wiederkommen, ohne dass sich jemand anmeldet, mit derselben Client-Version wie das Mesh und mit Metriken. Die App des Casks braucht eine GUI-Sitzung, und ihre Version folgt dem Tap, nicht dem Mesh-Pin. |
| Warum nicht `netbird-ui` aus nixpkgs auf gusto? | nixpkgs paketiert die UI in erster Linie für Linux; ob sie auf macOS sauber baut und läuft (Signatur, Menüleiste), ist nicht geprüft, und es wäre nicht das signierte Binary, das NetBird ausliefert. |
| Mac App Store? | NetBird bietet keine Version im Mac App Store an (nur für iOS). |
| Was kostet es? | Die Client-Version von gusto ist getrennt von der des Mesh festgeschrieben (`netbirdio-tap` statt `nixpkgs-netbird`). `just mac-upgrade` macht den Abstand sichtbar; geschlossen wird er von Hand. |

#### Der Peer in Tofu

`terraform/netbird/hackspace.tf` holt sich die Admin-Workstation über den Peer-Namen (`data "netbird_peer"`) für die Gruppe `admin-workstations` – die Gruppe, die die Hackspace-Geräte und die Doku-Site erreichen darf. Ein Wechsel der Workstation (altes MacBook → gusto) läuft mit beiden Peers kurz parallel in der Gruppe: zweiter data source `gusto`, `just netbird-apply`, aldrin und ursalia deployen (Freigabeliste der Doku-Site), testen, erst dann den alten Peer entfernen.

### zorlock: Backup und Zertifikat

Seit 2026-11-20 (admin/nixlab#516) sichert zorlock wie die Server mit restic in den Bucket `zorlock-backups` in Garage auf aldrin: [`modules/darwin/restic-s3.nix`](https://github.com/tioan/nixos-restic-verified/blob/main/modules/darwin/restic-s3.nix), ein launchd-Job um 03:45, der die Verifikation der Server ausführt (`modules/restic-verified.sh`, siehe [Wann ein Backup als erfolgreich gilt](#wann-ein-backup-als-erfolgreich-gilt)). Gesichert wird, was sich aus der Konfiguration nicht wiederherstellen lässt:

- Caddys Let's-Encrypt-Konten (Produktion und Staging) unter `/opt/caddy/data/acme/*/users` – `ollama.homelab.example` ist per CAA an sie gebunden ([Zertifikate: deSEC-Tokens und CAA](#zertifikate-desec-tokens-und-caa)), ein verlorenes Konto würde die Erneuerung stoppen,
- der Post-Quantum-age-Schlüssel `/var/lib/sops-nix/key.txt`, mit dem zorlocks sops-Dateien entschlüsselt werden, und der SSH-Host-Schlüssel,
- die nächtlichen Ergebnisse von version-check (`/opt/version-check/runs`, mit `known.json`).

Nicht die Ollama-Modelle (38 GB, werden neu geladen), NetBirds State (ein Setup-Key registriert den Peer neu), Nix-Caches oder Claudes Sitzungsdaten. Secrets: `just host-backup-secrets zorlock` (Bucket-Schlüssel und ein neues Repository-Passwort nach `hosts/zorlock/backup.yaml`, das Passwort zusätzlich in die Zwischenablage für 1Password); von Hand als root: `restic-zorlock snapshots`, einmalig `restic-zorlock init`. Die CAA-Prüfung (`modules/darwin/acme-caa.nix`) läuft stündlich aus launchd, mit denselben Clients und Metriken wie auf den Servern.

### gusto im Einzelnen

Hier die Gründe hinter gustos Aufbau; die vollständige Liste, was darauf ist, jede Einstellung und die Abläufe im Alltag stehen unter [gusto – die Admin-Workstation](#gusto--die-admin-workstation).

#### Nackt starten

gusto wurde bewusst schlank aufgesetzt (2026-10-21): keine App-Liste aus der alten Installation übernommen, nur eine kleine Grundausstattung. Alles Weitere kommt dazu, sobald es gebraucht wird – `apps` (in `hosts/gusto/apps.json`, Switch, Commit), und falls es Daten gibt, kommen sie aus dem Backup zurück.

| Wo | Was |
| --- | --- |
| Casks | 1Password + `1password-cli`, Vivaldi, Arq, Claude, Ghostty, NetBird |
| System (`environment.systemPackages`) | git, gh, just, jq, neovim (`EDITOR`), curl, wget, rsync |
| admin (home-manager) | zsh, atuin, fzf, zoxide, direnv + nix-direnv, bat, eza, ripgrep, fd, tree, lazygit, btop, yazi, tmux, nvd, nix-output-monitor, uv, typst |
| Schrift | Maple Mono NF (Nerd Font) für Ghostty und die TUIs |
| Repo-Werkzeuge | sops, age, opentofu, dnscontrol, nvd – aus der devShell des Flakes, siehe unten |

`op` kommt als Cask und nicht aus nixpkgs, weil die CLI über die 1Password-App mit Touch ID entsperrt – das geht nur mit dem signierten Binary des Herstellers.

#### XDG und home-manager

Projektregel: Konfiguration liegt unter `~/.config/<tool>`, wo immer das Tool es unterstützt – zsh (`ZDOTDIR=~/.config/zsh`), git (`~/.config/git/config`), Ghostty, tmux, direnv. Ein Tool ohne XDG-Unterstützung behält die echte Datei am klassischen Ort und bekommt einen Link `~/.config/<tool>` darauf, z. B. `~/.config/ssh → ~/.ssh`. Daten landen in `~/.local/share`, Zustand (zsh-Verlauf) in `~/.local/state`. Seit 2026-12-12 gilt die strengere Regel aus den [Konventionen](#konventionen-1): XDG ist verbindlich, der Link ist nur der Ausweg für Tools, die sich nicht umlenken lassen.

Dokumentierte Ausnahme, HyprMac (2026-12-17, [#1433](https://github.com/admin/nixlab/issues/1433)): HyprMac legt seinen Ordner fest auf `~/Library/Application Support/HyprMac` (`ConfigStore.configDir`, geprüft gegen main bei 40df20a, v0.30.1); es gibt keine Umgebungsvariable, kein Flag und keinen defaults-Schlüssel, und auch `state.json` liegt dort. Das Upstream-Issue [zacharytgray/HyprMac#134](https://github.com/zacharytgray/HyprMac/issues/134) bittet um eine wählbare Trennung von Konfiguration und Zustand (`$XDG_STATE_HOME` oder ein defaults-Schlüssel); bis zur Antwort bleibt der Ordner. Ausweg: Der ganze Ordner darf ein Link sein, z. B. der echte Ordner unter `$XDG_CONFIG_HOME/hyprmac` und `~/Library/Application Support/HyprMac` zeigt darauf. Links auf einzelne Dateien gehen nur für `config.json` und `monitor-config.json`, nicht für `state.json` und `layout-snapshots.json`, weil HyprMac sie atomar neu schreibt und der Link dabei verloren geht.

Der `PATH` bekommt genau ein persönliches Verzeichnis, `~/.local/bin`: `GOBIN` zeigt dorthin, `CARGO_INSTALL_ROOT` ist `~/.local`, und `uv tool install` nutzt es von sich aus. `GOPATH` und `CARGO_HOME` liegen unter `~/.local/share`. Kein `~/go/bin`, `~/.cargo/bin` oder pnpm-Pfad mehr.

git: Name `admin`, Standardadresse `mail@personal.example`; für alles unter `~/Projects/homelab/` schaltet ein `includeIf gitdir:` auf `admin@homelab.example` um.

#### SSH: zuerst YubiKey, 1Password als Fallback

Für die Lab-Hosts und GitHub meldet sich gusto mit residenten FIDO-Schlüsseln auf dem YubiKey an (Seriennummer 41184579, ein Schlüssel pro Ziel, nur antippen), solange er steckt; sonst, und für alle anderen Ziele, mit den Schlüsseln aus 1Password (admin/nixlab#651). Die 1Password-Schlüssel bleiben auf den Hosts eingetragen, bis es einen zweiten YubiKey gibt. Die privaten 1Password-Schlüssel gibt es nur in 1Password; dessen Agent bietet sie an. Zwei Links machen den Agent unter einem Pfad ohne Leerzeichen erreichbar: `~/.1password/agent.sock` (home-manager) und `SSH_AUTH_SOCK` – in jeder Shell (home-manager) und für GUI-Apps über `launchd.user.envVariables`.

`~/.ssh/config` erzeugt home-manager (`hosts/gusto/ssh.nix`):

- **Globale Zeilen zuerst**, vor jedem `Host`-Block (`extraOptionOverrides`): `IdentitiesOnly`, `Compression`, `SendEnv`. Der erste Wert, den ssh findet, gewinnt – kein späterer Block und keine eingebundene Datei kann sie ändern. Genau daran war die alte Konfig gescheitert: Ein `Host *` in einer eingebundenen Datei schickte IdentityAgent zum Agent eines anderen Benutzers. `IdentityAgent` selbst steht ganz am Ende in `Host *`, damit die YubiKey-Blöcke ihn abschalten können.
- **YubiKey-Blöcke zuerst** (`ykBlocks`): Ein `Match originalhost … exec`-Block pro Ziel mit YubiKey-Schlüssel setzt `IdentityAgent none` und nennt nur die Schlüsseldatei `~/.ssh/yubikey/id_ed25519_sk_rk_<name>`. Er greift nur, wenn die Datei existiert, das aufrufende ssh das aus nixpkgs ist (Apples `/usr/bin/ssh` kann keine FIDO-Schlüssel; GUI-Apps bleiben bei 1Password) und der YubiKey steckt (`~/.ssh/yubikey-usable`). Ein Match-Block statt einer `IdentityFile`-Reihenfolge, weil ssh Agent-Schlüssel immer vor Schlüsseldateien probiert. ControlMaster hält es bei einem Antippen pro Host und Stunde. Auf einem anderen Rechner: `cd ~/.ssh/yubikey && ssh-keygen -K` mit der FIDO2-PIN.
- **Ein Schlüssel pro Ziel**: `IdentityFile` nennt die *öffentliche* Hälfte (`hosts/gusto/ssh/*.pub`, verlinkt nach `~/.ssh/pub/`). Daran erkennt der Agent, welchen Schlüssel er anbieten soll; die private Hälfte liegt nie auf der Platte.
- **Lab-Hosts werden erzeugt** aus `inventory.json` – jeder verwaltete Host außer gusto: `<host>` / `<host>.peer.homelab.example` über das Mesh als root (zorlock als admin); und für Hosts mit öffentlicher Adresse (aldrin, grammi, zummi) `<host>.homelab.example` als admin – root ist auf öffentlichen Adressen gesperrt (`modules/ssh.nix`), so funktioniert dieser Ausweg, wenn das Mesh nicht geht. Die öffentlichen Namen nutzen `HostKeyAlias <host>.peer.homelab.example`, damit alle gegen den einen Host-Key aus dem Inventar geprüft werden.
- **Host-Keys** kommen aus dem Inventar (`/etc/ssh/ssh_known_hosts`, wie auf jedem Host); GitHubs Schlüssel ist in `configuration.nix` festgeschrieben. `just known-hosts` braucht es auf gusto nicht.
- Von Hand: `zorlock-lan`/`zorlock-wlan` (FileVault entsperren über Ethernet oder WLAN, Adressen aus dem Inventory), `gruffi`, `arkkvm`/`arkkvm01`, der Hackspace-Router als Jumphost (mit seinen Portweiterleitungen), vogon, amnesia, unifi, git.hackspace.example, edi, ein Block für alte Switches, der Legacy-Algorithmen nur *ergänzt* (`+…`), und GitHub (mit 60 s ControlMaster).

#### devShell und direnv

Die Werkzeuge des Repos werden nicht global installiert. `flake.nix` hat `devShells.aarch64-darwin.default` mit sops, age, opentofu, dnscontrol und nvd aus den Pins des Flakes; `.envrc` (`use flake`) lässt direnv sie laden, sobald eine Shell den Checkout betritt – einmal pro Checkout `direnv allow`. nix-direnv cacht die Shell und schützt sie vor der Garbage Collection. Die Doku-Werkzeuge sind nicht drin: `just docs` und `just docs-serve` holen sich ihre eigenen per `nix shell`.

sops nimmt auf gusto den post-quanten-sicheren age-Schlüssel der Workstation (`workstation-pq`, #857) über `SOPS_AGE_KEY_CMD` (`sops-age-key`, `hosts/gusto/sops-yubikey.nix`): Mit gestecktem YubiKey entschlüsselt dieser `~/.config/sops/age/workstation-pq.age` (ein Antippen), sonst liest `op` den Schlüssel aus 1Password (`op://<vault>/<item>/password`), per Touch ID über die App – kein `op signin`, keine Klartext-Schlüsseldatei. Einzelheiten: [gusto](#gusto--die-admin-workstation).

#### DNSControl

Die öffentlichen DNS-Records liegen in `dns/dnsconfig.js` in diesem Repo (bis 2026-12-05 im separaten lokalen Repo `DNSControl`, dessen Historie als Git-Bundle in `~/Projects/homelab/archive/DNSControl.bundle` liegt). dnscontrol kommt aus der devShell des Flakes, also aus denselben Pins wie alles andere.

Die Zugangsdaten der Provider (deSEC, OVH, hosting.de) liegen sops-verschlüsselt in `dns/creds.sops.json`, nie im Klartext auf der Platte. Die Regel in `.sops.yaml` nennt dieselben Empfänger wie die Tofu-Module: den PQ-Workstation-Schlüssel `workstation-pq` (1Password und YubiKey) und den Recovery-Key `admin-pq`.

Aufgerufen wird dnscontrol über `just/dns.just`:

- `just dns-check` prüft `dnsconfig.js` offline, ohne Zugangsdaten.
- `just dns-preview` zeigt, was ein Push ändern würde; `just dns-push` zeigt die Vorschau, fragt nach und pusht.
- Beide hängen `--creds '!sops -d creds.sops.json --output-type json'` an: sops entschlüsselt (`SOPS_AGE_KEY_CMD`), dnscontrol liest das JSON aus der Ausgabe, nichts landet auf der Platte. `--output-type` steht absichtlich am Ende: Einen `--creds`-Wert, der auf `.json` endet, hält dnscontrol auch hinter dem `!` für einen Dateinamen.

Ein Token wechseln heißt: `sops dns/creds.sops.json` und committen. Eine `dns/creds.json` sperrt die `.gitignore`, damit nie Klartext hineingerät. Eine ausführbare `creds.json` statt des `!`-Befehls geht nicht: dnscontrol prüft das Ausführbar-Bit bei Namen auf `.json` nicht.

Weiter mit: [Hosts & Rollen](#hosts--rollen).

## Hosts & Rollen

Drei gemietete VMs tragen die öffentlichen Dienste, ursalia, tummi und zorlock stehen zu Hause, cuckoosegg im Hackspace, remote-collector am Remote-Standort; gusto ist die Admin-Workstation (ein MacBook). Alle Server sind über `<host>.peer.homelab.example` im NetBird-Mesh erreichbar; root-SSH gibt es nur dort. Art, Site, Uplink und Entsperren jeder Maschine – auch von Routern, KVM und Appliances – stehen im [Inventar](#inventar), alles zusammen auf einen Blick in der [Lagekarte](#lagekarte).

| Host | Plattform | Rolle | Besonderheiten |
| --- | --- | --- | --- |
| grammi | NixOS, gemietete VM | NetBird-Server (`mesh.homelab.example`) + Reverse Proxy, Traefik, Monitoring (VictoriaMetrics/-Logs, Grafana, logchef), Mealie, Grist, OpenTodo, OpenTodoFamily, PostgreSQL | Zentrale Senke für Metriken und Logs aller Hosts; Secure Boot mit lanzaboote: UEFI (Proxmox-OVMF bei realtox), eigener PK/KEK offline in sops (`hosts/grammi/secureboot-{pk,kek}.yaml`), nur der db-Schlüssel des Hosts eingerollt, keine Microsoft-Schlüssel; seit 2026-12-15 an (user), Setup Mode aus, per SSH geprüft (#418) |
| zummi | NixOS, gemietete VM | Pocket ID (`auth.homelab.example`) – Login für alle Dienste und NetBird | pocket-id separat gepinnt; Legacy-BIOS mit GRUB, kein Secure Boot (#418) |
| aldrin | NixOS, gemietete VM | Garage S3 (`s3.aldrin.homelab.example`), `garage-ui`, Backup-Ziel für restic, Doku-Site (`doku`), Immich Public Proxy (`fotos` von außen), OpenCloud (`cloud`), Chhoto URL (`short.homelab.example`) | Eigenes garage-ui-Paket aus dem Upstream (`pkgs/garage-ui.nix`, seit 0.13.0 kein Fork mehr); Secure Boot mit lanzaboote: UEFI (Proxmox-OVMF bei realtox), eigener PK/KEK offline in sops (`hosts/aldrin/secureboot-{pk,kek}.yaml`), nur der db-Schlüssel des Hosts eingerollt, keine Microsoft-Schlüssel; seit 2026-12-15 an (user), Setup Mode aus, per SSH geprüft (#418) |
| ursalia | NixOS, Bare Metal (ASRock NUC BOX-1260P) | Paperless-ngx 3 + paperless-gpt (`dokumente`), HealthLog (`healthlog`), Immich (`fotos`), Karakeep (`karakeep`), Readeck (`readeck`), Atuin-Sync (`atuin`), OpenInvento (`inv`), Bambuddy (`bambuddy`), AdGuard Home (`dns`, `adguard`), ph-intercept (`intercept`), Doku-Site (`doku`), Samba für den Scanner, Routing-Peer ins Heim-LAN, Build-Host für cuckoosegg und remote-collector, ESPHome-Build-Server für Home Assistant (nur Heim-LAN, Port 6055), Claude-Code-Brücke zum NanoKVM Go+ (nur bei Bedarf) | LUKS + btrfs via disko, TPM-Unlock, Secure Boot (lanzaboote), nur Kabel (kein WLAN seit 2026-11-02; die AX211 bleibt für Bluetooth), eigene CrowdSec-Engine nur für die NetBird-Proxy-Listener mit öffentlichen Pfaden (#503) |
| tummi | NixOS, Bare Metal (ASRock NUC BOX-1260P) | Dateien kopieren und sortieren: 8 TB auf `/data`, SMB-Freigabe „Daten“ im Mesh, ganz `/data` gesichert nach Garage auf aldrin; die Tests des KI-Agenten (VM-Tests, Container, VMs – Benutzer `agent-test`, siehe [gusto](#agent-gate)) | Aufbau wie ursalia (disko, TPM-Unlock, Secure Boot), WLAN mit Kabel als Fallback, keine Dienste nach außen |
| cuckoosegg | NixOS, VM auf dem Hackspace-Proxmox | NetBird-Routing-Peer in die Hackspace-Netze | Gruppe `hackspace-devices` statt `servers`, kein Repo/Deploy-Key, wird per Push deployed; Legacy-BIOS mit GRUB (Stand der Prüfung vom 2026-11-17), kein Secure Boot (#418) |
| remote-collector | NixOS, Bare Metal (Acer Veriton N4680GT) am Remote-Standort | Syslog und Metriken von Omada-Router und Synology der Remote, bleiben auf der Box: eigenes VictoriaMetrics, VictoriaLogs, Grafana (#622) | Aufbau wie tummi (disko, TPM-Entsperrung, Secure Boot mit lanzaboote), dazu SSH im initrd als Entsperr-Rückfall; NetBird-Gruppe `remote-appliances`, erreicht nichts im Mesh; kein Repo/Deploy-Key, wird von ursalia gepusht; nichts geht an grammi, eigenes Disk-Alerting an ntfy.sh ([Monitoring](#remote-collector-eigenes-alerting), #804) |
| zorlock | macOS + nix-darwin, Mac mini M6 | Ollama auf der Apple-GPU (`ollama`), genutzt von paperless-gpt | Von `modules/*.nix` nur `hotfixes.nix` (über `profiles/darwin.nix`) und `dns01-names.nix`, dazu `modules/darwin/*` (CAA-Prüfung, restic, Homebrew-Regeln, Systemtöne, Linux-Builder-VM nur bei Bedarf); FileVault-Unlock nach Reboot per LAN-SSH |
| gusto | macOS + nix-darwin + home-manager, MacBook Pro | Admin-Workstation: Deploys, Secrets, Tofu, Doku | Laptop, sshd nur für den Forced-Command-Schlüssel des Agenten, nicht überwacht; Secrets nur die Zugangsdaten der MCP-Server der Claude-App (`mcp.yaml`); Apps als Homebrew-Casks, NetBird als offizielle App – siehe [gusto](#gusto--die-admin-workstation) und [macOS-Hosts](#macos-hosts) |

Weiter mit: [Inhalt von hosts/&lt;host&gt;/](#inhalt-von-hostshost).

## Inhalt von hosts/&lt;host&gt;/

Was in einem Host-Verzeichnis liegt und wer es schreibt. Nicht jeder Host hat jede Datei.

| Datei | Inhalt | Geschrieben von |
| --- | --- | --- |
| `configuration.nix` | Host-Konfiguration: Netz, Dienste, vHosts | von Hand |
| `hardware-configuration.nix` | Hardware, Dateisysteme | `nixos-generate-config`, danach von Hand |
| `disk-config.nix` | Partitionierung (disko, ursalia, tummi und remote-collector) | von Hand |
| weitere `*.nix` | ein Dienst pro Datei, z. B. `backup.nix`, `samba.nix`, `netbird.nix`, `traefik.nix` | von Hand |
| `secrets.yaml` | App-Secrets, verschlüsselt für Host + admin | `just secrets <host>` |
| `netbird.yaml` | NetBird-Setup-Key | `just netbird-key <host>` (Tofu) |
| `desec.yaml` | deSEC-Token für DNS-01 | `just desec-key <host>` (Tofu) |
| `maintenance.yaml` | Bypass-Token des [Wartungsmodus](#dienst-trotzdem-sehen), gleich auf aldrin, zummi, grammi, ursalia | `just maintenance-token` |
| `github.yaml` | privater Teil des Deploy-Keys | `just github-key <host>` |
| `github-deploy.pub` | öffentlicher Teil, von `terraform/github` gelesen | `just github-key <host>` |
| weitere `*.yaml` | sops-Dateien einzelner Dienste, z. B. `netbird-server.yaml`, `netbird-proxy.yaml` (grammi), `push-cuckoosegg.yaml` (ursalia) | ihre Rezepte, z. B. `just netbird-server-secrets`, `just netbird-proxy-token` |
| `push-key.pub` | öffentlicher Schlüssel für den Push-Deploy (nur cuckoosegg) | `just cuckoosegg-push-key` |
| `dashboards/*.json` | Grafana-Dashboards (nur grammi) | von Hand, `topology.json` per `just topology` |
| `proxy-services.json` | Dienste hinter dem Reverse Proxy (nur grammi) | von Hand, gelesen von Tofu und `topology.nix` |

Weiter mit: [Inventar](#inventar).

## Inventar

`inventory.json` führt jede Maschine des Labs, ob dieser Flake sie konfiguriert oder nicht: was für ein Gerät es ist (Hersteller, Modell, Seriennummer), wo es steht, wie dieser Ort ans Internet kommt, worauf es läuft oder worin es steckt, woher es Strom bekommt, wie seine Platte nach einem Reboot entsperrt wird, seine Netze, Interfaces und Adressen und seine SSH-Host-Keys. Dazu kommen die Dienste, die darauf laufen oder von außen eingekauft sind, was jeder Dienst braucht, wohin seine Daten gesichert werden, und die Anbieter und Verträge hinter Hosts, Anschlüssen und Diensten. Das sind die Angaben, die in keiner NixOS-Config stehen. Genutzt werden heute die Host-Keys: Die known_hosts jedes Hosts kommt von hier, und `nix flake check` gleicht sie mit den age-Schlüsseln in `.sops.yaml` ab. Der Rest soll später der Gruppierung in der Topologie und den Abhängigkeiten im Alerting dienen (der Uplink ist weg, also nicht für jeden Host dahinter alarmieren).

Was heute drinsteht, zeigt die [Lagekarte](#lagekarte): jeder Host und jeder Dienst nach Standort, mit klickbaren Abhängigkeiten.

| Datei | Aufgabe |
| --- | --- |
| `inventory.json` | Die Daten. JSON, damit Nix (`builtins.fromJSON`) und OpenTofu (`jsondecode`) sie beide ohne Umweg lesen. |
| [`lib/inventory.nix`](https://github.com/tioan/nixos-homelab-inventory/blob/v0.1.0/lib/inventory.nix) aus [nixos-homelab-inventory](https://github.com/tioan/nixos-homelab-inventory) | Format (`spec`), Validierung, abgeleitete Sicht, Generator für das JSON-Schema (`mkInventory`, der Flake-Input `homelab-inventory`). |
| `lib/inventory-lab.nix` | Der Lab-Teil: Mesh-Domain, die OpenWrt-Hosts, die Felder `dnsGroup`, `web` und `mute`, die gruffi-Uplink-Regel und die Web-Regeln. Damit stellt `flake.nix` `lib.inventory` bereit. |
| `inventory.schema.json` | JSON-Schema für den Editor (Vervollständigung, Hover-Hilfe, Fehler direkt im Text). Generiert, nie von Hand ändern. |
| [`tests/inventory.nix`](https://github.com/tioan/nixos-homelab-inventory/blob/v0.1.0/tests/inventory.nix) des Inputs, `tests/inventory-lab.nix` | Tests für die Validierung: ein vollständiges Beispielinventar und ein Fall je Regel; die Lab-Felder und -Regeln auf derselben Grundlage. |
| [`lib/software.nix`](https://github.com/tioan/nixos-homelab-inventory/blob/v0.1.0/lib/software.nix) des Inputs | Was die Dienste betreiben, gelesen aus den Host-Konfigurationen (`lib.software`, `just services`). |
| `flake.nix` | `lib.inventory`, die Checks und `programs.ssh.knownHosts` für jeden Host (NixOS und nix-darwin). |

Faustregel für den Inhalt: **nur, was sich nicht aus einer Config ableiten lässt.** OS, Architektur, CPU/RAM, Mesh-Adresse und Exporter bleiben draußen; die liest `topology.nix` aus `nixosConfigurations`. Version, Lizenz und Sprache eines Dienstes kommen aus seinem Paket und werden nicht eingetragen. Was ein Dienst *braucht* und wohin seine Daten *gehören*, ist Absicht und keine Config – das steht hier drin (`dependsOn`, `backup`). Jede Beziehung steht **nur in einer Richtung** drin; die Gegenrichtung wird abgeleitet, damit beide nicht auseinanderlaufen können.

### Aufbau

Neun Abschnitte, jeder ein Objekt aus Einträgen mit ID als Schlüssel. IDs bestehen aus Kleinbuchstaben, Ziffern und Bindestrichen (unverändert als Graphviz-Knoten oder Label verwendbar).

```
owners    ◄──────── hosts.owner
providers ◄──────── uplinks.provider, sites.provider, services.provider, contracts.provider
contracts ◄──────── hosts.contracts[], uplinks.contracts[], services.contracts[]
uplinks   ◄──────── sites.uplinks[]
sites     ◄──────── hosts.site, networks.site
networks  ◄──────── hosts.interfaces.<name>.network
overlays
hosts     ◄──────── hosts.runsOn / inside / power / manages[] / unlock.tang[], networks.dhcpServer, services.hosts[]
services  ◄──────── services.dependsOn[] / uses[] / endpoints[].via / backup[].to
```

Ein Schlüssel `"$schema": "./inventory.schema.json"` ganz oben ist erlaubt und wird ignoriert; er sagt dem Editor, wo das Schema liegt.

#### owners

Wer ein Gerät administriert: entscheidet, wen man anruft und was man ändern darf.

Alle Felder mit Typ, Standardwert und Bedeutung: [Inventar-Schema → owners](#owners-1).

#### uplinks

Ein Internetanschluss. Mehrere Sites können sich einen teilen (selten), eine Site kann mehrere haben (primär und Backup).

Alle Felder mit Typ, Standardwert und Bedeutung: [Inventar-Schema → uplinks](#uplinks-1).

Alle Felder sind optional, damit ein Anschluss schon eingetragen werden kann, bevor die Details bekannt sind.

#### sites

Ein Ort, an dem Geräte stehen.

Alle Felder mit Typ, Standardwert und Bedeutung: [Inventar-Schema → sites](#sites-1).

#### hosts

Jedes Gerät mit einer Adresse, auf die es ankommt: Server, VMs, Router, APs, KVMs, PDUs, Appliances.

Alle Felder mit Typ, Standardwert und Bedeutung: [Inventar-Schema → hosts](#hosts-2).

##### Gerätearten

| Art | Für |
| --- | --- |
| `server` | Physische Maschine mit Diensten |
| `hypervisor` | Physische Maschine, die VMs/Container für andere betreibt |
| `vm`, `container` | Virtuell; die einzigen Arten, die `runsOn` haben dürfen |
| `router`, `switch`, `ap` | Netz (`ap` = WLAN-Access-Point) |
| `pdu`, `ups` | Strom |
| `kvm` | IP-KVM, extern oder als Karte im Host; die einzige Art, die `manages` haben darf |
| `nas`, `workstation`, `laptop` | Wie benannt |
| `phone`, `tablet`, `watch` | Mobilgeräte: iPhone, iPad, Apple Watch; meist mit `availability: intermittent` |
| `appliance` | Alles andere mit Adresse: Apple TV, Drucker, … |

**Weboberfläche.** `web` hält fest, wie die eigene Weboberfläche eines nicht verwalteten Geräts zur Web-Baseline der NixOS-Hosts steht (`modules/web-baseline.nix`): `redirect` – Port 80 leitet nur auf https um und wird von ursalia geprüft wie der Port 80 der eigenen Hosts (`modules/public-probes-targets.nix`, außer bei `availability: intermittent`); `plain` – Seiten über reines HTTP, eine akzeptierte Lücke mit Begründung in `gap`; `none` – keine Weboberfläche. Ohne `web`-Eintrag zählt ein Gerät als `none`. In `gap` steht auch, was einem umleitenden Gerät noch fehlt, etwa Header oder ein vertrauenswürdiges Zertifikat.

**Stummschaltung.** `mute` mit `until` (ein Datum) und `reason` (Pflicht, mit dem Issue) schaltet die Alarme eines Hosts bis einschließlich dieses Tages stumm: grammi exportiert `nixlab_host_mute_until_timestamp{host,reason}` (00:00 UTC am Folgetag), und jede Metrik-Alarmregel lässt die Serien des Hosts weg, solange der Zeitpunkt in der Zukunft liegt. Die Alarme gehen auf „resolved“, ihre Issues schließen sich; nach `until` kommen sie ohne Deploy von selbst zurück, und `HostMuteExpired` erinnert daran, den Eintrag zu entfernen. Beispiel: `"mute": { "until": "2026-12-21", "reason": "unreachable since 2026-12-06, physical check pending (#942)" }`. Was nie stumm wird, steht unter [Monitoring](#alerting).

Ob ein Host virtuell ist, folgt aus `kind` (`vm`, `container`) – nicht aus `runsOn`. Eine gemietete VM ist eine `vm` ohne `runsOn`: Der Hypervisor des Anbieters steht nicht im Inventar.

##### Betriebssystem

`osFamily` sagt, was ein Host ausführt, ohne Version: Eine Family stimmt auch nach dem nächsten Upgrade noch, eine Version im Inventar veraltet unbemerkt. Das Feld grenzt ein, welche Hosts eine Lücke oder ein Update betreffen kann; was genau installiert ist (OpenSSH oder Dropbear, welche libc), sagt es nicht.

| Wert | Für |
| --- | --- |
| `nixos`, `macos` | Bei Flake-Konfigurationen aus `nixosConfigurations` bzw. `darwinConfigurations` gelesen und dort nicht einzutragen; von Hand nur außerhalb des Flakes (ein NixOS-Container, ein fremd verwalteter Mac) |
| `ios`, `ipados`, `watchos`, `tvos`, `android` | Mobilgeräte und Apple TV |
| `openwrt` | OpenWrt |
| `glinet` | Die GL.iNet-Firmware: basiert auf OpenWrt, kommt aber vom Hersteller. Wer „alles auf OpenWrt-Basis“ sucht, fragt beide Werte ab |
| `haos`, `proxmox` | Home Assistant OS, Proxmox VE |
| `esphome`, `wled`, `awtrix`, `openepaperlink` | Offene Firmware auf Kleingeräten |
| `vendor` | Die Firmware des Herstellers, mehr ist nicht zu sagen; welche, folgt aus `vendor` und `model` |

Außerhalb des Flakes bleibt das Feld weg, solange es nicht bekannt ist: Der Host steht dann in `pending`. Von Hand gepflegte Werte prüfen zwei Stellen, damit ein neu geflashtes Gerät auffällt:

- **Im Repo** (`just inventory-test`, ohne Netz): Jeder Host mit einem `openwrt/<id>/uci.nix` muss `openwrt` haben.
- **Am Gerät** (`just inventory-collect`): Bei Geräten mit `openwrt`, `glinet`, `haos`, `proxmox`, `nixos` oder noch ohne Wert meldet es sich per SSH an – über den Eintrag in `~/.ssh/config`, sonst als root an der festen Adresse – und liest `/etc/os-release`; `/etc/glversion` heißt `glinet`, `/etc/pve` heißt `proxmox`. Ein fehlender Wert wird eingetragen, ein abweichender ausgegeben (mit `--force` übernommen). Ohne Login oder bei einer unbekannten `ID` bleibt der Wert ungeprüft, für `openwrt/<id>/` greift dann nur die Prüfung im Repo. Der Home-Assistant-SSH-Zugang landet in einem Container, `haos` lässt sich so also meist nicht bestätigen.

#### networks

Ein Layer-2-Netz mit seinem IPv4-Präfix: das Heimnetz, ein VLAN im Hackerspace.

Alle Felder mit Typ, Standardwert und Bedeutung: [Inventar-Schema → networks](#networks-1).

Ein Netz ohne Interface ist erlaubt – es kann vor seinen Geräten eingetragen werden.

#### overlays

Ein Netz, das an keinem Standort liegt: das NetBird-Mesh, dem jeder Peer beitritt, wo immer er steht. Getrennt von `networks`, das Layer-2-Netze an einem Standort sind (und die Tofu nach Standort filtert). Die Hosts lesen die Bereiche des Mesh als `lab.mesh` (`modules/lab.nix`, gesetzt in `flake.nix`), statt sie in ihren Allow-Listen zu wiederholen.

Alle Felder mit Typ, Standard und Bedeutung: [Inventar-Schema → overlays](#overlays-1).

#### providers

Eine Firma oder ein Verein, von dem das Lab abhängt: Provider, Hoster, ein von außen eingekaufter Dienst, der Hackerspace.

Alle Felder mit Typ, Standardwert und Bedeutung: [Inventar-Schema → providers](#providers-1).

#### contracts

Was an einen Anbieter bezahlt wird. Ein Anbieter kann mehrere haben – zwei VMs und eine Zusatz-IPv4 beim selben Hoster sind drei Verträge. Hosts, Anschlüsse und Dienste nennen ihre Verträge (`contracts: [...]`); was ein Vertrag abdeckt, wird abgeleitet.

Alle Felder mit Typ, Standardwert und Bedeutung: [Inventar-Schema → contracts](#contracts-1). Die Kosten stehen in ganzen Cent pro Monat, pro Jahr – mit dem Monat, in dem abgebucht wird – oder einmalig, in ihrer eigenen Währung; Summen werden je Währung geführt und nie umgerechnet.

Kunden- und Vertragsnummern gehören **nicht** in `inventory.json`: Sie stehen in `inventory.secrets.yaml` (sops, Workstation- und Admin-Schlüssel), mit der Vertrags-ID als Schlüssel. Nichts liest diese Datei automatisch.

```yaml
realtox-grammi:
  customer: "…"
  contract: "…"
```

#### services

Was die Hosts betreiben und was von außen eingekauft ist. Die Grundausstattung jedes Hosts (sshd, Exporter, vmagent, Vector, CrowdSec, Mesh-Client) ist hier kein Dienst – sie ist überall gleich und steht in den Modulen.

Alle Felder mit Typ, Standardwert und Bedeutung: [Inventar-Schema → services](#services-2).

**Abhängigkeiten.** `dependsOn` und jedes `via` sind die harten: Zusammen müssen sie zyklenfrei sein, und ein Dienst darf nicht hart von einem weniger kritischen abhängen (ein `core`-Dienst von einem `lab`-Dienst) – entweder den anderen hochstufen oder nach `uses` verschieben. `uses` gehört nicht zur Kette: Ist Pocket ID weg, hält NetBird seine Tunnel und lehnt nur neue Logins ab.

**Backups.** Eine Kopie gilt als *außer Haus*, wenn ihr Ziel auf keinem der eigenen Hosts des Dienstes läuft oder ein Dienst von außen ist. Ein `stateful`-Dienst auf Hosts ohne Kopie außer Haus ist kein Fehler, steht aber unter `gaps` – lokale Snapshots auf derselben Platte sind kein Backup.

### Interfaces

`hosts.<id>.interfaces` ordnet Interface-Namen ihre Daten zu. Der Name ist der des Betriebssystems (`eno1`, `wlp2s0f0`, `en0`); bei einer Appliance ein beliebiges Label (`lan`, `wan`). Ein VLAN-Interface auf einem Trunk (`eno1.20`) ist ein eigener Eintrag; seine VLAN-ID kommt aus seinem Netz.

```json
"interfaces": {
  "eno1":    { "mac": "52:54:00:12:34:56", "medium": "ethernet", "speed": 10000,
               "connector": "sfp-plus", "module": { "kind": "mm", "standard": "10gbase-sr" }, "linkLocal": "eui64",
               "network": "lan", "ipv4": { "mode": "reserved", "address": "192.0.2.10" } },
  "eno1.20": { "network": "iot", "linkLocal": "fe80::1234", "ipv4": { "mode": "dhcp" } }
}
```

Alle Felder mit Typ, Standardwert und Bedeutung: [Inventar-Schema → hosts](#hosts-2).

**Link-Local.** Nur bei EUI-64 folgt die Adresse aus der MAC (`fe80::` + MAC mit umgedrehtem U/L-Bit und `ff:fe` in der Mitte); das abgeleitete `ipv6LinkLocal` wird dann berechnet. Viele Systeme nutzen stattdessen `stable-privacy` (RFC 7217: stabil, aber nicht berechenbar), auch macOS und tvOS leiten sie nicht aus der MAC ab. Ist die Adresse stabil und bekannt, trägt man sie direkt ein (`"fe80::…"`); genau das macht `just inventory-collect`, wenn sie nicht zu EUI-64 passt. `eui64` braucht eine `mac`; mit einer *lokal verwalteten* WLAN-MAC (private WLAN-Adresse) ist es ein Fehler, weil diese MAC – und damit die Adresse – meist zufällig ist. Eine lokal verwaltete Ethernet-MAC ist in Ordnung (QEMUs `52:54:00:…` ist eine).

**Link.** Was ein Interface höchstens kann, nicht was es aushandelt – das kommt aus den Metriken (`node_network_speed_bytes`), siehe [Monitoring → Alerting](#alerting). Ethernet: `speed` in Mbit/s (`1000`, `2500`, `10000` …, nur die üblichen Stufen), `connector` (`rj45`, `sfp`, `sfp-plus`, `sfp28`, `qsfp-plus`, `qsfp28`) und bei einem Käfig `module`: `kind` (`dac`/`aoc` ein fest konfektioniertes Kabel, `sm`/`mm` ein Transceiver für Singlemode-/Multimode-Faser, `copper` ein RJ45-Transceiver) und optional der aufgedruckte `standard` (`10gbase-sr`, `1000base-lx` …). `speed` ist das, was mit dem Gesteckten geht: höchstens, was Anschluss und Standard tragen. Der Standard legt die Art fest (SR/SX/LRM Multimode, LR/ER/BX Singlemode, `-t` Kupfer; 1000BASE-LX beides, über Multimode mit Mode-Conditioning-Kabel); ein DAC/AOC hat keinen. WLAN: `wifiStandard` (`wifi4` … `wifi7`, `wifi6e` eigens). Alles optional – gepflegt für die eigenen Server und Router, nicht für VMs und Appliances.

**IPv4 – `ipv4.mode`:**

| Modus | Bedeutung | Regeln |
| --- | --- | --- |
| `reserved` | Feste DHCP-Lease per MAC (Reservierung auf dem `dhcpServer`) | `address` und `mac` Pflicht; das Netz braucht einen `dhcpServer`. MAC noch nicht nachgeschlagen: der Platzhalter `aa:bb:cc:dd:ee:ff` – wird nie weitergegeben (`mac` in der abgeleiteten Sicht null, nicht in `reservations`), steht unter `pending` |
| `static` | Auf dem Gerät selbst eingetragen | `address` Pflicht; außerhalb des `dhcpPool` |
| `dhcp` | Dynamisch | keine `address` |

Jede `address` liegt im `ipv4`-Präfix des Netzes, ist weder Netz- noch Broadcast-Adresse (außer bei /31, /32) und kommt je Netz nur einmal vor. Ein Netz ohne `ipv4` kann keine Adressen aufnehmen.

**IPv6** steht hier nur als Link-Local und als festes Präfix je Netz: DHCPv6-Reservierungen hängen an der DUID, nicht an der MAC, und ein Provider-Präfix (SLAAC) wechselt.

### SSH-Host-Keys

`sshHostKeys` enthält die öffentlichen Host-Keys eines Geräts – verwaltet oder nicht – als `"<typ> <base64>"` ohne Kommentar: `ssh-ed25519`, `ecdsa-sha2-nistp256/384/521` oder `ssh-rsa`. Ein ed25519-Key genügt; andere nur, wenn das Gerät kein ed25519 hat (Dropbear, KVMs). Geprüft wird das Format, ob die Key-Daten zum Typ passen (das Base64 beginnt mit dem kodierten Typnamen) und dass kein Key doppelt vorkommt – so fiele eine geklonte VM auf, die ihren Host-Key behalten hat.

Wohin sie gehen:

| Abnehmer | Wie |
| --- | --- |
| Jeder NixOS-Host und zorlock | `programs.ssh.knownHosts` aus `lib.inventory.knownHosts` (`profiles/known-hosts.nix`, in den Profilen common und darwin). Deploys und ursalias unbeaufsichtigter Push nach cuckoosegg brauchen kein Trust-on-first-use |
| gusto (Workstation) | `programs.ssh.knownHosts` wie jeder Host – `/etc/ssh/ssh_known_hosts` nach dem nächsten `just mac-switch` |
| Eine Workstation außerhalb dieses Repos | `just known-hosts` schreibt `~/.ssh/known_hosts.nixlab`; ssh liest sie mit `UserKnownHostsFile ~/.ssh/known_hosts ~/.ssh/known_hosts.nixlab` unter `Host *` in `~/.ssh/config` |
| `.sops.yaml` | `checks.inventory-sops`: Für jeden verwalteten, installierten Host (einen mit `sshHostKeys`) muss der post-quanten-sichere age-Empfänger `&<host>-pq` in `.sops.yaml` stehen; `.sops.yaml` und jede sops-Datei im Repo dürfen nur `age1pq1`-Empfänger haben. Der SSH-Host-Key wird nicht mehr mit einem age-Schlüssel verglichen (seit #950 hängt sops nicht mehr an ihm). Hosts ohne Key werden übersprungen. `checks.sops-recipients` setzt dort an: Der PQ-Schlüssel jedes Hosts muss in der Regel und den Metadaten jeder sops-Datei stehen, die seine Konfiguration liest |

Namen je Key: die ID des Hosts, bei verwalteten Hosts `<host>.peer.homelab.example` (der Mesh-Name) und jede feste IPv4-Adresse seiner Interfaces (`static`/`reserved`). Ein Eintrag je Key, benannt `<host>` bzw. `<host>-<n>` bei mehreren Keys.

### Von den Geräten einsammeln

`just inventory-collect` holt, was mühsam abzutippen ist:

- **Verwaltete Hosts**, über das Mesh (root, zorlock als `admin`):
    - Host-Keys per `ssh-keyscan` (nur der ed25519-Key, wenn es einen gibt);
    - je Interface Name, MAC, `ethernet`/`wifi` und Link-Local – `eui64`, wenn die Adresse zur MAC passt, sonst die Adresse selbst. Unter Linux jedes Interface mit einem Gerät dahinter (Hardware oder virtio; kein `lo`, Mesh, Tunnel, Bridges, veths), unter macOS die Hardware-Ports ohne Thunderbolt;
    - bei Hardware, die nicht virtuell ist: `vendor`, `model`, `productId`, `serial`. Unter Linux aus `/sys/class/dmi/id` (Lenovo: Modell aus `product_version`, Maschinentyp aus `product_name`; alle anderen: Modell aus `product_name`), unter macOS aus `system_profiler` (Modell als „Mac mini (M4, 16 GB)“, die Modellkennung als `productId`). Platzhalter wie „To be filled by O.E.M.“ fallen weg.
- **Nicht verwaltete Geräte**: Host-Keys, an ihrer ersten festen IPv4-Adresse – `network`/`ipv4` also vorher eintragen; bei Geräten mit Linux-Shell zusätzlich `osFamily` (siehe [hosts](#hosts-1) oben).

| Aufruf | Wirkung |
| --- | --- |
| `just inventory-collect` | Alle Geräte; **ergänzt** nur, was fehlt, ein abweichender Wert wird ausgegeben und bleibt |
| `just inventory-collect ursalia beryl` | Nur diese Geräte |
| `just inventory-collect --force ursalia` | Übernimmt bei Abweichungen den Wert des Geräts und gibt jeden überschriebenen Wert aus |

Ein geänderter Host-Key soll eine Entscheidung sein, daher `--force` – am besten mit dem Host dazu. Auch `--force` rührt nie an, was das Gerät nicht meldet: `network`, `ipv4`, Notizen und Interfaces, die es nicht mehr hat (die von Hand entfernen).

### Beziehungen

| Feld | Bedeutung | Darf zeigen auf | Abgeleitete Gegenrichtung |
| --- | --- | --- | --- |
| `runsOn` | Virtualisierung | `vm` → `hypervisor`; `container` → `hypervisor`, `server`, `nas`, `vm` | `guests` |
| `inside` | Physischer Einbau (PCIe-Karte, Modul) | jeden Host | `contains` |
| `power` | Stromversorgung | jeden Host | `powers` |
| `manages` | Out-of-Band-Zugriff (am KVM eingetragen) | jeden Host außer sich selbst | `managedBy` |
| `unlock.tang` | Tang-Server für NBDE | jeden Host außer sich selbst | `tangClients` |
| `interfaces.*.network` | Zugehörigkeit zu einem Netz | ein Netz an der Site des Hosts | `networks.<id>.interfaces` |
| `networks.dhcpServer` | DHCP für ein Netz | einen Host mit Interface darin | – |

`runsOn`, `inside` und `power` bilden zusammen den Abhängigkeitsgraphen: Ohne was kann ein Host nicht arbeiten? Er muss zyklenfrei sein; das abgeleitete `upstream` eines Hosts ist seine transitive Hülle. `runsOn` und `inside` schließen sich aus.

`inside` sagt nichts über Strom: Ob eine PCIe-KVM-Karte vom Slot ihres Hosts lebt (Standby-Strom) oder von PoE/USB, sagt `power`. Eine Karte, die nur aus dem Slot zieht, bekommt `"power"` auf ihren Host. Dann deutet „Host und KVM beide weg“ auf Strom oder Netz, „Host weg, KVM noch da“ aufs OS – und der KVM ist der Weg hinein.

### Entsperren

```json
"unlock": { "methods": ["tpm", "nbde"], "threshold": 1, "tang": ["nas"], "fallback": "remote-ssh" }
```

Alle Felder mit Typ, Standardwert und Bedeutung: [Inventar-Schema → hosts](#hosts-2).

| Fall | `unlock` |
| --- | --- |
| Unverschlüsselt | weglassen |
| TPM, Passphrase an der Konsole als Rückfall | `{"methods": ["tpm"], "fallback": "console"}` |
| Nur ein Mensch, per SSH (z. B. FileVault) | `{"methods": [], "fallback": "remote-ssh"}` |
| TPM **oder** Tang | `{"methods": ["tpm", "nbde"], "tang": ["a"]}` |
| TPM **und** Tang (Platte entsperrt nur im eigenen Netz) | `{"methods": ["tpm", "nbde"], "threshold": 2, "tang": ["a"]}` |
| Nur Tang, zwei Server | `{"methods": ["nbde"], "tang": ["a", "b"], "fallback": "console"}` |

NBDE ist eine eigene Abhängigkeit: Ein Host, der Tang **braucht** (`nbde` ohne `tpm`, oder `threshold` 2), kommt erst wieder hoch, wenn einer seiner Tang-Server selbst ohne Hilfe läuft. Die Validierung verfolgt diese Ketten. Gibt es einen Host, der nie ohne Mensch hochkäme – zwei Hosts, die gegenseitig ihr einziger Tang-Server sind, oder ein Tang-Server, der selbst an der Passphrase-Abfrage wartet –, ist das ein Fehler. Das abgeleitete `unattendedBoot` sagt je Host, ob er nach Reboot oder Stromausfall von allein wiederkommt.

Nicht geprüft: ob ein Tang-Server wirklich Tang betreibt. Das steht in seiner Config, nicht hier.

### Prüfung

`nix flake check` (oder nur der Inventar-Teil: `just inventory-test`) prüft in drei Stufen. Jede Stufe läuft nur, wenn die vorige nichts gefunden hat, damit aus einem Tippfehler keine zwanzig Folgefehler werden. Jeder Fehler nennt den Pfad:

**1. Struktur** – zuerst die oberste Ebene, allein, dann jeder Eintrag:

- oben nur `$schema` und die neun Abschnitte, alle vorhanden
- gültige IDs und Interface-Namen, keine unbekannten Felder (fängt Tippfehler), Pflichtfelder vorhanden
- Typen, Enums, Mindest-/Höchstwerte, Formate (MAC, IPv4-Adresse und -Präfix, IPv6-Präfix, ULA-/48, Link-Local, SSH-Key), keine Duplikate in Listen
- Referenzen zeigen auf einen vorhandenen Eintrag des richtigen Abschnitts

```
hosts.vps.critcality: unknown field (known: availability, contracts, criticality, inside, interfaces, kind, managed, manages, model, note, osFamily, owner, power, productId, runsOn, serial, site, sshHostKeys, unlock, vendor, web)
hosts.nas.interfaces.eno1.mac: "52-54-00-12-34-56" is not a lower-case MAC address like aa:bb:cc:dd:ee:ff
hosts.app.runsOn: "pve2" is not in hosts
uplinks.fiber-home.asn: expected a whole number, got "AS64496"
```

**2. Regeln zwischen Einträgen:**

- `runsOn` nur für `vm`/`container` und nur auf einer erlaubten Art; nicht zusammen mit `inside`
- `manages` nur für `kvm`; nichts zeigt auf sich selbst
- `runsOn`/`inside`/`power` ohne Zyklen
- `site` vorhanden oder erbbar; ein ausdrückliches `site` passt zum geerbten
- jede Site hat einen Uplink; kein Uplink, keine Site, kein Owner ohne Verwendung; IPv6-Details eines Uplinks nur mit `ipv6`
- `unlock`: mindestens eine Methode oder ein Rückfall; `threshold` ≤ Zahl der Methoden; `tang` genau dann, wenn `nbde`
- `web` nur bei nicht verwalteten Geräten; `web.gap` Pflicht bei `http: plain`
- `managed` stimmt mit `flake.nix` überein: Jeder Eintrag aus `nixosConfigurations`/`darwinConfigurations` steht hier als managed, und jeder managed-Eintrag hat eine Konfiguration
- `osFamily` steht nicht von Hand an einer Flake-Konfiguration; ein Host mit `openwrt/<id>/uci.nix` hat `openwrt`
- Hardware: `vendor`/`productId`/`serial` nicht bei `vm`/`container`; keine Seriennummer doppelt
- SSH-Keys: Key-Daten passen zum Typ, kein Key bei zwei Geräten
- Interfaces: Netz an der Site des Hosts; `ipv4` braucht ein Netz, `address` je nach Modus, im Präfix, nicht Netz-/Broadcast-Adresse, statisch außerhalb des Pools, je Netz eindeutig; `reserved` braucht `mac` und einen `dhcpServer`; MAC eindeutig und kein Multicast; lokal vergebene MAC nur mit `macLocal` (Provider-VM, Gerät mit fester lokaler MAC), `macLocal` nur bei einer solchen, private WLAN-Adressen gehören nicht ins Inventar; `eui64` braucht eine MAC und keine private WLAN-MAC; `speed`/`connector`/`module` nur bei Ethernet, `wifiStandard` nur bei WLAN; `speed` innerhalb von Anschluss und Standard; `module` nur in einem Käfig, `kind` passend zum Standard, kein Standard bei DAC/AOC
- Netze: Präfix ohne Host-Bits; Pool im Präfix, Start ≤ Ende, nur mit `ipv4` und `dhcpServer`; `dhcpServer` an der Site und mit Interface im Netz; VLAN-ID je Site eindeutig; `ipv6SubnetId` je Site eindeutig und im delegierten Präfix des primären Anschlusses
- Dienste: genau eins von `hosts`/`provider`; `package` nur auf verwalteten Hosts und nicht zusammen mit `version`; kein `core`/`service`-Dienst auf einem `intermittent`-Host; kein Verweis auf sich selbst, nichts zugleich in `dependsOn` und `uses`, keine harte Abhängigkeit von einem weniger kritischen Dienst; `dependsOn`/`via` zyklenfrei; `via` bei `proxy`, nicht bei `loopback`; jeder `fqdn` nur einmal je Port; `backup` nur bei `stateful`, `to` Pflicht bei `restic`/`arq`, optional bei `ha-backup`, sonst nicht, und auf ein `stateful`-Ziel; `contracts` nur mit `provider`
- Verträge: `dueMonth` genau bei `year`; `renews` nicht vor `since`; ein Vertrag, den ein Host, Anschluss oder Dienst nennt, ist mit dessen Anbieter geschlossen (bei einem Host: dem Anbieter seiner Site); kein Anbieter, auf den nichts verweist

```
hosts.app.runsOn: a vm cannot run on nas (kind nas; allowed: hypervisor)
hosts: runsOn/inside/power form a cycle through pve, ups1
hosts.laptop.managed: true, but flake.nix has no configuration of that name
hosts.router.interfaces.lan.ipv4.address: 192.0.2.150 is static but inside the DHCP pool of network lan
networks.lan.vlan: 20 is also used by networks.iot at site home
hosts.router.sshHostKeys[0]: same key as hosts.nas.sshHostKeys[0] - a cloned machine that kept its host key?
services.auth.dependsOn: docs is lab, less critical than this core service - raise it or move it to uses
services.proxy: a core service cannot run on laptop (availability intermittent) - make it lab or move it
services: dependsOn/via form a cycle through notes, proxy
hosts.vps.contracts: isp-fiber is with isp, the site dc with hoster
contracts.vps-plan.cost.dueMonth: required with period year - the month it is charged in
```

**3. Entsperr-Ketten** – siehe [Entsperren](#entsperren):

```
hosts.nas.unlock: never unlocks unattended - none of its Tang servers (vps) comes up without a human
```

**Getrennt davon**, als eigener Check, weil er `.sops.yaml` und alle sops-Dateien des Repos liest: `checks.inventory-sops` (siehe [SSH-Host-Keys](#ssh-host-keys)).

```
hosts.cuckoosegg: host key gives age1z9rt…, .sops.yaml has age1z8uz… - host key changed without sops updatekeys, or a wrong key in inventory.json
```

Das Schema in `inventory.schema.json` deckt nur Stufe 1 ab (ohne Referenzen) und ist für den Editor da; maßgeblich ist die Prüfung (`mkInventory`). Die Fehlermeldungen sind wie der Code englisch.

### Abgeleitete Sicht

`lib.inventory.inventory` (auf der Konsole: `just inventory`) ist das geprüfte Inventar mit allem Abgeleiteten. Jeder Eintrag bekommt seine `id`, dazu:

| Abschnitt | Abgeleitet |
| --- | --- |
| `owners.<id>` | `hosts` – die Hosts, die er administriert |
| `uplinks.<id>` | `sites` – die Sites an diesem Anschluss |
| `sites.<id>` | `hosts` – alles dort, geerbte Sites eingeschlossen |
| `hosts.<id>` | `site` (wirksam, geerbt entlang `runsOn`/`inside`), `osFamily` (bei Flake-Konfigurationen aus dem Flake), `virtual`, `uplinks` (seiner Site, primärer zuerst), `guests`, `contains`, `powers`, `managedBy`, `tangClients`, `upstream` (transitiv, nächster zuerst), `unattendedBoot`, `services` (die darauf laufen) |
| `hosts.<id>.interfaces.<name>` | `name`, `vlan` (aus seinem Netz), `ipv6LinkLocal` (bei `eui64` berechnet, bei fester Adresse wie eingetragen, sonst `null`); in einem Netz mit `ipv6SubnetId` an einem Standort mit `ipv6Ula`: `ipv6Assign`, `ipv6Iid`, `ipv6UlaAddress` – die Interface-ID, die der Host in der ULA und im delegierten Präfix gleichermaßen behält: `eui64` (aus der MAC) bei `linkLocal = "eui64"`, `dhcpv6` (`::<letztes IPv4-Oktett>`) bei einer reservierten Lease mit anderem `linkLocal`, sonst `null` (nixlab#221) |
| `pending` | jede Platzhalter-MAC, die noch ersetzt werden muss, jeder Vertrag ohne `cost`, jeder Host außerhalb des Flakes ohne `osFamily`; `just inventory-test` gibt die Liste aus |
| `gaps` | erlaubt, aber einen Blick wert: `stateful`-Dienste ohne Backup außer Haus, Verträge, auf die nichts verweist; gibt `just inventory-test` aus |
| `services.<id>` | `external` (hat einen `provider`), `sites` (seiner Hosts), `requires` (`dependsOn` + `via`), `upstream` (transitiv über `requires`, nächster zuerst), `upstreamHosts` (seine Hosts, die seines Upstreams und alles, worauf diese laufen, worin sie stecken, woher sie Strom bekommen – die Grundlage für Alert-Abhängigkeiten), `neededBy`, `usedBy`, `backup[].offsite`, `offsiteBackup` |
| `providers.<id>` | `services`, `contracts`, `sites`, `uplinks`, `affects` (was mit ihm ausfällt: Dienste auf Hosts an einer Site, die er betreibt, oder hinter Anschlüssen, die alle seine sind, und alles, was hart von diesen oder seinen eigenen Diensten abhängt), `degrades` (was mit ihm nur eingeschränkt läuft: Dienste, die weder seine eigenen sind noch in `affects` stehen, deren `uses` aber einen seiner Dienste oder einen Dienst aus `affects` nennt), `monthly` (je Währung) |
| `contracts.<id>` | `monthly` (Jahresbetrag durch 12, auf den Cent abgerundet; `null` bei `once` oder ohne Kosten), `covers` (`hosts`, `uplinks`, `services`, die ihn nennen) |
| `costs` | `monthly` – das Lab pro Monat, je Währung; `byMonth` – zwölf Einträge, was in welchem Kalendermonat abgebucht wird (Monatsbeträge jeden Monat, Jahresbeträge in ihrem `dueMonth`). Einmalzahlungen bleiben draußen |
| `networks.<id>` | `interfaces` – jedes Interface darin (`host`, `interface`, `mac`, `address`, `mode`); `reservations` – was der `dhcpServer` per MAC vergeben muss (`host`, `interface`, `mac`, `address`), nach Adresse sortiert; `ipv6SubnetHex` – `ipv6SubnetId` in Hex (OpenWrt `ip6hint`); `ipv6Ula` – das `/64` des Netzes im `ipv6Ula` der Site |

Neben `inventory`: `lib.inventory.knownHosts` (der Wert für `programs.ssh.knownHosts`) und `lib.inventory.knownHostsFile` (dasselbe als known_hosts-Text).

Optionale Felder sind in der abgeleiteten Sicht immer vorhanden: Standardwerte eingesetzt (`criticality`, `availability`, `unlock.threshold`), sonst `null` bzw. `[]`. Wer sie nutzt, braucht nie ein `or`.

Ist das Inventar ungültig, wirft `inventory` mit **allen** Fehlern auf einmal; `lib.inventory.errors` ist die Liste selbst (leer, wenn gültig).

### Software-Sicht

`lib.software.services` (auf der Konsole: `just services`, alles mit `just services --json`) folgt dem `package`-Pfad jedes Dienstes in die Konfigurationen seiner Hosts und meldet, was dort ist – nichts wird eingetragen, nichts gebaut:

| Feld | Bedeutung |
| --- | --- |
| `name`, `version` | Des Pakets (vom ersten Host; `perHost` hat jeden Host) |
| `license` | SPDX-IDs aus `meta.license` |
| `language` | Geschätzt aus dem Bauweg: `goModules` → Go, `cargoDeps` → Rust, die Caches der JS-Builder → JavaScript, ein `dist`-Output → Python, ein C-Compiler im stdenv → C/C++ (`languageGuessed` true), sonst `null` (eine statische Seite) |
| `dependencies` | Direkte Abhängigkeiten, wie das Paket sie angibt (`name`, `version`): Python-Pakete einer Python-Anwendung, Bibliotheken eines C/C++-Programms. Go- und Rust-Module werden in einem Stück geladen und tauchen nicht auf – die SBOM pro Host hat den vollständigen Closure |
| `perHost` | Dasselbe pro Host, ohne Abhängigkeiten – Hosts auf unterschiedlichen Pins unterscheiden sich hier |

`checks.inventory-packages` schlägt fehl, wenn ein `package`-Pfad auf einem der Hosts des Dienstes zu keinem Paket führt (umbenannte Option, Host hat den Dienst verloren). Anders als die übrigen Inventar-Checks wertet er die Hosts aus und gehört deshalb nicht zu `just inventory-test`.

**SBOM pro Host.** `just sbom [host …]` (ohne Hosts: jeder verwaltete Host) schreibt den vollständigen Laufzeit-Closure dessen, was ein Host betreibt – `/run/current-system` – als CycloneDX (`sbom/<host>.cdx.json`), SPDX und CSV, erzeugt von sbomnix. Es läuft dort, wo das System ist: auf gusto selbst, auf den anderen über das Mesh, gepinnt auf das eigene nixpkgs des Hosts (der erste Lauf holt es dort, etwa 180 MB, bis zur nächsten GC); ein Linux-System lässt sich auf dem Mac nicht lesen. `sbom/` ist von git ignoriert – die Dateien ändern sich mit jedem Upgrade. Nicht enthalten: nixpkgs-Metadaten wie Lizenzen (die hat sbomnix nur bei einem Flake-Verweis, nicht bei einem laufenden System – die Lizenzen der Dienste stehen in der Software-Sicht) und die Go- und Rust-Module innerhalb eines Pakets.

### Beispiele

Die Beispiele sind das Testinventar aus `tests/inventory.nix` des Inputs, als JSON geschrieben. Es deckt jedes Feld und jede Beziehung ab.

**Gemietete VM** – virtuell, der Hypervisor des Anbieters steht nicht im Inventar:

```json
"vps": { "kind": "vm", "site": "dc", "owner": "lab", "managed": true, "criticality": "core" }
```

**VM auf dem Hypervisor anderer, der an einer USV hängt** – `site` wird von `pve` geerbt:

```json
"pve":  { "kind": "hypervisor", "site": "home", "owner": "club", "managed": false, "power": "ups1" },
"ups1": { "kind": "ups", "site": "home", "owner": "lab", "managed": false },
"app":  { "kind": "vm", "runsOn": "pve", "owner": "lab", "managed": true,
          "unlock": { "methods": ["nbde"], "tang": ["nas"] } }
```

Abgeleitet für `app`: `site` = `home`, `upstream` = `["pve", "ups1"]`, `unattendedBoot` = `true` (über die Kette app → nas → vps).

**NAS mit TPM und Tang gemeinsam, darin eine PCIe-KVM-Karte:**

```json
"nas": { "kind": "nas", "vendor": "Example Corp", "model": "Example NAS", "productId": "EX-1000",
         "serial": "NAS0001", "site": "home", "owner": "lab", "managed": true,
         "unlock": { "methods": ["tpm", "nbde"], "threshold": 2, "tang": ["vps"] } },
"kvmcard": { "kind": "kvm", "inside": "nas", "power": "nas", "manages": ["nas"],
             "owner": "lab", "managed": false }
```

Abgeleitet für `nas`: `contains`, `powers` und `managedBy` = `["kvmcard"]`, `tangClients` = `["app"]`.

**Laptop** – offline ist normal, nur ein Mensch entsperrt:

```json
"laptop": { "kind": "laptop", "site": "home", "owner": "lab", "managed": true,
            "availability": "intermittent", "unlock": { "methods": [], "fallback": "console" } }
```

**Netze, eine Reservierung und ein Router** – der Router vergibt die Adresse von `nas` per MAC; seine eigene ist statisch, außerhalb des Pools:

```json
"networks": {
  "lan": { "name": "Home LAN", "site": "home", "ipv4": "192.0.2.0/24", "ipv6": "2001:db8:1::/64",
           "dhcpServer": "router", "dhcpPool": { "start": "192.0.2.100", "end": "192.0.2.199" } },
  "iot": { "name": "IoT", "site": "home", "vlan": 20, "ipv4": "198.51.100.0/24" }
},
"router": { "kind": "router", "site": "home", "owner": "lab", "managed": false,
            "sshHostKeys": ["ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI…"],
            "interfaces": { "lan": { "network": "lan", "ipv4": { "mode": "static", "address": "192.0.2.1" } } } }
```

Abgeleitet: `networks.lan.reservations` = `nas/eno1` (192.0.2.10) und `app/ens18` (192.0.2.11); `nas.interfaces.eno1.ipv6LinkLocal` = `fe80::5054:ff:fe12:3456`, sein `ipv6Iid` = `5054:ff:fe12:3456`; known_hosts-Namen für `nas` = `nas`, `nas.peer.example`, `192.0.2.10`.

**Site mit Hauptanschluss und LTE-Backup:**

```json
"uplinks": {
  "fiber-home": { "provider": "isp", "contracts": ["isp-fiber"], "asn": 64496, "medium": "fiber",
                  "bandwidth": { "down": 1000, "up": 500 }, "ipv4": "cgnat", "ipv6": true },
  "lte-backup": { "medium": "lte" }
},
"sites": {
  "home": { "city": "Exampletown", "kind": "residential", "uplinks": ["fiber-home", "lte-backup"] }
}
```

**Ein Anbieter mit zwei Verträgen an einer VM, der jährliche im März fällig:**

```json
"providers": { "hoster": { "name": "Example Hosting", "url": "https://hosting.example" } },
"contracts": {
  "vps-plan": { "provider": "hoster", "product": "VPS M", "since": "2025-03-01", "renews": "2027-03-01",
                "cost": { "amount": 12000, "currency": "EUR", "period": "year", "dueMonth": 3 } },
  "vps-ipv4": { "provider": "hoster", "cost": { "amount": 150, "currency": "EUR", "period": "month" } }
},
"vps": { "kind": "vm", "site": "dc", "contracts": ["vps-plan", "vps-ipv4"], … }
```

Abgeleitet: `contracts.vps-plan.monthly` = `1000`, `providers.hoster.monthly` = `{"EUR": 1150}`; in `costs.byMonth` trägt der März die 120,00.

**Dienste: ein Login, ein Reverse-Proxy, etwas dahinter, ein Backup-Ziel und Mail von außen:**

```json
"auth":    { "name": "Login", "hosts": ["vps"], "criticality": "core", "package": "services.auth.package",
             "endpoints": [{ "fqdn": "auth.example.org", "exposure": "public" }], "uses": ["mail"],
             "data": "stateful", "backup": [{ "method": "restic", "to": "storage" }] },
"proxy":   { "name": "Reverse proxy", "hosts": ["vps"], "criticality": "core", "data": "stateless", … },
"docs":    { "name": "Docs", "hosts": ["app", "nas"], "criticality": "lab", "uses": ["auth"], "data": "stateless",
             "endpoints": [{ "fqdn": "docs.example.org", "exposure": "proxy", "via": "proxy" }] },
"notes":   { "name": "Notes", "hosts": ["app"], "dependsOn": ["auth"], "data": "stateful",
             "backup": [{ "method": "pgdump" }, { "method": "restic", "to": "storage" }] },
"storage": { "name": "S3", "hosts": ["nas"], "version": "2.1", "data": "stateful", "backup": [{ "method": "btrbk" }] },
"mail":    { "name": "Mail", "provider": "mail", "contracts": ["mail-plan"], "data": "stateful" }
```

Abgeleitet: `docs.upstreamHosts` = `app, nas, pve, ups1, vps`; `auth.neededBy` = `notes`, `auth.usedBy` = `docs`; `providers.mail.degrades` = `auth`; `gaps` nennt `storage` (nur btrbk auf der eigenen Platte).

**Woanders lesen.** In Nix liest eine weitere Flake-Ausgabe `self.lib.inventory`; jeder Host und seine Module bekommen denselben validierten Wert als Modul-Argument `inventory` – nie `builtins.readFile` auf `inventory.json` (`checks.inventory-direct-reads`):

```nix
self.lib.inventory.inventory.hosts.app.upstream   # Flake-Ausgabe: [ "pve" "ups1" ]
{ inventory, ... }: { … inventory.hosts.app.upstream … }   # Host oder Modul
```

In OpenTofu – die Rohdaten, ohne abgeleitete Werte und ohne Prüfung (die bleibt bei `nix flake check`):

```hcl
locals {
  inventory = jsondecode(file("${path.module}/../../inventory.json"))
  servers   = [for id, h in local.inventory.hosts : id if h.managed]
}
```

### Tests

`tests/inventory.nix` des Inputs enthält ein vollständiges, erfundenes Inventar (die Beispiele oben) und einen Fall je Regel; `tests/inventory-lab.nix` ergänzt die des Labs. Jeder Fall ändert genau eine Sache und nennt die erwarteten Fehler – exakter Wortlaut und Reihenfolge – oder, bei gültigen Varianten, Werte der abgeleiteten Sicht. Ein Fall schlägt auch fehl, wenn ein kaputtes Inventar `.inventory` nicht werfen lässt.

| Gruppe | Deckt ab |
| --- | --- |
| gültig | Basisinventar mit allen abgeleiteten Werten; Container auf einer VM; Tang-Schleife durch `threshold` 1 aufgelöst; Flake-Abgleich abgeschaltet |
| Uplinks | IPv6-Präfixlänge außerhalb des Bereichs, IPv6-Details ohne IPv6 |
| Struktur | Unbekannter/fehlender Top-Level-Schlüssel, Tippfehler im Feldnamen, Enum, Pflichtfeld, Typ, Mindestwert, Referenz ins Leere und in den falschen Abschnitt, ungültige ID, Duplikate |
| Regeln | `runsOn` auf Nicht-Virtuellem und auf falscher Art, `runsOn` + `inside`, `manages` außerhalb eines KVM und auf sich selbst, Selbstbezug, Zyklus, fehlende/nicht erbbare/widersprüchliche `site`, Site ohne Uplink, unbenutzte Einträge, Inventar ≠ Flake |
| Entsperren | Kein Weg zum Entsperren, `threshold` zu hoch oder ohne Methoden, `nbde` ohne `tang` und umgekehrt, eigener Tang-Server, Tang-Schleife, Tang-Server, der auf einen Menschen wartet |
| Betriebssystem | Wert mit Version, von Hand an einer Flake-Konfiguration, noch unbekannt (`pending`); aus dem Flake gelesener Wert |
| Hardware | `vendor`/`serial` bei einer VM, `model` bei einer VM erlaubt, Seriennummer doppelt; abgeleitete Hardware-Felder und Standardwerte |
| SSH-Keys | Falsches Format, mit Kommentar, Key-Daten eines anderen Typs, derselbe Key bei zwei Hosts; abgeleitete known_hosts-Einträge und -Datei |
| Interfaces | MAC-Format, Interface-Name, Link-Local-Wert, MAC doppelt, Multicast-MAC, `eui64` aus privater WLAN-MAC und ohne MAC, Netz an anderer Site, `ipv4` ohne Netz, Adresse je Modus, reserviert ohne MAC oder DHCP-Server, Adresse außerhalb/Broadcast/im Pool/ohne Präfix/doppelt; abgeleitetes Link-Local (EUI-64 einer QEMU-MAC, fest, zufällig) und VLAN |
| Netze | Präfix-Format, VLAN-Bereich und Duplikat je Site (dieselbe ID an anderer Site erlaubt), Host-Bits, Pool außerhalb/rückwärts/ohne Server, DHCP-Server ohne Interface oder an anderer Site, Subnetz-ID außerhalb des delegierten Präfixes und doppelt je Site, ULA-Format; abgeleitete Reservierungen, Subnetz-Hex und ULA-`/64` |
| Dienste | Weder/beides von `hosts` und `provider`, leere `hosts`, `package` mit `version`/ohne Hosts/auf nicht verwaltetem Host, kritischer Dienst auf einem zeitweise erreichbaren Host (ein `lab`-Dienst erlaubt), Selbstverweise, `uses` doppelt zu `dependsOn`, schwächere harte Abhängigkeit, Zyklen über `dependsOn` und `via`, Endpoint-Regeln und doppelte Namen, Domain-Format, alle Backup-Regeln; abgeleitete Abhängigkeiten, Upstream-Hosts, Backups außer Haus, `gaps` |
| Anbieter, Verträge | Vertrag mit falschem Anbieter an Host, Anschluss und Dienst, an einem Anschluss ohne Anbieter, an einem Dienst auf Hosts; `dueMonth`, `renews` vor `since`, Betrag nicht in ganzen Cent, Datumsformat; ungenutzter und unbekannter Anbieter; abgeleitete Summen je Währung und Monat, `pending` bei fehlenden Kosten |

```
just inventory-test
```

baut `checks.<system>.inventory` (die echte Datei ist gültig), `inventory-tests` (alle Fälle bestehen), `inventory-schema` (Schema aktuell), `inventory-diagram` (das [Schema-Diagramm](#alle-felder-auf-einen-blick) aktuell) und `inventory-sops` (installierte Hosts ↔ `&<host>-pq` in `.sops.yaml`, nur PQ-Empfänger). Bei einem Fehler listet die Meldung jeden fehlgeschlagenen Fall mit „want“ und „got“.

**Eine neue Regel** bekommt im selben Commit einen Fall: in `base` mit `set`/`del` genau eine Sache ändern, die exakte Meldung eintragen. **Geänderter Wortlaut** einer Meldung lässt die Tests fehlschlagen – Fall und diese Seite zusammen anpassen.

### Abläufe

| Was | Schritte |
| --- | --- |
| Neuer Host / neues Gerät | Eintrag in `inventory.json` (bei einem Flake-Host `"managed": true` – sonst schlägt `nix flake check` ohnehin fehl; sonst `osFamily`), `just inventory-collect`, `network`/`ipv4` von Hand, `just inventory-test` |
| Host-Key geändert (Neuinstallation) | `just inventory-collect --force <host>`, `.sops.yaml` + `sops updatekeys` (siehe [Schlüssel rotieren](#schlüssel-rotieren)), deployen, `just known-hosts` |
| Neue DHCP-Reservierung | Interface mit `mac`, `network`, `ipv4.mode: reserved` + `address`; die Liste für den Router: `networks.<id>.reservations` in `just inventory` |
| Details eines Anschlusses nachtragen | Felder in `uplinks.<id>`, sonst nichts zu tun |
| Neuer Dienst | Eintrag in `services` mit `hosts` (und `package` auf verwaltetem Host) oder `provider`, `endpoints`, `dependsOn`/`uses`, `data`, `backup`; `just inventory-test` – ein fehlendes Backup außer Haus erscheint unter „worth a look“ |
| Neuer Vertrag | Eintrag in `contracts`, die ID in `contracts` des Hosts, Anschlusses oder Dienstes, den er bezahlt; Kunden-/Vertragsnummer in `inventory.secrets.yaml` (`sops inventory.secrets.yaml`) |
| Neues Feld oder neue Geräteart | Ein Feld nur fürs Lab: `extraSpec` in `lib/inventory-lab.nix`, ein Fall in `tests/inventory-lab.nix`. Ein allgemeines: in [nixos-homelab-inventory](https://github.com/tioan/nixos-homelab-inventory) (`lib/inventory.nix`, ein Testfall, `examples/inventory.json`, wenn das Beispiel der [Schema-Seite](#inventar-schema) es zeigen soll), ein neuer Tag, `just bump homelab-inventory`. Danach `just inventory-schema` und `just inventory-diagram`, diese Seite (de/en) |
| Ansehen | `just inventory` |

Weiter mit: [Inventar-Schema](#inventar-schema).

## Inventar-Schema

`inventory.json` folgt einem festen Format: neun Abschnitte, jeder ein Objekt aus Einträgen mit ID als Schlüssel, jedes Feld mit einem Typ, manche davon Verweise in einen anderen Abschnitt. Diese Seite ist die vollständige Referenz dieses Formats – jedes Feld mit Typ, ob es Pflicht ist, seinem Standardwert und seiner Bedeutung, ein Beispiel pro Abschnitt und ein ganzes Beispiel-Inventar. *Wozu* das Inventar da ist, wie es geprüft wird und was daraus abgeleitet wird, steht unter [Inventar](#inventar).

Das Format ist an genau einer Stelle definiert, in `spec` von `mkInventory` (Input `homelab-inventory`) plus den Lab-Feldern in `lib/inventory-lab.nix`. Alles auf dieser Seite, was ein Feld beschreibt, wird daraus erzeugt und kann deshalb nicht von dem abweichen, was die Prüfung tatsächlich prüft:

| Erzeugt | Aus | Aktuell gehalten durch |
| --- | --- | --- |
| `inventory.schema.json` – JSON Schema für den Editor | `spec` | `just inventory-schema`, `checks.inventory-schema` |
| Die Feldtabellen unten | `inventory.schema.json` | den Doku-Build (`docs/gen-reference.py`) |
| Das Diagramm aller Felder | `spec` | `just inventory-diagram`, `checks.inventory-diagram` |
| Die Beispiele unten | [`examples/inventory.json`](https://github.com/tioan/nixos-homelab-inventory/blob/v0.1.0/examples/inventory.json) des Inputs | den Doku-Build; ein Test des Inputs hält die Datei gültig |

Die Feldbeschreibungen in den Tabellen sind englisch – sie stehen so im Schema und erscheinen genauso als Hover-Hilfe im Editor.

### Überblick

Die Pfeile zeigen von dem Feld, das den Verweis enthält, auf den Abschnitt, den es nennt. Verweise eines Abschnitts auf sich selbst stehen in seinem Kasten (↺). Jeder Kasten führt zu seinem Abschnitt weiter unten.

<figure class="nx-diagram">
<svg viewBox="0 0 680 416" role="img" aria-label="Acht der neun Abschnitte von inventory.json (overlays ist nicht abgebildet) und die Felder, die von einem auf einen anderen verweisen" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-purple rect{fill:#eeedfe;stroke:#534ab7}.nx-purple .nx-t{fill:#26215c}.nx-purple .nx-s{fill:#534ab7}.nx-coral rect{fill:#faece7;stroke:#993c1d}.nx-coral .nx-t{fill:#4a1b0c}.nx-coral .nx-s{fill:#993c1d}</style>
<path class="nx-line" d="M260 48 H180"/><path class="nx-line" d="M186 44 L180 48 L186 52"/>
<text class="nx-s" x="220" y="42" text-anchor="middle">owner</text>
<path class="nx-line" d="M500 40 H420"/><path class="nx-line" d="M426 36 L420 40 L426 44"/>
<text class="nx-s" x="460" y="34" text-anchor="middle">hosts[]</text>
<path class="nx-line" d="M420 66 H450 V198 H500"/><path class="nx-line" d="M494 194 L500 198 L494 202"/>
<text class="nx-s" x="456" y="130" text-anchor="start">contracts[]</text>
<path class="nx-line" d="M340 76 V170"/><path class="nx-line" d="M336 164 L340 170 L344 164"/>
<text class="nx-s" x="346" y="128" text-anchor="start">site</text>
<path class="nx-line" d="M290 76 V130 H120 V170"/><path class="nx-line" d="M116 164 L120 170 L124 164"/>
<text class="nx-s" x="205" y="147" text-anchor="middle">interfaces.*.network</text>
<path class="nx-line" d="M80 170 V110 H275 V76"/><path class="nx-line" d="M271 82 L275 76 L279 82"/>
<text class="nx-s" x="178" y="104" text-anchor="middle">dhcpServer</text>
<path class="nx-line" d="M180 198 H260"/><path class="nx-line" d="M254 194 L260 198 L254 202"/>
<text class="nx-s" x="220" y="192" text-anchor="middle">site</text>
<path class="nx-line" d="M300 226 V270 H100 V320"/><path class="nx-line" d="M96 314 L100 320 L104 314"/>
<text class="nx-s" x="200" y="264" text-anchor="middle">uplinks[]</text>
<path class="nx-line" d="M340 226 V320"/><path class="nx-line" d="M336 314 L340 320 L344 314"/>
<text class="nx-s" x="346" y="290" text-anchor="start">provider</text>
<path class="nx-line" d="M180 348 H260"/><path class="nx-line" d="M254 344 L260 348 L254 352"/>
<text class="nx-s" x="220" y="342" text-anchor="middle">provider</text>
<path class="nx-line" d="M580 226 V348 H420"/><path class="nx-line" d="M426 344 L420 348 L426 352"/>
<text class="nx-s" x="574" y="290" text-anchor="end">provider</text>
<path class="nx-line" d="M560 76 V170"/><path class="nx-line" d="M556 164 L560 170 L564 164"/>
<text class="nx-s" x="566" y="128" text-anchor="start">contracts[]</text>
<path class="nx-line" d="M660 48 H670 V364 H420"/><path class="nx-line" d="M426 360 L420 364 L426 368"/>
<text class="nx-s" x="540" y="380" text-anchor="middle">provider</text>
<path class="nx-line" d="M100 376 V400 H610 V226"/><path class="nx-line" d="M606 232 L610 226 L614 232"/>
<text class="nx-s" x="360" y="395" text-anchor="middle">contracts[]</text>
<a data-target="owners" tabindex="0" role="link" class="nx-gray"><rect x="20" y="20" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="100" y="44" text-anchor="middle">owners</text><text class="nx-s" x="100" y="62" text-anchor="middle">wer administriert</text></a>
<a data-target="hosts" tabindex="0" role="link" class="nx-gray"><rect x="260" y="20" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="44" text-anchor="middle">hosts</text><text class="nx-s" x="340" y="62" text-anchor="middle">↺ runsOn, power …</text></a>
<a data-target="services" tabindex="0" role="link" class="nx-purple"><rect x="500" y="20" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="580" y="44" text-anchor="middle">services</text><text class="nx-s" x="580" y="62" text-anchor="middle">↺ dependsOn, uses …</text></a>
<a data-target="networks" tabindex="0" role="link" class="nx-gray"><rect x="20" y="170" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="100" y="194" text-anchor="middle">networks</text><text class="nx-s" x="100" y="212" text-anchor="middle">Layer 2 + Präfix</text></a>
<a data-target="sites" tabindex="0" role="link" class="nx-gray"><rect x="260" y="170" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="194" text-anchor="middle">sites</text><text class="nx-s" x="340" y="212" text-anchor="middle">wo etwas steht</text></a>
<a data-target="contracts" tabindex="0" role="link" class="nx-coral"><rect x="500" y="170" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="580" y="194" text-anchor="middle">contracts</text><text class="nx-s" x="580" y="212" text-anchor="middle">was bezahlt wird</text></a>
<a data-target="uplinks" tabindex="0" role="link" class="nx-gray"><rect x="20" y="320" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="100" y="344" text-anchor="middle">uplinks</text><text class="nx-s" x="100" y="362" text-anchor="middle">Internetanschlüsse</text></a>
<a data-target="providers" tabindex="0" role="link" class="nx-coral"><rect x="260" y="320" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="344" text-anchor="middle">providers</text><text class="nx-s" x="340" y="362" text-anchor="middle">Firmen, Vereine</text></a>
</svg>
</figure>

### Alle Felder auf einen Blick

Jeder Abschnitt mit allen Feldern – **fett** sind Pflichtfelder, verschachtelte Objekte ausgeschrieben (`unlock.methods`, `endpoints[].fqdn`, `interfaces.<name>.mac`), und jedes Verweisfeld hat seinen Pfeil (Verweise innerhalb eines Abschnitts nur in der Typspalte: `→ hosts`).

<figure class="nx-diagram nx-diagram-wide">
<svg
 viewBox="0.00 0.00 1389.00 1527.00" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
<g id="graph0" class="graph" transform="scale(1 1) rotate(0) translate(4 1522.61)">
<title>inventory</title>
<g id="node1" class="node">
<title>contracts</title>
<polygon fill="#f1efe8" stroke="none" points="1243.75,-845.11 1110.75,-845.11 1110.75,-612.61 1243.75,-612.61 1243.75,-845.11"/>
<polygon fill="#f1efe8" stroke="none" points="1110.75,-612.61 1110.75,-845.11 1243.75,-845.11 1243.75,-612.61 1110.75,-612.61"/>
<g id="a_node1_0"><a data-target="contracts" tabindex="0" role="link"><title>contracts</title>
<polygon fill="#d3d1c7" stroke="none" points="1110.75,-825.86 1110.75,-845.11 1243.75,-845.11 1243.75,-825.86 1110.75,-825.86"/>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-825.86 1110.75,-845.11 1243.75,-845.11 1243.75,-825.86 1110.75,-825.86"/>
<text xml:space="preserve" text-anchor="start" x="1155.88" y="-832.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">contracts</text>
</a>
</g>
<g id="a_node1_1"><a data-target="contracts-cost" tabindex="0" role="link"><title>contracts.cost</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-806.61 1110.75,-825.86 1183.25,-825.86 1183.25,-806.61 1110.75,-806.61"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-813.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">cost</text>
</a>
</g>
<g id="a_node1_2"><a data-target="contracts-cost" tabindex="0" role="link"><title>contracts.cost</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-806.61 1183.25,-825.86 1243.75,-825.86 1243.75,-806.61 1183.25,-806.61"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-813.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node1_3"><a data-target="contracts-cost-amount" tabindex="0" role="link"><title>contracts.cost.amount</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-787.36 1110.75,-806.61 1183.25,-806.61 1183.25,-787.36 1110.75,-787.36"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-794.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">cost.amount</text>
</a>
</g>
<g id="a_node1_4"><a data-target="contracts-cost-amount" tabindex="0" role="link"><title>contracts.cost.amount</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-787.36 1183.25,-806.61 1243.75,-806.61 1243.75,-787.36 1183.25,-787.36"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-794.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node1_5"><a data-target="contracts-cost-currency" tabindex="0" role="link"><title>contracts.cost.currency</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-768.11 1110.75,-787.36 1183.25,-787.36 1183.25,-768.11 1110.75,-768.11"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-774.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">cost.currency</text>
</a>
</g>
<g id="a_node1_6"><a data-target="contracts-cost-currency" tabindex="0" role="link"><title>contracts.cost.currency</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-768.11 1183.25,-787.36 1243.75,-787.36 1243.75,-768.11 1183.25,-768.11"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-775.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node1_7"><a data-target="contracts-cost-duemonth" tabindex="0" role="link"><title>contracts.cost.dueMonth</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-748.86 1110.75,-768.11 1183.25,-768.11 1183.25,-748.86 1110.75,-748.86"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-755.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">cost.dueMonth</text>
</a>
</g>
<g id="a_node1_8"><a data-target="contracts-cost-duemonth" tabindex="0" role="link"><title>contracts.cost.dueMonth</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-748.86 1183.25,-768.11 1243.75,-768.11 1243.75,-748.86 1183.25,-748.86"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-755.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node1_9"><a data-target="contracts-cost-period" tabindex="0" role="link"><title>contracts.cost.period</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-729.61 1110.75,-748.86 1183.25,-748.86 1183.25,-729.61 1110.75,-729.61"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-736.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">cost.period</text>
</a>
</g>
<g id="a_node1_10"><a data-target="contracts-cost-period" tabindex="0" role="link"><title>contracts.cost.period</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-729.61 1183.25,-748.86 1243.75,-748.86 1243.75,-729.61 1183.25,-729.61"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-736.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node1_11"><a data-target="contracts-note" tabindex="0" role="link"><title>contracts.note</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-710.36 1110.75,-729.61 1183.25,-729.61 1183.25,-710.36 1110.75,-710.36"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-717.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node1_12"><a data-target="contracts-note" tabindex="0" role="link"><title>contracts.note</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-710.36 1183.25,-729.61 1243.75,-729.61 1243.75,-710.36 1183.25,-710.36"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-717.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node1_13"><a data-target="contracts-notice" tabindex="0" role="link"><title>contracts.notice</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-691.11 1110.75,-710.36 1183.25,-710.36 1183.25,-691.11 1110.75,-691.11"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-698.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">notice</text>
</a>
</g>
<g id="a_node1_14"><a data-target="contracts-notice" tabindex="0" role="link"><title>contracts.notice</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-691.11 1183.25,-710.36 1243.75,-710.36 1243.75,-691.11 1183.25,-691.11"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-698.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node1_15"><a data-target="contracts-product" tabindex="0" role="link"><title>contracts.product</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-671.86 1110.75,-691.11 1183.25,-691.11 1183.25,-671.86 1110.75,-671.86"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-678.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">product</text>
</a>
</g>
<g id="a_node1_16"><a data-target="contracts-product" tabindex="0" role="link"><title>contracts.product</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-671.86 1183.25,-691.11 1243.75,-691.11 1243.75,-671.86 1183.25,-671.86"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-678.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node1_17"><a data-target="contracts-provider" tabindex="0" role="link"><title>contracts.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-651.11 1110.75,-671.86 1183.25,-671.86 1183.25,-651.11 1110.75,-651.11"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-658.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">provider</text>
</a>
</g>
<g id="a_node1_18"><a data-target="contracts-provider" tabindex="0" role="link"><title>contracts.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-651.11 1183.25,-671.86 1243.75,-671.86 1243.75,-651.11 1183.25,-651.11"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-658.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ providers</text>
</a>
</g>
<g id="a_node1_19"><a data-target="contracts-renews" tabindex="0" role="link"><title>contracts.renews</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-631.86 1110.75,-651.11 1183.25,-651.11 1183.25,-631.86 1110.75,-631.86"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-638.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">renews</text>
</a>
</g>
<g id="a_node1_20"><a data-target="contracts-renews" tabindex="0" role="link"><title>contracts.renews</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-631.86 1183.25,-651.11 1243.75,-651.11 1243.75,-631.86 1183.25,-631.86"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-638.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node1_21"><a data-target="contracts-since" tabindex="0" role="link"><title>contracts.since</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-612.61 1110.75,-631.86 1183.25,-631.86 1183.25,-612.61 1110.75,-612.61"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-619.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">since</text>
</a>
</g>
<g id="a_node1_22"><a data-target="contracts-since" tabindex="0" role="link"><title>contracts.since</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-612.61 1183.25,-631.86 1243.75,-631.86 1243.75,-612.61 1183.25,-612.61"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-619.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
</g>
<g id="node6" class="node">
<title>providers</title>
<polygon fill="#f1efe8" stroke="none" points="1381,-443.99 1308.75,-443.99 1308.75,-347.74 1381,-347.74 1381,-443.99"/>
<polygon fill="#f1efe8" stroke="none" points="1308.75,-347.74 1308.75,-443.99 1381,-443.99 1381,-347.74 1308.75,-347.74"/>
<g id="a_node6_23"><a data-target="providers" tabindex="0" role="link"><title>providers</title>
<polygon fill="#d3d1c7" stroke="none" points="1308.75,-424.74 1308.75,-443.99 1381,-443.99 1381,-424.74 1308.75,-424.74"/>
<polygon fill="none" stroke="#b4b2a9" points="1308.75,-424.74 1308.75,-443.99 1381,-443.99 1381,-424.74 1308.75,-424.74"/>
<text xml:space="preserve" text-anchor="start" x="1322.75" y="-431.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">providers</text>
</a>
</g>
<g id="a_node6_24"><a data-target="providers-contact" tabindex="0" role="link"><title>providers.contact</title>
<polygon fill="none" stroke="#b4b2a9" points="1308.75,-405.49 1308.75,-424.74 1349,-424.74 1349,-405.49 1308.75,-405.49"/>
<text xml:space="preserve" text-anchor="start" x="1312.75" y="-412.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">contact</text>
</a>
</g>
<g id="a_node6_25"><a data-target="providers-contact" tabindex="0" role="link"><title>providers.contact</title>
<polygon fill="none" stroke="#b4b2a9" points="1349,-405.49 1349,-424.74 1381,-424.74 1381,-405.49 1349,-405.49"/>
<text xml:space="preserve" text-anchor="start" x="1353" y="-412.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node6_26"><a data-target="providers-name" tabindex="0" role="link"><title>providers.name</title>
<polygon fill="none" stroke="#b4b2a9" points="1308.75,-386.24 1308.75,-405.49 1349,-405.49 1349,-386.24 1308.75,-386.24"/>
<text xml:space="preserve" text-anchor="start" x="1312.75" y="-392.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">name</text>
</a>
</g>
<g id="a_node6_27"><a data-target="providers-name" tabindex="0" role="link"><title>providers.name</title>
<polygon fill="none" stroke="#b4b2a9" points="1349,-386.24 1349,-405.49 1381,-405.49 1381,-386.24 1349,-386.24"/>
<text xml:space="preserve" text-anchor="start" x="1353" y="-393.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node6_28"><a data-target="providers-note" tabindex="0" role="link"><title>providers.note</title>
<polygon fill="none" stroke="#b4b2a9" points="1308.75,-366.99 1308.75,-386.24 1349,-386.24 1349,-366.99 1308.75,-366.99"/>
<text xml:space="preserve" text-anchor="start" x="1312.75" y="-373.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node6_29"><a data-target="providers-note" tabindex="0" role="link"><title>providers.note</title>
<polygon fill="none" stroke="#b4b2a9" points="1349,-366.99 1349,-386.24 1381,-386.24 1381,-366.99 1349,-366.99"/>
<text xml:space="preserve" text-anchor="start" x="1353" y="-373.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node6_30"><a data-target="providers-url" tabindex="0" role="link"><title>providers.url</title>
<polygon fill="none" stroke="#b4b2a9" points="1308.75,-347.74 1308.75,-366.99 1349,-366.99 1349,-347.74 1308.75,-347.74"/>
<text xml:space="preserve" text-anchor="start" x="1312.75" y="-354.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">url</text>
</a>
</g>
<g id="a_node6_31"><a data-target="providers-url" tabindex="0" role="link"><title>providers.url</title>
<polygon fill="none" stroke="#b4b2a9" points="1349,-347.74 1349,-366.99 1381,-366.99 1381,-347.74 1349,-347.74"/>
<text xml:space="preserve" text-anchor="start" x="1353" y="-354.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
</g>
<g id="edge1" class="edge">
<title>contracts:e&#45;&gt;providers:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M1243.75,-661.49C1346.08,-661.49 1210.95,-445.75 1301.23,-434.8"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1301.22,-436.9 1307.09,-434.46 1300.98,-432.71 1301.22,-436.9"/>
</g>
<g id="node2" class="node">
<title>hosts</title>
<polygon fill="#f1efe8" stroke="none" points="474.25,-1103.49 239.25,-1103.49 239.25,-68.24 474.25,-68.24 474.25,-1103.49"/>
<polygon fill="#f1efe8" stroke="none" points="239.25,-68.24 239.25,-1103.49 474.25,-1103.49 474.25,-68.24 239.25,-68.24"/>
<g id="a_node2_32"><a data-target="hosts" tabindex="0" role="link"><title>hosts</title>
<polygon fill="#d3d1c7" stroke="none" points="239.25,-1084.24 239.25,-1103.49 474.25,-1103.49 474.25,-1084.24 239.25,-1084.24"/>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-1084.24 239.25,-1103.49 474.25,-1103.49 474.25,-1084.24 239.25,-1084.24"/>
<text xml:space="preserve" text-anchor="start" x="344" y="-1090.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">hosts</text>
</a>
</g>
<g id="a_node2_33"><a data-target="hosts-availability" tabindex="0" role="link"><title>hosts.availability</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-1064.99 239.25,-1084.24 404,-1084.24 404,-1064.99 239.25,-1064.99"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-1071.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">availability</text>
</a>
</g>
<g id="a_node2_34"><a data-target="hosts-availability" tabindex="0" role="link"><title>hosts.availability</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-1064.99 404,-1084.24 474.25,-1084.24 474.25,-1064.99 404,-1064.99"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-1071.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_35"><a data-target="hosts-contracts" tabindex="0" role="link"><title>hosts.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-1044.24 239.25,-1064.99 404,-1064.99 404,-1044.24 239.25,-1044.24"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-1051.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">contracts</text>
</a>
</g>
<g id="a_node2_36"><a data-target="hosts-contracts" tabindex="0" role="link"><title>hosts.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-1044.24 404,-1064.99 474.25,-1064.99 474.25,-1044.24 404,-1044.24"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-1051.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ contracts]</text>
</a>
</g>
<g id="a_node2_37"><a data-target="hosts-criticality" tabindex="0" role="link"><title>hosts.criticality</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-1024.99 239.25,-1044.24 404,-1044.24 404,-1024.99 239.25,-1024.99"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-1031.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">criticality</text>
</a>
</g>
<g id="a_node2_38"><a data-target="hosts-criticality" tabindex="0" role="link"><title>hosts.criticality</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-1024.99 404,-1044.24 474.25,-1044.24 474.25,-1024.99 404,-1024.99"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-1031.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_39"><a data-target="hosts-description" tabindex="0" role="link"><title>hosts.description</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-1005.74 239.25,-1024.99 404,-1024.99 404,-1005.74 239.25,-1005.74"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-1012.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">description</text>
</a>
</g>
<g id="a_node2_40"><a data-target="hosts-description" tabindex="0" role="link"><title>hosts.description</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-1005.74 404,-1024.99 474.25,-1024.99 474.25,-1005.74 404,-1005.74"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-1012.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_41"><a data-target="hosts-dnsgroup" tabindex="0" role="link"><title>hosts.dnsGroup</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-986.49 239.25,-1005.74 404,-1005.74 404,-986.49 239.25,-986.49"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-993.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">dnsGroup</text>
</a>
</g>
<g id="a_node2_42"><a data-target="hosts-dnsgroup" tabindex="0" role="link"><title>hosts.dnsGroup</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-986.49 404,-1005.74 474.25,-1005.74 474.25,-986.49 404,-986.49"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-993.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_43"><a data-target="hosts-inside" tabindex="0" role="link"><title>hosts.inside</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-965.74 239.25,-986.49 404,-986.49 404,-965.74 239.25,-965.74"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-973.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">inside</text>
</a>
</g>
<g id="a_node2_44"><a data-target="hosts-inside" tabindex="0" role="link"><title>hosts.inside</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-965.74 404,-986.49 474.25,-986.49 474.25,-965.74 404,-965.74"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-972.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ hosts</text>
</a>
</g>
<g id="a_node2_45"><a data-target="hosts-interfaces" tabindex="0" role="link"><title>hosts.interfaces</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-946.49 239.25,-965.74 404,-965.74 404,-946.49 239.25,-946.49"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-953.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces</text>
</a>
</g>
<g id="a_node2_46"><a data-target="hosts-interfaces" tabindex="0" role="link"><title>hosts.interfaces</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-946.49 404,-965.74 474.25,-965.74 474.25,-946.49 404,-946.49"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-953.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">{name: object}</text>
</a>
</g>
<g id="a_node2_47"><a data-target="hosts-interfaces-name-connector" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.connector</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-927.24 239.25,-946.49 404,-946.49 404,-927.24 239.25,-927.24"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-934.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.connector</text>
</a>
</g>
<g id="a_node2_48"><a data-target="hosts-interfaces-name-connector" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.connector</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-927.24 404,-946.49 474.25,-946.49 474.25,-927.24 404,-927.24"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-934.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_49"><a data-target="hosts-interfaces-name-dhcpv6duid" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.dhcpv6Duid</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-907.99 239.25,-927.24 404,-927.24 404,-907.99 239.25,-907.99"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-914.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.dhcpv6Duid</text>
</a>
</g>
<g id="a_node2_50"><a data-target="hosts-interfaces-name-dhcpv6duid" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.dhcpv6Duid</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-907.99 404,-927.24 474.25,-927.24 474.25,-907.99 404,-907.99"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-914.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_51"><a data-target="hosts-interfaces-name-ipv4" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-888.74 239.25,-907.99 404,-907.99 404,-888.74 239.25,-888.74"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-895.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.ipv4</text>
</a>
</g>
<g id="a_node2_52"><a data-target="hosts-interfaces-name-ipv4" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-888.74 404,-907.99 474.25,-907.99 474.25,-888.74 404,-888.74"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-895.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node2_53"><a data-target="hosts-interfaces-name-ipv4-address" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4.address</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-869.49 239.25,-888.74 404,-888.74 404,-869.49 239.25,-869.49"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-876.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.ipv4.address</text>
</a>
</g>
<g id="a_node2_54"><a data-target="hosts-interfaces-name-ipv4-address" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4.address</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-869.49 404,-888.74 474.25,-888.74 474.25,-869.49 404,-869.49"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-876.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_55"><a data-target="hosts-interfaces-name-ipv4-mode" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4.mode</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-850.24 239.25,-869.49 404,-869.49 404,-850.24 239.25,-850.24"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-856.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.ipv4.mode</text>
</a>
</g>
<g id="a_node2_56"><a data-target="hosts-interfaces-name-ipv4-mode" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4.mode</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-850.24 404,-869.49 474.25,-869.49 474.25,-850.24 404,-850.24"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-857.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_57"><a data-target="hosts-interfaces-name-linklocal" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.linkLocal</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-830.99 239.25,-850.24 404,-850.24 404,-830.99 239.25,-830.99"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-837.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.linkLocal</text>
</a>
</g>
<g id="a_node2_58"><a data-target="hosts-interfaces-name-linklocal" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.linkLocal</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-830.99 404,-850.24 474.25,-850.24 474.25,-830.99 404,-830.99"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-837.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_59"><a data-target="hosts-interfaces-name-mac" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.mac</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-811.74 239.25,-830.99 404,-830.99 404,-811.74 239.25,-811.74"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-818.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.mac</text>
</a>
</g>
<g id="a_node2_60"><a data-target="hosts-interfaces-name-mac" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.mac</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-811.74 404,-830.99 474.25,-830.99 474.25,-811.74 404,-811.74"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-818.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_61"><a data-target="hosts-interfaces-name-maclocal" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.macLocal</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-792.49 239.25,-811.74 404,-811.74 404,-792.49 239.25,-792.49"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-799.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.macLocal</text>
</a>
</g>
<g id="a_node2_62"><a data-target="hosts-interfaces-name-maclocal" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.macLocal</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-792.49 404,-811.74 474.25,-811.74 474.25,-792.49 404,-792.49"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-799.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node2_63"><a data-target="hosts-interfaces-name-medium" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.medium</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-773.24 239.25,-792.49 404,-792.49 404,-773.24 239.25,-773.24"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-780.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.medium</text>
</a>
</g>
<g id="a_node2_64"><a data-target="hosts-interfaces-name-medium" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.medium</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-773.24 404,-792.49 474.25,-792.49 474.25,-773.24 404,-773.24"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-780.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_65"><a data-target="hosts-interfaces-name-module" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-753.99 239.25,-773.24 404,-773.24 404,-753.99 239.25,-753.99"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-760.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.module</text>
</a>
</g>
<g id="a_node2_66"><a data-target="hosts-interfaces-name-module" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-753.99 404,-773.24 474.25,-773.24 474.25,-753.99 404,-753.99"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-760.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node2_67"><a data-target="hosts-interfaces-name-module-kind" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-734.74 239.25,-753.99 404,-753.99 404,-734.74 239.25,-734.74"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-741.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.module.kind</text>
</a>
</g>
<g id="a_node2_68"><a data-target="hosts-interfaces-name-module-kind" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-734.74 404,-753.99 474.25,-753.99 474.25,-734.74 404,-734.74"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-741.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_69"><a data-target="hosts-interfaces-name-module-standard" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module.standard</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-715.49 239.25,-734.74 404,-734.74 404,-715.49 239.25,-715.49"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-722.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.module.standard</text>
</a>
</g>
<g id="a_node2_70"><a data-target="hosts-interfaces-name-module-standard" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module.standard</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-715.49 404,-734.74 474.25,-734.74 474.25,-715.49 404,-715.49"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-722.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_71"><a data-target="hosts-interfaces-name-network" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.network</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-694.74 239.25,-715.49 404,-715.49 404,-694.74 239.25,-694.74"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-702.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.network</text>
</a>
</g>
<g id="a_node2_72"><a data-target="hosts-interfaces-name-network" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.network</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-694.74 404,-715.49 474.25,-715.49 474.25,-694.74 404,-694.74"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-701.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ networks</text>
</a>
</g>
<g id="a_node2_73"><a data-target="hosts-interfaces-name-note" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.note</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-675.49 239.25,-694.74 404,-694.74 404,-675.49 239.25,-675.49"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-682.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.note</text>
</a>
</g>
<g id="a_node2_74"><a data-target="hosts-interfaces-name-note" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.note</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-675.49 404,-694.74 474.25,-694.74 474.25,-675.49 404,-675.49"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-682.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_75"><a data-target="hosts-interfaces-name-peer" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.peer</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-656.24 239.25,-675.49 404,-675.49 404,-656.24 239.25,-656.24"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-663.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.peer</text>
</a>
</g>
<g id="a_node2_76"><a data-target="hosts-interfaces-name-peer" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.peer</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-656.24 404,-675.49 474.25,-675.49 474.25,-656.24 404,-656.24"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-663.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node2_77"><a data-target="hosts-interfaces-name-peer-host" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.peer.host</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-635.49 239.25,-656.24 404,-656.24 404,-635.49 239.25,-635.49"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-642.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.peer.host</text>
</a>
</g>
<g id="a_node2_78"><a data-target="hosts-interfaces-name-peer-host" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.peer.host</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-635.49 404,-656.24 474.25,-656.24 474.25,-635.49 404,-635.49"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-642.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ hosts</text>
</a>
</g>
<g id="a_node2_79"><a data-target="hosts-interfaces-name-peer-interface" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.peer.interface</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-616.24 239.25,-635.49 404,-635.49 404,-616.24 239.25,-616.24"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-622.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.peer.interface</text>
</a>
</g>
<g id="a_node2_80"><a data-target="hosts-interfaces-name-peer-interface" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.peer.interface</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-616.24 404,-635.49 474.25,-635.49 474.25,-616.24 404,-616.24"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-623.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_81"><a data-target="hosts-interfaces-name-speed" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.speed</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-596.99 239.25,-616.24 404,-616.24 404,-596.99 239.25,-596.99"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-603.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.speed</text>
</a>
</g>
<g id="a_node2_82"><a data-target="hosts-interfaces-name-speed" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.speed</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-596.99 404,-616.24 474.25,-616.24 474.25,-596.99 404,-596.99"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-603.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_83"><a data-target="hosts-interfaces-name-wifistandard" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.wifiStandard</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-577.74 239.25,-596.99 404,-596.99 404,-577.74 239.25,-577.74"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-584.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.wifiStandard</text>
</a>
</g>
<g id="a_node2_84"><a data-target="hosts-interfaces-name-wifistandard" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.wifiStandard</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-577.74 404,-596.99 474.25,-596.99 474.25,-577.74 404,-577.74"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-584.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_85"><a data-target="hosts-ipv6ulaonhost" tabindex="0" role="link"><title>hosts.ipv6UlaOnHost</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-558.49 239.25,-577.74 404,-577.74 404,-558.49 239.25,-558.49"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-565.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6UlaOnHost</text>
</a>
</g>
<g id="a_node2_86"><a data-target="hosts-ipv6ulaonhost" tabindex="0" role="link"><title>hosts.ipv6UlaOnHost</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-558.49 404,-577.74 474.25,-577.74 474.25,-558.49 404,-558.49"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-565.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node2_87"><a data-target="hosts-kind" tabindex="0" role="link"><title>hosts.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-539.24 239.25,-558.49 404,-558.49 404,-539.24 239.25,-539.24"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-545.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">kind</text>
</a>
</g>
<g id="a_node2_88"><a data-target="hosts-kind" tabindex="0" role="link"><title>hosts.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-539.24 404,-558.49 474.25,-558.49 474.25,-539.24 404,-539.24"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-546.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_89"><a data-target="hosts-managed" tabindex="0" role="link"><title>hosts.managed</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-519.99 239.25,-539.24 404,-539.24 404,-519.99 239.25,-519.99"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-526.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">managed</text>
</a>
</g>
<g id="a_node2_90"><a data-target="hosts-managed" tabindex="0" role="link"><title>hosts.managed</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-519.99 404,-539.24 474.25,-539.24 474.25,-519.99 404,-519.99"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-526.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node2_91"><a data-target="hosts-manages" tabindex="0" role="link"><title>hosts.manages</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-499.24 239.25,-519.99 404,-519.99 404,-499.24 239.25,-499.24"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-506.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">manages</text>
</a>
</g>
<g id="a_node2_92"><a data-target="hosts-manages" tabindex="0" role="link"><title>hosts.manages</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-499.24 404,-519.99 474.25,-519.99 474.25,-499.24 404,-499.24"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-506.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ hosts]</text>
</a>
</g>
<g id="a_node2_93"><a data-target="hosts-model" tabindex="0" role="link"><title>hosts.model</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-479.99 239.25,-499.24 404,-499.24 404,-479.99 239.25,-479.99"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-486.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">model</text>
</a>
</g>
<g id="a_node2_94"><a data-target="hosts-model" tabindex="0" role="link"><title>hosts.model</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-479.99 404,-499.24 474.25,-499.24 474.25,-479.99 404,-479.99"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-486.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_95"><a data-target="hosts-mute" tabindex="0" role="link"><title>hosts.mute</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-460.74 239.25,-479.99 404,-479.99 404,-460.74 239.25,-460.74"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-467.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">mute</text>
</a>
</g>
<g id="a_node2_96"><a data-target="hosts-mute" tabindex="0" role="link"><title>hosts.mute</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-460.74 404,-479.99 474.25,-479.99 474.25,-460.74 404,-460.74"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-467.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node2_97"><a data-target="hosts-mute-reason" tabindex="0" role="link"><title>hosts.mute.reason</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-441.49 239.25,-460.74 404,-460.74 404,-441.49 239.25,-441.49"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-448.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">mute.reason</text>
</a>
</g>
<g id="a_node2_98"><a data-target="hosts-mute-reason" tabindex="0" role="link"><title>hosts.mute.reason</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-441.49 404,-460.74 474.25,-460.74 474.25,-441.49 404,-441.49"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-448.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_99"><a data-target="hosts-mute-until" tabindex="0" role="link"><title>hosts.mute.until</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-422.24 239.25,-441.49 404,-441.49 404,-422.24 239.25,-422.24"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-428.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">mute.until</text>
</a>
</g>
<g id="a_node2_100"><a data-target="hosts-mute-until" tabindex="0" role="link"><title>hosts.mute.until</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-422.24 404,-441.49 474.25,-441.49 474.25,-422.24 404,-422.24"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-429.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_101"><a data-target="hosts-note" tabindex="0" role="link"><title>hosts.note</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-402.99 239.25,-422.24 404,-422.24 404,-402.99 239.25,-402.99"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-409.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node2_102"><a data-target="hosts-note" tabindex="0" role="link"><title>hosts.note</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-402.99 404,-422.24 474.25,-422.24 474.25,-402.99 404,-402.99"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-409.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_103"><a data-target="hosts-osfamily" tabindex="0" role="link"><title>hosts.osFamily</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-383.74 239.25,-402.99 404,-402.99 404,-383.74 239.25,-383.74"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-390.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">osFamily</text>
</a>
</g>
<g id="a_node2_104"><a data-target="hosts-osfamily" tabindex="0" role="link"><title>hosts.osFamily</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-383.74 404,-402.99 474.25,-402.99 474.25,-383.74 404,-383.74"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-390.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_105"><a data-target="hosts-owner" tabindex="0" role="link"><title>hosts.owner</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-362.99 239.25,-383.74 404,-383.74 404,-362.99 239.25,-362.99"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-370.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">owner</text>
</a>
</g>
<g id="a_node2_106"><a data-target="hosts-owner" tabindex="0" role="link"><title>hosts.owner</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-362.99 404,-383.74 474.25,-383.74 474.25,-362.99 404,-362.99"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-369.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ owners</text>
</a>
</g>
<g id="a_node2_107"><a data-target="hosts-power" tabindex="0" role="link"><title>hosts.power</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-342.24 239.25,-362.99 404,-362.99 404,-342.24 239.25,-342.24"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-349.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">power</text>
</a>
</g>
<g id="a_node2_108"><a data-target="hosts-power" tabindex="0" role="link"><title>hosts.power</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-342.24 404,-362.99 474.25,-362.99 474.25,-342.24 404,-342.24"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-349.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ hosts</text>
</a>
</g>
<g id="a_node2_109"><a data-target="hosts-productid" tabindex="0" role="link"><title>hosts.productId</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-322.99 239.25,-342.24 404,-342.24 404,-322.99 239.25,-322.99"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-329.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">productId</text>
</a>
</g>
<g id="a_node2_110"><a data-target="hosts-productid" tabindex="0" role="link"><title>hosts.productId</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-322.99 404,-342.24 474.25,-342.24 474.25,-322.99 404,-322.99"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-329.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_111"><a data-target="hosts-runson" tabindex="0" role="link"><title>hosts.runsOn</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-302.24 239.25,-322.99 404,-322.99 404,-302.24 239.25,-302.24"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-309.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">runsOn</text>
</a>
</g>
<g id="a_node2_112"><a data-target="hosts-runson" tabindex="0" role="link"><title>hosts.runsOn</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-302.24 404,-322.99 474.25,-322.99 474.25,-302.24 404,-302.24"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-309.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ hosts</text>
</a>
</g>
<g id="a_node2_113"><a data-target="hosts-serial" tabindex="0" role="link"><title>hosts.serial</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-282.99 239.25,-302.24 404,-302.24 404,-282.99 239.25,-282.99"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-289.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">serial</text>
</a>
</g>
<g id="a_node2_114"><a data-target="hosts-serial" tabindex="0" role="link"><title>hosts.serial</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-282.99 404,-302.24 474.25,-302.24 474.25,-282.99 404,-282.99"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-289.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_115"><a data-target="hosts-site" tabindex="0" role="link"><title>hosts.site</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-262.24 239.25,-282.99 404,-282.99 404,-262.24 239.25,-262.24"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-269.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">site</text>
</a>
</g>
<g id="a_node2_116"><a data-target="hosts-site" tabindex="0" role="link"><title>hosts.site</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-262.24 404,-282.99 474.25,-282.99 474.25,-262.24 404,-262.24"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-269.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ sites</text>
</a>
</g>
<g id="a_node2_117"><a data-target="hosts-sshhostkeys" tabindex="0" role="link"><title>hosts.sshHostKeys</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-242.99 239.25,-262.24 404,-262.24 404,-242.99 239.25,-242.99"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-249.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">sshHostKeys</text>
</a>
</g>
<g id="a_node2_118"><a data-target="hosts-sshhostkeys" tabindex="0" role="link"><title>hosts.sshHostKeys</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-242.99 404,-262.24 474.25,-262.24 474.25,-242.99 404,-242.99"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-249.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[string]</text>
</a>
</g>
<g id="a_node2_119"><a data-target="hosts-unlock" tabindex="0" role="link"><title>hosts.unlock</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-223.74 239.25,-242.99 404,-242.99 404,-223.74 239.25,-223.74"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-230.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">unlock</text>
</a>
</g>
<g id="a_node2_120"><a data-target="hosts-unlock" tabindex="0" role="link"><title>hosts.unlock</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-223.74 404,-242.99 474.25,-242.99 474.25,-223.74 404,-223.74"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-230.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node2_121"><a data-target="hosts-unlock-fallback" tabindex="0" role="link"><title>hosts.unlock.fallback</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-204.49 239.25,-223.74 404,-223.74 404,-204.49 239.25,-204.49"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-211.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">unlock.fallback</text>
</a>
</g>
<g id="a_node2_122"><a data-target="hosts-unlock-fallback" tabindex="0" role="link"><title>hosts.unlock.fallback</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-204.49 404,-223.74 474.25,-223.74 474.25,-204.49 404,-204.49"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-211.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_123"><a data-target="hosts-unlock-methods" tabindex="0" role="link"><title>hosts.unlock.methods</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-185.24 239.25,-204.49 404,-204.49 404,-185.24 239.25,-185.24"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-191.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">unlock.methods</text>
</a>
</g>
<g id="a_node2_124"><a data-target="hosts-unlock-methods" tabindex="0" role="link"><title>hosts.unlock.methods</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-185.24 404,-204.49 474.25,-204.49 474.25,-185.24 404,-185.24"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-192.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[enum]</text>
</a>
</g>
<g id="a_node2_125"><a data-target="hosts-unlock-tang" tabindex="0" role="link"><title>hosts.unlock.tang</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-164.49 239.25,-185.24 404,-185.24 404,-164.49 239.25,-164.49"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-172.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">unlock.tang</text>
</a>
</g>
<g id="a_node2_126"><a data-target="hosts-unlock-tang" tabindex="0" role="link"><title>hosts.unlock.tang</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-164.49 404,-185.24 474.25,-185.24 474.25,-164.49 404,-164.49"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-171.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ hosts]</text>
</a>
</g>
<g id="a_node2_127"><a data-target="hosts-unlock-threshold" tabindex="0" role="link"><title>hosts.unlock.threshold</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-145.24 239.25,-164.49 404,-164.49 404,-145.24 239.25,-145.24"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-152.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">unlock.threshold</text>
</a>
</g>
<g id="a_node2_128"><a data-target="hosts-unlock-threshold" tabindex="0" role="link"><title>hosts.unlock.threshold</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-145.24 404,-164.49 474.25,-164.49 474.25,-145.24 404,-145.24"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-152.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node2_129"><a data-target="hosts-vendor" tabindex="0" role="link"><title>hosts.vendor</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-125.99 239.25,-145.24 404,-145.24 404,-125.99 239.25,-125.99"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-132.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">vendor</text>
</a>
</g>
<g id="a_node2_130"><a data-target="hosts-vendor" tabindex="0" role="link"><title>hosts.vendor</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-125.99 404,-145.24 474.25,-145.24 474.25,-125.99 404,-125.99"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-132.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_131"><a data-target="hosts-web" tabindex="0" role="link"><title>hosts.web</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-106.74 239.25,-125.99 404,-125.99 404,-106.74 239.25,-106.74"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-113.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">web</text>
</a>
</g>
<g id="a_node2_132"><a data-target="hosts-web" tabindex="0" role="link"><title>hosts.web</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-106.74 404,-125.99 474.25,-125.99 474.25,-106.74 404,-106.74"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-113.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node2_133"><a data-target="hosts-web-gap" tabindex="0" role="link"><title>hosts.web.gap</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-87.49 239.25,-106.74 404,-106.74 404,-87.49 239.25,-87.49"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-94.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">web.gap</text>
</a>
</g>
<g id="a_node2_134"><a data-target="hosts-web-gap" tabindex="0" role="link"><title>hosts.web.gap</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-87.49 404,-106.74 474.25,-106.74 474.25,-87.49 404,-87.49"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-94.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_135"><a data-target="hosts-web-http" tabindex="0" role="link"><title>hosts.web.http</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-68.24 239.25,-87.49 404,-87.49 404,-68.24 239.25,-68.24"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-75.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">web.http</text>
</a>
</g>
<g id="a_node2_136"><a data-target="hosts-web-http" tabindex="0" role="link"><title>hosts.web.http</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-68.24 404,-87.49 474.25,-87.49 474.25,-68.24 404,-68.24"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-75.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
</g>
<g id="edge2" class="edge">
<title>hosts:e&#45;&gt;contracts:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M474.25,-1054.61C770.95,-1054.61 810.92,-839.11 1103.35,-835.53"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1103.1,-837.64 1109.09,-835.5 1103.07,-833.44 1103.1,-837.64"/>
</g>
<g id="node3" class="node">
<title>networks</title>
<polygon fill="#f1efe8" stroke="none" points="660.25,-789.86 539.25,-789.86 539.25,-555.86 660.25,-555.86 660.25,-789.86"/>
<polygon fill="#f1efe8" stroke="none" points="539.25,-555.86 539.25,-789.86 660.25,-789.86 660.25,-555.86 539.25,-555.86"/>
<g id="a_node3_137"><a data-target="networks" tabindex="0" role="link"><title>networks</title>
<polygon fill="#d3d1c7" stroke="none" points="539.25,-770.61 539.25,-789.86 660.25,-789.86 660.25,-770.61 539.25,-770.61"/>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-770.61 539.25,-789.86 660.25,-789.86 660.25,-770.61 539.25,-770.61"/>
<text xml:space="preserve" text-anchor="start" x="578.75" y="-777.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">networks</text>
</a>
</g>
<g id="a_node3_138"><a data-target="networks-dhcppool" tabindex="0" role="link"><title>networks.dhcpPool</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-751.36 539.25,-770.61 615.5,-770.61 615.5,-751.36 539.25,-751.36"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-758.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">dhcpPool</text>
</a>
</g>
<g id="a_node3_139"><a data-target="networks-dhcppool" tabindex="0" role="link"><title>networks.dhcpPool</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-751.36 615.5,-770.61 660.25,-770.61 660.25,-751.36 615.5,-751.36"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-758.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node3_140"><a data-target="networks-dhcppool-end" tabindex="0" role="link"><title>networks.dhcpPool.end</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-732.11 539.25,-751.36 615.5,-751.36 615.5,-732.11 539.25,-732.11"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-738.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">dhcpPool.end</text>
</a>
</g>
<g id="a_node3_141"><a data-target="networks-dhcppool-end" tabindex="0" role="link"><title>networks.dhcpPool.end</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-732.11 615.5,-751.36 660.25,-751.36 660.25,-732.11 615.5,-732.11"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-739.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_142"><a data-target="networks-dhcppool-start" tabindex="0" role="link"><title>networks.dhcpPool.start</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-712.86 539.25,-732.11 615.5,-732.11 615.5,-712.86 539.25,-712.86"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-719.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">dhcpPool.start</text>
</a>
</g>
<g id="a_node3_143"><a data-target="networks-dhcppool-start" tabindex="0" role="link"><title>networks.dhcpPool.start</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-712.86 615.5,-732.11 660.25,-732.11 660.25,-712.86 615.5,-712.86"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-719.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_144"><a data-target="networks-dhcpserver" tabindex="0" role="link"><title>networks.dhcpServer</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-692.11 539.25,-712.86 615.5,-712.86 615.5,-692.11 539.25,-692.11"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-699.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">dhcpServer</text>
</a>
</g>
<g id="a_node3_145"><a data-target="networks-dhcpserver" tabindex="0" role="link"><title>networks.dhcpServer</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-692.11 615.5,-712.86 660.25,-712.86 660.25,-692.11 615.5,-692.11"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-699.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ hosts</text>
</a>
</g>
<g id="a_node3_146"><a data-target="networks-ipv4" tabindex="0" role="link"><title>networks.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-672.86 539.25,-692.11 615.5,-692.11 615.5,-672.86 539.25,-672.86"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-679.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv4</text>
</a>
</g>
<g id="a_node3_147"><a data-target="networks-ipv4" tabindex="0" role="link"><title>networks.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-672.86 615.5,-692.11 660.25,-692.11 660.25,-672.86 615.5,-672.86"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-679.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_148"><a data-target="networks-ipv6" tabindex="0" role="link"><title>networks.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-653.61 539.25,-672.86 615.5,-672.86 615.5,-653.61 539.25,-653.61"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-660.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6</text>
</a>
</g>
<g id="a_node3_149"><a data-target="networks-ipv6" tabindex="0" role="link"><title>networks.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-653.61 615.5,-672.86 660.25,-672.86 660.25,-653.61 615.5,-653.61"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-660.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_150"><a data-target="networks-ipv6subnetid" tabindex="0" role="link"><title>networks.ipv6SubnetId</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-634.36 539.25,-653.61 615.5,-653.61 615.5,-634.36 539.25,-634.36"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-641.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6SubnetId</text>
</a>
</g>
<g id="a_node3_151"><a data-target="networks-ipv6subnetid" tabindex="0" role="link"><title>networks.ipv6SubnetId</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-634.36 615.5,-653.61 660.25,-653.61 660.25,-634.36 615.5,-634.36"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-641.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node3_152"><a data-target="networks-name" tabindex="0" role="link"><title>networks.name</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-615.11 539.25,-634.36 615.5,-634.36 615.5,-615.11 539.25,-615.11"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-621.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">name</text>
</a>
</g>
<g id="a_node3_153"><a data-target="networks-name" tabindex="0" role="link"><title>networks.name</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-615.11 615.5,-634.36 660.25,-634.36 660.25,-615.11 615.5,-615.11"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-622.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_154"><a data-target="networks-note" tabindex="0" role="link"><title>networks.note</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-595.86 539.25,-615.11 615.5,-615.11 615.5,-595.86 539.25,-595.86"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-602.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node3_155"><a data-target="networks-note" tabindex="0" role="link"><title>networks.note</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-595.86 615.5,-615.11 660.25,-615.11 660.25,-595.86 615.5,-595.86"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-602.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_156"><a data-target="networks-site" tabindex="0" role="link"><title>networks.site</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-575.11 539.25,-595.86 615.5,-595.86 615.5,-575.11 539.25,-575.11"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-582.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">site</text>
</a>
</g>
<g id="a_node3_157"><a data-target="networks-site" tabindex="0" role="link"><title>networks.site</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-575.11 615.5,-595.86 660.25,-595.86 660.25,-575.11 615.5,-575.11"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-582.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ sites</text>
</a>
</g>
<g id="a_node3_158"><a data-target="networks-vlan" tabindex="0" role="link"><title>networks.vlan</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-555.86 539.25,-575.11 615.5,-575.11 615.5,-555.86 539.25,-555.86"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-562.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">vlan</text>
</a>
</g>
<g id="a_node3_159"><a data-target="networks-vlan" tabindex="0" role="link"><title>networks.vlan</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-555.86 615.5,-575.11 660.25,-575.11 660.25,-555.86 615.5,-555.86"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-562.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
</g>
<g id="edge3" class="edge">
<title>hosts:e&#45;&gt;networks:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M474.25,-705.11C515.64,-705.11 497.75,-771.14 531.73,-779.4"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="531.4,-781.47 537.6,-780.05 531.87,-777.3 531.4,-781.47"/>
</g>
<g id="node5" class="node">
<title>owners</title>
<polygon fill="#f1efe8" stroke="none" points="635.88,-384.36 563.62,-384.36 563.62,-307.36 635.88,-307.36 635.88,-384.36"/>
<polygon fill="#f1efe8" stroke="none" points="563.62,-307.36 563.62,-384.36 635.88,-384.36 635.88,-307.36 563.62,-307.36"/>
<g id="a_node5_160"><a data-target="owners" tabindex="0" role="link"><title>owners</title>
<polygon fill="#d3d1c7" stroke="none" points="563.62,-365.11 563.62,-384.36 635.88,-384.36 635.88,-365.11 563.62,-365.11"/>
<polygon fill="none" stroke="#b4b2a9" points="563.62,-365.11 563.62,-384.36 635.88,-384.36 635.88,-365.11 563.62,-365.11"/>
<text xml:space="preserve" text-anchor="start" x="582.88" y="-371.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">owners</text>
</a>
</g>
<g id="a_node5_161"><a data-target="owners-contact" tabindex="0" role="link"><title>owners.contact</title>
<polygon fill="none" stroke="#b4b2a9" points="563.62,-345.86 563.62,-365.11 603.88,-365.11 603.88,-345.86 563.62,-345.86"/>
<text xml:space="preserve" text-anchor="start" x="567.62" y="-352.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">contact</text>
</a>
</g>
<g id="a_node5_162"><a data-target="owners-contact" tabindex="0" role="link"><title>owners.contact</title>
<polygon fill="none" stroke="#b4b2a9" points="603.88,-345.86 603.88,-365.11 635.88,-365.11 635.88,-345.86 603.88,-345.86"/>
<text xml:space="preserve" text-anchor="start" x="607.88" y="-352.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node5_163"><a data-target="owners-name" tabindex="0" role="link"><title>owners.name</title>
<polygon fill="none" stroke="#b4b2a9" points="563.62,-326.61 563.62,-345.86 603.88,-345.86 603.88,-326.61 563.62,-326.61"/>
<text xml:space="preserve" text-anchor="start" x="567.62" y="-333.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">name</text>
</a>
</g>
<g id="a_node5_164"><a data-target="owners-name" tabindex="0" role="link"><title>owners.name</title>
<polygon fill="none" stroke="#b4b2a9" points="603.88,-326.61 603.88,-345.86 635.88,-345.86 635.88,-326.61 603.88,-326.61"/>
<text xml:space="preserve" text-anchor="start" x="607.88" y="-333.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node5_165"><a data-target="owners-note" tabindex="0" role="link"><title>owners.note</title>
<polygon fill="none" stroke="#b4b2a9" points="563.62,-307.36 563.62,-326.61 603.88,-326.61 603.88,-307.36 563.62,-307.36"/>
<text xml:space="preserve" text-anchor="start" x="567.62" y="-314.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node5_166"><a data-target="owners-note" tabindex="0" role="link"><title>owners.note</title>
<polygon fill="none" stroke="#b4b2a9" points="603.88,-307.36 603.88,-326.61 635.88,-326.61 635.88,-307.36 603.88,-307.36"/>
<text xml:space="preserve" text-anchor="start" x="607.88" y="-314.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
</g>
<g id="edge4" class="edge">
<title>hosts:e&#45;&gt;owners:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M474.25,-373.36C510.92,-373.36 521.91,-374.56 555.17,-374.72"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="554.96,-376.82 560.96,-374.74 554.97,-372.62 554.96,-376.82"/>
</g>
<g id="node8" class="node">
<title>sites</title>
<polygon fill="#f1efe8" stroke="none" points="828.25,-595.74 725.25,-595.74 725.25,-457.99 828.25,-457.99 828.25,-595.74"/>
<polygon fill="#f1efe8" stroke="none" points="725.25,-457.99 725.25,-595.74 828.25,-595.74 828.25,-457.99 725.25,-457.99"/>
<g id="a_node8_167"><a data-target="sites" tabindex="0" role="link"><title>sites</title>
<polygon fill="#d3d1c7" stroke="none" points="725.25,-576.49 725.25,-595.74 828.25,-595.74 828.25,-576.49 725.25,-576.49"/>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-576.49 725.25,-595.74 828.25,-595.74 828.25,-576.49 725.25,-576.49"/>
<text xml:space="preserve" text-anchor="start" x="765.88" y="-583.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">sites</text>
</a>
</g>
<g id="a_node8_168"><a data-target="sites-city" tabindex="0" role="link"><title>sites.city</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-557.24 725.25,-576.49 767.75,-576.49 767.75,-557.24 725.25,-557.24"/>
<text xml:space="preserve" text-anchor="start" x="729.25" y="-563.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">city</text>
</a>
</g>
<g id="a_node8_169"><a data-target="sites-city" tabindex="0" role="link"><title>sites.city</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-557.24 767.75,-576.49 828.25,-576.49 828.25,-557.24 767.75,-557.24"/>
<text xml:space="preserve" text-anchor="start" x="771.75" y="-564.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node8_170"><a data-target="sites-ipv6ula" tabindex="0" role="link"><title>sites.ipv6Ula</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-537.99 725.25,-557.24 767.75,-557.24 767.75,-537.99 725.25,-537.99"/>
<text xml:space="preserve" text-anchor="start" x="729.25" y="-544.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6Ula</text>
</a>
</g>
<g id="a_node8_171"><a data-target="sites-ipv6ula" tabindex="0" role="link"><title>sites.ipv6Ula</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-537.99 767.75,-557.24 828.25,-557.24 828.25,-537.99 767.75,-537.99"/>
<text xml:space="preserve" text-anchor="start" x="771.75" y="-544.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node8_172"><a data-target="sites-kind" tabindex="0" role="link"><title>sites.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-518.74 725.25,-537.99 767.75,-537.99 767.75,-518.74 725.25,-518.74"/>
<text xml:space="preserve" text-anchor="start" x="729.25" y="-525.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">kind</text>
</a>
</g>
<g id="a_node8_173"><a data-target="sites-kind" tabindex="0" role="link"><title>sites.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-518.74 767.75,-537.99 828.25,-537.99 828.25,-518.74 767.75,-518.74"/>
<text xml:space="preserve" text-anchor="start" x="771.75" y="-525.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node8_174"><a data-target="sites-note" tabindex="0" role="link"><title>sites.note</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-499.49 725.25,-518.74 767.75,-518.74 767.75,-499.49 725.25,-499.49"/>
<text xml:space="preserve" text-anchor="start" x="729.25" y="-506.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node8_175"><a data-target="sites-note" tabindex="0" role="link"><title>sites.note</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-499.49 767.75,-518.74 828.25,-518.74 828.25,-499.49 767.75,-499.49"/>
<text xml:space="preserve" text-anchor="start" x="771.75" y="-506.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node8_176"><a data-target="sites-provider" tabindex="0" role="link"><title>sites.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-478.74 725.25,-499.49 767.75,-499.49 767.75,-478.74 725.25,-478.74"/>
<text xml:space="preserve" text-anchor="start" x="729.25" y="-486.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">provider</text>
</a>
</g>
<g id="a_node8_177"><a data-target="sites-provider" tabindex="0" role="link"><title>sites.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-478.74 767.75,-499.49 828.25,-499.49 828.25,-478.74 767.75,-478.74"/>
<text xml:space="preserve" text-anchor="start" x="771.75" y="-485.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ providers</text>
</a>
</g>
<g id="a_node8_178"><a data-target="sites-uplinks" tabindex="0" role="link"><title>sites.uplinks</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-457.99 725.25,-478.74 767.75,-478.74 767.75,-457.99 725.25,-457.99"/>
<text xml:space="preserve" text-anchor="start" x="729.25" y="-465.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">uplinks</text>
</a>
</g>
<g id="a_node8_179"><a data-target="sites-uplinks" tabindex="0" role="link"><title>sites.uplinks</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-457.99 767.75,-478.74 828.25,-478.74 828.25,-457.99 767.75,-457.99"/>
<text xml:space="preserve" text-anchor="start" x="771.75" y="-464.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ uplinks]</text>
</a>
</g>
</g>
<g id="edge5" class="edge">
<title>hosts:e&#45;&gt;sites:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M474.25,-272.61C557.62,-272.61 598.67,-240.67 660.25,-296.86 755.68,-383.95 599.8,-578.33 717.86,-585.89"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="717.52,-587.98 723.59,-586.06 717.65,-583.78 717.52,-587.98"/>
</g>
<g id="edge6" class="edge">
<title>networks:e&#45;&gt;hosts:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M661.25,-702.49C700.09,-702.49 677.43,-755.04 660.25,-789.86 630,-851.18 578.05,-828.56 539.25,-884.86 485.56,-962.78 566.85,-1086.85 481.82,-1093.58"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="481.83,-1091.48 475.91,-1093.8 481.99,-1095.67 481.83,-1091.48"/>
</g>
<g id="edge7" class="edge">
<title>networks:e&#45;&gt;sites:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M660.25,-585.49C686.43,-585.49 694.82,-586 717.66,-586.1"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="717.58,-588.2 723.59,-586.11 717.59,-584 717.58,-588.2"/>
</g>
<g id="node4" class="node">
<title>overlays</title>
<polygon fill="#f1efe8" stroke="none" points="125.88,-1518.61 48.38,-1518.61 48.38,-1403.11 125.88,-1403.11 125.88,-1518.61"/>
<polygon fill="#f1efe8" stroke="none" points="48.38,-1403.11 48.38,-1518.61 125.88,-1518.61 125.88,-1403.11 48.38,-1403.11"/>
<g id="a_node4_180"><a data-target="overlays" tabindex="0" role="link"><title>overlays</title>
<polygon fill="#d3d1c7" stroke="none" points="48.38,-1499.36 48.38,-1518.61 125.88,-1518.61 125.88,-1499.36 48.38,-1499.36"/>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1499.36 48.38,-1518.61 125.88,-1518.61 125.88,-1499.36 48.38,-1499.36"/>
<text xml:space="preserve" text-anchor="start" x="67.62" y="-1506.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">overlays</text>
</a>
</g>
<g id="a_node4_181"><a data-target="overlays-ipv4" tabindex="0" role="link"><title>overlays.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1480.11 48.38,-1499.36 93.88,-1499.36 93.88,-1480.11 48.38,-1480.11"/>
<text xml:space="preserve" text-anchor="start" x="52.38" y="-1486.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">ipv4</text>
</a>
</g>
<g id="a_node4_182"><a data-target="overlays-ipv4" tabindex="0" role="link"><title>overlays.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="93.88,-1480.11 93.88,-1499.36 125.88,-1499.36 125.88,-1480.11 93.88,-1480.11"/>
<text xml:space="preserve" text-anchor="start" x="97.88" y="-1487.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node4_183"><a data-target="overlays-ipv6" tabindex="0" role="link"><title>overlays.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1460.86 48.38,-1480.11 93.88,-1480.11 93.88,-1460.86 48.38,-1460.86"/>
<text xml:space="preserve" text-anchor="start" x="52.38" y="-1467.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6</text>
</a>
</g>
<g id="a_node4_184"><a data-target="overlays-ipv6" tabindex="0" role="link"><title>overlays.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="93.88,-1460.86 93.88,-1480.11 125.88,-1480.11 125.88,-1460.86 93.88,-1460.86"/>
<text xml:space="preserve" text-anchor="start" x="97.88" y="-1467.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node4_185"><a data-target="overlays-name" tabindex="0" role="link"><title>overlays.name</title>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1441.61 48.38,-1460.86 93.88,-1460.86 93.88,-1441.61 48.38,-1441.61"/>
<text xml:space="preserve" text-anchor="start" x="52.38" y="-1448.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">name</text>
</a>
</g>
<g id="a_node4_186"><a data-target="overlays-name" tabindex="0" role="link"><title>overlays.name</title>
<polygon fill="none" stroke="#b4b2a9" points="93.88,-1441.61 93.88,-1460.86 125.88,-1460.86 125.88,-1441.61 93.88,-1441.61"/>
<text xml:space="preserve" text-anchor="start" x="97.88" y="-1448.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node4_187"><a data-target="overlays-note" tabindex="0" role="link"><title>overlays.note</title>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1422.36 48.38,-1441.61 93.88,-1441.61 93.88,-1422.36 48.38,-1422.36"/>
<text xml:space="preserve" text-anchor="start" x="52.38" y="-1429.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node4_188"><a data-target="overlays-note" tabindex="0" role="link"><title>overlays.note</title>
<polygon fill="none" stroke="#b4b2a9" points="93.88,-1422.36 93.88,-1441.61 125.88,-1441.61 125.88,-1422.36 93.88,-1422.36"/>
<text xml:space="preserve" text-anchor="start" x="97.88" y="-1429.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node4_189"><a data-target="overlays-software" tabindex="0" role="link"><title>overlays.software</title>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1403.11 48.38,-1422.36 93.88,-1422.36 93.88,-1403.11 48.38,-1403.11"/>
<text xml:space="preserve" text-anchor="start" x="52.38" y="-1410.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">software</text>
</a>
</g>
<g id="a_node4_190"><a data-target="overlays-software" tabindex="0" role="link"><title>overlays.software</title>
<polygon fill="none" stroke="#b4b2a9" points="93.88,-1403.11 93.88,-1422.36 125.88,-1422.36 125.88,-1403.11 93.88,-1403.11"/>
<text xml:space="preserve" text-anchor="start" x="97.88" y="-1410.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
</g>
<g id="node7" class="node">
<title>services</title>
<polygon fill="#f1efe8" stroke="none" points="174.25,-1380.86 0,-1380.86 0,-792.86 174.25,-792.86 174.25,-1380.86"/>
<polygon fill="#f1efe8" stroke="none" points="0,-792.86 0,-1380.86 174.25,-1380.86 174.25,-792.86 0,-792.86"/>
<g id="a_node7_191"><a data-target="services" tabindex="0" role="link"><title>services</title>
<polygon fill="#d3d1c7" stroke="none" points="0,-1361.61 0,-1380.86 174.25,-1380.86 174.25,-1361.61 0,-1361.61"/>
<polygon fill="none" stroke="#b4b2a9" points="0,-1361.61 0,-1380.86 174.25,-1380.86 174.25,-1361.61 0,-1361.61"/>
<text xml:space="preserve" text-anchor="start" x="68" y="-1368.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">services</text>
</a>
</g>
<g id="a_node7_192"><a data-target="services-backup" tabindex="0" role="link"><title>services.backup</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1342.36 0,-1361.61 107,-1361.61 107,-1342.36 0,-1342.36"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1349.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup</text>
</a>
</g>
<g id="a_node7_193"><a data-target="services-backup" tabindex="0" role="link"><title>services.backup</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1342.36 107,-1361.61 174.25,-1361.61 174.25,-1342.36 107,-1342.36"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1349.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[object]</text>
</a>
</g>
<g id="a_node7_194"><a data-target="services-backup-interval" tabindex="0" role="link"><title>services.backup[].interval</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1323.11 0,-1342.36 107,-1342.36 107,-1323.11 0,-1323.11"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1330.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].interval</text>
</a>
</g>
<g id="a_node7_195"><a data-target="services-backup-interval" tabindex="0" role="link"><title>services.backup[].interval</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1323.11 107,-1342.36 174.25,-1342.36 174.25,-1323.11 107,-1323.11"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1330.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node7_196"><a data-target="services-backup-keep" tabindex="0" role="link"><title>services.backup[].keep</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1303.86 0,-1323.11 107,-1323.11 107,-1303.86 0,-1303.86"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1310.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep</text>
</a>
</g>
<g id="a_node7_197"><a data-target="services-backup-keep" tabindex="0" role="link"><title>services.backup[].keep</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1303.86 107,-1323.11 174.25,-1323.11 174.25,-1303.86 107,-1303.86"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1310.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node7_198"><a data-target="services-backup-keep-all" tabindex="0" role="link"><title>services.backup[].keep.all</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1284.61 0,-1303.86 107,-1303.86 107,-1284.61 0,-1284.61"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1291.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep.all</text>
</a>
</g>
<g id="a_node7_199"><a data-target="services-backup-keep-all" tabindex="0" role="link"><title>services.backup[].keep.all</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1284.61 107,-1303.86 174.25,-1303.86 174.25,-1284.61 107,-1284.61"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1291.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node7_200"><a data-target="services-backup-keep-daily" tabindex="0" role="link"><title>services.backup[].keep.daily</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1265.36 0,-1284.61 107,-1284.61 107,-1265.36 0,-1265.36"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1272.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep.daily</text>
</a>
</g>
<g id="a_node7_201"><a data-target="services-backup-keep-daily" tabindex="0" role="link"><title>services.backup[].keep.daily</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1265.36 107,-1284.61 174.25,-1284.61 174.25,-1265.36 107,-1265.36"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1272.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node7_202"><a data-target="services-backup-keep-last" tabindex="0" role="link"><title>services.backup[].keep.last</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1246.11 0,-1265.36 107,-1265.36 107,-1246.11 0,-1246.11"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1253.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep.last</text>
</a>
</g>
<g id="a_node7_203"><a data-target="services-backup-keep-last" tabindex="0" role="link"><title>services.backup[].keep.last</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1246.11 107,-1265.36 174.25,-1265.36 174.25,-1246.11 107,-1246.11"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1253.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node7_204"><a data-target="services-backup-keep-monthly" tabindex="0" role="link"><title>services.backup[].keep.monthly</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1226.86 0,-1246.11 107,-1246.11 107,-1226.86 0,-1226.86"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1233.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep.monthly</text>
</a>
</g>
<g id="a_node7_205"><a data-target="services-backup-keep-monthly" tabindex="0" role="link"><title>services.backup[].keep.monthly</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1226.86 107,-1246.11 174.25,-1246.11 174.25,-1226.86 107,-1226.86"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1233.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node7_206"><a data-target="services-backup-keep-weekly" tabindex="0" role="link"><title>services.backup[].keep.weekly</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1207.61 0,-1226.86 107,-1226.86 107,-1207.61 0,-1207.61"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1214.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep.weekly</text>
</a>
</g>
<g id="a_node7_207"><a data-target="services-backup-keep-weekly" tabindex="0" role="link"><title>services.backup[].keep.weekly</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1207.61 107,-1226.86 174.25,-1226.86 174.25,-1207.61 107,-1207.61"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1214.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node7_208"><a data-target="services-backup-method" tabindex="0" role="link"><title>services.backup[].method</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1188.36 0,-1207.61 107,-1207.61 107,-1188.36 0,-1188.36"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1195.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">backup[].method</text>
</a>
</g>
<g id="a_node7_209"><a data-target="services-backup-method" tabindex="0" role="link"><title>services.backup[].method</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1188.36 107,-1207.61 174.25,-1207.61 174.25,-1188.36 107,-1188.36"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1195.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node7_210"><a data-target="services-backup-note" tabindex="0" role="link"><title>services.backup[].note</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1169.11 0,-1188.36 107,-1188.36 107,-1169.11 0,-1169.11"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1176.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].note</text>
</a>
</g>
<g id="a_node7_211"><a data-target="services-backup-note" tabindex="0" role="link"><title>services.backup[].note</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1169.11 107,-1188.36 174.25,-1188.36 174.25,-1169.11 107,-1169.11"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1176.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_212"><a data-target="services-backup-to" tabindex="0" role="link"><title>services.backup[].to</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1148.36 0,-1169.11 107,-1169.11 107,-1148.36 0,-1148.36"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1156.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].to</text>
</a>
</g>
<g id="a_node7_213"><a data-target="services-backup-to" tabindex="0" role="link"><title>services.backup[].to</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1148.36 107,-1169.11 174.25,-1169.11 174.25,-1148.36 107,-1148.36"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1155.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ services</text>
</a>
</g>
<g id="a_node7_214"><a data-target="services-contracts" tabindex="0" role="link"><title>services.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1127.61 0,-1148.36 107,-1148.36 107,-1127.61 0,-1127.61"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1135.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">contracts</text>
</a>
</g>
<g id="a_node7_215"><a data-target="services-contracts" tabindex="0" role="link"><title>services.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1127.61 107,-1148.36 174.25,-1148.36 174.25,-1127.61 107,-1127.61"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1134.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ contracts]</text>
</a>
</g>
<g id="a_node7_216"><a data-target="services-criticality" tabindex="0" role="link"><title>services.criticality</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1108.36 0,-1127.61 107,-1127.61 107,-1108.36 0,-1108.36"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1115.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">criticality</text>
</a>
</g>
<g id="a_node7_217"><a data-target="services-criticality" tabindex="0" role="link"><title>services.criticality</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1108.36 107,-1127.61 174.25,-1127.61 174.25,-1108.36 107,-1108.36"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1115.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node7_218"><a data-target="services-data" tabindex="0" role="link"><title>services.data</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1089.11 0,-1108.36 107,-1108.36 107,-1089.11 0,-1089.11"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1095.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">data</text>
</a>
</g>
<g id="a_node7_219"><a data-target="services-data" tabindex="0" role="link"><title>services.data</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1089.11 107,-1108.36 174.25,-1108.36 174.25,-1089.11 107,-1089.11"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1096.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node7_220"><a data-target="services-dependson" tabindex="0" role="link"><title>services.dependsOn</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1068.36 0,-1089.11 107,-1089.11 107,-1068.36 0,-1068.36"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1076.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">dependsOn</text>
</a>
</g>
<g id="a_node7_221"><a data-target="services-dependson" tabindex="0" role="link"><title>services.dependsOn</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1068.36 107,-1089.11 174.25,-1089.11 174.25,-1068.36 107,-1068.36"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1075.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ services]</text>
</a>
</g>
<g id="a_node7_222"><a data-target="services-endpoints" tabindex="0" role="link"><title>services.endpoints</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1049.11 0,-1068.36 107,-1068.36 107,-1049.11 0,-1049.11"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1056.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">endpoints</text>
</a>
</g>
<g id="a_node7_223"><a data-target="services-endpoints" tabindex="0" role="link"><title>services.endpoints</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1049.11 107,-1068.36 174.25,-1068.36 174.25,-1049.11 107,-1049.11"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1056.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[object]</text>
</a>
</g>
<g id="a_node7_224"><a data-target="services-endpoints-exposure" tabindex="0" role="link"><title>services.endpoints[].exposure</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1029.86 0,-1049.11 107,-1049.11 107,-1029.86 0,-1029.86"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1036.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">endpoints[].exposure</text>
</a>
</g>
<g id="a_node7_225"><a data-target="services-endpoints-exposure" tabindex="0" role="link"><title>services.endpoints[].exposure</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1029.86 107,-1049.11 174.25,-1049.11 174.25,-1029.86 107,-1029.86"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1036.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node7_226"><a data-target="services-endpoints-fqdn" tabindex="0" role="link"><title>services.endpoints[].fqdn</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1010.61 0,-1029.86 107,-1029.86 107,-1010.61 0,-1010.61"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1017.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">endpoints[].fqdn</text>
</a>
</g>
<g id="a_node7_227"><a data-target="services-endpoints-fqdn" tabindex="0" role="link"><title>services.endpoints[].fqdn</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1010.61 107,-1029.86 174.25,-1029.86 174.25,-1010.61 107,-1010.61"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1017.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_228"><a data-target="services-endpoints-note" tabindex="0" role="link"><title>services.endpoints[].note</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-991.36 0,-1010.61 107,-1010.61 107,-991.36 0,-991.36"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-998.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">endpoints[].note</text>
</a>
</g>
<g id="a_node7_229"><a data-target="services-endpoints-note" tabindex="0" role="link"><title>services.endpoints[].note</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-991.36 107,-1010.61 174.25,-1010.61 174.25,-991.36 107,-991.36"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-998.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_230"><a data-target="services-endpoints-port" tabindex="0" role="link"><title>services.endpoints[].port</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-972.11 0,-991.36 107,-991.36 107,-972.11 0,-972.11"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-979.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">endpoints[].port</text>
</a>
</g>
<g id="a_node7_231"><a data-target="services-endpoints-port" tabindex="0" role="link"><title>services.endpoints[].port</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-972.11 107,-991.36 174.25,-991.36 174.25,-972.11 107,-972.11"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-979.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node7_232"><a data-target="services-endpoints-via" tabindex="0" role="link"><title>services.endpoints[].via</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-951.36 0,-972.11 107,-972.11 107,-951.36 0,-951.36"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-959.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">endpoints[].via</text>
</a>
</g>
<g id="a_node7_233"><a data-target="services-endpoints-via" tabindex="0" role="link"><title>services.endpoints[].via</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-951.36 107,-972.11 174.25,-972.11 174.25,-951.36 107,-951.36"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-958.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ services</text>
</a>
</g>
<g id="a_node7_234"><a data-target="services-hosts" tabindex="0" role="link"><title>services.hosts</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-930.61 0,-951.36 107,-951.36 107,-930.61 0,-930.61"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-938.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">hosts</text>
</a>
</g>
<g id="a_node7_235"><a data-target="services-hosts" tabindex="0" role="link"><title>services.hosts</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-930.61 107,-951.36 174.25,-951.36 174.25,-930.61 107,-930.61"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-937.61" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ hosts]</text>
</a>
</g>
<g id="a_node7_236"><a data-target="services-name" tabindex="0" role="link"><title>services.name</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-911.36 0,-930.61 107,-930.61 107,-911.36 0,-911.36"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-918.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">name</text>
</a>
</g>
<g id="a_node7_237"><a data-target="services-name" tabindex="0" role="link"><title>services.name</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-911.36 107,-930.61 174.25,-930.61 174.25,-911.36 107,-911.36"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-918.36" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_238"><a data-target="services-note" tabindex="0" role="link"><title>services.note</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-892.11 0,-911.36 107,-911.36 107,-892.11 0,-892.11"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-899.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node7_239"><a data-target="services-note" tabindex="0" role="link"><title>services.note</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-892.11 107,-911.36 174.25,-911.36 174.25,-892.11 107,-892.11"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-899.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_240"><a data-target="services-package" tabindex="0" role="link"><title>services.package</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-872.86 0,-892.11 107,-892.11 107,-872.86 0,-872.86"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-879.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">package</text>
</a>
</g>
<g id="a_node7_241"><a data-target="services-package" tabindex="0" role="link"><title>services.package</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-872.86 107,-892.11 174.25,-892.11 174.25,-872.86 107,-872.86"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-879.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_242"><a data-target="services-provider" tabindex="0" role="link"><title>services.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-852.11 0,-872.86 107,-872.86 107,-852.11 0,-852.11"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-859.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">provider</text>
</a>
</g>
<g id="a_node7_243"><a data-target="services-provider" tabindex="0" role="link"><title>services.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-852.11 107,-872.86 174.25,-872.86 174.25,-852.11 107,-852.11"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-859.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ providers</text>
</a>
</g>
<g id="a_node7_244"><a data-target="services-software" tabindex="0" role="link"><title>services.software</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-832.86 0,-852.11 107,-852.11 107,-832.86 0,-832.86"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-839.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">software</text>
</a>
</g>
<g id="a_node7_245"><a data-target="services-software" tabindex="0" role="link"><title>services.software</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-832.86 107,-852.11 174.25,-852.11 174.25,-832.86 107,-832.86"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-839.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_246"><a data-target="services-uses" tabindex="0" role="link"><title>services.uses</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-812.11 0,-832.86 107,-832.86 107,-812.11 0,-812.11"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-819.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">uses</text>
</a>
</g>
<g id="a_node7_247"><a data-target="services-uses" tabindex="0" role="link"><title>services.uses</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-812.11 107,-832.86 174.25,-832.86 174.25,-812.11 107,-812.11"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-819.11" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ services]</text>
</a>
</g>
<g id="a_node7_248"><a data-target="services-version" tabindex="0" role="link"><title>services.version</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-792.86 0,-812.11 107,-812.11 107,-792.86 0,-792.86"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-799.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">version</text>
</a>
</g>
<g id="a_node7_249"><a data-target="services-version" tabindex="0" role="link"><title>services.version</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-792.86 107,-812.11 174.25,-812.11 174.25,-792.86 107,-792.86"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-799.86" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
</g>
<g id="edge8" class="edge">
<title>services:e&#45;&gt;contracts:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M174.25,-1137.99C362.92,-1137.99 410.08,-1137.86 598.75,-1137.86 598.75,-1137.86 598.75,-1137.86 777.75,-1137.86 825.58,-1137.86 1041.08,-860.92 1103.32,-837.12"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1103.71,-839.18 1109.12,-835.85 1102.81,-835.08 1103.71,-839.18"/>
</g>
<g id="edge9" class="edge">
<title>services:e&#45;&gt;hosts:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M174.25,-940.99C245.34,-940.99 171.34,-1082.73 231.66,-1093.25"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="231.44,-1095.34 237.59,-1093.73 231.78,-1091.15 231.44,-1095.34"/>
</g>
<g id="edge10" class="edge">
<title>services:e&#45;&gt;providers:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M174.25,-862.49C264.05,-862.49 175.22,-119.84 239.25,-56.86 353.4,55.4 438.65,-33.86 598.75,-33.86 598.75,-33.86 598.75,-33.86 970.5,-33.86 1115.68,-33.86 1157.26,-96.25 1243.75,-212.86 1303.32,-293.18 1211.06,-427.34 1301.32,-434.1"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1301.01,-436.19 1307.09,-434.3 1301.17,-431.99 1301.01,-436.19"/>
</g>
<g id="edge11" class="edge">
<title>sites:e&#45;&gt;providers:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M828.25,-489.11C857.14,-489.11 864.36,-489.7 893.25,-489.86 961.03,-490.26 978.34,-496.9 1045.75,-489.86 1162.02,-477.73 1188.18,-436.2 1301.18,-434.42"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1301.1,-436.52 1307.09,-434.38 1301.07,-432.32 1301.1,-436.52"/>
</g>
<g id="node9" class="node">
<title>uplinks</title>
<polygon fill="#f1efe8" stroke="none" points="1045.75,-478.74 893.25,-478.74 893.25,-186.99 1045.75,-186.99 1045.75,-478.74"/>
<polygon fill="#f1efe8" stroke="none" points="893.25,-186.99 893.25,-478.74 1045.75,-478.74 1045.75,-186.99 893.25,-186.99"/>
<g id="a_node9_250"><a data-target="uplinks" tabindex="0" role="link"><title>uplinks</title>
<polygon fill="#d3d1c7" stroke="none" points="893.25,-459.49 893.25,-478.74 1045.75,-478.74 1045.75,-459.49 893.25,-459.49"/>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-459.49 893.25,-478.74 1045.75,-478.74 1045.75,-459.49 893.25,-459.49"/>
<text xml:space="preserve" text-anchor="start" x="952.25" y="-466.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">uplinks</text>
</a>
</g>
<g id="a_node9_251"><a data-target="uplinks-asn" tabindex="0" role="link"><title>uplinks.asn</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-440.24 893.25,-459.49 978.5,-459.49 978.5,-440.24 893.25,-440.24"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-447.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">asn</text>
</a>
</g>
<g id="a_node9_252"><a data-target="uplinks-asn" tabindex="0" role="link"><title>uplinks.asn</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-440.24 978.5,-459.49 1045.75,-459.49 1045.75,-440.24 978.5,-440.24"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-447.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node9_253"><a data-target="uplinks-bandwidth" tabindex="0" role="link"><title>uplinks.bandwidth</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-420.99 893.25,-440.24 978.5,-440.24 978.5,-420.99 893.25,-420.99"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-427.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">bandwidth</text>
</a>
</g>
<g id="a_node9_254"><a data-target="uplinks-bandwidth" tabindex="0" role="link"><title>uplinks.bandwidth</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-420.99 978.5,-440.24 1045.75,-440.24 1045.75,-420.99 978.5,-420.99"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-427.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node9_255"><a data-target="uplinks-bandwidth-down" tabindex="0" role="link"><title>uplinks.bandwidth.down</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-401.74 893.25,-420.99 978.5,-420.99 978.5,-401.74 893.25,-401.74"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-408.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">bandwidth.down</text>
</a>
</g>
<g id="a_node9_256"><a data-target="uplinks-bandwidth-down" tabindex="0" role="link"><title>uplinks.bandwidth.down</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-401.74 978.5,-420.99 1045.75,-420.99 1045.75,-401.74 978.5,-401.74"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-408.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node9_257"><a data-target="uplinks-bandwidth-up" tabindex="0" role="link"><title>uplinks.bandwidth.up</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-382.49 893.25,-401.74 978.5,-401.74 978.5,-382.49 893.25,-382.49"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-389.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">bandwidth.up</text>
</a>
</g>
<g id="a_node9_258"><a data-target="uplinks-bandwidth-up" tabindex="0" role="link"><title>uplinks.bandwidth.up</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-382.49 978.5,-401.74 1045.75,-401.74 1045.75,-382.49 978.5,-382.49"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-389.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node9_259"><a data-target="uplinks-contracts" tabindex="0" role="link"><title>uplinks.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-361.74 893.25,-382.49 978.5,-382.49 978.5,-361.74 893.25,-361.74"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-369.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">contracts</text>
</a>
</g>
<g id="a_node9_260"><a data-target="uplinks-contracts" tabindex="0" role="link"><title>uplinks.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-361.74 978.5,-382.49 1045.75,-382.49 1045.75,-361.74 978.5,-361.74"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-368.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ contracts]</text>
</a>
</g>
<g id="a_node9_261"><a data-target="uplinks-dyndnsname" tabindex="0" role="link"><title>uplinks.dyndnsName</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-342.49 893.25,-361.74 978.5,-361.74 978.5,-342.49 893.25,-342.49"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-349.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">dyndnsName</text>
</a>
</g>
<g id="a_node9_262"><a data-target="uplinks-dyndnsname" tabindex="0" role="link"><title>uplinks.dyndnsName</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-342.49 978.5,-361.74 1045.75,-361.74 1045.75,-342.49 978.5,-342.49"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-349.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node9_263"><a data-target="uplinks-ipv4" tabindex="0" role="link"><title>uplinks.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-323.24 893.25,-342.49 978.5,-342.49 978.5,-323.24 893.25,-323.24"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-330.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv4</text>
</a>
</g>
<g id="a_node9_264"><a data-target="uplinks-ipv4" tabindex="0" role="link"><title>uplinks.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-323.24 978.5,-342.49 1045.75,-342.49 1045.75,-323.24 978.5,-323.24"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-330.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node9_265"><a data-target="uplinks-ipv4static" tabindex="0" role="link"><title>uplinks.ipv4Static</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-303.99 893.25,-323.24 978.5,-323.24 978.5,-303.99 893.25,-303.99"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-310.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv4Static</text>
</a>
</g>
<g id="a_node9_266"><a data-target="uplinks-ipv4static" tabindex="0" role="link"><title>uplinks.ipv4Static</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-303.99 978.5,-323.24 1045.75,-323.24 1045.75,-303.99 978.5,-303.99"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-310.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node9_267"><a data-target="uplinks-ipv6" tabindex="0" role="link"><title>uplinks.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-284.74 893.25,-303.99 978.5,-303.99 978.5,-284.74 893.25,-284.74"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-291.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6</text>
</a>
</g>
<g id="a_node9_268"><a data-target="uplinks-ipv6" tabindex="0" role="link"><title>uplinks.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-284.74 978.5,-303.99 1045.75,-303.99 1045.75,-284.74 978.5,-284.74"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-291.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node9_269"><a data-target="uplinks-ipv6prefixlength" tabindex="0" role="link"><title>uplinks.ipv6PrefixLength</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-265.49 893.25,-284.74 978.5,-284.74 978.5,-265.49 893.25,-265.49"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-272.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6PrefixLength</text>
</a>
</g>
<g id="a_node9_270"><a data-target="uplinks-ipv6prefixlength" tabindex="0" role="link"><title>uplinks.ipv6PrefixLength</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-265.49 978.5,-284.74 1045.75,-284.74 1045.75,-265.49 978.5,-265.49"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-272.49" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node9_271"><a data-target="uplinks-ipv6static" tabindex="0" role="link"><title>uplinks.ipv6Static</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-246.24 893.25,-265.49 978.5,-265.49 978.5,-246.24 893.25,-246.24"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-253.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6Static</text>
</a>
</g>
<g id="a_node9_272"><a data-target="uplinks-ipv6static" tabindex="0" role="link"><title>uplinks.ipv6Static</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-246.24 978.5,-265.49 1045.75,-265.49 1045.75,-246.24 978.5,-246.24"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-253.24" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node9_273"><a data-target="uplinks-medium" tabindex="0" role="link"><title>uplinks.medium</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-226.99 893.25,-246.24 978.5,-246.24 978.5,-226.99 893.25,-226.99"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-233.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">medium</text>
</a>
</g>
<g id="a_node9_274"><a data-target="uplinks-medium" tabindex="0" role="link"><title>uplinks.medium</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-226.99 978.5,-246.24 1045.75,-246.24 1045.75,-226.99 978.5,-226.99"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-233.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node9_275"><a data-target="uplinks-note" tabindex="0" role="link"><title>uplinks.note</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-207.74 893.25,-226.99 978.5,-226.99 978.5,-207.74 893.25,-207.74"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-214.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node9_276"><a data-target="uplinks-note" tabindex="0" role="link"><title>uplinks.note</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-207.74 978.5,-226.99 1045.75,-226.99 1045.75,-207.74 978.5,-207.74"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-214.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node9_277"><a data-target="uplinks-provider" tabindex="0" role="link"><title>uplinks.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-186.99 893.25,-207.74 978.5,-207.74 978.5,-186.99 893.25,-186.99"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-194.74" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">provider</text>
</a>
</g>
<g id="a_node9_278"><a data-target="uplinks-provider" tabindex="0" role="link"><title>uplinks.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-186.99 978.5,-207.74 1045.75,-207.74 1045.75,-186.99 978.5,-186.99"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-193.99" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ providers</text>
</a>
</g>
</g>
<g id="edge12" class="edge">
<title>sites:e&#45;&gt;uplinks:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M828.25,-468.36C854.43,-468.36 862.82,-468.98 885.66,-469.1"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="885.58,-471.2 891.59,-469.11 885.59,-467 885.58,-471.2"/>
</g>
<g id="edge13" class="edge">
<title>uplinks:e&#45;&gt;contracts:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M1045.75,-372.11C1251.07,-372.11 911.61,-823.8 1103.1,-835.27"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1103.03,-837.37 1109.09,-835.44 1103.15,-833.17 1103.03,-837.37"/>
</g>
<g id="edge14" class="edge">
<title>uplinks:e&#45;&gt;providers:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M1045.75,-197.36C1200.64,-197.36 1152.97,-427.02 1301.53,-434.19"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1301.04,-436.28 1307.09,-434.32 1301.14,-432.08 1301.04,-436.28"/>
</g>
</g>
</svg>
</figure>

Ein Klick auf den Kopf eines Abschnitts führt zu seinem Abschnitt weiter unten, ein Klick auf ein Feld zu seiner Zeile in der Feldtabelle; anderswo öffnet sich das Diagramm vergrößert. Als Datei: [inventory-schema.svg](site/de/assets/diagrams/inventory-schema.svg).

### Konventionen

**IDs.** Einträge haben eine ID als Schlüssel: Kleinbuchstaben, Ziffern und Bindestriche, am Anfang ein Buchstabe oder eine Ziffer (`grammi`, `realtox-dus`, `home-private`). Ein Verweisfeld enthält eine solche ID und muss einen vorhandenen Eintrag des richtigen Abschnitts nennen.

**Pflicht und optional.** Ein Feld ist optional, wenn die Tabelle nicht *Pflicht* sagt. Fehlende optionale Felder füllt die abgeleitete Sicht auf – mit dem Standardwert aus der Tabelle, sonst `null` oder `[]` –, damit ein Nutzer der Daten nie `or` schreiben muss.

**Unbekannte Felder sind Fehler.** Ein Tippfehler (`critcality`) wird mit der Liste der bekannten Felder gemeldet, im Editor sofort und in `nix flake check`.

**Eine Richtung.** Jede Beziehung steht dort, wo sie beginnt (`hosts.runsOn`, `services.dependsOn`, `hosts.contracts`); die Gegenrichtung (`guests`, `neededBy`, `covers`) wird abgeleitet.

**Formate.** Strings mit einem Format werden dagegen geprüft:

| Format | Beispiel | Verwendet von |
| --- | --- | --- |
| IPv4-Adresse | `192.0.2.10` | `interfaces.<name>.ipv4.address`, `dhcpPool` |
| IPv4-Präfix (ohne Host-Bits) | `192.0.2.0/24` | `networks.ipv4` |
| IPv6-Präfix | `2001:db8:1::/64` | `networks.ipv6` |
| ULA-/48 (in `fd00::/8`) | `fd12:3456:789a::/48` | `sites.ipv6Ula` |
| MAC-Adresse, Kleinbuchstaben | `52:54:00:12:34:56` | `interfaces.<name>.mac` |
| Link-Local | `eui64`, `stable-privacy`, `random` oder `fe80::1234` | `interfaces.<name>.linkLocal` |
| SSH-Public-Key ohne Kommentar | `ssh-ed25519 AAAAC3Nz…` | `hosts.sshHostKeys` |
| Datum | `2026-10-22` | `contracts.since`, `contracts.renews` |
| Domainname, Kleinbuchstaben | `cloud.example.org` | `services.endpoints[].fqdn` |
| Interface-Name | `eno1`, `eno1.20`, `wlp2s0f0` | Schlüssel von `hosts.interfaces` |

**Geld** steht in ganzen Cent (`899` = 8,99) – keine Kommazahlen, keine Rundung.

**Was das Schema nicht ausdrücken kann.** Ein JSON Schema prüft einen Eintrag für sich. Alles zwischen Einträgen – Verweise, Zyklen, Adressen innerhalb eines Präfixes, ein Vertrag mit dem richtigen Anbieter – prüft nur `inventory.nix`; jeder Abschnitt unten nennt diese Regeln kurz, [Prüfung](#prüfung) hat sie alle.

### owners

Wer ein Gerät administriert – wen man anruft und was geändert werden darf.

| Feld | Typ | | Bedeutung (aus dem Schema, englisch) |
| --- | --- | --- | --- |
| <span id="owners-contact"></span>`contact` | String |  | Who to talk to when this owner's devices are affected. |
| <span id="owners-name"></span>`name` | String | Pflicht | Display name. |
| <span id="owners-note"></span>`note` | String |  | Free text: anything worth knowing that has no field of its own. |

```json
{
  "owners": {
    "lab": {
      "name": "Example lab",
      "contact": "admin@example.org"
    },
    "club": {
      "name": "Example hackerspace",
      "note": "Root on their hypervisor is root on our VM there."
    }
  }
}
```

Regel über das Schema hinaus: Jeder Owner hat mindestens einen Host.

### providers

Eine Firma oder ein Verein, von dem das Lab abhängt: Provider, Hoster, ein von außen eingekaufter Dienst, der Hackerspace.

| Feld | Typ | | Bedeutung (aus dem Schema, englisch) |
| --- | --- | --- | --- |
| <span id="providers-contact"></span>`contact` | String |  | How to reach them (support address, phone, ticket system). |
| <span id="providers-name"></span>`name` | String | Pflicht | Display name of the company or club. |
| <span id="providers-note"></span>`note` | String |  | Free text: anything worth knowing that has no field of its own. |
| <span id="providers-url"></span>`url` | String |  | Website or customer portal. |

```json
{
  "providers": {
    "isp": {
      "name": "Example ISP",
      "url": "https://isp.example"
    },
    "hoster": {
      "name": "Example Hosting",
      "url": "https://hosting.example",
      "contact": "support@hosting.example"
    },
    "club": {
      "name": "Example hackerspace"
    },
    "mailco": {
      "name": "Example Mail"
    }
  }
}
```

Regel über das Schema hinaus: Auf jeden Anbieter verweist etwas – eine Site, ein Anschluss, ein Dienst oder ein Vertrag.

### contracts

Was an einen Anbieter bezahlt wird. Ein Anbieter kann mehrere haben; ein Host, Anschluss oder Dienst nennt die, über die er bezahlt wird.

| Feld | Typ | | Bedeutung (aus dem Schema, englisch) |
| --- | --- | --- | --- |
| <span id="contracts-cost"></span>`cost` | Objekt |  | What it costs. Leave it out until known - the contract is then listed in pending. |
| <span id="contracts-cost-amount"></span>`cost.amount` | Ganzzahl ≥ 0 | Pflicht | Amount per period in cents (899 = 8.99) - whole numbers only. |
| <span id="contracts-cost-currency"></span>`cost.currency` | eins von `EUR` `USD` `CHF` `GBP` | Pflicht | Currency of amount. Totals are kept per currency, never converted. |
| <span id="contracts-cost-duemonth"></span>`cost.dueMonth` | Ganzzahl 1–12 |  | Only with period year, and required there: the month (1-12) the yearly amount is charged in. |
| <span id="contracts-cost-period"></span>`cost.period` | eins von `month` `year` `once` | Pflicht | How often amount is charged. |
| <span id="contracts-note"></span>`note` | String |  | Free text: anything worth knowing that has no field of its own. |
| <span id="contracts-notice"></span>`notice` | String |  | Notice period, as the contract words it. |
| <span id="contracts-product"></span>`product` | String |  | Product or plan name as the provider calls it. |
| <span id="contracts-provider"></span>`provider` | ID aus [providers](#providers-1) | Pflicht | Who the contract is with. |
| <span id="contracts-renews"></span>`renews` | String: a date like 2026-10-22 |  | Next date the contract renews or ends unless cancelled. |
| <span id="contracts-since"></span>`since` | String: a date like 2026-10-22 |  | Start of the contract. |

```json
{
  "contracts": {
    "fiber": {
      "provider": "isp",
      "product": "Fiber 600",
      "cost": {
        "amount": 4995,
        "currency": "EUR",
        "period": "month"
      },
      "since": "2024-05-01",
      "notice": "1 month"
    },
    "vps": {
      "provider": "hoster",
      "product": "VPS M",
      "cost": {
        "amount": 12000,
        "currency": "EUR",
        "period": "year",
        "dueMonth": 3
      },
      "since": "2025-03-01",
      "renews": "2027-03-01"
    },
    "vps-ipv4": {
      "provider": "hoster",
      "product": "Additional IPv4",
      "cost": {
        "amount": 150,
        "currency": "EUR",
        "period": "month"
      }
    },
    "mail": {
      "provider": "mailco",
      "cost": {
        "amount": 3000,
        "currency": "USD",
        "period": "year",
        "dueMonth": 11
      }
    }
  }
}
```

Regeln über das Schema hinaus: `cost.dueMonth` genau bei `period` `year`; `renews` nicht vor `since`; ein Vertrag, den ein Host, Anschluss oder Dienst nennt, ist mit dessen Anbieter geschlossen (bei einem Host: dem Anbieter seiner Site). Ein Vertrag ohne `cost` steht unter `pending`, einer, den nichts nennt, unter `gaps`.

### uplinks

Ein Internetanschluss. Alle Felder sind optional, damit ein Anschluss eingetragen werden kann, bevor seine Details bekannt sind.

| Feld | Typ | | Bedeutung (aus dem Schema, englisch) |
| --- | --- | --- | --- |
| <span id="uplinks-asn"></span>`asn` | Ganzzahl ≥ 1 |  | Autonomous system number of the provider's network, without the AS prefix. |
| <span id="uplinks-bandwidth"></span>`bandwidth` | Objekt |  | Booked bandwidth in Mbit/s. |
| <span id="uplinks-bandwidth-down"></span>`bandwidth.down` | Ganzzahl ≥ 1 | Pflicht | Downstream in Mbit/s. |
| <span id="uplinks-bandwidth-up"></span>`bandwidth.up` | Ganzzahl ≥ 1 | Pflicht | Upstream in Mbit/s. |
| <span id="uplinks-contracts"></span>`contracts` | Liste von ID aus [contracts](#contracts-1), ohne Duplikate |  | The contracts this is paid for by (a rented VM, its extra IPv4, a line, a plan). |
| <span id="uplinks-dyndnsname"></span>`dyndnsName` | String: a lower-case domain name like home-ip.example.org |  | DNS name kept on the line's current public addresses: A the IPv4, AAAA one address from the delegated prefix. Its parent is a zone of its own at the DNS provider (low minimum TTL), the name its first label. Only for a dynamic line. |
| <span id="uplinks-ipv4"></span>`ipv4` | eins von `public` `cgnat` `none` |  | What the line gives for IPv4. |
| <span id="uplinks-ipv4static"></span>`ipv4Static` | Boolean |  | Whether the public IPv4 address is fixed. Only meaningful with ipv4 = public. |
| <span id="uplinks-ipv6"></span>`ipv6` | Boolean |  | Whether the line has native IPv6. |
| <span id="uplinks-ipv6prefixlength"></span>`ipv6PrefixLength` | Ganzzahl 1–128 |  | Size of the IPv6 prefix the provider delegates (e.g. 56 for a /56). Only with ipv6. |
| <span id="uplinks-ipv6static"></span>`ipv6Static` | Boolean |  | Whether the delegated IPv6 prefix is fixed. Only with ipv6. |
| <span id="uplinks-medium"></span>`medium` | eins von `fiber` `dsl` `cable` `lte` `satellite` `datacenter` |  | Kind of line. |
| <span id="uplinks-note"></span>`note` | String |  | Free text: anything worth knowing that has no field of its own. |
| <span id="uplinks-provider"></span>`provider` | ID aus [providers](#providers-1) |  | Internet provider (for a data centre: the hoster). |

```json
{
  "uplinks": {
    "home-fiber": {
      "provider": "isp",
      "contracts": [
        "fiber"
      ],
      "asn": 64496,
      "medium": "fiber",
      "bandwidth": {
        "down": 600,
        "up": 300
      },
      "ipv4": "public",
      "ipv4Static": false,
      "ipv6": true,
      "ipv6PrefixLength": 56,
      "ipv6Static": false
    },
    "home-lte": {
      "medium": "lte",
      "ipv4": "cgnat",
      "note": "Backup line, USB stick on the router."
    },
    "club-line": {
      "medium": "cable",
      "ipv4": "public",
      "ipv4Static": true,
      "ipv6": true
    },
    "dc": {
      "provider": "hoster",
      "asn": 64497,
      "medium": "datacenter",
      "ipv4": "public",
      "ipv4Static": true,
      "ipv6": true
    }
  }
}
```

Regeln über das Schema hinaus: `ipv6PrefixLength` und `ipv6Static` nur mit `ipv6`; jeder Anschluss gehört zu einer Site; `contracts` sind mit dem `provider` des Anschlusses geschlossen.

### sites

Ein Ort, an dem Geräte stehen.

| Feld | Typ | | Bedeutung (aus dem Schema, englisch) |
| --- | --- | --- | --- |
| <span id="sites-city"></span>`city` | String | Pflicht | City the site is in. |
| <span id="sites-ipv6ula"></span>`ipv6Ula` | String: a ULA /48 like fd12:3456:789a::/48 |  | Unique local IPv6 prefix of the site (RFC 4193, random 40 bits). Only where the lab runs the network; its networks take their /64 by ipv6SubnetId. |
| <span id="sites-kind"></span>`kind` | eins von `residential` `hackerspace` `club` `datacenter` | Pflicht | Kind of place. club: a club's premises the lab connects to. |
| <span id="sites-note"></span>`note` | String |  | Free text: anything worth knowing that has no field of its own. |
| <span id="sites-provider"></span>`provider` | ID aus [providers](#providers-1) |  | Who runs the place (hoster, club); empty for a home. |
| <span id="sites-uplinks"></span>`uplinks` | Liste von ID aus [uplinks](#uplinks-1), ohne Duplikate | Pflicht | Internet lines of the site, the primary one first, backups after it. |

```json
{
  "sites": {
    "home": {
      "city": "Exampletown",
      "kind": "residential",
      "uplinks": [
        "home-fiber",
        "home-lte"
      ],
      "ipv6Ula": "fd12:3456:789a::/48"
    },
    "club": {
      "city": "Exampletown",
      "kind": "hackerspace",
      "provider": "club",
      "uplinks": [
        "club-line"
      ]
    },
    "dc": {
      "city": "Exampleburg",
      "kind": "datacenter",
      "provider": "hoster",
      "uplinks": [
        "dc"
      ]
    }
  }
}
```

Regeln über das Schema hinaus: mindestens ein Anschluss, der primäre zuerst; an jeder Site steht etwas. `ipv6Ula` nur, wo das Lab das Netz selbst betreibt – einmal zufällig erzeugt (RFC 4193), danach nie geändert.

### networks

Ein Layer-2-Netz mit seinem IPv4-Präfix.

| Feld | Typ | | Bedeutung (aus dem Schema, englisch) |
| --- | --- | --- | --- |
| <span id="networks-dhcppool"></span>`dhcpPool` | Objekt |  | Range the DHCP server hands out dynamically; static addresses must lie outside it. |
| <span id="networks-dhcppool-end"></span>`dhcpPool.end` | String: an IPv4 address | Pflicht | Last address of the pool. |
| <span id="networks-dhcppool-start"></span>`dhcpPool.start` | String: an IPv4 address | Pflicht | First address of the pool. |
| <span id="networks-dhcpserver"></span>`dhcpServer` | ID aus [hosts](#hosts-2) |  | The host serving DHCP for IPv4 here; it needs an interface in this network. |
| <span id="networks-ipv4"></span>`ipv4` | String: an IPv4 prefix like 192.0.2.0/24 |  | IPv4 prefix. |
| <span id="networks-ipv6"></span>`ipv6` | String: an IPv6 prefix like 2001:db8::/64 |  | IPv6 prefix, when it is fixed (static GUA). A ULA from the site's ipv6Ula is derived, not entered. |
| <span id="networks-ipv6subnetid"></span>`ipv6SubnetId` | Ganzzahl 0–65535 |  | Subnet id of the network, decimal (192, often the VLAN id): its /64 inside the site's ipv6Ula and inside the prefix the primary uplink delegates. The hex form is derived. |
| <span id="networks-name"></span>`name` | String | Pflicht | Display name. |
| <span id="networks-note"></span>`note` | String |  | Free text: anything worth knowing that has no field of its own. |
| <span id="networks-site"></span>`site` | ID aus [sites](#sites-1) | Pflicht | Where the network is. |
| <span id="networks-vlan"></span>`vlan` | Ganzzahl 1–4094 |  | 802.1Q VLAN id. Leave out for an untagged network. |

```json
{
  "networks": {
    "lan": {
      "name": "Home LAN",
      "site": "home",
      "ipv4": "192.0.2.0/24",
      "vlan": 192,
      "ipv6": "2001:db8:1::/64",
      "ipv6SubnetId": 192,
      "dhcpServer": "router",
      "dhcpPool": {
        "start": "192.0.2.100",
        "end": "192.0.2.199"
      }
    },
    "club-v10": {
      "name": "Hackerspace LAN",
      "site": "club",
      "vlan": 10,
      "ipv4": "198.51.100.0/24"
    }
  }
}
```

Regeln über das Schema hinaus: Das Präfix hat keine Host-Bits; der Pool liegt darin, Start vor Ende, und braucht `ipv4` und `dhcpServer`; der DHCP-Server steht an der Site und hat ein Interface im Netz; eine VLAN-ID nur einmal pro Site; `ipv6SubnetId` nur einmal pro Site und klein genug für das Präfix, das der primäre Anschluss delegiert (0–255 bei einem /56). Sie ist dezimal; die abgeleitete Sicht ergänzt `ipv6SubnetHex` und das ULA-`/64` des Netzes.

### overlays

Ein Netz, das an keinem Standort liegt, etwa das Mesh, dem jeder Peer beitritt.

| Feld | Typ | | Bedeutung (aus dem Schema, englisch) |
| --- | --- | --- | --- |
| <span id="overlays-ipv4"></span>`ipv4` | String: an IPv4 prefix like 100.64.0.0/10 | Pflicht | IPv4 range the peers get their addresses from. |
| <span id="overlays-ipv6"></span>`ipv6` | String: an IPv6 prefix like fd12:3456:789a:1::/64 |  | IPv6 range of the overlay, when it has one. |
| <span id="overlays-name"></span>`name` | String | Pflicht | Display name. |
| <span id="overlays-note"></span>`note` | String |  | Free text: anything worth knowing that has no field of its own. |
| <span id="overlays-software"></span>`software` | String |  | What builds the overlay (NetBird, Tailscale). |

```json
{
  "overlays": {
    "mesh": {
      "name": "Mesh",
      "software": "NetBird",
      "ipv4": "100.64.0.0/22",
      "ipv6": "fd12:3456:789a:1::/64"
    }
  }
}
```

Regeln über das Schema hinaus: Das IPv4-Präfix hat keine Host-Bits.

### hosts

Jedes Gerät mit einer Adresse, die zählt – von diesem Flake verwaltet oder nicht.

| Feld | Typ | | Bedeutung (aus dem Schema, englisch) |
| --- | --- | --- | --- |
| <span id="hosts-availability"></span>`availability` | eins von `always-on` `intermittent` | Standard `"always-on"` | intermittent: being offline is normal (a laptop) and is not an incident. |
| <span id="hosts-contracts"></span>`contracts` | Liste von ID aus [contracts](#contracts-1), ohne Duplikate |  | The contracts this is paid for by (a rented VM, its extra IPv4, a line, a plan). |
| <span id="hosts-criticality"></span>`criticality` | eins von `core` `service` `lab` | Standard `"service"` | core: the lab stops working without it; service: a service is down; lab: nothing depends on it. |
| <span id="hosts-description"></span>`description` | String |  | One short line (about 45 characters at most): what the device is for. Shown next to the host name in shell completion; anything longer goes in note. |
| <span id="hosts-dnsgroup"></span>`dnsGroup` | String: a DNS group name like ha-local |  | Only IoT devices: the device's DNS group on gruffi (openwrt/dns-groups.nix, nixlab#105). Its DNS goes through gruffi's second dnsmasq instance to AdGuard Home, and the group's allowlist applies. |
| <span id="hosts-inside"></span>`inside` | ID aus [hosts](#hosts-2) |  | Physically built into another device, e.g. a PCIe KVM card in its host. |
| <span id="hosts-interfaces"></span>`interfaces` | Objekt: Name → Objekt |  | Network interfaces by name (as the OS calls them; for an appliance any label like lan/wan). A VLAN interface (eno1.10) is an entry of its own. |
| <span id="hosts-interfaces-name-connector"></span>`interfaces.<name>.connector` | eins von `qsfp-plus` `qsfp28` `rj45` `sfp` `sfp-plus` `sfp28` |  | Only ethernet: the port - rj45 or an SFP/QSFP cage. |
| <span id="hosts-interfaces-name-dhcpv6duid"></span>`interfaces.<name>.dhcpv6Duid` | String: the DUID in lower-case hex, no separators |  | Only where the DHCPv6 client's DUID carries no MAC (type 4, DUID-UUID, as Home Assistant OS sends it): the DUID itself, so the router's reservation finds the host by it. Changes with a reinstall. |
| <span id="hosts-interfaces-name-ipv4"></span>`interfaces.<name>.ipv4` | Objekt |  | IPv4 addressing of this interface in its network. |
| <span id="hosts-interfaces-name-ipv4-address"></span>`interfaces.<name>.ipv4.address` | String: an IPv4 address |  | The address - required for reserved and static. |
| <span id="hosts-interfaces-name-ipv4-mode"></span>`interfaces.<name>.ipv4.mode` | eins von `reserved` `static` `dhcp` | Pflicht | reserved: fixed DHCP lease by MAC; static: configured on the device; dhcp: dynamic. |
| <span id="hosts-interfaces-name-linklocal"></span>`interfaces.<name>.linkLocal` | String: eui64, stable-privacy, random or an fe80:: address |  | How the IPv6 link-local address is formed: eui64 (computed from mac), stable-privacy (RFC 7217), random - or the fixed fe80:: address itself. |
| <span id="hosts-interfaces-name-mac"></span>`interfaces.<name>.mac` | String: a lower-case MAC address like aa:bb:cc:dd:ee:ff |  | Hardware address, lower case. |
| <span id="hosts-interfaces-name-maclocal"></span>`interfaces.<name>.macLocal` | Boolean |  | The mac is locally administered on purpose and expected to stay: a provider's VM NIC, or a device that ships with one. Required for such a mac, wrong for any other. Not for a private (random) Wi-Fi address, which does not belong in here at all. |
| <span id="hosts-interfaces-name-medium"></span>`interfaces.<name>.medium` | eins von `ethernet` `wifi` |  | Physical medium. |
| <span id="hosts-interfaces-name-module"></span>`interfaces.<name>.module` | Objekt |  | Only a cage (not rj45): what is plugged into it. |
| <span id="hosts-interfaces-name-module-kind"></span>`interfaces.<name>.module.kind` | eins von `dac` `aoc` `sm` `mm` `copper` | Pflicht | dac/aoc: a fixed cable; sm/mm: a transceiver for singlemode/multimode fibre; copper: an RJ45 transceiver. |
| <span id="hosts-interfaces-name-module-standard"></span>`interfaces.<name>.module.standard` | eins von `1000base-bx` `1000base-lx` `1000base-sx` `1000base-t` `10gbase-bx` `10gbase-er` `10gbase-lr` `10gbase-lrm` `10gbase-sr` `10gbase-t` `2.5gbase-t` `25gbase-lr` `25gbase-sr` |  | Only a transceiver (not dac/aoc): the standard printed on it, e.g. 10gbase-sr. |
| <span id="hosts-interfaces-name-network"></span>`interfaces.<name>.network` | ID aus [networks](#networks-1) |  | The network this interface is in. |
| <span id="hosts-interfaces-name-note"></span>`interfaces.<name>.note` | String |  | Free text: anything worth knowing that has no field of its own. |
| <span id="hosts-interfaces-name-peer"></span>`interfaces.<name>.peer` | Objekt |  | Only ethernet: what the cable connects to. Both ends name each other. The slower of the two speeds is what the link is expected to negotiate (derived: expectedSpeed). |
| <span id="hosts-interfaces-name-peer-host"></span>`interfaces.<name>.peer.host` | ID aus [hosts](#hosts-2) | Pflicht | The host at the other end of the cable. |
| <span id="hosts-interfaces-name-peer-interface"></span>`interfaces.<name>.peer.interface` | String: an interface name | Pflicht | That host's interface at the other end of the cable. |
| <span id="hosts-interfaces-name-speed"></span>`interfaces.<name>.speed` | eins von `10` `100` `1000` `2500` `5000` `10000` `25000` `40000` `100000` |  | Only ethernet: the most this interface can do, in Mbit/s (2500 = 2.5G) - with what sits in its cage, not what the link partner negotiates. |
| <span id="hosts-interfaces-name-wifistandard"></span>`interfaces.<name>.wifiStandard` | eins von `wifi4` `wifi5` `wifi6` `wifi6e` `wifi7` |  | Only wifi: the newest Wi-Fi generation the interface supports. |
| <span id="hosts-ipv6ulaonhost"></span>`ipv6UlaOnHost` | Boolean |  | The host sets the ipv6UlaAddress of its interfaces itself, in a network that hands out no DHCPv6 address (gusto: a launchd daemon, nixlab#1229). gruffi then answers the host's lan names with that address too (AAAA, ULA only). Without it, only the server network's hosts get AAAA records (#221). |
| <span id="hosts-kind"></span>`kind` | eins von `server` `hypervisor` `vm` `container` `router` `switch` `ap` `pdu` `ups` `kvm` `nas` `workstation` `laptop` `phone` `tablet` `watch` `appliance` | Pflicht | What the device is. |
| <span id="hosts-managed"></span>`managed` | Boolean | Pflicht | Configured by this flake (nixosConfigurations/darwinConfigurations). Must match the flake. |
| <span id="hosts-manages"></span>`manages` | Liste von ID aus [hosts](#hosts-2), ohne Duplikate |  | Only kvm: the machines this KVM gives out-of-band access to. |
| <span id="hosts-model"></span>`model` | String |  | Hardware model without the vendor (ThinkCentre M720q), or for a VM the provider's product or plan name. |
| <span id="hosts-mute"></span>`mute` | Objekt |  | Mutes the host's alerts until a date (nixlab#942): every metric alert rule with this host label resolves while the mute lasts, so its issue closes. Not the security rules, the Watchdog or the alerting pipeline's own; not the journal rules (hosts/grammi/alerting/host-mute.nix). Remove the entry once it has expired - HostMuteExpired reminds of it. |
| <span id="hosts-mute-reason"></span>`mute.reason` | String | Pflicht | Why the host is muted, with the issue that tracks it - shown on the dashboard and in HostMuteExpired. |
| <span id="hosts-mute-until"></span>`mute.until` | String: a date like 2026-12-31 | Pflicht | Last day of the mute: it ends at 00:00 UTC on the day after. The alerts come back by themselves, without a deploy. |
| <span id="hosts-note"></span>`note` | String |  | Free text: anything worth knowing that has no field of its own. |
| <span id="hosts-osfamily"></span>`osFamily` | eins von `nixos` `macos` `ios` `ipados` `watchos` `tvos` `android` `openwrt` `glinet` `haos` `proxmox` `esphome` `wled` `awtrix` `openepaperlink` `vendor` |  | What it runs, without the version. vendor: the manufacturer's firmware. Read from the flake for its configurations - leave it out there. Elsewhere leave it out until known - the host is then listed in pending. |
| <span id="hosts-owner"></span>`owner` | ID aus [owners](#owners-1) | Pflicht | Who administers the device. |
| <span id="hosts-power"></span>`power` | ID aus [hosts](#hosts-2) |  | Where the power comes from: a PDU/UPS, a PoE switch, or the host a card sits in. |
| <span id="hosts-productid"></span>`productId` | String |  | The vendor's product id for drivers and firmware: Lenovo machine type (10T7...), Apple model identifier (Mac16,10). Not for vm/container. |
| <span id="hosts-runson"></span>`runsOn` | ID aus [hosts](#hosts-2) |  | Only vm/container: the machine it runs on. Optional - a rented VM's host is not in the inventory. |
| <span id="hosts-serial"></span>`serial` | String |  | Serial number. Unique lab-wide. Not for vm/container. |
| <span id="hosts-site"></span>`site` | ID aus [sites](#sites-1) |  | Where the device is. Optional for entries with runsOn or inside - they inherit it. |
| <span id="hosts-sshhostkeys"></span>`sshHostKeys` | Liste von String: an OpenSSH public key "<type> <base64>" without comment, ohne Duplikate |  | The device's SSH host public keys (/etc/ssh/ssh_host_*_key.pub without the comment). Feeds known_hosts. |
| <span id="hosts-unlock"></span>`unlock` | Objekt |  | Disk unlock after a reboot. Leave it out for an unencrypted disk. |
| <span id="hosts-unlock-fallback"></span>`unlock.fallback` | eins von `remote-ssh` `console` |  | How a human unlocks when the methods fail: over SSH (initrd, FileVault) or at the console/KVM. |
| <span id="hosts-unlock-methods"></span>`unlock.methods` | Liste von eins von `tpm` `nbde`, ohne Duplikate | Pflicht | Automatic unlock methods. Empty when only a human can unlock. |
| <span id="hosts-unlock-tang"></span>`unlock.tang` | Liste von ID aus [hosts](#hosts-2), ohne Duplikate |  | Tang servers for nbde; any one of them is enough. |
| <span id="hosts-unlock-threshold"></span>`unlock.threshold` | Ganzzahl ≥ 1 | Standard `1` | How many of the methods must succeed (Clevis sss threshold). Defaults to 1. |
| <span id="hosts-vendor"></span>`vendor` | String |  | Hardware manufacturer (Lenovo, Apple, GL.iNet). Not for vm/container. |
| <span id="hosts-web"></span>`web` | Objekt |  | Only unmanaged devices: their own web interface against the web baseline (nixlab#372). Optional; the NixOS hosts follow modules/web-baseline.nix. |
| <span id="hosts-web-gap"></span>`web.gap` | String |  | What does not meet the web baseline (headers, certificate, plain HTTP) and why it is accepted. Required for plain. |
| <span id="hosts-web-http"></span>`web.http` | eins von `redirect` `plain` `none` | Standard `"none"` | redirect: port 80 only redirects to https (probed from ursalia, modules/public-probes-targets.nix); plain: pages over plain HTTP, on 80 or a port of its own - an accepted gap; none (the default, also without a web entry): no web interface answers. |

```json
{
  "hosts": {
    "router": {
      "kind": "router",
      "osFamily": "openwrt",
      "vendor": "Example Networks",
      "model": "R1",
      "site": "home",
      "owner": "lab",
      "managed": false,
      "criticality": "core",
      "interfaces": {
        "lan": {
          "medium": "ethernet",
          "speed": 1000,
          "connector": "rj45",
          "peer": {
            "host": "nas",
            "interface": "eno1"
          },
          "network": "lan",
          "ipv4": {
            "mode": "static",
            "address": "192.0.2.1"
          }
        }
      }
    },
    "nas": {
      "kind": "nas",
      "vendor": "Example Corp",
      "model": "NAS 4",
      "productId": "EX-1000",
      "serial": "NAS0001",
      "site": "home",
      "owner": "lab",
      "managed": true,
      "unlock": {
        "methods": [
          "tpm"
        ],
        "fallback": "console"
      },
      "sshHostKeys": [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINasNasNasNasNasNasNasNasNasNasNasNasNas"
      ],
      "interfaces": {
        "eno1": {
          "mac": "52:54:00:12:34:56",
          "macLocal": true,
          "medium": "ethernet",
          "speed": 10000,
          "connector": "sfp-plus",
          "module": {
            "kind": "mm",
            "standard": "10gbase-sr"
          },
          "peer": {
            "host": "router",
            "interface": "lan"
          },
          "linkLocal": "eui64",
          "network": "lan",
          "ipv4": {
            "mode": "reserved",
            "address": "192.0.2.10"
          }
        }
      }
    },
    "kvm": {
      "kind": "kvm",
      "osFamily": "vendor",
      "inside": "nas",
      "power": "nas",
      "manages": [
        "nas"
      ],
      "owner": "lab",
      "managed": false,
      "criticality": "lab"
    },
    "laptop": {
      "kind": "laptop",
      "vendor": "Example Corp",
      "model": "Book 14",
      "site": "home",
      "owner": "lab",
      "managed": true,
      "criticality": "lab",
      "availability": "intermittent",
      "unlock": {
        "methods": [],
        "fallback": "console"
      },
      "interfaces": {
        "wlan0": {
          "mac": "aa:bb:cc:dd:ee:02",
          "macLocal": true,
          "medium": "wifi",
          "wifiStandard": "wifi6",
          "linkLocal": "stable-privacy",
          "network": "lan",
          "ipv4": {
            "mode": "dhcp"
          }
        }
      }
    },
    "pve": {
      "kind": "hypervisor",
      "osFamily": "proxmox",
      "site": "club",
      "owner": "club",
      "managed": false,
      "interfaces": {
        "vmbr0": {
          "network": "club-v10",
          "ipv4": {
            "mode": "static",
            "address": "198.51.100.2"
          }
        }
      }
    },
    "club-vm": {
      "kind": "vm",
      "model": "Proxmox VM",
      "runsOn": "pve",
      "owner": "lab",
      "managed": true,
      "unlock": {
        "methods": [
          "nbde"
        ],
        "tang": [
          "nas"
        ],
        "fallback": "remote-ssh"
      },
      "interfaces": {
        "ens18": {
          "mac": "bc:24:11:aa:bb:cc",
          "medium": "ethernet",
          "network": "club-v10",
          "ipv4": {
            "mode": "dhcp"
          }
        }
      }
    },
    "vps": {
      "kind": "vm",
      "model": "VPS M",
      "site": "dc",
      "owner": "lab",
      "managed": true,
      "criticality": "core",
      "contracts": [
        "vps",
        "vps-ipv4"
      ],
      "sshHostKeys": [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVps"
      ]
    }
  }
}
```

Regeln über das Schema hinaus (die wichtigsten – [Prüfung](#prüfung) hat alle):

- `site` ist Pflicht, außer sie lässt sich entlang `runsOn` oder `inside` erben, und eine angegebene stimmt mit der geerbten überein.
- `runsOn` nur bei `vm`/`container`, auf einer erlaubten Geräteart; `manages` nur bei `kvm`; `vendor`/`productId`/`serial` nicht bei `vm`/`container`.
- `runsOn`, `inside` und `power` ohne Zyklen; jeder Host mit `nbde` erreicht einen Tang-Server, der ohne Menschen hochkommt.
- `managed` stimmt in beide Richtungen mit `flake.nix` überein.
- Adressen: innerhalb des Präfixes des Netzes, passend zum Modus (`reserved` braucht `mac` und einen DHCP-Server, `static` liegt außerhalb des Pools), jede nur einmal pro Netz; MACs und Host-Keys nur einmal im ganzen Lab.

### services

Was die Hosts betreiben und was von außen eingekauft ist.

| Feld | Typ | | Bedeutung (aus dem Schema, englisch) |
| --- | --- | --- | --- |
| <span id="services-backup"></span>`backup` | Liste von Objekt, ohne Duplikate |  | How its data is backed up. Only for stateful. |
| <span id="services-backup-interval"></span>`backup[].interval` | eins von `hourly` `daily` `weekly` `monthly` |  | How often it runs. |
| <span id="services-backup-keep"></span>`backup[].keep` | Objekt |  | Which versions are kept - at the target, or on the machine without to. Left out: unknown. |
| <span id="services-backup-keep-all"></span>`backup[].keep.all` | Boolean |  | Only true, and only alone: every version is kept, nothing is ever pruned. |
| <span id="services-backup-keep-daily"></span>`backup[].keep.daily` | Ganzzahl ≥ 1 |  | One per day for the last n days. |
| <span id="services-backup-keep-last"></span>`backup[].keep.last` | Ganzzahl ≥ 1 |  | The newest n versions. |
| <span id="services-backup-keep-monthly"></span>`backup[].keep.monthly` | Ganzzahl ≥ 1 |  | One per month for the last n months. |
| <span id="services-backup-keep-weekly"></span>`backup[].keep.weekly` | Ganzzahl ≥ 1 |  | One per week for the last n weeks. |
| <span id="services-backup-method"></span>`backup[].method` | eins von `restic` `arq` `btrbk` `pgdump` `provider-snapshot` `ha-backup` | Pflicht | restic/arq copy to another service (to); btrbk, pgdump and provider-snapshot stay on the same machine or provider; ha-backup (Home Assistant's own backup) stays on the machine without to, or goes to an upload target with to. |
| <span id="services-backup-note"></span>`backup[].note` | String |  | Free text: anything worth knowing that has no field of its own. |
| <span id="services-backup-to"></span>`backup[].to` | ID aus [services](#services-2) |  | The service the copy goes to - required with restic/arq, optional with ha-backup. |
| <span id="services-contracts"></span>`contracts` | Liste von ID aus [contracts](#contracts-1), ohne Duplikate |  | The contracts this is paid for by (a rented VM, its extra IPv4, a line, a plan). |
| <span id="services-criticality"></span>`criticality` | eins von `core` `service` `lab` | Standard `"service"` | core: the lab stops working without it; service: a service is down; lab: nothing depends on it. |
| <span id="services-data"></span>`data` | eins von `stateful` `stateless` | Pflicht | stateful: it keeps data that is lost with it; stateless: it can be rebuilt from the repository. |
| <span id="services-dependson"></span>`dependsOn` | Liste von ID aus [services](#services-2), ohne Duplikate |  | Services it cannot work without. |
| <span id="services-endpoints"></span>`endpoints` | Liste von Objekt, ohne Duplikate |  | How the service is reached. |
| <span id="services-endpoints-exposure"></span>`endpoints[].exposure` | eins von `public` `proxy` `mesh` `lan` `loopback` | Pflicht | public: open on the internet from its own host; proxy: through a reverse proxy (name it in via); mesh: only inside the overlay network; lan: only in a local network; loopback: only on the host itself. |
| <span id="services-endpoints-fqdn"></span>`endpoints[].fqdn` | String: a lower-case domain name like cloud.example.org | Pflicht | Name it is reached by. |
| <span id="services-endpoints-note"></span>`endpoints[].note` | String |  | Free text: anything worth knowing that has no field of its own. |
| <span id="services-endpoints-port"></span>`endpoints[].port` | Ganzzahl 1–65535 |  | Port, when it is not the protocol's default. |
| <span id="services-endpoints-via"></span>`endpoints[].via` | ID aus [services](#services-2) |  | The service it is reached through - the reverse proxy for exposure proxy (required there). Counts as a dependency. |
| <span id="services-hosts"></span>`hosts` | Liste von ID aus [hosts](#hosts-2), ohne Duplikate |  | The machines it runs on. Exactly one of hosts and provider. |
| <span id="services-name"></span>`name` | String | Pflicht | Display name. |
| <span id="services-note"></span>`note` | String |  | Free text: anything worth knowing that has no field of its own. |
| <span id="services-package"></span>`package` | String |  | Only on managed hosts: option path of the package in the host's configuration (services.paperless.package) - version, license and language are read from there. |
| <span id="services-provider"></span>`provider` | ID aus [providers](#providers-1) |  | For a service bought from outside: who runs it. Exactly one of hosts and provider. |
| <span id="services-software"></span>`software` | String |  | The software it is (Paperless-ngx, Garage) - the version comes from package or version. |
| <span id="services-uses"></span>`uses` | Liste von ID aus [services](#services-2), ohne Duplikate |  | Services it works without, but degraded (new logins fail, one feature is missing). |
| <span id="services-version"></span>`version` | String |  | Version, by hand - only where there is no package to read it from. |

```json
{
  "services": {
    "login": {
      "name": "Login",
      "software": "Example IdP",
      "hosts": [
        "vps"
      ],
      "package": "services.example-idp.package",
      "criticality": "core",
      "endpoints": [
        {
          "fqdn": "auth.example.org",
          "exposure": "public"
        }
      ],
      "uses": [
        "mail"
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "restic",
          "to": "storage",
          "note": "Bucket vps-backups."
        }
      ]
    },
    "proxy": {
      "name": "Reverse proxy",
      "hosts": [
        "vps"
      ],
      "criticality": "core",
      "endpoints": [
        {
          "fqdn": "proxy.example.org",
          "exposure": "public"
        }
      ],
      "data": "stateless"
    },
    "storage": {
      "name": "S3 storage",
      "software": "Example S3",
      "hosts": [
        "nas"
      ],
      "endpoints": [
        {
          "fqdn": "s3.example.org",
          "exposure": "lan",
          "port": 3900
        },
        {
          "fqdn": "s3-console.example.org",
          "exposure": "proxy",
          "via": "proxy"
        }
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "btrbk",
          "note": "Hourly snapshots on the same disk."
        }
      ]
    },
    "docs": {
      "name": "Documents",
      "hosts": [
        "club-vm"
      ],
      "dependsOn": [
        "login"
      ],
      "endpoints": [
        {
          "fqdn": "docs.example.org",
          "exposure": "proxy",
          "via": "proxy"
        }
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "pgdump"
        },
        {
          "method": "restic",
          "to": "storage"
        }
      ]
    },
    "route": {
      "name": "Route into the hackerspace",
      "software": "Overlay routing peer",
      "hosts": [
        "club-vm"
      ],
      "data": "stateless"
    },
    "mail": {
      "name": "Mail",
      "provider": "mailco",
      "contracts": [
        "mail"
      ],
      "data": "stateful"
    }
  }
}
```

Regeln über das Schema hinaus: genau eins von `hosts` und `provider`; `package` nur auf verwalteten Hosts und nicht zusammen mit `version`; kein `core`/`service`-Dienst auf einem `intermittent`-Host; keine harte Abhängigkeit (`dependsOn`, `via`) von einem weniger kritischen Dienst und keine im Kreis; `via` Pflicht bei `exposure` `proxy`; jeder `fqdn` nur einmal; `backup` nur bei `stateful`, `to` genau bei `restic`/`arq`. Ein `stateful`-Dienst, dessen Backups alle auf den eigenen Hosts bleiben – `storage` oben –, steht unter `gaps`.

### Ein vollständiges Beispiel

Ein gültiges Inventar mit allen Abschnitten – die Quelle der Beispiele oben, `examples/inventory.json` des Inputs. Zum Kopieren als Anfang; `"$schema": "./inventory.schema.json"` ganz oben gibt dem Editor seine Vervollständigung.

```json
{
  "owners": {
    "lab": {
      "name": "Example lab",
      "contact": "admin@example.org"
    },
    "club": {
      "name": "Example hackerspace",
      "note": "Root on their hypervisor is root on our VM there."
    }
  },
  "providers": {
    "isp": {
      "name": "Example ISP",
      "url": "https://isp.example"
    },
    "hoster": {
      "name": "Example Hosting",
      "url": "https://hosting.example",
      "contact": "support@hosting.example"
    },
    "club": {
      "name": "Example hackerspace"
    },
    "mailco": {
      "name": "Example Mail"
    }
  },
  "contracts": {
    "fiber": {
      "provider": "isp",
      "product": "Fiber 600",
      "cost": {
        "amount": 4995,
        "currency": "EUR",
        "period": "month"
      },
      "since": "2024-05-01",
      "notice": "1 month"
    },
    "vps": {
      "provider": "hoster",
      "product": "VPS M",
      "cost": {
        "amount": 12000,
        "currency": "EUR",
        "period": "year",
        "dueMonth": 3
      },
      "since": "2025-03-01",
      "renews": "2027-03-01"
    },
    "vps-ipv4": {
      "provider": "hoster",
      "product": "Additional IPv4",
      "cost": {
        "amount": 150,
        "currency": "EUR",
        "period": "month"
      }
    },
    "mail": {
      "provider": "mailco",
      "cost": {
        "amount": 3000,
        "currency": "USD",
        "period": "year",
        "dueMonth": 11
      }
    }
  },
  "uplinks": {
    "home-fiber": {
      "provider": "isp",
      "contracts": [
        "fiber"
      ],
      "asn": 64496,
      "medium": "fiber",
      "bandwidth": {
        "down": 600,
        "up": 300
      },
      "ipv4": "public",
      "ipv4Static": false,
      "ipv6": true,
      "ipv6PrefixLength": 56,
      "ipv6Static": false
    },
    "home-lte": {
      "medium": "lte",
      "ipv4": "cgnat",
      "note": "Backup line, USB stick on the router."
    },
    "club-line": {
      "medium": "cable",
      "ipv4": "public",
      "ipv4Static": true,
      "ipv6": true
    },
    "dc": {
      "provider": "hoster",
      "asn": 64497,
      "medium": "datacenter",
      "ipv4": "public",
      "ipv4Static": true,
      "ipv6": true
    }
  },
  "sites": {
    "home": {
      "city": "Exampletown",
      "kind": "residential",
      "uplinks": [
        "home-fiber",
        "home-lte"
      ],
      "ipv6Ula": "fd12:3456:789a::/48"
    },
    "club": {
      "city": "Exampletown",
      "kind": "hackerspace",
      "provider": "club",
      "uplinks": [
        "club-line"
      ]
    },
    "dc": {
      "city": "Exampleburg",
      "kind": "datacenter",
      "provider": "hoster",
      "uplinks": [
        "dc"
      ]
    }
  },
  "networks": {
    "lan": {
      "name": "Home LAN",
      "site": "home",
      "ipv4": "192.0.2.0/24",
      "vlan": 192,
      "ipv6": "2001:db8:1::/64",
      "ipv6SubnetId": 192,
      "dhcpServer": "router",
      "dhcpPool": {
        "start": "192.0.2.100",
        "end": "192.0.2.199"
      }
    },
    "club-v10": {
      "name": "Hackerspace LAN",
      "site": "club",
      "vlan": 10,
      "ipv4": "198.51.100.0/24"
    }
  },
  "overlays": {
    "mesh": {
      "name": "Mesh",
      "software": "NetBird",
      "ipv4": "100.64.0.0/22",
      "ipv6": "fd12:3456:789a:1::/64"
    }
  },
  "hosts": {
    "router": {
      "kind": "router",
      "osFamily": "openwrt",
      "vendor": "Example Networks",
      "model": "R1",
      "site": "home",
      "owner": "lab",
      "managed": false,
      "criticality": "core",
      "interfaces": {
        "lan": {
          "medium": "ethernet",
          "speed": 1000,
          "connector": "rj45",
          "peer": {
            "host": "nas",
            "interface": "eno1"
          },
          "network": "lan",
          "ipv4": {
            "mode": "static",
            "address": "192.0.2.1"
          }
        }
      }
    },
    "nas": {
      "kind": "nas",
      "vendor": "Example Corp",
      "model": "NAS 4",
      "productId": "EX-1000",
      "serial": "NAS0001",
      "site": "home",
      "owner": "lab",
      "managed": true,
      "unlock": {
        "methods": [
          "tpm"
        ],
        "fallback": "console"
      },
      "sshHostKeys": [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINasNasNasNasNasNasNasNasNasNasNasNasNas"
      ],
      "interfaces": {
        "eno1": {
          "mac": "52:54:00:12:34:56",
          "macLocal": true,
          "medium": "ethernet",
          "speed": 10000,
          "connector": "sfp-plus",
          "module": {
            "kind": "mm",
            "standard": "10gbase-sr"
          },
          "peer": {
            "host": "router",
            "interface": "lan"
          },
          "linkLocal": "eui64",
          "network": "lan",
          "ipv4": {
            "mode": "reserved",
            "address": "192.0.2.10"
          }
        }
      }
    },
    "kvm": {
      "kind": "kvm",
      "osFamily": "vendor",
      "inside": "nas",
      "power": "nas",
      "manages": [
        "nas"
      ],
      "owner": "lab",
      "managed": false,
      "criticality": "lab"
    },
    "laptop": {
      "kind": "laptop",
      "vendor": "Example Corp",
      "model": "Book 14",
      "site": "home",
      "owner": "lab",
      "managed": true,
      "criticality": "lab",
      "availability": "intermittent",
      "unlock": {
        "methods": [],
        "fallback": "console"
      },
      "interfaces": {
        "wlan0": {
          "mac": "aa:bb:cc:dd:ee:02",
          "macLocal": true,
          "medium": "wifi",
          "wifiStandard": "wifi6",
          "linkLocal": "stable-privacy",
          "network": "lan",
          "ipv4": {
            "mode": "dhcp"
          }
        }
      }
    },
    "pve": {
      "kind": "hypervisor",
      "osFamily": "proxmox",
      "site": "club",
      "owner": "club",
      "managed": false,
      "interfaces": {
        "vmbr0": {
          "network": "club-v10",
          "ipv4": {
            "mode": "static",
            "address": "198.51.100.2"
          }
        }
      }
    },
    "club-vm": {
      "kind": "vm",
      "model": "Proxmox VM",
      "runsOn": "pve",
      "owner": "lab",
      "managed": true,
      "unlock": {
        "methods": [
          "nbde"
        ],
        "tang": [
          "nas"
        ],
        "fallback": "remote-ssh"
      },
      "interfaces": {
        "ens18": {
          "mac": "bc:24:11:aa:bb:cc",
          "medium": "ethernet",
          "network": "club-v10",
          "ipv4": {
            "mode": "dhcp"
          }
        }
      }
    },
    "vps": {
      "kind": "vm",
      "model": "VPS M",
      "site": "dc",
      "owner": "lab",
      "managed": true,
      "criticality": "core",
      "contracts": [
        "vps",
        "vps-ipv4"
      ],
      "sshHostKeys": [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVps"
      ]
    }
  },
  "services": {
    "login": {
      "name": "Login",
      "software": "Example IdP",
      "hosts": [
        "vps"
      ],
      "package": "services.example-idp.package",
      "criticality": "core",
      "endpoints": [
        {
          "fqdn": "auth.example.org",
          "exposure": "public"
        }
      ],
      "uses": [
        "mail"
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "restic",
          "to": "storage",
          "note": "Bucket vps-backups."
        }
      ]
    },
    "proxy": {
      "name": "Reverse proxy",
      "hosts": [
        "vps"
      ],
      "criticality": "core",
      "endpoints": [
        {
          "fqdn": "proxy.example.org",
          "exposure": "public"
        }
      ],
      "data": "stateless"
    },
    "storage": {
      "name": "S3 storage",
      "software": "Example S3",
      "hosts": [
        "nas"
      ],
      "endpoints": [
        {
          "fqdn": "s3.example.org",
          "exposure": "lan",
          "port": 3900
        },
        {
          "fqdn": "s3-console.example.org",
          "exposure": "proxy",
          "via": "proxy"
        }
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "btrbk",
          "note": "Hourly snapshots on the same disk."
        }
      ]
    },
    "docs": {
      "name": "Documents",
      "hosts": [
        "club-vm"
      ],
      "dependsOn": [
        "login"
      ],
      "endpoints": [
        {
          "fqdn": "docs.example.org",
          "exposure": "proxy",
          "via": "proxy"
        }
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "pgdump"
        },
        {
          "method": "restic",
          "to": "storage"
        }
      ]
    },
    "route": {
      "name": "Route into the hackerspace",
      "software": "Overlay routing peer",
      "hosts": [
        "club-vm"
      ],
      "data": "stateless"
    },
    "mail": {
      "name": "Mail",
      "provider": "mailco",
      "contracts": [
        "mail"
      ],
      "data": "stateful"
    }
  }
}
```

Was `just inventory` daraus ableitet, zum Beispiel: `hosts.club-vm.site` ist `club` (geerbt von `pve`); `services.docs.upstreamHosts` ist `club-vm`, `pve`, `vps`; `providers.hoster.affects` ist `docs`, `login`, `proxy`; `costs.monthly` ist `{"EUR": 6145, "USD": 250}`, und in `costs.byMonth` trägt der November die 30,00 USD des Mail-Vertrags.

### Im Editor

`inventory.json` beginnt mit `"$schema": "./inventory.schema.json"`. Editoren, die JSON Schema lesen (VS Code, Zed, IntelliJ, Neovim mit einem JSON-Language-Server), bieten dann die Felder zur Vervollständigung an, zeigen die Beschreibungen aus den Tabellen oben beim Überfahren und unterstreichen falsche Typen, unbekannte Felder und fehlerhafte Werte schon beim Tippen. Verweise und alle Regeln zwischen Einträgen prüft erst `nix flake check` (oder `just inventory-test`).

Nach einer Änderung am Format (neuer Tag des Inputs oder `lib/inventory-lab.nix`): `just inventory-schema` und `just inventory-diagram` und ein Testfall im Input oder in `tests/inventory-lab.nix`. Die Checks schlagen fehl, bis alles zusammenpasst.

Weiter mit: [Inputs und ihre Pins](#inputs-und-ihre-pins).

## Inputs und ihre Pins

Nur `nixpkgs` und `nixpkgs-unstable` laufen im nächtlichen Auto-Upgrade mit (`services.gitDeploy.prebuild.updateInputs` in `modules/deploy.nix`, aktualisiert von ursalia für alle Hosts). Alles, was bei einem kaputten Release das ganze Lab aussperren würde, ist separat gepinnt und wird von Hand gebumpt.

Jeder von Hand gebumpte Pin hat einen Alarm, der sagt, wann er dran ist ([#553](https://github.com/admin/nixlab/issues/553)), siehe [Monitoring](#monitoring):

- `PinnedPackageNewerRelease`, eine Woche nach einem neueren Upstream-Release: die Pakete der nixpkgs-Pins einzelner Dienste (außer Pocket ID), die Container-Pins und die OpenTofu-Provider (`modules/pinned-releases.nix`).
- `PinnedPackageBranchNewer`, eine Woche nachdem der gepinnte Zweig eine neuere Version bekommen hat: Pocket ID, das bewusst dem Stable-Zweig folgt; Upstream ist ihm daher fast den ganzen Release-Zyklus voraus.
- `FlakeInputNewerTag`, eine Woche nach einem neueren Tag: die per Tag gepinnten Inputs (`modules/flake-input-tags.nix`). Bis dahin hat ursalia meist schon einen Pull Request dafür geöffnet, siehe unten; der Alarm bleibt das Netz für einen liegengebliebenen.
- `FlakeInputBehind`, nach 14 Tagen: die an einem Zweig festgeschriebenen Inputs, während der Zweig weitergegangen ist (`modules/flake-input-lag.nix`).

| Input | Branch / Tag | Wer nutzt es | Nachts mit? | Ablauf |
| --- | --- | --- | --- | --- |
| `nixpkgs` | nixos-26.11 | alle NixOS-Hosts | ja | – |
| `nixpkgs-unstable` | nixos-unstable | ursalia (claude-code für die KVM-Brücke) | ja | keiner, solange die Brücke ein aktuelles claude-code braucht (Stable hinkt weit hinterher) |
| `nixpkgs-immich` | release-26.11 bei `4d21241` | ursalia (Immich-Paket; das Modul ist das von nixpkgs) | nein – Migrationen gehen nur vorwärts, Release-Notes lesen | nixos-26.11 hat 3.4.3 oder neuer und `immich-machine-learning` liegt im Cache ([NixOS/nixpkgs#599382](https://github.com/NixOS/nixpkgs/issues/599382)); dann `pkgs.immich` ([#1093](https://github.com/admin/nixlab/issues/1093)) |
| `sops-nix` | main | alle | nein – von Hand, Diff gelesen (läuft als root mit allen Secrets) | – |
| `nixpkgs-netbird` | nixos-unstable | NetBird-Server und die Clients der NixOS-Hosts und von zorlock (gusto: `netbirdio-tap`) | nein – bei einem Sicherheitshinweis, für eine benötigte Funktion oder zwei Minor-Versionen Rückstand, sonst höchstens monatlich; NetBird-VM-Tests, Postgres-Dump, Server zuerst, dann Clients ([#293](https://github.com/admin/nixlab/issues/293)) | keins – stabile Branches bekommen nach der Abzweigung kein neueres NetBird |
| `nixpkgs-pocketid` | nixos-26.11 | zummi (pocket-id-Paket) | nein | keiner – der IdP bleibt absichtlich aus dem nächtlichen Update; der Pin folgt `nixpkgs` zu jedem neuen Release-Zweig, und der zummi-Build schlägt fehl, solange er auf einem anderen Release steht |
| `disko` | main | ursalia, tummi, remote-collector (alle Mounts) | nein | – |
| `lanzaboote` | v1.2.0 | ursalia, tummi, aldrin, grammi, remote-collector (Secure Boot) | nein | – |
| `textfile-metrics` | v0.1.0 (eigener öffentlicher Flake) | alle NixOS-Hosts: die abgeschotteten Textfile-Writer, ihr Sandbox-Profil und die einzelnen Writer; die anderen eigenen Flakes unten bauen darauf auf | nein – per Tag, `just bump textfile-metrics <tag>`, signierter Commit | – |
| `restic-verified` | v0.2.0 (eigener öffentlicher Flake) | restic-Module der NixOS-Hosts und von zorlock: Prüfung, S3-Jobs, btrfs-Snapshots | nein – per Tag, `just bump restic-verified <tag>` | – |
| `git-deploy` | v0.3.0 (eigener öffentlicher Flake) | das Pull-Deploy jedes Hosts: das signaturgeprüfte nächtliche Update, sein Prebuild und der Weg zurück | nein – per Tag, `just bump git-deploy <tag>`; nie in den nächtlichen `updateInputs` | – |
| `maintenance-mode` | v0.1.0 (eigener öffentlicher Flake) | Hosts mit nginx oder Traefik: Wartungsmodus und Fehlerseiten | nein – per Tag, `just bump maintenance-mode <tag>` | – |
| `s3-binary-cache` | v0.1.0 (eigener öffentlicher Flake) | Hosts, die den S3-Binary-Cache nutzen: Substituter, Zugangsdaten, Upload-Werkzeug | nein – per Tag, `just bump s3-binary-cache <tag>` | – |
| `netbird-extras` | v0.1.0 (eigener öffentlicher Flake) | die Exit-Nodes (aldrin, zummi), der Forward-Filter und grammis Gruppen-Sync | nein – per Tag, `just bump netbird-extras <tag>` | – |
| `netbird-server` | v0.1.0 (eigener öffentlicher Flake) | grammi: der kombinierte NetBird-Server, der Reverse Proxy und der Upload-Server für Debug-Bundles (`hosts/grammi/netbird*.nix`); die NetBird-Pakete bleiben aus `nixpkgs-netbird` | nein – per Tag, `just bump netbird-server <tag>` | – |
| `nixos-agent-gate` | v0.1.0 (eigener öffentlicher Flake) | tummi und grammi: die Benutzer des Agenten zum Testen und Lesen und das VM-Modul (`hosts/tummi/agent-test.nix`, `hosts/grammi/agent-read.nix`, `modules/agent-vm-lab.nix`); gusto: das Agent-Gate (`hosts/gusto/agent-gate.nix`); seine Darwin-Inputs folgen `nixpkgs-darwin` und `nix-darwin` | nein – per Tag, `just bump nixos-agent-gate <tag>` | – |
| `homelab-inventory` | v0.1.0 (eigener öffentlicher Flake) | Validator des Inventars, Software-Sicht, `inventory-collect` und die Lab-Karte, bei der Auswertung von jedem Host gelesen | nein – per Tag, `just bump homelab-inventory <tag>` | – |
| `intel-gpu-metrics` | v0.1.0 (eigener öffentlicher Flake) | ursalia: Intel-GPU-Last aus `intel_gpu_top` als Textfile-Metriken | nein – per Tag, `just bump intel-gpu-metrics <tag>` | – |
| `disk-rescue` | v0.1.0 (eigener öffentlicher Flake) | tummi: bildet alte Platten einmal mit ddrescue ab und hängt die Abbilder schreibgeschützt ein | nein – per Tag, `just bump disk-rescue <tag>` | – |
| `nixpkgs-darwin`, `nix-darwin` | nixpkgs-26.11, nix-darwin-26.11 | zorlock, gusto | ja – ursalias Prebuild, optionale Gruppe `darwin`: erst wenn die Systeme beider Macs auf zorlock gebaut haben | – |
| `home-manager` | release-26.11 | gusto (Dotfiles) | ja – in der Gruppe `darwin`, mit `nix-darwin` | – |
| `nix-homebrew` | main | Macs mit Homebrew (gusto): das Modul, das Homebrew installiert | nein – `just mac-upgrade` | – |
| `homebrew-core`, `homebrew-cask` | main (`flake = false`) | Macs mit Homebrew: die festgeschriebenen Taps | nein – `just mac-upgrade` | – |
| `netbirdio-tap` | main (`flake = false`) | gusto: NetBird-App (Cask `netbird-ui`) | nein – `just mac-upgrade` | – |
| `stablyai-orca-tap` | main (`flake = false`) | gusto: Orca (Cask `orca`), gepinnt von `apps` | nein – `just mac-upgrade` | – |
| `darwin-apps` | v0.1.0 (eigener öffentlicher Flake) | die Macs: Software als Daten (`apps.json`), die Homebrew-Regeln, das Werkzeug `apps`, `darwin-rebuild-guard` | nein – per Tag, `just bump darwin-apps <tag>` | – |
| `admin-formulae-tap` | main (`flake = false`) | gusto: universal-clipboard-doctor (eigener Homebrew-Tap) | nein – `just mac-upgrade` | – |
| `yetidevworks-drydock-tap` | main (`flake = false`) | gusto: drydock (Homebrew-Tap), gepinnt von `apps` | nein – `just mac-upgrade` | – |
| `hyprmac` | main | gusto: der Tiling-Fenstermanager HyprMac und sein home-manager-Modul; die App aktualisiert sich nur über `just mac-upgrade` | nein – `just mac-upgrade` | – |
| `proxmark5` | v0.2.2 (eigener öffentlicher Flake) | gusto: Client und Firmware für den Proxmark5 (`proxmark3-pm5`) und die BLE-Brücke für macOS (`pm5-ble-bridge`), über `pkgs/default.nix` | nein – per Tag, `just bump proxmark5 <tag>`; neue Firmware muss danach geflasht werden | – |
| `phos5gui` | v0.1.10 (eigener öffentlicher Flake) | gusto: Phos5GUI, die Desktop-GUI für den Proxmark5 (`phos5gui`), auf `proxmark3-pm5` aus `proxmark5`, über `pkgs/default.nix` | nein – per Tag, `just bump phos5gui <tag>` | – |
| `pyproject-nix`, `uv2nix`, `pyproject-build-systems` | main | gusto: bauen die Python-MCP-Server der Claude-App aus ihrer `uv.lock` (`pkgs/uv-mcp.nix`) | nein – von Hand mit Blick auf den Diff (`nix flake update pyproject-nix uv2nix pyproject-build-systems`) | – |
| `arkkvm-mcp-src` | main (`flake = false`) | gusto: Quelle des MCP-Servers für ArkKVM (öffentliches Repo) | nein – von Hand (`nix flake update arkkvm-mcp-src`) | – |

Die absichtlich von Hand gebumpten Pins (`nixpkgs-netbird` und `nixpkgs-stalwart`, beide auf nixos-unstable, wo möglich auf der Revision von `nixpkgs-unstable`; `nixpkgs-immich` auf einer festen nixos-26.11-Revision, bis der Build-Fehler behoben ist) bewegen sich jeweils an ihrem eigenen Tag; die Pins für OpenCloud, Karakeep und Readeck sowie `nixpkgs-next` endeten mit dem Wechsel auf 26.11 ([#434](https://github.com/admin/nixlab/issues/434)); ein Bump landet, wo die gewünschte Version dort vorhanden ist, auf einer Revision, die ein anderer von ihnen schon hat – eine Revision weniger auszuwerten, eine Kopie jeder Bibliothek weniger in den Closures. Hosts und Module lesen einen Pin als `inputs.<pin>.legacyPackages.${system}` ([#17](https://github.com/admin/nixlab/issues/17), [#315](https://github.com/admin/nixlab/issues/315)).

**Bump-Pull-Requests für die per Tag gepinnten Inputs** ([#837](https://github.com/admin/nixlab/issues/837)): Jeden Sonntag um 10:00, nach dem nächtlichen Prebuild, sieht sich ursalias Job `bump-prs` (`modules/bump-prs.nix`) jeden Input von `admin` oder `nix-community` an, der per Versions-Tag gepinnt ist. Für jeden mit neuerem Tag pusht er einen Branch `bump/<input>-<tag>` – Tag in `flake.nix` geändert, `nix flake update <input>`, alle NixOS-Hosts gebaut, `nix flake check --no-build` – und öffnet einen Pull Request mit den Upstream-Commits und -Dateien. Nichts wird automatisch gemergt: Diff lesen und mit `just merge bump/<input>-<tag>` mergen (lanzaboote berührt Secure Boot, eigene Tags ändern Code).

- Eigene Tags müssen annotiert und mit einem Schlüssel signiert sein, den GitHub verifiziert hat, wie bei `just bump`; sonst gibt es keinen PR und `BumpPrFailed` meldet sich. lanzabootes Tags sind nicht signiert: Ein annotierter Tag reicht, der PR sagt, dass die Signatur nicht verifiziert ist.
- Ist `main` weitergelaufen, baut der nächste Lauf den Branch darauf neu und aktualisiert denselben PR – aber nur, solange jeder Commit darauf vom Job selbst stammt; ein Branch, auf den jemand gepusht hat, bleibt unangetastet. Vor einem Merge frischt `systemctl start bump-prs` auf ursalia ihn sofort auf.
- Ein neuerer Tag schließt den PR des älteren und löscht dessen Branch. Scheitert ein Host oder ein Check, wird der PR als Entwurf geöffnet; er wird wieder bereit, sobald ein Neubau durchgeht.
- Der Job baut nur auf einem verifizierten `main` (dieselbe Signaturprüfung wie das nächtliche Upgrade). Sein Token (`hosts/ursalia/bump-prs.yaml`) ist fein abgestimmt, nur für `admin/nixlab`: Contents und Pull requests, Lesen und Schreiben. Anlegen über das vorausgefüllte Formular im Kommentar von `just bump-prs-token`, kopieren, `just bump-prs-token`, Datei committen, ursalia deployen.
- Derselbe Job öffnet Pull Requests für die [Container-Image-Pins](#wöchentliche-pull-requests).
- Metriken und Alarme: `BumpPrsStale` (15 Tage kein vollständiger Lauf), `BumpPrFailed`; Panels „Bump pull requests“ in der Host-Übersicht.

**Die Darwin-Inputs ziehen mit dem nächtlichen Prebuild mit** ([#837](https://github.com/admin/nixlab/issues/837)): `nixpkgs-darwin`, `nix-darwin` und `home-manager` sind die optionale Gruppe `darwin` von ursalias Prebuild (`services.gitDeploy.prebuild.optionalGroups`, git-deploy v0.3.0). Nachdem die NixOS-Hosts gebaut und geprüft sind, aktualisiert ursalia diese drei und baut `darwinConfigurations.<mac>.system` für jeden Mac auf zorlock, als zorlocks Benutzer `nix-builder` – für dessen Daemon nicht vertrauenswürdig, sein einziger Schlüssel (`just darwin-builder-key`, `hosts/ursalia/darwin-builder.yaml`) startet nur `nix-daemon --stdio` und nur aus dem Mesh (`modules/darwin/nix-build-user.nix`). Die Ergebnisse kommen zurück und mit dem Rest in den Lab-Cache. Antwortet zorlock nicht oder baut ein Mac nicht, bleiben nur diese drei Inputs stehen, der Rest des Locks zieht weiter; `GitDeployPrebuildGroupBehind` meldet sich nach 3 Tagen (bei einer Gruppe, die noch nie gebaut hat, schon in der ersten fehlgeschlagenen Nacht), Panel „Prebuild input groups“ im Hosts-Überblick. Auf den Macs heißt das: `git pull`, dann `just mac-switch`, kein `nix flake update` mehr von Hand. zorlock substituiert auch aus dem Lab-Cache (`modules/darwin/nix-cache-lab.nix`, der Leseschlüssel aus `secrets/nix-cache.yaml` über sops), gusto ebenso ([#1083](https://github.com/admin/nixlab/issues/1083)).

Die Homebrew-Inputs sind der Grund, warum ein Cask eine feste Version hat: Mit `mutableTaps = false` kann Homebrew seine Taps nicht selbst aktualisieren, siehe [macOS-Hosts](#macos-hosts).

`nix flake check` prüft zusätzlich, dass `hosts/grammi/dashboards/topology.json` zu dem passt, was `topology.nix` gerade erzeugt – ein neuer Exporter ohne `just topology` lässt den Check fehlschlagen.

Weiter mit: [gusto – die Admin-Workstation](#gusto--die-admin-workstation).

## gusto – die Admin-Workstation

gusto ist das MacBook Pro, von dem aus alles in diesem Repo läuft: Deploys, Secrets, Tofu, die Doku. Es ist der zweite nix-darwin-Host neben zorlock und das einzige Gerät im Lab, an dem ein Mensch sitzt. Diese Seite ist die vollständige Referenz dafür – was darauf ist, wo jeder Teil konfiguriert wird, wie es im Alltag benutzt wird und was zu prüfen ist, wenn etwas nicht geht. *Warum* es so gebaut ist (Homebrew-Richtlinie, NetBird als App, die Unterschiede zu zorlock), steht unter [macOS-Hosts](#macos-hosts).

### Überblick

| | |
| --- | --- |
| Hardware | Apple MacBook Pro (Apple Silicon), im Inventar `kind: laptop`, `availability: intermittent` |
| System | macOS (Englisch, Region Deutschland), FileVault an |
| Konfiguration | `darwinConfigurations.gusto` in `flake.nix`: nix-darwin + home-manager (Benutzer `admin`) |
| Gebaut und geschaltet | auf gusto selbst, aus dem Arbeitsklon `~/Projects/homelab/nixlab` – `just mac-switch` |
| Apps | Homebrew-Casks; Homebrew und seine Taps in `flake.lock` festgeschrieben (Homebrew-Richtlinie des Inputs `darwin-apps`); alle Software steht in `hosts/gusto/apps.json` |
| Repo-Werkzeuge | aus der devShell des Flakes, von direnv im Repo-Ordner geladen |
| SSH | Client, Schlüssel nur in 1Password; Remote Login nur für den Forced-Command-Schlüssel des Agenten ([Agent-Gate](#agent-gate)) |
| Mesh | NetBird-Peer `gusto` (Cask `netbird-ui`), Gruppe `admin-workstations` |
| Secrets | `hosts/gusto/mcp.yaml` (die [MCP-Server der Claude-App](#mcp-server-der-claude-app)) und `atuin.yaml`, verschlüsselt für den Workstation-age-Schlüssel, nicht für das Gerät; gustos eigene Host-Schlüssel öffnen nur den Leseschlüssel des Lab-Caches (`secrets/nix-cache.yaml`, sops-nix) |
| Monitoring | keins; nicht in der Topologie, nichts im Lab hängt davon ab (`criticality: lab`) |
| Sicherung | Arq 7 nach Garage auf aldrin, dazu Time Machine |

### Dateien

| Datei | Inhalt |
| --- | --- |
| `hosts/gusto/configuration.nix` | System: Hostname, Nix-Einstellungen, Touch ID für sudo, Taps, SSH-Hostkeys, `SSH_AUTH_SOCK` für GUI-Apps, macOS-Einstellungen, Einbindung von home-manager |
| `hosts/gusto/home.nix` | admins Home: Umgebung, Links, zsh und Helfer, CLI-/TUI-Werkzeuge, Ghostty, git |
| `hosts/gusto/ssh.nix` | `~/.ssh/config` und `~/.ssh/pub/` |
| `hosts/gusto/mcp.nix`, `mcp.yaml` | Die MCP-Server der Claude-App: `mcp-run` und ihre Einträge in den Konfigs von Claude; ihre Zugangsdaten (sops) |
| `hosts/gusto/claude-skills.nix`, `claude-skills/` | Claude-Code-Skills, verlinkt nach `~/.claude/skills/<name>`, damit jede Session auf gusto sie hat: `upstream-scan` („prüfe upstream“: Reaktionen auf Issues, PRs und Kommentare außerhalb von admin/*, Forenthreads, Releases; Skripte und Threadliste in `scripts/upstream-scan`, gemeinsam mit Kiro; Ergebnis in `~/.local/state/upstream-scan`). Von Hand angelegte Skills in `~/.claude/skills` bleiben |
| `hosts/gusto/kiro-settings.nix` | Benachrichtigungs- und Terminaltitel-Einstellungen der Kiro CLI ([#1483](https://github.com/admin/nixlab/issues/1483)): Jeder Switch mischt `chat.enableNotifications = true`, `chat.notificationMethod = "auto"` und `chat.terminalTitle = true` mit `jq` in `~/.kiro/settings/cli.json` und lässt jeden anderen Schlüssel unverändert; die Datei bleibt für `kiro-cli settings` beschreibbar, und ein zweiter Switch ändert nichts. `~/.kiro` ist eine dokumentierte XDG-Ausnahme: Es ist der Pfad, den kiro-cli liest |
| `hosts/gusto/sketchybar.nix` | SketchyBar statt der Menüleiste: Items, Plugin-Skripte, HyprMacs Status-Export |
| `pkgs/sketchybar-menus.nix` | `menus`, der Helfer, der die Menüs der aktiven App für SketchyBar auflistet und öffnet ([von Felix Kratz](https://github.com/FelixKratz/dotfiles/blob/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/helpers/menus/menus.c), GPL-3.0) |
| `pkgs/sketchybar-event-providers.nix` | `cpu_load` und `network_load`, die alle zwei Sekunden die CPU-Last und die Raten einer Schnittstelle an SketchyBar schicken ([von Felix Kratz](https://github.com/FelixKratz/dotfiles/tree/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/helpers/event_providers), GPL-3.0) |
| `hosts/gusto/dracula.nix` | die Dracula-Palette für `home.nix`, SketchyBar und HyprMacs Fokusrahmen |
| `hosts/gusto/agent-gate.nix`, `agent-gate.pub` | Entfernte Anmeldung, Schlüsselzeile, `from=`, die Lab-Befehle und der Daemon `agent-gate-ula` um das Modul `agent-gate` des Inputs `nixos-agent-gate`, für den einen Forced-Command-Schlüssel des KI-Agenten; dessen öffentlicher Teil |
| `hosts/gusto/ssh/*.pub` | Öffentliche Hälften der SSH-Schlüssel (einer pro Ziel), verlinkt nach `~/.ssh/pub/` |
| `hosts/gusto/apps.json` | Alle Software: Casks, Formeln, Mac App Store, nixpkgs (System, Benutzer, Schrift), jeweils mit Notiz – `apps-list` |
| `modules/darwin/apps-lab.nix`, `.darwin-apps.json` | Der Lab-Teil von [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps): Richtlinie an, Taps; Einstellungen des Werkzeugs `apps` |
| `darwin-apps` (Input) | Modul und Schema für `apps.json`, die Homebrew-Richtlinie, das Werkzeug hinter `apps` (`install`, `uninstall`, `list`, `search`), `apps-list`, `apps-rm` |
| `darwin-rebuild-guard` (Input) | Die Mechanik hinter den `mac-*`-Rezepten |
| `.envrc` | `use flake` – direnv lädt die devShell im Repo-Ordner |
| `docs/install-gusto.md` | gusto von Grund auf aufsetzen (nur in der privaten Doku) |

Flake-Inputs nur für gusto: `home-manager`, `nix-homebrew`, `homebrew-core`, `homebrew-cask`, `netbirdio-tap`, `stablyai-orca-tap`, `admin-formulae-tap`, `yetidevworks-drydock-tap`, `hyprmac`, `proxmark5`, `phos5gui` und für die MCP-Server `pyproject-nix`, `uv2nix`, `pyproject-build-systems` und `arkkvm-mcp-src` – siehe [Flake-Inputs](#inputs-und-ihre-pins). Die Homebrew-Regeln (`darwin-apps`) gelten auch für zorlock.

### Was installiert ist

gusto wurde am 2026-10-21 bewusst „nackt“ aufgesetzt: keine App-Liste aus der vorherigen Installation übernommen, nur eine Grundausstattung. Alles andere kommt dazu, wenn es gebraucht wird (siehe [Im Alltag](#im-alltag)), die Liste ist seitdem gewachsen. Die Tabellen beschreiben die wichtigsten Apps und sind nicht vollständig; die vollständige, aktuelle Liste ist `hosts/gusto/apps.json` – `apps-list`.

#### Apps (Homebrew-Casks)

| Cask | Wofür |
| --- | --- |
| `1password`, `1password-cli` | Passwörter, der SSH-Agent mit allen SSH-Schlüsseln, `op` für Skripte (age-Schlüssel für sops). Die CLI als Cask, nicht aus nixpkgs: Sie entsperrt über die App mit Touch ID, und das geht nur mit dem signierten Binary des Herstellers. |
| `vivaldi` | Browser |
| `arq` | Sicherung nach Garage auf aldrin |
| `claude` | Claude-Desktop-App; ihre lokalen MCP-Server: [MCP-Server der Claude-App](#mcp-server-der-claude-app) |
| `ghostty` | Terminal |
| `netbirdio/homebrew-tap/netbird-ui` (+ Formula `netbird`) | NetBird-Menüleisten-App und Daemon – siehe [NetBird](#netbird) |
| `stablyai/homebrew-orca/orca` | Orca – IDE, um mehrere KI-Coding-Agenten nebeneinander in Terminals und Worktrees laufen zu lassen; aus Stablys eigenem Tap (Input `stablyai-orca-tap`), aktualisiert sich selbst. Entfernen löscht per zap auch `~/.orca` |
| `shottr` | Screenshots |
| `telegram`, `whatsapp` | Messenger |
| `spotify` | Musik |
| `alfred` | KI-Chat gegen Ollama auf zorlock, nur im Mesh: offizieller ChatGPT-Workflow mit eigener Adresse und Patch für Ollamas letzten Stream-Chunk (`apps.json`); Powerpack und Workflow liegen in der App |
| Continue (kein Cask) | KI-Assistent in VS Code gegen Ollama auf zorlock, nur im Mesh: Erweiterung aus nixpkgs und `~/.continue/config.yaml` in `hosts/gusto/continue.nix`; Telemetrie aus, die Konfiguration ist schreibgeschützt |
| `visual-studio-code` | Editor (Microsofts Build wegen Remote-SSH und Pylance); Telemetrie aus, `settings.json` kommt aus home-manager und ist schreibgeschützt |

Aus dem Mac App Store (`homebrew.masApps`, über `mas`; braucht die App-Store-Anmeldung): **1Blocker**, **1Password for Safari**, **Ivory**, **TestFlight**, **Xcode** (zum Bauen von HyprMac-Änderungen für upstream; die Command Line Tools bleiben das aktive Developer-Verzeichnis, ein Build setzt `DEVELOPER_DIR` selbst). `zap` entfernt auch App-Store-Apps, die nicht deklariert sind; `just mac-switch` hält vorher an und fragt (siehe [macOS-Hosts](#macos-hosts)).

Bevor ein Cask entfernt wird, das eigene Hintergrunddienste oder eine Treibererweiterung registriert (etwa Karabiner-Elements), zuerst den Uninstaller der App ausführen. `zap` löscht die Dateien, lässt diese Dienste aber registriert; launchd versucht dann weiter, die fehlende App zu starten, und jeder Versuch öffnet einen Dialog „The file can't be found“ – etwa einen alle 10 Sekunden (passiert am 2026-11-21 nach dem Entfernen von Karabiner). Reste zeigen `launchctl list | grep <hersteller>` und `sudo launchctl list | grep <hersteller>`; entfernen mit `launchctl bootout gui/$(id -u)/<label>` bzw. `sudo launchctl bootout system/<label>`, die Treibererweiterung unter System Settings > General > Login Items & Extensions ausschalten.

#### Systemweit (nix-darwin)

`git`, `gh`, `just`, `jq`, `neovim` (`EDITOR`/`VISUAL`, bleibt auch unter sudo erhalten), `curl`, `wget`, `rsync`; zsh als Systemshell (`programs.zsh`); die Schrift **Maple Mono NF** (Nerd Font) für Ghostty und die TUIs.

#### admin (home-manager)

| Werkzeug | Hinweise |
| --- | --- |
| zsh | Konfig in `~/.config/zsh`, Autosuggestions, Syntax-Hervorhebung, Verlauf in `~/.local/state/zsh/history` |
| atuin | Shell-Verlauf in SQLite, Suche mit Ctrl-R / ↑; Update-Prüfung aus |
| fzf | Ctrl-T (Dateien), Alt-C (cd) |
| zoxide | `z <Teil eines Pfads>` |
| direnv + nix-direnv | Umgebungen pro Ordner; hält Flake-Shells im Cache und schützt sie vor der GC |
| bat, eza, ripgrep, fd, tree | Ersatz für `cat`/`ls`/`grep`/`find`; eza bringt `ls`, `ll`, `la`, `lt` mit |
| lazygit, btop, yazi, tmux | TUIs; yazi als `y` (wechselt beim Beenden in den letzten Ordner), tmux mit Maus, `tmux-256color` |
| nvd, nix-output-monitor | Closure-Vergleiche, lesbare Build-Ausgabe (`nom`) |
| uv | Python-Werkzeuge (`uv tool install` → `~/.local/bin`) |
| typst | Dokumente (real-fast-document) |
| GnuPG | `programs.gpg`, Homedir `~/.local/share/gnupg` (`GNUPGHOME`, admin/nixlab#1225); der Agent fragt über `pinentry_mac`. `gpg.conf` und `gpg-agent.conf` sind in `home.nix` deklariert; nur Schlüssel und Vertrauen werden von Hand zurückgespielt (admin/nixlab#76) |
| HyprMac | Tiling-Fenstermanager (im Stil von Hyprland, am 2026-11-21 statt AeroSpace gewählt). Aus seinem eigenen Flake (Input `hyprmac`): das signierte Release-DMG und das home-manager-Modul `programs.hyprmac`, das das Projekt mitliefert ([Modul](https://github.com/zacharytgray/HyprMac/blob/f8f9c8e500d61653d4fec00e34504f5e735ee83e/nix/hm-module.nix) von Emil Nymann Sølyst, überarbeitet von Zachary Gray). Startet per launchd bei der Anmeldung; gehaltenes Caps Lock ist die Hypr-Taste, Hypr+Return öffnet Ghostty, Ghosttys Quick Terminal ist ⌃⌥⌘T. Updates nur mit `just mac-upgrade` – HyprMacs eigener Updater bleibt bei einer Nix-Installation aus. |
| Trickpad | Trackpad-Gesten: drei Finger nach links/rechts wechseln den HyprMac-Workspace, vier Finger nach links/rechts schalten den Fokus durch die Kacheln (`hyprmac://`-Links), einen Finger ablegen und daneben tippen sendet Return/Escape. Eigenes Paket `pkgs/trickpad.nix` (aus dem Quellcode ohne Updater gebaut, [nach Eric Kucks Dotfiles](https://github.com/EricKuck/dotfiles/blob/c01ea776f1e8/packages/trickpad/default.nix)), echte Kopie in Home Manager Apps für Accessibility, launchd-Agent, schreibgeschützte `~/.config/trickpad/config.toml` |
| DockPin | hält das Dock auf dem Dell, statt es an der Unterkante zum LG springen zu lassen; mit gehaltener ⌥-Taste lässt es sich bewusst versetzen. Eigenes Paket `pkgs/dockpin.nix` (mit SwiftPM aus dem Quellcode ohne den Sparkle-Updater gebaut), echte Kopie in Home Manager Apps für Accessibility, launchd-Agent; der erlaubte Bildschirm ist in der App eingestellt (nur DELL U4021QW) |

#### Repo-Werkzeuge (devShell)

`sops`, `age`, `opentofu`, `dnscontrol`, `nvd` – aus `devShells.aarch64-darwin.default`, in den Versionen aus `flake.lock`. Sie sind in jeder Shell im Repo-Ordner da (direnv), sonst nicht. `dnscontrol` läuft über `just dns-*`, das die Zugangsdaten mit sops entschlüsselt – siehe [macOS-Hosts](#dnscontrol). Die Doku-Werkzeuge (pandoc, WeasyPrint, Zensical) gehören nicht dazu; `just docs` und `just docs-serve` holen sich ihre eigenen.

### Umgebung

| Variable / Pfad | Wert | Warum |
| --- | --- | --- |
| `PATH` | Nix-Profile, dann `/opt/homebrew/bin:sbin`, dann die macOS-Ordner; für admin `~/.local/bin` davor | Nix vor Homebrew, Homebrew vor Apples Platzhaltern; nirgends `brew shellenv` |
| `SSH_AUTH_SOCK` | `~/.1password/agent.sock` | jeder SSH-Client spricht mit 1Password – in Shells (home-manager) und GUI-Apps (`launchd.user.envVariables`) |
| `SOPS_AGE_KEY_CMD` | `sops-age-key` (`hosts/gusto/sops-yubikey.nix`) | sops bekommt den post-quanten-sicheren Workstation-Schlüssel (#857), den der YubiKey aus `~/.config/sops/age/workstation-pq.age` entschlüsselt, solange er steckt (ein Antippen gilt 15 s), sonst den PQ-Schlüssel aus 1Password (`sops-age-workstation-pq`); `NIXLAB_SOPS_1PASSWORD=1` erzwingt 1Password; nie im Klartext auf der Platte |
| `EDITOR`, `VISUAL` | `nvim` | |
| `GOPATH` / `GOBIN` | `~/.local/share/go` / `~/.local/bin` | XDG; Programme in den einen persönlichen PATH-Ordner |
| `CARGO_HOME` / `CARGO_INSTALL_ROOT` | `~/.local/share/cargo` / `~/.local` | ebenso; `cargo install` schreibt nach `<root>/bin` |
| `ZDOTDIR` | `~/.config/zsh` | gesetzt vom Platzhalter `~/.zshenv`, den home-manager schreibt |

#### Von home-manager verwaltete Dateien und Links

| Pfad | |
| --- | --- |
| `~/.zshenv` → `~/.config/zsh/.zshenv`, `.zshrc` | zsh |
| `~/.config/git/config` | git |
| `~/.config/ghostty/config` | Ghostty |
| `~/Library/Application Support/HyprMac/config.json` | HyprMac – schreibgeschützt: eine Änderung im Einstellungsfenster gilt bis zum nächsten Neuladen und gehört in `home.nix` |
| `~/Applications/Home Manager Apps/HyprMac.app` | echte Kopie (`targets.darwin.copyApps`) – die App, der macOS Accessibility erlaubt |
| `~/Library/Application Support/HyprMac/monitor-config.json` | HyprMac pro Mac: Workspaces pro Monitor, Teilungsgrenzen, Platz für SketchyBar, Status-Export, `hyprmac://`-Links – schreibgeschützt wie `config.json` |
| `~/.config/sketchybar/sketchybarrc` | SketchyBar – schreibgeschützt; nach einem Switch `sketchybar --reload` |
| `~/.config/tmux/tmux.conf`, `~/.config/atuin/config.toml`, `~/.config/direnv/…`, `~/.config/lazygit/config.yml` | die Werkzeuge |
| `~/.ssh/config`, `~/.ssh/pub/` | SSH |
| `~/.1password/agent.sock` → `~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock` | Pfad ohne Leerzeichen für den Agent; 1Password legt ihn nicht selbst an |
| `~/.config/ssh` → `~/.ssh` | XDG-Regel: Werkzeuge ohne XDG-Unterstützung bekommen einen Link unter `~/.config` |

Findet home-manager eine Datei schon vor, die es schreiben will (erster Switch auf frischem macOS), wird sie in `<Name>.before-hm` umbenannt, statt den Switch abzubrechen.

### macOS-Einstellungen

Am 2026-10-21 einzeln entschieden; alles nicht Genannte ist macOS-Standard.

| Bereich | Einstellung | nix-darwin-Option |
| --- | --- | --- |
| Menüleiste | ausgeblendet, erscheint, wenn der Zeiger den oberen Rand berührt – SketchyBar nimmt ihren Platz ein | `NSGlobalDomain._HIHideMenuBar` |
| Menüleisten-Uhr | 24 h, Wochentag, kein Datum | `menuExtraClock.Show24Hour`, `ShowDayOfWeek`, `ShowDate = 2` |
| Dock | immer sichtbar, keine Vergrößerung, Symbolgröße 66 | `dock.autohide`, `magnification`, `tilesize` |
| | keine Startanimation, kein Hüpfen | `dock.launchanim`, `CustomUserPreferences."com.apple.dock"."no-bouncing"` |
| | ins App-Symbol minimieren, Effekt „Skalieren“, keine zuletzt benutzten Apps | `minimize-to-application`, `mineffect`, `show-recents` |
| | aktive Ecke unten rechts: Schnelle Notiz | `dock.wvous-br-corner = 14` |
| | Dock-Inhalt | (noch) nicht verwaltet |
| Finder | Pfadleiste an, Statusleiste aus, Symbole auf dem Schreibtisch, Listenansicht, Ordner zuerst (Fenster und Schreibtisch) | `finder.ShowPathbar`, `ShowStatusBar`, `CreateDesktop`, `FXPreferredViewStyle = "Nlsv"`, `_FXSortFoldersFirst`, `_FXSortFoldersFirstOnDesktop` |
| Allgemein | dunkles Erscheinungsbild, alle Dateiendungen, automatische Großschreibung, Punkt nach doppeltem Leerzeichen | `NSGlobalDomain.AppleInterfaceStyle`, `AppleShowAllExtensions`, `NSAutomaticCapitalizationEnabled`, `NSAutomaticPeriodSubstitutionEnabled` |
| Trackpad | Force Click an, Zeigergeschwindigkeit 1 | `NSGlobalDomain."com.apple.trackpad.forceClick"`, `"com.apple.trackpad.scaling"` |
| Tastatur | Eingabequellen Deutsch (Haupt) und U.S. | `CustomUserPreferences."com.apple.HIToolbox".AppleEnabledInputSources` – U.S. für KVM-Sitzungen (NanoKVM Go+ und ArkKVM tippen PC-Scancodes); wirkt nach einmal Ab- und Anmelden |
| | Caps Lock ist HyprMacs Hypr-Taste (von HyprMac per `hidutil` auf F18 gelegt); allein angetippt tut sie nichts | nicht über Nix: Unter Modifier Keys muss Caps Lock für jede Tastatur „Caps Lock“ bleiben |
| | Wischen mit drei und vier Fingern horizontal aus (gehört Trickpad); Vollbild-Apps über Control+Links/Rechts | `trackpad.TrackpadThreeFingerHorizSwipeGesture`, `TrackpadFourFingerHorizSwipeGesture = 0` |
| Fenster | Klick auf den Schreibtisch zeigt ihn nicht frei, macOS-Kacheln per Ziehen an den Rand aus, Stage Manager aus; Spaces in fester Reihenfolge, einer pro Display – für HyprMac | `WindowManager.EnableStandardClickToShowDesktop`, `EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag`, `EnableTilingOptionAccelerator`, `GloballyEnabled`; `dock.mru-spaces`, `spaces.spans-displays` |
| HyprMac | Workspaces 1–6 auf dem Dell, 7–0 auf dem LG (Namen und feste Apps in `home.nix`, Crest auf 1); mit dem AirPanel 16 1–6 auf dem eingebauten Display, 7–0 auf dem AirPanel (`workspaceMonitorsPerDisplaySet`, 1b, 2026-12-02); sonst verteilt HyprMac sie unterwegs auf die angeschlossenen Bildschirme; Spotify (Hypr+M), Home Assistant (Hypr+H), NeoHtop (Hypr+A) und Bloom (Hypr+B) und das 1Password-Hauptfenster (Hypr+Ctrl+P) je in einem eigenen Scratchpad, Hypr+Cmd+P öffnet 1Password Quick Access (sendet dessen Kürzel ⌘⌥\), Hypr+P pausiert das Tiling (HyprMac-Standard), Hypr+S behält das Haupt-Scratchpad (eigene Scratchpads, ab HyprMac 0.30.0); 1Password, Shottr, Raycast, Alfred nie gekachelt; gespeichertes Layout pro Monitorkombination beim Login zurück; HyprMacs eigener Fokusrahmen in Dracula-Lila, schwebende Fenster pink umrandet, inaktive Fenster abgedunkelt (1a, 2026-11-21, admin/nixlab#540 – statt JankyBorders, das die 1 px umranden würde, die HyprMac von versteckten Workspaces unten rechts stehen lässt) | `programs.hyprmac.settings`, `monitorSettings` (home-manager) |
| SketchyBar | Leiste oben auf jedem Display (am 2026-11-21 entschieden, admin/nixlab#540): links das Apfel-Item – ein Klick tauscht die Workspaces gegen die Menüs der aktiven App und zurück (nach Felix Kratz' Dotfiles; ein Klick auf ein Menü öffnet das echte, die Menüs folgen der aktiven App bis zum nächsten Klick auf den Apfel) – danach die HyprMac-Workspaces dieses Displays mit ihren App-Icons – leere gedimmt, der angezeigte umrahmt, der fokussierte lila; ein Klick fokussiert den Workspace (`hyprmac://focus`) – danach die aktive App; rechts Spotify (nur während etwas läuft, Klick: Play/Pause), eine CPU-Kurve (Klick: Aktivitätsanzeige), Upload- und Download-Rate der Schnittstelle der Default-Route, Netzwerk (Klick: Anschluss, Hostname, IP, Subnetzmaske, Router – ein Klick auf eine Zeile kopiert sie; Rechtsklick: Netzwerk-Einstellungen), Lautstärke (Klick: Regler und Ausgabegeräte; Rechtsklick: Ton-Einstellungen; Scrollen: Lautstärke), Akku, Datum und Uhrzeit (Klick: Calendar). CPU-Kurve, Raten und die beiden Popups nach Felix Kratz' Widgets ([Dotfiles](https://github.com/FelixKratz/dotfiles/tree/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/items/widgets)), seit 2026-11-21 zum Ausprobieren (2a–2c). Startet per launchd als admins Agent. HyprMac schreibt bei jeder Änderung `state.json`, löst `hyprmac_change` aus und hält oben auf dem Dell, dem LG, dem AirPanel und dem eingebauten Display 40 px frei; Sidecar braucht dafür erst seinen Namen in `maxSplitsPerMonitor`. Keine Metriken und kein Dashboard: aus dem Lab gibt es nichts zu beobachten | `programs.sketchybar` (home-manager), `hosts/gusto/sketchybar.nix`; Schrift `sketchybar-app-font` (`apps.json`) |
| Netzwerknamen | `gusto` als Computer-, lokaler Host- und SMB-NetBIOS-Name | `networking.*Name`, `smb.NetBIOSName` |
| Sprache, Region | Englisch, Deutschland | nicht über Nix – bei der macOS-Einrichtung |

Nach jedem Switch läuft `activateSettings -u` als admin, damit die meisten Einstellungen ohne Abmelden greifen.

### Nix

Experimentelle Features `nix-command flakes`; nur root ist trusted user; keine Channels; `min-free` 5 GiB / `max-free` 20 GiB; Store-Optimierung an; Garbage Collection sonntags 12:15, alles älter als 30 Tage. Der einzige zusätzliche Binary-Cache ist der des Labs (`modules/darwin/nix-cache-lab.nix`, [#1083](https://github.com/admin/nixlab/issues/1083)): Er enthält, was ursalias nächtlicher Prebuild für gusto gebaut hat. Sein Leseschlüssel kommt über sops-nix, entschlüsselt nur mit gustos Post-Quantum-Schlüssel `/var/lib/sops-nix/key.txt` (nicht mit dem SSH-Host-Schlüssel); nach einer Neuinstallation ist er neu, dann `.sops.yaml` anpassen und `sops updatekeys secrets/nix-cache.yaml` ausführen. Keine Community-Caches: Alle Inputs folgen nixpkgs, sie hätten keine Treffer.

### Sicherheit

- **FileVault** an (macOS-Einrichtung).
- **sudo mit Touch ID** (`/etc/pam.d/sudo_local`, das macOS-Updates in Ruhe lassen), auch in tmux (`pam_reattach`).
- **Remote Login nur für das Agent-Gate**: sshd nimmt nur Schlüssel an, kein root, nur admin und nur den einen Schlüssel aus `hosts/gusto/agent-gate.nix` (`AuthorizedKeysFile none`) – siehe [Agent-Gate](#agent-gate). gustos Host-Schlüssel aus Inventar und `.sops.yaml` ist nur für den Leseschlüssel des Lab-Caches Empfänger.
- **Schlüssel nur in 1Password**: SSH-Schlüssel (Agent), der age-Schlüssel für sops (`op read`), die Arq-Zugangsdaten. Nichts Privates unter `~/.ssh`. Die Zugangsdaten der MCP-Server liegen in sops (`hosts/gusto/mcp.yaml`), lesbar nur mit diesem age-Schlüssel.

### SSH

`~/.ssh/config` wird erzeugt (`hosts/gusto/ssh.nix`). Ganz oben, vor jedem `Host`-Block: `IdentitiesOnly yes`, `Compression yes`, `SendEnv LANG LC_*` – in ssh_config gewinnt der erste Wert, also kann nichts weiter unten sie ändern. Danach ein YubiKey-`Match`-Block pro Lab-Host und GitHub (`IdentityAgent none`, die Schlüsseldatei aus `~/.ssh/yubikey/`), der nur greift, solange der YubiKey steckt und das nixpkgs-ssh fragt; `IdentityAgent ~/.1password/agent.sock` steht zuletzt in `Host *`. Jedes `IdentityFile` nennt einen **öffentlichen** Schlüssel in `~/.ssh/pub/`; daran erkennt der Agent, welchen einen Schlüssel er anbieten soll.

Hostkeys: Lab-Hosts aus `inventory.json` (`/etc/ssh/ssh_known_hosts`), GitHub fest hinterlegt; der Rest landet beim ersten Kontakt in `~/.ssh/known_hosts`.

| `ssh …` | Ziel | Benutzer | Schlüssel (`~/.ssh/pub/`) | Hinweise |
| --- | --- | --- | --- | --- |
| `aldrin`, `grammi`, `zummi`, `ursalia`, `cuckoosegg` (auch `<host>.peer.homelab.example`) | `<host>.peer.homelab.example` (NetBird) | root | `<host>.homelab.example.pub` | aus dem Inventar erzeugt: jeder verwaltete Host außer gusto |
| `zorlock` | `zorlock.peer.homelab.example` | admin | `zorlock.homelab.example.pub` | kein root auf macOS |
| `aldrin.homelab.example`, `grammi.homelab.example`, `zummi.homelab.example` | öffentliche Adresse | admin | wie oben | Ausweichweg, wenn das Mesh nicht geht – direkte root-Anmeldung ist auf öffentlichen Adressen gesperrt (`modules/ssh.nix`); Sprunghost des root-Notzugangs zur eigenen Mesh-Adresse des Hosts |
| `zorlock-lan` | 198.51.100.86 (en0, Ethernet) | admin | `zorlock.homelab.example.pub` | FileVault-Entsperren nach einem Neustart, aus dem Heimnetz; Adresse aus dem Inventory |
| `zorlock-wlan` | 198.51.100.112 (en1, WLAN `homelab`) | admin | `zorlock.homelab.example.pub` | dasselbe über WLAN |
| `gruffi` | 198.51.100.1 | root | `gruffi.homelab.example.pub` | Heimrouter (Flint 4, OpenWrt, OpenSSH) |
| `arkkvm`, `arkkvm01` | `arkkvm01` (DHCP-Name) | root | `arkkvm.pub` | |
| `hackspace-router` | jump.hackspace.example | admin | `hackspace.example.pub` | Jumphost; Weiterleitungen 8006 → Proxmox, 8080/8081 → Home Assistant |
| `vogon`, `amnesia`, `unifi` | `<name>.internal.hackspace.example` über `hackspace-router` | root | `<name>.internal.hackspace.example.pub` | |
| `git.hackspace.example` | | git | `git.hackspace.example.pub` | |
| `edi` | | admin | – | `HostKeyAlgorithms +ssh-rsa` |
| `switch-*`, `172.31.64.*`, `172.31.65.*` | | bernd (Switches) | – | alte Switches: *ergänzt* SHA-1-KEX, `ssh-rsa`, CBC-Ciphers |
| `github.com` | | git | `github.com.pub` | ControlMaster, 60 s |
| `github-443` | ssh.github.com:443 | git | `github.com.pub` | für Netze, die Port 22 sperren |
| `agent-read` | `grammi.peer.homelab.example` | agent-read | `agent-read.pub` | Metriken, Alarme und Logs für das Agent-Gate (`hosts/grammi/agent-read.nix`) |
| `github-agent-gate` | github.com | git | `github-agent-gate.pub` | `fetch` des Agent-Gates: Deploy-Key, nur lesend, nur admin/nixlab (`terraform/github`); Block in `hosts/gusto/agent-gate.nix` |
| `agent-test` | `tummi.peer.homelab.example` | agent-test | `agent-test.pub` | Tests des Agent-Gates auf tummi: VM-Tests (`ssh-ng://agent-test`), Container, VMs (`hosts/tummi/agent-test.nix`) |

Die öffentlichen Namen tragen `HostKeyAlias <host>.peer.homelab.example`, werden also alle gegen den einen Hostkey aus dem Inventar geprüft. Ein neuer verwalteter Host erscheint nach `just mac-switch` von selbst – nur seine öffentliche Schlüsseldatei muss nach `hosts/gusto/ssh/`.

### Agent-Gate

Ein KI-Coding-Agent arbeitet an einem Checkout auf dem Arbeits-Mac und hat weder Nix noch Zugang zum Lab. Für Evaluation, Builds, `nix fmt` und lesende Fragen an die Hosts nutzt er gusto über einen SSH-Schlüssel, dessen Zeile in `authorized_keys` `restrict,command="…/agent-gate" <Schlüssel>` lautet: Was der Client auch verlangt, `agent-gate` führt einen Befehl aus einer festen Liste aus oder lehnt ab. Das Gate selbst – Dispatcher, Wortprüfung, eingebaute Befehle, Grenzen, Protokoll – ist das Modul `agent-gate` des Inputs [nixos-agent-gate](https://github.com/tioan/nixos-agent-gate/blob/v0.1.0/README.md) und steht in dessen README; `hosts/gusto/agent-gate.nix` enthält den Schlüssel, `from=`, die Fetch-Einstellungen und die Lab-Befehle.

- **Schlüssel**: ein Secure-Enclave-Schlüssel auf dem Arbeits-Mac (`sc_auth create-ctk-identity -k p-256-ne -t none`, Typ `sk-ecdsa-sha2-nistp256@openssh.com`), nicht exportierbar, aber von jedem Prozess dieses Benutzers ohne Touch ID oder Apple Watch nutzbar. `-t bio` funktioniert nicht: Die Signaturen, die Apples Provider dafür erzeugt, bestehen die Prüfung nicht (getestet am 2026-11-24 auf macOS 27.2, mit sshd und `ssh-keygen -Y verify`). Öffentlicher Teil: `hosts/gusto/agent-gate.pub`.
- **Befehle**: die eingebauten (`selftest`, `sync <name>`, `fetch <name> <branch> [repo]`, `clean <name>`, `cleanall`; was sie prüfen und ablehnen, steht in der README des Moduls) und die des Labs in `hosts/gusto/agent-gate.nix`. Der Absender von `sync` auf einem Mac: `git ls-files -z | COPYFILE_DISABLE=1 tar -czf - --no-mac-metadata --no-xattrs --null -T - | ssh gusto-agent sync <name>`, sonst legt macOS `._*`-Dateien dazu, die das Gate verwirft. `fetch` gibt es, weil die eigene Sicherheitsschicht des Agenten einen Upload ablehnt (admin/nixlab#617): Ohne `repo` holt gusto aus admin/nixlab mit einem lesenden Deploy-Key (`github-agent-gate`), mit `repo` aus einem öffentlichen Repository auf der Liste des Gates (`nixos-agent-gate`, `nixos-testbed`), per HTTPS. Die Lab-Befehle: `check <name>` (`nix flake check`, aarch64-darwin), `xcheck <name> <check> […]` (die genannten `checks.x86_64-linux` des Baums, mindestens einer, gebaut auf tummi als nicht vertrauenswürdiger Benutzer `agent-test` – für jeden Baum), `fmt <name>` (der Formatter der Konfiguration, die gusto fährt, nicht der des Baums; gibt den Diff aus), `testbed <name> <app> [combo …]` (die Kombinationen des Teststands aus `legacyPackages.x86_64-linux.testbed.<app>` des Baums, alle oder die genannten, auf tummi als `agent-test` gebaut wie bei `xcheck`; [Teststand](#eine-app-gegen-oidc-provider-proxies-und-datenbanken-testen)), `vmtest <name> [check …]` (die VM-Tests des Baums, alle aus `lib.vmTests` oder die genannten, auf ursalia gebaut; das Justfile des Baums läuft nicht; `vmtest <name> tummi [check …]` baut stattdessen auf tummi), `ctest <name> <host> <container> [port [segment …]]` (das in `hosts/<host>/container-images.json` des Baums gepinnte Image, per Digest, als Smoke-Test auf tummi: Zustand, HTTP-Status von `/<segment>/…`, neueste Logzeilen), `vm start <name> <id> <host>`, `vm stop <id>`, `vm list`, `vm <id> version|failed|active <unit>|container <name>|journal <unit>|http <port> [segment …]|console` (eine Wegwerf-VM eines NixOS-Hosts auf tummi, siehe unten), `tummi status|clean`, `host <host> version|failed|active <unit>|container <name>` (lesende Fragen an die NixOS-Hosts; `container gw-remote` fragt `container@gw-remote.service` ab), `query` und `query_range <Zeitraum> <Schritt>` (stdin: ein PromQL-/MetricsQL-Ausdruck für VictoriaMetrics, Zeitraum und Schritt wie `30m`, `6h`, `7d`), `alerts` (aktuelle Alarme von vmalert), `journal <host> <unit>` (die neuesten 200 Zeilen der letzten 7 Tage aus VictoriaLogs, nur für Units auf der Allowlist in `hosts/grammi/agent-read.nix`). Jedes Argument ist ein einfaches Wort.
- **Protokoll**: `~/.local/state/agent-gate/gate.log`, eine Zeile pro Aufruf; die Bäume und Fetch-Mirrors liegen in `~/.cache/agent-gate`.
- **Grenze**: Wer den Schlüssel nutzen kann, kann gusto einen beliebigen Baum bauen lassen, aber kein Programm des Baums läuft als admin (admin/nixlab#1720): Nix wertet ihn nur in einem `sandbox-exec`-Käfig aus, der den Nix-Store, das System und `~/.cache/agent-gate` lesen darf, mit leerer Umgebung, eigenem HOME und ohne Agent-Socket, und Builds auf tummi und ursalia bekommen nur die entstandenen `.drv`-Dateien. Was bleibt: Derivationen bauen auf gusto die Nix-Build-Benutzer mit `sandbox = false` (macOS-Standard), also mit gustos Netz; die Auswertung darf Flake-Inputs von jeder URL holen, die gusto erreicht; auf ursalia baut `root`, ein vertrauenswürdiger Client. Der Schutz des Schlüssels bleibt eine Grenze - er lässt sich nicht kopieren, aber nichts fragt, bevor er signiert.
- **`from=`** (admin/nixlab#1229): die reservierte IPv4-Adresse des Arbeits-Macs und der ULA-`/64` seines Netzes, beide aus dem Inventar (`hosts.work-mac`). Keine einzelne IPv6-Adresse: macOS sendet von temporären Adressen, und der delegierte Präfix wechselt. Der Agent verbindet sich mit `gusto-agent.homelab.example`; gruffi beantwortet den Namen mit gustos IPv4- und ULA-Adresse (`fd12:3456:789a:c1::10`, `ipv6UlaOnHost`, auf `en0` gesetzt vom launchd-Daemon `agent-gate-ula`, solange gusto zu Hause ist), also sendet der Arbeits-Mac über IPv6 von einer ULA-Adresse; `gusto.local` landete auf Link-Local, und das weist `from=` ab. Ein Arbeits-Mac, der standardmäßig einen anderen Resolver fragt (den DNS des Arbeitgebers, kein NetBird), löst den Namen nicht auf; gruffi fragt er nur für `lan`. Sein Eintrag für `gusto-agent` in `~/.ssh/config` hat dann `HostName gusto.lan`; sein `HostKeyAlias` bleibt, so wird weiter der schon festgehaltene Hostschlüssel geprüft (getestet 2026-12-14). Ohne Vorgabe nimmt ssh zuerst den A-Eintrag (RFC 6724 stellt IPv4 vor eine ULA) und fällt nicht auf IPv6 zurück, wenn der Schlüssel abgewiesen wird: Der Arbeits-Mac muss seine reservierte Adresse haben, bevor `from=` greift. Solange beide Macs in home-private sind, ist das eine zusätzliche Hürde, keine Grenze: Ein Gerät im selben Segment kann eine Absenderadresse fälschen. Ein Umzug des Arbeits-Macs in ein eigenes Segment ist eine Änderung im Inventar.
- **Host-Fragen** nutzen über `~/.ssh/config` den 1Password-Agenten; 1Password kann auf gusto um eine Freigabe bitten.
- **Tests auf tummi** (`vmtest … tummi`, `ctest`, `vm`, `tummi`) gehen weiter an den Benutzer `agent-test` dort (`ssh agent-test`, Schlüssel `agent-test (tummi)` aus 1Password, öffentlicher Teil `hosts/gusto/ssh/agent-test.pub`; Schlüsselzeile `restrict,from="<Mesh-Bereiche>",command="…/agent-test"`). agent-test (das Modul `agent-test` des Inputs `nixos-agent-gate`, Lab-Werte in `hosts/tummi/agent-test.nix`) prüft jedes Wort erneut und protokolliert jede Anfrage (`journalctl -t agent-test` auf tummi). VM-Tests bauen im nix-daemon von tummi als *nicht vertrauenswürdiger* Client. Container und VMs laufen rootless als dieser Benutzer; sein Verkehr erreicht nur das Internet (keine privaten oder CGNAT-Bereiche, kein Mesh, kein LAN, keine eigene Adresse von tummi, kein IPv6), `/data` ist ihm per ACL verschlossen. Grenzen: 8 von 16 Threads und 24 GB für alles des Benutzers und für den nix-daemon, ein 100-GB-Scratch-Image für Home, Podman-Speicher und VM-Disks, ein Container-Test zur Zeit (und keiner, solange ein VM-Test baut), höchstens zwei VMs, jede stoppt nach 2 h. Die VMs (`lib.agentVms.<host>`: das Modul `agent-vm` des Inputs und `modules/agent-vm-lab.nix`) sind die Konfiguration des Hosts ohne Secrets: ein neuer Host-Schlüssel, also entschlüsselt sops-nix nichts und Units, die ein Secret brauchen, scheitern – erwartet; kein Secure Boot, LUKS, Watchdog, NetBird und kein nächtlicher Pull. `tummi clean` stoppt alle VMs und leert den Scratch. Dieselben Regeln gelten für die Build-Benutzer des nix-daemon (Gruppe nixbld): Ein Fixed-Output-Build läuft im Netz von tummi, sein Hash wird erst danach geprüft. Bleibt zu beachten: Container und VMs gehen mit der Adresse der Heimleitung raus – ein Test gegen die öffentlichen vhosts des Labs kann die Heimleitung in CrowdSec sperren lassen (ausgenommen sind nur die Rausch-Szenarien); DNS über resolved löst auch interne Namen auf.
- **Metriken, Alarme, Logs** gehen weiter an den Benutzer `agent-read` auf grammi (`ssh agent-read`, Schlüssel `agent-read (grammi)` aus 1Password, öffentlicher Teil `hosts/gusto/ssh/agent-read.pub`). Seine Schlüsselzeile lautet `restrict,from="<Mesh-Bereiche>",command="…/agent-read"`; agent-read (das Modul `agent-read` des Inputs `nixos-agent-gate`, Lab-Werte in `hosts/grammi/agent-read.nix`) prüft jedes Wort erneut, schickt Anfragen nur an die lesenden Pfade (`/api/v1/query`, `/api/v1/query_range`, `/api/v1/alerts`, `/select/logsql/query`, nie an die Admin-Endpunkte von VictoriaMetrics auf demselben Port) und protokolliert jede Anfrage samt Ausdruck im Journal von grammi (`journalctl -t agent-read`). Journal-Units: Allowlist, keine Denylist – eine Unit kommt erst dazu, wenn geprüft ist, dass ihr Log keine Secrets enthält; Container, nginx/Traefik, NetBird, Pocket ID, paperless und restic bleiben draußen.

### git

`~/.config/git/config`: Name `admin`, Adresse `mail@personal.example`; unterhalb von `~/Projects/homelab/` (`includeIf gitdir:`) `admin@homelab.example`. `init.defaultBranch = main`, `pull.rebase = true`, Alias `lg = log --oneline`. GitHub per SSH mit dem Schlüssel `github.com SSH (admin)` aus 1Password; `gh` für die API.

### NetBird

Die offizielle App aus NetBirds Tap (Cask `netbird-ui`, Formula `netbird` für den Daemon), festgeschrieben als Input `netbirdio-tap`. Anmeldung per SSO (Pocket ID) in der App, Peer-Name `gusto`, Gruppe `admin-workstations` (Hackspace-Geräte, Doku-Site). Rosenpass ist auf der Workstation **aus** (seit 2026-10-21) und im ganzen Mesh dauerhaft aus (seit 2026-10-24; upstream abgekündigt). Die Version folgt dem Tap, nicht `nixpkgs-netbird`; `just mac-upgrade` zeigt beide an. Details und der Vergleich mit zorlock: [macOS-Hosts](#netbird-auf-den-beiden-macs).

### MCP-Server der Claude-App

Die Desktop-App und Claude Code starten ihre lokalen MCP-Server als stdio-Prozesse über `mcp-run <server>` (`hosts/gusto/mcp.nix`, eingerichtet am 2026-10-23). Bei jedem Start entschlüsselt `mcp-run` nur den Abschnitt dieses Servers aus `hosts/gusto/mcp.yaml` (`moneymoney` hat keinen und startet ohne sops). Die Datei ist mit sops für die Schlüssel `workstation-pq` und `admin-pq` verschlüsselt; dabei liefert der YubiKey (ein Antippen) oder `op` (Touch ID) den Schlüssel. Danach startet `mcp-run` den Server. In keiner Konfigdatei von Claude steht ein Zugangsdatum.

| Server | Was | Start | Zugangsdaten in `mcp.yaml` | Desktop | Claude Code |
| --- | --- | --- | --- | --- | --- |
| `homeassistant` | [ha-mcp](https://github.com/homeassistant-ai/ha-mcp) als App (Add-on) auf dem Raspberry Pi, Port 9583 | `mcp-proxy` (nixpkgs), Brücke von stdio auf Streamable HTTP | `homeassistant.url`: die geheime URL der App, Host `homeassistant.peer.homelab.example` | ja | ja |
| `arkkvm` | [arkkvm-mcp](https://github.com/admin/arkkvm-mcp) | `arkkvm-mcp`, gebaut aus seiner `uv.lock` (`pkgs/uv-mcp.nix`, Quelle in `flake.lock` gepinnt), Host `arkkvm01`, Tastaturlayout `de` | `arkkvm.password` | ja | ja |
| `moneymoney` | [moneymoney-mcp](https://github.com/pipamann/moneymoney-mcp) von Leon Heuser, nur lesend, per AppleScript an die laufende, entsperrte App | `moneymoney-mcp`, gebaut aus dem Tag [v0.4.0](https://github.com/pipamann/moneymoney-mcp/tree/3266505c450ff92ceaa79df3d59965f8ea28f22f) (`pkgs/moneymoney-mcp.nix`) | keine | ja | nein |

- **ha-mcp statt der eingebauten Integration „Model Context Protocol Server“:** Die eingebaute Integration sieht nur, was für Assist freigegeben ist, und keine Geräte-Registry. ha-mcp kann Automationen, Dashboards, Registries, Verlauf und mehr, mit Schreibrechten. Das ist bewusst so: Claude fragt vor jedem Werkzeugaufruf, und ha-mcp legt vor Änderungen ein Backup an. Die App spricht über den Supervisor mit HA, es braucht also kein Long-lived Token. Ihre geheime URL steht beim Start im Log der App.
- **Erreichbar über das Mesh:** Zu Hause und unterwegs gilt dieselbe URL. Die NetBird-Policy `home-assistant-mcp` (`terraform/netbird/home-assistant.tf`) erlaubt `admin-workstations` → HA, nur TCP 9583. Außerhalb von LAN und Mesh nützt die URL allein nichts.
- **MoneyMoney nicht in Claude Code:** Umsatztexte sind fremder Text (den Verwendungszweck bestimmt, wer überweist), also ein Weg für Prompt Injection, und Claude Code hat auf gusto eine Shell und sops.
- **Konfig:** Jeder Switch trägt die Server per `jq` in `mcpServers` von `~/Library/Application Support/Claude/claude_desktop_config.json` bzw. `~/.claude.json` ein, nach Namen. Von Hand ergänzte Server bleiben erhalten; einen hier entfernten Server musst du dort von Hand löschen. Die Apps lesen die Datei beim Start, nach einem Switch also neu starten.
- **Zugangsdaten ändern:** `cd ~/Projects/homelab/nixlab && sops hosts/gusto/mcp.yaml`. Die Änderung gilt ab dem nächsten Serverstart, ohne Switch, denn `mcp-run` liest die Datei im Arbeitsklon. Die HA-URL lässt sich direkt aus der Zwischenablage übernehmen, dabei wird der Host durch den Mesh-Namen ersetzt:
  `cd ~/Projects/homelab/nixlab && sops set hosts/gusto/mcp.yaml '["homeassistant"]["url"]' "\"$(pbpaste | sed -E 's#^http://[^/]+#http://homeassistant.peer.homelab.example:9583#')\""`
- **arkkvm aus seiner `uv.lock` gebaut, nicht per `uv run` aus einem Checkout** (seit 2026-11-15, admin/nixlab#313): Der Code liegt schreibgeschützt im Store, jede Abhängigkeit ist genau das Wheel aus dem Lock, geprüft gegen dessen Hash. Das Passwort erreicht den Server als `ARKKVM_PASSWORD_FILE`, das auf eine Pipe zeigt (Process Substitution): einmal beim Start gelesen, nicht in der Prozessumgebung, die andere Prozesse desselben Nutzers lesen können, und nie auf der Platte. Aktualisieren: im Repo des Servers pushen (mit `uv.lock`), dann `nix flake update arkkvm-mcp-src`, `just mac-switch`, App neu starten.
- **Feedbin entfernt** (2026-12-07, admin/nixlab#1005): Feedbin ist durch Karakeep + Readeck ersetzt; der Server `feedbin` (admin/FeedbinMCP, archiviert) ist weg.
- **MoneyMoney aus dem Tag gebaut, nicht `npx -y moneymoney-mcp`:** Das `npx` von Upstream holt bei jedem Start die neueste Version samt Abhängigkeits-Bereichen von npm. Für einen Server, der die Bankkonten liest, ist der Bau aus `package-lock.json` fest und lädt beim Start nichts. Ein Update heißt: Version und Hashes anheben (siehe Paketdatei). Bewusst nur lesend: Ohne `--enable-transfers` gibt es das Tool `create_bank_transfer` nicht. Beim ersten Zugriff fragt macOS unter Automation, ob Claude MoneyMoney steuern darf (System Settings → Privacy & Security → Automation). Fehler `DATABASE_LOCKED`: MoneyMoney entsperren.

### Proxmark5 und Phos5GUI

gusto trägt die Proxmark5-Werkzeuge aus zwei eigenen Flakes: `proxmark3-pm5` (Client und Firmware) und `pm5-ble-bridge` aus admin/nix-proxmark5 sowie `phos5gui` (die Desktop-GUI, Start mit `phosphor`) aus admin/nix-phos5gui. Der drahtlose Zugriff auf die PM5 BWM wurde in admin/nixlab#1216 gebaut. Die Pins stehen in den [Flake-Inputs](#inputs-und-ihre-pins).

#### Drahtlos verbinden

Ports werden nicht gescannt. Sie kommen in `PHOSPHOR_TCP_PORTS` oder in die Datei `$XDG_CONFIG_HOME/phos5gui/tcp-ports` (sonst `~/.config/phos5gui/tcp-ports`); die GUI bietet nur an, was die Erkennung dort und per USB findet.

| Verbindung | Port-Eintrag | Hinweise |
| --- | --- | --- |
| USB | erkannt | Der einzige Weg zum Flashen von Firmware, Bootrom und FPGA. Über `tcp:` und `ble:` lehnt die GUI es ab. |
| WLAN | `tcp:Proxmark5.local:18888` | 18888 ist die Vorgabe von `pm5 bwm wifi on --port`; nimm den Port, den du an der BWM gesetzt hast. Der mDNS-Name funktioniert: Die GUI löst ihn einmal pro App-Start auf und gibt dem Client die Adresse, sodass nicht jeder Befehl auf eine neue Namensauflösung wartet (admin/nix-phos5gui#35). Die Timeouts sind dreimal so lang. |
| Bluetooth LE | `ble:Proxmark5` | Der Standardname der BWM oder die Peripheral-UUID aus `proxmark3 --list`. Der native `proxmark3`-Client öffnet den Port selbst, ohne `pm5-ble-bridge`. Nur ein Client zugleich, darum läuft alles über BLE nacheinander. |

#### WLAN einrichten

Der Knopf „WI-FI SETUP" im BWM-Panel führt `pm5 bwm wifi on|status|off` über die aktive Verbindung aus und bietet an, auf die gefundene Adresse `tcp:<ip>:<port>` zu wechseln. Der Wechsel gilt, bis die GUI beendet wird; trag die Adresse in `tcp-ports` ein, um sie zu behalten.

- **Keine WLAN-Einrichtung über BLE ohne Pairing.** Ohne Pairing ist die BLE-Verbindung nicht verschlüsselt, das Passwort ginge im Klartext raus. Über `ble:` fragt die GUI die BWM (`pm5 bwm ble status`); steht Pairing auf aus oder ist es unbekannt, lehnt sie `pm5 bwm wifi on` ab, ohne Ausnahme. Status und WLAN beenden gehen weiter. Richte das WLAN per USB oder `tcp:` ein, oder schalte zuerst Pairing ein.
- Das WLAN-Passwort wird nicht gespeichert: Die GUI führt den Befehl als eigenen Einmal-Client mit `--incognito` aus, es landet also weder in der History noch im Log des Clients.

#### Per BLE koppeln

Der Knopf „BLE PAIRING" im BWM-Panel (admin/nix-phos5gui#25) zeigt BLE an/aus, den Pairing-Zustand, ob die PIN noch die Werks-PIN `123456` ist, und die Zahl der gekoppelten Geräte. Er schaltet Pairing mit einer PIN ein (`pm5 bwm ble pairing --on -k <pin>`), ändert die PIN, schaltet Pairing aus und vergisst alle Kopplungen (`pm5 bwm ble forget --all`).

- Die PIN hat genau 6 Ziffern und darf nicht `123456` sein.
- Über USB und `tcp:` ist alles erlaubt. Über `ble:` mit Pairing darfst du die PIN ändern; Pairing ausschalten und Kopplungen vergessen brauchen eine Bestätigung. Über `ble:` ohne Pairing sind PIN setzen und Pairing einschalten abgelehnt.
- **Erste Verbindung:** macOS zeigt die PIN-Abfrage beim ersten `ble:`-Connect. Die Probe wartet dafür bis zu 45 s (admin/nix-phos5gui#33); gib dort die PIN der BWM ein, statt abzubrechen.
- macOS fragt beim ersten `ble:`-Zugriff nach Bluetooth. Erlaube es für die App, die die GUI gestartet hat; falls du abgelehnt hast, schalte es unter System Settings → Privacy & Security → Bluetooth wieder ein. Dafür trägt das App-Bundle `NSBluetoothAlwaysUsageDescription`.

#### Kommandozeile und Karten-Blinken

- `--port <port>` (wiederholbar) auf der Kommandozeile wird vor allem anderen probiert (admin/nix-phos5gui#29), z. B. `open -n "…/Phosphor 2.2 GUI.app" --args --port /dev/cu.usbmodem1101`.
- **Karten-Blinken (zum Einschalten):** Die LED der PM5 blinkt dreimal grün, wenn ein Scan eine Karte findet (admin/nix-phos5gui#14, #36). Standardmäßig aus; schreib `on` in `$XDG_CONFIG_HOME/phos5gui/card-blink` (sonst `~/.config/phos5gui/card-blink`), um es einzuschalten. Es läuft über USB, `tcp:` und `ble:`.

#### Pins und Stand

- gusto pinnt `proxmark5` v0.2.2 (Client und Firmware) und `phos5gui` v0.1.10. Der Client hat natives `ble:` auf macOS und den Befehlsbaum `pm5 bwm` seit v0.2.0 (proxmark3 `df01f8a`).
- Der Code ist in admin/nix-phos5gui gemergt: [#3](https://github.com/admin/nix-phos5gui/pull/3) (`tcp:`-Transport), [#5](https://github.com/admin/nix-phos5gui/pull/5) (`ble:` über den Client), [#6](https://github.com/admin/nix-phos5gui/pull/6) (WLAN-Einrichtung), [#7](https://github.com/admin/nix-phos5gui/pull/7) (README), [#25](https://github.com/admin/nix-phos5gui/pull/25) (BLE-Pairing) und die Folgearbeiten [#14](https://github.com/admin/nix-phos5gui/pull/14) (Karten-Blinken), [#29](https://github.com/admin/nix-phos5gui/pull/29) bis [#36](https://github.com/admin/nix-phos5gui/pull/36) sowie [#39](https://github.com/admin/nix-phos5gui/pull/39) (Scan führt `hf 14a info` einmal aus, eine Capabilities-Probe pro Verbindung).
- Auf gusto per Hardware getestet: der native `ble:`-Transport am 2026-12-12; BLE mit Pairing, WLAN über `tcp:Proxmark5.local:18888` und der Folgestapel am 2026-12-13; der Fix für #37 über WLAN am 2026-12-14. Die WLAN-Einstellung übersteht einen Neustart der BWM (2026-12-14: PM5 aus und wieder an, nur Akku ohne USB; die App verband sich von selbst über `tcp:Proxmark5.local:18888`, ein Scan klappte).
- **Offen:** `client_ng` lehnt NG-Nutzdaten über 512 Bytes noch nicht ab: Der Client schneidet den Hex-String bei 1024 Zeichen ab, ein längerer Frame bekommt keine Antwort. Stattdessen soll ein klarer Fehler kommen. Die Panel-Abfragen bleiben unter der Grenze. Verfolgt in [admin/nix-phos5gui#40](https://github.com/admin/nix-phos5gui/issues/40).

### Sicherung

- **Arq 7** sichert die ganze Platte in das Garage-Bucket auf aldrin, mit einem eigenen Backup-Plan für gusto (der Plan des vorigen MacBooks bleibt nur zum Wiederherstellen). Verschlüsselungspasswort und Garage-Zugangsdaten liegen in 1Password.
- **Time Machine** zusätzlich.
- Zum Neuaufbau braucht gusto keine Sicherung: System und Dotfiles sind dieses Repo, die Schlüssel liegen in 1Password. Die Sicherung ist für Daten.

### Im Alltag

| Aufgabe | Wie |
| --- | --- |
| Apps und CLI-Werkzeuge hinzufügen oder entfernen | `apps [suche]` (in jedem Ordner; im Repo auch `just apps`) – eine Runde: suchen, auswählen, Suche ändern, wieder auswählen …, dann ein Switch und ein Commit ([Anleitung](#software-auf-den-macs)); ein Werkzeug mit Konfiguration: `programs.<tool>` in `hosts/gusto/home.nix` |
| Installieren / deinstallieren wie brew | `apps install <name>…` / `apps uninstall <name>…` (auch `remove`, `rm`, `apps-rm`): Switch und Commit ohne Runde; Casks gehen samt Daten (`zap`) |
| Sehen, was deklariert ist | `apps-list` |
| Apps aktualisieren (Homebrew) | `just mac-upgrade` – aktualisiert nur die Tap-Inputs, Switch, `brew upgrade`, Zusammenfassung; danach `flake.lock` committen |
| System aktualisieren (Nix) | `git pull` (ursalia bewegt `nixpkgs-darwin`, `nix-darwin` und `home-manager` jede Nacht, sobald beide Macs auf zorlock bauen) → `just mac-switch` → auch `just mac-switch zorlock` (gleiche Inputs) |
| NixOS-Host deployen | `just ship <host> "<Nachricht>"` oder `just deploy <host>` – übers Mesh als root |
| Secrets bearbeiten | `just secrets <host>` (Touch ID für `op`) |
| Doku | `just docs-serve` (Vorschau), `just docs` (PDFs + öffentliches Repo) |
| Neuer Klon oder Worktree | einmal `direnv allow` darin |

Alle `mac-*`-Rezepte nehmen den Host als optionalen Parameter (Standard `gusto`; `zorlock` läuft per SSH nach einem `git pull` dort). Neue Dateien muss git kennen (`git add`), bevor ein Switch sie sieht.

### Fehlersuche

| Symptom | Prüfen |
| --- | --- |
| `ssh-add -L`: „The agent has no identities“ / „Could not open a connection“ | 1Password läuft und ist entsperrt, Settings → Developer → *Use the SSH agent*; `ls -l ~/.1password/agent.sock`; `echo $SSH_AUTH_SOCK` |
| ssh bietet den falschen Schlüssel an / „Too many authentication failures“ | `ssh -G <host> \| grep -E 'identityfile\|identityagent'` – YubiKey gesteckt: `identityagent none` und zuerst die Schlüsseldatei; sonst genau eine `.pub` aus `~/.ssh/pub/` |
| YubiKey steckt, aber 1Password fragt trotzdem | `which ssh` muss `/run/current-system/sw/bin/ssh` sein; `~/.ssh/yubikey/id_ed25519_sk_rk_<name>` muss existieren (`ssh-keygen -K`) |
| YubiKey steckt, Anmeldung hängt oder scheitert | antippen, solange er blinkt; einmalig über 1Password: `ssh -o IdentityAgent=~/.1password/agent.sock <host>` |
| Hostkey passt nicht bei einem Lab-Host | Host neu installiert oder Schlüssel getauscht: Inventar aktualisiert? Dann `just mac-switch` (die Hostkeys gehören zum System) |
| `sops`, `tofu` nicht gefunden | nicht im Repo-Ordner, oder `direnv allow` fehlt |
| sops: „failed to get the data key“ | YubiKey gesteckt: rechtzeitig angetippt? `age-plugin-yubikey --list` muss den PIV-Schlüssel in Slot 2 ausgeben (er verschlüsselt `workstation-pq.age`, ist aber kein sops-Empfänger). Ohne YubiKey: `op read "op://<vault>/<item>/password" \| age-keygen -y` muss das `age1pq1…` von `&workstation-pq` in `.sops.yaml` ausgeben |
| `brew` installiert nichts / Tap fehlt | Taps kommen nur aus `flake.lock` (`mutableTaps = false`); `brew tap` und `brew update` sind nicht der Weg – Input anlegen, `just mac-switch` |
| Eine Einstellung greift nicht | einmal ab- und anmelden (Eingabequellen, manche Dock-/Finder-Schlüssel) |
| `.before-hm`-Dateien im Home | Reste vom ersten Switch; vergleichen und löschen |
| Ein MCP-Server verbindet nicht | im Terminal `mcp-run <server>` starten: hängt es an Touch ID oder sops, fehlt ein Wert in `mcp.yaml`, fehlt der Checkout? Die Desktop-App protokolliert nach `~/Library/Logs/Claude/mcp-server-<name>.log` |
| `homeassistant` hängt | Port in der URL muss 9583 sein, die Policy verwirft jeden anderen still (Timeout nach 30 s): `sops decrypt --extract '["homeassistant"]["url"]' hosts/gusto/mcp.yaml \| cut -d/ -f3` zeigt nur Host und Port; `nc -z homeassistant.peer.homelab.example 9583`; zeigt `netbird status -d` HA als „Connected“, aber ohne WireGuard-Handshake, steht Rosenpass in der NetBird-App auf HA auf an (strikt) – dort ausschalten (Rosenpass ist im ganzen Mesh dauerhaft aus) |
| SketchyBar zeigt „Accessibility?“ statt der Menüs | SketchyBar braucht Accessibility (System Settings > Privacy & Security > Accessibility); macOS fragt beim ersten Klick auf den Apfel. Die Erlaubnis hängt am Programm, nach einem SketchyBar-Update fragt macOS erneut |
| SketchyBar zeigt keine CPU-Kurve oder Raten | `pgrep -lx cpu_load network_load`; das Netzwerk-Item startet `network_load` neu, wenn die Schnittstelle der Default-Route wechselt, `sketchybar --reload` startet beide neu |
| SketchyBar zeigt keine Workspaces oder folgt nicht | `ls ~/Library/Application\ Support/HyprMac/state.json` (fehlt: HyprMac beendet oder Tiling pausiert); `launchctl print gui/$(id -u)/org.nix-community.home.sketchybar`; `~/Library/Logs/sketchybar/`; `sketchybar --trigger hyprmac_change` |
| NetBird getrennt | Menüleisten-App → Connect; `netbird status -d`; Daemon: `sudo launchctl print system/netbird` |

Weiter mit: [gruffi – der Heimrouter](#gruffi--der-heimrouter).

## gruffi – der Heimrouter

gruffi ist der Router des Heimnetzes: ein GL.iNet Flint 4 (GL-BE14000), seit dem 2026-11-02 mit OpenWrt main statt der GL-Firmware. Er terminiert die PPPoE-Leitung, routet und filtert zwischen den fünf Heimnetzen, verteilt DHCP und Router Advertisements und ist der Switch für die Server. Diese Seite ist die Referenz dafür – was auf ihm läuft, woher das Image kommt, welcher Port wofür ist, was gemessen wurde und was bekannt kaputt ist. Den Plan der Netze (Zonen, Firewall-Matrix, WLANs, Funkplan) beschreibt `docs/plan-heimnetze.md`; die Einrichtung von Grund auf steht in der privaten Anleitung *gruffi aufsetzen*.

### Überblick

| | |
| --- | --- |
| Hardware | GL.iNet Flint 4 (GL-BE14000): MT7988A (4 × Cortex-A73), 2 GiB RAM, 64 GB eMMC; WLAN-Modul MT7996/MT7990 an PCIe (Wi-Fi 7, 2,4/5/6 GHz) |
| System | OpenWrt main, gebaut aus dem PR [openwrt/openwrt#26215](https://github.com/openwrt/openwrt/pull/26215) (GL-BE14000-Unterstützung, John Crispin) plus dem netdev-name-Fix von Nilanka de Silva ([JiaY-shi/openwrt@89988effb0](https://github.com/JiaY-shi/openwrt/commit/89988effb028fce82ab943db5fd11b5a65a118a8)) und einem Kernel mit `IPV6_ROUTER_PREF`/`IPV6_ROUTE_INFO` (Thread, `docs/thread-probe.md`) |
| Bootloader | GLs eigenes U-Boot (Variante „stock U-Boot“ des PR); seine Web-Recovery ist der Rückweg |
| Konfiguration | alles beim ersten Boot aus `/etc/uci-defaults/90-gruffi`, erzeugt aus `inventory.json` über `openwrt/gruffi/uci.nix`; keine Konfiguration von Hand |
| Gebaut | auf ursalia im Container `openwrt-gruffi` (`openwrt/gruffi/build.sh`), geprüft mit `openwrt/gruffi/dryrun.sh` |
| Eingespielt | `sysupgrade -n` mit dem sysupgrade-Image (frisch, ohne alte Konfiguration) |
| Live über dem Image | Pakete aus dem Build-Baum des Images gebaut und per `apk add` getauscht; das nächste `sysupgrade -n` entfernt sie, das nächste Image bringt sie aus `config.seed` oder main mit. `dnsmasq-full` seit 2026-11-17; `libmbedtls21` 3.6.8 statt 3.6.7 aus dem Image seit 2026-11-18 (Upstream 2d7bcf13 cherry-gepickt, CVE-Fixes, nixlab#425), uhttpd und wpad damit neu gestartet; seit 2026-12-04 `acme-common`, `acme-acmesh`, `acme-acmesh-dnsapi`, `wget-ssl`, `openssl-util`, `libopenssl-conf`, `socat`, `libpcre2` und `ucode-mod-io` für das Zertifikat und uapi ([uapi und Zertifikat](#uapi-und-zertifikat)); `wget` ist seitdem GNU wget; seit 2026-12-06 `curl`, `libcurl4` (gegen OpenSSL gebaut, nicht das Standard-mbedTLS) und `libnghttp2-14`, damit acme.sh mit `X25519MLKEM768` zu dns01proxy spricht (nixlab#857) |
| Zugang | OpenSSH, nur mit gustos Schlüssel (`hosts/gusto/ssh/gruffi.homelab.example.pub`), aus dem mgmt-Netz, von gusto im privaten Netz und über das Mesh |
| WLAN | seit dem 2026-11-07 von gruffi selbst, 2,4 und 5 GHz, ohne 6 GHz. ap-og (EAP660 HD, Stock) an lan8 ist Cold Standby: Injektor abgezogen, zum Umschalten einstecken |
| Display | ab dem nächsten Image [glinet-panel-ui](https://github.com/blogic/glinet-panel-ui) von John Crispin (LVGL, ucode; Feed [blogic/feed-blogic](https://github.com/blogic/feed-blogic)), gebaut aus unseren Forks mit Modi public und private, Rotation und PIN-Sperre, bis das upstream ist. Das laufende Image zeichnet noch nichts. Ohne PIN sichtbar: Traffic, System und der QR-Code des Gastnetzes; Seiten und PIN stehen in `glinet_panel` (`uci.nix`, PIN aus sops). Der Stock-U-Boot ist kein Hindernis: Ohne Übergabe vom Bootloader initialisiert `panel-mipi-dbi` das Panel selbst. Es fehlt nur die Boot-Anzeige aus BL2/U-Boot |

### Dateien

| Datei | Inhalt |
| --- | --- |
| `openwrt/gruffi/uci.nix` | Alles, was beim ersten Boot gesetzt wird: Portrollen, Bridge und VLANs, Netze, DHCP mit allen Reservierungen, DNS, Firewall-Zonen und -Regeln, PPPoE, SQM, WLANs, Thread-sysctl, avahi; dazu die Erwartungen für den Probelauf (`dryrun`). Leitet Adressen, Pools, Präfixe und Reservierungen aus dem Inventory ab |
| `openwrt/gruffi/gen-files.sh` | Erzeugt `files/` fürs Image aus `uci.nix` und setzt die Geheimnisse ein (WLAN-Schlüssel, Root-Passwort-Hash aus `secrets.yaml`, sops, Workstation-Schlüssel aus 1Password) |
| `openwrt/gruffi/secrets.yaml` | sops: WLAN-Schlüssel, Root-Passwort und sein Hash, die ACME-Kontoschlüssel ([uapi und Zertifikat](#uapi-und-zertifikat)) |
| `openwrt/gruffi/config.seed` | Die Paketauswahl und Optionen des Builds |
| `openwrt/gruffi/inner.sh` | Läuft im Build-Container: PR-Head holen, Fix cherry-picken, Kernel-Optionen setzen, unsere Feeds (blogic, fancontrol) vor den anderen installieren und abbrechen, wenn ein anderer Feed eines ihrer Pakete verdeckt (der packages-Feed hat seit dem 2026-11-14 das unveränderte Panel, #425), bauen, `BUILDINFO` schreiben |
| `openwrt/gruffi/kernel-patches/` | Unsere Kernel-Patches, `inner.sh` kopiert sie nach `target/linux/generic/pending-<Kernel>/`. `967-56`: der YT922x-Switch meldet seine maximale MTU (9190 statt 1500 auf `lan2`-`lan5` und `sfp`), bis openwrt/openwrt#27103 gelöst ist (#777). RFC 4638 bringt hier trotzdem nichts: der BNG der Telekom bestätigt Max-Payload 1500, verlangt im LCP aber MRU 1492 |
| `openwrt/gruffi/build.sh`, `Containerfile` | Startet den Build auf ursalia (Debian-Container, inkrementell, Zustand in `/var/lib/openwrt-build/gruffi`) |
| `openwrt/gruffi/node-exporter.init`, `node-exporter-modem.uc`, `node-exporter-dhcp-leases.uc` | Eigener Dienst für den Node-Exporter, der Modem-Collector und der Lease-Collector (siehe [Metriken](#metriken-1)) |
| `openwrt/gruffi/ddns-home.sh`, `ddns-home-request.uc`, `ddns-home.hotplug`, `node-exporter-ddns-home.uc` | Der dyndns-Name des Heimanschlusses, sein Anfrageschritt, sein Hotplug-Auslöser und sein Collector (siehe [Metriken](#metriken-1)) |
| `openwrt/gruffi/uapi.json` | Die auf gruffi installierte uapi-Release (Version, URL, sha256; siehe [uapi und Zertifikat](#uapi-und-zertifikat)) |
| `openwrt/gruffi/dryrun.sh`, `dryrun-guest.sh` | Probelauf mit echten Clients in einer VM auf ursalia (siehe [Änderungen](#änderungen)) |

### Ports und Switches

Drei Wege führen in den SoC: der eingebaute 1G-Switch (MT7988, gmac0), der 2,5G-Switch YT9224 mit dem Vierfach-PHY YT8824 und dem SFP+-Käfig (gmac1, fester 10G-USXGMII-Link, eigener DSA-Baum) und der 10G-Kupferport (RTL8261D, gmac2). Die Namen folgen der Gehäusebeschriftung.

| Port | Switch | Rolle (`uci.nix`) |
| --- | --- | --- |
| `wan` (WAN/LAN1, 10GBASE-T) | RTL8261D | mgmt ungetaggt – das Admin-Kabel |
| `lan2` | YT9224/YT8824 | Gehäuse: WAN/LAN2, an der Link-Buchse des Modems. Uplink: PPPoE auf VLAN 7 (`lan2.7`); ungetaggt das Webinterface des Glasfasermodems 2 (gruffi `203.0.113.202`, Modem `203.0.113.201`, Zone `modem`, nur aus mgmt) |
| `lan3` | YT9224/YT8824 | server ungetaggt (ursalia) |
| `lan4` | YT9224/YT8824 | server ungetaggt (zorlock, nach dem Umzug auf den Mac mini M6) |
| `lan5` | YT9224/YT8824 | Trunk: privat ungetaggt, die übrigen getaggt (Flint 2) |
| `lan6` | MT7988 | server ungetaggt (SLZB-MR3U); mit dem PoE-Switch (#121) Trunk: mgmt ungetaggt, die übrigen getaggt, dahinter SLZB-MR3U, Home Assistant, Hue Bridge |
| `lan7` | MT7988 | server ungetaggt (Home Assistant); mit dem PoE-Switch (#121) frei, nicht in der Bridge |
| `lan8` | MT7988 | Trunk: privat ungetaggt, mgmt/IoT/Gast getaggt (Omada EAP660 HD auf Stock als Cold Standby, #96). Er bleibt auf Stock Omada (2026-11-13). `sw-og-flur` `lan7` steht für ihn bereit |
| `lan9` | MT7988 | IoT ungetaggt (Hue Bridge); mit dem PoE-Switch (#121) frei, nicht in der Bridge |
| `sfp` (SFP+) | YT9224 | Trunk: alle getaggt |
| WDS | – | Versteckte SSID `homelab-wds` (5 GHz, Multi-AP): pro 4addr-Station ein `phy0.1-apN.staN` in `br-lan`, 191 ungetaggt, 193–195 getaggt (`openwrt/wds.nix`; ap-dachboden, br-multy1). Die VXLAN-Bridges und das Backhaul-Netz 196 gibt es seit dem 2026-11-13 nicht mehr (#284, #285) |

Alle LAN-Ports hängen in einer Bridge `br-lan` mit VLAN-Filter; jedes Netz ist ein VLAN darauf (`br-lan.<VLAN>`), die VLAN-IDs und Präfixe kommen aus dem Inventory. STP ist an, gruffi ist Root-Bridge (Priorität 4096, Forward Delay 4 s): ein neu gesteckter Port leitet erst nach etwa 8 s weiter.

### Netze und Dienste

- **DHCP und RA** in allen fünf Netzen (dnsmasq, odhcpd); `dhcpv4=server` muss gesetzt sein – dnsmasq auf main lässt DHCPv4 sonst aus. Die Reservierungen sind alle Inventory-Interfaces mit `ipv4.mode = "reserved"`.
- **DNS:** Jedes Netz bekommt per DHCP und RA gruffi selbst (die Gateway-Adresse und seine ULA im Netz). Außer in mgmt geht die Anfrage über die Instanz `agh` an AdGuard Home auf ursalia; antwortet es nicht (etwa während eines Neustarts), löst gruffi ungefiltert auf. gruffis `main` beantwortet `.lan` und die LAN-Namen der Dienste, AdGuard leitet sie an ihn weiter. Die Firewall lässt AdGuards Adressen weiter zu (DoT, DoH, ältere Leases).
- **Zwei dnsmasq-Instanzen** (nixlab#105, Option 4a′, `dnsGroups` in `uci.nix`):
  - `main` (die Sektion des Boards, umbenannt): DHCP für alle Netze, DNS für mgmt und gruffi selbst, die LAN-Namen. Upstreams: zuerst Freifunk München (`resolvers.nix`), die Resolver der PPPoE-Leitung nur, wenn ffmuc nicht antwortet (`strict-order`: `server=`-Einträge vor der resolv-Datei). `strip-subnet`, damit kein ECS-Feld gruffi verlässt.
  - `agh`: nur DNS, auf den Bridges aller Netze außer mgmt an Port 5300. Leitet an AdGuard Home weiter, mit der Client-Adresse als ECS (`add-subnet=32,128`, `strip-subnet`), von gruffis Server-Adresse aus (`server=<AdGuard>@<gruffi>`, die Adresse in AdGuards `trusted_proxies`), damit AdGuard pro Gerät loggt und filtert. Antwortet AdGuard nicht, fällt sie auf `main` unter `127.0.0.1#53` zurück; während eines Ausfalls kostet jede Anfrage den Client eine Wiederholung. Sie füllt die Allowlist-nftsets der DNS-Gruppen (`allow_<gruppe>_v4/_v6`, ungenutzte Einträge laufen nach einer Stunde ab). Mit `add-subnet` antwortet dnsmasq nichts aus dem Cache. AdGuards Ratelimit zählt dabei das Gerät aus dem ECS-Feld, nicht gruffi ([Details](#clients-hinter-gruffi-client-erkennung-per-ecs), nixlab#479).
  - Jede DHCP-, Domain- und CNAME-Sektion trägt `instance main`: OpenWrt gibt eine Sektion ohne an jede Instanz, und `agh` darf kein DHCP machen.
  - fw4 leitet Port 53 an `agh` weiter, wenn gruffis oder AdGuards Adresse gefragt wird (`d_agh_<zone>_*`), im Servernetz ausgenommen ursalia: AdGuard fragt gruffi nach den LAN-Namen, das muss `main` beantworten. Dort wird eine Anfrage an AdGuards Adresse geswitcht, nicht geroutet, und geht direkt hin. DNS eines Geräts einer Gruppe kommt zusätzlich nach MAC bei `agh` an (`d_dns_<gruppe>`), egal welchen Resolver es fragt. `max-cache-ttl=300` in beiden Instanzen, unter dem Timeout der Sets.
  - Gruppen: Die Zugehörigkeit ist das Inventar-Feld `dnsGroup` pro Host, die Allowlist-Domains pro Gruppe stehen in `openwrt/dns-groups.nix`; `uci.nix` verweigert eine Gruppe ohne Geräte und ein Gerät mit unbekannter Gruppe. dnsmasq trägt Set-Elemente ohne eigenen Timeout ein, und der Kernel behält den ersten Ablauf eines Elements; eine Regel am Anfang von fw4s forward-Kette (`90-dns-groups.nft`, `update @set`) setzt den Ablauf mit jedem weitergeleiteten Paket zu einer Adresse im Set neu, nur ungenutzte Adressen laufen also ab (Entscheidung 9a). Set-Timeout 1 h (Entscheidung 4a). dnsmasqs Commit `1a51218` (Sven Ulland, 2026-12-05, in keinem Release nach 2.93) trägt atomar neu ein und setzt den Ablauf mit jeder Upstream-Antwort zurück; kommt er in OpenWrt an, kann die Refresh-Regel weg. Lücke bis dahin und danach: Ein Gerät, das eine Antwort selbst länger als eine Stunde cacht und in der Zeit nichts an die Adresse schickt, findet sie nicht mehr.
  - Modus pro Gruppe (`observe` oder `block`). Observe: Eine gezählte ACCEPT-Regel pro Familie (`<gruppe> outside allowlist`) zählt, was die Gruppe im Internet außerhalb ihrer Allowlist erreicht. Block (seit 2026-12-10): Dieselbe Regel weist ab (`<gruppe> outside allowlist v4/v6 rejected`), DNS-over-TLS zu AdGuard wird in `90-dns-groups.nft` abgewiesen (`dot <gruppe> -> adguard rejected`), vor der Zonenregel, die 853 erlaubt, damit die Geräte auf Port 53 zurückfallen. In beiden Modi geht NTP der Gruppe per DNAT an gruffi (`d_ntp_<gruppe>`, `ntp <gruppe> -> gruffi`; im Modus observe seit Entscheidung 13a, damit Zeitabfragen nicht als Verkehr außerhalb der Allowlist zählen). Alles per MAC im gemeinsamen iot-Netz, bis es die isolierten Zonen gibt; eine gefälschte MAC verlässt die Gruppe. Alle Mitglieder teilen sich die Sets ihrer Gruppe.
  - Gruppe seit 2026-12-10, `block`, Allowlist aus AdGuards Query-Log vom 2026-11-29 bis 2026-12-10 (Entscheidung 10a): `ha-local` (die drei AWTRIX NG, ESPHome Bad/Gäste-WC, beide HA Voice, Elgato, beide Shelly-Strips, Shelly Flood; `firmware.esphome.io`, `updates.shelly.cloud`). Die AWTRIX NG brauchen keine Domain: Ihre Web-Oberfläche lädt ein Update im Browser und schiebt es auf die Uhr, Updates gehen also aus einem Browser in einem anderen Netz (alle drei am 2026-12-10 auf v1.3.0). Ihre eigene Gruppe `awtrix` mit GitHub (Entscheidung 7c) ist am selben Tag entfallen. Live-Test 2026-12-10 von einem Client-Namespace im VLAN 194 (veth, `kmod-veth`): Allowlist-Ziel erreichbar, andere Ziele und das GitHub der anderen Gruppe abgewiesen, DNS an 8.8.8.8 von `agh` beantwortet, NTP an eine öffentliche Adresse von gruffi beantwortet, DoT zu AdGuard abgewiesen, ein Set-Eintrag bei 20 s nach einer Verbindung wieder auf 1 h. Panels „DNS groups through AdGuard“ in „Homelab / gruffi DHCP“ (`gruffi_fw4_set_elements`, `gruffi_fw4_rule_packets_total`). „Group per device“ zeigt jedes Gerät mit Gruppe, Modus, MAC und aktuellem Lease (`gruffi_dns_group_member{group,mode,device,mac}`, aus der uci-Liste `fw4_rules.member`, die `uci.nix` aus dem Inventar schreibt); „Devices per group“ zählt sie.
  - Hersteller-Gruppen seit 2026-12-10 (Entscheidungen 11a–16a), eine je Hersteller, eine Herstellerdomain deckt ihre Subdomains ab, anfangs alle im Modus `observe`: `awair` (3× Awair Element, `awair.is`), `hue` (`meethue.com`), `nuki` (`nuki.io`), `oepl` (`api.open-meteo.com`; seit der Prüfung dieser Umstellung auch `github.com` und `release-assets.githubusercontent.com`, wo der Access Point seine Updates holt), `tibber` (`iot.tibber.com` und sein AWS-IoT-Host), `reolink` (2×, `reolink.com`), `techo` (Techo 8 desk panel, `github.com`, `release-assets.githubusercontent.com`, `feeds.meteoalarm.org`) und für Entscheidung 5 `xiaomi` (2 Futterautomaten, 2 Trinkbrunnen, `io.mi.com`), `dreame` (`dreame.tech` und ein Aliyun-MQTT-Host), `dreo` (`dreo-cloud.com`).
  - `awair`, `oepl` und `tibber` stehen nach der Auswertung vom 2026-12-14 auf `block` (nixlab#105, dort Entscheidung 1a): In den vier Tagen seit 2026-12-10 hatte keine der drei in den letzten 24 h eine neue Verbindung außerhalb ihrer Allowlist (awair 527 und tibber 4, alle in einzelnen Schüben am 2026-12-11; oepl 9 Verbindungen am 2026-12-14, eine Update-Prüfung bei GitHub und ein HTTP-Download von Cloudflare um 19:46-19:50 CET, darum kam GitHub auf ihre Allowlist). `reolink` bleibt `observe` (Entscheidung 2a): Der Fernzugriff der App läuft über UDP-Relays, die keine Allowlist abdeckt. Die übrigen Gruppen bleiben `observe`, bis sie ausgewertet sind; `xiaomi`, `dreame` und `dreo` warten auf Entscheidung 5.
  - `dnsmasq-full` (nftset) statt `dnsmasq` seit 2026-11-17 (`config.seed`).
- **IPv6 pro Host** (nixlab#221, bisher Server- und IoT-Netz, `v6Zones` in `uci.nix`; im IoT-Netz hat nur nanokvm-go eine ID, und Regeln von einem Host wie ursalia zu einem Ziel mit ID prüfen die Quelle per MAC): Jeder Host behält eine Interface-ID in der ULA und im /64 des delegierten Präfixes (`ipv6Iid` im Inventar). EUI-64, wo der Host sie selbst bildet, `::<letztes IPv4-Oktett>` per DHCPv6 (`hostid`, M-Flag in der Zone), wo nicht (macOS). Ein dnsmasq-`dynamic-host` pro Host liefert A und AAAA aus den aktuellen Präfixen der Bridge, die Einträge folgen also einem neuen Telekom-Präfix von selbst (`extraconftext`, dafür gibt es noch keine uci-Option); die LAN-Namen der Dienste sind CNAMEs auf ihren Host. Die Regeln pro Host prüfen nur die ID (`dest_ip '::<id>/-64'`), eine Regel für ULA und globale Adresse. Home Assistant wurde mit `ha network update end0 --ipv6-method auto --ipv6-addr-gen-mode eui64` auf EUI-64 umgestellt (ohne `--ipv6-method` lehnt der Supervisor ab: „method 'manual' requires at least an address“).
- **Firewall** (fw4): Zonen = Netze; die Weiterleitungen und Einzelregeln stehen in `uci.nix` und folgen der Matrix in `docs/plan-heimnetze.md`. mgmt darf ins WAN (Entscheidung 5a vom Flash-Tag).
- **PPPoE** auf `lan2.7`, IPv6 per DHCPv6-PD (/56); SQM (cake) auf `pppoe-wan`. Ein Ersatz über den RUTX50, nur IPv4, ist geplant und nicht eingerichtet: [Backup-Uplink](#backup-uplink).
- **Offload:** Flow-Offloading nur in Software. Hardware-Offloading (PPE) ist seit dem 2026-11-07 aus, wie in der GL-Firmware: Flows in der PPE liefen an cake auf `pppoe-wan` und an den Netdev-Zählern (node-exporter, Panel) vorbei, und 300/150 Mbit/s braucht sie nicht. `bridger` (Gerätepaket des GL-BE14000, legt Bridge-Flows zwischen den beiden Switches und dem WLAN in die PPE) ist aus demselben Grund seit dem 2026-11-07 live gestoppt und deaktiviert. `config.seed` lässt es weg; im Image fehlt es erst ab dem nächsten Build, `inner.sh` bricht ab, falls es doch ausgewählt bleibt. Die CPU bridget 2,8 Gbit/s in Software, die Clients haben höchstens 2,5G.
- **LLDP** (nixlab#756): lldpd auf den Bridge-Ports lan3–lan9 und sfp, damit `lldpcli show neighbors` den Host, Switch oder AP hinter jedem Port zeigt; gruffi meldet nur seine Management-Adresse (`lldp_mgmt_ip`, sonst nimmt lldpd womöglich die PPPoE- oder eine globale IPv6-Adresse). Nicht auf `lan2` (Glasfasermodem) und nicht auf dem Port `wan` (Admin-Kabel): Das init-Skript des Pakets löst `wan` als PPPoE-Interface auf `lan2.7` auf, nicht als Port. NixOS-Hosts senden Name und Port über networkd (`EmitLLDP`), aber keine Management-Adresse. Die Konfiguration erreicht den Dienst ein paar Sekunden nach einem Neustart; `lldpcli show configuration` direkt danach zeigt noch `(none)`. Die GS1900-Switches und die OpenWrt-APs haben lldpd ebenfalls auf ihren Ports (`openwrt/gs1900-8hp/switch.nix`, `openwrt/ap/ap.nix`).
- **Spotify Connect für die Sonos** (nixlab#1240): Die Spotify-Apps sprechen nur Connect-Geräte im eigenen Subnetz an; die per avahi reflektierten Einträge der Sonos im Netz `iot` probieren sie nie (Mitschnitt vom 2026-12-12). gruffi meldet deshalb jede Sonos selbst als `_spotify-connect._tcp` an (`/etc/avahi/services/spotify-connect-<Host>.service`), mit `198.51.100.101` und einem eigenen Port ab 14001 in der Reihenfolge der Inventar-Namen. `haproxy` (`/etc/haproxy.cfg`) reicht die Zeroconf-Anfragen (`getInfo`, `addUser`) an Port 1400 der Sonos weiter und setzt dabei `Host: Sonos-<MAC>.local`, denn andere Host-Namen beantworten die Sonos mit 400. Die Wiedergabe läuft danach zwischen Lautsprecher und Spotify. `_spotify-connect._tcp` steht deshalb nicht mehr in den Reflektor-Filtern. Abgeleitet aus allen Inventar-Hosts mit `vendor = "Sonos"` (`spotifyConnect` in `uci.nix`); Regel `r_private_spzc`. Getestet am 2026-12-12 auf dem iPhone, mit und ohne NetBird. avahi meldet die Einträge auch in `server` und `iot`, dort lauscht haproxy nicht. Ein SSDP-Relay (udp-broadcast-relay-redux) half nicht: Die Sonos antworten auf keine Suche aus fremdem Netz.

### Metriken

`prometheus-node-exporter-ucode` lauscht auf `198.51.100.1:9100`, nur ursalia kommt per Firewall-Regel `r_node_exporter` dorthin, `r_node_exporter_mgmt` sperrt `mgmt` aus, dessen Zone sonst Eingehendes annimmt. Im Mesh begrenzen die NetBird-Policies den Zugriff (`terraform/netbird/gruffi.tf`), denn NetBird nimmt `wt0` schon vor den Firewall-Zonen an; `r_node_exporter_mesh` wirkt nicht, solange NetBird läuft; vmagent auf ursalia fragt ihn als Job `gruffi` ab (Dashboard „Homelab / Fiber modem“). Seit 2026-11-07, nixlab#178.

- **Eigener Dienst:** `/etc/init.d/node-exporter`, angepasst aus dem [Startskript des Pakets von Andre Heider](https://github.com/openwrt/packages/blob/d4a4de8309c2462d29a48597c711116360a0e8fa/utils/prometheus-node-exporter-ucode/files/init). Der Dienst des Pakets bleibt deaktiviert, so überschreibt ein `apk upgrade` nichts.
- **Enger Jail:** eigener Benutzer `node-exporter` (UID 9100) statt root, kein `ubus`, von `/etc/config` nur die eigene Datei. `/etc/config/wireless` ist für alle lesbar und enthält die WLAN-Schlüssel, und `network.wireless status` liefert sie ebenfalls.
- **Weg nach außen:** `/usr/share/nftables.d/chain-pre/output/90-node-exporter.nft` erlaubt diesem Benutzer neue Verbindungen nur zu `203.0.113.201:80`, alles andere wird abgewiesen und gezählt.
- **Modem-Collector:** `modem.uc` liest `/ONT/client/data/Status.json` (ohne Login, braucht browserähnliche Header, Timeout 3 s) und übernimmt nur Felder aus einer festen Liste. Die Seriennummer steht ebenfalls in der Antwort und wird nie gelesen. `link_status` entfällt: Firmware .001 zeigte bei 2500 Mbit/s 0, seit .013 zeigt es 2500. Die Reihen tragen `host="glasfasermodem-2"`, der Job braucht deshalb `honor_labels`.
- **Stationen:** `wifi_ap.uc` liest APs und Stationen per nl80211, ohne `ubus` (der `wifi.uc` des Feeds fragt `network.wireless status` ab, dessen Antwort die WLAN-Schlüssel enthält). Dazu `gruffi_pci_devices`: 4 mit laufendem Modul. Die Reihen pro Station tragen die MAC der Clients und zeigen, wer wann zu Hause ist, deshalb hat das Dashboard „Homelab / gruffi Wi-Fi“ keinen Freigabe-Link. Vorlage: [`wifi.uc` in openwrt/packages](https://github.com/openwrt/packages/blob/85ba4cff22728b21527e4bf1e29411e7c68a4a3c/utils/prometheus-node-exporter-ucode/files/extra/wifi.uc).
- **Radios:** `wifi_ap.uc` liest außerdem den Survey jedes belegten Kanals (Noise, aktive, belegte, Empfangs- und Sendezeit), Breite und Sendeleistung pro AP, pro Station die letzte Senderate (Modus, MCS, Spatial Streams, Breite), ihre Airtime und den erwarteten Durchsatz, und aus dem Scan-Cache die fremden Netze pro Primärkanal, nur ihre Anzahl und das stärkste Signal. Einen Scan löst es nie aus. Die Sendezähler des Treibers liegen im debugfs, das nur root lesen darf: `/usr/sbin/mt76-stats` (cron, jede Minute) kopiert `tx_stats` und `xmit-queues` unverändert nach `/var/run/mt76-stats/`, das Jail bindet das Verzeichnis nur lesend ein, und `mt76.uc` wertet es aus (Versuche, Erfolge, fehlende Block-Acks, Beamforming, Multi-User, A-MPDU- und A-MSDU-Größen, DMA-Queues). Die eigene `Tx PER`-Zeile des Treibers stimmt nicht (93 % bei 7 % Fehlschlägen), deshalb rechnet das Dashboard sie selbst. `cronloglevel=9`: crond hat jeden Lauf als `cron.err` geloggt. Dashboard „Homelab / gruffi Wi-Fi radio“, nachgebaut nach [mt7996app von Rudy Andram](https://github.com/rmandrad/mt7996app/tree/542392262043e4f165d70c6894603cf1ecf04b16): eine Kachel pro Radio (Kanal, Noise, Belegung und Nachbarn gehören zum Radio, nicht zu einer SSID), darunter seine Stationen je SSID; kein Freigabe-Link, es trägt MACs. Alarme `GruffiWifiChannelBusy` (ein Kanal 30 Minuten über 70 % belegt) und `GruffiMt76StatsStale`. Kernel-Meldungen (DFS, Firmware) kommen nicht in VictoriaLogs an, das Ereignis-Panel zeigt deshalb nur hostapd. nixlab#491; Metriken pro Link für MLO in nixlab#490.
- **Leases:** `dhcp_leases.uc` liest `/tmp/dhcp.leases`, die einzige Datei aus `/tmp` im Jail, und braucht weder `ubus` noch root. dnsmasq schreibt die Datei an Ort und Stelle neu, die Einbindung bleibt also gültig. Netze und Pools kommen aus der uci-Sektion `collector dhcp_leases`, abgeleitet aus dem Inventar. Hostnamen der Clients gelten als nicht vertrauenswürdig: nur Buchstaben, Ziffern, `.`, `_` und `-`, höchstens 63 Zeichen. Die Serien tragen MAC und Hostname, das Dashboard „Homelab / gruffi DHCP“ ist also nicht zum öffentlichen Teilen. Alarm `DhcpPoolFilling` über 80 % für 30 Minuten. nixlab#115.
- **Zertifikat und ACME-Konten** (nixlab#829): `/usr/sbin/acme-stats` (root, cron alle 5 Minuten) schreibt das Ablaufdatum der Zertifikatsdatei und die Konto-URIs nach `/var/run/acme-stats`, `acme.uc` exportiert sie (`gruffi_acme_cert_not_after_timestamp_seconds`, `gruffi_acme_account_info`). Alarme: `GruffiCertExpiring` (unter 14 Tagen oder kein Zertifikat), `GruffiAcmeAccountUnknown` (ein Konto, das CAA nicht pinnt), `GruffiAcmeStatsNotRunning`. Gelesen wird die Datei, nicht was uhttpd ausliefert.
- **Uplinks** (nixlab#1445, geplant, nicht eingerichtet: nur mit dem Failover, [Backup-Uplink](#backup-uplink)): `/usr/sbin/mwan3-stats` (root, cron jede Minute) schreibt den Tracking-Zustand von mwan3 pro Uplink und Ziel und den aktiven Uplink nach `/var/run/mwan3-stats`, `mwan3.uc` exportiert sie (`gruffi_uplink_active`, `gruffi_uplink_online`, `gruffi_uplink_up`, `gruffi_uplink_status_info`, `gruffi_uplink_track_up`, `gruffi_uplink_last_resort`; Labels `interface` und `role` primary/backup). Alarme: `GruffiOnBackupUplink` (Verkehr 5 Minuten über den RUTX50), `GruffiUplinkTrackingFails` (15 Minuten kein Uplink laut Tracking online, die Haupttabelle routet), `GruffiUplinkStatsNotRunning`.
- **dyndns:** `/usr/sbin/ddns-home` hält den dyndns-Namen des Heimanschlusses (`uplinks.home.dyndnsName`) auf der PPPoE-IPv4 und gruffis eigener globaler Adresse im Netz `server`, für CrowdSecs Ausnahme des Heimanschlusses auf den öffentlichen Hosts ([WAF](#heimanschluss), nixlab#444). Es läuft über `/etc/hotplug.d/iface/95-ddns-home`, wenn `wan` oder `wan6` hochkommt, und per Cron alle 15 Minuten, und schickt nur dann eine Anfrage mit beiden Adressfamilien, wenn sich etwas geändert hat – gemessen an seinem Zustand und an der Antwort von `ns1.desec.io`. Einstellungen in `/etc/config/ddns_home`, der Token (darf nur A und AAAA des Namens schreiben) in `/etc/ddns-home.token`, 0600. Die Anfrage geht über `/usr/libexec/ddns-home-request` (ucode mit dem Modul `uclient`, Pakete `ucode-mod-uclient` und `ucode-mod-uloop`), das die Token-Datei selbst liest; der Token steht also in keiner Kommandozeile (nixlab#451). Ein gruffi, das davor geflasht wurde, bekommt die zwei Dateien bis zum nächsten Image von Hand: zuerst `apk add --simulate ucode-mod-uclient ucode-mod-uloop` (es darf nur diese beiden Module nennen, kein Upgrade von `ucode`, `libucode` oder `libuclient`), dann `apk add`, danach `openwrt/gruffi/ddns-home-request.uc` nach `/usr/libexec/ddns-home-request` und `openwrt/gruffi/ddns-home.sh` nach `/usr/sbin/ddns-home` kopieren (beide `chmod 755`, zuerst der Helfer). Nach einer Rotation bringt `just gruffi-ddns-token` den neuen Token auf. `ddns_home.uc` exportiert `gruffi_ddns_in_sync`, `gruffi_ddns_last_error` und Zeitstempel aus `/var/run/ddns-home/state`, nie die Adressen. Alarme `GruffiDyndnsOutOfSync`, `GruffiDyndnsNotRunning`.
- **Flows:** Je Bridge `br-lan.191`-`195` exportiert ein `softflowd` IPFIX an ursalia, vor dem NAT. goflow2 läuft dort als Kindprozess von Vector (`hosts/ursalia/flows.nix`), der das Gerät per MAC aus dem Inventar und AS und Land aus DB-IP Lite ergänzt und alles an VictoriaLogs auf grammi schickt, 30 Tage. Die Bytes stimmen mit Offloading an mit conntrack überein (nixlab#59). softflowd setzt `br-lan` in den Promiscuous-Modus. Ein Flow erscheint, wenn er endet, lange jede Minute. Verbindungen zwischen zwei VLANs zählen einmal. Als intern gilt auch gruffis delegiertes IPv6-Präfix: `ipv6_prefix.uc` meldet das per DHCPv6-PD erhaltene (seine unreachable-Route in `/proc/net/ipv6_route`), Vector liest es alle 5 Minuten aus VictoriaMetrics zurück; die Präfixlänge aus dem Inventar ist der Rückfall. Alarme `GruffiPrefixLengthMismatch` (gelieferte Länge weicht vom Inventar ab) und `GruffiNoDelegatedPrefix`. Verbindungen innerhalb eines VLANs sind größtenteils nicht sichtbar. Multicast und Broadcast werden verworfen. `/etc/hotplug.d/iface/90-softflowd` startet ihn neu, wenn ein Netz hochkommt. Alarm `FlowExportStopped`.
- **Log:** `logd` schickt das Systemlog samt DHCP-Ereignissen per UDP an Vector auf ursalia, der es nur von gruffi annimmt. In VictoriaLogs steht es als `host=gruffi`. Das Dashboard „gruffi DHCP“ zeigt die DHCP-Ereignisse.
- **Firmware des Modems:** .013 seit 2026-11-07, von Hand eingespielt; das Modem war trotz aktiver Auto-Updates noch auf .001. Der wöchentliche Versions-Check vergleicht `modem_info` mit der neuesten Version in [Telekoms Liste](https://www.telekom.de/hilfe/downloads/firmware-aenderungen-glasfaser-modem-2). Ändert Telekom das Format der PDF, meldet er „unknown“.
- **Kein Flash nötig gewesen:** Pakete per `apk add` installiert, Dateien per `scp`. `config.seed` und `gen-files.sh` nehmen alles beim nächsten Build mit; `sysupgrade -n` entfernt live installierte Pakete. Der Probelauf prüft nur, wer den Port des Exporters erreicht, nicht den Exporter selbst.
- **Temperaturen und Lüfter:** `hwmon.uc` liest CPU, die drei mt7996-Sensoren, Drehzahl und PWM aus `sysfs`, unter den Namen des offiziellen node_exporter. Dashboard „gruffi cooling“. Seit dem 2026-11-09 live, nixlab#255.
- **Release und SSH-Server:** `os_release.uc` meldet `node_os_info` aus `/usr/lib/os-release`, mit denselben Labels wie der node_exporter auf den NixOS-Hosts, und `nixlab_sshd_info` mit der Version von `openssh-server` (sonst `dropbear`) aus `/lib/apk/db/installed`. Beide Dateien sind schreibgeschützt ins Jail eingebunden. apk ersetzt die Datenbank bei jeder Installation, deshalb nach einem `apk upgrade` `/etc/init.d/node-exporter restart`. Die APs, Switches und chummi haben denselben Collector in Lua (`openwrt/node-exporter/os_release.lua`). Tabelle „OS / kernel / SSH“ in „Hosts overview“, nixlab#1076.

### Lüfter

[fancontrol von JiaY-shi](https://github.com/JiaY-shi/fancontrol/commit/bdd72939b50a483333a6928f37bddce31259c002) (MIT) regelt den Lüfter stufenlos statt der drei Kernel-Stufen. Es kommt mit dem nächsten Image auf gruffi; bis dahin regelt der Kernel. Die Kurve steht in `fanSettings` in `openwrt/gruffi/uci.nix` (nixlab#255).

- **Kurve:** aus unter 55 °C, dann von PWM 40 (etwa 1430 RPM) linear bis PWM 240 bei 85 °C; aus bei 52 °C. Kein Kick, denn ab PWM 30 läuft der Lüfter aus dem Stillstand an.
- **Sensor:** nur die CPU-Zone. Die WLAN-Sensoren zeigt das Dashboard; bleiben sie deutlich über der CPU, müsste die Kurve auch ihnen folgen, was einen Patch braucht.
- **Obergrenze 240:** auch für Sensorausfall und Beenden, deren Standard 255 ist. Der Device Tree von OpenWrt sagt, dass 255 diesen Lüfter anhält. Gemessen lief er 5 s lang mit 5370 RPM, und [Tomato64](https://github.com/tomato64/tomato64/blob/8b144be1b07c406abada39a4a7d4c75e031f587d/tomato64/board/arm64/be14000/linux-patches/00002-mt7988a-glinet-gl-be14000.dts.patch) misst auf der Stock-Firmware ebenfalls keinen Stillstand. Einen Dauerlauf gab es nicht; 240 kostet rund 5 % Drehzahl.
- **Kernel als Rückfallebene:** `step_wise` bleibt aktiv und schreibt bei jedem Überschreiten eines Trip-Punkts seine Stufe, bis der Daemon sie nach höchstens 2 s korrigiert. Damit das beim Abkühlen nicht stört, setzt `fan-trip` den untersten Trip-Punkt beim Booten von 60 auf `start_temp`. `user_space` wäre ruhiger, aber ohne Daemon kühlte dann niemand nach.
- **Messen:** Ein Schreibzugriff auf `pwm1` verschiebt auch `cur_state` des Cooling Device. Tests dürfen den alten Wert also nicht daraus lesen.
- **Last:** Volle CPU-Last ohne Lüfter erreichte in 4 Minuten nur 54,8 °C, ausgehend von 51 °C. Verkehr und WLAN waren dabei nicht dabei.

### uapi und Zertifikat

nixlab#10, Option 1g: gruffis eigene DNS-Einträge (`config domain`, `config cname`) werden über [uapi](https://github.com/openwrt-iac/uapi) und Terraform (`terraform/gruffi-dns`) verwaltet, LuCI und uapi haben ein Let's-Encrypt-Zertifikat.

- **Namen:** `gruffi.peer.homelab.example` (NetBird, nur Admin-Workstations) und `gruffi.homelab.example` (Heim-LAN, beantwortet von gruffi selbst mit seiner Adresse im Servernetz – der Weg hinein, wenn das Mesh ausfällt). Beide sind der Inventar-Dienst `gruffi-web`.
- **Zertifikat:** acme.sh (`acme-acmesh`, `acme-acmesh-dnsapi`) mit dem Hook `dns_acmeproxy` gegen dns01proxy auf grammi (`https://acme.homelab.example:8446`, NetBird-Policy `gruffi-acme`). acme.sh macht seine HTTP-Aufrufe mit curl, gegen OpenSSL 3.5 gebaut: der TLS-1.3-Handshake mit dem Proxy nutzt das post-quantum-hybride `X25519MLKEM768` (OpenWrts Standard-curl mit mbedTLS könnte das nicht, nixlab#857). gruffi hat nur das Passwort seines Proxy-Kontos `gruffi` (`openwrt/gruffi/secrets.yaml`, `/etc/config/acme` 0600), keinen deSEC-Token; der Proxy darf nur für die beiden Namen antworten. `/etc/hotplug.d/acme/90-uhttpd-cert` stellt uhttpd auf das Zertifikat um, sobald es existiert; das Paket erneuert es, uhttpd lädt dann von selbst neu. acme.sh wartet 300 s zwischen dem Setzen der TXT-Einträge und der Prüfung durch Let's Encrypt (`acmeDnsWait` in `uci.nix`): am 2026-12-04 hatte ns2.desec.org einen neuen Eintrag erst nach bis zu 5 Minuten, und ein Resolver behält das NXDOMAIN einer gescheiterten Prüfung 300 s lang, ein sofortiger zweiter Versuch scheitert also auch. Live seit 2026-12-04, gültig bis 2027-03-04.
- **ACME-Konten** (nixlab#830): acme.sh hat je ein Konto bei Let's Encrypt Produktion und Staging; sein Schlüssel ist das Konto. `just gruffi-acme-account-save` holt beide Schlüssel von gruffi nach `openwrt/gruffi/secrets.yaml`, `gen-files.sh` legt sie ins Image (`/etc/acme/ca/<Server>/directory/account.key`) und bricht ohne sie ab. Ein geflashter gruffi registriert sich mit ihnen und bekommt dieselben Konten. `just gruffi-acme-account-check` prüft das ohne Flash: Es registriert mit dem gesicherten Schlüssel in einem temporären Verzeichnis und vergleicht die Konto-URI mit der benutzten.
- **CAA** (nixlab#829): beide Namen sind auf diese zwei Konten und dns-01 gepinnt (Clients `gruffi`, `gruffi-staging` in `hosts/grammi/dns01proxy.nix`, [Zertifikate](#zertifikate-desec-tokens-und-caa)). Ein anderes Konto wird abgelehnt: erst den Pin ändern, `just dns-gen`, `just dns-push`, dann acme.sh registrieren lassen.
- **uapi:** die Release-APK, festgehalten in `openwrt/gruffi/uapi.json` (Version und sha256), live installiert mit `just gruffi-uapi-install`, noch nicht im Image. Läuft in uhttpd unter `/api/v4`. Ihr Token `terraform` darf nur `dhcp:domains` und `dhcp:cnames` schreiben, nur von gusto aus (LAN- und Mesh-Adressen), und liegt in `terraform/gruffi-dns/secrets.yaml`.
- **Einträge:** `uci.nix` (`dnsRecords`) leitet sie aus dem Inventar ab; `just gruffi-dns-records` schreibt `terraform/gruffi-dns/records.json`, der Flake-Check `gruffi-dns-records` schlägt fehl, solange die Datei hinterherhinkt. Das Image legt dieselben Sektionen weiter beim ersten Start an (Entscheidung 3a), Tofu verwaltet sie unter denselben Sektionsnamen, ein Plan nach einem Flash bleibt also leer.
- **Reihenfolge** auf einem frischen gruffi (Rezepte in `just/tofu.just`, von gusto im Terminal): `just gruffi-acme 1` (Let's-Encrypt-Staging), `just gruffi-acme` (jeweils Einstellungen schreiben und acme.sh im Hintergrund starten, etwa 6 Minuten: `ssh gruffi logread -f -e acme`), `just gruffi-uapi-install`, `just gruffi-uapi-token`, dann `just gruffi-dns-plan` – der muss leer sein.
- **Erneuerung erzwingen** (nach einer Änderung an CAA oder am Konto, am 2026-12-06 für #829 so gemacht): `/etc/init.d/acme renew` erzwingt nichts, acme.sh fragt ARI und überspringt, solange das Zertifikat nicht fällig ist. Erzwingen geht nur direkt: `acme.sh --ecc --renew --force --home /etc/acme -d gruffi.peer.homelab.example` (`/usr/lib/acme/client/acme.sh`) mit den `ACMEPROXY_*`-Zugangsdaten aus `acme.web.credentials` in der Umgebung, im Hintergrund mit `flock /etc/acme/acme-sh.lock`; der Renew-Hook lässt uhttpd das Zertifikat neu laden. acme.sh nimmt gültige Validierungen wieder („already verified“), CAA wird trotzdem bei der Ausstellung geprüft. Ohne Eingriff an der echten Konfiguration lässt sich ein Pin vorab mit einem temporären `--home` und einer Kopie des Kontoschlüssels gegen Staging (`--server letsencrypt_test`) prüfen.
- **Rückweg:** für Tofu gibt ein `removed`-Block mit `destroy = false` pro Ressource die Sektionen frei, ohne sie anzufassen. uapi: `apk del uapi` und den `ucode_prefix`-Eintrag für `/api/v4` aus `uhttpd.main` entfernen. Das Zertifikat: die cert-Sektion in `/etc/config/acme` löschen und `uhttpd.main.cert`/`key` auf `/etc/uhttpd.crt`/`.key` zurückstellen. Nichts davon berührt die DNS-Einträge.

### Backup-Uplink

**Geplant, nicht eingerichtet.** Nichts davon läuft schon auf gruffi, und das Image und die Ersteinrichtung sind, was sie ohne es waren: Das Failover ist ein Schalter in `openwrt/gruffi/uci.nix` (`failover`, standardmäßig aus; `GRUFFI_FAILOVER=true` für `gen-files.sh`, `FAILOVER=1` für `build.sh`, `--failover` für `dryrun.sh`). Die Port-Tabelle, die PPPoE-Zeile und LLDP oben beschreiben gruffi, wie er läuft. Dieser Abschnitt sagt, was der Schalter bewirkt, sobald er an ist.

nixlab#1445, Entscheidung 3a in nixlab#1412: Ist die Telekom-Leitung (PPPoE `wan` auf `lan2.7`) weg oder hinter der Session tot, schickt gruffi IPv4 über den RUTX50 im Uplink-Modus (`cubbi`, `openwrt/rutx50`, nixlab#1444) und kehrt von selbst zur Leitung zurück. Das macht mwan3, die Einstellungen sind `failoverLines` in `openwrt/gruffi/uci.nix`.

- **Port und Adressen:** `wanb` an einem eigenen Kupferport außerhalb der Bridge; der SFP+-Käfig bleibt ein freier Trunk (Entscheidung vom 2026-12-16). Welcher Port, ist noch offen (nixlab#1445): `uci.nix` nimmt `lan8` als Vorschlag, denn die Omada EAP660 HD dort ist Cold Standby mit abgezogenem Injektor. Adressen: das Inventory-Netz `home-uplink-backup` (`203.0.113.0/29`), geteilt mit `openwrt/rutx50/uci.nix`; der RUTX50 hat die erste Adresse (`.1`, das Gateway), gruffi die zweite (`.2`). Metrik 20; `wan` behält netifds Standardmetrik 0. `wanb` ist in der Zone `wan`: Masquerading, MSS-Clamping, jede Weiterleitung nach wan. Der RUTX50 maskiert zu seinem Modem noch einmal (doppeltes NAT).
- **Tracking:** Ping an `1.1.1.1`, `9.9.9.9` und `8.8.8.8` über jeden Uplink; ein Uplink gilt als oben, solange zwei davon antworten. Alle 10 s eine Prüfung, alle 5 s, während der Zustand wechselt; offline nach 5 Fehlschlägen in Folge (etwa 25 s), wieder online nach 5 Erfolgen, kurze Aussetzer bewegen also nichts. mwan3 leert conntrack nur, wenn ein Uplink wirklich down geht (`ifdown`), nicht beim Tracking-Urteil (`disconnected`): Ein Fehlalarm darf die Verbindungen der Clients nicht zurücksetzen, solange die Leitung geht. Nach einem Failover laufen Verbindungen, die über den toten Uplink offen waren, in den Timeout und beginnen über den anderen neu.
- **Policy:** `failover`, `wan` zuerst, `wanb` danach, für alles IPv4 (`default_v4`), gruffis eigenen Verkehr eingeschlossen (DNS zu ffmuc, NTP, acme.sh). `last_resort default`: Ist laut Tracking kein Uplink online, routet die Haupttabelle wie ohne mwan3. Ziele, die nicht mehr auf Ping antworten, können gruffi also nicht abschneiden, solange die Leitung geht.
- **IPv6: best effort, praktisch also keins.** Die globalen Adressen der Clients stammen aus dem Telekom-Präfix (DHCPv6-PD auf `wan6`) und funktionieren über LTE nicht; NPTv6 oder NAT66 gibt es nicht. mwan3 behandelt nur IPv4, `wan6` behält seine eigene Default-Route. Während eines Failovers ist IPv6 ins Internet weg, die Clients weichen auf IPv4 aus (Happy Eyeballs). Die ULAs bleiben in den Heimnetzen geroutet.
- **Nicht über den Backup:** cake (SQM liegt nur auf `pppoe-wan`), der dyndns-Name (behält die Telekom-IPv4, bis die Leitung zurück ist), eingehende Verbindungen aus dem Internet (hat gruffi ohnehin nicht).
- **NetBird:** NetBird markiert seine eigenen Pakete mit `0x1BD00`–`0x1BDFF` und schickt alles, dessen Markierung nicht genau `0x1BD00` ist, in seine Tabelle 7120 (IP-Regeln 105 und 110). mwans Standardmaske `0x3F00` liest diese Markierungen als ihren Blackhole-Wert und schneidet NetBird ab. gruffi nutzt `mmx_mask 0x1C00`: Jede NetBird-Markierung hat alle drei Bits gesetzt, und das ist mwans Wert „default“. Damit ändert mwan3 NetBirds Pakete nicht und leitet sie nicht um, seine eigenen IP-Regeln beginnen bei Priorität 1001, nach NetBirds. NetBirds eigener Verkehr (Signal, Relay, WireGuard) folgte dann der Haupttabelle und bliebe auf der Leitung, solange die PPPoE-Session steht, aber tot ist. Darum führen `/etc/mwan3.user` (mwans Hotplug, bei `ifup`, `ifdown`, `connected` und `disconnected`) und Cron jede Minute `/usr/sbin/mwan3-netbird` aus: Ist `wan` laut Tracking offline und `wanb` online, setzt es die IP-Regel `fwmark 0x1bd00/0x1ff00 lookup <Tabelle von wanb>` mit Priorität 108 (nach NetBirds 105, vor seiner 110) und nimmt sie beim Failback wieder weg. Es arbeitet nach dem Tracking-Zustand, nicht nach dem Ereignis: Eine übrig gebliebene Regel verschwindet beim nächsten Ereignis, bei `ifup` von `wan` und beim Boot (die Regel überlebt keinen Neustart), spätestens nach einer Minute. NetBirds eigene Konfiguration, seine Regel 110, `iifname "wt0" accept` und Tabelle 7120 bleiben, wie sie sind. Der Probelauf prüft das mit Ersatz für NetBirds Regeln, Tabelle und Markierung: Markierung unverändert, Regel 108, solange `wan` offline ist, und die markierten Pakete über den Backup, die Regel nach dem Failback weg, eine übrig gebliebene bei `ifup` entfernt.
- **Unberührt:** Das Netz des Modems an `lan2` (`203.0.113.0/24`) und jedes Heimnetz sind direkt angeschlossen, mwan3 gibt ihnen die Haupttabelle. Die WDS-Strecken liegen in der Bridge (Schicht 2) und sehen mwan3 nie.
- **Pakete** (`config.seed.failover`, nur durch `FAILOVER=1 build.sh` an `config.seed` angehängt; `config.seed` selbst ist unverändert): `mwan3` (2.12 im Paket-Feed, noch nicht nativ nftables; die Version am Baum-Commit von gruffi ist vor dem Live-Einrichten aus dem Feed dieses Baums zu lesen), `iptables-nft`, `ip6tables-nft`, `ipset`, `iptables-mod-conntrack-extra`, `iptables-mod-ipopt`. Als Abhängigkeiten kommen `rpcd-mod-ucode`, `jshn`, `kmod-nft-compat`, `kmod-ipt-conntrack-extra`, `kmod-ipt-ipopt` und `kmod-ipt-ipset` dazu. Die nft-basierten iptables legen mwans Regeln in `table ip mangle` neben fw4s `inet fw4`. Nie `iptables-zz-legacy`: `inner.sh` bricht den Build ab, wenn es ausgewählt ist.
- **Metriken und Alarme:** siehe [Metriken](#metriken-1), „Uplinks“.

**Live einrichten** (Claude Code, mit dem OK des Nutzers; kein Flashen). Jeder Schritt läuft von gusto, `eval_uci` wie in `gen-files.sh`:

0. Vorher: Der Port ist entschieden und der Nutzer hat ihn frei gemacht (das Gerät daran ist umgezogen), der RUTX50 ist eingerichtet (nixlab#1444).
1. Im Build-Baum von gruffi auf ursalia bauen, auf demselben Baum-Commit wie das laufende Image (`BUILDINFO`), mit `FAILOVER=1 nix develop -c openwrt/gruffi/build.sh`. Die Version von `mwan3` im Feed dieses Baums notieren. Nie Pakete aus dem Snapshot-Feed (ABI-Drift). Für `eval_uci` unten gilt `GRUFFI_FAILOVER=true`.
2. Auf gruffi nachsehen, was schon da ist: `apk info -e iptables-nft iptables-zz-legacy ip6tables-nft ipset mwan3 kmod-nft-compat kmod-ipt-conntrack-extra kmod-ipt-ipopt kmod-ipt-ipset`. Ist `iptables-zz-legacy` installiert (sqm-scripts kann es mitziehen), im selben `apk`-Aufruf durch `iptables-nft` ersetzen.
3. Die APKs nach `/tmp/failover/` kopieren und installieren: `apk add --allow-untrusted --no-network /tmp/failover/*.apk`. Später gebaute Kmods können am Paket-Hash des Kernels scheitern, wie bei `kmod-veth`. Lehnt apk sie ab, hier aufhören: Die Frage ist in nixlab#1445 offen.
4. Zuerst den Rückweg scharf machen. `/etc/config/{network,dhcp,firewall,mwan3,prometheus-node-exporter-ucode}` nach `/tmp/failover/` kopieren, den Rollback mit `eval_uci failoverRollback | ssh gruffi 'cat > /tmp/failover/rollback.sh'` schreiben und auf gruffi den Timer starten: `touch /tmp/failover/armed; ( sleep 900; [ -f /tmp/failover/armed ] && sh /tmp/failover/rollback.sh ) </dev/null >/tmp/failover/rollback.log 2>&1 &` (gruffi hat kein `nohup`: Ein damit gestarteter Timer läuft nie). Der Rollback nimmt nur zurück, was Schritt 5 und 6 ändern: mwan3 wird gestoppt und deaktiviert, NetBirds Regel 108 verschwindet, `wanb` samt dhcp- und firewall-Einträgen verschwindet, der Port ist wieder in der Bridge und seinen VLANs. Er **lässt zurück**: die mwan3-Konfiguration (ihre Sektionen in `/etc/config/mwan3`), die Sektion `collector mwan3` des Exporters, die zwei Cron-Zeilen (`mwan3-stats` schreibt weiter, `mwan3-netbird` findet nichts zu tun), `/etc/mwan3.user`, die Skripte, die neue `node-exporter`-Init-Datei und die Pakete. Ohne mwan3 schaden sie nicht; das nächste Image lässt sie weg.
5. Einstellungen: `eval_uci failoverPrepare | ssh gruffi sh`, dann `eval_uci failoverBatch | ssh gruffi 'uci -q batch; uci commit'` (`;`, nicht `&&`: Die `delete`-Zeilen des Batches finden womöglich nichts zu löschen). Dann die neuen Dateien aus `gen-files.sh` (mit `GRUFFI_FAILOVER=true`): `/usr/sbin/mwan3-stats`, `/usr/sbin/mwan3-netbird`, `/etc/mwan3.user`, `/usr/share/ucode/node-exporter/lib/mwan3.uc`, `/etc/init.d/node-exporter`. Dann die Cron-Zeilen: `eval_uci failoverCron | ssh gruffi sh`, und `/etc/init.d/node-exporter restart`.
6. `/etc/init.d/network reload`, dann prüfen, dass `lan2` noch empfängt (Ping an `203.0.113.201`), `fw4 reload`, `/etc/init.d/mwan3 enable`, `/etc/init.d/mwan3 restart`.
7. Prüfen: `mwan3 status` (`wan` online; `wanb` down, solange ausgesteckt), `ip rule show` (105 und 110 wie vorher, mwans ab 1001, keine 108), `netbird status` und ein Ping an einen Mesh-Peer, ein Client in jedem Netz im Internet, `curl -s 198.51.100.1:9100/metrics | grep gruffi_uplink`. Dann `rm /tmp/failover/armed`.
8. Failover-Test mit dem Nutzer (`needs-hands-on`): RUTX50 einstecken (`wanb` online), die Faser oder das Link-Kabel des Modems ziehen, `mwan3 status`, `ip rule show` (108, solange `wan` offline ist) und `GruffiOnBackupUplink` beobachten, wieder einstecken, den Failback beobachten (108 weg). Abschlussprüfung in nixlab#1412.

### Änderungen

Am Gerät wird nichts dauerhaft von Hand geändert – Änderungen gehen in `uci.nix` (oder ins Inventory), dann:

1. `nix develop -c openwrt/gruffi/build.sh` – Build auf ursalia (braucht 1Password für sops).
2. `nix develop -c openwrt/gruffi/dryrun.sh` – führt das `90-gruffi` des letzten Builds in einer OpenWrt-x86-VM auf ursalia aus (QEMU/KVM ohne Netzwerkkarte und ohne Watchdog-Gerät, die Clients als Namespaces in der VM an veth-Ports in gruffis Namen) und prüft pro Netz: DHCPv4-Lease (Pool, Router, DNS), die erste Reservierung, das RA (ULA-Präfix, DNS) mit `rdisc6`, IPv6 pro Host (M-Flag, hostids, AAAA aus der ULA und aus einem nach dem Start von dnsmasq hinzugefügten Ersatz für das delegierte Präfix, CNAMEs, fw4-Regeln nach Interface-ID), dazu `fw4 check`, die Zahl der DHCP-Bereiche, den Modem-Zugriff pro Zone, dass nur ursalia den Port des Node Exporters erreicht, und DNS (Einstellungen von `agh` und `main`, kein DHCP in `agh`, die Sets der DNS-Gruppen, die Weiterleitung nach MAC, pro Netz die Weiterleitungen an `agh` samt Ausnahme für ursalia und eine Antwort über den Rückfall auf `main`). Mit `--checkout --failover` (das Failover ist standardmäßig aus, ein Lauf ohne `--failover` überspringt es; es braucht einen eigenen Lauf, einmal) kommt zuletzt der Failover (nixlab#1445): Alle Prüfungen davor laufen mit laufendem mwan3 und ausgestecktem Backup-Port. Dann wird wan ein statischer Ersatz auf `lan2.7` und der RUTX50 ein Namespace am Port des Backups, beide beantworten die Tracking-Ziele. Geprüft werden die Einstellungen von mwan3, `wan` aktiv mit `wanb` als Reserve, der Failover, wenn die Leitung hinter einem Link ohne Ausfall nicht mehr antwortet, der Failback, die Haupttabelle als letzter Ausweg bei ausgestecktem Backup, `mwan3-stats`, NetBirds Regel 108 (gesetzt, solange `wan` offline ist, beim Failback weg, eine übrig gebliebene bei `ifup` entfernt) und dass NetBirds Markierung, IP-Regeln und Tabelle 7120, das Mesh und das Netz des Modems bleiben, wie sie sind. Die VM bekommt dafür 900 s. Mit `--no-dhcpv4` muss er fehlschlagen. Bis nixlab#181 lief der Probelauf in privilegierten Containern, die ursalia über den Hardware-Watchdog zurücksetzen konnten. Die Probeläufe der APs (`openwrt/ap/dryrun.sh`) und der GS1900-Switches (`openwrt/gs1900-8hp/dryrun.sh`) laufen jetzt ebenfalls in so einer VM, über das gemeinsame `openwrt/dryrun-vm.sh`; der der WLAN-Bridges läuft in zwei VMs (`openwrt/bridge/dryrun.sh`).
3. Image nach gusto und gruffi, SHA-256 vergleichen, `sysupgrade -T`, dann `sysupgrade -n`.
4. gruffi wieder im Mesh anmelden: `sysupgrade -n` löscht die Anmeldung, der alte Peer bleibt aber stehen, also zuerst im NetBird-Dashboard löschen. `just netbird-key-gruffi` legt einen neuen Setup-Key in die Zwischenablage, der Befehl zum Anmelden steht in `terraform/netbird/gruffi.tf`. Ohne `--management-url` geht `netbird up` an die NetBird-Cloud.
5. Zertifikat und uapi wieder einrichten ([uapi und Zertifikat](#uapi-und-zertifikat)): acme.sh kommt mit dem Image und holt sich selbst ein neues Zertifikat, mit den Kontoschlüsseln aus dem Image also über dieselben ACME-Konten (`just gruffi-acme-account-check`); uapi und sein Token nicht – `just gruffi-uapi-install`, `just gruffi-uapi-token`, dann `just gruffi-dns-plan` (leer).

Für Eingriffe am laufenden Gerät (Testregeln, Reservierungen bis zum nächsten Build): uci setzen, `uci commit`, dann `fw4 reload` bzw. `/etc/init.d/dnsmasq restart`, wenn das reicht. `/etc/init.d/network reload` ist erlaubt (auch `wifi up`, `wifi down` und `wifi reload` lösen ihn aus), danach aber prüfen, ob `lan2` empfängt, zum Beispiel per Ping zum Modem. Am 2026-11-02 empfing `lan2` nach mehreren Reloads nichts mehr, bis zum Neustart; am 2026-11-06 kam das bei 11 Reloads auf einem neueren Image nicht wieder (nixlab#94). Bei Änderungen an `lan2.7` oder `wan` und an Ports mit angeschlossenem Gerät ist das ungetestet, dort lieber neu starten.

Rückweg für so einen Eingriff: erst die Dateien unter `/etc/config` kopieren, dann `( sleep 900; [ -f /tmp/<dir>/armed ] && sh /tmp/<dir>/rollback.sh ) </dev/null >/tmp/<dir>/rollback.log 2>&1 &` und `armed` nach der Prüfung löschen. gruffi hat kein `nohup` (BusyBox ohne): Ein mit `nohup` gestarteter Timer läuft nie (2026-12-10, nixlab#105).

### Gemessene Leistung

Gemessen am 2026-11-03 auf dem Image aus PR-Head `e3d333fa67` (xfr und iperf3, 8 s je Lauf, 1/4/8 Streams):

| Weg | Link | Ergebnis |
| --- | --- | --- |
| lan4 → lan3, geswitcht | 2,5G | 2,35 Gbit/s in beide Richtungen, 0 Retransmits |
| lan5 → lan3, geroutet | 2,5G | 2,31–2,34 Gbit/s |
| wan → lan3, geroutet | 10G | 2,34 Gbit/s (Grenze ist der 2,5G-Partner) |
| sfp → lan3 mit Cisco SFP-H10GB-CU1M= bzw. MikroTik S+RJ10 | 10G | 2,2–2,35 Gbit/s; das S+RJ10 bekommt 1,5 W und wird 48–55 °C warm |
| iperf3 gegen gruffi selbst über wan bzw. sfp | 10G | 9,39 bzw. 9,31 Gbit/s von gruffi weg, 4–4,6 Gbit/s zu gruffi hin (gruffis CPU als Empfänger) |
| zwei 10G-Clients zwischen wan und sfp, ein VLAN (auf sfp getaggt) | 10G | ~2,8 Gbit/s – in Software gebridget (kein Flow in der PPE) |

Die Ports sind damit bis zur Grenze der Partner sauber; die Details stehen in nixlab#94 und im [Bericht im PR](https://github.com/openwrt/openwrt/pull/26215#issuecomment-6609794789).

### Bekannte Probleme

- **WLAN-Modul kann fehlen** (nixlab#93): Vom 2026-11-02 bis 2026-11-06 bekamen beide PCIe-Controller beim Boot keinen Link (`PCIe link down, current LTSSM state: detect.quiet`, Probe -110), auch nach Neustarts. Die erste Stromtrennung von 30 s löste das, danach kam das Modul bei jedem Boot hoch, auch warm und nach 2 s ohne Strom. Der Auslöser ist unbekannt. Falls es wiederkommt: `dmesg` sichern, 30 s stromlos. Ohne Modul ist die Steckdosenleiste nicht erreichbar, dann vor Ort den Taster drücken und ap-og einstecken. Seit 2026-11-07 meldet das der Alarm GruffiWifiMissing, ein Push aus Home Assistant kommt zusätzlich, wenn die Leiste nicht mehr erreichbar ist (nixlab#191).
- **`network reload` mit Nachprüfung** (nixlab#94, siehe [Änderungen](#änderungen)).
- **lan4/lan5** empfingen auf älteren Images nichts – behoben im PR durch den MDI-Swap-Patch (`967-54`); ab Head `e3d333fa67` zeigt `ethtool -S lanN` auch die Hardware-Zähler des YT9224 (`967-55`).
- **Erster Boot nach Stromausfall:** PPPoE braucht oft ein bis zwei PADO-Timeouts (je 35 s), weil die alte Sitzung bei der Telekom noch hängt; nach einem Warmstart steht PPPoE sofort.

### Power-Watchdog

`gruffi-power-watchdog` auf ursalia bemerkt, dass gruffi tot ist, und erreicht die Leiste, an der gruffi hängt, über Bluetooth LE, weil ursalia ohne gruffi keinen Netzweg zu `shelly-strip-og-flur` hat. **Es ist ein Trockenlauf: Er protokolliert, wann er gruffi aus- und wieder einschalten würde, und kann nicht schalten.** Code: `pkgs/gruffi-power-watchdog`, `hosts/ursalia/gruffi-power-watchdog.nix`; Stand und nächste Schritte in nixlab#177.

ursalia (`lan3`), zorlock (`lan4`) und homeassistant (`lan7`) hängen direkt an gruffi, Kabel-Link oder ein anderes LAN-Gerät sagen also nichts über gruffi aus. Das zweite Zeichen ist der WLAN-Zustand der Leiste selbst, über BLE gelesen, denn die Leiste hängt in gruffis WLAN:

| gruffi antwortet auf Ping im LAN | WLAN der Leiste | Bedeutung | Entscheidung |
| --- | --- | --- | --- |
| nein, 10 min lang | getrennt, 10 min lang | gruffi aus oder tot | `would-cycle` |
| nein | verbunden | Kabel, Netzwerkkarte oder gruffi halb am Leben | `lan-down-wifi-up`, nichts |
| ja | egal | gruffi lebt | `healthy`, nichts |

Bremsen: nichts in den ersten 10 Minuten nach dem Start von ursalia, höchstens eine Aktion in 30 Minuten und 3 insgesamt, danach Stopp bis `gruffi-power-watchdog reset`. BLE ohne Antwort zählt nie als Beleg. Eine tägliche BLE-Abfrage hält den Weg geprüft (Alarm `GruffiWatchdogBleStale`).

**Vor geplanten Arbeiten an gruffi** (Sysupgrade, Flash, längere Wartung), in einer Root-Shell auf ursalia:

```bash
gruffi-power-watchdog hold 2h "sysupgrade"
```

```bash
gruffi-power-watchdog release
```

Eine Sperre dauert höchstens 24 Stunden und endet von selbst. `gruffi-power-watchdog status` zeigt Sperre und Zähler.

**Leiste koppeln**, einmalig und solange gruffi läuft. Bis dahin scheitert jede BLE-Abfrage, und die Entscheidung bleibt `lan-down-witness-unknown`. BLE-RPC einschalten, Pairing öffnen, dann auf ursalia mit `bluetoothctl` koppeln (`agent NoInputNoOutput`, `default-agent`, `scan le`, `pair 00:00:5E:00:53:19`). Die BLE-Adresse ist die WLAN-MAC der Leiste plus 2.

```bash
ssh gruffi "wget -qO- 'http://203.0.113.19/rpc/BLE.SetConfig?config=%7B%22rpc%22%3A%7B%22enable%22%3Atrue%7D%7D'"
```

```bash
ssh gruffi "wget -qO- 'http://203.0.113.19/rpc/BLE.StartPairing?timeout=180'"
```

BLE braucht einen längeren Supervision Timeout als der Kernel vorgibt: Mit den standardmäßigen 420 ms rissen bei -84 dBm 6 von 10 Verbindungen mit `Connection Timeout (0x08)` ab, mit 6 s keine (`ConnectionSupervisionTimeout=600`). BlueZ meldet so einen Abriss als ATT-Fehler `0x0e`, die Leiste sendet ihn nicht. RPC läuft über GATT wie bei Mongoose OS' [rpc-gatts](https://github.com/mongoose-os-libs/rpc-gatts/blob/fa706f66f4bf3632c042248dbf0bf98b5dd60f73/README.md) (Cesanta) und in Shellys [BLE-Dokumentation](https://shelly-api-docs.shelly.cloud/gen2/ComponentsAndServices/BLE/) beschrieben.

### Fehlersuche

| Symptom | Ursache und Abhilfe |
| --- | --- |
| SSH zu gruffi: „Permission denied (publickey)“ mit „communication with agent failed“ | Der 1Password-SSH-Agent will den Schlüssel `gruffi.homelab.example` (wieder) freigegeben haben – den Dialog in 1Password bestätigen |
| „Host key verification failed“ nach einem Upgrade | `sysupgrade -n` erzeugt neue Host-Keys; den neuen Fingerabdruck mit dem aus dem Upgrade-Check vergleichen und ins Inventory (`hosts.gruffi.sshHostKeys`) |
| Aus dem Terminal-Bereich der Claude-App „No route to host“ zu Adressen im LAN | Der App fehlt die macOS-Berechtigung „Local Network“; in Terminal.app geht es |
| Von gusto am Kabel ins Server-Netz „Connection refused“, obwohl der Partner läuft | `netbird down` löscht die Route des Server-Netzes samt der direkten Route über das Kabel; der Verkehr geht dann über gruffi, der Weiterleitungen innerhalb einer Zone ablehnt. Nach `netbird down` die Netzwerkschnittstelle einmal aus- und einschalten |
| Ein USB-Adapter schafft nur ~300 Mbit/s | Er hängt mit USB 2.0 an (`ioreg -r -c IOUSBHostDevice -l -w0`, `UsbLinkSpeed` = 480000000) – anderes Kabel oder direkt an den Mac |
| Kein DHCP in einem Netz | `grep dhcp-range /var/etc/dnsmasq.conf.*` – fehlen Bereiche, fehlt `dhcpv4=server` |

Weiter mit: [Konventionen](#konventionen-1).

## rutx50 – der Fallback-Router

rutx50 ist Homelabs Fallback-Gerät (entschieden am 2026-12-11, admin/nixlab#1412): ein Teltonika RUTX50 mit 5G-Modem, mit OpenWrt statt RutOS. Ein Image, zwei Modi, zur Laufzeit umgeschaltet: Im **Uplink**-Modus ist er gruffis Ersatzleitung, im **Router**-Modus vertritt er gruffi mit den Heimnetzen und WLANs. Das Rezept liegt in `openwrt/rutx50/` (admin/nixlab#1444). Stand: Rezept geschrieben, noch nicht gebaut oder geflasht; Hardware-Revision, U-Boot- und RutOS-Version des Geräts sind noch zu lesen (#1412).

### Überblick

| | |
| --- | --- |
| Hardware | Teltonika RUTX50: Qualcomm IPQ4018 (4 × Cortex-A7), 256 MiB RAM, NOR- und NAND-Flash; Wi-Fi 5 (2,4 und 5 GHz, ath10k); 5G-Modem Quectel RG501Q-EU an USB; 5 Ethernet-Ports (WAN, LAN1–LAN4); 4-poliger I/O-Stecker (DIN1, DOUT1) |
| System | OpenWrt, gebaut vom Kopf von [openwrt/openwrt#27165](https://github.com/openwrt/openwrt/pull/27165) („ipq40xx: add Teltonika RUTX series and fix booting with U-Boot v2.27“), so wie er ist: kein Cherry-Pick auf main, kein eigener DTS-Patch. `BUILDINFO` neben den Images hält den PR-Kopf und seine Basis auf main fest |
| Bootloader | Teltonikas U-Boot, unverändert (siehe [U-Boot v2.27](#u-boot-v227)) |
| Konfiguration | alles beim ersten Start aus `/etc/uci-defaults/90-rutx50`, erzeugt von `openwrt/rutx50/uci.nix` aus dem Inventar und den gemeinsamen Modulen (`openwrt/wlans.nix`, `openwrt/luci.nix`, `openwrt/sshd-admin-exempt.sh`, `os_release.lua` des Node Exporters) |
| Gebaut | auf ursalia im Container `openwrt-rutx50` (`openwrt/rutx50/build.sh`, gruffis Build-Umgebung) |
| Geprüft | `checks.x86_64-linux.openwrt-rutx50` (`tests/openwrt-rutx50.nix`): erster Start, dann Router, dann wieder Uplink, in einer VM |
| Installiert | erste Installation mit dem Factory-Image (siehe [Flashen](#flashen)), danach `sysupgrade -n` mit dem Sysupgrade-Image |
| Zugang | OpenSSH, nur gustos Schlüssel (`hosts/gusto/ssh/rutx50.homelab.example.pub`, noch anzulegen), aus der lan-Zone: der Port zu gruffi und im Router-Modus das private Netz. LuCI über HTTPS (selbstsigniert) von dort |
| Secrets | die WLAN-Schlüssel (`wifi_psk_*`) aus `openwrt/gruffi/secrets.yaml`, geteilt mit gruffi und den APs; allein `root_password_hash` aus `openwrt/rutx50/secrets.yaml` (sops) – legt Claude Code mit dem YubiKey an (#1412); ohne sie bricht `gen-files.sh` ab |

### Dateien

| Datei | Inhalt |
| --- | --- |
| `openwrt/rutx50/uci.nix` | Die Einstellungen beider Modi: Ports, Transfernetz, Modem, die Netze des Router-Modus mit gruffis Adressen und Pools, Zonen, die WLANs (bis zum Router-Modus aus), die Einstellungen von fallbackctl |
| `openwrt/rutx50/fallbackctl` | Der Modus-Schalter, installiert als `/usr/sbin/fallbackctl` |
| `openwrt/rutx50/gen-files.sh` | `files/` des Images: SSH-Schlüssel und sshd-Drop-in, das Erststart-Skript mit den Secrets aus sops, fallbackctl, der Collector |
| `openwrt/rutx50/config.seed` | Target, Paketauswahl (OpenSSH statt Dropbear, LuCI, QMI, Node Exporter) |
| `openwrt/rutx50/build.sh`, `inner.sh` | Startet den Build auf ursalia (losgelöst, inkrementell, Stand in `/var/lib/openwrt-build/rutx50`); `build.sh log`, `build.sh fetch` |
| `openwrt/rutx50/upstream-test-report.md` | Entwurf des Testberichts für openwrt/openwrt#27165, nach dem Flashen auszufüllen; gepostet nur von Claude Code nach dem OK des Nutzers |

### Modi

Beide Modi behalten das Modem als WAN (`wwan`, QMI auf `/dev/cdc-wdm0`, IPv4 und IPv6, Standard-APN der SIM). Der WAN-Port behält das `wan`/`wan6` des Boards (DHCP) mit höherer Metrik, für einen Kabel-Uplink hinter dem Modem.

| | Uplink (Standard nach dem Flashen) | Router |
| --- | --- | --- |
| LAN1 | `uplink`: Transfernetz zu gruffi, `203.0.113.1/29` (Vorschlag, gruffi `.2`), kein DHCP; NAT zum Modem | in der Bridge `br-private` |
| LAN2–LAN4 | ungenutzt | in `br-private` |
| Netze | – | `private`, `iot`, `guest` (die Zonen aus `openwrt/wlans.nix`) mit gruffis Adressen (`198.51.100.101`, `.194.1`, `.195.1`) und DHCP-Pools aus dem Inventar; nur IPv4 |
| WLAN | aus | die Heim-WLANs aus `openwrt/wlans.nix` auf 2,4 GHz (Kanal 6) und 5 GHz (Kanal 36) |
| Firewall | lan-Zone: `uplink` (und `private`, unten) | lan-Zone `private`; `iot` und `guest` nur DHCP und DNS zum Router und hinaus ins WAN |
| Node Exporter | auf `uplink` | auf `private` |

Der Router-Modus übernimmt gruffis Gateway-Adressen, damit die Clients ihre Konfiguration behalten. Er ist für den Fall gedacht, dass gruffi ausgefallen ist: Mit gruffi im selben Netz gäbe es zwei Gateways mit einer Adresse.

### Umschalten

```
fallbackctl status
fallbackctl router
fallbackctl uplink
```

Ein Wechsel ändert nur uci (`disabled` der Interfaces, die Ports von `br-private`, `disabled` der WLANs, das Interface des Node Exporters) und lädt netifd, WLAN, dnsmasq, fw4 und den Exporter neu: kein Flashen, kein Neustart. Der Modus steht in `fallbackctl.main.mode` und übersteht einen Neustart. `travelctl` (chummi) passt hier nicht: Es schaltet DNS und das Privatsphäre-Profil eines Reiserouters, nicht, welche Netze es gibt; fallbackctl ist das kleinere Werkzeug. Das Board hat keinen Modus-Schalter; DIN1 könnte später einer werden (#1412: erst messen).

### Flashen

Noch nicht geschehen. Die Schritte, am Gerät zu bestätigen (#1412):

1. In RutOS `mnf_info` (hwver, Seriennummer, MACs) und die U-Boot-Version lesen; die Konfiguration sichern.
2. Das Factory-Image `*-teltonika_rutx50-squashfs-factory.ubi` installieren. Am Head von openwrt/openwrt#27165 ist es ein rohes UBI-Image (`IMAGE/factory.ubi := append-ubi`) ohne Teltonikas Firmware-Metadaten, die RutOS-Weboberfläche nimmt es also vermutlich nicht an: mit `ubiformat` von einer Shell auf dem Gerät oder über die Recovery von U-Boot schreiben. Welcher Weg geht, ist am Gerät zu bestätigen.
3. Erster Start: Uplink-Modus; SSH von gruffis Seite auf `203.0.113.1`.
4. Spätere Images: `sysupgrade -n` mit dem Sysupgrade-Image. Ohne `-n` liefe das Erststart-Skript über die behaltene Konfiguration.

#### Hardware-Revisionen

Teltonikas Geräte unterscheiden sich nach `tlt-mnf,hwver`: unter 400 und ab 400. Ab 400 wandern Modem-Reset und -Strom auf shift_io 16/17, die SIM-Auswahl auf 20, die SIM-LEDs auf 18/19, die Power-LED auf 1, DOUT1 von shift_io 10 auf 0. openwrt/openwrt#27165 hat einen Device Tree; ein Kernel-Fixup schaltet die Knoten der anderen Revision nach `tlt-mnf,hwver` ab, gelesen aus dem `hwver=` von U-Boot. Das Rezept ist also für beide gleich; welche das Gerät hat, kommt hierher, sobald sie gelesen ist.

#### U-Boot v2.27

Teltonikas U-Boot v2.27 startet ein FIT-Image nur über eine `conf_mdtb@N`-Konfiguration; ein Image ohne sie startet nicht ([openwrt/openwrt#25916](https://github.com/openwrt/openwrt/issues/25916)). openwrt/openwrt#27165 baut sie. Images von vor diesem PR oder von main ohne ihn können ein Gerät mit U-Boot v2.27 in der Recovery-Schleife lassen. Vor dem ersten Flashen die U-Boot-Version prüfen.

### Zurück zu RutOS

Teltonikas U-Boot behält seine Web-Recovery: den Reset-Knopf beim Einschalten halten, bis die LEDs die Recovery anzeigen, an einem LAN-Port eine feste Adresse aus `192.168.1.0/24` setzen und unter `http://192.168.1.1` ein RutOS-Image (aus Teltonikas Wiki) hochladen. Die genaue Knopffolge ist am Gerät zu bestätigen.

### Offen

- hwver, U-Boot- und RutOS-Version des Geräts (#1412).
- gruffis Failover (mwan3, das Schwester-Issue) und damit die Transferadressen im Inventar.
- IPv6 zum LAN im Router-Modus; DHCP-Reservierungen; Server- und mgmt-Netz; getaggte VLANs auf einem Trunk-Port.
- Der Scrape-Job auf ursalia, der SSH-Host-Key im Inventar.

## Konventionen

- Pro Thema ein eigener Git-Worktree (`.worktrees/<thema>`), nach Abschluss entfernen und Branch löschen. Tofu-State bleibt dabei immer im Haupt-Checkout (verschlüsselt und committet, siehe [Tofu-State](#tofu-state)).
- Erst planen, dann nach Freigabe umsetzen.
- Subdomains: der Produktname für Dienste hinter SSO und reine Mesh-Dienste (`mealie`, `grafana`), ein neutraler oder eingeführter Name für öffentliche ohne SSO (`cloud`, `short.homelab.example`); Schema und Umbenennungen in #603.
- Neue Webdienste auf grammi nutzen PostgreSQL statt SQLite.
- Dual-Stack, wo immer möglich.
- API first: Ein Dienst oder Werkzeug, das etwas anzeigt oder tut, stellt das zuerst über eine API bereit (HTTP/JSON, ubus, CLI mit JSON-Ausgabe); Oberflächen, Dashboards, Doku-Generatoren und Skripte sind Clients davon und rechnen nichts selbst. Die API trägt eine Schema-Version. Prometheus-Metriken zählen als API: Ihr Vertrag sind Metrikname und Labels, eine Schema-Version brauchen sie nicht; was JSON ausgibt (HTTP, ubus, CLI, Zustandsdatei), trägt eine.
- Kommentare im Code erklären das *Warum*, inklusive der Fehler, die zu einer Entscheidung geführt haben, mit Datum.
- Logging im eigenen Code des Labs: das Ergebnis eines Schritts mitloggen, nicht nur, dass er lief, und wenn das Log eine Frage nicht beantwortet, das Logging erweitern statt raten. Ein Format ist nicht vorgeschrieben. Seit 17.12.2026.
- Code-Kommentare, Commit-Messages, Changelogs, Issues, Pull Requests, Kommentare und Vorlagen nur auf Englisch (seit 14.12.2026, #1422); die Projektdoku auf der Site gibt es auf Deutsch und Englisch. Der Chat mit dir ist deutsch.
- Releases und Changelogs für Tool-Repos (#1584): Jedes Release ist ein annotiertes, signiertes Tag `vX.Y.Z` (CalVer-Repos behalten ihr Schema) plus ein Abschnitt in `CHANGELOG.md` mit der Überschrift `## vX.Y.Z – YYYY-MM-DD` (Gedankenstrich, neueste zuerst, optional `## Unreleased` oben): eine Zusammenfassungszeile, dann Stichpunkte. Das GitHub-Release entsteht per CI, sobald das Tag gepusht ist: Die `.github/workflows/release.yml` jedes Repos ruft den gemeinsamen Workflow in `admin/.github` auf (auf einen Commit gepinnt), der den Abschnitt als Text nimmt (Titel = Tag). `scripts/release-from-changelog [-C <repo>] vX.Y.Z` macht dasselbe von Hand. Repos mit eigenem Release-Workflow (`techo5-netbird`, `air-dots-card`: Dateien, Add-on-Katalog) behalten ihn; ältere Tags bleiben ohne Release. Reihenfolge: Changelog-PR, Merge, Tag auf main, Tag pushen, Release. Öffentliche Repos nennen keine Agenten und tragen keine KI-Formulierung.
- Die Doku-Site lädt nichts von Dritten: Schriften und glightbox liegen in der Site selbst (`docs/assets.nix`), statt von Google Fonts bzw. unpkg.com zu kommen. Grund: DSGVO und eine private Doku, die ohne Internet funktioniert.
- Die Site hat eine Lesehilfe zum Zuschalten: Der Knopf in der Kopfzeile („Lesehilfe“) setzt die ersten Buchstaben jedes Wortes im Fließtext fett. Sie ist standardmäßig aus, die Wahl bleibt im `localStorage` des Browsers (kein Cookie, keine Anfrage), und Code, Überschriften, Diagramme und Navigation bleiben unberührt. Skript und Stylesheet: `site/common/javascripts/reading-aid.js` und `site/common/stylesheets/reading-aid.css`. Das PDF hat sie nicht.
- Infrastruktur, die vor allem eine Rolle an einem Ort erfüllt (Gateways, Access Points, Switches), heißt `<aufgabe>-<standort>`: `gw-hq`, `ap-flur`. Die Aufgabe steht vorn, damit Geräte gleicher Rolle in Listen und Dashboards nebeneinander stehen; der Standort steht ohnehin im Inventar. Eigene Server behalten ihre Gummibären-Namen.
- Interface-Namen haben unter Linux höchstens 15 Zeichen. Bei `tun-<standort>-uplink<n>` (`tun-hq-uplink1`) heißt das: Standortkürzel mit höchstens drei Zeichen.
- Wann immer ein Ablauf, ein Aufbau oder ein Zusammenhang sich als Bild schneller erfassen lässt als als Text (Trafficflüsse, Abhängigkeiten, Schichten), bekommt die Seite ein Diagramm, und zwar immer zoom- und klickbar wie das Inventar-Schema: Kästen springen zu ihrem Abschnitt, ein Klick anderswo vergrößert. Kein Diagramm als `<img>` oder als reines Bild ohne Sprünge, wenn die Seite Abschnitte hat, auf die es zeigen kann.
- Diagramme in der Doku sind Inline-SVG in `<figure class="nx-diagram">` (viewBox 680 breit, ohne `width`/`height`), damit Kästen auf Abschnitte der Seite verlinken können und ein Klick anderswo auf das Diagramm es vergrößert (in der Lightbox der Website): `<a data-target="<Überschrift-ID>" tabindex="0" role="link">` um den Kasten, ohne `href` – mit `href` wirft das Theme bei SVG-Links einen Fehler, und `site/common/javascripts/diagrams.js` übernimmt den Sprung (Klick und Enter). Keine Marker für Pfeilspitzen, sondern Pfade in der Linienfarbe, weil WeasyPrint `context-stroke` im PDF nicht kann. Helle Farben stehen im `<style>` des SVG, das Dunkel-Schema in `site/common/stylesheets/diagrams.css`, das nur die Website lädt. Prüfen mit `just docs-serve` (beide Farbschemata) und im PDF.
- Ausnahme ist die [Lagekarte](#lagekarte): HTML statt SVG, erzeugt aus `inventory.json` (`lab-map` des Inputs `homelab-inventory`), weil sie jeden Host und Dienst zeigt und nicht veralten darf. Klickbar heißt dort: Ein Klick auf einen Dienst oder Host wählt ihn aus und zeichnet seine Beziehungen ein (`lab-map.js` des Inputs); ein Klick auf eine freie Stelle vergrößert sie in der Lightbox. Im PDF steht sie ohne Linien (`doc.css`).
- Jede Seite der Site gibt es auch als reines Markdown, unter ihrem Quellpfad (`how-to/new-host.md` neben `how-to/new-host/`), mit dem Inhaltsverzeichnis `llms.txt` und allen Seiten in einer Datei `llms-full.txt` ([llms.txt](https://llmstxt.org)) – Englisch im Root, Deutsch unter `de/`. Für Sprachmodelle: Markdown kostet sie weit weniger Token als die HTML-Seiten. `docs/gen-llms.py` schreibt sie nach dem Zensical-Build, auf beiden Sites. Ein Diagramm wird dort durch sein `aria-label` ersetzt, deshalb braucht jedes Diagramm eines, das in einem Satz sagt, was es zeigt; die Lagekarte wird zu ihrem JSON-Datenblock. Die Beschreibung in `llms.txt` ist der erste Satz des ersten Absatzes der Seite.
- Die [XDG Base Directory Specification](https://specifications.freedesktop.org/basedir-spec/latest/) ist verbindlich, auch auf macOS, für nixlab und alle daraus abgeleiteten Projekte (nix-proxmark5, nix-phos5gui, weitere Flakes und Pakete): Konfiguration in `$XDG_CONFIG_HOME` (`~/.config`), Daten in `$XDG_DATA_HOME` (`~/.local/share`), Zustand und Logs in `$XDG_STATE_HOME` (`~/.local/state`), Cache in `$XDG_CACHE_HOME` (`~/.cache`), Laufzeitdateien in `$XDG_RUNTIME_DIR`. Ein relativer oder leerer Wert gilt als nicht gesetzt. Kein `~/Library/Application Support`, `~/Library/Preferences` oder `~/Library/Caches`, keine neuen Dotfiles in `$HOME`. Upstream-Code, der die Spezifikation ignoriert, wird per Variable, Flag, Wrapper oder Patch umgelenkt; nur wenn nichts davon geht, behält er seinen Ort, mit Kommentar und Link aus `~/.config` (siehe [XDG und home-manager](#xdg-und-home-manager)). Details für Agenten in `AGENTS.md` im Repo-Wurzelverzeichnis. Seit 2026-12-12; vorher galt XDG nur „wo immer das Tool es unterstützt“.
- Zwei Labels markieren, was ein Test braucht ([#1437](https://github.com/admin/nixlab/issues/1437)): `needs-hands-on`, wenn du selbst etwas tun musst, das über eine Entscheidung hinausgeht (sprechen, umstecken, ein Gerät hinstellen), und zusätzlich `needs-device`, wenn dafür auch ein Testgerät nötig ist; `needs-device` steht nie allein. Ein Eintrag mit `needs-device` trägt auch das Board-Feld **Test device** (ein Wert: das Gerät, das zuerst geholt wird); ein neues Gerät braucht eine neue Feldoption, die nur Claude Code nach deinem OK anlegt. Sie kommen an das Issue und an seinen Pull Request, damit das Board danach filtern kann. Upstream-Projekte werden nicht gelabelt; dann trägt das nixlab-Issue die Labels. Seit 14.12.2026.
- Kiro übernimmt labweit möglichst viel Arbeit: Code, Konfiguration, Doku, Recherche, Issues und alles, was das lesende Agent-Gate abdeckt. Claude Code macht nur, was Kiro nicht kann oder nicht darf (Deploys, SSH auf Hosts und Geräte, sops/YubiKey, 1Password, Home Assistant, Browser- und Mesh-Zugriffe, eilige Alerts); gemischte Aufgaben werden geteilt. Claude Code schlägt jede Übergabe erst dem Nutzer vor und legt dann ein Issue an ([#617](https://github.com/admin/nixlab/issues/617)). Die Übergabe läuft über die Felder Agent (`Kiro`, `Claude`, `User`) und Step (`Ready` → `In progress` → `PR open` → `Deploy pending` → `Check pending`) des Projekts „nixlab backlog“, nicht über Labels ([#1337](https://github.com/admin/nixlab/issues/1337)); jeder PR nennt ein Issue mit `refs #n` und hat einen Abschnitt `## Claude steps`, und Kiro hält höchstens 10 Einträge in `In progress` und `PR open`. Kontakt mit Upstream-Projekten (Issues, PRs, Kommentare, Pushes in Forks) läuft in jedem Projekt immer über Claude Code; Kiro darf Texte und Änderungen vorbereiten. Wird ein Agent knapp (Kiro über den Plan-Credits, Claude Code nahe am Wochenlimit), setzt `/rebalance` eine Modus-Zeile in [#1405](https://github.com/admin/nixlab/issues/1405) und der andere Agent übernimmt bereite Arbeit, jede Verschiebung vom Nutzer gewählt; solange Kiro über Budget ist, darf Claude Code bis zu 3 zusätzliche Einträge in Arbeit haben ([#1562](https://github.com/admin/nixlab/issues/1562)). Details für Agenten in `AGENTS.md`, der Ablauf als Diagramm auf [Übergabe zwischen den Agenten](#übergabe-zwischen-den-agenten). Seit 2026-12-12.
- Ein Ordner bekommt nur dann eine `README.md`, wenn er mehr als eine Datei oder etwas zum Ausführen enthält, und zwar nur auf Englisch. Ältere READMEs mit deutschem Teil werden beim nächsten Ändern rein englisch ([#1350](https://github.com/admin/nixlab/issues/1350), [#1422](https://github.com/admin/nixlab/issues/1422)). Seit 16.12.2026.
- Claude Code prüft Agenten-Pull-Requests nach Risiko: vollständig, wenn sie Hosts, Sicherheit, Secrets, Netzwerk oder Mail ändern; Doku, die eigenen Skripte des Repos und Pakete ohne Host-Änderung bekommen die Formalien, die Gate-Ergebnisse und Stichproben ([#1350](https://github.com/admin/nixlab/issues/1350)). Seit 16.12.2026.
- Auswahlmöglichkeiten an dich tragen Fragenummer und Buchstaben (1a, 1b, 2a), auch eine einzelne Freigabe. Jede Options-ID kommt pro Sitzung nur einmal vor, bei Kiro einmal pro Issue: Eine neue Frage nimmt die nächste freie Nummer, auch in einem späteren Kommentar ([#1350](https://github.com/admin/nixlab/issues/1350)). Seit 13.12.2026.

Weiter mit: [Offene Punkte](#offene-punkte).

## Übergabe zwischen den Agenten

Arbeit im Lab wandert zwischen Kiro, Claude Code und dem Nutzer über ein Issue und drei Felder des Projekts „nixlab backlog“, nicht über Labels oder Chat. Diese Seite zeigt den Ablauf als Bild; verbindlich sind die Regeln in `AGENTS.md` („Division of work between agents“), die Einzelheiten des Dispatchers stehen in `scripts/kiro-dispatch/README.md`, Kiros Grenzen und Übergabeschritte in [#617](https://github.com/admin/nixlab/issues/617), der Hintergrund in [#1337](https://github.com/admin/nixlab/issues/1337).

### Überblick

Jeder Kasten zeigt den Step, wer handelt (Agent) und was dort geschieht; seine Farbe sagt, wer handelt. Ein Klick auf einen Kasten führt zu seinem Abschnitt weiter unten, anderswo vergrößert er das Diagramm. Die Feldwerte sind die englischen des Boards.

<figure class="nx-diagram">
<svg viewBox="0 0 680 770" role="img" aria-label="Die Übergabe eines Issues zwischen Kiro, Claude Code und dem Nutzer: Ready, In progress, PR open, Merge, Deploy pending, Check pending und Done, mit den Nebenwegen für eine Frage, die Nacharbeit an einem PR, den Status Waiting und das Aufräumen am Ende eines Laufs" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-purple rect{fill:#eeedfe;stroke:#534ab7}.nx-purple .nx-t{fill:#26215c}.nx-purple .nx-s{fill:#534ab7}.nx-teal rect{fill:#e1f5ee;stroke:#0f6e56}.nx-teal .nx-t{fill:#04342c}.nx-teal .nx-s{fill:#0f6e56}.nx-coral rect{fill:#faece7;stroke:#993c1d}.nx-coral .nx-t{fill:#4a1b0c}.nx-coral .nx-s{fill:#993c1d}</style>
<path class="nx-line" d="M160 76 V110"/><path class="nx-line" d="M156 104 L160 110 L164 104"/>
<path class="nx-line" d="M160 166 V200"/><path class="nx-line" d="M156 194 L160 200 L164 194"/>
<text class="nx-s" x="168" y="187">kiro-dispatch holt es ab</text>
<path class="nx-line" d="M160 256 V290"/><path class="nx-line" d="M156 284 L160 290 L164 284"/>
<text class="nx-s" x="168" y="277">PR gepusht</text>
<path class="nx-line" d="M160 346 V380"/><path class="nx-line" d="M156 374 L160 380 L164 374"/>
<text class="nx-s" x="168" y="367">Review fertig</text>
<path class="nx-line" d="M160 436 V470"/><path class="nx-line" d="M156 464 L160 470 L164 464"/>
<text class="nx-s" x="168" y="457">gemergt</text>
<path class="nx-line" d="M160 526 V560"/><path class="nx-line" d="M156 554 L160 560 L164 554"/>
<text class="nx-s" x="168" y="547">deployt</text>
<path class="nx-line" d="M160 616 V650"/><path class="nx-line" d="M156 644 L160 650 L164 644"/>
<text class="nx-s" x="168" y="637">Funktion bestätigt</text>
<path class="nx-line" d="M300 228 H380"/><path class="nx-line" d="M374 224 L380 228 L374 232"/>
<text class="nx-s" x="340" y="222" text-anchor="middle">Frage</text>
<path class="nx-line" d="M520 200 V166"/><path class="nx-line" d="M516 172 L520 166 L524 172"/>
<text class="nx-s" x="528" y="187">Claude Code fragt</text>
<path class="nx-line" d="M380 138 H300"/><path class="nx-line" d="M306 134 L300 138 L306 142"/>
<text class="nx-s" x="340" y="132" text-anchor="middle">Antwort</text>
<path class="nx-line" d="M300 308 H380"/><path class="nx-line" d="M374 304 L380 308 L374 312"/>
<text class="nx-s" x="340" y="302" text-anchor="middle">Änderungen</text>
<path class="nx-line" d="M380 328 H300"/><path class="nx-line" d="M306 324 L300 328 L306 332"/>
<text class="nx-s" x="340" y="344" text-anchor="middle">gepusht</text>
<a data-target="fields" tabindex="0" role="link" class="nx-gray"><rect x="20" y="20" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="44" text-anchor="middle">Issue (agent-task)</text><text class="nx-s" x="160" y="62" text-anchor="middle">Claude Code, nach dem OK des Nutzers</text></a>
<a data-target="pick-up" tabindex="0" role="link" class="nx-purple"><rect x="20" y="110" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="134" text-anchor="middle">Step Ready</text><text class="nx-s" x="160" y="152" text-anchor="middle">Agent Kiro · Status Ready</text></a>
<a data-target="pick-up" tabindex="0" role="link" class="nx-purple"><rect x="20" y="200" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="224" text-anchor="middle">Step In progress</text><text class="nx-s" x="160" y="242" text-anchor="middle">Agent Kiro · ein Lauf ohne Chat</text></a>
<a data-target="review" tabindex="0" role="link" class="nx-teal"><rect x="20" y="290" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="314" text-anchor="middle">Step PR open</text><text class="nx-s" x="160" y="332" text-anchor="middle">Agent Claude · /agent-review</text></a>
<a data-target="review" tabindex="0" role="link" class="nx-coral"><rect x="20" y="380" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="404" text-anchor="middle">Merge</text><text class="nx-s" x="160" y="422" text-anchor="middle">der Nutzer entscheidet</text></a>
<a data-target="deploy" tabindex="0" role="link" class="nx-teal"><rect x="20" y="470" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="494" text-anchor="middle">Step Deploy pending</text><text class="nx-s" x="160" y="512" text-anchor="middle">Claude oder User · Deploy</text></a>
<a data-target="deploy" tabindex="0" role="link" class="nx-teal"><rect x="20" y="560" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="584" text-anchor="middle">Step Check pending</text><text class="nx-s" x="160" y="602" text-anchor="middle">Claude oder User · Live-Prüfung</text></a>
<a data-target="deploy" tabindex="0" role="link" class="nx-gray"><rect x="20" y="650" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="674" text-anchor="middle">Status Done</text><text class="nx-s" x="160" y="692" text-anchor="middle">Issue zu, mit Kommentar</text></a>
<a data-target="questions" tabindex="0" role="link" class="nx-coral"><rect x="380" y="110" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="134" text-anchor="middle">Nutzer antwortet</text><text class="nx-s" x="520" y="152" text-anchor="middle">zurück an Kiro: Ready oder In progress</text></a>
<a data-target="questions" tabindex="0" role="link" class="nx-teal"><rect x="380" y="200" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="224" text-anchor="middle">Step Question</text><text class="nx-s" x="520" y="242" text-anchor="middle">Agent Claude · nummeriert im Issue</text></a>
<a data-target="review" tabindex="0" role="link" class="nx-purple"><rect x="380" y="290" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="314" text-anchor="middle">Nacharbeit</text><text class="nx-s" x="520" y="332" text-anchor="middle">Agent Kiro · PR open, gleicher Branch</text></a>
<a data-target="fields" tabindex="0" role="link" class="nx-gray"><rect x="380" y="470" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="494" text-anchor="middle">Status Waiting</text><text class="nx-s" x="520" y="512" text-anchor="middle">nur für Upstream oder einen Termin</text></a>
<a data-target="cleanup" tabindex="0" role="link" class="nx-gray"><rect x="380" y="560" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="584" text-anchor="middle">Ende eines Laufs</text><text class="nx-s" x="520" y="602" text-anchor="middle">aufräumen, den Rest in #1405 listen</text></a>
<g class="nx-purple"><rect x="20" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="42" y="743">Kiro handelt</text>
<g class="nx-teal"><rect x="140" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="162" y="743">Claude Code handelt</text>
<g class="nx-coral"><rect x="300" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="322" y="743">der Nutzer handelt</text>
<g class="nx-gray"><rect x="450" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="472" y="743">Anfang, Ende, Hinweise</text>
</svg>
</figure>

### Felder

Das Projekt „nixlab backlog“ (Nummer 1) hält den Stand jedes Eintrags in drei Einzelauswahl-Feldern und seinem Status:

| Feld | Werte | Sagt |
| --- | --- | --- |
| Agent | `Kiro`, `Claude`, `Claude worker`, `User` | wer als Nächstes handelt. `Claude` ist immer eine interaktive Sitzung von Claude Code, `Claude worker` die ohne Chat ([#1563](https://github.com/admin/nixlab/issues/1563)). |
| Step | `Ready` → `In progress` → `PR open` → `Deploy pending` → `Check pending`, dazu `Question` | wo die Arbeit steht; `Question`, solange eine Frage auf Antwort wartet |
| Priority | `High`, `Normal`, `Low` | wie eilig; leer gilt als `Normal`, `High` soll selten sein |
| Status | `Ready`, `In progress`, `Done`, `Waiting` | `Ready` bis zum Start, `In progress` von der Abholung bis zur bestätigten Prüfung, `Done` danach. `Waiting` nur für etwas außerhalb: Upstream oder einen Wiedervorlage-Termin. |

Wartet etwas auf den Nutzer, heißt das `Agent = User`, nicht Status `Waiting`. Ein Issue wird erst geschlossen, wenn seine Funktion bestätigt ist; Commits und PRs schreiben deshalb `refs #n`, nie `fixes #n`.

Claude Code schlägt jede Übergabe erst dem Nutzer vor und legt das Issue (Vorlage `agent-task`) erst nach seinem OK an, mit `Agent = Kiro` und `Step = Ready`. Gemischte Aufgaben werden geteilt: Kiro bekommt den Teil, den es kann, Claude Code den Rest.

### Abholung

`kiro-dispatch` läuft auf dem Arbeits-Mac alle 15 Minuten und startet Kiro von selbst, ohne Chat und in einer Sandbox:

- Es nimmt Einträge mit `Agent = Kiro` und `Step = Ready`, oder `Step = PR open` für die Nacharbeit an Kiros eigenem PR. Reihenfolge: erst Priority, dann Nacharbeit vor neuer Arbeit, dann die Warteschlange in [#1405](https://github.com/admin/nixlab/issues/1405), dann die Issue-Nummer.
- WIP-Grenze: höchstens 10 Einträge `Agent = Kiro` in `In progress` + `PR open`; ein Eintrag mit `High` darf einen elften Platz nehmen. Einträge von Claude Code oder dem Nutzer und Einträge mit Status `Waiting` zählen nicht. Nacharbeit startet auch an der Grenze, weil sie keinen Eintrag hinzufügt.
- Beim Abholen setzt es `Step` und Status auf `In progress`. Ein Lauf bearbeitet ein Issue, in einem eigenen Worktree. Kiro erledigt sofort jeden Teil, den es kann; eine Frage hält nur den Teil auf, um den es geht.
- Der Worker kann das Projekt nicht schreiben: Er nennt die gewünschten Felder in einer Ergebnisdatei, der Dispatcher setzt sie und liest sie zurück (nie `Agent = Kiro`, nie einen Status).

Für die Dauer eines Laufs schalten beide Dispatcher [Clamshell](https://clamshell.dev/) scharf, wenn es aus ist, damit das Zuklappen des Deckels den Worker nicht anhält, und danach wieder ab; eine Sitzung, die jemand anderes scharf geschaltet hat, bleibt. Der Ausschalter und die Fehlerfälle stehen in [`scripts/kiro-dispatch/README.md`](https://github.com/admin/nixlab/blob/main/scripts/kiro-dispatch/README.md).

Zum Debuggen und Steuern des Dispatchers von gusto aus siehe [Dispatch-Mailbox](#dispatch-mailbox).

Der Claude-Worker ohne Chat (`kiro-dispatch --backend claude`, auf gusto) arbeitet genauso für Einträge mit `Agent = Claude worker`, mit einer Grenze von 1 eigenen Eintrag; solange der Modus in [#1405](https://github.com/admin/nixlab/issues/1405) `kiro-over-budget` ist, nimmt er auch Kiros `Ready`-Einträge.

### Modus

Wird bei einem Agenten die Kapazität knapp, übernimmt der andere bereite Arbeit, immer mit der Wahl des Nutzers bei jedem Wechsel. Der Modus ist die Zeile `Mode: normal | kiro-over-budget | claude-near-limit (date, …)` am Anfang von [#1405](https://github.com/admin/nixlab/issues/1405), nur von `/rebalance` geschrieben; eine Zeile, die älter als 2 Tage ist, gilt als `normal`.

- **`kiro-over-budget`** (Kiro über 100 % seiner Plan-Credits): bereite Kiro-Einträge können auf `Agent = Claude` gehen, und der Claude-Worker nimmt Kiros `Ready`-Einträge selbst. Kiros Dispatcher macht dann nur noch Nacharbeit. Nimmt der Nutzer die Überschreitung hin, steht `overage accepted` in der Zeile, und der Modus zählt als `normal`, bis Kiro wieder in seinem Plan liegt.
- **`claude-near-limit`** (Claude bei 80 % der Woche oder mehr, mehr als ein Tag bis zum Reset): Einträge, die nicht nur Claude kann, gehen zurück an Kiro. Gelten beide Modi, gewinnt `claude-near-limit`.
- **Startbedingung des Claude-Workers:** Ein Lauf beginnt nur, solange Claudes Wochenlimit in einer höchstens 6 h alten Messung unter 60 % liegt. Nur im Burn-Modus, einem lokalen Schalter auf gusto, den allein der Nutzer setzt, hat er kein WIP-Limit, startet unter 95 % und nimmt Kiros `Ready`-Einträge vom Ende der Warteschlange.

### Fragen

Kiro fragt den Nutzer nie direkt, in keinem Chat und nicht über `Agent = User`:

1. Ein Plan für eine große Änderung, ein unklarer Punkt oder jede andere Frage kommt als Kommentar ins Issue, die Fragen nummeriert, jede mit den Optionen, die Kiro sieht.
2. Der Eintrag geht auf `Agent = Claude, Step = Question`.
3. Claude Code bringt die Fragen zum Nutzer (auf Deutsch, Optionen 1a/1b) und schreibt die Antworten zurück ins Issue.
4. Es gibt zurück mit `Agent = Kiro` und `Step = Ready`, oder `In progress`, wenn die Arbeit schon begonnen hatte.

### Review und Nacharbeit

Mit offenem PR (Titel `Kiro: …`, `refs #n`, ein Abschnitt `## Claude steps`) steht der Eintrag auf `Agent = Claude, Step = PR open`. Claude Code prüft ihn zuerst (`/agent-review`), dann entscheidet der Nutzer:

- **Änderungen nötig:** Das Review kommt in den PR, der Eintrag zurück auf `Agent = Kiro, Step = PR open`. Der Dispatcher behandelt das als Nacharbeit: Er merget `origin/main` in den Branch des PRs, Kiro arbeitet die Kommentare auf diesem Branch ein und pusht ohne Force, und der Eintrag kehrt auf `Agent = Claude, Step = PR open` zurück.
- **PRs des Claude-Workers:** Titel `Claude worker: …`, Branch `claudew-*`, mit `refs #n` und `## Claude steps` wie bei Kiro. Sie werden mit `/agent-review --claude` geprüft; die Nacharbeit geht zurück auf `Agent = Claude worker, Step = PR open`.
- **Öffentliche Repos** (`public: true`): Kein PR nennt einen Agenten. Der Branch heißt `task-<n>-<slug>`, der Titel ist konventionell (`docs:`, `fix:`, `feat:`), und der Abschnitt heißt `## Maintainer steps` mit demselben Inhalt. Dispatcher, `/agent-inbox` und `/agent-review` finden diese PRs am Branch-Präfix und am Board-Eintrag, nicht am Titel.
- **Automatische Rückgaben:** Bevor der Nutzer einen PR sieht, gehen zwei Fälle ohne Rückfrage an den Worker zurück (nicht in öffentlichen Repos): ein PR mit Konflikt zu `main` (der Nacharbeitslauf merged `main`) und Punkte, die der Worker ändern muss, höchstens zweimal je PR; danach entscheidet der Nutzer.
- **Merge:** Der Nutzer merget. Sonst merget niemand, und kein Agent pusht nach `main`.

### Merge, Deploy und Prüfung

Nach dem Merge steht der Eintrag auf `Agent = Claude, Step = Deploy pending`, oder `Agent = User`, wo nur der Nutzer handeln kann (zum Beispiel `install.sh` auf dem Arbeits-Mac). Claude Code führt das Deploy aus (`just try-confirm`, `just mac-switch`) und die Schritte unter `## Claude steps`, dann `Step = Check pending`, bis die Funktion bestätigt ist. Erst dann bekommt das Issue den Status `Done` und wird geschlossen, mit einem Kommentar, der sagt, was geprüft wurde. Lässt sie sich noch nicht bestätigen, bleibt das Issue offen und hält die ausstehende Prüfung fest.

### Aufräumen

Am Ende eines Laufs entfernt der Dispatcher ohne Nachfrage nur, was dieser Lauf angelegt hat und nicht mehr braucht: seinen Worktree, sobald der Branch gepusht und der Baum sauber ist, und lokale Branches, die er angelegt hat und deren PR mit genau diesem Commit gemergt ist. Nie automatisch entfernt: nicht committete oder nicht gepushte Arbeit, alles auf Lab-Hosts, alles, was ein anderer Lauf oder eine andere Sitzung noch brauchen kann, und jedes endgültige Löschen. Das steht in Kiros Koordinations-Issue, [#1405](https://github.com/admin/nixlab/issues/1405); Claude Code prüft diese Liste zu Beginn jeder Sitzung und wöchentlich und fragt den Nutzer.

## Dispatch-Mailbox

Die Dispatch-Mailbox lässt Claude Code auf gusto den Zustand von `kiro-dispatch` lesen und den Dispatcher steuern, ohne dass du Logzeilen in einen Chat einfügst. Diese Seite erklärt, wofür sie da ist, in welche Richtung die Verbindung geht, welche Verben es gibt und wie sie abgesichert ist. Die vollständigen Verbtabellen und Befehle stehen in [`scripts/kiro-dispatch/README.md`](https://github.com/admin/nixlab/blob/main/scripts/kiro-dispatch/README.md); der Hintergrund ist [#1452](https://github.com/admin/nixlab/issues/1452). Zum Dispatcher selbst siehe [Übergabe zwischen den Agenten](#übergabe-zwischen-den-agenten).

### Richtung der Verbindung

Der Arbeits-Mac, auf dem `kiro-dispatch` läuft, öffnet keinen Port. Stattdessen verbindet sich ein launchd-Agent dort alle 60 Sekunden nach außen zu gusto, mit einem eigenen Schlüssel. Er holt die wartenden Anfragen ab, führt jede aus und lädt die Antworten hoch. Nichts auf gusto kann in den Arbeits-Mac hineingreifen.

1. Claude Code auf gusto legt mit `dispatch-ctl` eine Anfrage ab (nur eine lokale Datei).
2. Alle 60 Sekunden verbindet sich der Arbeits-Mac nach außen und fragt wartende Anfragen ab.
3. Er prüft jedes Verb erneut, führt es aus und lädt die Antwort hoch.
4. `dispatch-ctl` liest die Antwort aus den lokalen Dateien auf gusto.

Wie das Gate funktioniert das nur, solange beide Macs zu Hause sind. Schläft der Arbeits-Mac oder ist er unterwegs, bleibt eine Anfrage unbeantwortet und verfällt nach 10 Minuten.

### Lesen und steuern

Auf gusto nutzt Claude Code `dispatch-ctl`. Es berührt nur lokale Dateien in `$XDG_STATE_HOME/dispatch-mailbox/` und verbindet sich nie selbst irgendwohin. Jede Antwort sagt, wie alt sie ist.

- **Lese-Verben** (`dispatch-ctl ask …`): `log`, `grep`, `runs`, `run`, `status`, `health`, `worktrees`, `denials`, `usage` und `clamshell`. Sie liefern das Log des Dispatchers, die neuesten Läufe, den Zustand von launchd und Worker, den Zustand von Login und Token, die Worktrees der Repos, in denen Kiro arbeitet, die Sandbox-Verweigerungen eines Laufs Kiros Credits pro Issue und den Zustand von Clamshell. Angenommen werden nur feste Namen und Zahlen, nie ein Muster aus der Anfrage.
- **Steuer-Verben** (`dispatch-ctl send …`): `pause` und `resume` (ein pausierter Dispatcher startet nichts, ein laufender Worker wird fertig), `run-now` (jetzt ein Zyklus), `stop-run` (den laufenden Worker beenden), `retry <issue>` (ein Issue an Kiro zurückgeben) und `clean <worktree>` (einen fertigen Worktree entfernen, den der Dispatcher angelegt hat, nur wenn er sauber und gepusht ist). `clean` lehnt alles andere mit Begründung ab. `clamshell-arm` und `clamshell-disarm` schalten [Clamshell](https://clamshell.dev/) scharf oder ab, das den Arbeits-Mac bei geschlossenem Deckel wach hält.
- **Grenzen der Clamshell-Verben:** Sie wirken nur, solange der Arbeits-Mac wach und zu Hause ist; einen schlafenden Mac können sie nicht wecken. Nach `clamshell-disarm` bei geschlossenem Deckel kann der Mac einschlafen und lässt sich dann nicht mehr aus der Ferne scharf schalten.
- **Weitere Befehle:** `dispatch-ctl last` zeigt die Antwort auf die neueste Anfrage oder warum es keine gibt; `dispatch-ctl verbs` listet die Verben.

Exit-Code 0 heißt beantwortet, 1 abgelehnt oder auf dem Arbeits-Mac fehlgeschlagen, 2 noch keine Antwort, 64 falsche Benutzung. Gesteuert wird nur mit dem OK des Nutzers, wie bei den anderen Steuerwerkzeugen.

### Der Schlüssel und seine Grenzen

Die Mailbox hat einen eigenen Schlüssel, getrennt von den Schlüsseln des Agent-Gates. Es ist ein Secure-Enclave-Schlüssel auf dem Arbeits-Mac in einem eigenen Verzeichnis.

- **Erzwungener Befehl auf gusto:** Der Schlüssel kann genau ein Programm ausführen, den Mailbox-Handler. Der Handler kennt nur `poll` und `put <id>`, startet keine Shell und schreibt nur in sein eigenes Verzeichnis, jeweils eine Datei. Uploads sind in der Größe begrenzt, und nur eine Antwort in der bekannten Form auf eine wartende Anfrage wird gespeichert.
- **An beiden Enden geprüft:** Der Arbeits-Mac prüft jede Anfrage erneut gegen feste Verblisten, eine schlechte Anfrage von gusto bewirkt also nichts. Er begrenzt außerdem die Größe jeder Antwort und verwirft Logzeilen unbekannten Typs.
- **In der Worker-Sandbox unlesbar:** Die Sandbox des Kiro-Laufs ohne Chat verweigert das Lesen des Schlüsselverzeichnisses und kann die Pause-Markierung nicht schreiben. Ein Lauf kann also weder Steuerbefehle senden noch Antworten fälschen.

### Einrichtung

Auf dem Arbeits-Mac, nachdem der Schlüssel existiert und gusto seine öffentliche Hälfte hat (wie man den Schlüssel erzeugt, steht am Anfang des Skripts):

```sh
scripts/kiro-dispatch/install-mailbox.sh             # aus dem Haupt-Checkout
scripts/kiro-dispatch/install-mailbox.sh --print-plist
scripts/kiro-dispatch/install-mailbox.sh --uninstall
```

Das Skript installiert den launchd-Agenten `de.admin.dispatch-mailbox`. Sein Log liegt in `$XDG_STATE_HOME/kiro-dispatch/mailbox.log`. Die Seite von gusto ist in `hosts/gusto/dispatch-mailbox.nix` deklariert, das Paket mit `dispatch-ctl` heißt `dispatch-mailbox`.

## Offene Punkte

- [ ] NetBird-Provider: den Build aus PR #215 (IPv6-Overlay) wieder durch die Registry-Version ersetzen, sobald er veröffentlicht ist ([Exit-Nodes & IPv6](#provider-aus-pr-215))
- [ ] Home Assistant: prüfen, ob `trusted_proxies`/`trusted_networks` nur `192.0.2.0/24` kennen, und `2001:db8:203:0::/64` ergänzen (liegt nicht im Repo)
- [ ] Upstream-PRs im NetBird-Provider (#247 `direct_upstream`/Cluster-Targets, #248 `crowdsec_mode`); danach Proxy-Targets auf grammi auf `localhost` umstellen
- [ ] NetBird: Feature-Request für ICMP-Typen in Policies ([netbird#8447](https://github.com/netbirdio/netbird/discussions/8447)); bis dahin erlauben `icmp-own`/`icmp-foreign` alle ICMP-Typen statt nur Ping ([Wer erreicht die Server](#wer-erreicht-die-server))
- [ ] Grafana-Alerting (Kontaktpunkt fehlt noch) für SMART, fwupd, Paperless, NetBird Soll ≠ known, WLAN von ursalia (nicht verbunden, hängt auf 2,4 GHz, schwaches Signal)
- [ ] Update-Benachrichtigung für die von Hand gepinnten Inputs (NetBird, Pocket ID)
- [ ] Root-Passwörter deklarativ über sops
- [ ] Host-Liste an einer Stelle führen statt in `flake.nix`, den Tofu-Modulen und `justfile`
- [ ] gusto: nach dem ersten Switch prüfen, ob sich die NetBird-App selbst aktualisiert (oder dem Auto-Update im Dashboard folgt), und das abschalten, damit die Version nur aus `netbirdio-tap` kommt
- [ ] gusto: Standard-Git-Adresse `admin@homelab.example` statt `mail@personal.example`, zusammen mit einer neuen Ordnung von `~/Projects`
- [ ] Inventar: ein Feld für den DNS-Namen eines Geräts (arkkvm antwortet als `arkkvm01`, heute nur in seiner Notiz) und öffentliche Adressen der verwalteten Hosts – dann leitet `hosts/gusto/ssh.nix` seine Ausweichnamen daraus ab
- [ ] Doku-Site: `<link rel="alternate" type="text/markdown">` in jeder HTML-Seite, das auf ihre Markdown-Fassung zeigt (`docs/gen-llms.py`) – braucht einen Theme-Override, deshalb erst, wenn Zensical bei 1.0 ist
