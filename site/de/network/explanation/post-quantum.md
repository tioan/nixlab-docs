# Post-Quanten-Kryptografie

Was das Lab nach dem NSA-Advisory vom 01.12.2026 geändert hat und wie es vorher aussah ([#857](https://github.com/admin/nixlab/issues/857)). Kurz: **Jeder Schlüsseltausch, den das Lab selbst steuert, ist jetzt post-quanten-sicher** (SSH, TLS, sops). Die Ausnahme ist WireGuard im NetBird-Mesh: NetBird 0.85.0 bringt einen post-quanten-sicheren Pre-Shared Key, der bisher auf vier Peers läuft; bis alle Peers ihn haben, bringen die Flüsse im Mesh eigenes TLS mit. Die Authentisierung (Signaturen, Zertifikate) bleibt vorerst klassisch, mit einem schriftlichen Notfallplan.

## Warum

Am 01.12.2026 hat die NSA ein Advisory veröffentlicht, das zum sofortigen Umstieg auf Post-Quanten-Kryptografie drängt ([PDF](https://media.defense.gov/2026/Dec/01/2004039413/-1/-1/0/CSA_Immediate_Actions_Push_Toward_PQC.PDF)). Filippo Valsorda liest daraus: 256-Bit-Kurven – P-256, X25519, Ed25519 – sind vermutlich durch einen *klassischen* Angriff geschwächt, RSA-3072 und P-384 taugen als Übergang, ML-KEM und ML-DSA sind das Ziel ([What to Make of the NSA Advisory](https://words.filippo.io/nsa-advisory/)). Das ist seine Deutung, keine Aussage der NSA; die gemeinsame Erklärung von ONCD, NSA und CISA spricht von keiner „immediate and widespread threat“.

Die Reihenfolge ergibt sich daraus, was ein gebrochenes Verfahren kostet:

| Gebrochener Teil | Folge | Vorrang |
| --- | --- | --- |
| **Schlüsseltausch** (X25519, P-256-ECDH) | Heute mitgeschnittener Verkehr und heute gespeicherter Geheimtext werden später lesbar („harvest now, decrypt later“) | zuerst |
| **Signaturen** (Ed25519, ECDSA P-256) | Nur Live-Angriffe: sich als Host oder Nutzer ausgeben, während man auf dem Weg sitzt | danach, vorbereitet |

Post-quanten-sicher heißt hier immer **hybrid**: ML-KEM-768 oder sntrup761 zusammen mit X25519 (ML-KEM-1024 im Pre-Shared Key von NetBird). Eine Verbindung bleibt sicher, solange *eines* der beiden hält.

## Vorher und nachher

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
| SSH-Nutzerschlüssel, Git-Signaturen, Host-Schlüssel | Ed25519 (YubiKey FIDO, `sk-ssh-ed25519`) | unverändert; [Notfallplan](../../secrets/how-to/pq-auth-contingency.md) geschrieben | #925 |
| DKIM auf sunni (neu) | – | nur RSA-3072, kein Ed25519-Selektor, Rotation alle sechs Monate | #853 |
| NetBird-Peer-Authentifizierung (geplant) | gemeinsames Relay-Secret | Ed25519-Tokens: Gewinn bei der Authentisierung, keine PQ-Option | #841 |

## Mesh

Das NetBird-Mesh ist WireGuard, und dessen Handshake kennt nur X25519. Die ältere Post-Quanten-Option, Rosenpass, ist seit 0.82 abgekündigt und bleibt hier aus (`modules/netbird.nix`). Die TLS-Hülle des Relays (`mesh.homelab.example`) handelt `X25519MLKEM768` aus, die WireGuard-Pakete darin bleiben aber X25519.

NetBird 0.85.0 bringt den Nachfolger (netbirdio/netbird#7098): Die beiden Peers leiten aus einem hybriden Austausch X25519 + ML-KEM-1024 einen Pre-Shared Key ab und geben ihn an WireGuard, der Tunnel hält also, solange eines der beiden hält. `services.netbirdMesh.pqMlkem` stellt das pro Host ein: `off` (Standard), `permissive` (ein PQ-Schlüssel mit jedem Peer, der einen anbietet, klassisches WireGuard mit den übrigen) oder `strict` (kein Tunnel ohne). Stand 11.12.2026 laufen ursalia und tummi mit `permissive`: In den ersten 24 Stunden nutzte ihr Tunnel durchgehend den PQ-Schlüssel, und kein anderer Peer wechselte von P2P auf Relay (#1081). Die Metriken `nixlab_netbird_pq_*` zeigen pro Host, ob der Austausch an ist und wie viele verbundene Peers ihn nutzen; sie kommen aus dem Status des Daemons, weil der Metrik-Endpunkt des Clients nichts davon enthält. Seit dem Abend des 11.12.2026 nutzen ihn auch grammi und Home Assistant, für die beiden Flüsse ohne eigenes TLS (#1121, #988); grammi beobachtet dieses Paar (`services.netbirdMesh.pqWatchPeers`), und der Alarm `NetbirdPeerNotQuantumResistant` schlägt an, wenn es auf klassisches WireGuard zurückfällt. `strict` wartet, bis jeder Peer es kann: gruffi braucht NetBird 0.85 in openwrt/packages, mudi7, der NanoKVM, die Telefone und der eingebettete Client des Reverse Proxy haben es noch nicht.

Bis dahin schützt das Lab, was durchs Mesh geht, zusätzlich eine Schicht höher: Ein Fluss, der nicht schon SSH oder TLS mit PQ-Hybrid ist, bekommt eigenes TLS 1.3 oder wird mit Begründung akzeptiert. Ausgangspunkt war eine Bestandsaufnahme aller Flüsse, die die NetBird-Policies erlauben (`terraform/netbird/`, standardmäßig gesperrt); jeder steht mit Quelle, Ziel, Port, Protokoll, Sensibilität und Stand in [Mesh-Flüsse](../reference/pq-mesh-flows.md).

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

## Was offen bleibt

| Lücke | Warum | Verfolgt in |
| --- | --- | --- |
| sops: Werte in der Git-Historie | bleiben dort mit den klassischen Empfängern verschlüsselt (Phase B hat nur die aktuellen Dateien umgestellt) | #951 (Phase C) |
| WireGuard im Mesh | NetBirds ML-KEM-Pre-Shared-Key läuft nur auf ursalia, tummi, grammi und Home Assistant; weitere Hosts, der Reverse Proxy, die accountweite Einstellung und `strict` sind eigene Entscheidungen; bis dahin bringen die Flüsse oben eigenes TLS mit | #1081, [Mesh-Flüsse](../reference/pq-mesh-flows.md) |
| Authentisierung: Ed25519 und ECDSA P-256 | noch kein Hardware-Token kann ML-DSA-Schlüssel halten; nicht rückwirkend | [Notfallplan](../../secrets/how-to/pq-auth-contingency.md) |
| Zertifikate des NetBird-Reverse-Proxy bleiben P-256 | `autocert` hat keine Einstellung für den Schlüsseltyp | netbirdio/netbird#8856 |
| DKIM2 mit ML-DSA-44 | Entwurf, kein Empfänger prüft es | #857 |
| FileVault-Entsperrung vor der Anmeldung auf zorlock | ein eigener SSH-Dienst von macOS, den `sshd_config` nicht steuert; nur aus dem Heimnetz erreichbar | – |
| Alte Switches im Hackspace | sie können nur den Schlüsseltausch mit SHA-1; gustos Client ergänzt ihn nur für `switch-*` und deren Netze (`hosts/gusto/ssh.nix`) | – |
| ap-keller, br-multy1 | noch nicht eingerichtet; bekommen die sshd-Einstellung mit ihrem Image | #286, #285 |

## Selbst nachprüfen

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

## Lehren

- **macOS sortiert den SSH-Schlüsseltausch um.** `/etc/ssh/crypto.conf` (ein Link auf `crypto/apple.conf`) setzt `KexAlgorithms ^ecdh-sha2-nistp256` für jeden Host, und das ssh aus nixpkgs liest `/etc/ssh/ssh_config` ebenfalls. `~/.ssh/config` wird zuerst gelesen, und der erste Wert gilt; eine `KexAlgorithms`-Zeile im letzten `Host *`-Block von `hosts/gusto/ssh.nix` ersetzt es deshalb.
- **Die NixOS-Hosts haben das Problem verdeckt.** Ihr sshd bot P-256 nicht an, also bekam gusto dort trotzdem ML-KEM; sichtbar wurde es erst bei Servern, die P-256 annehmen.
- **`/etc/init.d/sshd restart` über SSH beendet sich auf OpenWrt selbst:** Das Stoppen von sshd beendet die Sitzung und damit das Skript, bevor der Start läuft. sshd auf gruffi blieb aus, bis es in LuCI gestartet wurde. `kill -HUP "$(cat /var/run/sshd.pid)"` lädt neu, ohne Sitzungen zu trennen; die GS1900-Switches brauchen danach etwa zehn Sekunden, bis sie neue Verbindungen annehmen.
- **Ein anderer `keyType` bei `security.acme` wechselt das Konto.** Das Kontoverzeichnis von lego hängt vom Schlüsseltyp ab; neue Let's-Encrypt-Konten würden an den CAA-Einträgen mit `accounturi` scheitern. `--key-type ec384` in `extraLegoFlags` ändert nur den Zertifikatsschlüssel.
- **NetBird 0.83 verbirgt den Peer-Status vor anderen Benutzern.** `netbird status` listet die Peers nur für den eigenen Benutzer des Daemons (hier root); jeder andere bekommt die Zusammenfassung ohne sie. Der Metrik-Job `netbird-pq` läuft deshalb als root, nur mit `CAP_DAC_READ_SEARCH`.
- **Der YubiKey schützt den PQ-Schlüssel der Workstation, statt ihn selbst zu halten.** Als die PQ-Empfänger eingerichtet wurden, kannte age-plugin-yubikey (0.5.1) keinen Post-Quanten-Schlüsseltyp; `workstation-pq` ist deshalb ein Software-Schlüssel, verschlüsselt an den PIV-Schlüssel des YubiKey. Stand 2026-12-11 hat sich das upstream geändert: age-plugin-yubikey 0.6.0 (2026-12-03) erzeugt standardmäßig hybride `age1tagpq1…`-Identitäten (ML-KEM-768 mit P-256). Nur die P-256-Hälfte liegt im YubiKey; der ML-KEM-Seed steht in einem PIV-Datenobjekt, versiegelt mit einem PIN-geschützten Schlüssel, und lässt sich anders als der P-256-Schlüssel aus dem YubiKey auslesen; die Touch-Policy schützt ihn nicht. age 1.4.0 (2026-12-01) erzeugt standardmäßig Post-Quanten-Schlüssel und warnt bei jeder Verwendung eines klassischen. gusto bleibt bei 0.5.1, bis nixpkgs 0.6.0 hat (#816); ob der YubiKey eine hybride Identität halten soll, wird in #950 entschieden.

Weiter mit: [---](../reference/lab-map.md).
