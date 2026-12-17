# Tutorial 2: Den ersten Host hinzufügen und deployen

`demo` läuft mit NixOS, aber nichts im Lab beschreibt es bisher. Dieses Tutorial gibt ihm eine Konfiguration im Repository, trägt es ins Inventar ein und deployt es von `admin` aus. Danach bestimmt das Repository, was auf `demo` läuft.

## Die Hardware der Maschine

Auf einer neuen Maschine schreibt `nixos-generate-config` die Datei `hardware-configuration.nix`: Platten, Kernel-Module, Netzwerkkarten. In das Verzeichnis des Hosts kopieren:

```bash title="admin"
mkdir -p hosts/demo
scp root@demo:/etc/nixos/hardware-configuration.nix root@demo:/etc/nixos/network.json hosts/demo/
```

!!! note "Im Test nachgestellt"
    `demo` ist eine Test-VM: Ihre Hardware-Datei beschreibt die VM und das Testnetz (`network.json`), und sie muss bleiben, sonst verliert der Test die Maschine. In nixlab kommt die Datei aus der Installation ([Neuen Host aufnehmen](../how-to/new-host.md), Schritt 1).

## Die Konfiguration

Die Konfiguration eines Hosts beginnt bei `hosts/<host>/default.nix`:

```nix title="lab/hosts/demo/default.nix"
# demo: the first host of the practice lab.
{
  imports = [ ./hardware-configuration.nix ];
  networking.hostName = "demo";
  environment.etc."lab-release".text = "demo, deployed from the practice lab\n";
  system.stateVersion = "26.11";
}
```

Was jeder Host bekommt (SSH mit dem Admin-Schlüssel, nix mit Flakes), kommt aus `modules/common.nix`, das `flake.nix` jedem Host hinzufügt.

## Das Inventar

`flake.nix` baut für jeden Host, der in `inventory.json` als verwaltet markiert ist, eine Konfiguration. `demo` eintragen und git die neuen Dateien mitteilen, denn ein Flake sieht nur Dateien, die git kennt:

```bash title="admin"
jq '.hosts.demo = {"kind": "vm", "site": "test", "managed": true}' inventory.json > inventory.json.new
mv inventory.json.new inventory.json
git add flake.lock inventory.json hosts/demo
nix eval .#nixosConfigurations --apply builtins.attrNames
```

Jetzt lautet die Antwort `[ "demo" ]`.

## Deployen

`nixos-rebuild` baut die Konfiguration auf `admin`, kopiert sie nach `demo` und schaltet um:

```bash title="admin"
nixos-rebuild switch --flake .#demo --target-host root@demo
ssh root@demo cat /etc/lab-release
git commit -qm "demo: first host"
```

!!! note "Im Test nachgestellt"
    `admin` hat keinen Cache, aus dem es laden könnte; der Test gibt ihm alles mit, was die Konfigurationen der Tutorials brauchen. In nixlab steht ein Host an mehr Stellen (`nixosConfigurations` in `flake.nix`, `lib/host-roles.json`, die OpenTofu-Module, `.sops.yaml`, siehe [Neuen Host aufnehmen](../how-to/new-host.md)), und ein Pull-Host holt sich seine Konfiguration selbst von GitHub: `just ship` committet und pusht, dann lässt es den Host pullen und umschalten (`just deploy`):

    ```bash title="gusto"
    just ship demo "demo: first host"
    ```

Weiter mit: [Tutorial 3: Den ersten Dienst nur im Mesh veröffentlichen](../../services/tutorial/first-service.md).
