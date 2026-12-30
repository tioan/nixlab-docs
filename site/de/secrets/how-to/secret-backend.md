# Secrets aus Vaultwarden statt 1Password lesen

So stellst du auf gusto einen einzelnen Aufruf von 1Password auf den Vaultwarden-Pilot um ([#2047](https://github.com/admin/nixlab/issues/2047), [#2048](https://github.com/admin/nixlab/issues/2048)) und was Touch ID dabei tut. 1Password bleibt der Standard; ohne die Variable ändert sich nichts.

## Der Schalter

`NIXLAB_SECRET_BACKEND` wählt die Quelle für jeden lesenden Aufruf über `scripts/secret-read/secret-read.sh`:

| Wert | Quelle |
|---|---|
| `op` (Standard) | `op read` mit unveränderter Referenz |
| `rbw` | `rbw get <Eintrag>`, mit `--field <Feld>`, außer das Feld heißt `password` |

Die Aufrufstellen behalten eine Referenz, `op://<vault>/<Eintrag>/<Feld>`. Für `rbw` entfällt der Tresor: `op://<vault>/<Eintrag>/password` wird zu `rbw get <Eintrag>`, und `op://<vault>/<Eintrag>/<Feld>` wird zu `rbw get <Eintrag> --field <Feld>`. Ein unbekannter Wert bricht mit einer Meldung ab, die nur den Wert nennt.

```bash
NIXLAB_SECRET_BACKEND=rbw just dns-preview                   # ein Rezept
NIXLAB_SECRET_BACKEND=rbw NIXLAB_SOPS_1PASSWORD=1 sops -d <Secrets-Datei>.yaml
```

`NIXLAB_SOPS_1PASSWORD=1` überspringt den YubiKey in `sops-age-key` (`hosts/gusto/sops-yubikey.nix`); mit `NIXLAB_SECRET_BACKEND=rbw` liest der Rückfall den Schlüssel dann aus dem Tresor.

Genutzt von den lesenden Rezepten in `just/` (sops-Schlüssel für `tofu`, `dns`, `inventory`; der Admin-Schlüssel in `netbird` und `tests`) und vom Rückfall in `sops-yubikey.nix`. Schreibende Rezepte bleiben bei `op`: Stalwart-Konten und App-Passwörter, LUKS-Rotation, `scripts/op-store-secret.sh`.

## Einrichtung auf gusto

`just mac-switch` installiert `rbw-ng` und `pinentry-mac` (Homebrew, Taps im `flake.lock` festgelegt) und setzt die Konfiguration: Server `https://vaultwarden.homelab.example`, `touch_id_unlock`, `pinentry-mac`, Sperr-Timeout 3600 s, eine Bestätigung für jede SSH-Signatur. Das Konto richtest du selbst ein:

```bash
rbw config set email <deine Adresse>
rbw login
rbw sync
```

## Touch ID

- Das erste Entsperren nach einem Neustart, nach `rbw stop-agent` oder nach dem Sperr-Timeout fragt nach dem **Master-Passwort** (pinentry-Fenster).
- Spätere Entsperrungen in derselben Agent-Sitzung fragen nach **Touch ID**.
- `rbw lock` oder `rbw stop-agent` beendet die Sitzung; das nächste Entsperren fragt wieder nach dem Master-Passwort.
- Ist der Tresor gesperrt und lässt sich keine Abfrage zeigen (ein Lauf ohne Bildschirm), scheitert `rbw get`, und der Helfer sagt es.

## SSH-Agent-Test

`rbwAgentHosts` in `hosts/gusto/ssh.nix` listet Lab-Hosts (zum Beispiel `"zorlock"`), deren Rückfall-`IdentityAgent` der Socket von rbw-agent statt der von 1Password ist. Standardmäßig ist die Liste leer. Die YubiKey-Blöcke bleiben zuerst: Bei eingestecktem YubiKey ändert sich nichts, ohne ihn fragt `ssh` bei jeder Signatur nach einer Bestätigung. Trag einen Host erst ein, wenn der öffentliche Schlüssel aus dem Tresor in seiner `authorized_keys` steht.

## Wo rbw seine Dateien ablegt (XDG-Ausnahme)

rbw nutzt die macOS-eigenen Verzeichnisse: Konfiguration unter `~/Library/Application Support/rbw`, Cache unter `~/Library/Caches/rbw`. Es liest keine `XDG_*_HOME`, und keine Variable und kein Schalter verschiebt sie. Das ist daher eine dokumentierte Ausnahme von der XDG-Regel in `AGENTS.md`. Die Sockets sind keine Ausnahme. rbw-ng ignoriert auf macOS `XDG_RUNTIME_DIR` und nutzt `$(getconf DARWIN_USER_TEMP_DIR)rbw-<uid>/`, angelegt mit Modus 0700: ein privates Verzeichnis unter dem Temp-Verzeichnis des Benutzers, wie es die Regel verlangt, wenn `XDG_RUNTIME_DIR` nicht gesetzt ist. Ein Wrapper ist nicht nötig. Weil der Pfad erst zur Laufzeit feststeht, legt `just mac-switch` unter `$XDG_STATE_HOME/rbw/ssh-agent-socket` einen Symlink auf den Socket des Agents an; `hosts/gusto/ssh.nix` nennt den Symlink.

## Zurück zur Homebrew-core-Formel

Der Helfer nutzt nur `rbw get`, das auch `rbw` 1.15.0 hat. Die Formel lässt sich daher gegen `rbw` aus Homebrew core tauschen, ohne ihn anzufassen. `touch_id_unlock` und `ssh_confirm` sind eigene Schlüssel von rbw-ng (nicht gegen den Quelltext von 1.15.0 geprüft); mit der core-Formel meldet ihr `config set` einen Fehler. Scheitert `touch_id_unlock`, läuft der Switch weiter. Scheitert `ssh_confirm`, gibt er eine Fehlermeldung aus und entfernt den Socket-Symlink, sodass kein Host den rbw-SSH-Agent ohne Bestätigung nutzen kann.
