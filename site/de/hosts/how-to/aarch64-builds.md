# Für aarch64-linux bauen

Das Lab hat keinen ARM-Server. Builds für `aarch64-linux` – ein Paket für ein ARM-Board, `nixpkgs-review` auf aarch64, ein Image – laufen in einer NixOS-VM auf **zorlock**: dem Linux-Builder von nix-darwin (`nix.linux-builder`) in der VZ-Variante `darwin.linux-builder-vz`: nativ aarch64 auf Apples Virtualization.framework, 6 Kerne, 8 GiB RAM (admin/nixlab#793). Am 2026-12-02 statt neuer Hardware gewählt: Ein Raspberry Pi oder ein RK3588-Board ist um eine Größenordnung langsamer als der M6.

## Bauen { #build }

Von gusto aus, in einem echten Terminal (SSH zu zorlock mit dem YubiKey):

```bash
nix build --eval-store auto --store ssh-ng://zorlock <installable>
```

zum Beispiel `nixpkgs#legacyPackages.aarch64-linux.hello`. Die Flake wird auf gusto ausgewertet, gebaut wird auf zorlock: Dessen nix-daemon reicht jede `aarch64-linux`-Ableitung an die VM weiter. Das klappt als normaler, nicht vertrauenswürdiger Client – an `trusted-users` ändert sich nichts. Das Ergebnis bleibt in zorlocks Store; `nix copy --from ssh-ng://zorlock <pfad>` holt es, wenn es auf gusto gebraucht wird.

Große `nixpkgs-review`-Läufe gehören weiter auf gusto, nicht auf zorlock: Ihre Ergebnisse würden die Platte füllen, die Ollama und paperless-gpt brauchen.

## Die VM läuft nur, solange sie gebraucht wird { #on-demand }

Ollama braucht den Großteil von zorlocks 32 GB und wirft Modelle raus, wenn freier RAM knapp wird. Deshalb läuft die VM nicht dauerhaft – der VZ-Builder aus nixpkgs erledigt das selbst, ohne Lab-Modul:

- **Start:** `vzvm`, der kleine launchd-Dienst, der die VM betreibt, lauscht auf `127.0.0.1:31022`, wohin sich der nix-daemon für `linux-builder` verbindet. Die erste Verbindung bootet den Gast und wird gehalten, bis sein sshd antwortet, etwa 12 Sekunden.
- **Stopp:** Nach 15 Minuten ohne Verbindung schaltet `vzvm` den Gast ab (`virtualisation.vz.idleTimeout`; Voreinstellung von nixpkgs: 10 Minuten). Der nächste Build bootet ihn wieder.
- **Disk:** ephemeral – geleert, wenn der launchd-Job startet (Switch, Neustart, `just builder-down`), nicht zwischen zwei Starts bei Bedarf; dazwischen hält die Garbage Collection im Gast sie im Rahmen.

`vzvm` schreibt ins Systemprotokoll von macOS (Subsystem `systems.applicative.vzvm`: `incoming connection; booting guest`, `no connections for 900s; stopping guest`). Das Gastsystem ist das, das cache.nixos.org gebaut hat; Kerne, RAM, Plattengröße und Leerlaufzeit liest nur der Host. Rosetta bleibt an (Voreinstellung): Abschalten würde den Gast ändern, und ohne Rosetta auf zorlock startet die VM nicht.

Bis 2026-12 war das QEMU plus ein eigener Proxy mit Socket-Aktivierung (`modules/darwin/linux-builder-on-demand.nix`); dieselbe Idee als Option für nix-darwin (nix-darwin/nix-darwin#1922) wurde zugunsten des VZ-Builders geschlossen.

| Rezept | Was es tut |
| --- | --- |
| `just builder-status` | Ob `vzvm` läuft, seine PID und seine letzten Ereignisse (Gast bootet oder stoppt) |
| `just builder-up` | VM vor einer Reihe von Builds booten (zählt als Aktivität) |
| `just builder-down` | VM sofort stoppen statt nach 15 Minuten (leert die Disk) |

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

Weiter mit: [NixOS & OpenTofu](../explanation/nixos-opentofu.md).
