# Neuen Host aufnehmen

Ein Host steht an mehreren Stellen im Repo, weil NixOS und OpenTofu bewusst keine gemeinsame Host-Liste haben (siehe [Was bewusst nicht verdrahtet ist](../explanation/nixos-opentofu.md#not-wired)). Diese Anleitung geht sie der Reihe nach durch.

## 1. Maschine bereitstellen

Gemietete VMs werden beim Anbieter von Hand angelegt; Bare Metal und die Hackspace-VM folgen den Installationsanleitungen unter `docs/install-*.md`. Am Ende steht ein NixOS mit SSH-Host-Key (der Identität des Hosts) und einem post-quanten-sicheren age-Schlüssel (`/var/lib/sops-nix/key.txt`, siehe Schritt 4); beide müssen vor der Installation feststehen und gehen etwa über `--extra-files` an nixos-anywhere.

## 2. Konfiguration anlegen

- `hosts/<host>/configuration.nix` und `hardware-configuration.nix` anlegen.
- Netz: die Links in `nixlab.networking.interfaces.<name>` beschreiben (statische Adressen und Gateways oder `dhcp.enable` und `acceptRA`), systemd-networkd richtet sie ein – siehe [Module](../../services/reference/modules.md) (`host-network.nix`, `networkd.nix`). `networking.useDHCP` aus der erzeugten `hardware-configuration.nix` entfernen oder beim `mkDefault` lassen; networkd schaltet es ab.
- In `flake.nix` unter `nixosConfigurations` eintragen: die Profile des Hosts mit ihren Namen aus `lib/hosts.nix` (`pulled`, `publicVm`, `services`, `homeNuc`, `docsSite`, aus den Dateien `profiles/pulled.nix`, `public-vm.nix`, … – `common` kommt immer dazu) und die Module, die nur er hat. `mkHost` hängt `hosts/<host>/configuration.nix` selbst an. Ein Profil, das der Host nicht importiert, bekommt einen Kommentar mit Begründung („importiert Profil X nicht, weil …“). Ein anderes nixpkgs liest ein Modul als `inputs.<pin>.legacyPackages.${system}`, nie als eigenes Argument und nie als Eintrag in `specialArgs`, auch nicht in dem eines Containers (`checks.no-pin-args`).

## 3. Überall eintragen, wo Hosts aufgezählt sind

| Datei | Eintrag |
| --- | --- |
| `flake.nix` | `nixosConfigurations.<host>` (Profile und eigene Module) |
| `inventory.json` | `hosts.<host>` mit `"managed": true` – Art, Site, Owner, Entsperren (siehe [Inventar](../reference/inventory.md)) |
| `lib/host-roles.json` | nicht von Hand: `just host-roles` erzeugt sie aus den Konfigurationen, `checks.host-roles` schlägt fehl, solange sie veraltet ist. Daraus lesen das `justfile` (`hosts` für Pull-, `push_hosts` für Push-Hosts, `maintenance_hosts` für Hosts mit `services.maintenanceMode.enable`), `terraform/netbird` (ein Setup-Key pro Host, Exit-Nodes, Namen nur im Mesh) und `terraform/github` (ein Deploy-Key pro Host). Ein Push-Host braucht außerdem ein Ziel mit Zeitfenster in `hosts/ursalia/push-deploy.nix` (`checks.push-targets`). Die NetBird-Gruppe ist `servers`; ein Host, der nicht dazugehört, setzt `services.netbirdMesh.setupKeyGroup` in seiner Konfiguration. Einen Deploy-Key bekommt ein Host, dessen Konfiguration das sops-Secret `github_deploy_key` liest (Profil `pulled` über `modules/deploy.nix`); Schreibrecht nur mit `services.gitDeploy.prebuild.enable` (pusht `flake.lock`), sonst nur lesend. |
| `terraform/desec-tokens`, `terraform/desec-remote` | nicht von Hand: einen deSEC-Token bekommt jeder Host mit Namen in `acme-names.json` (`just desec-names`). Er wird auf `lab.publicAddress` gepinnt (`just public-addresses`); ungepinnt nur, wenn die Leitung seiner Site in `inventory.json` keine statische Adresse hat (ursalia, zorlock: `home`). Ein Host ohne beides lässt `just desec-plan` fehlschlagen. |

## 4. sops-Empfänger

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

## 5. Schlüssel und Tokens erzeugen

| Rezept | Ergebnis | Hinweis |
| --- | --- | --- |
| `just netbird-key <host>` | `hosts/<host>/netbird.yaml` | Einmal-Setup-Key, **24 h gültig** – direkt danach deployen; vorher `just host-roles`, sonst kennt Tofu den Host nicht |
| `just desec-key <host>` | `hosts/<host>/desec.yaml` | nur für Hosts mit eigenen Zertifikaten |
| `just github-key <host>` | `hosts/<host>/github.yaml` + `github-deploy.pub` | nur für Pull-Hosts; vorher `just host-roles`, sonst kennt Tofu den Host nicht |

Rezepte, die sops brauchen, nehmen den Workstation-Key (`workstation-pq`) aus 1Password (auf gusto von home-manager eingerichtet, siehe [just-Rezepte](../../operate/reference/recipes.md)).

## 6. Deployen und prüfen

- Erster Deploy innerhalb von 24 h nach `netbird-key`. Der Host registriert sich beim Start selbst im Mesh; Tofu findet ihn über `data "netbird_peer"` am Namen.
- `just host-roles` und `just topology` ausführen und das Ergebnis committen – sonst schlägt `nix flake check` fehl.
- `just inventory-collect` (Host-Key, Interfaces), `network`/`ipv4` von Hand ergänzen, dann `just inventory-test`; auf gusto `just mac-switch` (dessen known_hosts kommt aus dem Inventar) – ein neuer verwalteter Host bekommt dort auch automatisch seinen SSH-Block, dazu `hosts/gusto/ssh/<host>.homelab.example.pub`.
- App-Secrets erst eintragen, wenn der Host läuft: [Secrets eintragen](../../secrets/how-to/secrets.md).
- Doku nachziehen: [Hosts & Rollen](../reference/hosts.md), [Services](../../services/reference/services.md).

Weiter mit: [Für aarch64-linux bauen](aarch64-builds.md).
