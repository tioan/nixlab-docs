# nixlab – Project documentation

As of: 2026-12-15 · [Deutsch](README.de.md) · [PDF](nixlab-documentation.en.pdf) · [Website](https://tioan.github.io/nixlab-docs/)

nixlab is the flake monorepo for the **homelab.example** homelab: five NixOS hosts, a Mac mini running nix-darwin and the admin workstation gusto (a MacBook, nix-darwin + home-manager), plus three OpenTofu modules for the NetBird account, the deSEC API tokens and the GitHub repositories with their deploy keys. Everything is operated through a `justfile` from gusto; the hosts pull their own configuration from the private GitHub repo and update themselves overnight.

New here? Read [Architecture in 5 minutes](#architecture-in-5-minutes) first. What this documentation is and what the public version leaves out: [About this documentation](#about-this-documentation).

## Learning path

The tutorials build on each other and run in a NixOS VM test, not on the real hosts; each one says which steps it only replays.

0. [The test setup](#tutorial-0-the-test-setup)
1. [Understand and check out the lab](#tutorial-1-understand-and-check-out-the-lab)
2. [Add and deploy the first host](#tutorial-2-add-and-deploy-the-first-host)
3. [Publish the first service, mesh only](#tutorial-3-publish-the-first-service-mesh-only)
4. [Put the service behind SSO and the proxy](#tutorial-4-put-the-service-behind-sso-and-the-proxy)
5. [Create and rotate a secret](#tutorial-5-create-and-rotate-a-secret)
6. [Monitoring, backup and restore test](#tutorial-6-monitoring-backup-and-restore-test)

## I want to …

<div class="grid cards" markdown>

-   **… add a host**

    ---

    [Add a new host](#add-a-new-host) · [Hosts & roles](#hosts--roles) · [Inventory](#inventory)

-   **… publish a service**

    ---

    [Publish a new service](#publish-a-new-service) · [Services](#services-1) · [Add public DNS records](#add-public-dns-records)

-   **… add or rotate a secret**

    ---

    [Add secrets](#add-secrets) · [Rotate keys](#rotate-keys)

-   **… deploy a change**

    ---

    [Deployment & operations](#deployment--operations) · [Test a branch on a host before merging](#test-a-branch-on-a-host-before-merging)

-   **… find out what broke**

    ---

    [Troubleshooting](#troubleshooting) · [Failure modes](#failure-modes) · [Monitoring](#monitoring)

-   **… find where something is configured**

    ---

    [Where do I change what?](#where-do-i-change-what) · [Repository layout](#repository-layout)

</div>

## Tutorial 0: The test setup

The tutorials do not touch the real lab. Each one runs in a NixOS VM test with two machines, against a small *practice lab* that is shaped like nixlab:

| Machine | Stands in for | Has |
| --- | --- | --- |
| `admin` | gusto, the admin workstation | a checkout of the practice lab, git, sops, age, `nixos-rebuild` |
| `demo` | a new host | a bare NixOS install with SSH, nothing else |

The tutorials build on each other: tutorial 3 starts where tutorial 2 ended. The test `tutorial-<n>` runs tutorials 0 to *n* in order, so every tutorial is checked with everything it builds on.

### How to read the code blocks

A code block's title says where it runs:

- **`admin`** or **`demo`**: a command on that machine. The test runs exactly these blocks, in this order; they start in `~/lab` once the checkout exists.
- **`lab/…`**: a file in the practice lab; write it with this content.
- **`gusto`**: what you would type in the real lab. The test does not run these.

> **Replayed in the test**
>
> The test has no internet, no GitHub, no YubiKey and no NetBird. The practice lab comes from a local git repository, the admin key is a plain age key file, and the test network stands in for the mesh. Each tutorial says where it replays something.

### Run a tutorial

On gusto, the tests build on ursalia:

```bash title="gusto"
just test-vm tutorial-0
```

`just test-vm tutorial-6` runs all of them. The logs show each tutorial as a subtest with the output of every block.

### The first step

From `admin`, reach `demo` over SSH. The admin key is set up by the test, as it is on gusto:

```bash title="admin"
ssh root@demo hostname
```

The answer is `demo`.

Next: [Tutorial 1: Understand and check out the lab](#tutorial-1-understand-and-check-out-the-lab).

## Tutorial 1: Understand and check out the lab

Everything about the lab lives in one git repository: host configurations, shared modules, the inventory of machines. This tutorial checks out the practice lab and finds the same places that nixlab has.

### Check it out

```bash title="admin"
git clone /srv/lab.git lab
```

> **Replayed in the test**
>
> In the real lab the repository is private on GitHub and gusto has it already:
>
> ```bash title="gusto"
> git clone git@github.com:admin/nixlab.git
> ```

### Look around

```bash title="admin"
ls -A
git log --oneline
```

| In the practice lab | In nixlab | What it is |
| --- | --- | --- |
| `flake.nix` | `flake.nix` | the entry point: which hosts there are and what they are built from |
| `inventory.json` | `inventory.json` | every machine, managed or not ([Inventory](#inventory)) |
| `hosts/<host>/` | `hosts/<host>/` | one host's configuration ([Contents of hosts/&lt;host&gt;/](#contents-of-hostshost)) |
| `modules/` | `modules/`, `profiles/` | what several hosts share |
| `keys/admin.pub` | the keys in `modules/ssh.nix` | who may log in as root |

The inventory lists the machines. Only hosts with `"managed": true` get a NixOS configuration; so far that is none, `admin` is the workstation:

```bash title="admin"
jq -r '.hosts | to_entries[] | "\(.key): managed=\(.value.managed)"' inventory.json
nix eval .#nixosConfigurations --apply builtins.attrNames
```

The second command prints `[ ]`. It also writes `flake.lock`, which pins the inputs; in nixlab it pins nixpkgs and every other input in the same way ([Inputs and their pins](#inputs-and-their-pins)).

Next: [Tutorial 2: Add and deploy the first host](#tutorial-2-add-and-deploy-the-first-host).

## Architecture in 5 minutes

### The pieces

- **Hosts:** three rented VMs carry the public services (grammi, zummi, aldrin), ursalia, tummi and zorlock sit at home, cuckoosegg in the Hackspace, remote-collector at the remote site; gusto, a MacBook, is the admin workstation. → [Hosts & roles](#hosts--roles)
- **One repo for everything:** NixOS and nix-darwin configurations, modules, OpenTofu, DNS and these docs live in this flake. → [Repository layout](#repository-layout)
- **Mesh:** every server is in a NetBird mesh; root SSH exists only there. The control plane runs on grammi, login goes through Pocket ID on zummi. → [Network](#network), [Access](#access)
- **Ingress:** only 22/80/443 are open to the public; grammi's reverse proxy publishes the services, behind SSO where they need it. → [Publish a new service](#publish-a-new-service)
- **Secrets:** sops-nix with age keys; every host can decrypt only its own files. → [Secrets](#secrets-sops-nix-age)

### NixOS and OpenTofu

*"Did you wire NixOS and OpenTofu together somehow?"* **Yes, but deliberately loosely – through files in the repo, not through a shared tool.** OpenTofu writes sops-encrypted files into `hosts/<host>/` that the NixOS modules read at build time, and both sides read the same service list `hosts/grammi/proxy-services.json`. No terranix, no Tofu run from within Nix. → [NixOS & OpenTofu](#nixos--opentofu)

### How a change gets out

1. Change the repo on gusto, check it (`nix flake check`), open a pull request.
2. Optionally try the branch on one host before the merge (`just try-confirm`, rolls back by itself unless confirmed). → [Test a branch on a host before merging](#test-a-branch-on-a-host-before-merging)
3. After the merge the pull hosts take `main` themselves: ursalia updates the inputs and builds every host at night, the others pull and switch in their reboot window; push hosts are deployed from ursalia. → [Deployment & operations](#deployment--operations)

### How the lab watches itself

Metrics and logs of every host go to grammi (VictoriaMetrics, VictoriaLogs, Grafana); alerts become GitHub issues. Backups go to Garage S3 on aldrin, and a restore test runs them back in a VM. → [Monitoring](#monitoring), [Test a restore](#test-a-restore)

Next: [The test setup](#tutorial-0-the-test-setup), the start of the learning path.

## About this documentation

> This documentation describes a private repo. The domain and internal addresses are replaced with example values: the domain with `homelab.example` ([RFC 2606](https://www.rfc-editor.org/rfc/rfc2606)), IPv4 per [RFC 5737](https://www.rfc-editor.org/rfc/rfc5737) (`192.0.2.0/24`, `198.51.100.0/24`, `203.0.113.0/24`), IPv6 per [RFC 3849](https://www.rfc-editor.org/rfc/rfc3849) (`2001:db8::/32`), the tailnet name with `example-tailnet.ts.net`. The real mesh range is a /22 out of RFC 1918. Modules, documentation and build tooling were written together with Claude (Anthropic). License: [MIT](LICENSE).

Audience: people who can read NixOS flakes, sops-nix and Terraform/OpenTofu. The tutorials assume less: they start from a checkout and explain each step.

### How it is organised

One tab per topic (Operate, Network & access, Secrets & keys, Services, Hosts & inventory). Every topic has up to four sections, after [Diátaxis](https://diataxis.fr/):

| Section | Kind of page | Answers |
| --- | --- | --- |
| Learn | tutorial | "Show me, step by step." The tutorials build on each other and run as NixOS VM tests. |
| Do | how-to | "How do I get this one task done?" |
| Understand | explanation | "Why is it built this way?" |
| Look up | reference | "What exactly is there?" |

A section a topic does not have yet is listed as missing on the topic's page, not filled with a placeholder.

### Two languages, two builds

Every page exists in English and German. The site is built twice: a private build with the real values and a few pages that stay private (host names, default subnets, the KVM bridge, the install guides), and a public build with example values instead of the domain and addresses. `nix flake check` checks that no private page and no link to one gets into the public build.

The sources are the Markdown files in `docs/site/<lang>/<topic>/<section>/`; the navigation is in `docs/zensical.<lang>.toml`.

Next: [Repository layout](#repository-layout).

## Repository layout

One flake, `nixosConfigurations` for seven hosts plus `darwinConfigurations` for the two Macs (zorlock, gusto) and one `devShell` for working on the repo. Every host is built by `mkHost` or `mkDarwin` (`lib/hosts.nix`) from its profiles (`profiles/*.nix`) and the modules only it has; a profile it does not import is missing with the reason in a comment next to it.

| Path | Contents |
| --- | --- |
| `flake.nix` / `flake.lock` | Inputs, host definitions, packages, `lib.topology`, `lib.inventory`, `checks` |
| `lib/hosts.nix` | `mkHost` and `mkDarwin`: profiles + own modules + `hosts/<host>/configuration.nix`, module arguments `inputs` and `inventory` |
| `profiles/` | Module lists several hosts share: `common`, `pulled`, `public-vm`, `services`, `home-nuc`, `docs-site`, `darwin` |
| `modules/` | The modules shared by the hosts, one file each; what each does and its options: [Modules](#modules) |
| `modules/darwin/` | For the Macs: `apps-lab.nix` (the lab's part of the input `darwin-apps`: Homebrew policy and apps file) and `sounds.nix` on both, plus `acme-caa.nix` and `restic-lab.nix` on zorlock |
| `hosts/gusto/` | The workstation: `configuration.nix` (system, casks, macOS settings), `home.nix` and `ssh.nix` (home-manager), `ssh/*.pub` (public halves of the 1Password SSH keys) |
| `.envrc` | direnv: loads the flake's devShell (sops, age, tofu, …) in the checkout |
| `hosts/<host>/` | `configuration.nix`, hardware, service modules, sops files (`secrets.yaml`, `netbird.yaml`, `desec.yaml`) |
| `pkgs/` | Own packages, listed once in `pkgs/default.nix`: on every host as `pkgs.nixlab.<name>` (the flake's `overlays.default`), on the workstation as `nix build .#<name>`. Hosts never call a package file themselves (`checks.own-packages`) |
| `terraform/netbird/` | OpenTofu: NetBird account, policies, DNS zones, reverse proxy services, people/groups (incl. Pocket ID) |
| `terraform/desec-tokens/` | OpenTofu: narrowly scoped deSEC tokens per host for DNS-01 |
| `terraform/github/` | OpenTofu: the repositories `nixlab` (private) and `nixlab-docs` (public), deploy keys per host |
| `terraform/garage/` | OpenTofu: buckets, keys and permissions in Garage on aldrin (lifecycle rules by hand) |
| `topology.nix` | Generates the Grafana topology dashboard from the host configs |
| `inventory.json` / `lib/inventory-lab.nix` | Lab inventory (every machine: kind, site, uplink, relations, unlock) and its validation, see [Inventory](#inventory) |
| `inventory.schema.json` | JSON Schema for editing `inventory.json`, generated |
| `tests/` | Tests evaluated by `nix flake check` (`inventory-lab.nix`) |
| `justfile` / `just/` | All operational workflows (`just --list`): the `justfile` holds the shared settings (`hosts`, `mesh`) and imports `just/<area>.just` – deploy, mac, inventory, docs, tests, tofu (desec-\*, …), netbird-\*, secrets, dns-\*; longer shell lives in `scripts/` |
| `docs/` | This project documentation: pages under `site/{de,en}/`, Zensical config, build (`build.sh`, `site-src.sh`, `assemble.py`, `gen-reference.py`, `gen-llms.py`), the private site's package (`package.nix`) and what it would otherwise load from third parties – fonts, glightbox (`assets.nix`), install guides (ursalia, cuckoosegg, gusto), drafts of upstream issues |
| `dns/` | Public DNS zones for DNSControl (`dnsconfig.js`) and the providers' sops-encrypted credentials, see `dns/README.md` |
| `.sops.yaml` | age recipients per host, `admin` (offline recovery) and `workstation` (1Password) |

Next: [Where do I change what?](#where-do-i-change-what).

## Where do I change what?

Which file is responsible for which change, how often that happens, and what to do afterwards.

| What | Where | How often | Afterwards |
| --- | --- | --- | --- |
| A service, package or option on one host | `hosts/<host>/*.nix` | often | `just ship <host> "…"` |
| Something for all hosts | `modules/*.nix` | now and then | `just ship-all "…"`; new module: public or in `docs/modules-private.txt`? |
| A name behind the reverse proxy (grammi) | `hosts/grammi/proxy-services.json`; on another host `terraform/netbird/proxy-names.json` and a resource in `reverse-proxy.tf` | rarely | `just dns-gen`, `just dns-push`, deploy grammi, `just netbird-apply` |
| A mesh-only name | the host's configuration: `lab.vhosts.<name>.meshOnly`, otherwise `lab.meshNames` (`modules/mesh-names.nix`) | rarely | `just host-roles`, `just netbird-apply`, deploy the host |
| Who may read the private docs | group `admin-workstations` (`terraform/netbird/hackspace.tf`, peer names) | rarely | `just netbird-apply`, commit `admin-peers.json`, deploy aldrin and ursalia |
| NetBird policies, groups, people, routes | `terraform/netbird/*.tf` | rarely | `just netbird-plan`, `just netbird-apply` |
| Who may use the exit nodes | Pocket ID group `exit-nodes` (auth.homelab.example) | rarely | `just netbird-apply` |
| Which hosts are exit nodes | `services.netbirdExitNode` in the host's configuration (`modules/netbird-exit-node.nix`) | very rarely | `just host-roles`, deploy the host, `just netbird-apply` |
| A host deployed by push | `services.pushDeploy.targets` in `hosts/ursalia/push-deploy.nix` (time slot per host); `checks.push-targets` fails while a push host is missing | very rarely | `just push-key <host>`, deploy ursalia |
| A VM's public address | `lab.publicAddress` in `hosts/<host>/configuration.nix` | very rarely | `just public-addresses` and `just dns-gen`, commit; deploy the public VMs (CrowdSec allow list), `just desec-apply`, `just dns-push` |
| Public DNS records ([how-to](#add-public-dns-records)) | a host's own: `lab.dnsAliases` or `services.dnscontrol` in its configuration (`modules/dns-lab.nix`); the reverse proxy's names: `proxy-services.json`, `terraform/netbird/proxy-names.json`; the rest: `dns/dnsconfig.js` | rarely | `just dns-gen` (generated part), `just dns-preview`, `just dns-push`, commit |
| What a deSEC token may do | `terraform/modules/desec-acme-tokens/` (ACME), `terraform/modules/desec-zone-token/` (DNSControl), `terraform/desec-tokens/main.tf`, `terraform/desec-remote/main.tf`; zones per account in `terraform/desec-accounts.json` | rarely | `just desec-apply [account]` |
| Repositories, deploy keys | `terraform/github/` | rarely | `just github-plan`, `just github-apply` |
| Version of an automatically updated input | `flake.lock` | nightly, automatic | – |
| Version of a separately pinned input | `flake.lock` (`nix flake update <input>`) | by hand | deploy the hosts that use it |
| A package version nixpkgs has not caught up with (security fix) | `modules/hotfixes/` or `hotfix` in the host module | when needed | deploy; remove once the build warns – [Hotfix a package](#hotfix-a-package) |
| Test a topic on a host before merging | the topic's worktree | when needed | `just try <host>`, after the merge `just deploy <host>` – [Test a branch before merging](#test-a-branch-on-a-host-before-merging) |
| Grafana dashboard | `hosts/grammi/dashboards/*.json` | now and then | deploy grammi |
| Add, rename or drop a metric | the writer, plus `tests/metrics/fixtures/<slug>.prom` and `tests/metrics/exceptions.nix` ([Metric names](#metric-names-and-the-lint-check)) | now and then | gate `fmt` and `check` (`metrics-lint`, `metrics-names`) |
| Topology (new host, exporter, vhost) | generated by `topology.nix` | when needed | `just topology`, commit |
| Machine data: kind, hardware, site, uplink, power, unlock, networks, interfaces, host keys | `inventory.json` | with every new device | `just inventory-collect`, `just inventory-test` ([Inventory](#inventory)) |
| An app or CLI tool on the workstation | `hosts/gusto/configuration.nix` (cask) or `hosts/gusto/home.nix` (CLI) | when needed | `just mac-diff`, `just mac-switch` |
| Homebrew policy of the Macs | [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) (input `darwin-apps`, `just bump darwin-apps <tag>`), on in `modules/darwin/apps-lab.nix` | rarely | `just mac-switch` on every Mac with Homebrew |
| Versions of the casks | `flake.lock` (Homebrew inputs) | by hand | `just mac-upgrade`, commit |
| Inventory format (fields, kinds) | `extraSpec` in `lib/inventory-lab.nix`, or the input `homelab-inventory` | rarely | `just inventory-schema`, test case, docs |
| A host's secrets | `hosts/<host>/secrets.yaml` | rarely | [Add secrets](#add-secrets) |
| This documentation | `docs/site/{de,en}/` | with every change | `just docs` |

Next: [Operate](#operate).

## Operate

How changes reach the hosts, how the lab watches itself and what to do when something breaks.

<div class="grid cards" markdown>

-   **Learn**: step by step, builds on the previous tutorial

    ---

    - [6. Monitoring, backup and restore test](#tutorial-6-monitoring-backup-and-restore-test)

-   **Do**: one task, its steps

    ---

    - [Maintenance mode](#maintenance-mode)
    - [Software on the Macs](#software-on-the-macs)
    - [Hotfix a package](#hotfix-a-package)
    - [Test a branch on a host before merging](#test-a-branch-on-a-host-before-merging)
    - [Test a restore](#test-a-restore)
    - [Test an app against OIDC providers, proxies and databases](#test-an-app-against-oidc-providers-proxies-and-databases)

-   **Understand**: why it is built this way

    ---

    - [Deployment & operations](#deployment--operations)
    - [Monitoring](#monitoring)
    - [Failure modes](#failure-modes)
    - [Recovery order](#recovery-order)

-   **Look up**: facts to look up

    ---

    - [just recipes](#just-recipes)
    - [Troubleshooting](#troubleshooting)

</div>

Next: [Tutorial 6: Monitoring, backup and restore test](#tutorial-6-monitoring-backup-and-restore-test).

## Tutorial 6: Monitoring, backup and restore test

The last tutorial makes `demo` something one can run: it reports metrics, backs its data up every night, and the backup is proven by a restore.

### Metrics and backup

```nix title="lab/hosts/demo/monitoring.nix"
# Host metrics for the monitoring, mesh only.
{
  services.prometheus.exporters.node.enable = true;
  networking.firewall.interfaces.eth1.allowedTCPPorts = [ 9100 ];
}
```

```nix title="lab/hosts/demo/backup.nix"
# A nightly restic backup of demo's data, its password a sops secret.
{ config, ... }:
{
  sops.secrets.restic.sopsFile = ./secrets.yaml;
  services.restic.backups.local = {
    repository = "/var/backup/restic";
    passwordFile = config.sops.secrets.restic.path;
    paths = [ "/var/lib/demo-data" ];
    initialize = true;
    timerConfig.OnCalendar = "daily";
  };
}
```

```nix title="lab/hosts/demo/default.nix"
# demo: the first host of the practice lab.
{
  imports = [
    ./hardware-configuration.nix
    ./backup.nix
    ./hello.nix
    ./keys.nix
    ./monitoring.nix
    ./proxy.nix
  ];
  networking.hostName = "demo";
  environment.etc."lab-release".text = "demo, deployed from the practice lab\n";
  system.stateVersion = "26.11";
}
```

The backup's password is one more secret in demo's file:

```bash title="admin"
sops set hosts/demo/secrets.yaml '["restic"]' "\"$(openssl rand -hex 24)\""
git add hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
git commit -qm "demo: metrics and backup"
```

### Metrics

The node exporter answers on the mesh:

```bash title="admin"
curl -fsS http://demo:9100/metrics | grep '^node_boot_time_seconds'
```

> **Replayed in the test**
>
> Nothing collects the metrics in the test. In nixlab vmagent on every host sends its metrics over the mesh to VictoriaMetrics on grammi (through vmauth, write only), Grafana shows them and alerts become GitHub issues ([Monitoring](#monitoring)).

### Back up

Some data, a backup run by hand instead of waiting for the night, and the snapshot it made:

```bash title="demo"
mkdir -p /var/lib/demo-data
echo "keep me" > /var/lib/demo-data/note.txt
systemctl start restic-backups-local.service
restic-local snapshots
```

`restic-local` is the wrapper NixOS makes for the backup `local`: restic with its repository and password.

### Restore

A backup counts only once a restore worked. Lose the file and get it back:

```bash title="demo"
rm /var/lib/demo-data/note.txt
restic-local restore latest --target /
cat /var/lib/demo-data/note.txt
```

> **Replayed in the test**
>
> The repository is a directory on `demo` itself, which no real backup should be. In nixlab restic writes to Garage S3 on aldrin, and `just restore-test <host>` brings a whole host (today grammi, zummi or sunni) back from it into a throwaway VM and measures how long that takes ([Test a restore](#test-a-restore)).

That is the end of the learning path. Where to go from here: the **Do** and **Understand** sections of each topic, starting with [Deployment & operations](#deployment--operations).

## Maintenance mode

A service can be closed for maintenance without stopping it: whoever opens it gets a page with status 503, the reason and `Retry-After`; the service itself keeps running and stays reachable for tests. The same page appears with 502 or 504 when the service does not answer – during a `switch`, say. Module: the flake input [nixos-maintenance-mode](https://github.com/tioan/nixos-maintenance-mode) (the machinery), the lab's settings in `modules/maintenance-lab.nix`.

### How it works

Every HTTP path to a service ends at nginx or Traefik on the host the service runs on – the path through the NetBird reverse proxy too, which only passes requests on. That is where the maintenance switch and the error pages sit; which software it is, is a detail per host.

<figure class="nx-diagram">
<svg viewBox="0 0 680 530" role="img" aria-label="Paths to the services: every HTTP path ends at nginx or Traefik on the target host, where the maintenance switch and the error pages sit" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-teal rect{fill:#e1f5ee;stroke:#0f6e56}.nx-teal .nx-t{fill:#04342c}.nx-teal .nx-s{fill:#0f6e56}</style>
<text class="nx-s" x="62" y="30" text-anchor="middle">Source</text>
<text class="nx-s" x="172" y="30" text-anchor="middle">grammi entry</text>
<text class="nx-s" x="298" y="30" text-anchor="middle">Proxy</text>
<text class="nx-s" x="432" y="30" text-anchor="middle">Front at target</text>
<text class="nx-s" x="584" y="30" text-anchor="middle">Services</text>
<g class="nx-gray"><rect x="20" y="48" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="78" text-anchor="middle">Internet</text></g>
<path class="nx-line" d="M104 73 H368"/><path class="nx-line" d="M362 69 L368 73 L362 77"/>
<a data-target="nginx" tabindex="0" role="link" class="nx-teal"><rect x="370" y="48" width="124" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="432" y="70" text-anchor="middle">nginx</text><text class="nx-s" x="432" y="87" text-anchor="middle">aldrin, zummi</text></a>
<path class="nx-line" d="M494 73 H506"/><path class="nx-line" d="M500 69 L506 73 L500 77"/>
<g class="nx-gray"><rect x="508" y="48" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="69" text-anchor="middle">s3.aldrin, cloud,</text><text class="nx-s" x="584" y="85" text-anchor="middle">auth</text></g>
<g class="nx-gray"><rect x="20" y="110" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="140" text-anchor="middle">Internet</text></g>
<path class="nx-line" d="M104 135 H116"/><path class="nx-line" d="M110 131 L116 135 L110 139"/>
<g class="nx-gray"><rect x="118" y="110" width="108" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="172" y="140" text-anchor="middle">Traefik :443</text></g>
<path class="nx-line" d="M226 135 H238"/><path class="nx-line" d="M232 131 L238 135 L232 139"/>
<g class="nx-gray"><rect x="240" y="110" width="116" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="298" y="140" text-anchor="middle">netbird-proxy</text></g>
<path class="nx-line" d="M356 135 H368"/><path class="nx-line" d="M362 131 L368 135 L362 139"/>
<a data-target="nginx" tabindex="0" role="link" class="nx-teal"><rect x="370" y="110" width="124" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="432" y="132" text-anchor="middle">nginx</text><text class="nx-s" x="432" y="149" text-anchor="middle">ursalia :8092</text></a>
<path class="nx-line" d="M494 135 H506"/><path class="nx-line" d="M500 131 L506 135 L500 139"/>
<g class="nx-gray"><rect x="508" y="110" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="140" text-anchor="middle">paperless</text></g>
<g class="nx-gray"><rect x="20" y="172" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="202" text-anchor="middle">Internet</text></g>
<path class="nx-line" d="M104 197 H116"/><path class="nx-line" d="M110 193 L116 197 L110 201"/>
<g class="nx-gray"><rect x="118" y="172" width="108" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="172" y="202" text-anchor="middle">Traefik :443</text></g>
<path class="nx-line" d="M226 197 H238"/><path class="nx-line" d="M232 193 L238 197 L232 201"/>
<g class="nx-gray"><rect x="240" y="172" width="116" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="298" y="202" text-anchor="middle">netbird-proxy</text></g>
<path class="nx-line" d="M356 197 H368"/><path class="nx-line" d="M362 193 L368 197 L362 201"/>
<a data-target="traefik" tabindex="0" role="link" class="nx-teal"><rect x="370" y="172" width="124" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="432" y="194" text-anchor="middle">Traefik :8090</text><text class="nx-s" x="432" y="211" text-anchor="middle">all grammi apps</text></a>
<path class="nx-line" d="M494 197 H506"/><path class="nx-line" d="M500 193 L506 197 L500 201"/>
<g class="nx-gray"><rect x="508" y="172" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="193" text-anchor="middle">vm, vl, rezepte,</text><text class="nx-s" x="584" y="209" text-anchor="middle">grist, logs, metrics</text></g>
<g class="nx-gray"><rect x="20" y="234" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="264" text-anchor="middle">Mesh</text></g>
<path class="nx-line" d="M104 259 H368"/><path class="nx-line" d="M362 255 L368 259 L362 263"/>
<a data-target="nginx" tabindex="0" role="link" class="nx-teal"><rect x="370" y="234" width="124" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="432" y="256" text-anchor="middle">nginx</text><text class="nx-s" x="432" y="273" text-anchor="middle">ursalia :443</text></a>
<path class="nx-line" d="M494 259 H506"/><path class="nx-line" d="M500 255 L506 259 L500 263"/>
<g class="nx-gray"><rect x="508" y="234" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="264" text-anchor="middle">paperless</text></g>
<g class="nx-gray"><rect x="20" y="296" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="326" text-anchor="middle">Internet</text></g>
<path class="nx-line" d="M104 321 H238"/><path class="nx-line" d="M232 317 L238 321 L232 325"/>
<g class="nx-gray"><rect x="240" y="296" width="116" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="298" y="318" text-anchor="middle">netbird-proxy</text><text class="nx-s" x="298" y="335" text-anchor="middle">:8883, TCP only</text></g>
<path class="nx-line" d="M356 321 H368"/><path class="nx-line" d="M362 317 L368 321 L362 325"/>
<g class="nx-gray"><rect x="370" y="296" width="124" height="50" rx="8" stroke-width="1" stroke-dasharray="5 4"/><text class="nx-t" x="432" y="326" text-anchor="middle">none</text></g>
<path class="nx-line" d="M494 321 H506"/><path class="nx-line" d="M500 317 L506 321 L500 325"/>
<g class="nx-gray"><rect x="508" y="296" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="326" text-anchor="middle">mqtt (Home Assistant)</text></g>
<g class="nx-gray"><rect x="20" y="358" width="84" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="62" y="388" text-anchor="middle">Internet</text></g>
<path class="nx-line" d="M104 383 H116"/><path class="nx-line" d="M110 379 L116 383 L110 387"/>
<g class="nx-gray"><rect x="118" y="358" width="108" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="172" y="388" text-anchor="middle">Traefik :443</text></g>
<path class="nx-line" d="M226 383 H238"/><path class="nx-line" d="M232 379 L238 383 L232 387"/>
<g class="nx-gray"><rect x="240" y="358" width="116" height="50" rx="8" stroke-width="1"/><text class="nx-t" x="298" y="380" text-anchor="middle">netbird-proxy</text><text class="nx-s" x="298" y="397" text-anchor="middle">target switched</text></g>
<path class="nx-line" d="M356 383 H368" stroke-dasharray="5 4"/><path class="nx-line" d="M362 379 L368 383 L362 387"/>
<a data-target="proxy-maintenance" tabindex="0" role="link" class="nx-teal"><rect x="370" y="358" width="124" height="50" rx="8" stroke-width="1" stroke-dasharray="5 4"/><text class="nx-t" x="432" y="380" text-anchor="middle">Maintenance page</text><text class="nx-s" x="432" y="397" text-anchor="middle">grammi :8090</text></a>
<g class="nx-gray"><rect x="508" y="358" width="152" height="50" rx="8" stroke-width="1"/><text class="nx-s" x="584" y="379" text-anchor="middle">when the target host</text><text class="nx-s" x="584" y="395" text-anchor="middle">is down entirely</text></g>
<a data-target="switching" tabindex="0" role="link" class="nx-teal"><rect x="20" y="430" width="640" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="453" text-anchor="middle">Shared on every host with a front</text><text class="nx-s" x="340" y="472" text-anchor="middle">Flag in /var/lib/maintenance · page 503/502/504 · bypass cookie</text></a>
<g class="nx-teal"><rect x="20" y="504" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="42" y="515">maintenance check and error pages</text>
<g class="nx-gray"><rect x="340" y="504" width="14" height="14" rx="3" stroke-width="1" stroke-dasharray="3 2"/></g><text class="nx-s" x="362" y="515">dashed: proxy maintenance, only when needed</text>
</svg>
</figure>

- **Flag**: `/var/lib/maintenance/<fqdn>` (or `all` for the whole host). The file's content is the reason on the page. Flags survive a reboot – maintenance stays on until someone ends it.
- **Page**: a small program on every host (`maintenance-responder`, 127.0.0.1:8089 only, started on demand by systemd). It decides between maintenance (503) and failure (502/504) the same way for nginx and Traefik.
- **Bypass**: one cookie for every name under `homelab.example` that keeps the service reachable in the browser despite maintenance.

### Switching on and off

From the workstation; the host is looked up in `inventory.json`:

```bash
just maintenance paperless on "Paperless upgrade, until about 10 pm"
```

```bash
just maintenance paperless off
```

```bash
just maintenance list
```

The recipes only reach hosts with maintenance mode (`services.maintenanceMode.enable`, `maintenance` in `lib/host-roles.json`); `just maintenance list` asks exactly these, and `just maintenance` skips any other host with a message. A name without a dot gets `.homelab.example` appended. A whole host (every name with a maintenance switch there):

```bash
just maintenance all on "Moving to new hardware" aldrin
```

```bash
just maintenance all off "" aldrin
```

On the host itself the same works with `maintenance on|off|status`. Neither nginx nor Traefik needs a reload; nginx checks the flag on every request, Traefik picks the change up after two to four seconds.

Which names have a maintenance switch:

| Host | Names | Front |
| --- | --- | --- |
| aldrin | `s3.aldrin`, `cloud` | nginx |
| zummi | `auth` | nginx |
| ursalia | `paperless` (443 and the proxy listener 8092) | nginx |
| grammi | every name in `hosts/grammi/proxy-services.json` | Traefik `:8090` |

Side effects: `s3.aldrin` in maintenance means every host's nightly restic backup fails; `auth` in maintenance means nobody can log in anew through Pocket ID. `garage-ui` only has the error pages: its 443 is open publicly, and the maintenance check would run before its mesh-only `allow`/`deny`.

The panel "Public availability" of the dashboard Homelab / Hosts Overview shows a closed web name as "maintenance", about a minute or two after the switch. On Homelab / Public endpoints every probe that fails because of a maintenance, of a web name or a device, shows "maintenance"; the others, such as the redirect on port 80 or the DNS records, stay "up".

The alert PublicServiceDown stays quiet for a closed web name, except for its DNS records, its port 80 and when the host behind it is down.

### Devices

A device (any host in `inventory.json`: `aldrin`, `ap-dachboden`, `sw-dachboden`) has no page to show. Maintenance silences its alerts in Alertmanager on grammi; it takes effect at once, without a commit or deploy:

```bash
just maintenance sw-dachboden on "switched off until installed in the attic (#273)" 2027-01-31
```

```bash
just maintenance sw-dachboden off
```

The fourth argument says how long: `12h`, `7d` or the last day (`2027-01-31`, ends 00:00 UTC the day after); without it 24 hours. A reason is required. `just maintenance list` shows the silenced devices and the web names in maintenance together.

The panel "Public availability" of the dashboard Homelab / Hosts Overview shows such a device as "maintenance" instead of "down", about a minute or two after the switch (`hosts/grammi/device-maintenance.nix`); if it answers, it stays "up".

The same silences are listed, made and ended at [alertmanager.homelab.example](https://alertmanager.homelab.example) (Silences) and in Grafana under Alerting, Silences, Alertmanager "Alertmanager".

- The issues of the silenced alerts close. When a silence ends and an alert still fires, it comes back with the next notification, at the latest after 12 hours.
- `just maintenance` leaves security rules, the Watchdog and `AlertIssuesFailing` alone (label `mute="never"`). A silence made by hand in a web UI does not, unless it has the matcher `mute!="never"`.
- `off` ends the silences of the whole device. Silences of single alerts stay and are named.

### Seeing the service anyway

1. Copy the token to the clipboard (it is never shown):

    ```bash
    just maintenance-key
    ```

2. Open `https://<name>/_maintenance/bypass`, e.g. `https://paperless.homelab.example/_maintenance/bypass`, and paste the token.

The cookie holds for 12 hours for every name under `homelab.example`, including the way back after logging in at Pocket ID. To remove it: `https://<name>/_maintenance/clear`. The bypass is a convenience, not a security boundary – login, the proxy's SSO and mesh-only restrictions still apply. The token is in `hosts/<host>/maintenance.yaml` (sops, the same token on every host with maintenance mode); to rotate it: delete all of these files, run `just maintenance-token`, commit, deploy those hosts.

The key is sent through a form, not as `?key=` in the address: addresses end up in the access logs, and those are shipped to VictoriaLogs.

### Testing behind maintenance with ssh -L

For checks without a browser – health check, API, version – a tunnel straight to the service, past nginx and Traefik, is enough:

```bash
ssh -L 8000:127.0.0.1:8000 root@ursalia.peer.homelab.example
```

```bash
curl -sI http://localhost:8000/api/
```

More examples: Grafana `ssh -L 3000:127.0.0.1:3000 root@grammi.peer.homelab.example`, Garage S3 `ssh -L 3900:127.0.0.1:3900 root@aldrin.peer.homelab.example` (then an S3 client against `http://localhost:3900`).

For a test in the browser this rarely works: services that check their own address refuse `localhost`. paperless compares the `Origin` with `PAPERLESS_URL` on login (CSRF), OpenCloud and everything with OIDC send you back to their real address after the login – which is in maintenance. The [bypass](#seeing-the-service-anyway) is what the browser needs.

### When the host is down entirely

When the target host itself is down (reboot, migration), its maintenance page is gone with it and the NetBird proxy shows its own error. For the services outside grammi (`paperless`, `doku`) the proxy's target can therefore be switched to grammi, where Traefik answers every name it does not serve itself with the maintenance page:

```bash
just proxy-maintenance paperless on "ursalia is being reinstalled"
```

```bash
just proxy-maintenance paperless off
```

This writes `terraform/netbird/proxy-maintenance.json`, runs `just netbird-apply` and sets or removes the flag on grammi. Commit `proxy-maintenance.json` and `expected-peers.json` afterwards (while switched over, the host drops out of the proxy's targets). The login (SSO) stays in front, public paths stay public; straight from the mesh the host is of course still unreachable.

### Error pages for 502 and 504

No switch involved: when the service does not answer (502) or too slowly (504), the front shows the same page with "currently unreachable" and the real status code.

#### nginx

nginx replaces only its own errors (`error_page`). The service's own error responses pass unchanged – `proxy_intercept_errors` stays off, so S3 clients get their XML and OIDC clients their JSON.

#### Traefik

Traefik also replaces the service's responses with its `errors` middleware, hence 502 and 504 only, not 503. The maintenance routers are written by `maintenance-traefik-sync` from the flags into `/run/traefik-dynamic/`, which Traefik watches. The control plane `mesh.homelab.example` never gets a maintenance switch.

### Adding a service

- **nginx**: a vhost in `lab.vhosts` is in automatically (`maintenance = "errorPages"` or `"none"` to change that, [web baseline](#web-baseline-headers-default-servers-vhosts)). Any other: add it (attribute name) to the host's `services.maintenanceMode.nginx.vhosts`, or to `nginx.errorPagesOnly` for the error pages only. Not for vhosts with `allow`/`deny` whose port refused clients can reach too – the maintenance check runs before `allow`/`deny`.
- **grammi**: every entry in `hosts/grammi/proxy-services.json` is in automatically.
- **New host**: give it the `services` profile (`profiles/services.nix`, imports `modules/maintenance-lab.nix`), set `services.maintenanceMode.enable = true`, add the host to `.sops.yaml` (`maintenance`) and to `just maintenance-token`, and create the token anew.

Next: [Software on the Macs](#software-on-the-macs).

## Software on the Macs

Everything installed on gusto – casks, Homebrew formulae, Mac App Store apps, nixpkgs packages and fonts – is listed in `hosts/gusto/apps.json`. `apps` manages it and behaves like `brew`: `apps install`, `apps uninstall`, `apps list`, `apps search`, and `apps` alone (or with a term) for the search round; `apps-list` and `apps-rm` are short forms. Installed on gusto and usable from any directory; inside the checkout `just apps …`, `just apps-list` and `just apps-rm` do the same. The background (why a data file, why the pin check) is in [macOS hosts](#software-as-data-appsjson).

### Install and uninstall, like brew

```bash
apps install neohtop
```

```bash
apps uninstall neohtop
```

`apps install` takes one or more exact names – a cask's or formula's token (or `<owner>/<tap>/<name>`), a nixpkgs attribute, an App Store app's name – and does what a pick in the round does: pin check, tap bump or tap pin if needed, entry in `apps.json`. Then it switches without asking and commits. `--cask`, `--formula`, `--nix` or `--mas` pick the source; without one, a name found in several sources is offered as a short numbered list with the recommended source first (enter takes it, `s` skips). A name with no exact match opens the search round with that name, the already resolved names in its basket. No note is asked for – `--note "…"` gives one (to every name); a nixpkgs package asks for its scope unless `--scope user|system|font` is given.

`apps uninstall` (also `apps remove`, `apps rm`) takes one or more declared names – a tap's cask by its token alone – lists them, asks once (y/N), switches without asking and commits. A **cask is zapped**: the app and its data go; a **Mac App Store** app is uninstalled on the switch. A name declared from two sources needs `--source`.

`--host` works as everywhere; on another Mac only `apps.json` changes and is committed (switch there).

### One round: add and remove

```bash
apps obsidian
```

The start term is optional (`apps` alone starts with an empty search). One round is any number of changes and ends with one switch and one commit:

```
╭──────────── search: obsidian  filter: export ─╮   ← both fields
│ filter> export                                 │   ← the active one
╰────────────────────────────────────────────────╯
  this round:  + ripgrep (nixpkgs, user)   − shottr (cask) ZAP
  enter: add / remove   tab: search ⇄ filter   ctrl-o / ctrl-y: open / copy homepage   ctrl-s: done   esc: cancel
  nixpkgs ✓ 12  Homebrew ✓ 2  App Store ✓ 10
   nixpkgs  obsidian-export   25.3.0   CLI  Rust library and CLI to export …
…
  [ Done · ctrl-s ]  [ Cancel · esc ]     shift-tab: buttons
```

- **Two fields, `tab` switches between them.** `search>` searches online; `filter>` (optional) narrows the results of that search in fzf, fuzzy, without searching again (`'word` for an exact match). A new search term empties the filter – it was for the old results. The border above shows both.
- **The search** runs as you type (from 2 characters, after a short pause) against nixpkgs (search.nixos.org, release of `nixpkgs-darwin`), Homebrew (formulae.brew.sh), the Mac App Store and the third-party taps gusto pins (offline, from their pin). A fully qualified term – `owner/tap/name`, as in `brew install --cask owner/tap/name` – also looks that one cask or formula up on GitHub when its tap is not pinned yet (see [A cask from a third-party tap](#a-cask-from-a-third-party-tap)). If search.nixos.org is down, `nix search` against the pin takes over – slower, but always there. The line above the list says what each source returned.
- **★** marks the recommended source where the same software exists more than once: for a GUI app cask before App Store before nixpkgs, for a command line tool nixpkgs before a Homebrew formula. The preview below shows description, version, licence, homepage – and for a declared entry its note. A click opens the homepage; by key, `ctrl-o` opens it in the browser and `ctrl-y` copies it.
- **Enter on a new hit adds it.** The list closes for the questions:
    1. The pin check –

        | Source | Check | If it fails |
        | --- | --- | --- |
        | nixpkgs | evaluates in the pinned `nixpkgs-darwin`, available on aarch64-darwin, not unfree | not added – it comes with the next system update; unfree: take the cask |
        | cask / formula | the `.rb` file is in the pinned tap | offers to bump `homebrew-cask` / `homebrew-core` (own commit) |
        | cask / formula from a tap that is not pinned | – (comes before the check) | shows who publishes the tap and what it downloads, then offers to pin **and trust** it (own commit) |
        | App Store | – (no pin, the store installs the current version) | – |

    2. for nixpkgs the scope: `user` (admin's `home.packages`, the default), `system` (root and every shell) or `font`;
    3. a note – why it is there, in English, like a comment in the configuration; Enter leaves it out.

    Then the list is back with the same search and filter, in the field you were in, ready for the next one. Ctrl-C during the questions skips that hit.
- **Enter on a declared entry (✓) marks it for removal** (red, struck through, `−`). Nothing is deleted yet.
- **Enter on something added or marked this round undoes it.**
- The header line lists the round: `+` green, `−` red, **ZAP** for a cask – removing a cask deletes the app *and its data* (settings, caches, containers) on the switch.

**Done** – `ctrl-s`, or `shift-tab` to the *Done* button and Enter (a click works too):

1. the round once more, then the configuration is evaluated; if that fails, the error is shown and you are back in the list;
2. casks to zap: `just mac-diff` shows them, then *Continue? [y/N]* – no takes you back to the list;
3. on gusto itself: switch? (default yes, no if something is zapped);
4. the commit follows a successful switch – or a declined one; a failed switch leaves everything uncommitted.

One commit per round, `apps.json` only: `gusto: add obsidian (cask), remove shottr (cask)`, with a list in the body; a longer round is counted in the subject (`gusto: add 3 and remove 1 apps`). A tap bump is a commit of its own before it (`flake.lock: bump homebrew-cask for …`), so is a new tap (`gusto: pin tap stablyai/homebrew-orca for orca`).

**Cancel** – `esc`, or the *Cancel* button: with changes in the round it asks *Discard N change(s)?*, then `apps.json` (and `flake.lock`, and for a new tap `flake.nix` and `configuration.nix`) are back as they were. If `apps.json` already has uncommitted changes when `apps` starts, it stops before changing anything; the same for the other files once a round would change them.

### A cask from a third-party tap

Some vendors publish their Mac app only in a tap of their own; their install line then reads `brew install --cask <owner>/<tap>/<name>`. Give `apps` exactly that name:

```bash
apps stablyai/orca/orca
```

- Once the tap is pinned, its casks and formulae show up in every search like the others; the search reads them from the pin, without the network. In `apps.json` they are `"<owner>/homebrew-<tap>/<name>"`, e.g. `stablyai/homebrew-orca/orca`.
- A tap that is not pinned yet is found only through the fully qualified name; the hit is marked *tap not pinned*. Enter on it shows who publishes the tap (GitHub owner, verified or not, age of the repository, last push) and the URLs the cask downloads from, and asks *Pin stablyai/homebrew-orca as flake input stablyai-orca-tap for gusto and trust it?*
- **Yes** adds the input to `flake.nix` (after the last tap input, with a generated comment – rewrite it if the reason deserves more), the line `nix-homebrew.taps."stablyai/homebrew-orca" = inputs.stablyai-orca-tap;` to `hosts/gusto/configuration.nix` and runs `nix flake lock`. Then the usual pin check and the note follow. Because the start term named exactly this cask, the round ends right there – no return to the list, no *Switch?* question: summary, evaluation, `just mac-switch`, then the tap as a commit of its own (`flake.nix`, `flake.lock`, `configuration.nix`) before the one of `apps.json`. The same holds for `apps owner/tap/name` whose tap is already pinned. A round with a removal still asks before the switch.
- **Every pinned tap is trusted** (`brew trust`, [macOS hosts](#homebrew-one-policy-for-both-macs)): a cask runs its install code as you. Check the publisher before saying yes.
- From then on `just mac-upgrade` bumps the new input with the others – it finds every tap input in `flake.lock` by itself.

Removing the last cask of a tap leaves the tap pinned and trusted; take it out by hand (input, `nix-homebrew.taps` line, `nix flake lock`).

### Remove one thing directly

```bash
apps-rm shottr
```

The short form of `apps uninstall` (above): one y/N, switch, commit; a cask is zapped. If a name is declared from two sources, choose with `--source`, e.g. `apps-rm obsidian --source nixpkgs`.

### List

```bash
apps-list
```

By source, with the date it came in and the note.

### By hand

`apps.json` can be edited directly (the editor completes fields through the schema the file references), then `just mac-diff` and `just mac-switch`. Mistakes show up on evaluation with the complete list of problems; `nix build .#checks.aarch64-darwin.darwin-apps` checks the file alone.

Not in `apps.json`:

- **A new third-party tap** – it is a flake input: `apps <owner>/<tap>/<name>` adds it (above); by hand, add the input in `flake.nix` and `nix-homebrew.taps."<owner>/homebrew-<tap>" = inputs.<input>;` in `hosts/gusto/configuration.nix`, then `nix flake lock`. Its casks and formulae are then `"<owner>/homebrew-<tap>/<name>"` in `apps.json`.
- **A tool with configuration** – `programs.<tool>` in `hosts/gusto/home.nix` (zsh, git, tmux, …).

### Which checkout, which Mac

The commands change the nixlab checkout (or worktree) the current directory is in; anywhere else the one in `DARWIN_APPS_REPO` (`~/Projects/homelab/nixlab`, set in `home.nix`), or `--repo <path>`; a checkout counts if it has `.darwin-apps.json` at its root. They are the package `darwin-apps` from [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps), installed through `home.nix` – a change to the tool itself arrives with the next `just mac-switch`; `just apps*` always runs the working copy's version.

The host defaults to gusto; `--host zorlock` works provided the host has `darwinApps.file` set – zorlock does not today. For a Mac other than the one you are on, the round commits without switching; then `just push` and `just mac-switch <host>`.

Next: [Hotfix a package](#hotfix-a-package).

## Hotfix a package

When nixpkgs ships a version with a security hole or a bug and the fix is not in our pin yet, we pin the package ourselves – but through `hotfix` from [`modules/hotfixes.nix`](modules/hotfixes.nix), not with a bare `overrideAttrs`. This is mandatory: every override whose comment would say "drop this once nixpkgs has …" is a `hotfix`. `hotfix` applies the override only while nixpkgs still needs it, and warns once it no longer does.

Why: the nightly auto-upgrade moves `nixpkgs` and `nixpkgs-unstable` on its own. A hand-written pin goes stale unnoticed, and as soon as nixpkgs is past it, it pins an *older* version. That is what happened to the paperless 3.3.2 bump on ursalia: unstable had shipped 3.3.2 for a while before anyone noticed. The warning is our addition; the rest is snowball's work, see [Credits](#credits).

### When the hotfix switches itself off

`hotfix` returns the nixpkgs package unchanged and warns as soon as one of these holds:

- `pkg.version` ≥ `fixedVersion` – nixpkgs has updated, or
- one of `pkg.patches` has `fixPatch` in its file name – stable has backported the fix as a patch without raising the version (the usual case for CVEs on a stable release), or
- `fixedWhen` is true – for a fix that no version number marks. Pick a test that flips in the same nixpkgs commit as the fix; e.g. "the package's own `pythonRelaxDeps` lists the dependency the hotfix relaxes".

Every hotfix needs `fixedVersion` or `fixedWhen` (or both); `fixPatch` only adds to them.

The override itself, src hash included, is no longer evaluated after that.

### Package from the host's nixpkgs: overlay in `modules/hotfixes/`

For packages from the normal `pkgs` of a NixOS host (sudo, openssh, nginx …). Every file in `modules/hotfixes/` is loaded as an overlay on **every** NixOS host – but not on the Macs, which do not get `modules/*.nix`.

```nix
# modules/hotfixes/sudo.nix
# CVE-2025-32463: chroot option lets local users run code as root.
hotfix: final: prev: {
  sudo = hotfix {
    name = "sudo CVE-2025-32463";
    pkg = prev.sudo;
    fixedVersion = "1.9.17p1";
    fixPatch = "CVE-2025-32463";
    override = pkg: pkg.overrideAttrs (old: rec {
      version = "1.9.17p1";
      src = final.fetchurl {
        url = "https://www.sudo.ws/dist/sudo-${version}.tar.gz";
        hash = "sha256-…";
      };
    });
  };
}
```

`fixPatch` is optional; it only makes sense where the nixpkgs patch will have a recognisable name (CVE number). Fill in the hash: first leave `lib.fakeHash`, then copy the right value from the build error.

An own package (`pkgs.nixlab.<name>`, `pkgs/default.nix`) is overridden inside its scope; the own overlay comes before the hotfix overlays:

```nix
hotfix: final: prev: {
  nixlab = prev.nixlab.overrideScope (f: p: {
    garage-ui = hotfix { name = "…"; pkg = p.garage-ui; fixedVersion = "…"; override = pkg: …; };
  });
}
```

### Package from a different nixpkgs: `hotfix` in the host module

Packages from another nixpkgs, `inputs.<pin>.legacyPackages.${system}` (NetBird, Stalwart, Pocket ID, claude-code), do not see the overlays. There, `hotfix` is used as a module argument:

```nix
{ pkgs, inputs, hotfix, ... }:
let
  nb = inputs.nixpkgs-netbird.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  netbird = hotfix {
    name = "netbird GHSA-…";
    pkg = nb.netbird;
    fixedVersion = "0.83.3";
    override = pkg: pkg.overrideAttrs (finalAttrs: prev: { version = "0.83.3"; src = …; });
  };
in
```

### Overrides that are meant to stay

Not every override is a hotfix. A local patch upstream will not take, a build variant, tests switched off – these stay plain overrides (`overrideAttrs`, `override`), and their comment says they are permanent rather than "drop once …". Current examples: paperless without its test suites (`hosts/ursalia/paperless-package.nix`), mactop bound to localhost (`hosts/zorlock/monitoring.nix`), the Proxmark5 build (`pkgs/proxmark3-pm5.nix` in admin/nix-proxmark5), the Crockford patch in `pkgs/chhoto-url.nix`.

The Macs do not load `modules/hotfixes.nix`; a hotfix there would need the module added to their configuration first.

### Where the warning shows up

It is an evaluation warning:

```
evaluation warning: hotfix "sudo CVE-2025-32463" is no longer needed: nixpkgs' sudo has version 1.9.17p1 (fix in 1.9.17p1) - remove it
```

It appears with every `just ship`, `nixos-rebuild` and `nix eval` of the host – and on the pull hosts in the nightly upgrade's journal, where nobody reads it:

```bash
journalctl -u nixos-upgrade --since today | grep 'hotfix "'
```

Then delete the file in `modules/hotfixes/`, or remove the `hotfix { … }` from the host module, and deploy.

### Credits

The pattern – version comparison, detection of a backported CVE patch, one overlay per file that is loaded automatically – is by snowball ([BBBSnowball](https://github.com/BBBSnowball)), who offered it for reuse: [`hotfixes/` in BBBSnowball/nixcfg](https://github.com/BBBSnowball/nixcfg/tree/35264a74189686e8ce0231b4752f85225d0c9e00/hotfixes). Our version adds the warning and the `hotfix` module argument for packages from another nixpkgs.

Next: [Test a branch on a host before merging](#test-a-branch-on-a-host-before-merging).

## Test a branch on a host before merging

A topic is deployed from its worktree to a host and merged into main only once it works there. Without precautions that lasts until 04:00: the nightly upgrade builds `/etc/nixos` – that is, main – and quietly switches the host back. A `just deploy` from another topic does the same. `just try` therefore sets a **hold** on the host that every way back to main honours ([`hold.nix`](https://github.com/tioan/nixos-git-deploy/blob/v0.1.0/modules/hold.nix) from the input [git-deploy](https://github.com/tioan/nixos-git-deploy)).

### Flow

From the topic's worktree, in a real terminal – the recipes need SSH and do not work via `!` in the Claude app:

```bash
cd .worktrees/<topic>
git rebase origin/main
just try ursalia
```

`just try <host>`:

1. refuses with uncommitted changes (the hold names a commit), on main, or when the branch is not based on the current `origin/main` – otherwise the test would roll back what others merged meanwhile;
2. refuses when **another** branch already holds the host (the same branch may deploy again);
3. builds on ursalia and switches like `just deploy-push`;
4. writes `/etc/nixos-hold` on the host: branch, commit, time, from where.

If it works, merge and deploy:

```bash
git switch main && git merge --ff-only <topic> && git push
just deploy ursalia
```

`just deploy` (`rebuild`, to be exact) sees that the held commit is now in `/etc/nixos`, lifts the hold and builds as usual.

If it does not: back to main with

```bash
just release ursalia
just deploy ursalia
```

### With automatic rollback: `just try-confirm`

For changes that can cut the host off – network, NetBird, SSH, firewall – there is a variant with a dead-man switch:

```bash
just try-confirm ursalia        # 5 minutes to confirm
just try-confirm ursalia 10     # 10 minutes
```

1. Same checks and build as `just try`, but nothing is switched by nixos-rebuild.
2. On the host, a timer is armed first: after the deadline it switches back to the generation that is running now.
3. Then the branch is activated with `switch-to-configuration test`, as a unit of its own on the host – the activation survives a dropped SSH session. `test` leaves the boot default alone: a reboot or a hang also ends up in the old generation.
4. The workstation waits until it reaches the host over the mesh again and the activation has finished, and asks **Keep it? [y/N]**.
5. Only `y` stops the timer, sets the system profile and boot entry and writes the hold as `just try` does. Anything else – `n`, no answer, no connection – and the host rolls itself back at the deadline (`n` does it right away).

When the host answers under a different name afterwards (a rename), `via` names the address to deploy to; the confirmation always goes to `<host>.peer.homelab.example`. That was the case at ursalia's cut-over (2026-10-29), when the NUC still answered as ursalia-next:

```bash
just try-confirm ursalia 10 root@ursalia-next.peer.homelab.example   # or via=root@…
```

#### While the confirmation is open

There is no hold until the confirmation, but the armed rollback protects the try ([`confirm-guard.sh`](modules/confirm-guard.sh)). While `nixos-confirm-rollback.timer` is active on the host:

- `just sync`, `rebuild`, `deploy`, `check`, `try` and `deploy-push` refuse and print when the rollback fires. Answer the open `try-confirm` or wait for the rollback.
- The nightly `nixos-upgrade` and ursalia's push to cuckoosegg skip their run.

Before this, a `just deploy` of main replaced an unconfirmed try without a word, and the rollback stayed armed. The guard looks when a command starts: a try armed while a deploy is already building is not seen. `nixos-rebuild` by hand on the host is not covered either.

#### Back by reboot: `rollback=reboot`

After a change of the network stack, switching back can leave state of both generations behind – addresses, routes, links the new manager created. For that there is a second way back ([#664](https://github.com/admin/nixlab/issues/664)):

```bash
just try-confirm tummi 10 rollback=reboot
```

When the deadline passes (or the answer is `n`), the host reboots instead of switching back. As with switching back, the reboot waits for an activation that is still running. It only lands in the old generation because the activation with `switch-to-configuration test` leaves the boot default alone. So before arming, the host checks where a reboot would lead and refuses unless it is the running generation:

- `/nix/var/nix/profiles/system` must be the running generation (otherwise there was a `boot` or `switch` since).
- systemd-boot and lanzaboote (aldrin, grammi, tummi, ursalia): the default entry according to `bootctl list` – one-shot entry and `bootctl set-default` included – must have `init=<running generation>/init`.
- GRUB (zummi): `grub.cfg` boots entry 0, `grubenv` has no `next_entry` (`grub-reboot`), and the first entry has `init=<running generation>/init`.
- Any other boot loader: refused.

It does not check that the reboot gets through without a person: the NUCs unlock via TPM, the VMs have no LUKS. After `y` it is the same as in the default mode – timer off, system profile and boot entry set, hold written. It does not confirm once the host is already shutting down.

For a change of the network stack, use `rollback=reboot`: the default mode is not enough. Rehearsed on tummi (dhcpcd → networkd, [#664](https://github.com/admin/nixlab/issues/664), 2026-11-27), switching back twice left networkd state behind, and rebooting twice started clean:

- Once, systemd started `systemd-networkd` again from its socket right after the switch had stopped it, from a unit that no longer existed. That networkd runs without any `.network` file and with the default `networkd.conf`, which would also manage NetBird's routes and rules.
- Both times the unplugged cable port stayed up with a link-local address until the next boot.

If such a try ended with the default mode by mistake, a plain reboot cleans up.

The answer is what proves a person reached the host after the change, so `try-confirm` refuses to start without a terminal on stdin – a piped `y` would confirm blind. Before the activation and again before confirming, it checks that the rollback timer is armed; if the new generation runs without it, it stops with a loud error and the command to go back by hand ([#368](https://github.com/admin/nixlab/issues/368)). The host side is tested in VMs, the reboot mode with a real boot loader (systemd-boot and GRUB): `just test-vm try-confirm`.

The pattern – apply, check from outside, keep only when confirmed within a deadline, revert otherwise – comes from snowball (BBBSnowball): [`firewall-update.sh`](https://github.com/BBBSnowball/nixcfg/blob/35264a74189686e8ce0231b4752f85225d0c9e00/hosts/sonline0/firewall-update.sh) does it for iptables rules; `try-confirm` does it for a whole NixOS generation.

#### Second net: the watchdog

The timer only fires at the deadline. When a try cuts the host off completely, a second net takes the same way back sooner ([#664](https://github.com/admin/nixlab/issues/664), [`try-confirm-watchdog.nix`](https://github.com/tioan/nixos-git-deploy/blob/v0.1.0/modules/try-confirm-watchdog.nix)). It runs on every NixOS host and only while a try is open:

- **What it watches:** two servers on the mesh (grammi, ursalia, aldrin – never the host itself) and the next hops of the IPv4 and IPv6 default routes (on the VMs the on-link gateway and `fe80::1`). The mesh names are resolved and every target is pinged once when the try is armed. Targets that do not answer then are left out (on cuckoosegg and remote-collector, which reach no server in the mesh, the gateway stays); if none answers, there is no watchdog. Afterwards it pings the addresses only, so broken DNS alone does not count as cut off.
- **When it fires:** when **none** of the targets has answered for 3 minutes (one round every 10 s, 2 s per ping). A single peer that is down or a brief outage changes nothing. A try with less than 5 minutes (cut-off + 2 min) gets no watchdog.
- **What it does:** a journal line (`journalctl -u nixos-confirm-watchdog`, also `-b -1` after the reboot) and then the same as the answer `n`: it starts `nixos-confirm-rollback.service` and stops the timer. With `rollback=reboot` the host reboots into the old generation, otherwise it switches back – in both cases after an activation that is still running has finished.
- **Armed and disarmed with the timer:** the arm script starts the watchdog of the **running** (old) generation as a transient unit `nixos-confirm-watchdog.service`, bound to the timer (`BindsTo=`). It ends when the timer fires, on `n`, and on `y` – the keep script stops it explicitly before the timer and refuses to confirm if it is still there. A switch does not touch it, a reboot ends it.
- **Only from the running generation:** a host gets it once a generation with the module is running there (after its deploy); a try of a branch that brings it along runs without one.

`just try-confirm` shows it in its first line, e.g. `armed (reboot): back to … at 14:02:10 unless confirmed - watchdog on <peer address> … after 180s`; without one it says why (`no watchdog: …`). The VM test covers an open try cut off (reboot into the old generation before the timer), a confirmed try (no watchdog any more) and an outage shorter than the cut-off (nothing happens).

#### Snapshot before and after: `just net-snapshot`

For a change of the network stack ([#664](https://github.com/admin/nixlab/issues/664)), keep the host's network state before the change and compare it with the state after:

```bash
just net-snapshot tummi before        # before try-confirm
just try-confirm tummi 10 rollback=reboot
just net-snapshot tummi after         # in a second terminal, before answering y
just net-diff tummi before after
```

A snapshot holds `ip -j addr`, the IPv4 and IPv6 routes of every table, both rule lists, `resolvectl status` and the NetBird status. They are stored under `.net-snapshots/<host>/<UTC time>[-label].json` in the main checkout, also when the recipe runs from a worktree. The directory is gitignored: the snapshots contain public addresses and the IPv6 prefix of the home line.

From NetBird only an allowlist leaves the host: the host's own address, name, networks and DNS servers, whether management and signal are connected, and per peer its name, address, networks, state and connection type. Keys, ICE endpoints, relay addresses, handshake times, counters, events and the profile name are dropped on the host itself (`scripts/net-snapshot.sh`). Anything a newer NetBird adds is dropped too.

`just net-diff` compares the two snapshots after normalising them (`scripts/net-snapshot-normalize.jq`). It prints `same state` and exits 0 when nothing differs. Each argument is a file, a file name in the host's directory or a label (the newest snapshot with it); without arguments it compares the two newest. Before the diff it prints how many NetBird peers are connected in each snapshot. Ignored because they change without the state changing:

- time and generation of the snapshot, interface indexes (also in resolvectl's `Link N`)
- address lifetimes and `protocol` (`kernel_ll` appears once networkd has touched a link)
- temporary IPv6 addresses and their routes in the `local` table
- the `protocol` of routes (static, dhcp, ra, kernel – #664 expects only this to change) and their `expires`
- the gateway of router-advertised (`ra`) routes other than the default route: with several routers advertising one prefix (a Thread network's border routers) it is whoever advertised last. The route itself is still compared; shortly after a boot it can be missing – then take another snapshot a little later
- resolved's `Current DNS Server`, which moves between the DoT servers
- connection state and type of NetBird peers (lazy connections go idle)
- the order of lists

Expected diffs that remain: on the hosts that come from dhcpcd (tummi, ursalia), the SLAAC address can change, because dhcpcd and the kernel generate the stable address differently. dhcpcd also sets `noprefixroute` on its addresses, networkd does not. The check `nix build .#checks.<system>.net-snapshot` runs the host script against stand-ins (no NetBird field outside the allowlist) and the normalisation against sample snapshots.

### Security key prompts

With the YubiKey plugged in, `ssh` asks once per host for the key and then keeps a master connection open for an hour (`ControlPersist 1h` in `hosts/gusto/ssh.nix`). Since git-deploy v0.3.5 every deploy rides it ([#1077](https://github.com/admin/nixlab/issues/1077)): the CLI sets `NIXOS_REBUILD_SSH_DEFAULT_OPTS` to empty, which stops nixos-rebuild-ng from opening a master of its own per run. A `just try` or `just deploy-push` therefore asks once for ursalia and once for the target, and no more within the hour. `just try-confirm` asks one more time just before `Keep it?`: it logs in over a connection of its own, because the old master surviving the change does not prove that a new login still works. If that login fails (the key busy or not found, a prompt left too long), it offers to try again while the timer leaves time. Answer a prompt within 2 minutes – sshd closes a connection that has not authenticated by then (`LoginGraceTime`), and the touch after that ends in "Connection closed". A master whose connection died notices within 45 s (`ServerAliveInterval 15`, `ServerAliveCountMax 3`).

### What honours the hold

| Path | With a hold |
| --- | --- |
| nightly `nixos-upgrade` | skipped (`ExecCondition`, not a failure): no flake update, no switch, no reboot. If the held commit has reached `/etc/nixos` meanwhile, it lifts the hold and runs. |
| `just rebuild`/`deploy`/`ship`/`deploy-all` | refused, unless the held commit is in the freshly pulled `/etc/nixos` – then the hold goes and the deploy runs |
| `just deploy-push <host>` | the same rule against the local checkout's `HEAD`; it refuses uncommitted changes, so `HEAD` is what gets deployed, and stops when it cannot ask the host for its hold (only a host without `nixos-hold` at all, a fresh one at its bootstrap, counts as unheld) |
| ursalia's nightly push to cuckoosegg | skipped, unless the held commit is in ursalia's `/etc/nixos` |

The rule is the same everywhere: a hold blocks as long as what is about to be deployed does not contain the held commit. A **rebase merge** rewrites the commit – then nothing recognises the merge, and the hold has to go with `just release <host>`.

### cuckoosegg

`just try cuckoosegg` works the same way, the hold lives on cuckoosegg. After the merge there is no `just deploy cuckoosegg`: either ursalia's push at 06:30 takes over once ursalia's checkout has the merge (`just deploy ursalia` or `just sync ursalia`), or right away from main with `just deploy-push cuckoosegg`.

### Seeing who holds what

- `just holds` – every NixOS host at once
- login shell on the host – a warning line, after 48 h with a pointer to `just release`
- Grafana "Homelab / Hosts Overview", panel **Deploy holds (just try)** – metric `nixlab_deploy_hold_since_timestamp_seconds{branch,commit}`, orange while a hold exists, red after 48 h. The lab has no real alerting; the panel is the reminder.

### Limits

- **Tofu** (`netbird-apply`, `desec-apply`, `pocketid-apply`) has one state and is applied from main only. A topic that changes Tofu cannot be tested ahead this way.
- **Macs** (gusto, zorlock) are not covered – they have no nightly upgrade that would roll back.
- **Two topics on one host** at the same time do not work: the second `just try` refuses until the first is merged or released.
- A host from before the hold module knows no hold; the first `just try` on it brings the module along.
- **`try-confirm` and the nightly upgrade:** there is no hold until the confirmation. A run that starts while the rollback is armed is skipped ([the guard](#while-the-confirmation-is-open)); one already running when the try is armed is not stopped, so don't start a try at 04:00.

Next: [Test a restore](#test-a-restore).

## Test a restore

A backup is only as good as the last restore that worked. `just restore-test <host>` brings grammi, zummi or sunni back from its restic backup into a throwaway VM on ursalia and measures how long that takes – from an empty disk until the services answer. It needs nothing but this repository and the post-quantum recovery key `admin-pq`, the same as after losing the host for real.

### Run it

From a checkout, in a terminal where `op` is signed in (`op whoami`; otherwise `eval "$(op signin)"`):

```bash
just restore-test grammi isolation
just restore-test grammi
just restore-test zummi
just restore-test sunni
```

- `isolation` is the rehearsal: the VM boots and has to prove it reaches nothing. No secret is involved. Run it first after changing [`tests/restore/vm.nix`](https://github.com/admin/nixlab/blob/main/tests/restore/vm.nix).
- `just restore-test sunni oidc` goes on after the restore: it rehearses the rollout of sign-in through Pocket ID (`lab.stalwart.oidc`, #1945) over the restored mail, with a throwaway Pocket ID inside the same isolated VM. It shares the mailboxes, switches, and checks that mail, folders, Sieve scripts and app passwords stay and that one sign-in sends as all four addresses.
- Without a mode it is the restore. 1Password asks for the `admin-pq` key right at the start (`op://<vault>/<item>/password`, other reference via `NIXLAB_ADMIN_AGE_KEY`).
- About two minutes per host. Repeat after changing a host's backup paths, its databases, or a service's data directory, and otherwise every few months.

### What happens

1. **Build:** `lib.restoreTest.<host>` – the host's own configuration plus [`tests/restore/vm.nix`](https://github.com/admin/nixlab/blob/main/tests/restore/vm.nix) – is built on ursalia as a QEMU VM.
2. **T0:** the VM starts with an empty disk. Its services come up empty or fail on missing secrets, like after a reinstall.
3. **While it boots**, on ursalia: the `admin-pq` key decrypts `restic_password` and the S3 key from the repository's `hosts/<host>/backup.yaml` (where the host has one, sunni) or `hosts/<host>/secrets.yaml`; restic restores the newest snapshot. The `admin-pq` key is deleted again right after.
4. **Isolation:** the VM must reach neither ursalia, the internet nor aldrin's S3, and neither NetBird nor the restic timers may run – checked before any secret goes into the VM. The check proves itself on the VM's own sshd.
5. **Secrets:** the restored SSH host key must match `inventory.json`, the restored post-quantum age key `/var/lib/sops-nix/key.txt` (modules/sops-age-pq.nix) the recipient `&<host>-pq` in `.sops.yaml`. In the VM, sops-nix then decrypts every secret of the host with the age key alone (`sops.age.sshKeyPaths = [ ]`, tests/restore/vm.nix) – the way every host decrypts once the classic recipients are gone (#950). A snapshot without `key.txt` fails here.
6. **Data:** grammi – fresh Postgres cluster, `pg_dumpall` dump loaded, mealie, Grist, Grafana, logchef and NetBird state in place. zummi – the pocket-id database from the consistent `.backup` copy and the Let's Encrypt account. sunni – Stalwart's RocksDB from the read-only btrfs snapshot of `@stalwart` (crash-consistent, RocksDB replays its log on start) and the Let's Encrypt account.
7. **Checks:** every service has to answer over HTTP; pocket-id's JWKS must hold a key (proves the encryption key fits the database); Stalwart has to report `/healthz/ready`. Then counts (users, peers, documents, OIDC clients, Stalwart's domains and accounts through `stalwart-admin`, with the host's own API key) in the VM next to the same counts on the live host – read-only there.
8. **Cleanup:** VM and tmpfs are deleted. Should the recipe die halfway, the VM stops itself after 2 h and a timer deletes the tmpfs after 3 h.

### Isolation

The VM runs the host's real configuration with real secrets. That is safe only because it cannot send a single packet: QEMU's user network with `restrict=on` (`virtualisation.restrictNetwork`). The only way in is SSH on ursalia's loopback, with a key that exists only for this run. Its disk, the restored host keys and every decrypted secret live under `/run/restore-test/<host>` on ursalia, a tmpfs – they never touch a disk. The hostname stays the real one, because the modules pick the sops files by it; without a network it shows up nowhere.

### Result 2026-11-02

| | grammi | zummi |
| --- | --- | --- |
| Build (from the cache) | 17–24 s | 14–20 s |
| VM up | 12 s | 13 s |
| Backup fetched | 2 s (65.7 MiB) | 2 s (5.2 MiB) |
| Secrets decrypted | 22 s (29/29) | 19 s (13/13) |
| Data in place | 29 s | 48 s |
| **RTO: services answer** | **38 s** | **48 s** |
| Counts restored / live | NetBird peers 15/15, users 6/6; mealie users 3/3; Grafana users 3/3; Grist documents 6/6 | users 4/4, OIDC clients 13/13, ACME files 3/3 |

Not measured: renting a replacement machine, installing NixOS on it, pointing DNS to it. The RTO above is the part after that.

### Result sunni 2026-12-05

First run for sunni (Stalwart, #853), snapshot from the first backup: build 13 s (207 s the very first time, nixos-26.11 was not in the cache yet), VM up 8 s, backup fetched 2 s (2.9 MiB), secrets 19 s (19/19), users 31 s, data 33 s, **RTO 33 s**: Stalwart answers `/healthz/ready`. Counts restored / live: domains 4/4, accounts 4/4, ACME files 2/2.

### What the test found

1. **zummi's backup held no pocket-id database** – in none of the 22 snapshots from 2026-08-10 to 2026-11-02. The unanchored `"*.db"` exclude also matched the `.backup` copy. Fixed the same day (anchored to the data directory).
2. **grist needs pocket-id to start** (OIDC discovery at `auth.homelab.example`): with grammi and zummi both gone, zummi comes back first.
3. **netbird-server needed `pkgs.netbird.io` to start** – it asked for the current GeoLite file every time, although the files are in the backup. Since 2026-11-22 (#82) it starts from the files on disk (`disableGeoliteUpdate` in `hosts/grammi/netbird.nix`), and the test no longer lists it as blocked: a server that does not answer offline fails the run. Proven on 2026-11-22: netbird-server answered in the network-less VM, 50 s after T0, with peers and users complete. Whether upstream has newer files is checked daily (`hosts/grammi/netbird-geolite.nix`, alerts `NetbirdGeolite*`); since #1401 grammi refreshes them weekly by itself (`netbird-geolite-refresh.timer`, Sunday 00:30, restarting netbird-server only when upstream is newer); `just netbird-geolite-refresh` does it at once.
4. **Only numeric owners:** restic keeps uids, not names, and `/var/lib/nixos` (the uid map) was in no backup, so a reinstalled host handed out uids anew and the test chowned each service's files by name. Since 2026-11 (#81) grammi, zummi and ursalia back up `/var/lib/nixos`. Restore it **before the host's first activation**: NixOS reads `uid-map`/`gid-map` only when it creates a user, one already in `/etc/passwd` keeps its number. The test's VM has booted already, so it drops the users numbered differently and lets the activation create them again from the restored maps, then checks every number. The restored files are not chowned any more; only what the VM's first boot created under its own numbers is handed over to the new ones, which a real reinstall never has.
5. **Where pocket-id's database goes** (`data/` in its working directory) is in no backup; the copy keeps its file name only.
6. **A user only the VM has took a mapped number** (sunni, 2026-12-05): the VM takes its address by DHCP, so its first boot created `dhcpcd`, which the host never had, on uid 994, node-exporter's number in the restored map. The run failed with "still numbered unlike sunni". Since then users and groups that exist only in the VM and sit on a number the map gives to another name are created again as well. A real reinstall restores `/var/lib/nixos` before the first activation and never has this.

### The proof has a date

A passed `just restore-test <host>` writes `nixlab_restore_test_last_pass_timestamp_seconds{target="<host>"}` into ursalia's textfile directory (`hosts/ursalia/restore-test-metrics.nix`). A failed run leaves the old value, so the date is always that of the last pass. `RestoreTestStale` (`hosts/grammi/alerting/backups.nix`, unit-tested by `tests/restore-test-alert-rules.nix`) fires when a target's value is older than 90 days. A target that never passed has no series and raises no alert, so this table is the list to keep:

| Backup | Test | State |
| --- | --- | --- |
| grammi, zummi, sunni | `just restore-test <host>` | covered (2026-11-02, 2026-12-05) |
| ursalia (Paperless, Immich, Karakeep, Readeck, Atuin, HealthLog, OpenInvento, Bambuddy) | VM restore, per service: database opens, row counts against the live host | open, #1746 |
| tummi `/data` | sampled restore | open, #1746 |
| aldrin (shortener, OpenCloud via btrbk) | sampled restore | open, #1746 |
| zorlock, BorgBase copy | not planned yet | open, #1746 |
| Home Assistant | manual check below | open, #1746 |

Large sets are sampled, not restored whole, and no copy of the admin key stays on a host (#1724).

#### Home Assistant, manual check

Home Assistant OS makes a daily backup (Nabu Casa). Once per quarter:

1. In Home Assistant, open Settings, System, Backups and download the newest backup. Note its date and size.
2. Start a throwaway Home Assistant on the admin machine (`podman run --rm -p 8123:8123 ghcr.io/home-assistant/home-assistant:stable`, no volume of the live instance) and restore the backup in its onboarding screen.
3. Check that the restore finished, that the entity count under Developer tools, States is within a few percent of the live one, and that the Pocket ID login and the MQTT and Prometheus integrations load their config.
4. Stop and delete the container.
5. Write the date, backup date and counts into the issue that tracks it. This check writes no metric.

Next: [Deployment & operations](#deployment--operations).

## Test an app against OIDC providers, proxies and databases

The test bed ([admin/nixos-testbed](https://github.com/tioan/nixos-testbed), #1552) runs an app's end-to-end test as NixOS VM tests: two OIDC providers (Pocket ID, Keycloak), two reverse proxies (nginx, Traefik) with TLS from a test CA, two database servers (PostgreSQL, MariaDB), Mailpit, and a headless browser in Chromium, Firefox and WebKit. One test names what the app needs; there is one VM test per combination `<idp>-<proxy>[-<db>]`. Offline, pinned, no secrets, nothing left on the builder but store paths.

In the lab it runs through a wrapper, [`tests/testbed/`](https://github.com/admin/nixlab/blob/main/tests/testbed/default.nix), with the lab's own pieces instead of the test bed's defaults:

| Part | In the lab's tests |
|---|---|
| Pocket ID | zummi's package (its `nixpkgs-pocketid` pin) |
| nginx | [`modules/web-baseline.nix`](modules/web-baseline.nix): security headers, default servers |
| Traefik | the same security headers (`lab.web.securityHeaders`), as grammi sends them |
| PostgreSQL | grammi's major version |
| Keycloak, MariaDB, Mailpit, browsers | the test bed's, from our nixpkgs |

### Run it

```bash
just testbed selftest
```

```bash
just testbed selftest keycloak-traefik-postgresql
```

Without combinations: all of the app's (the self-test has eight). Built on tummi as the untrusted user `agent-test`, a pair of combinations in about 4½ minutes, 8–9 GiB of VM memory per combination. Each output path holds a `report.md`: nixpkgs revision, the app's revision, the versions of provider, proxy, database, Mailpit and browsers, pass/fail per step. It goes into an upstream pull request as "Tested against …".

The default combination of each app (`pocket-id-nginx` with the first database) is also in `checks.x86_64-linux`, so `just test-vm`, the gate's `xcheck` and the nightly prebuild run it; the full matrix lives in `legacyPackages.x86_64-linux.testbed.<app>` and is never part of `checks`.

Through the agent gate (Kiro): `testbed <name> <app> [combo …]`, evaluated on gusto, built on tummi as for `xcheck` ([gusto](#gusto--the-admin-workstation)).

### Add an app

A new file under `tests/testbed/` (or next to the app's package) calls the wrapper's `mkTest`, and `flake.nix` adds it to `legacyPackages.x86_64-linux.testbed` and its default combination to `checks`:

```nix
# tests/testbed/opentodo.nix
{ testbed, pkgs }:
testbed.mkTest {
  app = {
    name = "opentodo";
    package = pkgs.opentodo;
    command = "${pkgs.opentodo}/bin/opentodo";
    environment = ctx: {
      OIDC_ISSUER = ctx.oidc.issuer;
      OIDC_CLIENT_ID = ctx.oidc.clientId;
      OIDC_CLIENT_SECRET = ctx.oidc.clientSecret;
    };
  };
  needs = [ "mailpit" ];
  script = ''
    with tb.step("alice logs in"):
        tb.expect_status(tb.login("alice"), 200)
    with tb.step("carol is refused"):
        tb.expect_status(tb.login("carol"), 401)
  '';
}
```

The app comes as `module` (a NixOS module that reads `config.testbed.app.context`), `package` (a package and a command line, run by a generic unit) or `image` (an OCI image archive, `dockerTools.pullImage` by digest). To test a change before upstream merges it, build the `package` form from the upstream source at a pinned commit with the patch files. The arguments, the fixtures (users alice, bob, carol, dave, erin; clients `<app>-confidential` and `<app>-public`) and the script helper (`tb.login`, `tb.logout`, `tb.login_url`, `tb.expect_claim`, `tb.mail_last`) are in the test bed's [README](https://github.com/tioan/nixos-testbed#readme).

### Try it in a real browser

```bash
run="${XDG_CACHE_HOME:-$HOME/.cache}/nixos-testbed/$(date +%s)"; mkdir -p "$run" && cd "$run" && nix run ~/Projects/homelab/nixlab#legacyPackages.x86_64-linux.testbed.selftest.keycloak-nginx-postgresql.driverInteractive; cd - && rm -rf "$run"
```

On an x86_64-linux machine with KVM. In the driver: `start_all()`, then `proxy.forward_port(8443, 443)`; on the machine with the browser point `idp.testbed.test` and `app.testbed.test` at that port's address and trust `ca.crt` from `nix build --print-out-paths ~/Projects/homelab/nixlab#legacyPackages.x86_64-linux.testbed.ca` on that same machine (the CA is generated at build time, so it is the one in that machine's store).

### Change the test bed itself

The input is pinned by tag: `just bump testbed <tag>`, with a signed commit. Against a checkout: `--override-input testbed path:../nixos-testbed`. Changes to the test bed go to admin/nixos-testbed (public: neutral texts, see its `AGENTS.md`).

## Prose checks

The pages under `docs/site` and the blog drafts under `docs/blog-drafts` get two offline text checks: Vale blocks clear house-style violations, LanguageTool gives advice on grammar and spelling. Nothing is sent to a third-party service.

### What blocks

The flake check `prose-style` runs [Vale](https://vale.sh/) over the Markdown under `docs/site` and `docs/blog-drafts`. `just merge` builds it on the merge result, so a violation stops the merge before the push.

```sh
nix build .#checks.$(nix config show system).prose-style
```

Vale skips front matter, code blocks, code spans and URLs. The house style lives in `docs/prose/vale/` (`.vale.ini` and `styles/Lab/*.yml`) and has no dependency on the rest of the repository, so another repository can take it over unchanged.

Current rule: write "Hackspace" and "Makespace", never `Hackerspace`, `Makerspace` or `Hacker/Maker`. The message names the file and line and suggests the replacement, lower case in the middle of a sentence.

### What is advice

`just prose` runs `ltex-cli-plus` (LanguageTool) and prints hints. It never fails because of them. The language comes from the path: `/en/` is checked as `en-US`, `/de/` as `de-DE`.

```sh
just prose                              # pages changed against origin/main
just prose docs/site/en/operate/how-to/hotfix.md
```

`just merge` prints the same hints for the files of the branch and goes on. Cached data goes under `$XDG_CACHE_HOME/ltex`.

Rules that only produced false positives on these pages are switched off in `docs/prose/prose.sh` (`UPPERCASE_SENTENCE_START`, `PREPOSITION_VERB`, `ZWISCHEN_BISSTRICH`, `LEERZEICHEN_NACH_VOR_ANFUEHRUNGSZEICHEN`, `DE_CASE`). Heading attribute lists such as `{ #id }` are stripped before checking.

### Add a word

One word list feeds the checker. Host, provider and service names come from `inventory.json` (with the German genitive `s`, for example `ursalias`). Product and project names go into `docs/prose/words.txt`, one per line.

### Add a rule

1. Add a file `docs/prose/vale/styles/Lab/<Name>.yml`. A `substitution` rule with `level: error` blocks.
2. Add a test line to a docs page, run the check and confirm it fails with file and line.
3. Remove the test line and fix real hits in the same pull request.

Only rules without false positives get `level: error`. Anything uncertain belongs in the advisory part.

## Deployment & operations

The pull hosts (zummi, aldrin, grammi, ursalia, tummi) keep `/etc/nixos` as a checkout of the private GitHub repo and build themselves. cuckoosegg and remote-collector are pushed to, zorlock and gusto are switched on the Mac itself with `darwin-rebuild` ([macOS hosts](#macos-hosts)).

| Host | Manual deploy | Automatic |
| --- | --- | --- |
| zummi, aldrin, grammi, ursalia, tummi | `just ship <host> "<message>"` = commit, push, `git pull` + `nixos-rebuild switch` on the host | nightly auto-upgrade, reboot window 04:00–06:00 |
| cuckoosegg, remote-collector | `just deploy-push <host>` (from a committed tree, built on ursalia, copied to the target) | ursalia pushes daily, cuckoosegg at 06:30, remote-collector at 07:00 |
| zorlock | `just mac-switch zorlock` (= `deploy-zorlock`: `git pull` + `darwin-rebuild switch` with sudo, with a summary) | none |
| gusto | `just mac-switch` on gusto, from the working copy | none – `just mac-upgrade` for the Homebrew pins |

### Nightly upgrade

Since 2026-10-31 only ursalia updates the inputs: `git-deploy-prebuild` (`services.gitDeploy.prebuild` from [git-deploy](https://github.com/tioan/nixos-git-deploy/blob/v0.3.0/modules/prebuild.nix); its upload in `modules/nix-cache-lab.nix`, with the input [s3-binary-cache](https://github.com/tioan/nixos-s3-binary-cache)) pulls `main` at 01:30 (after ursalia's backups), updates `nixpkgs` and `nixpkgs-unstable`, builds every host (one evaluation, one build for all of them), runs every flake check (at most 4 builds at once, so the VM tests neither swap nor run out of time; a failed check is built once more alone, nixlab#326), uploads everything not on cache.nixos.org, signed, to the nix cache (bucket `nix-cache` in Garage on aldrin) and only then pushes the new `flake.lock` with its deploy key, in a commit signed with its own key. Between the build and the upload it also moves `nixpkgs-darwin`, `nix-darwin` and `home-manager` as an optional group and builds the Macs on zorlock; if that fails, only these three stay behind ([inputs](#inputs-and-their-pins), nixlab#837). `sops-nix` is bumped by hand with the diff read: its activation code runs as root with every secret. If one host does not build, the lock is held back for all. If the push fails after the lock commit, the run resets the checkout to the verified commit it built on, so the next pull there still fast-forwards (nixlab#762). From 04:00 the nightly upgrade from the input [git-deploy](https://github.com/tioan/nixos-git-deploy) on every host resets `flake.lock` to HEAD, fast-forwards `main` if its tip is signed (see below), builds and switches – with the cache as a second substituter after cache.nixos.org, so even small hosts like zummi no longer build anything themselves. Since 2026-11-18 that includes the hundreds of small configuration derivations (units, `etc` files) that nixpkgs marks `allowSubstitutes = false`: `always-allow-substitutes` lets Nix fetch them from the cache too (nixlab#326). Before the rebuild the upgrade checks that aldrin's S3 answers; if it does not, that run goes without the lab cache instead of waiting on its lookups (nixlab#460). An aborted run no longer leaves a modified `flake.lock` behind (reset at the start and in `ExecStopPost`; `just sync` discards it too). The GitHub host key is pinned because nobody is watching. A configuration error that only shows up on a cold boot therefore takes the host down at 04:00 – for the VMs there is the provider's console for that. Each host's run starts at the same minute every night between 04:00 and 04:45 (a delay fixed per host); with a delay drawn anew, a deploy at 04:09 once started the upgrade in the middle of its own switch, and the deploy ended with status 4 (nixlab#1215). Since git-deploy v0.3.3 the upgrade waits for a switch that is already running, and `just sync`/`rebuild`/`deploy`/`check` refuse while `nixos-upgrade` runs.

While `just try` holds a host on a topic branch, the upgrade skips it until the branch is merged ([Test a branch before merging](#test-a-branch-on-a-host-before-merging)).

### Planned reboot

`nixos-upgrade` reboots on its own only when kernel, initrd or kernel modules changed; everything else is switched live, and a configuration error that only a cold boot shows can then sit there for weeks (#708). So each host also reboots once a week on its own day, if its last boot is at least two days old: Mon tummi, Tue aldrin and cuckoosegg, Wed zummi and remote-collector, Thu grammi, Fri ursalia, Sun sunni (`profiles/planned-reboot.nix`). Two days and not more: a boot younger than that skips a whole week, so the longest gap is just under nine days and stays below `RebootOverdue`'s ten. The unit that has just switched the host asks `planned-reboot-due`: `nixos-upgrade` within 04:00–06:00, ursalia's push to cuckoosegg and remote-collector within 06:00–09:00. A failed or held upgrade does not reboot. As with a new kernel there is no automatic way back to the previous generation, and the alerts are muted until 06:00.

zorlock restarts on Saturdays at 04:30 under the same rule (`hosts/zorlock/reboot.nix`), with an authenticated restart so that FileVault does not stop it. The password for that is a sops secret of zorlock (`just zorlock-authrestart-password`): whoever is root there can read it. `just reboot-zorlock` does the same by hand, from the home LAN.

### Signed main

Every pull of `/etc/nixos` – the nightly upgrade, ursalia's prebuild, `just sync`/`deploy`/`check` – goes through `auto-upgrade-git-pull` (Input `git-deploy`, [`pkgs/auto-upgrade-git-pull.nix`](https://github.com/tioan/nixos-git-deploy/blob/v0.1.0/pkgs/auto-upgrade-git-pull.nix)): it fetches, checks the SSH signature of the tip of `main` against `/etc/auto-upgrade-git/allowed-signers` from the running system, and fast-forwards only to that checked commit. Who may sign is in `git-signers.nix`:

- **trusted** – the workstation keys: the resident key `git-signing` of a plugged-in YubiKey (`admin-yubikey` for the primary, `admin-yubikey-backup` for the backup), else "nixlab commit signing" in 1Password through `op-ssh-sign` (both through gusto's `git-ssh-sign`; gusto signs every commit, `just merge`/`seal`/`bump` too; `NIXLAB_SIGN_1PASSWORD=1` forces 1Password). A commit signed by either vouches for everything below it.
- **lock-only** – ursalia's prebuild key. Accepted only for a commit with one parent that changes `flake.lock` and nothing else, on top of an accepted commit; so it cannot carry anything else onto `main`.

Anything else – unsigned, unknown key, a lock-only commit that changes more – fails the run before it builds; the host keeps running what it has, and `NixosUpgradeStale` reports it after a while. The deploy keys of all hosts except ursalia, whose prebuild pushes `flake.lock`, are read-only (`terraform/github/main.tf`, from `lib/host-roles.json`), so a compromised host cannot push either.

GitHub's own merge commits are unsigned. PRs are therefore merged with `just merge <branch>` (signed merge commit, push; GitHub marks the PR merged). Before the push the recipe builds the checks `formatting`, `deadnix`, `prose-style` and `docs-public-check` (the public docs, anonymised and checked) on the merge result, together with the small generated-file, source-rule and expiry checks (`inventory`, `hosts-mkhost`, `own-packages` and others). The expensive evaluating checks run only when the merge touches what they read: `hosts-eval`, `host-roles`, `dns-records`, `agent-context` and the other checks built on the host configurations when it changes `hosts/`, `modules/`, `profiles/`, `pkgs/`, `lib/`, `openwrt/`, `tests/`, the inventory or the flake files; `script-tests` when it changes `scripts/` or `.claude/skills/`. The recipe prints one line naming the checks it skipped (the lists are in `just/deploy.just`). If one fails, nothing is pushed. VM tests are not part of it. If an unsigned commit ends up as the tip anyway, `just seal` shows the last commits and puts a signed empty commit on top. A host can always be updated by hand: `ssh root@<host>`, then `cd /etc/nixos && git pull --ff-only && nixos-rebuild switch --flake .#<host>`.

Next: [Monitoring](#monitoring).

## Monitoring

Everything ends up on grammi: **vmagent** on every host sends metrics, **Vector** journald and nginx logs, both over the mesh to **vmauth** on grammi (`:8437`, TLS 1.3), which passes them on to VictoriaMetrics and VictoriaLogs on loopback. Every sender logs in as itself (one user and password per host, `just telemetry-credentials`), may only write, and vmauth stamps its `host` onto everything it writes – a host taken over can neither read the other hosts' data nor write in their name. ursalia is the exception for `host`, because it writes for gruffi and the OpenWrt devices; it and zorlock's version check may also run instant queries (`hosts/grammi/telemetry-ingest.json`). Deleting series needs an admin key from sops. Grafana (`metrics`) and logchef (`logs`) sit behind the reverse proxy with SSO. Exporters per host come from `modules/metrics.nix`; whatever has no endpoint of its own goes through node_exporter's textfile collector (`/var/lib/prometheus-node-exporter-text-files`), written by small timers or services. Each of them runs sandboxed as its own user and can write only its own subdirectory `writers/<name>/` ([`nixos-textfile-metrics: modules/textfile-metrics.nix`](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/textfile-metrics.nix), #320); only the root jobs nixos-upgrade and the restic backups write the main directory. Every writer with a periodic timer is also listed with its interval in `textfile-writers.prom` (`nixlab_textfile_writer_interval_seconds{dir}`, taken from `OnUnitActiveSec` or the `interval` option), which `TextfileWriterStale` compares with the file times; `interval = null` takes a writer out (#499). The Hosts Overview shows the age against the alert limit in the table "Textfile writer freshness". The writers:

| Textfile metric | Host | Source |
| --- | --- | --- |
| `fwupd_updates_*` | ursalia | `fwupdmgr get-updates` after each metadata refresh |
| `smart_selftest_*` | ursalia | self-test log of every disk in `services.diskHealth.devices` (`smartctl -l selftest`), hourly (`nixos-textfile-metrics: modules/disk-health.nix`) |
| `wifi_link_*` | tummi | `iw dev wlo1 link` (PHY mode, width, MCS, NSS), every 30 s |
| `node_wifi_*`, `wifi_link_*` | zorlock | `system_profiler SPAirPortDataType -json` every 60 s, same names as on tummi (no receive rate, retries or separate receive PHY mode on macOS; macOS redacts SSID/BSSID without Location Services even for root, shown as "n/a" in the dashboard), plus `wifi_link_noise_dbm` |
| `apple_content_cache_*` | zorlock | `AssetCacheManagerUtil --json status` every 5 min: active, space used, limit, bytes served to devices and fetched from Apple |
| `unit_cgroup_*` | all Linux hosts | CPU time and memory per systemd service from its cgroup, every 15 s (`unit-metrics` in `modules/metrics.nix`); counts every process of the unit, containers with `--cgroups=split` included |
| `esphome_builder_data_bytes` | ursalia | Size of `/var/lib/esphome-builder` (toolchain cache), hourly |
| `gruffi_power_watchdog_*` | ursalia | Whether gruffi answers, the strip's Wi-Fi over BLE, the decision and its brakes, every 30 s ([gruffi](#power-watchdog)); dashboard "Homelab / gruffi power watchdog" |
| `shelly_cert_push_*` | ursalia | Per device: expiry of the served certificate, last successful renewal, result of the latest run; written by the tool itself on every daily run into `writers/shelly-cert-push/` (group-writable for its dynamic user) |
| `grafana_public_dashboard_info` | grammi | public dashboards from Grafana's API with the template variables they use, every 10 s; without their links, which carry the access token (#408) |
| `netbird_expected_peers` | grammi | `terraform/netbird/expected-peers.json`, baked into the system at build time; label `netbird_host` (the host it is about), since `host` is the sending host on every series as of 2026-11-02 |
| `nixlab_desec_token_expiry_seconds` | grammi | `terraform/desec-tokens/acme-expiry.json` and `token-expiry.json`, baked into the system at build time; label `acme_host` (the host whose ACME token it is), or `token` and `account` for DNSControl's token of each deSEC account and gruffi's dyndns token (#1613) |
| `shortener_*`, `healthlog_healthkit_*`, `nixlab_state_metrics_*` | aldrin, ursalia | App state from read-only queries ([`nixos-textfile-metrics: modules/state-metrics.nix`](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/state-metrics.nix), #268), every 5 min: short.homelab.example links by state and Chhoto's hit sum (SQLite), HealthLog's HealthKit sync timestamps only (Postgres role with column GRANTs, no values); each job also reports its last success and interval |
| `nixlab_remote_uplink_*` | gw-remote | OpenVPN's status file per uplink: connected, since when, bytes of the current session, every 30 s ([site gateway](#monitoring-2)) |
| `nixlab_netbird_group_sync_*` | grammi | Pocket ID → NetBird group sync (`hosts/grammi/netbird-group-sync.nix`, module from the input netbird-extras): last clean run, token and key expiry, Pocket ID users outside `people.tf` |
| `nixlab_netbird_geolite_*` | grammi | netbird-server's GeoLite files (`hosts/grammi/netbird-geolite.nix`, module from the input netbird-server): files on disk, their date, the date upstream offers, whether upstream answered |
| `stalwart_*`, `nixlab_stalwart_queue_*` | sunni | Stalwart's own Prometheus endpoint (`/metrics/prometheus` on the loopback management listener, Basic Auth with a password made on the host; counters appear after their first event and carry no labels) and the mail queue counted every minute through the management API, since the community edition has no queue gauge (`hosts/sunni/stalwart-metrics.nix`); dashboard "Homelab / Stalwart" (nixlab#853) |
| `nixlab_nixos_upgrade_last_success_timestamp_seconds` | hosts with the nightly upgrade | time of the last successful `nixos-upgrade` (input `git-deploy`), for the NixosUpgradeStale alert |
| `nixlab_reboot_pending`, `nixlab_planned_reboot_info` | all NixOS hosts (the info series on zorlock too) | whether kernel, initrd or modules of the system profile differ from the booted ones, and the planned reboot day (`modules/planned-reboot.nix`), every 15 min; dashboard "Homelab / Reboots" |
| `nixlab_drain_active`, `nixlab_drain_since_timestamp_seconds` | hosts with `services.drain` (ursalia) | 1 while the host drains and the time the drain began, every minute (`modules/drain.nix`, #1904); no alert yet |
| `nixlab_optional_mount_mounted` | hosts with `services.optionalMounts` (aldrin) | 1 or 0 per filesystem the host boots without, from `mountpoint`, every minute (`modules/optional-mounts.nix`, #1327) |
| `kiro_credits_total`, `kiro_turns_total`, `kiro_turn_seconds_total`, `kiro_usage_exporter_*`, `kiro_credits_plan_limit`, `kiro_credits_period`, `kiro_period_start_timestamp_seconds`, `kiro_usage_sleeping_since_timestamp_seconds` | work Mac (pushed) | Kiro credits per turn from the session files `~/.kiro/sessions/*/*/messages.jsonl`, as counters by origin (dispatcher or chat), client (app, CLI, headless), agent, model, project and turn status; every 5 minutes through vmauth with the sender's own credentials, counts only, never message content (`scripts/kiro-usage`, #1370); dashboard "Homelab / Kiro usage" |
| `claude_tokens_total`, `claude_cost_usd_total`, `claude_messages_total`, `claude_turns_total`, `claude_sessions_total`, `claude_tool_calls_total`, `claude_usage_parse_skipped_total`, `claude_usage_exporter_*`, `claude_usage_sleeping_since_timestamp_seconds`, `claude_rate_limit_*` | gusto and the work Mac (pushed) | Claude Code usage from the transcripts in `~/.claude/projects` (main and subagent transcripts), as counters by model, project, origin (main or subagent) and entrypoint (desktop app, CLI); every 5 minutes through vmauth with the sender's own credentials. Counts only, never prompts, responses, tool inputs or file contents: tool names only (MCP connector ids are folded to `connector`), project names only from the allowlist `CLAUDE_PROJECTS`. `claude_cost_usd_total` is an API list-price estimate: the plan is a subscription without overage, so there is no cost alert. The weekly limit (`claude_rate_limit_used_ratio`, `…_resets_at_timestamp_seconds`, `…_observed_timestamp_seconds`) comes from the CLI's status line command or from `/claude-usage` (the desktop app's Code tab runs no status line command); it is account-wide but either Mac can send it, and the observation time ages because every run pushes the last reading again. `~/.claude` is a documented exception to XDG: it is Claude Code's own place, and the exporter only reads it; its own state and log are under `$XDG_STATE_HOME/claude-usage` (`scripts/claude-usage`, #1565); dashboard "Homelab / Agent usage" |
| `claude_code_lines_of_code_total`, `claude_code_edit_decisions_total`, `claude_code_active_seconds_total`, `otelcol_process_uptime` | gusto (OTLP, pushed) | what the transcripts cannot tell, from Claude Code's own OpenTelemetry metrics (#1376): lines added and removed (`type`), accept and reject decisions of the edit tools (`tool_name`, `decision`, `source`, `language`) and active time (`type` user or cli), by `model` and `session_id`. Claude Code sends cumulative OTLP every minute to a local OpenTelemetry Collector (`hosts/gusto/claude-otel.nix`, launchd agent `org.nix-community.home.otelcol-claude`), which keeps only these three metrics and an allowlist of attributes (never `user.email` or the account and organization ids), renames them to Prometheus-style names, and pushes them with a persistent queue in `$XDG_STATE_HOME/otelcol-claude/queue` to vmauth's `/opentelemetry/v1/metrics` (sender `gusto`, `otlp = true`), so data from offline periods arrives later. Metrics only: Claude Code's logs and traces exporters stay off. `otelcol_process_uptime` is the collector's own liveness (ClaudeOtelCollectorStale); dashboard "Homelab / Agent usage" |
| `kiro_dispatch_*` | work Mac (pushed) | kiro-dispatch's own metrics after every run (every 15 minutes): last run (time, duration, outcome), runs per outcome, Kiro's items in progress (Status `Waiting` not counted, and how many were left out), open Kiro PRs and the WIP limit, items waiting for the dispatcher (rework, new) and whether the limit has room, worker token and login, exit code and timeout of the last worker run. Also written to `$XDG_STATE_HOME/kiro-dispatch/metrics.prom`; pushed with the usage exporter's code and credentials (`scripts/kiro-dispatch`, #1375) |

| `security_alerts_*` | work Mac (pushed) | the security-alerts scan's own metrics after every run (login and every 6 hours, [#1512](https://github.com/admin/nixlab/issues/1512)): time and exit code of the last scan, repos scanned, repos with open alerts, repos with unknown state; counts only, no repo names. Pushed through `scripts/kiro-usage/vmpush.py` with the settings of the Kiro exporters; dashboard "Homelab / security-alerts" |

The dashboards are JSON in `hosts/grammi/dashboards/`, provisioned from the repo (changes only via commit + deploy of grammi). `topology.json` is generated by `just topology`. "Export as image" is rendered by the Grafana image renderer on grammi (headless Chromium, loopback only `127.0.0.1:8082`); sharing outside see [access](#grafana-public-dashboards-through-dash).

| Dashboard | Shows |
| --- | --- |
| Overview | The network and the lab on one page: gruffi's WAN traffic, protocols, top devices, remote AS, services and countries from the flows, the home uplink's load against `uplinks.*.bandwidth` in `inventory.json`, exit nodes, Remote uplinks, firing alerts and their history. Flow panels stop 2 minutes before now, because flows arrive when they end. The layout follows the console of [Heimnull](https://heimnull.com/), only the layout is adopted; the assessment of the product is in nixlab#259. Not for sharing |
| Hosts Overview | Scrape targets, CPU/memory/disk/network per host, failed units, certificates and their CAA pin check, backups (btrbk, restic, run duration per phase), pending firmware, WLAN band/signal |
| Reboots | Days since the last boot, pending reboots and the planned reboot day per host with a planned reboot |
| Kiro usage | Kiro credits of the work Mac: this billing period (`kiro_credits_period`, from the 1st of the month) against the plan limit and the estimated extra cost, per day by model, origin (dispatcher or chat), client, project and turn status, turns per day by agent, age of the last push |
| Agent usage | Kiro and Claude Code side by side (#1565): Kiro credits per day and this period as a share of the plan, Claude tokens per day (by type, model, project, entrypoint) and the weekly limit used with its reset time and the age of the reading; estimated USD per day for both (list-price equivalents: Kiro's credits at the overage price, Claude's API list-price estimate), share of subagent tokens, share of cache reads, top tool calls, age of the last push of each exporter; from Claude Code's OpenTelemetry metrics on gusto (#1376) lines of code per day, edit decisions and active time per day |
| kiro-dispatch | The dispatcher on the work Mac: age and outcome of the last run, runs per hour by outcome, WIP against the limit, items waiting (rework, new), token and login, worker exit code, durations |
| security-alerts | The security-alerts scan on the work Mac: age and exit code of the last scan, repos with open alerts, repos with unknown state, history |
| Topology | Hosts, exporters and data flows as a Graphviz diagram |
| NetBird | Control plane reachable per host; peers per host as expected (Tofu) / known (network map) / connected P2P / connected relay, plus deviations; connection history, P2P latency, sync and setup times; netbird-server (signal, relay, gRPC, API); throughput and volume of the exit nodes aldrin/zummi per IP family ([exit nodes](#monitoring-1)) |
| Wi-Fi | ursalia's and zorlock's band (2.4 / 5 / 6 GHz) over time, channel, signal, PHY mode, link rate, traffic, MCS, retries, time associated |
| Disk Health | SMART of the disks in `services.diskHealth.devices` (ursalia, tummi): status, critical warnings, wear, spare, temperature, data written, ATA error counters, outcome and age of the last self-tests |
| Fiber modem | Modem on gruffi's `lan2`: optical Rx/Tx power with the class B+ limits, BIP/CRC errors, hardware status, traffic on the Link port; plus gruffi's load, memory, conntrack and `lan2` |
| Mobile connection | cubbi's 5G modem: connection, technology and operator, SIM 1/2 and PIN tries, RSRP, SNR and RSRQ per radio, throughput, hourly speed test, latency and loss, data per day and over 30 days |
| Internet lines | gruffi's home line and cubbi's mobile connection side by side: hourly speed test, latency and packet loss, daily means over 30 days, data used by the tests |
| Bambuddy | 3D printer behind Bambuddy: connection, state, print progress, layers, time left, queue, nozzle, bed and chamber temperatures against their targets, prints and filament totals |
| gruffi Wi-Fi | gruffi's access points: stations per SSID and band, signal per client (with MAC, not for sharing), traffic and retries, PCI devices |
| gruffi Wi-Fi radio | gruffi's radios after mt7996app: channel, noise and busy time per radio, stations per SSID, traffic and stations with rate, MCS and airtime (with MAC, not for sharing), neighbours, mt76 transmit counters |
| gruffi cooling | gruffi's temperatures (CPU, Wi-Fi sensors), fan speed and PWM |
| gruffi DHCP | gruffi's current DHCPv4 leases with their inventory name, those not in the inventory (split into devices with a globally unique MAC and private, locally administered addresses, nixlab#201), leases and pool usage per network, the DNS groups (nixlab#105) with their devices (with MAC and client hostname, not for sharing) |
| Matter & Thread | Matter devices HA cannot reach (`sensor.matter_gerate_nicht_erreichbar`), Matter reports gruffi rejected per rule, state of the HA scrape |
| Zigbee | Zigbee2MQTT devices HA cannot reach (`sensor.zigbee_gerate_nicht_erreichbar`) against all devices (`sensor.zigbee_gerate_gesamt`) and the threshold of `ZigbeeDevicesUnavailable` (30 % of all, at least 3), state of the HA scrape |
| Power meter | The grid meter through the Tibber Pulse (nixlab#1460): active power, kWh and cost per day and per 30 days, current, power, voltage and frequency per phase with their bands, health of the Pulse (availability, data age, battery, temperature, uptime, WiFi and radio link, invalid readings), price and cost today, this month and forecast |
| Home network flows | Who talks to whom in the home networks: traffic per device, top devices and destinations by AS, goflow2's health. Each device name opens "Flow device" with its destinations, ports and latest records; there a dropdown lists every device seen in the time range. Not for sharing |
| Paperless | Health (Celery, Redis, DB, index, classifier), documents, inbox, failed tasks, storage, log warnings |
| paperless-gpt | OCR and suggestion backlog, OCR time per page, LLM requests, durations, tokens, errors; zorlock's GPU and memory |
| ESPHome builds | The build server on ursalia: health, ESPHome version, builds and success rate, duration per build and device, CPU and memory next to Paperless, toolchain cache size, warnings. Builds and durations come from the log lines "Starting job …" / "Job … completed/failed" via LogsQL; device-builder has no metrics endpoint |
| Shared dashboards | Every public dashboard with the link for guests (live from Grafana's API), whether it is paused and which variables it uses (those panels stay empty for guests); every dashboard links here at the top right |
| Web & Security | nginx and Traefik requests, status codes, durations; CrowdSec bans, alerts, parser hits; row "Threat feeds (Q-Feeds)": entries, age and licence of the Q-Feeds lists (#1455) |
| short.homelab.example | Short links by state, code and name lookups by status (redirect vs. unknown), OpenInvento scans through `/I/`, requests by route, response time, the external check from zummi; traffic from the vhost's own log `shortener.no-crowdsec.log` (nginxlog namespace `shortener`) |
| Public endpoints | Every public endpoint from `inventory.json`, over IPv4 and IPv6 separately, probed from another provider (zummi for aldrin, grammi for zummi): now and history, response time, last HTTP status, time left on the served certificate ([`modules/public-probes.nix`](modules/public-probes.nix), #169). The mail listeners on sunni (SMTP 25 with STARTTLS, submissions 465, IMAPS 993) are probed the same way, banner and certificate only: no mail sent, no login (#882); SMTP 25 comes from grammi because IONOS blocks outbound port 25 by default, the other two from zummi; their row is on *Homelab / Stalwart* |
| Garage (S3 storage) | aldrin's Garage: cluster health, disk, S3 requests/errors/duration, resync and GC queues |
| VictoriaMetrics & VictoriaLogs | Ingest rate, disk usage, query duration, active series |
| zorlock (Mac mini) | mactop: thermal state, CPU/GPU, power, DRAM bandwidth, temperatures, memory, fan (no GPU frequency: mactop reports 0 on the M6); Ollama requests, speed, model load times |
| Apple Content Caching | zorlock's cache for Apple downloads: status, space used against the limit, served to devices against fetched from Apple, downloads saved |

**Expected vs. known peers (NetBird):** "expected" is computed by OpenTofu from the policies with the group membership at the last `just netbird-apply` (example: aldrin 6, grammi 8, cuckoosegg 4). "known" is what the management server really distributes. A device that joins later raises known at once, expected only after the next apply + deploy of grammi – on purpose, so a new peer is visible. The model ignores posture checks; see the header of `expected-peers.tf`.

**Log level:** Vector turns journald's `PRIORITY` into the `level` field. Python services log to stderr, so journald files every line as an error. Lines in the format `<date> <time> INFO|WARNING|ERROR …` therefore take their level from the text, minus the colour codes (`modules/log-shipping.nix`).

**Grafana pitfall:** state timelines with `mergeValues` and colour mode "thresholds" turn numbers into threshold buckets ("1+", "< 1") before value mappings are applied. Use colour mode "fixed" and put text and colour into the mappings.

### Metric names and the lint check

Two flake checks keep metric names honest without running a single writer: `metrics-lint` asks promtool whether the names follow Prometheus' naming rules, `metrics-names` asks whether every name an alert or a dashboard uses is produced somewhere. Both read `tests/metrics/` and run on x86_64-linux and aarch64-darwin (#787).

#### What is checked

`tests/metrics/fixtures/<slug>.prom` is a sample of what one writer emits, as deployed, prefix included. The first line names the writer, `# source: <repo path>[, <repo path>]`; the check fails when the path does not exist, so a moved writer cannot leave an orphan fixture behind.

- `metrics-lint` runs `promtool check metrics` on every fixture. A complaint without an entry in `lintExceptions` fails, and so does an entry promtool no longer reports.
- `metrics-names` collects every own-prefix name from `hosts/grammi/alerting/*.nix` (comment lines dropped) and `hosts/grammi/dashboards/*.json`. A name ending in `_` is a prefix fragment and is skipped. `_bucket`, `_sum` and `_count` pass when the base name is produced. Every other name has to be produced by a fixture, a `record =` or `metric =` literal in the alerting files, `inputMetrics` or `externalNames`. The failure names the file and the metric.

Both checks only show what the fixtures claim. A fixture that no longer matches its writer goes unnoticed, so change both in the same commit.

#### The allowlist

`ownPrefixes` in `tests/metrics/exceptions.nix` lists the prefixes this repo owns (`nixlab_`, `gruffi_`, `wifi_`, `netbird_expected_`, `node_wifi_station_`, ...). It is an allowlist on purpose: upstream names (`up`, `node_*`, `go_*`, `ALERTS*`) are never linted or demanded by accident. A prefix is granular where a family shares its root with an upstream exporter. A fixture family outside the list fails `metrics-lint`; a prefix no produced name uses fails `metrics-names`, so the list cannot grow stale.

#### Exceptions file and columns

`tests/metrics/exceptions.nix` is the only hand-maintained list. Every entry has a `reason`; entries that stand for a change also have `fixedBy`: `PR 2`, `PR 3`, `PR 4`, `unscheduled` or `never`. The PR that fixes a name deletes its entry.

| Section | Holds | Columns |
| --- | --- | --- |
| `lintExceptions` | names promtool flags today, by metric name | `reason`, `fixedBy` |
| `documentedNames` | names promtool cannot flag but #787 lists: recording rules, timestamps named `_seconds` | `reason`, `fixedBy` |
| `inputMetrics` | metrics of flake inputs, by exact name | `tag`, `names` |
| `externalNames` | own-prefix names an upstream exporter makes, such as nginxlog's `shortener_http_response_*` | `reason` |
| `nameCheckExceptions` | names an alert or dashboard uses that nothing emits | `reason`, `fixedBy` |

`documentedNames` entries must still exist in a fixture or as a `record =`, and `nameCheckExceptions` entries must still be used and still be unproduced; otherwise the check asks you to remove them.

#### Adding a writer fixture

1. Read the writer and write `tests/metrics/fixtures/<slug>.prom` with the `# source:` line and exactly the HELP, TYPE and sample lines the code emits. Where the code prints no HELP, the fixture has none.
2. Use the name as deployed. `metricPrefix = "nixlab_"` from `modules/textfile-metrics-lab.nix` belongs in the name.
3. Add the prefix to `ownPrefixes` if it is new.
4. Run the gate. Every promtool complaint needs an entry in `lintExceptions` with a reason and a `fixedBy`, or a fix in the writer.

#### Renaming a metric of a module input

The input repos have their own checks. Here, `inputMetrics.<input>` lists their names, exact and not as prefixes, read at the tag in `tag`. A bump that renames a metric therefore changes the list in the same PR as the consumer. An alert left on the old name fails `metrics-names`. `tag` records which version was read; the check does not compare it with `flake.nix`, so update it with the bump.

#### What promtool cannot see

- A Unix timestamp named `_seconds` looks like a duration. These go into `documentedNames` with the PR that renames them.
- Recording rules are no samples, so no fixture holds them; the name check reads their `record =` literal.
- `hosts/grammi/alerting.nix` and names assembled at run time (`${issues.metricPrefix}`, label values) are not scanned. The scope is `alerting/*.nix` and the dashboards.
- Fixture values are placeholders. The checks look at names, HELP and TYPE, not at what a writer would measure.

### Alerting

**vmalert** on grammi evaluates rules, one instance against VictoriaMetrics, one against VictoriaLogs. **Alertmanager** groups, mutes and repeats. Every group becomes a **GitHub issue** in `admin/nixlab` (see below). Groups with `severity="critical"` also go to **Home Assistant**, which turns them into a push notification on the iPhone and a notification in HA's web UI. Both disappear again once the alert resolves. The same groups also go to the [Bark app](#bark), which keeps them as a history. Everything listens on `127.0.0.1` only. The ways out are the issue receiver (to `api.github.com`), bark-server (to Apple's push service) and the webhook to HA over the mesh (policy `alerting-home-assistant`, grammi → HA:8123 only). Alertmanager's web UI (alerts, silences) is at `alertmanager.homelab.example` or `alerts.homelab.example`, behind the reverse proxy with SSO, `homelab_admins` only. Code: `hosts/grammi/alerting.nix`, the rules in `hosts/grammi/alerting/`. remote-collector has its own, see [below](#remote-collector-its-own-alerting).

| Alert | Based on | Fires when |
| --- | --- | --- |
| UnitFailed | journal: systemd's "unit failed" (`MESSAGE_ID d9b373ed…`) per host and unit in 30 min (failures in the mute window: 3 h), plus `node_systemd_unit_state{state="failed"}` for 10 min | one failure is enough, the message gives the count |
| MacosUpdatePending, MacosUpdateCheckStale | `macos_updates_pending`, `macos_updates_last_check_timestamp_seconds` | macOS update pending for over a week, daily check without success for 3 days (zorlock); installed by hand |
| NixosUpgradeStale | `nixlab_nixos_upgrade_last_success_timestamp_seconds` | no success for 26 h, except under a deploy hold |
| RebootPending | `nixlab_reboot_pending` | pending for 26 h, except under a deploy hold |
| RebootOverdue | `node_boot_time_seconds` | no reboot for 10 days, except under a deploy hold |
| BackupRunFailed, BackupNotVerified, BackupMetricMissing | `nixlab_backup_last_run_failed`, `nixlab_backup_verified_timestamp_seconds` | last run not verified, last verified run older than 26 h (0 = never), metric gone |
| BackupRunSlow | `nixlab_backup_last_run_duration_seconds{phase="backup"}` | last run's `restic backup` more than twice its 7-day median and over 15 minutes |
| BackupBucketNoNewObject, HealthlogOffhostIncomplete | `nixlab_s3_last_new_object_timestamp_seconds`, `nixlab_s3_new_objects_24h` | aldrin's view: nothing new in the bucket for 26 h; HealthLog fewer than 3 objects in 24 h |
| StateMetricsStale, HealthLogSyncStale | `nixlab_state_metrics_last_success_timestamp_seconds`, `healthlog_healthkit_last_sync_timestamp_seconds` | a state metrics job without success for three intervals (schema change, lost GRANT); no HealthKit sync for 48 h |
| ResticBackupStale, ResticCheckFailed | `restic_backup_timestamp`, `restic_check_success` | newest snapshot older than 26 h, check failed |
| BtrbkSnapshotStale | `btrbk_last_snapshot_timestamp_seconds` | older than 26 h |
| TextfileWriterStale | `node_textfile_mtime_seconds`, `nixlab_textfile_writer_interval_seconds` | no file of a textfile writer written for three of its intervals (at least 5 min, for 10 min): its timer is stopped or its runs fail; a stopped timer leaves the unit inactive, not failed, and the file at its last value, so `UnitFailed` stays silent. Only writers with a periodic timer are checked (the interval comes from the module, see below), not event-driven ones (`netbird-expected-peers`, `fwupd`), the `v64` writers or the root jobs |
| ShellyCertPushRunFailed, ShellyCertPushStale, ShellyCertExpiring | `shelly_cert_push_*`, `node_textfile_mtime_seconds` | shelly-cert-push on ursalia (#386, #1158): the latest run failed (stays until a run succeeds, unlike the failed unit state); its metrics file older than 3 days or missing (silent timer; `last_success` only moves on a renewal, so the file age is the heartbeat); the strip's certificate expires in less than 14 days |
| CertExpiring | `ssl_certificate_expiry_seconds`, only `/var/lib/acme/<domain>/cert.pem`, `node_systemd_unit_state` | less than 21 days, only for certificates the host still has an `acme-<domain>.service` for (a name that left the configuration leaves its directory behind); a host without systemd unit metrics is checked as before |
| DiskFull | `node_filesystem_*` | above 85 % for 15 min |
| DiskFullWithin7Days | `node_filesystem_avail_bytes`, `node_filesystem_size_bytes` | the linear trend of the last 3 days reaches 0 free bytes within 7 days, while less than 30 % is free, for 1 h; a warning ahead of `DiskFull`, so the next step is `du -x` for what grows or a resize (#1748) |
| InodesLow | `node_filesystem_files_free`, `node_filesystem_files` | over 90 % of a filesystem's inodes used for 30 min (filesystems without an inode count, such as btrfs, are skipped); `df -i`, then `du --inodes` for the directory with the most files (#1748) |
| MemoryAvailableLow | `node_memory_MemAvailable_bytes`, `node_memory_MemTotal_bytes` | under 10 % of the memory available for 30 min (a nightly upgrade dipping for minutes does not fire); find the biggest unit with `systemd-cgtop -m` (#1748) |
| MemoryPressureHigh | `node_pressure_memory_waiting_seconds_total` | tasks wait for memory more than 20 % of the time (PSI some, 5 min rate) for 15 min: the host is thrashing, as zummi was for 34 h on 2026-09-25 (#1748) |
| OomKillDetected | `node_vmstat_oom_kill` | the kernel's OOM-kill counter rose within the last hour (kills inside a cgroup limit count, such as nixos-upgrade's); the kernel log names the victim (#1748) |
| NetbirdManagementDown | `up{job="grammi-netbird",instance="netbird-server"}` | grammi's scrape of netbird-server's metrics port (management, signal and relay are one process) failed for 5 min: existing tunnels run on, new peers and logins fail; `TargetDown` skips this target (#1748) |
| BtrfsDeviceErrors | `node_btrfs_device_errors_total` | any btrfs device counter (corruption, read, write, flush, generation) above 0 for 5 min; the counter is stored in the filesystem, so the alert stays until it is reset with `btrfs device stats -z <mount>` after the cause is looked into (#276) |
| OptionalMountMissing | `nixlab_optional_mount_mounted` | a filesystem the host boots without is not mounted for 15 min (longer than the mount may take after a boot); a device that never shows up leaves the mount unit inactive, not failed, so `UnitFailed` stays silent |
| KiroUsageExporterStale | `kiro_usage_exporter_last_run_timestamp_seconds`, `kiro_usage_sleeping_since_timestamp_seconds` | no push of the work Mac's usage exporter for 30 min (it runs every 5 min). A sleeping laptop stops pushing too: before sleep it pushes `kiro_usage_sleeping_since_timestamp_seconds` (sleepwatcher, `scripts/kiro-usage/sleep_notify.py`), and the alert stays quiet while that is newer than the last exporter run; the first run after waking re-arms it. Without a sleep notice (no network, empty battery) it fires; mute it with `mute` in `inventory.json` when that is known. It fires only on workdays (Monday to Friday) from 06:00 to 18:00 UTC |
| KiroDispatchNotRunning | `kiro_dispatch_last_run_timestamp_seconds`, `kiro_dispatch_pending_items`, `kiro_dispatch_wip_room`, `kiro_usage_exporter_last_run_timestamp_seconds` | kiro-dispatch has not run for 2 h, the work Mac is up (its usage exporter pushed within 15 min) and work waits: rework, or new work with room under the WIP limit (the dispatcher's own numbers from its last run, so work that arrives after it stopped is not seen) |
| KiroDispatchRunsFailing | `kiro_dispatch_last_run_outcome` | three runs in a row `failed` or `refused` within 100 min, none with another outcome |
| KiroDispatchTokenMissing, KiroDispatchLoginLost | `kiro_dispatch_token_ok`, `kiro_dispatch_login_ok` | the worker token is not readable in the keychain, or kiro-cli is logged out, for 30 min |
| SecurityAlertsFeedStale | `security_alerts_last_run_timestamp_seconds`, `kiro_usage_exporter_last_run_timestamp_seconds` | the security-alerts scan (launchd agent `de.admin.security-alerts`, [#1512](https://github.com/admin/nixlab/issues/1512)) has not run for 13 h (two missed 6-hour runs plus an hour of slack), for 30 min, while the work Mac is up (its usage exporter pushed within 15 min) |
| SecurityAlertsFeedFailing | `security_alerts_last_run_exit_code` | the last scan ended with exit code 1 (a repo's state unknown, issues unreadable, or a GitHub write failed), for 12 h |
| ClaudeUsageExporterStale | `claude_usage_exporter_last_run_timestamp_seconds`, `claude_usage_sleeping_since_timestamp_seconds`, `kiro_usage_sleeping_since_timestamp_seconds` | the same as KiroUsageExporterStale for the Claude usage exporter (launchd agent `local.claude-usage`, log `~/.local/state/claude-usage/exporter.log`): 30 min without a push, quiet while a sleep notice is newer than the last run, only on workdays from 06:00 to 18:00 UTC. A Mac that also runs kiro-usage pushes its sleep notice under the `kiro_` name only, so either name counts |
| ClaudeOtelCollectorStale | `otelcol_process_uptime`, `claude_usage_exporter_last_run_timestamp_seconds` | the OpenTelemetry Collector for Claude Code on gusto (`hosts/gusto/claude-otel.nix`, #1376) sent nothing for 30 min while the same host's usage exporter pushed within the last 15 min (so the Mac is awake and online), for 10 min. Only for hosts that ran the collector in the last week; a sleeping Mac stops both and stays quiet. Log `~/.local/state/otelcol-claude/otelcol.log` |
| ClaudeWeeklyNearLimit | `claude_rate_limit_used_ratio`, `claude_rate_limit_resets_at_timestamp_seconds`, `claude_rate_limit_observed_timestamp_seconds` | the newest reading of the weekly limit (from whichever Mac read it last) is 80 % or more and the week renews in more than 24 hours, for 10 min: time for `/rebalance` ([#1562](https://github.com/admin/nixlab/issues/1562)). A reading from an earlier week has its reset time in the past and never fires. A warning: an issue, no call |
| SmartHealthFailed, SmartCriticalWarning | `smartctl_device_smart_status`, `smartctl_device_critical_warning` | the drive's overall SMART verdict fails; an NVMe sets critical warning bits (each for 15 min) |
| SmartMediaErrorsRising, SmartAtaErrorsRising | `smartctl_device_media_errors`, `smartctl_device_attribute` (raw: reallocated, uncorrectable, pending, reserved blocks used, program/erase fail) | the counter rose within a day; fires on the rise only, never on the stored value (old damage such as tummi's 980 PRO stays silent, #276), and clears a day later |
| SmartSpareLow, SmartWearHigh | `smartctl_device_available_spare`, `…_available_spare_threshold`, `smartctl_device_percentage_used` | NVMe spare dropped within 7 days or is at most twice the drive's threshold; wear at 80 % or more (each for 1 h) |
| SmartLinkErrorsRising | `smartctl_device_attribute` (raw `UDMA_CRC_Error_Count`/`CRC_Error_Count`) | new SATA CRC errors within 7 days: cable or connector, not the flash (#803) |
| SmartAttributeAtThreshold, SmartSelfTestFailed | `smartctl_device_attribute` (value/thresh), `smart_selftest_last_passed` | a SATA attribute at or below the vendor threshold; the newest self-test of a type failed or was aborted (each for 15 min) |
| HostGone, TargetDown | `up` | host sent within the last 24 h, but not now; exporter down for 15 min |
| TargetFlapping | `up` | exporter dropped out at least 3 times within an hour; stays up 15 min after |
| PublicServiceDown, PublicProbeMissing | `probe_success` (blackbox exporter, [`modules/public-probes.nix`](modules/public-probes.nix)), `nixlab_public_probe_expected` | A public endpoint has not answered as expected over IPv4 or IPv6 for 5 min (status and body per endpoint in [`modules/public-probes-targets.nix`](modules/public-probes-targets.nix)); a probe the inventory expects has had no result for 15 min, e.g. because the exporter stopped |
| LocalProbeDown | `probe_success{job=~".+-local-probes"}` (same exporter, [`modules/public-probes.nix`](modules/public-probes.nix), option `services.publicProbes.local`) | A service that is asked on its own host over loopback has not answered as expected for 5 min; today OpenTodo's `/healthz` on grammi, which the proxy's SSO hides from the public probes (#1296) |
| ServedCertExpiring | `probe_ssl_earliest_cert_expiry` | The certificate actually served expires in less than 14 days; renewal happens at 30, so the renewal did not reach the listener (CertExpiring only reads the file) |
| NetbirdGroupSyncStale | `nixlab_netbird_group_sync_last_success_timestamp_seconds` | no clean run for 1 h |
| SyncCredentialExpiring | `nixlab_netbird_group_sync_credential_expiry_timestamp_seconds` | the group sync's token or key expires in less than 30 days |
| DesecTokenExpiring | `nixlab_desec_token_expiry_seconds` | the ACME token of ursalia or zorlock (not pinned to an address, 365 days), DNSControl's token of either deSEC account or gruffi's dyndns token (365 days each, #1613) expires in less than 30 days; the summary names the renewal recipe |
| PocketIdApiKeyExpiring | `nixlab_pocketid_api_key_expiry_timestamp_seconds` | the Pocket ID API key OpenTofu uses (`terraform/secrets.yaml`, date in `terraform/pocket-id/api-key-expiry.json`) expires in less than 30 days: new key in the Pocket ID admin UI, `just pocketid-api-key`, commit both files, deploy grammi |
| IntruviaDown | `nixlab_intruvia_ready` | Intruvia on grammi has not answered `/health/ready` for 10 min (container down, image missing or no PostgreSQL); panel in Homelab / Intruvia |
| IntruviaTokenExpiring | `nixlab_intruvia_token_expiry_seconds` | a host's Intruvia ingest token (365 days, dates in `hosts/grammi/intruvia-tokens.json`) expires in less than 30 days: then its CrowdSec bans no longer reach Intruvia; `just intruvia-crowdsec-token <host>` with a new token |
| PersonNotManaged | `nixlab_netbird_group_sync_unmanaged_person` | Pocket ID user in `homelab`/`homelab_admins` who is not in `people.tf`, for 1 h |
| NetbirdGeoliteMissing | `nixlab_netbird_geolite_files` | no GeoLite file of a kind on disk for 15 min: netbird-server's next start needs `pkgs.netbird.io` |
| NetbirdGeoliteBehind | `nixlab_netbird_geolite_{upstream,local}_date_seconds` | upstream's file more than 60 days newer than the one on disk |
| NetbirdGeoliteUpstreamUnreachable | `nixlab_netbird_geolite_upstream_reachable` | the daily check got no answer for 7 days |
| MqttConnectionFlood | `nixlab_mqtt_ratelimit_packets_total` | the rate limit on the public MQTT port 8883 on grammi dropped more than 50 new-connection packets in 15 min: password guessing or a device stuck reconnecting (nixlab#309) |
| GateConnectionFlood | `nixlab_gate_ratelimit_packets_total` | the rate limit on the agent gate's public port 22022 on grammi dropped more than 50 new-connection packets in 15 min: a scanner or a loop on the work Mac (nixlab#2208) |
| RemoteUplinkDown, RemoteSiteUnreachable | `nixlab_remote_uplink_connected` | one uplink of the remote site disconnected for 30 min; none for 10 min |
| RemoteUplinkFlapping | `nixlab_remote_uplink_connected_since_timestamp_seconds` | an uplink started at least 4 new sessions within 30 min; stays up 15 min after |
| DectTunnelDown, DectRadioDown | `nixlab_dect_tunnel_up`, `nixlab_dect_radio_up` | the mobile DECT box has had no WireGuard handshake for 30 min (it fires while the box is unplugged on purpose, too); its DECT radio down for 15 min (nixlab#1762) |
| CellularDown, CellularSignalWeak, CellularSignalNoisy, CellularReadStale | `nixlab_cellular_*` | cubbi's modem: interface down for 15 min; hourly mean of the best radio below -115 dBm RSRP or below 0 dB SNR for 1 h; modem not read for 15 min (nixlab#2178) |
| ModemRxPowerOutOfSpec, ModemTxPowerOutOfSpec | `modem_pon_rx_power_dbm`, `modem_pon_tx_power_dbm` | Rx outside -27 to -8 dBm, Tx outside +0.5 to +5 dBm, 5 min each (ITU-T G.984.2, table A.1, class B+; whether the Telekom line is B+ is not confirmed) |
| ModemRxPowerDropped, ModemBipErrors, ModemUnreachable | `modem_pon_rx_power_dbm`, `modem_pon_rx_bip_crc_total`, `modem_scrape_success` | Rx 3 dB below the 7-day average for 1 h; BIP/CRC rising for 15 min; modem not answering for 10 min (all three thresholds our own choice) |
| ModemHardwareFault | `modem_hardware_ok` | the modem reports a hardware fault for 5 min |
| GruffiFanNotTurning, GruffiTooHot | `node_hwmon_temp_celsius`, `node_hwmon_fan_rpm` | CPU above 65 °C and the fan at 0 RPM for 5 min; CPU above 90 °C for 10 min |
| GruffiWifiMissing | `up`, `node_network_info` | gruffi answers, but no AP interface is `up` for 5 min: the Wi-Fi module may be missing (nixlab#93). A deliberate `wifi down` fires this too |
| GruffiPciDevicesLow | `gruffi_pci_devices` | the kernel sees fewer than 4 PCI devices for 10 min (4 is the value with the Wi-Fi module working): the PCIe link may be down (nixlab#93, #204). A deliberate `wifi down` does not fire this |
| ZigbeeDevicesUnavailable | `homeassistant_sensor_state` | at least 3 Zigbee devices and at least 30 % of all are unavailable in HA for 10 min (`sensor.zigbee_gerate_nicht_erreichbar` against `sensor.zigbee_gerate_gesamt`, template sensors in HA; a device with the label "Kein Zigbee-Alarm" counts in neither): Zigbee2MQTT or its MQTT broker may be down (nixlab#253) |
| MatterReportsRejected, MatterDevicesUnavailable | `gruffi_fw4_rule_packets_total`, `homeassistant_sensor_state` | gruffi rejected at least one Matter report to HA within the last 30 min, for 5 min - a single report is enough, and the alert stays until the 30 min are over (counted rules `r_matter_reject_*`); a Matter device is unavailable in HA for 30 min |
| TibberPulseStale | `homeassistant_binary_sensor_state`, `homeassistant_last_updated_time_seconds` | critical (HA push): for 15 min without a break `ltibber_available` is 0, or `ltibber_updating` is 0, or the active power was not updated for 10 min; the annotation names which. The integration drops out for a few seconds now and then, which does not fire it (nixlab#1460) |
| TibberPulseBatteryLow, TibberPulseInvalidReadings | `homeassistant_sensor_battery_percent`, `homeassistant_sensor_state` | the estimated battery of the Pulse is below 20 % for 6 h; the node's or the bridge's invalid-reading counter rose by more than 10 in 1 h |
| GridVoltageOutOfBand, GridFrequencyOutOfBand | `homeassistant_sensor_voltage_v`, `homeassistant_sensor_frequency_hz` | the 10-minute mean of a phase is outside 207-253 V (EN 50160), or the 5-minute mean of the frequency outside 49.8-50.2 Hz (the meter reports 0.1 Hz steps), for 5 min |
| PrinterDisconnected | `bambuddy_printer_connected`, `bambuddy_printer_state` | a printer disconnected from Bambuddy for 10 min whose last state while connected (within 30 min) was running or pause; it resolves after about 30 min even if the printer stays away. Switching an idle printer off does not fire it |
| LinkSpeedDropped | `node_network_speed_bytes` | an Ethernet link negotiates less than within the last 7 days, for 30 min |
| LinkSlowerThanExpected | `node_network_speed_bytes`, `nixlab_inventory_link_expected_bytes` | an Ethernet link with a known cable (`peer` in `inventory.json`) negotiates less than the slower of its two ends can do, for 30 min |
| AddressNotInInventory, MacNotInInventory | `node_network_address_info`, `node_network_info` | an interface with an address or MAC in the inventory reports a different one, for 30 min |
| VersionCheckCriticalUpdate | journal: the "critical update" lines of the version check on zorlock (`hosts/zorlock/version-check.nix`) | a core service (`criticality: core` in `inventory.json`) has an upstream release no report has covered yet; held back until 07:00, stays up for 12 h; the assessment is in that night's `claude.md` (`just version-check-fetch`) |
| PinnedPackageNewerRelease | `nixlab_pinned_newer_release_age_seconds` (`modules/pinned-releases.nix`, every 6 h) | a pinned package has had a newer upstream release for 7 days: the packages of the single-service nixpkgs pins (netbird, mealie, opencloud, immich, karakeep, readeck, stalwart), the container pins (`container-*`) and the OpenTofu providers (`tofu-*`) |
| PinnedPackageAdvisory | `nixlab_pinned_security_advisory` (`modules/pinned-releases.nix`, writer `pinned-advisories`, once a day) | a published GitHub security advisory of a pinned package's project, or of an unpinned service (`modules/advisory-watch.nix`: grafana, traefik, VictoriaMetrics and VictoriaLogs, alertmanager, CrowdSec, AdGuard Home, paperless-ngx, grist, immich-public-proxy, chhoto-url; plus logchef from `hosts/grammi/logchef.nix`), lists the running version as affected, one alert per package and severity with the count; `match="unparsed"` is a range that was not understood and counts as affected; a range with no upper bound and no patched version (`>=8.1`) counts for every later version and is acknowledged with the reason; acknowledged advisories (`services.pinnedReleases.acknowledgedAdvisories`, each with `reason` and the date `checked`) are left out; an acknowledgement holds for 90 days from the check (or until its own `recheck` date), then the advisory counts as open again and alerts until it is checked anew and the date renewed (nixlab#1511). Panels *Security advisories: open* (red, open ones only) and *Security advisories: acknowledged* (grey, with reason, check date and expiry). Not covered: Codeberg/Forgejo projects (readeck, Garage), projects without GitHub advisories (nginx/OpenResty), services without a version number (openinvento, a locally built image), Home Assistant add-ons (Mosquitto), CVEs without a GHSA id; for unpinned services nixpkgs can be behind a fix, so the alert stays until an update brings it (nixlab#649) |
| PinnedAdvisoryCheckFailing | `nixlab_pinned_advisory_check_success` | the advisories of a package could not be checked in two daily runs in a row (the repository does not answer after three tries a minute apart, or the running version is not a version number): no advisory then means nothing for it; clears with the next run that works. Panels *Security advisories: open* and *Security advisories: check* |
| PinnedPackageBranchNewer | `nixlab_pinned_branch_newer_version_age_seconds` (`modules/pinned-releases.nix`, every 6 h) | the stable branch Pocket ID follows has had a newer version than the running one for 7 days |
| FlakeInputNewerTag | `nixlab_flake_input_newer_tag_age_seconds` (`modules/flake-input-tags.nix` on ursalia, every 6 h) | a flake input pinned by tag (own flakes, lanzaboote) has had a newer tag for 7 days |
| FlakeInputBehind | `nixlab_flake_input_behind_seconds` (`modules/flake-input-lag.nix` on ursalia, daily) | a flake input locked to a branch and bumped by hand is 14 days old while its branch has moved on |
| CrowdsecCacheFull | journal: the "crowdsec cache) is full" lines of the Lua bouncer (input `crowdsec-waf`) | a new decision evicted a valid one from `lua_shared_dict crowdsec_cache`, so bans may be missing; stays up for 6 h |
| MailOutboundTlsFailed, MailOutboundBounced | journal: Stalwart's "STARTTLS error", "Implicit TLS error", "DANE authentication failure" and "DSN permanent failure notification" events on sunni, without those of Stalwart's own outgoing DMARC and TLS reports (their `QUEUEID` is in a "Queued report for delivery" line of the last 14 days; third-party report addresses bounce and have invalid certificates all the time, nixlab#1505) | Stalwart on sunni had an outbound TLS failure within the last hour (outbound TLS is strict, no retry that accepts any certificate: the message stays deferred until it expires; `hosts/sunni/stalwart-outbound.nix`); sent a bounce within the last hour, both for mail other than reports. The queue size is an Enterprise-only metric, so these stand in for it (nixlab#853) |
| MailQueueStuck, MailQueueBacklog | `nixlab_stalwart_queue_oldest_message_timestamp_seconds`, `nixlab_stalwart_queue_messages` (`hosts/sunni/stalwart-metrics.nix`, every minute) | the oldest message in Stalwart's queue on sunni has waited over 4 h; more than 50 messages wait for 30 min (nixlab#853) |
| BackupMxQueued, BackupMxMailExpired, BackupMxDown | `postfix_showq_queue_depth`, `postfix_qmgr_messages_expired_total`, `postfix_up` (Postfix exporter) | The backup MX on aldrin (`modules/backup-mx.nix`) has held deferred mail for sunni for over 2 h (sunni down, or refusing the relay: `postqueue -p`); dropped a message that outlived the 14-day queue; its exporter cannot reach Postfix. Dashboard "Backup MX" (nixlab#853) |
| Watchdog | `vector(1)` | always, as heartbeat |

**GitHub rate limit:** The writers behind PinnedPackageNewerRelease, PinnedPackageBranchNewer, PinnedPackageAdvisory, FlakeInputNewerTag and FlakeInputBehind ask the GitHub API, which allows 60 unauthenticated requests an hour per address, shared with everything else on that address (`modules/github-api.nix`). They run on calendar slots of their own (pinned-releases 00/06/12/18 h, flake-input-tags 03/09/15/21 h, pinned-advisories 07:30 on every host with packages, one request per package and run, flake-input-lag 10:30, each up to 30 min later) and never on a switch: until 2026-11-29 every `switch-to-configuration` started all three at once, they ran into the limit and the failed units made the switch exit 4. A rate-limited run now counts as success and leaves the previous metrics file, so its age shows in *Textfile writer freshness* and TextfileWriterStale fires once the limit outlasts three intervals; `journalctl -u <writer>` names the reset time. `nixlab_github_api_ratelimit_remaining{writer}` (panel *GitHub API: requests left after the last run*) shows how tight the budget is. With `services.githubApi.tokenFile` the limit is 5000 an hour. ursalia has one (nixlab#697): `github_metrics_token` in `hosts/ursalia/github-metrics.yaml`, a fine-grained token for public repositories, read-only, without permissions, valid for at most 365 days. GitHub names its expiry in every answer, the writers export it as `nixlab_github_api_token_expiry_seconds{writer}`, and GitHubMetricsTokenExpiring fires 30 days ahead: create a new token, copy it, replace the file (no private key needed) with `pbpaste | jq -R '{github_metrics_token: .}' | sops encrypt --filename-override hosts/ursalia/github-metrics.yaml --input-type json --output-type yaml --output hosts/ursalia/github-metrics.yaml /dev/stdin`, commit, deploy ursalia and start `pinned-releases`.

**Thread/Matter:** On 2026-11-14 gruffi had been dropping every motion and door report of the Thread sensors for days, because HA sent from a DHCPv6 address the Matter rules did not know (nixlab#46); HA saw the devices as available all along. So two reject rules at the end of the forward rules of `iot` and `private` count what no Matter rule lets through: `nft-counters` (root) writes the counters of the rules with `(counted)` in their name to `/tmp/fw4-rules` every 30 s, the collector `fw4_rules` in the exporter's jail reads them. A device outage (mesh, border router) only HA sees: grammi fetches `/api/prometheus` over the mesh (`hosts/grammi/ha-metrics.nix`), HA's `prometheus:` filter (`packages/nixlab_metrics.yaml`) exports the template sensor `sensor.matter_gerate_nicht_erreichbar` for this, besides the heating and room climate values below. A device is excluded in HA with the label "Kein Matter-Alarm" (`kein_matter_alarm`), no deploy needed; since 2026-11-14 the two Wi-Fi Shellys (Flood, Presence) and the Esstisch bulb carry it. The label alone does not re-render the sensor: run `homeassistant.update_entity` on `sensor.matter_gerate_nicht_erreichbar` afterwards, or it waits for the next state change of any Matter entity. Its token is put from the clipboard into `hosts/grammi/ha-metrics.yaml` by `just ha-metrics-token`.

**Heating and room climate:** The same scrape carries the heating (nixlab#253): the six HmIP heating groups `climate.*_heizungssteuerung` (actual, setpoint, `hvac_action`, preset), the valve opening `sensor.*_heizkorperthermostat_level`, the `mold_indicator` helpers `sensor.*_schimmelrisiko`, the window handles `binary_sensor.*_fensterzustand`, outdoor temperature and humidity, and the mode helpers. Room climate comes only from HA sensor groups, one per area and quantity, named `sensor.<room>_<temperatur|luftfeuchtigkeit|co2|tvoc|pm25>`; since 2026-11-23 every area except `Office` has all five, empty ones wait for members. The filter takes them by glob, and `exclude_entities` drops single sensors whose ids happen to end the same way (Awair, Luftreiniger, printer): HA checks `include_entities`, then `exclude_entities`, then the globs, so an exclude glob would not beat an include glob. A new group is exported without a change; a new device with such an id is exported until it is added to `exclude_entities`. On purpose this includes the DWD station 10430 Bad Lippspringe (`dwd_weather`, `sensor.bad_lippspringe_temperatur`, `..._relative_luftfeuchtigkeit`, enabled 2026-11-23): the outdoor values next to the carport sensor, which was unavailable 45 % of the time between 2026-11-12 and 2026-11-23; the dashboard keeps the station out of the room panels. The groups `sensor.aussentemperatur` and `sensor.aussenluftfeuchtigkeit` are `first_available` with `ignore_non_numeric` (carport first, station second), so the `mold_indicator` helpers keep working while the carport sensor is away; `ignore_non_numeric` is required, without it one unavailable member makes the group unknown. The exporter skips `input_select` states, so template sensors `sensor.*_index` carry the option index of `input_select.heizung_abwesenheitsstufe` (0 zuhause … 3 verreist) and `input_select.arbeitsort_heute_*` (0 Homeoffice, 1 Büro); reordering the options shifts the index and the dashboard's value mappings. A filter change needs a HA restart (`prometheus` has no reload), and after a restart the groups stay unavailable for a few minutes until the HmIP and Awair integrations are up. Dashboard: "Heating & room climate" (`dashboards/heating.json`); "heating share" is the time share with `hvac_action=heating`, a valve demand, not energy - there is no gas or heat meter.

**Grid meter (Tibber Pulse):** The same scrape carries the grid meter (nixlab#1460): the Pulse+Bridge (Home Assistant integration `tibber_local`) with an explicit entity list in the `prometheus:` filter, no glob. Measurements are active power, the total import counter, voltage, current and phase angle per phase and the grid frequency; health is `binary_sensor.ltibber_available` (node) and `ltibber_updating` (receiving data from the meter), the age of the last data, battery, node temperature, uptime, WiFi RSSI and LQI and the two invalid-reading counters; the radio link to the bridge is `sensor.ltibber_pdr` and `sensor.ltibber_average_rssi`. Metric names are unit-based (`homeassistant_sensor_power_w`, `..._energy_kwh`, `..._voltage_v` and so on, one `entity` label each); the battery voltage shares `homeassistant_sensor_voltage_v` with the phases, so queries filter by entity. Dashboard: "Power meter" (`dashboards/power-meter.json`). The integration drops to unavailable for a few seconds now and then, so TibberPulseStale (critical) needs 15 minutes without a break; the dashboard's state timeline shows the blips when a scrape hits one. Daily bars are 24 h windows ending at 00:00 UTC, so they differ a little from the HA energy dashboard; the "per 30 days" bars are fixed windows, not calendar months.

**Electricity prices:** `input_number.arbeitspreis_strom` (EUR per kWh) and `input_number.grundpreis_strom_monat` (EUR per month) are the lab's single source of electricity prices. They are maintained in Home Assistant only; every Grafana dashboard that needs a price reads them from VictoriaMetrics (`homeassistant_input_number_state_eur_per_kwh`, `homeassistant_input_number_state_u0x20ac_per_monat`). There are no price literals in dashboards, rules or Nix, and a later per-device cost (for example the Shelly plugs) does the same. The cost panels sum, per 5-minute step, the kWh times the price of that moment, so a price change does not rewrite history; the monthly figures add the base fee, which counts as 0 until it is entered.

**Electricity per device:** The same scrape carries the energy (kWh) and power (W) sensors of all metering plugs (nixlab#1461): Shelly plugs and power strips (`*_energie`, `*_leistung`), Zigbee2MQTT plugs (`*_energy`, `*_power`) and the Z-Wave multi-socket, as `homeassistant_sensor_energy_kwh` and `homeassistant_sensor_power_w`. The `prometheus:` filter lists them as globs and excludes what is no plug or a duplicate (iPhone kcal sensors, the robot's copy of its plug, ha_washdata power). Dashboard "Device energy" (`dashboards/device-energy.json`) selects by metric name and groups by `friendly_name`, so a new plug that matches a glob appears by itself. Euro is the energy price only: per hour, `increase(kWh[1h])` times the price of that hour from the HA helper `input_number.arbeitspreis_strom`, pinned by entity so a second EUR/kWh helper (a feed-in tariff, say) changes nothing; a later price change does not rewrite past days. The base fee is not spread over devices; it stays on the power meter dashboard (#1460). "Not metered" is the Tibber Pulse import minus the sum of all plugs. The tables "Today", "This month" and "Last 30 days" query the raw series. `increase()` counts a series that starts inside its window from 0, so every hourly `increase()` (rules and tables) is limited to series that already existed an hour earlier (`and <series> offset 1h`); otherwise a new plug, or one back after a long gap, would book its whole lifetime counter into one hour. That first hour of a new plug is left out. The day and month bars read the vmalert recording rules of the group `nixlab-device-energy` (`hosts/grammi/alerting/device-energy-records.nix`), evaluated at every full hour for the hour that ends then: `nixlab:device_energy_kwh:1h` and `nixlab:device_energy_cost_eur:1h` per `friendly_name`, and `nixlab:unmetered_energy_kwh:1h` and `nixlab:unmetered_energy_cost_eur:1h` for "Not metered". Grafana reads them with a 1h step and groups them with the transformations "Format time" (`YYYY-MM-DD` or `YYYY-MM`, dashboard time zone) and "Group by" (sum), so bars are local days and calendar months. Their history starts at the deploy. Older hours can be backfilled on grammi from the raw plug series (exported since 2026-12-14) with the vmalert binary of `vmalert-metrics` (`systemctl cat vmalert-metrics` shows its path): `vmalert -rule=/etc/vmalert/device-energy-rules.json -datasource.url=http://127.0.0.1:8428 -remoteWrite.url=http://127.0.0.1:8428 -replay.timeFrom=2026-12-14T00:00:00Z -replay.timeTo=<deploy time, RFC 3339>`. That file holds this group only, so a replay writes no alert series; run it once, as a second run writes the same hours again.

**Link speed:** LinkSpeedDropped compares a link with its own past, not with `speed` in `inventory.json`: that is what one end can do, a link gets the slower of both ends (tummi's 2.5G port behind the Beryl's 1G). After a deliberate move to a slower port, silence it; it resolves once the faster week has passed. Wi-Fi and unplugged ports report no speed. Only ports with a `speed` in the inventory count: veths, taps and bridges report made-up speeds, and a bridge follows its ports. Negotiated and inventory capability side by side: table "Links: negotiated vs. capability" in the Hosts Overview, fed by `nixlab_inventory_link_speed_bytes` (vmalert group `nixlab-inventory`, one constant series per interface with a `speed`). LinkSlowerThanExpected compares with the cable instead: `peer` in `inventory.json` names the interface at the other end, and the inventory derives `expectedSpeed`, the slower `speed` of both ends; `nixlab_inventory_link_expected_bytes` carries it, and the table shows it as "Expected". It catches a link that was slow from the first day, which LinkSpeedDropped cannot see. An interface without a known cable, or with an end without a `speed`, has no expected value and stays quiet.

**Addresses:** node_exporter reports the IPs per interface (`--collector.netdev.address-info`) and, on Linux, the MAC. On zorlock `mac-metrics` writes the MAC to a text file under the same name `node_network_info`, because the netclass collector is missing there. The alerts compare only what a host reports, and only interfaces with an address or MAC in the inventory: an unplugged port with a reservation stays quiet, as do DHCP interfaces and podman bridges. The reference values are `nixlab_inventory_address` and `nixlab_inventory_mac` (vmalert group `nixlab-inventory`). The fix is either the network or `inventory.json`. MacNotInInventory adds to its message when the MAC is locally administered and the interface has no `macLocal`, which most likely means a private address. The bit alone does not say that: provider VMs like zummi have it for good.

**Why the journal:** the next switch clears a unit's failed state. `systemctl --failed` and any single query show nothing afterwards. The crash loops of paperless-secret-key (October 2026, ~33 000 failed starts) and grist-core (~22 000 a day) never showed up as "failed", but every start left systemd's message in the journal.

**Flapping (#170):** HostGone, TargetDown and the Remote alerts need a `for` of 10 to 30 min and never see short drops that repeat. TargetFlapping and RemoteUplinkFlapping count changes in a window instead and stay up for 15 min after the last one. The idea and the reference values (3 changes in 15 min, 15 min calm) come from Node64 by Dennis Schröder (Apache-2.0, [scheduler.go at 68b0c62](https://github.com/ipv64net/node64/blob/68b0c62fe986b490168e5ea9bc990d71f72022cc/internal/scheduler/scheduler.go)); no code is adopted. The thresholds are calibrated on our own history up to 2026-11-15: uplink1 of the remote site gets 2–3 new sessions within two minutes every night around 03:03 (#145), so 3 in 15 min would fire every night; 4 in 30 min never did. RemoteUplinkFlapping counts session starts, not `connected`: a reconnect faster than the 30 s timer leaves `connected` at 1. TargetFlapping wants three drops in an hour; in two weeks that would have fired twice, both during work on the network. What happens in which failure: [Failure modes](#failure-modes).

**Quiet:** between 04:00 and 06:00 (nightly upgrade and reboot window) everything but the Watchdog is muted. Whatever still fires at 06:00 is sent then. Hence a 3 h window for failures between 04:00 and 06:00, 30 min otherwise, so that a fixed unit clears its notification soon. Grouped by alert and host, repeated every 12 h. HostGone suppresses the other alerts of the same host.

**Muting a host (nixlab#942):** a device that is down on purpose is put into maintenance with `just maintenance <host> on` – an Alertmanager silence with an end date, see [Maintenance mode](#devices). Its issues close, and a muted host pushes nothing, critical alerts included. Never muted by the recipe: the rules in `alerting/security.nix`, the Watchdog and `AlertIssuesFailing`.

**Dead man's switch:** the Watchdog reaches HA every 5 min and restarts the timer `timer.nixlab_alerting_heartbeat` (20 min) there. If it runs out, the HA automation "nixlab Alerting stumm" reports that grammi, vmalert, Alertmanager or the path to HA is down. Without internet at home nothing arrives. Alertmanager keeps retrying, and an alert that still fires then arrives afterwards.

**Dead man's switch outside the lab (#169):** since HA itself is at home, three heartbeats also go to healthchecks.io, which reports on its own channels (email and push, not through HA) as soon as one stops: the Watchdog through a second Alertmanager route; a ping from grammi every 5 min while all probes of Pocket ID succeed (it asks the blackbox exporter directly, not VictoriaMetrics); and HA's own automation. `just healthchecks-ping-url watchdog|probe` sets the ping URLs (sops, `hosts/grammi/healthchecks-*.yaml`); without those files the heartbeats stay off. The checks' grace time covers the 04:00-06:00 reboot window, so an outage there is reported only after it.

**Issues (nixlab#920):** the receiver `alertmanager-github-issues` on grammi (`modules/alertmanager-github-issues.nix`, `127.0.0.1:9098` only) keeps one issue per group, titled `[alert] <alert> on <host>`, labels `alert` and `host:<host>` where that label exists. When the group fires it opens the issue, when its alerts change it comments, when it resolves it comments and closes the issue, and when it fires again it reopens the same issue. The 12-hour repeat writes nothing. Alertmanager never sends a resolved notification that falls into a muted time interval (the upgrade window 04:00–06:00) afterwards, so every 10 min the receiver reconciles with Alertmanager's active alerts (muted ones count as active) and closes the issue of a group missing twice in a row, commenting "Resolved (no longer active in Alertmanager …)". Twice, because Alertmanager is empty for a moment after a restart. `POST http://127.0.0.1:9098/reconcile` on grammi runs a pass at once. The board "nixlab alerts" shows the issues with `label:alert`; in the backlog `-label:alert` hides them. A rule without `severity` counts as `warning` and only becomes an issue. `critical`, and so also a push, are: `HostGone`, `PublicServiceDown`, `DiskFull`, SMART health and critical NVMe warnings, `BtrfsDeviceErrors`, `ResticCheckFailed`, `BackupMxDown`, `MailQueueStuck`, `RemoteSiteUnreachable`, `ModemUnreachable`, gruffi's temperature, fan and power watchdog, `WafAppsecDown`, `VersionCheckCriticalUpdate` and `AlertIssuesFailing`. The Watchdog and the test alert `Test` go to HA only. If the latest notification to GitHub has failed for 15 min (token expired, GitHub gone) or the receiver does not answer, `AlertIssuesFailing` tells HA; Alertmanager keeps retrying. The token is a fine-grained token for `admin/nixlab` only with "Issues: Read and write": copy it, `just alert-issues-token`, commit the file, deploy grammi. Without `hosts/grammi/alert-issues.yaml` everything goes to HA as before. Alertmanager's own `/metrics` (`127.0.0.1:9093`, job `grammi-alertmanager`, nixlab#1210) is scraped too: `alertmanager_notifications_total` and `alertmanager_notifications_failed_total` per `integration` (there is no receiver label, the HA, healthchecks.io and issue webhooks all count as `webhook`). `AlertmanagerNotificationsFailing` (warning, so it becomes an issue even when HA is the failing end) fires when more than 2 attempts failed in 30 min for 15 min; the Watchdog alone makes 6 attempts per 30 min per target. Dashboard: "Homelab / Alert issues", panel "Alertmanager notifications per hour".

**In HA:** automation "nixlab Alertmanager" (webhook, one run per group; tag `nixlab-<alert>-<host>`, so that the resolve removes the push and the web UI notification again), "nixlab Alerting stumm" and the timer. The push goes through the legacy service `notify.mobile_app_…`, because `notify.send_message` takes no `data.tag`. The webhook ID is the only secret: `just alerting-webhook-key` puts a new one on the clipboard (for the automation's trigger) and the URL into `hosts/grammi/alerting.yaml`. Deploy grammi afterwards. "gruffi: Shelly-Leiste nicht erreichbar" sends a push when the strip's switch is `unavailable` for 5 min, and an all-clear; it does not need grammi, but it does need the internet through gruffi (nixlab#191).

**Bark, the second push channel:** <a id="bark"></a>[Bark](https://github.com/Finb/Bark) is an iOS app that keeps received pushes in a list, where the HA push disappears once it is tapped. grammi runs its server, [bark-server](https://github.com/Finb/bark-server) (`modules/bark-server.nix`, `hosts/grammi/bark.nix`), mesh only at `bark.homelab.example`, and the receiver `alertmanager-bark` (`modules/alertmanager-bark.nix`, `127.0.0.1:9099` only). Alertmanager sends Bark the same groups as HA, with the same mutes, except the Watchdog: the routes are generated for both receivers in `hosts/grammi/alerting.nix` (`toPhone`). One notification per group: title `nixlab: <alert> · <host>`, the first five summaries, level `timeSensitive`. The resolve replaces it (same id) with `Behoben: <alert> · <host>` at level `passive`; nothing is deleted. A failed push is answered with 502, so Alertmanager retries, and `AlertmanagerNotificationsFailing` becomes an issue if it keeps failing. HA stays the primary channel: it can clear a push remotely and runs the dead man's switch.

Set up the phone: with NetBird connected, add the server `https://bark.homelab.example` in the app, copy the test URL it shows and run `just bark-device-key`; then `git add` the new file, run `just topology`, commit and deploy grammi. Until `hosts/grammi/bark.yaml` exists the receiver is off; bark-server runs without it. NetBird is needed to register only, pushes come through Apple. The device key is all it takes to push to the phone, so it is in sops, in no access log (Traefik logs nothing for this name, and the package is patched to leave URL and body out of its own) and never in the receiver's messages. The server's data (`/var/lib/bark-server`, registrations only) is not backed up: after a loss, add the server again and store the new key.

**End-to-end encryption of the Bark pushes:** with `bark_encryption_key` in `hosts/grammi/bark.yaml`, `alertmanager-bark` encrypts `title` and `body` (AES-256-CBC in the process with Python `cryptography`, so the key is in no argument list; a new 16-character IV per push, sent as `iv`) and sends them as `ciphertext`; `id`, `group` and `level` stay readable because the replace by `id` and the level need them. Bark-server and Apple then cannot read the title or the summaries. Alert name and host stay readable in the `id` (for example `nixlab-DiskFull-tummi`). Before encrypting, the text is cut to at most 2600 bytes of JSON so the push stays under APNs' limit of 4096 bytes. Set it up: `just bark-encryption-key` writes the key into sops and onto the clipboard; paste it into the server's settings in the app (AES256, CBC, pkcs7), commit the file, deploy grammi. Without the key the pushes stay plain text.

**Testing:** `just alert-test` sends a synthetic alert `Test` through Alertmanager's API on grammi (grammi has no `amtool`). It goes to the phone only (HA and Bark), never becomes an issue and goes away by itself after 5 min. `just alert-test TestIssue` tests the way to the issues: an issue `[alert] TestIssue on test` after about 1 min, closed once the alert ends after 5 min. End to end: `systemd-run --unit=alerting-selftest false` on a host, UnitFailed arrives within about 5 min; the resolve follows once the failure drops out of the 30 min window.

#### remote-collector: its own alerting

remote-collector's metrics stay on the box, so grammi's vmalert never sees its disk (#804). The box runs its own **vmalert** against its local VictoriaMetrics with grammi's disk rules, the same file (`hosts/grammi/alerting/disk-health.nix`): DiskFull, BtrfsDeviceErrors and the Smart* rules above. Its own **Alertmanager** sends every alert straight to an **ntfy.sh** topic, over the internet rather than the mesh (the box still reaches nothing in it); ntfy's built-in `alertmanager` template makes a readable message of it, and a resolved alert is reported too. Subscribe to the topic in the ntfy app. No HA, no Bark, no mute windows, no silences UI. Code: `hosts/remote-collector/alerting.nix`.

- **Dead man's switch:** the box's Watchdog pings a healthchecks.io check of its own every 5 min. When the pings stop (box down, its alerting stopped, the site offline), healthchecks.io reports on its own channels.
- **Dashboard:** the Disk Health dashboard on the box's Grafana (port 3000), with grammi's panels plus a row "Alert delivery": firing alerts, notifications sent and failed per day, rule evaluation errors.
- **Setup:** create the check at healthchecks.io, copy its ping URL, `just healthchecks-ping-url watchdog remote-collector`; then `just ntfy-alerting remote-collector`, which takes the topic URL and an access token of the ntfy.sh account from the clipboard. Commit both files, `just deploy-push remote-collector`. Until both files exist, the alerting stays off.
- **Testing:** `just test-vm remote-collector` feeds a bad and a healthy disk into the VM's VictoriaMetrics and checks that only the bad one fires, that the alert reaches an ntfy stand-in with its token and that the Watchdog reaches a healthchecks stand-in.

### IoT SIM usage

`hosts/grammi/iot-sim.nix` reads data and SMS usage, state, session, last use and contract end of the IoT SIMs (iot-sim.tech) once an hour from the provider's GraphQL API and writes them as `nixlab_iot_sim_*`. The dashboard is "Homelab / IoT SIMs", the alerts `IotSimDataMostlyUsed` (over 80 %), `IotSimNotActive` and `IotSimLowUsage` (under 8 MB in 30 days, the provider may suspend such a SIM after six months) are in `hosts/grammi/alerting/iot-sim.nix`.

The API has no keys and no read-only role, so the collector logs in as a portal user of its own (role Company User) and sends one query only. To set it up: add the user in the portal under Users, set its password through the invitation, save it in 1Password as a Login "iot-sim collector" in Private, run `just iot-sim-credentials`, commit `hosts/grammi/iot-sim.yaml` and deploy grammi. Until that file exists nothing runs.

### When a backup counts as successful

Not when the unit reports `success`: the nightly switch resets failed units, and restic also exits 0 with a missing path. For the restic jobs on ursalia, tummi, grammi, zummi, aldrin and zorlock only what [`modules/restic-verified.nix`](https://github.com/tioan/nixos-restic-verified/blob/main/modules/restic-verified.nix) confirms counts:

- **Before:** every path holds data, and the inputs (dumps, the Paperless export) succeeded within 26 h. If not, the backup is stored anyway, but its snapshot gets the tag `unverified`.
- **After:** the snapshot is read back from the repository: it exists, it is from this run, its size is plausible, the required paths are in it, `restic check` passes (Sundays with 5% of the data, 1% for the `data` jobs). If one of these fails, this run's snapshot is tagged `unverified` afterwards, in jobs that prune (not on BorgBase, which is append-only). Until the tag is confirmed, no forget runs.
- **Only then** does `nixlab_backup_verified_timestamp_seconds` move and `forget --prune` run. Otherwise `nixlab_backup_last_run_failed` stays at 1, across switches too, until a run is verified.
- **Forget:** the job's keep policy applies per host, across changes of the path list, and to snapshots without a tag only, so `unverified` ones never take a verified snapshot's daily or weekly slot. Instead, the first verified run after they are older than `keepUnverifiedDays` (default 14 days) forgets them; while runs keep failing, nothing is forgotten.
- **Duration:** every run, failed ones too, writes `nixlab_backup_last_run_duration_seconds{backup,phase}` for the phases it reached: `backup`, `verify` (read-back and `restic check`), `forget` (forget and prune); a run stopped mid-phase lists that phase up to the stop, prepare steps are not included (v0.2.0, #536). The Hosts Overview shows 30 days of it, `BackupRunSlow` the outliers of the backup phase.

The restic modules live in the public flake [nixos-restic-verified](https://github.com/tioan/nixos-restic-verified), pinned by tag in `flake.nix` and bumped with `just bump restic-verified <tag>`; a newer tag shows in the version check's flake inputs and, after a week, as `FlakeInputNewerTag` ([`modules/flake-input-tags.nix`](modules/flake-input-tags.nix) on ursalia). The jobs to Garage are declared with [`modules/restic-s3.nix`](https://github.com/tioan/nixos-restic-verified/blob/main/modules/restic-s3.nix) (`services.resticS3.jobs.<name>`: bucket, paths, snapshots, time, keep policy; the restic exporter for one job per host), with the lab's values - Garage endpoint, region, per-host secret names, textfile directory - from [`modules/restic-lab.nix`](modules/restic-lab.nix); BorgBase on ursalia is a plain restic job. On the Mac (zorlock) [`modules/darwin/restic-s3.nix`](https://github.com/tioan/nixos-restic-verified/blob/main/modules/darwin/restic-s3.nix) runs the same `restic-verified.sh` from a launchd job, with the same metrics and the same defaults (`modules/restic-policy.nix`); there is no retry and no exporter, a failed night shows up as `BackupRunFailed`/`BackupNotVerified` and the next night runs again (`checks.<system>.restic-verified-darwin`). Unverified jobs start again at 05:15 and 07:15. When restoring, use the ID from `nixlab_backup_verified_snapshot_info` rather than `latest`, because the newest snapshot may be `unverified`. `just test-vm restic-verified` exercises this with forced failures. The exporter reads the repository with a key of its own that may only read the bucket (`exporter.ownKey`, keys in `terraform/garage/restic-exporter.tf` for every host with `exporter.ownKey`, read from `lib/host-roles.json` (`resticExporterBucket`, `just host-roles`), into sops with `just restic-exporter-secrets`): its restic calls all run with `--no-lock`, `restic check` included, so a taken-over exporter can read the backups but not delete them. `just test-vm restic-exporter-readonly` shows both against a real Garage.

The `data` jobs on tummi and ursalia ([`modules/restic-data.nix`](modules/restic-data.nix)) back up the whole `/data` disk and have no restic exporter, so the Hosts Overview shows them only in the panel of verified backup ages. Their size check is minimal: on a box for sorting files, a large deletion is normal. A first run takes days over the home line; until it ends, `BackupNotVerified` and `BackupBucketNoNewObject` fire for that job.

Next: [Failure modes](#failure-modes).

## Failure modes

What actually happens when a part of the lab fails: who notices and how fast, the way the alert takes, what stops working, and how it comes back. Rows describe the configuration as it is, not as it should be. Where nothing has been rehearsed, the row says "not tested". The idea of such a matrix comes from Node64 by Dennis Schröder (Apache-2.0, [AUSFALLVERHALTEN.md at 68b0c62](https://github.com/ipv64net/node64/blob/68b0c62fe986b490168e5ea9bc990d71f72022cc/docs/AUSFALLVERHALTEN.md)); only the idea is adopted (#170).

### How alerts travel

vmalert and Alertmanager on **grammi** → every alert group becomes a **GitHub issue** in admin/nixlab (label `alert`, #920). Only `severity=critical` (`hosts/grammi/alerting.nix`) also goes by webhook over the **NetBird mesh** → **Home Assistant** at home → push to the iPhone; the Bark app gets the same as HA. Every other alert is an issue only. In the matrix, "issue" means that, and "HA push" means a critical alert. Times add up: a rule's `for`, then Alertmanager's `group_wait` of 1 min. Between 04:00 and 06:00 everything but the Watchdog is muted and arrives at 06:00 if it still fires. HostGone suppresses the other alerts of the same host. Details: [Monitoring](#alerting).


Two independent ways notice when that chain itself breaks:

- **HA's timer** (`timer.nixlab_alerting_heartbeat`, 20 min), restarted by the Watchdog every 5 min. Covers grammi, vmalert, Alertmanager and the mesh path to HA.
- **healthchecks.io** (#169), outside the lab, with its own email and push: the Watchdog, grammi's ping while Pocket ID's probes pass, and HA's own ping. Covers what the timer cannot: HA itself, and the home connection.

remote-collector is not part of this chain: it runs its own vmalert and Alertmanager and notifies through ntfy.sh ([Monitoring](#remote-collector-its-own-alerting)).
- **AlertIssuesFailing** (critical, so it reaches HA) when the issue receiver or its GitHub token stops working; see the rows for GitHub and the token below.

### Matrix

| Case | Who notices, how fast | Alert path | Effect | Recovery | Last tested |
| --- | --- | --- | --- | --- | --- |
| **grammi down** | HA timer after ≤ 20 min ("nixlab Alerting stumm"); healthchecks.io (Watchdog and probe ping stop, after its grace time) | HA push; healthchecks.io email/push | No alerting, no Grafana/metrics/logs view; NetBird management, Traefik, the NetBird proxy (mesh services on the internet) and the group sync are down. Existing tunnels keep working, new peers and logins fail. Metrics and logs queue on the hosts (vmagent disk queue, Vector backpressure) | Restore from restic onto a new machine, `docs/site/*/how-to/restore-test.md`. Hardware watchdog resets a hung kernel or PID 1 (30 s, VM) | Restore 2026-11-02, RTO 38 s once a machine exists. Outage of the alert path itself: not tested |
| **Home Assistant down** | healthchecks.io (HA's ping stops) | healthchecks.io only – the push path is HA itself | No push for any alert; Alertmanager keeps retrying and delivers what still fires once HA is back. Home automation stops | HA OS backups (daily, Nabu Casa) | not tested |
| **Home internet or gruffi down** | healthchecks.io (HA's ping stops); grammi raises HostGone for the home hosts, but cannot deliver it | healthchecks.io only | Everything at home is unreachable from outside: ursalia, tummi, zorlock, HA. The push path is gone, alerts arrive afterwards. Public services on aldrin and zummi stay up | On site: power-cycle gruffi; the strip's button if it has no Wi-Fi. The power watchdog on ursalia is a **dry run** and does not switch (nixlab#177). First boot after power loss: PPPoE needs 1–2 × 35 s | not tested; gruffi Wi-Fi recovered by a power cut on 2026-11-06 (incident) |
| **gruffi up, Wi-Fi module missing** | GruffiWifiMissing after 5 min; HA push when the strip is out of reach for 5 min | grammi → HA, and HA alone | No Wi-Fi at home; the strip is unreachable, so no remote cold boot | On site: save `dmesg`, 30 s without power, or plug in ap-og (nixlab#93) | incident 2026-11-02 to -06 |
| **NetBird mesh broken** (management or path grammi → HA) | HA timer after ≤ 20 min; healthchecks.io only if grammi's ping also fails | HA push (from HA's own timer) | Alerts do not reach HA. No dedicated alert for the management server; TargetDown/HostGone see it only indirectly | provider console with the root password (`just root-password-show <host>`) | rehearsed 2026-12-20 on zummi |
| **zummi down** | healthchecks.io (grammi's ping stops with Pocket ID); HostGone after 10 min | healthchecks.io; HA push | Pocket ID down: no new login anywhere (services, NetBird). Probes of aldrin stop (PublicProbeMissing) | Restore, RTO 48 s once a machine exists; softdog resets a hung kernel | Restore 2026-11-02; softdog reset 2026-11-03 (login down ~9 min) |
| **aldrin down** | PublicServiceDown from zummi after 5 min; HostGone after 10 min | HA push | Garage S3 (restic target of every host, nix cache), OpenCloud, shortener, gw-remote and the remote site, an exit node. Backups fail to upload until it is back. The nightly upgrades notice it before the rebuild and run without the lab cache: they build what only it holds, without waiting for lookups (nixlab#460) | Provider console; aldrin has no provider backup, btrbk is local (nixlab#22) | not tested |
| **aldrin's `/data` not mounted** | OptionalMountMissing after 15 min; PublicServiceDown for S3 and OpenCloud from zummi after 5 min | HA push | Garage S3 (restic target of every host, nix cache), OpenCloud and the btrbk snapshots stop: their units require the mount and do not start without it, and the tmpfiles rules for `/data` wait for it too, so nothing is written into the empty mountpoint on the root filesystem. Everything else comes up: sshd, the mesh, nginx/WAF, CrowdSec, metrics, shortener, gw-remote, the exit node. The boot does not wait for the mount, which may take up to 10 min (`modules/optional-mounts.nix`, nixlab#1327) | `systemctl status /data` and the kernel log over the mesh; `systemctl start /data` starts the services with it. If the disk is gone: the provider | VM test `just test-vm optional-mounts` (2026-12-13); on 2026-12-13 a slow `/data` after the nightly reboot left aldrin in emergency mode, before this module (incident) |
| **sunni down** | HostGone after 10 min | HA push | Mail for homelab.example, personal.example and family.example: Stalwart stops receiving and serving. The backup MX (Postfix on aldrin) queues incoming mail for senders that retry. Everything else is unaffected | Provider console; restore from restic onto a new machine (see [recovery order](#recovery-order)) | not tested |
| **GitHub or the issue token fails** | AlertIssuesFailing after 15 min (when the receiver cannot create issues) | HA push (critical); healthchecks.io only if grammi stops too | New alerts no longer become issues, so every warning is invisible; critical alerts still reach HA. If HA is also down, nothing arrives | `journalctl -u alertmanager-github-issues` on grammi; a new token with `just alert-issues-token` | not tested |
| **healthchecks.io itself fails** | nobody; the lab's own paths keep working | – | Loss of the outside view: HA and home-connection failures are no longer reported from outside | Check the account at healthchecks.io; the Watchdog and HA timer still cover grammi | not tested |
| **ursalia down** | HostGone after 10 min (for gruffi's metrics too, scraped from ursalia) | HA push | paperless, Immich, HealthLog, docs, AdGuard (the LAN resolves through gruffi without filtering, mesh clients fall back to their own DNS), the nightly prebuild and flake.lock update, the gruffi power watchdog | Hardware watchdog (60 s) for a hung kernel; otherwise on site | AdGuard fallback 2026-11-01; watchdog resets 2026-11-02/03 (incident, not a test) |
| **tummi down** | HostGone after 10 min | HA push | Samba share "Daten" and its restic job | On site | not tested |
| **One Remote uplink down** | RemoteUplinkDown after 30 min | issue | Traffic moves to the other uplink after ~20 s (`keepalive 2 10`); no failover left | Usually by itself. Known pattern (#145): until 2026-11-26 uplink1 dropped every night 22:55–03:05; since then twice a day for a few minutes, about 22:53–23:05 and 05:02–05:05, both uplinks together for about 2 minutes, below the alerts' `for` | failover 2026-11-02 |
| **Both Remote uplinks down** | RemoteSiteUnreachable after 10 min | HA push | The remote site is unreachable | At the site (ER7206) | isolation test 2026-11-02; total outage not tested |
| **Remote uplink flapping** | RemoteUplinkFlapping at 4 new sessions in 30 min, stays 15 min after | issue | Repeated short drops of a few seconds each | Look at the provider line or the ER7206 | backtest against 2026-11-02 to -15: never fired |
| **Exporter down / flapping** | TargetDown after 15 min; TargetFlapping at 3 drops in an hour | issue | Missing metrics for that exporter; the service itself may be fine | Restart the exporter or the scrape | backtest: TargetFlapping would have fired twice in two weeks, both during network work |
| **Host stops sending** | HostGone after 10 min | HA push | All metrics of the host; other alerts of the host are suppressed | Depends on the host, see its row | not tested |
| **Kernel or PID 1 hangs** | nobody: the hardware watchdog resets the host (60 s NUCs, 30 s VMs, softdog on zummi) | – then HostGone if it does not come back | Short outage, reboot | Automatic; HardwareWatchdogInactive if systemd does not hold the device | zummi 2026-11-03; `kill -SEGV 1` procedure not run |
| **Unit fails** | UnitFailed within ~5 min (journal), also between switches | issue | That service | Fix and deploy; the alert clears once the failure leaves the 30-min window | selftest procedure exists, date not recorded |
| **Nightly upgrade fails** | NixosUpgradeStale after 26 h (not under a deploy hold) | issue | Host stays on the old generation; a broken boot takes the host down at 04:00 | Provider console or on site; rollback to the previous generation | not tested |
| **Backup fails** | BackupRunFailed after 5 min, BackupNotVerified after 26 h, BackupBucketNoNewObject (aldrin's view) | issue (after 06:00 if at night) | No new verified snapshot | restic-verified retries at 05:15 and 07:15 | `just test-vm restic-verified`, date not recorded |
| **Disk full** | DiskFull above 85 % for 15 min | HA push | Depends on the mount | Free space | not tested |
| **Certificate not renewed** | CertExpiring below 21 days (file), ServedCertExpiring below 14 days (served) | issue | Nothing yet – renewal starts at 30 days | Check ACME/deSEC; reload the listener | not tested |
| **Matter reports dropped** | MatterReportsRejected 5 min after a single rejected report (it stays 30 min); MatterDevicesUnavailable after 30 min | issue | Motion and door reports do not reach HA | Fix the address in gruffi's Matter rules (nixlab#46) | incident 2026-11-14 |

### Gaps

- Home Assistant and the home connection are covered only by healthchecks.io. Its grace time is set there, not in this repository.
- None of the alert path rows (grammi, HA, mesh, internet) has been rehearsed end to end.
- The gruffi power watchdog does not switch yet; going live needs a week of dry run and a rehearsal (nixlab#177).
- NetBird management has `NetbirdManagementDown`, but it only sees the process (the metrics scrape), not a hung API. No alert tracks OpenWrt release age for gruffi, the APs and the switches: the devices report their release (`node_os_info`), but nothing in the lab knows the newest upstream release, so a metric needs a writer first (nixlab#1748).

Next: [just recipes](#just-recipes).

## Recovery order

The order in which to rebuild the lab after a total loss, what each step needs, and what is lost if the backup target is gone too. It joins facts that live on other pages; it adds no procedure of its own. Nothing here has been rehearsed as a whole. The single-host restore is tested ([Test a restore](#test-a-restore)); renting a machine, installing NixOS and pointing DNS are not.

### Prerequisites

Without these four, nothing below starts.

| Prerequisite | What it is for | Where it is kept |
| --- | --- | --- |
| Recovery key `admin-pq` | Decrypts every host's secrets (each host file is encrypted for the host key and this key) and `terraform/secrets.yaml`, so also the OpenTofu state passphrase | 1Password and an offline paper copy ([Secrets](#secrets-sops-nix-age)) |
| GitHub | The repository (configuration, `inventory.json`, committed encrypted OpenTofu state) and the alert issues | github.com/admin/nixlab; a clone on the workstation is enough to start |
| deSEC | Public DNS, certificate validation (DNS-01) | Credentials in `dns/creds.sops.json`, encrypted for `admin-pq` |
| Garage S3 on aldrin | The restic target of every host | Itself brought up first (step 3), see [aldrin lost](#aldrin-lost-so-the-restic-source-is-gone) |

### Order

1. **Workstation.** Clone the repository, set up the sops key from `admin-pq` ([Recipes](#just-recipes)). OpenTofu state comes with the checkout ([OpenTofu](#nixos--opentofu)).
2. **DNS.** deSEC records from `dns/dnsconfig.js` with `just/dns.just`. Later steps need names that resolve.
3. **aldrin.** Install and bring up Garage S3 first: it is the restic target, so no other host can restore before it answers. Its own data (S3 buckets, OpenCloud) has no restic copy, see [aldrin lost](#aldrin-lost-so-the-restic-source-is-gone). Then OpenCloud, shortener, gw-remote and the docs site.
4. **zummi** (Pocket ID), restored from restic. Grist on grammi needs it to start, and every login depends on it.
5. **grammi**, restored from restic. NetBird management, Traefik, monitoring and alerting. Until it is back, new mesh peers cannot join.
6. **sunni.** Mail (Stalwart), restored from restic. The backup MX on aldrin has queued mail meanwhile; senders retry for a limited time.
7. **ursalia, tummi, zorlock, cuckoosegg, remote-collector.** At home and on site. ursalia, tummi and zorlock are restored from restic. cuckoosegg and remote-collector have no restic job: they are rebuilt from the configuration, and remote-collector's local metrics and logs are lost with the machine.
8. **gruffi and the other appliances.** OpenWrt and vendor devices are not in restic; their configuration lives in this repository.

For each NixOS host: install, restore `/var/lib/nixos` **before the first activation** (uid maps, see [restore test finding 4](#what-the-test-found)), restore the newest snapshot, check that the host key and the age key `/var/lib/sops-nix/key.txt` match `inventory.json` and `.sops.yaml`, then activate.

> **Order of steps 4 and 5**
>
> grammi's own start needs no login, but grist-core on grammi needs Pocket ID. The restore test found this on 2026-11-02 ([findings](#what-the-test-found)). Restore zummi first.

### aldrin lost, so the restic source is gone

Every host's restic repository lives in Garage on aldrin. If aldrin and its `/data` are lost, the backups of grammi, zummi, sunni, ursalia, tummi and zorlock in Garage are gone with it, except the Paperless export that ursalia also writes to BorgBase (see below). aldrin has no provider backup; btrbk snapshots are local on the same disk ([Failure modes](#failure-modes), nixlab#22).

What survives without Garage: the configuration (GitHub), the secrets (encrypted in the repository, readable with `admin-pq`), the DNS (repository), the nightly Paperless export that ursalia writes to BorgBase (restic job `borgbase`, append-only; restore steps in the header of `hosts/ursalia/backup.nix`), and whatever each host still holds on its own disk.

What does not: the history of every restic repository. A host that is still running keeps its data, and its next backup can start a new repository once a new Garage exists. A host lost at the same time as aldrin loses its data.

Decided on 2026-12-21: a second copy of the repositories outside aldrin will exist. It is tracked in [nixlab#1745](https://github.com/admin/nixlab/issues/1745) (second backup copy at another provider) and is not in place yet.

### Rehearsal

The page is meant to be walked through once a year, ideally with one host rebuilt on a spare machine. The date of the first rehearsal goes into nixlab#1742. Findings go back into this page.

Next: [just recipes](#just-recipes).

## just recipes

| Recipe | Purpose |
| --- | --- |
| `just try <host>` | Deploy the current topic branch to a host and hold it there until the branch is merged ([Test a branch before merging](#test-a-branch-on-a-host-before-merging)) |
| `just try-confirm <host> [minutes] [via]` | Like `try`, but rolls itself back unless the host is reached and confirmed within the deadline ([with automatic rollback](#with-automatic-rollback-just-try-confirm)) |
| `just net-snapshot <host> [label]` / `net-diff <host> [before] [after]` | Snapshot of a host's network state (addresses, routes, rules, DNS, NetBird allowlist) under `.net-snapshots/`, and its normalised diff ([snapshot before and after](#snapshot-before-and-after-just-net-snapshot)) |
| `just release <host>` / `holds` | Drop a hold without merging / list every hold |
| `just reboot-zorlock` / `zorlock-authrestart-password` | Restart zorlock now with an authenticated restart (from the home LAN) / store the password for it in sops |
| `just test-vm [name …]` | The NixOS VM tests (`checks.x86_64-linux`, one per `tests/*.nix` with a test driver), built on ursalia: all of them, or only the ones named; the rows below are the ones with a page of their own |
| `just test-vm restic-verified` | Forced backup failures in a throwaway VM on ursalia ([When a backup counts as successful](#when-a-backup-counts-as-successful)) |
| `just test-vm gw-remote-private-users` | gw-remote in a user namespace in a throwaway VM on ursalia: OpenVPN, nftables, WireGuard inside, then the switch back without one |
| `just test-vm forwarding` | The forward filter in throwaway VMs on ursalia: nothing from a neighbour into the overlay or onto a container bridge ([Exit nodes](#network)) |
| `just testbed <app> [combo …]` | The test bed's combinations of an app (`legacyPackages.x86_64-linux.testbed.<app>`), built on tummi as `agent-test`: all, or the ones named; each output has a `report.md` ([Test an app against OIDC providers, proxies and databases](#test-an-app-against-oidc-providers-proxies-and-databases)) |
| `just forward-probe <host>` | Live check on a routing host: a namespace neighbour must not reach the mesh; runtime only, cleans up |
| `just restore-test <host> [isolation]` | Restore grammi, zummi or sunni from restic into a throwaway VM on ursalia without network and measure the RTO ([Test a restore](#test-a-restore)) |
| `just check <host>` | `git pull` + `nixos-rebuild dry-activate` |
| `just secrets <host>` / `pull-secrets <host>` | Edit host secrets on the host and fetch them back |
| `just topology` | Regenerate the topology dashboard (otherwise `nix flake check` fails) |
| `just inventory` | Show the validated inventory with everything derived ([Inventory](#inventory)) |
| `just inventory-test` | Check `inventory.json`, run the validator tests, check the schema is fresh |
| `just inventory-schema` | Regenerate `inventory.schema.json` after a format change |
| `just inventory-diagram` | Regenerate the diagram of all fields on [Inventory schema](#inventory-schema) after a format change |
| `just inventory-collect [--force] [host …]` | Fetch SSH host keys, interfaces (MAC, medium, link-local) and hardware (vendor, model, product id, serial) from the devices into `inventory.json` – fills gaps and reports differences; `--force` takes the device values |
| `just services [--json]` | What the inventory's services run, from the host configurations: version, license, language ([Software view](#software-view)) |
| `just sbom [host …]` | SBOM (CycloneDX, SPDX, CSV) of the running system of each host into `sbom/` ([Software view](#software-view)) |
| `just wifi-qr [ssid]` | A WLAN of gruffi: SSID, PSK, encryption and a QR code to join it, from `openwrt/gruffi/uci.nix` and its `secrets.yaml` (prints the PSK); without an SSID the list of WLANs |
| `just known-hosts` | Write `~/.ssh/known_hosts.nixlab` from the inventory – for a workstation outside this repo; gusto gets the keys system-wide |
| `just netbird-plan` / `netbird-apply` | Change the NetBird account; apply also rewrites `expected-peers.json` (commit it, deploy grammi) and `admin-peers.json` (commit it, deploy aldrin and ursalia) |
| `just netbird-proxy-certs` | Get proxy services without a certificate one and bring the dashboard up to date (NetBird #7118); runs at the end of `netbird-apply` |
| `just netbird-key <host>` | New setup key for a host, 24 h to deploy – a targeted `tofu apply` of that one key; tofu shows the plan and asks first, like every `netbird-key*` recipe |
| `just netbird-key-techo5` | Setup key for a TECHO5 device (Echo Show 8) onto the Mac's clipboard, never printed; valid 24 h, steps in `terraform/netbird/techo5.tf` |
| `just netbird-import` | Rebuild the Tofu state from the account – only needed when git does not have it either ([Tofu state](#tofu-state)) |
| `just netbird-renew-token` | Renew the service user token (valid 90 days; alert NetbirdTokenExpiring three weeks before) |
| `just tf-state-passphrase` | Once: the passphrase for the Tofu states into `terraform/secrets.yaml` (never overwrites) |
| `just tf-state-rekey` | New random state passphrase, every state rewritten with it and committed together with `terraform/secrets.yaml`; in the main checkout on main, then push. The old ciphertexts stay in git history |
| `just telemetry-credentials [user]` | Passwords for grammi's metrics/log ingest (vmauth, one user per sender in `hosts/grammi/telemetry-ingest.json`): adds the missing ones, or a new one for `user`; written into `hosts/grammi/telemetry-ingest.yaml` and the sender's `telemetry.yaml`, never printed |
| `just github-key <host>` | New GitHub deploy key for a host (key via sops, registration via Tofu) |
| `just github-plan` / `github-apply` | Change the repositories and deploy keys on GitHub |
| `just garage-plan` / `garage-apply` | Change the buckets, keys and permissions in Garage on aldrin (`terraform/garage`) |
| `just host-backup-secrets <host>` | Copy the Garage key of the bucket `<host>-backups` from Tofu state (output `backup_keys`; only keys created there, an imported one is refused) and a new repository password into `hosts/<host>/backup.yaml`, the password also onto the clipboard for 1Password – once, after `garage-apply` |
| `just data-backup-secrets <host>` | The same for the bucket `<host>-data-backups` into `hosts/<host>/backup-data.yaml` (`modules/restic-data.nix`) – once per host, after `garage-apply` |
| `just garage-admin-token` | Copy Garage's admin token from aldrin into `terraform/secrets.yaml` over SSH – once per workstation key, and again after rotating it |
| `just spamhaus-dqs-key` | Spamhaus DQS key for aldrin's backup MX (`hosts/aldrin/backup-mx.nix`), read without echo and set on aldrin (the workstation cannot open its `secrets.yaml`), then copied back; also to rotate it. Then commit and deploy aldrin |
| `just desec-key <host>` / `desec-verify` | Rotate a deSEC token (account from the host's names), or check the scopes from every host |
| `just desec-expiry` | Write when the lifetime-limited tokens expire: the ACME tokens (ursalia, zorlock) to `terraform/desec-tokens/acme-expiry.json`, DNSControl's tokens and the dyndns token to `token-expiry.json`; runs after `desec-apply`, `desec-key`, `desec-dnscontrol-key` and `desec-ddns-key` (commit them, deploy grammi; alert DesecTokenExpiring 30 days before) |
| `just pocketid-api-key` / `pocketid-api-key-expiry` | Store Tofu's Pocket ID API key in `terraform/secrets.yaml` and write its expiry to `terraform/pocket-id/api-key-expiry.json` (the second recipe alone only refreshes the date, from an admin device; `pocketid-plan` and `pocketid-apply` run it first). Commit both files, deploy grammi; alert PocketIdApiKeyExpiring 30 days before |
| `just desec-plan [account]` / `desec-apply [account]` | Tofu for one deSEC account's tokens from `terraform/desec-accounts.json` (default `homelab`, else `remote`) |
| `just desec-remote-adopt` | Once: create the tokens in the Remote's deSEC account (empty state only) |
| `just desec-dnscontrol-key [account]` | A deSEC account's DNSControl token (that account's zones only, `terraform/modules/desec-zone-token`) into `dns/creds.sops.json`, under the key `dnscontrolCreds` from `terraform/desec-accounts.json` (`desec` for `homelab`, `desec_remote` for `remote`) |
| `just desec-ddns-key` | Mint the home line's dyndns token (only its A and AAAA) into `openwrt/gruffi/secrets.yaml` |
| `just gruffi-ddns-token` | Put the dyndns token on the running gruffi after a rotation with `just desec-ddns-key` (from gusto, LAN or mesh) |
| `just dns-gen` | Rewrite `dns/generated.js` from the host configurations (`services.dnscontrol`); then `dns-preview`, `dns-push` |
| `just dns-check`, `just dns-preview`, `just dns-push` | DNSControl on `dns/`: offline check, preview, push after a confirmation (credentials via sops) |
| `just host-roles` | Rewrite `lib/host-roles.json` from the host configurations (deploy type for the `justfile`'s `hosts`/`push_hosts`, NetBird setup key group, exit nodes and mesh-only names for `terraform/netbird`, deploy key for `terraform/github`, maintenance mode for `maintenance_hosts`: `maintenance`, `maintenance-token`); then `netbird-plan` and `github-key <host>` for a new host |
| `just public-addresses` | Rewrite `lib/public-addresses.json` from the hosts' `lab.publicAddress` (CrowdSec allow list, deSEC token pins); then deploy the public VMs and `desec-apply` |
| `just desec-names` | Rewrite `terraform/desec-tokens/acme-names.json` from the flake (the names each token may write); then `desec-apply` |
| `just nanokvm-mcp-key` | Store the NanoKVM Go+ MCP API key encrypted for ursalia (then commit, deploy ursalia) |
| `just nanokvm-cert` | Fetch the NanoKVM Go+'s self-signed certificate as ursalia sees it and pin it after comparing (then commit, deploy ursalia) |
| `just kvm-bridge setup\|start\|stop\|status\|log` | Claude Code bridge to the NanoKVM Go+ on ursalia: set up once, start, stop, state, log |
| `just mac-diff [host]` / `mac-switch [host]` | Macs (default gusto, or zorlock over SSH): show what a switch would change (nvd, Homebrew removals/installs), or switch with a summary – see [macOS hosts](#macos-hosts) |
| `just atuin-key-save` / `atuin-key-restore` | gusto's Atuin key into `hosts/gusto/atuin.yaml` (once, after `atuin register`), or back to `~/.local/share/atuin/key` after a reinstall (mode 0600, refuses to overwrite); never printed |
| `just apps [term] [--host h]` / `just apps install\|uninstall <name>…` / `apps-list [host]` / `apps-rm <name> [host]` | Software of a Mac (`hosts/<host>/apps.json`): a round of searching nixpkgs, Homebrew and the App Store, adding (after a pin check) and removing, then one switch and one commit; install or uninstall exact names like brew; list; remove one entry – on gusto also as `apps`, `apps-list`, `apps-rm` from any directory, see [Software on the Macs](#software-on-the-macs) |
| `just mac-upgrade` | On gusto: update the Homebrew pins, switch, `brew upgrade`, NetBird version next to the mesh pin; commit `flake.lock` |
| `just builder-status` / `builder-up` / `builder-down` | zorlock's aarch64-linux builder VM: show its state, start it ahead of builds, stop it now – optional, builds start it and it stops after 15 idle minutes; see [Build for aarch64-linux](#build-for-aarch64-linux) |
| `just upgrade-macos [host]` | Install a Mac's pending macOS updates and restart (default gusto, or zorlock over SSH); asks for the owner's password and `[y/N]` first. For zorlock only when its LAN address answers from here, then waits until zorlock is back in the mesh – see [macOS hosts](#macos-hosts) |
| `just container-bump <host> <name> [tag]` | Pin a container image to the newest release tag's digest (or the given tag's) in `hosts/<host>/container-images.json`; then commit and deploy ([Update a container image](#update-a-container-image)) |
| `just gc <host>` | Run the nightly garbage collection now (keeps the last 10 generations) |
| `just docs` | Build this documentation: private PDFs (de/en, local only, gitignored) and the anonymised public version (README, PDFs, site sources, modules) in `public-docs/` (gitignored clone of `nixlab-docs`), committed and pushed there; GitHub builds the site from it |
| `just docs-serve` | Build the private site with real values locally and serve it at `http://127.0.0.1:8000` |

Recipes that need sops get the workstation's age key from 1Password through `SOPS_AGE_KEY_CMD`. On gusto home-manager sets it and `op` unlocks through the 1Password app (Touch ID); sops, tofu and age come from the devShell (direnv in the checkout). Without that setup:

```bash
eval $(op signin) && export SOPS_AGE_KEY_CMD='op read "op://<vault>/<item>/password"' && just netbird-plan
```

Next: [Troubleshooting](#troubleshooting).

## Troubleshooting

- After a `nixos-rebuild`, `systemctl --failed` says nothing about the past – the switch clears failed states. Use `journalctl -u <unit>` instead.
- Mesh down (grammi gone, gusto off the mesh): root on aldrin, grammi, sunni and zummi only through the provider console with `just root-password-show <host>`. The IONOS console (zummi) takes no paste: click into the black picture first, then let `just root-password-type zummi` type the password – see [break-glass](#network).
- Network of a NixOS host (systemd-networkd since #664): `networkctl` lists the links – managed ones `routable (configured)`, `nb-mesh`, `ve-*`, `podman*` `unmanaged` on purpose; `networkctl status <if>` shows addresses, routes and the `.network` file, `journalctl -u systemd-networkd` the history. Routes and policy rules of NetBird are foreign state networkd leaves alone (`ManageForeign* = false`). Change the network only with `just try-confirm <host> 10 rollback=reboot` ([Test a branch on a host before merging](#test-a-branch-on-a-host-before-merging)); if a host does not come back, the boot menu's previous generation, then the provider console (VMs) or the local console (NUCs).
- Tofu recipes refuse to run against an empty state, so no second `servers` group or set of tokens gets created.
- WLAN on tummi: `iw dev wlo1 link` shows band, signal and PHY mode. The router's 5 GHz radio is on channel 36-48 (no DFS) with a 100 TU beacon interval; band, signal, rates and PHY mode also go to VictoriaMetrics (node_exporter `wifi` collector plus `wifi_link_*`), Grafana dashboard "Homelab / Wi-Fi".
- After a network change NetBird can keep a dead P2P path for minutes while still showing `Connected` (seen on ursalia, 2026-10-19). Fix: `systemctl restart netbird-mesh` on the host; if the mesh is down, through the provider console on aldrin, grammi, sunni and zummi, on the home hosts (ursalia, tummi) only from the home LAN or on site.
- A proxy service hangs at "Issuing certificate…" in the NetBird dashboard or fails the TLS handshake from outside ("internal error"): `just netbird-proxy-certs` – requests the names without a certificate from outside and restarts `netbird-proxy` on grammi (NetBird discussion #7118). Also runs at the end of `just netbird-apply`.
- A host restarted with no shutdown in the journal: look for the hardware watchdog in the previous boot, `journalctl -b -1 -k | grep -i watchdog` ("watchdog did not stop!" means some process armed it and let go without the magic close). Where `services.hardwareWatchdog` is on, systemd holds the device and any other process gets EBUSY; `fuser -v /dev/watchdog0` shows who holds it, `wdctl` the timeout. Test: `kill -SEGV 1` must reset the host within one timeout (#117).

Next: [Network & access](#network--access).

## Network & access

The NetBird mesh, DNS, the reverse proxy and who may reach what.

<div class="grid cards" markdown>

-   **Learn**: step by step, builds on the previous tutorial

    ---

    - [4. Put the service behind SSO and the proxy](#tutorial-4-put-the-service-behind-sso-and-the-proxy)

-   **Do**: one task, its steps

    ---

    - [Add public DNS records](#add-public-dns-records)
    - [Certificate for a Shelly power strip](#certificate-for-a-shelly-power-strip)
    - [Certificate for the LuCI of an OpenWrt device](#certificate-for-the-luci-of-an-openwrt-device)
    - [30-minute SSH certificates for the agent](#30-minute-ssh-certificates-for-the-agent)

-   **Understand**: why it is built this way

    ---

    - [Network](#network)
    - [Access](#access)
    - [Site gateway: Remote](#site-gateway-remote)
    - [Web application firewall](#web-application-firewall)
    - [Web baseline: headers, default servers, vhosts](#web-baseline-headers-default-servers-vhosts)
    - [Post-quantum cryptography](#post-quantum-cryptography)

-   **Look up**: facts to look up

    ---

    - [---](#lab-map)
    - [Mesh flows](#mesh-flows)

</div>

Next: [Tutorial 4: Put the service behind SSO and the proxy](#tutorial-4-put-the-service-behind-sso-and-the-proxy).

## Tutorial 4: Put the service behind SSO and the proxy

The service from tutorial 3 is for the mesh only. To reach it from outside, it gets a public entrance: a reverse proxy on port 80 that asks for a login before it passes a request on. The service itself stays where it is, on port 8080, mesh only.

### The proxy

```nix title="lab/hosts/demo/proxy.nix"
# The public entrance: nginx on port 80 in front of the service, with a login.
{
  services.nginx.virtualHosts."demo.lab.example" = {
    default = true;
    listen = [
      {
        addr = "0.0.0.0";
        port = 80;
      }
    ];
    basicAuth.tutor = "practice-password";
    locations."/".proxyPass = "http://127.0.0.1:8080";
  };
  networking.firewall.allowedTCPPorts = [ 80 ];
}
```

```nix title="lab/hosts/demo/default.nix"
# demo: the first host of the practice lab.
{
  imports = [
    ./hardware-configuration.nix
    ./hello.nix
    ./proxy.nix
  ];
  networking.hostName = "demo";
  environment.etc."lab-release".text = "demo, deployed from the practice lab\n";
  system.stateVersion = "26.11";
}
```

```bash title="admin"
git add hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
git commit -qm "demo: public entrance with a login"
```

### Try it

Without a login the proxy answers 401, with one it passes the request to the service:

```bash title="admin"
test "$(curl -s -o /dev/null -w '%{http_code}' http://demo/)" = 401
curl -fsS -u tutor:practice-password http://demo/
```

> **Replayed in the test**
>
> The test has no Pocket ID, so a password (HTTP basic auth) stands in for the login, and it sits in the repository in plain text, which tutorial 5 fixes. In nixlab the public entrance is NetBird's reverse proxy on grammi: a service on grammi gets an entry in `hosts/grammi/proxy-services.json` with the Pocket ID groups that may use it, a service on another host a resource in `terraform/netbird/reverse-proxy.tf`, and the proxy sends everyone else to NetBird's login page, which signs in through Pocket ID ([Publish a new service](#publish-a-new-service), [Access](#access)).

Next: [Tutorial 5: Create and rotate a secret](#tutorial-5-create-and-rotate-a-secret).

## Add public DNS records

The public zones (`homelab.example`, `personal.example`, `family.example`, `short.homelab.example`) are hosted at deSEC and written from `dns/` with DNSControl. Part of the records is generated from the host configurations (`dns/generated.js`, since admin/nixlab#839), the rest is hand-written in `dns/dnsconfig.js`. First decide where a new record belongs.

### Where does the record go?

| The name … | Where | Example |
| --- | --- | --- |
| is a service on a host, in that host's domain | `lab.dnsAliases."<fqdn>"` in the host's configuration (CNAME to the host) | `s3.aldrin.homelab.example` in `hosts/aldrin/garage.nix` |
| belongs to a host but is not a CNAME in its domain (apex, other zone, TXT, MX …) | `services.dnscontrol.records` in the host's configuration | `short.homelab.example` A/AAAA in `hosts/aldrin/shortener.nix` |
| is a service behind the NetBird reverse proxy | `hosts/grammi/proxy-services.json` or `terraform/netbird/proxy-names.json` | see [Publish a new service](#publish-a-new-service) |
| belongs to no host (verification TXT, delegation, third-party service) | by hand in `dns/dnsconfig.js` | Nabu Casa `home`, `dyn` |

A host's own A/AAAA records come from `lab.publicAddress` (`modules/dns-lab.nix`) and need no entry. Neither do CAA records: they are generated from `services.acmeCaa.clients` (`modules/dns-caa.nix`).

Rule of thumb: if the record should disappear with the host or service, it belongs in the host's configuration. Only what belongs to no host goes into `dnsconfig.js`.

### A name for a service on a host

In the host's configuration, for example `hosts/aldrin/garage.nix`:

```nix
lab.dnsAliases."s3.aldrin.homelab.example" = { };
# or with its own TTL:
lab.dnsAliases."s3.aldrin.homelab.example".ttl = 3600;
```

This becomes `CNAME("s3.aldrin", "aldrin")` in `homelab.example`. The name has to be in the host's `networking.domain`, otherwise an assertion fails.

### Other records of a host

Anything that is not a CNAME in the host's domain goes through `services.dnscontrol.records` (option from `admin/nixos-dnscontrol`). Example from `hosts/aldrin/shortener.nix`, the apex of a zone of its own pointing at the host's public address:

```nix
services.dnscontrol.records = [
  {
    zone = "short.homelab.example";
    name = "@";
    type = "A";
    value = config.lab.publicAddress.ipv4;
  }
];
```

Fields: `zone` (must be declared with `D()` in `dnsconfig.js`), `name` (relative to the zone, `@` for the apex), `type`, `value` (a target without a trailing dot is relative to the zone), `priority` for MX, optional `ttl`. Derive values from the configuration, do not copy them.

### Records that belong to no host

Straight into `dns/dnsconfig.js`, inside the zone's `D()` block, before `END`:

```js
D("homelab.example", REG_HOSTINGDE,
	// ...
	TXT("_github-pages-challenge-admin", "abc123"),
	CNAME("status", "stats.uptimerobot.com."),
END);
```

A target outside the zone needs the trailing dot. Put a short comment above saying what the record is for – for verification TXTs especially which service, so it can be found and deleted later.

### Certificates for names in another account's zone

A host's deSEC token belongs to one account (`terraform/desec-accounts.json`); lego takes one token per host. A certificate name in a zone of another account – aldrin's `mta-sts.remote.example` in the Remote's account (admin/nixlab#623) – needs nothing by hand: `modules/acme.nix` delegates its challenge into the host's own name (`dns01.delegation`, `modules/dns01-names.nix`):

```
_acme-challenge.mta-sts.remote.example  CNAME  _acme-challenge.mta-sts.remote.example.aldrin.homelab.example.
```

The CNAME comes out of `just dns-gen`, the target's TXT goes into the host's token scope with `just desec-names` and `just desec-apply`; lego follows the CNAME. The CAA pin is untouched: it sits at the end of the name's own CNAME chain (`aldrin.homelab.example`). If the other account's owner deletes the CNAME, renewals of that name fail (the certificate expiry alert says so) – which is also how they lock the host out.

### Workflow

1. Add the record as above.
2. Only for records from the configuration: `just dns-gen` rewrites `dns/generated.js`.
3. Check: `just dns-check` (offline) and `nix build .#checks.aarch64-darwin.dnsconfig .#checks.aarch64-darwin.dns-records` – `dns-records` fails while `generated.js` is behind.
4. Commit, PR, merge (`just merge <branch>`).
5. In the main checkout on `main`: `just dns-push`. It shows the preview first (the same as `just dns-preview`), then asks. Confirm only if the preview shows exactly the expected changes.

No host deploy is needed for DNS; records only go out with `just dns-push`.

### When the `dnsconfig` check fails

```text
nixos-dnscontrol: records written by hand break the CAA placement:
  healthlog.homelab.example CNAME …: … - assumed for CAA of …
```

The CAA pins are placed at the end of each name's CNAME chain. For that the generator assumes nothing is hand-written at the names it knows. A hand-written CNAME or wildcard at such a name would put the pins in the wrong place and block certificates. Fix: do not write the record in `dnsconfig.js`, put it in the host's configuration (`lab.dnsAliases` or `services.dnscontrol.records`) – then the generator sees it.

### Remove a record

Delete the line in `dnsconfig.js` or the option in the host's configuration, then as above (`just dns-gen` for records from the configuration). `just dns-push` shows the deletion as `DELETE …`. Example: the old `_tailscale-challenge` TXT, removed with admin/nixlab#854.

Next: [Certificate for a Shelly power strip](#certificate-for-a-shelly-power-strip).

## Certificate for a Shelly power strip

`shelly-strip-og-flur` (Flur 1. OG, name `shelly-strip-og-flur.homelab.example`) is prepared for a Let's Encrypt certificate from `services.shelly-cert-push` on ursalia (nixlab#386), but has none yet. **Every renewal reboots the strip**, and its outputs power homeassistant, the hue bridge, ursalia itself (output 1), gruffi (2) and glasfasermodem-2 (3). Hence a maintenance window, started by hand: the device entry `og-flur` is **not** in `hosts/ursalia/shelly-cert-push.nix` until then (the module has no switch per device, a listed device is renewed by the next timer run).

Decision 2026-12-11: `enhanced_security` is switched on for this strip too, like on the first one (it cannot be undone without a factory reset; the reason it was left off first was the strip's role). Port 80 then answers 307 to `https://<name>/` and `web.http` becomes `redirect`. The tool sets it only when it pushes a certificate, so the strip gets it with a forced renewal (`renew -force -device og-flur`, a second reboot).

### Prepared already

Inventory service `shelly-strip-og-flur-web` (the A record to 203.0.113.19 on gruffi, `just gruffi-dns-apply`), the name in `terraform/desec-tokens/acme-names.json` (`just desec-apply`), the allow list of the dns01proxy account `shelly` on grammi, the CAA pin to the production ACME account (`just dns-push`), gruffi's firewall rule ursalia → strip on tcp 80 and 443 (derived from the same services, `lib/shelly-strip-services.nix`).

### Window

Before, from a terminal with the YubiKey (Ghostty):

```bash
ssh ursalia 'sudo systemctl stop shelly-cert-push.timer'
```

1. Merge the PR that adds the device entry (`name = "og-flur"`, address from the inventory, `hostnames = [ "shelly-strip-og-flur.homelab.example" ]`, `renew.enhanced_security` and `set-auth` stay off), deploy ursalia. The timer stays stopped.
2. Read-only first (no push, no reboot):

```bash
ssh ursalia 'sudo $(systemctl cat shelly-cert-push | sed -n "s/^ExecStart=//p") -dry-run -device og-flur'
```

   The command appends the flags to the unit's own `ExecStart` (binary and config in the store) and runs as root; a dry run changes nothing and never contacts the CA.
3. Watch in a second window: `ping` to ursalia, gruffi and homeassistant.
4. The real run through `systemd-run`, so it survives a dropped SSH session (ursalia hangs on output 1 of this strip and may glitch with the relay):

```bash
ssh ursalia 'sudo systemd-run --unit=shelly-cert-og-flur --property=Type=oneshot systemctl start shelly-cert-push.service'
```

   The service renews every device without a valid certificate; with only this one needing it, that is the strip. Follow with `journalctl -u shelly-cert-push -f`.
5. After: `shelly-cert-push status`, TLS through the name (`curl -sv https://shelly-strip-og-flur.homelab.example/rpc/Shelly.GetStatus` should verify), all four outputs on, Home Assistant entities of the strip available, grammi's `ShellyCert*` alerts quiet.
6. Start the timer again: `ssh ursalia 'sudo systemctl start shelly-cert-push.timer'`.

Then, in a follow-up PR: `web.http` of `shelly-strip-og-flur` to `redirect` with the new `gap` text (as on the first strip). Pitfalls from the first window: deploy grammi **before** the first run (its allow list otherwise answers 403, nothing is touched), and a deploy of ursalia starts the timer again - stop it again right after the switch.

### Rollback

`shelly-cert-push remove -device og-flur` takes the certificate off the strip (a second reboot), then take the device entry out again.

### If ursalia does not come back

Power from output 1 stays on across the reboot (`initial_state` restore_last, all outputs on). If ursalia is gone for more than a few minutes: `gruffi-power-watchdog` is a dry run only, so go to the strip's own page (`http://203.0.113.19/`, from the private network or the mesh) and switch outputs by hand.

Next: [Network](#network).

## Certificate for the LuCI of an OpenWrt device

The LuCI of the OpenWrt devices on the management network (APs, switches) gets a Let's Encrypt certificate from ursalia (nixlab#389). The devices run no ACME client: `hosts/ursalia/luci-cert-push.nix` orders one certificate per device through dns01proxy on grammi and pushes it over SSH. Names are the device names under the lab domain (`ap-dachboden.homelab.example`), answered only by gruffi's dnsmasq; they show up in the CT logs. cubbi is the exception: ursalia reaches it over the mesh, and its name is its NetBird peer name (`cubbi.peer.homelab.example`).

### How it works

- **Order:** `security.acme.certs.<name>` on ursalia, with lego's `httpreq` provider against `https://acme.homelab.example:8446` (dns01proxy account `luci`, allowed only for the device names). It is ursalia's own ACME account, so its CAA pin already covers the names. The deSEC token of ursalia does not widen: the certificates do not use the `desec` provider.
- **Push:** the textfile writer `luci-cert-push` runs every 6 hours. It compares the certificate ursalia holds with the one the device serves on 443. If they differ, it sends chain and key over SSH to the forced command `/usr/libexec/luci-cert-install` (`openwrt/luci-cert-install.sh`), which writes uhttpd's certificate files (`uhttpd.main.cert` and `.key`, `/etc/uhttpd.crt` and `.key` by default) and restarts uhttpd. A factory reset or a new image is repaired by the next run.
- **The SSH key** is restricted in the device's `authorized_keys` (`restrict,command=...`, `openwrt/ap/gen-files.sh`): it can install a certificate and do nothing else. The device's host key is pinned from the inventory.
- **Access:** gruffi's firewall rules ursalia → device on tcp 22 and 443 (from the same inventory services); for a device with a `mesh` endpoint a NetBird policy instead (cubbi: `ursalia-to-cubbi`). The proxy is reached through the NetBird policy `shelly-runner-acme`, which covers ursalia.
- **Metrics and alerts:** `nixlab_luci_cert_push_synced`, `_push_success`, `_not_after_timestamp_seconds`; alert `LuciCertNotSynced`. The certificate's renewal itself is watched by `CertExpiring`, a silent timer by `TextfileWriterStale`.

### A new device

1. Inventory: a service `luci-<host>-web` with one `lan` endpoint (the name) and `"hosts": ["<host>"]`; the host needs `sshHostKeys` and a fixed IPv4 address. Reached over the mesh: a `mesh` endpoint with the peer name instead, no fixed address, a NetBird policy ursalia → device on 22 and 443; `just gruffi-dns-apply` and gruffi's rules do not apply then.
2. `just desec-names` (the name goes to grammi's token), `just desec-apply`, `just dns-gen` (the CAA pin), `just dns-push`, `just gruffi-dns-apply` (the A record).
3. Deploy grammi (account allow list), gruffi (firewall rules), ursalia.
4. The device needs the installer and the runner's public key: a new image (for the access points and cubbi: `openwrt/ap/gen-files.sh` and `openwrt/cubbi/gen-files.sh` install `/usr/libexec/luci-cert-install` and the `authorized_keys` line; `openwrt/gs1900-8hp/gen-files.sh` does not, so switches need the manual way for now), or by hand: copy `openwrt/luci-cert-install.sh` to `/usr/libexec/luci-cert-install` (mode 755) and add `restrict,command="/usr/libexec/luci-cert-install" <contents of hosts/ursalia/luci-cert-push.pub>` to `/root/.ssh/authorized_keys`.
5. Check: `systemctl start luci-cert-push` on ursalia, then `curl -sv https://<name>/` verifies, and `nixlab_luci_cert_push_synced` is 1.

### First setup

`just luci-cert-push-setup` mints the proxy password and the SSH key and writes `hosts/ursalia/luci-cert-push.yaml`, `hosts/ursalia/luci-cert-push.pub` and `hosts/grammi/dns01proxy-luci.yaml`. Until the first file exists, the ursalia module does nothing. Then: deploy grammi (the account), `just dns-gen` and `just dns-push` (the CAA pin comes first), deploy ursalia.

Next: [Network](#network).

## 30-minute SSH certificates for the agent

`lab-cert` on gusto signs a short-lived SSH certificate with the lab's user CA (a YubiKey key) and hands it to Claude Code's ssh. The hosts' side is [sshd: user CA](#sshd-user-ca-for-the-agents-certificates) ([admin/nixlab#1962](https://github.com/admin/nixlab/issues/1962)); this page is the signing routine ([admin/nixlab#1964](https://github.com/admin/nixlab/issues/1964), spec [#1960](https://github.com/admin/nixlab/issues/1960)). Code: `hosts/gusto/lab-cert.sh`, `hosts/gusto/lab-cert.nix`.

### Issue a certificate

```sh
lab-cert read [--issue <n>] [--reason <text>]
lab-cert root <host>... --issue <n> --reason <text>
```

- `read` signs the principal `agent-read` (login as the user `agent`, forced command with a fixed list of read-only questions).
- `root` signs one principal `agent-root@<host>` per host. `--issue` and `--reason` are required; the key ID is `claude/<session>/<issue>/<reason>` (the reason is cut to plain characters). The session comes from `CLAUDE_CODE_SESSION_ID`, then `LAB_CERT_SESSION`, else `none`.

Per call: an ephemeral ed25519 key, signed with `-V +30m` and a unique serial (the millisecond), one working directory per issuance. Key and certificate go into a dedicated ssh-agent (`ssh-add -t 1800`, socket `$XDG_STATE_HOME/lab-cert/agent.sock`), then the key files are removed. A notification "Antippen: cert agent-root@zummi: <reason>" ([`yubikey-touch.nix`](https://github.com/admin/nixlab/blob/main/hosts/gusto/yubikey-touch.nix)) appears before the touch.

Refused while another `ssh-sk-helper` or `ssh-keygen` holds the YubiKey (a git signature, an ssh login): `lab-cert` retries once after 3 seconds, then stops.

Each issuance appends one JSON line to `$XDG_STATE_HOME/lab-cert/issuances.jsonl`: `v`, `serial`, `keyid`, `kind`, `principals`, `hosts`, `session`, `issue`, `reason`, `issued_at`, `valid_until`.

It then rewrites the counters in `$XDG_STATE_HOME/lab-cert/lab_cert.prom` from that log: `lab_cert_issued_total{kind}`, `lab_cert_root_issued_hosts_total{target}` and `lab_cert_last_issued_timestamp_seconds{kind}`. The usage exporter ([claude-usage](https://github.com/admin/nixlab/tree/main/scripts/claude-usage)) pushes the `lab_cert_*` lines of that file with its own metrics, so there is no new shipper. The dashboard "Homelab / Agent SSH certificates" shows them.

### Status

```sh
lab-cert status          # human-readable
lab-cert status --json   # schema 1
```

The JSON has `schema`, `now`, `agent` (`socket`, `running`, `identities`) and `certificates`, one entry per certificate that is valid now and whose key the agent still holds, with `remaining_seconds`.

### How ssh uses it

`hosts/gusto/ssh.nix` has `Match exec` blocks (before the YubiKey blocks) for every NixOS host, by short and mesh name: for `root@<host>` and for `agent@<host>`. They apply only if **both** hold:

1. ssh runs inside a Claude Code session (`CLAUDECODE` is set).
2. `lab-cert match` finds a valid certificate for that host (the principal and host in the log, not expired, the agent still holding it).

Then ssh uses the dedicated agent and the public certificate `$XDG_STATE_HOME/lab-cert/pub/<principal>.pub`. It opens a connection of its own each time (no `ControlMaster`), so it never shares one with your logins and none outlives the command. Anywhere else the blocks do not apply, and your own ssh keeps its keys and behaviour. Check: `ssh -G zummi | grep -i lab-cert` prints nothing in a normal shell, and the agent path inside a session with a valid certificate.

### Settings (environment, for tests)

| Variable | Default |
| --- | --- |
| `LAB_CERT_CA_KEYS` | the YubiKey handles `~/.ssh/yubikey/id_ed25519_sk_rk_lab-user-ca-{s,r}`, tried in this order |
| `LAB_CERT_STATE_DIR` | `$XDG_STATE_HOME/lab-cert` |
| `LAB_CERT_VALIDITY` | `+30m` |
| `LAB_CERT_AGENT_LIFETIME` | `1800` (seconds) |

### Test and rollout

`just test-vm lab-cert` uses a software CA and a test sshd: issue, log in, refusal after expiry, `status --json`, the Match blocks inside and outside a session, the busy retry. The YubiKey is not part of it.

After the merge: `just mac-switch gusto`, then a live test with the YubiKey once the CA key exists and the hosts trust it (`lab.ssh.userCA.keyFiles`).

## Network

- **NetBird mesh** (`192.0.2.0/24` and `2001:db8:203:0::/64`, peer names under `peer.homelab.example`): control plane on grammi, login via Pocket ID. Private range (RFC 1918) instead of CGNAT, because tailscaled dropped packets from 100.64/10 while both clients ran in parallel; renumbering now would move every peer.
- **Groups:** `servers` (all hosts except cuckoosegg), `hackspace-devices`, `remote-devices` (gw-remote, [site gateway](#site-gateway-remote)), `admin-workstations` (MacBook), plus person groups from Pocket ID.
- **Home LAN** (`198.51.100.0/24`): routed through ursalia (metric 100), with the two Apple TVs as fallback (group `home-routers`, metric 200, own setup key via `just netbird-router-key`, owned by nobody, in no policy); for group `home-lan`, not for devices that are already at home (posture check `not-at-home`). Rosenpass is off mesh-wide for good (since 2026-10-24, deprecated upstream, see [macOS hosts](#netbird-on-the-two-macs)); "Quantum-Resistance" in the Apple TVs' app belongs off as well.
- **Travel router** (Mudi 7, GL.iNet GL-E5800): peer `mudi7`, group `travel-routers`, own setup key via `just netbird-key-mudi7`, owned by nobody and in no policy for now. The OpenWrt package only ships NetBird 0.24.3; the binary is swapped by hand for the `linux_arm64` release at the mesh's version (`terraform/netbird/travel-router.tf`).
- **TECHO5** (Echo Show 8 on the TECHO5 firmware, for now the test unit "TECHO5 Test"): group `techo5`, own setup key via `just netbird-key-techo5`, pasted on the device's setup page (Network → NetBird), owned by nobody. Home Assistant reaches the ESPHome API (TCP 6053), `admin-workstations` the setup page (TCP 8181), SSH and ping; TECHO5's own firewall lets in nothing more from the mesh anyway, and the device takes no DNS or routes from it. As a test device that is often off it is not counted among the expected peers (`terraform/netbird/techo5.tf`).
- **ursalia's uplink:** since 2026-11-02 a 2.5G cable (`enp46s0`, `hosts/ursalia/lan.nix`) into the home LAN's main network, DHCP without a reservation. The WLAN (Intel AX211, `modules/home-wifi.nix`) is off: on the Flint 4 the association failed because the 5 GHz network advertises SAE H2E, and wpa_supplicant needs the passphrase in its own configuration for that, which `ext_password` keeps out of it ("SAE: Could not find PT for group 19"). WLAN as a standby next to the cable is left out on purpose: both links up at once is what NetBird handled badly on the M720q.
- **zorlock's uplink:** WLAN as well (`en1`, Broadcom); `hosts/zorlock/wifi.nix` makes sure `homelab` is a preferred network (`networksetup`, only ever adds it, passphrase via sops in `hosts/zorlock/wifi.yaml`). nix-darwin has no Wi-Fi module; band choice stays with macOS.
- **Exit nodes and IPv6:** aldrin and zummi as exit nodes for the group `exit-nodes`; the mesh is dual stack (`2001:db8:203:0::/64`) – see [Exit nodes & IPv6](#exit-nodes--ipv6).
- **Hackspace:** routed through cuckoosegg for `hackspace-access`. cuckoosegg itself may only reach grammi's ingest (TCP 8437, vmauth: write only, as itself) and may only be reached from the MacBook via SSH.
- **Hackspace names per device:** the domain resource `hackspace-names` (`*.internal.hackspace.example`, since 2026-11-13) gives `hackspace-access` devices outside the Hackspace the Hackspace router's internal view: A records and ULAs instead of public GUAs only. The NetBird client sends the queries to the DNS forwarder on cuckoosegg and routes every answered address, IPv4 and IPv6, through cuckoosegg. Selected by default; switch it off in the Networks menu or with `netbird networks deselect hackspace-names` to get the public view back. Inside the Hackspace the posture check `not-in-hackspace` applies. The apex `internal.hackspace.example` stays public. cuckoosegg takes DNS only from the Hackspace router via DHCPv4, not from router advertisements – a second device in VLAN 10 announces itself as DNS server there and returns no A records.
- **Break-glass while the mesh is down** (grammi gone, gusto off the mesh): the provider console of the host (realtox: aldrin, grammi; IONOS: zummi; sunni too, a rented VM) with the root password from `just root-password-show <host>`. Since [nixlab#1727](https://github.com/admin/nixlab/issues/1727) sshd allows TCP forwarding only on the mesh address and lists the accounts that may log in (`AllowUsers`, `modules/ssh.nix`), so admin on the public address can no longer jump to root on the host's own mesh address (`ssh -J`, the path of 2026-11-15 rehearsals). Tailscale, the earlier break-glass, is gone since [nixlab#360](https://github.com/admin/nixlab/issues/360).

### Exit nodes & IPv6

aldrin and zummi are exit nodes: a client can send all its traffic, IPv4 and IPv6, through one of them and then appears on the internet with that host's public address. The two sit with different providers (realtox in Düsseldorf, IONOS in Berlin), hence two separate routes instead of one HA route – the client picks its way out. Configuration: `terraform/netbird/exit-nodes.tf` (routes, policy) and `modules/netbird-exit-node.nix` (hosts); which hosts get routes follows from `services.netbirdExitNode.enable` via `lib/host-roles.json`.

<figure class="nx-diagram">
<svg viewBox="0 0 680 420" role="img" aria-label="A client in the group exit-nodes sends all its IPv4 and IPv6 traffic through the NetBird tunnel to either aldrin or zummi; the exit node masquerades it to its public addresses at realtox or IONOS" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-teal rect{fill:#e1f5ee;stroke:#0f6e56}.nx-teal .nx-t{fill:#04342c}.nx-teal .nx-s{fill:#0f6e56}.nx-blue rect{fill:#e6f1fb;stroke:#185fa5}.nx-blue .nx-t{fill:#042c53}.nx-blue .nx-s{fill:#185fa5}.nx-coral rect{fill:#faece7;stroke:#993c1d}.nx-coral .nx-t{fill:#4a1b0c}.nx-coral .nx-s{fill:#993c1d}</style>
<text class="nx-t" x="16" y="24">Exit nodes: one client, two ways out</text>
<text class="nx-s" x="16" y="42">The client picks one of the two, v4 and v6 always together</text>
<text class="nx-s" x="86" y="72" text-anchor="middle">Client</text>
<text class="nx-s" x="266" y="72" text-anchor="middle">NetBird mesh</text>
<text class="nx-s" x="446" y="72" text-anchor="middle">Exit node</text>
<text class="nx-s" x="596" y="72" text-anchor="middle">Internet as</text>
<path class="nx-line" d="M156 180 H176"/><path class="nx-line" d="M170 176 L176 180 L170 184"/>
<path class="nx-line" d="M356 180 H366 V120 H376"/><path class="nx-line" d="M370 116 L376 120 L370 124"/>
<path class="nx-line" d="M366 180 V240 H376"/><path class="nx-line" d="M370 236 L376 240 L370 244"/>
<path class="nx-line" d="M516 120 H528"/><path class="nx-line" d="M522 116 L528 120 L522 124"/>
<path class="nx-line" d="M516 240 H528"/><path class="nx-line" d="M522 236 L528 240 L522 244"/>
<a data-target="exit-nodes-use" tabindex="0" role="link" class="nx-teal"><rect x="16" y="145" width="140" height="70" rx="8" stroke-width="1"/><text class="nx-t" x="86" y="168" text-anchor="middle">Client</text><text class="nx-s" x="86" y="185" text-anchor="middle">group exit-nodes</text><text class="nx-s" x="86" y="202" text-anchor="middle">app or CLI</text></a>
<a data-target="mesh-ipv6" tabindex="0" role="link" class="nx-gray"><rect x="176" y="135" width="180" height="90" rx="8" stroke-width="1"/><text class="nx-t" x="266" y="159.5" text-anchor="middle">WireGuard tunnel</text><text class="nx-s" x="266" y="176.5" text-anchor="middle">192.0.2.0/24</text><text class="nx-s" x="266" y="193.5" text-anchor="middle">2001:db8:203:0::/64</text><text class="nx-s" x="266" y="210.5" text-anchor="middle">0.0.0.0/0 + ::/0</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-blue"><rect x="376" y="90" width="140" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="446" y="108" text-anchor="middle">aldrin</text><text class="nx-s" x="446" y="125" text-anchor="middle">exit-aldrin</text><text class="nx-s" x="446" y="142" text-anchor="middle">NAT44 + NAT66</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-blue"><rect x="376" y="210" width="140" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="446" y="228" text-anchor="middle">zummi</text><text class="nx-s" x="446" y="245" text-anchor="middle">exit-zummi</text><text class="nx-s" x="446" y="262" text-anchor="middle">NAT44 + NAT66</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-coral"><rect x="528" y="90" width="136" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="596" y="108" text-anchor="middle">realtox</text><text class="nx-s" x="596" y="125" text-anchor="middle">203.0.113.11</text><text class="nx-s" x="596" y="142" text-anchor="middle">2001:db8:11::2</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-coral"><rect x="528" y="210" width="136" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="596" y="228" text-anchor="middle">IONOS</text><text class="nx-s" x="596" y="245" text-anchor="middle">203.0.113.10</text><text class="nx-s" x="596" y="262" text-anchor="middle">2001:db8:10::1</text></a>
<a data-target="exit-nodes-who" tabindex="0" role="link" class="nx-gray"><rect x="16" y="300" width="204" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="118" y="318" text-anchor="middle">Who may</text><text class="nx-s" x="118" y="335" text-anchor="middle">Pocket ID group exit-nodes</text><text class="nx-s" x="118" y="352" text-anchor="middle">policy → exit-node-access</text></a>
<a data-target="exit-nodes-use" tabindex="0" role="link" class="nx-gray"><rect x="238" y="300" width="204" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="318" text-anchor="middle">Choice in the client</text><text class="nx-s" x="340" y="335" text-anchor="middle">skip_auto_apply: off until picked</text><text class="nx-s" x="340" y="352" text-anchor="middle">one toggle for v4 and v6</text></a>
<a data-target="exit-nodes-monitoring" tabindex="0" role="link" class="nx-gray"><rect x="460" y="300" width="204" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="562" y="318" text-anchor="middle">Counters → Grafana</text><text class="nx-s" x="562" y="335" text-anchor="middle">nftables, postrouting</text><text class="nx-s" x="562" y="352" text-anchor="middle">Homelab / NetBird</text></a>
<text class="nx-s" x="16" y="390">Without a choice nothing changes: the client reaches the internet through its own uplink as before.</text>
<text class="nx-s" x="16" y="406">The overlay is ULA; the public addresses only come in through masquerade on the exit node.</text>
</svg>
</figure>

#### Who may

The Pocket ID group `exit-nodes`. Someone joins by being added to the group in Pocket ID (auth.homelab.example); within a minute the [group sync](#pocket-id--netbird-group-sync) carries the membership over to the NetBird group of the same name and so to all of the person's devices. The policy `exit-nodes` lets only this group into the routes' access group `exit-node-access`. Deliberately not everyone: whoever uses an exit node shows up with the server's address.

#### Using them

The routes are present on every device of the group but off (`skip_auto_apply`) until one is picked – in the NetBird app under "Exit Node" or "Networks", or on the CLI:

```bash
netbird networks select exit-aldrin
```

```bash
netbird networks deselect exit-aldrin
```

Each exit node has two routes, `exit-aldrin` (`0.0.0.0/0`) and `exit-aldrin-v6` (`::/0`). A client from 0.81 on pairs them by name and shows them as one entry "0.0.0.0/0, ::/0": one toggle moves v4 and v6, no IPv6 leaks past the exit node through the client's own uplink. Check with `curl -4 ifconfig.co` and `curl -6 ifconfig.co`.

#### On the hosts

Routing and NAT are set up by the NetBird client itself: masquerade for v4 (NAT44) and v6 (NAT66) to the host's public addresses, the policy's ACL in its own nftables table. `modules/netbird-exit-node.nix` additionally turns on forwarding for both families, so it does not depend on the client. Reverse-path filtering stays "strict".

**Forwarding is filtered** (`modules/forwarding.nix`, #311) on every host that routes – aldrin, zummi, ursalia, cuckoosegg: the NixOS firewall's forward chain drops by default and lets new connections through along the pairs each role names, plus DNAT port forwards and ICMPv6 (except into nb-mesh, see the guard below) (exit node: nb-mesh → public interface; routing peer: nb-mesh → LAN; plus the gw-remote container to the internet on aldrin and the podman bridge on ursalia). A guard chain of its own drops anything new *into* nb-mesh from any other interface, ICMPv6 included. Why: NetBird's forward chain only judges traffic coming out of the mesh, and NetBird masquerades traffic from outside into the mesh as the routing host – before the filter, a device in the home LAN, in the Hackspace or on-link in a provider network reached mesh peers as that host by setting a single route (shown with a namespace neighbour on all four hosts). `just test-vm forwarding` checks the module in VMs, `just forward-probe <host>` repeats the neighbour test on the live host.

Why NAT66 rather than public addresses for the clients: a client's overlay address holds mesh-wide, whatever the exit node – a GUA out of aldrin's network would leave through zummi with a foreign source address. Besides, neither host has a routed prefix: aldrin's /64 is on-link, zummi has a /128.

#### Dual stack in the mesh

Since 2026-10-25 the whole mesh is dual stack. Next to its address out of `192.0.2.0/24`, every peer gets one out of the ULA `2001:db8:203:0::/64` (`ipv6_enabled_groups` = All, `terraform/netbird/main.tf`). Peer names under `peer.homelab.example` and the service names (`garage-ui`, `paperless`, `doku`, `ollama`, `acme`, `terraform/netbird/mesh-services.tf`) have AAAA next to A; NetBird serves AAAA only to peers that have v6 themselves. The Apple TVs (client 0.66) stay on v4.

The range sits next to `192.0.2.0/24` everywhere: root SSH (`modules/ssh.nix`), CrowdSec's whitelist, the docs site, garage-ui on aldrin, Paperless and Samba on ursalia, Traefik's `trustedIPs` on grammi, Caddy on zorlock. `admin-peers.json` lists v4 and v6 per device. A new allow list for the mesh gets both ranges.

When the groups in `ipv6_enabled_groups` change, NetBird hands out new v6 addresses. Tofu reads the services' AAAA records at plan time, so after such a change, or for a newly registered peer, it takes a second `just netbird-apply`.

#### Monitoring

Each exit node counts the forwarded traffic per family and direction in an nftables table of its own and hands it to node_exporter as `netbird_exit_node_bytes_total` / `netbird_exit_node_packets_total`. In the dashboard "Homelab / NetBird", the section "Exit nodes" shows throughput and volume. The counters hang off `postrouting`, not `forward`: the NetBird client puts `iifname nb-mesh accept` at the top of every foreign forward chain, so counters behind it would never be reached.

#### Provider from PR #215

The released NetBird provider (up to v0.0.11) knows neither `ipv6_enabled_groups` nor `network_range_v6` and resets them on every apply of the account settings ([#243](https://github.com/netbirdio/terraform-provider-netbird/issues/243)). Until [PR #215](https://github.com/netbirdio/terraform-provider-netbird/pull/215) is released, `pkgs/terraform-provider-netbird.nix` builds the provider from v0.0.11 plus that PR and `terraform/netbird/env.sh` swaps it in through `dev_overrides`; Tofu warns about it on every run. To undo: remove the package file, its lines in `pkgs/default.nix` and in `ownPlatforms` (`flake.nix`) and the block in `env.sh`, then `tofu init -upgrade` ([open item](#open-items)).

### DNS with AdGuard Home

AdGuard Home on ursalia (`hosts/ursalia/adguardhome.nix`, since 2026-11-01) filters DNS for the home LAN and for every person's device in the mesh. Upstream is the same DoT connection to Freifunk München as on every host. Chosen over Pi-hole (no DoT to the upstream without an extra service) and Technitium (configuration only through UI/API, kept in `/var/lib` instead of the flake).

| Who | How | Protocol |
| --- | --- | --- |
| Home LAN | gruffi hands out itself by DHCP and forwards to ursalia (except mgmt, [gruffi](#gruffi--the-home-router)) | DNS on 53 (redirected to 5354 by nftables), DoT/DoQ on 853 (`dns.homelab.example`), DoH through nginx (`https://dns.homelab.example/dns-query`) |
| People's devices in the mesh (`homelab`, `homelab_admins`) | NetBird nameserver group `adguard`, primary (`terraform/netbird/nameservers.tf`) | DNS on 5354 over the mesh address (policies `to-dns-udp`/`to-dns-tcp`, ursalia only); the hop runs inside WireGuard |
| Servers, Apple TVs, cuckoosegg, Home Assistant | not at all – their own resolver policy or the router | – |

- **Port 5354 instead of 53:** resolved's stub holds `127.0.0.53:53`, and AdGuard cannot open TCP on `0.0.0.0:53` next to it. Turning the stub off is no option (NixOS points `/etc/resolv.conf` at it), fixed addresses would need the mesh IP in the repo and `ip_nonlocal_bind` for the whole host. Hence: AdGuard on 5354, in the LAN nftables redirects 53 there, the NetBird group uses 5354 directly. On ursalia itself test with `dig @127.0.0.1 -p 5354`.
- **Mesh names** (`peer.homelab.example`, the zones from `mesh-services.tf`) are answered by the NetBird client itself and never reach AdGuard.
- **Hackspace names** (`*.internal.hackspace.example`) go to the forwarder on cuckoosegg instead of AdGuard while the resource `hackspace-names` is selected – see above.
- **The router's names:** AdGuard forwards `doku.homelab.example`, `mqtt.homelab.example` and `.lan` to the Flint 4, for the LAN only – see [below](#the-routers-names-conditional-forwarding).
- **ursalia itself** does not resolve through AdGuard but through the router directly (DHCP DNS ignored): an AdGuard failure must not take ursalia's NetBird and the route into the home LAN with it.
- **Configuration from Nix only** (`mutableSettings = false`): changes in the UI are gone after a restart. The UI is for the query log (7 days), statistics and a quick unblock.
- **Admin UI** at `adguard.homelab.example`: reverse proxy with SSO for `homelab_admins`, then AdGuard's own login (user `admin`). Both: besides the proxy, the admin workstations reach the listener on ursalia (port 8096, every port), and AdGuard should not depend on the policies staying this narrow – without its own login it would be open to anyone talking to that port directly.
- **Password:** plaintext only in 1Password; ursalia gets only the bcrypt hash (`hosts/ursalia/adguardhome.yaml`), which AdGuard puts into its configuration on start. New password: `just adguardhome-password`, store it in 1Password, commit, deploy ursalia.
- **Break-glass** without Pocket ID and the proxy: `ssh -L 3020:127.0.0.1:3020 root@ursalia.peer.homelab.example`, then `http://127.0.0.1:3020` with the password from 1Password.
- **ursalia down, in the mesh:** the nameserver group has FFMUC (`5.1.66.255`) as second server. NetBird asks it after AdGuard failed or did not answer within 2.5 s, so an outage costs the blocking, not name resolution. NetBird does not fall back to the device's own DNS by itself (macOS client 0.85.2, 2026-12-18). A failed server moves to the end of the list, so a client may stay unfiltered after ursalia is back, until its DNS configuration changes or NetBird restarts. In the LAN, gruffi takes over: it forwards to AdGuard and resolves by itself when AdGuard does not answer (nixlab#105).
- **gruffi** hands out itself as the DNS server and forwards to AdGuard with the client's address as ECS (`openwrt/gruffi/uci.nix`). For IPv6 ursalia has a fixed address in the home network's ULA, `<ULA /64>::53` on the cable (derived from `sites.home.ipv6Ula` and `ipv6SubnetId`, `hosts/ursalia/adguardhome.nix`). ursalia itself takes no announced DNS servers, neither by DHCPv4 nor by RA/DHCPv6.

#### The router's names: conditional forwarding

Some names are answered by the router itself with a LAN address (a local entry), so they work directly at home and without internet – e.g. `mqtt.homelab.example` → Home Assistant. Since AdGuard is the LAN's DNS server, no device asks the router directly any more. AdGuard therefore passes these names on to the router (*conditional forwarding*) instead of knowing the addresses itself:

```nix
upstream_dns = [
  "tls://dot.ffmuc.net"                                   # everything else
  "[/doku.homelab.example/mqtt.homelab.example/lan/]198.51.100.1"  # these names: the router
];
```

- **Syntax:** `[/name1/name2/]server` applies to the names listed *and all names below them*; the most specific match wins. `[/sub.name/]#` takes a subname out again (back to the normal upstream).
- **Order of a query:** AdGuard's rewrites (here only `dns.homelab.example`) → blocklists → cache → matching upstream. What goes to the router is filtered too.
- **Why forwarding rather than rewrites:** the entries stay in *one* place, the router. No IP duplicated in the repo, changes on the router take effect at once – except for the cache: AdGuard keeps the answer for its TTL; if impatient: UI → Settings → DNS settings → Clear cache.
- **LAN only:** for the mesh ranges (`192.0.2.0/24`, `2001:db8:203:0::/64`) AdGuard has a persistent client "NetBird mesh" with upstreams of its own – ffmuc only. A client's own upstreams *replace* the global list entirely, so the forwarding line is absent there. A phone on the road gets the public answer for `mqtt.homelab.example` (reverse proxy) instead of 198.51.100.168, which it cannot reach from there.
- **Reverse lookups** (PTR for private addresses) also go to the router via `local_ptr_upstreams`, which knows the DHCP names; private PTR queries never leave the house.

**Adding a new local name:**

1. Create the entry on the router (Flint 4).
2. Add the name to the forwarding line in `hosts/ursalia/adguardhome.nix`, deploy ursalia. AdGuard does not know by itself which names the router overrides – without this step the LAN gets the public answer.
3. Check, in the LAN and in the mesh:

```bash
dig +short mqtt.homelab.example @ursalia.peer.homelab.example -p 5354
```

NetBird's counterpart are nameserver groups with `domains` (match domains): the same idea one level up, per peer group instead of per client address.

#### Clients behind gruffi: ECS client identification

When a forwarder asks AdGuard on behalf of its clients, AdGuard sees only the forwarder: query log, statistics, per-client rules and upstreams all apply to it. For the home networks, which resolve through gruffi's dnsmasq (nixlab#105, option 4a′), AdGuard therefore takes the client's address from an EDNS Client Subnet (ECS) option that dnsmasq adds (`add-subnet=32,128`).

- **Patched AdGuard Home:** `use_client_addr_from_ecs` is not in any release yet. ursalia runs nixpkgs' AdGuard Home with eight patches (`pkgs/adguardhome-ecs/`, `pkgs.nixlab.adguardhome-ecs`). It is a permanent override, not a [hotfix](#hotfix-a-package); nixlab#416 tracks removing it once AdGuard Home ships it.
- **Only from trusted senders:** AdGuard believes ECS only from `trusted_proxies` (loopback for nginx, and gruffi's address in the server network) and only with a host prefix (`/32`, `/128`). Anyone else's ECS is ignored and removed, so a client cannot pose as another one. gruffi must send from exactly the trusted address (`server=<AdGuard>@<address>`): from any other address its queries show up as gruffi, not as the devices. gruffi's dnsmasq also needs `strip-subnet`, otherwise it passes on an ECS option the client sent itself.
- **Not passed on:** AdGuard removes the ECS option it used before forwarding, so LAN addresses never reach ffmuc. Without that patch, AdGuard passes ECS on unchanged, even with `edns_client_subnet` disabled (measured, nixlab#105).
- **dnsmasq cache:** with `add-subnet`, dnsmasq 2.93 answers nothing from its cache, so no answer is shared between clients and every query reaches AdGuard's log. `cachesize=0` is not needed.
- **Rate limit per client:** AdGuard's `ratelimit` counts the sender, so everything behind gruffi would share one limit. Our patch 0008 counts the ECS client instead. Over the limit such a query is not dropped but answered *truncated* (TC): the device asks again over TCP, which is not limited, and gets a filtered answer. A silent drop would look like an outage to gruffi's dnsmasq, which would send the retry to its unfiltered fallback (measured 2026-12-10: with a limit of 5 per second, 25 of 30 queries at once). So the limit slows a noisy device down, it does not lock it out.
- **Direct clients** (the mesh, DoT/DoH, in the server network queries to AdGuard's address) are unaffected.

**Credits:** the option is by elkrammer (Mauricio Massa), AdguardTeam/AdGuardHome#8571 ([0ebb59f](https://github.com/elkrammer/AdGuardHome/commit/0ebb59f02e9aa4593b2c64c61d34255beb6d2a0c), [1d449c0](https://github.com/elkrammer/AdGuardHome/commit/1d449c0460489a3affda5df80f6451bf6caf6b5f), [19e67b4](https://github.com/elkrammer/AdGuardHome/commit/19e67b4a25e6f92955551bfbddaffbc00fda4e1e)). The trusted-sender check, the host-prefix rule and per-client upstreams ([709e201](https://github.com/admin/AdGuardHome/commit/709e201890bdf0ea18516c422e224c265be0c78f), merged into #8571) and the removal before forwarding ([b18395b](https://github.com/admin/AdGuardHome/commit/b18395bd9b0ef862ec3dfd1303f77c7a3699ea68)) and of ECS from untrusted senders ([7891212](https://github.com/admin/AdGuardHome/commit/7891212c64491928a488be88bd5c61ba470ee073)), both elkrammer/AdGuardHome#2, are ours.

Next: [Access](#access).

## Access

Only 22/80/443 are open to the public. `modules/ssh.nix` allows root SSH only on the host's mesh address; every host has its own login keypair. Mesh means both ranges, `192.0.2.0/24` and `2001:db8:203:0::/64` ([dual stack](#dual-stack-in-the-mesh)).

### Who reaches the servers

`nb-mesh` is a trusted interface on every host; what may reach a server over the mesh is decided by the NetBird policies alone (`terraform/netbird/main.tf`). Since 2026-11-01 (risk register R9) they are split by origin – policies can only allow, so split rather than subtract:

| Policy | from | to | allows |
|---|---|---|---|
| `to-servers` | people's devices (`homelab`, `homelab_admins`) | all servers | TCP 80, 443 |
| `to-smb` | people's devices | ursalia (group `smb-servers`) | TCP 445 |
| `admin-to-servers` | `admin-workstations` (gusto) | all servers | everything |
| `servers-to-servers` | `servers` | all servers | TCP 443 |
| `servers-telemetry` | `servers` | grammi (group `telemetry-sink`) | TCP 8437 (vmauth, TLS) |
| `icmp-own` | every own peer (servers, people's devices, gusto, Home Assistant, Apple TVs, gruffi, TECHO5, NanoKVM, travel router) | the same, both ways | ICMP |
| `icmp-foreign` | cuckoosegg, gw-remote | all servers, both ways | ICMP |

People's devices thus reach only the web front doors (nginx, Traefik, Caddy with their own rules) and the Samba share – no longer SSH, exporters, Garage's admin API, VictoriaMetrics/-Logs or Traefik's `apps` entrypoint. `homelab_admins` gets no more than `homelab`: admin is a device named in `admin-workstations`, not a login. Ping works between every pair of own peers since 2026-11-15, IPv4 and IPv6; cuckoosegg and gw-remote, which run on hardware or end networks others administer, only ping the servers and learn of no other peer. All of ICMP rather than just ping, because a NetBird rule cannot filter by ICMP type.

The reverse proxy needs none of these policies: NetBird allows its peers to each service target's port by itself (`management/server/types/legacynmap/proxy_policies.go`, 0.81.0). cuckoosegg and gw-remote (only 8437 on grammi, plus ICMP), Home Assistant and the exit nodes keep policies of their own. Between servers only what they use is open since 2026-11 ([nixlab#14](https://github.com/admin/nixlab/issues/14)): 443 for ursalia → zorlock (Ollama), aldrin → ursalia (Immich shared links) and grammi → zummi (Pocket ID for the group sync), and the ingest. Garage S3, the Pocket ID logins and the NetBird management server are reached over their public addresses; deploys come from the admin workstations.

To check from a device that is only in `homelab` (MacBook Pro, iPhone): `nc -zv grammi.peer.homelab.example 443` connects, `nc -zv grammi.peer.homelab.example 8090` and `… 8437` time out. From a server, e.g. aldrin: 443 on another server and 8437 on grammi connect, 22 and 8090 time out.

### Apps on grammi: only through Traefik `:8090`

Mealie, Grist, OpenTodo, logchef and Grafana listen on `127.0.0.1` only on grammi. The reverse proxy reaches them through Traefik's `apps` entrypoint (port 8090), which puts the maintenance switch and error pages in front of every app ([maintenance mode](#maintenance-mode)). So do VictoriaMetrics and VictoriaLogs; the other hosts reach them only through vmauth on 8437, and only to write ([monitoring](#monitoring)).

**Remaining gap:** `:8090` itself has no SSO. From 2026-10-23 to 2026-11-01 it was open to every mesh peer, every person's devices included; since [`to-servers`](#who-reaches-the-servers) was narrowed to 80/443, only the proxy, the admin devices and – until [`servers-to-servers`](#who-reaches-the-servers) was narrowed to 443 in 2026-11 – the other servers reach the port. It closes completely once the proxy can reach loopback via `direct_upstream` ([open item](#open-items)).

### Private docs: admin devices, home LAN, login

The private version of this documentation (`doku.homelab.example`, on aldrin and ursalia) contains every internal address and describes how the lab is run. That is more than every device in the mesh needs to see. So nginx serves it only to the mesh addresses of the admins' devices; everyone else gets 403 – with a page of its own that says why, which address the request came from and how a device gets in (without the navigation, so the page titles stay hidden). The name itself resolves for all peers.

**From outside** the same name leads to the public, anonymised docs (GitHub Pages): publicly `doku` is a CNAME to the reverse proxy, whose service `doku` hands it on without a login to a listener on aldrin (port 8091, mesh only) that knows nothing but a redirect. Whoever is in the mesh gets to aldrin and ursalia directly through the NetBird zone.

| Who | Path | Result |
| --- | --- | --- |
| Outside, or NetBird off | reverse proxy (grammi) → aldrin:8091 | 301 to the public docs |
| In the mesh, device in `admin-workstations` | straight to aldrin/ursalia | private docs |
| In the mesh, any other device | straight to aldrin/ursalia | 403 page |
| Outside, `doku.homelab.example/login` | aldrin:8091 → 302 to `doku-login.homelab.example` → reverse proxy with SSO (`docs-readers`) → aldrin:8094 | private docs |
| Home LAN, through the router's own record | straight to ursalia's LAN address | private docs, except devices on the deny list |

**Login from the internet** (decided 2026-10-23): for a device without NetBird, e.g. a work laptop. `doku.homelab.example/login` leads to `doku-login.homelab.example`, a reverse proxy service of its own with SSO for the Pocket ID group `docs-readers` – a name of its own because the proxy's login is per service, not per path, and SSO on `doku` itself would put the public docs behind it. Its target is a listener on aldrin (port 8094) that serves the private site. Because the admin devices and the other servers reach that port over the mesh as well (until 2026-11-01 every person's devices too, see [`to-servers`](#who-reaches-the-servers)), the proxy sends a secret header (`X-Nixlab-Docs-Key`) and aldrin serves only requests that carry it; new key: `just docs-login-key`. This way depends on grammi and zummi – it is an addition for when the mesh is not at hand, not a replacement for it.

**Home LAN** (decided 2026-10-23): the home router answers `doku.homelab.example` with ursalia's LAN address (a record of its own, like `mqtt.homelab.example`), and ursalia serves the private docs to the whole main home network – except the addresses on a deliberate deny list (`services.docsSite.lan` in `hosts/ursalia/configuration.nix`, inventory devices with a fixed address). A deny list by address catches only devices with a reserved address; guests and anything with a changing address get in. The Apple TVs belong on it once they have a reservation: as NetBird fallback routers into the LAN they masquerade mesh peers to their own address. Mesh devices are not affected – for them the name keeps resolving to the mesh addresses.

**Why through the proxy:** this way `doku` is listed with the other public names in the NetBird dashboard instead of being a public vhost of its own on aldrin. The proxy cannot redirect by itself, only forward – hence the redirect listener. It has a port of its own rather than the docs vhost recognising the proxy by its address: the proxy is a peer of its own whose mesh address Tofu does not know. Linking `homelab.example` to the public docs is accepted on purpose; the real addresses stay replaced there.

**What counts as an admin device:** the devices in the group `admin-workstations` (`terraform/netbird/hackspace.tf`), today the MacBook – the same device that may also SSH to the Hackspace devices. Deliberately not the person group `homelab_admins`: that one is filled from Pocket ID with *all* devices of an admin user. Today that would be none (Calla has no devices of its own), and a phone signing in under an admin user would be in at once. An admin here is a device named in Tofu, not a login. A further device in `admin-workstations` therefore also gets SSH to the Hackspace devices – the same trust. Tofu reads the members on every `just netbird-apply` and writes name → address to `terraform/netbird/admin-peers.json`; `profiles/docs-site.nix` hands the addresses to `services.docsSite.allow`. A new admin device therefore gets in after `just netbird-apply`, a commit and a deploy of aldrin and ursalia.

**Why nginx and not a NetBird policy:** [`to-servers`](#who-reaches-the-servers) lets the devices of all persons (`homelab` and `homelab_admins`) reach port 443 on all servers, and the docs share 443 with everything else nginx serves there. A policy works per port, not per vhost. So the policy decides which ports a device reaches, and nginx decides who gets the docs.

**Why no login in the mesh (Pocket ID):** you read the docs when something is broken. A login would tie them to zummi (Pocket ID) and, through the reverse proxy, to grammi – exactly the hosts they are meant to be independent of. An address list needs nothing at runtime but nginx on the host itself. The login from the internet above does not change that: the mesh and LAN ways keep working without it.

**What this deliberately accepts:**

- The list is as current as the last `just netbird-apply` followed by a deploy. Until then a new admin device sees 403, and a removed device still gets in.
- The address stands for the device, not the person: whoever uses an admin device reads the docs.
- The list must never be empty – `just netbird-admin-peers` refuses an empty output, and the module fails the build with an assertion instead of quietly giving everyone 403.
- v4 and v6 per device, like the mesh ([dual stack](#dual-stack-in-the-mesh)). NetBird hands out a new v6 address when the groups in `ipv6_enabled_groups` change – then `just netbird-apply` and a deploy of aldrin and ursalia, or the device sees 403 over v6.

### Pocket ID: admin pages only from admin devices

Since 2026-10-25 nginx on zummi answers Pocket ID's admin paths with 403 unless the request comes from an address in `admin-peers.json` – the same list as for the private docs. Closed is everything an admin session or an admin API key can do: `/settings/admin`, users, groups, OIDC clients, APIs, API keys, settings, audit log, signup tokens, SCIM (list: `$pocketid_admin_path` in `hosts/zummi/pocket-id-nginx.nix`, by the permissions of Pocket ID 2.19.2's routes – re-check on every minor bump). Login, account pages (`/api/users/me…`), the OIDC endpoints and logos stay public. The one other exception: the [group sync](#pocket-id--netbird-group-sync)'s reads from grammi. Since #441 the same goes for every request carrying an API key (`X-API-Key`): from anywhere but the admin devices it is 403, the group sync's reads aside – an API key holds every account permission too, and the account paths are public. The rules are matched on the decoded path (`$uri`), the one Pocket ID's router sees, so `%`-encoded variants of a path get the same answer and the same rate limit. Test: `just test-vm pocket-id-nginx` (`tests/pocket-id-nginx.nix`), the same rules in front of a stub.

So that admin devices arrive with their mesh address, a NetBird DNS zone points `auth.homelab.example` at zummi's mesh addresses for `admin-workstations` only (`terraform/netbird/pocket-id-admin.tf`); the vhost listens on the wildcard for it. Every other peer, NetBird's server on grammi included, keeps the public record.

- Without NetBird on the device the public record applies: login works, the admin pages answer 403. A browser with its own DNS-over-HTTPS bypasses NetBird's DNS the same way.
- `just pocketid-plan`/`-apply` therefore need NetBird on the MacBook.
- A new admin device: into `admin-workstations`, `just netbird-apply`, then deploy zummi (and aldrin and ursalia, as for the docs).

### sshd: no penalties for admin devices

OpenSSH 9.8 and later counts failed and unauthenticated connections per source address and refuses every new connection from that address for up to 600 seconds once the account passes 15 seconds (`PerSourcePenalties`). gusto's own ssh and the probes run from gusto share one mesh address, so a probe loop without a usable key (`nc -z`, a BatchMode ssh, an untouched YubiKey) locked the next `ssh`, `rsync` or `nix-copy-closure` out (ursalia, 2026-11-29, admin/nixlab#1028).

Since then `modules/ssh.nix` sets `PerSourcePenaltyExemptList` on every NixOS host to the mesh addresses of the devices in the group `admin-workstations` (v4 and v6), read from `terraform/netbird/admin-peers.json` through `lab.mesh.adminPeers`. No address stands in Nix or in this page.

- **Why this group:** it is the same trust boundary as the docs site, Garage's admin API and the Pocket ID admin paths. Not the whole mesh range: that would drop the brake for every person's device and every server.
- **What is lost:** the brute-force brake for exactly these addresses. They log in by key only, over the mesh, and pass NetBird's posture checks.
- **A new or changed admin device:** `just netbird-apply`, then deploy. Until then the device is penalised like any other source, never locked out harder than before.
- **OpenWrt devices** (gruffi, chummi, the APs, the switches): `openwrt/sshd-admin-exempt.sh` writes the same line into the sshd drop-ins from `openwrt/*/gen-files.sh`, with the mesh addresses from `admin-peers.json` plus gusto's LAN address from `inventory.json`. A device gets it with its next image build (gruffi also live since 2026-12-12). Over the mesh it only works on gruffi and chummi, which are NetBird peers themselves: the APs and switches see mesh traffic masqueraded by the routing peer (gruffi or ursalia), so there the exemption covers the LAN only. The routing peers' addresses stay out of the list on purpose, or everyone coming in over the mesh would be exempt.

### sshd: user CA for the agent's certificates

`modules/ssh-user-ca.nix` (imported by `modules/ssh.nix`, [admin/nixlab#1962](https://github.com/admin/nixlab/issues/1962), spec [#1960](https://github.com/admin/nixlab/issues/1960)) lets the NixOS hosts trust the lab's SSH user CA. The option `lab.ssh.userCA.keyFiles` lists the CA public keys (a second line replaces a CA without a gap). **Empty, it changes nothing**; the real keys (`hosts/gusto/ssh/yubikey/lab-user-ca-s.pub` of the primary YubiKey and `lab-user-ca-r.pub` of the backup) are set for every NixOS host in `profiles/common.nix`, not in the module.

With a CA set, sshd gets `TrustedUserCAKeys`, `ExposeAuthInfo` and `AuthorizedPrincipalsFile /etc/ssh/authorized_principals.d/%u`. Only two users have such a file, so a certificate works for nobody else:

| Principal | Logs in as | Forced command |
| --- | --- | --- |
| `agent-read` | `agent` (unprivileged) | `lab-agent-read`: `version`, `failed`, `active <unit>`, `journal <unit>` (units from `lab.ssh.userCA.readJournalUnits`, an allowlist); plain words only |
| `agent-root@<host>` | `root`, only on the mesh address | `lab-agent-root`: logs, then runs the command as `$SHELL -c` would, so `nix copy`, `nixos-rebuild --target-host` and `just try` work |

Both wrappers write one JSON line per request to the journal (`journalctl -t lab-agent-read` / `-t lab-agent-root`): `{"v":1,"keyid":…,"serial":…,"command":…,"verdict":…}`; if the line cannot be written, nothing runs. sshd's own login line carries key ID and serial too. The per-host keys stay as they are. A principal names one host, so a root certificate for another host is refused. Test: `just test-vm ssh-user-ca` (software CA; expired, foreign-principal and other-host certificates are refused).

**Validity limit:** sshd itself does not limit how long a certificate is valid, so both wrappers read the validity from the certificate and refuse (and log `refused-lifetime`) anything valid longer than `lab.ssh.userCA.maxValiditySeconds` (default 3600) or without an end. There is no revocation list; a certificate ends by expiry.

**Dashboard:** `hosts/grammi/dashboards/agent-certificates.json` (Homelab / Agent SSH certificates, [admin/nixlab#1965](https://github.com/admin/nixlab/issues/1965)) reads the wrappers' JSON lines (journal tags `lab-agent-read` and `lab-agent-root`) and sshd's login lines from VictoriaLogs: certificate logins, root certificate logins, commands and refusals per host and key ID. No new shipper: the lines come with each host's journal. `tests/agent-certificates-dashboard.nix` runs the panels' queries against sample lines.

**Notice on root logins:** every root certificate login sends a push message (alert `AgentRootCertLogin`, phone only, never an issue, not held back by the night or the upgrade window). A root login from an address other than gusto's mesh address (`terraform/netbird/admin-peers.json`) also opens an alert issue (`AgentRootCertLoginUnexpectedSource`). Rules: `hosts/grammi/alerting/agent-certificates.nix`, tested against sample log lines in `tests/agent-certificates-dashboard.nix`. Issued certificates are counted by `lab-cert` on gusto ([30-minute SSH certificates](#30-minute-ssh-certificates-for-the-agent)) and shown on the dashboard.

### Certificates: deSEC tokens and CAA

Every host gets its certificates via DNS-01 with a deSEC token of its own (`terraform/desec-tokens`). Since 2026-11-15 each token may only write the `_acme-challenge` TXT records of its own host's names (`acme-names.json`, derived from `security.acme.certs` by `just desec-names`), nothing else; the VM tokens are also pinned to the host's public address (`lib/public-addresses.json`, from the hosts' `lab.publicAddress` by `just public-addresses`). No token can get a certificate for another host's name or a wildcard. The two tokens that cannot be pinned to an address (ursalia, zorlock on the home line) also expire after 365 days (`max_age`, nixlab#359): the alert DesecTokenExpiring warns 30 days ahead, `just desec-key <host>` renews, and `terraform/desec-tokens/acme-expiry.json` (written by `just desec-expiry`) carries the date to grammi.

CAA on top (zummi since 2026-11-15, every other name since 2026-11-20, admin/nixlab#411; generated since 2026-12-05, admin/nixlab#839): every name the lab gets a certificate for may only be issued by Let's Encrypt, to the account of the client that gets it, with that client's validation method (RFC 8657 `accounturi` + `validationmethods`). Even with a token that may write a name's `_acme-challenge` record, a certificate needs the account key; a foreign account that can repoint an address gets nothing either.

Let's Encrypt looks for CAA at the name, follows a CNAME, and if it finds nothing there climbs towards the apex. So a record sits where that lookup ends. The records are generated: every client in `services.acmeCaa.clients` declares its names, its method and the account it is pinned to (`pinnedAccount`, next to the client in the host's configuration); `modules/dns-caa.nix` hands them to the dnscontrol input, which follows each name's CNAMEs (wildcards included) among the generated records and merges the clients of every name that ends at the same place into one RRset (`dns/generated.js`). The flake check `dnsconfig` fails when a record written by hand in `dns/dnsconfig.js` would move one of these places. Today that gives:

| Record at | Covers | Allowed (account, method) |
|---|---|---|
| `netbird-proxy.homelab.example` | every name that CNAMEs to `netbird-proxy` (the NetBird reverse proxy's services: `paperless`, `doku`, `fotos`, `mqtt`, `grist`, …) | NetBird proxy `3880222517` tls-alpn-01; ursalia `3915581512` dns-01 (`doku`, `paperless`, `fotos` in the mesh); aldrin `3616075631` dns-01 (`doku`); Home Assistant's add-on `3887858217` dns-01 (`mqtt`) |
| `grammi.homelab.example` | grammi, `mesh`, `*.proxy` | grammi `3632644011` dns-01 (no service uses a `<name>.proxy` name; one that does lists it in `proxy-names.json`, and the proxy's account follows) |
| `aldrin.homelab.example` | aldrin, `cloud`, `s3.aldrin` | aldrin `3616075631` dns-01 |
| `zummi.homelab.example` | zummi, `auth` | zummi `3599937201` dns-01 |
| apex `short.homelab.example` | the whole zone | aldrin `3616075631` dns-01 |
| the name itself | names without a public address: `garage-ui` (aldrin), `debug-upload` (grammi lego), `intruvia` (grammi lego), `acme` (dns01proxy `3887855907`, plus its staging account `356071063`), `homeassistant` (the add-on `3887858217`), `dns`, `healthlog` (ursalia), `ollama` (zorlock's Caddy `3964019482`, plus its staging account `366412493`), `gruffi`, `gruffi.peer` (acme.sh on gruffi `4077663431`, plus its staging account `383635894`) | the one client of that name, dns-01 |

The records at `proxy` are a union: a name there can be issued to any of the four accounts. That is still narrow, because each dns-01 account can only answer for the names its deSEC token may write (lego per host, the add-on via dns01proxy's `allow_domains`), and the proxy's account only via tls-alpn-01 on grammi's address.

What stays open: the apex of `homelab.example` (`issue "letsencrypt.org"`), for names outside the lab whose accounts are not ours – the apex server, `home` (Nabu Casa, which falls back to our apex through its CNAME) – and `personal.example`/`family.example`, where no service has a certificate.

- **Caddy's staging account is allowed at `acme`:** after a failed order (deSEC propagation, see `modules/acme.nix`) Caddy retries against Let's Encrypt staging and returns to production only once staging succeeds. With staging refused by CAA, one failed attempt blocked the renewal for good (forced renewal, 2026-11-20). Staging certificates are trusted nowhere. Both accounts are in grammi's backup and in the check (`dns01proxy`, `dns01proxy-staging`). The same holds for zorlock's Caddy at `ollama` since 2026-11-20: both accounts pinned, in zorlock's restic backup and in its check ([macOS hosts](#zorlock-backup-and-certificate), admin/nixlab#516).
- **ECDSA P-384 keys** (since 2026-12-06, admin/nixlab#857, a stopgap until post-quantum certificates exist): lego gets `--key-type ec384` through `extraLegoFlags` (`modules/acme.nix`). `security.acme.defaults.keyType` stays at its default on purpose: it is part of the account directory name, so changing it would register new accounts, which CAA refuses. The same key type is set for both Caddys (zorlock, dns01proxy) and gruffi's acme.sh. Exception: the NetBird proxy's certificates stay P-256, its library (`autocert`) has no option ([golang/go#83663](https://github.com/golang/go/issues/83663)). Account keys keep their type.
- **No wildcards:** `issuewild ";"` at the apex of all four zones; nothing in the lab uses one.
- **A new account breaks the renewal:** every client keeps its account in a state directory – lego under `/var/lib/acme/.lego/accounts` (the directory depends on email, key type and server: a changed `security.acme.defaults.email` registers a new account), Caddy under its data directory, the NetBird proxy as `acme_account+key` in its certificate cache. A new account (lost state, changed email) is refused by CAA. Change the client's `pinnedAccount` (or `accountUri`), `just dns-gen` and `just dns-push` first, then let the client register.
- **A new host has no account yet:** lego registers it with the first order, so there is nothing to pin before the install. The client is set to `pendingFirstOrder = true` (`modules/acme-caa-options.nix`): its names get no record yet, the zone's plain `letsencrypt.org` record lets the first order through, and every evaluation warns. After the first order: the URI from `account.json` (`registration.uri`, with lego 5 `registration.accountURL`) into `pinnedAccount`, `just dns-gen` and `just dns-push`, drop the flag. First used for sunni (admin/nixlab#853).
- **Accounts are in the backups:** `services.acmeCaa.clients` (`modules/acme-caa.nix`) names each client's account paths; every host adds `config.services.acmeCaa.backupPaths` to its restic job. aldrin's backup is on aldrin itself (admin/nixlab#22): it helps against a wiped directory, not a lost host.
- **The check:** `acme-caa-check`, hourly on every host with a client, resolves the CAA records that apply to each of the client's names (CNAME, climbing) and compares them with the account in use – from lego's `account.json`, Caddy's account file, for the NetBird proxy derived from its key (a `newAccount` request with `onlyReturnExisting`; autocert stores no URI). Metrics `nixlab_acme_caa_allowed`, `nixlab_acme_caa_pinned`, `nixlab_acme_account_info`; alerts `AcmeCaaRefusesAccount` (the next renewal would fail), `AcmeCaaNotPinned` (a name falls back to an open record – e.g. a new mesh-only name without its own record), `AcmeCaaCheckFailing`, `AcmeCaaCheckStale`. Grafana "Homelab / Hosts Overview", below the certificate expiry: "CAA pin check" (counts), "CAA per name" (allowed, pinned, lookup per host, client and name) and "ACME accounts (CAA pin check)" (account and method per client, time since the last check; admin/nixlab#523). Home Assistant's account is not on a lab host; its URI is set in `hosts/grammi/dns01proxy.nix` and checked against DNS only.
- **A new name:** nothing by hand. A certificate name of a client (lego takes `security.acme.certs`) gets its pin with `just dns-gen` – at the end of its CNAME chain, or at the name itself when it has no public record; push it before the first order, until then `AcmeCaaNotPinned` reports it.
- **Clients without an email are intentional:** dns01proxy (Caddy) and the NetBird proxy on grammi registered their accounts without one. Let's Encrypt no longer sends expiry mails; expiry is watched by the certificate exporter (`modules/metrics.nix`), and adding an email would create new accounts.
- **Tokens that can still write CAA:** `DNSControl` (workstation, sops) and the Tofu bootstrap token (`OpenTofu API-Key Management`), which may manage tokens and so effectively has full access (sops, `terraform/desec-tokens/secrets.yaml`). Both are left as they are on purpose.

### Pocket ID → NetBird: group sync

Who is in which person group lives in Pocket ID only (`terraform/netbird/people.tf`). Until 2026-11-01 a change reached NetBird – and with it the reverse proxy's SSO group checks – only with the next `just netbird-apply`. Since then a timer on grammi reconciles every minute (`hosts/grammi/netbird-group-sync.nix`): for every person in `local.people` it sets `auto_groups` and `is_blocked` exactly as `netbird_user.person` computes them (person groups in Tofu's order, disabled in Pocket ID = blocked in NetBird), so the next plan shows no drift for them. Other groups in `auto_groups` stay untouched. Someone in neither `homelab` nor `homelab_admins` in Pocket ID is left alone and the run fails (the same check as Tofu's precondition). Every change is a line in the journal (`member: +home-lan`); right now instead of within a minute: `just netbird-group-sync`.

Decided 2026-11-01 (1b) over an unattended `tofu apply` (applies everything, the state lives on the workstation) and over drift detection alone. NetBird's own JWT group sync stays off (reasons in the header of `people.tf`). A SCIM receiver that Pocket ID pushes changes to right away is noted for later.

**Credentials**, each in a sops file of its own so either can be renewed alone:

- **NetBird:** token of the service user `group-sync` (`terraform/netbird/group-sync.tf`), role admin – NetBird 0.81 allows nothing narrower for updating users (`network_admin` may only read them). Whoever owns grammi owns NetBird's database anyway. Store: `just netbird-group-sync-token`, renew yearly: `just netbird-group-sync-token renew`.
- **Pocket ID:** API key of the dedicated admin user `netbird-group-sync` (no passkey, only for this key; shows up separately in the audit log, disabling the user locks the key at once). Pocket ID 2.19.2 cannot scope API keys: the key can do anything an admin can. It is fenced in on zummi: from grammi's mesh addresses nginx lets through only `GET` on the user list, single users and the key's own key list (`$pocketid_sync_allowed`); any other request with an API key is 403, from grammi and from the internet alike, so the key cannot change its own account either. Fully usable, the key would only be from the admin devices, and zummi refuses to build should grammi's addresses ever appear among them. That is why the sync reaches Pocket ID at zummi's mesh name (TLS still for `auth.homelab.example`). Creating the key: log in as `netbird-group-sync` with a login code from the admin UI, create the API key "netbird-group-sync" valid for a year, delete that user's old keys, then `just netbird-group-sync-pocketid-key`.

Then commit and deploy grammi each time. **Alerts** (`hosts/grammi/alerting/identity.nix`): NetbirdGroupSyncStale (an hour without a clean run), SyncCredentialExpiring (token or key expire in less than 30 days), PersonNotManaged (someone is in `homelab`/`homelab_admins` in Pocket ID but not in `people.tf`); every failed run also trips UnitFailed.

- A new person: after `just netbird-apply` commit the new `terraform/netbird/group-sync.json` and deploy grammi.
- `group-sync.json` also holds grammi's mesh addresses; when they change (new v6 address), deploy zummi.

### Paperless: from outside, share links (public) and the app (SSO)

In the mesh `paperless.homelab.example` resolves straight to ursalia through the NetBird zone (full app, Pocket ID login).

**Aliases:** `dokumente` (the name until December 2026) and `documents` only redirect to `paperless`, path and query kept, in the mesh and from outside, where they have no login of their own. Share links sent under the old name keep working. Apps and API clients need `paperless` itself: a redirect loses uploads and usually the token.

**From outside** `paperless` is a CNAME to the reverse proxy. Its service `paperless` has three targets, both a listener on ursalia (port 8092, mesh only, HTTP through the tunnel), told apart by path (`access_action`, NetBird 0.81 and later):

- **`/share/`, without any login**, for third parties with a share link: `share/<slug>` only (documents and bundles, both paperless' `SharedLinkView`), 404 otherwise. An expired or unknown link makes paperless redirect to its login page; the listener catches that redirect and answers with a short note.
- **`/admin/`, blocked** (403): paperless' regular login is disabled, but the break-glass `admin` signs in at `/admin/login/`, which every SSO user could otherwise reach from outside. It stays available in the mesh.
- **everything else, SSO** via Pocket ID (groups `paperless-users`/`paperless-admins`): the full app including paperless-gpt, as in the mesh. Paperless' own Pocket ID login still follows, usually without a prompt.

| Who | Path | Result |
| --- | --- | --- |
| Outside, no login | reverse proxy (grammi) → ursalia:8092 | `/share/<slug>` only; any other path goes to SSO |
| Outside with SSO | reverse proxy (grammi) → ursalia:8092 | full app |
| In the mesh | straight to ursalia:443 | full app |

**How the listener recognises SSO:** by the header `X-NetBird-User`. The proxy deletes whatever the client sends under that name on every request – on the public path too – and sets it to the email address for SSO sessions only (`stampNetBirdIdentity` in NetBird, checked with 0.81.0; a spoofed header on the public path tested stripped with 0.82.0 – check again on NetBird updates). The header only picks the paths, it logs nobody in: paperless still asks for its own login. A mesh peer sending the header straight to port 8092 gets nothing it would not get on 443 anyway.

**Why the same name:** paperless builds a share link from the origin of the UI. A link `https://paperless.homelab.example/share/<slug>` therefore works for third parties without rewriting – whether created in the mesh or via SSO. Paperless has no setting for a separate share-link URL (upstream declined one, [paperless-ngx#14251](https://github.com/paperless-ngx/paperless-ngx/pull/14251)).

**Two filters:** the proxy lets only `/share/` through without a login (literal, case-sensitive prefix: `/share` without the slash and `/SHARE/` go to SSO; traversal is rejected). Behind it, ursalia's listener serves nothing but `share/<slug>` to a request without `X-NetBird-User`. Either one alone would keep the app closed.

**Terraform provider:** the registry release knows no `access_action` yet. `pkgs/terraform-provider-netbird.nix` builds it from upstream PR #215 plus a patch with `access_action` and PR #264 (two targets on one peer), both by Sebastien Baillet; it goes away with the first release that contains them.

**What this deliberately accepts:**

- Whoever has a link gets the document, with no second hurdle – like Immich's shared links (`fotos`). The 50-character slug is the secret. So create shares in paperless with an expiry date and delete them once they are no longer needed.
- Telling the paths apart in the listener rests on a behaviour of the proxy, not on a documented interface.
- CrowdSec sees no requests to the app or the share links (TCP passthrough, no HTTP log on grammi), as with every proxy name; the proxy's IP/geo/CrowdSec rules and paperless' login remain.
- ursalia's nginx logs the proxy's mesh address as the client, not the visitor's (no `realip`: it would rewrite the address before `allow`/`deny`).

### Grafana: public dashboards through `dash`

Since 2026-10-23 dashboards can be shared outside ("Share externally", "public dashboards" in Grafana). Only the Grafana role Admin may do that; the SSO login grants it to the Pocket ID group `grafana_admins` (a group just for this, `terraform/netbird/people.tf`; members are kept in Pocket ID and count from the next Grafana login). Everyone else is Viewer since #306: dashboards yes, Explore no – Explore would mean arbitrary queries against every host's journal. For the same reason `victoriametrics.homelab.example` and `victorialogs.homelab.example` (the vmui of VictoriaMetrics and VictoriaLogs, no auth of their own) only admit `homelab_admins`. The Viewer role hides Explore but is no hard barrier: Grafana OSS has no datasource permissions, so a Viewer can still send queries to `/api/ds/query`; the real gate is the proxy group of `grafana`.

**The path:** `grafana.homelab.example` has three kinds of path (per target, `access_action`, see [Publish a new service](#publish-a-new-service)): `/public-dashboards/`, `/api/public/` and `/public/` (assets) go through **without a login** and, in Traefik, through the AppSec WAF; `/metrics` (Grafana's own Prometheus endpoint, open by default – VictoriaMetrics scrapes it on loopback) is blocked with a 403; everything else goes to the SSO login. Until 2026-11-20 a name of its own, `dash.homelab.example`, carried the public paths; its links are gone. The proxy's bypass is what lets anonymous visitors in, Traefik's WAF router is what inspects them.

| Who | Path | Result |
| --- | --- | --- |
| Anyone with the link | reverse proxy → Traefik `apps` (host `grafana`, public paths) → Grafana | the shared dashboard only, read-only |
| SSO | `grafana.homelab.example` | dashboards; Explore and sharing for `grafana_admins` only |

**Passing a link on:** Grafana builds it from `root_url`, so it reads `https://grafana.homelab.example/public-dashboards/<token>`, and that is the link guests open – no host swap since 2026-11-20. The list of all shares is on the dashboard "Homelab / Shared dashboards" (`hosts/grammi/grafana-shares.nix`). It has two sources, joined on the dashboard's uid: a timer on grammi asks Grafana's API every 10 seconds and writes each share with its title, state and the template variables it uses as the metric `grafana_public_dashboard_info`; the link itself comes live from the same API through the datasource "Grafana API" (Infinity plugin) whenever the dashboard is opened. Both read as the service account "public-shares" (role Viewer), whose token `just grafana-shares-token` creates over SSH on grammi and writes straight into `hosts/grammi/grafana-shares.yaml`; neither needs the admin password (#407), and the datasource may reach only the list endpoint. Every dashboard links to the list at the top right ("Share externally"). The column "Manage" opens the dashboard's share dialog for pausing and revoking – a switch right in the table is not possible, since Grafana lets panel actions call its own API only with POST/PUT and pausing needs PATCH.

**Accepted on purpose:**

- The token in the link is the only secret, no PIN in front. A public dashboard is read-only and can be paused or deleted in Grafana at any time.
- Everyone who can open Grafana sees the links of active and paused shares in the list – they are meant to be passed on. The tokens stay out of VictoriaMetrics, though, which would keep them 12 months past a revoke, and a paused share's token works again once resumed (#408). Every share up to 2026-11-20 was revoked when this changed; the dead tokens in the old series expire with the retention. For a link that must stop working for good, **revoke** the share instead of pausing it.
- Grafana does share dashboards with template variables, but panels using one (e.g. `$job` in Hosts Overview) stay empty for guests; those need a copy without variables. The column "Variables" in "Homelab / Shared dashboards" shows which share is affected. Every panel also needs its datasource's uid, which is why the uids are pinned in provisioning and named in every dashboard (`hosts/grammi/grafana.nix`).
- As with every proxy name, CrowdSec on grammi only sees what Traefik logs on the `apps` entrypoint, not the TLS part in front of it.

### MQTT from outside: TLS passthrough to Home Assistant

`mqtt.homelab.example:8883` is the Mosquitto add-on on Home Assistant, for MQTT devices that are also used away from home (AWTRIX NG on an Ulanzi TC002). Same name, port and certificate everywhere, so a device is configured once:

| Where | Path |
| --- | --- |
| At home | the home router (Flint 4) answers `mqtt.homelab.example` with HA's LAN address (local DNS entry) → HA:8883 directly, also without internet |
| Outside | public CNAME to the reverse proxy → `netbird-proxy` on grammi, port 8883 → through the mesh to HA:8883 |

**HA is a NetBird peer** (NetBird add-on, `terraform/netbird/home-assistant.tf`), in a group of its own `home-assistant` – not in `servers`, so it reaches exactly two things and nothing reaches it but the proxy. NetBird's DNS management is off for that group: HA keeps the home LAN's resolver, AdGuard on ursalia, with the home router (Flint 4, gruffi) behind it for the local names (conditional forwarding, `hosts/ursalia/adguardhome.nix`), so it also resolves when the internet is gone.

**TLS ends in Mosquitto, not at the proxy.** The service `mqtt` (`terraform/netbird/reverse-proxy.tf`) runs in L4 mode `tls` with the peer HA as its target: the proxy reads only the SNI and passes the connection through untouched. For an L4 service with a port of its own the proxy binds that port itself on all addresses (only 127.0.0.1 has to send a PROXY header there); grammi's firewall opens 8883 in `hosts/grammi/netbird-proxy.nix`.

**Rate limit instead of a login** (nixlab#309). L4 has no SSO, so Mosquitto's own users are the gate – and Mosquitto sees the proxy's mesh address for every outside connection, CrowdSec sees nothing of the passthrough. The only place that knows the real source is grammi's kernel: the nftables table `mqtt-ratelimit` (same file) lets each source (IPv4 address, IPv6 /64) open 20 new connections at once and then 4 a minute, and drops the rest; established connections are never touched. A device reconnecting after a power cut (AWTRIX: about 5 attempts in 70 s) stays well below. Dropped and accepted connections are counted (`nixlab_mqtt_ratelimit_packets_total`, dashboard *Homelab / MQTT edge*), and the alert `MqttConnectionFlood` fires above 50 drops in 15 minutes. Client certificates are not an option: the AWTRIX clock logs in with a user name and password only and cannot present one (nixlab#347). An ACL per user was meant to be the second layer; it is not enforced at the moment, see below.

**As of 2026-12-11: in place, but not enforced.** Since version 7 (Mosquitto 2.1) the add-on ignores the ACL file: its login plugin go-auth allows every logged-in user everything before Mosquitto asks the file ([app-mosquitto#5](https://github.com/home-assistant/app-mosquitto/issues/5), fix open in [app-mosquitto#6](https://github.com/home-assistant/app-mosquitto/pull/6)). Verified: a clock logged in as `Awtrix` could read a topic the file does not allow it. Until the fix, every login has full access, including every Home Assistant user, also from outside through 8883.

**ACL per user** (nixlab#347, decision of 2026-12-09). A guessed login should reach as little as possible, so Mosquitto gets an ACL file. The files live on the HA host, not in this repo; the add-on reads them through its `customize` folder:

- Add-on option `customize.active: true`, and in `/share/mosquitto/acl.conf` the line `acl_file /share/mosquitto/accesscontrollist`.
- In `/share/mosquitto/accesscontrollist`, `addons`, `homeassistant` and `HomeAssistant` get `readwrite #` (Home Assistant itself logs in as `HomeAssistant`, case matters; `homeassistant` and `addons` are the add-on's system users). Zigbee2MQTT, X-Sense and Allarise get their own prefix and `homeassistant/#` for discovery; the AWTRIX user gets only what the clocks use (example below):
  - `readwrite <prefix>/#` for each clock: commands, state and availability. The prefixes are in the inventory (service `awtrix-clocks`). One line per clock: in MQTT a `+` has to be a whole topic level, `awtrix_ng_+` matches nothing.
  - `read awair/#`: the "Awair" app on the clocks subscribes to `awair/<room>/…`, a Home Assistant automation publishes the values.
  - `write homeassistant/device/<uid>/config` for each clock: this is how it announces itself to Home Assistant through discovery. The uid is the MAC address without colons. Remaining risk: whoever has the password can use these topics to create entities of their own in Home Assistant, including ones that make Home Assistant publish to other topics.
- **Every further user needs an entry** once the ACL is enforced, or it loses all access. The list below is every login that connected from 2026-12-02 to 2026-12-11, plus Allarise. The Home Assistant users do not use MQTT and have no entry.
- Later step: one user per clock instead of the shared `Awtrix`, each limited to its own prefix.

```
user addons
topic readwrite #

user homeassistant
topic readwrite #

user HomeAssistant
topic readwrite #

user Zigbee2MQTT
topic readwrite zigbee2mqtt/#
topic readwrite homeassistant/#

user X-Sense
topic readwrite xsense/#
topic readwrite homeassistant/#

user Allarise_iPhone-example
topic readwrite allarise/#
topic readwrite homeassistant/#

user Awtrix
topic readwrite awtrix_ng_arbeitszimmer/#
topic readwrite awtrix_ng_kueche/#
topic readwrite awtrix_ng_schlafzimmer/#
topic read awair/#
topic write homeassistant/device/ccc4b2c7e819/config
topic write homeassistant/device/c4dee2d671ac/config
topic write homeassistant/device/c4dee2dd2948/config
```

The file applies to every listener (1883 at home, 8883 from outside). `accesscontrollist` has mode `600`, otherwise Mosquitto warns. All clients stayed connected when it was switched on on 2026-12-11; Allarise was not among them. After an add-on update with the fix the ACL takes effect without further steps. Then check that the clocks, Zigbee and X-Sense work and that `Awtrix` can no longer read a topic outside its list.

**The certificate** covers `homeassistant.homelab.example` and `mqtt.homelab.example`. HA's Let's Encrypt add-on gets it via DNS-01 – but without a deSEC token of its own (it could not be pinned to an address, the home address changes). It asks dns01proxy on grammi instead (`hosts/grammi/dns01proxy.nix`, provider `dns-httpreq`), at `https://acme.homelab.example:8446`:

- The port is open only on the mesh, and the policy `home-assistant-acme` lets only HA reach it. HA resolves the name through AdGuard on ursalia, which passes it on to the home router (Flint 4; conditional forwarding, `hosts/ursalia/adguardhome.nix`) (local entry to grammi's mesh address, `tofu output acme_proxy_address`), every other peer through the NetBird zone.
- The proxy writes the TXT records with grammi's address-pinned token. HA's account (password in the add-on, bcrypt hash in `hosts/grammi/dns01proxy.yaml`, `just dns01proxy-key-homeassistant`) may only answer challenges for the two names above.
- dns01proxy serves HTTPS itself and fetches its own certificate for `acme.homelab.example` the same way.
- shelly-cert-push (nixlab#386) has an account of its own, `shelly`, for the Let's Encrypt certificate of a Shelly power strip (`shelly-strip-dg-hobbyraum.homelab.example`, a neutral name: the certificate lands in the CT logs; issued 2026-12-11, valid until 2027-03-11, its ACME account is pinned in CAA as the client `shelly`). It runs on ursalia, so the policy `shelly-runner-acme` (group `shelly-runner`, `terraform/netbird/shelly-cert-push.tf`) lets only ursalia reach the proxy, and a rule on gruffi lets ursalia reach that one strip on ports 80 and 443. Hash in `hosts/grammi/dns01proxy-shelly.yaml`, password in a file for the runner (`just dns01proxy-key-shelly <file>`). Renewal is automatic: ursalia runs the NixOS module `services.shelly-cert-push` (`hosts/ursalia/shelly-cert-push.nix`) as a hardened systemd unit from a daily timer and renews when less than 30 days remain. Its password is in sops there (`hosts/ursalia/shelly-cert-push.yaml`, `just shelly-cert-push-password <file>`, the same password as above), the ACME account in `/var/lib/private/shelly-cert-push/` (the CAA pin comes from it; do not delete). Its metrics go to its own textfile writer directory and are alerted on from grammi (ShellyCertPush*, ShellyCertExpiring, #1158).

**The two local DNS entries** are `domain` entries in dnsmasq on gruffi, set by hand over SSH (`uci add dhcp domain`, then `name` and `ip`, `uci commit dhcp`, restart dnsmasq). The "Hostnames" page is missing from GL.iNet's LuCI (404 on `view/network/hosts.js`):

| Name | Address | Why |
| --- | --- | --- |
| `mqtt.homelab.example` | 198.51.100.168 (HA's LAN address) | MQTT stays in the home network and works without internet |
| `acme.homelab.example` | 192.0.2.122 (grammi's mesh address, `tofu output acme_proxy_address`) | HA reaches dns01proxy; NetBird does not manage HA's DNS |

If HA's address or grammi's mesh address changes (new lease, NetBird re-registration), the entry has to follow by hand.

The add-on does not renew by itself: an HA automation starts it daily and restarts Mosquitto weekly, so the renewed certificate gets loaded.

**What this deliberately accepts:**

- No login at the proxy – L4 has none. Mosquitto's own users are the only gate, and that includes every login the add-on accepts (its own list and Home Assistant users).
- Mosquitto sees the proxy's mesh address as the sender of every outside connection (the add-on cannot take a PROXY header), so neither HA nor CrowdSec can block a single client by address. The proxy can filter by country or address range (`access_restrictions`), not set for now.
- Certificate renewal needs grammi and the mesh – with 30 days of slack before expiry.
- A device that restarts while the internet is down needs the time from somewhere other than the internet to check the certificate.

Next: [Site gateway: Remote](#site-gateway-remote).

## Site gateway: Remote

The remote site (a club whose Omada network is looked after from here) is connected to the lab through **gw-remote**: a NixOS container on aldrin that is the OpenVPN server for the site's router and, in the mesh, the routing peer into its four VLANs. Only the admin device reaches the devices there, nothing behind the router reaches the lab. Click a box to jump to its section.

### Architecture

<figure class="nx-diagram">
<svg viewBox="0 0 680 490" role="img" aria-labelledby="gw-remote-title gw-remote-desc" xmlns="http://www.w3.org/2000/svg">
<title id="gw-remote-title">The remote site through gw-remote</title>
<desc id="gw-remote-desc">gusto reaches the container gw-remote on aldrin over NetBird. The ER7206 at the remote site opens two OpenVPN tunnels to it, one per uplink. Other peers have no access, from the site only replies come back.</desc>
<style>
.nx-t { font-size: 14px; font-weight: 500; fill: #1f1e1d; }
.nx-s { font-size: 12px; fill: #6b6965; }
.nx-line { stroke: #b4b2a9; stroke-width: 0.75; fill: none; }
.nx-frame { fill: none; stroke: #b4b2a9; stroke-width: 0.75; stroke-dasharray: 4 4; }
.nx-box { fill: #fbfaf7; stroke: #b4b2a9; stroke-width: 0.75; }
.nx-gray rect { fill: #f1efe8; stroke: #5f5e5a; stroke-width: 0.75; }
.nx-gray .nx-t { fill: #444441; } .nx-gray .nx-s { fill: #5f5e5a; }
.nx-purple rect { fill: #eeedfe; stroke: #534ab7; stroke-width: 0.75; }
.nx-purple .nx-t { fill: #3c3489; } .nx-purple .nx-s { fill: #534ab7; }
.nx-coral rect { fill: #faece7; stroke: #993c1d; stroke-width: 0.75; }
.nx-coral .nx-t { fill: #712b13; } .nx-coral .nx-s { fill: #993c1d; }
</style>
<g class="nx-gray"><rect x="40" y="60" width="120" height="56" rx="8"/><text class="nx-t" x="100" y="83" text-anchor="middle">grammi</text><text class="nx-s" x="100" y="102" text-anchor="middle">NetBird mgmt</text></g>
<a href="#access"><g class="nx-purple"><rect x="40" y="158" width="120" height="56" rx="8"/><text class="nx-t" x="100" y="181" text-anchor="middle">gusto</text><text class="nx-s" x="100" y="200" text-anchor="middle">MacBook, mesh</text></g></a>
<a href="#access"><g class="nx-gray"><rect x="40" y="290" width="120" height="56" rx="8"/><text class="nx-t" x="100" y="313" text-anchor="middle">Other peers</text><text class="nx-s" x="100" y="332" text-anchor="middle">no policy</text></g></a>
<rect class="nx-frame" x="190" y="60" width="260" height="380" rx="16"/>
<text class="nx-t" x="210" y="88">aldrin</text><text class="nx-s" x="210" y="106">Realtox DUS, static IPv4</text>
<rect class="nx-box" x="210" y="120" width="220" height="300" rx="12"/>
<text class="nx-t" x="225" y="144">gw-remote (container)</text>
<a href="#access"><g class="nx-purple"><rect x="230" y="158" width="180" height="56" rx="8"/><text class="nx-t" x="320" y="181" text-anchor="middle">NetBird router</text><text class="nx-s" x="320" y="200" text-anchor="middle">policy: gusto only</text></g></a>
<a href="#isolation"><g class="nx-gray"><rect x="230" y="224" width="180" height="56" rx="8"/><text class="nx-t" x="320" y="247" text-anchor="middle">nftables</text><text class="nx-s" x="320" y="266" text-anchor="middle">from the site: replies only</text></g></a>
<a href="#failover"><g class="nx-coral"><rect x="230" y="290" width="180" height="56" rx="8"/><text class="nx-t" x="320" y="313" text-anchor="middle">tun-remote-uplink1</text><text class="nx-s" x="320" y="332" text-anchor="middle">udp/1194</text></g></a>
<a href="#failover"><g class="nx-coral"><rect x="230" y="356" width="180" height="56" rx="8"/><text class="nx-t" x="320" y="379" text-anchor="middle">tun-remote-uplink2</text><text class="nx-s" x="320" y="398" text-anchor="middle">udp/1195</text></g></a>
<rect class="nx-frame" x="475" y="60" width="165" height="360" rx="16"/>
<text class="nx-t" x="490" y="88">Remote site</text>
<g class="nx-coral"><rect x="485" y="100" width="145" height="56" rx="8"/><text class="nx-t" x="557" y="123" text-anchor="middle">LAN</text><text class="nx-s" x="557" y="142" text-anchor="middle">VLANs 1, 79, 80, 81</text></g>
<line class="nx-line" x1="557" y1="156" x2="557" y2="176"/>
<a href="#profiles"><g class="nx-coral"><rect x="485" y="176" width="145" height="56" rx="8"/><text class="nx-t" x="557" y="199" text-anchor="middle">ER7206</text><text class="nx-s" x="557" y="218" text-anchor="middle">OpenVPN client 2.3.8</text></g></a>
<g class="nx-coral"><rect x="485" y="296" width="122" height="44" rx="8"/><text class="nx-t" x="546" y="323" text-anchor="middle">SFP WAN</text></g>
<g class="nx-coral"><rect x="485" y="362" width="122" height="44" rx="8"/><text class="nx-t" x="546" y="389" text-anchor="middle">WAN (CGNAT)</text></g>
<path class="nx-line" d="M622 232 L622 384 L609 384"/>
<path class="nx-line" d="M622 318 L609 318"/>
<line x1="160" y1="186" x2="227" y2="186" stroke="#7F77DD" stroke-width="1.5"/><path d="M222 182 L228 186 L222 190" stroke="#7F77DD" stroke-width="1.5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
<line x1="485" y1="318" x2="413" y2="318" stroke="#D85A30" stroke-width="1.5"/><path d="M418 314 L412 318 L418 322" stroke="#D85A30" stroke-width="1.5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
<line x1="485" y1="384" x2="413" y2="384" stroke="#D85A30" stroke-width="1.5" stroke-dasharray="5 4"/><path d="M418 380 L412 384 L418 388" stroke="#D85A30" stroke-width="1.5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>
<line x1="40" y1="462" x2="80" y2="462" stroke="#D85A30" stroke-width="1.5"/>
<text class="nx-s" x="90" y="466">tunnel up, metric 100</text>
<line x1="270" y1="462" x2="310" y2="462" stroke="#D85A30" stroke-width="1.5" stroke-dasharray="5 4"/>
<text class="nx-s" x="320" y="466">standby, metric 200</text>
<text class="nx-s" x="40" y="486">arrow = who opens the connection</text>
</svg>
</figure>

### Who gets in

Only the admin device: the four NetBird policies `remote-*` (`terraform/netbird/remote.tf`, one per VLAN) have `admin-workstations` as their source, that is gusto, and no person group. Every other peer does not even get the route. When gusto is at the site itself, the route goes away (posture check `not-at-remote`) and traffic goes direct.

gw-remote itself is in the group `remote-devices`, not `servers`: it ends tunnels from a network others run, so it reaches only what it is explicitly allowed, grammi's metrics and log ingest (`remote-devices-telemetry`, TCP 8437 – vmauth, write only, as itself), like cuckoosegg.

### Isolation

Nothing from the site gets into the lab. Three layers see to that:

- **A container with a network namespace of its own** on aldrin: `tun-remote-*` and a second `nb-mesh` never meet aldrin's trusted mesh interface. No kernel of its own - the deliberate trade-off against a VM (2026-10-22).
- **nftables in the container** (`hosts/gw-remote/container.nix`): the tunnels are not trusted. New connections into a tunnel only from the admin devices' mesh addresses (`admin-peers.json`), out of a tunnel only replies (`established,related`), nothing at all to the container itself. Masquerade per tunnel: the site only sees gw-remote's tunnel address and needs no route back.
- **nftables on aldrin** (`hosts/aldrin/gw-remote.nix`): the OpenVPN ports are forwarded to the container only from the two uplinks' addresses; the container reaches the internet only, neither aldrin nor its mesh.

No CrowdSec on these ports: its bouncer only hooks input, the ports are forwarded, and community blocklists list CGNAT addresses. The protection is the source filter and `tls-auth`.

Tested 2026-11-02: gusto reaches the devices, ursalia and aldrin do not; from the ER7206, gw-remote, aldrin's end of the container link and mesh addresses get no answer.

### Tunnels and failover

One OpenVPN server per uplink, not one for both clients: with one server both clients would announce the same networks via `iroute`, and OpenVPN rather than the kernel would pick which one gets the traffic - with no clean way back when the active one drops. Two servers are two tun interfaces, and the kernel picks by route metric.

| Uplink | Line at the ER7206 | Port | Interface | Metric |
| --- | --- | --- | --- | --- |
| uplink1 | SFP WAN, Vodafone, static IPv4 | udp/1194 | `tun-remote-uplink1` | 100 |
| uplink2 | WAN, CGNAT | udp/1195 | `tun-remote-uplink2` | 200 |

`client-connect` sets the routes to the VLANs once an uplink's client is connected, `client-disconnect` removes them. OpenVPN runs without root for that, with `CAP_NET_ADMIN` only. The VLANs come from the inventory (networks with `site: "remote"`), ports, transfer nets and metrics from `hosts/gw-remote/site.json`.

`keepalive 2 10`: when an uplink fails, gw-remote notices after 20 s. In the test with the previous `keepalive 10 60` the site was unreachable for exactly 120 s, failing back cost 3 s. Connections opened while uplink2 carried the traffic keep its masquerade address after failback and may break.

### Profiles on the ER7206

The ER7206 (firmware 1.4.3) ships **OpenVPN 2.3.8**. Hence:

- no `tls-crypt`: it silently drops a profile with it - no packet, no log, no session. Hence `tls-auth`.
- no cipher negotiation: the server offers GCM first and falls back to `AES-256-CBC` with `auth SHA256` for it.
- the controller takes only an IP as the server, no name. `just gw-remote-ovpn` writes aldrin's address into the profile.
- the controller's VPN status page stays empty for these clients even while the tunnel is up. gw-remote's metrics show the state.

New profile (needs the workstation key):

```bash
just gw-remote-ovpn uplink1 ~/Downloads/remote-uplink1.ovpn
```

Create it in the controller as a VPN client of type OpenVPN (name `remote_uplink1`, it takes no dashes), mode Certificate, interface SFP WAN (uplink1) or WAN (uplink2), all four VLANs as local networks. Delete the file afterwards. `just gw-remote-pki` creates the CA, the server and the two client certificates; the CA key is thrown away, a new client means a new CA and new profiles.

### Monitoring

gw-remote ships metrics and logs to grammi like every host. On top, per uplink, `nixlab_remote_uplink_connected`, `…_connected_since_timestamp_seconds` and the bytes of the current session (`hosts/gw-remote/uplink-metrics.nix`, from OpenVPN's status file). Alerts: **RemoteUplinkDown** (one uplink disconnected for 30 min - also what an address that left the source filter looks like) and **RemoteSiteUnreachable** (none for 10 min). Dashboard: the "Site tunnels" row in Homelab / NetBird.

### Operations

- **Commands in the container:** `ssh root@aldrin.peer.homelab.example systemd-run -M gw-remote --wait --pipe -q -E PATH=/run/current-system/sw/bin /run/current-system/sw/bin/bash -c '…' </dev/null`. Not `nixos-container run` without a terminal: it stays stopped and keeps the container's init alive (2026-11-02).
- **First deploy:** the NetBird login in the container is deliberately no boot job (`Type=exec`). aldrin brings up its end of the container link only once the container reports it has booted - a waiting login had deadlocked that.
- **uplink2's address changed:** RemoteUplinkDown fires, the new address is in OpenVPN's log or `tcpdump` on aldrin; then adjust `sources.uplink2` in `hosts/aldrin/gw-remote.nix`. Whether the extra single address is still needed gets checked against the logs at the end of November 2026.

### A second gateway: gw-dect

The same pattern carries the mobile DECT/SIP box (`fritz7412-dect`, a FRITZ!Box 7412 with openDECTcell, issue #1762). The box is plugged into any network and dials a plain WireGuard tunnel to **gw-dect**, a container on aldrin (`hosts/aldrin/gw-dect.nix`, `hosts/gw-dect/`, public name `dect.homelab.example`, udp/51830). gw-dect is the tunnel's server and, in the mesh, the routing peer for the box's tunnel address (`terraform/netbird/dect.tf`).

- **Who gets in:** only the admin device, and only SSH and LuCI (TCP 22 and 443). The box reaches nothing in the lab; the container scrapes its node exporter through the tunnel and receives its syslog (UDP 5514), and ships both to grammi.
- **What leaves the tunnel:** nothing except the SIP target and its media ports. They are empty until the open decision (a provider account or a PBX at home) is made; the one place for them is `sip` in `hosts/gw-dect/box.json`, read by the gateway's filter and by the box's routes alike.
- **On the box:** the recipe `openwrt/fritz7412-dect/` (applied by `apply.sh`, also the restore after a sysupgrade) puts the LAN port into an uplink zone with input REJECT and no DHCP server, binds SSH (openssh-server instead of dropbear), LuCI, the exporter and SIP to the tunnel address, and routes only the tunnel network and the SIP target through the tunnel. DNS and NTP stay on the local uplink: the box needs both before the tunnel exists.
- **Monitoring:** `nixlab_dect_tunnel_*` from `wg show` (alert **DectTunnelDown**) and, from openDECTcell's state file, `nixlab_dect_radio_up` and friends (alert **DectRadioDown**).

Next: [Web application firewall](#web-application-firewall).

## Web application firewall

On every host CrowdSec reads the nginx and Traefik access logs and bans addresses that stand out (`modules/crowdsec.nix`). That happens after the fact: the one request carrying an exploit has already reached the service. The WAF (input `crowdsec-waf`, since 2026-10-25) checks each request before the proxy passes it on – with CrowdSec's AppSec component, so the same engine, the same alerts and the same bans. Since #4 (2026-11-16) it runs on every host that has a public front door (nginx on zummi and aldrin, Traefik on grammi) and, for the NetBird proxy's listeners with public paths, on ursalia.

### Layout

| Part | What it does |
| --- | --- |
| AppSec (part of CrowdSec) | evaluates the rules on `127.0.0.1:7422`, raises alerts |
| nginx: OpenResty + Lua bouncer (`crowdsec-lua-bouncer`) | zummi, aldrin, ursalia: sends each request of the listed vhosts to AppSec in the access phase and acts on the answer; OpenResty replaces nginx (same NixOS module, Lua built in) |
| Traefik: CrowdSec plugin (`crowdsec-traefik-plugin`) | grammi: middleware `waf` on the routers that list it, loaded as a local plugin |
| Firewall bouncer | enforces bans in nftables as before, on every port |

The WAF module (`services.crowdsecWaf`) and its two packages come from our public flake [admin/nixos-crowdsec-waf](https://github.com/tioan/nixos-crowdsec-waf) (input `crowdsec-waf`, #327 item 9), pinned by tag and bumped with `just bump crowdsec-waf <tag>`. It holds no lab values; the host says which names go through it and how. Its neutral defaults: the own rules under the namespace `local` (`ruleNamespace`), each switchable (`ownRules.noServerSideScripts.enable`, `ownRules.foreignStackProbing.enable`), metric names without prefix (`metricPrefix`), the loopback whitelist (`neverBanLoopback`) and its own packages. `modules/waf-lab.nix` adds the lab's part: namespace `homelab` and prefix `nixlab_` (so rule names, exclusions, alerts and dashboards stay as they were), the packages through the flake's overlay (`pkgs.nixlab.*`, built from the input's files, reachable by `hotfix`), the bouncer key from `hosts/<host>/waf.yaml` (sops) and the metric for "AppSec answers".

### Rules

| Rules | Phase | Effect (block) |
| --- | --- | --- |
| `crowdsecurity/appsec-virtual-patching` – about 200 rules for known CVEs | in-band | 403 |
| `crowdsecurity/appsec-generic-rules` – `.env`, `.git`, SSTI, … | in-band | 403 |
| `homelab/no-server-side-scripts` – `.php`, `.asp(x)`, `.jsp`, `.cgi`, `/cgi-bin/` | in-band | 403 |
| `homelab/foreign-stack-probing` – `/wp-admin`, `/phpmyadmin`, `/actuator`, `/owa`, `.aws`, `.ssh`, … | in-band | 403 |
| Method allowlist per name (`allowedMethods`) | in-band | 403 |
| `crowdsecurity/appsec-crs` – OWASP Core Rule Set | out-of-band | no block; ban when the bucket overflows (capacity 5, one token leaks every 30 s) |

The IP is banned once two *different* in-band rules hit within 60 s (`crowdsecurity/appsec-vpatch`). The two own rules are the coarse net under the CVE rules: no public service here runs PHP, ASP, JSP or CGI.

### Modes, per name

`services.crowdsecWaf.mode` is the default, `services.crowdsecWaf.hosts."<name>".mode` overrides it:

- **`block`**: in-band matches get a 403, matches feed the ban scenarios.
- **`detect`**: in-band matches are answered with "allow" and their events are cancelled – nothing is blocked, no ban scenario sees them; the alerts stay (`cscli alerts list`). Every new name starts here for a week.

The log-based HTTP scenarios from `modules/crowdsec.nix` do not depend on the mode.

Which name a request counts as: on nginx the server block that serves it (its `server_name`), for the mode, the exceptions and the counters alike. nginx picks that block ignoring case, a trailing dot and the port, and keeps the TLS server name's block for a Host it does not know (an IP, a made-up name); the module hands AppSec that block's name rather than the Host header as sent. Until #788 AppSec compared the raw header, so such requests to a name in `detect` were judged in the host's default mode – `block` on aldrin – and their 403s counted under the detect name (#4). On Traefik a router only matches its own names, so the question does not arise.

Neither WAF matches nor log scenarios ban the lab's own addresses, the mesh ranges or loopback (parser whitelists `homelab/lab-hosts` in `modules/crowdsec.nix` and, from the WAF module, `homelab/loopback`; on a host without the WAF, `homelab/lab-hosts` carries loopback itself). Loopback matters because the firewall bouncer drops by source address on `lo` too: a ban on `127.0.0.1` would cut the host's services off from each other.

### Exceptions

All per name, under `services.crowdsecWaf.hosts."<name>"`:

- `exclusions = [ { rules = [ … ]; crsIds = [ … ]; paths/pathPrefixes/methods = [ … ]; } ]` – drop in-band rules (by name) or CRS rules (by ID) for the matching requests only.
- `allowedMethods = [ … ]` – any other method counts as a rule match.
- `skipInspection = [ { pathPrefixes = [ … ]; methods = [ … ]; } ]` – nginx only: the request is not sent to AppSec at all (large upload bodies; the bouncer would otherwise buffer them whole). Bans still apply.

| Name / path | Treatment | Why |
| --- | --- | --- |
| `auth.homelab.example` (Pocket ID) | block; CRS 931100 off on `/authorize` and `/api/oidc/token`; method allowlist | native OIDC clients log in with `redirect_uri=http://127.0.0.1:<port>`; three weeks without a hit on a real client |
| `mesh.homelab.example` dashboard and `/oauth2/` (NetBird) | block since 2026-12-03, detect from 2026-11-16 before | a wrong ban cuts everyone behind that address off the mesh |
| NetBird API, gRPC, relay | never behind the WAF | authenticated machine traffic |
| `s3.aldrin.homelab.example` (S3, `/nix-cache/`), `garage-ui`, `doku` | not behind the WAF | signed or binary bodies, or mesh only; bucket whitelist from #307 |
| `cloud.homelab.example` (OpenCloud) | block; `no-server-side-scripts` off on `/remote.php`, `/status.php`, `/ocs/`; CRS 911100 off for WebDAV methods, PUT, PATCH and DELETE, CRS 942290 off on `/graph/`; POST/PUT/PATCH bodies on `/remote.php/dav/`, `/remote.php/webdav/`, `/dav/`, `/data/` not inspected | the sync clients use ownCloud's paths and WebDAV; uploads with `proxy_request_buffering off` |
| `mail.homelab.example` (Stalwart: OAuth login, JMAP) and `webmail.homelab.example` (Bulwark) | detect from the first deploy (with #911), then block; webmail: CRS 911100 off for PUT and DELETE under `/api/auth/` (Bulwark's session and token routes) and on `/api/plugin-secrets` (plugin credentials), POST bodies under `/api/plugin-proxy` not inspected (Paperless uploads, #1169); mail: `no-server-side-scripts` and `foreign-stack-probing` off on `/jmap/download/`; POST bodies under `/jmap` not inspected; out-of-band CRS false positives off (#968): webmail 930120 under `/api/auth/` (refresh token cookie); mail 932115 on `POST /api/auth`, 930120 on `POST /auth/token`, 941370 under `/jmap/download/`, 911100 for the DAV methods under `/dav/` | downloads carry the attachment's file name in the path; uploads up to 50 MB and drafts with HTML, which the out-of-band CRS reads as XSS (#853, #695) |
| `karakeep.homelab.example` (Karakeep's proxy listener) | block; CRS 911100 off for PUT, PATCH and DELETE under `/api/v1/` | the REST API (floccus, apps) uses them; six in one sync banned the home line (#544) |
| `openinvento.homelab.example` and `openinvento-dev.homelab.example` (OpenInvento's proxy listener) | block; CRS 911100 off for PUT, PATCH and DELETE under `/api/` | the app edits and deletes through its REST API |
| `readeck.homelab.example` (Readeck's proxy listener) | block, CRS in band (see Hosts); CRS 911100 off for PATCH and DELETE | labels, highlights and removals use them; the method allowlist still applies (#571) |
| `miniflux.homelab.example` (Miniflux's proxy listener) | block; CRS 911100 off for PUT and DELETE under `/v1/` | the REST API edits and removes feeds, entries and categories with them (#1556) |
| `short.homelab.example`, `fotos.homelab.example`, `grafana.homelab.example` (public dashboard paths only) | block | public, no login, only scanners in the detect data |
| ACME, MQTT 8883, Home Assistant app | nothing to do | DNS-01 / tls-alpn, plain TCP, and HA goes through the NetBird proxy, not through these front doors |

### Large requests

The module bounds the work AppSec does per request:

| Guard (input `crowdsec-waf`) | Effect |
| --- | --- |
| `crsMaxBodySize` (32 KiB) | the out-of-band rules do not read a larger body; request line and headers are still judged, and the in-band rules still see the body |
| `alertMaxMatchedZones` (500) | a request matching more fields than this raises no alert; it is still refused (in band) or counted towards a ban. The rule metrics (`cs_appsec_rule_hits`) still show it |
| Traefik `maxHeaderBytes` 32 KiB (`hosts/grammi/traefik.nix`) | headers as large as nginx takes them by default, not Traefik's 1 MB |

The in-band rules (virtual patching and generic rules) have no body limit below AppSec's own of 10 MiB.

A body over 10 MiB is judged by its first 10 MiB (`SetBodySizeExceededAction("partial")`). AppSec's default refuses it instead, which in `block` answered every larger upload through nginx with a 403 – photos and videos on `fotos`, imports on Readeck; measured in the VM test with 11, 40 and 150 MiB. Traefik's plugin cuts what it sends at 10 MiB itself, so nothing was refused there. The price: what sits behind 10 MiB of padding is not seen.

### Home line

The home connection has a dynamic address and has been banned before: `http-crawl-non_statics` and `http-probing` caught a workstation running `tofu apply` and the first nightly prebuild. Since #444 (once deployed), CrowdSec drops the ban for those scenarios (and `homelab/http-malformed-request`, plus `http-admin-interface-probing` since the webmail's public-path test banned the line on sunni, #853, and `LePresidente/http-generic-401-bf` since six wrong passwords on Miniflux's `/accounts/ClientLogin` banned it on ursalia, #2003) when the source is the resolved IPv4 address or in the resolved IPv6 prefix:

- gruffi keeps a dyndns name on the line's addresses (`uplinks.home.dyndnsName` in `inventory.json`; A the IPv4, AAAA gruffi's own address in the delegated prefix). The name sits in a zone of its own, `dyn.homelab.example`, delegated by DNSControl: deSEC's minimum TTL is per zone, 900 s for `homelab.example`, and the dyndns zone gets a lower one. The script `openwrt/gruffi/ddns-home.sh` runs when the line comes up and every 15 minutes; its deSEC token may write only those two records (`terraform/desec-tokens`).
- On the public hosts a postoverflow whitelist (`modules/crowdsec-dynamic-allow.nix`) resolves the name whenever a scenario overflows and drops the ban if the source is in the A address or the AAAA's prefix (`ipv6PrefixLength` from the inventory). A failed lookup means no exemption.
- The WAF still refuses bad requests from home with 403; only the ban is dropped. Brute force, CVE and WAF scenarios still ban the home line, so a compromised device at home is still caught. Not a LAPI allowlist: in CrowdSec 1.7.8 AppSec checks those too and would stop blocking the address in-band.
- Not covered: the community blocklist and bans added by hand.
- Stalwart on sunni bans on its own (failed logins, scanner paths such as `*.php*`) and for good by default. Since #1019 a timer there (`modules/stalwart-dynamic-allow.nix`) keeps `AllowedIp` entries for the same name and prefix, each valid for a day and extended while the name resolves. Stalwart cannot exempt per reason: from home, failed logins are not banned either. A test from home that requests `/jmap/x.php` no longer locks the line out of webmail, IMAP and submission.

Metrics: `cs_node_wl_hits_ok_total{name="homelab/home-line"}` (bans dropped), `nixlab_crowdsec_dynamic_allow_addresses{family}` per host, `nixlab_stalwart_dynamic_allow_entries{family}` on sunni, `gruffi_ddns_in_sync` and friends from gruffi. Alerts `CrowdsecHomeExemptionUnresolved`, `CrowdsecHomeExemptionStale`, `StalwartHomeExemptionMissing`, `StalwartHomeExemptionStale`, `GruffiDyndnsOutOfSync`, `GruffiDyndnsNotRunning`. Dashboard: Web & Security, row "Home line exemption".

### Failure

`services.crowdsecWaf.failOpen = true` (default): if AppSec cannot be reached or does not answer in time, requests pass unchecked – Pocket ID, the NetBird login and the sync clients should not go down with CrowdSec. Neither bouncer can decide this per name. The Traefik plugin would block by default when AppSec or the LAPI is unreachable and until its first decision pull; the module switches all of that off.

How long "in time" is: `services.crowdsecWaf.appsecTimeout` (500 ms, the bouncer's `APPSEC_PROCESS_TIMEOUT`) for the nginx bouncer; the Traefik plugin waits `httpTimeoutSeconds` (10 s). That one is shared with its full decision pull, which failed every minute with 2 s on grammi (2026-11-19), so it stays at the plugin default; a crowdsec restart answers `connection refused` at once anyway. Traefik has no per-request counter; it logs `appsecQuery:unreachable` (no router named) for every request it let through unchecked, which a VictoriaLogs rule counts. A request AppSec gave no verdict for counts as `result="unchecked"` on nginx (#413): the module wraps the bouncer's AppSec call and takes its error return, which covers a timeout, AppSec not listening (`connection refused`) and AppSec closing the connection on an oversized body. A 401 or 5xx from AppSec returns no error and looks like a 200 when failing open; the probe covers those. With `failOpen = false` the same requests are refused and still count as unchecked. Measured 2026-11-05..19: almost all of them came while crowdsec restarted (nightly hub index update at 00:01, deploys) - mostly `connection refused`, so a longer timeout would not have helped; AppSec's own processing stayed under 25 ms at p99.9 on every host.

### Metrics and alerts

| Metric | Source |
| --- | --- |
| `nixlab_waf_requests_total{vhost, result="refused"\|"unchecked"\|"passed"}` | nginx, per vhost, counted in the log phase (`127.0.0.1:9932/metrics`, scraped by vmagent) |
| `nixlab_waf_appsec_duration_seconds` (histogram) | nginx, per host: how long the bouncer waited for AppSec, request body included; a timeout counts with its full wait |
| `traefik_router_requests_total{code="403"}` on `metrics-public`, `mesh-oauth2`, `mesh-oauth2-meta`, `mesh-dashboard` | Traefik on grammi |
| `nixlab_waf_appsec_up` | textfile writer `waf-appsec-up`, once a minute: AppSec answers on its port |
| `nixlab_waf_appsec_probe_ok` | same writer: a harmless request with the bouncer key got a 200 |
| `cs_appsec_reqs_total`, `cs_appsec_block_total`, `cs_appsec_rule_hits` | CrowdSec itself |

The probe (`services.crowdsecWaf.probe.package`) sends its request from `127.0.0.2` (`services.crowdsecWaf.probe.address`) with the host's bouncer key, which the writer gets as a systemd credential. CrowdSec labels its AppSec counters with the connecting address (`source`), which is `127.0.0.1` for everything a bouncer forwards; vmagent drops the series with the probe's address (`services.crowdsecWaf.probe.metricRelabelConfigs`), so the counters show bouncer traffic only. The parsing-time histograms carry `source` too and are filtered the same way. Without a key (a host before `just waf-key`, or a key file that cannot be read) the probe only opens a TCP connection, so `nixlab_waf_appsec_up` then means "the port accepts connections", not "AppSec answers HTTP"; with an unreadable key `nixlab_waf_appsec_probe_ok` is 0. Until #452 the probe asked without key, and CrowdSec logged "missing API key" at error level once a minute.

Alerts (`hosts/grammi/alerting/security.nix`): `WafAppsecDown` (no answer for 5 minutes), `WafAppsecProbeFailed` (answers, but the request with key fails for 10 minutes: key revoked or rules broken; also when `nixlab_waf_appsec_key_configured` is 0, a host with the WAF on and no `just waf-key` yet, where the probe alone would report `up=1`), `CrowdsecFirewallBouncerSilent` (critical: the firewall bouncer of a CrowdSec host made no accepted LAPI request for 15 minutes, so its key is missing, wrong or revoked - on every host in `cs_info`), `WafBlocksHigh` (more than 100 refused requests an hour on one name), `WafUncheckedHigh` (more than 10 unchecked requests in 15 minutes on one name, for 30 minutes - a restart burst does not fire it; for Traefik per host, from the journal in `hosts/grammi/alerting/journal.nix`). Dashboard: Web & Security, row "AppSec WAF".

### Hosts

| Host | Names | Mode |
| --- | --- | --- |
| zummi | `auth.homelab.example` | block (since 2026-11-08) |
| aldrin | `short.homelab.example`, `fotos.homelab.example` | block (#4) |
| ursalia | `openinvento.homelab.example` and `openinvento-dev.homelab.example` (OpenInvento's proxy listener, before its public paths: the finder's page, public collections and the sales page, #2277) | block (#503); exception under `/api/` above |
| ursalia | `karakeep.homelab.example` (proxy listener) | block (the host's default); exception under `/api/v1/` above |
| ursalia | `readeck.homelab.example` (proxy listener) | block, with a method allowlist (GET, HEAD, POST, PATCH, DELETE, OPTIONS); CRS in band in `detect` since the deploy of #571 (a match is alerted, not refused; `block` follows after a day or two without false alarms; option `crsInBand`, own CRS-only matches feed no ban) |
| ursalia | `miniflux.homelab.example` (proxy listener) | block, with a method allowlist (GET, HEAD, POST, PUT, DELETE, OPTIONS); exception under `/v1/` above |
| aldrin | `cloud.homelab.example` | block (since 2026-11-30, #4) |
| grammi | `grafana.homelab.example` (public dashboard paths only) | block (#4) |
| grammi | `mesh.homelab.example` (dashboard, `/oauth2/`) | block (since 2026-12-03) |

ursalia has its own CrowdSec engine since #503 (`modules/crowdsec.nix`, the same module as the public VMs; its `secrets.yaml` needs `crowdsec_enroll_token` and `crowdsec_bouncer_api_key`), only for NetBird proxy listeners that take public paths. Those listeners use `lab.vhosts.<name>.realip`, so the WAF and the application see the visitor and not the proxy's mesh address.

A Traefik plugin on grammi does not protect the services of other hosts: Traefik passes those names through as TCP to the NetBird proxy, which reaches its targets directly.

### Adding a host or a name

1. `services.crowdsecWaf.enable = true;` and `./modules/waf-lab.nix` in the host's modules in `flake.nix` (the public VMs have it through the `public-vm` profile); `waf` in the host's line in `.sops.yaml`. nginx: `lab.vhosts."<name>".waf = true;` (or `services.crowdsecWaf.nginx.vhosts`). Traefik: the router lists `config.services.crowdsecWaf.traefik.middleware`.
2. New names in `detect`: `services.crowdsecWaf.hosts."<name>".mode = "detect";`.
3. Deploy. The AppSec engine runs then; no proxy asks it yet.
4. `just waf-key <host>` – registers `nginx-appsec` or `traefik-appsec` with the host's LAPI and writes the key to `hosts/<host>/waf.yaml`. Commit, deploy.
5. Check: `cscli bouncers list` shows the bouncer with a recent pull; `curl -I https://<name>/crowdsec-test-NtktlJHV4TfBSK3wvlhiOBnl` raises a test alert.
6. After a week without false positives: drop the `mode = "detect"`.

Test: `just test-vm waf` (the input's VM test, `tests/vm.nix` there; its evaluation checks run as `crowdsec-waf-eval` in `just flake-check`) – known-bad request blocked through nginx and Traefik, exceptions pass, detect only alerts, fail open with CrowdSec stopped, and an AppSec that never answers: the request waits `appsecTimeout`, passes and counts as unchecked; large requests get no out-of-band body inspection and no alert past the limits (a local rule stands in for the CRS). A body over 10 MiB is not refused, and the in-band rules see its start. Mode, exceptions and counters follow the nginx server block whatever the Host header looks like, over HTTP/1.1 and HTTP/2 (#788). Loopback is never banned, while the same match from another address is. The test runs the module with its own defaults (packages, no metric prefix) and a namespace of its own; the evaluation checks make sure that a switched-off own rule leaves no rule file, restart trigger or in-band glob behind.

Sources: the nginx wiring follows CrowdSec's [`crowdsec_nginx.conf`](https://github.com/crowdsecurity/cs-nginx-bouncer/blob/067541cdfff4b650182d819e92c04a207aa2fbb5/nginx/crowdsec_nginx.conf) from cs-nginx-bouncer v1.2.3 (MIT); the Lua library is CrowdSec's [lua-cs-bouncer v1.0.19](https://github.com/crowdsecurity/lua-cs-bouncer/tree/ec94d512927cf70be865686e4eb928d128189633) (MIT); the Traefik plugin is maxlerebourg's [crowdsec-bouncer-traefik-plugin v1.8.1](https://github.com/maxlerebourg/crowdsec-bouncer-traefik-plugin/tree/f9c85b1472d618e9188a025c9b2308d0b27e5321) (Apache-2.0).

Next: [Web baseline: headers, default servers, vhosts](#web-baseline-headers-default-servers-vhosts).

## Web baseline: headers, default servers, vhosts

Every web front of the lab behaves the same way in three respects, set once in [`modules/web-baseline.nix`](modules/web-baseline.nix) (nginx on aldrin, ursalia and zummi) and in `hosts/grammi/netbird.nix` (Traefik on grammi). Decided 2026-11-15 (issues #308, #12, #234, #319).

### Security headers

| Header | Value |
| --- | --- |
| `Strict-Transport-Security` | `max-age=31536000` (one year) |
| `X-Content-Type-Options` | `nosniff` |
| `Referrer-Policy` | `strict-origin-when-cross-origin` |
| `X-Frame-Options` | `SAMEORIGIN` |

The values are kept once, in the option `lab.web.securityHeaders`; nginx and Traefik both render them from there.

- **nginx** sets them at the `http` level, so every server and location inherits them: the vhosts, the docs site, the listeners for the NetBird proxy (the proxy passes the headers on to the browser over HTTPS) and every vhost added later.
- **A header the application sends itself wins.** Each header goes through a `map` on `$upstream_http_<name>`; an empty value makes `add_header` skip it. OpenCloud, paperless and HealthLog send their own, partly stricter values (HealthLog: HSTS with `includeSubDomains; preload`, `X-Frame-Options: DENY`) – those stay as they are, without a second copy.
- **`always`**, so the maintenance page and nginx's own error pages carry them too.
- **nginx's inheritance:** a level with an `add_header` of its own inherits none from above. Such a location has to repeat the shared lines (`config.lab.web.nginx.headers`; today only paperless' `@share` page). Evaluation fails otherwise.
- **Traefik** on grammi (the `mesh.homelab.example` routers in `netbird.nix`, the apps entrypoint's routers in `traefik.nix`): a `headers` middleware, first in every chain so the rate limits' 429s and the error pages carry them too. Unlike nginx it replaces a header the backend sent. NetBird, Caddy, Mealie, Grist, logchef, VictoriaMetrics/-Logs and Alertmanager send none of these; Grafana (`metrics`) sends `X-Frame-Options: deny` and `nosniff`, so its routers get a variant without those two (`security-headers-grafana`) – `SAMEORIGIN` would weaken its `deny`. The maintenance routers written at runtime have no headers.

**Why HSTS without `includeSubDomains` and `preload`:** on a service name like `cloud.homelab.example` the flag only covers names *below* it, of which there are none; only on `short.homelab.example` (an apex) would it cover future subdomains, which would then have to be HTTPS from their first day. `preload` is only accepted for apex domains. HSTS on `homelab.example` itself would be the step that matters (it closes cookie injection over plain HTTP from any `*.homelab.example`), but it would also hit the device pages under that name – a decision of its own. Way back for any name: send `max-age=0` over HTTPS, and every browser that visits again forgets it.

### Default servers

A request for a name no vhost serves used to land in the first vhost on that address – pocket-id on zummi and OpenCloud on aldrin answered it with a 200. Now each nginx has default servers on every address it serves 80 and 443 on (the wildcard plus, on aldrin and zummi, the public addresses – a wildcard default does not cover a specific address; evaluation fails if one is missing):

- **443:** the TLS handshake is refused for an unknown or missing SNI (`ssl_reject_handshake`, no certificate needed). A known SNI with an unknown `Host` header is closed without an answer (444).
- **80:** every `Host` gets a 301 to `https://$host` – port 80 does nothing else, whatever the name.

### Port 80 probes

Whether port 80 really only redirects is probed continuously (`modules/public-probes-targets.nix`): every web endpoint the lab serves itself – public and mesh ones on their own host, proxied ones on the proxy's host – by name, and once per host and kind of address with `Host: localhost` and an unknown name. Expected: 301 or 308 with a `Location` on `https://`, IPv4 and IPv6 apart. Mesh names are probed from grammi, the rest from the usual probers; a failure raises `PublicServiceDown` and shows on the *Public endpoints* dashboard.

### Appliances

Devices outside NixOS (LuCI on the OpenWrt devices, cameras, the modem, ESP-class devices) are measured against the same rule and recorded in `inventory.json` under `web` (nixlab#372). `redirect`: port 80 only redirects to https – LuCI gets `redirect_https` from `openwrt/luci.nix`, and ursalia probes these devices by address, IPv4 only, any redirect code with a `Location` on `https://` (*Appliances at home* on the *Public endpoints* dashboard); gruffi lets ursalia reach exactly their port 80 (`openwrt/web-probe-targets.nix`). `plain`: the firmware has no TLS or the device's API needs plain HTTP – an accepted gap, its reason in `web.gap`. No device can add security headers itself (uhttpd has no option for it); that gap is recorded the same way.

### The vhost helper

`lab.vhosts.<name>` for the shape that kept repeating: a DNS-01 certificate, `forceSSL`, a proxy to a loopback port, websockets, mesh-only `allow`/`deny`, maintenance and WAF registration.

```nix
lab.vhosts."healthlog.homelab.example" = {
  port = 8000;          # location / -> http://127.0.0.1:8000
  websockets = true;
  meshOnly = true;      # allow lab.mesh (+ allow), deny all; wildcard listen
  extraConfig = "client_max_body_size 0;";
};
```

| Option | Meaning |
| --- | --- |
| `port` | Loopback port `location /` proxies to; leave it out when the vhost brings its own locations. |
| `websockets` | Upgrade websockets on `location /`. |
| `meshOnly`, `allow` | Admit only the mesh ranges (`lab.mesh`, from `inventory.json`) plus `allow`. An HTTPS vhost then listens on the wildcard address – the mesh address is NetBird's to assign. |
| `proxyListener` | Instead of HTTPS on 443: a listener on this port for a NetBird reverse proxy service, TLS 1.3 with a self-signed certificate per host (`lab.web.proxyTls`) so the hybrid key exchange X25519MLKEM768 protects the traffic inside WireGuard; always mesh-only, relative redirects. The proxy does not verify the certificate (it dials the mesh address without a name). |
| `realip` | Only with `proxyListener`: the visitor's address from the proxy's `X-Forwarded-For` (rightmost non-mesh entry) instead of the proxy's mesh address, for the WAF, CrowdSec, logs and the application. The mesh-only check then judges the peer before realip. |
| `maintenance` | `switch` (default), `errorPages` or `none` – registration in [maintenance mode](#maintenance-mode). |
| `waf` | Send the requests through the [AppSec WAF](#web-application-firewall). |
| `serverName`, `extraConfig`, `nginx` | Server name when two vhosts share one; server-level directives; anything else, merged into `services.nginx.virtualHosts.<name>` unchanged. |

The mesh ranges themselves are in `inventory.json` under `overlays.mesh` and reach the hosts as `lab.mesh.ipv4`, `lab.mesh.ipv6` and `lab.mesh.networks` (`modules/lab.nix`). Other places still repeat them as literals (sshd, CrowdSec, Samba, Traefik's `trustedIPs`, AdGuard, zorlock's Caddy, `terraform/netbird/main.tf`); they follow one by one, the list is in #319.

Next: [Post-quantum cryptography](#post-quantum-cryptography).

## Post-quantum cryptography

What the lab changed after the NSA advisory of 2026-12-01, and where it stood before ([#857](https://github.com/admin/nixlab/issues/857)). In short: **every key exchange the lab controls is post-quantum now** (SSH, TLS, sops). WireGuard inside the NetBird mesh is the exception: NetBird 0.85.0 added a post-quantum pre-shared key, which runs on four peers so far; until every peer has it, the flows in the mesh carry their own TLS. Authentication (signatures, certificates) stays classical for now, with a written contingency plan.

### Why

On 2026-12-01 the NSA published an advisory urging an immediate move to post-quantum cryptography ([PDF](https://media.defense.gov/2026/Dec/01/2004039413/-1/-1/0/CSA_Immediate_Actions_Push_Toward_PQC.PDF)). Filippo Valsorda reads it as: 256-bit elliptic curves – P-256, X25519, Ed25519 – are likely weakened by a *classical* attack, RSA-3072 and P-384 do as a stopgap, ML-KEM and ML-DSA are the target ([What to Make of the NSA Advisory](https://words.filippo.io/nsa-advisory/)). That is his interpretation, not an NSA statement; the joint ONCD/NSA/CISA statement calls it no "immediate and widespread threat".

The order follows from what a broken algorithm costs:

| Broken part | Consequence | Priority |
| --- | --- | --- |
| **Key exchange** (X25519, P-256 ECDH) | Traffic recorded today and ciphertext stored today become readable later ("harvest now, decrypt later") | first |
| **Signatures** (Ed25519, ECDSA P-256) | Only live attacks: impersonating a host or user while sitting on the path | second, prepared |

Post-quantum here always means **hybrid**: ML-KEM-768 or sntrup761 together with X25519 (ML-KEM-1024 in NetBird's pre-shared key). A connection stays safe as long as *one* of the two holds.

### Before and after

As of 2026-12-11. "Checked" means a handshake or a decryption was run against the live system, not only the configuration read.

| Area | Before (2026-12-05) | After | Change |
| --- | --- | --- | --- |
| SSH client on gusto | `ecdh-sha2-nistp256` to every server that still accepts P-256 (gruffi, OpenWrt devices, GitHub): macOS' `/etc/ssh/crypto.conf` moves P-256 to the front, and nixpkgs' ssh reads it too | `mlkem768x25519-sha256` everywhere, checked against gruffi and GitHub | #858 |
| sshd on OpenWrt (gruffi, ap-dachboden, sw-dachboden, sw-og-flur) | offered P-256 and plain curve25519 | only `mlkem768x25519-sha256` and `sntrup761x25519-sha512`; a P-256-only client is refused (checked) | #861 |
| sshd on the NixOS hosts | NixOS default: ML-KEM first, but plain curve25519 and DH group exchange as fallback | same list as OpenWrt (`modules/ssh.nix`); a curve25519-only client is refused (checked on the seven hosts of 2026-12-05; sunni, set up later, uses the same module). The initrd sshd on remote-collector takes the setting over by itself (checked in the generated configuration) | #862 |
| sshd on the Macs (gusto, zorlock) | Apple's default: `ecdh-sha2-nistp256` first, so a client with Apple's defaults (the work Mac at the agent gate) got P-256; plain curve25519 offered too | same list as the NixOS hosts (`modules/darwin/sshd-pq.nix`), in a drop-in that sorts before Apple's `100-macos.conf` | #1048 |
| TLS on the web fronts (nginx, Traefik) | already `X25519MLKEM768` (OpenSSL 3.5, Go) | unchanged, checked on every public name | – |
| sops/age (149 files) | 12 X25519 recipients, the YubiKey's PIV key (P-256), host keys derived from the ed25519 SSH host keys; ciphertext in the GitHub repository | hybrid ML-KEM-768 recipients only: one PQ key per host (`/var/lib/sops-nix/key.txt`), `admin-pq`, `workstation-pq` (guarded by the YubiKey); the classic recipients are removed and every file has a new data key (`sops rotate`); sops-nix no longer reads SSH host keys (`sops.age.sshKeyPaths = [ ]`) and ssh-to-age is used nowhere; checked per host and per file | #924, #934, #949 (phase A), #950 (phase B) |
| Flows in the NetBird mesh | WireGuard (X25519) carried telemetry, journals, basic-auth passwords and the reverse proxy's backend traffic in plain HTTP | telemetry ingest, the reverse proxy's backends and the DNS-01 proxy over TLS 1.3 with `X25519MLKEM768`, clients included; the plain telemetry port is closed; the rest is accepted with a reason, see [Mesh](#mesh) | #929, #935, #980, #986, #998 |
| WireGuard handshake in the NetBird mesh | X25519 only; Rosenpass off since its re-keying broke tunnels | NetBird 0.85.0 on every NixOS and macOS client; its hybrid ML-KEM-1024 pre-shared key (`services.netbirdMesh.pqMlkem`) runs `permissive` on ursalia, tummi, grammi and Home Assistant, stable over the first 24 hours on the test pair | #1081, #1106, #1121 |
| ACME certificates | ECDSA P-256 | ECDSA **P-384** on the NixOS hosts, dns01proxy, zorlock's Caddy, gruffi and the Home Assistant add-on; checked over the public path | #932 |
| SSH user keys, git signing, host keys | Ed25519 (YubiKey FIDO, `sk-ssh-ed25519`) | unchanged; [contingency plan](#post-quantum-authentication-contingency-plan) written | #925 |
| DKIM on sunni (new) | – | RSA-3072 only, no Ed25519 selector, rotation every six months | #853 |
| NetBird peer authentication (planned) | shared relay secret | Ed25519 tokens: an improvement for authentication, no PQ option | #841 |

### Mesh

The NetBird mesh is WireGuard, and WireGuard's handshake is X25519 only. Its older post-quantum option, Rosenpass, has been deprecated since 0.82 and stays off here (`modules/netbird.nix`). The relay's TLS wrapper (`mesh.homelab.example`) negotiates `X25519MLKEM768`, but the WireGuard packets inside it are still X25519.

NetBird 0.85.0 brings the successor (netbirdio/netbird#7098): the two peers derive a pre-shared key from a hybrid X25519 + ML-KEM-1024 exchange and feed it into WireGuard, so the tunnel holds as long as one of the two holds. `services.netbirdMesh.pqMlkem` sets it per host: `off` (default), `permissive` (a PQ key with every peer that offers one, classic WireGuard with the rest) or `strict` (no tunnel without it). As of 2026-12-11 ursalia and tummi run `permissive`: over the first 24 hours their tunnel used the PQ key the whole time, and no other peer moved from P2P to relay (#1081). The metrics `nixlab_netbird_pq_*` show per host whether the exchange is on and how many connected peers use it; they come from the daemon's status, because the client's own metrics endpoint has none of it. Since the evening of 2026-12-11 grammi and Home Assistant use it too, for the two flows without their own TLS (#1121, #988); grammi watches that pair (`services.netbirdMesh.pqWatchPeers`), and the alert `NetbirdPeerNotQuantumResistant` fires if it falls back to classic WireGuard. `strict` waits until every peer can do it: gruffi needs NetBird 0.85 in openwrt/packages, mudi7, the NanoKVM, the phones and the reverse proxy's embedded client are not on it yet.

Until then the lab protects what crosses the mesh one layer up as well: a flow that is not already SSH or TLS with a PQ hybrid gets its own TLS 1.3, or is accepted with a reason. The starting point was an inventory of every flow the NetBird policies allow (`terraform/netbird/`, default deny); each one is listed with source, target, port, protocol, sensitivity and state in [Mesh flows](#mesh-flows).

| Kind of flow | Before | Now |
| --- | --- | --- |
| Telemetry ingest: every host's metrics and journals, with basic auth | HTTP in the tunnel | TLS 1.3 with `X25519MLKEM768`, certificate P-384 (#929); senders switched (#935); the plain port is closed (#980) |
| Reverse proxy to the web apps (documents, photos, bookmarks …) | HTTP in the tunnel | TLS 1.3 between proxy and backend, self-signed certificate per host (#986) |
| DNS-01 proxy | HTTPS with basic auth | already TLS 1.3 with `X25519MLKEM768`; both clients checked to negotiate it (#998, #999) |
| Monitoring and alerts to Home Assistant | HTTP with token | NetBird's ML-KEM pre-shared key between grammi and Home Assistant, checked (#1121); TLS in Home Assistant later as a second layer (#988) |
| Admin tools, test devices, port-80 redirects | HTTP | accepted: only from the admin workstation, no secrets, or redirects only |
| SMB, ESPHome API | their own encryption | accepted: the keys do not depend on X25519 (SMB3 from the password, ESPHome from a pre-shared key) |
| Routes into the home and site networks, exit nodes | user traffic, mostly TLS | accepted: no worse than without the mesh |

Already post-quantum and not affected: SSH everywhere, the web fronts on 443, the relay's TLS and MQTT over TLS. Object storage, the identity provider and the Nix cache use public TLS, not the mesh.

### What stays open

| Gap | Why | Tracked in |
| --- | --- | --- |
| sops: values in the Git history | stay encrypted to the classic recipients there (phase B only converted the current files) | #951 (phase C) |
| WireGuard in the mesh | NetBird's ML-KEM pre-shared key runs only on ursalia, tummi, grammi and Home Assistant; more hosts, the reverse proxy, the account-wide setting and `strict` are separate decisions; the flows above carry their own TLS meanwhile | #1081, [Mesh flows](#mesh-flows) |
| Authentication: Ed25519 and ECDSA P-256 | no hardware token can hold ML-DSA keys yet; not retroactive | [contingency plan](#post-quantum-authentication-contingency-plan) |
| NetBird reverse proxy certificates stay P-256 | `autocert` has no key-type setting | netbirdio/netbird#8856 |
| DKIM2 with ML-DSA-44 | draft, no receiver verifies it | #857 |
| FileVault unlock before login on zorlock | a separate SSH service of macOS, not configured by `sshd_config`; reached from the home LAN only | – |
| Old switches at the Hackspace | they only speak SHA-1 key exchange; gusto's client adds it for `switch-*` and their networks only (`hosts/gusto/ssh.nix`) | – |
| ap-keller, br-multy1 | not set up yet; get the sshd setting with their image | #286, #285 |

### Checking it yourself

SSH key exchange (`-o ControlPath=none`, otherwise an open ControlMaster connection answers and no key exchange is logged):

```bash
ssh -v -o ControlPath=none ursalia true 2>&1 | grep "kex: algorithm"
ssh -o ControlPath=none -o BatchMode=yes -o KexAlgorithms=curve25519-sha256 ursalia true
```

The first must print `mlkem768x25519-sha256`, the second "no matching key exchange method".

TLS key exchange and certificate key:

```bash
nix shell nixpkgs#openssl -c openssl s_client -connect auth.homelab.example:443 -servername auth.homelab.example </dev/null 2>&1 | grep -E "Negotiated TLS1.3 group|Peer signature type"
```

Expected: `X25519MLKEM768` and `ecdsa_secp384r1_sha384`.

NetBird's pre-shared key, on a host with `pqMlkem` set (the daemon gives per-peer details only to root):

```bash
sudo netbird-mesh status --json | jq -r '.peers.details[] | select(.status == "Connected") | "\(.fqdn) \(.quantumResistance)"'
```

`true` marks a peer whose last WireGuard handshake used the ML-KEM key.

sops: `checks.sops-recipients` requires a `&<host>-pq` recipient for every host in the matching rule and in each file it reads; `checks.inventory-sops` requires it for every installed host and allows only `age1pq1` recipients in `.sops.yaml` and in every sops file; `checks.sops-age-pq` tests the per-host PQ key in a VM.

### Lessons

- **macOS reorders SSH key exchange.** `/etc/ssh/crypto.conf` (a link to `crypto/apple.conf`) sets `KexAlgorithms ^ecdh-sha2-nistp256` for every host, and nixpkgs' ssh reads `/etc/ssh/ssh_config` as well. `~/.ssh/config` is read first and the first value wins, so a `KexAlgorithms` line in the last `Host *` block of `hosts/gusto/ssh.nix` replaces it.
- **NixOS hosts hid the problem.** Their sshd did not offer P-256, so gusto still got ML-KEM there; only servers that accept P-256 showed it.
- **`/etc/init.d/sshd restart` over SSH on OpenWrt kills itself:** stopping sshd ends the session and with it the script, before the start half runs. sshd on gruffi stayed down until it was started in LuCI. `kill -HUP "$(cat /var/run/sshd.pid)"` reloads without dropping sessions; the GS1900 switches need about ten seconds before they accept new connections.
- **Changing `security.acme` `keyType` changes the account.** The lego account directory depends on the key type, so new Let's Encrypt accounts would break the CAA `accounturi` pins. `--key-type ec384` in `extraLegoFlags` changes only the certificate key.
- **NetBird 0.83 hides per-peer status from other users.** `netbird status` lists the peers only for the daemon's own user (root here); any other user gets the summary without them. The `netbird-pq` metrics job therefore runs as root with only `CAP_DAC_READ_SEARCH`.
- **The YubiKey guards the workstation's PQ key instead of holding it.** When the PQ recipients were set up, age-plugin-yubikey (0.5.1) had no post-quantum key type, so `workstation-pq` is a software key encrypted to the YubiKey's PIV key. As of 2026-12-11 that has changed upstream: age-plugin-yubikey 0.6.0 (2026-12-03) generates hybrid `age1tagpq1…` identities by default (ML-KEM-768 with P-256). Only the P-256 half lives in the YubiKey; the ML-KEM seed sits in a PIV data object, sealed with a PIN-protected key, and unlike the P-256 key it can be read out of the YubiKey, and the touch policy does not protect it. age 1.4.0 (2026-12-01) generates post-quantum keys by default and warns on every use of a classic one. gusto still runs 0.5.1 until nixpkgs has 0.6.0 (#816); whether the YubiKey should hold a hybrid identity is decided in #950.

Next: [---](#lab-map).

## Lab map

Every machine and every service of the [inventory](#inventory), by site: at the top each site's line with its networks, below it the hosts with the services they run, at the bottom the services bought in, by provider. A click on a service or a host draws what it depends on, what it uses, where it is backed up to and what it is reached through, and shows its entry next to the map; the names there can be clicked again. On the right of a service, one tag per endpoint tells how it is reached: `pub` public, `prox` through a proxy, `mesh` mesh only, `lan` LAN only; a click on one selects the service with that endpoint. A click on an empty spot of the map enlarges it.

<figure class="nx-labmap" data-default="mail">
<div class="stats"><div><b>7</b><span>hosts</span></div><div><b>4</b><span>managed by the flake</span></div><div><b>5</b><span>services run here</span></div><div><b>1</b><span>bought in</span></div><div><b>3</b><span>sites</span></div><div><b>4</b><span>providers</span></div></div>
<div class="nx-lm-layout">
<div class="nx-lm-map"><svg class="nx-lm-edges" aria-hidden="true"></svg>
<div class="nx-lm-sites">
<section class="site" style="flex: 1 1 200px"><div class="site-head"><div class="row"><span class="site-code">dc</span><span class="site-city">Exampleburg · data centre · Example Hosting</span></div><div class="uplink">Example Hosting · AS64497 · DC uplink · IPv4 static · IPv6</div></div><div class="hosts one"><div class="host" data-hostcard="vps" tabindex="0" role="button" aria-label="Host vps"><div class="host-top"><span class="host-name">vps</span></div><div class="host-kind">VM · VPS M</div><div class="pills"><span class="pill core">core</span><span class="pill managed">flake</span></div><div class="chips"><span class="svc stateful c-core" data-svc="login" data-host="vps"><button type="button" class="nm" title="Example IdP">Login</button><span class="x"><button type="button" class="tg" data-ep="0" title="auth.example.org · public">pub</button></span></span><span class="svc c-core" data-svc="proxy" data-host="vps"><button type="button" class="nm" title="Reverse proxy">Reverse proxy</button><span class="x"><button type="button" class="tg" data-ep="0" title="proxy.example.org · public">pub</button></span></span></div></div></div></section>
<section class="site" style="flex: 1 1 200px"><div class="site-head"><div class="row"><span class="site-code">club</span><span class="site-city">Exampletown · hackerspace · Example hackerspace</span></div><div class="uplink">None · cable · IPv4 static · IPv6</div><div class="nets"><span class="net" title="Hackerspace LAN">198.51.100.0/24 · VLAN 10</span></div></div><div class="hosts one"><div class="host" data-hostcard="pve" tabindex="0" role="button" aria-label="Host pve"><div class="host-top"><span class="host-name">pve</span><span class=ip>198.51.100.2</span></div><div class="host-kind">hypervisor</div><div class="pills"><span class="pill ext">owned by Example hackerspace</span></div><div class="guest"><div class="host" data-hostcard="club-vm" tabindex="0" role="button" aria-label="Host club-vm"><div class="host-top"><span class="host-name">club-vm</span></div><div class="host-kind">VM · Proxmox VM</div><div class="pills"><span class="pill managed">flake</span></div><div class="chips"><span class="svc stateful" data-svc="docs" data-host="club-vm"><button type="button" class="nm" title="Documents">Documents</button><span class="x"><button type="button" class="tg" data-ep="0" title="docs.example.org · through a proxy">prox</button></span></span><span class="svc" data-svc="route" data-host="club-vm"><button type="button" class="nm" title="Overlay routing peer">Route into the hackerspace</button></span></div></div></div></div></div></section>
<section class="site" style="flex: 3 1 600px"><div class="site-head"><div class="row"><span class="site-code">home</span><span class="site-city">Exampletown · home</span></div><div class="uplink">Example ISP · AS64496 · fibre · ↓600 ↑300 Mbit/s · IPv4 dynamic · IPv6 /56 dyn.<br>None · LTE · IPv4 dynamic</div><div class="nets"><span class="net" title="Home LAN">192.0.2.0/24 · VLAN 192 · DHCP router</span></div></div><div class="hosts"><div class="host" data-hostcard="router" tabindex="0" role="button" aria-label="Host router"><div class="host-top"><span class="host-name">router</span><span class=ip>192.0.2.1</span></div><div class="host-kind">router · Example Networks R1</div><div class="pills"><span class="pill core">core</span></div></div><div class="host" data-hostcard="laptop" tabindex="0" role="button" aria-label="Host laptop"><div class="host-top"><span class="host-name">laptop</span></div><div class="host-kind">laptop · Example Corp Book 14</div><div class="pills"><span class="pill lab">lab</span><span class="pill managed">flake</span><span class="pill ext">intermittent</span></div></div><div class="host" data-hostcard="nas" tabindex="0" role="button" aria-label="Host nas"><div class="host-top"><span class="host-name">nas</span><span class=ip>192.0.2.10</span></div><div class="host-kind">NAS · Example Corp NAS 4</div><div class="pills"><span class="pill managed">flake</span></div><div class="chips"><span class="svc stateful" data-svc="storage" data-host="nas"><button type="button" class="nm" title="Example S3">S3 storage</button><span class="x"><button type="button" class="tg" data-ep="0" title="s3.example.org:3900 · LAN only">lan</button><button type="button" class="tg" data-ep="1" title="s3-console.example.org · through a proxy">prox</button></span></span></div><div class="guest"><div class="host" data-hostcard="kvm" tabindex="0" role="button" aria-label="Host kvm"><div class="host-top"><span class="host-name">kvm</span></div><div class="host-kind">KVM</div><div class="pills"><span class="pill lab">lab</span></div></div></div></div></div></section>
<section class="site" style="flex: 1 1 100%"><div class="site-head"><div class="row"><span class="site-code">External</span><span class="site-city">services bought in or hosted elsewhere</span></div></div><div class="ext-groups"><div class="prov"><div class="prov-name">Example Mail</div><div class="chips"><span class="svc stateful" data-svc="mail"><button type="button" class="nm" title="Mail">Mail</button></span></div><div class="contract">30 USD/year</div></div></div></section>
</div></div>
<div class="nx-lm-aside"><div class="box nx-lm-detail"><div class="box-title">Selection</div><p class="hint">Click a service or a host to see its dependencies and details.</p></div><div class="box legend-box"><div class="box-title">Legend</div><div class="legend"><div><svg width="34" height="8" aria-hidden="true"><path d="M1 4H33" class="e-dep"/></svg>depends on</div><div><svg width="34" height="8" aria-hidden="true"><path d="M1 4H33" class="e-use"/></svg>uses (optional)</div><div><svg width="34" height="8" aria-hidden="true"><path d="M1 4H33" class="e-bak"/></svg>backed up to</div><div><svg width="34" height="8" aria-hidden="true"><path d="M1 4H33" class="e-via"/></svg>reached through</div><div><span class="svc stateful demo"><span class="nm">service</span></span> holds data <span class="svc demo"><span class="nm">service</span></span> stateless</div><div class="abbr"><span class="tg">pub</span> public · <span class="tg">prox</span> through a proxy · <span class="tg">mesh</span> mesh only · <span class="tg">lan</span> LAN only</div><div><span class="pill core">core</span><span class="pill service">service</span><span class="pill">lab</span><span class="pill managed">flake</span> criticality, managed by the flake</div></div><label class="toggle"><input type="checkbox" class="nx-lm-all"> Show every relation</label><button type="button" class="nx-lm-zoom">Enlarge</button></div></div>
</div>
</figure>

The map is generated from `inventory.json` on every docs build (`lab-map` of [nixos-homelab-inventory](https://github.com/tioan/nixos-homelab-inventory)), so it cannot go stale. SSH host keys, serials and MAC addresses are not in it. The PDF shows sites, hosts and services without the lines.

Next: [Mesh flows](#mesh-flows).

## Mesh flows

Every flow the NetBird policies allow (`terraform/netbird/`, default deny), and how each one is protected now that the mesh itself is post-quantum only in part: WireGuard's handshake is X25519 only, Rosenpass is deprecated, and NetBird's successor, a hybrid X25519 + ML-KEM-1024 pre-shared key (NetBird 0.85), runs only on some peers so far. Background: [Post-quantum cryptography](#mesh).

> **Example data**
>
> This page shows the structure of the inventory with invented hosts, services and ports. The lab's real list (host names, ports, the exact state of each flow) is kept on the private version of these docs only.

States: **done** – PQ hybrid one layer up, checked; **in progress** – change merged or being deployed; **planned** – not started; **accepted** – stays as it is, with the reason given.

| | Source → target | Port | Protocol | Carries | Sensitivity | State |
| --- | --- | --- | --- | --- | --- | --- |
| A | reverse proxy (`proxy`) → `apps`: document archive 8100, bookmarks 8101, read-later 8102, inventory 8103; `media`: photo library 8104 | see target | HTTP (backend of the mesh reverse proxy) → TLS 1.3 | documents, photos, session cookies | high | **done**: TLS 1.3 between proxy and backend, self-signed certificate per host; the proxy dials the mesh address and does not verify it, WireGuard authenticates the peer |
| B | every host → metrics ingest on `metrics` | 8200 → 8201 | HTTP with basic auth → TLS 1.3 | metrics, journals, the basic-auth passwords | high | **done**: TLS 1.3 listener with `X25519MLKEM768` and a P-384 certificate checked; senders switched; the plain port is closed |
| C | time-series database on `metrics` → home automation `hub` | 8300 | HTTP with a long-lived token | home automation states | medium | **done**: NetBird's ML-KEM PSK (hybrid X25519 + ML-KEM-1024) on the pair `metrics` ↔ `hub`, permissive, with a per-peer metric and an alert on a silent fallback to classic WireGuard; later TLS on the hub itself as a second layer |
| D | alert manager on `metrics` → `hub` webhook | 8300 | HTTP | alert texts (critical alerts only), the webhook ID | low | **done**, like C: same pair, same PSK |
| E | `hub`, router → DNS-01 proxy on `metrics` | 8400 | HTTPS with basic auth | DNS-01 challenge requests, the basic-auth password | medium | **done**, server and both clients: the DNS-01 proxy serves TLS 1.3 itself with `X25519MLKEM768` and a verified certificate; the router's ACME client uses curl built against OpenSSL 3.5 (not the router's default mbedTLS, which has no ML-KEM) and negotiates `X25519MLKEM768`, checked on the wire; the hub's ACME app uses a Go library whose defaults offer it, checked with the app's own image against a local test server |
| F | admin workstation → `hub` automation API | 8500 | HTTP | home automation actions | medium | **accepted**: only from the admin workstation |
| G | admin → dashboards on a remote site's collector | 3000 | HTTP | dashboards, login | medium | **accepted** until the collector has a certificate |
| H | admin → setup page of a test device | 8600 | HTTP | device setup | low | **accepted** |
| I | `hub` → MQTT broker at a remote site | 1883 | MQTT without TLS | sensor values | low | **accepted** |
| J | `metrics` → port-80 probes | 80 | HTTP | redirects to HTTPS only | none | **accepted** |
| K | devices → SMB on `apps` and `backup` | 445 | SMB3, encryption enforced | files | high | **accepted**: the session key comes from NTLMv2, not from X25519; a recorded NTLMv2 response can be cracked offline only if the password is weak |
| L | `hub` → ESPHome API of a device | 6053 | Noise with a pre-shared key | device state and commands | low | **accepted**: the key does not depend on X25519 |
| M | routes into the home and site networks, exit nodes | – | user traffic, mostly TLS | whatever the user sends | varies | **accepted**: no worse than without the mesh |

### Already post-quantum

- SSH everywhere: hybrid key exchange only (`mlkem768x25519-sha256`, `sntrup761x25519-sha512`).
- The web fronts on 443, the NetBird relay and signal, MQTT over TLS: TLS 1.3 with `X25519MLKEM768`.
- Object storage, the identity provider and the Nix cache use public TLS, not the mesh.
- WireGuard itself between `apps`, `backup`, `metrics` and `hub`: NetBird's ML-KEM pre-shared key, permissive. Every flow between these peers is covered at the WireGuard layer as well.

### Order

1. Home automation (C, D): later TLS on the hub as a second layer; the ML-KEM PSK is in place.

Next: [Secrets & keys](#secrets--keys).

## Secrets & keys

sops-nix with age keys: where secrets live, how to add them and how to rotate keys.

<div class="grid cards" markdown>

-   **Learn**: step by step, builds on the previous tutorial

    ---

    - [5. Create and rotate a secret](#tutorial-5-create-and-rotate-a-secret)

-   **Do**: one task, its steps

    ---

    - [Add secrets](#add-secrets)
    - [Rotate keys](#rotate-keys)
    - [Post-quantum authentication: contingency plan](#post-quantum-authentication-contingency-plan)

-   **Understand**: why it is built this way

    ---

    - [Secrets (sops-nix, age)](#secrets-sops-nix-age)

-   **Look up**: facts to look up

    ---

    *Missing:* no page yet.

</div>

Next: [Tutorial 5: Create and rotate a secret](#tutorial-5-create-and-rotate-a-secret).

## Tutorial 5: Create and rotate a secret

The password from tutorial 4 sits in the repository in plain text, and through it in the world-readable nix store. Secrets in the lab are files encrypted with [sops](https://github.com/getsops/sops) to age keys: one for the admin, one for each host that needs the secret. The repository only ever holds the encrypted file; the host decrypts it at activation, into `/run/secrets/`.

### Two keys

The admin's key decrypts and edits every file:

```bash title="admin"
mkdir -p ~/.config/sops/age
age-keygen -pq -o ~/.config/sops/age/keys.txt
age-keygen -y ~/.config/sops/age/keys.txt
```

> **Replayed in the test**
>
> In nixlab the admin key is the recovery key `admin-pq`, kept in 1Password and on paper, not as a file on gusto: gusto cannot read host secrets, and `just secrets <host>` edits them on the host and fetches the result back ([Secrets](#secrets-sops-nix-age)). The test keeps a plain key file where sops looks for one, so `admin` can do both sides.

The host makes its own key the first time it activates with `services.sopsAgePq` (`modules/sops-age-pq.nix`, the same module as in nixlab):

```nix title="lab/hosts/demo/keys.nix"
# demo's own post-quantum age key, made on demo at activation; sops-nix
# decrypts demo's secrets with it.
{
  services.sopsAgePq.enable = true;
  sops.useSystemdActivation = true;
  sops.age.sshKeyPaths = [ ];
}
```

```nix title="lab/hosts/demo/default.nix"
# demo: the first host of the practice lab.
{
  imports = [
    ./hardware-configuration.nix
    ./hello.nix
    ./keys.nix
    ./proxy.nix
  ];
  networking.hostName = "demo";
  environment.etc."lab-release".text = "demo, deployed from the practice lab\n";
  system.stateVersion = "26.11";
}
```

```bash title="admin"
git add hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
ssh root@demo cat /var/lib/sops-nix/key.txt.pub
```

The last command prints demo's public key, `age1pq1…`.

### The encrypted file

`.sops.yaml` says which keys a file is encrypted to. Then write the password hash and encrypt it in place:

```bash title="admin"
admin_key=$(age-keygen -y ~/.config/sops/age/keys.txt)
demo_key=$(ssh root@demo cat /var/lib/sops-nix/key.txt.pub)
cat > .sops.yaml <<EOF
creation_rules:
  - path_regex: hosts/demo/secrets\.yaml$
    age: $admin_key,$demo_key
EOF
printf 'htpasswd: "tutor:%s"\n' "$(openssl passwd -apr1 first-password)" > hosts/demo/secrets.yaml
sops encrypt -i hosts/demo/secrets.yaml
grep -c ENC hosts/demo/secrets.yaml
sops decrypt --extract '["htpasswd"]' hosts/demo/secrets.yaml
```

The file now holds `ENC[…]` values and the recipients; only the admin and `demo` can read it. The proxy reads the login from the secret instead of the repository:

```nix title="lab/hosts/demo/proxy.nix"
# The public entrance: nginx on port 80 in front of the service, with a login.
{ config, ... }:
{
  sops.secrets.htpasswd = {
    sopsFile = ./secrets.yaml;
    owner = "nginx";
  };
  services.nginx.virtualHosts."demo.lab.example" = {
    default = true;
    listen = [
      {
        addr = "0.0.0.0";
        port = 80;
      }
    ];
    basicAuthFile = config.sops.secrets.htpasswd.path;
    locations."/".proxyPass = "http://127.0.0.1:8080";
  };
  networking.firewall.allowedTCPPorts = [ 80 ];
}
```

```bash title="admin"
git add .sops.yaml hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
test "$(curl -s -o /dev/null -w '%{http_code}' -u tutor:practice-password http://demo/)" = 401
curl -fsS -u tutor:first-password http://demo/
git commit -qm "demo: the login's password as a sops secret"
```

On `demo` the secret is a file only `nginx` can read:

```bash title="demo"
ls -l /run/secrets/htpasswd
```

### Rotate it

Change the value with sops and deploy again; the old password stops working:

```bash title="admin"
sops set hosts/demo/secrets.yaml '["htpasswd"]' "\"tutor:$(openssl passwd -apr1 second-password)\""
nixos-rebuild switch --flake .#demo --target-host root@demo
test "$(curl -s -o /dev/null -w '%{http_code}' -u tutor:first-password http://demo/)" = 401
curl -fsS -u tutor:second-password http://demo/
git commit -qam "demo: rotate the login's password"
```

In nixlab the same steps are `just secrets <host>` (edit a host's secrets) and [Rotate keys](#rotate-keys) for the keys themselves; where secrets go: [Add secrets](#add-secrets).

Next: [Tutorial 6: Monitoring, backup and restore test](#tutorial-6-monitoring-backup-and-restore-test).

## Add secrets

App passwords, OIDC clients and the like live in `hosts/<host>/secrets.yaml`, encrypted for the host and the recovery key `admin`. The MacBook cannot decrypt these files – that is why they are edited on the host (background: [Secrets, network & access](#network)).

### Steps

1. `just sync <host>` – otherwise the host has an outdated `secrets.yaml`, and `pull-secrets` brings it back into the repo.
2. `just secrets <host>` – opens sops on the host (with its host key, no 1Password sign-in) and afterwards fetches the result into the repo via `pull-secrets`.
3. Always quote values: `key: "value"`, single quotes if the value contains `"` or `\`. An unquoted value may be read by YAML as a number or bool; sops-nix then aborts `setupSecrets` and **no** secret of that generation gets installed.
4. Add the NixOS side (`sops.secrets."<name>"`) in the host module, commit, deploy: `just ship <host> "<message>"`.

### What is not edited by hand

| File | Written by |
| --- | --- |
| `hosts/<host>/netbird.yaml` | `just netbird-key <host>` |
| `hosts/<host>/desec.yaml` | `just desec-key <host>` |
| `hosts/<host>/github.yaml` | `just github-key <host>` |
| `terraform/*/secrets.yaml` | sops on the MacBook with the workstation key from 1Password |

Everything that needs sops on the MacBook runs with the sign-in in front – see [just recipes](#just-recipes).

### Writing a recipe that handles a secret

A process's command line is visible to everyone on the machine (`ps`), its environment to the same user. So a secret never goes into a child's arguments or into an environment variable set for it: into `jq` through a pipe (`printf '%s' "$v" | jq -Rs …`, or `--rawfile k <(printf '%s' "$v")` – `printf` is a shell builtin, no process of its own), into `curl` as a header file (`-H @<(printf 'Authorization: Token %s' "$t")`) and a body file (`--data-binary @<(…)`), into `sops` with `set --value-stdin` or `scripts/sops-write.sh`, into a remote host on stdin (nixlab#395, nixlab#401).

Next: [Rotate keys](#rotate-keys).

## Rotate keys

What can be renewed how, and what to do afterwards. The recipes replace the old key at once – so commit and deploy right after.

| Key | Recipe | Afterwards | When |
| --- | --- | --- | --- |
| A host's NetBird setup key | `just netbird-key <host>` | deploy within 24 h | after a reinstall or lost client state |
| A host's deSEC token | `just desec-key <host>` | deploy at once, then `just desec-verify` | on suspicion, otherwise never |
| A host's GitHub deploy key | `just github-key <host>` | commit + deploy | on suspicion |
| Workstation commit signing key (1Password "nixlab commit signing") | new SSH key in 1Password, public half to `hosts/gusto/git-signing.pub` | commit, sign with the **old** key, deploy every host, then `just mac-switch` | on suspicion |
| ursalia's prebuild signing key | `just prebuild-signing-key` | commit, deploy every host before 01:30 | on suspicion |
| Tofu token for NetBird (service user `terraform`) | `just netbird-renew-token` | – | yearly |
| App secrets | `just secrets <host>` (see [Add secrets](#add-secrets)) | deploy | on suspicion |

### SSH host key

The SSH host key is the host's identity and no longer has anything to do with sops (admin/nixlab#950): sops-nix reads no SSH keys (`sops.age.sshKeyPaths = [ ]`), and no age key is derived from them. A new host key therefore only means:

1. Put the new public key into `inventory.json`: `just inventory-collect --force <host>`.
2. Commit and deploy before the old key is gone – every host's known_hosts comes from the inventory. On gusto: `just mac-switch`.

### A host's age key (sops recipient)

A host's age key is post-quantum (`&<host>-pq`, `/var/lib/sops-nix/key.txt`, admin/nixlab#857) and independent of the SSH host key. To replace it:

1. Make a new `key.txt` on the host: delete the old file and activate (`modules/sops-age-pq.nix` makes a new one), or generate it on the workstation with `age-keygen -pq` and copy it to `/var/lib/sops-nix/key.txt` (mode 600, owner root). The recipient is in `/var/lib/sops-nix/key.txt.pub`.
2. Put the new recipient into `.sops.yaml` as `&<host>-pq`.
3. Re-encrypt the host's files (shared ones such as `secrets/nix-cache.yaml` included) with `admin-pq`: `sops updatekeys` and `sops rotate -i` (new data key).
4. Commit and deploy. `nix flake check` (`checks.inventory-sops`, `checks.sops-recipients`) fails until `.sops.yaml` and every file the host reads have the new key.

While the host runs with the old key and the files are still encrypted to it, it keeps decrypting; once re-keyed, the new `key.txt` must be on the host before the deploy, otherwise `sops-install-secrets` fails.

### After a rotation

- Delete old keys at the other end (GitHub, deSEC and NetBird are handled by the recipe through Tofu).
- `just docs` if names or procedures changed.

### Post-quantum keys

What changes if Ed25519 and P-256 have to go: [Post-quantum authentication: contingency plan](#post-quantum-authentication-contingency-plan).

Next: [Post-quantum authentication: contingency plan](#post-quantum-authentication-contingency-plan).

## Post-quantum authentication: contingency plan

What to do with the lab's **authentication** keys (SSH user and host keys, git signing, deploy keys, NetBird peer auth) if attacks on Ed25519 and P-256 become practical. Nothing here is switched on; it is the plan for the day it is needed ([#857](https://github.com/admin/nixlab/issues/857), step 6).

Key exchange is already post-quantum everywhere for SSH (#858, #861, #862). Authentication is different: a broken signature only enables **live** attacks (impersonating a host or a user while the attacker is on the path), nothing recorded today becomes readable later. That is why the lab keeps its classical keys and the YubiKey for now and only prepares this plan.

### Where things stand (2026-12-06)

- **OpenSSH 10.6** has the hybrid signature type `ssh-mldsa44-ed25519` enabled by default, for user keys and host keys, but with the lowest preference ([release notes 10.6](https://www.openssh.org/txt/release-10.6), [`myproposal.h`](https://github.com/openssh/openssh-portable/blob/V_10_6_P1/myproposal.h)). Generated with `ssh-keygen -t mldsa44-ed25519`. Certificates are `ssh-mldsa44-ed25519-cert`; a CA of that type needs 10.6p2. ssh-agent handles it. Both ends need 10.6. A hybrid key stays secure as long as **either** ML-DSA-44 or Ed25519 holds.
- **No hardware token can hold it.** OpenSSH has no `-sk` (FIDO) variant and its PKCS#11 code only does RSA, ECDSA and EdDSA. Yubico runs a PQC beta on new hardware, "not production use", no date, nothing about SSH; a YubiKey 5 cannot be upgraded ([Yubico](https://www.yubico.com/pqc-beta-program/)).
- **1Password's agent** knows only Ed25519 and RSA ([1Password](https://www.1password.dev/ssh/manage-keys/)); a [feature request](https://www.1password.community/developers-69/feature-request-post-quantum-ssh-key-support-ml-dsa-26388) has no answer. Secretive neither ([#816](https://github.com/maxgoedjen/secretive/issues/816)).
- **YubiKey PIV RSA-3072/4096**: needs firmware 5.7+ (ours is 5.8) and yubico-piv-tool 2.5+ ([Yubico PIV](https://docs.yubico.com/hardware/yubikey/yk-tech-manual/yk5-apps-piv.html)); nixpkgs ships `libykcs11.dylib` on darwin. RSA-3072 counts only as a stopgap. Untested here: `rsa-sha2-512` end to end through ykcs11, and nixpkgs' ssh-agent refuses a provider from the nix store unless it is allowed with `-P` ([ssh-agent(1)](https://man.openbsd.org/ssh-agent.1)).
- **git SSH signing** with the hybrid key works (`ssh-keygen -Y sign`, also through the agent; `git log --show-signature` shows "Good … MLDSA44-ED25519"), as long as `gpg.ssh.program` is not 1Password's `op-ssh-sign`.
- **GitHub** accepts only RSA, ECDSA and Ed25519 ([docs](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/checking-for-existing-ssh-keys), [discussion](https://github.com/orgs/community/discussions/214640)); new RSA keys need ≥ 3072 bits ([changelog](https://github.blog/changelog/2026-09-22-security-improvements-for-ssh)). Its key exchange is already `mlkem768x25519-sha256`.
- **NetBird** peer auth (#841) signs with Ed25519 only. Go has `crypto/mldsa` since 1.27 and `x/crypto/ssh` the hybrid type since v0.60.0, but NetBird is still on Go 1.26 ([go.mod](https://github.com/netbirdio/netbird/blob/main/go.mod)).
- **Apple's OpenSSH** (`/usr/bin/ssh`, sshd on zorlock and gusto) is 10.5p1: no hybrid keys until macOS ships 10.6.
- The NixOS hosts run 26.11 with `hostKeys` RSA-4096 + Ed25519; the RSA host key exists but is not in `inventory.json`.
- Filippo Valsorda's follow-up to [What to Make of the NSA Advisory](https://words.filippo.io/nsa-advisory/) is not out yet.

### Stages and triggers

| Stage | What happens | Trigger (any one) |
| --- | --- | --- |
| **0 Watch** (now) | nothing; re-check the sources above when one of them moves | – |
| **1 Prepare** | new keys are **added** next to the old ones; nothing is preferred or removed | a credible publication of a classical attack on 256-bit curves; Filippo's follow-up recommending a concrete move for authentication; NSA, BSI or NIST setting a date to retire Ed25519/P-256 for signatures |
| **2 Switch** | the new keys are **preferred**, then the classical ones **removed** | a demonstrated key recovery for Ed25519 or P-256, or an attack priced within reach of more than a nation state |
| (upgrade) | hardware-backed PQ keys replace file keys | a YubiKey (or other token) with ML-DSA for SSH in production, 1Password supporting the hybrid type, GitHub accepting it |

Stage 1 is cheap and fully reversible; it can also be done without a trigger once the rehearsal (below) has passed.

### Per key class

Order: host keys before user keys (clients must know a host's new key before they prefer it), the signer list before signing keys, GitHub last (it cannot take the target type).

#### 1. SSH host keys and known_hosts

Target: `ssh-mldsa44-ed25519`; stopgap: the existing RSA-4096 host key.

1. **Stage 1:** add `{ type = "mldsa44-ed25519"; path = "/etc/ssh/ssh_host_mldsa44_ed25519_key"; }` to `services.openssh.hostKeys` in `modules/ssh.nix` (NixOS 26.11 has it in the default list; 26.05 does not). Deploy; sshd generates the key on start.
2. `just inventory-collect --force <host>` puts the second key into `sshHostKeys`; `profiles/known-hosts.nix` hands both to every host. Deploy every host and `just mac-switch` before step 3.
3. **Stage 2:** clients prefer it: `HostKeyAlgorithms ^ssh-mldsa44-ed25519` in gusto's final `Host *` (`hosts/gusto/ssh.nix`) and in `programs.ssh.extraConfig` for the deploy and push units. Later drop Ed25519 from the clients' `HostKeyAlgorithms`.
4. **Keep the Ed25519 host key file** as the host's identity (`inventory.json`, known_hosts); it has nothing to do with sops any more, which uses only the PQ age keys (`sops.age.sshKeyPaths = [ ]` in `profiles/common.nix`, #950, see [Rotate keys](#rotate-keys)). Removing it from sshd and from the inventory are separate steps.
5. **OpenWrt** (gruffi, switches, APs; OpenSSH 10.6p2): `ssh-keygen -t mldsa44-ed25519 -f /etc/ssh/ssh_host_mldsa44_ed25519_key -N ''`, a `HostKey` line in the sshd config (`openwrt/*/gen-files.sh` for new images), reload with `kill -HUP` – never `init.d/sshd restart` over SSH.
6. **macOS hosts** (zorlock): wait for Apple's OpenSSH 10.6, or run nixpkgs' sshd there. Until then RSA via `HostKeyAlgorithms ^rsa-sha2-512` after adding the RSA host key to the inventory.
7. **initrd sshd** on remote-collector (`hosts/remote-collector/initrd-ssh.nix`): second `hostKeys` entry, only used for unlocking – last.
8. **GitHub's host keys** are out of our hands; with PQ key exchange only a live man in the middle could use a broken one.

Way back: remove the client preference (one line), redeploy. The old key never left.

#### 2. User SSH keys (gusto → lab)

Target: **two keys per login** – the YubiKey's FIDO key (possession, touch) **and** an `ssh-mldsa44-ed25519` file key (post-quantum). sshd requires both with `AuthenticationMethods publickey,publickey` ([sshd_config(5)](https://man.openbsd.org/sshd_config.5)); a login with one key alone fails. That keeps the hardware factor, which a file key alone would lose.

1. **Stage 1:** one hybrid key per target, generated on gusto with a passphrase (`ssh-keygen -t mldsa44-ed25519 -f ~/.ssh/pq/<target>`), the private half backed up in 1Password as a document (not as an SSH item, which it cannot hold). Loaded into nixpkgs' `ssh-agent`, not 1Password's.
2. Add the public half to the host's `openssh.authorizedKeys.keys` (next to `adminKeys`) and deploy. Nothing changes yet: either key alone still logs in.
3. In `hosts/gusto/ssh.nix` the YubiKey `Match` blocks (`ykBlocks`) get the hybrid key as a second `IdentityFile`; `IdentityAgent none` must then become the nixpkgs agent socket, since the hybrid key is not in 1Password.
4. **Stage 2:** `AuthenticationMethods publickey,publickey` in `modules/ssh.nix` – first only inside the mesh `Match LocalAddress` block (root), then for admin. From then on the 1Password Ed25519 key is no fallback any more; the fallback is the hybrid key plus 1Password's key, still two keys.
5. **Stopgap if the hybrid type misbehaves:** YubiKey PIV RSA-3072 through `libykcs11` (`ssh-agent -P '/nix/store/*'`, `ssh-add -s`), tested on tummi first.

Way back: drop `AuthenticationMethods` (one line), deploy. Keys stay authorized.

#### 3. GitHub (git over SSH, the hosts' deploy keys)

Target: RSA-4096 until GitHub accepts the hybrid type.

- gusto's `github.com` key: an RSA-4096 key in 1Password (it supports RSA 4096) or on the YubiKey's PIV, added to the account next to the Ed25519 one; `IdentityFile` in `hosts/gusto/ssh.nix`.
- Deploy keys of the hosts' `/etc/nixos` checkouts: `just github-key <host>` with `-t rsa -b 4096` instead of `-t ed25519` (`just/tofu.just`). Low priority: they are read-only, and git-deploy checks every commit's signature anyway.

Way back: the Ed25519 keys stay registered until stage 2 ends.

#### 4. Git signing

Target: `ssh-mldsa44-ed25519` file key, signing through `ssh-keygen -Y` (git's default `gpg.ssh.program`), not `op-ssh-sign`.

1. New key on gusto, public half to `hosts/gusto/git-signing-pq.pub`, entry `admin-pq` under `trusted` in `git-signers.nix`.
2. Deploy every host (and `just mac-switch`) **before** the key signs a commit on main – a host with the old list refuses the new signature (same rule as in [Rotate keys](#rotate-keys)). Every host runs OpenSSH 10.6p2, so its `ssh-keygen -Y verify` knows the type.
3. Switch `user.signingKey` and the signing program in `hosts/gusto/home.nix`; the YubiKey `git-signing` key and the 1Password key stay in the list until stage 2.
4. ursalia's prebuild key: `just prebuild-signing-key` with `-t mldsa44-ed25519` (`just/secrets.just`), deploy every host before 01:30.
5. Consequence: GitHub shows these commits as "Unverified". The lab does not rely on that badge.

Way back: `user.signingKey` back to the old key; the list keeps both.

#### 5. Other deploy and service keys

- ursalia's push keys to cuckoosegg and remote-collector (`just/secrets.just`, push deploy): `-t mldsa44-ed25519`, then redeploy the target before ursalia uses the new key.
- Agent gate keys (`agent-read`, `agent-test`, held in 1Password): move to hybrid file keys like the user keys.
- The agent-test VMs' throwaway keys (the `agent-test` module of the input `nixos-agent-gate`): change the type; no rollout needed.

#### 6. NetBird peer-auth signing key (#841)

Ed25519 only upstream; there is nothing to switch. A broken key would let an attacker impersonate peers to Signal and Relay – the same as today's shared relay secret – while the tunnel itself (WireGuard, X25519) is the bigger gap anyway (#857 step 4). Action: once NetBird moves to Go ≥ 1.27, ask upstream for ML-DSA tokens; `NB_PEER_AUTH_PUBLIC_KEYS` already takes a list, so a later rotation can run old and new keys side by side.

### Rehearsal

Before stage 1 is needed, rehearse it once on **tummi** (runs the agent tests already, exposes nothing) with the dead-man switch from [Test a branch](#with-automatic-rollback-just-try-confirm):

1. Branch with: the hybrid host key in `hostKeys`, a hybrid user key in tummi's `authorizedKeys`, and `AuthenticationMethods publickey,publickey` for the mesh `Match` block.
2. `just try-confirm tummi 10` – if the new login does not work, do not answer `y`: tummi switches back on its own at the deadline.
3. Check from gusto: `ssh -o HostKeyAlgorithms=ssh-mldsa44-ed25519 -v root@tummi.peer.homelab.example true` (host key), a login with only the YubiKey (must fail), with both keys (must succeed), and a commit signed with the hybrid key verified by tummi's `ssh-keygen -Y verify` against the new signer list.
4. Then the PIV RSA-3072 path once, in the same way.
5. Undo with `just release tummi && just deploy tummi`, write the result into #857.

### Way back in general

Every stage only adds or prefers; nothing is deleted before stage 2 is finished and has run for a while. Rolling back means removing one preference line (`HostKeyAlgorithms`, `AuthenticationMethods`, `user.signingKey`) and deploying. Keys removed in stage 2 stay in 1Password (private halves) and in git history (public halves).

Next: [Secrets (sops-nix, age)](#secrets-sops-nix-age).

## Secrets (sops-nix, age)

Every host file is encrypted for exactly two recipients: the host's post-quantum age key (`&<host>-pq`, `/var/lib/sops-nix/key.txt`) and the recovery key `admin-pq` (1Password plus an offline paper copy). So the MacBook cannot read host secrets – `just secrets <host>` edits them on the host and fetches the result back. Encrypting for a host, on the other hand, works anywhere (only the public key is needed); that is exactly what `netbird-key` and `desec-key` use.

| File | Recipients | Contents |
| --- | --- | --- |
| `hosts/<host>/secrets.yaml` | host + admin | Deploy key, app passwords, OIDC clients, restic |
| `hosts/<host>/netbird.yaml` | host + admin | NetBird setup key (from Tofu) |
| `hosts/<host>/desec.yaml` | host + admin | deSEC token (from Tofu) |
| `hosts/<host>/github.yaml` | host + admin | GitHub deploy key (from `just github-key`) |
| `hosts/<host>/waf.yaml` | host + admin | the WAF bouncer's key (from `just waf-key`, see [WAF](#web-application-firewall)) |
| `terraform/*/secrets.yaml` | workstation + admin | API tokens for the providers |

The workstation decrypts with a post-quantum age key (`workstation-pq`, #857, #950): while the YubiKey is plugged in, its PIV key decrypts the encrypted key file (a touch covers 15 s, no PIN), otherwise the key comes from 1Password; `SOPS_AGE_KEY_CMD` (`sops-age-key`) picks the way, and the key is never a plain-text file (admin/nixlab#651). `env.sh` in each Tofu module decrypts the tokens into unexported variables of the respective recipe's shell: only the `tofu` process gets them in its environment (`tf_env` and `tf_tofu` in `terraform/lib.sh`), and from it the module's provider plugins - not `jq`, `curl`, `git`, `ssh` or `sops`, which the recipe also runs (admin/nixlab#474). No module has a `local-exec` provisioner or an `external` or `http` data source that would pass them on.

Next: [Services](#services).

## Services

Publishing and running services: modules, container images, mail.

<div class="grid cards" markdown>

-   **Learn**: step by step, builds on the previous tutorial

    ---

    - [3. Publish the first service, mesh only](#tutorial-3-publish-the-first-service-mesh-only)

-   **Do**: one task, its steps

    ---

    - [Publish a new service](#publish-a-new-service)
    - [Update a container image](#update-a-container-image)
    - [Set up mail sorting for an account](#set-up-mail-sorting-for-an-account)
    - [Connect a mail client over IMAP and SMTP](#connect-a-mail-client-over-imap-and-smtp)
    - [Connect a mail client over JMAP](#connect-a-mail-client-over-jmap)
    - [Snooze mail until a date](#snooze-mail-until-a-date)
    - [Webmail plugins (Bulwark)](#webmail-plugins-bulwark)
    - [Run and update OpenTodo](#run-and-update-opentodo)
    - [Run OpenTodoFamily](#run-opentodofamily)
    - [Mealie recipes on a techo5 Show](#mealie-recipes-on-a-techo5-show)
    - [RSS with Miniflux](#rss-with-miniflux)
    - [Check text with the own LanguageTool server](#check-text-with-the-own-languagetool-server)

-   **Understand**: why it is built this way

    ---

    *Missing:* no page yet.

-   **Look up**: facts to look up

    ---

    - [Services](#services-1)
    - [Modules](#modules)

</div>

Next: [Tutorial 3: Publish the first service, mesh only](#tutorial-3-publish-the-first-service-mesh-only).

## Tutorial 3: Publish the first service, mesh only

A service on a host is a NixOS module in the host's directory. This one is a small web page, and it is meant for the lab's own devices only: its port is open on the mesh interface and nowhere else.

### The service

```nix title="lab/hosts/demo/hello.nix"
# A small web service, reachable only from the mesh.
{ pkgs, ... }:
{
  services.nginx = {
    enable = true;
    virtualHosts.hello = {
      listen = [
        {
          addr = "0.0.0.0";
          port = 8080;
        }
      ];
      root = pkgs.writeTextDir "index.html" "hello from demo\n";
    };
  };
  # The port is open on the mesh interface only, not on the public one.
  networking.firewall.interfaces.eth1.allowedTCPPorts = [ 8080 ];
}
```

`default.nix` imports it:

```nix title="lab/hosts/demo/default.nix"
# demo: the first host of the practice lab.
{
  imports = [
    ./hardware-configuration.nix
    ./hello.nix
  ];
  networking.hostName = "demo";
  environment.etc."lab-release".text = "demo, deployed from the practice lab\n";
  system.stateVersion = "26.11";
}
```

### Deploy and try it

From `admin`, which is in the mesh:

```bash title="admin"
git add hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
curl -fsS http://demo:8080/
git commit -qm "demo: hello service, mesh only"
```

On `demo`, the service listens on all addresses, but the firewall lets port 8080 in on `eth1` only:

```bash title="demo"
ss -ltn | grep ':8080'
iptables -S nixos-fw | grep 'dport 8080'
```

> **Replayed in the test**
>
> The test network (`eth1`) stands in for the NetBird mesh. In nixlab the mesh interface is `nb-mesh`, and which device may reach which port is also a NetBird policy (`terraform/netbird`, see [Network](#network)). Where a service belongs and how it gets a name: [Publish a new service](#publish-a-new-service).

Next: [Tutorial 4: Put the service behind SSO and the proxy](#tutorial-4-put-the-service-behind-sso-and-the-proxy).

## Publish a new service

Services behind SSO and mesh-only services are named after the product (`mealie`, `grafana`), public services without SSO get a neutral name or keep the one their links depend on (#603); new web services on grammi use PostgreSQL. First decide how the service should be reachable – that decides which files change.

| Reachability | For | Examples |
| --- | --- | --- |
| Mesh only | admin UIs, services for your own devices | `garage-ui`, `ollama` |
| Public behind the reverse proxy with SSO | web apps that should work on the road without the NetBird app | `mealie`, `grist`, `grafana`, `paperless` |
| Directly public | services with their own login, for machines or everyone | `auth`, `s3.aldrin` |

### Mesh only

1. On the host a vhost with `lab.vhosts.<name> = { port = …; meshOnly = true; }` – certificate via DNS-01 (deSEC), mesh-only allow list, security headers and the maintenance switch come with it ([web baseline](#the-vhost-helper)). `meshOnly` also enters the name in `lab.meshNames` (`modules/mesh-names.nix`); a service without `lab.vhosts` (a Caddy, Traefik) sets `lab.meshNames` itself.
2. `just host-roles` – the name lands in `lib/host-roles.json` (`meshNames`), from which `terraform/netbird/mesh-services.tf` makes a NetBird DNS zone of its own with A/AAAA record(s) on the mesh address(es) of every host that serves it; public DNS does not know the name. `nix flake check` fails until the file is up to date.
3. `just netbird-apply` – since NetBird 0.81 new zones reach the clients without a restart.
4. If the service gets a certificate via DNS-01: `just desec-names` and `just desec-apply` – every deSEC token may only write the `_acme-challenge` records of its host's names (`terraform/desec-tokens/acme-names.json`, derived from `security.acme.certs`). `nix flake check` fails until the file is up to date.
5. Deploy the host, `just topology` (new vhost).

### Public behind the reverse proxy

For services on grammi:

1. An entry in `hosts/grammi/proxy-services.json`: name → app, port, Pocket ID groups, optionally `start` (where `/` redirects to). Tofu (`reverse-proxy.tf`), Traefik and `topology.nix` read the same file; the proxy reaches every app through Traefik `:8090`.
2. The service listens on `127.0.0.1` only – Traefik connects over loopback, nothing more is needed ([apps on grammi](#apps-on-grammi-only-through-traefik-8090)).
3. `just dns-gen`, `just dns-push`: the CNAME `<name>` → `netbird-proxy.homelab.example` is generated from the same file (`hosts/grammi/netbird-proxy.nix`) – push it a few minutes before the apply, otherwise the resolver caches NXDOMAIN.
4. Deploy grammi first, then `just netbird-apply`. At the end it runs `just netbird-proxy-certs`: it requests every new name once from outside so the proxy fetches its certificate, then restarts `netbird-proxy` once – otherwise the dashboard hangs at "Issuing certificate…" (NetBird discussion #7118).

Services on other hosts get a resource of their own in `terraform/netbird/reverse-proxy.tf` with the host as peer target (examples: `paperless` on ursalia – SSO for the app, share links under `/share/` without login –, `doku` on aldrin). Its name goes into `terraform/netbird/proxy-names.json` (resource name → name), the resource takes it from there (`domain = local.proxy_names.services.<resource>`) and gets added to the `check` block at the end of the file. Here too: `just dns-gen` and `just dns-push` first, `just netbird-apply` takes care of the certificates.

**One name, several paths** (public and SSO side by side, or a path blocked): list the service in `local.path_services` in `reverse-proxy.tf` – path, `access_action` (`inherit` = SSO, `bypass` = no login, `block` = 403), options – and take its targets from `local.path_targets`. The helper builds one target per path, switches them all to the maintenance page together and checks the rules at plan time: bypass/block paths end in `/`, the catch-all `/` is `inherit`, a target with a secret header stays `inherit`. Then add the paths to `just netbird-proxy-smoke` (public-side check with `curl --resolve`) and run it after the apply, in maintenance mode too.

### Directly public

nginx vhost on the host (ACME via DNS-01), the name as `lab.dnsAliases."<name>"` in the host's configuration (a CNAME to the host, `modules/dns-lab.nix`; then `just dns-gen`, `just dns-push`), CrowdSec reads the nginx logs. Only for services that have a login of their own anyway. Further records: [Add public DNS records](#add-public-dns-records).

### Afterwards

- Docs: [Services](#services-1), and [Contents of hosts/&lt;host&gt;/](#contents-of-hostshost) if new files appear there.
- Dual stack wherever possible (A and AAAA).
- Maintenance switch and error pages: [maintenance mode](#adding-a-service) – automatic on grammi, one entry in the host elsewhere.

Next: [Update a container image](#update-a-container-image).

## Update a container image

The few services that run as Podman containers (on ursalia: Bambuddy, HealthLog, miniflux-ai, ph-intercept, the ESPHome builder; on grammi: Intruvia) pull their images by digest, not by tag. A tag such as `latest` or `1.3.1` is whatever the registry says it is today; a digest is the content itself, just as a fetcher's hash is in Nix. Nothing updates on its own: there is no `podman auto-update` and no auto-update label. [`modules/container-pins.nix`](modules/container-pins.nix) refuses to evaluate a host that has either (admin/nixlab#305).

### Where the pins are

`hosts/<host>/container-images.json`, one entry per container:

```json
"healthlog": {
  "image": "ghcr.io/mbombeck/healthlog",
  "tag": "v1.47.6",
  "digest": "sha256:2f88…",
  "source": "https://github.com/MBombeck/HealthLog"
}
```

`tag` only says which tag the digest was read from. What gets pulled is `image@digest`. `source` is where the version check looks for releases.

### How a new version shows up

The weekly version check on zorlock lists every pin as a target of kind `container`, with the tag as the pinned version, and compares it with the newest stable GitHub release of `source`. A newer release appears there as `update`, with its release notes.

Every pin with a GitHub `source` is also watched by [`modules/pinned-releases.nix`](modules/pinned-releases.nix) as `container-<name>`: once a newer stable release has been out for a week, `PinnedPackageNewerRelease` fires ([#553](https://github.com/admin/nixlab/issues/553)). Once a day the same module (writer `pinned-advisories`) also compares the tag with the published GitHub security advisories of `source`; an affected tag fires `PinnedPackageAdvisory` without a waiting period ([#649](https://github.com/admin/nixlab/issues/649)). OpenInvento is built on the host from upstream's main and has no release to compare with.

### Weekly pull requests

Every Sunday at 10:00 ursalia's `bump-prs` job ([`modules/bump-prs.nix`](modules/bump-prs.nix), [#837](https://github.com/admin/nixlab/issues/837)) looks at every pin of `hosts/*/container-images.json`. For each one with a newer release tag it pushes a branch `bump/container-<host>-<name>-<tag>` with tag and digest moved, builds that host, runs `nix flake check --no-build` and opens a pull request. The pull request quotes the GitHub release notes of every stable version since the pinned one; they are upstream's text, shown in code blocks so that nothing in them turns into a link or a mention.

Nothing is merged automatically. Read the notes, then `just merge bump/container-<host>-<name>-<tag>`. The build does not pull the image, so it does not show that the new container starts: check the service after the deploy. A newer tag, a moved `main`, a failed build and a branch with someone else's commit are handled as for the [flake inputs](#inputs-and-their-pins). Two containers of one host change the same file: after merging one, `systemctl start bump-prs` on ursalia rebuilds the other.

Renovate was considered and left out: it could move tag and digest with a custom manager, but needs an app or a service of its own with write access to the repository, and would not build the host.

### Bump by hand

```bash
just container-bump ursalia healthlog
```

It takes the newest release tag of the image (the same choice as the weekly job, [`modules/container-bump.sh`](modules/container-bump.sh)) (`1.2.3` or `v1.2.3`: no betas, dev builds or per-architecture tags), reads its digest with skopeo and writes both into the JSON. It prints the old and new tag and where the release notes are. To pin a particular tag, give it as the third argument: `just container-bump ursalia bambuddy 1.3.0`. Nothing on the host changes yet.

Then read the release notes, commit and deploy:

```bash
just deploy ursalia
```

Per service, before deploying:

- **HealthLog**: migrations are forward-only. The container writes a pg_dump to `/var/lib/healthlog/backups` before migrating, so the way back is reverting the bump and restoring that dump.
- **Bambuddy**: also migrates on start; the way back is reverting the bump plus the nightly pg_dump.
- **Intruvia** (grammi): a bump also needs the new `bundleSha256` in `hosts/grammi/intruvia.json`, from the release asset `intruvia-deployment-<version>.tar.gz.sha256`; until then the build fails and the weekly pull request stays a draft. Accounts and settings are in `/var/lib/intruvia/runtime`, in grammi's restic job. Version 0.6.0 converts the account store once and 0.3.0 cannot read the result: the way back is the restic snapshot from before.
- **ESPHome builder**: the Home Assistant add-on updates itself and runs ahead until the next bump. Its version-match policy has to stay at "release" (Settings > Send builds), which accepts any stable release on the builder's side.

### A new container

Add an entry to the host's `container-images.json` (the recipe needs `image` and `source` in it; take `tag` and `digest` from `just container-bump`), import `modules/container-pins.nix` in the container's file, and set `image = config.services.containerPins.images.<name>.ref`. An image built on the host itself sets `pull = "never"` instead (OpenInvento).

Next: [Set up mail sorting for an account](#set-up-mail-sorting-for-an-account).

## Set up mail sorting for an account

Stalwart on sunni sorts and tags incoming mail with Sieve (admin/nixlab#1124). The rules are one global script, `homelab-sort`, from `hosts/sunni/stalwart-sieve-scripts.nix`; each account switches it on once by including it in its own filter script. Changes to the rules go through Nix, never through the account.

### What the rules do

New mail lands in the Inbox first, so you see everything (decision 24b, admin/nixlab#1132). At delivery only the tags are set and reports filed. **Archiving sorts:** whatever you archive (Bulwark's archive button, a swipe in Apple Mail, any client) is checked within a minute by the archive sort on sunni with every rule below; mail a rule matches moves to its folder, the rest stays in `Archive`. Stalwart cannot run Sieve when a message is moved, so `mail-archive-sort` (`hosts/sunni/mail-resort.nix`, the Go tool `jmap-archive-sort` since admin/nixlab#1292) replays the rules with Stalwart's own interpreter. Its logs (`/var/lib/mail-archive-sort`, one per run that moved something) are removed after 14 days, so a revert of the archive sort is possible for 14 days only.

| Mail | Result | When |
| --- | --- | --- |
| received without TLS | tag `ohne-tls` | delivery |
| received with TLS 1.2 | tag `tls12` | delivery |
| received over IPv6 | tag `ipv6` | delivery |
| to a DMARC/TLS-RPT report address (`dns.reports`, `reportsAddress` in `lib/mail.nix`) | folder `Reports` | delivery |
| GitHub or Codeberg notification | folder `Inbox/GitHub/<owner>/<repo>` (from `List-ID`) | archiving |
| discussion list (has `List-Post`) | folder `Inbox/Mailing lists/<list address>` | archiving |
| to `<user>+<detail>@…` | folder `Inbox/<Detail>` (or under a category), only if it exists | archiving |
| from a known service | folder `Inbox/<category>/<service>` | archiving |
| newsletter (`List-Id` without `List-Post`) | folder `Inbox/Newsletter` | archiving |
| GitHub or Codeberg notification about your own action (`X-GitHub-Sender` / `X-Forgejo-Sender` is your login, not GitHub CI results) | read, folder `Inbox/<forge>/<owner>/<repo>` at once (without a `List-ID`: `Archive`, then sorted) | delivery |

Services, categories and what sorts at delivery are in `hosts/sunni/mail-service-folders.nix`: a service is a line with its sender domains, `ownActivity` the forge logins counted as yours (Sieve patterns: `*[bot]` adds every GitHub bot such as CodeRabbit, whose mail is then read and filed like your own, CI results excepted); `atDelivery` names the rule groups (or single services such as `"DHL"`) that sort at delivery instead of on archiving.

The tags come from the header `X-Homelab-Transport`, which a system script writes for every message received over SMTP (`tls=…; ip=…`, plus `via=aldrin` for mail through the backup MX; then the values describe aldrin's hop). Mail sent by our own clients gets no header and no tag.

### Once per account, in Bulwark

1. Create the tags `ohne-tls`, `tls12` and `ipv6` (as for the flag colours, #1094).
2. Open the filter settings and switch to the raw Sieve editor.
3. Add, below the line `# --- External rules (managed outside Bulwark) ---` (create the line if it is not there):

   ```sieve
   require ["include"];
   include :global "homelab-sort";
   ```

4. Validate and save. Bulwark's visual rules stay as they are; the section below the marker is kept when the visual builder saves.

Accounts: `admin@homelab.example`, `ops@homelab.example`, `mail@personal.example`, `mail@family.example`. Send-only accounts receive nothing and need nothing.

### Undo a faulty archive sort run

A run that moved something writes its own log, `/var/lib/mail-archive-sort/archive-sort-YYYYMMDDTHHMMSSZ.jsonl` (time in UTC). A revert covers exactly one such file. On sunni:

1. **Stop the timer and the push trigger first:** `systemctl stop mail-archive-sort.timer mail-archive-sort-listen.path`. A revert puts the mail back into `Archive`; with one of the two still on, the next run sorts it again.
2. `systemctl start mail-archive-sort-run@revert-archive-sort-20261220T100000Z.jsonl`, then read the report: `journalctl -u 'mail-archive-sort-run@*' -o cat --since -5min`.
3. Fix the cause. Only then `systemctl start mail-archive-sort.timer mail-archive-sort-listen.path`.

The revert **leaves a message alone** that is not where the logged run put it any more, and lists it as skipped.

### Alerts of the archive sort

- `MailArchiveSortErrors`: the server keeps refusing moves of an account for 10 minutes. A single failed run does not alert.
- `MailArchiveSortStalled`: no run in which every account succeeded for 10 minutes: the timer is off (also during a long revert) or an account keeps failing. The journal names the account: `journalctl -u mail-archive-sort`.
- `MailArchiveSortReplayErrors`: messages the rules could not be replayed on; they stay in `Archive`.
- `MailArchiveSortListenerDown`: the push trigger has no connection; the timer still sorts every minute.

### Check

Send a mail from outside and look at its headers: `X-Homelab-Transport: tls=TLSv1.3; ip=…`. Stalwart's log shows the Sieve result (`journalctl -u stalwart` on sunni). The VM test `just test-vm stalwart-sieve` runs the same scripts.

Next: [Connect a mail client over IMAP and SMTP](#connect-a-mail-client-over-imap-and-smtp).

## Connect a mail client over IMAP and SMTP

Stalwart on sunni serves IMAP and SMTP submission to mail programs. This page gives the server settings, says how a device gets its own app password, and lists what to check after the setup. Apps that speak JMAP instead use other settings: see [Connect a mail client over JMAP](#connect-a-mail-client-over-jmap).

### Settings

The settings are the same for every mailbox:

| | Server | Port | Security | User |
| --- | --- | --- | --- | --- |
| Incoming (IMAP) | `sunni.homelab.example` | 993 | SSL/TLS | the address |
| Outgoing (SMTP) | `sunni.homelab.example` | 465 | SSL/TLS | the address |

Every mail domain publishes SRV records for these two services (`hosts/sunni/mail-dns.nix`), so clients that look them up need only the address.

### App password per device

Each device gets its own app password. The main password stays in 1Password and goes into no client; this also limits the damage of a lost device to one revocable secret. From the workstation, with the mailbox's 1Password item tagged `stalwart` in place (see `just mail-password`):

```bash
just mail-app-password admin@homelab.example iPhone
```

Stalwart generates the secret. The recipe stores it straight in a new 1Password login `<address> – <device>` (vault Private, tag `stalwart-app`) and never prints it.

- `just mail-app-passwords <address>` lists a mailbox's app passwords, without the secrets.
- `just mail-app-password-revoke <address> <device or id>` revokes one and archives its 1Password item. Use it for a lost device or an old Mac.
- Stalwart's web UI (mesh only) shows them too.

### Set up a device

- Mac: System Settings → Internet Accounts → Add Account → Add Other Account… → Mail account. If Mail picks other settings, turn off "Automatically manage connection settings" in Mail → Settings → Accounts and enter the values above by hand.
- iPhone: Settings → Apps → Mail → Mail Accounts → Add Account → Other → Add Mail Account, type IMAP, the values above.

### Check

Send and receive from each device. A reply must show the right sender address. Sent, Drafts and Trash must land in the server's folders, not in "On My Mac" or "On My iPhone".

Next: [Connect a mail client over JMAP](#connect-a-mail-client-over-jmap).

## Connect a mail client over JMAP

Stalwart on sunni speaks JMAP next to IMAP and SMTP. This page says where the JMAP server is, how a client finds it, how it signs in, and what to change for a new app. The facts come from setting up the iOS app Plume (admin/nixlab#1189, admin/nixlab#1195). IMAP and SMTP settings are in [Connect a mail client over IMAP and SMTP](#connect-a-mail-client-over-imap-and-smtp).

### Server

JMAP lives at `https://mail.homelab.example` (`services.stalwart.url`, `hosts/sunni/stalwart-web.nix`). It does not live at `sunni.homelab.example`: nginx there rejects unknown SNI on port 443 (admin/nixlab#234), so a client given that host name reports a TLS error. `/.well-known/jmap` redirects to `/jmap/session`.

### Autodiscovery

Every mail domain publishes an SRV record (RFC 8620, section 2.2; `hosts/sunni/mail-dns.nix`, admin/nixlab#1189):

```text
_jmap._tcp.<domain>  SRV  0 1 443 mail.homelab.example.
```

A client that looks up SRV finds the server from the mail address alone. Plume does not (report to its developer pending, admin/nixlab#1195): enter the server `https://mail.homelab.example` by hand there.

### Sign-in

Clients sign in with OAuth and the account's **main password**. Stalwart refuses app passwords for OAuth by design; the journal says "App passwords and API keys cannot be used for OAuth sign-in." App passwords (`just mail-app-password`) stay for IMAP and SMTP. They also work for JMAP with Basic auth: `mail-resort` uses them that way on loopback (`http://127.0.0.1:8080`, checked 2026-12-13); through `https://mail.homelab.example` this is not checked.

### OAuth client per app

A native app signs in under a fixed client id. Stalwart only accepts ids it knows, so each app needs an `OAuthClient` in the provision (`provision.objects.OAuthClient`, reconciled):

| App | Entry | File |
| --- | --- | --- |
| Bulwark (webmail) | `bulwark` | `hosts/sunni/webmail.nix` |
| Plume (iOS) | `plume`, client id `dev.kler.plume` | `hosts/sunni/stalwart-web.nix` (admin/nixlab#1197) |

To find client id, redirect URI and scopes of a new app, start its sign-in once and read the `/login` request in sunni's nginx access log. Copy only those three fields. Never copy `state`, `code` or PKCE values; they are secrets for that one sign-in.

### Sender identities

On the first `Identity/get`, Stalwart creates one JMAP identity per address of the account (`crates/jmap/src/identity/get.rs` in Stalwart). The identity name is the account's description. Our accounts have none, so the stored name is empty; Bulwark shows the address in its place.

To change the name of one address, use the webmail: Settings → Account → Email addresses → Edit address.

Next: [Snooze mail until a date](#snooze-mail-until-a-date).

## Snooze mail until a date

A message can be put aside until a date and time and comes back to the Inbox then, unread (admin/nixlab#1287). The folder is `Wiedervorlage`, one per account. A job on sunni looks at it every minute. Nothing here depends on the mail program: the plugin for Bulwark makes it easy, any other program can file a message into a folder named after a date.

### How a message is snoozed

Two ways, and a message may use either:

| Way | What you do | Comes back |
| --- | --- | --- |
| **Date folder** (any mail program) | Move the message into `Wiedervorlage/2026-12-20`. Make the folder first; the name is the date as `YYYY-MM-DD` | on that date at 08:00 Berlin time |
| **Keyword** (the Bulwark plugin `snooze`) | The plugin moves the message into `Wiedervorlage` and gives it a keyword with the time | at the time you chose, to the minute |

The keyword is `snooze-` and the time in UTC, lower case: `snooze-20261220t0900` is 20 December 2026, 09:00 UTC (10:00 in Berlin). Servers may change the case, so the job ignores it. There is no `$` in front: that namespace belongs to IANA. The plugin is `admin/bulwark-snooze`; it is built into Bulwark on sunni in `hosts/sunni/webmail.nix` (see the page on webmail plugins). Without it, use date folders or set the keyword by hand.

A message in `Wiedervorlage` without a keyword and outside a date folder is left alone and counted (`unscheduled_messages`). A message that carries several snooze keywords comes back at the latest one.

### What the job does

Every minute, for each account (`hosts/sunni/mail-snooze.nix`, unit `mail-snooze`, timer `mail-snooze.timer`):

1. It makes `Wiedervorlage` if the account has none.
2. Every message that is due moves to the Inbox. It is unread again, and its snooze keyword is gone; other flags and tags stay. A message that is also in another folder keeps that one.
3. The empty date folder of a day that is over is removed. The removal never takes messages with it: a folder that got a message in the meantime stays.

Messages in other subfolders of `Wiedervorlage` are not touched. Nothing else in the mailbox is: the delivery rules of `stalwart-sieve-scripts.nix` file into the Inbox and `Archive`, and `mail-archive-sort` reads only `Archive`.

The accounts, the folder name, the time zone, the hour of the date folders and the pruning are in `hosts/sunni/mail-snooze.nix`. Each account logs in with its app password from `hosts/sunni/mail-resort.yaml`, only from loopback.

### By hand

On sunni, as root. The report is in the journal and names only folders and counts, never message content.

```bash
systemctl start mail-snooze-run@dryrun
journalctl -u mail-snooze-run@dryrun -o cat --since -1min
```

- `dryrun` shows what would come back now and changes nothing.
- `systemctl start mail-snooze` is a real run at once.

#### Undo a faulty run

Every run that brings mail back writes its own log, `/var/lib/mail-snooze/snooze-YYYYMMDDTHHMMSSZ.jsonl` (account, message id, folders, keywords); a run that moves nothing writes none. A revert covers exactly one such file, and only for 14 days: older logs are removed (systemd-tmpfiles), the counters in `state.json` stay.

1. **Stop the timer first:** `systemctl stop mail-snooze.timer`. A revert puts the mail back into `Wiedervorlage` with its due keyword, and that time is in the past: with the timer running, the next run (a minute later) brings it to the Inbox again.
2. `systemctl start mail-snooze-run@revert-snooze-20261220T100000Z.jsonl`, then read the report in the journal.
3. Fix the cause. Only then `systemctl start mail-snooze.timer`.

The revert puts the message back where it was and gives it its keywords and unread state again. It **leaves a message alone** that is not where the logged run put it any more (you filed or archived it since, or deleted it) and lists it as skipped. Folders the job made stay.

### Monitoring

- Metrics `nixlab_mail_snooze_*` (`waiting_messages`, `unscheduled_messages`, `returned_total`, `errors_total`, `last_success_timestamp_seconds`), dashboard Homelab / Stalwart, row "Snooze".
- `MailSnoozeErrors`: the job keeps failing for an account, or the server keeps refusing a move, for 10 minutes. A single failed run (Stalwart restarting during a deploy) does not alert.
- `MailSnoozeStalled`: no run in which every account succeeded for 10 minutes. Snoozed mail is late while it lasts.

A run in which an account failed still ends well for systemd (the metrics must arrive); a broken config or an unwritable state directory fails the unit (`UnitFailed`).

### Check

Put a message into `Wiedervorlage/<today>` where the hour has passed (or give it a keyword of a minute ago by hand), and watch it arrive in the Inbox within a minute, unread. The code, the contract and its tests are in [admin/jmap-core](https://github.com/admin/jmap-core) (`cmd/jmap-snooze`, MIT); the tests run against an in-memory JMAP server, not against Stalwart.

Next: [Webmail plugins (Bulwark)](#webmail-plugins-bulwark).

## Webmail plugins (Bulwark)

Bulwark on sunni runs ten plugins (admin/nixlab#1169, #1287, #1413). They are declared in `hosts/sunni/webmail.nix` (`services.bulwark.plugins`), never in Bulwark's admin dashboard, which is off. Changes go through Nix and a deploy.

### What runs

| Plugin | What it does here |
| --- | --- |
| spam-score | shows Stalwart's score and headers of a message. The verdict is not reliable: the plugin expects SpamAssassin headers, Stalwart writes `X-Spam-Score: ham\|spam, score=…` |
| send-checks | warns before sending when the text has an IBAN, a card number, a keyword or a pattern, or an attachment of a blocked type. Only warns, never blocks |
| reply-all-guardrail | asks before a reply-all to more than 5 recipients. Forced on (`forceEnabled`), the users' own threshold cannot go above 5 |
| calendar-agenda | agenda widget |
| timezones | time zones next to the clock; settings are per user |
| paperless | search, preview and upload to Paperless on ursalia |
| snooze | puts a message aside until a date (folder `Wiedervorlage`, keyword `snooze-…`); the job on sunni brings it back, see [Snooze mail](#snooze-mail-until-a-date). The lab's own plugin from `admin/bulwark-snooze`, built in `hosts/sunni/webmail.nix`, not in the hotfix file |
| smime | signs, verifies, encrypts and decrypts S/MIME mail in the browser (1.7.0). Privileged, offered only: each user switches it on. See [End-to-end encryption](#end-to-end-encryption-smime-openpgp) |
| pgp-true-end-to-end | the same for OpenPGP (2.1.0, `paulhenry46/pgp-plugin`). Privileged, offered only. See [End-to-end encryption](#end-to-end-encryption-smime-openpgp) |
| calendar-true-end-to-end | encrypts and decrypts calendar events with the keys of the PGP plugin (1.1.1, `paulhenry46/calendar-plugin`). Privileged, offered only |

Not wanted, on purpose: external-recipient-warning, nextcloud, gravatar, ai-assistant, translate, languagetool, block-domain, quarantine-release, impersonation-notice, mail-memory, birthdays.

### End-to-end encryption (S/MIME, OpenPGP)

Both plugins are privileged (`crypto:full`; PGP also `email:raw-send`, `http:fetch`, `contacts:write`). Bulwark runs them in a frame on an origin of its own, so their code shares no storage or cookies with the webmail.

- The origin is `plugins.webmail.homelab.example` (`settings.pluginFrameSubdomain = "plugins"`; Bulwark takes only `<label>.<webmail host>`). It has a DNS alias to sunni, a certificate (DNS-01, `acme-names.json`), a vhost with the AppSec WAF in detect, and its own public probe. The vhost proxies the whole app like the webmail name, so the login, JMAP proxy and session routes are reachable there too; only `/admin` and `/api/admin` answer 404, except the plugins' signed bundles and public settings (read only). The separate origin isolates storage and cookies; it does not restrict routes.
- Only the signed bundle of the admin runs: no unsigned and no user-installed path (`pluginsUploadEnabled = false`).
- Keys never reach the server or the repository. S/MIME: a PKCS#12 file, encrypted with the user's passphrase, in the browser's IndexedDB. PGP: the user's key in the browser.
- Offered, not forced (decision 3a): each user enables the plugin in the settings and imports a certificate or key.
- Test certificates for the first run come from a throwaway CA, never from a lab CA (decision 7b). The public CA is chosen after the test.
- Deploy order: `just desec-apply` first (the token may then answer DNS-01 for the new name), `just dns-push`, then deploy sunni.

### How it is built

- Packages and the module come from NixOS/nixpkgs#574920 (open), as a hotfix until it is in the channel: `modules/hotfixes/bulwark-plugins.nix` (the six plugins) and `modules/bulwark-plugins-module.nix` (a copy of the PR's module, switched in with `disabledModules`). A warning at evaluation tells when `pkgs.bulwark-plugins` no longer carries the lab marker: then remove the copy and its `disabledModules` line.
- Two changes against the PR: the signing key is passed as a systemd credential (the service is a DynamicUser and cannot read the sops file), and the plugin registry is built with `jq` instead of `importJSON` (import from derivation breaks evaluation on the Macs).
- Plugin settings become `plugin-config/<name>.json` in the Nix store. **No secrets there.**
- Every plugin bundle is signed at start (`preStart`) with the Ed25519 key `bulwark_plugin_signing_key` from `hosts/sunni/bulwark.yaml`. Bulwark 1.23 and later can add ML-DSA-65 signatures; without a key for them (`PLUGIN_SIGNING_PQ_KEY_FILE`) and with a read-only admin config, as here, Ed25519 alone counts. The journal says so at each start, that is expected.
- The browser loads bundles, signatures and settings from `/api/admin/plugins/<id>/bundle`, `…/bundle/signature` and `…/config`. nginx opens exactly these three paths, GET and HEAD only; the rest of `/api/admin` stays 404.
- "Outside the organisation" for send-checks: the domains of `lib/mail.nix` (`policies.organisation.externalMail.domains`, derived) plus the domains of the user's own addresses. The sender label and recipient warning of Bulwark stay off.

### Add or remove a plugin

1. Add or remove the entry in `services.bulwark.plugins` (`{ package = pkgs.bulwark-plugins.<name>; config = { … }; }`). New plugins also need a recipe in the hotfix file until nixpkgs has it.
2. `just try sunni`, check in the browser, `just merge <branch>`, deploy from `main`.
3. A deploy restarts `bulwark.service`: all webmail accounts sign in again.

### Paperless

The plugin talks to the `paperless.*` mesh name of ursalia through Bulwark's server-side proxy.

- The proxy refuses private addresses; the origin is allowed by name (`PLUGIN_PROXY_PRIVATE_ORIGINS`, taken from `lib/host-roles.json`). The path sunni to ursalia is covered by the `servers-to-servers` policy (TCP 443).
- ursalia buffers uploads on `= /api/documents/post_document/` (`proxy_request_buffering on`): the proxy streams chunked bodies, which Django would read as empty ("No file was submitted").
- **Each user connects their own API token** in Bulwark's settings. It is not in the repo. The token is stored encrypted with the session secret, which rotates monthly: **enter it again after every rotation.** After a restore of sunni's state it must be entered again as well; `/var/lib/bulwark/` is not in the backup.
- The Paperless user behind the token is no superuser and needs: UI settings view; documents view and add; tags, correspondents, document types, storage paths view; tasks view.

### Rotate the signing key

1. Make a key: `openssl genpkey -algorithm ed25519`, written into `hosts/sunni/bulwark.yaml` with `scripts/sops-write.sh` (never print it).
2. Deploy. The bundles are signed again at start.

### WAF

`webmail.homelab.example` stays in detect. Exceptions for the plugin routes are in place: CRS 911100 off for PUT and DELETE on `/api/plugin-secrets`, and POST bodies of `/api/plugin-proxy` are not inspected (uploads up to 100 MB). Look for hits of these paths in the AppSec log before switching to block. See [WAF](#web-application-firewall).

### Checks after a change

- `just test-vm bulwark-plugins`: every plugin's bundle, signature and settings through sunni's nginx locations. Run it before every Bulwark update: 1.23 moved the signatures to a new path, and without it in nginx no plugin loads.
- `https://webmail.homelab.example/api/admin/plugins/<id>/bundle` answers 401 without a login, `/api/admin`, `/api/admin/plugins` and `/api/admin/config` answer 404, PUT and DELETE on `…/config` 404.
- In the browser: the plugins are listed, the console shows no CSP or frame errors, send-checks warns for a test IBAN to an external address (do not send), reply-all-guardrail asks above 5 recipients.

Next: [Run and update OpenTodo](#run-and-update-opentodo).

## Run and update OpenTodo

OpenTodo is a local-first task manager: one Go binary with the web app embedded and one SQLite file. It runs on grammi next to Mealie and Grist at `https://opentodo.homelab.example` (admin/nixlab#1296). This page says how it is wired, what was decided about push and maps, how it is backed up and watched, and how to update it.

### Where things are

| What | Where |
| --- | --- |
| Package (release binary, linux amd64 and arm64) | `pkgs/opentodo.nix` |
| Module (unit, hardening, settings) | `modules/opentodo.nix` |
| Host part, decisions, probe, single sign-on | `hosts/grammi/opentodo.nix` |
| Pocket ID client | `terraform/pocket-id/opentodo.tf` |
| OIDC client secret (sops, `just opentodo-oidc-secret`) | `hosts/grammi/opentodo-oidc.yaml` |
| SMTP password (sops, `just opentodo-smtp-secret`) | `hosts/grammi/opentodo-smtp.yaml` |
| Reverse proxy name, SSO groups, Traefik port | `hosts/grammi/proxy-services.json` |
| DNS record (CNAME to `netbird-proxy.homelab.example`) | `dns/generated.js` (`just dns-gen`) |
| Backup | `hosts/grammi/backup.nix` |

The unit listens on `127.0.0.1:7610` only. The NetBird reverse proxy reaches it through Traefik's `apps` entrypoint and enforces SSO for the groups `homelab` and `homelab_admins` ([publish a service](#public-behind-the-reverse-proxy)). The data directory is `/var/lib/private/opentodo` (`DynamicUser`, `StateDirectory`, mode 0700).

**Short name:** `todo.homelab.example` answers every request with a permanent redirect (301 for GET, 308 for other methods) to the same path and query on `https://opentodo.homelab.example`, like `rezepte` for `mealie` (entry `todo` with `redirectTo` in `hosts/grammi/proxy-services.json`, admin/nixlab#1869). `opentodo.homelab.example` stays the canonical name: `OPENTODO_BASE_URL`, the Pocket ID client and the `opentodo-api` entrypoint do not change. Check on grammi: `curl -s -o /dev/null -w '%{http_code} %{redirect_url}\n' -H 'Host: todo.homelab.example' 'http://127.0.0.1:8090/x?y=1'` prints `301 https://opentodo.homelab.example/x?y=1`. Use a GET: a HEAD request (`curl -I`) gets a 308.

### Settings and why

| Setting | Value | Reason |
| --- | --- | --- |
| `OPENTODO_BASE_URL` | `https://opentodo.homelab.example` | Cookies get `Secure`, the origin check matches, web push is built from it. A request for another host is refused. |
| `OPENTODO_ALLOW_SIGNUP` | `false` | People join by invitation. |
| `OPENTODO_SETUP_CODE` | `required` | Nobody can claim the empty server before you. The value is a switch, not a secret, so no sops entry is needed. |
| `OPENTODO_PUSH` | on | Web push goes to the push service the user's own browser chose, encrypted, with ids only unless the device opts in to titles. |
| `OPENTODO_APPLE_RELAY` | not set | No iOS push relay (decided 2026-12-13, follow-up #1306). The iOS app schedules its reminders locally. |
| `OPENTODO_MAPS` | on | The server fetches tiles from OpenFreeMap and asks Photon (komoot.io) for address search, without cookies, tokens or the viewer's address. The providers see viewed areas and typed search text, never accounts or task content. |

### First start

1. Deploy grammi, then `just dns-push` and `just netbird-apply` as in [publish a service](#public-behind-the-reverse-proxy).
2. `just opentodo-setup-code` stores the setup code of the current run in 1Password (item "OpenTodo setup code", vault Private), never on screen. It works once; a restart without an owner prints a new one, so run the recipe again then.
3. Open the name, sign in through the proxy, enter the code and create the owner.
4. Check that the iOS relay is off: in Settings the owner setting `push.apple_relay` must be empty. The docs say that this setting, not the variable, turns the relay on; this was not checked on a running server yet.
5. Switch on the local backup under Settings, Server, Backups (see [Backup](#backup)).

Outgoing mail is described under [Outgoing mail](#outgoing-mail).

### Single sign-on

OpenTodo signs people in with Pocket ID, behind the proxy's SSO (admin/nixlab#1662). The client `opentodo` is in `terraform/pocket-id/opentodo.tf`: confidential, PKCE, redirect URI `https://opentodo.homelab.example/api/v1/auth/oidc/callback`, groups `homelab` and `homelab_admins` like the proxy. The host sets `OPENTODO_OIDC_ISSUER`, `_CLIENT_ID`, `_DISPLAY_NAME` and `_SSO_ONLY`, and the secret through a sops template; set this way, the fields are locked in Settings, People, Single sign-on.

- **New people** (decided 2026-12-16): they get a member account at their first "Sign in with Pocket ID", without an invitation ("Allow new accounts via SSO", on in Settings, People, Single sign-on). OpenTodo only does that for a verified email, and Pocket ID sends `email_verified` from each person's "Email verified" flag: tick it in Pocket ID's admin UI (Users, the person) when you create the person. It is off by default on purpose (`EMAILS_VERIFIED` is not set on zummi): people may change their own address there, and a changed address loses the flag. Without the flag the sign-in ends with "did not confirm a verified email address". Who may sign in at all is the client's group check (`homelab`, `homelab_admins`).
- **Linking existing accounts:** OpenTodo never links the owner or admins by email; they sign in with the password once and connect Pocket ID under Settings, Account, Security, Linked accounts (the owner "Calla" did so on 2026-12-16). "Link Pocket ID" links whichever Pocket ID account the browser is signed in to: sign in to Pocket ID as the same person first, or use a private window. On 2026-12-16 the owner account got a second person's identity that way; check the list under Linked accounts afterwards and unlink anything that is not yours. Data stays with the account; from then on the identity is matched by issuer and `sub`, not by email.
- **SSO only** (`OPENTODO_OIDC_SSO_ONLY=true`): refuses password and passkey sign-in for everyone except the owner. On since 2026-12-16; an admin who is not linked cannot get in with the password any more. API tokens keep working; OpenTodoFamily (#1637) then needs a workspace token instead of a member's password ([Run OpenTodoFamily](#signing-in-under-sso-only)).
- **Break-glass:** the owner keeps the password form at `/?owner=1`. If Pocket ID is down, set `OPENTODO_OIDC_SSO_ONLY = "false"` in `hosts/grammi/opentodo.nix` and deploy: the environment wins over the stored switch.
- **Lost owner password:** `just opentodo-owner-reset-link` runs `opentodo reset-owner-password` on grammi (as the unit's user, in its mount namespace) and stores the single-use link, valid 24 hours, in the 1Password item "OpenTodo owner reset link", never on screen. Open it, set the password, keep it as a Login item, delete the link item.
- **Rotating the secret:** `tofu apply -replace=pocketid_client.opentodo` in `terraform/pocket-id`, then `just opentodo-oidc-secret`, commit, deploy grammi.

### Test of the sign-in

`tests/testbed/opentodo.nix` tests the sign-in against Pocket ID and Keycloak, behind nginx and Traefik, in Chromium, Firefox and WebKit ([test bed](#test-an-app-against-oidc-providers-proxies-and-databases), admin/nixlab#1653). It uses `modules/opentodo.nix` as it is, at the version `pkgs/opentodo.nix` pins (1.21.1).

```bash
just testbed opentodo
```

What it shows about the settings:

- **Needed for OIDC:** `OPENTODO_BASE_URL` on https (the redirect URI is `<base URL>/api/v1/auth/oidc/callback`), `OPENTODO_OIDC_ISSUER`, `_CLIENT_ID` and `_CLIENT_SECRET`. The server fetches the issuer's discovery document itself, without a proxy, and trusts the system CA store.
- **New accounts:** a first sign-in makes a member account only with "Allow new accounts via SSO" (panel) or `OPENTODO_ALLOW_SIGNUP=true`. The test uses the variable, because the panel switch lives in the database; grammi uses the switch.
- **Groups:** OpenTodo has no group mapping and no group restriction. Someone without a group (carol) is kept out only by the provider: Pocket ID refuses her through the client's allowed groups, as on grammi; Keycloak, as the test bed sets it up, does not check the client's groups, and carol gets a member account. bob of the viewers group gets the same member account as alice.
- **Unverified email** (dave): refused with `oidc_email_unverified`.
- **SSO only on:** password sign-in and password registration are refused with 403 `sso_required`; the owner keeps the password, OIDC works as before. **Off:** a local account signs up and signs in with its password next to OIDC. With open sign-up and outgoing mail, the registration answers 202 `verificationRequired` and mails a link `<base URL>/verify/<token>`; `POST /api/v1/auth/verify/<token>` creates the account.
- **Sign-out** ends the OpenTodo session only. The provider session ends too only with the panel switch "Sign out of … too", for both Pocket ID and Keycloak.
- **Mail:** a password reset arrives through `OPENTODO_SMTP_HOST` and `_FROM`.
- **Rate limits:** Pocket ID answers the one-time code exchange with 429 after about eight sign-ins in a row from one address, and OpenTodo answers `/api/v1/auth/oidc/start` with 429 `rate_limited` after about twelve quick ones. The script pauses 12 seconds before each sign-in. A run of all four combinations takes about 15 minutes.

### Outgoing mail

Invitations, password resets and the weekly digest go out through Stalwart on sunni: `sunni.homelab.example`, port 465, TLS, as its own sender account `opentodo@homelab.example` (send-only, `lib/mail.nix`). The sender is `OpenTodo <opentodo@homelab.example>`. The host sets the `OPENTODO_SMTP_*` variables only once `hosts/grammi/opentodo-smtp.yaml` exists, because OpenTodo stops at startup on a partial configuration; until then a build warning says that no mail is sent.

1. `just mail-app-password opentodo@homelab.example OpenTodo` creates an app password on sunni and keeps it in 1Password.
2. `just opentodo-smtp-secret` copies it into the sops file, through pipes only. Commit the file, deploy grammi.
3. As the owner, press "Send test email" under Settings, Server, Outgoing email. The panel shows the stage that failed; the fields are read-only there, because the variables win.

The app password can be revoked on its own (`just mail-app-password-revoke opentodo@homelab.example OpenTodo`) without touching other services. To rotate it, revoke, create a new one and run the recipe again.

### Backup

The restic job of grammi saves `/var/lib/private/opentodo` from the read-only btrfs snapshot of `/`, like Grist and Grafana. The snapshot is taken at one instant, so SQLite sees it as a power cut and replays its WAL on the next start. It holds `opentodo.db`, `push_vapid.pem` and the attachments. The map cache `cache/` (200 MB at most) is excluded.
On top of the snapshot copy, switch on OpenTodo's own local backup (decided 2026-12-14, #1307 review). It is an owner setting stored in the database, not an environment variable, so Nix cannot set it: after the first start the owner opens Settings, Server, Backups, picks the local destination (the data directory, so restic saves the archives with the rest, nothing is excluded except `cache/`) and keeps a few days (for example 7). Check the setting names against the running version.

Which one to restore from: the restic snapshot is the default, it holds everything (database, `push_vapid.pem`, attachments) and has the restore test of the host. OpenTodo's own archive is the quick way back for a damaged database or an accidental deletion, restored in the web app (the process then ends with status 75 and systemd restarts it, `Restart=on-failure`), and the fallback when a snapshot copy of the SQLite file does not open.
`push_vapid.pem` belongs with the database. Without it every device that enabled notifications has to subscribe again.
Restore, with the service stopped (paths as in `hosts/grammi/backup.nix`):

```sh
systemctl stop opentodo
restic restore latest --target /root/restore --include /snapshots/restic-grammi/var/lib/private/opentodo
# move the files into /var/lib/private/opentodo, remove opentodo.db-wal and opentodo.db-shm if they are stale
systemctl start opentodo
```

Devices merge their newer edits back on the next sync ([upstream: after a restore](https://github.com/OpenTodoApp/OpenTodo/blob/main/docs/backups.md#after-a-restore-devices)).

### Monitoring

OpenTodo has no Prometheus endpoint. `GET /healthz` needs no login and returns `{"status":"ok","version":…}`; since 1.21.1 the version is empty without a session or API token. The proxy's SSO hides it from the public probes, so the blackbox exporter on grammi asks it over loopback (`services.publicProbes.local.opentodo`). Alert `LocalProbeDown` fires after 5 minutes; the dashboard row is "Services on their own host" in Homelab / Public endpoints. The release age and the published advisories come from `services.pinnedReleases` (`PinnedPackageNewerRelease`).

### Update

Nothing moves the package by itself, and `just bump` only moves our own flake inputs. `PinnedPackageNewerRelease` says when a release is a week old. Read the release notes first: migrations only go forward, and the server takes a backup before it runs them.

1. Set `version` in `pkgs/opentodo.nix` and both hashes from the release's `SHA256SUMS`, checked against the downloaded files (the recipe is in the file's header).
2. `nix build .#opentodo`, then deploy grammi.
3. Check the version under Settings, About, or on the dashboard Homelab / OpenTodo (Versions); `/healthz` names it only with a token since 1.21.1. `journalctl -u opentodo` shows the line `opentodo listening`.

A source build (Go and the `web/` npm build) replaces the release binary in a later step.

### Home Assistant and techo5

Home Assistant's OpenTodo integration ([OpenTodoApp/opentodo-homeassistant](https://github.com/OpenTodoApp/opentodo-homeassistant), HACS) turns the lists into `todo.` entities and a "Tasks" calendar; the techo5 Shows show them in their built-in To-do tab and under Next up on the clock (admin/nixlab#1463).

- **Path, mesh only:** Home Assistant takes no DNS from the mesh and the proxy's SSO would answer `opentodo.homelab.example` with its sign-in page, so it dials grammi's mesh IP on a Traefik entrypoint of its own, `opentodo-api` (port in `hosts/grammi/opentodo-api.json`, 8093), which passes `/api/` and `/healthz` (the integration checks it before the token) and nothing else (everything else is Traefik's 404). The NetBird policy `home-assistant-opentodo-api` (`terraform/netbird/opentodo-api.tf`) lets only the group `home-assistant` reach it, and `techo5-opentodo-api` the group `techo5` for the Shows' add-on `techo5-opentodo`, which uses an API token of its own per Show; the admin workstations reach every port on grammi anyway (`admin-to-servers`). Plain HTTP inside WireGuard; there is no bypass path at the reverse proxy, and the API stays off the internet.
- **Address:** `tofu output opentodo_api_address` (`http://<grammi mesh IP>:8093`), the integration's server URL.
- **Host check:** none needed. `OPENTODO_BASE_URL` only refuses cookie-authenticated writes from a browser page under another name (`Origin`); the integration sends a bearer token without `Origin`.
- **Token:** an OpenTodo API token "Home Assistant" with Full access, so a tap on the Show completes the task (decided 2026-12-14). It lives in 1Password and in Home Assistant only, never on the Shows.
- **Lists on the Show:** Today, Inbox and a chosen set of projects (`esphome.<node>_todo_lists` or the setup page's Screen tab); Home Assistant may still get every project. The "Tasks" calendar is a calendar source of the Show.
- **No webhook:** the integration polls every 2 minutes, so OpenTodo's protection against requests to private networks stays on.

Check from Home Assistant's host (mesh): `curl -s -H "Authorization: Bearer <token>" http://<grammi mesh IP>:8093/api/v1/me` answers 200 with JSON; from a server peer (ursalia) the port does not connect.

### Open

- Apps, CalDAV, MCP and calendar feeds from outside the mesh cannot pass the proxy's SSO (Home Assistant has its own way in, see above). They need bypass paths in `terraform/netbird/reverse-proxy.tf` (`/api/`, `/dav/`, `/.well-known/caldav`, `/mcp`, `/feeds/`) once they are used; `/healthz` itself cannot be a bypass there, because the helper takes paths that end in `/` or a file name.

Next: [Run OpenTodoFamily](#run-opentodofamily).

## Run OpenTodoFamily

OpenTodoFamily is the household side of [OpenTodo](#run-and-update-opentodo): chores, shopping, meals, dates and calendars, with a shared screen for a kitchen tablet. It runs on grammi next to OpenTodo at `https://opentodofamily.homelab.example` (admin/nixlab#1637). The household's data stays in OpenTodo, in one workspace; OpenTodoFamily keeps only sign-ins, each person's OpenTodo token (sealed), photos and a few ids in its own SQLite file.

### Where things are

| What | Where |
| --- | --- |
| Package (source build of the tag) | `pkgs/opentodofamily.nix` |
| Module (unit, hardening, settings) | `modules/opentodofamily.nix` |
| Host part, decisions, probe, metrics | `hosts/grammi/opentodofamily.nix` |
| Token key (sops, `just opentodofamily-key`) | `hosts/grammi/opentodofamily.yaml` |
| Reverse proxy name, SSO groups, Traefik port | `hosts/grammi/proxy-services.json` |
| DNS record (CNAME to `netbird-proxy.homelab.example`) | `dns/generated.js` (`just dns-gen`) |
| Backup | `hosts/grammi/backup.nix` |
| Dashboard (with OpenTodo) | `hosts/grammi/dashboards/opentodo.json`, Homelab / OpenTodo |
| VM test | `tests/opentodofamily.nix` (`just test-vm opentodofamily`) |

The unit listens on `127.0.0.1:7620` only, behind the NetBird reverse proxy with SSO for the groups `homelab` and `homelab_admins`, like OpenTodo. The data directory is `/var/lib/private/opentodofamily` (`DynamicUser`, `StateDirectory`, mode 0700).

### Settings and why

| Setting | Value | Reason |
| --- | --- | --- |
| `OTF_PUBLIC_URL` | `https://opentodofamily.homelab.example` | Requests for any other address are refused. Only over https can phones install the app, use it offline and get notifications. |
| `OTF_OPENTODO_URL` | `http://127.0.0.1:7610` | OpenTodo on loopback; plain http is allowed upstream for a local address. Set here, the app cannot change it. |
| `OTF_OPENTODO_LINK` | `https://opentodo.homelab.example` | What "Open OpenTodo" opens on a phone. |
| `OTF_SECRET_KEY_FILE` | the sops key, as a credential | Seals the stored tokens. Kept out of the data directory and so out of the backup, as upstream asks. |
| `OTF_SETUP_CODE` | not set | The code comes from the journal (decision 3a, 2026-12-16): nothing permanent to keep. |
| `TZ` | `Europe/Berlin` | Decides when a day is over. |

### Signing in under SSO-only

OpenTodo runs SSO-only (`OPENTODO_OIDC_SSO_ONLY=true`, see [single sign-on](#single-sign-on)), and OpenTodoFamily signs in with an OpenTodo password; sign-in with OpenTodo's SSO is [OpenTodoApp/OpenTodoFamily#1](https://github.com/OpenTodoApp/OpenTodoFamily/issues/1), still open. Decided on 2026-12-16 (1a):

- **The owner** ("Calla") has a password, exempt from SSO-only. With it the owner connects the home and adds people (Home, Add, With an account), because OpenTodoFamily shares the home's lists with them, which a workspace token cannot do.
- **Members** got their account at their first Pocket ID sign-in and have no password. Each makes a token in OpenTodo, Settings, API tokens: limited to the home's workspace, with full access (not read-only). In OpenTodoFamily they choose sign-in with a token and paste it, once per device. OpenTodoFamily refuses a token that reaches further than the home's workspace or cannot write. Revoking the token "OpenTodoFamily" in OpenTodo signs that device out.
- **The kitchen tablet** is signed in once by the owner and marked as the shared screen.

### First start

1. `just dns-gen` is in the PR; push the record with `just dns-push` before the deploy.
2. Back up OpenTodo first if the deploy also updates it (its migrations only go forward), then deploy grammi.
3. `just netbird-apply` for the proxy service.
4. `just opentodofamily-setup-code` stores the setup code of the current run in 1Password (item "OpenTodoFamily setup code", vault Private), never on screen. A restart prints a new one.
5. In OpenTodo the owner creates a workspace for the home (Settings, Workspaces, New workspace) and adds who lives there by email. OpenTodoFamily offers only a workspace the owner owns, never the personal default one; without one it says "You do not own a workspace yet". With no outgoing email the invitation shows only in the member's notifications (the bell next to their name), where they accept it.
6. Open the name, sign in through the proxy, enter the code. The owner signs in with the OpenTodo password and picks the workspace. Enter the code soon after step 4: a restart in between (the nightly upgrade, a sops change) makes it stale.
7. Home, Add, With an account brings the members in; it asks for the owner's OpenTodo password. If 1Password offers a login it saved for `opentodofamily.homelab.example`, that one is not the OpenTodo password ("The password is not right."): use the owner's OpenTodo login.

If OpenTodo or OpenTodoFamily says it cannot reach the server after the proxy's SSO session ran out, reload once past the cache (Shift+Cmd+R, or a private window). The app's service worker answers the `?session_token=` address from its cache, so the proxy never sets its cookie.

### Backup

The restic job of grammi saves `/var/lib/private/opentodofamily` from the btrfs snapshot, like OpenTodo. It holds `family.db` with its WAL. The key is not in it: it is in `hosts/grammi/opentodofamily.yaml`, and a database copy is useless without it. Everything the household entered is in OpenTodo and its backup. If `family.db` is lost, connect the home again with the same workspace and choose "Use it" for each list; photos have to be chosen again and everyone signs in again.

Rotating the key means everyone signs in again: stop the unit, move `family.db` away, remove the sops file, `just opentodofamily-key`, commit, deploy.

### Monitoring

- `GET /healthz` answers `{"ok":true}` without a sign-in; the blackbox exporter on grammi asks it over loopback (`services.publicProbes.local.opentodofamily`, alert `LocalProbeDown`).
- `services.stateMetrics.jobs.opentodofamily` reads `family.db` read-only every 5 minutes: `opentodofamily_people`, `opentodofamily_devices{kind}` (phone, shared, helper), `opentodofamily_notification_devices`, plus `opentodofamily_data_bytes{app}` and `opentodofamily_build_info{app,version}` for both apps. Counts only, no names.
- Dashboard Homelab / OpenTodo shows both apps.
- `services.pinnedReleases` reports a release older than a week (`PinnedPackageNewerRelease`) and published advisories.

### Update

Upstream releases often. Read `CHANGELOG.md` first: until 1.0 a new 0.x may need a step.

1. In `pkgs/opentodofamily.nix` set `version` and `commit`, set the three hashes to `lib.fakeHash` and build one round each (`nix build .#packages.x86_64-linux.opentodofamily`), pasting what nix reports. The steps are in the file's header.
2. `just test-vm opentodofamily`, then deploy grammi.
3. Check Settings, OpenTodo in the app for the version, or the dashboard's Versions.

Next: [Mealie recipes on a techo5 Show](#mealie-recipes-on-a-techo5-show).

## Mealie recipes on a techo5 Show
The catalog add-on **techo5-mealie** (nachtschatt3n/techo5-mealie) shows Mealie's shopping list, meal plan and recipes on an Echo Show running techo5: one page per step with that step's ingredients in bold, a timer per duration named in the step, keep-awake while cooking, and "next step" by voice through Home Assistant (admin/nixlab#1544, #1545). This page says how the Show reaches Mealie and how to set it up.
### Where things are
| What | Where |
| --- | --- |
| Port of the API entrypoint | `hosts/grammi/mealie-api.json` |
| Traefik entrypoint `mealie-api` and router | `hosts/grammi/traefik.nix` |
| Why there is a second way in | `hosts/grammi/mealie.nix` (top comment) |
| NetBird group `mealie-api` and policy `techo5 -> mealie-api` | `terraform/netbird/mealie-api.tf` |
| The Shows' NetBird group `techo5` | `terraform/netbird/techo5.tf` |
| Token for an account that cannot sign in itself | `scripts/mealie-api-token.sh` |
### How the Show reaches Mealie
The add-on calls only paths under `/api/` and sends a Mealie API token as `Authorization: Bearer`. `mealie.homelab.example` does not work for it: the reverse proxy's SSO answers with its sign-in page, and the `apps` entrypoint (:8090) routes by Host name, which the Show cannot send because it takes no DNS from the mesh. So grammi has a Traefik entrypoint of its own, `mealie-api` on port 8092, with one router, `PathPrefix(/api/)` to Mealie and no Host match. Everything else on that port answers 404.

That port skips the SSO, so the NetBird policy `techo5-mealie-api` lets only the group `techo5` reach it, TCP 8092 to grammi alone. The admin workstations reach it as well, through `admin-to-servers`, like every port on grammi. Grammi's firewall opens only 80 and 443 outside the mesh, so the port is not on the internet. It is plain HTTP, inside WireGuard. Mealie's token check is the authentication.
### Set it up
1. Deploy grammi, then `just netbird-apply`. The output `mealie_api_address` of `terraform/netbird` is the address for the add-on, `http://<grammi mesh IP>:8092`.
2. Check from a peer in `techo5` (or an admin workstation): `curl -s http://<grammi mesh IP>:8092/api/app/about` returns Mealie's JSON with its version; `curl -s -o /dev/null -w '%{http_code}' http://<grammi mesh IP>:8092/` is `404`.
3. Mealie tokens have no scopes and carry all rights of their user. So the token comes from a Mealie user of its own, `kitchen-show`, in the household whose meal plan and shopping lists the Show should see (Homelab, decision 15a on #1545). It is a Mealie account without Pocket ID: Mealie's sign-in goes through the reverse proxy's SSO, which admits only `homelab` and `homelab_admins`. A Mealie admin creates it under Admin, Users, Create (auth method Mealie, a random password nobody keeps, no permissions). Then `scripts/mealie-api-token.sh kitchen-show techo5-kitchen "Mealie kitchen-show (techo5)" "<note>"` mints the token on grammi with Mealie's own code and stores it in 1Password as a Login item, never on screen. The token is not kept in the repo or sops: no host reads it, only the add-on, which keeps it as a `secret` setting on the device (decision 2b). Revoking is deleting the token or the user in Mealie.
4. On the Show's setup page: System, Add-ons, Mealie. Consent, enter the address and the token, press Test. It should say "Mealie 3.31.0, signed in" (or the current version).
5. Home Assistant: the add-on's voice blueprint `blueprints/automation/techo5_mealie_by_voice.yaml`, and a Tessera tile that runs the action `esphome.<node>_addon_command` with `addon: techo5-mealie`, `command: show`, `args: {"page": "today"}` (#1545).
### Troubleshooting
- Test says "a sign-in page in front of it": the address is `mealie.homelab.example`, use the mesh IP and port 8092.
- Test cannot connect: the Show is not in the NetBird group `techo5`, or `just netbird-apply` has not run.
- 401: the token was revoked, or its user was deleted or removed from `mealie_user`.

Next: [Services](#services-1).

## RSS with Miniflux

Miniflux is the lab's feed reader on ursalia at `https://miniflux.homelab.example`, replacing the hosted Feedbin account (admin/nixlab#1556). Reeder Classic on macOS and iOS keeps working as the client, through Miniflux's Google Reader API. This page says how it is wired, how to log in the first time, how to move Feedbin's feeds over and how to set up the clients.

### Where things live

| What | Where |
| --- | --- |
| Host part (service, nginx, WAF, metrics, backup) and the reasoning | `hosts/ursalia/miniflux.nix` |
| ReactFlux, the three-pane web UI (static files) | `pkgs/reactflux.nix`, served by `hosts/ursalia/miniflux.nix` |
| VM test | `tests/miniflux.nix` (`just test-vm miniflux`) |
| Pocket ID client | `terraform/pocket-id/miniflux.tf` |
| OIDC client secret (sops, `just miniflux-oidc-secret`) | `hosts/ursalia/miniflux-oidc.yaml` |
| Break-glass admin password (sops, `just miniflux-secrets`) | `hosts/ursalia/miniflux.yaml` |
| Reverse proxy service, per-path access | `terraform/netbird/reverse-proxy.tf` (`local.path_services.miniflux`) |
| SSO groups `miniflux_users`, `miniflux_admins` | `terraform/netbird/people.tf` |
| Dashboard | `hosts/grammi/dashboards/miniflux.json` |

Miniflux listens on `127.0.0.1:8150` only. nginx on ursalia answers `miniflux.homelab.example` inside the mesh; from the internet the NetBird proxy reaches an nginx listener on port 8101. The database is PostgreSQL on ursalia, in the nightly dump that the restic job to aldrin carries.

### Who gets in without the proxy's login

The web UI sits behind the proxy's SSO (`miniflux_users`, `miniflux_admins`). Three path prefixes pass without it, because the clients cannot do SSO and Miniflux checks its own credentials there:

| Prefix | What | Credential |
| --- | --- | --- |
| `/v1/` | REST API | API key (Settings > API Keys) |
| `/reader/` | Google Reader API (Reeder Classic, NetNewsWire) | integration username and password |
| `/accounts/` | `/accounts/ClientLogin` of the Google Reader API | integration username and password |

The proxy listener limits requests on these prefixes (429 above 10 per second per client address, and above 10 per minute on `/accounts/ClientLogin`), because Miniflux has no login rate limit. The Fever API is not on the list; it works inside the mesh only.

Repeated wrong passwords on `/accounts/ClientLogin` (six `401` answers) make CrowdSec ban the caller with `LePresidente/http-generic-401-bf` on every bypass path of ursalia. The home line is exempt from this scenario, any other address is not. When testing from elsewhere, send a few requests, not twenty, and lift a ban on ursalia with `cscli decisions delete --ip <address>`.

`/metrics` is not served through nginx. Everything else, including the OIDC login under `/oauth2/`, needs the proxy's SSO or the mesh.

### First login

1. After the merge, from `main`: `just netbird-apply`, `just pocketid-apply`, `just desec-names`, `just dns-push`. Then `just miniflux-secrets` and `just miniflux-oidc-secret`, commit the two sops files in a follow-up on `main`, and deploy ursalia with `just try-confirm`.
2. Copy the break-glass password into 1Password: `sops decrypt --extract '["miniflux_admin_password"]' hosts/ursalia/miniflux.yaml`. The account is called `breakglass`.
3. Open `https://miniflux.homelab.example`, press the "Homelab SSO" button and sign in with Pocket ID. Miniflux creates an ordinary user with your Pocket ID username.
4. Once this works, set `disableLocalAuth = true` in `hosts/ursalia/miniflux.nix` and deploy. The password form then disappears, the break-glass account with it. To get back in, run `miniflux -reset-password` on ursalia or set the flag to `false` for one deploy.

Miniflux has no group mapping: members of `miniflux_users` and `miniflux_admins` are all ordinary users. Admin rights (user management) belong to the break-glass account until you grant them to a user in Settings > Users.

If the callback ends in a 403 (upstream issue miniflux/v2#4259), note the time and look at the nginx journal on ursalia; the callback URL and `BASE_URL` must be exactly `https://miniflux.homelab.example/oauth2/oidc/callback` and `https://miniflux.homelab.example`.

### Move Feedbin's feeds over

1. In Feedbin: Settings > Account > Export subscriptions (OPML).
2. In Miniflux: Feeds > Import, choose the OPML file.

The OPML file carries feeds and folders, not the read state or the starred items. Both can be copied over the APIs: Feedbin lists unread and starred entries, and Miniflux takes old entries with their status and star through `POST /v1/feeds/{feedID}/entries/import`. This was done on 2026-12-19 with a one-off script (admin/nixlab#1556). Starred items of feeds that are no longer subscribed are in the disabled feed "Feedbin-Archiv"; deleting that feed deletes them. Keep the Feedbin account until the clients below work, then cancel it.

### Three panes in the browser: ReactFlux

[ReactFlux](https://github.com/electh/ReactFlux) shows folders and feeds on the left, the article list in the middle and the article on the right, on the same data as Miniflux's own web UI. It is at `https://miniflux.homelab.example/ReactFlux/`; from outside, the proxy's SSO comes first.

1. Open ReactFlux and choose "Sign in with Pocket ID". After the login, ReactFlux creates an API key of its own for this browser.
2. The browser keeps the key in its local storage, so each browser needs this once. To sign a device out, delete its key in Miniflux under Settings > API Keys; the name says "ReactFlux", the device and the time.
3. Settings > Appearance: "Article list layout" = Column for the three panes, "Article cover display mode" = Thumbnail for small images in the list.

The page may contact its own origin only (Content-Security-Policy); images and embedded players in articles still load from their sites. Feeds without an icon in Miniflux show a default icon, because the app would otherwise ask DuckDuckGo for it. Its update check and HLS video streams do not work for the same reason.

### Reeder Classic

Reeder Classic cannot do OIDC. It signs in with an integration password that you set in the Miniflux web UI:

1. Settings > Integrations > Google Reader: enable it, choose a username and a long password, save. Keep both in 1Password. This is not your SSO login.
2. In Reeder Classic (Mac and iPhone): add an account of type Google Reader (or the "Miniflux" entry if your version has one), server `https://miniflux.homelab.example`, the integration username and password.
3. NetNewsWire and Reeder Classic both use the Google Reader API; the Fever API is not reachable from outside.

The setup page of your Reeder version decides whether the server field wants the bare URL or the API endpoint `https://miniflux.homelab.example/reader/api/0/`; both end in the paths listed above. This was not tried on a device when the page was written.

### NetNewsWire

NetNewsWire is the open alternative: add an account of type "FreshRSS" (it speaks the Google Reader API), server `https://miniflux.homelab.example`, the same integration username and password.

### Read later in Readeck, keep links in Karakeep

Miniflux's "save" sends an article to every integration that is switched on. So only Readeck is set up as an integration, and Karakeep has a button of its own in ReactFlux.

- **Readeck:** create an API key there that may create bookmarks. In Miniflux, under Settings > Integrations, enter the URL `https://readeck.homelab.example` and the key. Leave the automatic push of new entries off, or every article ends up there. In ReactFlux the button is called "Save to Readeck". From ursalia, the name resolves to a mesh address, so the host sets `INTEGRATION_ALLOW_PRIVATE_NETWORKS`.
- **Karakeep:** create a key there under Settings > API Keys with the scope `bookmarks:readwrite`, run `just miniflux-karakeep-key`, commit the file and deploy ursalia. The button "Save to Karakeep" adds the article's address as a bookmark. nginx adds the key, the browser does not see it. Whoever uses the button saves into the Karakeep account the key belongs to.

### AI summaries (trial)

[miniflux-ai](https://github.com/Qetesh/miniflux-ai) puts German summaries on top of new unread articles of a few feeds. It checks every 15 minutes and uses the model `qwen3:14b` on zorlock, no article goes to a cloud. The feeds are listed in `hosts/ursalia/miniflux-ai.nix`.

- **Adding a feed:** put the website's address into `feeds` and, in the feed's Miniflux settings, switch on either full text or "ignore entry updates". Otherwise the next refresh overwrites the summary.
- **Key:** in Miniflux, create a key under Settings > API Keys, run `just miniflux-ai-key`, commit the file and deploy ursalia.
- **Switching it off:** `systemctl stop podman-miniflux-ai` stops it until the next deploy or reboot. The summaries are part of the stored article and stay there.

### Optional theme

Settings > Appearance > Custom CSS takes pasted CSS. A theme such as [modernflux](https://github.com/ryanccn/modernflux) can be pasted there (copy its stylesheet into the field, no `@import` of an external URL, which the lab keeps out of its pages). Check the theme's licence before copying it into a file in this repository.

### Operations

- **Metrics:** `miniflux_*` and Go runtime metrics on loopback, scraped by victoria on grammi (job `ursalia-miniflux`), dashboard Homelab / Miniflux.
- **Updates:** nixpkgs ships the package. `PinnedPackageNewerRelease` fires when upstream has a release for a week and nixpkgs lags. Miniflux migrates its database on start, only forward. ReactFlux is built from a version tag. No alert reports a newer one, because upstream publishes no GitHub releases; only its security advisories are watched. The steps are in `pkgs/reactflux.nix`.
- **Restore:** the dump in `/var/backup/postgresql` (restic job to aldrin); see `hosts/ursalia/backup.nix` for the restore notes.
- **Removing it:** the steps are at the end of the header of `hosts/ursalia/miniflux.nix`.

## Check text with the own LanguageTool server

LanguageTool checks grammar and style in German and English. The lab runs its own server on ursalia, so the editors and the browser extension on the Macs need not send text to the public LanguageTool service (admin/nixlab#1559). This page says how to point the clients at it, what the server does not do, and how it is watched.

### Addresses

| Name | Use |
| --- | --- |
| `https://languagetool.homelab.example` | the name the docs use |
| `https://lt.homelab.example` | shorter second name of the same server |

Both names exist only inside the NetBird mesh (no public record, nginx answers 403 to everyone else). The Mac must be a mesh peer, so use gusto or a Mac with NetBird running. The API has no login: the mesh is the access control.

Test from a mesh peer:

```bash
curl -s --data 'language=de-DE&text=Das ist ein Tset.' https://languagetool.homelab.example/v2/check
```

The answer is JSON with a match for "Tset".

### Editors (LTeX+)

LTeX+ talks to a LanguageTool server through `ltex.languageToolHttpServerUri`. Give the base address, without `/v2`.

VS Code, in `settings.json`:

```json
{
  "ltex.languageToolHttpServerUri": "https://languagetool.homelab.example"
}
```

Zed, in `settings.json`, under the LTeX+ language server (`ltex-ls-plus`):

```json
{
  "lsp": {
    "ltex-ls-plus": {
      "settings": {
        "ltex": {
          "languageToolHttpServerUri": "https://languagetool.homelab.example"
        }
      }
    }
  }
}
```

If the server name in your Zed LTeX+ extension differs, use the name under `lsp` that the extension registers. Without NetBird, LTeX+ gets no answer and reports an error; it does not fall back to the public service.

### Browser extension

In the LanguageTool extension (Chrome, Firefox, Safari): Settings, Advanced settings, turn on the option for a local or other server, and enter `https://languagetool.homelab.example/v2`. The server allows any origin (CORS), so the extension's own origin works. The menu label differs between versions ("Local server", "Other server").

### What the server does not do

- **n-grams**: the data for better detection of confused words is not loaded. nixpkgs has no option for it yet ([NixOS/nixpkgs#530324](https://github.com/NixOS/nixpkgs/issues/530324)). The data is several GB per language; ursalia has the room, so it can follow once there is an option or a fetch.
- **Word list**: the server cannot load a custom word list through nixpkgs ([NixOS/nixpkgs#217318](https://github.com/NixOS/nixpkgs/issues/217318)). The list stays in the clients: the LTeX+ dictionary setting and the extension's own dictionary.
- **Version**: nixpkgs ships LanguageTool 6.6, upstream is at 6.8. The pin watch (`services.pinnedReleases`) raises `PinnedPackageNewerRelease` once upstream has been ahead for a week.

### Where things are and how it is watched

| What | Where |
| --- | --- |
| Host part: unit, heap cap (2 GB), nginx names, probe, pin watch | `hosts/ursalia/languagetool.nix` |
| Mesh DNS zones, certificate names | `lib/host-roles.json`, `terraform/desec-tokens/acme-names.json` (`just host-roles`, `just desec-names`) |
| Probe | local probe of `/v2/languages` on ursalia, dashboard Homelab / Public endpoints (section for local probes) |
| Alert | `LocalProbeDown`, critical after 5 minutes without a successful probe |

The unit listens on `127.0.0.1:8160` only. Memory: the JVM heap is capped at 2 GB. A restart of `languagetool.service` is all a hang needs; there is no state.

## Services

Services are named by function, not by product. There are three kinds of reachability: public directly, public behind the NetBird reverse proxy with SSO, or mesh only.

| Name (`.homelab.example`) | App | Host | Reachable |
| --- | --- | --- | --- |
| `auth` | Pocket ID | zummi | public (nginx) |
| `mesh` | NetBird management/dashboard | grammi | public (Traefik terminates TLS) |
| `s3.aldrin` | Garage S3 API | aldrin | public (nginx) |
| `cloud` | OpenCloud | aldrin | public (nginx), login via Pocket ID; not behind the reverse proxy, its SSO would stop the sync clients |
| `short.homelab.example` | URL shortener (Chhoto URL) | aldrin | public (nginx), codes and names without login, management at `/admin/manage/` via Pocket ID. Codes (Crockford Base32) and names work in any upper/lower case; enter a name in lower case, a code with the same letters wins (`hosts/aldrin/shortener-nginx.nix`) |
| `mealie` | Mealie | grammi | reverse proxy + SSO, API for the techo5 Shows on the mesh ([how-to](#mealie-recipes-on-a-techo5-show)); `rezepte` redirects to it until the end of the transition (#603) |
| `traccar` | Traccar | grammi | mesh only (the Traccar Manager app cannot pass the proxy's SSO); device ingest for Teltonika trackers directly public at `teltonika-obd.homelab.example:5027` (TLS) |
| `grist` | Grist | grammi | reverse proxy + SSO |
| `opentodo` | OpenTodo | grammi | reverse proxy + SSO, [how-to](#run-and-update-opentodo); number `*031` in the overview of #603 |
| `opentodofamily` | OpenTodoFamily | grammi | reverse proxy + SSO, [how-to](#run-opentodofamily); number `*032` in the overview of #603 |
| `logchef` | logchef | grammi | reverse proxy + SSO |
| `grafana` | Grafana | grammi | reverse proxy + SSO |
| `metrics`, `logs` | aliases of `grafana` and `logchef` (permanent) | grammi | 301 redirect to the new name, path and query kept (Traefik); public dashboard links sent before the rename end there |
| `dash` | Grafana, public dashboards only | grammi | reverse proxy without login, Traefik passes only the public-dashboard paths ([why](#grafana-public-dashboards-through-dash)) |
| `victoriametrics` / `victorialogs` | VictoriaMetrics / VictoriaLogs UI | grammi | reverse proxy + SSO |
| `alertmanager` / `alerts` | Alertmanager UI (alerts, silences) | grammi | reverse proxy + SSO, `homelab_admins` only ([Alerting](#alerting)) |
| `garage-ui` | garage-ui | aldrin | mesh only |
| `paperless` | Paperless + paperless-gpt (`/paperless-gpt/`) | ursalia | in the mesh directly; from outside, through the reverse proxy, share links without login and the app via SSO; `dokumente` and `documents` redirect here ([why](#paperless-from-outside-share-links-public-and-the-app-sso)) |
| `ollama` | Ollama (behind Caddy) | zorlock | mesh only |
| `healthlog` | [HealthLog](https://github.com/MBombeck/HealthLog) ([`0497d60`](https://github.com/MBombeck/HealthLog/tree/0497d60a893784e709899cdb6fbdf155ef29e3e3) by Marc Bombeck) | ursalia | mesh only (the iOS app needs NetBird too), login via Pocket ID only (group `healthlog_users`); its own encrypted off-host copies in Garage on aldrin (bucket `healthlog-backups`, 30 days) |
| `bambuddy` | [Bambuddy](https://github.com/maziggy/bambuddy) ([`98ecaf5`](https://github.com/maziggy/bambuddy/tree/98ecaf5020e3a20a5de49859b8ad5a754d5ad85c) by MartinNYHC) | ursalia | through the reverse proxy with SSO (groups `bambuddy_user` / `bambuddy_admin`), then Bambuddy's own login via Pocket ID; printers by IP in LAN mode; virtual printer for Bambu Studio on ursalia's LAN address (ports in the home LAN only, from outside via the NetBird route into the home LAN) |
| `openinvento` | [OpenInvento](https://github.com/openinvento/openinvento) (mrtncode), the real inventory | ursalia | through the reverse proxy with SSO (groups `inventar_users` / `inventar_admins`), then login via Pocket ID without another prompt; the finder's page of the publicpage module (`/i/…`, `/api/publicpage/scan/…` and `/api/publicpage/label/…`; public collections and the sales page, `/public/collections/…` and `/public/sales/…` with their API paths, have flags of their own, on since 2026-12-22, #2277; the owner's `/api/publicpage/entries/…` stays behind SSO) is public (`openinvento_publicpage` in `reverse-proxy.tf`, on since 2026-11-20; the contact limit counts per worker, so up to 10 messages an hour per IP, openinvento#168); `inventar` redirects here; image built on the host, gets there only with `just openinvento-release <sha>` from the test system |
| `openinvento-dev` | OpenInvento, test system from upstream `main` and unreleased branches, with invented data (`just openinvento-dev-reset`) and without a backup | ursalia | the same as `openinvento`, public pages included; container, database, secrets and Pocket ID client of its own; `just openinvento-image` builds and rolls out here only |
| `karakeep` | [Karakeep](https://github.com/karakeep-app/karakeep) (bookmarks, smart lists, AI tags) | ursalia | in the mesh directly (app, browser extension, floccus with their API keys); from outside through the reverse proxy: the web UI after SSO (`karakeep_users`), the REST API `/api/v1/` without the proxy's login (API keys); login via Pocket ID only |
| `readeck` | [Readeck](https://codeberg.org/readeck/readeck) (read-later, OPDS) | ursalia | in the mesh directly; from outside through the reverse proxy: the web UI after SSO (`readeck_users` / `readeck_admins`), the apps' paths (`/api/`, `/opds/`, `/bm/`, `/.well-known/`, share links under `/@b/`) without the proxy's login, Readeck checks its own tokens |
| `miniflux` | [Miniflux](https://miniflux.app) (feed reader, Google Reader API for Reeder Classic) | ursalia | in the mesh directly; from outside through the reverse proxy: the web UI after SSO (`miniflux_users` / `miniflux_admins`), the client APIs (`/v1/`, `/reader/`, `/accounts/`) without the proxy's login, Miniflux checks its own credentials; login via Pocket ID ([RSS with Miniflux](#rss-with-miniflux)) |
| `atuin` | [Atuin](https://github.com/atuinsh/atuin) sync server (shell history) | ursalia | mesh only, no web interface; the clients log in with username and password and encrypt the history themselves ([admin/nixlab#1123](https://github.com/admin/nixlab/issues/1123)) |
| `languagetool` | [LanguageTool](https://languagetool.org) server (grammar and style checks, German and English) | ursalia | mesh only, no login; `lt.homelab.example` is a shorter second name; for LTeX+ and the browser extension ([how to](#check-text-with-the-own-languagetool-server), [admin/nixlab#1559](https://github.com/admin/nixlab/issues/1559)) |
| `fotos` | [Immich](https://github.com/immich-app/immich) (photos and videos) | ursalia | in the mesh directly, browser and app, login via Pocket ID only (groups `immich_users` / `immich_admins`); from outside only shared links, through the reverse proxy without login to [Immich Public Proxy](https://github.com/alangrainger/immich-public-proxy) (Alan Grainger) on aldrin, with WAF and CrowdSec there; visitor uploads into shares that allow them |
| `dns` | [AdGuard Home](https://github.com/AdguardTeam/AdGuardHome) | ursalia | DNS for the home LAN (53, DoT/DoQ 853, DoH) and people's devices in the mesh (NetBird nameserver group) ([why](#dns-with-adguard-home)) |
| `adguard` | AdGuard Home, admin UI | ursalia | through the reverse proxy with SSO (`homelab_admins`), then AdGuard's own login ([why](#dns-with-adguard-home)) |
| `intercept` | [ph-intercept](https://github.com/m00grin/ph-intercept) (m00grin) | ursalia | through the reverse proxy with SSO (`homelab`); the app drops each query's client before it reaches the browser (`HIDE_CLIENT`), domains stay visible; view only: the app refuses changes (`READ_ONLY`) and nginx passes GET only, so its buttons cannot pause blocking |
| `home` | [Home Assistant](https://www.home-assistant.io/) (Home Assistant OS) | homeassistant (home LAN, NetBird peer) | from outside through Nabu Casa Remote, not through the reverse proxy; MQTT and DNS-01 are the next two rows |
| `mqtt` | Mosquitto (Home Assistant add-on) | Home Assistant (home LAN, NetBird peer) | port 8883, MQTT over TLS: at home straight to HA (home router (Flint 4) answers the name locally), from outside through the reverse proxy as TLS passthrough to the peer, no SSO ([why](#mqtt-from-outside-tls-passthrough-to-home-assistant)) |
| `bark` | [bark-server](https://github.com/Finb/bark-server) | grammi | mesh only; push server of the Bark iOS app, the alerting's second channel ([how](#bark)); no basic auth, a push needs the device key |
| `acme` | dns01proxy (DNS-01 for Home Assistant) | grammi | mesh only, port 8446; HA resolves it through AdGuard, which passes the name on to the home router (Flint 4) ([why](#mqtt-from-outside-tls-passthrough-to-home-assistant)) |
| `doku` | This documentation (private version) | aldrin + ursalia | in the mesh admin devices only ([why](#private-docs-admin-devices-home-lan-login)), one A record per host; in the home LAN through a record of the router's own to ursalia, except a deny list; from outside a redirect to the public docs through the reverse proxy, `/login` to `doku-login` |
| `doku-login` | This documentation (private version) from the internet | aldrin | through the reverse proxy with SSO (group `docs-readers`), only with the proxy's secret header |

**Reverse proxy:** Traefik on grammi owns port 443. It terminates `mesh.homelab.example` itself and hands everything else via TCP passthrough with PROXY protocol v2 to `netbird-proxy`, which does TLS and ACME (tls-alpn-01) on its own. Login at the proxy is SSO against Pocket ID, limited to the NetBird groups of the respective app; on `paperless` the share links (`/share/`) need no login. The proxy reaches every service on grammi through the Traefik entrypoint `apps` (port 8090), which puts the maintenance switch and error pages in front ([maintenance mode](#maintenance-mode)).

**Mesh-only names:** Every name is its own NetBird DNS zone with one A record pointing at the mesh address (192.0.2.x). Public DNS does not know them; the certificate comes via DNS-01 through deSEC.

**Across all Linux hosts:** vmagent ships metrics, Vector ships journald and nginx logs to grammi. CrowdSec reads the nginx/Traefik logs on the public hosts. restic backups go to Garage buckets on aldrin, for Paperless additionally append-only to BorgBase.
**SMB and exit nodes:** Samba for the mesh only (`modules/samba-mesh.nix`) serves the share "Paperless" (paperless' consume directory) on ursalia and "Daten" on tummi. aldrin and zummi are NetBird exit nodes (`modules/netbird-exit-node.nix`).

### All services of the inventory

Generated from `inventory.json`, like the host table on [Hosts & roles](#all-hosts-of-the-inventory): every service with its hosts, criticality and endpoints. The table above explains the services in prose. The public site shows the example lab here.

| Service | Name | Hosts | Criticality | Endpoints (exposure) |
| --- | --- | --- | --- | --- |
| <span id="inv-service-docs"></span>`docs` | Documents | `club-vm` |  | `docs.example.org` (proxy) |
| <span id="inv-service-login"></span>`login` | Login | `vps` | core | `auth.example.org` (public) |
| <span id="inv-service-mail"></span>`mail` | Mail |  |  |  |
| <span id="inv-service-proxy"></span>`proxy` | Reverse proxy | `vps` | core | `proxy.example.org` (public) |
| <span id="inv-service-route"></span>`route` | Route into the hackerspace | `club-vm` |  |  |
| <span id="inv-service-storage"></span>`storage` | S3 storage | `nas` |  | `s3.example.org` (lan), `s3-console.example.org` (proxy) |

Next: [Modules](#modules).

## Modules

The modules under `modules/` carry the configuration shared by all hosts; every file explains in its header comment why it is the way it is. The public version contains them anonymised under `modules/` – as a reference, not directly importable: some read `hosts/<host>/*.yaml` and assume sops-nix. Several have options of their own.

| Module | Purpose | Options / notes |
| --- | --- | --- |
| [agent-read.nix](https://github.com/tioan/nixos-agent-gate/blob/v0.1.0/modules/agent-read.nix) | Input `nixos-agent-gate`: read-only SSH user for an AI agent: metrics, alerts and allowlisted journal units through one forced command, nothing that writes | `services.agentRead`: `enable`, `user`, `authorizedKeys`, `from`, `timeout`, `queryMaxBytes`, `outputMaxBytes`, `metrics.url`, `metrics.maxPoints`, `alerts.urls`, `logs.url`, `logs.hosts`, `logs.units`, `logs.maxLines`, `logs.maxAge` |
| [agent-test.nix](https://github.com/tioan/nixos-agent-gate/blob/v0.1.0/modules/agent-test.nix) | Input `nixos-agent-gate`: sSH user an AI agent runs tests on: VM tests as an untrusted Nix client, rootless container smoke tests, throwaway VMs of the hosts; internet-only network rules, CPU/memory caps, a scratch image | `services.agentTest`: `enable`, `user`, `uid`, `authorizedKeys`, `from`, `cpuQuota`, `memoryMax`, `scratchSize`, `maxRuntime`, `maxVms`, `ports.first`, `allowLoopbackPorts`, `hiddenPaths`, `outputMaxBytes`, `ctest.*`, `vm.*` |
| `agent-vm-lab.nix` | The lab's part of the agent's throwaway VMs (`lib.agentVms.<host>`), on top of the input's `agent-vm` module: no LUKS, btrfs scrub, initrd network or secrets, ifstate, timesyncd, NetBird, nightly upgrade timer, reboot metrics, Lanzaboote or hardware watchdog | – |
| [auto-upgrade.nix](https://github.com/tioan/nixos-git-deploy/blob/v0.2.1/modules/auto-upgrade.nix) | Input `git-deploy`: nightly `nixos-rebuild switch` of the checkout, fast-forwarded to a signed `main` first (signature-checked pull, trusted signers plus lock-only signers for flake.lock commits); never commits or pushes | `services.gitDeploy.autoUpgrade`: `enable`, `flakeDir`, `flakeAttr`, `updateInputs`, `dates`, `allowReboot`, `rebootWindow`, `rebootDueCommand`, `deployKeyFile`, `gitAuthorEmail`, `pull`, `verifySignatures` (`enable`, `trustedSigners`, `lockOnlySigners`, `package`); the lab's part in `modules/deploy.nix`, signers in `git-signers.nix` |
| [log-shipping.nix](modules/log-shipping.nix) | journald and nginx logs to VictoriaLogs via Vector | `services.logShipping`: `enable`, `victoriaLogsUrl`, `httpRetryStrategy`, `httpAuth`, `basicAuth.username`, `basicAuth.passwordFile` |
| [metrics-shipping.nix](modules/metrics-shipping.nix) | vmagent scrapes the local exporters and remote-writes to VictoriaMetrics | `services.metricsShipping`: `enable`, `remoteWriteUrl`, `basicAuth.username`, `basicAuth.passwordFile`, `exporterPorts`, `defaultExporters`, `exporterAddresses`, `extraScrapeConfigs` |
| [disk-health.nix](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/disk-health.nix) | SMART of physical disks: smartd self-tests (short weekly, extended monthly, staggered per disk), smartctl_exporter, `smart_selftest_*` textfile metrics, dashboard Disk Health | `services.diskHealth.devices` (by-id paths; the order decides the test slot); on ursalia and tummi |
| [home-wifi.nix](modules/home-wifi.nix) | WLAN on the home network "homelab": 5 GHz preferred, all bands as fallback, passphrase from sops, optionally a wired port with a higher metric as fallback, WLAN metrics (`wifi_link_*`) | `services.homeWifi`: `enable`, `interface`, `wiredFallback`; on tummi |
| [public-probes.nix](modules/public-probes.nix) | Probes the public endpoints from `inventory.json` from outside with the blackbox exporter, over IPv4 and IPv6 separately; what each endpoint must answer and which host probes it is in `public-probes-targets.nix` (a public endpoint without an entry stops the evaluation). Job `<host>-public-probes` | `services.publicProbes.enable`, `heartbeat.sopsFile` (ping to healthchecks.io while all of the host's probes succeed), `local` (services asked on the host itself over loopback, job `<host>-local-probes`, alert LocalProbeDown); #169, #1296 |
| [opentodo.nix](modules/opentodo.nix) | OpenTodo task manager: systemd unit with DynamicUser and `StateDirectory`, loopback only, sign-up closed, setup code required, web push and maps on; package `pkgs/opentodo.nix` (release binary) | `services.opentodo`: `enable`, `package`, `address`, `port`, `baseUrl`, `allowSignup`, `setupCode`, `push`, `maps`, `settings`, `environmentFiles`; #1296 |
| [opentodofamily.nix](modules/opentodofamily.nix) | OpenTodoFamily household app on top of OpenTodo: systemd unit with DynamicUser and `StateDirectory`, loopback only, the token key as a credential; package `pkgs/opentodofamily.nix` (source build) | `services.opentodofamily`: `enable`, `package`, `address`, `port`, `publicUrl`, `opentodoUrl`, `opentodoLink`, `timeZone`, `secretKeyFile`, `environmentFiles`; #1637 |
| [samba-mesh.nix](modules/samba-mesh.nix) | Samba for the mesh only: SMB3, macOS friendly, no guests, no NetBIOS; passwords of the Samba accounts from sops | `services.sambaMesh`: `enable`, `users`; shares, accounts and ACLs stay with the host; on ursalia and tummi |
| [hold.nix](https://github.com/tioan/nixos-git-deploy/blob/v0.2.1/modules/hold.nix) | Input `git-deploy`: hold for `just try`: `nixos-hold`, metric `nixlab_deploy_hold_since_timestamp_seconds`, warning in the login shell | `services.gitDeploy.hold`: `enable`, `file`, `commands`, `package`; the lab's part in [git-deploy-lab.nix](modules/git-deploy-lab.nix); on cuckoosegg too – [Test a branch before merging](#test-a-branch-on-a-host-before-merging) |
| [try-confirm-watchdog.nix](https://github.com/tioan/nixos-git-deploy/blob/v0.2.1/modules/try-confirm-watchdog.nix) | Input `git-deploy`: second net of `just try-confirm`: while a try is open, takes its way back early when neither the mesh targets nor the default gateways have answered for a few minutes; armed only by the arm script | `services.gitDeploy.tryConfirm.watchdog`: `enable`, `targets`, `defaultGateways`, `checkInterval`, `pingTimeout`, `cutOffAfter`; on every NixOS host, two mesh servers as targets (`profiles/common.nix`) – [Second net: the watchdog](#second-net-the-watchdog), #664 |
| [deploy.nix](modules/deploy.nix) | The lab's policy for the nightly upgrade (input `git-deploy`): GitHub deploy key, pinned host key, reboot window 04:00–06:00 | kept apart from the mechanism so that stays reusable |
| [planned-reboot.nix](modules/planned-reboot.nix) | Planned reboot on one weekday once the boot is old enough (`planned-reboot-due`, the script in `planned-reboot-due.nix`), metric `nixlab_reboot_pending`; the days are in `profiles/planned-reboot.nix` | `services.plannedReboot`: `weekday`, `minAgeDays`, `window.lower`, `window.upper`; every NixOS host |
| [drain.nix](modules/drain.nix) | Drain mode (#1904): `drain start [reason]` makes the host take no new work before a shutdown (listed services skip their start, a pre-build-hook refuses new Nix builds), `drain idle` / `just drained <host>` exits 0 once running work has ended, `drain stop` / `just undrain <host>` ends it; state in `/run/drain`, gone after a reboot; login warning and metrics `nixlab_drain_active`, `nixlab_drain_since_timestamp_seconds`. Maintenance mode and `nixos-hold` stay as they are | `services.drain`: `enable`, `units`, `nixBuilds`; imported on every NixOS host, enabled on ursalia |
| [nix-cache-lab.nix](modules/nix-cache-lab.nix) | The lab's own binary cache in Garage (`s3://nix-cache`): endpoint, bucket, public key and read key on every host; on ursalia the upload of the nightly prebuild and its keys | the prebuild itself: `services.gitDeploy.prebuild` ([input git-deploy](https://github.com/tioan/nixos-git-deploy/blob/v0.2.1/modules/prebuild.nix): `enable`, `updateInputs`, `hosts`, `dates`, `flakeCheck`, `uploadCommand`, `signingKeyFile`); secrets from `just nix-cache-secrets` |
| [s3-binary-cache.nix](https://github.com/tioan/nixos-s3-binary-cache/blob/v0.1.0/modules/s3-binary-cache.nix) | Input `s3-binary-cache`: an S3 bucket as substituter with its credentials, left out of the nightly upgrade when the endpoint does not answer; the upload tool that skips what cache.nixos.org has signed | `services.s3BinaryCache`: `endpoint`, `bucket`, `region`, `profile`, `credentialsFile`, `publicKey`, `alwaysAllowSubstitutes`, `skipWhenUnreachable` |
| [acme.nix](modules/acme.nix) | ACME defaults for every TLS host: DNS-01 against deSEC | token from `hosts/<host>/desec.yaml` (from Tofu) |
| [netbird.nix](modules/netbird.nix) | NetBird client in the mesh, registration via setup key, local metrics | setup key from `hosts/<host>/netbird.yaml` (from Tofu) |
| [netbird-exit-node.nix](modules/netbird-exit-node.nix), [forwarding.nix](modules/forwarding.nix) | The lab's part of the exit node (aldrin, zummi) and of the forward filter (every routing host); the modules themselves come from the input [netbird-extras](https://github.com/tioan/nixos-netbird-extras) (#763): filtered forwarding, traffic counters `netbird_exit_node_*` (without `nixlab_`, the dashboard reads them so), `accept_ra` guard | `services.netbirdExitNode`: `enable`, `wanInterface`, `client` (`mesh`), `metricPrefix` (`""`); `networking.forwardFilter`: `enable`, `ipv6`, `allow`, `overlayInterfaces`; VM tests `forwarding`, `netbird-exit-counters` |
| [netbird-group-sync.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/netbird-group-sync.nix) | grammi's part of the Pocket ID → NetBird group sync (`services.netbirdGroupSync` from the input [netbird-extras](https://github.com/tioan/nixos-netbird-extras), #763): config from `terraform/netbird/group-sync.json`, credentials from sops, Pocket ID over zummi's mesh name, metrics `nixlab_netbird_group_sync_*` | `netbirdApiUrl`, `pocketId.{url,connectAddress}`, `netbirdTokenFile`, `pocketIdApiKeyFile`, `configFile`/`settings`, `tokenUsers`, `peopleSource`, `userAgent`, `interval`, `connectRetrySeconds`, `metricPrefix`; check `netbird-group-sync` |
| [bark-server.nix](modules/bark-server.nix), [bark.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/bark.nix) | grammi's bark-server (mesh only, behind Traefik, no access log) |
| [alertmanager-bark.nix](modules/alertmanager-bark.nix) | the alert receiver for the Bark app: one push per group, replaced on resolve |
| [intruvia.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/intruvia.nix) | grammi's Intruvia, a viewer for the CrowdSec alerts of the lab: OCI container from upstream's image, sign-in through Pocket ID next to a local `admin`, PostgreSQL role with a password over loopback, Traefik router for a name that exists in the mesh only | image pin in `hosts/grammi/container-images.json`, hash of the release bundle in `hosts/grammi/intruvia.json`; database password from `hosts/grammi/intruvia.yaml` (`just intruvia-secret`); OIDC client in `terraform/pocket-id/intruvia.tf`, its secret from `hosts/grammi/intruvia-oidc.yaml` (`just intruvia-oidc-secret`); `just intruvia-password`; expiry of the hosts' ingest tokens in `hosts/grammi/intruvia-tokens.json` (alert IntruviaTokenExpiring) |
| [netbird.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/netbird.nix), [netbird-proxy.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/netbird-proxy.nix), [netbird-debug-upload.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/netbird-debug-upload.nix), [netbird-geolite.nix](https://github.com/admin/nixlab/blob/main/hosts/grammi/netbird-geolite.nix) | grammi's part of the NetBird control plane; the modules come from the input [netbird-server](https://github.com/tioan/nixos-netbird-server) (#763): combined server on local PostgreSQL with secrets from sops, Traefik routers `mesh-*` with the lab's middlewares, reverse proxy behind Traefik's SNI passthrough, debug bundle upload server, GeoLite age `nixlab_netbird_geolite_*` | `services.netbirdCombined` (`domain`, ports, `secretFiles`, `store.engine`, `database.createLocally`, `settings`, `setupPat`, `traefik.*`, `geoliteMetrics.*`), `services.netbirdProxy`, `services.netbirdUpload` (`name` = `netbird-debug-upload`); VM tests `netbird-server-combined`, `netbird-server-proxy`, `netbird-server-upload`, check `netbird-server-eval` |
| [ssh.nix](modules/ssh.nix) | Who may log in from where: root only on the mesh address, TCP forwarding only on the mesh, `AllowUsers`; no sshd penalties for the admin devices | keys stay per host |
| [ssh-user-ca.nix](modules/ssh-user-ca.nix) | SSH user CA for the agent's short-lived certificates: principals `agent-read` and `agent-root@<host>` with forced commands that log to the journal; off while `lab.ssh.userCA.keyFiles` is empty (#1962) | `lab.ssh.userCA`: `keyFiles`, `maxValiditySeconds`, `readJournalUnits` |
| [firewall.nix](modules/firewall.nix) | 22/80/443 public by default; hosts override it: grammi also opens 8883 (MQTT, rate-limited), ursalia and tummi only 22, cuckoosegg only 22 while bootstrapping, remote-collector nothing | the mesh interface is trusted in netbird.nix |
| [crowdsec.nix](modules/crowdsec.nix) | CrowdSec engine and firewall bouncer, whitelist for the lab hosts and for nix cache lookups | workarounds for bugs in the nixpkgs modules, documented in the header |
| [crowdsec-dynamic-allow.nix](modules/crowdsec-dynamic-allow.nix) | Postoverflow whitelist (`LookupHost`) for the configured scenarios only: no bans from the A address of a DNS name or from the AAAA's prefix; plus a writer that checks the name resolves | the home line's dyndns name, set in `crowdsec.nix` (#444) |
| [crowdsec-intruvia.nix](modules/crowdsec-intruvia.nix) | CrowdSec's IP bans to Intruvia on grammi through the HTTP notification plugin; active only on a host with its token and while Intruvia is on (`enabled` in `hosts/grammi/intruvia.json`) | token from `hosts/<host>/crowdsec-intruvia.yaml` (`just intruvia-crowdsec-token <host>`), into the plugin config as `${INTRUVIA_TOKEN}` from crowdsec.service's environment, never in the store |
| [networking.nix](modules/networking.nix) | Baseline of the rented VMs: systemd-resolved with DNS over TLS, no fallback resolvers, router advertisements off in the kernel through networkd.nix | via `profiles/public-vm.nix`; the links come from host-network.nix |
| [host-network.nix](modules/host-network.nix) | A host's network described once and configured by systemd-networkd (aldrin, grammi, zummi, tummi, ursalia; ifstate and dhcpcd until #664); links other daemons own (NetBird, containers, podman) stay unmanaged | `nixlab.networking`: `interfaces.<name>` (schema of networkd.nix; empty leaves the network to the host: remote-collector, cuckoosegg), `unmanaged`; `backend` is removed (#664 stage 5); `emitLLDP` derived from `inventory.json` – on for `medium: ethernet` interfaces of hosts whose `kind` is not `vm` (#662), a host's own value wins |
| [networkd.nix](modules/networkd.nix) | systemd-networkd per interface: static (/32 with on-link gateway, IPv6 via `fe80::1`) or DHCP with the MAC as client id (DHCPv4) and as DUID-LL (DHCPv6); foreign routes, rules and the listed links untouched (`ManageForeign* = false`, `Unmanaged`) | `networking.networkdHost`: `enable`, `keepForeignState` (default: wherever networkd runs, also without `enable` – remote-collector, cuckoosegg), `kernelRouterAdvertisements` (default off: `accept_ra`/`autoconf` 0 for `all` and `default` on every networkd host, so the NetBird client cannot raise unmanaged links to 2), `unmanaged`, `interfaces.<name>`: `addresses`, `gateways` (`address`, `onLink`), `dhcp.enable`, `dhcp.routeMetric`, `acceptRA`, `useDNS`, `emitLLDP` (`EmitLLDP = "nearest-bridge"`), `requiredForOnline`; VM test `networking-networkd` |
| [metrics.nix](modules/metrics.nix) | Prometheus exporters per host | protected by the firewall instead of bind addresses |
| [stalwart-dynamic-allow.nix](modules/stalwart-dynamic-allow.nix) | Keeps Stalwart's `AllowedIp` entries for a DNS name in sync (timer, `stalwart-cli`): the A address and the AAAA's prefix are never banned by Stalwart and not blocked by an existing `BlockedIp`; entries expire after `lifetime` unless a run extends them; metrics for resolved addresses, entries in force and the last run | the home line's dyndns name on sunni, `hosts/sunni/stalwart-home-line.nix` (#1019) |
| [qfeeds.nix](modules/qfeeds.nix) | Fetches the Q-Feeds threat-intelligence feeds for any licence tier (timer `qfeeds-fetch`, at most one poll every 20 minutes): every licensed feed once its `next_update` has passed, each line checked as an IP/network or domain, a list refused when empty or shrunk by more than `maxShrink`, the last good list kept on any error; key as a credential in the `Authorization` header only; metrics `nixlab_qfeeds_*`, alerts `QfeedsAuthRefused`, `QfeedsFetchFailing`, `QfeedsListStale`, row "Threat feeds (Q-Feeds)" of the dashboard Web & Security. Count only, nothing blocks on the lists; licence: internal use only | `services.qfeeds`: `enable`, `apiKeyFile`, `apiUrl`, `interval`, `query`, `maxShrink`, `maxListAge`, `listDirectory` and `group` (read-only); on ursalia, key in `hosts/ursalia/qfeeds.yaml` (#1455); VM test `qfeeds` |
| [textfile-metrics.nix](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/textfile-metrics.nix) | node_exporter's textfile collector; every writer runs as its own user and may write only `<dir>/writers/<name>/` (#320) | `services.textfileMetrics`: `directory`, `metricPrefix`, `writers.<name>` (script, timer, exceptions as `hardening`), `directories.<name>` for units defined elsewhere; root jobs (upgrade, backup) keep the root directory |
| [hardening.nix](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/hardening.nix) | One systemd sandbox profile for services, levels base/standard/strict, network none/netlink/loopback/any (#18) | `systemd.services.<name>.hardening`; every exception (capabilities, devices, system calls, writable paths) is an argument, the header says what each directive breaks |
| [logging.nix](modules/logging.nix) | Bounds journald, which otherwise grows up to 4 GB | |
| [qemu-guest.nix](modules/qemu-guest.nix) | QEMU guest agent with an RPC deny list: snapshots yes, shell and file access over the channel no. Checked over a real channel in an agent VM of sunni (#853): `guest-info` lists the 19 RPCs as disabled and they answer `CommandNotFound`, also while frozen; `guest-fsfreeze-freeze`/`-thaw`, `guest-fstrim`, `guest-network-get-interfaces` and `guest-shutdown` work. Its journal names only freeze, thaw, fstrim and shutdown calls. eth-services' panel (Virtualizor) restarts sunni through `guest-shutdown` (mode powerdown, then starts it again); it reads no disk usage or IPs over the agent and offers no snapshots | |
| [container-pins.nix](modules/container-pins.nix) | Podman images pinned by digest; refuses unpinned images and the auto-update label. Not in the shared list: imported by each container's file (ursalia) | `services.containerPins`: `images.<name>` (`image`, `tag`, `digest`, `source`, read-only `ref`), `enforce`; pins in `hosts/<host>/container-images.json`, bump with `just container-bump` or the weekly pull requests of `bump-prs.nix` ([Update a container image](#update-a-container-image)); tag choice in `container-bump.sh` |
| [hardware-watchdog.nix](https://github.com/tioan/nixos-textfile-metrics/blob/v0.1.0/modules/hardware-watchdog.nix) | Hardware watchdog held by systemd: PID 1 opens the device and pings it every half timeout; if PID 1 or the kernel hangs, the hardware resets the host. Holding it also keeps any other process (procd in a container, #117) from arming it. Marker metric `nixlab_hardware_watchdog_enabled`, alert `HardwareWatchdogInactive` | `services.hardwareWatchdog`: `enable`, `device` (default `/dev/watchdog0`), `softdog`, `blacklistedModules` (other watchdog drivers, so there is exactly one); timeout = the device's own (`RuntimeWatchdogSec=default`); on ursalia and tummi (`iTCO_wdt` blacklisted), aldrin, grammi and sunni (QEMU iTCO), cuckoosegg (i6300esb from Proxmox); `softdog` (kernel software watchdog, plus `kernel.panic=10` and `softlockup_panic`) on zummi |
| [nix.nix](modules/nix.nix) | Nix daemon, garbage collection, store optimisation | |
| [docs-site.nix](modules/docs-site.nix) | The private docs site (flake package `docs-site`) under `doku` on the mesh | `services.docsSite`: `enable`, `package`, `fqdn`, `allow` (default: the whole mesh; in the lab only the admin devices from `admin-peers.json`), `redirectPort`, `redirectTo`, `login.{port,fqdn,secret}`, `lan.{networks,deny,interfaces}`; on aldrin and ursalia |
| [lab.nix](modules/lab.nix) | Lab constants, declared once; the values come from `inventory.json` (`profiles/services.nix`) | `lab.mesh`: `ipv4`, `ipv6`, `networks` (read-only list of both); `lab.oidc.issuer` (Pocket ID), `lab.s3.endpoint` (Garage) |
| [web-baseline.nix](modules/web-baseline.nix) | Security headers, default servers (444 / redirect) and the vhost helper for every nginx, see [Web baseline](#web-baseline-headers-default-servers-vhosts) | `lab.web.securityHeaders`, `lab.web.nginx.headers` (read-only), `lab.vhosts.<name>`: `port`, `websockets`, `meshOnly`, `allow`, `proxyListener`, `realip`, `maintenance`, `waf`, `serverName`, `extraConfig`, `nginx`; on aldrin, ursalia, zummi and grammi (headers for Traefik) |
| [maintenance-lab.nix](modules/maintenance-lab.nix) | Maintenance mode for nginx and Traefik: a flag file switches a name to a 503 page, the same page on 502/504 | `services.maintenanceMode` (machinery in the input [nixos-maintenance-mode](https://github.com/tioan/nixos-maintenance-mode)), see [Maintenance mode](#maintenance-mode) |
| [hotfixes.nix](modules/hotfixes.nix) | Package hotfixes that switch themselves off and warn once nixpkgs has the fix | module argument `hotfix`, overlays from `modules/hotfixes/`, see [Hotfix a package](#hotfix-a-package) |
| [base.nix](modules/base.nix) | Locale, console, time and tools for debugging | |
| [acme-caa.nix](modules/acme-caa.nix), [acme-caa-options.nix](modules/acme-caa-options.nix) | The ACME clients of a host, their accounts, and a check that the CAA records still let each account renew (#411); the options are shared with the Mac side | `services.acmeCaa`; a sandboxed textfile writer |
| [adguardhome-notify.nix](modules/adguardhome-notify.nix) | AdGuard Home as a `Type=notify` unit: started only once its DNS and HTTP listeners are bound; needs a package that sends `READY=1` (`pkgs.nixlab.adguardhome-ecs`) | `lab.adguardhome.sdNotify` |
| [mesh-names.nix](modules/mesh-names.nix) | Names a host serves inside the mesh only (`lab.meshNames`); set by `lab.vhosts` with `meshOnly` and the docs site, by hand elsewhere; only a declaration, read by `lib.hostRoles` and `terraform/netbird/mesh-services.tf` | works on NixOS and nix-darwin |
| [dns01-names.nix](modules/dns01-names.nix) | Names a host answers ACME DNS-01 challenges for outside `security.acme.certs` (a Caddy of its own, a DNS-01 proxy); only a declaration, read by `lib.dns01Names` and `terraform/desec-tokens` | works on NixOS and nix-darwin |
| [pinned-releases.nix](modules/pinned-releases.nix), [flake-input-tags.nix](modules/flake-input-tags.nix), [flake-input-lag.nix](modules/flake-input-lag.nix), [github-api.nix](modules/github-api.nix) | How long a newer upstream release of a pinned package, a newer tag of a tag-pinned flake input, or a newer revision of a branch-locked input has been waiting (#553); `github-api.nix` is the shared GitHub setup of the three writers | `services.pinnedReleases`, `services.flakeInputTags`, `services.flakeInputLag`; alerts in [monitoring](#monitoring) |
| [backup-mx.nix](modules/backup-mx.nix) | Relay-only secondary MX with Postfix: accepts mail for declared recipients only (550 for the rest, no backscatter), queues it while the primary is down and relays it to the primary alone over verified TLS; postscreen, rate limits, optional DNSBL with an access key from a file, optional SPF check that defers a fail (450) instead of refusing it; Postfix exporter, CrowdSec collection `crowdsecurity/postfix`, dashboard "Backup MX", alerts `BackupMxQueued`, `BackupMxMailExpired`, `BackupMxDown` (#853) | `services.backupMx`: `hostname`, `domains`, `recipients`, `primary.{host,port}`, `queueLifetime` (14 days), `retryInterval`, `listenAddresses`, `tls.{certFile,keyFile}`, `rateLimits.*`, `dnsbl.{sites,threshold,keyFile}`, `spf.enable`, `metrics.*`; on aldrin for sunni, recipients from `lib/mail.nix`, DNSBL Spamhaus ZEN via the free DQS (key: `just spamhaus-dqs-key`; DBL/ZRD in #905/#906); sunni skips its own SPF check for aldrin and exempts it from fail2ban (`hosts/sunni/stalwart-inbound.nix`) |
| [loopback-v6-proxy.nix](modules/loopback-v6-proxy.nix) | Answers on `[::1]` for a service that only listens on `127.0.0.1`, through a socket-activated `systemd-socket-proxyd` | so a loopback-only endpoint is dual stack |
| [no-redirects.nix](modules/no-redirects.nix) | No ICMP redirects in either direction (#310) | imported by `base.nix` for every host and by the gw-remote container |
| [push-deploy.nix](modules/push-deploy.nix) | Nightly push deploys from one host to hosts that must not pull their own configuration (cuckoosegg, remote-collector): built on the pushing host and switched over SSH | trust runs one way: the pusher holds a key for root on each target |
| [restic-lab.nix](modules/restic-lab.nix), [restic-data.nix](modules/restic-data.nix), [restic-sqlite.nix](modules/restic-sqlite.nix), [restic-sqlite-steps.nix](modules/restic-sqlite-steps.nix) | The lab's part of the restic jobs (target Garage on aldrin, per-host secrets); `restic-data` backs up a whole data disk on its own bucket (tummi, ursalia); `restic-sqlite` backs up SQLite databases as consistent copies instead of the live files | `services.resticS3.jobs.<name>` from the input `restic-verified` |
| [telemetry-ingest.nix](modules/telemetry-ingest.nix), [telemetry-sender.nix](modules/telemetry-sender.nix) | vmauth as the one way in for metrics and logs from other hosts (ingest on grammi, `:8437`, TLS), and the senders: once `hosts/<host>/telemetry.yaml` exists, vmagent and Vector ship to it with a user of their own | one user per sender, only the write paths it needs |
| [textfile-metrics-lab.nix](modules/textfile-metrics-lab.nix), [intel-gpu-metrics-lab.nix](modules/intel-gpu-metrics-lab.nix) | The lab side of the inputs `textfile-metrics` and `intel-gpu-metrics`: the sandbox profile, the textfile collector with its sandboxed writers, the single writers, and the Intel GPU bridge on ursalia | the lab's own metrics keep the prefix `nixlab_` |
| [v64-measure.nix](modules/v64-measure.nix) | Measures what ipv64.net's v64 blocklist would add on top of CrowdSec without blocking anything (#171, about 30 days) | then: block with guardrails, or drop the module |
| [waf-lab.nix](modules/waf-lab.nix) | The lab's glue for `waf.nix`: where the bouncer key lives (`hosts/<host>/waf.yaml`, written by `just waf-key <host>`) | until that file exists the AppSec engine runs but no proxy asks it |

Next: [Hosts & inventory](#hosts--inventory).

## Hosts & inventory

The machines of the lab, how NixOS and OpenTofu describe them, and the inventory.

<div class="grid cards" markdown>

-   **Learn**: step by step, builds on the previous tutorial

    ---

    - [2. Add and deploy the first host](#tutorial-2-add-and-deploy-the-first-host)

-   **Do**: one task, its steps

    ---

    - [Add a new host](#add-a-new-host)
    - [Build for aarch64-linux](#build-for-aarch64-linux)

-   **Understand**: why it is built this way

    ---

    - [NixOS & OpenTofu](#nixos--opentofu)
    - [macOS hosts](#macos-hosts)

-   **Look up**: facts to look up

    ---

    - [Hosts & roles](#hosts--roles)
    - [Contents of hosts/&lt;host&gt;/](#contents-of-hostshost)
    - [Inventory](#inventory)
    - [Inventory schema](#inventory-schema)
    - [Inputs and their pins](#inputs-and-their-pins)
    - [gusto – the admin workstation](#gusto--the-admin-workstation)
    - [gruffi – the home router](#gruffi--the-home-router)

</div>

Next: [Tutorial 2: Add and deploy the first host](#tutorial-2-add-and-deploy-the-first-host).

## Tutorial 2: Add and deploy the first host

`demo` runs NixOS, but nothing in the lab describes it yet. This tutorial gives it a configuration in the repository, lists it in the inventory and deploys it from `admin`. Afterwards the repository decides what runs on `demo`.

### The machine's hardware

On a new machine, `nixos-generate-config` writes `hardware-configuration.nix`: disks, kernel modules, network cards. Copy it into the host's directory:

```bash title="admin"
mkdir -p hosts/demo
scp root@demo:/etc/nixos/hardware-configuration.nix root@demo:/etc/nixos/network.json hosts/demo/
```

> **Replayed in the test**
>
> `demo` is a test VM: its hardware file describes the VM and the test network (`network.json`), and it must stay, or the test loses the machine. In nixlab the file comes from the install ([Add a new host](#add-a-new-host), step 1).

### The configuration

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

### The inventory

`flake.nix` builds a configuration for every host marked as managed in `inventory.json`. Add `demo` and tell git about the new files, since a flake sees only files git knows:

```bash title="admin"
jq '.hosts.demo = {"kind": "vm", "site": "test", "managed": true}' inventory.json > inventory.json.new
mv inventory.json.new inventory.json
git add flake.lock inventory.json hosts/demo
nix eval .#nixosConfigurations --apply builtins.attrNames
```

Now the answer is `[ "demo" ]`.

### Deploy

`nixos-rebuild` builds the configuration on `admin`, copies it to `demo` and switches to it:

```bash title="admin"
nixos-rebuild switch --flake .#demo --target-host root@demo
ssh root@demo cat /etc/lab-release
git commit -qm "demo: first host"
```

> **Replayed in the test**
>
> `admin` has no cache to download from; the test gives it everything the tutorials' configurations need. In nixlab a host is listed in more places (`nixosConfigurations` in `flake.nix`, `lib/host-roles.json`, the OpenTofu modules, `.sops.yaml`, see [Add a new host](#add-a-new-host)), and a pull host fetches its own configuration from GitHub: `just ship` commits and pushes, then has the host pull and switch (`just deploy`):
>
> ```bash title="gusto"
> just ship demo "demo: first host"
> ```

Next: [Tutorial 3: Publish the first service, mesh only](#tutorial-3-publish-the-first-service-mesh-only).

## Add a new host

A host appears in several places in the repo, because NixOS and OpenTofu deliberately share no host list (see [What is deliberately not wired](#what-is-deliberately-not-wired)). This guide walks through them in order.

### 1. Provide the machine

Rented VMs are created by hand at the provider; bare metal and the Hackspace VM follow the installation guides in `docs/install-*.md`. The result is a NixOS install with an SSH host key (the host's identity) and a post-quantum age key (`/var/lib/sops-nix/key.txt`, see step 4); both must be known before the install and go to nixos-anywhere through `--extra-files`, for instance.

### 2. Create the configuration

- Create `hosts/<host>/configuration.nix` and `hardware-configuration.nix`.
- Network: describe the links in `nixlab.networking.interfaces.<name>` (static addresses and gateways, or `dhcp.enable` and `acceptRA`), systemd-networkd configures them – see [modules](#modules) (`host-network.nix`, `networkd.nix`). Remove `networking.useDHCP` from the generated `hardware-configuration.nix` or leave its `mkDefault`; networkd turns it off.
- Add it to `nixosConfigurations` in `flake.nix`: the host's profiles by their names in `lib/hosts.nix` (`pulled`, `publicVm`, `services`, `homeNuc`, `docsSite`, from the files `profiles/pulled.nix`, `public-vm.nix`, … – `common` is always in) and the modules only it has. `mkHost` adds `hosts/<host>/configuration.nix` itself. A profile the host does not import gets a comment saying why ("does not import profile X because …"). A module reads another nixpkgs as `inputs.<pin>.legacyPackages.${system}`, never as an argument of its own and never as a `specialArgs` entry, a container's included (`checks.no-pin-args`).

### 3. Add it wherever hosts are listed

| File | Entry |
| --- | --- |
| `flake.nix` | `nixosConfigurations.<host>` (profiles and own modules) |
| `inventory.json` | `hosts.<host>` with `"managed": true` – kind, site, owner, unlock (see [Inventory](#inventory)) |
| `lib/host-roles.json` | not by hand: `just host-roles` generates it from the configurations, `checks.host-roles` fails while it is behind. The `justfile` (`hosts` for pull, `push_hosts` for push hosts, `maintenance_hosts` for hosts with `services.maintenanceMode.enable`), `terraform/netbird` (one setup key per host, exit nodes, mesh-only names) and `terraform/github` (one deploy key per host) read it. A push host also needs a target with a time slot in `hosts/ursalia/push-deploy.nix` (`checks.push-targets`). The NetBird group is `servers`; a host that does not belong there sets `services.netbirdMesh.setupKeyGroup` in its configuration. A host gets a deploy key if its configuration reads the sops secret `github_deploy_key` (profile `pulled` via `modules/deploy.nix`); write access only with `services.gitDeploy.prebuild.enable` (it pushes `flake.lock`), otherwise read-only. |
| `terraform/desec-tokens`, `terraform/desec-remote` | not by hand: every host with names in `acme-names.json` (`just desec-names`) gets a deSEC token. It is pinned to `lab.publicAddress` (`just public-addresses`); unpinned only where the uplink of its site in `inventory.json` has no static address (ursalia, zorlock: `home`). A host with neither fails `just desec-plan`. |

### 4. sops recipient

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

### 5. Mint keys and tokens

| Recipe | Result | Note |
| --- | --- | --- |
| `just netbird-key <host>` | `hosts/<host>/netbird.yaml` | one-off setup key, **valid for 24 h** – deploy right after; run `just host-roles` first, or Tofu does not know the host |
| `just desec-key <host>` | `hosts/<host>/desec.yaml` | only for hosts with their own certificates |
| `just github-key <host>` | `hosts/<host>/github.yaml` + `github-deploy.pub` | pull hosts only; run `just host-roles` first, or Tofu does not know the host |

Recipes that need sops take the workstation key (`workstation-pq`) from 1Password (on gusto set up by home-manager, see [just recipes](#just-recipes)).

### 6. Deploy and check

- First deploy within 24 h of `netbird-key`. The host registers itself in the mesh at startup; Tofu finds it by name through `data "netbird_peer"`.
- Run `just host-roles` and `just topology` and commit the results – otherwise `nix flake check` fails.
- `just inventory-collect` (host key, interfaces), set `network`/`ipv4` by hand, then `just inventory-test`; `just mac-switch` on gusto (its known_hosts comes from the inventory) – a new managed host also gets its SSH block there automatically, with `hosts/gusto/ssh/<host>.homelab.example.pub`.
- Add app secrets once the host is running: [Add secrets](#add-secrets).
- Update the docs: [Hosts & roles](#hosts--roles), [Services](#services-1).

Next: [Build for aarch64-linux](#build-for-aarch64-linux).

## Build for aarch64-linux

The lab has no ARM server. Builds for `aarch64-linux` – a package for an ARM board, `nixpkgs-review` on aarch64, an image – run in a NixOS VM on **zorlock**: nix-darwin's Linux builder (`nix.linux-builder`) in its VZ variant `darwin.linux-builder-vz`: native aarch64 on Apple's Virtualization.framework, 6 cores, 8 GiB RAM (admin/nixlab#793). Chosen on 2026-12-02 over buying hardware: a Raspberry Pi or an RK3588 board is an order of magnitude slower than the M6.

### Build

From gusto, in a real terminal (SSH to zorlock with the YubiKey):

```bash
nix build --eval-store auto --store ssh-ng://zorlock <installable>
```

for example `nixpkgs#legacyPackages.aarch64-linux.hello`. The flake is evaluated on gusto, the build runs on zorlock: its nix-daemon hands every `aarch64-linux` derivation to the VM. That works as an ordinary, untrusted client – nothing in `trusted-users` changes. The result stays in zorlock's store; `nix copy --from ssh-ng://zorlock <path>` fetches it if it is needed on gusto.

Large `nixpkgs-review` runs still belong on gusto, not zorlock: their results would fill the disk Ollama and paperless-gpt need.

### The VM runs only while it is used

Ollama needs most of zorlock's 32 GB and evicts models when free RAM runs low. So the VM is not running all the time – nixpkgs' VZ builder does this by itself, without a lab module:

- **Start:** `vzvm`, the small launchd service that runs the VM, listens on `127.0.0.1:31022`, where the nix-daemon connects to `linux-builder`. The first connection boots the guest and is held until its sshd answers, about 12 seconds.
- **Stop:** after 15 minutes without a connection `vzvm` powers the guest off (`virtualisation.vz.idleTimeout`; nixpkgs' default is 10 minutes). The next build boots it again.
- **Disk:** ephemeral – wiped when the launchd job starts (switch, reboot, `just builder-down`), not between on-demand boots; in between, the guest's own garbage collection keeps it in bounds.

`vzvm` logs to the unified log (subsystem `systems.applicative.vzvm`: `incoming connection; booting guest`, `no connections for 900s; stopping guest`). The guest system is the one cache.nixos.org has built; cores, memory, disk size and the idle time are read only on the host. Rosetta stays on (the default): turning it off would change the guest, and the VM refuses to start without Rosetta on zorlock.

Until 2026-12 this was QEMU plus a socket-activation proxy of the lab's own (`modules/darwin/linux-builder-on-demand.nix`); the same idea as an option for nix-darwin (nix-darwin/nix-darwin#1922) was closed in favour of the VZ builder.

| Recipe | What it does |
| --- | --- |
| `just builder-status` | Whether `vzvm` runs, its pid, and its last events (guest booting or stopping) |
| `just builder-up` | Boot the VM ahead of a batch of builds (counts as activity) |
| `just builder-down` | Stop the VM now instead of after 15 minutes (wipes the disk) |

The recipes are optional; a build starts the VM by itself.

### Pitfalls

**Never test with `--rebuild` or `--check`.** Nix builds check mode on the machine that runs the build and never asks a remote builder – zorlock then answers:

```text
error: Cannot build '…-hello-2.12.3.drv'.
       Reason: platform mismatch
       Required system: 'aarch64-linux'
       Current system: 'aarch64-darwin'
```

Without `--rebuild`, `hello` would only come from the cache and not test the VM either. To test the VM, build something no cache has:

```bash
nix build --eval-store auto --store ssh-ng://zorlock --print-out-paths --impure --expr 'derivation { name = "builder-test-${toString builtins.currentTime}"; system = "aarch64-linux"; builder = "/bin/sh"; args = [ "-c" "echo ok > $out" ]; }'
```

**The warning `ignoring the client-specified setting 'store'`** comes from zorlock's daemon echoing gusto's client settings and is harmless. The same goes for `builders`: it is a restricted setting, so gusto's empty `builders =` does not reach zorlock.

**`--builders` from gusto does not help either** – also restricted for an untrusted client. The VM is used because zorlock's own `/etc/nix/machines` lists it.

Next: [NixOS & OpenTofu](#nixos--opentofu).

## NixOS & OpenTofu

Yes, the two are wired together – with the repo as the shared interface. OpenTofu manages what exists outside the machines behind an API (NetBird account, deSEC tokens, Pocket ID groups); NixOS manages the machines. The two never talk to each other directly: Tofu only runs on the MacBook through `just`, Nix never evaluates Tofu state.

<figure class="nx-diagram">
<svg viewBox="0 0 680 452" role="img" aria-label="Tofu and NixOS only share files in the repo: OpenTofu talks to the APIs, its results land as files in the repo, and the Nix flake reads those files" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-ts{font-size:12px}.nx-tx{font-size:11px}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-coral rect{fill:#faece7;stroke:#993c1d}.nx-coral .nx-t{fill:#4a1b0c}.nx-coral .nx-s{fill:#993c1d}.nx-blue rect{fill:#e6f1fb;stroke:#185fa5}.nx-blue .nx-t{fill:#042c53}.nx-blue .nx-s{fill:#185fa5}</style>
<text class="nx-t" x="16" y="24">Tofu and NixOS only share files in the repo</text>
<text class="nx-s" x="16" y="42">Arrows show where data flows</text>
<text class="nx-s" x="76" y="78" text-anchor="middle">API (over the network)</text>
<text class="nx-s" x="224" y="78" text-anchor="middle">OpenTofu on the MacBook</text>
<text class="nx-s" x="387" y="78" text-anchor="middle">Repo files</text>
<text class="nx-s" x="571" y="78" text-anchor="middle">Nix flake</text>
<path class="nx-line" d="M152 114.0 H136"/><path class="nx-line" d="M142 110.0 L136 114.0 L142 118.0"/><path class="nx-line" d="M146 110.0 L152 114.0 L146 118.0"/>
<path class="nx-line" d="M152 174.0 H136"/><path class="nx-line" d="M142 170.0 L136 174.0 L142 178.0"/><path class="nx-line" d="M146 170.0 L152 174.0 L146 178.0"/>
<path class="nx-line" d="M152 234.0 H136"/><path class="nx-line" d="M142 230.0 L136 234.0 L142 238.0"/><path class="nx-line" d="M146 230.0 L152 234.0 L146 238.0"/>
<path class="nx-line" d="M296 114.0 H312"/><path class="nx-line" d="M306 110.0 L312 114.0 L306 118.0"/>
<path class="nx-line" d="M312 174.0 H296"/><path class="nx-line" d="M302 170.0 L296 174.0 L302 178.0"/>
<path class="nx-line" d="M296 234.0 H312"/><path class="nx-line" d="M306 230.0 L312 234.0 L306 238.0"/>
<path class="nx-line" d="M462 114.0 H478"/><path class="nx-line" d="M472 110.0 L478 114.0 L472 118.0"/>
<path class="nx-line" d="M462 174.0 H478"/><path class="nx-line" d="M472 170.0 L478 174.0 L472 178.0"/>
<path class="nx-line" d="M462 234.0 H478"/><path class="nx-line" d="M472 230.0 L478 234.0 L472 238.0"/>
<path class="nx-line" d="M462 294.0 H478"/><path class="nx-line" d="M472 290.0 L478 294.0 L472 298.0"/>
<path class="nx-line" d="M296 186 H304 V294.0 H312"/><path class="nx-line" d="M306 290.0 L312 294.0 L306 298.0"/>
<a data-target="nixos-to-tofu" tabindex="0" role="link" class="nx-coral"><rect x="16" y="90" width="120" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="76" y="112" text-anchor="middle">NetBird API</text><text class="nx-s" x="76" y="129" text-anchor="middle">mesh.homelab.example</text></a>
<a data-target="nixos-to-tofu" tabindex="0" role="link" class="nx-coral"><rect x="16" y="150" width="120" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="76" y="172" text-anchor="middle">Pocket ID API</text><text class="nx-s" x="76" y="189" text-anchor="middle">auth.homelab.example</text></a>
<a data-target="desec-token" tabindex="0" role="link" class="nx-gray"><rect x="16" y="210" width="120" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="76" y="232" text-anchor="middle">deSEC API</text><text class="nx-s" x="76" y="249" text-anchor="middle">token management</text></a>
<a data-target="netbird-setup-key" tabindex="0" role="link" class="nx-gray"><rect x="152" y="90" width="144" height="108" rx="8" stroke-width="1"/><text class="nx-t" x="224" y="142" text-anchor="middle">netbird</text><text class="nx-s" x="224" y="159" text-anchor="middle">terraform/netbird</text></a>
<a data-target="desec-token" tabindex="0" role="link" class="nx-gray"><rect x="152" y="210" width="144" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="224" y="232" text-anchor="middle">desec-tokens</text><text class="nx-s" x="224" y="249" text-anchor="middle">terraform/desec-tokens</text></a>
<a data-target="netbird-setup-key" tabindex="0" role="link" class="nx-gray"><rect x="312" y="90" width="150" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="387" y="112" text-anchor="middle">netbird.yaml</text><text class="nx-s" x="387" y="129" text-anchor="middle">hosts/host/, sops</text></a>
<a data-target="proxy-services" tabindex="0" role="link" class="nx-blue"><rect x="312" y="150" width="150" height="48" rx="8" stroke-width="1"/><text class="nx-t nx-ts" x="387" y="172" text-anchor="middle">proxy-services.json</text><text class="nx-s" x="387" y="189" text-anchor="middle">hosts/grammi/, plain text</text></a>
<a data-target="desec-token" tabindex="0" role="link" class="nx-gray"><rect x="312" y="210" width="150" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="387" y="232" text-anchor="middle">desec.yaml</text><text class="nx-s" x="387" y="249" text-anchor="middle">hosts/host/, sops</text></a>
<a data-target="peers" tabindex="0" role="link" class="nx-gray"><rect x="312" y="270" width="150" height="48" rx="8" stroke-width="1"/><text class="nx-t nx-ts" x="387" y="292" text-anchor="middle">expected-peers.json</text><text class="nx-s" x="387" y="309" text-anchor="middle">terraform/netbird/</text></a>
<a data-target="netbird-setup-key" tabindex="0" role="link" class="nx-gray"><rect x="478" y="90" width="186" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="571" y="112" text-anchor="middle">netbird.nix</text><text class="nx-s" x="571" y="129" text-anchor="middle">modules/, setup key</text></a>
<a data-target="proxy-services" tabindex="0" role="link" class="nx-gray"><rect x="478" y="150" width="186" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="571" y="172" text-anchor="middle">topology.nix</text><text class="nx-s" x="571" y="189" text-anchor="middle">Grafana topology</text></a>
<a data-target="desec-token" tabindex="0" role="link" class="nx-gray"><rect x="478" y="210" width="186" height="48" rx="8" stroke-width="1"/><text class="nx-t" x="571" y="232" text-anchor="middle">acme.nix</text><text class="nx-s" x="571" y="249" text-anchor="middle">modules/, DNS-01 token</text></a>
<a data-target="peers" tabindex="0" role="link" class="nx-gray"><rect x="478" y="270" width="186" height="48" rx="8" stroke-width="1"/><text class="nx-t nx-tx" x="571" y="292" text-anchor="middle">netbird-expected-peers.nix</text><text class="nx-s" x="571" y="309" text-anchor="middle">hosts/grammi/, metric</text></a>
<text class="nx-s" x="16" y="346">tofu apply creates account, policies and tokens and gets setup keys and tokens back;</text>
<text class="nx-s" x="16" y="363">just netbird-key and desec-key encrypt them with sops for the target host into the repo.</text>
<a data-target="proxy-services" tabindex="0" role="link" class="nx-blue"><rect x="16" y="382" width="316" height="52" rx="8" stroke-width="1"/><text class="nx-t" x="174" y="406" text-anchor="middle">Both sides read proxy-services.json</text><text class="nx-s" x="174" y="423" text-anchor="middle">maintained by hand, plain text in the repo</text></a>
<a data-target="nixos-to-tofu" tabindex="0" role="link" class="nx-coral"><rect x="348" y="382" width="316" height="52" rx="8" stroke-width="1"/><text class="nx-t" x="506" y="406" text-anchor="middle">Runs on NixOS itself (grammi, zummi)</text><text class="nx-s" x="506" y="423" text-anchor="middle">Reverse direction: no tofu apply without these hosts</text></a>
</svg>
</figure>

Tofu never writes to a host directly: every result ends up as a file in the repo and reaches the host only with the next deploy.

### The touch points

#### NetBird setup key

| Direction | File | Created by | Read by | Contents |
| --- | --- | --- | --- | --- |
| Tofu → NixOS | `hosts/<host>/netbird.yaml` | `just netbird-key <host>` (`tofu output setup_keys` → `sops encrypt`) | `modules/netbird.nix` (`sopsFile`) | One-time setup key, valid for 24 h |

The flow for a new host: Tofu creates the setup key, `just netbird-key` writes it encrypted for exactly that host (its post-quantum age key, `&<host>-pq` in `.sops.yaml`) to `hosts/<host>/netbird.yaml`, commit, deploy within 24 h. The host registers itself on start; Tofu does not manage peers, it looks them up by name via `data "netbird_peer"`.

#### deSEC token

| Direction | File | Created by | Read by | Contents |
| --- | --- | --- | --- | --- |
| Tofu → NixOS | `hosts/<host>/desec.yaml` | `just desec-key <host>` (`tofu output acme_tokens` → `sops encrypt`) | `modules/acme.nix` (`sopsFile`) | deSEC token only for the `_acme-challenge` TXT records of its own names, VMs pinned to their IP |

#### Expected and admin peers

| Direction | File | Created by | Read by | Contents |
| --- | --- | --- | --- | --- |
| Tofu → NixOS | `terraform/netbird/expected-peers.json` | `just netbird-apply` (`tofu output expected_peers`, computed from the policies in `expected-peers.tf`) | `hosts/grammi/netbird-expected-peers.nix` (`builtins.readFile`) | Expected NetBird peers per host as metric `netbird_expected_peers`, next to the real network map in the NetBird dashboard (e.g. aldrin 6, grammi 8) |
| Tofu → NixOS | `terraform/netbird/admin-peers.json` | `just netbird-apply` (`tofu output admin_peers`, from the group `admin-workstations`, `admin-peers.tf`) | `profiles/docs-site.nix` (`builtins.readFile`, option `services.docsSite.allow`) | Mesh addresses of the admins' devices (v4 and v6 per device) – who may read the private docs |

#### proxy-services.json

| Direction | File | Created by | Read by | Contents |
| --- | --- | --- | --- | --- |
| shared | `hosts/grammi/proxy-services.json` | by hand | `terraform/netbird/reverse-proxy.tf` (`jsondecode(file(...))`) and `topology.nix` | Name → app, port, groups of the reverse proxy services |

#### GitHub deploy key

| Direction | File | Created by | Read by | Contents |
| --- | --- | --- | --- | --- |
| repo → both | `hosts/<host>/github.yaml` + `github-deploy.pub` | `just github-key <host>` (`ssh-keygen` → `sops encrypt`) | private half: `modules/deploy.nix` (`sopsFile`); public half: `terraform/github` (`file(...)`) | Deploy key for `/etc/nixos`; Tofu only ever sees the public half |

#### NixOS → Tofu

| Direction | File | Created by | Read by | Contents |
| --- | --- | --- | --- | --- |
| NixOS → Tofu | NetBird server on grammi | `hosts/grammi/netbird.nix` | provider via `https://mesh.homelab.example` | The API Tofu runs against in the first place |
| NixOS → Tofu | Pocket ID API key of Tofu | Pocket ID admin UI, `just pocketid-api-key` | `terraform/secrets.yaml` (`pocketid_api_token`, `terraform/lib.sh` `pocketid_env`) for `terraform/pocket-id` and `terraform/netbird`; its expiry (no secret) in `terraform/pocket-id/api-key-expiry.json`, exported by grammi, alert PocketIdApiKeyExpiring 30 days ahead | Admin API key; renew: new key in the admin UI, delete the old one, `just pocketid-api-key`, commit both files, deploy grammi |
| NixOS → Tofu | Bootstrap tokens | `just netbird-setup-owner`, `netbird-proxy-token` (SSH to grammi, server API) | `terraform/netbird/secrets.yaml` and `hosts/grammi/netbird-proxy.yaml` | Owner PAT, proxy token |
| NixOS → Tofu | Garage admin token | `hosts/aldrin/secrets.yaml` (`garage_admin_token`), copied by `just garage-admin-token` (SSH to aldrin) | `terraform/secrets.yaml`, `terraform/lib.sh` (`garage_env`) for `terraform/garage` and `just healthlog-offhost` | Full admin API at `http://aldrin.peer.homelab.example:3903` (admin devices in the mesh only, `admin-peers.json`); after a rotation run the recipe again |

### Tofu state

Every module has exactly one state file in the main checkout (`terraform/<module>/<name>.tfstate`), also when a recipe runs from a worktree. It holds setup keys and tokens and is therefore encrypted with OpenTofu's state encryption (AES-GCM, key via PBKDF2) and **committed**. The passphrase is `tf_state_passphrase` in `terraform/secrets.yaml`, sops-encrypted for the workstation and the admin key, one for all modules. `terraform/lib.sh` builds `TF_ENCRYPTION` from it; the passphrase never sits in a file. Recipes whose tofu call changed the state commit exactly that file right afterwards (other staged changes stay untouched); pushing stays manual. A plaintext state is never committed – `tf_init` and the commit refuse it.

**Restoring** after a lost workstation: clone the repo, set up the sops key (see [Recipes](#just-recipes)), done – the recipes read the state from the checkout. Without the workstation key, the admin recovery key decrypts `terraform/secrets.yaml`. `just netbird-import` is only needed when git does not have the state either. Since 2026-10-24; before that the state was gitignored and lived on the workstation only (on 2026-10-22 only in the old MacBook's Time Machine backup).

### What is deliberately not wired

- **Only partly a shared host list.** The source is `nixosConfigurations`/`darwinConfigurations` in `flake.nix`. `just host-roles` writes the roles other tools need into `lib/host-roles.json` (deploy type, NetBird setup key group, GitHub deploy key read-only or with write access, exit node, mesh-only names, maintenance mode), and the `justfile` (`hosts`, `push_hosts`, `maintenance_hosts`), `terraform/netbird` (setup keys, exit nodes, mesh DNS zones) and `terraform/github` read them from there; `checks.host-roles` fails while the file is behind. The deSEC tokens (`terraform/desec-tokens`, `terraform/desec-remote`) follow from `acme-names.json`, `lib/public-addresses.json` and the uplinks in `inventory.json` (module `terraform/modules/lab-facts`). Still kept by hand: the per-host rules in `.sops.yaml` (`checks.sops-recipients` checks them) and the push targets in `hosts/ursalia/push-deploy.nix`, each with its own time slot (`checks.push-targets` fails while a push host is missing).
- **No terranix / no Tofu in the Nix build.** Tofu runs on the workstation only; the state is in the repo, encrypted ([Tofu state](#tofu-state)), and Nix never evaluates it.
- **No provisioning of the machines.** The VMs are created by hand at the provider, ursalia/cuckoosegg following `docs/install-*.md`.
- **Public DNS** lives in DNSControl (`dns/dnsconfig.js`), not in Tofu.

So the line is: whatever Nix can build deterministically from the repo, Nix does. Whatever is created once through an API and returns a secret, Tofu does – and hands it over encrypted as a file.

Next: [macOS hosts](#macos-hosts).

## macOS hosts

Two machines in this repo run macOS with nix-darwin instead of NixOS: **zorlock**, the Mac mini serving Ollama, and **gusto**, the MacBook that is the admin workstation. Both are `darwinConfigurations` in the same flake and use the same darwin-tested nixpkgs (`nixpkgs-darwin`). Apart from that they are opposites – one is a server nobody sits at, the other a laptop that is only ever used by a person – and several things are therefore solved differently on purpose. This page explains what the two share, where they differ, and why.

| | zorlock | gusto |
| --- | --- | --- |
| Role | LLM server (Ollama for paperless-gpt), the lab's aarch64-linux builder ([how-to](#build-for-aarch64-linux)) | Admin workstation: deploys, secrets, Tofu, docs |
| Configuration | `hosts/zorlock/` | `hosts/gusto/` (system) + `home.nix`, `ssh.nix` (home-manager) |
| Built and switched | on zorlock, from `/etc/nixos` (`just mac-switch zorlock`) | on gusto, from the working copy (`just mac-switch`) |
| Homebrew | off | on – the apps are casks |
| Software list | in `configuration.nix` | `hosts/gusto/apps.json` – `apps`, `apps-rm` |
| home-manager | no | yes, for admin's dotfiles |
| NetBird client | nix-darwin `services.netbird`, client from `nixpkgs-netbird` | Homebrew cask `netbird-ui` from NetBird's tap |
| NetBird login | setup key from sops, unattended | SSO (Pocket ID) in the app |
| SSH into it | yes, as admin, keys only | only the agent's forced-command key (`agent-gate`), nothing else |
| sops secrets | yes (deploy key, deSEC token, NetBird key, Wi-Fi) | only the lab cache's read key |
| Monitoring, logs | vmagent, Vector → grammi | none – not in the topology |
| Availability | always on (`criticality: service`) | intermittent (`kind: laptop`) |

Almost none of `modules/*.nix` applies to either Mac – those modules are written for NixOS (systemd, networkd, nginx); the exceptions are `hotfixes.nix` (both, through `profiles/darwin.nix`) and `dns01-names.nix` (zorlock). What does carry over is restated in each host's `configuration.nix` in nix-darwin's terms. What the two share is `modules/darwin/apps-lab.nix`: the Homebrew policy and the apps file from our own public flake [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) (input `darwin-apps`, pinned by tag).

### Homebrew: one policy for both Macs

Some macOS software exists only as a Homebrew cask, or should come signed by its vendor: 1Password, Vivaldi, Arq, Ghostty, the NetBird app. The Homebrew policy of [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) (`darwinApps.homebrew`, turned on in `modules/darwin/apps-lab.nix` for every `darwinConfiguration`) sets it (decided on 2026-10-21). It only takes effect where a host sets `homebrew.enable = true` – today that is gusto; on zorlock the module changes nothing, its system closure is identical with and without it.

**Homebrew and its taps are pinned in `flake.lock`.** Homebrew itself is not installed with the `curl | bash` script but by the `nix-homebrew` input. `homebrew-core`, `homebrew-cask` and every third-party tap are flake inputs (`flake = false`), with `mutableTaps = false`. There is no git checkout for `brew update` to move: which version of a cask a switch installs depends on `flake.lock` alone – the same logic as for nixpkgs. A host adds a tap with one line,

```nix
nix-homebrew.taps."netbirdio/homebrew-tap" = inputs.netbirdio-tap;
```

and `homebrew.taps` (the list nix-darwin writes into the Brewfile) is derived from that set automatically.

**Homebrew's own version comes from nix-homebrew's pin.** nix-homebrew pins Homebrew itself (7.0.11 as of 2026-11-25), and the lab uses that pin: moving it means updating the `nix-homebrew` input. For a short time this repo pinned Homebrew by its own tag, because the pin of nix-homebrew (7.0.4) lagged behind the casks: since [Homebrew/brew#24369](https://github.com/Homebrew/brew/pull/24369) (2026-10-27) homebrew-cask writes `zap :not_required`, which only Homebrew 7.0.11 and later understand ([Homebrew/brew#24315](https://github.com/Homebrew/brew/pull/24315)) – with 7.0.4 `brew bundle` stopped at `android-platform-tools`. That override is gone now that nix-homebrew pins 7.0.11 itself (admin/nixlab#8). If a cask ever needs a newer Homebrew again, the way back is an input on a release tag plus `nix-homebrew.inputs.brew-src.follows`.

**A switch does what the configuration says – and nothing else.**

- `onActivation.autoUpdate = false`: no `brew update` during a switch.
- `onActivation.upgrade = false`: no `brew upgrade` during a switch either; an installed cask stays at its version until it is upgraded on purpose.
- `onActivation.cleanup = "zap"`: whatever is installed but not declared is removed, casks including their application data (`brew uninstall --zap`). Deleting a cask from the configuration (`apps.json`) therefore really uninstalls the app with its settings. This applies to Mac App Store apps as well (Homebrew used to leave them alone). `just mac-diff` shows this before it happens, and `just mac-switch` stops before it: if the switch would remove anything, it lists it and asks `[y/N]`; without a terminal it aborts. `MAC_SWITCH_ALLOW_REMOVALS=1 just mac-switch` goes ahead without asking. Usually the fix is to declare what is missing in `apps.json` (decided on 2026-10-23, after a switch would have removed three App Store apps installed by hand).
- A downgrade stops `just mac-switch` the same way: if `nvd` lists a package going to an older version (`[D.]`, e.g. a switch from a branch without a newer pin such as a beta), it lists it and asks `[y/N]`; without a terminal it aborts. `MAC_SWITCH_ALLOW_DOWNGRADES=1 just mac-switch` goes ahead without asking (darwin-rebuild-guard 0.2.0, since 2026-12-05, after two switches from `main` had rolled HyprMac back from the beta to 0.29.0).
- The guard's own names `DARWIN_REBUILD_ALLOW_REMOVALS` and `DARWIN_REBUILD_ALLOW_DOWNGRADES`, which its hint prints, work through `just` as well. If both names are set, the `MAC_SWITCH_*` one wins.
- `global.autoUpdate = false` and `global.brewfile = true`: the same for `brew` typed by hand, and `HOMEBREW_BUNDLE_FILE` points at the generated Brewfile, so a plain `brew bundle check` compares against the configuration.

Apps with their own updater, and Mac App Store apps, keep updating themselves; the policy only concerns what Homebrew does.

**No `brew shellenv`.** Neither nix-darwin's nor nix-homebrew's shell integration is used – both would run `brew shellenv` in every new shell and put Homebrew *in front of* Nix in `PATH`. Instead `/opt/homebrew/bin` and `sbin` are added to the system `PATH` directly, after the Nix profiles and before macOS' own directories:

```text
~/.nix-profile/bin : /etc/profiles/per-user/$USER/bin : /run/current-system/sw/bin : /nix/var/nix/profiles/default/bin : /opt/homebrew/bin : /opt/homebrew/sbin : /usr/local/bin : /usr/bin : …
```

A tool from Nix always wins over the same tool from Homebrew, Homebrew wins over Apple's stubs, and opening a shell starts no `brew` at all.

#### The mac-* recipes

| Recipe | What it does |
| --- | --- |
| `just mac-diff [host]` | Builds the configuration and shows what a switch would change: the Nix closure (`nvd diff`), the casks and formulae that would be **removed** (`brew bundle cleanup --zap` without `--force`) and those that would be **installed**. Changes nothing. |
| `just mac-switch [host]` | Builds, stops if Homebrew would remove anything (see above), switches, and ends with a compact summary: Nix packages added/removed/updated (nvd) and Homebrew `- removed` / `+ new`. |
| `just mac-upgrade` | Updates only the Homebrew pins (`nix-homebrew` and every input from a `github:<owner>/homebrew-<name>` repository – `homebrew-core`, `homebrew-cask`, `netbirdio-tap`, `stablyai-orca-tap`, found in `flake.lock`), switches, runs `brew upgrade` and prints `old -> new` per upgraded item, plus the NetBird client version on gusto next to the mesh's pin. The result is a `flake.lock` change to commit. |

The host defaults to `gusto`, which is built from the working copy (uncommitted changes included – but nix only sees files git knows, so `git add` new files first). `zorlock` is reached over SSH: `git pull` in `/etc/nixos`, then the same script under sudo. `deploy-zorlock` and `check-zorlock` are now short forms of `mac-switch zorlock` and `mac-diff zorlock`. The work itself is done by `darwin-rebuild-guard` from [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) on the Mac (`nix run .#darwin-rebuild-guard`).

`mac-upgrade` exists only for gusto: it changes `flake.lock`, which is committed on the workstation; zorlock has no Homebrew.

#### Software as data: apps.json

What a Mac runs – casks, Homebrew formulae, Mac App Store apps and nixpkgs packages – is not written into its `configuration.nix` but listed in `hosts/<host>/apps.json` (decided 2026-10-22; gusto today, zorlock does not opt in). The apps module of [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps) (`darwinApps.file`) turns the file into `homebrew.casks`, `homebrew.brews`, `homebrew.masApps`, `environment.systemPackages`, the user's `home.packages` and `fonts.packages`. Each entry is keyed by its name in its source and carries a `note` (why it is there) and the day it was `added`; nixpkgs entries also a `scope` (`system`, `user`, `font`). Taps stay Nix, in the host's configuration – they are flake inputs; `apps` can add one (below).

The file is data on purpose: a tool can add and remove entries without parsing Nix, and the configuration checks it on every evaluation – unknown sources or fields, a nixpkgs attribute that does not exist, an entry from a tap the host does not pin – and lists every problem at once (`checks.darwin-apps`). Its `apps.schema.json` (referenced by URL from `apps.json`) gives the editor completion and hover help.

`apps` is that tool (package `darwin-apps` from [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps), its settings for this repository in `.darwin-apps.json`): one round of searching, adding and removing, then one switch and one commit. It searches nixpkgs, Homebrew and the Mac App Store online, groups the hits that are the same software and marks the recommended source – for a GUI app cask before App Store before nixpkgs (signed, in `/Applications`, updates itself), for a command line tool nixpkgs before a formula. The pick is then checked against the **pin**, because a switch installs what `flake.lock` says, not what the search showed: a nixpkgs package must evaluate in `nixpkgs-darwin` (available, not unfree), a cask or formula must be in the pinned tap. A missing cask or formula can bump `homebrew-cask` / `homebrew-core` in a commit of its own – harmless, `upgrade = false` leaves installed casks alone. `nixpkgs-darwin` is never bumped there: it is the whole system of both Macs. The pinned third-party taps are searched too, offline from their pin; a cask from a tap that is not pinned yet is found by its full name (`apps stablyai/orca/orca`), and picking it pins the tap – flake input, `nix-homebrew.taps` line, `nix flake lock`, a commit of its own – after showing who publishes it and asking. That question is the trust decision: every pinned tap is trusted (decided 2026-10-23, with Orca as the first such tap). Steps: [Software on the Macs](#software-on-the-macs).

### NetBird on the two Macs

Both Macs are peers in the NetBird mesh, but they get their client in two different ways. This is deliberate.

#### zorlock: nix-darwin module, client from the mesh pin

`hosts/zorlock/netbird.nix` turns on nix-darwin's `services.netbird`. That module runs only the daemon – `netbird service run` as a launchd daemon, as root, state in `/var/lib/netbird` – and leaves login and settings to the user. The rest is done by a second launchd job, `netbird-login`, the same pattern as on the Linux hosts:

- The **client binary** comes from the `nixpkgs-netbird` input, the pin the NetBird server on grammi and every NixOS client use. The whole mesh moves together with `nix flake update nixpkgs-netbird` – server first, then the clients.
- **Login** is unattended: `netbird-login` registers once with a single-use setup key from `hosts/zorlock/netbird.yaml` (sops, `just netbird-key zorlock`). After that the key is spent and the peer's identity lives in `/var/lib/netbird/config.json`.
- **Rosenpass** is turned off by the same job (off mesh-wide for good since 2026-10-24, see below), the client's local Prometheus endpoint (`127.0.0.1:9191`, scraped by vmagent) on – nix-darwin's module has no `config.d` like the NixOS one.
- After a reboot zorlock joins the mesh only once FileVault has been unlocked (over SSH from the home LAN), because the daemon lives on the data volume. Over Wi-Fi the unlock worked in the test of 2026-11-06 with "Limit IP Address Tracking" and "Private Wi-Fi Address" off, and not with both on. They were changed together; whether one of them alone is enough is not known.
- **macOS updates** are installed with `just upgrade-macos zorlock` (never unattended). `softwareupdate --restart` restarts with an authenticated restart: on the 27.2 → 27.2.1 update of 2026-11-25 zorlock came back into the mesh by itself, without the FileVault prompt, 234 s after going down. Should that ever fail, the unlock from the home LAN remains; so the recipe only starts when zorlock's current LAN address answers from here, and prints the command for it.
- **Apple Content Caching** (`hosts/zorlock/content-caching.nix`): zorlock keeps macOS, iOS, App Store and iCloud downloads (up to 40 GB together) and serves them to devices in its own subnet. It fills on demand; there is no preloading. Limit and content come from a configuration profile, `/etc/nixlab/content-caching.mobileconfig`, installed by hand on zorlock (again after a change of it). `AssetCacheLocatorUtil` on a Mac shows whether it finds the cache.
- **Weekly restart:** Saturdays at 04:30, once the boot is two days old, zorlock restarts itself with `fdesetup authrestart` and the password from `hosts/zorlock/authrestart.yaml` (`hosts/zorlock/reboot.nix`, log `/var/log/planned-reboot.log`). Without that file there is no job. If it ever stays at the FileVault screen, unlock it from the home LAN as above.

That is what a server needs: no GUI session (zorlock should stay logged out, Ollama counts free RAM), coming back by itself, the same client version as the rest of the mesh, and metrics.

#### gusto: the official app as Homebrew cask

gusto installs `netbirdio/homebrew-tap/netbird-ui`, the cask from NetBird's own tap, pinned as the flake input `netbirdio-tap` (decided on 2026-10-21). The cask is the signed menu-bar app; it depends on the formula `netbird` from the same tap (the CLI and daemon), and its installer registers the daemon as `/Library/LaunchDaemons/netbird.plist`. That is the same software the official `.pkg` installer puts on a Mac, only installed and removed through the configuration. The formula is also listed on its own (`homebrew.brews`), so `cleanup = "zap"` can never treat the daemon as an orphan and remove it from under the app.

- **Login** is interactive: in the app, with SSO through Pocket ID – the peer then belongs to the admin's user and its groups, the way a person's device should. There is no setup key and no NetBird sops file for gusto.
- **Rosenpass** is set once in the app's settings (Quantum-Resistance); the daemon keeps it in its own config. Since 2026-10-21 it is **off** on the workstation – a test against tunnels that stayed "Connected" without a WireGuard handshake after the Rosenpass key expired (upstream #3107, #3121); gusto starts the same way, off. The dead tunnels came back anyway, between two peers that both ran Rosenpass (ursalia↔zorlock, 2026-10-23: key expired without renewal, the two sides ended up with different pre-shared keys, no handshake any more – and Rosenpass itself runs through that tunnel). So since 2026-10-24 Rosenpass is **off mesh-wide**; the apps (iPhone, Apple TVs, Home Assistant) by hand. With NetBird 0.82.0 upstream deprecated Rosenpass, so it stays off for good (decision of 2026-11-03, #6).
- **Version**: whatever the pinned tap holds. It changes only with `just mac-upgrade`, which prints gusto's client version next to `nixpkgs-netbird`'s so the two do not drift far apart. The usual rule still applies: the server (grammi) is updated first, clients follow.
- **Updates from elsewhere**: the app's own update notice and NetBird's dashboard-driven auto-update must not move the version behind the configuration's back; this is checked on the first switch and switched off if the app offers it.
- No metrics endpoint and no log shipping – gusto is not monitored.

#### Why not the same on both?

| Question | Answer |
| --- | --- |
| Why does gusto not use the nix-darwin module like zorlock? | That module has no menu-bar app; everything would be CLI. On a laptop that changes networks all the time, the app is how one sees at a glance whether the mesh is up, switches profiles and signs in again. Login on gusto is SSO anyway, which needs a browser and a person – the unattended setup-key job that makes zorlock's variant worthwhile does not apply. |
| Why does zorlock not use the cask? | A server must come back on its own after a reboot, without anybody signing in, with the same client version as the mesh and with metrics. The cask's app needs a GUI session, and its version follows the tap, not the mesh pin. |
| Why not `netbird-ui` from nixpkgs on gusto? | nixpkgs packages the UI for Linux first; whether it builds and runs properly on macOS (signing, the menu-bar integration) is not verified, and it would not be the signed binary NetBird ships. |
| Mac App Store? | NetBird offers no Mac App Store version (only iOS). |
| What is the price? | gusto's client version is pinned separately from the mesh's (`netbirdio-tap` instead of `nixpkgs-netbird`). `just mac-upgrade` makes the gap visible; it is closed by hand. |

#### The peer in Tofu

`terraform/netbird/hackspace.tf` looks up the admin workstation by peer name (`data "netbird_peer"`) for the group `admin-workstations` – the group that may reach the Hackspace devices and the docs site. Changing the workstation (old MacBook → gusto) is done with both peers in the group for a short while: add a second data source `gusto`, `just netbird-apply`, deploy aldrin and ursalia (docs site allow-list), test, and only then remove the old peer.

### zorlock: backup and certificate

Since 2026-11-20 (admin/nixlab#516) zorlock backs up with restic to the bucket `zorlock-backups` in Garage on aldrin, like the servers: [`modules/darwin/restic-s3.nix`](https://github.com/tioan/nixos-restic-verified/blob/main/modules/darwin/restic-s3.nix), a launchd job at 03:45 that runs the servers' verification (`modules/restic-verified.sh`, see [When a backup counts as successful](#when-a-backup-counts-as-successful)). It holds what the configuration cannot recreate:

- Caddy's Let's Encrypt accounts (production and staging) under `/opt/caddy/data/acme/*/users` – `ollama.homelab.example` is pinned to them by CAA ([Certificates: deSEC tokens and CAA](#certificates-desec-tokens-and-caa)), so a lost account would stop the renewal,
- the post-quantum age key `/var/lib/sops-nix/key.txt`, which decrypts zorlock's sops files, and the SSH host key,
- version-check's nightly results (`/opt/version-check/runs`, with `known.json`).

Not the Ollama models (38 GB, pulled again), NetBird's state (a setup key registers the peer anew), Nix caches or Claude's session data. Secrets: `just host-backup-secrets zorlock` (bucket key and a new repository password into `hosts/zorlock/backup.yaml`, the password also onto the clipboard for 1Password); by hand as root: `restic-zorlock snapshots`, `restic-zorlock init` once. The CAA check (`modules/darwin/acme-caa.nix`) runs hourly from launchd, with the same clients and metrics as on the servers.

### gusto in detail

The reasons behind gusto's setup; the complete list of what is on it, every setting and the day-to-day tasks are on [gusto – the admin workstation](#gusto--the-admin-workstation).

#### Starting from scratch

gusto was set up deliberately bare (2026-10-21): no app list taken over from the old installation, only a small base. Everything else is added the moment it is needed – `apps` (into `hosts/gusto/apps.json`, switch, commit), and, if there is data, it comes back from the backup.

| Where | What |
| --- | --- |
| Casks | 1Password + `1password-cli`, Vivaldi, Arq, Claude, Ghostty, NetBird |
| System (`environment.systemPackages`) | git, gh, just, jq, neovim (`EDITOR`), curl, wget, rsync |
| admin (home-manager) | zsh, atuin, fzf, zoxide, direnv + nix-direnv, bat, eza, ripgrep, fd, tree, lazygit, btop, yazi, tmux, nvd, nix-output-monitor, uv, typst |
| Font | Maple Mono NF (Nerd Font) for Ghostty and the TUIs |
| Repo tools | sops, age, opentofu, dnscontrol, nvd – from the flake's devShell, see below |

`op` comes as a cask and not from nixpkgs because the CLI unlocks through the 1Password app with Touch ID, which only works with the vendor's signed binary.

#### XDG and home-manager

Project rule: configuration lives under `~/.config/<tool>` wherever the tool supports it – zsh (`ZDOTDIR=~/.config/zsh`), git (`~/.config/git/config`), Ghostty, tmux, direnv. A tool without XDG support keeps its real file in the classic place and gets a link `~/.config/<tool>` pointing at it, e.g. `~/.config/ssh → ~/.ssh`. Data goes to `~/.local/share`, state (zsh history) to `~/.local/state`. Since 2026-12-12 the stricter rule in [Conventions](#conventions-1) applies: XDG is mandatory, and this link is only the fallback for tools that cannot be redirected.

Documented exception, HyprMac (2026-12-17, [#1433](https://github.com/admin/nixlab/issues/1433)): HyprMac fixes its folder to `~/Library/Application Support/HyprMac` (`ConfigStore.configDir`, checked against main at 40df20a, v0.30.1); there is no environment variable, flag or defaults key, and `state.json` lives there too. Upstream issue [zacharytgray/HyprMac#134](https://github.com/zacharytgray/HyprMac/issues/134) asks for an opt-in split of configuration and state (`$XDG_STATE_HOME` or a defaults key); until it is answered the folder stays. Workaround: the whole folder may be a link, e.g. the real folder at `$XDG_CONFIG_HOME/hyprmac` with `~/Library/Application Support/HyprMac` pointing to it. Per-file links work for `config.json` and `monitor-config.json` only, not for `state.json` and `layout-snapshots.json`, because HyprMac replaces them with an atomic write that drops the link.

`PATH` gets exactly one personal directory, `~/.local/bin`: `GOBIN` points there, `CARGO_INSTALL_ROOT` is `~/.local`, and `uv tool install` uses it by default. `GOPATH` and `CARGO_HOME` live under `~/.local/share`. No `~/go/bin`, `~/.cargo/bin` or pnpm path any more.

git: name `admin`, default address `mail@personal.example`; for everything below `~/Projects/homelab/` an `includeIf gitdir:` switches to `admin@homelab.example`.

#### SSH: YubiKey first, 1Password as fallback

For the lab hosts and GitHub, gusto signs in with resident FIDO keys on a YubiKey (one key per target and YubiKey, touch only) while one is plugged in; otherwise, and for every other target, with the keys in 1Password (admin/nixlab#651). There are two YubiKeys, both 5C NFC with the same keys: the primary with serial 41184579 and a black case (files and handles with the suffix `-s`) and the backup with serial 40723684 and a red case (`-r`). The 1Password keys stay authorized on the hosts as the fallback. Their PINs and PUK are in 1Password, in one note per key. The 1Password private keys exist only in 1Password; its agent offers them. Two links make the agent reachable under a path without spaces: `~/.1password/agent.sock` (home-manager) and `SSH_AUTH_SOCK` – in every shell (home-manager) and for GUI apps through `launchd.user.envVariables`.

`~/.ssh/config` is generated by home-manager (`hosts/gusto/ssh.nix`):

- **Global lines first**, before any `Host` block (`extraOptionOverrides`): `IdentitiesOnly`, `Compression`, `SendEnv`. The first value ssh finds wins, so no later block – and no included file – can change them. Exactly that had broken the old config: an included file's `Host *` sent IdentityAgent to another user's agent. `IdentityAgent` itself sits in `Host *` at the very end, so the YubiKey blocks can switch it off.
- **YubiKey blocks first** (`ykBlocks`): one `Match originalhost … exec` block per target with a YubiKey key sets `IdentityAgent none` and names only the two key handles `~/.ssh/yubikey/id_ed25519_sk_rk_<name>-s` and `-r` (the one whose YubiKey is not plugged in fails without a touch). It applies only when one of them exists, the calling ssh is nixpkgs' (Apple's `/usr/bin/ssh` cannot use FIDO keys; GUI apps keep 1Password) and the YubiKey is plugged in (`~/.ssh/yubikey-usable`). A Match block rather than an `IdentityFile` order, because ssh always tries agent keys before key files. ControlMaster keeps it to one touch per host and hour. On another machine: `cd ~/.ssh/yubikey && ssh-keygen -K` with the FIDO2 PIN, then add the suffix (`-s` or `-r`) to the files.
- **One key per target**: `IdentityFile` names the *public* half (`hosts/gusto/ssh/*.pub`, linked to `~/.ssh/pub/`). That tells the agent which key to offer; the private half never touches the disk.
- **Lab hosts are generated** from `inventory.json` – every managed host except gusto: `<host>` / `<host>.peer.homelab.example` over the mesh as root (zorlock as admin); and for hosts with a public address (aldrin, grammi, zummi) `<host>.homelab.example` as admin – root is refused on public addresses (`modules/ssh.nix`), so this fallback works when the mesh is down. The public names use `HostKeyAlias <host>.peer.homelab.example`, so all of them are checked against the one host key from the inventory.
- **Host keys** come from the inventory (`/etc/ssh/ssh_known_hosts`, like on every host); GitHub's key is pinned in `configuration.nix`. `just known-hosts` is not needed on gusto.
- By hand: `zorlock-lan`/`zorlock-wlan` (FileVault unlock over Ethernet or Wi-Fi, addresses from the inventory), `gruffi`, `arkkvm`/`arkkvm01`, the Hackspace router as jump host (with its port forwards), vogon, amnesia, unifi, git.hackspace.example, edi, a block for old switches that only *adds* legacy algorithms (`+…`), and GitHub (with a 60 s ControlMaster).

#### devShell and direnv

The repo's own tools are not installed globally. `flake.nix` has `devShells.aarch64-darwin.default` with sops, age, opentofu, dnscontrol and nvd from the flake's pins; `.envrc` (`use flake`) makes direnv load it whenever a shell enters the checkout – once per checkout `direnv allow`. nix-direnv caches the shell and protects it from garbage collection. The docs tools are not in it: `just docs` and `just docs-serve` fetch their own through `nix shell`.

sops on gusto gets the workstation's post-quantum age key (`workstation-pq`, #857) through `SOPS_AGE_KEY_CMD` (`sops-age-key`, `hosts/gusto/sops-yubikey.nix`): with a YubiKey plugged in it decrypts its own copy (`~/.config/sops/age/workstation-pq.age` for the primary, `workstation-pq-40723684.age` for the backup; one touch), otherwise `op` reads the key from 1Password (`op://<vault>/<item>/password`), unlocked with Touch ID through the app – no `op signin`, no plain-text key file. Details: [gusto](#gusto--the-admin-workstation).

#### DNSControl

The public DNS records live in `dns/dnsconfig.js` in this repo (until 2026-12-05 in the separate local repo `DNSControl`, whose history is kept as a git bundle in `~/Projects/homelab/archive/DNSControl.bundle`). dnscontrol comes from the flake's devShell, so from the same pins as everything else.

The providers' credentials (deSEC, OVH, hosting.de) live sops-encrypted in `dns/creds.sops.json`, never in plaintext on disk. Its rule in `.sops.yaml` names the same recipients as the Tofu modules: the PQ workstation key `workstation-pq` (1Password and YubiKey) and the `admin-pq` recovery key.

dnscontrol is run through `just/dns.just`:

- `just dns-check` checks `dnsconfig.js` offline, without credentials.
- `just dns-preview` shows what a push would change; `just dns-push` shows the preview, asks, and pushes.
- Both add `--creds '!sops -d creds.sops.json --output-type json'`: sops decrypts (`SOPS_AGE_KEY_CMD`), dnscontrol reads the JSON from its output, nothing touches the disk. `--output-type` comes last on purpose: dnscontrol takes a `--creds` value ending in `.json` for a file name, even after the `!`.

Changing a token means `sops dns/creds.sops.json` and a commit. The `.gitignore` blocks a `dns/creds.json`, so plaintext never gets in. An executable `creds.json` instead of the `!` command does not work: dnscontrol does not check the executable bit for names ending in `.json`.

Next: [Hosts & roles](#hosts--roles).

## Hosts & roles

Four rented VMs (grammi, zummi, aldrin, sunni) carry the public services, ursalia, tummi and zorlock sit at home, cuckoosegg in the Hackspace, remote-collector at the remote site; gusto is the admin workstation (a MacBook). All servers are reachable in the NetBird mesh as `<host>.peer.homelab.example`; root SSH exists only there. Kind, site, uplink and disk unlock of every machine – including the routers, KVM and appliances – are in the [inventory](#inventory), all of it at a glance on the [lab map](#lab-map).

| Host | Platform | Role | Notes |
| --- | --- | --- | --- |
| grammi | NixOS, rented VM | NetBird server (`mesh.homelab.example`) + reverse proxy, Traefik, monitoring (VictoriaMetrics/-Logs, Grafana, logchef), Mealie, Grist, OpenTodo, OpenTodoFamily, PostgreSQL | Central sink for metrics and logs of all hosts; Secure Boot with lanzaboote: UEFI (Proxmox OVMF at realtox), own PK/KEK kept offline in sops (`hosts/grammi/secureboot-{pk,kek}.yaml`) and only the host's db key enrolled, no Microsoft keys; enabled (user) since 2026-12-15, Setup Mode off, checked over SSH (#418) |
| zummi | NixOS, rented VM | Pocket ID (`auth.homelab.example`) – login for all services and NetBird | pocket-id pinned separately; legacy BIOS with GRUB, no Secure Boot (#418) |
| aldrin | NixOS, rented VM | Garage S3 (`s3.aldrin.homelab.example`), `garage-ui`, backup target for restic, docs site (`doku`), Immich Public Proxy (`fotos` from outside), OpenCloud (`cloud`), Chhoto URL (`short.homelab.example`) | Own garage-ui package built from upstream (`pkgs/garage-ui.nix`, no fork since 0.13.0); Secure Boot with lanzaboote: UEFI (Proxmox OVMF at realtox), own PK/KEK kept offline in sops (`hosts/aldrin/secureboot-{pk,kek}.yaml`) and only the host's db key enrolled, no Microsoft keys; enabled (user) since 2026-12-15, Setup Mode off, checked over SSH (#418) |
| sunni | NixOS, rented VM (eth-fra) | Mail: Stalwart for homelab.example, personal.example and family.example (replaces mailbox.org, #853) | The backup MX is Postfix on aldrin; vTPM present but unused, no LUKS (decision 2026-12-05); see the [inventory](#inventory) for the contract |
| gw-remote | NixOS container in aldrin's configuration (`containers.gw-remote`, `hosts/gw-remote/`) | OpenVPN server for the remote site's ER7206 router, NetBird routing peer into its networks (#84) | Not a flake configuration of its own; down whenever aldrin is down |
| ursalia | NixOS, bare metal (ASRock NUC BOX-1260P) | Paperless-ngx 3 + paperless-gpt (`paperless`), HealthLog (`healthlog`), Immich (`fotos`), Karakeep (`karakeep`), Readeck (`readeck`), Atuin sync (`atuin`), OpenInvento (`openinvento`, test system `openinvento-dev`), Bambuddy (`bambuddy`), AdGuard Home (`dns`, `adguard`), ph-intercept (`intercept`), docs site (`doku`), Samba for the scanner, routing peer into the home LAN, build host for cuckoosegg and remote-collector, ESPHome build server for Home Assistant (home LAN only, port 6055), Claude Code bridge to the NanoKVM Go+ (on demand) | LUKS + btrfs via disko, TPM unlock, Secure Boot (lanzaboote), cable only (no WLAN since 2026-11-02; the AX211 stays for Bluetooth), its own CrowdSec engine only for the NetBird proxy listeners with public paths (#503) |
| tummi | NixOS, bare metal (ASRock NUC BOX-1260P) | Copying and sorting files: 8 TB on `/data`, SMB share "Daten" on the mesh, all of `/data` backed up to Garage on aldrin; the AI agent's tests (VM tests, containers, VMs – user `agent-test`, see [gusto](#agent-gate)) | Built like ursalia (disko, TPM unlock, Secure Boot), WLAN with a wired fallback, nothing exposed |
| cuckoosegg | NixOS, VM on the Hackspace Proxmox | NetBird routing peer into the Hackspace networks | Group `hackspace-devices` instead of `servers`, no repo/deploy key, deployed by push; legacy BIOS with GRUB (as of the audit of 2026-11-17), no Secure Boot (#418) |
| remote-collector | NixOS, bare metal (Acer Veriton N4680GT) at the remote site | Syslog and metrics of the remote site's Omada router and Synology, kept on the box: its own VictoriaMetrics, VictoriaLogs, Grafana (#622) | Built like tummi (disko, TPM unlock, Secure Boot with lanzaboote), plus SSH in the initrd as unlock fallback; NetBird group `remote-appliances`, reaches nothing in the mesh; no repo/deploy key, pushed from ursalia; nothing sent to grammi, its own disk alerting to ntfy.sh ([monitoring](#remote-collector-its-own-alerting), #804) |
| zorlock | macOS + nix-darwin, Mac mini M6 | Ollama on the Apple GPU (`ollama`), used by paperless-gpt | Of `modules/*.nix` only `hotfixes.nix` (through `profiles/darwin.nix`) and `dns01-names.nix`, plus `modules/darwin/*` (CAA check, restic, Homebrew policy, system sounds, Linux builder VM only on demand); FileVault unlock after reboot via LAN SSH |
| gusto | macOS + nix-darwin + home-manager, MacBook Pro | Admin workstation: deploys, secrets, Tofu, docs | Laptop, sshd only for the agent's forced-command key, not monitored; the only secrets are the credentials of the Claude app's MCP servers (`mcp.yaml`); apps as Homebrew casks, NetBird as the official app – see [gusto](#gusto--the-admin-workstation) and [macOS hosts](#macos-hosts) |

### All hosts of the inventory

Generated from `inventory.json`, so a host that is added there shows up here (the docs check fails when one is missing). The table above says what the hosts that this flake configures do; this one lists every device of the inventory, including routers, access points and appliances. The public site shows the example lab here, as it does on the [lab map](#lab-map).

| Host | Kind | What for | Criticality | Managed |
| --- | --- | --- | --- | --- |
| <span id="inv-host-club-vm"></span>`club-vm` | `vm` |  |  | yes |
| <span id="inv-host-kvm"></span>`kvm` | `kvm` |  | lab | no |
| <span id="inv-host-laptop"></span>`laptop` | `laptop` |  | lab | yes |
| <span id="inv-host-nas"></span>`nas` | `nas` |  |  | yes |
| <span id="inv-host-pve"></span>`pve` | `hypervisor` |  |  | no |
| <span id="inv-host-router"></span>`router` | `router` |  | core | no |
| <span id="inv-host-vps"></span>`vps` | `vm` |  | core | yes |

Next: [Contents of hosts/&lt;host&gt;/](#contents-of-hostshost).

## Contents of hosts/&lt;host&gt;/

What a host directory contains and who writes it. Not every host has every file.

| File | Content | Written by |
| --- | --- | --- |
| `configuration.nix` | host configuration: network, services, vhosts | by hand |
| `hardware-configuration.nix` | hardware, file systems | `nixos-generate-config`, then by hand |
| `disk-config.nix` | partitioning (disko, ursalia, tummi and remote-collector) | by hand |
| further `*.nix` | one service per file, e.g. `backup.nix`, `samba.nix`, `netbird.nix`, `traefik.nix` | by hand |
| `secrets.yaml` | app secrets, encrypted for host + admin | `just secrets <host>` |
| `netbird.yaml` | NetBird setup key | `just netbird-key <host>` (Tofu) |
| `desec.yaml` | deSEC token for DNS-01 | `just desec-key <host>` (Tofu) |
| `maintenance.yaml` | bypass token of the [maintenance mode](#seeing-the-service-anyway), the same on aldrin, zummi, grammi, ursalia | `just maintenance-token` |
| `github.yaml` | private half of the deploy key | `just github-key <host>` |
| `github-deploy.pub` | public half, read by `terraform/github` | `just github-key <host>` |
| further `*.yaml` | sops files of single services, e.g. `netbird-server.yaml`, `netbird-proxy.yaml` (grammi), `push-cuckoosegg.yaml` (ursalia) | their recipes, e.g. `just netbird-server-secrets`, `just netbird-proxy-token` |
| `push-key.pub` | public key for the push deploy (cuckoosegg only) | `just cuckoosegg-push-key` |
| `dashboards/*.json` | Grafana dashboards (grammi only) | by hand, `topology.json` via `just topology` |
| `proxy-services.json` | services behind the reverse proxy (grammi only) | by hand, read by Tofu and `topology.nix` |

Next: [Inventory](#inventory).

## Inventory

`inventory.json` lists every machine of the lab, whether this flake configures it or not: what kind of device it is (vendor, model, serial), where it stands, how that place reaches the internet, what it runs on or is built into, where its power comes from, how its disk gets unlocked after a reboot, its networks, interfaces and addresses, and its SSH host keys. On top of the machines: the services they run and the ones bought from outside, what each service needs, where its data is backed up to, and the providers and contracts behind hosts, lines and services. These are the facts a NixOS config does not hold. Today the host keys are used: every host's known_hosts comes from here, and `nix flake check` ties them to the age keys in `.sops.yaml`. Later the rest is meant for grouping in the topology and for alert dependencies (an uplink is down, so don't page for every host behind it).

What it holds today is drawn on the [lab map](#lab-map): every host and every service by site, with clickable dependencies.

| File | Role |
| --- | --- |
| `inventory.json` | The data. JSON, so Nix (`builtins.fromJSON`) and OpenTofu (`jsondecode`) can both read it without help. |
| [`lib/inventory.nix`](https://github.com/tioan/nixos-homelab-inventory/blob/v0.1.0/lib/inventory.nix) of [nixos-homelab-inventory](https://github.com/tioan/nixos-homelab-inventory) | Format (`spec`), validation, derived view, JSON Schema generator (`mkInventory`, the flake input `homelab-inventory`). |
| `lib/inventory-lab.nix` | The lab's part: mesh domain, the OpenWrt hosts, the fields `dnsGroup` and `web`, the gruffi uplink rule and the web rules. With it, `flake.nix` exposes `lib.inventory`. |
| `inventory.schema.json` | JSON Schema for the editor (completion, hover help, inline errors). Generated, never edited. |
| [`tests/inventory.nix`](https://github.com/tioan/nixos-homelab-inventory/blob/v0.1.0/tests/inventory.nix) of the input, `tests/inventory-lab.nix` | Tests for the validator: a complete example inventory and one case per rule; the lab's fields and rules on the same base. |
| [`lib/software.nix`](https://github.com/tioan/nixos-homelab-inventory/blob/v0.1.0/lib/software.nix) of the input | What the services run, read from the host configurations (`lib.software`, `just services`). |
| `flake.nix` | `lib.inventory`, the checks, and `programs.ssh.knownHosts` for every host (NixOS and nix-darwin). |

Rule of thumb for what goes in: **only what cannot be derived from a config.** OS, architecture, CPU/RAM, mesh address and exporters stay out; `topology.nix` reads those from `nixosConfigurations`. A service's version, license and language are read from its package, not written down. What a service *needs* and where its data *should* go is intent, not config – that is in here (`dependsOn`, `backup`). Every relation is stored in **one direction only**; the reverse is derived, so the two cannot disagree.

### Structure

Nine sections, each an object of entries keyed by id. Ids are lower-case letters, digits and dashes (usable unchanged as Graphviz node or label values).

```
owners    ◄──────── hosts.owner
providers ◄──────── uplinks.provider, sites.provider, services.provider, contracts.provider
contracts ◄──────── hosts.contracts[], uplinks.contracts[], services.contracts[]
uplinks   ◄──────── sites.uplinks[]
sites     ◄──────── hosts.site, networks.site
networks  ◄──────── hosts.interfaces.<name>.network
overlays
hosts     ◄──────── hosts.runsOn / inside / power / manages[] / unlock.tang[], networks.dhcpServer, services.hosts[]
services  ◄──────── services.dependsOn[] / uses[] / endpoints[].via / backup[].to
```

A `"$schema": "./inventory.schema.json"` key at the top is allowed and ignored; it tells the editor where the schema is.

#### owners

Who administers a device: it decides whom to call and what may be changed.

All fields with type, default and meaning: [Inventory schema → owners](#owners-1).

#### uplinks

An internet line. Several sites may share one (rarely), one site may have several (primary and backup).

All fields with type, default and meaning: [Inventory schema → uplinks](#uplinks-1).

All fields are optional, so a line can be entered before its details are known.

#### sites

A place where devices stand.

All fields with type, default and meaning: [Inventory schema → sites](#sites-1).

#### hosts

Every device with an address that matters: servers, VMs, routers, APs, KVMs, PDUs, appliances.

All fields with type, default and meaning: [Inventory schema → hosts](#hosts-2).

##### Kinds

| Kind | For |
| --- | --- |
| `server` | Physical machine running services |
| `hypervisor` | Physical machine running VMs/containers for others |
| `vm`, `container` | Virtual; the only kinds that may have `runsOn` |
| `router`, `switch`, `ap` | Network (`ap` = WLAN access point) |
| `pdu`, `ups` | Power |
| `kvm` | IP-KVM, external or as a card inside its host; the only kind that may have `manages` |
| `nas`, `workstation`, `laptop` | As named |
| `phone`, `tablet`, `watch` | Mobile devices: iPhone, iPad, Apple Watch; usually with `availability: intermittent` |
| `appliance` | Anything else with an address: Apple TV, printer, … |

**Web interface.** `web` records how an unmanaged device's own web interface stands against the web baseline the NixOS hosts follow (`modules/web-baseline.nix`): `redirect` – port 80 only redirects to https, probed from ursalia like the lab's own port 80 (`modules/public-probes-targets.nix`, unless `availability: intermittent`); `plain` – pages over plain HTTP, an accepted gap whose reason goes into `gap`; `none` – no web interface. Without a `web` entry a device counts as `none`. `gap` also holds what a redirecting device still lacks, such as headers or a trusted certificate.

Whether a host is virtual follows from `kind` (`vm`, `container`) – not from `runsOn`. A rented VM is a `vm` without `runsOn`: the provider's hypervisor is not in the inventory.

##### Operating system

`osFamily` says what a host runs, without the version: a family stays true after the next upgrade, a version in the inventory goes stale unnoticed. The field narrows down which hosts a vulnerability or an update can affect; what exactly is installed (OpenSSH or Dropbear, which libc) it does not say.

| Value | For |
| --- | --- |
| `nixos`, `macos` | For flake configurations read from `nixosConfigurations` or `darwinConfigurations`, not to be entered there; by hand only outside the flake (a NixOS container, a Mac managed by someone else) |
| `ios`, `ipados`, `watchos`, `tvos`, `android` | Mobile devices and Apple TV |
| `openwrt` | OpenWrt |
| `glinet` | GL.iNet's firmware: based on OpenWrt, but it comes from the vendor. To find "everything based on OpenWrt", query both values |
| `haos`, `proxmox` | Home Assistant OS, Proxmox VE |
| `esphome`, `wled`, `awtrix`, `openepaperlink` | Open firmware on small devices |
| `vendor` | The manufacturer's firmware, nothing more to say; which one follows from `vendor` and `model` |

Outside the flake the field stays out until it is known: the host is then listed in `pending`. Two places check values kept by hand, so that a reflashed device shows up:

- **In the repository** (`just inventory-test`, no network): every host with an `openwrt/<id>/uci.nix` must be `openwrt`.
- **On the device** (`just inventory-collect`): for devices with `openwrt`, `glinet`, `haos`, `proxmox`, `nixos` or no value yet it logs in over SSH – through the entry in `~/.ssh/config`, else as root at the fixed address – and reads `/etc/os-release`; `/etc/glversion` means `glinet`, `/etc/pve` means `proxmox`. A missing value is filled in, a differing one printed (taken with `--force`). Without a login or with an unknown `ID` the value stays unchecked; for `openwrt/<id>/` only the repository check holds then. Home Assistant's SSH access lands in a container, so `haos` can mostly not be confirmed this way.

#### networks

A layer-2 network with its IPv4 prefix: the home LAN, a VLAN in the hackspace.

All fields with type, default and meaning: [Inventory schema → networks](#networks-1).

A network without any interface is allowed – it can be entered before its devices are.

#### overlays

A network that is not at any site: the NetBird mesh every peer joins wherever it is. Kept apart from `networks`, which are layer-2 networks at a site (and which Tofu filters by site). The hosts read the mesh's ranges as `lab.mesh` (`modules/lab.nix`, set in `flake.nix`) instead of repeating them in their allow lists.

All fields with type, default and meaning: [Inventory schema → overlays](#overlays-1).

#### providers

A company or club the lab depends on: an ISP, a hoster, a service bought from outside, the hackspace.

All fields with type, default and meaning: [Inventory schema → providers](#providers-1).

#### contracts

What is paid to a provider. One provider may have several – two VMs and an extra IPv4 at one hoster are three contracts. Hosts, lines and services name their contracts (`contracts: [...]`); what a contract covers is derived.

All fields with type, default and meaning: [Inventory schema → contracts](#contracts-1). The cost is in whole cents per month, per year – with the month it is charged in – or once, in its own currency; totals are kept per currency and never converted.

Customer and contract numbers do **not** go into `inventory.json`: they are in `inventory.secrets.yaml` (sops, workstation and admin key), keyed by contract id. Nothing reads that file automatically.

```yaml
realtox-grammi:
  customer: "…"
  contract: "…"
```

#### services

What the hosts run, and what is bought from outside. Per-host plumbing (sshd, exporters, vmagent, Vector, CrowdSec, the mesh client) is not a service here – it is the same on every host and lives in the modules.

All fields with type, default and meaning: [Inventory schema → services](#services-3).

**Dependencies.** `dependsOn` and every `via` are the hard ones: together they must be free of cycles, and a service may not hard-depend on a less critical one (a `core` service on a `lab` one) – raise the other or move it to `uses`. `uses` is not part of the chain: when Pocket ID is gone, NetBird keeps its tunnels and only refuses new logins.

**Backups.** A copy counts as *off-host* when its target runs on none of the service's own hosts, or is a service from outside. A `stateful` service on hosts without an off-host copy is not an error but is listed in `gaps` – local snapshots on the same disk are no backup.

### Interfaces

`hosts.<id>.interfaces` maps interface names to their data. The name is what the OS calls it (`eno1`, `wlp2s0f0`, `en0`); for an appliance any label (`lan`, `wan`). A VLAN interface on a trunk (`eno1.20`) is an entry of its own; its VLAN id comes from its network.

```json
"interfaces": {
  "eno1":    { "mac": "52:54:00:12:34:56", "medium": "ethernet", "speed": 10000,
               "connector": "sfp-plus", "module": { "kind": "mm", "standard": "10gbase-sr" }, "linkLocal": "eui64",
               "network": "lan", "ipv4": { "mode": "reserved", "address": "192.0.2.10" } },
  "eno1.20": { "network": "iot", "linkLocal": "fe80::1234", "ipv4": { "mode": "dhcp" } }
}
```

All fields with type, default and meaning: [Inventory schema → hosts](#hosts-2).

**Link-local.** Only with EUI-64 does the address follow from the MAC (`fe80::` + MAC with the U/L bit flipped and `ff:fe` in the middle); the derived `ipv6LinkLocal` is computed then. Many systems use `stable-privacy` instead (RFC 7217: stable, but not computable), macOS and tvOS do not derive it from the MAC either. When the address is stable and known, enter it directly (`"fe80::…"`); `just inventory-collect` does exactly that when it does not match EUI-64. `eui64` needs a `mac`; with a *locally administered* Wi-Fi MAC (private Wi-Fi address) it is an error, because that MAC – and with it the address – is usually random. A locally administered Ethernet MAC is fine (QEMU's `52:54:00:…` is one).

**Link.** What an interface can do at most, not what it negotiates – that comes from the metrics (`node_network_speed_bytes`), see [Monitoring → Alerting](#alerting). Ethernet: `speed` in Mbit/s (`1000`, `2500`, `10000` …, only the usual steps), `connector` (`rj45`, `sfp`, `sfp-plus`, `sfp28`, `qsfp-plus`, `qsfp28`), and for a cage `module`: `kind` (`dac`/`aoc` a fixed cable, `sm`/`mm` a transceiver for singlemode/multimode fibre, `copper` an RJ45 transceiver) and optionally the `standard` printed on it (`10gbase-sr`, `1000base-lx` …). `speed` is what works with what is plugged in: at most what the connector and the standard carry. The standard fixes the kind (SR/SX/LRM multimode, LR/ER/BX singlemode, `-t` copper; 1000BASE-LX both, with a mode-conditioning cord over multimode); a DAC/AOC has none. Wi-Fi: `wifiStandard` (`wifi4` … `wifi7`, `wifi6e` on its own). All optional – filled in for our own servers and routers, not for VMs and appliances.

**IPv4 – `ipv4.mode`:**

| Mode | Meaning | Rules |
| --- | --- | --- |
| `reserved` | Fixed DHCP lease by MAC (reservation on `dhcpServer`) | `address` and `mac` required; the network needs a `dhcpServer`. MAC not looked up yet: the placeholder `aa:bb:cc:dd:ee:ff` - never passed on (`mac` null in the derived view, not in `reservations`), listed under `pending` |
| `static` | Configured on the device itself | `address` required; outside `dhcpPool` |
| `dhcp` | Dynamic | no `address` |

Every `address` lies inside the network's `ipv4` prefix, is neither network nor broadcast address (except /31, /32) and occurs once per network. A network without `ipv4` cannot take addresses.

**IPv6** is in here only as link-local and as a fixed prefix per network: DHCPv6 reservations hang on the DUID, not the MAC, and an ISP prefix (SLAAC) changes.

### SSH host keys

`sshHostKeys` holds a device's public host keys – for managed and unmanaged devices alike – as `"<type> <base64>"` without the comment: `ssh-ed25519`, `ecdsa-sha2-nistp256/384/521` or `ssh-rsa`. One ed25519 key is enough; others only when the device has no ed25519 (Dropbear, KVMs). Checked: the format, that the key data matches its type (the base64 starts with the encoded type name), and that no key occurs twice – a cloned VM that kept its host key would show up that way.

Where they go:

| Consumer | How |
| --- | --- |
| Every NixOS host and zorlock | `programs.ssh.knownHosts` from `lib.inventory.knownHosts` (`profiles/known-hosts.nix`, in the common and darwin profiles). Deploys and ursalia's unattended push to cuckoosegg need no trust-on-first-use |
| gusto (workstation) | `programs.ssh.knownHosts` like every host – `/etc/ssh/ssh_known_hosts` after the next `just mac-switch` |
| A workstation outside this repo | `just known-hosts` writes `~/.ssh/known_hosts.nixlab`; ssh reads it with `UserKnownHostsFile ~/.ssh/known_hosts ~/.ssh/known_hosts.nixlab` under `Host *` in `~/.ssh/config` |
| `.sops.yaml` | `checks.inventory-sops`: for every managed, installed host (one with `sshHostKeys`) the post-quantum age recipient `&<host>-pq` must be in `.sops.yaml`; `.sops.yaml` and every sops file in the repo may have only `age1pq1` recipients. The SSH host key is no longer compared with an age key (since #950 sops does not depend on it). Hosts without a key yet are skipped. `checks.sops-recipients` goes on from there: each host's PQ key must be in the rule and the metadata of every sops file its configuration reads |

Names per key: the host's id, for managed hosts `<host>.peer.homelab.example` (the mesh name), and every fixed IPv4 address of its interfaces (`static`/`reserved`). One entry per key, named `<host>` or `<host>-<n>` with several keys.

### Collecting from the devices

`just inventory-collect` fetches what is tedious to type:

- **Managed hosts**, over the mesh (root, zorlock as `admin`):
    - host keys via `ssh-keyscan` (only the ed25519 one when there is one);
    - per interface name, MAC, `ethernet`/`wifi` and link-local – `eui64` when the address matches the MAC, otherwise the address itself. On Linux every interface with a device behind it (hardware or virtio; no `lo`, mesh, tunnels, bridges, veths), on macOS the hardware ports without Thunderbolt;
    - for hardware that is not virtual: `vendor`, `model`, `productId`, `serial`. On Linux from `/sys/class/dmi/id` (Lenovo: model from `product_version`, machine type from `product_name`; everybody else: model from `product_name`), on macOS from `system_profiler` (model as "Mac mini (M4, 16 GB)", the model identifier as `productId`). Placeholders like "To be filled by O.E.M." are dropped.
- **Unmanaged devices**: host keys, at their first fixed IPv4 address – enter `network`/`ipv4` first; for devices with a Linux shell also `osFamily` (see [hosts](#hosts-1) above).

| Call | Effect |
| --- | --- |
| `just inventory-collect` | All devices; **adds** only what is missing, a differing value is printed and kept |
| `just inventory-collect ursalia beryl` | Only these devices |
| `just inventory-collect --force ursalia` | Takes the device's value where it differs, and prints each value it overwrote |

A changed host key should be a decision, hence `--force` – best with the host named. Even `--force` never touches what the device does not report: `network`, `ipv4`, notes, and interfaces it no longer has (remove those by hand).

### Relations

| Field | Meaning | May point at | Derived reverse |
| --- | --- | --- | --- |
| `runsOn` | Virtualisation | `vm` → `hypervisor`; `container` → `hypervisor`, `server`, `nas`, `vm` | `guests` |
| `inside` | Physical installation (PCIe card, module) | any host | `contains` |
| `power` | Power supply | any host | `powers` |
| `manages` | Out-of-band access (on the KVM) | any host but itself | `managedBy` |
| `unlock.tang` | Tang server for NBDE | any host but itself | `tangClients` |
| `interfaces.*.network` | Network membership | a network at the host's site | `networks.<id>.interfaces` |
| `networks.dhcpServer` | DHCP for a network | a host with an interface in it | – |

`runsOn`, `inside` and `power` together form the dependency graph: what a host cannot work without. It must be free of cycles; the derived `upstream` of a host is its transitive closure. `runsOn` and `inside` exclude each other.

`inside` says nothing about power: whether a PCIe KVM card lives off its host's slot (standby power) or off PoE/USB is what `power` says. A card that only draws from the slot gets `"power"` set to its host. Then "host and KVM both gone" points at power or network, "host gone, KVM still there" at the OS – and the KVM is the way in.

### Disk unlock

```json
"unlock": { "methods": ["tpm", "nbde"], "threshold": 1, "tang": ["nas"], "fallback": "remote-ssh" }
```

All fields with type, default and meaning: [Inventory schema → hosts](#hosts-2).

| Case | `unlock` |
| --- | --- |
| Unencrypted | leave out |
| TPM, passphrase at the console as fallback | `{"methods": ["tpm"], "fallback": "console"}` |
| Only a human, over SSH (e.g. FileVault) | `{"methods": [], "fallback": "remote-ssh"}` |
| TPM **or** Tang | `{"methods": ["tpm", "nbde"], "tang": ["a"]}` |
| TPM **and** Tang (disk only unlocks in its own network) | `{"methods": ["tpm", "nbde"], "threshold": 2, "tang": ["a"]}` |
| Only Tang, two servers | `{"methods": ["nbde"], "tang": ["a", "b"], "fallback": "console"}` |

NBDE is a dependency of its own: a host that **needs** Tang (`nbde` without `tpm`, or `threshold` 2) only comes back once one of its Tang servers is up unattended itself. The validator follows these chains. Is there a host that would never come up without a human – two hosts that are each other's only Tang server, or a Tang server that itself waits at a passphrase prompt – that is an error. The derived `unattendedBoot` says per host whether it comes back after a reboot or power cut on its own.

Not checked: whether a Tang server actually runs Tang. That lives in its config, not here.

### Validation

`nix flake check` (or just the inventory part: `just inventory-test`) validates in three stages. Each stage only runs when the one before found nothing, so a typo does not turn into twenty follow-up errors. Every error names the path:

**1. Structure** – top level first, on its own, then every entry:

- only `$schema` and the nine sections at the top, all of them present
- valid ids and interface names, no unknown fields (catches typos), required fields present
- types, enums, minimums/maximums, formats (MAC, IPv4 address and prefix, IPv6 prefix, ULA /48, link-local, SSH key), no duplicates in lists
- references point at an existing entry of the right section

```
hosts.vps.critcality: unknown field (known: availability, contracts, criticality, inside, interfaces, kind, managed, manages, model, note, osFamily, owner, power, productId, runsOn, serial, site, sshHostKeys, unlock, vendor, web)
hosts.nas.interfaces.eno1.mac: "52-54-00-12-34-56" is not a lower-case MAC address like aa:bb:cc:dd:ee:ff
hosts.app.runsOn: "pve2" is not in hosts
uplinks.fiber-home.asn: expected a whole number, got "AS64496"
```

**2. Rules between entries:**

- `runsOn` only for `vm`/`container` and only on an allowed kind; not together with `inside`
- `manages` only for `kvm`; nothing points at itself
- `runsOn`/`inside`/`power` without cycles
- `site` present or inheritable; an explicit `site` matches the inherited one
- every site has an uplink; no uplink, site or owner without use; IPv6 details of an uplink only with `ipv6`
- `unlock`: at least a method or a fallback; `threshold` ≤ number of methods; `tang` exactly when `nbde`
- `web` only on unmanaged devices; `web.gap` required with `http: plain`
- `managed` agrees with `flake.nix`: every `nixosConfigurations`/`darwinConfigurations` entry is in here as managed, and every managed entry has a configuration
- `osFamily` is not set by hand on a flake configuration; a host with `openwrt/<id>/uci.nix` is `openwrt`
- hardware: `vendor`/`productId`/`serial` not on `vm`/`container`; no serial twice
- SSH keys: key data matches the type, no key on two devices
- interfaces: network at the host's site; `ipv4` needs a network, `address` according to the mode, inside the prefix, not network/broadcast, static outside the pool, unique per network; `reserved` needs `mac` and a `dhcpServer`; MAC unique and not multicast; a locally administered MAC only with `macLocal` (a provider's VM, a device with a fixed local MAC), `macLocal` only on such a MAC, private Wi-Fi addresses do not belong in the inventory; `eui64` needs a MAC and no private Wi-Fi MAC; `speed`/`connector`/`module` only on ethernet, `wifiStandard` only on wifi; `speed` within connector and standard; `module` only in a cage, `kind` matching the standard, no standard on a DAC/AOC
- networks: prefix without host bits; pool inside the prefix, start ≤ end, only with `ipv4` and `dhcpServer`; `dhcpServer` at the site and with an interface in the network; VLAN id unique per site; `ipv6SubnetId` unique per site and inside the primary uplink's delegated prefix
- services: exactly one of `hosts`/`provider`; `package` only on managed hosts and not with `version`; no `core`/`service` service on an `intermittent` host; no reference to itself, nothing in both `dependsOn` and `uses`, no hard dependency on a less critical service; `dependsOn`/`via` without cycles; `via` with `proxy`, not with `loopback`; every `fqdn` once per port; `backup` only for `stateful`, `to` required with `restic`/`arq`, optional with `ha-backup`, not with the others, and at a `stateful` target; `contracts` only with `provider`
- contracts: `dueMonth` exactly with `year`; `renews` not before `since`; a contract named by a host, line or service is with that one's provider (a host: the provider of its site); no provider nothing refers to

```
hosts.app.runsOn: a vm cannot run on nas (kind nas; allowed: hypervisor)
hosts: runsOn/inside/power form a cycle through pve, ups1
hosts.laptop.managed: true, but flake.nix has no configuration of that name
hosts.router.interfaces.lan.ipv4.address: 192.0.2.150 is static but inside the DHCP pool of network lan
networks.lan.vlan: 20 is also used by networks.iot at site home
hosts.router.sshHostKeys[0]: same key as hosts.nas.sshHostKeys[0] - a cloned machine that kept its host key?
services.auth.dependsOn: docs is lab, less critical than this core service - raise it or move it to uses
services.proxy: a core service cannot run on laptop (availability intermittent) - make it lab or move it
services: dependsOn/via form a cycle through notes, proxy
hosts.vps.contracts: isp-fiber is with isp, the site dc with hoster
contracts.vps-plan.cost.dueMonth: required with period year - the month it is charged in
```

**3. Unlock chains** – see [Disk unlock](#disk-unlock):

```
hosts.nas.unlock: never unlocks unattended - none of its Tang servers (vps) comes up without a human
```

**Separately**, as its own check because it reads `.sops.yaml` and every sops file of the repo: `checks.inventory-sops` (see [SSH host keys](#ssh-host-keys)).

```
hosts.cuckoosegg: host key gives age1z9rt…, .sops.yaml has age1z8uz… - host key changed without sops updatekeys, or a wrong key in inventory.json
```

The schema in `inventory.schema.json` only covers stage 1 (without references) and is there for the editor; the validation (`mkInventory`) is what counts.

### Derived view

`lib.inventory.inventory` (on the console: `just inventory`) is the validated inventory with everything derived. Every section gets its `id`; additionally:

| Section | Derived |
| --- | --- |
| `owners.<id>` | `hosts` – the hosts it administers |
| `uplinks.<id>` | `sites` – the sites on this line |
| `sites.<id>` | `hosts` – everything there, inherited sites included |
| `hosts.<id>` | `site` (effective, inherited along `runsOn`/`inside`), `osFamily` (from the flake for its configurations), `virtual`, `uplinks` (of its site, primary first), `guests`, `contains`, `powers`, `managedBy`, `tangClients`, `upstream` (transitive, nearest first), `unattendedBoot`, `services` (running on it) |
| `hosts.<id>.interfaces.<name>` | `name`, `vlan` (from its network), `ipv6LinkLocal` (computed for `eui64`, as given for a fixed address, otherwise `null`); in a network with `ipv6SubnetId` at a site with `ipv6Ula`: `ipv6Assign`, `ipv6Iid`, `ipv6UlaAddress` – the interface id the host keeps in the ULA and the delegated prefix alike: `eui64` (from the MAC) with `linkLocal = "eui64"`, `dhcpv6` (`::<last IPv4 octet>`) for a reserved lease with any other `linkLocal`, otherwise `null` (nixlab#221) |
| `pending` | every placeholder MAC still to replace, every contract without `cost`, every host outside the flake without `osFamily`; `just inventory-test` prints the list |
| `gaps` | allowed, but worth a look: `stateful` services without an off-host backup, contracts nothing refers to; printed by `just inventory-test` |
| `services.<id>` | `external` (has a `provider`), `sites` (of its hosts), `requires` (`dependsOn` + `via`), `upstream` (transitive over `requires`, nearest first), `upstreamHosts` (its hosts, those of its upstream, and what all of them run on / sit in / draw power from – the input for alert dependencies), `neededBy`, `usedBy`, `backup[].offsite`, `offsiteBackup` |
| `providers.<id>` | `services`, `contracts`, `sites`, `uplinks`, `affects` (what stops with it: services on hosts at a site it runs or behind lines that are all its, and everything that hard-depends on those or on its own services), `degrades` (what keeps working, but degraded: services that are neither its own nor in `affects` and whose `uses` name one of its services or a service in `affects`), `monthly` (per currency) |
| `contracts.<id>` | `monthly` (a yearly amount divided by 12, rounded down to the cent; `null` for `once` or without cost), `covers` (`hosts`, `uplinks`, `services` naming it) |
| `costs` | `monthly` – the lab per month, per currency; `byMonth` – twelve entries, what is charged in each calendar month (monthly amounts every month, yearly ones in their `dueMonth`). One-off payments are left out |
| `networks.<id>` | `interfaces` – every interface in it (`host`, `interface`, `mac`, `address`, `mode`); `reservations` – what `dhcpServer` has to hand out by MAC (`host`, `interface`, `mac`, `address`), sorted by address; `ipv6SubnetHex` – `ipv6SubnetId` in hex (OpenWrt `ip6hint`); `ipv6Ula` – the network's `/64` in the site's `ipv6Ula` |

Besides `inventory`: `lib.inventory.knownHosts` (the `programs.ssh.knownHosts` value) and `lib.inventory.knownHostsFile` (the same as known_hosts text).

Optional fields are always present in the derived view: defaults filled in (`criticality`, `availability`, `unlock.threshold`), otherwise `null` or `[]`. A consumer never has to write `or`.

If the inventory is invalid, `inventory` throws with **all** errors at once; `lib.inventory.errors` is the list itself (empty when valid).

### Software view

`lib.software.services` (on the console: `just services`, everything with `just services --json`) follows every service's `package` path into the configurations of its hosts and reports what is there – nothing is written down, nothing is built:

| Field | Meaning |
| --- | --- |
| `name`, `version` | Of the package (the first host's; `perHost` has each host's) |
| `license` | SPDX ids from `meta.license` |
| `language` | Guessed from how it was built: `goModules` → Go, `cargoDeps` → Rust, the JS builders' caches → JavaScript, a `dist` output → Python, a C compiler in its stdenv → C/C++ (`languageGuessed` true), otherwise `null` (a static site) |
| `dependencies` | Direct dependencies as the package declares them (`name`, `version`): Python packages of a Python application, libraries of a C/C++ program. Go and Rust modules are fetched in one piece and do not show up – the SBOM per host has the full closure |
| `perHost` | The same per host, without dependencies – hosts on different pins differ here |

`checks.inventory-packages` fails when a `package` path leads to no package on one of the service's hosts (a renamed option, a host that lost the service). Unlike the other inventory checks it evaluates the hosts, so it is not part of `just inventory-test`.

**SBOM per host.** `just sbom [host …]` (without hosts: every managed host) writes the full runtime closure of what a host runs – `/run/current-system` – as CycloneDX (`sbom/<host>.cdx.json`), SPDX and CSV, made by sbomnix. It runs where the system is: on gusto itself, on the others over the mesh, pinned to the host's own nixpkgs (the first run fetches it there, about 180 MB, until the next GC); a Linux system cannot be read on the Mac. `sbom/` is ignored by git – the files change with every upgrade. Not in it: nixpkgs metadata such as licenses (sbomnix only has that for a flake reference, not for a running system – the services' licenses are in the software view) and the Go and Rust modules inside a package.

### Examples

The examples are the test inventory from the input's `tests/inventory.nix`, written as JSON. It covers every field and relation.

**Rented VM** – virtual, the provider's hypervisor is not in the inventory:

```json
"vps": { "kind": "vm", "site": "dc", "owner": "lab", "managed": true, "criticality": "core" }
```

**VM on a hypervisor of others, which hangs on a UPS** – `site` is inherited from `pve`:

```json
"pve":  { "kind": "hypervisor", "site": "home", "owner": "club", "managed": false, "power": "ups1" },
"ups1": { "kind": "ups", "site": "home", "owner": "lab", "managed": false },
"app":  { "kind": "vm", "runsOn": "pve", "owner": "lab", "managed": true,
          "unlock": { "methods": ["nbde"], "tang": ["nas"] } }
```

Derived for `app`: `site` = `home`, `upstream` = `["pve", "ups1"]`, `unattendedBoot` = `true` (via the chain app → nas → vps).

**NAS with TPM and Tang required together, plus a PCIe KVM card inside it:**

```json
"nas": { "kind": "nas", "vendor": "Example Corp", "model": "Example NAS", "productId": "EX-1000",
         "serial": "NAS0001", "site": "home", "owner": "lab", "managed": true,
         "unlock": { "methods": ["tpm", "nbde"], "threshold": 2, "tang": ["vps"] } },
"kvmcard": { "kind": "kvm", "inside": "nas", "power": "nas", "manages": ["nas"],
             "owner": "lab", "managed": false }
```

Derived for `nas`: `contains`, `powers` and `managedBy` = `["kvmcard"]`, `tangClients` = `["app"]`.

**Laptop** – offline is normal, only a human unlocks it:

```json
"laptop": { "kind": "laptop", "site": "home", "owner": "lab", "managed": true,
            "availability": "intermittent", "unlock": { "methods": [], "fallback": "console" } }
```

**Networks, a reservation and a router** – the router hands out `nas`'s address by MAC; its own address is static, outside the pool:

```json
"networks": {
  "lan": { "name": "Home LAN", "site": "home", "ipv4": "192.0.2.0/24", "ipv6": "2001:db8:1::/64",
           "dhcpServer": "router", "dhcpPool": { "start": "192.0.2.100", "end": "192.0.2.199" } },
  "iot": { "name": "IoT", "site": "home", "vlan": 20, "ipv4": "198.51.100.0/24" }
},
"router": { "kind": "router", "site": "home", "owner": "lab", "managed": false,
            "sshHostKeys": ["ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI…"],
            "interfaces": { "lan": { "network": "lan", "ipv4": { "mode": "static", "address": "192.0.2.1" } } } }
```

Derived: `networks.lan.reservations` = `nas/eno1` (192.0.2.10) and `app/ens18` (192.0.2.11); `nas.interfaces.eno1.ipv6LinkLocal` = `fe80::5054:ff:fe12:3456`, its `ipv6Iid` = `5054:ff:fe12:3456`; known_hosts names for `nas` = `nas`, `nas.peer.example`, `192.0.2.10`.

**Site with primary line and LTE backup:**

```json
"uplinks": {
  "fiber-home": { "provider": "isp", "contracts": ["isp-fiber"], "asn": 64496, "medium": "fiber",
                  "bandwidth": { "down": 1000, "up": 500 }, "ipv4": "cgnat", "ipv6": true },
  "lte-backup": { "medium": "lte" }
},
"sites": {
  "home": { "city": "Exampletown", "kind": "residential", "uplinks": ["fiber-home", "lte-backup"] }
}
```

**A provider with two contracts on one VM, a yearly one charged in March:**

```json
"providers": { "hoster": { "name": "Example Hosting", "url": "https://hosting.example" } },
"contracts": {
  "vps-plan": { "provider": "hoster", "product": "VPS M", "since": "2025-03-01", "renews": "2027-03-01",
                "cost": { "amount": 12000, "currency": "EUR", "period": "year", "dueMonth": 3 } },
  "vps-ipv4": { "provider": "hoster", "cost": { "amount": 150, "currency": "EUR", "period": "month" } }
},
"vps": { "kind": "vm", "site": "dc", "contracts": ["vps-plan", "vps-ipv4"], … }
```

Derived: `contracts.vps-plan.monthly` = `1000`, `providers.hoster.monthly` = `{"EUR": 1150}`; in `costs.byMonth` March carries the 120.00.

**Services: a login, a reverse proxy, something behind it, a backup target and mail from outside:**

```json
"auth":    { "name": "Login", "hosts": ["vps"], "criticality": "core", "package": "services.auth.package",
             "endpoints": [{ "fqdn": "auth.example.org", "exposure": "public" }], "uses": ["mail"],
             "data": "stateful", "backup": [{ "method": "restic", "to": "storage" }] },
"proxy":   { "name": "Reverse proxy", "hosts": ["vps"], "criticality": "core", "data": "stateless", … },
"docs":    { "name": "Docs", "hosts": ["app", "nas"], "criticality": "lab", "uses": ["auth"], "data": "stateless",
             "endpoints": [{ "fqdn": "docs.example.org", "exposure": "proxy", "via": "proxy" }] },
"notes":   { "name": "Notes", "hosts": ["app"], "dependsOn": ["auth"], "data": "stateful",
             "backup": [{ "method": "pgdump" }, { "method": "restic", "to": "storage" }] },
"storage": { "name": "S3", "hosts": ["nas"], "version": "2.1", "data": "stateful", "backup": [{ "method": "btrbk" }] },
"mail":    { "name": "Mail", "provider": "mail", "contracts": ["mail-plan"], "data": "stateful" }
```

Derived: `docs.upstreamHosts` = `app, nas, pve, ups1, vps`; `auth.neededBy` = `notes`, `auth.usedBy` = `docs`; `providers.mail.degrades` = `auth`; `gaps` lists `storage` (only btrbk on its own disk).

**Reading it elsewhere.** In Nix, another flake output reads `self.lib.inventory`; every host and its modules get the same validated value as the module argument `inventory` – never `builtins.readFile` on `inventory.json` (`checks.inventory-direct-reads`):

```nix
self.lib.inventory.inventory.hosts.app.upstream   # flake output: [ "pve" "ups1" ]
{ inventory, ... }: { … inventory.hosts.app.upstream … }   # host or module
```

In OpenTofu – the raw data, without derived values and without validation (that stays with `nix flake check`):

```hcl
locals {
  inventory = jsondecode(file("${path.module}/../../inventory.json"))
  servers   = [for id, h in local.inventory.hosts : id if h.managed]
}
```

### Tests

The input's `tests/inventory.nix` holds a complete, fictional inventory (the examples above) and one case per rule; `tests/inventory-lab.nix` adds the lab's own. Each case changes exactly one thing and states the expected errors – exact wording and order – or, for valid variants, values of the derived view. A case also fails if a broken inventory does not make `.inventory` throw.

| Group | Covers |
| --- | --- |
| valid | Base inventory with all derived values; container on a VM; Tang loop broken by `threshold` 1; flake check switched off |
| uplinks | IPv6 prefix length out of range, IPv6 details without IPv6 |
| structure | Unknown/missing top-level key, typo in a field, enum, required field, type, minimum, dangling and wrong-section references, invalid id, duplicates |
| rules | `runsOn` on non-virtual and on a wrong kind, `runsOn` + `inside`, `manages` outside a KVM and on itself, self reference, cycle, missing/non-inheritable/contradicting `site`, site without uplink, unused entries, inventory ≠ flake |
| unlock | No way to unlock, `threshold` too high or without methods, `nbde` without `tang` and the reverse, own Tang server, Tang loop, Tang server waiting for a human |
| operating system | Value with a version, by hand on a flake configuration, not known yet (`pending`); value read from the flake |
| hardware | `vendor`/`serial` on a VM, `model` on a VM allowed, serial twice; derived hardware fields and defaults |
| SSH keys | Wrong format, with comment, key data of another type, same key on two hosts; derived known_hosts entries and file |
| interfaces | MAC format, interface name, link-local value, MAC twice, multicast MAC, `eui64` from a private Wi-Fi MAC and without MAC, network at another site, `ipv4` without network, address per mode, reserved without MAC or DHCP server, address outside/broadcast/in pool/without prefix/twice; derived link-local (EUI-64 of a QEMU MAC, fixed, random) and VLAN |
| networks | Prefix format, VLAN range and duplicate per site (same id at another site allowed), host bits, pool outside/backwards/without server, DHCP server without interface or at another site, subnet id beyond the delegated prefix and twice per site, ULA format; derived reservations, subnet hex and ULA `/64` |
| services | Neither/both of `hosts` and `provider`, empty `hosts`, `package` with `version`/without hosts/on an unmanaged host, critical service on an intermittent host (a `lab` one allowed), self references, `uses` doubling `dependsOn`, weaker hard dependency, cycles over `dependsOn` and `via`, endpoint rules and duplicate names, domain format, every backup rule; derived dependencies, upstream hosts, off-host backups, `gaps` |
| providers, contracts | Contract with the wrong provider on a host, line and service, on a line without provider, on a service on hosts; `dueMonth`, `renews` before `since`, amount not in whole cents, date format; unused and unknown provider; derived totals per currency and per month, `pending` for a missing cost |

```
just inventory-test
```

builds `checks.<system>.inventory` (the real file is valid), `inventory-tests` (all cases pass), `inventory-schema` (schema fresh), `inventory-diagram` (the [schema diagram](#all-fields-at-a-glance) fresh) and `inventory-sops` (installed hosts ↔ `&<host>-pq` in `.sops.yaml`, PQ recipients only). On failure the message lists each failing case with "want" and "got".

**A new rule** gets a case in the same commit: change one thing in `base` with `set`/`del`, paste the exact message. **Changed wording** of an error fails the tests – adjust case and this page together.

### Workflows

| What | Steps |
| --- | --- |
| New host / device | Add an entry to `inventory.json` (for a flake host `"managed": true` – otherwise `nix flake check` fails anyway; otherwise `osFamily`), `just inventory-collect`, `network`/`ipv4` by hand, `just inventory-test` |
| Host key changed (reinstall) | `just inventory-collect --force <host>`, `.sops.yaml` + `sops updatekeys` (see [Rotate keys](#rotate-keys)), deploy, `just known-hosts` |
| New DHCP reservation | Interface with `mac`, `network`, `ipv4.mode: reserved` + `address`; the list for the router: `networks.<id>.reservations` in `just inventory` |
| Fill in a line's details | Fields in `uplinks.<id>`, nothing else to do |
| New service | Entry in `services` with `hosts` (and `package` on a managed host) or `provider`, `endpoints`, `dependsOn`/`uses`, `data`, `backup`; `just inventory-test` – a missing off-host backup shows up under "worth a look" |
| New contract | Entry in `contracts`, the id into `contracts` of the host, line or service it pays for; customer/contract number into `inventory.secrets.yaml` (`sops inventory.secrets.yaml`) |
| New field or kind | A lab-only field: `extraSpec` in `lib/inventory-lab.nix`, a case in `tests/inventory-lab.nix`. A general one: in [nixos-homelab-inventory](https://github.com/tioan/nixos-homelab-inventory) (`lib/inventory.nix`, a test case, `examples/inventory.json` if the [schema page](#inventory-schema)'s example should show it), a new tag, `just bump homelab-inventory`. Then `just inventory-schema` and `just inventory-diagram`, this page (de/en) |
| Look at it | `just inventory` |

Next: [Inventory schema](#inventory-schema).

## Inventory schema

`inventory.json` follows a fixed format: nine sections, each an object of entries keyed by id, every field with a type, some of them references into another section. This page is the complete reference of that format – every field with its type, whether it is required, its default and its meaning, an example per section and a whole example inventory. *What* the inventory is for, how it is validated and what is derived from it is on [Inventory](#inventory).

The format is defined once, in `spec` of `mkInventory` (the input `homelab-inventory`) plus the lab's fields in `lib/inventory-lab.nix`. Everything on this page that describes a field is generated from it, so it cannot drift from what the validator checks:

| Generated | From | Kept fresh by |
| --- | --- | --- |
| `inventory.schema.json` – JSON Schema for the editor | `spec` | `just inventory-schema`, `checks.inventory-schema` |
| The field tables below | `inventory.schema.json` | the docs build (`docs/gen-reference.py`) |
| The diagram of all fields | `spec` | `just inventory-diagram`, `checks.inventory-diagram` |
| The examples below | [`examples/inventory.json`](https://github.com/tioan/nixos-homelab-inventory/blob/v0.1.0/examples/inventory.json) of the input | the docs build; a test of the input keeps the file valid |

### Overview

The arrows point from the field that holds the reference to the section it names. A section's references into itself are noted in its box (↺). Each box leads to its section below.

<figure class="nx-diagram">
<svg viewBox="0 0 680 416" role="img" aria-label="Eight of the nine sections of inventory.json (overlays is not shown) and the fields that refer from one to another" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-purple rect{fill:#eeedfe;stroke:#534ab7}.nx-purple .nx-t{fill:#26215c}.nx-purple .nx-s{fill:#534ab7}.nx-coral rect{fill:#faece7;stroke:#993c1d}.nx-coral .nx-t{fill:#4a1b0c}.nx-coral .nx-s{fill:#993c1d}</style>
<path class="nx-line" d="M260 48 H180"/><path class="nx-line" d="M186 44 L180 48 L186 52"/>
<text class="nx-s" x="220" y="42" text-anchor="middle">owner</text>
<path class="nx-line" d="M500 40 H420"/><path class="nx-line" d="M426 36 L420 40 L426 44"/>
<text class="nx-s" x="460" y="34" text-anchor="middle">hosts[]</text>
<path class="nx-line" d="M420 66 H450 V198 H500"/><path class="nx-line" d="M494 194 L500 198 L494 202"/>
<text class="nx-s" x="456" y="130" text-anchor="start">contracts[]</text>
<path class="nx-line" d="M340 76 V170"/><path class="nx-line" d="M336 164 L340 170 L344 164"/>
<text class="nx-s" x="346" y="128" text-anchor="start">site</text>
<path class="nx-line" d="M290 76 V130 H120 V170"/><path class="nx-line" d="M116 164 L120 170 L124 164"/>
<text class="nx-s" x="205" y="147" text-anchor="middle">interfaces.*.network</text>
<path class="nx-line" d="M80 170 V110 H275 V76"/><path class="nx-line" d="M271 82 L275 76 L279 82"/>
<text class="nx-s" x="178" y="104" text-anchor="middle">dhcpServer</text>
<path class="nx-line" d="M180 198 H260"/><path class="nx-line" d="M254 194 L260 198 L254 202"/>
<text class="nx-s" x="220" y="192" text-anchor="middle">site</text>
<path class="nx-line" d="M300 226 V270 H100 V320"/><path class="nx-line" d="M96 314 L100 320 L104 314"/>
<text class="nx-s" x="200" y="264" text-anchor="middle">uplinks[]</text>
<path class="nx-line" d="M340 226 V320"/><path class="nx-line" d="M336 314 L340 320 L344 314"/>
<text class="nx-s" x="346" y="290" text-anchor="start">provider</text>
<path class="nx-line" d="M180 348 H260"/><path class="nx-line" d="M254 344 L260 348 L254 352"/>
<text class="nx-s" x="220" y="342" text-anchor="middle">provider</text>
<path class="nx-line" d="M580 226 V348 H420"/><path class="nx-line" d="M426 344 L420 348 L426 352"/>
<text class="nx-s" x="574" y="290" text-anchor="end">provider</text>
<path class="nx-line" d="M560 76 V170"/><path class="nx-line" d="M556 164 L560 170 L564 164"/>
<text class="nx-s" x="566" y="128" text-anchor="start">contracts[]</text>
<path class="nx-line" d="M660 48 H670 V364 H420"/><path class="nx-line" d="M426 360 L420 364 L426 368"/>
<text class="nx-s" x="540" y="380" text-anchor="middle">provider</text>
<path class="nx-line" d="M100 376 V400 H610 V226"/><path class="nx-line" d="M606 232 L610 226 L614 232"/>
<text class="nx-s" x="360" y="395" text-anchor="middle">contracts[]</text>
<a data-target="owners" tabindex="0" role="link" class="nx-gray"><rect x="20" y="20" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="100" y="44" text-anchor="middle">owners</text><text class="nx-s" x="100" y="62" text-anchor="middle">who administers</text></a>
<a data-target="hosts" tabindex="0" role="link" class="nx-gray"><rect x="260" y="20" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="44" text-anchor="middle">hosts</text><text class="nx-s" x="340" y="62" text-anchor="middle">↺ runsOn, power …</text></a>
<a data-target="services" tabindex="0" role="link" class="nx-purple"><rect x="500" y="20" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="580" y="44" text-anchor="middle">services</text><text class="nx-s" x="580" y="62" text-anchor="middle">↺ dependsOn, uses …</text></a>
<a data-target="networks" tabindex="0" role="link" class="nx-gray"><rect x="20" y="170" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="100" y="194" text-anchor="middle">networks</text><text class="nx-s" x="100" y="212" text-anchor="middle">layer 2 + prefix</text></a>
<a data-target="sites" tabindex="0" role="link" class="nx-gray"><rect x="260" y="170" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="194" text-anchor="middle">sites</text><text class="nx-s" x="340" y="212" text-anchor="middle">where things stand</text></a>
<a data-target="contracts" tabindex="0" role="link" class="nx-coral"><rect x="500" y="170" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="580" y="194" text-anchor="middle">contracts</text><text class="nx-s" x="580" y="212" text-anchor="middle">what is paid</text></a>
<a data-target="uplinks" tabindex="0" role="link" class="nx-gray"><rect x="20" y="320" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="100" y="344" text-anchor="middle">uplinks</text><text class="nx-s" x="100" y="362" text-anchor="middle">internet lines</text></a>
<a data-target="providers" tabindex="0" role="link" class="nx-coral"><rect x="260" y="320" width="160" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="344" text-anchor="middle">providers</text><text class="nx-s" x="340" y="362" text-anchor="middle">companies, clubs</text></a>
</svg>
</figure>

### All fields at a glance

Every section with all its fields – **bold** ones are required, nested objects are spelled out (`unlock.methods`, `endpoints[].fqdn`, `interfaces.<name>.mac`), and every reference field has its arrow (references inside a section only in the type column: `→ hosts`).

<figure class="nx-diagram nx-diagram-wide">
<svg
 viewBox="0.00 0.00 1389.00 1468.00" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">
<g id="graph0" class="graph" transform="scale(1 1) rotate(0) translate(4 1464.46)">
<title>inventory</title>
<g id="node1" class="node">
<title>contracts</title>
<polygon fill="#f1efe8" stroke="none" points="1243.75,-779.96 1110.75,-779.96 1110.75,-547.46 1243.75,-547.46 1243.75,-779.96"/>
<polygon fill="#f1efe8" stroke="none" points="1110.75,-547.46 1110.75,-779.96 1243.75,-779.96 1243.75,-547.46 1110.75,-547.46"/>
<g id="a_node1_0"><a data-target="contracts" tabindex="0" role="link"><title>contracts</title>
<polygon fill="#d3d1c7" stroke="none" points="1110.75,-760.71 1110.75,-779.96 1243.75,-779.96 1243.75,-760.71 1110.75,-760.71"/>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-760.71 1110.75,-779.96 1243.75,-779.96 1243.75,-760.71 1110.75,-760.71"/>
<text xml:space="preserve" text-anchor="start" x="1155.88" y="-767.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">contracts</text>
</a>
</g>
<g id="a_node1_1"><a data-target="contracts-cost" tabindex="0" role="link"><title>contracts.cost</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-741.46 1110.75,-760.71 1183.25,-760.71 1183.25,-741.46 1110.75,-741.46"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-748.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">cost</text>
</a>
</g>
<g id="a_node1_2"><a data-target="contracts-cost" tabindex="0" role="link"><title>contracts.cost</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-741.46 1183.25,-760.71 1243.75,-760.71 1243.75,-741.46 1183.25,-741.46"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-748.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node1_3"><a data-target="contracts-cost-amount" tabindex="0" role="link"><title>contracts.cost.amount</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-722.21 1110.75,-741.46 1183.25,-741.46 1183.25,-722.21 1110.75,-722.21"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-728.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">cost.amount</text>
</a>
</g>
<g id="a_node1_4"><a data-target="contracts-cost-amount" tabindex="0" role="link"><title>contracts.cost.amount</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-722.21 1183.25,-741.46 1243.75,-741.46 1243.75,-722.21 1183.25,-722.21"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-729.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node1_5"><a data-target="contracts-cost-currency" tabindex="0" role="link"><title>contracts.cost.currency</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-702.96 1110.75,-722.21 1183.25,-722.21 1183.25,-702.96 1110.75,-702.96"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-709.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">cost.currency</text>
</a>
</g>
<g id="a_node1_6"><a data-target="contracts-cost-currency" tabindex="0" role="link"><title>contracts.cost.currency</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-702.96 1183.25,-722.21 1243.75,-722.21 1243.75,-702.96 1183.25,-702.96"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-709.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node1_7"><a data-target="contracts-cost-duemonth" tabindex="0" role="link"><title>contracts.cost.dueMonth</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-683.71 1110.75,-702.96 1183.25,-702.96 1183.25,-683.71 1110.75,-683.71"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-690.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">cost.dueMonth</text>
</a>
</g>
<g id="a_node1_8"><a data-target="contracts-cost-duemonth" tabindex="0" role="link"><title>contracts.cost.dueMonth</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-683.71 1183.25,-702.96 1243.75,-702.96 1243.75,-683.71 1183.25,-683.71"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-690.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node1_9"><a data-target="contracts-cost-period" tabindex="0" role="link"><title>contracts.cost.period</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-664.46 1110.75,-683.71 1183.25,-683.71 1183.25,-664.46 1110.75,-664.46"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-671.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">cost.period</text>
</a>
</g>
<g id="a_node1_10"><a data-target="contracts-cost-period" tabindex="0" role="link"><title>contracts.cost.period</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-664.46 1183.25,-683.71 1243.75,-683.71 1243.75,-664.46 1183.25,-664.46"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-671.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node1_11"><a data-target="contracts-note" tabindex="0" role="link"><title>contracts.note</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-645.21 1110.75,-664.46 1183.25,-664.46 1183.25,-645.21 1110.75,-645.21"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-652.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node1_12"><a data-target="contracts-note" tabindex="0" role="link"><title>contracts.note</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-645.21 1183.25,-664.46 1243.75,-664.46 1243.75,-645.21 1183.25,-645.21"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-652.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node1_13"><a data-target="contracts-notice" tabindex="0" role="link"><title>contracts.notice</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-625.96 1110.75,-645.21 1183.25,-645.21 1183.25,-625.96 1110.75,-625.96"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-632.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">notice</text>
</a>
</g>
<g id="a_node1_14"><a data-target="contracts-notice" tabindex="0" role="link"><title>contracts.notice</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-625.96 1183.25,-645.21 1243.75,-645.21 1243.75,-625.96 1183.25,-625.96"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-632.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node1_15"><a data-target="contracts-product" tabindex="0" role="link"><title>contracts.product</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-606.71 1110.75,-625.96 1183.25,-625.96 1183.25,-606.71 1110.75,-606.71"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-613.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">product</text>
</a>
</g>
<g id="a_node1_16"><a data-target="contracts-product" tabindex="0" role="link"><title>contracts.product</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-606.71 1183.25,-625.96 1243.75,-625.96 1243.75,-606.71 1183.25,-606.71"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-613.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node1_17"><a data-target="contracts-provider" tabindex="0" role="link"><title>contracts.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-585.96 1110.75,-606.71 1183.25,-606.71 1183.25,-585.96 1110.75,-585.96"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-593.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">provider</text>
</a>
</g>
<g id="a_node1_18"><a data-target="contracts-provider" tabindex="0" role="link"><title>contracts.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-585.96 1183.25,-606.71 1243.75,-606.71 1243.75,-585.96 1183.25,-585.96"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-592.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ providers</text>
</a>
</g>
<g id="a_node1_19"><a data-target="contracts-renews" tabindex="0" role="link"><title>contracts.renews</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-566.71 1110.75,-585.96 1183.25,-585.96 1183.25,-566.71 1110.75,-566.71"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-573.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">renews</text>
</a>
</g>
<g id="a_node1_20"><a data-target="contracts-renews" tabindex="0" role="link"><title>contracts.renews</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-566.71 1183.25,-585.96 1243.75,-585.96 1243.75,-566.71 1183.25,-566.71"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-573.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node1_21"><a data-target="contracts-since" tabindex="0" role="link"><title>contracts.since</title>
<polygon fill="none" stroke="#b4b2a9" points="1110.75,-547.46 1110.75,-566.71 1183.25,-566.71 1183.25,-547.46 1110.75,-547.46"/>
<text xml:space="preserve" text-anchor="start" x="1114.75" y="-554.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">since</text>
</a>
</g>
<g id="a_node1_22"><a data-target="contracts-since" tabindex="0" role="link"><title>contracts.since</title>
<polygon fill="none" stroke="#b4b2a9" points="1183.25,-547.46 1183.25,-566.71 1243.75,-566.71 1243.75,-547.46 1183.25,-547.46"/>
<text xml:space="preserve" text-anchor="start" x="1187.25" y="-554.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
</g>
<g id="node6" class="node">
<title>providers</title>
<polygon fill="#f1efe8" stroke="none" points="1381,-324.84 1308.75,-324.84 1308.75,-228.59 1381,-228.59 1381,-324.84"/>
<polygon fill="#f1efe8" stroke="none" points="1308.75,-228.59 1308.75,-324.84 1381,-324.84 1381,-228.59 1308.75,-228.59"/>
<g id="a_node6_23"><a data-target="providers" tabindex="0" role="link"><title>providers</title>
<polygon fill="#d3d1c7" stroke="none" points="1308.75,-305.59 1308.75,-324.84 1381,-324.84 1381,-305.59 1308.75,-305.59"/>
<polygon fill="none" stroke="#b4b2a9" points="1308.75,-305.59 1308.75,-324.84 1381,-324.84 1381,-305.59 1308.75,-305.59"/>
<text xml:space="preserve" text-anchor="start" x="1322.75" y="-312.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">providers</text>
</a>
</g>
<g id="a_node6_24"><a data-target="providers-contact" tabindex="0" role="link"><title>providers.contact</title>
<polygon fill="none" stroke="#b4b2a9" points="1308.75,-286.34 1308.75,-305.59 1349,-305.59 1349,-286.34 1308.75,-286.34"/>
<text xml:space="preserve" text-anchor="start" x="1312.75" y="-293.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">contact</text>
</a>
</g>
<g id="a_node6_25"><a data-target="providers-contact" tabindex="0" role="link"><title>providers.contact</title>
<polygon fill="none" stroke="#b4b2a9" points="1349,-286.34 1349,-305.59 1381,-305.59 1381,-286.34 1349,-286.34"/>
<text xml:space="preserve" text-anchor="start" x="1353" y="-293.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node6_26"><a data-target="providers-name" tabindex="0" role="link"><title>providers.name</title>
<polygon fill="none" stroke="#b4b2a9" points="1308.75,-267.09 1308.75,-286.34 1349,-286.34 1349,-267.09 1308.75,-267.09"/>
<text xml:space="preserve" text-anchor="start" x="1312.75" y="-273.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">name</text>
</a>
</g>
<g id="a_node6_27"><a data-target="providers-name" tabindex="0" role="link"><title>providers.name</title>
<polygon fill="none" stroke="#b4b2a9" points="1349,-267.09 1349,-286.34 1381,-286.34 1381,-267.09 1349,-267.09"/>
<text xml:space="preserve" text-anchor="start" x="1353" y="-274.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node6_28"><a data-target="providers-note" tabindex="0" role="link"><title>providers.note</title>
<polygon fill="none" stroke="#b4b2a9" points="1308.75,-247.84 1308.75,-267.09 1349,-267.09 1349,-247.84 1308.75,-247.84"/>
<text xml:space="preserve" text-anchor="start" x="1312.75" y="-254.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node6_29"><a data-target="providers-note" tabindex="0" role="link"><title>providers.note</title>
<polygon fill="none" stroke="#b4b2a9" points="1349,-247.84 1349,-267.09 1381,-267.09 1381,-247.84 1349,-247.84"/>
<text xml:space="preserve" text-anchor="start" x="1353" y="-254.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node6_30"><a data-target="providers-url" tabindex="0" role="link"><title>providers.url</title>
<polygon fill="none" stroke="#b4b2a9" points="1308.75,-228.59 1308.75,-247.84 1349,-247.84 1349,-228.59 1308.75,-228.59"/>
<text xml:space="preserve" text-anchor="start" x="1312.75" y="-235.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">url</text>
</a>
</g>
<g id="a_node6_31"><a data-target="providers-url" tabindex="0" role="link"><title>providers.url</title>
<polygon fill="none" stroke="#b4b2a9" points="1349,-228.59 1349,-247.84 1381,-247.84 1381,-228.59 1349,-228.59"/>
<text xml:space="preserve" text-anchor="start" x="1353" y="-235.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
</g>
<g id="edge1" class="edge">
<title>contracts:e&#45;&gt;providers:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M1243.75,-596.34C1369.36,-596.34 1188.23,-326.62 1301.26,-315.56"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1301.19,-317.67 1307.09,-315.29 1301,-313.47 1301.19,-317.67"/>
</g>
<g id="node2" class="node">
<title>hosts</title>
<polygon fill="#f1efe8" stroke="none" points="474.25,-1045.46 239.25,-1045.46 239.25,-67.96 474.25,-67.96 474.25,-1045.46"/>
<polygon fill="#f1efe8" stroke="none" points="239.25,-67.96 239.25,-1045.46 474.25,-1045.46 474.25,-67.96 239.25,-67.96"/>
<g id="a_node2_32"><a data-target="hosts" tabindex="0" role="link"><title>hosts</title>
<polygon fill="#d3d1c7" stroke="none" points="239.25,-1026.21 239.25,-1045.46 474.25,-1045.46 474.25,-1026.21 239.25,-1026.21"/>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-1026.21 239.25,-1045.46 474.25,-1045.46 474.25,-1026.21 239.25,-1026.21"/>
<text xml:space="preserve" text-anchor="start" x="344" y="-1032.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">hosts</text>
</a>
</g>
<g id="a_node2_33"><a data-target="hosts-availability" tabindex="0" role="link"><title>hosts.availability</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-1006.96 239.25,-1026.21 404,-1026.21 404,-1006.96 239.25,-1006.96"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-1013.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">availability</text>
</a>
</g>
<g id="a_node2_34"><a data-target="hosts-availability" tabindex="0" role="link"><title>hosts.availability</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-1006.96 404,-1026.21 474.25,-1026.21 474.25,-1006.96 404,-1006.96"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-1013.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_35"><a data-target="hosts-contracts" tabindex="0" role="link"><title>hosts.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-986.21 239.25,-1006.96 404,-1006.96 404,-986.21 239.25,-986.21"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-993.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">contracts</text>
</a>
</g>
<g id="a_node2_36"><a data-target="hosts-contracts" tabindex="0" role="link"><title>hosts.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-986.21 404,-1006.96 474.25,-1006.96 474.25,-986.21 404,-986.21"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-993.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ contracts]</text>
</a>
</g>
<g id="a_node2_37"><a data-target="hosts-criticality" tabindex="0" role="link"><title>hosts.criticality</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-966.96 239.25,-986.21 404,-986.21 404,-966.96 239.25,-966.96"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-973.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">criticality</text>
</a>
</g>
<g id="a_node2_38"><a data-target="hosts-criticality" tabindex="0" role="link"><title>hosts.criticality</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-966.96 404,-986.21 474.25,-986.21 474.25,-966.96 404,-966.96"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-973.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_39"><a data-target="hosts-description" tabindex="0" role="link"><title>hosts.description</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-947.71 239.25,-966.96 404,-966.96 404,-947.71 239.25,-947.71"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-954.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">description</text>
</a>
</g>
<g id="a_node2_40"><a data-target="hosts-description" tabindex="0" role="link"><title>hosts.description</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-947.71 404,-966.96 474.25,-966.96 474.25,-947.71 404,-947.71"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-954.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_41"><a data-target="hosts-dnsgroup" tabindex="0" role="link"><title>hosts.dnsGroup</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-928.46 239.25,-947.71 404,-947.71 404,-928.46 239.25,-928.46"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-935.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">dnsGroup</text>
</a>
</g>
<g id="a_node2_42"><a data-target="hosts-dnsgroup" tabindex="0" role="link"><title>hosts.dnsGroup</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-928.46 404,-947.71 474.25,-947.71 474.25,-928.46 404,-928.46"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-935.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_43"><a data-target="hosts-inside" tabindex="0" role="link"><title>hosts.inside</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-907.71 239.25,-928.46 404,-928.46 404,-907.71 239.25,-907.71"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-915.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">inside</text>
</a>
</g>
<g id="a_node2_44"><a data-target="hosts-inside" tabindex="0" role="link"><title>hosts.inside</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-907.71 404,-928.46 474.25,-928.46 474.25,-907.71 404,-907.71"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-914.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ hosts</text>
</a>
</g>
<g id="a_node2_45"><a data-target="hosts-interfaces" tabindex="0" role="link"><title>hosts.interfaces</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-888.46 239.25,-907.71 404,-907.71 404,-888.46 239.25,-888.46"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-895.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces</text>
</a>
</g>
<g id="a_node2_46"><a data-target="hosts-interfaces" tabindex="0" role="link"><title>hosts.interfaces</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-888.46 404,-907.71 474.25,-907.71 474.25,-888.46 404,-888.46"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-895.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">{name: object}</text>
</a>
</g>
<g id="a_node2_47"><a data-target="hosts-interfaces-name-connector" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.connector</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-869.21 239.25,-888.46 404,-888.46 404,-869.21 239.25,-869.21"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-876.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.connector</text>
</a>
</g>
<g id="a_node2_48"><a data-target="hosts-interfaces-name-connector" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.connector</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-869.21 404,-888.46 474.25,-888.46 474.25,-869.21 404,-869.21"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-876.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_49"><a data-target="hosts-interfaces-name-dhcpv6duid" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.dhcpv6Duid</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-849.96 239.25,-869.21 404,-869.21 404,-849.96 239.25,-849.96"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-856.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.dhcpv6Duid</text>
</a>
</g>
<g id="a_node2_50"><a data-target="hosts-interfaces-name-dhcpv6duid" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.dhcpv6Duid</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-849.96 404,-869.21 474.25,-869.21 474.25,-849.96 404,-849.96"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-856.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_51"><a data-target="hosts-interfaces-name-ipv4" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-830.71 239.25,-849.96 404,-849.96 404,-830.71 239.25,-830.71"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-837.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.ipv4</text>
</a>
</g>
<g id="a_node2_52"><a data-target="hosts-interfaces-name-ipv4" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-830.71 404,-849.96 474.25,-849.96 474.25,-830.71 404,-830.71"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-837.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node2_53"><a data-target="hosts-interfaces-name-ipv4-address" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4.address</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-811.46 239.25,-830.71 404,-830.71 404,-811.46 239.25,-811.46"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-818.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.ipv4.address</text>
</a>
</g>
<g id="a_node2_54"><a data-target="hosts-interfaces-name-ipv4-address" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4.address</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-811.46 404,-830.71 474.25,-830.71 474.25,-811.46 404,-811.46"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-818.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_55"><a data-target="hosts-interfaces-name-ipv4-mode" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4.mode</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-792.21 239.25,-811.46 404,-811.46 404,-792.21 239.25,-792.21"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-798.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.ipv4.mode</text>
</a>
</g>
<g id="a_node2_56"><a data-target="hosts-interfaces-name-ipv4-mode" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.ipv4.mode</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-792.21 404,-811.46 474.25,-811.46 474.25,-792.21 404,-792.21"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-799.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_57"><a data-target="hosts-interfaces-name-linklocal" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.linkLocal</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-772.96 239.25,-792.21 404,-792.21 404,-772.96 239.25,-772.96"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-779.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.linkLocal</text>
</a>
</g>
<g id="a_node2_58"><a data-target="hosts-interfaces-name-linklocal" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.linkLocal</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-772.96 404,-792.21 474.25,-792.21 474.25,-772.96 404,-772.96"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-779.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_59"><a data-target="hosts-interfaces-name-mac" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.mac</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-753.71 239.25,-772.96 404,-772.96 404,-753.71 239.25,-753.71"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-760.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.mac</text>
</a>
</g>
<g id="a_node2_60"><a data-target="hosts-interfaces-name-mac" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.mac</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-753.71 404,-772.96 474.25,-772.96 474.25,-753.71 404,-753.71"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-760.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_61"><a data-target="hosts-interfaces-name-maclocal" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.macLocal</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-734.46 239.25,-753.71 404,-753.71 404,-734.46 239.25,-734.46"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-741.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.macLocal</text>
</a>
</g>
<g id="a_node2_62"><a data-target="hosts-interfaces-name-maclocal" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.macLocal</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-734.46 404,-753.71 474.25,-753.71 474.25,-734.46 404,-734.46"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-741.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node2_63"><a data-target="hosts-interfaces-name-medium" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.medium</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-715.21 239.25,-734.46 404,-734.46 404,-715.21 239.25,-715.21"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-722.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.medium</text>
</a>
</g>
<g id="a_node2_64"><a data-target="hosts-interfaces-name-medium" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.medium</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-715.21 404,-734.46 474.25,-734.46 474.25,-715.21 404,-715.21"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-722.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_65"><a data-target="hosts-interfaces-name-module" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-695.96 239.25,-715.21 404,-715.21 404,-695.96 239.25,-695.96"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-702.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.module</text>
</a>
</g>
<g id="a_node2_66"><a data-target="hosts-interfaces-name-module" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-695.96 404,-715.21 474.25,-715.21 474.25,-695.96 404,-695.96"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-702.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node2_67"><a data-target="hosts-interfaces-name-module-kind" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-676.71 239.25,-695.96 404,-695.96 404,-676.71 239.25,-676.71"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-683.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.module.kind</text>
</a>
</g>
<g id="a_node2_68"><a data-target="hosts-interfaces-name-module-kind" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-676.71 404,-695.96 474.25,-695.96 474.25,-676.71 404,-676.71"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-683.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_69"><a data-target="hosts-interfaces-name-module-standard" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module.standard</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-657.46 239.25,-676.71 404,-676.71 404,-657.46 239.25,-657.46"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-664.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.module.standard</text>
</a>
</g>
<g id="a_node2_70"><a data-target="hosts-interfaces-name-module-standard" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.module.standard</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-657.46 404,-676.71 474.25,-676.71 474.25,-657.46 404,-657.46"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-664.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_71"><a data-target="hosts-interfaces-name-network" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.network</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-636.71 239.25,-657.46 404,-657.46 404,-636.71 239.25,-636.71"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-644.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.network</text>
</a>
</g>
<g id="a_node2_72"><a data-target="hosts-interfaces-name-network" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.network</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-636.71 404,-657.46 474.25,-657.46 474.25,-636.71 404,-636.71"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-643.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ networks</text>
</a>
</g>
<g id="a_node2_73"><a data-target="hosts-interfaces-name-note" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.note</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-617.46 239.25,-636.71 404,-636.71 404,-617.46 239.25,-617.46"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-624.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.note</text>
</a>
</g>
<g id="a_node2_74"><a data-target="hosts-interfaces-name-note" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.note</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-617.46 404,-636.71 474.25,-636.71 474.25,-617.46 404,-617.46"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-624.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_75"><a data-target="hosts-interfaces-name-peer" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.peer</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-598.21 239.25,-617.46 404,-617.46 404,-598.21 239.25,-598.21"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-605.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.peer</text>
</a>
</g>
<g id="a_node2_76"><a data-target="hosts-interfaces-name-peer" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.peer</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-598.21 404,-617.46 474.25,-617.46 474.25,-598.21 404,-598.21"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-605.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node2_77"><a data-target="hosts-interfaces-name-peer-host" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.peer.host</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-577.46 239.25,-598.21 404,-598.21 404,-577.46 239.25,-577.46"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-584.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.peer.host</text>
</a>
</g>
<g id="a_node2_78"><a data-target="hosts-interfaces-name-peer-host" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.peer.host</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-577.46 404,-598.21 474.25,-598.21 474.25,-577.46 404,-577.46"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-584.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ hosts</text>
</a>
</g>
<g id="a_node2_79"><a data-target="hosts-interfaces-name-peer-interface" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.peer.interface</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-558.21 239.25,-577.46 404,-577.46 404,-558.21 239.25,-558.21"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-564.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.peer.interface</text>
</a>
</g>
<g id="a_node2_80"><a data-target="hosts-interfaces-name-peer-interface" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.peer.interface</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-558.21 404,-577.46 474.25,-577.46 474.25,-558.21 404,-558.21"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-565.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_81"><a data-target="hosts-interfaces-name-speed" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.speed</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-538.96 239.25,-558.21 404,-558.21 404,-538.96 239.25,-538.96"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-545.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.speed</text>
</a>
</g>
<g id="a_node2_82"><a data-target="hosts-interfaces-name-speed" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.speed</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-538.96 404,-558.21 474.25,-558.21 474.25,-538.96 404,-538.96"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-545.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_83"><a data-target="hosts-interfaces-name-wifistandard" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.wifiStandard</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-519.71 239.25,-538.96 404,-538.96 404,-519.71 239.25,-519.71"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-526.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">interfaces.&lt;name&gt;.wifiStandard</text>
</a>
</g>
<g id="a_node2_84"><a data-target="hosts-interfaces-name-wifistandard" tabindex="0" role="link"><title>hosts.interfaces.&lt;name&gt;.wifiStandard</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-519.71 404,-538.96 474.25,-538.96 474.25,-519.71 404,-519.71"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-526.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_85"><a data-target="hosts-ipv6ulaonhost" tabindex="0" role="link"><title>hosts.ipv6UlaOnHost</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-500.46 239.25,-519.71 404,-519.71 404,-500.46 239.25,-500.46"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-507.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6UlaOnHost</text>
</a>
</g>
<g id="a_node2_86"><a data-target="hosts-ipv6ulaonhost" tabindex="0" role="link"><title>hosts.ipv6UlaOnHost</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-500.46 404,-519.71 474.25,-519.71 474.25,-500.46 404,-500.46"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-507.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node2_87"><a data-target="hosts-kind" tabindex="0" role="link"><title>hosts.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-481.21 239.25,-500.46 404,-500.46 404,-481.21 239.25,-481.21"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-487.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">kind</text>
</a>
</g>
<g id="a_node2_88"><a data-target="hosts-kind" tabindex="0" role="link"><title>hosts.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-481.21 404,-500.46 474.25,-500.46 474.25,-481.21 404,-481.21"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-488.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_89"><a data-target="hosts-managed" tabindex="0" role="link"><title>hosts.managed</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-461.96 239.25,-481.21 404,-481.21 404,-461.96 239.25,-461.96"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-468.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">managed</text>
</a>
</g>
<g id="a_node2_90"><a data-target="hosts-managed" tabindex="0" role="link"><title>hosts.managed</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-461.96 404,-481.21 474.25,-481.21 474.25,-461.96 404,-461.96"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-468.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node2_91"><a data-target="hosts-manages" tabindex="0" role="link"><title>hosts.manages</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-441.21 239.25,-461.96 404,-461.96 404,-441.21 239.25,-441.21"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-448.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">manages</text>
</a>
</g>
<g id="a_node2_92"><a data-target="hosts-manages" tabindex="0" role="link"><title>hosts.manages</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-441.21 404,-461.96 474.25,-461.96 474.25,-441.21 404,-441.21"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-448.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ hosts]</text>
</a>
</g>
<g id="a_node2_93"><a data-target="hosts-model" tabindex="0" role="link"><title>hosts.model</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-421.96 239.25,-441.21 404,-441.21 404,-421.96 239.25,-421.96"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-428.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">model</text>
</a>
</g>
<g id="a_node2_94"><a data-target="hosts-model" tabindex="0" role="link"><title>hosts.model</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-421.96 404,-441.21 474.25,-441.21 474.25,-421.96 404,-421.96"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-428.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_95"><a data-target="hosts-note" tabindex="0" role="link"><title>hosts.note</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-402.71 239.25,-421.96 404,-421.96 404,-402.71 239.25,-402.71"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-409.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node2_96"><a data-target="hosts-note" tabindex="0" role="link"><title>hosts.note</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-402.71 404,-421.96 474.25,-421.96 474.25,-402.71 404,-402.71"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-409.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_97"><a data-target="hosts-osfamily" tabindex="0" role="link"><title>hosts.osFamily</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-383.46 239.25,-402.71 404,-402.71 404,-383.46 239.25,-383.46"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-390.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">osFamily</text>
</a>
</g>
<g id="a_node2_98"><a data-target="hosts-osfamily" tabindex="0" role="link"><title>hosts.osFamily</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-383.46 404,-402.71 474.25,-402.71 474.25,-383.46 404,-383.46"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-390.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_99"><a data-target="hosts-owner" tabindex="0" role="link"><title>hosts.owner</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-362.71 239.25,-383.46 404,-383.46 404,-362.71 239.25,-362.71"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-370.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">owner</text>
</a>
</g>
<g id="a_node2_100"><a data-target="hosts-owner" tabindex="0" role="link"><title>hosts.owner</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-362.71 404,-383.46 474.25,-383.46 474.25,-362.71 404,-362.71"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-369.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ owners</text>
</a>
</g>
<g id="a_node2_101"><a data-target="hosts-power" tabindex="0" role="link"><title>hosts.power</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-341.96 239.25,-362.71 404,-362.71 404,-341.96 239.25,-341.96"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-349.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">power</text>
</a>
</g>
<g id="a_node2_102"><a data-target="hosts-power" tabindex="0" role="link"><title>hosts.power</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-341.96 404,-362.71 474.25,-362.71 474.25,-341.96 404,-341.96"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-348.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ hosts</text>
</a>
</g>
<g id="a_node2_103"><a data-target="hosts-productid" tabindex="0" role="link"><title>hosts.productId</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-322.71 239.25,-341.96 404,-341.96 404,-322.71 239.25,-322.71"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-329.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">productId</text>
</a>
</g>
<g id="a_node2_104"><a data-target="hosts-productid" tabindex="0" role="link"><title>hosts.productId</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-322.71 404,-341.96 474.25,-341.96 474.25,-322.71 404,-322.71"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-329.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_105"><a data-target="hosts-runson" tabindex="0" role="link"><title>hosts.runsOn</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-301.96 239.25,-322.71 404,-322.71 404,-301.96 239.25,-301.96"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-309.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">runsOn</text>
</a>
</g>
<g id="a_node2_106"><a data-target="hosts-runson" tabindex="0" role="link"><title>hosts.runsOn</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-301.96 404,-322.71 474.25,-322.71 474.25,-301.96 404,-301.96"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-308.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ hosts</text>
</a>
</g>
<g id="a_node2_107"><a data-target="hosts-serial" tabindex="0" role="link"><title>hosts.serial</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-282.71 239.25,-301.96 404,-301.96 404,-282.71 239.25,-282.71"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-289.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">serial</text>
</a>
</g>
<g id="a_node2_108"><a data-target="hosts-serial" tabindex="0" role="link"><title>hosts.serial</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-282.71 404,-301.96 474.25,-301.96 474.25,-282.71 404,-282.71"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-289.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_109"><a data-target="hosts-site" tabindex="0" role="link"><title>hosts.site</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-261.96 239.25,-282.71 404,-282.71 404,-261.96 239.25,-261.96"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-269.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">site</text>
</a>
</g>
<g id="a_node2_110"><a data-target="hosts-site" tabindex="0" role="link"><title>hosts.site</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-261.96 404,-282.71 474.25,-282.71 474.25,-261.96 404,-261.96"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-268.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ sites</text>
</a>
</g>
<g id="a_node2_111"><a data-target="hosts-sshhostkeys" tabindex="0" role="link"><title>hosts.sshHostKeys</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-242.71 239.25,-261.96 404,-261.96 404,-242.71 239.25,-242.71"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-249.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">sshHostKeys</text>
</a>
</g>
<g id="a_node2_112"><a data-target="hosts-sshhostkeys" tabindex="0" role="link"><title>hosts.sshHostKeys</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-242.71 404,-261.96 474.25,-261.96 474.25,-242.71 404,-242.71"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-249.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[string]</text>
</a>
</g>
<g id="a_node2_113"><a data-target="hosts-unlock" tabindex="0" role="link"><title>hosts.unlock</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-223.46 239.25,-242.71 404,-242.71 404,-223.46 239.25,-223.46"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-230.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">unlock</text>
</a>
</g>
<g id="a_node2_114"><a data-target="hosts-unlock" tabindex="0" role="link"><title>hosts.unlock</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-223.46 404,-242.71 474.25,-242.71 474.25,-223.46 404,-223.46"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-230.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node2_115"><a data-target="hosts-unlock-fallback" tabindex="0" role="link"><title>hosts.unlock.fallback</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-204.21 239.25,-223.46 404,-223.46 404,-204.21 239.25,-204.21"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-211.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">unlock.fallback</text>
</a>
</g>
<g id="a_node2_116"><a data-target="hosts-unlock-fallback" tabindex="0" role="link"><title>hosts.unlock.fallback</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-204.21 404,-223.46 474.25,-223.46 474.25,-204.21 404,-204.21"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-211.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node2_117"><a data-target="hosts-unlock-methods" tabindex="0" role="link"><title>hosts.unlock.methods</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-184.96 239.25,-204.21 404,-204.21 404,-184.96 239.25,-184.96"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-191.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">unlock.methods</text>
</a>
</g>
<g id="a_node2_118"><a data-target="hosts-unlock-methods" tabindex="0" role="link"><title>hosts.unlock.methods</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-184.96 404,-204.21 474.25,-204.21 474.25,-184.96 404,-184.96"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-191.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[enum]</text>
</a>
</g>
<g id="a_node2_119"><a data-target="hosts-unlock-tang" tabindex="0" role="link"><title>hosts.unlock.tang</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-164.21 239.25,-184.96 404,-184.96 404,-164.21 239.25,-164.21"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-171.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">unlock.tang</text>
</a>
</g>
<g id="a_node2_120"><a data-target="hosts-unlock-tang" tabindex="0" role="link"><title>hosts.unlock.tang</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-164.21 404,-184.96 474.25,-184.96 474.25,-164.21 404,-164.21"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-171.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ hosts]</text>
</a>
</g>
<g id="a_node2_121"><a data-target="hosts-unlock-threshold" tabindex="0" role="link"><title>hosts.unlock.threshold</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-144.96 239.25,-164.21 404,-164.21 404,-144.96 239.25,-144.96"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-151.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">unlock.threshold</text>
</a>
</g>
<g id="a_node2_122"><a data-target="hosts-unlock-threshold" tabindex="0" role="link"><title>hosts.unlock.threshold</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-144.96 404,-164.21 474.25,-164.21 474.25,-144.96 404,-144.96"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-151.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node2_123"><a data-target="hosts-vendor" tabindex="0" role="link"><title>hosts.vendor</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-125.71 239.25,-144.96 404,-144.96 404,-125.71 239.25,-125.71"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-132.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">vendor</text>
</a>
</g>
<g id="a_node2_124"><a data-target="hosts-vendor" tabindex="0" role="link"><title>hosts.vendor</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-125.71 404,-144.96 474.25,-144.96 474.25,-125.71 404,-125.71"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-132.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_125"><a data-target="hosts-web" tabindex="0" role="link"><title>hosts.web</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-106.46 239.25,-125.71 404,-125.71 404,-106.46 239.25,-106.46"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-113.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">web</text>
</a>
</g>
<g id="a_node2_126"><a data-target="hosts-web" tabindex="0" role="link"><title>hosts.web</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-106.46 404,-125.71 474.25,-125.71 474.25,-106.46 404,-106.46"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-113.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node2_127"><a data-target="hosts-web-gap" tabindex="0" role="link"><title>hosts.web.gap</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-87.21 239.25,-106.46 404,-106.46 404,-87.21 239.25,-87.21"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-94.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">web.gap</text>
</a>
</g>
<g id="a_node2_128"><a data-target="hosts-web-gap" tabindex="0" role="link"><title>hosts.web.gap</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-87.21 404,-106.46 474.25,-106.46 474.25,-87.21 404,-87.21"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-94.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node2_129"><a data-target="hosts-web-http" tabindex="0" role="link"><title>hosts.web.http</title>
<polygon fill="none" stroke="#b4b2a9" points="239.25,-67.96 239.25,-87.21 404,-87.21 404,-67.96 239.25,-67.96"/>
<text xml:space="preserve" text-anchor="start" x="243.25" y="-74.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">web.http</text>
</a>
</g>
<g id="a_node2_130"><a data-target="hosts-web-http" tabindex="0" role="link"><title>hosts.web.http</title>
<polygon fill="none" stroke="#b4b2a9" points="404,-67.96 404,-87.21 474.25,-87.21 474.25,-67.96 404,-67.96"/>
<text xml:space="preserve" text-anchor="start" x="408" y="-74.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
</g>
<g id="edge2" class="edge">
<title>hosts:e&#45;&gt;contracts:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M474.25,-996.59C771.99,-996.59 809.9,-774.08 1103.33,-770.38"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1103.1,-772.48 1109.09,-770.35 1103.07,-768.28 1103.1,-772.48"/>
</g>
<g id="node3" class="node">
<title>networks</title>
<polygon fill="#f1efe8" stroke="none" points="660.25,-709.71 539.25,-709.71 539.25,-475.71 660.25,-475.71 660.25,-709.71"/>
<polygon fill="#f1efe8" stroke="none" points="539.25,-475.71 539.25,-709.71 660.25,-709.71 660.25,-475.71 539.25,-475.71"/>
<g id="a_node3_131"><a data-target="networks" tabindex="0" role="link"><title>networks</title>
<polygon fill="#d3d1c7" stroke="none" points="539.25,-690.46 539.25,-709.71 660.25,-709.71 660.25,-690.46 539.25,-690.46"/>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-690.46 539.25,-709.71 660.25,-709.71 660.25,-690.46 539.25,-690.46"/>
<text xml:space="preserve" text-anchor="start" x="578.75" y="-697.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">networks</text>
</a>
</g>
<g id="a_node3_132"><a data-target="networks-dhcppool" tabindex="0" role="link"><title>networks.dhcpPool</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-671.21 539.25,-690.46 615.5,-690.46 615.5,-671.21 539.25,-671.21"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-678.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">dhcpPool</text>
</a>
</g>
<g id="a_node3_133"><a data-target="networks-dhcppool" tabindex="0" role="link"><title>networks.dhcpPool</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-671.21 615.5,-690.46 660.25,-690.46 660.25,-671.21 615.5,-671.21"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-678.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node3_134"><a data-target="networks-dhcppool-end" tabindex="0" role="link"><title>networks.dhcpPool.end</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-651.96 539.25,-671.21 615.5,-671.21 615.5,-651.96 539.25,-651.96"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-658.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">dhcpPool.end</text>
</a>
</g>
<g id="a_node3_135"><a data-target="networks-dhcppool-end" tabindex="0" role="link"><title>networks.dhcpPool.end</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-651.96 615.5,-671.21 660.25,-671.21 660.25,-651.96 615.5,-651.96"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-658.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_136"><a data-target="networks-dhcppool-start" tabindex="0" role="link"><title>networks.dhcpPool.start</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-632.71 539.25,-651.96 615.5,-651.96 615.5,-632.71 539.25,-632.71"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-639.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">dhcpPool.start</text>
</a>
</g>
<g id="a_node3_137"><a data-target="networks-dhcppool-start" tabindex="0" role="link"><title>networks.dhcpPool.start</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-632.71 615.5,-651.96 660.25,-651.96 660.25,-632.71 615.5,-632.71"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-639.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_138"><a data-target="networks-dhcpserver" tabindex="0" role="link"><title>networks.dhcpServer</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-611.96 539.25,-632.71 615.5,-632.71 615.5,-611.96 539.25,-611.96"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-619.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">dhcpServer</text>
</a>
</g>
<g id="a_node3_139"><a data-target="networks-dhcpserver" tabindex="0" role="link"><title>networks.dhcpServer</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-611.96 615.5,-632.71 660.25,-632.71 660.25,-611.96 615.5,-611.96"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-618.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ hosts</text>
</a>
</g>
<g id="a_node3_140"><a data-target="networks-ipv4" tabindex="0" role="link"><title>networks.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-592.71 539.25,-611.96 615.5,-611.96 615.5,-592.71 539.25,-592.71"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-599.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv4</text>
</a>
</g>
<g id="a_node3_141"><a data-target="networks-ipv4" tabindex="0" role="link"><title>networks.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-592.71 615.5,-611.96 660.25,-611.96 660.25,-592.71 615.5,-592.71"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-599.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_142"><a data-target="networks-ipv6" tabindex="0" role="link"><title>networks.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-573.46 539.25,-592.71 615.5,-592.71 615.5,-573.46 539.25,-573.46"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-580.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6</text>
</a>
</g>
<g id="a_node3_143"><a data-target="networks-ipv6" tabindex="0" role="link"><title>networks.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-573.46 615.5,-592.71 660.25,-592.71 660.25,-573.46 615.5,-573.46"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-580.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_144"><a data-target="networks-ipv6subnetid" tabindex="0" role="link"><title>networks.ipv6SubnetId</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-554.21 539.25,-573.46 615.5,-573.46 615.5,-554.21 539.25,-554.21"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-561.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6SubnetId</text>
</a>
</g>
<g id="a_node3_145"><a data-target="networks-ipv6subnetid" tabindex="0" role="link"><title>networks.ipv6SubnetId</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-554.21 615.5,-573.46 660.25,-573.46 660.25,-554.21 615.5,-554.21"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-561.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node3_146"><a data-target="networks-name" tabindex="0" role="link"><title>networks.name</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-534.96 539.25,-554.21 615.5,-554.21 615.5,-534.96 539.25,-534.96"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-541.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">name</text>
</a>
</g>
<g id="a_node3_147"><a data-target="networks-name" tabindex="0" role="link"><title>networks.name</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-534.96 615.5,-554.21 660.25,-554.21 660.25,-534.96 615.5,-534.96"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-541.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_148"><a data-target="networks-note" tabindex="0" role="link"><title>networks.note</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-515.71 539.25,-534.96 615.5,-534.96 615.5,-515.71 539.25,-515.71"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-522.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node3_149"><a data-target="networks-note" tabindex="0" role="link"><title>networks.note</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-515.71 615.5,-534.96 660.25,-534.96 660.25,-515.71 615.5,-515.71"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-522.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node3_150"><a data-target="networks-site" tabindex="0" role="link"><title>networks.site</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-494.96 539.25,-515.71 615.5,-515.71 615.5,-494.96 539.25,-494.96"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-502.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">site</text>
</a>
</g>
<g id="a_node3_151"><a data-target="networks-site" tabindex="0" role="link"><title>networks.site</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-494.96 615.5,-515.71 660.25,-515.71 660.25,-494.96 615.5,-494.96"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-501.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ sites</text>
</a>
</g>
<g id="a_node3_152"><a data-target="networks-vlan" tabindex="0" role="link"><title>networks.vlan</title>
<polygon fill="none" stroke="#b4b2a9" points="539.25,-475.71 539.25,-494.96 615.5,-494.96 615.5,-475.71 539.25,-475.71"/>
<text xml:space="preserve" text-anchor="start" x="543.25" y="-482.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">vlan</text>
</a>
</g>
<g id="a_node3_153"><a data-target="networks-vlan" tabindex="0" role="link"><title>networks.vlan</title>
<polygon fill="none" stroke="#b4b2a9" points="615.5,-475.71 615.5,-494.96 660.25,-494.96 660.25,-475.71 615.5,-475.71"/>
<text xml:space="preserve" text-anchor="start" x="619.5" y="-482.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
</g>
<g id="edge3" class="edge">
<title>hosts:e&#45;&gt;networks:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M474.25,-647.09C508.76,-647.09 503.13,-692.51 531.69,-699.25"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="531.4,-701.34 537.6,-699.9 531.86,-697.16 531.4,-701.34"/>
</g>
<g id="node5" class="node">
<title>owners</title>
<polygon fill="#f1efe8" stroke="none" points="635.88,-384.21 563.62,-384.21 563.62,-307.21 635.88,-307.21 635.88,-384.21"/>
<polygon fill="#f1efe8" stroke="none" points="563.62,-307.21 563.62,-384.21 635.88,-384.21 635.88,-307.21 563.62,-307.21"/>
<g id="a_node5_154"><a data-target="owners" tabindex="0" role="link"><title>owners</title>
<polygon fill="#d3d1c7" stroke="none" points="563.62,-364.96 563.62,-384.21 635.88,-384.21 635.88,-364.96 563.62,-364.96"/>
<polygon fill="none" stroke="#b4b2a9" points="563.62,-364.96 563.62,-384.21 635.88,-384.21 635.88,-364.96 563.62,-364.96"/>
<text xml:space="preserve" text-anchor="start" x="582.88" y="-371.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">owners</text>
</a>
</g>
<g id="a_node5_155"><a data-target="owners-contact" tabindex="0" role="link"><title>owners.contact</title>
<polygon fill="none" stroke="#b4b2a9" points="563.62,-345.71 563.62,-364.96 603.88,-364.96 603.88,-345.71 563.62,-345.71"/>
<text xml:space="preserve" text-anchor="start" x="567.62" y="-352.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">contact</text>
</a>
</g>
<g id="a_node5_156"><a data-target="owners-contact" tabindex="0" role="link"><title>owners.contact</title>
<polygon fill="none" stroke="#b4b2a9" points="603.88,-345.71 603.88,-364.96 635.88,-364.96 635.88,-345.71 603.88,-345.71"/>
<text xml:space="preserve" text-anchor="start" x="607.88" y="-352.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node5_157"><a data-target="owners-name" tabindex="0" role="link"><title>owners.name</title>
<polygon fill="none" stroke="#b4b2a9" points="563.62,-326.46 563.62,-345.71 603.88,-345.71 603.88,-326.46 563.62,-326.46"/>
<text xml:space="preserve" text-anchor="start" x="567.62" y="-333.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">name</text>
</a>
</g>
<g id="a_node5_158"><a data-target="owners-name" tabindex="0" role="link"><title>owners.name</title>
<polygon fill="none" stroke="#b4b2a9" points="603.88,-326.46 603.88,-345.71 635.88,-345.71 635.88,-326.46 603.88,-326.46"/>
<text xml:space="preserve" text-anchor="start" x="607.88" y="-333.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node5_159"><a data-target="owners-note" tabindex="0" role="link"><title>owners.note</title>
<polygon fill="none" stroke="#b4b2a9" points="563.62,-307.21 563.62,-326.46 603.88,-326.46 603.88,-307.21 563.62,-307.21"/>
<text xml:space="preserve" text-anchor="start" x="567.62" y="-314.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node5_160"><a data-target="owners-note" tabindex="0" role="link"><title>owners.note</title>
<polygon fill="none" stroke="#b4b2a9" points="603.88,-307.21 603.88,-326.46 635.88,-326.46 635.88,-307.21 603.88,-307.21"/>
<text xml:space="preserve" text-anchor="start" x="607.88" y="-314.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
</g>
<g id="edge4" class="edge">
<title>hosts:e&#45;&gt;owners:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M474.25,-373.09C510.92,-373.09 521.91,-374.39 555.17,-374.57"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="554.95,-376.67 560.96,-374.58 554.97,-372.47 554.95,-376.67"/>
</g>
<g id="node8" class="node">
<title>sites</title>
<polygon fill="#f1efe8" stroke="none" points="828.25,-515.59 725.25,-515.59 725.25,-377.84 828.25,-377.84 828.25,-515.59"/>
<polygon fill="#f1efe8" stroke="none" points="725.25,-377.84 725.25,-515.59 828.25,-515.59 828.25,-377.84 725.25,-377.84"/>
<g id="a_node8_161"><a data-target="sites" tabindex="0" role="link"><title>sites</title>
<polygon fill="#d3d1c7" stroke="none" points="725.25,-496.34 725.25,-515.59 828.25,-515.59 828.25,-496.34 725.25,-496.34"/>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-496.34 725.25,-515.59 828.25,-515.59 828.25,-496.34 725.25,-496.34"/>
<text xml:space="preserve" text-anchor="start" x="765.88" y="-503.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">sites</text>
</a>
</g>
<g id="a_node8_162"><a data-target="sites-city" tabindex="0" role="link"><title>sites.city</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-477.09 725.25,-496.34 767.75,-496.34 767.75,-477.09 725.25,-477.09"/>
<text xml:space="preserve" text-anchor="start" x="729.25" y="-483.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">city</text>
</a>
</g>
<g id="a_node8_163"><a data-target="sites-city" tabindex="0" role="link"><title>sites.city</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-477.09 767.75,-496.34 828.25,-496.34 828.25,-477.09 767.75,-477.09"/>
<text xml:space="preserve" text-anchor="start" x="771.75" y="-484.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node8_164"><a data-target="sites-ipv6ula" tabindex="0" role="link"><title>sites.ipv6Ula</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-457.84 725.25,-477.09 767.75,-477.09 767.75,-457.84 725.25,-457.84"/>
<text xml:space="preserve" text-anchor="start" x="729.25" y="-464.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6Ula</text>
</a>
</g>
<g id="a_node8_165"><a data-target="sites-ipv6ula" tabindex="0" role="link"><title>sites.ipv6Ula</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-457.84 767.75,-477.09 828.25,-477.09 828.25,-457.84 767.75,-457.84"/>
<text xml:space="preserve" text-anchor="start" x="771.75" y="-464.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node8_166"><a data-target="sites-kind" tabindex="0" role="link"><title>sites.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-438.59 725.25,-457.84 767.75,-457.84 767.75,-438.59 725.25,-438.59"/>
<text xml:space="preserve" text-anchor="start" x="729.25" y="-445.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">kind</text>
</a>
</g>
<g id="a_node8_167"><a data-target="sites-kind" tabindex="0" role="link"><title>sites.kind</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-438.59 767.75,-457.84 828.25,-457.84 828.25,-438.59 767.75,-438.59"/>
<text xml:space="preserve" text-anchor="start" x="771.75" y="-445.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node8_168"><a data-target="sites-note" tabindex="0" role="link"><title>sites.note</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-419.34 725.25,-438.59 767.75,-438.59 767.75,-419.34 725.25,-419.34"/>
<text xml:space="preserve" text-anchor="start" x="729.25" y="-426.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node8_169"><a data-target="sites-note" tabindex="0" role="link"><title>sites.note</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-419.34 767.75,-438.59 828.25,-438.59 828.25,-419.34 767.75,-419.34"/>
<text xml:space="preserve" text-anchor="start" x="771.75" y="-426.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node8_170"><a data-target="sites-provider" tabindex="0" role="link"><title>sites.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-398.59 725.25,-419.34 767.75,-419.34 767.75,-398.59 725.25,-398.59"/>
<text xml:space="preserve" text-anchor="start" x="729.25" y="-406.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">provider</text>
</a>
</g>
<g id="a_node8_171"><a data-target="sites-provider" tabindex="0" role="link"><title>sites.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-398.59 767.75,-419.34 828.25,-419.34 828.25,-398.59 767.75,-398.59"/>
<text xml:space="preserve" text-anchor="start" x="771.75" y="-405.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ providers</text>
</a>
</g>
<g id="a_node8_172"><a data-target="sites-uplinks" tabindex="0" role="link"><title>sites.uplinks</title>
<polygon fill="none" stroke="#b4b2a9" points="725.25,-377.84 725.25,-398.59 767.75,-398.59 767.75,-377.84 725.25,-377.84"/>
<text xml:space="preserve" text-anchor="start" x="729.25" y="-385.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">uplinks</text>
</a>
</g>
<g id="a_node8_173"><a data-target="sites-uplinks" tabindex="0" role="link"><title>sites.uplinks</title>
<polygon fill="none" stroke="#b4b2a9" points="767.75,-377.84 767.75,-398.59 828.25,-398.59 828.25,-377.84 767.75,-377.84"/>
<text xml:space="preserve" text-anchor="start" x="771.75" y="-384.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ uplinks]</text>
</a>
</g>
</g>
<g id="edge5" class="edge">
<title>hosts:e&#45;&gt;sites:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M474.25,-272.34C557.62,-272.34 596.48,-243 660.25,-296.71 732.7,-357.73 633.58,-498.01 717.71,-505.64"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="717.5,-507.73 723.59,-505.89 717.68,-503.53 717.5,-507.73"/>
</g>
<g id="edge6" class="edge">
<title>networks:e&#45;&gt;hosts:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M661.25,-622.34C700.09,-622.34 675.03,-673.8 660.25,-709.71 630.83,-781.22 579.06,-768.43 539.25,-834.71 492.2,-913.04 564.06,-1029.27 481.58,-1035.57"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="481.83,-1033.46 475.91,-1035.78 481.99,-1037.66 481.83,-1033.46"/>
</g>
<g id="edge7" class="edge">
<title>networks:e&#45;&gt;sites:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M660.25,-505.34C686.43,-505.34 694.82,-505.85 717.66,-505.95"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="717.58,-508.05 723.59,-505.96 717.59,-503.85 717.58,-508.05"/>
</g>
<g id="node4" class="node">
<title>overlays</title>
<polygon fill="#f1efe8" stroke="none" points="125.88,-1460.46 48.38,-1460.46 48.38,-1344.96 125.88,-1344.96 125.88,-1460.46"/>
<polygon fill="#f1efe8" stroke="none" points="48.38,-1344.96 48.38,-1460.46 125.88,-1460.46 125.88,-1344.96 48.38,-1344.96"/>
<g id="a_node4_174"><a data-target="overlays" tabindex="0" role="link"><title>overlays</title>
<polygon fill="#d3d1c7" stroke="none" points="48.38,-1441.21 48.38,-1460.46 125.88,-1460.46 125.88,-1441.21 48.38,-1441.21"/>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1441.21 48.38,-1460.46 125.88,-1460.46 125.88,-1441.21 48.38,-1441.21"/>
<text xml:space="preserve" text-anchor="start" x="67.62" y="-1447.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">overlays</text>
</a>
</g>
<g id="a_node4_175"><a data-target="overlays-ipv4" tabindex="0" role="link"><title>overlays.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1421.96 48.38,-1441.21 93.88,-1441.21 93.88,-1421.96 48.38,-1421.96"/>
<text xml:space="preserve" text-anchor="start" x="52.38" y="-1428.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">ipv4</text>
</a>
</g>
<g id="a_node4_176"><a data-target="overlays-ipv4" tabindex="0" role="link"><title>overlays.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="93.88,-1421.96 93.88,-1441.21 125.88,-1441.21 125.88,-1421.96 93.88,-1421.96"/>
<text xml:space="preserve" text-anchor="start" x="97.88" y="-1428.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node4_177"><a data-target="overlays-ipv6" tabindex="0" role="link"><title>overlays.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1402.71 48.38,-1421.96 93.88,-1421.96 93.88,-1402.71 48.38,-1402.71"/>
<text xml:space="preserve" text-anchor="start" x="52.38" y="-1409.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6</text>
</a>
</g>
<g id="a_node4_178"><a data-target="overlays-ipv6" tabindex="0" role="link"><title>overlays.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="93.88,-1402.71 93.88,-1421.96 125.88,-1421.96 125.88,-1402.71 93.88,-1402.71"/>
<text xml:space="preserve" text-anchor="start" x="97.88" y="-1409.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node4_179"><a data-target="overlays-name" tabindex="0" role="link"><title>overlays.name</title>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1383.46 48.38,-1402.71 93.88,-1402.71 93.88,-1383.46 48.38,-1383.46"/>
<text xml:space="preserve" text-anchor="start" x="52.38" y="-1390.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">name</text>
</a>
</g>
<g id="a_node4_180"><a data-target="overlays-name" tabindex="0" role="link"><title>overlays.name</title>
<polygon fill="none" stroke="#b4b2a9" points="93.88,-1383.46 93.88,-1402.71 125.88,-1402.71 125.88,-1383.46 93.88,-1383.46"/>
<text xml:space="preserve" text-anchor="start" x="97.88" y="-1390.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node4_181"><a data-target="overlays-note" tabindex="0" role="link"><title>overlays.note</title>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1364.21 48.38,-1383.46 93.88,-1383.46 93.88,-1364.21 48.38,-1364.21"/>
<text xml:space="preserve" text-anchor="start" x="52.38" y="-1371.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node4_182"><a data-target="overlays-note" tabindex="0" role="link"><title>overlays.note</title>
<polygon fill="none" stroke="#b4b2a9" points="93.88,-1364.21 93.88,-1383.46 125.88,-1383.46 125.88,-1364.21 93.88,-1364.21"/>
<text xml:space="preserve" text-anchor="start" x="97.88" y="-1371.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node4_183"><a data-target="overlays-software" tabindex="0" role="link"><title>overlays.software</title>
<polygon fill="none" stroke="#b4b2a9" points="48.38,-1344.96 48.38,-1364.21 93.88,-1364.21 93.88,-1344.96 48.38,-1344.96"/>
<text xml:space="preserve" text-anchor="start" x="52.38" y="-1351.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">software</text>
</a>
</g>
<g id="a_node4_184"><a data-target="overlays-software" tabindex="0" role="link"><title>overlays.software</title>
<polygon fill="none" stroke="#b4b2a9" points="93.88,-1344.96 93.88,-1364.21 125.88,-1364.21 125.88,-1344.96 93.88,-1344.96"/>
<text xml:space="preserve" text-anchor="start" x="97.88" y="-1351.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
</g>
<g id="node7" class="node">
<title>services</title>
<polygon fill="#f1efe8" stroke="none" points="174.25,-1322.71 0,-1322.71 0,-734.71 174.25,-734.71 174.25,-1322.71"/>
<polygon fill="#f1efe8" stroke="none" points="0,-734.71 0,-1322.71 174.25,-1322.71 174.25,-734.71 0,-734.71"/>
<g id="a_node7_185"><a data-target="services" tabindex="0" role="link"><title>services</title>
<polygon fill="#d3d1c7" stroke="none" points="0,-1303.46 0,-1322.71 174.25,-1322.71 174.25,-1303.46 0,-1303.46"/>
<polygon fill="none" stroke="#b4b2a9" points="0,-1303.46 0,-1322.71 174.25,-1322.71 174.25,-1303.46 0,-1303.46"/>
<text xml:space="preserve" text-anchor="start" x="68" y="-1310.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">services</text>
</a>
</g>
<g id="a_node7_186"><a data-target="services-backup" tabindex="0" role="link"><title>services.backup</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1284.21 0,-1303.46 107,-1303.46 107,-1284.21 0,-1284.21"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1291.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup</text>
</a>
</g>
<g id="a_node7_187"><a data-target="services-backup" tabindex="0" role="link"><title>services.backup</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1284.21 107,-1303.46 174.25,-1303.46 174.25,-1284.21 107,-1284.21"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1291.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[object]</text>
</a>
</g>
<g id="a_node7_188"><a data-target="services-backup-interval" tabindex="0" role="link"><title>services.backup[].interval</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1264.96 0,-1284.21 107,-1284.21 107,-1264.96 0,-1264.96"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1271.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].interval</text>
</a>
</g>
<g id="a_node7_189"><a data-target="services-backup-interval" tabindex="0" role="link"><title>services.backup[].interval</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1264.96 107,-1284.21 174.25,-1284.21 174.25,-1264.96 107,-1264.96"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1271.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node7_190"><a data-target="services-backup-keep" tabindex="0" role="link"><title>services.backup[].keep</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1245.71 0,-1264.96 107,-1264.96 107,-1245.71 0,-1245.71"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1252.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep</text>
</a>
</g>
<g id="a_node7_191"><a data-target="services-backup-keep" tabindex="0" role="link"><title>services.backup[].keep</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1245.71 107,-1264.96 174.25,-1264.96 174.25,-1245.71 107,-1245.71"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1252.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node7_192"><a data-target="services-backup-keep-all" tabindex="0" role="link"><title>services.backup[].keep.all</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1226.46 0,-1245.71 107,-1245.71 107,-1226.46 0,-1226.46"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1233.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep.all</text>
</a>
</g>
<g id="a_node7_193"><a data-target="services-backup-keep-all" tabindex="0" role="link"><title>services.backup[].keep.all</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1226.46 107,-1245.71 174.25,-1245.71 174.25,-1226.46 107,-1226.46"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1233.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node7_194"><a data-target="services-backup-keep-daily" tabindex="0" role="link"><title>services.backup[].keep.daily</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1207.21 0,-1226.46 107,-1226.46 107,-1207.21 0,-1207.21"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1214.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep.daily</text>
</a>
</g>
<g id="a_node7_195"><a data-target="services-backup-keep-daily" tabindex="0" role="link"><title>services.backup[].keep.daily</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1207.21 107,-1226.46 174.25,-1226.46 174.25,-1207.21 107,-1207.21"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1214.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node7_196"><a data-target="services-backup-keep-last" tabindex="0" role="link"><title>services.backup[].keep.last</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1187.96 0,-1207.21 107,-1207.21 107,-1187.96 0,-1187.96"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1194.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep.last</text>
</a>
</g>
<g id="a_node7_197"><a data-target="services-backup-keep-last" tabindex="0" role="link"><title>services.backup[].keep.last</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1187.96 107,-1207.21 174.25,-1207.21 174.25,-1187.96 107,-1187.96"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1194.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node7_198"><a data-target="services-backup-keep-monthly" tabindex="0" role="link"><title>services.backup[].keep.monthly</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1168.71 0,-1187.96 107,-1187.96 107,-1168.71 0,-1168.71"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1175.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep.monthly</text>
</a>
</g>
<g id="a_node7_199"><a data-target="services-backup-keep-monthly" tabindex="0" role="link"><title>services.backup[].keep.monthly</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1168.71 107,-1187.96 174.25,-1187.96 174.25,-1168.71 107,-1168.71"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1175.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node7_200"><a data-target="services-backup-keep-weekly" tabindex="0" role="link"><title>services.backup[].keep.weekly</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1149.46 0,-1168.71 107,-1168.71 107,-1149.46 0,-1149.46"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1156.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].keep.weekly</text>
</a>
</g>
<g id="a_node7_201"><a data-target="services-backup-keep-weekly" tabindex="0" role="link"><title>services.backup[].keep.weekly</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1149.46 107,-1168.71 174.25,-1168.71 174.25,-1149.46 107,-1149.46"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1156.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node7_202"><a data-target="services-backup-method" tabindex="0" role="link"><title>services.backup[].method</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1130.21 0,-1149.46 107,-1149.46 107,-1130.21 0,-1130.21"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1136.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">backup[].method</text>
</a>
</g>
<g id="a_node7_203"><a data-target="services-backup-method" tabindex="0" role="link"><title>services.backup[].method</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1130.21 107,-1149.46 174.25,-1149.46 174.25,-1130.21 107,-1130.21"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1137.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node7_204"><a data-target="services-backup-note" tabindex="0" role="link"><title>services.backup[].note</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1110.96 0,-1130.21 107,-1130.21 107,-1110.96 0,-1110.96"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1117.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].note</text>
</a>
</g>
<g id="a_node7_205"><a data-target="services-backup-note" tabindex="0" role="link"><title>services.backup[].note</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1110.96 107,-1130.21 174.25,-1130.21 174.25,-1110.96 107,-1110.96"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1117.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_206"><a data-target="services-backup-to" tabindex="0" role="link"><title>services.backup[].to</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1090.21 0,-1110.96 107,-1110.96 107,-1090.21 0,-1090.21"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1097.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">backup[].to</text>
</a>
</g>
<g id="a_node7_207"><a data-target="services-backup-to" tabindex="0" role="link"><title>services.backup[].to</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1090.21 107,-1110.96 174.25,-1110.96 174.25,-1090.21 107,-1090.21"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1097.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ services</text>
</a>
</g>
<g id="a_node7_208"><a data-target="services-contracts" tabindex="0" role="link"><title>services.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1069.46 0,-1090.21 107,-1090.21 107,-1069.46 0,-1069.46"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1077.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">contracts</text>
</a>
</g>
<g id="a_node7_209"><a data-target="services-contracts" tabindex="0" role="link"><title>services.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1069.46 107,-1090.21 174.25,-1090.21 174.25,-1069.46 107,-1069.46"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1076.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ contracts]</text>
</a>
</g>
<g id="a_node7_210"><a data-target="services-criticality" tabindex="0" role="link"><title>services.criticality</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1050.21 0,-1069.46 107,-1069.46 107,-1050.21 0,-1050.21"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1057.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">criticality</text>
</a>
</g>
<g id="a_node7_211"><a data-target="services-criticality" tabindex="0" role="link"><title>services.criticality</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1050.21 107,-1069.46 174.25,-1069.46 174.25,-1050.21 107,-1050.21"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1057.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node7_212"><a data-target="services-data" tabindex="0" role="link"><title>services.data</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1030.96 0,-1050.21 107,-1050.21 107,-1030.96 0,-1030.96"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1037.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">data</text>
</a>
</g>
<g id="a_node7_213"><a data-target="services-data" tabindex="0" role="link"><title>services.data</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1030.96 107,-1050.21 174.25,-1050.21 174.25,-1030.96 107,-1030.96"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1037.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node7_214"><a data-target="services-dependson" tabindex="0" role="link"><title>services.dependsOn</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-1010.21 0,-1030.96 107,-1030.96 107,-1010.21 0,-1010.21"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-1017.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">dependsOn</text>
</a>
</g>
<g id="a_node7_215"><a data-target="services-dependson" tabindex="0" role="link"><title>services.dependsOn</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-1010.21 107,-1030.96 174.25,-1030.96 174.25,-1010.21 107,-1010.21"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-1017.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ services]</text>
</a>
</g>
<g id="a_node7_216"><a data-target="services-endpoints" tabindex="0" role="link"><title>services.endpoints</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-990.96 0,-1010.21 107,-1010.21 107,-990.96 0,-990.96"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-997.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">endpoints</text>
</a>
</g>
<g id="a_node7_217"><a data-target="services-endpoints" tabindex="0" role="link"><title>services.endpoints</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-990.96 107,-1010.21 174.25,-1010.21 174.25,-990.96 107,-990.96"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-997.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[object]</text>
</a>
</g>
<g id="a_node7_218"><a data-target="services-endpoints-exposure" tabindex="0" role="link"><title>services.endpoints[].exposure</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-971.71 0,-990.96 107,-990.96 107,-971.71 0,-971.71"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-978.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">endpoints[].exposure</text>
</a>
</g>
<g id="a_node7_219"><a data-target="services-endpoints-exposure" tabindex="0" role="link"><title>services.endpoints[].exposure</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-971.71 107,-990.96 174.25,-990.96 174.25,-971.71 107,-971.71"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-978.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node7_220"><a data-target="services-endpoints-fqdn" tabindex="0" role="link"><title>services.endpoints[].fqdn</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-952.46 0,-971.71 107,-971.71 107,-952.46 0,-952.46"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-959.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">endpoints[].fqdn</text>
</a>
</g>
<g id="a_node7_221"><a data-target="services-endpoints-fqdn" tabindex="0" role="link"><title>services.endpoints[].fqdn</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-952.46 107,-971.71 174.25,-971.71 174.25,-952.46 107,-952.46"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-959.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_222"><a data-target="services-endpoints-note" tabindex="0" role="link"><title>services.endpoints[].note</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-933.21 0,-952.46 107,-952.46 107,-933.21 0,-933.21"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-940.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">endpoints[].note</text>
</a>
</g>
<g id="a_node7_223"><a data-target="services-endpoints-note" tabindex="0" role="link"><title>services.endpoints[].note</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-933.21 107,-952.46 174.25,-952.46 174.25,-933.21 107,-933.21"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-940.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_224"><a data-target="services-endpoints-port" tabindex="0" role="link"><title>services.endpoints[].port</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-913.96 0,-933.21 107,-933.21 107,-913.96 0,-913.96"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-920.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">endpoints[].port</text>
</a>
</g>
<g id="a_node7_225"><a data-target="services-endpoints-port" tabindex="0" role="link"><title>services.endpoints[].port</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-913.96 107,-933.21 174.25,-933.21 174.25,-913.96 107,-913.96"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-920.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node7_226"><a data-target="services-endpoints-via" tabindex="0" role="link"><title>services.endpoints[].via</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-893.21 0,-913.96 107,-913.96 107,-893.21 0,-893.21"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-900.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">endpoints[].via</text>
</a>
</g>
<g id="a_node7_227"><a data-target="services-endpoints-via" tabindex="0" role="link"><title>services.endpoints[].via</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-893.21 107,-913.96 174.25,-913.96 174.25,-893.21 107,-893.21"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-900.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ services</text>
</a>
</g>
<g id="a_node7_228"><a data-target="services-hosts" tabindex="0" role="link"><title>services.hosts</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-872.46 0,-893.21 107,-893.21 107,-872.46 0,-872.46"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-880.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">hosts</text>
</a>
</g>
<g id="a_node7_229"><a data-target="services-hosts" tabindex="0" role="link"><title>services.hosts</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-872.46 107,-893.21 174.25,-893.21 174.25,-872.46 107,-872.46"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-879.46" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ hosts]</text>
</a>
</g>
<g id="a_node7_230"><a data-target="services-name" tabindex="0" role="link"><title>services.name</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-853.21 0,-872.46 107,-872.46 107,-853.21 0,-853.21"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-859.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">name</text>
</a>
</g>
<g id="a_node7_231"><a data-target="services-name" tabindex="0" role="link"><title>services.name</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-853.21 107,-872.46 174.25,-872.46 174.25,-853.21 107,-853.21"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-860.21" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_232"><a data-target="services-note" tabindex="0" role="link"><title>services.note</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-833.96 0,-853.21 107,-853.21 107,-833.96 0,-833.96"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-840.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node7_233"><a data-target="services-note" tabindex="0" role="link"><title>services.note</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-833.96 107,-853.21 174.25,-853.21 174.25,-833.96 107,-833.96"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-840.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_234"><a data-target="services-package" tabindex="0" role="link"><title>services.package</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-814.71 0,-833.96 107,-833.96 107,-814.71 0,-814.71"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-821.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">package</text>
</a>
</g>
<g id="a_node7_235"><a data-target="services-package" tabindex="0" role="link"><title>services.package</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-814.71 107,-833.96 174.25,-833.96 174.25,-814.71 107,-814.71"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-821.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_236"><a data-target="services-provider" tabindex="0" role="link"><title>services.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-793.96 0,-814.71 107,-814.71 107,-793.96 0,-793.96"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-801.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">provider</text>
</a>
</g>
<g id="a_node7_237"><a data-target="services-provider" tabindex="0" role="link"><title>services.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-793.96 107,-814.71 174.25,-814.71 174.25,-793.96 107,-793.96"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-800.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ providers</text>
</a>
</g>
<g id="a_node7_238"><a data-target="services-software" tabindex="0" role="link"><title>services.software</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-774.71 0,-793.96 107,-793.96 107,-774.71 0,-774.71"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-781.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">software</text>
</a>
</g>
<g id="a_node7_239"><a data-target="services-software" tabindex="0" role="link"><title>services.software</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-774.71 107,-793.96 174.25,-793.96 174.25,-774.71 107,-774.71"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-781.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node7_240"><a data-target="services-uses" tabindex="0" role="link"><title>services.uses</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-753.96 0,-774.71 107,-774.71 107,-753.96 0,-753.96"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-761.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">uses</text>
</a>
</g>
<g id="a_node7_241"><a data-target="services-uses" tabindex="0" role="link"><title>services.uses</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-753.96 107,-774.71 174.25,-774.71 174.25,-753.96 107,-753.96"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-760.96" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ services]</text>
</a>
</g>
<g id="a_node7_242"><a data-target="services-version" tabindex="0" role="link"><title>services.version</title>
<polygon fill="none" stroke="#b4b2a9" points="0,-734.71 0,-753.96 107,-753.96 107,-734.71 0,-734.71"/>
<text xml:space="preserve" text-anchor="start" x="4" y="-741.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">version</text>
</a>
</g>
<g id="a_node7_243"><a data-target="services-version" tabindex="0" role="link"><title>services.version</title>
<polygon fill="none" stroke="#b4b2a9" points="107,-734.71 107,-753.96 174.25,-753.96 174.25,-734.71 107,-734.71"/>
<text xml:space="preserve" text-anchor="start" x="111" y="-741.71" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
</g>
<g id="edge8" class="edge">
<title>services:e&#45;&gt;contracts:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M174.25,-1079.84C362.92,-1079.84 410.08,-1079.71 598.75,-1079.71 598.75,-1079.71 598.75,-1079.71 777.75,-1079.71 826.18,-1079.71 1041.52,-795.19 1103.64,-771.86"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1103.69,-773.99 1109.12,-770.68 1102.82,-769.89 1103.69,-773.99"/>
</g>
<g id="edge9" class="edge">
<title>services:e&#45;&gt;hosts:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M174.25,-882.84C245.39,-882.84 171.29,-1024.69 231.66,-1035.22"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="231.44,-1037.31 237.59,-1035.7 231.78,-1033.12 231.44,-1037.31"/>
</g>
<g id="edge10" class="edge">
<title>services:e&#45;&gt;providers:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M174.25,-804.34C257.63,-804.34 179.62,-115 239.25,-56.71 353.75,55.2 438.65,-33.71 598.75,-33.71 598.75,-33.71 598.75,-33.71 970.5,-33.71 1099.67,-33.71 1152.66,-41.13 1243.75,-132.71 1302.57,-191.85 1227.62,-307.68 1301.16,-314.86"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1301,-316.96 1307.09,-315.14 1301.19,-312.76 1301,-316.96"/>
</g>
<g id="edge11" class="edge">
<title>sites:e&#45;&gt;providers:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M828.25,-408.96C924.92,-408.96 950.52,-426.3 1045.75,-409.71 1165.6,-388.83 1183.83,-318.19 1301.24,-315.3"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1301.11,-317.4 1307.09,-315.23 1301.06,-313.21 1301.11,-317.4"/>
</g>
<g id="node9" class="node">
<title>uplinks</title>
<polygon fill="#f1efe8" stroke="none" points="1045.75,-398.59 893.25,-398.59 893.25,-106.84 1045.75,-106.84 1045.75,-398.59"/>
<polygon fill="#f1efe8" stroke="none" points="893.25,-106.84 893.25,-398.59 1045.75,-398.59 1045.75,-106.84 893.25,-106.84"/>
<g id="a_node9_244"><a data-target="uplinks" tabindex="0" role="link"><title>uplinks</title>
<polygon fill="#d3d1c7" stroke="none" points="893.25,-379.34 893.25,-398.59 1045.75,-398.59 1045.75,-379.34 893.25,-379.34"/>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-379.34 893.25,-398.59 1045.75,-398.59 1045.75,-379.34 893.25,-379.34"/>
<text xml:space="preserve" text-anchor="start" x="952.25" y="-386.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">uplinks</text>
</a>
</g>
<g id="a_node9_245"><a data-target="uplinks-asn" tabindex="0" role="link"><title>uplinks.asn</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-360.09 893.25,-379.34 978.5,-379.34 978.5,-360.09 893.25,-360.09"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-367.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">asn</text>
</a>
</g>
<g id="a_node9_246"><a data-target="uplinks-asn" tabindex="0" role="link"><title>uplinks.asn</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-360.09 978.5,-379.34 1045.75,-379.34 1045.75,-360.09 978.5,-360.09"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-367.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node9_247"><a data-target="uplinks-bandwidth" tabindex="0" role="link"><title>uplinks.bandwidth</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-340.84 893.25,-360.09 978.5,-360.09 978.5,-340.84 893.25,-340.84"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-347.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">bandwidth</text>
</a>
</g>
<g id="a_node9_248"><a data-target="uplinks-bandwidth" tabindex="0" role="link"><title>uplinks.bandwidth</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-340.84 978.5,-360.09 1045.75,-360.09 1045.75,-340.84 978.5,-340.84"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-347.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">object</text>
</a>
</g>
<g id="a_node9_249"><a data-target="uplinks-bandwidth-down" tabindex="0" role="link"><title>uplinks.bandwidth.down</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-321.59 893.25,-340.84 978.5,-340.84 978.5,-321.59 893.25,-321.59"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-328.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">bandwidth.down</text>
</a>
</g>
<g id="a_node9_250"><a data-target="uplinks-bandwidth-down" tabindex="0" role="link"><title>uplinks.bandwidth.down</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-321.59 978.5,-340.84 1045.75,-340.84 1045.75,-321.59 978.5,-321.59"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-328.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node9_251"><a data-target="uplinks-bandwidth-up" tabindex="0" role="link"><title>uplinks.bandwidth.up</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-302.34 893.25,-321.59 978.5,-321.59 978.5,-302.34 893.25,-302.34"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-309.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-weight="bold" font-size="10.00" fill="#2c2c2a">bandwidth.up</text>
</a>
</g>
<g id="a_node9_252"><a data-target="uplinks-bandwidth-up" tabindex="0" role="link"><title>uplinks.bandwidth.up</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-302.34 978.5,-321.59 1045.75,-321.59 1045.75,-302.34 978.5,-302.34"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-309.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node9_253"><a data-target="uplinks-contracts" tabindex="0" role="link"><title>uplinks.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-281.59 893.25,-302.34 978.5,-302.34 978.5,-281.59 893.25,-281.59"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-289.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">contracts</text>
</a>
</g>
<g id="a_node9_254"><a data-target="uplinks-contracts" tabindex="0" role="link"><title>uplinks.contracts</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-281.59 978.5,-302.34 1045.75,-302.34 1045.75,-281.59 978.5,-281.59"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-288.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">[→ contracts]</text>
</a>
</g>
<g id="a_node9_255"><a data-target="uplinks-dyndnsname" tabindex="0" role="link"><title>uplinks.dyndnsName</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-262.34 893.25,-281.59 978.5,-281.59 978.5,-262.34 893.25,-262.34"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-269.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">dyndnsName</text>
</a>
</g>
<g id="a_node9_256"><a data-target="uplinks-dyndnsname" tabindex="0" role="link"><title>uplinks.dyndnsName</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-262.34 978.5,-281.59 1045.75,-281.59 1045.75,-262.34 978.5,-262.34"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-269.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node9_257"><a data-target="uplinks-ipv4" tabindex="0" role="link"><title>uplinks.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-243.09 893.25,-262.34 978.5,-262.34 978.5,-243.09 893.25,-243.09"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-250.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv4</text>
</a>
</g>
<g id="a_node9_258"><a data-target="uplinks-ipv4" tabindex="0" role="link"><title>uplinks.ipv4</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-243.09 978.5,-262.34 1045.75,-262.34 1045.75,-243.09 978.5,-243.09"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-250.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node9_259"><a data-target="uplinks-ipv4static" tabindex="0" role="link"><title>uplinks.ipv4Static</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-223.84 893.25,-243.09 978.5,-243.09 978.5,-223.84 893.25,-223.84"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-230.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv4Static</text>
</a>
</g>
<g id="a_node9_260"><a data-target="uplinks-ipv4static" tabindex="0" role="link"><title>uplinks.ipv4Static</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-223.84 978.5,-243.09 1045.75,-243.09 1045.75,-223.84 978.5,-223.84"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-230.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node9_261"><a data-target="uplinks-ipv6" tabindex="0" role="link"><title>uplinks.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-204.59 893.25,-223.84 978.5,-223.84 978.5,-204.59 893.25,-204.59"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-211.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6</text>
</a>
</g>
<g id="a_node9_262"><a data-target="uplinks-ipv6" tabindex="0" role="link"><title>uplinks.ipv6</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-204.59 978.5,-223.84 1045.75,-223.84 1045.75,-204.59 978.5,-204.59"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-211.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node9_263"><a data-target="uplinks-ipv6prefixlength" tabindex="0" role="link"><title>uplinks.ipv6PrefixLength</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-185.34 893.25,-204.59 978.5,-204.59 978.5,-185.34 893.25,-185.34"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-192.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6PrefixLength</text>
</a>
</g>
<g id="a_node9_264"><a data-target="uplinks-ipv6prefixlength" tabindex="0" role="link"><title>uplinks.ipv6PrefixLength</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-185.34 978.5,-204.59 1045.75,-204.59 1045.75,-185.34 978.5,-185.34"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-192.34" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">integer</text>
</a>
</g>
<g id="a_node9_265"><a data-target="uplinks-ipv6static" tabindex="0" role="link"><title>uplinks.ipv6Static</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-166.09 893.25,-185.34 978.5,-185.34 978.5,-166.09 893.25,-166.09"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-173.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">ipv6Static</text>
</a>
</g>
<g id="a_node9_266"><a data-target="uplinks-ipv6static" tabindex="0" role="link"><title>uplinks.ipv6Static</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-166.09 978.5,-185.34 1045.75,-185.34 1045.75,-166.09 978.5,-166.09"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-173.09" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">boolean</text>
</a>
</g>
<g id="a_node9_267"><a data-target="uplinks-medium" tabindex="0" role="link"><title>uplinks.medium</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-146.84 893.25,-166.09 978.5,-166.09 978.5,-146.84 893.25,-146.84"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-153.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">medium</text>
</a>
</g>
<g id="a_node9_268"><a data-target="uplinks-medium" tabindex="0" role="link"><title>uplinks.medium</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-146.84 978.5,-166.09 1045.75,-166.09 1045.75,-146.84 978.5,-146.84"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-153.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">enum</text>
</a>
</g>
<g id="a_node9_269"><a data-target="uplinks-note" tabindex="0" role="link"><title>uplinks.note</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-127.59 893.25,-146.84 978.5,-146.84 978.5,-127.59 893.25,-127.59"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-134.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">note</text>
</a>
</g>
<g id="a_node9_270"><a data-target="uplinks-note" tabindex="0" role="link"><title>uplinks.note</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-127.59 978.5,-146.84 1045.75,-146.84 1045.75,-127.59 978.5,-127.59"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-134.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">string</text>
</a>
</g>
<g id="a_node9_271"><a data-target="uplinks-provider" tabindex="0" role="link"><title>uplinks.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="893.25,-106.84 893.25,-127.59 978.5,-127.59 978.5,-106.84 893.25,-106.84"/>
<text xml:space="preserve" text-anchor="start" x="897.25" y="-114.59" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#2c2c2a">provider</text>
</a>
</g>
<g id="a_node9_272"><a data-target="uplinks-provider" tabindex="0" role="link"><title>uplinks.provider</title>
<polygon fill="none" stroke="#b4b2a9" points="978.5,-106.84 978.5,-127.59 1045.75,-127.59 1045.75,-106.84 978.5,-106.84"/>
<text xml:space="preserve" text-anchor="start" x="982.5" y="-113.84" font-family="Liberation Sans,Helvetica,Arial,sans-serif" font-size="10.00" fill="#5f5e5a">→ providers</text>
</a>
</g>
</g>
<g id="edge12" class="edge">
<title>sites:e&#45;&gt;uplinks:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M828.25,-388.21C854.43,-388.21 862.82,-388.83 885.66,-388.94"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="885.58,-391.04 891.59,-388.96 885.59,-386.84 885.58,-391.04"/>
</g>
<g id="edge13" class="edge">
<title>uplinks:e&#45;&gt;contracts:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M1045.75,-291.96C1257.7,-291.96 904.99,-758.73 1103.15,-770.12"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1103.03,-772.22 1109.09,-770.29 1103.15,-768.02 1103.03,-772.22"/>
</g>
<g id="edge14" class="edge">
<title>uplinks:e&#45;&gt;providers:h</title>
<path fill="none" stroke="#888780" stroke-width="1.1" d="M1045.75,-117.21C1189.49,-117.21 1163.43,-308.31 1301.2,-315.03"/>
<polygon fill="#888780" stroke="#888780" stroke-width="1.1" points="1301.04,-317.13 1307.09,-315.17 1301.14,-312.93 1301.04,-317.13"/>
</g>
</g>
</svg>
</figure>

A click on a section's head leads to its section below, a click on a field to its row in the field table; anywhere else the diagram opens enlarged. On its own: [inventory-schema.svg](site/en/assets/diagrams/inventory-schema.svg).

### Conventions

**Ids.** Entries are keyed by id: lower-case letters, digits and dashes, starting with a letter or digit (`grammi`, `realtox-dus`, `home-private`). A reference field holds such an id and must name an existing entry of the right section.

**Required and optional.** A field is optional unless the table says *required*. Optional fields left out are filled in by the derived view – with the default the table gives, otherwise `null` or `[]` – so a consumer never has to write `or`.

**Unknown fields are errors.** A typo (`critcality`) is reported with the list of the known fields, in the editor right away and in `nix flake check`.

**One direction.** Every relation is stored where it starts (`hosts.runsOn`, `services.dependsOn`, `hosts.contracts`); the reverse (`guests`, `neededBy`, `covers`) is derived.

**Formats.** Strings with a format are checked against it:

| Format | Example | Used by |
| --- | --- | --- |
| IPv4 address | `192.0.2.10` | `interfaces.<name>.ipv4.address`, `dhcpPool` |
| IPv4 prefix (no host bits) | `192.0.2.0/24` | `networks.ipv4` |
| IPv6 prefix | `2001:db8:1::/64` | `networks.ipv6` |
| ULA /48 (in `fd00::/8`) | `fd12:3456:789a::/48` | `sites.ipv6Ula` |
| MAC address, lower case | `52:54:00:12:34:56` | `interfaces.<name>.mac` |
| Link-local | `eui64`, `stable-privacy`, `random` or `fe80::1234` | `interfaces.<name>.linkLocal` |
| SSH public key without comment | `ssh-ed25519 AAAAC3Nz…` | `hosts.sshHostKeys` |
| Date | `2026-10-22` | `contracts.since`, `contracts.renews` |
| Domain name, lower case | `cloud.example.org` | `services.endpoints[].fqdn` |
| Interface name | `eno1`, `eno1.20`, `wlp2s0f0` | keys of `hosts.interfaces` |

**Money** is in whole cents (`899` = 8.99) – no floating point, no rounding.

**What the schema cannot say.** A JSON Schema checks one entry at a time. Everything between entries – references, cycles, addresses inside a prefix, a contract with the right provider – is checked by `inventory.nix` only; each section below lists those rules briefly, [Validation](#validation) has them all.

### owners

Who administers a device – whom to call and what may be changed.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="owners-contact"></span>`contact` | string |  | Who to talk to when this owner's devices are affected. |
| <span id="owners-name"></span>`name` | string | required | Display name. |
| <span id="owners-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |

```json
{
  "owners": {
    "lab": {
      "name": "Example lab",
      "contact": "admin@example.org"
    },
    "club": {
      "name": "Example hackerspace",
      "note": "Root on their hypervisor is root on our VM there."
    }
  }
}
```

Rule beyond the schema: every owner owns at least one host.

### providers

A company or club the lab depends on: an ISP, a hoster, a service bought from outside, the hackspace.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="providers-contact"></span>`contact` | string |  | How to reach them (support address, phone, ticket system). |
| <span id="providers-name"></span>`name` | string | required | Display name of the company or club. |
| <span id="providers-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="providers-url"></span>`url` | string |  | Website or customer portal. |

```json
{
  "providers": {
    "isp": {
      "name": "Example ISP",
      "url": "https://isp.example"
    },
    "hoster": {
      "name": "Example Hosting",
      "url": "https://hosting.example",
      "contact": "support@hosting.example"
    },
    "club": {
      "name": "Example hackerspace"
    },
    "mailco": {
      "name": "Example Mail"
    }
  }
}
```

Rule beyond the schema: something refers to every provider – a site, a line, a service or a contract.

### contracts

What is paid to a provider. A provider can have several; a host, line or service names the ones it is paid by.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="contracts-cost"></span>`cost` | object |  | What it costs. Leave it out until known - the contract is then listed in pending. |
| <span id="contracts-cost-amount"></span>`cost.amount` | integer ≥ 0 | required | Amount per period in cents (899 = 8.99) - whole numbers only. |
| <span id="contracts-cost-currency"></span>`cost.currency` | one of `EUR` `USD` `CHF` `GBP` | required | Currency of amount. Totals are kept per currency, never converted. |
| <span id="contracts-cost-duemonth"></span>`cost.dueMonth` | integer 1–12 |  | Only with period year, and required there: the month (1-12) the yearly amount is charged in. |
| <span id="contracts-cost-period"></span>`cost.period` | one of `month` `year` `once` | required | How often amount is charged. |
| <span id="contracts-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="contracts-notice"></span>`notice` | string |  | Notice period, as the contract words it. |
| <span id="contracts-product"></span>`product` | string |  | Product or plan name as the provider calls it. |
| <span id="contracts-provider"></span>`provider` | id from [providers](#providers-1) | required | Who the contract is with. |
| <span id="contracts-renews"></span>`renews` | string: a date like 2026-10-22 |  | Next date the contract renews or ends unless cancelled. |
| <span id="contracts-since"></span>`since` | string: a date like 2026-10-22 |  | Start of the contract. |

```json
{
  "contracts": {
    "fiber": {
      "provider": "isp",
      "product": "Fiber 600",
      "cost": {
        "amount": 4995,
        "currency": "EUR",
        "period": "month"
      },
      "since": "2024-05-01",
      "notice": "1 month"
    },
    "vps": {
      "provider": "hoster",
      "product": "VPS M",
      "cost": {
        "amount": 12000,
        "currency": "EUR",
        "period": "year",
        "dueMonth": 3
      },
      "since": "2025-03-01",
      "renews": "2027-03-01"
    },
    "vps-ipv4": {
      "provider": "hoster",
      "product": "Additional IPv4",
      "cost": {
        "amount": 150,
        "currency": "EUR",
        "period": "month"
      }
    },
    "mail": {
      "provider": "mailco",
      "cost": {
        "amount": 3000,
        "currency": "USD",
        "period": "year",
        "dueMonth": 11
      }
    }
  }
}
```

Rules beyond the schema: `cost.dueMonth` exactly with `period` `year`; `renews` not before `since`; a contract named by a host, line or service is with that one's provider (for a host: the provider of its site). A contract without `cost` is listed under `pending`, one nothing names under `gaps`.

### uplinks

An internet line. All fields are optional, so a line can be entered before its details are known.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="uplinks-asn"></span>`asn` | integer ≥ 1 |  | Autonomous system number of the provider's network, without the AS prefix. |
| <span id="uplinks-bandwidth"></span>`bandwidth` | object |  | Booked bandwidth in Mbit/s. |
| <span id="uplinks-bandwidth-down"></span>`bandwidth.down` | integer ≥ 1 | required | Downstream in Mbit/s. |
| <span id="uplinks-bandwidth-up"></span>`bandwidth.up` | integer ≥ 1 | required | Upstream in Mbit/s. |
| <span id="uplinks-contracts"></span>`contracts` | list of id from [contracts](#contracts-1), no duplicates |  | The contracts this is paid for by (a rented VM, its extra IPv4, a line, a plan). |
| <span id="uplinks-dyndnsname"></span>`dyndnsName` | string: a lower-case domain name like home-ip.example.org |  | DNS name kept on the line's current public addresses: A the IPv4, AAAA one address from the delegated prefix. Its parent is a zone of its own at the DNS provider (low minimum TTL), the name its first label. Only for a dynamic line. |
| <span id="uplinks-ipv4"></span>`ipv4` | one of `public` `cgnat` `none` |  | What the line gives for IPv4. |
| <span id="uplinks-ipv4static"></span>`ipv4Static` | boolean |  | Whether the public IPv4 address is fixed. Only meaningful with ipv4 = public. |
| <span id="uplinks-ipv6"></span>`ipv6` | boolean |  | Whether the line has native IPv6. |
| <span id="uplinks-ipv6prefixlength"></span>`ipv6PrefixLength` | integer 1–128 |  | Size of the IPv6 prefix the provider delegates (e.g. 56 for a /56). Only with ipv6. |
| <span id="uplinks-ipv6static"></span>`ipv6Static` | boolean |  | Whether the delegated IPv6 prefix is fixed. Only with ipv6. |
| <span id="uplinks-medium"></span>`medium` | one of `fiber` `dsl` `cable` `lte` `satellite` `datacenter` |  | Kind of line. |
| <span id="uplinks-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="uplinks-provider"></span>`provider` | id from [providers](#providers-1) |  | Internet provider (for a data centre: the hoster). |

```json
{
  "uplinks": {
    "home-fiber": {
      "provider": "isp",
      "contracts": [
        "fiber"
      ],
      "asn": 64496,
      "medium": "fiber",
      "bandwidth": {
        "down": 600,
        "up": 300
      },
      "ipv4": "public",
      "ipv4Static": false,
      "ipv6": true,
      "ipv6PrefixLength": 56,
      "ipv6Static": false
    },
    "home-lte": {
      "medium": "lte",
      "ipv4": "cgnat",
      "note": "Backup line, USB stick on the router."
    },
    "club-line": {
      "medium": "cable",
      "ipv4": "public",
      "ipv4Static": true,
      "ipv6": true
    },
    "dc": {
      "provider": "hoster",
      "asn": 64497,
      "medium": "datacenter",
      "ipv4": "public",
      "ipv4Static": true,
      "ipv6": true
    }
  }
}
```

Rules beyond the schema: `ipv6PrefixLength` and `ipv6Static` only with `ipv6`; every line is used by a site; `contracts` are with the line's `provider`.

### sites

A place where devices stand.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="sites-city"></span>`city` | string | required | City the site is in. |
| <span id="sites-ipv6ula"></span>`ipv6Ula` | string: a ULA /48 like fd12:3456:789a::/48 |  | Unique local IPv6 prefix of the site (RFC 4193, random 40 bits). Only where the lab runs the network; its networks take their /64 by ipv6SubnetId. |
| <span id="sites-kind"></span>`kind` | one of `residential` `hackerspace` `club` `datacenter` | required | Kind of place. club: a club's premises the lab connects to. |
| <span id="sites-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="sites-provider"></span>`provider` | id from [providers](#providers-1) |  | Who runs the place (hoster, club); empty for a home. |
| <span id="sites-uplinks"></span>`uplinks` | list of id from [uplinks](#uplinks-1), no duplicates | required | Internet lines of the site, the primary one first, backups after it. |

```json
{
  "sites": {
    "home": {
      "city": "Exampletown",
      "kind": "residential",
      "uplinks": [
        "home-fiber",
        "home-lte"
      ],
      "ipv6Ula": "fd12:3456:789a::/48"
    },
    "club": {
      "city": "Exampletown",
      "kind": "hackerspace",
      "provider": "club",
      "uplinks": [
        "club-line"
      ]
    },
    "dc": {
      "city": "Exampleburg",
      "kind": "datacenter",
      "provider": "hoster",
      "uplinks": [
        "dc"
      ]
    }
  }
}
```

Rules beyond the schema: at least one uplink, the primary first; something stands at every site. `ipv6Ula` only where the lab runs the network itself – random once (RFC 4193), never changed afterwards.

### networks

A layer-2 network with its IPv4 prefix.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="networks-dhcppool"></span>`dhcpPool` | object |  | Range the DHCP server hands out dynamically; static addresses must lie outside it. |
| <span id="networks-dhcppool-end"></span>`dhcpPool.end` | string: an IPv4 address | required | Last address of the pool. |
| <span id="networks-dhcppool-start"></span>`dhcpPool.start` | string: an IPv4 address | required | First address of the pool. |
| <span id="networks-dhcpserver"></span>`dhcpServer` | id from [hosts](#hosts-2) |  | The host serving DHCP for IPv4 here; it needs an interface in this network. |
| <span id="networks-ipv4"></span>`ipv4` | string: an IPv4 prefix like 192.0.2.0/24 |  | IPv4 prefix. |
| <span id="networks-ipv6"></span>`ipv6` | string: an IPv6 prefix like 2001:db8::/64 |  | IPv6 prefix, when it is fixed (static GUA). A ULA from the site's ipv6Ula is derived, not entered. |
| <span id="networks-ipv6subnetid"></span>`ipv6SubnetId` | integer 0–65535 |  | Subnet id of the network, decimal (192, often the VLAN id): its /64 inside the site's ipv6Ula and inside the prefix the primary uplink delegates. The hex form is derived. |
| <span id="networks-name"></span>`name` | string | required | Display name. |
| <span id="networks-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="networks-site"></span>`site` | id from [sites](#sites-1) | required | Where the network is. |
| <span id="networks-vlan"></span>`vlan` | integer 1–4094 |  | 802.1Q VLAN id. Leave out for an untagged network. |

```json
{
  "networks": {
    "lan": {
      "name": "Home LAN",
      "site": "home",
      "ipv4": "192.0.2.0/24",
      "vlan": 192,
      "ipv6": "2001:db8:1::/64",
      "ipv6SubnetId": 192,
      "dhcpServer": "router",
      "dhcpPool": {
        "start": "192.0.2.100",
        "end": "192.0.2.199"
      }
    },
    "club-v10": {
      "name": "Hackerspace LAN",
      "site": "club",
      "vlan": 10,
      "ipv4": "198.51.100.0/24"
    }
  }
}
```

Rules beyond the schema: the prefix has no host bits; the pool lies inside it, start before end, and needs `ipv4` and `dhcpServer`; the DHCP server is at the site and has an interface in the network; a VLAN id once per site; `ipv6SubnetId` once per site and small enough for the prefix the primary uplink delegates (0–255 for a /56). It is decimal; the derived view adds `ipv6SubnetHex` and the network's ULA `/64`.

### overlays

A network that is not at any site, such as the mesh every peer joins.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="overlays-ipv4"></span>`ipv4` | string: an IPv4 prefix like 100.64.0.0/10 | required | IPv4 range the peers get their addresses from. |
| <span id="overlays-ipv6"></span>`ipv6` | string: an IPv6 prefix like fd12:3456:789a:1::/64 |  | IPv6 range of the overlay, when it has one. |
| <span id="overlays-name"></span>`name` | string | required | Display name. |
| <span id="overlays-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="overlays-software"></span>`software` | string |  | What builds the overlay (NetBird, Tailscale). |

```json
{
  "overlays": {
    "mesh": {
      "name": "Mesh",
      "software": "NetBird",
      "ipv4": "100.64.0.0/22",
      "ipv6": "fd12:3456:789a:1::/64"
    }
  }
}
```

Rules beyond the schema: the IPv4 prefix has no host bits.

### hosts

Every device with an address that matters – managed by this flake or not.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="hosts-availability"></span>`availability` | one of `always-on` `intermittent` | default `"always-on"` | intermittent: being offline is normal (a laptop) and is not an incident. |
| <span id="hosts-contracts"></span>`contracts` | list of id from [contracts](#contracts-1), no duplicates |  | The contracts this is paid for by (a rented VM, its extra IPv4, a line, a plan). |
| <span id="hosts-criticality"></span>`criticality` | one of `core` `service` `lab` | default `"service"` | core: the lab stops working without it; service: a service is down; lab: nothing depends on it. |
| <span id="hosts-description"></span>`description` | string |  | One short line (about 45 characters at most): what the device is for. Shown next to the host name in shell completion; anything longer goes in note. |
| <span id="hosts-dnsgroup"></span>`dnsGroup` | string: a DNS group name like ha-local |  | Only IoT devices: the device's DNS group on gruffi (openwrt/dns-groups.nix, nixlab#105). Its DNS goes through gruffi's second dnsmasq instance to AdGuard Home, and the group's allowlist applies. |
| <span id="hosts-inside"></span>`inside` | id from [hosts](#hosts-2) |  | Physically built into another device, e.g. a PCIe KVM card in its host. |
| <span id="hosts-interfaces"></span>`interfaces` | object: name → object |  | Network interfaces by name (as the OS calls them; for an appliance any label like lan/wan). A VLAN interface (eno1.10) is an entry of its own. |
| <span id="hosts-interfaces-name-connector"></span>`interfaces.<name>.connector` | one of `qsfp-plus` `qsfp28` `rj45` `sfp` `sfp-plus` `sfp28` |  | Only ethernet: the port - rj45 or an SFP/QSFP cage. |
| <span id="hosts-interfaces-name-dhcpv6duid"></span>`interfaces.<name>.dhcpv6Duid` | string: the DUID in lower-case hex, no separators |  | Only where the DHCPv6 client's DUID carries no MAC (type 4, DUID-UUID, as Home Assistant OS sends it): the DUID itself, so the router's reservation finds the host by it. Changes with a reinstall. |
| <span id="hosts-interfaces-name-ipv4"></span>`interfaces.<name>.ipv4` | object |  | IPv4 addressing of this interface in its network. |
| <span id="hosts-interfaces-name-ipv4-address"></span>`interfaces.<name>.ipv4.address` | string: an IPv4 address |  | The address - required for reserved and static. |
| <span id="hosts-interfaces-name-ipv4-mode"></span>`interfaces.<name>.ipv4.mode` | one of `reserved` `static` `dhcp` | required | reserved: fixed DHCP lease by MAC; static: configured on the device; dhcp: dynamic. |
| <span id="hosts-interfaces-name-linklocal"></span>`interfaces.<name>.linkLocal` | string: eui64, stable-privacy, random or an fe80:: address |  | How the IPv6 link-local address is formed: eui64 (computed from mac), stable-privacy (RFC 7217), random - or the fixed fe80:: address itself. |
| <span id="hosts-interfaces-name-mac"></span>`interfaces.<name>.mac` | string: a lower-case MAC address like aa:bb:cc:dd:ee:ff |  | Hardware address, lower case. |
| <span id="hosts-interfaces-name-maclocal"></span>`interfaces.<name>.macLocal` | boolean |  | The mac is locally administered on purpose and expected to stay: a provider's VM NIC, or a device that ships with one. Required for such a mac, wrong for any other. Not for a private (random) Wi-Fi address, which does not belong in here at all. |
| <span id="hosts-interfaces-name-medium"></span>`interfaces.<name>.medium` | one of `ethernet` `wifi` |  | Physical medium. |
| <span id="hosts-interfaces-name-module"></span>`interfaces.<name>.module` | object |  | Only a cage (not rj45): what is plugged into it. |
| <span id="hosts-interfaces-name-module-kind"></span>`interfaces.<name>.module.kind` | one of `dac` `aoc` `sm` `mm` `copper` | required | dac/aoc: a fixed cable; sm/mm: a transceiver for singlemode/multimode fibre; copper: an RJ45 transceiver. |
| <span id="hosts-interfaces-name-module-standard"></span>`interfaces.<name>.module.standard` | one of `1000base-bx` `1000base-lx` `1000base-sx` `1000base-t` `10gbase-bx` `10gbase-er` `10gbase-lr` `10gbase-lrm` `10gbase-sr` `10gbase-t` `2.5gbase-t` `25gbase-lr` `25gbase-sr` |  | Only a transceiver (not dac/aoc): the standard printed on it, e.g. 10gbase-sr. |
| <span id="hosts-interfaces-name-network"></span>`interfaces.<name>.network` | id from [networks](#networks-1) |  | The network this interface is in. |
| <span id="hosts-interfaces-name-note"></span>`interfaces.<name>.note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="hosts-interfaces-name-peer"></span>`interfaces.<name>.peer` | object |  | Only ethernet: what the cable connects to. Both ends name each other. The slower of the two speeds is what the link is expected to negotiate (derived: expectedSpeed). |
| <span id="hosts-interfaces-name-peer-host"></span>`interfaces.<name>.peer.host` | id from [hosts](#hosts-2) | required | The host at the other end of the cable. |
| <span id="hosts-interfaces-name-peer-interface"></span>`interfaces.<name>.peer.interface` | string: an interface name | required | That host's interface at the other end of the cable. |
| <span id="hosts-interfaces-name-speed"></span>`interfaces.<name>.speed` | one of `10` `100` `1000` `2500` `5000` `10000` `25000` `40000` `100000` |  | Only ethernet: the most this interface can do, in Mbit/s (2500 = 2.5G) - with what sits in its cage, not what the link partner negotiates. |
| <span id="hosts-interfaces-name-wifistandard"></span>`interfaces.<name>.wifiStandard` | one of `wifi4` `wifi5` `wifi6` `wifi6e` `wifi7` |  | Only wifi: the newest Wi-Fi generation the interface supports. |
| <span id="hosts-ipv6ulaonhost"></span>`ipv6UlaOnHost` | boolean |  | The host sets the ipv6UlaAddress of its interfaces itself, in a network that hands out no DHCPv6 address (gusto: a launchd daemon, nixlab#1229). gruffi then answers the host's lan names with that address too (AAAA, ULA only). Without it, only the server network's hosts get AAAA records (#221). |
| <span id="hosts-kind"></span>`kind` | one of `server` `hypervisor` `vm` `container` `router` `switch` `ap` `pdu` `ups` `kvm` `nas` `workstation` `laptop` `phone` `tablet` `watch` `appliance` | required | What the device is. |
| <span id="hosts-managed"></span>`managed` | boolean | required | Configured by this flake (nixosConfigurations/darwinConfigurations). Must match the flake. |
| <span id="hosts-manages"></span>`manages` | list of id from [hosts](#hosts-2), no duplicates |  | Only kvm: the machines this KVM gives out-of-band access to. |
| <span id="hosts-model"></span>`model` | string |  | Hardware model without the vendor (ThinkCentre M720q), or for a VM the provider's product or plan name. |
| <span id="hosts-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="hosts-osfamily"></span>`osFamily` | one of `nixos` `macos` `ios` `ipados` `watchos` `tvos` `android` `openwrt` `glinet` `haos` `proxmox` `esphome` `wled` `awtrix` `openepaperlink` `vendor` |  | What it runs, without the version. vendor: the manufacturer's firmware. Read from the flake for its configurations - leave it out there. Elsewhere leave it out until known - the host is then listed in pending. |
| <span id="hosts-owner"></span>`owner` | id from [owners](#owners-1) | required | Who administers the device. |
| <span id="hosts-power"></span>`power` | id from [hosts](#hosts-2) |  | Where the power comes from: a PDU/UPS, a PoE switch, or the host a card sits in. |
| <span id="hosts-productid"></span>`productId` | string |  | The vendor's product id for drivers and firmware: Lenovo machine type (10T7...), Apple model identifier (Mac16,10). Not for vm/container. |
| <span id="hosts-runson"></span>`runsOn` | id from [hosts](#hosts-2) |  | Only vm/container: the machine it runs on. Optional - a rented VM's host is not in the inventory. |
| <span id="hosts-serial"></span>`serial` | string |  | Serial number. Unique lab-wide. Not for vm/container. |
| <span id="hosts-site"></span>`site` | id from [sites](#sites-1) |  | Where the device is. Optional for entries with runsOn or inside - they inherit it. |
| <span id="hosts-sshhostkeys"></span>`sshHostKeys` | list of string: an OpenSSH public key "<type> <base64>" without comment, no duplicates |  | The device's SSH host public keys (/etc/ssh/ssh_host_*_key.pub without the comment). Feeds known_hosts. |
| <span id="hosts-unlock"></span>`unlock` | object |  | Disk unlock after a reboot. Leave it out for an unencrypted disk. |
| <span id="hosts-unlock-fallback"></span>`unlock.fallback` | one of `remote-ssh` `console` |  | How a human unlocks when the methods fail: over SSH (initrd, FileVault) or at the console/KVM. |
| <span id="hosts-unlock-methods"></span>`unlock.methods` | list of one of `tpm` `nbde`, no duplicates | required | Automatic unlock methods. Empty when only a human can unlock. |
| <span id="hosts-unlock-tang"></span>`unlock.tang` | list of id from [hosts](#hosts-2), no duplicates |  | Tang servers for nbde; any one of them is enough. |
| <span id="hosts-unlock-threshold"></span>`unlock.threshold` | integer ≥ 1 | default `1` | How many of the methods must succeed (Clevis sss threshold). Defaults to 1. |
| <span id="hosts-vendor"></span>`vendor` | string |  | Hardware manufacturer (Lenovo, Apple, GL.iNet). Not for vm/container. |
| <span id="hosts-web"></span>`web` | object |  | Only unmanaged devices: their own web interface against the web baseline (nixlab#372). Optional; the NixOS hosts follow modules/web-baseline.nix. |
| <span id="hosts-web-gap"></span>`web.gap` | string |  | What does not meet the web baseline (headers, certificate, plain HTTP) and why it is accepted. Required for plain. |
| <span id="hosts-web-http"></span>`web.http` | one of `redirect` `plain` `none` | default `"none"` | redirect: port 80 only redirects to https (probed from ursalia, modules/public-probes-targets.nix); plain: pages over plain HTTP, on 80 or a port of its own - an accepted gap; none (the default, also without a web entry): no web interface answers. |

```json
{
  "hosts": {
    "router": {
      "kind": "router",
      "osFamily": "openwrt",
      "vendor": "Example Networks",
      "model": "R1",
      "site": "home",
      "owner": "lab",
      "managed": false,
      "criticality": "core",
      "interfaces": {
        "lan": {
          "medium": "ethernet",
          "speed": 1000,
          "connector": "rj45",
          "peer": {
            "host": "nas",
            "interface": "eno1"
          },
          "network": "lan",
          "ipv4": {
            "mode": "static",
            "address": "192.0.2.1"
          }
        }
      }
    },
    "nas": {
      "kind": "nas",
      "vendor": "Example Corp",
      "model": "NAS 4",
      "productId": "EX-1000",
      "serial": "NAS0001",
      "site": "home",
      "owner": "lab",
      "managed": true,
      "unlock": {
        "methods": [
          "tpm"
        ],
        "fallback": "console"
      },
      "sshHostKeys": [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINasNasNasNasNasNasNasNasNasNasNasNasNas"
      ],
      "interfaces": {
        "eno1": {
          "mac": "52:54:00:12:34:56",
          "macLocal": true,
          "medium": "ethernet",
          "speed": 10000,
          "connector": "sfp-plus",
          "module": {
            "kind": "mm",
            "standard": "10gbase-sr"
          },
          "peer": {
            "host": "router",
            "interface": "lan"
          },
          "linkLocal": "eui64",
          "network": "lan",
          "ipv4": {
            "mode": "reserved",
            "address": "192.0.2.10"
          }
        }
      }
    },
    "kvm": {
      "kind": "kvm",
      "osFamily": "vendor",
      "inside": "nas",
      "power": "nas",
      "manages": [
        "nas"
      ],
      "owner": "lab",
      "managed": false,
      "criticality": "lab"
    },
    "laptop": {
      "kind": "laptop",
      "vendor": "Example Corp",
      "model": "Book 14",
      "site": "home",
      "owner": "lab",
      "managed": true,
      "criticality": "lab",
      "availability": "intermittent",
      "unlock": {
        "methods": [],
        "fallback": "console"
      },
      "interfaces": {
        "wlan0": {
          "mac": "aa:bb:cc:dd:ee:02",
          "macLocal": true,
          "medium": "wifi",
          "wifiStandard": "wifi6",
          "linkLocal": "stable-privacy",
          "network": "lan",
          "ipv4": {
            "mode": "dhcp"
          }
        }
      }
    },
    "pve": {
      "kind": "hypervisor",
      "osFamily": "proxmox",
      "site": "club",
      "owner": "club",
      "managed": false,
      "interfaces": {
        "vmbr0": {
          "network": "club-v10",
          "ipv4": {
            "mode": "static",
            "address": "198.51.100.2"
          }
        }
      }
    },
    "club-vm": {
      "kind": "vm",
      "model": "Proxmox VM",
      "runsOn": "pve",
      "owner": "lab",
      "managed": true,
      "unlock": {
        "methods": [
          "nbde"
        ],
        "tang": [
          "nas"
        ],
        "fallback": "remote-ssh"
      },
      "interfaces": {
        "ens18": {
          "mac": "bc:24:11:aa:bb:cc",
          "medium": "ethernet",
          "network": "club-v10",
          "ipv4": {
            "mode": "dhcp"
          }
        }
      }
    },
    "vps": {
      "kind": "vm",
      "model": "VPS M",
      "site": "dc",
      "owner": "lab",
      "managed": true,
      "criticality": "core",
      "contracts": [
        "vps",
        "vps-ipv4"
      ],
      "sshHostKeys": [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVps"
      ]
    }
  }
}
```

Rules beyond the schema (the most important ones – [Validation](#validation) has all):

- `site` is required unless it can be inherited along `runsOn` or `inside`, and an explicit one matches the inherited one.
- `runsOn` only for `vm`/`container`, on an allowed kind; `manages` only for `kvm`; `vendor`/`productId`/`serial` not on a `vm`/`container`.
- `runsOn`, `inside` and `power` free of cycles; every host with `nbde` reaches a Tang server that comes up without a human.
- `managed` matches `flake.nix` in both directions.
- Addresses: inside the network's prefix, by mode (`reserved` needs `mac` and a DHCP server, `static` outside the pool), each once per network; MACs and host keys once lab-wide.

### services

What the hosts run, and what is bought from outside.

| Field | Type | | Meaning (from the schema) |
| --- | --- | --- | --- |
| <span id="services-backup"></span>`backup` | list of object, no duplicates |  | How its data is backed up. Only for stateful. |
| <span id="services-backup-interval"></span>`backup[].interval` | one of `hourly` `daily` `weekly` `monthly` |  | How often it runs. |
| <span id="services-backup-keep"></span>`backup[].keep` | object |  | Which versions are kept - at the target, or on the machine without to. Left out: unknown. |
| <span id="services-backup-keep-all"></span>`backup[].keep.all` | boolean |  | Only true, and only alone: every version is kept, nothing is ever pruned. |
| <span id="services-backup-keep-daily"></span>`backup[].keep.daily` | integer ≥ 1 |  | One per day for the last n days. |
| <span id="services-backup-keep-last"></span>`backup[].keep.last` | integer ≥ 1 |  | The newest n versions. |
| <span id="services-backup-keep-monthly"></span>`backup[].keep.monthly` | integer ≥ 1 |  | One per month for the last n months. |
| <span id="services-backup-keep-weekly"></span>`backup[].keep.weekly` | integer ≥ 1 |  | One per week for the last n weeks. |
| <span id="services-backup-method"></span>`backup[].method` | one of `restic` `arq` `btrbk` `pgdump` `provider-snapshot` `ha-backup` | required | restic/arq copy to another service (to); btrbk, pgdump and provider-snapshot stay on the same machine or provider; ha-backup (Home Assistant's own backup) stays on the machine without to, or goes to an upload target with to. |
| <span id="services-backup-note"></span>`backup[].note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="services-backup-to"></span>`backup[].to` | id from [services](#services-3) |  | The service the copy goes to - required with restic/arq, optional with ha-backup. |
| <span id="services-contracts"></span>`contracts` | list of id from [contracts](#contracts-1), no duplicates |  | The contracts this is paid for by (a rented VM, its extra IPv4, a line, a plan). |
| <span id="services-criticality"></span>`criticality` | one of `core` `service` `lab` | default `"service"` | core: the lab stops working without it; service: a service is down; lab: nothing depends on it. |
| <span id="services-data"></span>`data` | one of `stateful` `stateless` | required | stateful: it keeps data that is lost with it; stateless: it can be rebuilt from the repository. |
| <span id="services-dependson"></span>`dependsOn` | list of id from [services](#services-3), no duplicates |  | Services it cannot work without. |
| <span id="services-endpoints"></span>`endpoints` | list of object, no duplicates |  | How the service is reached. |
| <span id="services-endpoints-exposure"></span>`endpoints[].exposure` | one of `public` `proxy` `mesh` `lan` `loopback` | required | public: open on the internet from its own host; proxy: through a reverse proxy (name it in via); mesh: only inside the overlay network; lan: only in a local network; loopback: only on the host itself. |
| <span id="services-endpoints-fqdn"></span>`endpoints[].fqdn` | string: a lower-case domain name like cloud.example.org | required | Name it is reached by. |
| <span id="services-endpoints-note"></span>`endpoints[].note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="services-endpoints-port"></span>`endpoints[].port` | integer 1–65535 |  | Port, when it is not the protocol's default. |
| <span id="services-endpoints-via"></span>`endpoints[].via` | id from [services](#services-3) |  | The service it is reached through - the reverse proxy for exposure proxy (required there). Counts as a dependency. |
| <span id="services-hosts"></span>`hosts` | list of id from [hosts](#hosts-2), no duplicates |  | The machines it runs on. Exactly one of hosts and provider. |
| <span id="services-name"></span>`name` | string | required | Display name. |
| <span id="services-note"></span>`note` | string |  | Free text: anything worth knowing that has no field of its own. |
| <span id="services-package"></span>`package` | string |  | Only on managed hosts: option path of the package in the host's configuration (services.paperless.package) - version, license and language are read from there. |
| <span id="services-provider"></span>`provider` | id from [providers](#providers-1) |  | For a service bought from outside: who runs it. Exactly one of hosts and provider. |
| <span id="services-software"></span>`software` | string |  | The software it is (Paperless-ngx, Garage) - the version comes from package or version. |
| <span id="services-uses"></span>`uses` | list of id from [services](#services-3), no duplicates |  | Services it works without, but degraded (new logins fail, one feature is missing). |
| <span id="services-version"></span>`version` | string |  | Version, by hand - only where there is no package to read it from. |

```json
{
  "services": {
    "login": {
      "name": "Login",
      "software": "Example IdP",
      "hosts": [
        "vps"
      ],
      "package": "services.example-idp.package",
      "criticality": "core",
      "endpoints": [
        {
          "fqdn": "auth.example.org",
          "exposure": "public"
        }
      ],
      "uses": [
        "mail"
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "restic",
          "to": "storage",
          "note": "Bucket vps-backups."
        }
      ]
    },
    "proxy": {
      "name": "Reverse proxy",
      "hosts": [
        "vps"
      ],
      "criticality": "core",
      "endpoints": [
        {
          "fqdn": "proxy.example.org",
          "exposure": "public"
        }
      ],
      "data": "stateless"
    },
    "storage": {
      "name": "S3 storage",
      "software": "Example S3",
      "hosts": [
        "nas"
      ],
      "endpoints": [
        {
          "fqdn": "s3.example.org",
          "exposure": "lan",
          "port": 3900
        },
        {
          "fqdn": "s3-console.example.org",
          "exposure": "proxy",
          "via": "proxy"
        }
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "btrbk",
          "note": "Hourly snapshots on the same disk."
        }
      ]
    },
    "docs": {
      "name": "Documents",
      "hosts": [
        "club-vm"
      ],
      "dependsOn": [
        "login"
      ],
      "endpoints": [
        {
          "fqdn": "docs.example.org",
          "exposure": "proxy",
          "via": "proxy"
        }
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "pgdump"
        },
        {
          "method": "restic",
          "to": "storage"
        }
      ]
    },
    "route": {
      "name": "Route into the hackerspace",
      "software": "Overlay routing peer",
      "hosts": [
        "club-vm"
      ],
      "data": "stateless"
    },
    "mail": {
      "name": "Mail",
      "provider": "mailco",
      "contracts": [
        "mail"
      ],
      "data": "stateful"
    }
  }
}
```

Rules beyond the schema: exactly one of `hosts` and `provider`; `package` only on managed hosts and not together with `version`; no `core`/`service` service on an `intermittent` host; no hard dependency (`dependsOn`, `via`) on a less critical service, and none in a cycle; `via` required with `exposure` `proxy`; every `fqdn` once; `backup` only for `stateful`, `to` exactly with `restic`/`arq`. A `stateful` service whose backups all stay on its own hosts – `storage` above – is listed under `gaps`.

### A complete example

A valid inventory with every section – the source of the examples above, `examples/inventory.json` of the input. Copy it as a start; `"$schema": "./inventory.schema.json"` at the top gives the editor its completion.

```json
{
  "owners": {
    "lab": {
      "name": "Example lab",
      "contact": "admin@example.org"
    },
    "club": {
      "name": "Example hackerspace",
      "note": "Root on their hypervisor is root on our VM there."
    }
  },
  "providers": {
    "isp": {
      "name": "Example ISP",
      "url": "https://isp.example"
    },
    "hoster": {
      "name": "Example Hosting",
      "url": "https://hosting.example",
      "contact": "support@hosting.example"
    },
    "club": {
      "name": "Example hackerspace"
    },
    "mailco": {
      "name": "Example Mail"
    }
  },
  "contracts": {
    "fiber": {
      "provider": "isp",
      "product": "Fiber 600",
      "cost": {
        "amount": 4995,
        "currency": "EUR",
        "period": "month"
      },
      "since": "2024-05-01",
      "notice": "1 month"
    },
    "vps": {
      "provider": "hoster",
      "product": "VPS M",
      "cost": {
        "amount": 12000,
        "currency": "EUR",
        "period": "year",
        "dueMonth": 3
      },
      "since": "2025-03-01",
      "renews": "2027-03-01"
    },
    "vps-ipv4": {
      "provider": "hoster",
      "product": "Additional IPv4",
      "cost": {
        "amount": 150,
        "currency": "EUR",
        "period": "month"
      }
    },
    "mail": {
      "provider": "mailco",
      "cost": {
        "amount": 3000,
        "currency": "USD",
        "period": "year",
        "dueMonth": 11
      }
    }
  },
  "uplinks": {
    "home-fiber": {
      "provider": "isp",
      "contracts": [
        "fiber"
      ],
      "asn": 64496,
      "medium": "fiber",
      "bandwidth": {
        "down": 600,
        "up": 300
      },
      "ipv4": "public",
      "ipv4Static": false,
      "ipv6": true,
      "ipv6PrefixLength": 56,
      "ipv6Static": false
    },
    "home-lte": {
      "medium": "lte",
      "ipv4": "cgnat",
      "note": "Backup line, USB stick on the router."
    },
    "club-line": {
      "medium": "cable",
      "ipv4": "public",
      "ipv4Static": true,
      "ipv6": true
    },
    "dc": {
      "provider": "hoster",
      "asn": 64497,
      "medium": "datacenter",
      "ipv4": "public",
      "ipv4Static": true,
      "ipv6": true
    }
  },
  "sites": {
    "home": {
      "city": "Exampletown",
      "kind": "residential",
      "uplinks": [
        "home-fiber",
        "home-lte"
      ],
      "ipv6Ula": "fd12:3456:789a::/48"
    },
    "club": {
      "city": "Exampletown",
      "kind": "hackerspace",
      "provider": "club",
      "uplinks": [
        "club-line"
      ]
    },
    "dc": {
      "city": "Exampleburg",
      "kind": "datacenter",
      "provider": "hoster",
      "uplinks": [
        "dc"
      ]
    }
  },
  "networks": {
    "lan": {
      "name": "Home LAN",
      "site": "home",
      "ipv4": "192.0.2.0/24",
      "vlan": 192,
      "ipv6": "2001:db8:1::/64",
      "ipv6SubnetId": 192,
      "dhcpServer": "router",
      "dhcpPool": {
        "start": "192.0.2.100",
        "end": "192.0.2.199"
      }
    },
    "club-v10": {
      "name": "Hackerspace LAN",
      "site": "club",
      "vlan": 10,
      "ipv4": "198.51.100.0/24"
    }
  },
  "overlays": {
    "mesh": {
      "name": "Mesh",
      "software": "NetBird",
      "ipv4": "100.64.0.0/22",
      "ipv6": "fd12:3456:789a:1::/64"
    }
  },
  "hosts": {
    "router": {
      "kind": "router",
      "osFamily": "openwrt",
      "vendor": "Example Networks",
      "model": "R1",
      "site": "home",
      "owner": "lab",
      "managed": false,
      "criticality": "core",
      "interfaces": {
        "lan": {
          "medium": "ethernet",
          "speed": 1000,
          "connector": "rj45",
          "peer": {
            "host": "nas",
            "interface": "eno1"
          },
          "network": "lan",
          "ipv4": {
            "mode": "static",
            "address": "192.0.2.1"
          }
        }
      }
    },
    "nas": {
      "kind": "nas",
      "vendor": "Example Corp",
      "model": "NAS 4",
      "productId": "EX-1000",
      "serial": "NAS0001",
      "site": "home",
      "owner": "lab",
      "managed": true,
      "unlock": {
        "methods": [
          "tpm"
        ],
        "fallback": "console"
      },
      "sshHostKeys": [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINasNasNasNasNasNasNasNasNasNasNasNasNas"
      ],
      "interfaces": {
        "eno1": {
          "mac": "52:54:00:12:34:56",
          "macLocal": true,
          "medium": "ethernet",
          "speed": 10000,
          "connector": "sfp-plus",
          "module": {
            "kind": "mm",
            "standard": "10gbase-sr"
          },
          "peer": {
            "host": "router",
            "interface": "lan"
          },
          "linkLocal": "eui64",
          "network": "lan",
          "ipv4": {
            "mode": "reserved",
            "address": "192.0.2.10"
          }
        }
      }
    },
    "kvm": {
      "kind": "kvm",
      "osFamily": "vendor",
      "inside": "nas",
      "power": "nas",
      "manages": [
        "nas"
      ],
      "owner": "lab",
      "managed": false,
      "criticality": "lab"
    },
    "laptop": {
      "kind": "laptop",
      "vendor": "Example Corp",
      "model": "Book 14",
      "site": "home",
      "owner": "lab",
      "managed": true,
      "criticality": "lab",
      "availability": "intermittent",
      "unlock": {
        "methods": [],
        "fallback": "console"
      },
      "interfaces": {
        "wlan0": {
          "mac": "aa:bb:cc:dd:ee:02",
          "macLocal": true,
          "medium": "wifi",
          "wifiStandard": "wifi6",
          "linkLocal": "stable-privacy",
          "network": "lan",
          "ipv4": {
            "mode": "dhcp"
          }
        }
      }
    },
    "pve": {
      "kind": "hypervisor",
      "osFamily": "proxmox",
      "site": "club",
      "owner": "club",
      "managed": false,
      "interfaces": {
        "vmbr0": {
          "network": "club-v10",
          "ipv4": {
            "mode": "static",
            "address": "198.51.100.2"
          }
        }
      }
    },
    "club-vm": {
      "kind": "vm",
      "model": "Proxmox VM",
      "runsOn": "pve",
      "owner": "lab",
      "managed": true,
      "unlock": {
        "methods": [
          "nbde"
        ],
        "tang": [
          "nas"
        ],
        "fallback": "remote-ssh"
      },
      "interfaces": {
        "ens18": {
          "mac": "bc:24:11:aa:bb:cc",
          "medium": "ethernet",
          "network": "club-v10",
          "ipv4": {
            "mode": "dhcp"
          }
        }
      }
    },
    "vps": {
      "kind": "vm",
      "model": "VPS M",
      "site": "dc",
      "owner": "lab",
      "managed": true,
      "criticality": "core",
      "contracts": [
        "vps",
        "vps-ipv4"
      ],
      "sshHostKeys": [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVpsVps"
      ]
    }
  },
  "services": {
    "login": {
      "name": "Login",
      "software": "Example IdP",
      "hosts": [
        "vps"
      ],
      "package": "services.example-idp.package",
      "criticality": "core",
      "endpoints": [
        {
          "fqdn": "auth.example.org",
          "exposure": "public"
        }
      ],
      "uses": [
        "mail"
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "restic",
          "to": "storage",
          "note": "Bucket vps-backups."
        }
      ]
    },
    "proxy": {
      "name": "Reverse proxy",
      "hosts": [
        "vps"
      ],
      "criticality": "core",
      "endpoints": [
        {
          "fqdn": "proxy.example.org",
          "exposure": "public"
        }
      ],
      "data": "stateless"
    },
    "storage": {
      "name": "S3 storage",
      "software": "Example S3",
      "hosts": [
        "nas"
      ],
      "endpoints": [
        {
          "fqdn": "s3.example.org",
          "exposure": "lan",
          "port": 3900
        },
        {
          "fqdn": "s3-console.example.org",
          "exposure": "proxy",
          "via": "proxy"
        }
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "btrbk",
          "note": "Hourly snapshots on the same disk."
        }
      ]
    },
    "docs": {
      "name": "Documents",
      "hosts": [
        "club-vm"
      ],
      "dependsOn": [
        "login"
      ],
      "endpoints": [
        {
          "fqdn": "docs.example.org",
          "exposure": "proxy",
          "via": "proxy"
        }
      ],
      "data": "stateful",
      "backup": [
        {
          "method": "pgdump"
        },
        {
          "method": "restic",
          "to": "storage"
        }
      ]
    },
    "route": {
      "name": "Route into the hackerspace",
      "software": "Overlay routing peer",
      "hosts": [
        "club-vm"
      ],
      "data": "stateless"
    },
    "mail": {
      "name": "Mail",
      "provider": "mailco",
      "contracts": [
        "mail"
      ],
      "data": "stateful"
    }
  }
}
```

What `just inventory` derives from it, for instance: `hosts.club-vm.site` is `club` (inherited from `pve`); `services.docs.upstreamHosts` is `club-vm`, `pve`, `vps`; `providers.hoster.affects` is `docs`, `login`, `proxy`; `costs.monthly` is `{"EUR": 6145, "USD": 250}`, and November carries the 30.00 USD of the mail contract in `costs.byMonth`.

### In the editor

`inventory.json` starts with `"$schema": "./inventory.schema.json"`. Editors that read JSON Schema (VS Code, Zed, IntelliJ, Neovim with a JSON language server) then offer the fields as completion, show the descriptions of the tables above on hover, and underline wrong types, unknown fields and malformed values while typing. References and every rule between entries are only checked by `nix flake check` (or `just inventory-test`).

After changing the format (a new input tag or `lib/inventory-lab.nix`): `just inventory-schema` and `just inventory-diagram`, and a test case in the input or in `tests/inventory-lab.nix`. The checks fail until all of it is in step.

Next: [Inputs and their pins](#inputs-and-their-pins).

## Inputs and their pins

Only `nixpkgs` and `nixpkgs-unstable` move with the nightly auto-upgrade (`services.gitDeploy.prebuild.updateInputs` in `modules/deploy.nix`, updated by ursalia for every host). Anything that would lock the whole lab out on a broken release is pinned separately and bumped by hand.

Every pin bumped by hand has an alert that says when it is due ([#553](https://github.com/admin/nixlab/issues/553)), see [monitoring](#monitoring):

- `PinnedPackageNewerRelease`, a week after a newer upstream release: the packages of the single-service nixpkgs pins (except Pocket ID), the container pins and the OpenTofu providers (`modules/pinned-releases.nix`).
- `PinnedPackageBranchNewer`, a week after the pinned branch got a newer version: Pocket ID, which follows the stable branch on purpose, so upstream is ahead of it most of a release cycle.
- `FlakeInputNewerTag`, a week after a newer tag: the inputs pinned by tag (`modules/flake-input-tags.nix`). By then ursalia has usually opened a pull request for it, see below; the alert stays as the net for one left lying.
- `FlakeInputBehind`, after 14 days: the inputs locked to a branch, while the branch has moved on (`modules/flake-input-lag.nix`).

| Input | Branch / tag | Used by | Nightly? | Expiry |
| --- | --- | --- | --- | --- |
| `nixpkgs` | nixos-26.11 | all NixOS hosts | yes | – |
| `nixpkgs-unstable` | nixos-unstable | ursalia (claude-code for the KVM bridge) | yes | none while the bridge needs a current claude-code (stable lags far behind) |
| `sops-nix` | main | all | no – by hand, diff read (runs as root with every secret) | – |
| `nixpkgs-netbird` | nixos-unstable | NetBird server and the clients of the NixOS hosts and zorlock (gusto: `netbirdio-tap`) | no – on a security advisory, for a needed feature or two minor versions behind, otherwise at most monthly; NetBird VM tests, Postgres dump, server first, then clients ([#293](https://github.com/admin/nixlab/issues/293)) | none – stable branches never get a newer NetBird after branch-off |
| `nixpkgs-pocketid` | nixos-26.11 | zummi (pocket-id package) | no | none – the IdP stays off the nightly update on purpose; the pin follows `nixpkgs` to each new release branch, and the zummi build fails while it is on another release |
| `disko` | main | ursalia, tummi, remote-collector (all mounts) | no | – |
| `lanzaboote` | v1.2.0 | ursalia, tummi, aldrin, grammi, remote-collector (Secure Boot) | no | – |
| `textfile-metrics` | v0.1.0 (own public flake) | all NixOS hosts: the sandboxed textfile writers, their sandbox profile and the single writers; the other own flakes below build on it | no – by tag, `just bump textfile-metrics <tag>`, signed commit | – |
| `restic-verified` | v0.2.0 (own public flake) | restic modules of the NixOS hosts and zorlock: verification, S3 jobs, btrfs snapshots | no – by tag, `just bump restic-verified <tag>` | – |
| `git-deploy` | v0.3.0 (own public flake) | every host's pull deploy: the signature-checked nightly update, its prebuild and the way back | no – by tag, `just bump git-deploy <tag>`; never in the nightly `updateInputs` | – |
| `maintenance-mode` | v0.1.0 (own public flake) | hosts with nginx or Traefik: maintenance mode and error pages | no – by tag, `just bump maintenance-mode <tag>` | – |
| `s3-binary-cache` | v0.1.0 (own public flake) | hosts that use the S3 binary cache: substituter, credentials, upload tool | no – by tag, `just bump s3-binary-cache <tag>` | – |
| `netbird-extras` | v0.1.0 (own public flake) | the exit nodes (aldrin, zummi), the forward filter and grammi's group sync | no – by tag, `just bump netbird-extras <tag>` | – |
| `netbird-server` | v0.1.0 (own public flake) | grammi: the combined NetBird server, the reverse proxy and the upload server for debug bundles (`hosts/grammi/netbird*.nix`); the NetBird packages stay from `nixpkgs-netbird` | no – by tag, `just bump netbird-server <tag>` | – |
| `nixos-agent-gate` | v0.1.0 (own public flake) | tummi and grammi: the agent's test and read-only users and the VM module (`hosts/tummi/agent-test.nix`, `hosts/grammi/agent-read.nix`, `modules/agent-vm-lab.nix`); gusto: the agent gate (`hosts/gusto/agent-gate.nix`); its darwin inputs follow `nixpkgs-darwin` and `nix-darwin` | no – by tag, `just bump nixos-agent-gate <tag>` | – |
| `homelab-inventory` | v0.1.0 (own public flake) | the inventory's validator, the software view, `inventory-collect` and the lab map, read at evaluation by every host | no – by tag, `just bump homelab-inventory <tag>` | – |
| `intel-gpu-metrics` | v0.1.0 (own public flake) | ursalia: Intel GPU load from `intel_gpu_top` as textfile metrics | no – by tag, `just bump intel-gpu-metrics <tag>` | – |
| `disk-rescue` | v0.1.0 (own public flake) | tummi: images old disks once with ddrescue and mounts the images read-only | no – by tag, `just bump disk-rescue <tag>` | – |
| `nixpkgs-darwin`, `nix-darwin` | nixpkgs-26.11, nix-darwin-26.11 | zorlock, gusto | yes – ursalia's prebuild, optional group `darwin`: only once both Macs' systems built on zorlock | – |
| `home-manager` | release-26.11 | gusto (dotfiles) | yes – in the group `darwin`, with `nix-darwin` | – |
| `nix-homebrew` | main | Macs with Homebrew (gusto): the module that installs Homebrew | no – `just mac-upgrade` | – |
| `homebrew-core`, `homebrew-cask` | main (`flake = false`) | Macs with Homebrew: the pinned taps | no – `just mac-upgrade` | – |
| `netbirdio-tap` | main (`flake = false`) | gusto: NetBird app (cask `netbird-ui`) | no – `just mac-upgrade` | – |
| `stablyai-orca-tap` | main (`flake = false`) | gusto: Orca (cask `orca`), pinned by `apps` | no – `just mac-upgrade` | – |
| `darwin-apps` | v0.1.0 (own public flake) | the Macs: software as data (`apps.json`), the Homebrew policy, the `apps` tool, `darwin-rebuild-guard` | no – by tag, `just bump darwin-apps <tag>` | – |
| `admin-formulae-tap` | main (`flake = false`) | gusto: universal-clipboard-doctor (own Homebrew tap) | no – `just mac-upgrade` | – |
| `yetidevworks-drydock-tap` | main (`flake = false`) | gusto: drydock (Homebrew tap), pinned by `apps` | no – `just mac-upgrade` | – |
| `hyprmac` | main | gusto: the HyprMac tiling window manager and its home-manager module; the app updates only through `just mac-upgrade` | no – `just mac-upgrade` | – |
| `proxmark5` | v0.2.2 (own public flake) | gusto: client and firmware for the Proxmark5 (`proxmark3-pm5`) and the BLE bridge for macOS (`pm5-ble-bridge`), through `pkgs/default.nix` | no – by tag, `just bump proxmark5 <tag>`; a new firmware needs flashing afterwards | – |
| `phos5gui` | v0.1.10 (own public flake) | gusto: Phos5GUI, the Proxmark5 desktop GUI (`phos5gui`), on `proxmark3-pm5` from `proxmark5`, through `pkgs/default.nix` | no – by tag, `just bump phos5gui <tag>` | – |
| `pyproject-nix`, `uv2nix`, `pyproject-build-systems` | main | gusto: build the Claude app's Python MCP servers from their `uv.lock` (`pkgs/uv-mcp.nix`) | no – by hand with a look at the diff (`nix flake update pyproject-nix uv2nix pyproject-build-systems`) | – |
| `arkkvm-mcp-src` | main (`flake = false`) | gusto: source of the ArkKVM MCP server (public repo) | no – by hand (`nix flake update arkkvm-mcp-src`) | – |

The deliberately bumped pins (`nixpkgs-netbird` and `nixpkgs-stalwart`, both on nixos-unstable, onto `nixpkgs-unstable`'s revision where possible) move on their own days; the pins for OpenCloud, Karakeep and Readeck, `nixpkgs-next` and `nixpkgs-immich` ended with the move to 26.11 ([#434](https://github.com/admin/nixlab/issues/434), [#1093](https://github.com/admin/nixlab/issues/1093)); a bump lands on a revision another of them already has where the wanted version is there – one revision fewer to evaluate, one copy less of every library in the closures. Hosts and modules read a pin as `inputs.<pin>.legacyPackages.${system}` ([#17](https://github.com/admin/nixlab/issues/17), [#315](https://github.com/admin/nixlab/issues/315)).

**Bump pull requests for the inputs pinned by tag** ([#837](https://github.com/admin/nixlab/issues/837)): every Sunday at 10:00, after the night's prebuild, ursalia's `bump-prs` job (`modules/bump-prs.nix`) looks at every input of `admin` or `nix-community` pinned by a version tag. For each one with a newer tag it pushes a branch `bump/<input>-<tag>` – the tag edited in `flake.nix`, `nix flake update <input>`, every NixOS host built, `nix flake check --no-build` – and opens a pull request with the upstream commits and files. Nothing is merged automatically: read the diff and merge with `just merge bump/<input>-<tag>` (lanzaboote touches Secure Boot, our own tags change code).

- Our own tags must be annotated and signed with a key GitHub verified, as with `just bump`; otherwise there is no PR and `BumpPrFailed` fires. lanzaboote's tags are not signed: an annotated tag is enough, and the PR says the signature is not verified.
- If `main` has moved on, the next run rebuilds the branch on it and updates the same PR – but only while every commit on the branch is the job's own; a branch someone pushed to is left alone. Before a merge, `systemctl start bump-prs` on ursalia refreshes it at once.
- A newer tag closes the older tag's PR and deletes its branch. A host or check that fails opens the PR as a draft; it becomes ready again once a rebuild passes.
- The job builds on a verified `main` only (the same signature check as the nightly upgrade). Its token (`hosts/ursalia/bump-prs.yaml`) is fine-grained, for `admin/nixlab` only: Contents and Pull requests, read and write. Create it with the pre-filled form in the comment of `just bump-prs-token`, copy it, `just bump-prs-token`, commit the file, deploy ursalia.
- The same job opens pull requests for the [container image pins](#weekly-pull-requests).
- Metrics and alerts: `BumpPrsStale` (no complete run for 15 days), `BumpPrFailed`; panels "Bump pull requests" on the hosts overview.

**The Darwin inputs move with the nightly prebuild** ([#837](https://github.com/admin/nixlab/issues/837)): `nixpkgs-darwin`, `nix-darwin` and `home-manager` are the optional group `darwin` of ursalia's prebuild (`services.gitDeploy.prebuild.optionalGroups`, git-deploy v0.3.0). After the NixOS hosts are built and checked, ursalia updates these three and builds `darwinConfigurations.<mac>.system` for every Mac on zorlock, as zorlock's user `nix-builder` – not trusted by its daemon, its one key (`just darwin-builder-key`, `hosts/ursalia/darwin-builder.yaml`) only runs `nix-daemon --stdio` and only from the mesh (`modules/darwin/nix-build-user.nix`). The outputs are copied back and go into the lab cache with the rest. If zorlock does not answer or a Mac does not build, only these three inputs stay where they were and the rest of the lock moves on; `GitDeployPrebuildGroupBehind` fires after 3 days (or on the first failed night of a group that never built), panel "Prebuild input groups" on the hosts overview. On the Macs that means: `git pull`, then `just mac-switch`, no more `nix flake update` by hand. zorlock substitutes from the lab cache too (`modules/darwin/nix-cache-lab.nix`, the read key from `secrets/nix-cache.yaml` via sops), and so does gusto ([#1083](https://github.com/admin/nixlab/issues/1083)).

The Homebrew inputs are the reason a cask has a fixed version: with `mutableTaps = false` Homebrew cannot update its taps itself, see [macOS hosts](#macos-hosts).

`nix flake check` additionally verifies that `hosts/grammi/dashboards/topology.json` matches what `topology.nix` currently generates – a new exporter without `just topology` fails the check.

Next: [gusto – the admin workstation](#gusto--the-admin-workstation).

## gusto – the admin workstation

gusto is the MacBook Pro everything in this repo is run from: deploys, secrets, Tofu, the docs. It is the second nix-darwin host next to zorlock, and the only machine in the lab a person sits at. This page is the complete reference for it – what is on it, where each part is configured, how it is used day to day and what to check when something does not work. *Why* it is built this way (Homebrew policy, NetBird as an app, the differences to zorlock) is on [macOS hosts](#macos-hosts).

### At a glance

| | |
| --- | --- |
| Hardware | Apple MacBook Pro (Apple silicon), `kind: laptop`, `availability: intermittent` in the inventory |
| System | macOS (English, region Germany), FileVault on |
| Configuration | `darwinConfigurations.gusto` in `flake.nix`: nix-darwin + home-manager (user `admin`) |
| Built and switched | on gusto itself, from the working copy `~/Projects/homelab/nixlab` – `just mac-switch` |
| Apps | Homebrew casks, Homebrew and its taps pinned in `flake.lock` (the darwin-apps input's Homebrew policy); all software listed in `hosts/gusto/apps.json` |
| Repo tools | from the flake's devShell, loaded by direnv in the checkout |
| SSH | a client, keys only in 1Password; Remote Login only for the agent's forced-command key ([Agent gate](#agent-gate)) |
| Mesh | NetBird peer `gusto` (cask `netbird-ui`), group `admin-workstations` |
| Secrets | `hosts/gusto/mcp.yaml` (the [Claude app's MCP servers](#the-claude-apps-mcp-servers)) and `atuin.yaml`, encrypted for the workstation age key, not for the machine; gusto's own host key opens only the lab cache's read key (`secrets/nix-cache.yaml`) and the agent gate's SSH keys (`hosts/gusto/agent-gate-fetch.yaml`, `agent-gate-ssh.yaml`), all through sops-nix |
| Monitoring | none; not in the topology, nothing in the lab depends on it (`criticality: lab`) |
| Backup | Arq 7 to Garage on aldrin, plus Time Machine |

### Files

| File | Content |
| --- | --- |
| `hosts/gusto/configuration.nix` | System: host name, Nix settings, Touch ID for sudo, taps, SSH known hosts, `SSH_AUTH_SOCK` for GUI apps, macOS settings, home-manager wiring |
| `hosts/gusto/home.nix` | admin's home: environment, links, zsh and its helpers, CLI/TUI tools, Ghostty, git |
| `hosts/gusto/ssh.nix` | `~/.ssh/config` and `~/.ssh/pub/` |
| `hosts/gusto/mcp.nix`, `mcp.yaml` | The Claude app's MCP servers: `mcp-run` and their entries in Claude's config files; their credentials (sops) |
| `hosts/gusto/claude-skills.nix`, `claude-skills/` | Claude Code skills, linked to `~/.claude/skills/<name>` so every session on gusto has them: `upstream-scan` ("prüfe upstream": reactions on issues, PRs and comments outside admin/*, forum threads, releases; scripts and thread list in `scripts/upstream-scan`, shared with Kiro; result in `~/.local/state/upstream-scan`). Skills made by hand in `~/.claude/skills` stay |
| `hosts/gusto/kiro-settings.nix` | Kiro CLI's notification and terminal title settings ([#1483](https://github.com/admin/nixlab/issues/1483)): every switch merges `chat.enableNotifications = true`, `chat.notificationMethod = "auto"` and `chat.terminalTitle = true` with `jq` into `~/.kiro/settings/cli.json` and leaves every other key as it is; the file stays writable for `kiro-cli settings`, and a second switch changes nothing. `~/.kiro` is a documented exception to XDG: it is the path kiro-cli reads |
| `hosts/gusto/sketchybar.nix` | SketchyBar in place of the menu bar: items, plugin scripts, HyprMac's status export |
| `pkgs/sketchybar-menus.nix` | `menus`, the helper that lists and opens the front app's menus for SketchyBar ([by Felix Kratz](https://github.com/FelixKratz/dotfiles/blob/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/helpers/menus/menus.c), GPL-3.0) |
| `pkgs/sketchybar-event-providers.nix` | `cpu_load` and `network_load`, which push the CPU load and an interface's rates to SketchyBar every two seconds ([by Felix Kratz](https://github.com/FelixKratz/dotfiles/tree/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/helpers/event_providers), GPL-3.0) |
| `hosts/gusto/dracula.nix` | the Dracula palette for `home.nix`, SketchyBar and HyprMac's focus border |
| `hosts/gusto/ssh/*.pub` | Public halves of the SSH keys (one per target), linked to `~/.ssh/pub/` |
| `hosts/gusto/agent-gate.nix`, `agent-gate.pub` | Remote Login, the key line, `from=`, the lab's commands and the `agent-gate-ula` daemon around the `agent-gate` module of the input `nixos-agent-gate`, for the AI agent's one forced-command key; that key's public half |
| `hosts/gusto/apps.json` | All software: casks, formulae, Mac App Store, nixpkgs (system, user, font), each with a note – `apps-list` |
| `modules/darwin/apps-lab.nix`, `.darwin-apps.json` | The lab's part of [admin/nix-darwin-apps](https://github.com/admin/nix-darwin-apps): policy on, taps; the `apps` tool's settings |
| `darwin-apps` (input) | Module and schema for `apps.json`, the Homebrew policy, the tool behind `apps` (`install`, `uninstall`, `list`, `search`), `apps-list`, `apps-rm` |
| `darwin-rebuild-guard` (input) | The engine of the `mac-*` recipes |
| `.envrc` | `use flake` – direnv loads the devShell in the checkout |
| `docs/install-gusto.md` | Setting gusto up from scratch (private docs only) |

Flake inputs used only by gusto: `home-manager`, `nix-homebrew`, `homebrew-core`, `homebrew-cask`, `netbirdio-tap`, `stablyai-orca-tap`, `admin-formulae-tap`, `yetidevworks-drydock-tap`, `hyprmac`, `proxmark5`, `phos5gui`, and for the MCP servers `pyproject-nix`, `uv2nix`, `pyproject-build-systems`, and `arkkvm-mcp-src` – see [Flake inputs](#inputs-and-their-pins). The Homebrew policy (`darwin-apps`) applies to zorlock as well.

### What is installed

gusto was set up deliberately bare on 2026-10-21: no app list taken over from the previous installation, only a base. Anything else is added when it is needed (see [Day to day](#day-to-day)), so the list has grown since. The tables describe the main apps and are not complete; the complete, current list is `hosts/gusto/apps.json` – `apps-list`.

#### Apps (Homebrew casks)

| Cask | What for |
| --- | --- |
| `1password`, `1password-cli` | Passwords, the SSH agent with all SSH keys, `op` for scripts (sops' age key). The CLI as a cask, not from nixpkgs: it unlocks through the app with Touch ID, which only works with the vendor's signed binary. |
| `vivaldi` | Browser |
| `arq` | Backup to Garage on aldrin |
| `claude` | Claude desktop app; its local MCP servers: [the Claude app's MCP servers](#the-claude-apps-mcp-servers) |
| `ghostty` | Terminal |
| `netbirdio/homebrew-tap/netbird-ui` (+ formula `netbird`) | NetBird menu-bar app and daemon – see [NetBird](#netbird) |
| `stablyai/homebrew-orca/orca` | Orca – IDE for running several AI coding agents side by side in terminals and worktrees; from Stably's own tap (input `stablyai-orca-tap`), updates itself. Removing it zaps `~/.orca` too |
| `shottr` | Screenshots |
| `telegram`, `whatsapp` | Messengers |
| `spotify` | Music |
| `alfred` | AI chat against Ollama on zorlock, mesh only: the official ChatGPT workflow with its own address and a patch for Ollama's last stream chunk (`apps.json`); Powerpack and workflow stay in the app |
| Continue (not a cask) | AI assistant in VS Code against Ollama on zorlock, mesh only: extension from nixpkgs and `~/.continue/config.yaml` in `hosts/gusto/continue.nix`; telemetry off, the configuration is read-only |
| `visual-studio-code` | Editor (Microsoft's build, for Remote-SSH and Pylance); telemetry off, `settings.json` comes from home-manager and is read-only |

From the Mac App Store (`homebrew.masApps`, through `mas`; needs the App Store sign-in): **1Blocker**, **1Password for Safari**, **Ivory**, **TestFlight**, **Xcode** (for building HyprMac changes for upstream; the Command Line Tools stay the active developer directory, a build sets `DEVELOPER_DIR` itself). `zap` also removes App Store apps that are not declared; `just mac-switch` stops and asks first (see [macOS hosts](#macos-hosts)).

Before removing a cask that registers its own background services or a driver extension (Karabiner-Elements, for example), run the app's own uninstaller first. `zap` deletes the files but leaves those services registered; launchd keeps trying to start the missing app, and every attempt opens a "The file can't be found" dialog – about one every 10 seconds (happened 2026-11-21 after Karabiner was removed). Leftovers show up in `launchctl list | grep <vendor>` and `sudo launchctl list | grep <vendor>`; remove them with `launchctl bootout gui/$(id -u)/<label>` or `sudo launchctl bootout system/<label>`, and turn off the driver extension under System Settings > General > Login Items & Extensions.

#### System-wide (nix-darwin)

`git`, `gh`, `just`, `jq`, `neovim` (`EDITOR`/`VISUAL`, kept across sudo), `curl`, `wget`, `rsync`; zsh as the system shell (`programs.zsh`); the font **Maple Mono NF** (Nerd Font) for Ghostty and the TUIs.

#### admin (home-manager)

| Tool | Notes |
| --- | --- |
| zsh | config in `~/.config/zsh`, autosuggestions, syntax highlighting, history in `~/.local/state/zsh/history` |
| atuin | shell history in SQLite, Ctrl-R / ↑ search; update check off |
| fzf | Ctrl-T (files), Alt-C (cd) |
| zoxide | `z <part of a path>` |
| direnv + nix-direnv | per-directory environments; caches flake shells and protects them from GC |
| bat, eza, ripgrep, fd, tree | `cat`/`ls`/`grep`/`find` replacements; eza brings `ls`, `ll`, `la`, `lt` |
| lazygit, btop, yazi, tmux | TUIs; yazi as `y` (changes into the last directory on exit), tmux with mouse, `tmux-256color` |
| nvd, nix-output-monitor | closure diffs, readable build output (`nom`) |
| uv | Python tools (`uv tool install` → `~/.local/bin`) |
| typst | documents (real-fast-document) |
| GnuPG | `programs.gpg`, homedir `~/.local/share/gnupg` (`GNUPGHOME`, admin/nixlab#1225); the agent asks through `pinentry_mac`. `gpg.conf` and `gpg-agent.conf` are declared in `home.nix`; only keys and trust are restored by hand (admin/nixlab#76) |
| HyprMac | tiling window manager (Hyprland-style, chosen over AeroSpace on 2026-11-21). From its own flake (input `hyprmac`): the signed release DMG and the home-manager module `programs.hyprmac` the project ships ([module](https://github.com/zacharytgray/HyprMac/blob/f8f9c8e500d61653d4fec00e34504f5e735ee83e/nix/hm-module.nix) by Emil Nymann Sølyst, reworked by Zachary Gray). Started by launchd at login; Caps Lock held is the Hypr key, Hypr+Return opens Ghostty, Ghostty's quick terminal is ⌃⌥⌘T. Updates only with `just mac-upgrade` – HyprMac's own updater stays off for a Nix install. |
| Trickpad | trackpad gestures: three fingers left/right switch HyprMac workspaces, four fingers left/right step the focus through the tiles (`hyprmac://` links), resting one finger and tapping beside it sends Return/Escape. Own package `pkgs/trickpad.nix` (built from source without its updater, [after Eric Kuck's dotfiles](https://github.com/EricKuck/dotfiles/blob/c01ea776f1e8/packages/trickpad/default.nix)), real copy in Home Manager Apps for Accessibility, launchd agent, read-only `~/.config/trickpad/config.toml` |
| DockPin | keeps the Dock on the Dell instead of letting it jump to the LG at the bottom edge; Option held while pushing moves it on purpose. Own package `pkgs/dockpin.nix` (built from source with SwiftPM, without its Sparkle updater), real copy in Home Manager Apps for Accessibility, launchd agent; the allowed display is set in the app (only DELL U4021QW) |

#### Repo tools (devShell)

`sops`, `age`, `opentofu`, `dnscontrol`, `nvd` – from `devShells.aarch64-darwin.default`, at the versions in `flake.lock`. They are there in every shell inside the checkout (direnv), not elsewhere. `dnscontrol` runs through `just dns-*`, which decrypts the credentials with sops – see [macOS hosts](#dnscontrol). The docs tools (pandoc, WeasyPrint, Zensical) are not in it; `just docs` and `just docs-serve` fetch their own.

### Environment

| Variable / path | Value | Why |
| --- | --- | --- |
| `PATH` | Nix profiles, then `/opt/homebrew/bin:sbin`, then macOS' directories; `~/.local/bin` in front for admin | Nix wins over Homebrew, Homebrew over Apple's stubs; no `brew shellenv` anywhere |
| `SSH_AUTH_SOCK` | `~/.1password/agent.sock` | every SSH client talks to 1Password – in shells (home-manager) and GUI apps (`launchd.user.envVariables`) |
| `SOPS_AGE_KEY_CMD` | `sops-age-key` (`hosts/gusto/sops-yubikey.nix`) | sops gets the post-quantum workstation key (#857), decrypted by the YubiKey while one is plugged in (`~/.config/sops/age/workstation-pq.age` for the primary 41184579, `workstation-pq-40723684.age` for the backup) (one touch, cached for 15 s), else the PQ key from 1Password (`sops-age-workstation-pq`); `NIXLAB_SOPS_1PASSWORD=1` forces 1Password; never on disk in plain text |
| `EDITOR`, `VISUAL` | `nvim` | |
| `GOPATH` / `GOBIN` | `~/.local/share/go` / `~/.local/bin` | XDG; binaries into the one personal PATH directory |
| `CARGO_HOME` / `CARGO_INSTALL_ROOT` | `~/.local/share/cargo` / `~/.local` | same; `cargo install` writes to `<root>/bin` |
| `ZDOTDIR` | `~/.config/zsh` | set by the stub `~/.zshenv` home-manager writes |

#### Files and links home-manager manages

| Path | |
| --- | --- |
| `~/.zshenv` → `~/.config/zsh/.zshenv`, `.zshrc` | zsh |
| `~/.config/git/config` | git |
| `~/.config/ghostty/config` | Ghostty |
| `~/Library/Application Support/HyprMac/config.json` | HyprMac – read-only: a change in its Settings window lasts until the next reload and belongs in `home.nix` |
| `~/Applications/Home Manager Apps/HyprMac.app` | real copy (`targets.darwin.copyApps`) – the app macOS grants Accessibility to |
| `~/Library/Application Support/HyprMac/monitor-config.json` | HyprMac per Mac: workspaces per monitor, split limits, room for SketchyBar, status export, `hyprmac://` links – read-only like `config.json` |
| `~/.config/sketchybar/sketchybarrc` | SketchyBar – read-only; `sketchybar --reload` after a switch |
| `~/.config/tmux/tmux.conf`, `~/.config/atuin/config.toml`, `~/.config/direnv/…`, `~/.config/lazygit/config.yml` | the tools |
| `~/.ssh/config`, `~/.ssh/pub/` | SSH |
| `~/.1password/agent.sock` → `~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock` | path without spaces for the agent; 1Password does not create it |
| `~/.config/ssh` → `~/.ssh` | XDG rule: tools without XDG support get a link under `~/.config` |

A file home-manager wants to write but finds already there (first switch on a fresh macOS) is renamed to `<name>.before-hm` instead of failing the switch.

### macOS settings

Decided one by one on 2026-10-21; everything not listed is macOS' default.

| Area | Setting | nix-darwin option |
| --- | --- | --- |
| Menu bar | hidden, comes back when the pointer touches the top edge – SketchyBar takes its place | `NSGlobalDomain._HIHideMenuBar` |
| Menu bar clock | 24 h, weekday, no date | `menuExtraClock.Show24Hour`, `ShowDayOfWeek`, `ShowDate = 2` |
| Dock | always visible, no magnification, icon size 66 | `dock.autohide`, `magnification`, `tilesize` |
| | no launch animation, no bouncing | `dock.launchanim`, `CustomUserPreferences."com.apple.dock"."no-bouncing"` |
| | minimise into the app icon, effect "scale", no recent apps | `minimize-to-application`, `mineffect`, `show-recents` |
| | hot corner bottom right: Quick Note | `dock.wvous-br-corner = 14` |
| | Dock content | not managed (yet) |
| Finder | path bar on, status bar off, icons on the desktop, list view, folders first (windows and desktop) | `finder.ShowPathbar`, `ShowStatusBar`, `CreateDesktop`, `FXPreferredViewStyle = "Nlsv"`, `_FXSortFoldersFirst`, `_FXSortFoldersFirstOnDesktop` |
| General | dark appearance, all file extensions, auto-capitalisation, period on double space | `NSGlobalDomain.AppleInterfaceStyle`, `AppleShowAllExtensions`, `NSAutomaticCapitalizationEnabled`, `NSAutomaticPeriodSubstitutionEnabled` |
| Trackpad | Force Click on, tracking speed 1 | `NSGlobalDomain."com.apple.trackpad.forceClick"`, `"com.apple.trackpad.scaling"` |
| Keyboard | German (main) and U.S. input sources | `CustomUserPreferences."com.apple.HIToolbox".AppleEnabledInputSources` – U.S. for KVM sessions (NanoKVM Go+, ArkKVM type PC scancodes); effective after logging out once |
| | Caps Lock is HyprMac's Hypr key (mapped to F18 by HyprMac through `hidutil`); tapped alone it does nothing | not in Nix: Modifier Keys must keep Caps Lock as "Caps Lock" for every keyboard |
| | three- and four-finger horizontal swipe off (Trickpad's); full-screen apps via Control+Left/Right | `trackpad.TrackpadThreeFingerHorizSwipeGesture`, `TrackpadFourFingerHorizSwipeGesture = 0` |
| Windows | click on the wallpaper does not reveal the desktop, macOS edge-drag tiling off, Stage Manager off; Spaces in fixed order, one per display – for HyprMac | `WindowManager.EnableStandardClickToShowDesktop`, `EnableTilingByEdgeDrag`, `EnableTopTilingByEdgeDrag`, `EnableTilingOptionAccelerator`, `GloballyEnabled`; `dock.mru-spaces`, `spaces.spans-displays` |
| HyprMac | workspaces 1–6 on the Dell, 7–0 on the LG (names and pinned apps in `home.nix`, Crest on 1); with the AirPanel 16, 1–6 on the built-in display and 7–0 on the AirPanel (`workspaceMonitorsPerDisplaySet`, 1b, 2026-12-02); otherwise on the road HyprMac spreads them over the connected screens; Spotify (Hypr+M), Home Assistant (Hypr+H), NeoHtop (Hypr+A) and Bloom (Hypr+B) and the 1Password main window (Hypr+Ctrl+P) each in their own scratchpad, Hypr+Cmd+P opens 1Password Quick Access (sends its shortcut ⌘⌥\), Hypr+P pauses tiling (HyprMac default), Hypr+S keeps the main one (custom scratchpads, HyprMac 0.30.0 and later); 1Password, Shottr, Raycast, Alfred never tiled; saved layout per display set restored at login; HyprMac's own focus border in Dracula purple, floating windows outlined pink, inactive windows dimmed (1a, 2026-11-21, admin/nixlab#540 – in place of JankyBorders, which would outline the 1 px HyprMac leaves of hidden workspaces in the bottom-right corner) | `programs.hyprmac.settings`, `monitorSettings` (home-manager) |
| SketchyBar | bar at the top of every display (decided 2026-11-21, admin/nixlab#540): left the Apple item – a click swaps the workspaces for the front app's menus and back (after Felix Kratz' dotfiles; a click on a menu opens the real one, the menus follow the front app until the next click on the Apple item) – then the HyprMac workspaces of that display with their app icons – empty ones dimmed, the shown one framed, the focused one purple; a click focuses the workspace (`hyprmac://focus`) – then the active app; right Spotify (only while playing, click: play/pause), a CPU graph (click: Activity Monitor), upload and download rates of the default route's interface, network (click: port, hostname, IP, subnet mask, router – a click on a row copies it; right click: Network settings), volume (click: slider and output devices; right click: Sound settings; scroll: volume), battery, date and time (click: Calendar). CPU graph, rates and the two popups are after Felix Kratz' widgets ([dotfiles](https://github.com/FelixKratz/dotfiles/tree/b098d399f45f4d6209fdfaa4324919560d4f555e/.config/sketchybar/items/widgets)), on trial since 2026-11-21 (2a–2c). Started by launchd as admin's agent. HyprMac writes `state.json` and triggers `hyprmac_change` on every change, and keeps 40 px at the top of the Dell, the LG, the AirPanel and the built-in display free; Sidecar needs its name in `maxSplitsPerMonitor` first. No metrics or dashboard: nothing to watch from the lab | `programs.sketchybar` (home-manager), `hosts/gusto/sketchybar.nix`; font `sketchybar-app-font` (`apps.json`) |
| Network names | `gusto` as computer, local host and SMB NetBIOS name | `networking.*Name`, `smb.NetBIOSName` |
| Language, region | English, Germany | not in Nix – set during macOS setup |

After each switch `activateSettings -u` runs as admin, so most settings apply without logging out.

### Nix

Experimental features `nix-command flakes`; only root is a trusted user; no channels; `min-free` 5 GiB / `max-free` 20 GiB; store optimisation on; garbage collection Sundays 12:15, everything older than 30 days. The only extra binary cache is the lab's (`modules/darwin/nix-cache-lab.nix`, [#1083](https://github.com/admin/nixlab/issues/1083)): it holds what ursalia's nightly prebuild built for gusto. Its read key comes through sops-nix, decrypted with gusto's post-quantum key `/var/lib/sops-nix/key.txt` only (not with the SSH host key); after a reinstall it is new, so update `.sops.yaml` and run `sops updatekeys secrets/nix-cache.yaml`. No community caches: every input follows nixpkgs, they would have no hits.

### Security

- **FileVault** on (macOS setup).
- **sudo with Touch ID** (`/etc/pam.d/sudo_local`, which macOS updates leave alone), working inside tmux too (`pam_reattach`).
- **Remote Login only for the agent gate**: sshd accepts keys only, no root, only admin, and only the one key declared in `hosts/gusto/agent-gate.nix` (`AuthorizedKeysFile none`) – see [Agent gate](#agent-gate). gusto's host key in the inventory and `.sops.yaml` is a recipient of the lab cache's read key only.
- **Keys only in 1Password**: SSH keys (agent), the sops age key (`op read`), the Arq credentials. Nothing private under `~/.ssh`. The MCP servers' credentials are in sops (`hosts/gusto/mcp.yaml`), readable only with that age key. One exception: the agent gate's three SSH keys (read-only deploy key, `agent-test`, `agent-read`) come through sops-nix, so that the gate works with nobody at the Mac.

### SSH

`~/.ssh/config` is generated (`hosts/gusto/ssh.nix`). At the very top, before any `Host` block: `IdentitiesOnly yes`, `Compression yes`, `SendEnv LANG LC_*` – first value wins in ssh_config, so nothing below can change them. Then one YubiKey `Match` block per lab host and GitHub (`IdentityAgent none`, the key handle from `~/.ssh/yubikey/`), applied only while the YubiKey is plugged in and nixpkgs' ssh is asking; `IdentityAgent ~/.1password/agent.sock` comes last, in `Host *`. Every `IdentityFile` names a **public** key in `~/.ssh/pub/`; that is how the agent knows which single key to offer.

Host keys: lab hosts from `inventory.json` (`/etc/ssh/ssh_known_hosts`), GitHub pinned; the rest goes to `~/.ssh/known_hosts` on first use.

| `ssh …` | Goes to | User | Key (`~/.ssh/pub/`) | Notes |
| --- | --- | --- | --- | --- |
| `aldrin`, `grammi`, `zummi`, `ursalia`, `cuckoosegg` (also `<host>.peer.homelab.example`) | `<host>.peer.homelab.example` (NetBird) | root | `<host>.homelab.example.pub` | generated from the inventory: every managed host except gusto |
| `zorlock` | `zorlock.peer.homelab.example` | admin | `zorlock.homelab.example.pub` | no root on macOS |
| `aldrin.homelab.example`, `grammi.homelab.example`, `zummi.homelab.example` | public address | admin | as above | fallback when the mesh is down – a direct root login is refused on public addresses (`modules/ssh.nix`), and TCP forwarding is off there, so it is no jump host to root |
| `zorlock-lan` | 198.51.100.86 (en0, Ethernet) | admin | `zorlock.homelab.example.pub` | FileVault unlock after a reboot, from the home LAN; address from the inventory |
| `zorlock-wlan` | 198.51.100.112 (en1, Wi-Fi `homelab`) | admin | `zorlock.homelab.example.pub` | the same over Wi-Fi |
| `gruffi` | 198.51.100.1 | root | `gruffi.homelab.example.pub` | home router (Flint 4, OpenWrt, OpenSSH) |
| `arkkvm`, `arkkvm01` | `arkkvm01` (DHCP name) | root | `arkkvm.pub` | |
| `hackspace-router` | jump.hackspace.example | admin | `hackspace.example.pub` | jump host; forwards 8006 → Proxmox, 8080/8081 → Home Assistant |
| `vogon`, `amnesia`, `unifi` | `<name>.internal.hackspace.example` via `hackspace-router` | root | `<name>.internal.hackspace.example.pub` | |
| `git.hackspace.example` | | git | `git.hackspace.example.pub` | |
| `edi` | | admin | – | `HostKeyAlgorithms +ssh-rsa` |
| `switch-*`, `172.31.64.*`, `172.31.65.*` | | bernd (switches) | – | old switches: *adds* SHA-1 KEX, `ssh-rsa`, CBC ciphers |
| `github.com` | | git | `github.com.pub` | ControlMaster, 60 s |
| `github-443` | ssh.github.com:443 | git | `github.com.pub` | for networks that block port 22 |
| `agent-read` | `grammi.peer.homelab.example` | agent-read | sops: `agent-gate-ssh.yaml` | the agent gate's metrics, alerts and logs (`hosts/grammi/agent-read.nix`) |
| `github-agent-gate` | github.com | git | sops: `agent-gate-fetch.yaml` | the agent gate's `fetch`: deploy key, read-only, admin/nixlab only (`terraform/github`), no agent, so it works unattended; block in `hosts/gusto/agent-gate.nix` |
| `agent-test` | `tummi.peer.homelab.example` | agent-test | sops: `agent-gate-ssh.yaml` | the agent gate's tests on tummi: VM tests (`ssh-ng://agent-test`), containers, VMs (`hosts/tummi/agent-test.nix`) |

The public names carry `HostKeyAlias <host>.peer.homelab.example`, so all of them are checked against the one host key in the inventory. A new managed host appears here by itself after `just mac-switch` – only its public key file has to be added to `hosts/gusto/ssh/`.

### Agent gate

An AI coding agent works from a checkout on the work Mac and has no Nix and no access to the lab. For evaluation, builds, `nix fmt` and read-only questions to the hosts it uses gusto through one SSH key whose line in `authorized_keys` is `restrict,command="…/agent-gate" <key>`: whatever the client asks for, `agent-gate` runs a command from a fixed list or refuses. The gate itself – dispatcher, word check, built-in commands, limits, log – is the `agent-gate` module of the input [nixos-agent-gate](https://github.com/tioan/nixos-agent-gate/blob/v0.1.0/README.md), described in its README; `hosts/gusto/agent-gate.nix` holds the key, `from=`, the fetch settings and the lab's commands.

- **Key**: a Secure Enclave key on the work Mac (`sc_auth create-ctk-identity -k p-256-ne -t none`, type `sk-ecdsa-sha2-nistp256@openssh.com`), not exportable, but usable by any process of that user without Touch ID or Apple Watch. `-t bio` does not work: the signatures Apple's provider makes for it fail verification (tested 2026-11-24 on macOS 27.2, with sshd and `ssh-keygen -Y verify`). Public half: `hosts/gusto/agent-gate.pub`.
- **Commands**: the built-in ones (`selftest`, `sync <name>`, `fetch <name> <branch> [repo]`, `clean <name>`, `cleanall`; what they check and refuse is in the module's README) and the lab's, in `hosts/gusto/agent-gate.nix`. The sender of `sync`, on a Mac: `git ls-files -z | COPYFILE_DISABLE=1 tar -czf - --no-mac-metadata --no-xattrs --null -T - | ssh gusto-agent sync <name>`, otherwise macOS adds `._*` files, which the gate drops. `fetch` exists because the agent's own safety layer refuses an upload (admin/nixlab#617): without `repo` gusto fetches from admin/nixlab with a read-only deploy key (`github-agent-gate`), with `repo` from a public repository on the gate's list (`nixos-agent-gate`, `nixos-testbed`), over HTTPS. The lab's commands: `check <name>` (`nix flake check`, aarch64-darwin), `xcheck <name> <check> […]` (the named `checks.x86_64-linux` of the tree, at least one, built on tummi as the untrusted user `agent-test` – for any tree), `fmt <name>` (the formatter of the configuration gusto runs, not of the tree, prints the diff), `testbed <name> <app> [combo …]` (the test bed's combinations of the tree's `legacyPackages.x86_64-linux.testbed.<app>`, all or the ones named, built on tummi as `agent-test` as for `xcheck`; [test bed](#test-an-app-against-oidc-providers-proxies-and-databases)), `vmtest <name> [check …]` (the tree's VM tests, all of `lib.vmTests` or the ones named, built on ursalia; the tree's justfile is not run; `vmtest <name> tummi [check …]` builds on tummi instead), `ctest <name> <host> <container> [port [segment …]]` (the image pinned in the tree's `hosts/<host>/container-images.json`, by digest, as a smoke test on tummi: state, HTTP status of `/<segment>/…`, newest log lines), `vm start <name> <id> <host>`, `vm stop <id>`, `vm list`, `vm <id> version|failed|active <unit>|container <name>|journal <unit>|http <port> [segment …]|console` (a throwaway VM of a NixOS host on tummi, see below), `tummi status|clean`, `host <host> version|failed|active <unit>|container <name>` (read-only questions to the NixOS hosts; `container gw-remote` asks for `container@gw-remote.service`), `query` and `query_range <range> <step>` (stdin: a PromQL/MetricsQL expression for VictoriaMetrics, range and step like `30m`, `6h`, `7d`), `alerts` (vmalert's current alerts), `journal <host> <unit>` (newest 200 lines of the last 7 days from VictoriaLogs, only for units on the allowlist in `hosts/grammi/agent-read.nix`). Every argument is a plain word.
- **No code of the tree as admin** (admin/nixlab#1720): Nix evaluates the tree only inside a `sandbox-exec` jail that reads the Nix store, the system and `~/.cache/agent-gate`, with an empty environment, its own HOME and no agent socket (so no other file of admin's and no SSH key, also through a `path:` flake input; sops-nix's `/run/secrets.d` is denied explicitly). Builds on tummi and ursalia get the resulting `.drv` files only. What remains: the tree's derivations are still built, on gusto by the Nix build users with `sandbox = false` (the macOS default), so with gusto's network; evaluation may fetch flake inputs from any URL gusto reaches; ursalia builds them for `root`, a trusted client.
- **Log**: `~/.local/state/agent-gate/gate.log`, one line per call; the trees and fetch mirrors are in `~/.cache/agent-gate`.
- **Limit**: whoever can use the key can have gusto build a tree of their choosing, but no program of the tree runs as admin (admin/nixlab#1720): Nix evaluates it only inside a `sandbox-exec` jail that reads the Nix store, the system and `~/.cache/agent-gate`, with an empty environment, its own HOME and no agent socket, and builds on tummi and ursalia get the resulting `.drv` files only. What remains: derivations are built by the Nix build users on gusto with `sandbox = false` (the macOS default), so with gusto's network; evaluation may fetch flake inputs from any URL gusto reaches; ursalia builds for `root`, a trusted client. The key's protection is still a boundary - it cannot be copied, but nothing asks before it signs.
- **`from=`** (admin/nixlab#1229): the work Mac's reserved IPv4 address and the ULA `/64` of its network, both from the inventory (`hosts.work-mac`). Not a single IPv6 address: macOS sends from temporary addresses, and the delegated prefix changes. The agent connects to `gusto-agent.homelab.example`, which gruffi answers with gusto's IPv4 and ULA address (`fd12:3456:789a:c1::10`, `ipv6UlaOnHost`, set on `en0` by the launchd daemon `agent-gate-ula` while gusto is at home), so the work Mac sends from a ULA address when it uses IPv6; `gusto.local` would end on link-local, which `from=` refuses. A work Mac that asks another resolver by default (its employer's DNS, no NetBird) does not resolve that name; it asks gruffi only for `lan`. Its `~/.ssh/config` entry for `gusto-agent` then has `HostName gusto.lan`; its `HostKeyAlias` stays, so the host key already pinned keeps being checked (tested 2026-12-14). By default ssh takes the A record first (RFC 6724 ranks IPv4 above a ULA) and does not fall back to IPv6 when the key is refused: the work Mac has to hold its reserved address before `from=` is live. While both Macs are in home-private this is an extra hurdle, not a boundary: a device in the same segment can forge a source address. A move of the work Mac into its own segment is an inventory change.
- **Away from home** (admin/nixlab#2208): when gusto and the work Mac are not both at home, `ssh gusto-agent` and the mailbox go through `gate.homelab.example:22022`, an L4 service (mode `tcp`) of the NetBird reverse proxy on grammi that passes the connection to gusto's port 22 over the mesh. The work Mac is not in the mesh. `scripts/kiro-dispatch/gate_path.py` writes the choice into the ssh configuration: `gusto.lan` if its port 22 answers within 4 s, else the proxy; the pinned host key stays the same. `from=` therefore also holds the mesh's ranges, not the proxy's address, because the proxy gets a new random one at every start. NetBird lets only the proxy reach gusto's port 22. From outside, the protection is the Secure Enclave key, the forced command and the command list, plus a rate limit per source on grammi (30 new connections a minute after a burst of 60, alert `GateConnectionFlood`); mTLS is planned (admin/nixlab#2209). sshd exempts these addresses from its penalties (`PerSourcePenaltyExemptList`): behind the proxy every client has the same address, and a scanner would lock out the work Mac.
- **Host questions** use the 1Password agent through `~/.ssh/config`; 1Password may ask for an approval on gusto.
- **Tests on tummi** (`vmtest … tummi`, `ctest`, `vm`, `tummi`) go on to the user `agent-test` there (`ssh agent-test`, key `agent-test (tummi)` from sops (`agent-gate-ssh.yaml`), public half `hosts/gusto/ssh/agent-test.pub`; key line `restrict,from="<mesh ranges>",command="…/agent-test"`). agent-test (the `agent-test` module of the input `nixos-agent-gate`, lab values in `hosts/tummi/agent-test.nix`) checks every word again and logs each request (`journalctl -t agent-test` on tummi). VM tests build in tummi's nix-daemon as an *untrusted* client. Containers and VMs run as the user, rootless; its traffic reaches the internet only (no private or CGNAT range, no mesh, no LAN, none of tummi's own addresses, no IPv6), `/data` is closed to it by an ACL. Limits: 8 of 16 threads and 24 GB for everything of the user and for the nix-daemon, a 100 GB scratch image for home, Podman storage and VM disks, one container test at a time (and none while a VM test builds), at most two VMs, each stopped after 2 h. The VMs (`lib.agentVms.<host>`: the input's `agent-vm` module and `modules/agent-vm-lab.nix`) are the host's own configuration without secrets: a fresh host key, so sops-nix decrypts nothing and units that need a secret fail – expected; no Secure Boot, LUKS, watchdog, NetBird or nightly pull. `tummi clean` stops all VMs and empties the scratch. The same rules hold for the nix-daemon's build users (group nixbld): a fixed-output build runs in tummi's network and its hash is checked only afterwards. Still open: containers and VMs leave through the home line's address – a test against the lab's public vhosts can get the home line banned by CrowdSec (only the noise scenarios are exempt); DNS through resolved also resolves internal names.
- **Metrics, alerts, logs** go on to the user `agent-read` on grammi (`ssh agent-read`, key `agent-read (grammi)` from sops (`agent-gate-ssh.yaml`), public half `hosts/gusto/ssh/agent-read.pub`). Its key line is `restrict,from="<mesh ranges>",command="…/agent-read"`; agent-read (the `agent-read` module of the input `nixos-agent-gate`, lab values in `hosts/grammi/agent-read.nix`) checks every word again, sends requests only to the read paths (`/api/v1/query`, `/api/v1/query_range`, `/api/v1/alerts`, `/select/logsql/query`, never VictoriaMetrics' admin endpoints on the same port) and logs each request with its expression to grammi's journal (`journalctl -t agent-read`). Journal units: allowlist, not denylist – a unit is added only after checking that its log holds no secrets; containers, nginx/Traefik, NetBird, Pocket ID, paperless and restic stay out.

### git

`~/.config/git/config`: name `admin`, address `mail@personal.example`; below `~/Projects/homelab/` (`includeIf gitdir:`) `admin@homelab.example`. `init.defaultBranch = main`, `pull.rebase = true`, alias `lg = log --oneline`. GitHub over SSH with the key `github.com SSH (admin)` from 1Password; `gh` for the API.

### NetBird

The official app from NetBird's tap (cask `netbird-ui`, formula `netbird` for the daemon), pinned as the input `netbirdio-tap`. Sign-in by SSO (Pocket ID) in the app, peer name `gusto`, group `admin-workstations` (Hackspace devices, docs site). Rosenpass is **off** on the workstation (since 2026-10-21) and mesh-wide for good (since 2026-10-24; deprecated upstream). The version follows the tap, not `nixpkgs-netbird`; `just mac-upgrade` prints both. Details and the comparison with zorlock: [macOS hosts](#netbird-on-the-two-macs).

### The Claude app's MCP servers

The desktop app and Claude Code start their local MCP servers as stdio processes through `mcp-run <server>` (`hosts/gusto/mcp.nix`, set up on 2026-10-23). On every start `mcp-run` decrypts only that server's section of `hosts/gusto/mcp.yaml` (`moneymoney` has none and starts without sops). The file is encrypted with sops for the keys `workstation-pq` and `admin-pq`; the YubiKey (one touch) or `op` (Touch ID) supplies the key while doing so. Then `mcp-run` starts the server. No credential is in any of Claude's config files.

| Server | What | Start | Credentials in `mcp.yaml` | Desktop | Claude Code |
| --- | --- | --- | --- | --- | --- |
| `homeassistant` | [ha-mcp](https://github.com/homeassistant-ai/ha-mcp) as an app (add-on) on the Raspberry Pi, port 9583 | `mcp-proxy` (nixpkgs), bridges stdio to streamable HTTP | `homeassistant.url`: the app's secret URL, host `homeassistant.peer.homelab.example` | yes | yes |
| `arkkvm` | [arkkvm-mcp](https://github.com/admin/arkkvm-mcp) | `arkkvm-mcp`, built from its `uv.lock` (`pkgs/uv-mcp.nix`, source pinned in `flake.lock`), host `arkkvm01`, keyboard layout `de` | `arkkvm.password` | yes | yes |
| `moneymoney` | [moneymoney-mcp](https://github.com/pipamann/moneymoney-mcp) by Leon Heuser, read-only, through AppleScript to the running, unlocked app | `moneymoney-mcp`, built from tag [v0.4.0](https://github.com/pipamann/moneymoney-mcp/tree/3266505c450ff92ceaa79df3d59965f8ea28f22f) (`pkgs/moneymoney-mcp.nix`) | none | yes | no |

- **ha-mcp rather than the built-in "Model Context Protocol Server" integration:** the built-in one only sees what is exposed to Assist and has no device registry. ha-mcp can handle automations, dashboards, registries, history and more, with write access. That is deliberate: Claude asks before every tool call, and ha-mcp takes a backup before it changes anything. The app talks to HA through the Supervisor, so no long-lived token is needed. Its secret URL is in the app's log at start.
- **Reached over the mesh:** the same URL works at home and away. The NetBird policy `home-assistant-mcp` (`terraform/netbird/home-assistant.tf`) allows `admin-workstations` → HA, TCP 9583 only. Outside the LAN and the mesh the URL alone is of no use.
- **No MoneyMoney in Claude Code:** transaction texts are text from strangers (anyone sending money picks the reference), so a way in for prompt injection, and Claude Code has a shell and sops on gusto.
- **Configuration:** every switch merges the servers with `jq` into `mcpServers` of `~/Library/Application Support/Claude/claude_desktop_config.json` and `~/.claude.json`, by name. Servers added by hand stay; one removed here has to be deleted there by hand. The apps read the file at start, so restart them after a switch.
- **Changing credentials:** `cd ~/Projects/homelab/nixlab && sops hosts/gusto/mcp.yaml`. The change applies from the next server start, without a switch, because `mcp-run` reads the file in the working copy. The HA URL can be taken straight from the clipboard, with its host replaced by the mesh name:
  `cd ~/Projects/homelab/nixlab && sops set hosts/gusto/mcp.yaml '["homeassistant"]["url"]' "\"$(pbpaste | sed -E 's#^http://[^/]+#http://homeassistant.peer.homelab.example:9583#')\""`
- **arkkvm built from its `uv.lock`, not `uv run` from a checkout** (since 2026-11-15, admin/nixlab#313): the code sits read-only in the store and every dependency is the exact wheel the lock names, checked against its hash. The password reaches the server as `ARKKVM_PASSWORD_FILE` pointing at a pipe (process substitution): read once at start, not in the process environment, which other processes of the same user can read, and never on disk. Updating: push in the server's repo (with `uv.lock`), then `nix flake update arkkvm-mcp-src`, `just mac-switch`, restart the app.
- **Feedbin removed** (2026-12-07, admin/nixlab#1005): Feedbin is replaced by Karakeep + Readeck; the `feedbin` server (admin/FeedbinMCP, archived) is gone.
- **MoneyMoney built from the tag, not `npx -y moneymoney-mcp`:** upstream's `npx` resolves the newest release and its dependency ranges from npm on every start; for a server that reads the bank accounts the build from `package-lock.json` is pinned and fetches nothing at start. An update means bumping version and hashes (see the package file). Read-only on purpose: without `--enable-transfers` the `create_bank_transfer` tool does not exist. At the first access macOS asks under Automation whether Claude may control MoneyMoney (System Settings → Privacy & Security → Automation). Error `DATABASE_LOCKED`: unlock MoneyMoney.

### Proxmark5 and Phos5GUI

gusto carries the Proxmark5 tools from two own flakes: `proxmark3-pm5` (client and firmware) and `pm5-ble-bridge` from admin/nix-proxmark5, and `phos5gui` (the desktop GUI, start it with `phosphor`) from admin/nix-phos5gui. Wireless access to the PM5 BWM was built in admin/nixlab#1216. The pins are in [Flake inputs](#inputs-and-their-pins).

#### Connect wirelessly

Ports are not found by scanning. Add them to `PHOSPHOR_TCP_PORTS` or to the file `$XDG_CONFIG_HOME/phos5gui/tcp-ports` (else `~/.config/phos5gui/tcp-ports`); the GUI only offers what detection finds there and on USB.

| Link | Port entry | Notes |
| --- | --- | --- |
| USB | detected | The only link for flashing firmware, bootrom and FPGA. Over `tcp:` and `ble:` the GUI refuses it. |
| Wi-Fi | `tcp:Proxmark5.local:18888` | 18888 is the default of `pm5 bwm wifi on --port`; use the port you set on the BWM. The mDNS name works: the GUI resolves it once per app start and hands the address to the client, so not every command waits for a new lookup (admin/nix-phos5gui#35). Timeouts are three times longer. |
| Bluetooth LE | `ble:Proxmark5` | The BWM's default name, or the peripheral UUID from `proxmark3 --list`. The native `proxmark3` client opens the port itself, no `pm5-ble-bridge`. One client at a time, so everything on BLE is serialized. |

#### Set up Wi-Fi

The "WI-FI SETUP" button in the BWM panel runs `pm5 bwm wifi on|status|off` over the active link and offers to switch to the `tcp:<ip>:<port>` it finds. The switch lasts until the GUI exits; put the address into `tcp-ports` to keep it.

- **No Wi-Fi setup over unpaired BLE.** Without pairing the BLE link is not encrypted, so the password would go out in clear. Over `ble:` the GUI asks the BWM (`pm5 bwm ble status`); if pairing is off or unknown, it refuses `pm5 bwm wifi on` and has no override. Status and stopping Wi-Fi still work. Set Wi-Fi up over USB, over `tcp:`, or turn pairing on first.
- The Wi-Fi password is not stored: the GUI runs the command as its own one-shot client with `--incognito`, so it does not reach the client's history or log.

#### Pair over BLE

The "BLE PAIRING" button in the BWM panel (admin/nix-phos5gui#25) shows BLE on/off, the pairing state, whether the PIN is still the factory `123456`, and the number of bonded devices. It turns pairing on with a PIN (`pm5 bwm ble pairing --on -k <pin>`), changes the PIN, turns pairing off, and forgets all bonds (`pm5 bwm ble forget --all`).

- The PIN has exactly 6 digits and must not be `123456`.
- Over USB and `tcp:` everything is allowed. Over `ble:` with pairing required you may change the PIN; turning pairing off and forgetting bonds need a confirmation. Over `ble:` without pairing, setting the PIN and turning pairing on are refused.
- **First connect:** macOS shows the PIN prompt during the first `ble:` connect. The probe waits up to 45 s for it (admin/nix-phos5gui#33), so enter the PIN of the BWM there instead of cancelling.
- macOS asks for Bluetooth access at the first `ble:` use. Allow it for the app that started the GUI; if you declined, switch it on under System Settings → Privacy & Security → Bluetooth. The app bundle carries `NSBluetoothAlwaysUsageDescription` for this.

#### Command line and card blink

- `--port <port>` (repeatable) on the command line is tried before everything else (admin/nix-phos5gui#29), e.g. `open -n "…/Phosphor 2.2 GUI.app" --args --port /dev/cu.usbmodem1101`.
- **Card blink (opt-in):** the PM5 LED flashes green three times when a scan finds a card (admin/nix-phos5gui#14, #36). Off by default; write `on` into `$XDG_CONFIG_HOME/phos5gui/card-blink` (else `~/.config/phos5gui/card-blink`) to switch it on. It works over USB, `tcp:` and `ble:`.

#### Pins and status

- gusto pins `proxmark5` v0.2.2 (client and firmware) and `phos5gui` v0.1.10. The client has native `ble:` on macOS and the `pm5 bwm` command tree since v0.2.0 (proxmark3 `df01f8a`).
- The code is merged in admin/nix-phos5gui: [#3](https://github.com/admin/nix-phos5gui/pull/3) (`tcp:` transport), [#5](https://github.com/admin/nix-phos5gui/pull/5) (`ble:` through the client), [#6](https://github.com/admin/nix-phos5gui/pull/6) (Wi-Fi setup), [#7](https://github.com/admin/nix-phos5gui/pull/7) (README), [#25](https://github.com/admin/nix-phos5gui/pull/25) (BLE pairing), and the follow-ups [#14](https://github.com/admin/nix-phos5gui/pull/14) (card blink), [#29](https://github.com/admin/nix-phos5gui/pull/29) to [#36](https://github.com/admin/nix-phos5gui/pull/36) and [#39](https://github.com/admin/nix-phos5gui/pull/39) (scan runs `hf 14a info` once, one capabilities probe per connection).
- Hardware-tested on gusto: the native `ble:` transport on 2026-12-12; BLE with pairing, Wi-Fi over `tcp:Proxmark5.local:18888` and the follow-up stack on 2026-12-13; the #37 fix over Wi-Fi on 2026-12-14. The Wi-Fi setting survives a power cycle of the BWM (2026-12-14: PM5 off and back on, battery only without USB; the app connected over `tcp:Proxmark5.local:18888` on its own and a scan worked).
- **Open:** `client_ng` does not yet refuse NG payloads over 512 bytes: the client cuts the hex string at 1024 characters, so a longer frame gets no reply. It should fail with a clear error instead. The panel queries stay below the limit. Tracked in [admin/nix-phos5gui#40](https://github.com/admin/nix-phos5gui/issues/40).

### Backup

- **Arq 7** backs up the whole disk to the Garage bucket on aldrin, with its own backup plan for gusto (the previous MacBook's plan is kept for restores only). Encryption password and Garage credentials are in 1Password.
- **Time Machine** in addition.
- Nothing on gusto needs a backup to be rebuilt: the system and the dotfiles are this repo, the keys are in 1Password. A backup is for data.

### Day to day

| Task | How |
| --- | --- |
| Add or remove apps and CLI tools | `apps [term]` (any directory; `just apps` in the checkout) – one round: search, pick, change the search, pick again …, then one switch and one commit ([how-to](#software-on-the-macs)); a tool with configuration: `programs.<tool>` in `hosts/gusto/home.nix` |
| Install / uninstall like brew | `apps install <name>…` / `apps uninstall <name>…` (also `remove`, `rm`, `apps-rm`): switch and commit without a round; casks go with their data (`zap`) |
| See what is declared | `apps-list` |
| Update apps (Homebrew) | `just mac-upgrade` – bumps only the tap inputs, switches, `brew upgrade`, summary; then commit `flake.lock` |
| Update the system (Nix) | `git pull` (ursalia moves `nixpkgs-darwin`, `nix-darwin` and `home-manager` every night once both Macs build on zorlock) → `just mac-switch` → also `just mac-switch zorlock` (same inputs) |
| Deploy a NixOS host | `just ship <host> "<message>"` or `just deploy <host>` – over the mesh as root |
| Edit secrets | `just secrets <host>` (Touch ID for `op`) |
| Docs | `just docs-serve` (preview), `just docs` (PDFs + public repo) |
| New checkout or worktree | `direnv allow` once inside it |

All `mac-*` recipes take the host as an optional parameter (default `gusto`; `zorlock` runs over SSH after a `git pull` there). New files must be known to git (`git add`) before a switch sees them.

### Troubleshooting

| Symptom | Check |
| --- | --- |
| `ssh-add -L`: "The agent has no identities" / "Could not open a connection" | 1Password running and unlocked, Settings → Developer → *Use the SSH agent*; `ls -l ~/.1password/agent.sock`; `echo $SSH_AUTH_SOCK` |
| ssh offers the wrong key / "Too many authentication failures" | `ssh -G <host> \| grep -E 'identityfile\|identityagent'` – YubiKey plugged in: `identityagent none` and the key handle first; else exactly one `.pub` from `~/.ssh/pub/` |
| YubiKey plugged in, but 1Password asks anyway | `which ssh` must be `/run/current-system/sw/bin/ssh`; `~/.ssh/yubikey/id_ed25519_sk_rk_<name>-s` (primary) or `-r` (backup) must exist (`ssh-keygen -K`, then add the suffix) |
| YubiKey plugged in, login hangs or fails | touch it while it blinks; to use 1Password for once: `ssh -o IdentityAgent=~/.1password/agent.sock <host>` |
| Host key mismatch for a lab host | host reinstalled or key rotated: inventory updated? Then `just mac-switch` (known hosts are part of the system) |
| `sops`, `tofu` not found | not in the checkout, or `direnv allow` missing |
| sops: "failed to get the data key" | YubiKey plugged in: touched in time? `age-plugin-yubikey --list` must print the PIV key in slot 2 (it encrypts `workstation-pq.age` but is no sops recipient). Without it: `op read "op://<vault>/<item>/password" \| age-keygen -y` must print the `age1pq1…` of `&workstation-pq` in `.sops.yaml` |
| `brew` installs nothing / tap missing | taps come only from `flake.lock` (`mutableTaps = false`); `brew tap` and `brew update` are not the way – add an input, `just mac-switch` |
| A setting did not apply | log out and in once (input sources, some Dock/Finder keys) |
| `.before-hm` files in the home directory | left by the first switch; compare and delete |
| An MCP server does not connect | run `mcp-run <server>` in a terminal: does it hang at Touch ID or sops, is a value missing in `mcp.yaml`, is the checkout missing? The desktop app logs to `~/Library/Logs/Claude/mcp-server-<name>.log` |
| `homeassistant` hangs | the URL's port must be 9583, the policy silently drops any other (timeout after 30 s): `sops decrypt --extract '["homeassistant"]["url"]' hosts/gusto/mcp.yaml \| cut -d/ -f3` shows only host and port; `nc -z homeassistant.peer.homelab.example 9583`; if `netbird status -d` shows HA as "Connected" but without a WireGuard handshake, Rosenpass in the NetBird app on HA is on (strict) – turn it off there (Rosenpass is off for good in the whole mesh) |
| SketchyBar shows "Accessibility?" instead of menus | SketchyBar needs Accessibility (System Settings > Privacy & Security > Accessibility); macOS asks on the first click on the Apple item. Its grant is tied to the binary, so after a SketchyBar update it is asked again |
| SketchyBar shows no CPU graph or rates | `pgrep -lx cpu_load network_load`; the network item restarts `network_load` when the default route's interface changes, `sketchybar --reload` restarts both |
| SketchyBar shows no workspaces or does not follow | `ls ~/Library/Application\ Support/HyprMac/state.json` (missing: HyprMac quit or tiling paused); `launchctl print gui/$(id -u)/org.nix-community.home.sketchybar`; `~/Library/Logs/sketchybar/`; `sketchybar --trigger hyprmac_change` |
| NetBird disconnected | menu-bar app → Connect; `netbird status -d`; daemon: `sudo launchctl print system/netbird` |

Next: [gruffi – the home router](#gruffi--the-home-router).

## gruffi – the home router

gruffi is the home network's router: a GL.iNet Flint 4 (GL-BE14000), running OpenWrt main instead of the GL firmware since 2026-11-02. It terminates the PPPoE line, routes and filters between the five home networks, hands out DHCP and router advertisements and is the switch for the servers. This page is its reference – what runs on it, where the image comes from, which port does what, what was measured and what is known to be broken. The network plan (zones, firewall matrix, WLANs, radio plan) is `docs/plan-heimnetze.md`; setting it up from scratch is in the private guide *Setting up gruffi*.

### Overview

| | |
| --- | --- |
| Hardware | GL.iNet Flint 4 (GL-BE14000): MT7988A (4 × Cortex-A73), 2 GiB RAM, 64 GB eMMC; MT7996/MT7990 Wi-Fi module on PCIe (Wi-Fi 7, 2.4/5/6 GHz) |
| System | OpenWrt main, built from PR [openwrt/openwrt#26215](https://github.com/openwrt/openwrt/pull/26215) (GL-BE14000 support, John Crispin) plus the netdev-name fix by Nilanka de Silva ([JiaY-shi/openwrt@89988effb0](https://github.com/JiaY-shi/openwrt/commit/89988effb028fce82ab943db5fd11b5a65a118a8)) and a kernel with `IPV6_ROUTER_PREF`/`IPV6_ROUTE_INFO` (Thread, `docs/thread-probe.md`) |
| Bootloader | GL's own U-Boot (the PR's "stock U-Boot" variant); its web recovery is the way back |
| Configuration | everything at first boot from `/etc/uci-defaults/90-gruffi`, generated from `inventory.json` by `openwrt/gruffi/uci.nix`; no hand-made configuration |
| Built | on ursalia in the container `openwrt-gruffi` (`openwrt/gruffi/build.sh`), checked with `openwrt/gruffi/dryrun.sh` |
| Installed | `sysupgrade -n` with the sysupgrade image (fresh, without the old configuration) |
| Live on top of the image | packages built from the image's own build tree and swapped with `apk add`; the next `sysupgrade -n` drops them, the next image has them from `config.seed` or main. `dnsmasq-full` since 2026-11-17; `libmbedtls21` 3.6.8 instead of the image's 3.6.7 since 2026-11-18 (upstream 2d7bcf13 cherry-picked, CVE fixes, nixlab#425), uhttpd and wpad restarted with it; since 2026-12-04 `acme-common`, `acme-acmesh`, `acme-acmesh-dnsapi`, `wget-ssl`, `openssl-util`, `libopenssl-conf`, `socat`, `libpcre2` and `ucode-mod-io` for the certificate and uapi ([uapi and certificate](#uapi-and-certificate)); `wget` is GNU wget since then; since 2026-12-06 `curl`, `libcurl4` (built against OpenSSL, not the default mbedTLS) and `libnghttp2-14`, so acme.sh talks to dns01proxy with `X25519MLKEM768` (nixlab#857) |
| Access | OpenSSH, gusto's key only (`hosts/gusto/ssh/gruffi.homelab.example.pub`), from the mgmt network, from gusto in the private network and over the mesh |
| WLAN | from gruffi itself since 2026-11-07, 2.4 and 5 GHz, no 6 GHz. ap-og (EAP660 HD, stock) on lan8 is cold standby: injector unplugged, plug it in to switch over |
| Display | from the next image [glinet-panel-ui](https://github.com/blogic/glinet-panel-ui) by John Crispin (LVGL, ucode; feed [blogic/feed-blogic](https://github.com/blogic/feed-blogic)), built from our forks with public and private mode, rotation and the limit on wrong PINs, until that is upstream. The running image draws nothing yet. Visible without the PIN: traffic, system and the guest network's QR code; pages and PIN are in `glinet_panel` (`uci.nix`, PIN from sops). The stock U-Boot is no obstacle: without a handover from the bootloader, `panel-mipi-dbi` initialises the panel itself. Only the boot display from BL2/U-Boot is missing |

### Files

| File | Content |
| --- | --- |
| `openwrt/gruffi/uci.nix` | Everything set at first boot: port roles, bridge and VLANs, networks, DHCP with all reservations, DNS, firewall zones and rules, PPPoE, SQM, WLANs, Thread sysctl, avahi; plus the expectations for the dry run (`dryrun`). Derives addresses, pools, prefixes and reservations from the inventory |
| `openwrt/gruffi/gen-files.sh` | Generates the image's `files/` from `uci.nix` and fills in the secrets (WLAN keys, root password hash from `secrets.yaml`, sops, workstation key from 1Password) |
| `openwrt/gruffi/secrets.yaml` | sops: WLAN keys, root password and its hash, the ACME account keys ([uapi and certificate](#uapi-and-certificate)) |
| `openwrt/gruffi/config.seed` | Package selection and options of the build |
| `openwrt/gruffi/inner.sh` | Runs in the build container: fetch the PR head, cherry-pick the fix, set kernel options, install our feeds (blogic, fancontrol) before the others and stop if another feed shadows one of their packages (the packages feed carries the unmodified panel since 2026-11-14, #425), build, write `BUILDINFO` |
| `openwrt/gruffi/kernel-patches/` | Our kernel patches, copied by `inner.sh` into `target/linux/generic/pending-<kernel>/`. `967-56`: the YT922x switch reports its maximum MTU (9190 instead of 1500 on `lan2`-`lan5` and `sfp`), until openwrt/openwrt#27103 is fixed (#777). RFC 4638 still gives nothing here: Telekom's BNG acks Max-Payload 1500 but asks for MRU 1492 in LCP |
| `openwrt/gruffi/build.sh`, `Containerfile` | Starts the build on ursalia (Debian container, incremental, state in `/var/lib/openwrt-build/gruffi`) |
| `openwrt/gruffi/node-exporter.init`, `node-exporter-modem.uc`, `node-exporter-dhcp-leases.uc` | The node exporter's own service, the modem collector and the lease collector (see [Metrics](#metrics-1)) |
| `openwrt/gruffi/ddns-home.sh`, `ddns-home-request.uc`, `ddns-home.hotplug`, `node-exporter-ddns-home.uc` | The home line's dyndns name, its request step, its hotplug trigger and its collector (see [Metrics](#metrics-1)) |
| `openwrt/gruffi/uapi.json` | The uapi release installed on gruffi (version, URL, sha256; see [uapi and certificate](#uapi-and-certificate)) |
| `openwrt/gruffi/dryrun.sh`, `dryrun-guest.sh` | Dry run with real clients in a VM on ursalia (see [Changes](#changes)) |

### Ports and switches

Three paths lead into the SoC: the built-in 1G switch (MT7988, gmac0), the 2.5G switch YT9224 with the YT8824 quad PHY and the SFP+ cage (gmac1, fixed 10G USXGMII link, its own DSA tree) and the 10G copper port (RTL8261D, gmac2). The names follow the case labels.

| Port | Switch | Role (`uci.nix`) |
| --- | --- | --- |
| `wan` (WAN/LAN1, 10GBASE-T) | RTL8261D | mgmt untagged – the admin cable |
| `lan2` | YT9224/YT8824 | labelled WAN/LAN2, to the modem's Link port. Uplink: PPPoE on VLAN 7 (`lan2.7`); untagged the web interface of fiber modem 2 (gruffi `203.0.113.202`, modem `203.0.113.201`, zone `modem`, from mgmt only) |
| `lan3` | YT9224/YT8824 | server untagged (ursalia) |
| `lan4` | YT9224/YT8824 | server untagged (zorlock, after its move to the Mac mini M6) |
| `lan5` | YT9224/YT8824 | trunk: private untagged, the others tagged (Flint 2) |
| `lan6` | MT7988 | server untagged (SLZB-MR3U); with the PoE switch (#121) a trunk: mgmt untagged, the others tagged, behind it SLZB-MR3U, Home Assistant, Hue Bridge |
| `lan7` | MT7988 | server untagged (Home Assistant); with the PoE switch (#121) free, not in the bridge |
| `lan8` | MT7988 | trunk: private untagged, mgmt/IoT/guest tagged (Omada EAP660 HD on stock as cold standby, #96). It stays on stock Omada (2026-11-13). `sw-og-flur` `lan7` is ready for it |
| `lan9` | MT7988 | IoT untagged (Hue Bridge); with the PoE switch (#121) free, not in the bridge |
| `sfp` (SFP+) | YT9224 | trunk: all tagged |
| WDS | – | Hidden SSID `homelab-wds` (5 GHz, Multi-AP): one `phy0.1-apN.staN` per 4addr station in `br-lan`, 191 untagged, 193-195 tagged (`openwrt/wds.nix`; ap-dachboden, br-multy1). The VXLAN bridges and the backhaul network 196 are gone since 2026-11-13 (#284, #285) |

All LAN ports are in one VLAN-filtering bridge `br-lan`; every network is a VLAN on it (`br-lan.<VLAN>`), VLAN IDs and prefixes come from the inventory. STP is on with gruffi as root bridge (priority 4096, forward delay 4 s): a freshly plugged port forwards after about 8 s.

### Networks and services

- **DHCP and RA** in all five networks (dnsmasq, odhcpd); `dhcpv4=server` has to be set – dnsmasq on main leaves DHCPv4 off otherwise. The reservations are all inventory interfaces with `ipv4.mode = "reserved"`.
- **DNS:** every network gets gruffi itself by DHCP and RA (its gateway address and its ULA there). Except in mgmt, the query goes through the `agh` instance to AdGuard Home on ursalia; when that does not answer (during a reboot, say), gruffi resolves without filtering. gruffi's `main` answers `.lan` and the services' LAN names, AdGuard forwards them to it. The firewall still allows AdGuard's addresses (DoT, DoH, older leases).
- **Two dnsmasq instances** (nixlab#105, option 4a′, `dnsGroups` in `uci.nix`):
  - `main` (the board's section, renamed): DHCP for every network, DNS for mgmt and gruffi itself, the LAN names. Upstreams: Freifunk München first (`resolvers.nix`), the PPPoE line's resolvers only when ffmuc does not answer (`strict-order`: `server=` entries before the resolv file). `strip-subnet`, so no ECS option leaves gruffi.
  - `agh`: DNS only, on the bridges of every network but mgmt on port 5300. It forwards to AdGuard Home with the client's address as ECS (`add-subnet=32,128`, `strip-subnet`), from gruffi's server address (`server=<AdGuard>@<gruffi>`, the address in AdGuard's `trusted_proxies`), so AdGuard logs and filters per device. When AdGuard does not answer, it falls back to `main` on `127.0.0.1#53`; during an outage every query costs the client one retry. It fills the DNS groups' allowlist nftsets (`allow_<group>_v4/_v6`, entries expire after an hour unless used). dnsmasq answers nothing from its cache with `add-subnet`. AdGuard's rate limit counts the device from the ECS option, not gruffi ([details](#clients-behind-gruffi-ecs-client-identification), nixlab#479).
  - Every DHCP, domain and CNAME section carries `instance main`: OpenWrt gives a section without one to every instance, and `agh` must serve no DHCP.
  - fw4 redirects port 53 to `agh` when gruffi's or AdGuard's address is asked (`d_agh_<zone>_*`), in the server network except for ursalia: AdGuard asks gruffi for the LAN names, which `main` must answer. There a query to AdGuard's address is switched, not routed, and goes straight to it. A DNS group's device reaches `agh` by MAC as well (`d_dns_<group>`), whatever resolver it asks. `max-cache-ttl=300` in both instances, below the sets' timeout.
  - Groups: membership is the inventory's `dnsGroup` per host, the allowlist domains per group are in `openwrt/dns-groups.nix`; `uci.nix` refuses a group without devices and a device with an unknown group. dnsmasq adds set elements without a timeout of its own, and the kernel keeps an element's first expiry; a rule at the start of fw4's forward chain (`90-dns-groups.nft`, `update @set`) resets the expiry with every forwarded packet to an address in a set, so only unused addresses expire (decision 9a). Set timeout 1 h (decision 4a). dnsmasq's commit `1a51218` (Sven Ulland, 2026-12-05, not in a release after 2.93) re-adds atomically and resets the expiry with every upstream answer; once that reaches OpenWrt the refresh rule can go. Gap until then and after: a device that caches an answer itself for longer than an hour and sends nothing to that address in between finds it gone.
  - Mode per group (`observe` or `block`). Observe: a counted ACCEPT rule per family (`<group> outside allowlist`) counts what the group reaches on the internet outside its allowlist. Block (since 2026-12-10): that rule rejects instead (`<group> outside allowlist v4/v6 rejected`), and the group's DNS-over-TLS to AdGuard is rejected in `90-dns-groups.nft` (`dot <group> -> adguard rejected`), before the zone's rule that accepts 853, so the devices fall back to port 53. In both modes the group's NTP goes to gruffi by DNAT (`d_ntp_<group>`, `ntp <group> -> gruffi`; in observe mode since decision 13a, so time queries do not count as outside the allowlist). All by MAC in the shared iot network until the isolated zones exist; a spoofed MAC leaves the group. Every member shares its group's sets.
  - Group since 2026-12-10, `block`, allowlist from AdGuard's query log 2026-11-29 to 2026-12-10 (decision 10a): `ha-local` (the three AWTRIX NG, ESPHome Bad/Gäste-WC, both HA Voice, Elgato, both Shelly strips, Shelly Flood; `firmware.esphome.io`, `updates.shelly.cloud`). The AWTRIX NG need no domain: their web UI fetches an update in the browser and uploads it to the clock, so updating them works from a browser in another network (all three to v1.3.0 on 2026-12-10). Their own group `awtrix` with GitHub (decision 7c) was dropped the same day. Live test 2026-12-10 from a client namespace in VLAN 194 (veth, `kmod-veth`): allowlisted host reachable, other hosts and the other group's GitHub rejected, DNS to 8.8.8.8 answered by `agh`, NTP to a public address answered by gruffi, DoT to AdGuard rejected, a set entry at 20 s back to 1 h after one connection. Panels "DNS groups through AdGuard" on "Homelab / gruffi DHCP" (`gruffi_fw4_set_elements`, `gruffi_fw4_rule_packets_total`). "Group per device" lists every device with its group, mode, MAC and current lease (`gruffi_dns_group_member{group,mode,device,mac}`, from the uci list `fw4_rules.member` that `uci.nix` writes from the inventory); "Devices per group" counts them.
  - Vendor groups since 2026-12-10 (decisions 11a–16a), one per vendor, a vendor domain covering its subdomains, all in `observe` at first: `awair` (3× Awair Element, `awair.is`), `hue` (`meethue.com`), `nuki` (`nuki.io`), `oepl` (`api.open-meteo.com`; since the review of this switch also `github.com` and `release-assets.githubusercontent.com`, where the access point fetches its updates), `tibber` (`iot.tibber.com` and its AWS IoT host), `reolink` (2×, `reolink.com`), `techo` (Techo 8 desk panel, `github.com`, `release-assets.githubusercontent.com`, `feeds.meteoalarm.org`), and for decision 5 `xiaomi` (2 feeders, 2 fountains, `io.mi.com`), `dreame` (`dreame.tech` and an Aliyun MQTT host), `dreo` (`dreo-cloud.com`).
  - `awair`, `oepl` and `tibber` switched to `block` after the evaluation of 2026-12-14 (nixlab#105, decision 1a there): in the four days since 2026-12-10, none of the three had a new connection outside its allowlist in the last 24 h (awair 527 and tibber 4, all in single bursts on 2026-12-11; oepl 9 connections on 2026-12-14, an update check against GitHub and one HTTP download from Cloudflare at 19:46-19:50 CET, which is why GitHub joined its allowlist). `reolink` stays `observe` (decision 2a): the app's remote access runs over UDP relays no allowlist holds. The other groups stay `observe` until they are evaluated; `xiaomi`, `dreame` and `dreo` wait for decision 5.
  - `dnsmasq-full` (nftset) instead of `dnsmasq` since 2026-11-17 (`config.seed`).
- **IPv6 per host** (nixlab#221, the server and iot networks so far, `v6Zones` in `uci.nix`; in iot only nanokvm-go has an id, and rules from a host such as ursalia to a target with an id match the source by MAC): every host keeps one interface id in the ULA and in the delegated prefix's /64 (the inventory's `ipv6Iid`). EUI-64 where the host forms it itself, `::<last IPv4 octet>` by DHCPv6 (`hostid`, M flag in the zone) where it cannot (macOS). A dnsmasq `dynamic-host` per host answers A and AAAA built from the bridge's current prefixes, so the records follow a new Telekom prefix by themselves (`extraconftext`, no uci option for it yet); the LAN service names are CNAMEs to their host. The per-host rules match the id alone (`dest_ip '::<id>/-64'`), one rule for the ULA and the global address. Home Assistant switched to EUI-64 with `ha network update end0 --ipv6-method auto --ipv6-addr-gen-mode eui64` (without `--ipv6-method` the Supervisor refuses: "method 'manual' requires at least an address").
- **Firewall** (fw4): zones = networks; forwardings and single rules are in `uci.nix` and follow the matrix in `docs/plan-heimnetze.md`. mgmt may reach the WAN (decision 5a on flash day). From the mesh only the server network is reachable: NetBird accepts `wt0` ahead of the zones, so a chain of our own on the postrouting hook (`mesh_postrouting`, `/usr/share/nftables.d/table-post/90-mesh.nft`, `meshZones` in `uci.nix`) drops the way from `wt0` into the other home networks, as a second layer behind the NetBird policies (nixlab#1627). The drops are counted per zone: `gruffi_fw4_rule_packets_total{rule=~"mesh -> .* dropped .*"}`.
- **PPPoE** on `lan2.7`, IPv6 by DHCPv6-PD (/56); SQM (cake) on `pppoe-wan`. A backup over the RUTX50, IPv4 only, is planned and not installed: [Backup uplink](#backup-uplink).
- **Offload:** flow offloading in software only. Hardware offloading (PPE) is off since 2026-11-07, as in the GL firmware: flows in the PPE bypassed cake on `pppoe-wan` and the netdev counters (node-exporter, panel), and 300/150 Mbit/s does not need it. `bridger` (a device package of the GL-BE14000 that puts bridge flows between the two switches and the WLAN into the PPE) was stopped and disabled live on 2026-11-07 for the same reason. `config.seed` leaves it out; the image lacks it only from the next build on, and `inner.sh` stops if it stays selected. The CPU bridges 2.8 Gbit/s in software, the clients have 2.5G at most.
- **LLDP** (nixlab#756): lldpd on the bridge ports lan3-lan9 and sfp, so `lldpcli show neighbors` lists the host, switch or AP behind each port; gruffi announces only its management address (`lldp_mgmt_ip`, else lldpd may pick the PPPoE or a global IPv6 address). Not on `lan2` (fibre modem) and not on the `wan` port (admin cable): the package's init script resolves `wan` as the PPPoE interface on `lan2.7`, not as the port. NixOS hosts send name and port through networkd (`EmitLLDP`) but no management address. The configuration reaches the daemon a few seconds after a restart; `lldpcli show configuration` right after it still shows `(none)`. The GS1900 switches and the OpenWrt APs run lldpd on their ports as well (`openwrt/gs1900-8hp/switch.nix`, `openwrt/ap/ap.nix`).
- **Spotify Connect for the Sonos** (nixlab#1240): the Spotify apps only contact Connect devices in their own subnet; they never try the Sonos entries in `iot` that avahi reflects (capture of 2026-12-12). So gruffi announces each Sonos itself as `_spotify-connect._tcp` (`/etc/avahi/services/spotify-connect-<host>.service`), on `198.51.100.101` with a port of its own from 14001 in the order of the inventory names. `haproxy` (`/etc/haproxy.cfg`) passes the zeroconf requests (`getInfo`, `addUser`) on to the speaker's port 1400 and sets `Host: Sonos-<MAC>.local`, as the Sonos answer any other Host name with 400. Playback then runs between the speaker and Spotify. That is why `_spotify-connect._tcp` is no longer in the reflector filters. Derived from every inventory host with `vendor = "Sonos"` (`spotifyConnect` in `uci.nix`); rule `r_private_spzc`. Tested on 2026-12-12 on the iPhone, with and without NetBird. avahi also announces the entries in `server` and `iot`, where haproxy does not listen. An SSDP relay (udp-broadcast-relay-redux) did not help: the Sonos answer no search from another subnet.

### Metrics

`prometheus-node-exporter-ucode` listens on `198.51.100.1:9100`, only ursalia gets there through the firewall rule `r_node_exporter`, and `r_node_exporter_mgmt` closes it for `mgmt`, whose zone accepts input otherwise. In the mesh the NetBird policies limit access (`terraform/netbird/gruffi.tf`), because NetBird accepts `wt0` ahead of the firewall zones; `r_node_exporter_mesh` has no effect while NetBird runs; vmagent on ursalia scrapes it as job `gruffi` (dashboard "Homelab / Fiber modem"). Since 2026-11-07, nixlab#178.

- **Own service:** `/etc/init.d/node-exporter`, adapted from the [package's init script by Andre Heider](https://github.com/openwrt/packages/blob/d4a4de8309c2462d29a48597c711116360a0e8fa/utils/prometheus-node-exporter-ucode/files/init). The package's service stays disabled, so an `apk upgrade` overwrites nothing.
- **Narrow jail:** own user `node-exporter` (UID 9100) instead of root, no `ubus`, only its own file from `/etc/config`. `/etc/config/wireless` is world-readable and holds the WLAN keys, and `network.wireless status` returns them too.
- **Way out:** `/usr/share/nftables.d/chain-pre/output/90-node-exporter.nft` allows this user new connections only to `203.0.113.201:80`; everything else is rejected and counted.
- **Modem collector:** `modem.uc` reads `/ONT/client/data/Status.json` (no login, needs browser-like headers, 3 s timeout) and takes only fields from a fixed list. The serial number is in the response as well and is never read. `link_status` is not read: firmware .001 showed 0 at 2500 Mbit/s, since .013 it shows 2500. The series carry `host="glasfasermodem-2"`, which is why the job needs `honor_labels`.
- **Stations:** `wifi_ap.uc` reads access points and stations through nl80211, without `ubus` (the feed's `wifi.uc` asks `network.wireless status`, whose answer holds the WLAN keys). Plus `gruffi_pci_devices`: 4 with the module working. The per-station series carry the clients' MAC and show who is home when, so the dashboard "Homelab / gruffi Wi-Fi" has no sharing link. Template: [`wifi.uc` in openwrt/packages](https://github.com/openwrt/packages/blob/85ba4cff22728b21527e4bf1e29411e7c68a4a3c/utils/prometheus-node-exporter-ucode/files/extra/wifi.uc).
- **Radios:** `wifi_ap.uc` also reads the survey of each channel in use (noise, active, busy, receive and transmit time), width and transmit power per access point, per station the last transmit rate (mode, MCS, spatial streams, width), its airtime and the expected throughput, and from the scan cache the foreign networks per primary channel, only their number and the strongest signal. It never triggers a scan. The driver's transmit counters live in debugfs, which only root reads: `/usr/sbin/mt76-stats` (cron, every minute) copies `tx_stats` and `xmit-queues` unchanged to `/var/run/mt76-stats/`, the jail mounts that directory read-only and `mt76.uc` parses it (attempts, successes, missed block acks, beamforming, multi-user, A-MPDU and A-MSDU sizes, DMA queues). The driver's own `Tx PER` line is wrong (93 % with 7 % failed), so the dashboard computes it. `cronloglevel=9`: crond logged every run as `cron.err`. Dashboard "Homelab / gruffi Wi-Fi radio", rebuilt after [mt7996app by Rudy Andram](https://github.com/rmandrad/mt7996app/tree/542392262043e4f165d70c6894603cf1ecf04b16): one tile per radio (channel, noise, busy time and neighbours belong to the radio, not to an SSID) with its stations per SSID below; no sharing link, it carries MACs. Alerts `GruffiWifiChannelBusy` (a channel busy above 70 % for 30 minutes) and `GruffiMt76StatsStale`. Kernel messages (DFS, firmware) do not reach VictoriaLogs, so the event panel shows hostapd only. nixlab#491; per-link metrics for MLO in nixlab#490.
- **Leases:** `dhcp_leases.uc` reads `/tmp/dhcp.leases`, the only file from `/tmp` in the jail, and needs neither `ubus` nor root. dnsmasq rewrites the file in place, so the mount stays valid. Networks and pools come from the uci section `collector dhcp_leases`, derived from the inventory. Client hostnames are not trusted: only letters, digits, `.`, `_` and `-`, at most 63 characters. The series carry MAC and hostname, so the dashboard "Homelab / gruffi DHCP" is not for public sharing. Alert `DhcpPoolFilling` above 80 % for 30 minutes. nixlab#115.
- **Certificate and ACME accounts** (nixlab#829): `/usr/sbin/acme-stats` (root, cron every 5 minutes) writes the certificate file's end date and the account URIs to `/var/run/acme-stats`, `acme.uc` exports them (`gruffi_acme_cert_not_after_timestamp_seconds`, `gruffi_acme_account_info`). Alerts: `GruffiCertExpiring` (under 14 days or no certificate), `GruffiAcmeAccountUnknown` (an account CAA does not pin), `GruffiAcmeStatsNotRunning`. It reads the file, not what uhttpd serves.
- **Speed and latency** (nixlab#2178): `/usr/sbin/uplink-speed` (`openwrt/uplink-speed`, a service, the same as on [cubbi](#metrics-and-certificate)) pings `speed.ffmuc.net` once a minute and tests the speed over `pppoe-wan` once an hour, at a random minute from 35 to 54 (cubbi: 5 to 24). A test fills the line for about 15 s and moves up to 470 MB, at most about 340 GB a month. cake shapes it like all traffic, so it cannot show more than the rates set there, and the home's own traffic of that moment counts as speed. `uplink_speed.uc` exports `/var/run/uplink-speed/state` as `nixlab_uplink_*`. Dashboard "Internet lines". Stop it with `/etc/init.d/uplink-speed stop`.
- **Uplinks** (nixlab#1445, planned, not installed: only with the failover, [Backup uplink](#backup-uplink)): `/usr/sbin/mwan3-stats` (root, cron every minute) writes mwan3's tracking state per uplink and target and the active uplink to `/var/run/mwan3-stats`, `mwan3.uc` exports them (`gruffi_uplink_active`, `gruffi_uplink_online`, `gruffi_uplink_up`, `gruffi_uplink_status_info`, `gruffi_uplink_track_up`, `gruffi_uplink_last_resort`; labels `interface` and `role` primary/backup). Alerts: `GruffiOnBackupUplink` (traffic over the RUTX50 for 5 minutes), `GruffiUplinkTrackingFails` (no uplink online by tracking for 15 minutes, the main table routes), `GruffiUplinkStatsNotRunning`.
- **dyndns:** `/usr/sbin/ddns-home` keeps the home line's dyndns name (`uplinks.home.dyndnsName`) on the PPPoE IPv4 and gruffi's own global address in the `server` network, for CrowdSec's home exemption on the public hosts ([WAF](#home-line), nixlab#444). It runs from `/etc/hotplug.d/iface/95-ddns-home` when `wan` or `wan6` comes up and from cron every 15 minutes, and sends one request with both families only when something changed, compared with its state and the authoritative answer from `ns1.desec.io`. Settings in `/etc/config/ddns_home`, the token (it may write only the name's A and AAAA) in `/etc/ddns-home.token`, 0600. The request goes through `/usr/libexec/ddns-home-request` (ucode with the `uclient` module, packages `ucode-mod-uclient` and `ucode-mod-uloop`), which reads the token file itself, so the token is in no command line (nixlab#451). A gruffi flashed before that gets the two files by hand until the next image: first `apk add --simulate ucode-mod-uclient ucode-mod-uloop` (it must name only these two modules, no upgrade of `ucode`, `libucode` or `libuclient`), then `apk add` them, copy `openwrt/gruffi/ddns-home-request.uc` to `/usr/libexec/ddns-home-request` and `openwrt/gruffi/ddns-home.sh` to `/usr/sbin/ddns-home` (both `chmod 755`, the helper first). After a token rotation `just gruffi-ddns-token` puts the new token on. `ddns_home.uc` exports `gruffi_ddns_in_sync`, `gruffi_ddns_last_error` and timestamps from `/var/run/ddns-home/state`, never the addresses. Alerts `GruffiDyndnsOutOfSync`, `GruffiDyndnsNotRunning`.
- **Flows:** one `softflowd` per bridge `br-lan.191`-`195` exports IPFIX to ursalia, before NAT. goflow2 runs as a child of Vector there (`hosts/ursalia/flows.nix`), which adds the device from the inventory by MAC and AS and country from DB-IP Lite, then ships to VictoriaLogs on grammi, 30 days. Bytes match conntrack with offloading on (nixlab#59). softflowd sets `br-lan` to promiscuous mode. A flow appears when it ends, long ones every minute. Connections between two VLANs count once. Internal includes gruffi's delegated IPv6 prefix: `ipv6_prefix.uc` reports the one from DHCPv6-PD (its unreachable route in `/proc/net/ipv6_route`), Vector reads it back from VictoriaMetrics every 5 minutes; the inventory's prefix length is the fallback. Alerts `GruffiPrefixLengthMismatch` (live length differs from the inventory) and `GruffiNoDelegatedPrefix`. Connections inside one VLAN are mostly not visible. Multicast and broadcast are dropped. `/etc/hotplug.d/iface/90-softflowd` restarts it when a network comes up. Alert `FlowExportStopped`.
- **Log:** `logd` sends the system log, DHCP events included, by UDP to Vector on ursalia, which only takes it from gruffi. It appears in VictoriaLogs as `host=gruffi`. The dashboard "gruffi DHCP" shows the DHCP events.
- **Modem firmware:** .013 since 2026-11-07, installed by hand; the modem was still on .001 with automatic updates on. The weekly version check compares `modem_info` with the newest version in [Telekom's list](https://www.telekom.de/hilfe/downloads/firmware-aenderungen-glasfaser-modem-2). If Telekom changes the PDF's format, it reports "unknown".
- **No flash needed:** packages installed with `apk add`, files with `scp`. `config.seed` and `gen-files.sh` take everything along in the next build; `sysupgrade -n` removes live-installed packages. The dry run only checks who reaches the exporter's port, not the exporter itself.
- **Temperatures and fan:** `hwmon.uc` reads the CPU, the three mt7996 sensors, fan speed and PWM from `sysfs`, under the names of the upstream node_exporter. Dashboard "gruffi cooling". Live since 2026-11-09, nixlab#255.
- **Release and SSH server:** `os_release.uc` reports `node_os_info` from `/usr/lib/os-release`, with the labels node_exporter uses on the NixOS hosts, and `nixlab_sshd_info` with the version of `openssh-server` (else `dropbear`) from `/lib/apk/db/installed`. Both files are mounted read-only into the jail. apk replaces the database on every install, so after an `apk upgrade` run `/etc/init.d/node-exporter restart`. The APs, switches and chummi have the same collector in Lua (`openwrt/node-exporter/os_release.lua`). Table "OS / kernel / SSH" in "Hosts overview", nixlab#1076.

### Fan

[fancontrol by JiaY-shi](https://github.com/JiaY-shi/fancontrol/commit/bdd72939b50a483333a6928f37bddce31259c002) (MIT) drives the fan continuously instead of the kernel's three levels. It reaches gruffi with the next image; until then the kernel is in charge. The curve is `fanSettings` in `openwrt/gruffi/uci.nix` (nixlab#255).

- **Curve:** off below 55 °C, then from PWM 40 (about 1430 RPM) linearly up to PWM 240 at 85 °C; off at 52 °C. No kick: from PWM 30 up the fan starts from standstill.
- **Sensor:** the CPU zone only. The dashboard shows the Wi-Fi sensors; if they stay well above the CPU, the curve should follow them too, which needs a patch.
- **Cap of 240:** also for sensor failure and exit, which default to 255. OpenWrt's device tree says 255 stalls this fan. Measured, it ran at 5370 RPM for 5 s, and [Tomato64](https://github.com/tomato64/tomato64/blob/8b144be1b07c406abada39a4a7d4c75e031f587d/tomato64/board/arm64/be14000/linux-patches/00002-mt7988a-glinet-gl-be14000.dts.patch) measures no stall on stock firmware either. There was no long run; 240 costs about 5 % of the speed.
- **Kernel as fallback:** `step_wise` stays active and writes its level at every trip crossing, until the daemon corrects it within 2 s. So that this does not disturb while cooling down, `fan-trip` moves the lowest trip from 60 °C to `start_temp` at boot. `user_space` would be calmer, but without the daemon nothing would react to heat.
- **Measuring:** a write to `pwm1` also moves the cooling device's `cur_state`, so tests must not read the old value from it.
- **Load:** full CPU load without the fan reached only 54.8 °C in 4 minutes, from 51 °C. Traffic and Wi-Fi were not part of this.

### uapi and certificate

nixlab#10, option 1g: gruffi's own DNS records (`config domain`, `config cname`) are managed through [uapi](https://github.com/openwrt-iac/uapi) and Terraform (`terraform/gruffi-dns`), LuCI and uapi have a Let's Encrypt certificate.

- **Names:** `gruffi.peer.homelab.example` (NetBird, admin workstations only) and `gruffi.homelab.example` (home LAN, answered by gruffi itself with its server-network address – the way in when the mesh is down). Both are the inventory service `gruffi-web`.
- **Certificate:** acme.sh (`acme-acmesh`, `acme-acmesh-dnsapi`) with the `dns_acmeproxy` hook against dns01proxy on grammi (`https://acme.homelab.example:8446`, NetBird policy `gruffi-acme`). acme.sh makes its HTTP calls with curl, built against OpenSSL 3.5: its TLS 1.3 handshake with the proxy uses the post-quantum hybrid `X25519MLKEM768` (OpenWrt's default mbedTLS build of curl could not, nixlab#857). gruffi holds only the password of its proxy account `gruffi` (`openwrt/gruffi/secrets.yaml`, `/etc/config/acme` 0600), no deSEC token; the proxy may answer only for the two names. `/etc/hotplug.d/acme/90-uhttpd-cert` points uhttpd at the certificate once it exists, the package renews it, and uhttpd reloads by itself. acme.sh waits 300 s between setting the TXT records and Let's Encrypt's check (`acmeDnsWait` in `uci.nix`): on 2026-12-04 ns2.desec.org had a new record only after up to 5 minutes, and a resolver keeps the NXDOMAIN of a failed check for 300 s, so a retry right away fails too. Live since 2026-12-04, valid until 2027-03-04.
- **ACME accounts** (nixlab#830): acme.sh has one account each at Let's Encrypt production and staging; its key is the account. `just gruffi-acme-account-save` takes both keys from gruffi into `openwrt/gruffi/secrets.yaml`, `gen-files.sh` puts them into the image (`/etc/acme/ca/<server>/directory/account.key`) and stops without them. A flashed gruffi registers with them and gets the same accounts. `just gruffi-acme-account-check` checks that without a flash: it registers with the saved key in a temporary directory and compares the account URI with the one in use.
- **CAA** (nixlab#829): both names are pinned to these two accounts and dns-01 (clients `gruffi`, `gruffi-staging` in `hosts/grammi/dns01proxy.nix`, [certificates](#certificates-desec-tokens-and-caa)). Another account is refused: change the pin first, `just dns-gen`, `just dns-push`, then let acme.sh register.
- **uapi:** the release APK pinned in `openwrt/gruffi/uapi.json` (version and sha256), installed live by `just gruffi-uapi-install`, not in the image yet. It runs inside uhttpd under `/api/v4`. Its token `terraform` may write only `dhcp:domains` and `dhcp:cnames`, only from gusto (LAN and mesh addresses), and lives in `terraform/gruffi-dns/secrets.yaml`.
- **Records:** `uci.nix` (`dnsRecords`) derives them from the inventory; `just gruffi-dns-records` writes `terraform/gruffi-dns/records.json`, the flake check `gruffi-dns-records` fails while it is behind. The image still creates the same sections at first boot (decision 3a), Tofu manages them under the same section names, so a plan after a flash stays empty.
- **Order** on a fresh gruffi (recipes in `just/tofu.just`, from gusto in a terminal): `just gruffi-acme 1` (Let's Encrypt staging), `just gruffi-acme` (each writes the settings and runs acme.sh in the background, about 6 minutes: `ssh gruffi logread -f -e acme`), `just gruffi-uapi-install`, `just gruffi-uapi-token`, then `just gruffi-dns-plan` – it has to be empty.
- **Forcing a renewal** (after a change to CAA or the account, done on 2026-12-06 for #829): `/etc/init.d/acme renew` forces nothing, acme.sh asks ARI and skips while the certificate is not due. Forcing works only directly: `acme.sh --ecc --renew --force --home /etc/acme -d gruffi.peer.homelab.example` (`/usr/lib/acme/client/acme.sh`) with the `ACMEPROXY_*` credentials from `acme.web.credentials` in the environment, in the background under `flock /etc/acme/acme-sh.lock`; the renew hook makes uhttpd reload the certificate. acme.sh reuses valid validations ("already verified"), CAA is still checked at issuance. Without touching the real configuration, a pin can be tried beforehand against staging (`--server letsencrypt_test`) with a temporary `--home` and a copy of the account key.
- **Way back:** for Tofu, a `removed` block with `destroy = false` per resource releases the sections without touching them. uapi: `apk del uapi` and remove the `ucode_prefix` entry for `/api/v4` from `uhttpd.main`. The certificate: delete the cert section in `/etc/config/acme` and reset `uhttpd.main.cert`/`key` to `/etc/uhttpd.crt`/`.key`. None of it touches the DNS records.

### Backup uplink

**Planned, not installed.** Nothing here runs on gruffi yet, and the image and the first-boot settings are what they were without it: the failover is a switch in `openwrt/gruffi/uci.nix` (`failover`, off by default; `GRUFFI_FAILOVER=true` for `gen-files.sh`, `FAILOVER=1` for `build.sh`, `--failover` for `dryrun.sh`). The ports table, the PPPoE line and LLDP above describe gruffi as it runs. This section says what the switch does once it is on.

nixlab#1445, decision 3a in nixlab#1412: when the Telekom line (PPPoE `wan` on `lan2.7`) is down or dead behind the session, gruffi sends IPv4 over the RUTX50 in its uplink role (`cubbi`, `openwrt/cubbi`, nixlab#1444), and returns to the line by itself. mwan3 does it, the settings are `failoverLines` in `openwrt/gruffi/uci.nix`.

- **Port and addresses:** `wanb` on a copper port of its own, outside the bridge; the SFP+ cage stays a spare trunk (decision of 2026-12-16). Which port is still to be decided (nixlab#1445): `uci.nix` has `lan8` as the proposal, since the Omada EAP660 HD there is cold standby with its injector unplugged. Addresses: the inventory network `home-uplink-backup` (`203.0.113.0/29`), shared with `openwrt/cubbi/uci.nix`; the RUTX50 is the first address (`.1`, the gateway), gruffi the second (`.2`). Metric 20; `wan` keeps netifd's default metric 0. `wanb` is in the `wan` zone: masquerading, MSS clamping, every forwarding to wan. The RUTX50 masquerades to its modem once more (double NAT).
- **Tracking:** ping to `1.1.1.1`, `9.9.9.9` and `8.8.8.8` over each uplink; an uplink is up while two of them answer. A check every 10 s, every 5 s while the state changes; offline after 5 failed checks in a row (about 25 s), online again after 5 good ones, so short blips move nothing. mwan3 flushes conntrack only when an uplink goes down (`ifdown`), not on its tracking verdict (`disconnected`): a false positive must not reset the clients' connections while the line works. After a failover, connections that were open over the dead uplink time out and start again over the other one.
- **Policy:** `failover`, `wan` first, `wanb` second, for all IPv4 (`default_v4`), gruffi's own traffic included (DNS to ffmuc, NTP, acme.sh). `last_resort default`: when no uplink is online by tracking, the main table routes, as without mwan3. Targets that stop answering pings cannot cut gruffi off while the line works.
- **IPv6: best effort, so in practice none.** The clients' global addresses come from the Telekom prefix (DHCPv6-PD on `wan6`) and do not work over LTE; there is no NPTv6 or NAT66. mwan3 handles IPv4 only, `wan6` keeps its own default route. During a failover IPv6 to the internet is gone, and clients fall back to IPv4 (Happy Eyeballs). The ULAs stay routed inside the home networks.
- **Not over the backup:** cake (SQM is on `pppoe-wan` only), the dyndns name (keeps the Telekom IPv4 until the line is back), incoming connections from the internet (none on gruffi anyway).
- **NetBird:** NetBird marks its own packets with `0x1BD00`–`0x1BDFF` and sends everything whose mark is not exactly `0x1BD00` into its table 7120 (ip rules 105 and 110). mwan3's default mask `0x3F00` reads those marks as its blackhole value and cuts NetBird off. gruffi uses `mmx_mask 0x1C00`: every NetBird mark has all three bits set, which is mwan3's "default" value. mwan3 then neither changes nor reroutes NetBird's packets, its own ip rules start at priority 1001, after NetBird's. NetBird's own traffic (signal, relay, WireGuard) would then follow the main table and stay on the line while the PPPoE session is up but dead. So `/etc/mwan3.user` (mwan3's hotplug, on `ifup`, `ifdown`, `connected` and `disconnected`) and cron every minute run `/usr/sbin/mwan3-netbird`: while `wan` is offline by tracking and `wanb` online, it adds the ip rule `fwmark 0x1bd00/0x1ff00 lookup <wanb's table>` at priority 108 (after NetBird's 105, before its 110), and removes it on failback. It works from the tracking state, not from the event, so a stale rule goes on the next event, on `ifup` of `wan` and at boot (the rule does not survive a reboot), and at the latest after a minute. NetBird's own configuration, its rule 110, `iifname "wt0" accept` and table 7120 stay as they were. The dry run checks this with stand-ins for NetBird's rules, table and mark: mark unchanged, rule 108 while `wan` is offline and the marked packets over the backup, the rule gone after failback, a stale rule removed on `ifup`.
- **Left alone:** the modem's network on `lan2` (`203.0.113.0/24`) and every home network are directly connected, so mwan3 gives them the main table. The WDS links are in the bridge (layer 2) and never see mwan3.
- **Packages** (`config.seed.failover`, added to `config.seed` only by `FAILOVER=1 build.sh`; `config.seed` itself is unchanged): `mwan3` (2.12 in the packages feed, not native nftables yet; the version at gruffi's tree commit is to be read from that tree's feed before the live install), `iptables-nft`, `ip6tables-nft`, `ipset`, `iptables-mod-conntrack-extra`, `iptables-mod-ipopt`. Dependencies pulled in: `rpcd-mod-ucode`, `jshn`, `kmod-nft-compat`, `kmod-ipt-conntrack-extra`, `kmod-ipt-ipopt`, `kmod-ipt-ipset`. The nft-backed iptables put mwan3's rules into `table ip mangle` next to fw4's `inet fw4`. Never `iptables-zz-legacy`: `inner.sh` stops the build if it is selected.
- **Metrics and alerts:** see [Metrics](#metrics-1), "Uplinks".

**Installing it live** (Claude Code, with the user's OK; no reflash). Each step is from gusto, `eval_uci` as in `gen-files.sh`:

0. Before: the port is decided and the user has freed it (the device on it moved), the RUTX50 is configured (nixlab#1444).
1. Build in gruffi's build tree on ursalia at the same tree commit as the running image (`BUILDINFO`) with `FAILOVER=1 nix develop -c openwrt/gruffi/build.sh`. Note the version of `mwan3` in that tree's feed. Never packages from the snapshot feed (ABI drift). For `eval_uci` below, use `GRUFFI_FAILOVER=true`.
2. On gruffi, see what is already there: `apk info -e iptables-nft iptables-zz-legacy ip6tables-nft ipset mwan3 kmod-nft-compat kmod-ipt-conntrack-extra kmod-ipt-ipopt kmod-ipt-ipset`. If `iptables-zz-legacy` is installed (sqm-scripts can pull it in), replace it with `iptables-nft` in the same `apk` call.
3. Copy the APKs to `/tmp/failover/` and install them: `apk add --allow-untrusted --no-network /tmp/failover/*.apk`. Kmods built later can fail on the kernel's package hash, as `kmod-veth` did. If apk refuses them, stop here: the question is open in nixlab#1445.
4. Arm the way back first. Copy `/etc/config/{network,dhcp,firewall,mwan3,prometheus-node-exporter-ucode}` to `/tmp/failover/`, write the rollback with `eval_uci failoverRollback | ssh gruffi 'cat > /tmp/failover/rollback.sh'`, and start the timer on gruffi: `touch /tmp/failover/armed; ( sleep 900; [ -f /tmp/failover/armed ] && sh /tmp/failover/rollback.sh ) </dev/null >/tmp/failover/rollback.log 2>&1 &` (no `nohup` on gruffi: a timer started with it never runs). The rollback undoes only what step 5 and 6 change: mwan3 stops and is disabled, NetBird's rule 108 goes, `wanb` and its dhcp and firewall entries go, the port is in the bridge and its VLANs again. It **leaves behind**: the mwan3 config (its sections in `/etc/config/mwan3`), the exporter's `collector mwan3` section, the two cron lines (`mwan3-stats` keeps writing, `mwan3-netbird` finds nothing to do), `/etc/mwan3.user`, the scripts, the new `node-exporter` init file and the packages. They do no harm without mwan3; the next image drops them.
5. Settings: `eval_uci failoverPrepare | ssh gruffi sh`, then `eval_uci failoverBatch | ssh gruffi 'uci -q batch; uci commit'` (`;`, not `&&`: the batch's `delete` lines may find nothing to delete). Then the new files from `gen-files.sh` (run with `GRUFFI_FAILOVER=true`): `/usr/sbin/mwan3-stats`, `/usr/sbin/mwan3-netbird`, `/etc/mwan3.user`, `/usr/share/ucode/node-exporter/lib/mwan3.uc`, `/etc/init.d/node-exporter`. Then the cron lines: `eval_uci failoverCron | ssh gruffi sh`, and `/etc/init.d/node-exporter restart`.
6. `/etc/init.d/network reload`, then check that `lan2` still receives (ping `203.0.113.201`), `fw4 reload`, `/etc/init.d/mwan3 enable`, `/etc/init.d/mwan3 restart`.
7. Check: `mwan3 status` (`wan` online; `wanb` down while unplugged), `ip rule show` (105, 110 as before, mwan3's from 1001, no 108), `netbird status` and a ping to a mesh peer, a client in each network on the internet, `curl -s 198.51.100.1:9100/metrics | grep gruffi_uplink`. Then `rm /tmp/failover/armed`.
8. Failover test with the user (`needs-hands-on`): plug in the RUTX50 (`wanb` online), pull the fibre or the modem's link cable, watch `mwan3 status`, `ip rule show` (108 while `wan` is offline) and `GruffiOnBackupUplink`, plug it back in, watch the failback (108 gone). Final check in nixlab#1412.

### Changes

Nothing on the device is changed by hand for good – changes go into `uci.nix` (or the inventory), then:

1. `nix develop -c openwrt/gruffi/build.sh` – build on ursalia (needs 1Password for sops).
2. `nix develop -c openwrt/gruffi/dryrun.sh` – runs the last build's `90-gruffi` in an OpenWrt x86 VM on ursalia (QEMU/KVM without a network device or watchdog device, the clients as namespaces inside the VM on veth ports named like gruffi's) and checks per network: DHCPv4 lease (pool, router, DNS), the first reservation, the RA (ULA prefix, DNS) with `rdisc6`, IPv6 per host (M flag, hostids, AAAA from the ULA and from a stand-in for the delegated prefix added after dnsmasq started, CNAMEs, fw4 rules by interface id), plus `fw4 check`, the number of DHCP ranges, the modem's access per zone, that only ursalia reaches the node exporter's port, what the mesh reaches behind gruffi (with NetBird's accept rule put in by hand), and DNS (`agh`'s and `main`'s settings, no DHCP in `agh`, the DNS groups' sets, the redirect by MAC, per network the redirects to `agh` with ursalia's exception and an answer through the fallback to `main`). With `--checkout --failover` (the failover is off by default, so a run without `--failover` skips this; it needs a run of its own, once) the failover is last (nixlab#1445): every check before it runs with mwan3 on and the backup port unplugged. Then wan becomes a static stand-in on `lan2.7` and the RUTX50 a namespace on the backup's port, both answering the tracking targets. The run checks mwan3's settings, `wan` active with `wanb` as backup, failover when the line stops answering behind a link that stays up, failback, the main table as last resort with the backup unplugged, `mwan3-stats`, NetBird's rule 108 (set while `wan` is offline, gone on failback, a stale one removed on `ifup`), and that NetBird's mark, ip rules and table 7120, the mesh and the modem's network stay as they were. The VM gets 900 s for it. With `--no-dhcpv4` it has to fail. Until nixlab#181 the dry run used privileged containers, which could reset ursalia through its hardware watchdog. The dry runs of the APs (`openwrt/ap/dryrun.sh`) and the GS1900 switches (`openwrt/gs1900-8hp/dryrun.sh`) now run in such a VM too, through the shared `openwrt/dryrun-vm.sh`; the WLAN bridges' runs in two VMs (`openwrt/bridge/dryrun.sh`).
3. Image to gusto and gruffi, compare SHA-256, `sysupgrade -T`, then `sysupgrade -n`.
4. Join gruffi to the mesh again: `sysupgrade -n` drops the registration and the old peer stays behind, so delete it in the NetBird dashboard first. `just netbird-key-gruffi` puts a new setup key on the clipboard, the join command is in `terraform/netbird/gruffi.tf`. Without `--management-url`, `netbird up` goes to NetBird's cloud.
5. Certificate and uapi again ([uapi and certificate](#uapi-and-certificate)): acme.sh comes with the image and gets a new certificate by itself, through the same ACME accounts as the image carries their keys (`just gruffi-acme-account-check`); uapi and its token do not – `just gruffi-uapi-install`, `just gruffi-uapi-token`, then `just gruffi-dns-plan` (empty).

For changes on the running device (test rules, reservations until the next build): set uci, `uci commit`, then `fw4 reload` or `/etc/init.d/dnsmasq restart` where that is enough. `/etc/init.d/network reload` is allowed (`wifi up`, `wifi down` and `wifi reload` trigger it too), but check afterwards that `lan2` receives, for example with a ping to the modem. On 2026-11-02 `lan2` stopped receiving after several reloads until a reboot; on 2026-11-06 that did not recur in 11 reloads on a newer image (nixlab#94). Changes to `lan2.7` or `wan` and to ports with a device attached are untested there, so prefer a reboot for those.

A way back for such a change: copy the files under `/etc/config` first, then `( sleep 900; [ -f /tmp/<dir>/armed ] && sh /tmp/<dir>/rollback.sh ) </dev/null >/tmp/<dir>/rollback.log 2>&1 &` and remove `armed` once checked. gruffi has no `nohup` (BusyBox without it): a timer started with `nohup` never runs (2026-12-10, nixlab#105).

### Measured performance

Measured on 2026-11-03 on the image from PR head `e3d333fa67` (xfr and iperf3, 8 s per run, 1/4/8 streams):

| Path | Link | Result |
| --- | --- | --- |
| lan4 → lan3, switched | 2.5G | 2.35 Gbit/s both ways, 0 retransmits |
| lan5 → lan3, routed | 2.5G | 2.31–2.34 Gbit/s |
| wan → lan3, routed | 10G | 2.34 Gbit/s (the 2.5G peer is the limit) |
| sfp → lan3 with Cisco SFP-H10GB-CU1M= or MikroTik S+RJ10 | 10G | 2.2–2.35 Gbit/s; the S+RJ10 gets 1.5 W and runs at 48–55 °C |
| iperf3 to gruffi itself via wan or sfp | 10G | 9.39 or 9.31 Gbit/s from gruffi, 4–4.6 Gbit/s to gruffi (its CPU as the receiver) |
| two 10G clients between wan and sfp, one VLAN (tagged on sfp) | 10G | ~2.8 Gbit/s – bridged in software (no flow in the PPE) |

So the ports are clean up to what the peers can do; details in nixlab#94 and in the [report in the PR](https://github.com/openwrt/openwrt/pull/26215#issuecomment-6609794789).

### Known issues

- **Wi-Fi module can go missing** (nixlab#93): from 2026-11-02 to 2026-11-06 both PCIe controllers got no link at boot (`PCIe link down, current LTSSM state: detect.quiet`, probe -110), reboots included. The first 30 s power cut cleared it; since then the module has come up on every boot, warm and after 2 s without power too. The trigger is unknown. If it returns: save `dmesg`, then 30 s without power. Without the module the power strip is unreachable, so press its button on site and plug in ap-og. Since 2026-11-07 the alert GruffiWifiMissing reports it, and Home Assistant also sends a push when the strip is out of reach (nixlab#191).
- **`network reload` with a check afterwards** (nixlab#94, see [Changes](#changes)).
- **lan4/lan5** received nothing on older images – fixed in the PR by the MDI swap patch (`967-54`); from head `e3d333fa67` on, `ethtool -S lanN` also shows the YT9224 hardware counters (`967-55`).
- **First boot after a power cut:** PPPoE often needs one or two PADO timeouts (35 s each) because the old session still hangs at the ISP; after a warm reboot PPPoE is up at once.

### Power watchdog

`gruffi-power-watchdog` on ursalia notices that gruffi is dead, and reaches the strip that powers it over Bluetooth LE, because ursalia has no network path to `shelly-strip-og-flur` without gruffi. **It is a dry run: it logs when it would power-cycle gruffi and cannot switch.** Code: `pkgs/gruffi-power-watchdog`, `hosts/ursalia/gruffi-power-watchdog.nix`; state and next steps in nixlab#177.

ursalia (`lan3`), zorlock (`lan4`) and homeassistant (`lan7`) are wired directly to gruffi, so a cable link or another LAN device says nothing about gruffi. The second sign is the strip's own Wi-Fi state, read over BLE, since the strip joins gruffi's WLAN:

| gruffi answers ping in the LAN | Strip's Wi-Fi | Meaning | Decision |
| --- | --- | --- | --- |
| no, for 10 min | disconnected, for 10 min | gruffi off or dead | `would-cycle` |
| no | connected | cable, NIC, or gruffi half alive | `lan-down-wifi-up`, nothing |
| yes | any | gruffi is alive | `healthy`, nothing |

Brakes: nothing in the first 10 minutes after ursalia boots, at most one action in 30 minutes and 3 in all, then it stops until `gruffi-power-watchdog reset`. BLE without an answer never counts as evidence. A BLE read once a day keeps the path checked (alert `GruffiWatchdogBleStale`).

**Before planned work on gruffi** (sysupgrade, a flash, long maintenance), in a root shell on ursalia:

```bash
gruffi-power-watchdog hold 2h "sysupgrade"
```

```bash
gruffi-power-watchdog release
```

A hold lasts at most 24 hours and ends by itself. `gruffi-power-watchdog status` shows the hold and the count.

**Pairing the strip**, once, while gruffi works. Until then every BLE read fails and the decision stays `lan-down-witness-unknown`. Enable BLE RPC, open pairing, then on ursalia pair with `bluetoothctl` (`agent NoInputNoOutput`, `default-agent`, `scan le`, `pair 00:00:5E:00:53:19`). The BLE address is the strip's Wi-Fi MAC plus 2.

```bash
ssh gruffi "wget -qO- 'http://203.0.113.19/rpc/BLE.SetConfig?config=%7B%22rpc%22%3A%7B%22enable%22%3Atrue%7D%7D'"
```

```bash
ssh gruffi "wget -qO- 'http://203.0.113.19/rpc/BLE.StartPairing?timeout=180'"
```

BLE needs the kernel's supervision timeout raised: with the default 420 ms, 6 of 10 connections dropped at -84 dBm with `Connection Timeout (0x08)`, with 6 s none did (`ConnectionSupervisionTimeout=600`). BlueZ reports such a drop as ATT error `0x0e`; the strip does not send it. The strip's RPC runs over GATT as described in Mongoose OS' [rpc-gatts](https://github.com/mongoose-os-libs/rpc-gatts/blob/fa706f66f4bf3632c042248dbf0bf98b5dd60f73/README.md) (Cesanta) and Shelly's [BLE documentation](https://shelly-api-docs.shelly.cloud/gen2/ComponentsAndServices/BLE/).

### Troubleshooting

| Symptom | Cause and fix |
| --- | --- |
| SSH to gruffi: "Permission denied (publickey)" with "communication with agent failed" | The 1Password SSH agent wants the key `gruffi.homelab.example` approved (again) – confirm the dialog in 1Password |
| "Host key verification failed" after an upgrade | `sysupgrade -n` creates new host keys; compare the new fingerprint with the one from the upgrade check and put it into the inventory (`hosts.gruffi.sshHostKeys`) |
| "No route to host" to LAN addresses from the Claude app's terminal pane | The app lacks the macOS "Local Network" permission; Terminal.app works |
| From gusto on a cable into the server network "Connection refused" although the peer runs | `netbird down` removes the server network's route including the direct route over the cable; traffic then goes via gruffi, which rejects forwards within one zone. After `netbird down`, switch the network interface off and on once |
| A USB adapter only does ~300 Mbit/s | It is attached at USB 2.0 (`ioreg -r -c IOUSBHostDevice -l -w0`, `UsbLinkSpeed` = 480000000) – another cable or straight into the Mac |
| No DHCP in a network | `grep dhcp-range /var/etc/dnsmasq.conf.*` – missing ranges mean `dhcpv4=server` is missing |

Next: [Conventions](#conventions-1).

## netdebug – the network test box

This page describes the network test box: a NanoPi R5S that runs NixOS headless for network debugging and testing (admin/nixlab#1861). It covers the layout, the port names, the fallback access, what to do when the box is lost and how to capture remotely. The behaviour is specified in `modules/netdebug/SPEC.md`; the module is `modules/netdebug/`, the programs are `pkgs/netdebug/`.

### Layout

The box has two sides, kept apart by a network namespace.

- The **test side** is the default namespace. It holds the two 2.5G ports `t1` and `t2`. A shell, also one reached over SSH, lands here.
- The **management side** is the namespace `mgmt`. It holds only the 1G port `mgmt` and a declared management uplink (a phone or USB adapter). DHCP, IPv4 link-local, mDNS, time sync, `nix-daemon` and, if enabled, NetBird run here.
- SSH listens in `mgmt` only. `sshd` itself runs on the test side, so a login shell sees the test ports.
- Nothing routes between the two sides. A namespace is no protection against root.

```mermaid
flowchart LR
  admin[Admin Mac] -- SSH, mDNS --> mgmt
  subgraph box[netdebug box]
    subgraph ns[namespace mgmt]
      mgmt[mgmt 1G]
    end
    subgraph test[test side]
      t1[t1 2.5G]
      t2[t2 2.5G]
      shell[login shell]
    end
  end
  t1 --- dut[network under test]
  t2 --- dut
```

The test ports start **passive**: link up, no address, not one frame sent. `netdebug-settings` changes their mode at run time; `netdebug-fw` opens the test firewall for a limited time.

### Port names and case labels

The names come from systemd `.link` files that match the hardware path, so they do not depend on probe order.

| Name | Speed | Case label | Side |
| --- | --- | --- | --- |
| `mgmt` | 1G | to be confirmed on the hardware | management |
| `t1` | 2.5G | to be confirmed on the hardware | test |
| `t2` | 2.5G | to be confirmed on the hardware | test |

The board layer sets the matches. The mapping to the labels is filled in after the hardware test of #1861.

### Fallback access

- **Status screen:** the first console (HDMI) shows the host name, the image version, the mDNS name and every port with its link state. The management addresses are on it, so you can read where to connect. It needs no login and shows no secret.
- **Direct cable:** the `mgmt` port takes an IPv4 link-local address (169.254.0.0/16) without a DHCP server. A Mac on a direct cable reaches it as `<hostname>.local`.
- **Serial console:** the serial port keeps a getty. How a login works there is still open (see `SPEC.md`, "Open questions"): the login user has no password.

### Read-only system

The system partition is never written while the box runs. Root is a tmpfs, the Nix store is a read-only squashfs image under a tmpfs overlay, and the journal stays in RAM. Only the partition `persist` survives a reboot: SSH host key, machine ID, saved clock, saved settings and, if enabled, the NetBird state. A power cut at any moment leaves a bootable system.

Updates mean writing the image again (SD card or rescue boot) until #2045 brings A/B updates.

### When the box is lost

The host key and, if enabled, the NetBird state lie **unencrypted** on `persist`. The board has no TPM. If the box is lost or stolen:

1. Remove its NetBird peer in the NetBird management (only if NetBird was enabled).
2. Drop its SSH host key from the known hosts of the admin machines.
3. Nothing else: the authorised keys on the box are public keys only, and the image holds no setup key.

### Remote capture with Wireshark

Wireshark runs on the Mac, not on the box. Capture over SSH with `dumpcap`, which the login user may run without root:

```sh
ssh netdebug@<hostname>.local dumpcap -i t1 -w - -q | wireshark -k -i -
```

Use a capture filter on the box (`-f 'not port 22'` is not needed: SSH runs on `mgmt`, not on the test port).

### Virtual box

`just netdebug-vm` is not there yet. Until then, the interactive test driver gives the same two-box setup:

```sh
nix build .#legacyPackages.x86_64-linux.netdebug-tests.isolation.driverInteractive
result/bin/nixos-test-driver
```

## cubbi – the fallback router

cubbi is Homelab's fallback device (decided 2026-12-11, admin/nixlab#1412): a Teltonika RUTX50 with a 5G modem, running OpenWrt instead of RutOS. One image, two roles switched at runtime: in the **uplink** role it is gruffi's backup line, in the **router** role it stands in for gruffi with the home networks and WLANs. The recipe is `openwrt/cubbi/` (admin/nixlab#1444). It runs OpenWrt since 2026-12-21 and stands next to gruffi for good, in the uplink role; gruffi's side of the failover is still to come (#1445). The host was called `rutx50` until 2026-12-16; the name cubbi was chosen then (#1444).

### Overview

| | |
| --- | --- |
| Hardware | Teltonika RUTX50: Qualcomm IPQ4018 (4 × Cortex-A7), 256 MiB RAM, NOR + NAND flash; Wi-Fi 5 (2.4 and 5 GHz, ath10k); 5G modem Quectel RG501Q-EU on USB; 5 Ethernet ports (WAN, LAN1–LAN4); 4-pin I/O connector (DIN1, DOUT1) |
| System | OpenWrt, built from the head of [openwrt/openwrt#27165](https://github.com/openwrt/openwrt/pull/27165) ("ipq40xx: add Teltonika RUTX series and fix booting with U-Boot v2.27"), as it is: no cherry-pick onto main, no DTS patch of our own. `BUILDINFO` next to the images records the PR head and its base on main |
| Bootloader | Teltonika's U-Boot, unchanged (see [U-Boot v2.27](#u-boot-v227)) |
| Configuration | everything at first boot from `/etc/uci-defaults/90-cubbi`, generated by `openwrt/cubbi/uci.nix` from the inventory and the shared modules (`openwrt/wlans.nix`, `openwrt/luci.nix`, `openwrt/sshd-admin-exempt.sh`, the node exporter's `os_release.lua`) |
| Built | on ursalia in the container `openwrt-cubbi` (`openwrt/cubbi/build.sh`, gruffi's build environment) |
| Checked | `checks.x86_64-linux.openwrt-cubbi` (`tests/openwrt-cubbi.nix`): first boot, then router, then uplink again, in a VM |
| Installed | 2026-12-21, from RutOS with the factory image (see [Flashing](#flashing)); later images with `sysupgrade -n` |
| Unit | hwver 0202, Teltonika U-Boot 3.0 r16279, RutOS 7.21.3 kept on the second firmware set (`rootfs_1`, mtd17) |
| Access | OpenSSH, gusto's key only (`hosts/gusto/ssh/cubbi.homelab.example.pub`, `ssh cubbi`), from the lan zone: the port to gruffi and, in the router role, the private network. LuCI over HTTPS from there; its Let's Encrypt certificate is for the mesh name `cubbi.peer.homelab.example`. Both also over the mesh for the admin devices, see [Emergency access](#emergency-access-netbird) |
| Secrets | the WLAN keys (`wifi_psk_*`) from `openwrt/gruffi/secrets.yaml`, shared with gruffi and the APs; `root_password_hash` and `sim_pin` (the SIM's PIN) from `openwrt/cubbi/secrets.yaml` (sops) – created by Claude Code (#1412); `gen-files.sh` stops without them. The root password is the 1Password login "cubbi root", root's SSH key the 1Password key "cubbi.homelab.example" |

### Files

| File | Content |
| --- | --- |
| `openwrt/cubbi/uci.nix` | Both roles' settings: ports, the transfer network, the modem, the router role's networks with gruffi's addresses and pools, zones, the WLANs (disabled until the router role), the settings of `travelctl role` |
| `openwrt/travelctl/files/travelctl` | The role switch (`travelctl role`), installed as `/usr/sbin/travelctl`: the script alone, without travelctl's daemon, hotplug hook or DNS packages |
| `openwrt/cubbi/gen-files.sh` | The image's `files/`: SSH key and sshd drop-in, the first-boot script with the secrets from sops, travelctl, the collector |
| `openwrt/cubbi/config.seed` | Target, package selection (OpenSSH instead of Dropbear, LuCI, QMI, node exporter, NetBird) |
| `openwrt/cubbi/build.sh`, `inner.sh` | Starts the build on ursalia (detached, incremental, state in `/var/lib/openwrt-build/cubbi`); `build.sh log`, `build.sh fetch` |
| `openwrt/cubbi/quick-inner.sh` | `build.sh quick`, see [Building](#building) |
| `openwrt/cubbi/modem-watchdog`, `modem-watchdog.init` | see [Modem watchdog](#modem-watchdog) |
| `terraform/netbird/fallback-router.tf` | cubbi's NetBird group, setup key and policies |
| `openwrt/cubbi/mobile-leds`, `mobile-leds.init` | network type, signal and SIM LEDs from uqmi, and the state file for the [signal metrics](#metrics-and-certificate) (OpenWrt has no trigger for them), enabled on first boot; the test report for openwrt/openwrt#27165 was posted 2026-12-21 |
| `openwrt/uplink-speed/`, `openwrt/cubbi/uplink-speed.init` | latency every minute and the hourly speed test, the same on gruffi ([Speed and latency](#metrics-and-certificate)), enabled on first boot |

### Roles

Both roles keep the modem as WAN (`wwan`, QMI on `/dev/cdc-wdm0`; SIM with a PIN, the APN is in `uci.nix`, IPv4 only behind CGNAT). The WAN port keeps the board's `wan`/`wan6` (DHCP) with a higher metric, for a cable uplink behind the modem.

| | uplink (default after a flash) | router |
| --- | --- | --- |
| LAN1 | `uplink`: transfer network to gruffi, the inventory network `home-uplink-backup` (`203.0.113.1/29`, gruffi `.2`), no DHCP; NAT to the modem | in the bridge `br-private` |
| LAN2–LAN4 | unused | in `br-private` |
| Networks | – | `private`, `iot`, `guest` (the zones of `openwrt/wlans.nix`) with gruffi's addresses (`198.51.100.101`, `.194.1`, `.195.1`) and DHCP pools from the inventory; IPv4 only |
| Wi-Fi | off | the home WLANs of `openwrt/wlans.nix` on 2.4 GHz (channel 6) and 5 GHz (channel 36) |
| Firewall | lan zone: `uplink` (and `private`, down) | lan zone `private`; `iot` and `guest` only DHCP and DNS to the router and out to the WAN |
| Node exporter | on every interface; the zones let in `lan` and `mesh` only | the same |

The router role takes gruffi's gateway addresses, so clients keep their configuration. It is meant for when gruffi is gone: with gruffi still on the same network there would be two gateways with one address. The user's answers of 2026-12-16 (#1444) widen this: all of gruffi's networks with a trunk port and gruffi's DHCP reservations, and VRRP between gruffi and cubbi so the gateway addresses move by themselves. Neither is built yet; see [Open](#open-1).

### Switching

```
travelctl role status
travelctl role router
travelctl role uplink
```

A switch only changes uci (the interfaces' `disabled`, the ports of `br-private`, the WLANs' `disabled`) and reloads netifd, Wi-Fi, dnsmasq, fw4 and the exporter: no reflash, no reboot. The role is `travelctl.role.mode` and survives a reboot. The switch is part of `travelctl` (`openwrt/travelctl`, the travel router chummi's tool) since 2026-12-16 (answer 1b in #1444); until then it was a separate `fallbackctl`. The board has no mode switch; DIN1 could become one later (#1412: measure first).

### Emergency access (NetBird)

cubbi is a NetBird peer of its own (`cubbi`, admin/nixlab#2178), in both roles. With its own 5G uplink it stays reachable when gruffi or the fibre line is down, which is when the router role is switched on. The admin devices reach it with SSH, LuCI and ping, ursalia for [metrics and the certificate](#metrics-and-certificate), nobody else (`terraform/netbird/fallback-router.tf`). cubbi itself reaches nothing in the mesh, forwards nothing between the mesh and its networks, and does not use the mesh's DNS (`--disable-dns`).

NetBird accepts traffic on `wt0` ahead of OpenWrt's firewall zones, so its policies decide who gets in; the zone `mesh` in `uci.nix` holds the same limits as a second line. Joined and tested on 2026-12-22 over the 5G line: peer to peer from gusto with about 45 ms, back on the mesh within 2 minutes after a reboot, NetBird uses about 54 MB of the 256 MB RAM.

The join is done by hand, once per flash: `sysupgrade -n` wipes NetBird's state. Run `just netbird-key-cubbi` (setup key on the clipboard, one-off, valid for 24 h), then the join command in `terraform/netbird/fallback-router.tf`; delete the old peer in NetBird before, or the new one gets another name.

### Metrics and certificate

Both come from ursalia over the mesh (policy `ursalia-to-cubbi`: tcp 9100, 443 and 22), so they need no port on gruffi and go on when gruffi is down.

- **Metrics:** vmagent scrapes the node exporter once a minute (`hosts/ursalia/scrape-openwrt.nix`), about 1 GB a month over the SIM, which has a flat rate. cubbi is in the dashboard "Hosts Overview"; `TargetDown` reports it after 15 minutes without an answer.
- **Signal:** `mobile-leds` asks the modem once a minute and leaves RSRP, RSRQ, RSSI, SNR, radio technology, operator and the SIM's state in `/var/run/mobile-signal`; `openwrt/cubbi/cellular.lua` exports them as `nixlab_cellular_*`. The dashboard "Mobile connection" shows them together with SIM 1/2 (which slot the board connects to the modem; the other one is invisible to it) and the traffic of `wwan0` per day and over 30 days. Alerts: `CellularDown`, `CellularSignalWeak`, `CellularSignalNoisy`, `CellularReadStale` ([Monitoring](#monitoring)). As long as the modem is cubbi's only uplink, an outage shows as `TargetDown`, because the metrics travel over the same line.
- **Speed and latency:** `uplink-speed` (`openwrt/uplink-speed`, the same on [gruffi](#metrics-1)) pings `speed.ffmuc.net` (Freifunk Munich) once a minute and tests the speed there once an hour, at a random minute from 5 to 24 (gruffi: 35 to 54, so the two never test at the same time): 10 s download, 5 s upload, with 4 connections over `wwan0`. At 168 Mbit/s down and 91 up (2026-12-22) one test moves 246 MB, about 177 GB a month, on a flat rate. In the router role it does not test. Stop it with `/etc/init.d/uplink-speed stop`, for good with `disable`. The metrics are `nixlab_uplink_ping_*` and `nixlab_uplink_speedtest_*`, on the dashboards "Mobile connection" and "Internet lines".
- **LuCI certificate:** `luci-cert-push` on ursalia, see [Certificate for the LuCI of an OpenWrt device](#certificate-for-the-luci-of-an-openwrt-device). Its SSH key may only run `/usr/libexec/luci-cert-install`. After a flash the self-signed certificate is back until the next run (every 6 hours); it needs the NetBird join and the new `sshHostKeys` in the inventory, deployed on ursalia.

### Modem watchdog

`/usr/sbin/modem-watchdog` (service `modem-watchdog`) pings `1.1.1.1` and `9.9.9.9` through the modem's interface once a minute; one answer is enough. After 3 failed rounds it restarts `wwan`, after 5 more it pulses the modem's reset line (`modem_reset`) and starts `wwan` again, then it waits an hour before it starts over. Tried on the unit on 2026-12-22: the reset makes the modem's control device go away and come back within about 12 seconds; after `ifdown wwan` the connection was back in just under 4 minutes, and netifd alone did not bring it back within a minute after a reset. It logs each step (`logread -e modem-watchdog`) and never calls `uqmi`, which would block the modem while the connection is being set up. To keep `wwan` down on purpose, run `/etc/init.d/modem-watchdog stop` first.

### Building

| Command | Result |
| --- | --- |
| `PR_HEAD_EXPECTED=<commit> openwrt/cubbi/build.sh` | the tree build on ursalia, incremental; also leaves an Image Builder of this tree |
| `openwrt/cubbi/build.sh quick` | an image from that Image Builder with the current `files/` and package list, in minutes. Kernel, PR head and package versions stay those of the tree build |
| `openwrt/cubbi/build.sh fetch`, `fetch-quick` | the images of the one or the other to `~/Downloads/cubbi` |

There is no official Image Builder for the device while openwrt/openwrt#27165 is open. The own one holds only packages built in the tree: a package new to `config.seed` needs one tree build first.

### Flashing

Later images: `sysupgrade -n` with the sysupgrade image, then the NetBird join. Without `-n`, the first-boot script would run over the kept configuration.

The first install from RutOS, as done on 2026-12-21 (#1412):

1. In RutOS, read `mnf_info` (hwver, serial, MACs) and the U-Boot version, back up the configuration. Do not update RutOS.
2. OpenWrt goes to the first firmware set (mtd16), so RutOS has to run from the second (`primaryboot` 1). If it does not, install the same RutOS version once more through its web UI, which writes the other set (`sysupgrade` in the shell refuses Teltonika's image).
3. The factory image is a raw UBI image that the web UI does not take. In the RutOS shell: `ubiformat /dev/mtd16 -y -f factory.ubi`, set `primaryboot` to 0 and write the bootconfig blobs to mtd2 and mtd3, as described in [openwrt/openwrt@844bb4bf](https://github.com/openwrt/openwrt/commit/844bb4bfad84). Reboot.
4. That first image was a plain build of openwrt/openwrt#27165; cubbi's own image followed with `sysupgrade -n`.
5. First boot: uplink role, `203.0.113.1` on LAN1, no DHCP. The computer needs an address in `203.0.113.0/29`.

#### Hardware revisions

Teltonika's units differ by `tlt-mnf,hwver`: below 400 and from 400 on. From 400, modem reset and power move to shift_io 16/17, SIM select to 20, the SIM LEDs to 18/19, the power LED to 1, DOUT1 from shift_io 10 to 0. openwrt/openwrt#27165 has one device tree; a kernel fixup disables the nodes of the other revision by `tlt-mnf,hwver`, read from U-Boot's `hwver=`. So the recipe is the same for both. This unit is hwver 0202, the layout below 400.

#### U-Boot v2.27

Teltonika U-Boot v2.27 boots a FIT image only through a `conf_mdtb@N` configuration; an image without them does not boot ([openwrt/openwrt#25916](https://github.com/openwrt/openwrt/issues/25916)). openwrt/openwrt#27165 builds them. Images from before that PR, or from main without it, can leave a unit with U-Boot v2.27 in the recovery loop. This unit's U-Boot calls itself 3.0 (r16279, 2026-03-20) and has the `conf_mdtb@N` selection too, although it came with RutOS 7.21.3: only an image from openwrt/openwrt#27165 boots on it.

### Way back to RutOS

- RutOS 7.21.3 is still on the second firmware set (mtd17); selecting it means setting the bootconfig back to that set.
- Teltonika's U-Boot has a web recovery: hold the reset button for more than 5 seconds while powering on (there is an upper limit too), set a static address in `192.168.1.0/24` on a LAN port and upload a RutOS image at `http://192.168.1.1`. Found in the U-Boot binary, not tried yet.
- Backups are on gusto in `~/.local/share/rutx50/`: the RutOS configuration and a raw dump of the MTD partitions except the two firmware sets, both from 2026-12-21. They hold secrets and exist only there.

### VRRP with gruffi (switch, off by default)

Built behind `vrrp` in `openwrt/cubbi/uci.nix` (`VRRP=1 openwrt/cubbi/build.sh`, `CUBBI_VRRP=true` for `gen-files.sh`); the default image is unchanged. Decisions 3, 4, 8a, 9a, 10a in #1444. With it on:

- **Trunk:** `lan1` carries the five home VLANs (191–195) and the transfer network (VLAN 148) tagged, and nothing untagged. The uplink interface becomes `lan1.148`. `lan2`–`lan4` are the untagged ports of `br-private` in the router role.
- **Addresses:** cubbi is in every home network all the time (`server`, `mgmt`, `private`, `iot`, `guest`) with the last host address of the network (`.254` in a /24; derived from the inventory, never gruffi's address or one in the DHCP pool), in both roles. gruffi's `.253` and the virtual gateway address `.1` are gruffi's side.
- **keepalived:** one `BACKUP` instance per network on `br-<zone>`, priority 100 (gruffi must be higher), VRID = the network's VLAN id, the gateway address (gruffi's, from the inventory) as the virtual address, set through an `ipaddress` section per network. Each instance has a `name`, without which OpenWrt's init script skips it. IPv4 only.
- **DHCP:** `/etc/init.d/cubbi-vrrp-guard` creates, before dnsmasq starts, an nft table that drops DHCP requests on every home bridge; the hotplug handler `/etc/hotplug.d/keepalived/10-cubbi-vrrp` (called by OpenWrt's keepalived init script on every state change) takes a bridge out of it only on `NOTIFY_MASTER` (a table in memory, no flash writes). So cubbi answers no DHCP while it is not master, also if keepalived never starts. Clients get the virtual address as gateway and DNS (DHCP options 3 and 6). DNS is the plain dnsmasq.
- **Firewall:** each isolated home network accepts VRRP (IP protocol 112) at input, so cubbi hears gruffi; `private` does through the lan zone. `server` and `mgmt` are zones as on gruffi (input rejected except DHCP, DNS and VRRP, forwarding to the WAN); only `mgmt` reaches the router's SSH and LuCI (22, 80, 443), as in `docs/plan-heimnetze.md`. The services from `private` into `server` and gruffi's per-host rules are not on cubbi yet (see the question in the PR).
- **Transfer VLAN:** read from the inventory network `home-uplink-backup` (`vlan: 148`), not fixed in the recipe.
- **`travelctl role router`** stays as a manual override; the home networks are not switched by it with VRRP.

Not covered: gruffi's keepalived and the `lan8` trunk (#1445), the firewall policy of `server` and `mgmt` on cubbi (WAN only plus DHCP and DNS for now), DHCP reservations, the transfer VLAN id in the inventory, tests in the VM (only an evaluation check, `tests/openwrt-cubbi.nix`).

### Open

- gruffi's side of VRRP: keepalived, the trunk on `lan8`, real addresses next to the virtual ones (#1445).
- IPv6 towards the LAN in the router role.

## Conventions

- One git worktree per topic (`.worktrees/<topic>`), removed and its branch deleted when done. Tofu state always stays in the main checkout (encrypted and committed, see [Tofu state](#tofu-state)).
- Plan first, implement after approval.
- Subdomains: the product name for services behind SSO and mesh-only ones (`mealie`, `grafana`), a neutral or established name for public ones without SSO (`cloud`, `short.homelab.example`); scheme and renames in #603.
- New web services on grammi use PostgreSQL instead of SQLite.
- Dual stack wherever possible.
- API first: a service or tool with something to show or do exposes it through an API (HTTP/JSON, ubus, CLI with JSON output) first; UIs, dashboards, docs generators and scripts are clients of it and compute nothing on their own. The API carries a schema version. Prometheus metrics count as an API: their contract is the metric names and labels, and they need no schema version; whatever emits JSON (HTTP, ubus, CLI, state file) carries one.
- Code comments explain the *why*, including the mistakes that led to a decision, with a date.
- Logging in the lab's own code: log the outcome of a step, not only that it ran, and when the log cannot answer a question, extend the logging instead of guessing. No format is required. Since 2026-12-17.
- Code comments, commit messages, changelogs, issues, pull requests, comments and templates in English only (since 2026-12-14, #1422); the project documentation on the site exists in German and English. Chat with the user is German.
- Releases and changelogs for tool repos (#1584): every release is an annotated, signed tag `vX.Y.Z` (CalVer repos keep their scheme) plus a `CHANGELOG.md` section headed `## vX.Y.Z – YYYY-MM-DD` (en dash, newest first, optional `## Unreleased` on top): one summary line, then bullets. The GitHub release is created by CI when the tag is pushed: the caller `.github/workflows/release.yml` of each repo uses the shared workflow in `admin/.github` (pinned to a commit), which takes the section as the notes (title = tag). `scripts/release-from-changelog [-C <repo>] vX.Y.Z` does the same by hand. Repos with their own release workflow (`techo5-netbird`, `air-dots-card`: assets, add-on catalog) keep it; older tags stay without a release. Order: changelog PR, merge, tag on main, push the tag, release. Public repos name no agents and carry no AI wording.
- The docs site loads nothing from third parties: the fonts and glightbox ship with the site (`docs/assets.nix`) instead of coming from Google Fonts or unpkg.com. Why: GDPR, and private docs that work without internet access.
- The site has an opt-in reading aid: the button in the header ("Reading aid") sets the first letters of each word of the running text in bold. It is off by default, the choice stays in the browser's `localStorage` (no cookie, no request), and it leaves code, headings, diagrams and navigation alone. Script and stylesheet: `site/common/javascripts/reading-aid.js` and `site/common/stylesheets/reading-aid.css`. The PDF does not have it.
- Infrastructure that mainly fills a role at one place (gateways, access points, switches) is named `<role>-<site>`: `gw-hq`, `ap-flur`. The role comes first so devices of the same role sit next to each other in lists and dashboards; the site is in the inventory anyway. The lab's own servers keep their Gummi Bears names.
- Interface names are limited to 15 characters on Linux. For `tun-<site>-uplink<n>` (`tun-hq-uplink1`) that means a site code of at most three characters.
- Whenever a flow, a structure or a relationship is quicker to grasp as a picture than as text (traffic flows, dependencies, layers), the page gets a diagram, and always a zoomable, clickable one like the inventory schema: boxes jump to their section, a click elsewhere enlarges it. No diagram as an `<img>` or as a plain picture without jumps when the page has sections it can point to.
- Diagrams in the docs are inline SVG in `<figure class="nx-diagram">` (viewBox 680 wide, no `width`/`height`), so boxes can link to sections of the page and a click elsewhere on the diagram enlarges it (in the site's lightbox): `<a data-target="<heading id>" tabindex="0" role="link">` around the box, without `href` – the theme throws on SVG links with one, and `site/common/javascripts/diagrams.js` does the jump (click and Enter). No markers for arrowheads, but paths in the line's colour, since WeasyPrint cannot do `context-stroke` in the PDF. Light colours sit in the SVG's own `<style>`, the dark scheme in `site/common/stylesheets/diagrams.css`, which only the site loads. Check with `just docs-serve` (both colour schemes) and in the PDF.
- The exception is the [lab map](#lab-map): HTML rather than SVG, generated from `inventory.json` (`lab-map` of the input `homelab-inventory`), because it shows every host and service and must not go stale. Clickable there means: a click on a service or host selects it and draws its relations (`lab-map.js` of the input); a click on an empty spot enlarges it in the lightbox. The PDF shows it without the lines (`doc.css`).
- Every page of the site is also there as plain Markdown, at its source path (`how-to/new-host.md` next to `how-to/new-host/`), with an index `llms.txt` and all pages in one file `llms-full.txt` ([llms.txt](https://llmstxt.org)) – English at the root, German under `de/`. For language models: Markdown costs them far fewer tokens than the HTML pages. `docs/gen-llms.py` writes them after the Zensical build, on both sites. A diagram is replaced there by its `aria-label`, so every diagram needs one that says in a sentence what it shows; the lab map becomes its JSON data block. The description in `llms.txt` is the first sentence of the page's first paragraph.
- The [XDG Base Directory Specification](https://specifications.freedesktop.org/basedir-spec/latest/) is mandatory, on macOS too, for nixlab and every project derived from it (nix-proxmark5, nix-phos5gui, other flakes and packages): configuration in `$XDG_CONFIG_HOME` (`~/.config`), data in `$XDG_DATA_HOME` (`~/.local/share`), state and logs in `$XDG_STATE_HOME` (`~/.local/state`), cache in `$XDG_CACHE_HOME` (`~/.cache`), runtime files in `$XDG_RUNTIME_DIR`. A relative or empty value counts as unset. No `~/Library/Application Support`, `~/Library/Preferences` or `~/Library/Caches`, no new dotfiles in `$HOME`. Upstream code that ignores the spec is redirected by variable, flag, wrapper or patch; only when none of that works does it keep its own place, with a comment and a link from `~/.config` (see [XDG and home-manager](#xdg-and-home-manager)). Details for agents in `AGENTS.md` at the repo root. Since 2026-12-12; before that, XDG applied only "wherever the tool supports it".
- Two labels mark what testing takes ([#1437](https://github.com/admin/nixlab/issues/1437)): `needs-hands-on` when you have to do something in person beyond deciding (speak, replug, place a device), and in addition `needs-device` when it also needs a test device; `needs-device` never stands alone. An item with `needs-device` also carries the board field **Test device** (one value: the device to fetch first); a new device needs a new field option, which only Claude Code adds, after the user's OK. They go on the issue and on its pull request, so the board can filter by them. Upstream projects are not labelled; the nixlab issue carries them then. Since 2026-12-14.
- Kiro takes over as much work as possible, lab-wide: code, configuration, docs, research, issues and everything the read-only agent gate covers. Claude Code does only what Kiro cannot or may not do (deploys, SSH to hosts and devices, sops/YubiKey, 1Password, Home Assistant, browser and mesh access, urgent alerts); mixed tasks are split. Claude Code proposes every handover to the user first, then opens an issue ([#617](https://github.com/admin/nixlab/issues/617)). The handover runs through the fields Agent (`Kiro`, `Claude`, `User`) and Step (`Ready` → `In progress` → `PR open` → `Deploy pending` → `Check pending`) of the project "nixlab backlog", not through labels ([#1337](https://github.com/admin/nixlab/issues/1337)); every PR names an issue with `refs #n` and has a section `## Claude steps`, and Kiro keeps at most 10 items in `In progress` and `PR open`. Contact with upstream projects (issues, PRs, comments, fork pushes) always goes out through Claude Code, in every project; Kiro may prepare texts and changes. When one agent runs short (Kiro over its plan credits, Claude Code near its weekly limit), `/rebalance` sets a mode line in [#1405](https://github.com/admin/nixlab/issues/1405) and the other agent takes over ready work, each move chosen by the user; while Kiro is over budget Claude Code may have up to 3 extra items in progress ([#1562](https://github.com/admin/nixlab/issues/1562)). Details for agents in `AGENTS.md`, the flow as a diagram on [Agent hand-over flow](#agent-hand-over-flow). Since 2026-12-12.
- A folder gets a `README.md` only when it holds more than one file or something to run, and it is in English only. Older READMEs with a German half become English-only when they are next changed ([#1350](https://github.com/admin/nixlab/issues/1350), [#1422](https://github.com/admin/nixlab/issues/1422)). Since 2026-12-16.
- Claude Code reviews agent pull requests by risk: in full when they change hosts, security, secrets, network or mail; docs, the repository's own scripts and packages without a host change get the formalities, the gate results and spot checks ([#1350](https://github.com/admin/nixlab/issues/1350)). Since 2026-12-16.
- Choices offered to you are labelled with the question number and a letter (1a, 1b, 2a), also a single go-ahead. Each option ID is used only once per session, for Kiro once per issue: a new question takes the next free number, also in a later comment ([#1350](https://github.com/admin/nixlab/issues/1350)). Since 2026-12-13.

Next: [Open items](#open-items).

## Agent hand-over flow

Work in the lab passes between Kiro, Claude Code and the user through an issue and three fields of the project "nixlab backlog", not through labels or chat. This page shows that flow as a picture; the binding rules are in `AGENTS.md` ("Division of work between agents"), the dispatcher's details in `scripts/kiro-dispatch/README.md`, Kiro's limits and handover steps in [#617](https://github.com/admin/nixlab/issues/617), the background in [#1337](https://github.com/admin/nixlab/issues/1337).

### Overview

Each box shows the Step, who acts (Agent) and what happens there; its colour says who acts. A click on a box leads to its section below, anywhere else the diagram opens enlarged.

<figure class="nx-diagram">
<svg viewBox="0 0 680 770" role="img" aria-label="The hand-over of an issue between Kiro, Claude Code and the user: Ready, In progress, PR open, merge, Deploy pending, Check pending and Done, with the side paths for a question, for rework of a PR, Status Waiting and the cleanup at the end of a run" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-purple rect{fill:#eeedfe;stroke:#534ab7}.nx-purple .nx-t{fill:#26215c}.nx-purple .nx-s{fill:#534ab7}.nx-teal rect{fill:#e1f5ee;stroke:#0f6e56}.nx-teal .nx-t{fill:#04342c}.nx-teal .nx-s{fill:#0f6e56}.nx-coral rect{fill:#faece7;stroke:#993c1d}.nx-coral .nx-t{fill:#4a1b0c}.nx-coral .nx-s{fill:#993c1d}</style>
<path class="nx-line" d="M160 76 V110"/><path class="nx-line" d="M156 104 L160 110 L164 104"/>
<path class="nx-line" d="M160 166 V200"/><path class="nx-line" d="M156 194 L160 200 L164 194"/>
<text class="nx-s" x="168" y="187">kiro-dispatch picks it up</text>
<path class="nx-line" d="M160 256 V290"/><path class="nx-line" d="M156 284 L160 290 L164 284"/>
<text class="nx-s" x="168" y="277">PR pushed</text>
<path class="nx-line" d="M160 346 V380"/><path class="nx-line" d="M156 374 L160 380 L164 374"/>
<text class="nx-s" x="168" y="367">review done</text>
<path class="nx-line" d="M160 436 V470"/><path class="nx-line" d="M156 464 L160 470 L164 464"/>
<text class="nx-s" x="168" y="457">merged</text>
<path class="nx-line" d="M160 526 V560"/><path class="nx-line" d="M156 554 L160 560 L164 554"/>
<text class="nx-s" x="168" y="547">deployed</text>
<path class="nx-line" d="M160 616 V650"/><path class="nx-line" d="M156 644 L160 650 L164 644"/>
<text class="nx-s" x="168" y="637">function confirmed</text>
<path class="nx-line" d="M300 228 H380"/><path class="nx-line" d="M374 224 L380 228 L374 232"/>
<text class="nx-s" x="340" y="222" text-anchor="middle">question</text>
<path class="nx-line" d="M520 200 V166"/><path class="nx-line" d="M516 172 L520 166 L524 172"/>
<text class="nx-s" x="528" y="187">Claude Code asks</text>
<path class="nx-line" d="M380 138 H300"/><path class="nx-line" d="M306 134 L300 138 L306 142"/>
<text class="nx-s" x="340" y="132" text-anchor="middle">answer</text>
<path class="nx-line" d="M300 308 H380"/><path class="nx-line" d="M374 304 L380 308 L374 312"/>
<text class="nx-s" x="340" y="302" text-anchor="middle">changes</text>
<path class="nx-line" d="M380 328 H300"/><path class="nx-line" d="M306 324 L300 328 L306 332"/>
<text class="nx-s" x="340" y="344" text-anchor="middle">pushed</text>
<a data-target="fields" tabindex="0" role="link" class="nx-gray"><rect x="20" y="20" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="44" text-anchor="middle">Issue (agent-task)</text><text class="nx-s" x="160" y="62" text-anchor="middle">Claude Code, after the user's OK</text></a>
<a data-target="pick-up" tabindex="0" role="link" class="nx-purple"><rect x="20" y="110" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="134" text-anchor="middle">Step Ready</text><text class="nx-s" x="160" y="152" text-anchor="middle">Agent Kiro · Status Ready</text></a>
<a data-target="pick-up" tabindex="0" role="link" class="nx-purple"><rect x="20" y="200" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="224" text-anchor="middle">Step In progress</text><text class="nx-s" x="160" y="242" text-anchor="middle">Agent Kiro · one headless run</text></a>
<a data-target="review" tabindex="0" role="link" class="nx-teal"><rect x="20" y="290" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="314" text-anchor="middle">Step PR open</text><text class="nx-s" x="160" y="332" text-anchor="middle">Agent Claude · /agent-review</text></a>
<a data-target="review" tabindex="0" role="link" class="nx-coral"><rect x="20" y="380" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="404" text-anchor="middle">Merge</text><text class="nx-s" x="160" y="422" text-anchor="middle">the user decides</text></a>
<a data-target="deploy" tabindex="0" role="link" class="nx-teal"><rect x="20" y="470" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="494" text-anchor="middle">Step Deploy pending</text><text class="nx-s" x="160" y="512" text-anchor="middle">Claude or User · deploy</text></a>
<a data-target="deploy" tabindex="0" role="link" class="nx-teal"><rect x="20" y="560" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="584" text-anchor="middle">Step Check pending</text><text class="nx-s" x="160" y="602" text-anchor="middle">Claude or User · live check</text></a>
<a data-target="deploy" tabindex="0" role="link" class="nx-gray"><rect x="20" y="650" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="674" text-anchor="middle">Status Done</text><text class="nx-s" x="160" y="692" text-anchor="middle">issue closed, with a comment</text></a>
<a data-target="questions" tabindex="0" role="link" class="nx-coral"><rect x="380" y="110" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="134" text-anchor="middle">User answers</text><text class="nx-s" x="520" y="152" text-anchor="middle">back to Kiro: Ready or PR open</text></a>
<a data-target="questions" tabindex="0" role="link" class="nx-teal"><rect x="380" y="200" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="224" text-anchor="middle">Step Question</text><text class="nx-s" x="520" y="242" text-anchor="middle">Agent Claude · numbered in the issue</text></a>
<a data-target="review" tabindex="0" role="link" class="nx-purple"><rect x="380" y="290" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="314" text-anchor="middle">Rework</text><text class="nx-s" x="520" y="332" text-anchor="middle">Agent Kiro · PR open, same branch</text></a>
<a data-target="fields" tabindex="0" role="link" class="nx-gray"><rect x="380" y="470" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="494" text-anchor="middle">Status Waiting</text><text class="nx-s" x="520" y="512" text-anchor="middle">only for upstream or a date</text></a>
<a data-target="cleanup" tabindex="0" role="link" class="nx-gray"><rect x="380" y="560" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="584" text-anchor="middle">End of a run</text><text class="nx-s" x="520" y="602" text-anchor="middle">clean up, the rest listed in #1405</text></a>
<g class="nx-purple"><rect x="20" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="42" y="743">Kiro acts</text>
<g class="nx-teal"><rect x="140" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="162" y="743">Claude Code acts</text>
<g class="nx-coral"><rect x="290" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="312" y="743">the user acts</text>
<g class="nx-gray"><rect x="420" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="442" y="743">start, end, notes</text>
</svg>
</figure>

### Fields

The project "nixlab backlog" (number 1) carries the state of every item in three single-select fields plus its Status:

| Field | Values | Says |
| --- | --- | --- |
| Agent | `Kiro`, `Claude`, `Claude worker`, `User` | who acts next. `Claude` is always an interactive Claude Code session, `Claude worker` the headless one ([#1563](https://github.com/admin/nixlab/issues/1563)). |
| Step | `Ready` → `In progress` → `PR open` → `Deploy pending` → `Check pending`, and `Question` | where the work stands; `Question` while a question waits for an answer |
| Priority | `High`, `Normal`, `Low` | how urgent; unset counts as `Normal`, `High` is meant to be rare |
| Status | `Ready`, `In progress`, `Done`, `Waiting` | `Ready` while waiting to start, `In progress` from pick-up to the confirmed check, `Done` after it. `Waiting` only for something outside: upstream or a follow-up date. |

Waiting on the user is `Agent = User`, not Status `Waiting`. An issue is closed only after its function is confirmed, so commits and PRs say `refs #n`, never `fixes #n`. GitHub closes on any form of `close`, `fix` or `resolve` directly before an issue number, negated ones included, so no PR title, body or commit message has that wording; `/agent-review` reports it.

Claude Code proposes every handover to the user first and creates the issue (template `agent-task`) only after their OK, with `Agent = Kiro` and `Step = Ready`. Mixed tasks are split: Kiro gets the part it can do, Claude Code the rest.

### Pick-up

`kiro-dispatch` runs on the work Mac every 15 minutes and starts Kiro by itself, headless and in a sandbox:

- It takes items with `Agent = Kiro` and `Step = Ready`, or `Step = PR open` for rework of Kiro's own PR. Order: Priority first, then rework before new work, then the queue in [#1405](https://github.com/admin/nixlab/issues/1405), then the issue number.
- Three limits (since [#2150](https://github.com/admin/nixlab/issues/2150)). Build lane: at most 12 open Kiro PR slots (one per issue, `PR_SLOT_LIMIT`); when it is full, no new build run starts, and one `High` item may take a thirteenth slot. In progress: at most 2 items `Agent = Kiro` in `In progress` (`IN_PROGRESS_LIMIT`), the running one plus one left behind by a crash. Plan lane: while the build lane is full, the dispatcher starts a plan-only run on the next `Ready` item without a plan. It makes no branch, commit or PR, writes one plan comment marked `<!-- kiro-plan -->` with at most 4 numbered questions (`<!-- kiro-plan: more -->` when more points wait for a later round) and sets `Agent = Claude, Step = Question`; a topic that needs no decision gets a short plan and stays `Kiro / Ready`. No plan run starts while 15 issues with a Kiro plan wait in `Question` (`OPEN_QUESTION_LIMIT`). Items of Claude Code or the user and items with Status `Waiting` do not count. Rework still starts at every limit, since it adds no item.
- On pick-up it sets `Step` and Status to `In progress`. One run handles one issue, in a worktree of its own. Kiro does every part it can at once; a question blocks only the part it is about.
- The worker cannot write the project: it names the fields it wants in a result file, and the dispatcher sets them and reads them back (never `Agent = Kiro`, never a Status).

For the length of a run, both dispatchers arm [Clamshell](https://clamshell.dev/) if it is disarmed, so closing the lid does not stop the worker, and disarm it afterwards; a session someone else armed stays. The off switch and the failure cases are in [`scripts/kiro-dispatch/README.md`](https://github.com/admin/nixlab/blob/main/scripts/kiro-dispatch/README.md).

For debugging and steering the dispatcher from gusto, see [Dispatch mailbox](#dispatch-mailbox).

The headless Claude worker (`kiro-dispatch --backend claude`, on gusto) works the same way for items with `Agent = Claude worker`, with a limit of 1 item of its own; while the mode in [#1405](https://github.com/admin/nixlab/issues/1405) is `kiro-over-budget` it also takes Kiro's `Ready` items.

### Mode

When one agent runs short, the other takes over ready work, always with the user choosing each move. The mode is the line `Mode: normal | kiro-over-budget | claude-near-limit (date, …)` at the top of [#1405](https://github.com/admin/nixlab/issues/1405), written only by `/rebalance`; a line older than 2 days counts as `normal`.

- **`kiro-over-budget`** (Kiro above 100 % of its plan credits): ready Kiro items may go to `Agent = Claude`, and the Claude worker takes Kiro's `Ready` items by itself. Kiro's dispatcher then does rework only. When the user accepts the overage, the line carries `overage accepted` and the mode counts as `normal` until Kiro is back within its plan.
- **`claude-near-limit`** (Claude at 80 % of its week or more, more than a day to the reset): non-Claude-only items move back to Kiro. If both modes apply, `claude-near-limit` wins.
- **Start condition of the Claude worker:** a run starts only while Claude's weekly limit is below 60 % in a reading at most 6 h old. Only in its burn mode, a local switch on gusto that the user alone sets, does it have no WIP limit, start below 95 % and take Kiro's `Ready` items from the back of the queue.

### Questions

Kiro asks the user nothing directly, in no chat and not through `Agent = User`:

1. A plan for a large change, an unclear point or any other question goes into the issue as a comment, the questions numbered, each with the options Kiro sees.
2. The item goes to `Agent = Claude, Step = Question`.
3. Claude Code takes the questions to the user (German, options 1a/1b) and writes the answers back into the issue.
4. It hands back with `Agent = Kiro` and `Step = Ready`, or `PR open` for rework of its open PR. Never `In progress`: the dispatcher does not pick such an item up, and it blocks one of Kiro's two slots.

### Review and rework

With the PR open (title `Kiro: …`, `refs #n`, a section `## Claude steps`), the item is `Agent = Claude, Step = PR open`. Claude Code reviews it first (`/agent-review`), then the user decides:

- **Changes needed:** the review goes into the PR and the item back to `Agent = Kiro, Step = PR open`. The dispatcher treats it as rework: it merges `origin/main` into the PR's branch, Kiro works the comments in on that branch and pushes without force, and the item returns to `Agent = Claude, Step = PR open`.
- **Claude worker PRs:** title `Claude worker: …`, branch `claudew-*`, with `refs #n` and `## Claude steps` as for Kiro. They are reviewed with `/agent-review --claude`; rework goes back to `Agent = Claude worker, Step = PR open`.
- **Public repos** (`public: true`): no PR names an agent. The branch is `task-<n>-<slug>`, the title conventional (`docs:`, `fix:`, `feat:`) and the section `## Maintainer steps` with the same content. The dispatcher, `/agent-inbox` and `/agent-review` find these PRs by the branch prefix and the board item, not by the title.
- **Automatic returns:** Before the user sees a PR, two cases go back to the worker without asking the user (not in public repos): a PR that conflicts with `main` (its rework run merges `main`), and points the worker has to change, at most twice per PR; after that the user decides.
- **Merge:** the user merges. Nobody else merges, and no agent pushes to `main`.

### Merge, deploy and check

After the merge the item is `Agent = Claude, Step = Deploy pending`, or `Agent = User` where only the user can act (for example `install.sh` on the work Mac). Claude Code runs the deploy (`just try-confirm`, `just mac-switch`) and the steps under `## Claude steps`, then `Step = Check pending` until the function is confirmed. Only then does the issue get Status `Done` and is closed, with a comment that says what was checked. If it cannot be confirmed yet, the issue stays open and notes the pending check.

### Cleanup

At the end of a run the dispatcher removes, without asking, only what that run made and no longer needs: its worktree once the branch is pushed and the tree is clean, and local branches it made whose PR is merged with exactly that commit. Never removed automatically: uncommitted or unpushed work, anything on lab hosts, anything another run or session may still use, any permanent deletion. Those are listed in Kiro's coordination issue, [#1405](https://github.com/admin/nixlab/issues/1405); Claude Code checks that list at the start of each session and weekly and asks the user.

## Dispatch mailbox

The dispatch mailbox lets Claude Code on gusto read the state of `kiro-dispatch` and steer it, without you pasting log lines into a chat. This page explains what it is for, which way the connection goes, which verbs exist and how it is secured. The full verb tables and commands are in [`scripts/kiro-dispatch/README.md`](https://github.com/admin/nixlab/blob/main/scripts/kiro-dispatch/README.md); the background is [#1452](https://github.com/admin/nixlab/issues/1452). For the dispatcher itself see [Agent hand-over flow](#agent-hand-over-flow).

### Direction of the connection

The work Mac, where `kiro-dispatch` runs, opens no port. Instead a launchd agent there connects out to gusto every 60 seconds, with a key of its own. It fetches the requests that are waiting, runs each one, and uploads the answers. Nothing on gusto can reach into the work Mac.

1. Claude Code on gusto queues a request with `dispatch-ctl` (a local file only).
2. Every 60 seconds the work Mac connects out and polls for pending requests.
3. It checks each verb again, runs it, and uploads the answer.
4. `dispatch-ctl` reads the answer from gusto's local files.

The connection goes directly over the LAN when both Macs are at home. Otherwise it goes through the NetBird reverse proxy on grammi, the same way as the [agent gate](#gusto--the-admin-workstation). If the work Mac sleeps or has no internet, a request stays unanswered and expires after 10 minutes.

### Reading and steering

On gusto, Claude Code uses `dispatch-ctl`. It touches only local files in `$XDG_STATE_HOME/dispatch-mailbox/` and never connects anywhere itself. Every answer says how old it is.

- **Read verbs** (`dispatch-ctl ask …`): `log`, `grep`, `runs`, `run`, `status`, `health`, `worktrees`, `denials`, `usage` and `clamshell`. They return the dispatcher's log, the newest runs, the state of launchd and the worker, the health of the login and token, the worktrees of the repos Kiro works in, sandbox denials of a run, Kiro's credits per issue, and the state of Clamshell. Only fixed names and numbers are accepted, never a pattern from the request.
- **Steering verbs** (`dispatch-ctl send …`): `pause` and `resume` (a paused dispatcher starts nothing, a running worker finishes), `run-now` (one cycle now), `stop-run` (end the running worker), `retry <issue>` (hand an issue back to Kiro) and `clean <worktree>` (remove a finished worktree the dispatcher made, only when it is clean and pushed). `clean` refuses anything else with the reason. `clamshell-arm` and `clamshell-disarm` arm or disarm [Clamshell](https://clamshell.dev/), which keeps the work Mac awake with the lid closed.
- **Limits of the Clamshell verbs:** they work only while the work Mac is awake and online, so they cannot wake a sleeping Mac. After `clamshell-disarm` with the lid closed the Mac may sleep, and then it cannot be re-armed remotely.
- **Other commands:** `dispatch-ctl last` shows the newest request's answer, or why there is none; `dispatch-ctl verbs` lists the verbs.

Exit code 0 means answered, 1 refused or failed on the work Mac, 2 no answer yet, 64 bad usage. Steer only with the user's OK, as with the other steering tools.

### The key and its limits

The mailbox has a key of its own, separate from the agent gate's keys. It is a Secure Enclave key on the work Mac, kept in its own directory.

- **Forced command on gusto:** the key can run exactly one program, the mailbox handler. The handler knows only `poll` and `put <id>`, runs no shell, and writes only into its own directory, one file at a time. Uploads are size-capped, and only an answer of the known shape for a pending request is stored.
- **Checked at both ends:** the work Mac validates every request again against fixed verb lists, so a bad request from gusto does nothing. It also caps the size of each answer and drops log lines of unknown type.
- **Unreadable in the worker sandbox:** the sandbox of the headless Kiro run denies reads of the key's directory and cannot write the pause flag, so a run can neither send steering commands nor fake an answer.

### Set-up

On the work Mac, after the key exists and gusto has its public half (how to make the key is at the top of the script):

```sh
scripts/kiro-dispatch/install-mailbox.sh             # from the main checkout
scripts/kiro-dispatch/install-mailbox.sh --print-plist
scripts/kiro-dispatch/install-mailbox.sh --uninstall
```

The script installs the launchd agent `de.admin.dispatch-mailbox`. Its log is in `$XDG_STATE_HOME/kiro-dispatch/mailbox.log`. The gusto side is declared in `hosts/gusto/dispatch-mailbox.nix`, the `dispatch-ctl` package is `dispatch-mailbox`.

## Open items

- [ ] NetBird provider: replace the build from PR #215 (IPv6 overlay) with the registry version again once it is released ([exit nodes & IPv6](#provider-from-pr-215))
- [ ] Home Assistant: check whether `trusted_proxies`/`trusted_networks` know only `192.0.2.0/24` and add `2001:db8:203:0::/64` (not in the repo)
- [ ] Upstream PRs to the NetBird provider (#247 `direct_upstream`/cluster targets, #248 `crowdsec_mode`); then switch the proxy targets on grammi to `localhost`
- [ ] NetBird: feature request for ICMP types in policies ([netbird#8447](https://github.com/netbirdio/netbird/discussions/8447)); until then `icmp-own`/`icmp-foreign` allow every ICMP type, not just ping ([Who reaches the servers](#who-reaches-the-servers))
- [ ] Grafana alerting (contact point still missing) for SMART, fwupd, Paperless, NetBird expected ≠ known, ursalia's WLAN (not associated, stuck on 2.4 GHz, weak signal)
- [ ] Update notifications for the inputs pinned by hand (NetBird, Pocket ID)
- [ ] Declarative root passwords via sops
- [ ] Keep the host list in one place instead of `flake.nix`, the Tofu modules and `justfile`
- [ ] gusto: after the first switch check whether the NetBird app updates itself (or follows the dashboard's auto-update) and switch that off, so the version comes from `netbirdio-tap` only
- [ ] gusto: default git address `admin@homelab.example` instead of `mail@personal.example`, together with a new layout of `~/Projects`
- [ ] Inventory: a field for a device's DNS name (arkkvm answers as `arkkvm01`, today only in its note), and public addresses for the managed hosts – then `hosts/gusto/ssh.nix` derives its fallback names from them
- [ ] Docs site: `<link rel="alternate" type="text/markdown">` in every HTML page, pointing to its Markdown version (`docs/gen-llms.py`) – needs a theme override, so only once Zensical is at 1.0
