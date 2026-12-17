# Architecture in 5 minutes

## The pieces

- **Hosts:** three rented VMs carry the public services (grammi, zummi, aldrin), ursalia, tummi and zorlock sit at home, cuckoosegg in the Hackspace hack/makespace, remote-collector at the remote site; gusto, a MacBook, is the admin workstation. → [Hosts & roles](../../hosts/reference/hosts.md)
- **One repo for everything:** NixOS and nix-darwin configurations, modules, OpenTofu, DNS and these docs live in this flake. → [Repository layout](../reference/repository.md)
- **Mesh:** every server is in a NetBird mesh; root SSH exists only there. The control plane runs on grammi, login goes through Pocket ID on zummi. → [Network](../../network/explanation/network.md), [Access](../../network/explanation/access.md)
- **Ingress:** only 22/80/443 are open to the public; grammi's reverse proxy publishes the services, behind SSO where they need it. → [Publish a new service](../../services/how-to/new-service.md)
- **Secrets:** sops-nix with age keys; every host can decrypt only its own files. → [Secrets](../../secrets/explanation/secrets.md)

## NixOS and OpenTofu

*"Did you wire NixOS and OpenTofu together somehow?"* **Yes, but deliberately loosely – through files in the repo, not through a shared tool.** OpenTofu writes sops-encrypted files into `hosts/<host>/` that the NixOS modules read at build time, and both sides read the same service list `hosts/grammi/proxy-services.json`. No terranix, no Tofu run from within Nix. → [NixOS & OpenTofu](../../hosts/explanation/nixos-opentofu.md)

## How a change gets out

1. Change the repo on gusto, check it (`nix flake check`), open a pull request.
2. Optionally try the branch on one host before the merge (`just try-confirm`, rolls back by itself unless confirmed). → [Test a branch on a host before merging](../../operate/how-to/try-branch.md)
3. After the merge the pull hosts take `main` themselves: ursalia updates the inputs and builds every host at night, the others pull and switch in their reboot window; push hosts are deployed from ursalia. → [Deployment & operations](../../operate/explanation/deployment.md)

## How the lab watches itself

Metrics and logs of every host go to grammi (VictoriaMetrics, VictoriaLogs, Grafana); alerts become GitHub issues. Backups go to Garage S3 on aldrin, and a restore test runs them back in a VM. → [Monitoring](../../operate/explanation/monitoring.md), [Test a restore](../../operate/how-to/restore-test.md)

Next: [The test setup](../tutorial/test-setup.md), the start of the learning path.
