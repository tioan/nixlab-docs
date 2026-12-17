# Tutorial 0: Der Testaufbau

Die Tutorials fassen das echte Lab nicht an. Jedes läuft in einem NixOS-VM-Test mit zwei Maschinen, gegen ein kleines *Übungs-Lab*, das wie nixlab aufgebaut ist:

| Maschine | Steht für | Hat |
| --- | --- | --- |
| `admin` | gusto, die Admin-Workstation | einen Checkout des Übungs-Labs, git, sops, age, `nixos-rebuild` |
| `demo` | einen neuen Host | ein nacktes NixOS mit SSH, sonst nichts |

Die Tutorials bauen aufeinander auf: Tutorial 3 beginnt, wo Tutorial 2 aufgehört hat. Der Test `tutorial-<n>` spielt die Tutorials 0 bis *n* der Reihe nach durch, so wird jedes Tutorial mit allem geprüft, worauf es aufbaut.

## Die Codeblöcke lesen

Der Titel eines Codeblocks sagt, wo er läuft:

- **`admin`** oder **`demo`**: ein Befehl auf dieser Maschine. Der Test führt genau diese Blöcke aus, in dieser Reihenfolge; sie beginnen in `~/lab`, sobald der Checkout da ist.
- **`lab/…`**: eine Datei im Übungs-Lab; mit diesem Inhalt anlegen.
- **`gusto`**: was man im echten Lab tippen würde. Diese Blöcke führt der Test nicht aus.

!!! note "Im Test nachgestellt"
    Der Test hat kein Internet, kein GitHub, keinen YubiKey und kein NetBird. Das Übungs-Lab kommt aus einem lokalen Git-Repository, der Admin-Schlüssel ist eine einfache age-Schlüsseldatei, und das Testnetz steht für das Mesh. Jedes Tutorial sagt, wo es etwas nachstellt.

## Ein Tutorial ausführen

Auf gusto, die Tests bauen auf ursalia:

```bash title="gusto"
just test-vm tutorial-0
```

`just test-vm tutorial-6` führt alle aus. Das Log zeigt jedes Tutorial als Subtest mit der Ausgabe jedes Blocks.

## Der erste Schritt

Von `admin` aus `demo` per SSH erreichen. Den Admin-Schlüssel legt der Test an, wie er auf gusto schon da ist:

```bash title="admin"
ssh root@demo hostname
```

Die Antwort ist `demo`.

Weiter mit: [Tutorial 1: Das Lab verstehen und auschecken](check-out.md).
