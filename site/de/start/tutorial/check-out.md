# Tutorial 1: Das Lab verstehen und auschecken

Alles über das Lab liegt in einem Git-Repository: Host-Konfigurationen, gemeinsame Module, das Inventar der Maschinen. Dieses Tutorial checkt das Übungs-Lab aus und findet dieselben Stellen, die nixlab hat.

## Auschecken

```bash title="admin"
git clone /srv/lab.git lab
```

!!! note "Im Test nachgestellt"
    Im echten Lab liegt das Repository privat auf GitHub, und gusto hat es schon:

    ```bash title="gusto"
    git clone git@github.com:admin/nixlab.git
    ```

## Umsehen

```bash title="admin"
ls -A
git log --oneline
```

| Im Übungs-Lab | In nixlab | Was es ist |
| --- | --- | --- |
| `flake.nix` | `flake.nix` | der Einstieg: welche Hosts es gibt und woraus sie gebaut werden |
| `inventory.json` | `inventory.json` | jede Maschine, verwaltet oder nicht ([Inventar](../../hosts/reference/inventory.md)) |
| `hosts/<host>/` | `hosts/<host>/` | die Konfiguration eines Hosts ([Inhalt von hosts/&lt;host&gt;/](../../hosts/reference/host-directory.md)) |
| `modules/` | `modules/`, `profiles/` | was mehrere Hosts teilen |
| `keys/admin.pub` | die Schlüssel in `modules/ssh.nix` | wer sich als root anmelden darf |

Das Inventar listet die Maschinen. Nur Hosts mit `"managed": true` bekommen eine NixOS-Konfiguration; bisher ist das keiner, `admin` ist die Workstation:

```bash title="admin"
jq -r '.hosts | to_entries[] | "\(.key): managed=\(.value.managed)"' inventory.json
nix eval .#nixosConfigurations --apply builtins.attrNames
```

Der zweite Befehl gibt `[ ]` aus. Er schreibt dabei `flake.lock`, das die Inputs festhält; in nixlab hält es nixpkgs und jeden anderen Input genauso fest ([Inputs und ihre Pins](../../hosts/reference/inputs.md)).

Weiter mit: [Tutorial 2: Den ersten Host hinzufügen und deployen](../../hosts/tutorial/first-host.md).
