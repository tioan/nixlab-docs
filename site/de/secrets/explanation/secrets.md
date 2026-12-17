# Secrets (sops-nix, age)

Jede Host-Datei ist für genau zwei Empfänger verschlüsselt: den post-quanten-sicheren age-Key des Hosts (`&<host>-pq`, `/var/lib/sops-nix/key.txt`) und den Recovery-Key `admin-pq` (1Password und eine Papierkopie offline). Das MacBook kann Host-Secrets also nicht lesen – `just secrets <host>` editiert sie auf dem Host und holt das Ergebnis zurück. Verschlüsseln für einen Host geht dagegen überall (nur der öffentliche Key ist nötig); genau das nutzen `netbird-key` und `desec-key`.

| Datei | Empfänger | Inhalt |
| --- | --- | --- |
| `hosts/<host>/secrets.yaml` | Host + admin | Deploy-Key, App-Passwörter, OIDC-Clients, restic |
| `hosts/<host>/netbird.yaml` | Host + admin | NetBird-Setup-Key (von Tofu) |
| `hosts/<host>/desec.yaml` | Host + admin | deSEC-Token (von Tofu) |
| `hosts/<host>/github.yaml` | Host + admin | GitHub-Deploy-Key (von `just github-key`) |
| `hosts/<host>/waf.yaml` | Host + admin | Schlüssel des WAF-Bouncers (von `just waf-key`, siehe [WAF](../../network/explanation/waf.md)) |
| `terraform/*/secrets.yaml` | workstation + admin | API-Tokens für die Provider |

Die Workstation entschlüsselt mit einem post-quanten-sicheren age-Schlüssel (`workstation-pq`, #857, #950): Solange der YubiKey steckt, entschlüsselt dessen PIV-Schlüssel (ein Antippen gilt 15 s, keine PIN) die verschlüsselte Schlüsseldatei, sonst kommt der Schlüssel aus 1Password; `SOPS_AGE_KEY_CMD` (`sops-age-key`) wählt den Weg, und der Schlüssel liegt nie im Klartext als Datei vor (admin/nixlab#651). `env.sh` in jedem Tofu-Modul entschlüsselt die Tokens in nicht exportierte Variablen der Shell des jeweiligen Rezepts: Nur der `tofu`-Prozess bekommt sie in seine Umgebung (`tf_env` und `tf_tofu` in `terraform/lib.sh`) und von ihm die Provider-Plugins des Moduls – nicht `jq`, `curl`, `git`, `ssh` oder `sops`, die das Rezept ebenfalls aufruft (admin/nixlab#474). Kein Modul hat einen `local-exec`-Provisioner oder eine `external`- oder `http`-Datenquelle, die sie weiterreichen würde.

Weiter mit: [Dienste](../../services/index.md).
