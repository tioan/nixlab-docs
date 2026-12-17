# Rotate keys

What can be renewed how, and what to do afterwards. The recipes replace the old key at once – so commit and deploy right after.

| Key | Recipe | Afterwards | When |
| --- | --- | --- | --- |
| A host's NetBird setup key | `just netbird-key <host>` | deploy within 24 h | after a reinstall or lost client state |
| A host's deSEC token | `just desec-key <host>` | deploy at once, then `just desec-verify` | on suspicion, otherwise never |
| A host's GitHub deploy key | `just github-key <host>` | commit + deploy | on suspicion |
| Workstation commit signing key (1Password "nixlab commit signing") | new SSH key in 1Password, public half to `hosts/gusto/git-signing.pub` | commit, sign with the **old** key, deploy every host, then `just mac-switch` | on suspicion |
| ursalia's prebuild signing key | `just prebuild-signing-key` | commit, deploy every host before 01:30 | on suspicion |
| Tofu token for NetBird (service user `terraform`) | `just netbird-renew-token` | – | yearly |
| App secrets | `just secrets <host>` (see [Add secrets](secrets.md)) | deploy | on suspicion |

## SSH host key

The SSH host key is the host's identity and no longer has anything to do with sops (admin/nixlab#950): sops-nix reads no SSH keys (`sops.age.sshKeyPaths = [ ]`), and no age key is derived from them. A new host key therefore only means:

1. Put the new public key into `inventory.json`: `just inventory-collect --force <host>`.
2. Commit and deploy before the old key is gone – every host's known_hosts comes from the inventory. On gusto: `just mac-switch`.

## A host's age key (sops recipient)

A host's age key is post-quantum (`&<host>-pq`, `/var/lib/sops-nix/key.txt`, admin/nixlab#857) and independent of the SSH host key. To replace it:

1. Make a new `key.txt` on the host: delete the old file and activate (`modules/sops-age-pq.nix` makes a new one), or generate it on the workstation with `age-keygen -pq` and copy it to `/var/lib/sops-nix/key.txt` (mode 600, owner root). The recipient is in `/var/lib/sops-nix/key.txt.pub`.
2. Put the new recipient into `.sops.yaml` as `&<host>-pq`.
3. Re-encrypt the host's files (shared ones such as `secrets/nix-cache.yaml` included) with `admin-pq`: `sops updatekeys` and `sops rotate -i` (new data key).
4. Commit and deploy. `nix flake check` (`checks.inventory-sops`, `checks.sops-recipients`) fails until `.sops.yaml` and every file the host reads have the new key.

While the host runs with the old key and the files are still encrypted to it, it keeps decrypting; once re-keyed, the new `key.txt` must be on the host before the deploy, otherwise `sops-install-secrets` fails.

## After a rotation

- Delete old keys at the other end (GitHub, deSEC and NetBird are handled by the recipe through Tofu).
- `just docs` if names or procedures changed.

## Post-quantum keys

What changes if Ed25519 and P-256 have to go: [Post-quantum authentication: contingency plan](pq-auth-contingency.md).

Next: [Post-quantum authentication: contingency plan](pq-auth-contingency.md).
