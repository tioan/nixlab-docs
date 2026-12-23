# 30-Minuten-SSH-Zertifikate für den Agenten

`lab-cert` auf gusto signiert ein kurzlebiges SSH-Zertifikat mit der User-CA des Labs (ein YubiKey-Schlüssel) und gibt es dem ssh von Claude Code. Die Seite der Hosts steht unter [sshd: User-CA](../explanation/access.md#ssh-user-ca) ([admin/nixlab#1962](https://github.com/admin/nixlab/issues/1962)); diese Seite beschreibt die Signier-Routine ([admin/nixlab#1964](https://github.com/admin/nixlab/issues/1964), Spezifikation [#1960](https://github.com/admin/nixlab/issues/1960)). Code: `hosts/gusto/lab-cert.sh`, `hosts/gusto/lab-cert.nix`.

## Zertifikat ausstellen

```sh
lab-cert read [--issue <n>] [--reason <text>]
lab-cert root <host>... --issue <n> --reason <text>
```

- `read` signiert den Principal `agent-read` (Anmeldung als Benutzer `agent`, Forced Command mit fester Liste lesender Fragen).
- `root` signiert je Host einen Principal `agent-root@<host>`. `--issue` und `--reason` sind Pflicht; die Key-ID ist `claude/<session>/<issue>/<reason>` (der Grund wird auf einfache Zeichen gekürzt). Die Session kommt aus `CLAUDE_CODE_SESSION_ID`, dann `LAB_CERT_SESSION`, sonst `none`.

Pro Aufruf: ein flüchtiger ed25519-Schlüssel, signiert mit `-V +30m` und einer eindeutigen Seriennummer (die Millisekunde), ein Arbeitsverzeichnis je Ausstellung. Schlüssel und Zertifikat kommen in einen eigenen ssh-agent (`ssh-add -t 1800`, Socket `$XDG_STATE_HOME/lab-cert/agent.sock`), danach werden die Schlüsseldateien gelöscht. Vor dem Antippen erscheint die Benachrichtigung „Antippen: cert agent-root@zummi: <Grund>“ ([`yubikey-touch.nix`](https://github.com/admin/nixlab/blob/main/hosts/gusto/yubikey-touch.nix)).

Abgelehnt, solange ein anderer `ssh-sk-helper` oder `ssh-keygen` den YubiKey belegt (eine Git-Signatur, eine ssh-Anmeldung): `lab-cert` versucht es einmal nach 3 Sekunden erneut und bricht dann ab.

Jede Ausstellung hängt eine JSON-Zeile an `$XDG_STATE_HOME/lab-cert/issuances.jsonl`: `v`, `serial`, `keyid`, `kind`, `principals`, `hosts`, `session`, `issue`, `reason`, `issued_at`, `valid_until`.

Danach schreibt es die Zähler in `$XDG_STATE_HOME/lab-cert/lab_cert.prom` aus diesem Log neu: `lab_cert_issued_total{kind}`, `lab_cert_root_issued_hosts_total{target}` und `lab_cert_last_issued_timestamp_seconds{kind}`. Der Usage-Exporter ([claude-usage](https://github.com/admin/nixlab/tree/main/scripts/claude-usage)) schiebt die `lab_cert_*`-Zeilen dieser Datei mit seinen eigenen Metriken mit, es gibt also keinen neuen Shipper. Das Dashboard „Homelab / Agent SSH certificates“ zeigt sie an.

## Status

```sh
lab-cert status          # lesbar
lab-cert status --json   # Schema 1
```

Das JSON hat `schema`, `now`, `agent` (`socket`, `running`, `identities`) und `certificates`: ein Eintrag je Zertifikat, das jetzt gültig ist und dessen Schlüssel der Agent noch hält, mit `remaining_seconds`.

## Wie ssh es benutzt

`hosts/gusto/ssh.nix` hat `Match exec`-Blöcke (vor den YubiKey-Blöcken) für jeden NixOS-Host, mit Kurz- und Mesh-Namen: für `root@<host>` und für `agent@<host>`. Sie gelten nur, wenn **beides** zutrifft:

1. ssh läuft in einer Claude-Code-Session (`CLAUDECODE` ist gesetzt).
2. `lab-cert match` findet ein gültiges Zertifikat für diesen Host (Principal und Host im Log, nicht abgelaufen, vom Agenten noch gehalten).

Dann nutzt ssh den eigenen Agenten und das öffentliche Zertifikat `$XDG_STATE_HOME/lab-cert/pub/<principal>.pub`. Es baut jedes Mal eine eigene Verbindung auf (kein `ControlMaster`), teilt also nie eine mit deinen Logins, und keine überdauert den Befehl. Sonst gelten die Blöcke nicht, und dein eigenes ssh behält seine Schlüssel und sein Verhalten. Prüfung: `ssh -G zummi | grep -i lab-cert` zeigt in einer normalen Shell nichts, in einer Session mit gültigem Zertifikat den Agent-Pfad.

## Einstellungen (Umgebung, für Tests)

| Variable | Standard |
| --- | --- |
| `LAB_CERT_CA_KEYS` | die YubiKey-Handles `~/.ssh/yubikey/id_ed25519_sk_rk_lab-user-ca-{s,r}`, in dieser Reihenfolge |
| `LAB_CERT_STATE_DIR` | `$XDG_STATE_HOME/lab-cert` |
| `LAB_CERT_VALIDITY` | `+30m` |
| `LAB_CERT_AGENT_LIFETIME` | `1800` (Sekunden) |

## Test und Ausrollen

`just test-vm lab-cert` nutzt eine Software-CA und einen Test-sshd: ausstellen, anmelden, Ablehnung nach Ablauf, `status --json`, die Match-Blöcke in und außerhalb einer Session, der Wiederholversuch bei belegtem YubiKey. Der YubiKey selbst gehört nicht dazu.

Nach dem Merge: `just mac-switch gusto`, dann ein Live-Test mit dem YubiKey, sobald der CA-Schlüssel existiert und die Hosts ihm vertrauen (`lab.ssh.userCA.keyFiles`).
