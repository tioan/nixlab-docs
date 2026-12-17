# Tutorial 1: Understand and check out the lab

Everything about the lab lives in one git repository: host configurations, shared modules, the inventory of machines. This tutorial checks out the practice lab and finds the same places that nixlab has.

## Check it out

```bash title="admin"
git clone /srv/lab.git lab
```

!!! note "Replayed in the test"
    In the real lab the repository is private on GitHub and gusto has it already:

    ```bash title="gusto"
    git clone git@github.com:admin/nixlab.git
    ```

## Look around

```bash title="admin"
ls -A
git log --oneline
```

| In the practice lab | In nixlab | What it is |
| --- | --- | --- |
| `flake.nix` | `flake.nix` | the entry point: which hosts there are and what they are built from |
| `inventory.json` | `inventory.json` | every machine, managed or not ([Inventory](../../hosts/reference/inventory.md)) |
| `hosts/<host>/` | `hosts/<host>/` | one host's configuration ([Contents of hosts/&lt;host&gt;/](../../hosts/reference/host-directory.md)) |
| `modules/` | `modules/`, `profiles/` | what several hosts share |
| `keys/admin.pub` | the keys in `modules/ssh.nix` | who may log in as root |

The inventory lists the machines. Only hosts with `"managed": true` get a NixOS configuration; so far that is none, `admin` is the workstation:

```bash title="admin"
jq -r '.hosts | to_entries[] | "\(.key): managed=\(.value.managed)"' inventory.json
nix eval .#nixosConfigurations --apply builtins.attrNames
```

The second command prints `[ ]`. It also writes `flake.lock`, which pins the inputs; in nixlab it pins nixpkgs and every other input in the same way ([Inputs and their pins](../../hosts/reference/inputs.md)).

Next: [Tutorial 2: Add and deploy the first host](../../hosts/tutorial/first-host.md).
