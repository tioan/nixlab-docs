# Deployment & Betrieb

Die Pull-Hosts (zummi, aldrin, grammi, ursalia, tummi) halten `/etc/nixos` als Checkout des privaten GitHub-Repos und bauen sich selbst. cuckoosegg und remote-collector werden gepusht, zorlock und gusto werden auf dem Mac selbst per `darwin-rebuild` umgestellt ([macOS-Hosts](macos-hosts.md)).

| Host | Manueller Deploy | Automatisch |
| --- | --- | --- |
| zummi, aldrin, grammi, ursalia, tummi | `just ship <host> "<Nachricht>"` = commit, push, `git pull` + `nixos-rebuild switch` auf dem Host | nächtliches Auto-Upgrade, Reboot-Fenster 04:00–06:00 |
| cuckoosegg, remote-collector | `just deploy-push <host>` (aus einem committeten Stand, gebaut auf ursalia, kopiert zum Ziel) | ursalia pusht täglich, cuckoosegg um 06:30, remote-collector um 07:00 |
| zorlock | `just mac-switch zorlock` (= `deploy-zorlock`: `git pull` + `darwin-rebuild switch` mit sudo, mit Zusammenfassung) | keins |
| gusto | `just mac-switch` auf gusto, aus der Arbeitskopie | keins – `just mac-upgrade` für die Homebrew-Pins |

## Nächtliches Upgrade

Seit 2026-10-31 aktualisiert nur noch ursalia die Inputs: `git-deploy-prebuild` (`services.gitDeploy.prebuild` aus [git-deploy](https://github.com/tioan/nixos-git-deploy/blob/v0.2.1/modules/prebuild.nix); sein Upload in `modules/nix-cache-lab.nix`, mit dem Input [s3-binary-cache](https://github.com/tioan/nixos-s3-binary-cache)) zieht um 02:30 `main`, aktualisiert `nixpkgs` und `nixpkgs-unstable`, baut jeden Host, lädt alles, was nicht auf cache.nixos.org liegt, signiert in den Nix-Cache (Bucket `nix-cache` in Garage auf aldrin) und pusht erst dann die neue `flake.lock` mit seinem Deploy-Key, in einem Commit mit eigenem Signaturschlüssel. `sops-nix` wird von Hand mit gelesenem Diff angehoben: sein Aktivierungscode läuft als root mit allen Secrets. Baut ein Host nicht, bleibt das Lock für alle liegen. Scheitert der Push nach dem Lock-Commit, setzt der Lauf den Checkout auf den geprüften Commit zurück, auf dem er gebaut hat, damit der nächste Pull dort weiter per Fast-Forward geht (nixlab#762). Das nächtliche Upgrade aus dem Input [git-deploy](https://github.com/tioan/nixos-git-deploy) setzt auf jedem Host ab 04:00 die `flake.lock` auf HEAD zurück, zieht `main` per Fast-Forward, wenn dessen Spitze signiert ist (siehe unten), baut und schaltet um – mit dem Cache als zweitem Substituter nach cache.nixos.org, sodass auch kleine Hosts wie zummi nichts mehr selbst bauen. Seit 2026-11-18 gilt das auch für die hunderten kleinen Konfigurations-Derivate (Units, `etc`-Dateien), die nixpkgs mit `allowSubstitutes = false` markiert: `always-allow-substitutes` lässt Nix auch sie aus dem Cache holen (nixlab#326). Vor dem Rebuild prüft das Upgrade, ob aldrins S3 antwortet; wenn nicht, läuft es diesmal ohne den Lab-Cache, statt auf dessen Abfragen zu warten (nixlab#460). Ein abgebrochener Lauf hinterlässt keine geänderte `flake.lock` mehr (Reset am Start und in `ExecStopPost`, `just sync` verwirft sie ebenfalls). Der GitHub-Host-Key ist gepinnt, weil niemand zusieht. Ein Konfigurationsfehler, der erst beim Kaltstart auffällt, legt den Host also um 04:00 lahm – bei den VMs gibt es dafür die Konsole des Anbieters.

Hält `just try` einen Host auf einem Themen-Branch, überspringt das Upgrade ihn, bis der Branch gemergt ist ([Branch vor dem Merge testen](../how-to/try-branch.md)).

## Planmäßiger Neustart

`nixos-upgrade` startet von sich aus nur neu, wenn sich Kernel, initrd oder Kernelmodule geändert haben; alles andere wird live umgeschaltet, und ein Konfigurationsfehler, den erst ein Kaltstart zeigt, kann wochenlang liegen bleiben (#708). Deshalb startet jeder Host zusätzlich einmal pro Woche an seinem Tag neu, wenn der letzte Boot mindestens sechs Tage alt ist: Mo tummi, Di aldrin und cuckoosegg, Mi zummi und remote-collector, Do grammi, Fr ursalia (`profiles/planned-reboot.nix`). Die Unit, die den Host gerade umgeschaltet hat, fragt `planned-reboot-due`: `nixos-upgrade` zwischen 04:00 und 06:00, ursalias Push auf cuckoosegg und remote-collector zwischen 06:00 und 09:00. Nach einem gescheiterten oder gehaltenen Upgrade gibt es keinen Neustart. Wie bei einem neuen Kernel gibt es keinen automatischen Rückweg auf die vorige Generation, und die Alerts sind bis 06:00 stumm.

zorlock startet samstags um 04:30 nach derselben Regel neu (`hosts/zorlock/reboot.nix`), mit einem Authenticated Restart, damit FileVault ihn nicht aufhält. Das Kennwort dafür ist ein sops-Secret von zorlock (`just zorlock-authrestart-password`): Wer dort root ist, kann es lesen. `just reboot-zorlock` macht dasselbe von Hand, aus dem Heimnetz.

## Signiertes main

Jedes Ziehen von `/etc/nixos` – das nächtliche Upgrade, ursalias Prebuild, `just sync`/`deploy`/`check` – läuft über `auto-upgrade-git-pull` (Input `git-deploy`, [`pkgs/auto-upgrade-git-pull.nix`](https://github.com/tioan/nixos-git-deploy/blob/v0.1.0/pkgs/auto-upgrade-git-pull.nix)): Es holt, prüft die SSH-Signatur der Spitze von `main` gegen `/etc/auto-upgrade-git/allowed-signers` aus dem laufenden System und spult nur auf genau diesen geprüften Commit vor. Wer signieren darf, steht in `git-signers.nix`:

- **trusted** – die Workstation-Schlüssel: der residente Schlüssel `admin-yubikey` auf der YubiKey, solange sie steckt, sonst „nixlab commit signing“ in 1Password über `op-ssh-sign` (beides über gustos `git-ssh-sign`; gusto signiert jeden Commit, auch `just merge`/`seal`/`bump`; `NIXLAB_SIGN_1PASSWORD=1` erzwingt 1Password). Ein mit einem davon signierter Commit bürgt für alles darunter.
- **lock-only** – ursalias Prebuild-Schlüssel. Gilt nur für einen Commit mit einem Vorgänger, der allein `flake.lock` ändert und auf einem angenommenen Commit sitzt; so kann er nichts anderes nach `main` tragen.

Alles andere – unsigniert, unbekannter Schlüssel, ein Lock-only-Commit, der mehr ändert – lässt den Lauf vor dem Bauen scheitern; der Host behält, was er hat, und `NixosUpgradeStale` meldet es nach einer Weile. Die Deploy-Keys aller Hosts außer ursalia sind read-only (`terraform/github/main.tf`), ein übernommener Host kann also auch nicht pushen.

GitHubs eigene Merge-Commits sind unsigniert. PRs werden deshalb mit `just merge <branch>` gemergt (signierter Merge-Commit, Push; GitHub markiert den PR als gemergt). Landet trotzdem ein unsignierter Commit an der Spitze, zeigt `just seal` die letzten Commits und setzt einen signierten leeren Commit darauf. Von Hand lässt sich ein Host immer aktualisieren: `ssh root@<host>`, dann `cd /etc/nixos && git pull --ff-only && nixos-rebuild switch --flake .#<host>`.
