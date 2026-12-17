# Schlüssel rotieren

Was sich wie erneuern lässt und was danach zu tun ist. Die Rezepte ersetzen den alten Schlüssel jeweils sofort – deshalb direkt danach committen und deployen.

| Schlüssel | Rezept | Danach | Wann |
| --- | --- | --- | --- |
| NetBird-Setup-Key eines Hosts | `just netbird-key <host>` | Deploy innerhalb von 24 h | bei Neuinstallation oder verlorenem Client-State |
| deSEC-Token eines Hosts | `just desec-key <host>` | sofort deployen, dann `just desec-verify` | bei Verdacht, sonst nie |
| GitHub-Deploy-Key eines Hosts | `just github-key <host>` | commit + deploy | bei Verdacht |
| Signaturschlüssel der Workstation (1Password „nixlab commit signing“) | neuer SSH-Schlüssel in 1Password, öffentlicher Teil nach `hosts/gusto/git-signing.pub` | committen, mit dem **alten** Schlüssel signieren, alle Hosts deployen, dann `just mac-switch` | bei Verdacht |
| Prebuild-Signaturschlüssel von ursalia | `just prebuild-signing-key` | committen, alle Hosts vor 01:30 deployen | bei Verdacht |
| Tofu-Token für NetBird (Service-User `terraform`) | `just netbird-renew-token` | – | jährlich |
| App-Secrets | `just secrets <host>` (siehe [Secrets eintragen](secrets.md)) | deploy | bei Verdacht |

## SSH-Host-Key

Der SSH-Host-Key ist die Identität des Hosts und hat mit sops nichts mehr zu tun (admin/nixlab#950): sops-nix liest keine SSH-Schlüssel (`sops.age.sshKeyPaths = [ ]`), kein age-Schlüssel wird mehr daraus abgeleitet. Ein neuer Host-Key heißt deshalb nur:

1. Den neuen öffentlichen Key in `inventory.json` übernehmen: `just inventory-collect --force <host>`.
2. Committen und deployen, bevor der alte Key verschwindet – die known_hosts aller Hosts kommt aus dem Inventar. Auf gusto: `just mac-switch`.

## age-Schlüssel eines Hosts (sops-Empfänger)

Der age-Schlüssel eines Hosts ist post-quanten-sicher (`&<host>-pq`, `/var/lib/sops-nix/key.txt`, admin/nixlab#857) und unabhängig vom SSH-Host-Key. Ersetzen:

1. Neues `key.txt` auf dem Host anlegen: die alte Datei löschen und aktivieren (`modules/sops-age-pq.nix` macht ein neues), oder auf der Workstation mit `age-keygen -pq` erzeugen und nach `/var/lib/sops-nix/key.txt` kopieren (Modus 600, Eigentümer root). Der Empfänger steht in `/var/lib/sops-nix/key.txt.pub`.
2. Den neuen Empfänger als `&<host>-pq` in `.sops.yaml` eintragen.
3. Die Dateien des Hosts (auch gemeinsame wie `secrets/nix-cache.yaml`) mit `admin-pq` neu verschlüsseln: `sops updatekeys` und `sops rotate -i` (neuer Datenschlüssel).
4. Committen und deployen. `nix flake check` (`checks.inventory-sops`, `checks.sops-recipients`) schlägt fehl, bis `.sops.yaml` und jede Datei, die der Host liest, den neuen Schlüssel haben.

Solange der Host mit dem alten Schlüssel läuft und die Dateien noch für ihn verschlüsselt sind, entschlüsselt er weiter; nach dem Umschlüsseln braucht er den neuen `key.txt` vor dem Deploy, sonst scheitert `sops-install-secrets`.

## Nach einer Rotation

- Alte Schlüssel beim Gegenüber löschen (GitHub, deSEC und NetBird erledigt das Rezept per Tofu).
- `just docs`, falls sich Namen oder Abläufe geändert haben.

## Post-Quanten-Schlüssel

Was sich ändert, falls Ed25519 und P-256 weichen müssen: [Post-Quanten-Authentisierung: Notfallplan](pq-auth-contingency.md).

Weiter mit: [Post-Quanten-Authentisierung: Notfallplan](pq-auth-contingency.md).
