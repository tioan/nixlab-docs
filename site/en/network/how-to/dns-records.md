# Add public DNS records

The public zones (`homelab.example`, `personal.example`, `family.example`, `short.homelab.example`) are hosted at deSEC and written from `dns/` with DNSControl. Part of the records is generated from the host configurations (`dns/generated.js`, since admin/nixlab#839), the rest is hand-written in `dns/dnsconfig.js`. First decide where a new record belongs.

## Where does the record go?

| The name … | Where | Example |
| --- | --- | --- |
| is a service on a host, in that host's domain | `lab.dnsAliases."<fqdn>"` in the host's configuration (CNAME to the host) | `s3.aldrin.homelab.example` in `hosts/aldrin/garage.nix` |
| belongs to a host but is not a CNAME in its domain (apex, other zone, TXT, MX …) | `services.dnscontrol.records` in the host's configuration | `short.homelab.example` A/AAAA in `hosts/aldrin/shortener.nix` |
| is a service behind the NetBird reverse proxy | `hosts/grammi/proxy-services.json` or `terraform/netbird/proxy-names.json` | see [Publish a new service](../../services/how-to/new-service.md) |
| belongs to no host (mail, verification TXT, delegation, third-party service) | by hand in `dns/dnsconfig.js` | Mailbox.org, Nabu Casa `home`, `dyn` |

A host's own A/AAAA records come from `lab.publicAddress` (`modules/dns-lab.nix`) and need no entry. Neither do CAA records: they are generated from `services.acmeCaa.clients` (`modules/dns-caa.nix`).

Rule of thumb: if the record should disappear with the host or service, it belongs in the host's configuration. Only what belongs to no host goes into `dnsconfig.js`.

## A name for a service on a host

In the host's configuration, for example `hosts/aldrin/garage.nix`:

```nix
lab.dnsAliases."s3.aldrin.homelab.example" = { };
# or with its own TTL:
lab.dnsAliases."s3.aldrin.homelab.example".ttl = 3600;
```

This becomes `CNAME("s3.aldrin", "aldrin")` in `homelab.example`. The name has to be in the host's `networking.domain`, otherwise an assertion fails.

## Other records of a host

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

## Records that belong to no host

Straight into `dns/dnsconfig.js`, inside the zone's `D()` block, before `END`:

```js
D("homelab.example", REG_HOSTINGDE,
	// ...
	TXT("_github-pages-challenge-admin", "abc123"),
	CNAME("status", "stats.uptimerobot.com."),
END);
```

A target outside the zone needs the trailing dot. Put a short comment above saying what the record is for – for verification TXTs especially which service, so it can be found and deleted later.

## Certificates for names in another account's zone

A host's deSEC token belongs to one account (`terraform/desec-accounts.json`); lego takes one token per host. A certificate name in a zone of another account – aldrin's `mta-sts.remote.example` in the Remote's account (admin/nixlab#623) – needs nothing by hand: `modules/acme.nix` delegates its challenge into the host's own name (`dns01.delegation`, `modules/dns01-names.nix`):

```
_acme-challenge.mta-sts.remote.example  CNAME  _acme-challenge.mta-sts.remote.example.aldrin.homelab.example.
```

The CNAME comes out of `just dns-gen`, the target's TXT goes into the host's token scope with `just desec-names` and `just desec-apply`; lego follows the CNAME. The CAA pin is untouched: it sits at the end of the name's own CNAME chain (`aldrin.homelab.example`). If the other account's owner deletes the CNAME, renewals of that name fail (the certificate expiry alert says so) – which is also how they lock the host out.

## Workflow

1. Add the record as above.
2. Only for records from the configuration: `just dns-gen` rewrites `dns/generated.js`.
3. Check: `just dns-check` (offline) and `nix build .#checks.aarch64-darwin.dnsconfig .#checks.aarch64-darwin.dns-records` – `dns-records` fails while `generated.js` is behind.
4. Commit, PR, merge (`just merge <branch>`).
5. In the main checkout on `main`: `just dns-push`. It shows the preview first (the same as `just dns-preview`), then asks. Confirm only if the preview shows exactly the expected changes.

No host deploy is needed for DNS; records only go out with `just dns-push`.

## When the `dnsconfig` check fails

```text
nixos-dnscontrol: records written by hand break the CAA placement:
  healthlog.homelab.example CNAME …: … - assumed for CAA of …
```

The CAA pins are placed at the end of each name's CNAME chain. For that the generator assumes nothing is hand-written at the names it knows. A hand-written CNAME or wildcard at such a name would put the pins in the wrong place and block certificates. Fix: do not write the record in `dnsconfig.js`, put it in the host's configuration (`lab.dnsAliases` or `services.dnscontrol.records`) – then the generator sees it.

## Remove a record

Delete the line in `dnsconfig.js` or the option in the host's configuration, then as above (`just dns-gen` for records from the configuration). `just dns-push` shows the deletion as `DELETE …`. Example: the old `_tailscale-challenge` TXT, removed with admin/nixlab#854.

Next: [Certificate for a Shelly power strip](shelly-strip-certificate.md).
