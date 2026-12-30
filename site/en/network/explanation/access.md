# Access

Only 22/80/443 are open to the public. `modules/ssh.nix` allows root SSH only on the host's mesh address; every host has its own login keypair. Mesh means both ranges, `192.0.2.0/24` and `2001:db8:203:0::/64` ([dual stack](network.md#mesh-ipv6)).

## Who reaches the servers { #to-servers }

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

## Apps on grammi: only through Traefik `:8090`

Mealie, Grist, OpenTodo, logchef and Grafana listen on `127.0.0.1` only on grammi. The reverse proxy reaches them through Traefik's `apps` entrypoint (port 8090), which puts the maintenance switch and error pages in front of every app ([maintenance mode](../../operate/how-to/maintenance.md)). So do VictoriaMetrics and VictoriaLogs; the other hosts reach them only through vmauth on 8437, and only to write ([monitoring](../../operate/explanation/monitoring.md)).

**Remaining gap:** `:8090` itself has no SSO. From 2026-10-23 to 2026-11-01 it was open to every mesh peer, every person's devices included; since [`to-servers`](#to-servers) was narrowed to 80/443, only the proxy, the admin devices and – until [`servers-to-servers`](#to-servers) was narrowed to 443 in 2026-11 – the other servers reach the port. It closes completely once the proxy can reach loopback via `direct_upstream` ([open item](../../project/open-items.md)).

## Private docs: admin devices, home LAN, login

The private version of this documentation (`doku.homelab.example`, on aldrin and ursalia) contains every internal address and describes how the lab is run. That is more than every device in the mesh needs to see. So nginx serves it only to the mesh addresses of the admins' devices; everyone else gets 403 – with a page of its own that says why, which address the request came from and how a device gets in (without the navigation, so the page titles stay hidden). The name itself resolves for all peers.

**From outside** the same name leads to the public, anonymised docs (GitHub Pages): publicly `doku` is a CNAME to the reverse proxy, whose service `doku` hands it on without a login to a listener on aldrin (port 8091, mesh only) that knows nothing but a redirect. Whoever is in the mesh gets to aldrin and ursalia directly through the NetBird zone.

| Who | Path | Result |
| --- | --- | --- |
| Outside, or NetBird off | reverse proxy (grammi) → aldrin:8091 | 301 to the public docs |
| In the mesh, device in `admin-workstations` | straight to aldrin/ursalia | private docs |
| In the mesh, any other device | straight to aldrin/ursalia | 403 page |
| Outside, `doku.homelab.example/login` | aldrin:8091 → 302 to `doku-login.homelab.example` → reverse proxy with SSO (`docs-readers`) → aldrin:8094 | private docs |
| Home LAN, through the router's own record | straight to ursalia's LAN address | private docs, except devices on the deny list |

**Login from the internet** (decided 2026-10-23): for a device without NetBird, e.g. a work laptop. `doku.homelab.example/login` leads to `doku-login.homelab.example`, a reverse proxy service of its own with SSO for the Pocket ID group `docs-readers` – a name of its own because the proxy's login is per service, not per path, and SSO on `doku` itself would put the public docs behind it. Its target is a listener on aldrin (port 8094) that serves the private site. Because the admin devices and the other servers reach that port over the mesh as well (until 2026-11-01 every person's devices too, see [`to-servers`](#to-servers)), the proxy sends a secret header (`X-Nixlab-Docs-Key`) and aldrin serves only requests that carry it; new key: `just docs-login-key`. This way depends on grammi and zummi – it is an addition for when the mesh is not at hand, not a replacement for it.

**Home LAN** (decided 2026-10-23): the home router answers `doku.homelab.example` with ursalia's LAN address (a record of its own, like `mqtt.homelab.example`), and ursalia serves the private docs to the whole main home network – except the addresses on a deliberate deny list (`services.docsSite.lan` in `hosts/ursalia/configuration.nix`, inventory devices with a fixed address). A deny list by address catches only devices with a reserved address; guests and anything with a changing address get in. The Apple TVs belong on it once they have a reservation: as NetBird fallback routers into the LAN they masquerade mesh peers to their own address. Mesh devices are not affected – for them the name keeps resolving to the mesh addresses.

**Why through the proxy:** this way `doku` is listed with the other public names in the NetBird dashboard instead of being a public vhost of its own on aldrin. The proxy cannot redirect by itself, only forward – hence the redirect listener. It has a port of its own rather than the docs vhost recognising the proxy by its address: the proxy is a peer of its own whose mesh address Tofu does not know. Linking `homelab.example` to the public docs is accepted on purpose; the real addresses stay replaced there.

**What counts as an admin device:** the devices in the group `admin-workstations` (`terraform/netbird/hackspace.tf`), today the MacBook – the same device that may also SSH to the Hackspace devices. Deliberately not the person group `homelab_admins`: that one is filled from Pocket ID with *all* devices of an admin user. Today that would be none (Calla has no devices of its own), and a phone signing in under an admin user would be in at once. An admin here is a device named in Tofu, not a login. A further device in `admin-workstations` therefore also gets SSH to the Hackspace devices – the same trust. Tofu reads the members on every `just netbird-apply` and writes name → address to `terraform/netbird/admin-peers.json`; `profiles/docs-site.nix` hands the addresses to `services.docsSite.allow`. A new admin device therefore gets in after `just netbird-apply`, a commit and a deploy of aldrin and ursalia.

**Why nginx and not a NetBird policy:** [`to-servers`](#to-servers) lets the devices of all persons (`homelab` and `homelab_admins`) reach port 443 on all servers, and the docs share 443 with everything else nginx serves there. A policy works per port, not per vhost. So the policy decides which ports a device reaches, and nginx decides who gets the docs.

**Why no login in the mesh (Pocket ID):** you read the docs when something is broken. A login would tie them to zummi (Pocket ID) and, through the reverse proxy, to grammi – exactly the hosts they are meant to be independent of. An address list needs nothing at runtime but nginx on the host itself. The login from the internet above does not change that: the mesh and LAN ways keep working without it.

**What this deliberately accepts:**

- The list is as current as the last `just netbird-apply` followed by a deploy. Until then a new admin device sees 403, and a removed device still gets in.
- The address stands for the device, not the person: whoever uses an admin device reads the docs.
- The list must never be empty – `just netbird-admin-peers` refuses an empty output, and the module fails the build with an assertion instead of quietly giving everyone 403.
- v4 and v6 per device, like the mesh ([dual stack](network.md#mesh-ipv6)). NetBird hands out a new v6 address when the groups in `ipv6_enabled_groups` change – then `just netbird-apply` and a deploy of aldrin and ursalia, or the device sees 403 over v6.

## Pocket ID: admin pages only from admin devices { #pocket-id-admin }

Since 2026-10-25 nginx on zummi answers Pocket ID's admin paths with 403 unless the request comes from an address in `admin-peers.json` – the same list as for the private docs. Closed is everything an admin session or an admin API key can do: `/settings/admin`, users, groups, OIDC clients, APIs, API keys, settings, audit log, signup tokens, SCIM (list: `$pocketid_admin_path` in `hosts/zummi/pocket-id-nginx.nix`, by the permissions of Pocket ID 2.19.2's routes – re-check on every minor bump). Login, account pages (`/api/users/me…`), the OIDC endpoints and logos stay public. The one other exception: the [group sync](#group-sync)'s reads from grammi. Since #441 the same goes for every request carrying an API key (`X-API-Key`): from anywhere but the admin devices it is 403, the group sync's reads aside – an API key holds every account permission too, and the account paths are public. The rules are matched on the decoded path (`$uri`), the one Pocket ID's router sees, so `%`-encoded variants of a path get the same answer and the same rate limit. Test: `just test-vm pocket-id-nginx` (`tests/pocket-id-nginx.nix`), the same rules in front of a stub.

So that admin devices arrive with their mesh address, a NetBird DNS zone points `auth.homelab.example` at zummi's mesh addresses for `admin-workstations` only (`terraform/netbird/pocket-id-admin.tf`); the vhost listens on the wildcard for it. Every other peer, NetBird's server on grammi included, keeps the public record.

- Without NetBird on the device the public record applies: login works, the admin pages answer 403. A browser with its own DNS-over-HTTPS bypasses NetBird's DNS the same way.
- `just pocketid-plan`/`-apply` therefore need NetBird on the MacBook.
- A new admin device: into `admin-workstations`, `just netbird-apply`, then deploy zummi (and aldrin and ursalia, as for the docs).

## sshd: no penalties for admin devices { #sshd-penalty-exempt }

OpenSSH 9.8 and later counts failed and unauthenticated connections per source address and refuses every new connection from that address for up to 600 seconds once the account passes 15 seconds (`PerSourcePenalties`). gusto's own ssh and the probes run from gusto share one mesh address, so a probe loop without a usable key (`nc -z`, a BatchMode ssh, an untouched YubiKey) locked the next `ssh`, `rsync` or `nix-copy-closure` out (ursalia, 2026-11-29, admin/nixlab#1028).

Since then `modules/ssh.nix` sets `PerSourcePenaltyExemptList` on every NixOS host to the mesh addresses of the devices in the group `admin-workstations` (v4 and v6), read from `terraform/netbird/admin-peers.json` through `lab.mesh.adminPeers`. No address stands in Nix or in this page.

- **Why this group:** it is the same trust boundary as the docs site, Garage's admin API and the Pocket ID admin paths. Not the whole mesh range: that would drop the brake for every person's device and every server.
- **What is lost:** the brute-force brake for exactly these addresses. They log in by key only, over the mesh, and pass NetBird's posture checks.
- **A new or changed admin device:** `just netbird-apply`, then deploy. Until then the device is penalised like any other source, never locked out harder than before.
- **OpenWrt devices** (gruffi, chummi, the APs, the switches): `openwrt/sshd-admin-exempt.sh` writes the same line into the sshd drop-ins from `openwrt/*/gen-files.sh`, with the mesh addresses from `admin-peers.json` plus gusto's LAN address from `inventory.json`. A device gets it with its next image build (gruffi also live since 2026-12-12). Over the mesh it only works on gruffi and chummi, which are NetBird peers themselves: the APs and switches see mesh traffic masqueraded by the routing peer (gruffi or ursalia), so there the exemption covers the LAN only. The routing peers' addresses stay out of the list on purpose, or everyone coming in over the mesh would be exempt.

## sshd: user CA for the agent's certificates { #ssh-user-ca }

`modules/ssh-user-ca.nix` (imported by `modules/ssh.nix`, [admin/nixlab#1962](https://github.com/admin/nixlab/issues/1962), spec [#1960](https://github.com/admin/nixlab/issues/1960)) lets the NixOS hosts trust the lab's SSH user CA. The option `lab.ssh.userCA.keyFiles` lists the CA public keys (a second line replaces a CA without a gap). **Empty, it changes nothing**; the real keys (`hosts/gusto/ssh/yubikey/lab-user-ca-s.pub` of the primary YubiKey and `lab-user-ca-r.pub` of the backup) are set for every NixOS host in `profiles/common.nix`, not in the module.

With a CA set, sshd gets `TrustedUserCAKeys`, `ExposeAuthInfo` and `AuthorizedPrincipalsFile /etc/ssh/authorized_principals.d/%u`. Only two users have such a file, so a certificate works for nobody else:

| Principal | Logs in as | Forced command |
| --- | --- | --- |
| `agent-read` | `agent` (unprivileged) | `lab-agent-read`: `version`, `failed`, `active <unit>`, `journal <unit>` (units from `lab.ssh.userCA.readJournalUnits`, an allowlist), `metrics <name>` (series of that name from the host's own node_exporter on loopback, names from `lab.ssh.userCA.readMetrics`, an allowlist, default `node_*`; `metricsPort` sets the port); plain words only |
| `agent-root@<host>` | `root`, only on the mesh address | `lab-agent-root`: logs, then runs the command as `$SHELL -c` would, so `nix copy`, `nixos-rebuild --target-host` and `just try` work |

Both wrappers write one JSON line per request to the journal (`journalctl -t lab-agent-read` / `-t lab-agent-root`): `{"v":1,"keyid":…,"serial":…,"command":…,"verdict":…}`; if the line cannot be written, nothing runs. sshd's own login line carries key ID and serial too. The per-host keys stay as they are. A principal names one host, so a root certificate for another host is refused. Test: `just test-vm ssh-user-ca` (software CA; expired, foreign-principal and other-host certificates are refused).

**Validity limit:** sshd itself does not limit how long a certificate is valid, so both wrappers read the validity from the certificate and refuse (and log `refused-lifetime`) anything valid longer than `lab.ssh.userCA.maxValiditySeconds` (default 3600) or without an end. There is no revocation list; a certificate ends by expiry.

**Dashboard:** `hosts/grammi/dashboards/agents/agent-certificates.json` (Agents / Agent SSH certificates, [admin/nixlab#1965](https://github.com/admin/nixlab/issues/1965)) reads the wrappers' JSON lines (journal tags `lab-agent-read` and `lab-agent-root`) and sshd's login lines from VictoriaLogs: certificate logins, root certificate logins, commands and refusals per host and key ID. No new shipper: the lines come with each host's journal. `tests/agent-certificates-dashboard.nix` runs the panels' queries against sample lines.

**Notice on root logins:** every root certificate login sends a push message (alert `AgentRootCertLogin`, phone only, never an issue, not held back by the night or the upgrade window). A root login from an address other than gusto's mesh address (`terraform/netbird/admin-peers.json`) also opens an alert issue (`AgentRootCertLoginUnexpectedSource`). Rules: `hosts/grammi/alerting/agent-certificates.nix`, tested against sample log lines in `tests/agent-certificates-dashboard.nix`. Issued certificates are counted by `lab-cert` on gusto ([30-minute SSH certificates](../how-to/lab-cert.md)) and shown on the dashboard.

## Certificates: deSEC tokens and CAA { #acme-caa }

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
| the name itself | names without a public address: `garage-ui` (aldrin), `debug-upload` (grammi lego), `intruvia` (grammi lego), `acme` (dns01proxy `3887855907`, plus its staging account `356071063`), `homeassistant` (the add-on `3887858217`), `dns`, `healthlog`, `mail-archiver` (ursalia), `ollama` (zorlock's Caddy `3964019482`, plus its staging account `366412493`), `gruffi`, `gruffi.peer` (acme.sh on gruffi `4077663431`, plus its staging account `383635894`) | the one client of that name, dns-01 |

The records at `proxy` are a union: a name there can be issued to any of the four accounts. That is still narrow, because each dns-01 account can only answer for the names its deSEC token may write (lego per host, the add-on via dns01proxy's `allow_domains`), and the proxy's account only via tls-alpn-01 on grammi's address.

What stays open: the apex of `homelab.example` (`issue "letsencrypt.org"`), for names outside the lab whose accounts are not ours – the apex server, `home` (Nabu Casa, which falls back to our apex through its CNAME) – and `personal.example`/`family.example`, where no service has a certificate.

- **Caddy's staging account is allowed at `acme`:** after a failed order (deSEC propagation, see `modules/acme.nix`) Caddy retries against Let's Encrypt staging and returns to production only once staging succeeds. With staging refused by CAA, one failed attempt blocked the renewal for good (forced renewal, 2026-11-20). Staging certificates are trusted nowhere. Both accounts are in grammi's backup and in the check (`dns01proxy`, `dns01proxy-staging`). The same holds for zorlock's Caddy at `ollama` since 2026-11-20: both accounts pinned, in zorlock's restic backup and in its check ([macOS hosts](../../hosts/explanation/macos-hosts.md#zorlock-backup), admin/nixlab#516).
- **ECDSA P-384 keys** (since 2026-12-06, admin/nixlab#857, a stopgap until post-quantum certificates exist): lego gets `--key-type ec384` through `extraLegoFlags` (`modules/acme.nix`). `security.acme.defaults.keyType` stays at its default on purpose: it is part of the account directory name, so changing it would register new accounts, which CAA refuses. The same key type is set for both Caddys (zorlock, dns01proxy) and gruffi's acme.sh. Exception: the NetBird proxy's certificates stay P-256, its library (`autocert`) has no option ([golang/go#83663](https://github.com/golang/go/issues/83663)). Account keys keep their type.
- **No wildcards:** `issuewild ";"` at the apex of all four zones; nothing in the lab uses one.
- **A new account breaks the renewal:** every client keeps its account in a state directory – lego under `/var/lib/acme/.lego/accounts` (the directory depends on email, key type and server: a changed `security.acme.defaults.email` registers a new account), Caddy under its data directory, the NetBird proxy as `acme_account+key` in its certificate cache. A new account (lost state, changed email) is refused by CAA. Change the client's `pinnedAccount` (or `accountUri`), `just dns-gen` and `just dns-push` first, then let the client register.
- **A new host has no account yet:** lego registers it with the first order, so there is nothing to pin before the install. The client is set to `pendingFirstOrder = true` (`modules/acme-caa-options.nix`): its names get no record yet, the zone's plain `letsencrypt.org` record lets the first order through, and every evaluation warns. After the first order: the URI from `account.json` (`registration.uri`, with lego 5 `registration.accountURL`) into `pinnedAccount`, `just dns-gen` and `just dns-push`, drop the flag. First used for sunni (admin/nixlab#853).
- **Accounts are in the backups:** `services.acmeCaa.clients` (`modules/acme-caa.nix`) names each client's account paths; every host adds `config.services.acmeCaa.backupPaths` to its restic job. aldrin's backup is on aldrin itself (admin/nixlab#22): it helps against a wiped directory, not a lost host.
- **The check:** `acme-caa-check`, hourly on every host with a client, resolves the CAA records that apply to each of the client's names (CNAME, climbing) and compares them with the account in use – from lego's `account.json`, Caddy's account file, for the NetBird proxy derived from its key (a `newAccount` request with `onlyReturnExisting`; autocert stores no URI). Metrics `nixlab_acme_caa_allowed`, `nixlab_acme_caa_pinned`, `nixlab_acme_account_info`; alerts `AcmeCaaRefusesAccount` (the next renewal would fail), `AcmeCaaNotPinned` (a name falls back to an open record – e.g. a new mesh-only name without its own record), `AcmeCaaCheckFailing`, `AcmeCaaCheckStale`. Grafana "Hosts / Hosts Overview", below the certificate expiry: "CAA pin check" (counts), "CAA per name" (allowed, pinned, lookup per host, client and name) and "ACME accounts (CAA pin check)" (account and method per client, time since the last check; admin/nixlab#523). Home Assistant's account is not on a lab host; its URI is set in `hosts/grammi/dns01proxy.nix` and checked against DNS only.
- **A new name:** nothing by hand. A certificate name of a client (lego takes `security.acme.certs`) gets its pin with `just dns-gen` – at the end of its CNAME chain, or at the name itself when it has no public record; push it before the first order, until then `AcmeCaaNotPinned` reports it.
- **Clients without an email are intentional:** dns01proxy (Caddy) and the NetBird proxy on grammi registered their accounts without one. Let's Encrypt no longer sends expiry mails; expiry is watched by the certificate exporter (`modules/metrics.nix`), and adding an email would create new accounts.
- **Tokens that can still write CAA:** `DNSControl` (workstation, sops) and the Tofu bootstrap token (`OpenTofu API-Key Management`), which may manage tokens and so effectively has full access (sops, `terraform/desec-tokens/secrets.yaml`). Both are left as they are on purpose.

## Pocket ID → NetBird: group sync { #group-sync }

Who is in which person group lives in Pocket ID only (`terraform/netbird/people.tf`). Until 2026-11-01 a change reached NetBird – and with it the reverse proxy's SSO group checks – only with the next `just netbird-apply`. Since then a timer on grammi reconciles every minute (`hosts/grammi/netbird-group-sync.nix`): for every person in `local.people` it sets `auto_groups` and `is_blocked` exactly as `netbird_user.person` computes them (person groups in Tofu's order, disabled in Pocket ID = blocked in NetBird), so the next plan shows no drift for them. Other groups in `auto_groups` stay untouched. Someone in neither `homelab` nor `homelab_admins` in Pocket ID is left alone and the run fails (the same check as Tofu's precondition). Every change is a line in the journal (`member: +home-lan`); right now instead of within a minute: `just netbird-group-sync`.

Decided 2026-11-01 (1b) over an unattended `tofu apply` (applies everything, the state lives on the workstation) and over drift detection alone. NetBird's own JWT group sync stays off (reasons in the header of `people.tf`). A SCIM receiver that Pocket ID pushes changes to right away is noted for later.

**Credentials**, each in a sops file of its own so either can be renewed alone:

- **NetBird:** token of the service user `group-sync` (`terraform/netbird/group-sync.tf`), role admin – NetBird 0.81 allows nothing narrower for updating users (`network_admin` may only read them). Whoever owns grammi owns NetBird's database anyway. Store: `just netbird-group-sync-token`, renew yearly: `just netbird-group-sync-token renew`.
- **Pocket ID:** API key of the dedicated admin user `netbird-group-sync` (no passkey, only for this key; shows up separately in the audit log, disabling the user locks the key at once). Pocket ID 2.19.2 cannot scope API keys: the key can do anything an admin can. It is fenced in on zummi: from grammi's mesh addresses nginx lets through only `GET` on the user list, single users and the key's own key list (`$pocketid_sync_allowed`); any other request with an API key is 403, from grammi and from the internet alike, so the key cannot change its own account either. Fully usable, the key would only be from the admin devices, and zummi refuses to build should grammi's addresses ever appear among them. That is why the sync reaches Pocket ID at zummi's mesh name (TLS still for `auth.homelab.example`). Creating the key: log in as `netbird-group-sync` with a login code from the admin UI, create the API key "netbird-group-sync" valid for a year, delete that user's old keys, then `just netbird-group-sync-pocketid-key`.

Then commit and deploy grammi each time. **Alerts** (`hosts/grammi/alerting/identity.nix`): NetbirdGroupSyncStale (an hour without a clean run), SyncCredentialExpiring (token or key expire in less than 30 days), PersonNotManaged (someone is in `homelab`/`homelab_admins` in Pocket ID but not in `people.tf`); every failed run also trips UnitFailed.

- A new person: after `just netbird-apply` commit the new `terraform/netbird/group-sync.json` and deploy grammi.
- `group-sync.json` also holds grammi's mesh addresses; when they change (new v6 address), deploy zummi.

## Paperless: from outside, share links (public) and the app (SSO)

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

## Grafana: public dashboards through `dash`

Since 2026-10-23 dashboards can be shared outside ("Share externally", "public dashboards" in Grafana). Only the Grafana role Admin may do that; the SSO login grants it to the Pocket ID group `grafana_admins` (a group just for this, `terraform/netbird/people.tf`; members are kept in Pocket ID and count from the next Grafana login). Everyone else is Viewer since #306: dashboards yes, Explore no – Explore would mean arbitrary queries against every host's journal. For the same reason `victoriametrics.homelab.example` and `victorialogs.homelab.example` (the vmui of VictoriaMetrics and VictoriaLogs, no auth of their own) only admit `homelab_admins`. The Viewer role hides Explore but is no hard barrier: Grafana OSS has no datasource permissions, so a Viewer can still send queries to `/api/ds/query`; the real gate is the proxy group of `grafana`.

**The path:** `grafana.homelab.example` has three kinds of path (per target, `access_action`, see [Publish a new service](../../services/how-to/new-service.md)): `/public-dashboards/`, `/api/public/` and `/public/` (assets) go through **without a login** and, in Traefik, through the AppSec WAF; `/metrics` (Grafana's own Prometheus endpoint, open by default – VictoriaMetrics scrapes it on loopback) is blocked with a 403; everything else goes to the SSO login. Until 2026-11-20 a name of its own, `dash.homelab.example`, carried the public paths; its links are gone. The proxy's bypass is what lets anonymous visitors in, Traefik's WAF router is what inspects them.

| Who | Path | Result |
| --- | --- | --- |
| Anyone with the link | reverse proxy → Traefik `apps` (host `grafana`, public paths) → Grafana | the shared dashboard only, read-only |
| SSO | `grafana.homelab.example` | dashboards; Explore and sharing for `grafana_admins` only |

**Passing a link on:** Grafana builds it from `root_url`, so it reads `https://grafana.homelab.example/public-dashboards/<token>`, and that is the link guests open – no host swap since 2026-11-20. The list of all shares is on the dashboard "Security / Shared dashboards" (`hosts/grammi/grafana-shares.nix`). It has two sources, joined on the dashboard's uid: a timer on grammi asks Grafana's API every 10 seconds and writes each share with its title, state and the template variables it uses as the metric `grafana_public_dashboard_info`; the link itself comes live from the same API through the datasource "Grafana API" (Infinity plugin) whenever the dashboard is opened. Both read as the service account "public-shares" (role Viewer), whose token `just grafana-shares-token` creates over SSH on grammi and writes straight into `hosts/grammi/grafana-shares.yaml`; neither needs the admin password (#407), and the datasource may reach only the list endpoint. Every dashboard links to the list at the top right ("Share externally"). The column "Manage" opens the dashboard's share dialog for pausing and revoking – a switch right in the table is not possible, since Grafana lets panel actions call its own API only with POST/PUT and pausing needs PATCH.

**Accepted on purpose:**

- The token in the link is the only secret, no PIN in front. A public dashboard is read-only and can be paused or deleted in Grafana at any time.
- Everyone who can open Grafana sees the links of active and paused shares in the list – they are meant to be passed on. The tokens stay out of VictoriaMetrics, though, which would keep them 12 months past a revoke, and a paused share's token works again once resumed (#408). Every share up to 2026-11-20 was revoked when this changed; the dead tokens in the old series expire with the retention. For a link that must stop working for good, **revoke** the share instead of pausing it.
- Grafana does share dashboards with template variables, but panels using one (e.g. `$job` in Hosts Overview) stay empty for guests; those need a copy without variables. The column "Variables" in "Security / Shared dashboards" shows which share is affected. Every panel also needs its datasource's uid, which is why the uids are pinned in provisioning and named in every dashboard (`hosts/grammi/grafana.nix`).
- As with every proxy name, CrowdSec on grammi only sees what Traefik logs on the `apps` entrypoint, not the TLS part in front of it.

## Home Assistant: SSH as the way back in { #home-assistant-ssh }

When Home Assistant locks everyone out or does not start, `ssh homeassistant` on gusto still works: the app "Terminal & SSH" (`core_ssh`) runs its sshd in a container of its own, next to Home Assistant (nixlab#2116). The web terminal does not count as a way back, it needs Home Assistant's own login.

| Path | Command | Needs |
| --- | --- | --- |
| Mesh, at home and away | `ssh homeassistant` | NetBird on both ends; policy `home-assistant-ssh` (`terraform/netbird/home-assistant.tf`): `admin-workstations` → TCP 22 only |
| Home LAN | `ssh homeassistant-lan` | gusto in the private network; gruffi lets it into the server network by its MAC address, so "Private Wi-Fi Address" has to be off for `homelab` |

- **Keys only:** a resident key on each YubiKey and one in 1Password, all three listed in the app (`authorized_keys`). The app switches password login off as soon as it has a key; its password field stays empty.
- **Set in Home Assistant, not here:** the keys and the port (Settings > Apps > Terminal & SSH > Configuration, Network: 22). Without a port the app starts no sshd at all, only the web terminal. Uninstalling the app deletes its host key; put the new one into `hosts.homeassistant.sshHostKeys` in `inventory.json` afterwards.
- **Who reaches the port:** the server network, and the NetBird group `home-lan` while away from home; not the internet, IoT or guests. Without a key nobody gets in.
- **What a login can do:** everything. `/config`, the other apps' configuration, the backups, and `ha` with the Supervisor's manager role.
- **When it does not help:** if the Supervisor, the operating system or the Raspberry Pi is down. Then: a screen and keyboard on the Pi, or a restore from the backup.

**Undo a client certificate requirement that locks everyone out** (Nabu Casa's procedure, not rehearsed):

1. `cp /config/.storage/http /config/http.backup`
2. Remove the `ssl_peer_certificate` line under `data` > `stable` in `/config/.storage/http`; the JSON has to stay valid.
3. `ha core restart`

## MQTT from outside: TLS passthrough to Home Assistant

`mqtt.homelab.example:8883` is the Mosquitto add-on on Home Assistant, for MQTT devices that are also used away from home (AWTRIX NG on an Ulanzi TC002). Same name, port and certificate everywhere, so a device is configured once:

| Where | Path |
| --- | --- |
| At home | the home router (Flint 4) answers `mqtt.homelab.example` with HA's LAN address (local DNS entry) → HA:8883 directly, also without internet |
| Outside | public CNAME to the reverse proxy → `netbird-proxy` on grammi, port 8883 → through the mesh to HA:8883 |

**HA is a NetBird peer** (NetBird add-on, `terraform/netbird/home-assistant.tf`), in a group of its own `home-assistant` – not in `servers`, so it reaches exactly two things, and only the proxy, grammi (alert webhook) and gusto (ha-mcp, [SSH](#home-assistant-ssh)) reach it. NetBird's DNS management is off for that group: HA keeps the home LAN's resolver, AdGuard on ursalia, with the home router (Flint 4, gruffi) behind it for the local names (conditional forwarding, `hosts/ursalia/adguardhome.nix`), so it also resolves when the internet is gone.

**TLS ends in Mosquitto, not at the proxy.** The service `mqtt` (`terraform/netbird/reverse-proxy.tf`) runs in L4 mode `tls` with the peer HA as its target: the proxy reads only the SNI and passes the connection through untouched. For an L4 service with a port of its own the proxy binds that port itself on all addresses (only 127.0.0.1 has to send a PROXY header there); grammi's firewall opens 8883 in `hosts/grammi/netbird-proxy.nix`.

**Rate limit instead of a login** (nixlab#309). L4 has no SSO, so Mosquitto's own users are the gate – and Mosquitto sees the proxy's mesh address for every outside connection, CrowdSec sees nothing of the passthrough. The only place that knows the real source is grammi's kernel: the nftables table `mqtt-ratelimit` (same file) lets each source (IPv4 address, IPv6 /64) open 20 new connections at once and then 4 a minute, and drops the rest; established connections are never touched. A device reconnecting after a power cut (AWTRIX: about 5 attempts in 70 s) stays well below. Dropped and accepted connections are counted (`nixlab_mqtt_ratelimit_packets_total`, dashboard *Security / MQTT edge*), and the alert `MqttConnectionFlood` fires above 50 drops in 15 minutes. Client certificates are not an option: the AWTRIX clock logs in with a user name and password only and cannot present one (nixlab#347). An ACL per user was meant to be the second layer; it is not enforced at the moment, see below.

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

## CrowdSec bans: what a banned address still reaches { #crowdsec-ban }

The firewall bouncer drops everything from an address CrowdSec has banned, on every port. For a client of the mesh that used to be more than the host's services: WireGuard went with it, and because NetBird's management, signal and relays live on grammi, a ban there took the client's whole mesh – and with the mesh the way to lift the ban. That happened to a signed-in admin on 2026-12-27 ([#2477](https://github.com/admin/nixlab/issues/2477)). Since then a ban leaves the mesh alone, and nothing else:

| From a banned address | grammi | aldrin, sunni, ursalia, zummi |
| --- | --- | --- |
| WireGuard of the host (UDP 51820) | open | open |
| WireGuard of the reverse proxy (UDP 51821), STUN (UDP 3478) | open | – |
| TCP 443: NetBird's management, signal and relay | open, through the lifeline | – |
| TCP 443: everything else (the NetBird dashboard, its login and REST API, every name behind the proxy, the web services) | blocked | blocked |
| Every other port: SSH, 80, mail, MQTT, … | blocked | blocked |

- **How:** `modules/crowdsec.nix` declares the bouncer's two nftables tables itself (`services.crowdsecBanPass`), with the accepts before the drop. They have to sit in the bouncer's own chain: a drop is final whatever another chain accepts.
- **The lifeline** (`hosts/grammi/netbird.nix`): grammi redirects new connections from a banned address to port 443 to a Traefik entrypoint of its own (`mesh-lifeline`, port 8444) that carries two routers, management with signal and the relay. Port 8444 is closed to anyone who dials it directly.
- **What the client notices:** connections that were open when the ban came are cut, NetBird reconnects through the lifeline, and what it reaches over the mesh keeps working. In the browser `https://mesh.homelab.example` answers with a 404 and the names behind the proxy with a certificate error. After the ban new connections go the normal way again.
- **The price:** the addresses on the community blocklist reach management, signal and relay again, as every address that is not on it does. Neither CrowdSec nor the WAF judges those two routers on 443 either; the peers authenticate with their keys.
- **Fewer bans in the first place:** on grammi, successful reads of Grafana's API by signed-in users no longer count (parser whitelist `homelab/grafana-api`), because opening a dashboard looks like a crawler to `crowdsecurity/http-crawl-non_statics`. Writes, errors and the public dashboards still do. The home line has an exemption of its own, see [Home line](waf.md#home-line).
- **After a firewall reload** the bouncer restarts, because the reload empties its sets and it fills them only at its start.

Tests: `just test-vm crowdsec-bouncer-pass crowdsec-grafana-api`. Finding and lifting a ban: [Troubleshooting](../../operate/reference/troubleshooting.md#crowdsec-ban).

Next: [Site gateway: Remote](site-gateway.md).
