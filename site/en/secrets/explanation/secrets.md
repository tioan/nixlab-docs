# Secrets (sops-nix, age)

Every host file is encrypted for exactly two recipients: the host's post-quantum age key (`&<host>-pq`, `/var/lib/sops-nix/key.txt`) and the recovery key `admin-pq` (1Password plus an offline paper copy). So the MacBook cannot read host secrets – `just secrets <host>` edits them on the host and fetches the result back. Encrypting for a host, on the other hand, works anywhere (only the public key is needed); that is exactly what `netbird-key` and `desec-key` use.

| File | Recipients | Contents |
| --- | --- | --- |
| `hosts/<host>/secrets.yaml` | host + admin | Deploy key, app passwords, OIDC clients, restic |
| `hosts/<host>/netbird.yaml` | host + admin | NetBird setup key (from Tofu) |
| `hosts/<host>/desec.yaml` | host + admin | deSEC token (from Tofu) |
| `hosts/<host>/github.yaml` | host + admin | GitHub deploy key (from `just github-key`) |
| `hosts/<host>/waf.yaml` | host + admin | the WAF bouncer's key (from `just waf-key`, see [WAF](../../network/explanation/waf.md)) |
| `terraform/*/secrets.yaml` | workstation + admin | API tokens for the providers |

The workstation decrypts with a post-quantum age key (`workstation-pq`, #857, #950): while the YubiKey is plugged in, its PIV key decrypts the encrypted key file (a touch covers 15 s, no PIN), otherwise the key comes from 1Password; `SOPS_AGE_KEY_CMD` (`sops-age-key`) picks the way, and the key is never a plain-text file (admin/nixlab#651). `env.sh` in each Tofu module decrypts the tokens into unexported variables of the respective recipe's shell: only the `tofu` process gets them in its environment (`tf_env` and `tf_tofu` in `terraform/lib.sh`), and from it the module's provider plugins - not `jq`, `curl`, `git`, `ssh` or `sops`, which the recipe also runs (admin/nixlab#474). No module has a `local-exec` provisioner or an `external` or `http` data source that would pass them on.

Next: [Services](../../services/index.md).
