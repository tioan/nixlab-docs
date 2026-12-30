# Publish a new service

Services behind SSO and mesh-only services are named after the product (`mealie`, `grafana`), public services without SSO get a neutral name or keep the one their links depend on (#603); new web services on grammi use PostgreSQL. First decide how the service should be reachable – that decides which files change.

| Reachability | For | Examples |
| --- | --- | --- |
| Mesh only | admin UIs, services for your own devices | `garage-ui`, `ollama` |
| Public behind the reverse proxy with SSO | web apps that should work on the road without the NetBird app | `mealie`, `grist`, `grafana`, `paperless` |
| Directly public | services with their own login, for machines or everyone | `auth`, `s3.aldrin` |

## Mesh only

1. On the host a vhost with `lab.vhosts.<name> = { port = …; meshOnly = true; }` – certificate via DNS-01 (deSEC), mesh-only allow list, security headers and the maintenance switch come with it ([web baseline](../../network/explanation/web-baseline.md#the-vhost-helper)). `meshOnly` also enters the name in `lab.meshNames` (`modules/mesh-names.nix`); a service without `lab.vhosts` (a Caddy, Traefik) sets `lab.meshNames` itself.
2. `just host-roles` – the name lands in `lib/host-roles.json` (`meshNames`), from which `terraform/netbird/mesh-services.tf` makes a NetBird DNS zone of its own with A/AAAA record(s) on the mesh address(es) of every host that serves it; public DNS does not know the name. `nix flake check` fails until the file is up to date.
3. `just netbird-apply` – since NetBird 0.81 new zones reach the clients without a restart.
4. If the service gets a certificate via DNS-01: `just desec-names` and `just desec-apply` – every deSEC token may only write the `_acme-challenge` records of its host's names (`terraform/desec-tokens/acme-names.json`, derived from `security.acme.certs`). `nix flake check` fails until the file is up to date.
5. Deploy the host, `just topology` (new vhost).

## Public behind the reverse proxy

For services on grammi:

1. An entry in `hosts/grammi/proxy-services.json`: name → app, port, Pocket ID groups, optionally `start` (where `/` redirects to). Tofu (`reverse-proxy.tf`), Traefik and `topology.nix` read the same file; the proxy reaches every app through Traefik `:8090`.
2. The service listens on `127.0.0.1` only – Traefik connects over loopback, nothing more is needed ([apps on grammi](../../network/explanation/access.md#apps-on-grammi-only-through-traefik-8090)).
3. `just dns-gen`, `just dns-push`: the CNAME `<name>` → `netbird-proxy.homelab.example` is generated from the same file (`hosts/grammi/netbird-proxy.nix`) – push it a few minutes before the apply, otherwise the resolver caches NXDOMAIN.
4. Deploy grammi first, then `just netbird-apply`. At the end it runs `just netbird-proxy-certs`: it requests every new name once from outside so the proxy fetches its certificate, then restarts `netbird-proxy` once – otherwise the dashboard hangs at "Issuing certificate…" (NetBird discussion #7118).

Services on other hosts get a resource of their own in `terraform/netbird/reverse-proxy.tf` with the host as peer target (examples: `paperless` on ursalia – SSO for the app, share links under `/share/` without login –, `doku` on aldrin). Its name goes into `terraform/netbird/proxy-names.json` (resource name → name), the resource takes it from there (`domain = local.proxy_names.services.<resource>`) and gets added to the `check` block at the end of the file. Here too: `just dns-gen` and `just dns-push` first, `just netbird-apply` takes care of the certificates.

The target's host and port are not typed in the resource: the module that opens the listener sets `lab.proxyBackends.<service>.port` from the same binding as its nginx vhost (`<service>` is the resource's key in `reverse-proxy.tf`; the module asserts a TLS listener on a non-loopback address on that port). `just proxy-backends` writes `terraform/netbird/proxy-backends.json`, the resource takes peer and port from `local.backend.<service>`, and the flake check `proxy-backends` fails while the file is stale. The check proves the file is fresh, not that it was applied: the hosts deploy by pull, so run `just netbird-apply` right with the merge of a port change, or the name answers 502 after the night's pull.

**One name, several paths** (public and SSO side by side, or a path blocked): list the service in `local.path_services` in `reverse-proxy.tf` – path, `access_action` (`inherit` = SSO, `bypass` = no login, `block` = 403), options – and take its targets from `local.path_targets`. The helper builds one target per path, switches them all to the maintenance page together and checks the rules at plan time: bypass/block paths end in `/`, the catch-all `/` is `inherit`, a target with a secret header stays `inherit`. Then add the paths to `just netbird-proxy-smoke` (public-side check with `curl --resolve`) and run it after the apply, in maintenance mode too.

## Directly public

nginx vhost on the host (ACME via DNS-01), the name as `lab.dnsAliases."<name>"` in the host's configuration (a CNAME to the host, `modules/dns-lab.nix`; then `just dns-gen`, `just dns-push`), CrowdSec reads the nginx logs. Only for services that have a login of their own anyway. Further records: [Add public DNS records](../../network/how-to/dns-records.md).

## Afterwards

- Docs: [Services](../reference/services.md), and [Contents of hosts/&lt;host&gt;/](../../hosts/reference/host-directory.md) if new files appear there.
- Dual stack wherever possible (A and AAAA).
- Maintenance switch and error pages: [maintenance mode](../../operate/how-to/maintenance.md#new-service) – automatic on grammi, one entry in the host elsewhere.

Next: [Update a container image](container-images.md).
