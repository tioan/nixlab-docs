# Post-Quanten-Authentisierung: Notfallplan

Was mit den **Anmelde- und Signaturschlüsseln** des Labs passiert (SSH-Nutzer- und Host-Schlüssel, Git-Signaturen, Deploy-Schlüssel, NetBird-Peer-Auth), falls Angriffe auf Ed25519 und P-256 praktisch werden. Nichts davon ist eingeschaltet; es ist der Plan für den Tag, an dem er gebraucht wird ([#857](https://github.com/admin/nixlab/issues/857), Punkt 6).

Der Schlüsseltausch ist bei SSH schon überall post-quanten-sicher (#858, #861, #862). Bei der Authentisierung liegt es anders: Eine gebrochene Signatur ermöglicht nur **Live**-Angriffe (sich als Host oder Nutzer ausgeben, während der Angreifer auf dem Weg sitzt); nichts, was heute mitgeschnitten wird, wird später lesbar. Deshalb behält das Lab vorerst seine klassischen Schlüssel und den YubiKey und bereitet nur diesen Plan vor.

## Stand (06.12.2026)

- **OpenSSH 10.6** hat den hybriden Signaturtyp `ssh-mldsa44-ed25519` standardmäßig eingeschaltet, für Nutzer- und Host-Schlüssel, aber mit der niedrigsten Präferenz ([Release-Notes 10.6](https://www.openssh.org/txt/release-10.6), [`myproposal.h`](https://github.com/openssh/openssh-portable/blob/V_10_6_P1/myproposal.h)). Erzeugen mit `ssh-keygen -t mldsa44-ed25519`. Zertifikate heißen `ssh-mldsa44-ed25519-cert`; eine CA dieses Typs braucht 10.6p2. ssh-agent kann ihn. Beide Seiten brauchen 10.6. Ein Hybrid-Schlüssel bleibt sicher, solange **eines** von ML-DSA-44 und Ed25519 hält.
- **Nach 10.6** (geprüft am 27.12.2026 gegen `master` [`01365dfb9`](https://github.com/openssh/openssh-portable/commit/01365dfb9), noch in keinem Release): Ein zweiter Hybrid-Typ, `ssh-mldsa87-p384` (ML-DSA-87 mit ECDSA P-384), ist dazugekommen ([Commit fc6f265](https://github.com/openssh/openssh-portable/commit/fc6f265)) und seit dem 07.12.2026 standardmäßig eingeschaltet, hinter `ssh-mldsa44-ed25519` ([Commit acb3503](https://github.com/openssh/openssh-portable/commit/acb35033d)). Die Standard-Präferenz für Signaturen beginnt jetzt mit den beiden Hybrid-Typen, dann folgt ECDSA P-384 ([Commit 310181f](https://github.com/openssh/openssh-portable/commit/310181f85)).
- **Kein Hardware-Token kann ihn halten.** OpenSSH hat keine `-sk`-Variante (FIDO), und sein PKCS#11-Code kann nur RSA, ECDSA und EdDSA. Yubico hat eine PQC-Beta auf neuer Hardware, „not production use“, ohne Termin, ohne Aussage zu SSH; ein YubiKey 5 lässt sich nicht nachrüsten ([Yubico](https://www.yubico.com/pqc-beta-program/)).
- **Der Agent von 1Password** kennt nur Ed25519 und RSA ([1Password](https://www.1password.dev/ssh/manage-keys/)); ein [Feature-Request](https://www.1password.community/developers-69/feature-request-post-quantum-ssh-key-support-ml-dsa-26388) ist unbeantwortet. Secretive ebenso wenig ([#816](https://github.com/maxgoedjen/secretive/issues/816)).
- **YubiKey-PIV mit RSA-3072/4096**: braucht Firmware 5.7+ (unserer hat 5.8) und yubico-piv-tool 2.5+ ([Yubico PIV](https://docs.yubico.com/hardware/yubikey/yk-tech-manual/yk5-apps-piv.html)); nixpkgs liefert `libykcs11.dylib` auch für darwin. RSA-3072 gilt nur als Übergang. Hier nicht getestet: `rsa-sha2-512` durchgängig über ykcs11, und der ssh-agent aus nixpkgs lehnt eine Bibliothek aus dem nix store ab, solange sie nicht mit `-P` erlaubt ist ([ssh-agent(1)](https://man.openbsd.org/ssh-agent.1)).
- **Git-SSH-Signaturen** mit dem Hybrid-Schlüssel funktionieren (`ssh-keygen -Y sign`, auch über den Agent; `git log --show-signature` zeigt „Good … MLDSA44-ED25519“), solange `gpg.ssh.program` nicht `op-ssh-sign` von 1Password ist.
- **GitHub** nimmt nur RSA, ECDSA und Ed25519 an ([Doku](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/checking-for-existing-ssh-keys), [Discussion](https://github.com/orgs/community/discussions/214640)); neue RSA-Schlüssel brauchen ≥ 3072 Bit ([Changelog](https://github.blog/changelog/2026-09-22-security-improvements-for-ssh)). Der Schlüsseltausch dort ist schon `mlkem768x25519-sha256`.
- **NetBird**-Peer-Auth (#841) signiert nur mit Ed25519. Go hat `crypto/mldsa` seit 1.27 und `x/crypto/ssh` den Hybrid-Typ seit v0.60.0, NetBird ist aber noch auf Go 1.26 ([go.mod](https://github.com/netbirdio/netbird/blob/main/go.mod)).
- **Apples OpenSSH** (`/usr/bin/ssh`, sshd auf zorlock und gusto) ist 10.5p1: keine Hybrid-Schlüssel, bis macOS 10.6 ausliefert.
- Die NixOS-Hosts laufen auf 26.11 mit `hostKeys` RSA-4096 + Ed25519; den RSA-Host-Schlüssel gibt es, er steht aber nicht in `inventory.json`.
- Filippo Valsordas Folgebeitrag zu [What to Make of the NSA Advisory](https://words.filippo.io/nsa-advisory/) ist noch nicht erschienen.

## Stufen und Auslöser { #triggers }

| Stufe | Was passiert | Auslöser (einer genügt) |
| --- | --- | --- |
| **0 Beobachten** (jetzt) | nichts; die Quellen oben neu prüfen, wenn sich eine bewegt | – |
| **1 Vorbereiten** | neue Schlüssel kommen **dazu**; nichts wird bevorzugt oder entfernt | eine glaubwürdige Veröffentlichung eines klassischen Angriffs auf 256-Bit-Kurven; Filippos Folgebeitrag mit einer konkreten Empfehlung für die Authentisierung; NSA, BSI oder NIST setzen ein Datum für das Ende von Ed25519/P-256 bei Signaturen |
| **2 Umschalten** | die neuen Schlüssel werden **bevorzugt**, danach die klassischen **entfernt** | ein vorgeführtes Wiederherstellen eines Ed25519- oder P-256-Schlüssels, oder ein Angriff, der nicht mehr nur für Staaten bezahlbar ist |
| (Upgrade) | hardwaregestützte PQ-Schlüssel ersetzen die Datei-Schlüssel | ein YubiKey (oder anderer Token) mit ML-DSA für SSH in Produktion, 1Password mit dem Hybrid-Typ, GitHub nimmt ihn an |

Stufe 1 ist billig und vollständig umkehrbar; sie geht auch ohne Auslöser, sobald die Probe (unten) bestanden ist.

## Pro Schlüsselklasse { #keys }

Reihenfolge: Host-Schlüssel vor Nutzerschlüsseln (Clients müssen den neuen Schlüssel eines Hosts kennen, bevor sie ihn bevorzugen), die Signer-Liste vor den Signaturschlüsseln, GitHub zuletzt (es kann den Zieltyp nicht).

### 1. SSH-Host-Schlüssel und known_hosts

Ziel: `ssh-mldsa44-ed25519`; Übergang: der vorhandene RSA-4096-Host-Schlüssel.

1. **Stufe 1:** `{ type = "mldsa44-ed25519"; path = "/etc/ssh/ssh_host_mldsa44_ed25519_key"; }` zu `services.openssh.hostKeys` in `modules/ssh.nix` hinzufügen (NixOS 26.11 hat ihn in der Standardliste, 26.05 nicht). Deployen; sshd erzeugt den Schlüssel beim Start.
2. `just inventory-collect --force <host>` trägt den zweiten Schlüssel in `sshHostKeys` ein; `profiles/known-hosts.nix` verteilt beide an alle Hosts. Alle Hosts deployen und `just mac-switch`, bevor Schritt 3 kommt.
3. **Stufe 2:** Clients bevorzugen ihn: `HostKeyAlgorithms ^ssh-mldsa44-ed25519` im letzten `Host *` von gusto (`hosts/gusto/ssh.nix`) und in `programs.ssh.extraConfig` für die Deploy- und Push-Units. Später Ed25519 aus den `HostKeyAlgorithms` der Clients nehmen.
4. **Die Ed25519-Host-Schlüsseldatei bleibt** als Identität des Hosts (`inventory.json`, known_hosts); mit sops hat sie nichts mehr zu tun, seit dort nur noch die PQ-age-Schlüssel gelten (`sops.age.sshKeyPaths = [ ]` in `profiles/common.nix`, #950, siehe [Schlüssel rotieren](key-rotation.md)). Aus sshd und aus dem Inventar entfernen sind eigene Schritte.
5. **OpenWrt** (gruffi, Switches, APs; OpenSSH 10.6p2): `ssh-keygen -t mldsa44-ed25519 -f /etc/ssh/ssh_host_mldsa44_ed25519_key -N ''`, eine `HostKey`-Zeile in der sshd-Config (`openwrt/*/gen-files.sh` für neue Images), neu laden mit `kill -HUP` – nie `init.d/sshd restart` über SSH.
6. **macOS-Hosts** (zorlock): auf Apples OpenSSH 10.6 warten oder dort den sshd aus nixpkgs betreiben. Bis dahin RSA über `HostKeyAlgorithms ^rsa-sha2-512`, nachdem der RSA-Host-Schlüssel ins Inventar gekommen ist.
7. **initrd-sshd** auf remote-collector (`hosts/remote-collector/initrd-ssh.nix`): zweiter `hostKeys`-Eintrag, nur zum Entsperren – zuletzt.
8. **GitHubs Host-Schlüssel** liegen nicht in unserer Hand; mit PQ-Schlüsseltausch könnte nur ein Live-Mittelsmann einen gebrochenen nutzen.

Zurück: die Client-Präferenz entfernen (eine Zeile), neu deployen. Der alte Schlüssel war nie weg.

### 2. SSH-Nutzerschlüssel (gusto → Lab)

Ziel: **zwei Schlüssel pro Anmeldung** – der FIDO-Schlüssel auf dem YubiKey (Besitz, Antippen) **und** ein `ssh-mldsa44-ed25519`-Datei-Schlüssel (post-quanten-sicher). sshd verlangt beide mit `AuthenticationMethods publickey,publickey` ([sshd_config(5)](https://man.openbsd.org/sshd_config.5)); eine Anmeldung mit nur einem Schlüssel scheitert. So bleibt der Hardware-Faktor, den ein Datei-Schlüssel allein verlieren würde.

1. **Stufe 1:** ein Hybrid-Schlüssel pro Ziel, auf gusto mit Passphrase erzeugt (`ssh-keygen -t mldsa44-ed25519 -f ~/.ssh/pq/<ziel>`), der private Teil in 1Password als Dokument gesichert (nicht als SSH-Eintrag, den es nicht halten kann). Geladen in den `ssh-agent` aus nixpkgs, nicht in den von 1Password.
2. Den öffentlichen Teil in `openssh.authorizedKeys.keys` des Hosts eintragen (neben `adminKeys`) und deployen. Noch ändert sich nichts: jeder Schlüssel allein meldet weiter an.
3. In `hosts/gusto/ssh.nix` bekommen die YubiKey-`Match`-Blöcke (`ykBlocks`) den Hybrid-Schlüssel als zweites `IdentityFile`; aus `IdentityAgent none` wird dann der Socket des nixpkgs-Agents, weil der Hybrid-Schlüssel nicht in 1Password liegt.
4. **Stufe 2:** `AuthenticationMethods publickey,publickey` in `modules/ssh.nix` – erst nur im Mesh-Block `Match LocalAddress` (root), dann für admin. Ab dann ist der Ed25519-Schlüssel aus 1Password kein Rückfall mehr; der Rückfall ist Hybrid-Schlüssel plus 1Password-Schlüssel, weiterhin zwei Schlüssel.
5. **Übergang, falls der Hybrid-Typ Ärger macht:** YubiKey-PIV mit RSA-3072 über `libykcs11` (`ssh-agent -P '/nix/store/*'`, `ssh-add -s`), vorher auf tummi getestet.

Zurück: `AuthenticationMethods` entfernen (eine Zeile), deployen. Die Schlüssel bleiben eingetragen.

### 3. GitHub (git über SSH, Deploy-Schlüssel der Hosts)

Ziel: RSA-4096, bis GitHub den Hybrid-Typ annimmt.

- Der `github.com`-Schlüssel von gusto: ein RSA-4096-Schlüssel in 1Password (es kann RSA 4096) oder im PIV des YubiKeys, im Konto neben dem Ed25519-Schlüssel eingetragen; `IdentityFile` in `hosts/gusto/ssh.nix`.
- Deploy-Schlüssel der `/etc/nixos`-Checkouts: `just github-key <host>` mit `-t rsa -b 4096` statt `-t ed25519` (`just/tofu.just`). Niedrige Priorität: sie sind nur lesend, und git-deploy prüft ohnehin die Signatur jedes Commits.

Zurück: die Ed25519-Schlüssel bleiben eingetragen, bis Stufe 2 abgeschlossen ist.

### 4. Git-Signaturen

Ziel: `ssh-mldsa44-ed25519`-Datei-Schlüssel, signiert über `ssh-keygen -Y` (gits Standard-`gpg.ssh.program`), nicht über `op-ssh-sign`.

1. Neuer Schlüssel auf gusto, öffentlicher Teil nach `hosts/gusto/git-signing-pq.pub`, Eintrag `admin-pq` unter `trusted` in `git-signers.nix`.
2. Alle Hosts deployen (und `just mac-switch`), **bevor** der Schlüssel einen Commit auf main signiert – ein Host mit der alten Liste lehnt die neue Signatur ab (dieselbe Regel wie in [Schlüssel rotieren](key-rotation.md)). Alle Hosts laufen mit OpenSSH 10.6p2, ihr `ssh-keygen -Y verify` kennt den Typ.
3. `user.signingKey` und das Signierprogramm in `hosts/gusto/home.nix` umstellen; der YubiKey-Schlüssel `git-signing` und der 1Password-Schlüssel bleiben bis Stufe 2 in der Liste.
4. Prebuild-Schlüssel von ursalia: `just prebuild-signing-key` mit `-t mldsa44-ed25519` (`just/secrets.just`), alle Hosts vor 01:30 deployen.
5. Folge: GitHub zeigt diese Commits als „Unverified“. Das Lab verlässt sich nicht auf dieses Abzeichen.

Zurück: `user.signingKey` auf den alten Schlüssel; die Liste behält beide.

### 5. Weitere Deploy- und Dienstschlüssel

- Push-Schlüssel von ursalia zu cuckoosegg und remote-collector (`just/secrets.just`, Push-Deploy): `-t mldsa44-ed25519`, dann das Ziel neu deployen, bevor ursalia den neuen Schlüssel nutzt.
- Schlüssel des Agent-Gates (`agent-read`, `agent-test`, liegen in 1Password): wie die Nutzerschlüssel auf Hybrid-Datei-Schlüssel umziehen.
- Wegwerf-Schlüssel der agent-test-VMs (das Modul `agent-test` des Inputs `nixos-agent-gate`): Typ ändern; kein Rollout nötig.

### 6. NetBird-Peer-Auth-Signaturschlüssel (#841)

Upstream nur Ed25519; es gibt nichts umzuschalten. Ein gebrochener Schlüssel ließe einen Angreifer sich gegenüber Signal und Relay als Peer ausgeben – so wie heute mit dem gemeinsamen Relay-Secret –, während der Tunnel selbst (WireGuard, X25519) ohnehin die größere Lücke ist (#857 Punkt 4). Zu tun: sobald NetBird auf Go ≥ 1.27 ist, upstream nach ML-DSA-Tokens fragen; `NB_PEER_AUTH_PUBLIC_KEYS` nimmt schon eine Liste, eine spätere Rotation kann alten und neuen Schlüssel nebeneinander betreiben.

## Probe { #rehearsal }

Bevor Stufe 1 gebraucht wird, einmal auf **tummi** proben (dort laufen schon die Agent-Tests, nichts ist öffentlich), mit dem Totmannschalter aus [Branch vor dem Merge testen](../../operate/how-to/try-branch.md#confirm):

1. Branch mit: dem Hybrid-Host-Schlüssel in `hostKeys`, einem Hybrid-Nutzerschlüssel in tummis `authorizedKeys` und `AuthenticationMethods publickey,publickey` für den Mesh-`Match`-Block.
2. `just try-confirm tummi 10` – klappt die neue Anmeldung nicht, nicht mit `y` antworten: tummi schaltet zur Frist von selbst zurück.
3. Von gusto prüfen: `ssh -o HostKeyAlgorithms=ssh-mldsa44-ed25519 -v root@tummi.peer.homelab.example true` (Host-Schlüssel), eine Anmeldung nur mit dem YubiKey (muss scheitern), mit beiden Schlüsseln (muss klappen), und ein mit dem Hybrid-Schlüssel signierter Commit, den tummis `ssh-keygen -Y verify` gegen die neue Signer-Liste prüft.
4. Danach einmal den Weg über PIV RSA-3072, genauso.
5. Rückgängig mit `just release tummi && just deploy tummi`, Ergebnis in #857 eintragen.

## Allgemein zurück

Jede Stufe fügt nur hinzu oder bevorzugt; gelöscht wird nichts, bevor Stufe 2 abgeschlossen ist und eine Weile gelaufen ist. Zurückrollen heißt eine Präferenzzeile entfernen (`HostKeyAlgorithms`, `AuthenticationMethods`, `user.signingKey`) und deployen. In Stufe 2 entfernte Schlüssel bleiben in 1Password (private Teile) und in der Git-Historie (öffentliche Teile).

Weiter mit: [Secrets (sops-nix, age)](../explanation/secrets.md).
