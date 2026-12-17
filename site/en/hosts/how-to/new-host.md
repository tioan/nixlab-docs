# Add a new host

A host appears in several places in the repo, because NixOS and OpenTofu deliberately share no host list (see [What is deliberately not wired](../explanation/nixos-opentofu.md#not-wired)). This guide walks through them in order.

## 1. Provide the machine

Rented VMs are created by hand at the provider; bare metal and the Hackspace VM follow the installation guides in `docs/install-*.md`. The result is a NixOS install with an SSH host key (the host's identity) and a post-quantum age key (`/var/lib/sops-nix/key.txt`, see step 4); both must be known before the install and go to nixos-anywhere through `--extra-files`, for instance.

## 2. Create the configuration

- Create `hosts/<host>/configuration.nix` and `hardware-configuration.nix`.
- Network: describe the links in `nixlab.networking.interfaces.<name>` (static addresses and gateways, or `dhcp.enable` and `acceptRA`), systemd-networkd configures them – see [modules](../../services/reference/modules.md) (`host-network.nix`, `networkd.nix`). Remove `networking.useDHCP` from the generated `hardware-configuration.nix` or leave its `mkDefault`; networkd turns it off.
- Add it to `nixosConfigurations` in `flake.nix`: the host's profiles by their names in `lib/hosts.nix` (`pulled`, `publicVm`, `services`, `homeNuc`, `docsSite`, from the files `profiles/pulled.nix`, `public-vm.nix`, … – `common` is always in) and the modules only it has. `mkHost` adds `hosts/<host>/configuration.nix` itself. A profile the host does not import gets a comment saying why ("does not import profile X because …"). A module reads another nixpkgs as `inputs.<pin>.legacyPackages.${system}`, never as an argument of its own and never as a `specialArgs` entry, a container's included (`checks.no-pin-args`).

## 3. Add it wherever hosts are listed

| File | Entry |
| --- | --- |
| `flake.nix` | `nixosConfigurations.<host>` (profiles and own modules) |
| `inventory.json` | `hosts.<host>` with `"managed": true` – kind, site, owner, unlock (see [Inventory](../reference/inventory.md)) |
| `lib/host-roles.json` | not by hand: `just host-roles` generates it from the configurations, `checks.host-roles` fails while it is behind. The `justfile` (`hosts` for pull, `push_hosts` for push hosts, `maintenance_hosts` for hosts with `services.maintenanceMode.enable`), `terraform/netbird` (one setup key per host, exit nodes, mesh-only names) and `terraform/github` (one deploy key per host) read it. A push host also needs a target with a time slot in `hosts/ursalia/push-deploy.nix` (`checks.push-targets`). The NetBird group is `servers`; a host that does not belong there sets `services.netbirdMesh.setupKeyGroup` in its configuration. A host gets a deploy key if its configuration reads the sops secret `github_deploy_key` (profile `pulled` via `modules/deploy.nix`); write access only with `services.gitDeploy.prebuild.enable` (it pushes `flake.lock`), otherwise read-only. |
| `terraform/desec-tokens`, `terraform/desec-remote` | not by hand: every host with names in `acme-names.json` (`just desec-names`) gets a deSEC token. It is pinned to `lab.publicAddress` (`just public-addresses`); unpinned only where the uplink of its site in `inventory.json` has no static address (ursalia, zorlock: `home`). A host with neither fails `just desec-plan`. |

## 4. sops recipient

Every host has a post-quantum age key (`modules/sops-age-pq.nix`, admin/nixlab#857, #950), and only that one: sops-nix reads no SSH keys (`sops.age.sshKeyPaths = [ ]`), and ssh-to-age is not used. The key must exist before the install, because `sops-install-secrets` needs it at the first activation. So it is generated on the workstation next to the SSH host key, in the same temp directory `$d`, and passed to nixos-anywhere through `--extra-files`:

```bash
age-keygen -pq -o "$d/key.txt" 2>/dev/null && age-keygen -y "$d/key.txt"
```

The output is the recipient for `&<host>-pq`. Then:

```bash
install -d -m 700 "$d/root/var/lib/sops-nix" && install -m 600 "$d/key.txt" "$d/root/var/lib/sops-nix/"
```

The SSH host key (next to it in `$d/root/etc/ssh/`) stays the host's identity and goes into `inventory.json` (`sshHostKeys`, or later via `just inventory-collect`); no age key is derived from it. After the install, `rm -rf "$d"`.

In `.sops.yaml`, add the recipient as the anchor `&<host>-pq` under `keys` and a `creation_rule` for `hosts/<host>/(secrets|netbird|desec|github)\.yaml$` with `*<host>-pq` and `*admin-pq` as recipients. `checks.inventory-sops` requires `&<host>-pq` for every installed host (one with `sshHostKeys` in the inventory) and allows only `age1pq1` recipients in `.sops.yaml` and in every sops file; `checks.sops-recipients` fails until every file the host reads has its key. Back the key up wherever the SSH host key is backed up (`config.services.sopsAgePq.keyFile`); a host whose key is not backed up gets a new one after a reinstall, and its files are re-keyed with `admin-pq` (`sops updatekeys`).

A host with the profile `pulled` also reads the lab cache's shared key `secrets/nix-cache.yaml` (`modules/nix-cache-lab.nix`): add `*<host>-pq` to the rule `secrets/nix-cache\.yaml$` and run `sops updatekeys secrets/nix-cache.yaml` (needs `admin-pq` or `workstation-pq`). `checks.sops-recipients` fails while a host cannot decrypt a file its configuration reads (`sops.secrets.*.sopsFile`): it names the host, the file and the rule.

## 5. Mint keys and tokens

| Recipe | Result | Note |
| --- | --- | --- |
| `just netbird-key <host>` | `hosts/<host>/netbird.yaml` | one-off setup key, **valid for 24 h** – deploy right after; run `just host-roles` first, or Tofu does not know the host |
| `just desec-key <host>` | `hosts/<host>/desec.yaml` | only for hosts with their own certificates |
| `just github-key <host>` | `hosts/<host>/github.yaml` + `github-deploy.pub` | pull hosts only; run `just host-roles` first, or Tofu does not know the host |

Recipes that need sops take the workstation key (`workstation-pq`) from 1Password (on gusto set up by home-manager, see [just recipes](../../operate/reference/recipes.md)).

## 6. Deploy and check

- First deploy within 24 h of `netbird-key`. The host registers itself in the mesh at startup; Tofu finds it by name through `data "netbird_peer"`.
- Run `just host-roles` and `just topology` and commit the results – otherwise `nix flake check` fails.
- `just inventory-collect` (host key, interfaces), set `network`/`ipv4` by hand, then `just inventory-test`; `just mac-switch` on gusto (its known_hosts comes from the inventory) – a new managed host also gets its SSH block there automatically, with `hosts/gusto/ssh/<host>.homelab.example.pub`.
- Add app secrets once the host is running: [Add secrets](../../secrets/how-to/secrets.md).
- Update the docs: [Hosts & roles](../reference/hosts.md), [Services](../../services/reference/services.md).

Next: [Build for aarch64-linux](aarch64-builds.md).
