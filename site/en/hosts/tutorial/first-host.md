# Tutorial 2: Add and deploy the first host

`demo` runs NixOS, but nothing in the lab describes it yet. This tutorial gives it a configuration in the repository, lists it in the inventory and deploys it from `admin`. Afterwards the repository decides what runs on `demo`.

## The machine's hardware

On a new machine, `nixos-generate-config` writes `hardware-configuration.nix`: disks, kernel modules, network cards. Copy it into the host's directory:

```bash title="admin"
mkdir -p hosts/demo
scp root@demo:/etc/nixos/hardware-configuration.nix root@demo:/etc/nixos/network.json hosts/demo/
```

!!! note "Replayed in the test"
    `demo` is a test VM: its hardware file describes the VM and the test network (`network.json`), and it must stay, or the test loses the machine. In nixlab the file comes from the install ([Add a new host](../how-to/new-host.md), step 1).

## The configuration

A host's configuration starts at `hosts/<host>/default.nix`:

```nix title="lab/hosts/demo/default.nix"
# demo: the first host of the practice lab.
{
  imports = [ ./hardware-configuration.nix ];
  networking.hostName = "demo";
  environment.etc."lab-release".text = "demo, deployed from the practice lab\n";
  system.stateVersion = "26.11";
}
```

What every host gets (SSH with the admin key, nix with flakes) comes from `modules/common.nix`, which `flake.nix` adds to each host.

## The inventory

`flake.nix` builds a configuration for every host marked as managed in `inventory.json`. Add `demo` and tell git about the new files, since a flake sees only files git knows:

```bash title="admin"
jq '.hosts.demo = {"kind": "vm", "site": "test", "managed": true}' inventory.json > inventory.json.new
mv inventory.json.new inventory.json
git add flake.lock inventory.json hosts/demo
nix eval .#nixosConfigurations --apply builtins.attrNames
```

Now the answer is `[ "demo" ]`.

## Deploy

`nixos-rebuild` builds the configuration on `admin`, copies it to `demo` and switches to it:

```bash title="admin"
nixos-rebuild switch --flake .#demo --target-host root@demo
ssh root@demo cat /etc/lab-release
git commit -qm "demo: first host"
```

!!! note "Replayed in the test"
    `admin` has no cache to download from; the test gives it everything the tutorials' configurations need. In nixlab a host is listed in more places (`nixosConfigurations` in `flake.nix`, `lib/host-roles.json`, the OpenTofu modules, `.sops.yaml`, see [Add a new host](../how-to/new-host.md)), and a pull host fetches its own configuration from GitHub: `just ship` commits and pushes, then has the host pull and switch (`just deploy`):

    ```bash title="gusto"
    just ship demo "demo: first host"
    ```

Next: [Tutorial 3: Publish the first service, mesh only](../../services/tutorial/first-service.md).
