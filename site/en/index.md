# nixlab – Project documentation

As of: 2026-12-15

nixlab is the flake monorepo for the **homelab.example** homelab: five NixOS hosts, a Mac mini running nix-darwin and the admin workstation gusto (a MacBook, nix-darwin + home-manager), plus three OpenTofu modules for the NetBird account, the deSEC API tokens and the GitHub repositories with their deploy keys. Everything is operated through a `justfile` from gusto; the hosts pull their own configuration from the private GitHub repo and update themselves overnight.

New here? Read [Architecture in 5 minutes](start/explanation/architecture.md) first. What this documentation is and what the public version leaves out: [About this documentation](start/explanation/about.md).

## Learning path

The tutorials build on each other and run in a NixOS VM test, not on the real hosts; each one says which steps it only replays.

0. [The test setup](start/tutorial/test-setup.md)
1. [Understand and check out the lab](start/tutorial/check-out.md)
2. [Add and deploy the first host](hosts/tutorial/first-host.md)
3. [Publish the first service, mesh only](services/tutorial/first-service.md)
4. [Put the service behind SSO and the proxy](network/tutorial/sso-proxy.md)
5. [Create and rotate a secret](secrets/tutorial/first-secret.md)
6. [Monitoring, backup and restore test](operate/tutorial/monitoring-restore.md)

## I want to …

<div class="grid cards" markdown>

-   **… add a host**

    ---

    [Add a new host](hosts/how-to/new-host.md) · [Hosts & roles](hosts/reference/hosts.md) · [Inventory](hosts/reference/inventory.md)

-   **… publish a service**

    ---

    [Publish a new service](services/how-to/new-service.md) · [Services](services/reference/services.md) · [Add public DNS records](network/how-to/dns-records.md)

-   **… add or rotate a secret**

    ---

    [Add secrets](secrets/how-to/secrets.md) · [Rotate keys](secrets/how-to/key-rotation.md)

-   **… deploy a change**

    ---

    [Deployment & operations](operate/explanation/deployment.md) · [Test a branch on a host before merging](operate/how-to/try-branch.md)

-   **… find out what broke**

    ---

    [Troubleshooting](operate/reference/troubleshooting.md) · [Failure modes](operate/explanation/failure-modes.md) · [Monitoring](operate/explanation/monitoring.md)

-   **… find where something is configured**

    ---

    [Where do I change what?](start/reference/where-to-change.md) · [Repository layout](start/reference/repository.md)

</div>
