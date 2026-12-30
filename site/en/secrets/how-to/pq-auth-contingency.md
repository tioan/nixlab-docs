# Post-quantum authentication: contingency plan

What to do with the lab's **authentication** keys (SSH user and host keys, git signing, deploy keys, NetBird peer auth) if attacks on Ed25519 and P-256 become practical. Nothing here is switched on; it is the plan for the day it is needed ([#857](https://github.com/admin/nixlab/issues/857), step 6).

Key exchange is already post-quantum everywhere for SSH (#858, #861, #862). Authentication is different: a broken signature only enables **live** attacks (impersonating a host or a user while the attacker is on the path), nothing recorded today becomes readable later. That is why the lab keeps its classical keys and the YubiKey for now and only prepares this plan.

## Where things stand (2026-12-06)

- **OpenSSH 10.6** has the hybrid signature type `ssh-mldsa44-ed25519` enabled by default, for user keys and host keys, but with the lowest preference ([release notes 10.6](https://www.openssh.org/txt/release-10.6), [`myproposal.h`](https://github.com/openssh/openssh-portable/blob/V_10_6_P1/myproposal.h)). Generated with `ssh-keygen -t mldsa44-ed25519`. Certificates are `ssh-mldsa44-ed25519-cert`; a CA of that type needs 10.6p2. ssh-agent handles it. Both ends need 10.6. A hybrid key stays secure as long as **either** ML-DSA-44 or Ed25519 holds.
- **After 10.6** (checked 2026-12-27 against `master` [`01365dfb9`](https://github.com/openssh/openssh-portable/commit/01365dfb9), in no release yet): a second hybrid type, `ssh-mldsa87-p384` (ML-DSA-87 with ECDSA P-384), was added ([commit fc6f265](https://github.com/openssh/openssh-portable/commit/fc6f265)) and has been enabled by default since 2026-12-07, after `ssh-mldsa44-ed25519` ([commit acb3503](https://github.com/openssh/openssh-portable/commit/acb35033d)). The default signature preference now starts with the two hybrid types, followed by ECDSA P-384 ([commit 310181f](https://github.com/openssh/openssh-portable/commit/310181f85)).
- **No hardware token can hold it.** OpenSSH has no `-sk` (FIDO) variant and its PKCS#11 code only does RSA, ECDSA and EdDSA. Yubico runs a PQC beta on new hardware, "not production use", no date, nothing about SSH; a YubiKey 5 cannot be upgraded ([Yubico](https://www.yubico.com/pqc-beta-program/)).
- **1Password's agent** knows only Ed25519 and RSA ([1Password](https://www.1password.dev/ssh/manage-keys/)); a [feature request](https://www.1password.community/developers-69/feature-request-post-quantum-ssh-key-support-ml-dsa-26388) has no answer. Secretive neither ([#816](https://github.com/maxgoedjen/secretive/issues/816)).
- **YubiKey PIV RSA-3072/4096**: needs firmware 5.7+ (ours is 5.8) and yubico-piv-tool 2.5+ ([Yubico PIV](https://docs.yubico.com/hardware/yubikey/yk-tech-manual/yk5-apps-piv.html)); nixpkgs ships `libykcs11.dylib` on darwin. RSA-3072 counts only as a stopgap. Untested here: `rsa-sha2-512` end to end through ykcs11, and nixpkgs' ssh-agent refuses a provider from the nix store unless it is allowed with `-P` ([ssh-agent(1)](https://man.openbsd.org/ssh-agent.1)).
- **git SSH signing** with the hybrid key works (`ssh-keygen -Y sign`, also through the agent; `git log --show-signature` shows "Good … MLDSA44-ED25519"), as long as `gpg.ssh.program` is not 1Password's `op-ssh-sign`.
- **GitHub** accepts only RSA, ECDSA and Ed25519 ([docs](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/checking-for-existing-ssh-keys), [discussion](https://github.com/orgs/community/discussions/214640)); new RSA keys need ≥ 3072 bits ([changelog](https://github.blog/changelog/2026-09-22-security-improvements-for-ssh)). Its key exchange is already `mlkem768x25519-sha256`.
- **NetBird** peer auth (#841) signs with Ed25519 only. Go has `crypto/mldsa` since 1.27 and `x/crypto/ssh` the hybrid type since v0.60.0, but NetBird is still on Go 1.26 ([go.mod](https://github.com/netbirdio/netbird/blob/main/go.mod)).
- **Apple's OpenSSH** (`/usr/bin/ssh`, sshd on zorlock and gusto) is 10.5p1: no hybrid keys until macOS ships 10.6.
- The NixOS hosts run 26.11 with `hostKeys` RSA-4096 + Ed25519; the RSA host key exists but is not in `inventory.json`.
- Filippo Valsorda's follow-up to [What to Make of the NSA Advisory](https://words.filippo.io/nsa-advisory/) is not out yet.

## Stages and triggers { #triggers }

| Stage | What happens | Trigger (any one) |
| --- | --- | --- |
| **0 Watch** (now) | nothing; re-check the sources above when one of them moves | – |
| **1 Prepare** | new keys are **added** next to the old ones; nothing is preferred or removed | a credible publication of a classical attack on 256-bit curves; Filippo's follow-up recommending a concrete move for authentication; NSA, BSI or NIST setting a date to retire Ed25519/P-256 for signatures |
| **2 Switch** | the new keys are **preferred**, then the classical ones **removed** | a demonstrated key recovery for Ed25519 or P-256, or an attack priced within reach of more than a nation state |
| (upgrade) | hardware-backed PQ keys replace file keys | a YubiKey (or other token) with ML-DSA for SSH in production, 1Password supporting the hybrid type, GitHub accepting it |

Stage 1 is cheap and fully reversible; it can also be done without a trigger once the rehearsal (below) has passed.

## Per key class { #keys }

Order: host keys before user keys (clients must know a host's new key before they prefer it), the signer list before signing keys, GitHub last (it cannot take the target type).

### 1. SSH host keys and known_hosts

Target: `ssh-mldsa44-ed25519`; stopgap: the existing RSA-4096 host key.

1. **Stage 1:** add `{ type = "mldsa44-ed25519"; path = "/etc/ssh/ssh_host_mldsa44_ed25519_key"; }` to `services.openssh.hostKeys` in `modules/ssh.nix` (NixOS 26.11 has it in the default list; 26.05 does not). Deploy; sshd generates the key on start.
2. `just inventory-collect --force <host>` puts the second key into `sshHostKeys`; `profiles/known-hosts.nix` hands both to every host. Deploy every host and `just mac-switch` before step 3.
3. **Stage 2:** clients prefer it: `HostKeyAlgorithms ^ssh-mldsa44-ed25519` in gusto's final `Host *` (`hosts/gusto/ssh.nix`) and in `programs.ssh.extraConfig` for the deploy and push units. Later drop Ed25519 from the clients' `HostKeyAlgorithms`.
4. **Keep the Ed25519 host key file** as the host's identity (`inventory.json`, known_hosts); it has nothing to do with sops any more, which uses only the PQ age keys (`sops.age.sshKeyPaths = [ ]` in `profiles/common.nix`, #950, see [Rotate keys](key-rotation.md)). Removing it from sshd and from the inventory are separate steps.
5. **OpenWrt** (gruffi, switches, APs; OpenSSH 10.6p2): `ssh-keygen -t mldsa44-ed25519 -f /etc/ssh/ssh_host_mldsa44_ed25519_key -N ''`, a `HostKey` line in the sshd config (`openwrt/*/gen-files.sh` for new images), reload with `kill -HUP` – never `init.d/sshd restart` over SSH.
6. **macOS hosts** (zorlock): wait for Apple's OpenSSH 10.6, or run nixpkgs' sshd there. Until then RSA via `HostKeyAlgorithms ^rsa-sha2-512` after adding the RSA host key to the inventory.
7. **initrd sshd** on remote-collector (`hosts/remote-collector/initrd-ssh.nix`): second `hostKeys` entry, only used for unlocking – last.
8. **GitHub's host keys** are out of our hands; with PQ key exchange only a live man in the middle could use a broken one.

Way back: remove the client preference (one line), redeploy. The old key never left.

### 2. User SSH keys (gusto → lab)

Target: **two keys per login** – the YubiKey's FIDO key (possession, touch) **and** an `ssh-mldsa44-ed25519` file key (post-quantum). sshd requires both with `AuthenticationMethods publickey,publickey` ([sshd_config(5)](https://man.openbsd.org/sshd_config.5)); a login with one key alone fails. That keeps the hardware factor, which a file key alone would lose.

1. **Stage 1:** one hybrid key per target, generated on gusto with a passphrase (`ssh-keygen -t mldsa44-ed25519 -f ~/.ssh/pq/<target>`), the private half backed up in 1Password as a document (not as an SSH item, which it cannot hold). Loaded into nixpkgs' `ssh-agent`, not 1Password's.
2. Add the public half to the host's `openssh.authorizedKeys.keys` (next to `adminKeys`) and deploy. Nothing changes yet: either key alone still logs in.
3. In `hosts/gusto/ssh.nix` the YubiKey `Match` blocks (`ykBlocks`) get the hybrid key as a second `IdentityFile`; `IdentityAgent none` must then become the nixpkgs agent socket, since the hybrid key is not in 1Password.
4. **Stage 2:** `AuthenticationMethods publickey,publickey` in `modules/ssh.nix` – first only inside the mesh `Match LocalAddress` block (root), then for admin. From then on the 1Password Ed25519 key is no fallback any more; the fallback is the hybrid key plus 1Password's key, still two keys.
5. **Stopgap if the hybrid type misbehaves:** YubiKey PIV RSA-3072 through `libykcs11` (`ssh-agent -P '/nix/store/*'`, `ssh-add -s`), tested on tummi first.

Way back: drop `AuthenticationMethods` (one line), deploy. Keys stay authorized.

### 3. GitHub (git over SSH, the hosts' deploy keys)

Target: RSA-4096 until GitHub accepts the hybrid type.

- gusto's `github.com` key: an RSA-4096 key in 1Password (it supports RSA 4096) or on the YubiKey's PIV, added to the account next to the Ed25519 one; `IdentityFile` in `hosts/gusto/ssh.nix`.
- Deploy keys of the hosts' `/etc/nixos` checkouts: `just github-key <host>` with `-t rsa -b 4096` instead of `-t ed25519` (`just/tofu.just`). Low priority: they are read-only, and git-deploy checks every commit's signature anyway.

Way back: the Ed25519 keys stay registered until stage 2 ends.

### 4. Git signing

Target: `ssh-mldsa44-ed25519` file key, signing through `ssh-keygen -Y` (git's default `gpg.ssh.program`), not `op-ssh-sign`.

1. New key on gusto, public half to `hosts/gusto/git-signing-pq.pub`, entry `admin-pq` under `trusted` in `git-signers.nix`.
2. Deploy every host (and `just mac-switch`) **before** the key signs a commit on main – a host with the old list refuses the new signature (same rule as in [Rotate keys](key-rotation.md)). Every host runs OpenSSH 10.6p2, so its `ssh-keygen -Y verify` knows the type.
3. Switch `user.signingKey` and the signing program in `hosts/gusto/home.nix`; the YubiKey `git-signing` key and the 1Password key stay in the list until stage 2.
4. ursalia's prebuild key: `just prebuild-signing-key` with `-t mldsa44-ed25519` (`just/secrets.just`), deploy every host before 01:30.
5. Consequence: GitHub shows these commits as "Unverified". The lab does not rely on that badge.

Way back: `user.signingKey` back to the old key; the list keeps both.

### 5. Other deploy and service keys

- ursalia's push keys to cuckoosegg and remote-collector (`just/secrets.just`, push deploy): `-t mldsa44-ed25519`, then redeploy the target before ursalia uses the new key.
- Agent gate keys (`agent-read`, `agent-test`, held in 1Password): move to hybrid file keys like the user keys.
- The agent-test VMs' throwaway keys (the `agent-test` module of the input `nixos-agent-gate`): change the type; no rollout needed.

### 6. NetBird peer-auth signing key (#841)

Ed25519 only upstream; there is nothing to switch. A broken key would let an attacker impersonate peers to Signal and Relay – the same as today's shared relay secret – while the tunnel itself (WireGuard, X25519) is the bigger gap anyway (#857 step 4). Action: once NetBird moves to Go ≥ 1.27, ask upstream for ML-DSA tokens; `NB_PEER_AUTH_PUBLIC_KEYS` already takes a list, so a later rotation can run old and new keys side by side.

## Rehearsal { #rehearsal }

Before stage 1 is needed, rehearse it once on **tummi** (runs the agent tests already, exposes nothing) with the dead-man switch from [Test a branch](../../operate/how-to/try-branch.md#confirm):

1. Branch with: the hybrid host key in `hostKeys`, a hybrid user key in tummi's `authorizedKeys`, and `AuthenticationMethods publickey,publickey` for the mesh `Match` block.
2. `just try-confirm tummi 10` – if the new login does not work, do not answer `y`: tummi switches back on its own at the deadline.
3. Check from gusto: `ssh -o HostKeyAlgorithms=ssh-mldsa44-ed25519 -v root@tummi.peer.homelab.example true` (host key), a login with only the YubiKey (must fail), with both keys (must succeed), and a commit signed with the hybrid key verified by tummi's `ssh-keygen -Y verify` against the new signer list.
4. Then the PIV RSA-3072 path once, in the same way.
5. Undo with `just release tummi && just deploy tummi`, write the result into #857.

## Way back in general

Every stage only adds or prefers; nothing is deleted before stage 2 is finished and has run for a while. Rolling back means removing one preference line (`HostKeyAlgorithms`, `AuthenticationMethods`, `user.signingKey`) and deploying. Keys removed in stage 2 stay in 1Password (private halves) and in git history (public halves).

Next: [Secrets (sops-nix, age)](../explanation/secrets.md).
