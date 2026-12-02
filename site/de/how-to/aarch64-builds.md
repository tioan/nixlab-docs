# Für aarch64-linux bauen

Das Lab hat keinen ARM-Server. Builds für `aarch64-linux` – ein Paket für ein ARM-Board, `nixpkgs-review` auf aarch64, ein Image – laufen in einer NixOS-VM auf **zorlock**: dem Linux-Builder von nix-darwin (`nix.linux-builder`), nativ aarch64 unter QEMU mit Apples Hypervisor, 6 Kerne, 8 GiB RAM (admin/nixlab#793). Am 2026-12-02 statt neuer Hardware gewählt: Ein Raspberry Pi oder ein RK3588-Board ist um eine Größenordnung langsamer als der M6.

## Bauen { #build }

Von gusto aus, in einem echten Terminal (SSH zu zorlock mit dem YubiKey):

```bash
nix build --eval-store auto --store ssh-ng://zorlock <installable>
```

zum Beispiel `nixpkgs#legacyPackages.aarch64-linux.hello`. Die Flake wird auf gusto ausgewertet, gebaut wird auf zorlock: Dessen nix-daemon reicht jede `aarch64-linux`-Ableitung an die VM weiter. Das klappt als normaler, nicht vertrauenswürdiger Client – an `trusted-users` ändert sich nichts. Das Ergebnis bleibt in zorlocks Store; `nix copy --from ssh-ng://zorlock <pfad>` holt es, wenn es auf gusto gebraucht wird.

Große `nixpkgs-review`-Läufe gehören weiter auf gusto, nicht auf zorlock: Ihre Ergebnisse würden die Platte füllen, die Ollama und paperless-gpt brauchen.

## Die VM läuft nur, solange sie gebraucht wird { #on-demand }

Ollama braucht den Großteil von zorlocks 32 GB und wirft Modelle raus, wenn freier RAM knapp wird, und QEMU gibt Gast-RAM, den es einmal angefasst hat, erst beim Stoppen der VM zurück. Deshalb läuft die VM nicht dauerhaft (`modules/darwin/linux-builder-on-demand.nix`):

- **Start:** Der nix-daemon verbindet sich mit `linux-builder` auf `127.0.0.1:31022`. Dort lauscht ein launchd-Job per Socket-Aktivierung, startet die VM, wenn sie aus ist, wartet auf den sshd im Gast und reicht die Verbindung an QEMU weiter (`127.0.0.1:31023`). Der erste Build nach einer Pause wartet auf den Boot, etwa 10–30 Sekunden.
- **Stopp:** Ein Watchdog schaut jede Minute nach; nach 15 Minuten ohne Verbindung zur VM stoppt er sie.
- **Disk:** ephemeral – bei jedem Start geleert, in der VM sammelt sich nichts an.

Beide schreiben nach `/var/log/linux-builder-on-demand.log` auf zorlock (`proxy: starting the VM`, `idle: … stopping the VM`). Das Gastsystem ist das, das cache.nixos.org gebaut hat; nur die Port-Weiterleitung von QEMU ist anders und an `127.0.0.1` gebunden – die Voreinstellung von nixpkgs lauscht auf allen Schnittstellen.

| Rezept | Was es tut |
| --- | --- |
| `just builder-status` | Ob der VM-Job läuft, seine PID und ob noch ein QEMU-Prozess übrig ist |
| `just builder-up` | VM vor einer Reihe von Builds starten, über den Proxy (zählt als Aktivität) |
| `just builder-down` | VM sofort stoppen statt nach 15 Minuten |

Die Rezepte sind optional; ein Build startet die VM von selbst.

## Fallen { #pitfalls }

**Nie mit `--rebuild` oder `--check` testen.** Nix baut im Check-Modus auf der Maschine, die den Build ausführt, und fragt nie einen Remote-Builder – zorlock antwortet dann:

```text
error: Cannot build '…-hello-2.12.3.drv'.
       Reason: platform mismatch
       Required system: 'aarch64-linux'
       Current system: 'aarch64-darwin'
```

Ohne `--rebuild` käme `hello` nur aus dem Cache und würde die VM auch nicht prüfen. Zum Testen etwas bauen, das kein Cache hat:

```bash
nix build --eval-store auto --store ssh-ng://zorlock --print-out-paths --impure --expr 'derivation { name = "builder-test-${toString builtins.currentTime}"; system = "aarch64-linux"; builder = "/bin/sh"; args = [ "-c" "echo ok > $out" ]; }'
```

**Die Warnung `ignoring the client-specified setting 'store'`** kommt von zorlocks Daemon, der gustos Client-Einstellungen zurückmeldet, und ist harmlos. Dasselbe gilt für `builders`: Die Einstellung ist gesperrt, gustos leeres `builders =` kommt also nicht bei zorlock an.

**`--builders` von gusto aus hilft auch nicht** – für einen nicht vertrauenswürdigen Client ebenfalls gesperrt. Die VM wird genutzt, weil zorlocks eigene `/etc/nix/machines` sie aufführt.
