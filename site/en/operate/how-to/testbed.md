# Test an app against OIDC providers, proxies and databases

The test bed ([admin/nixos-testbed](https://github.com/tioan/nixos-testbed), #1552) runs an app's end-to-end test as NixOS VM tests: two OIDC providers (Pocket ID, Keycloak), two reverse proxies (nginx, Traefik) with TLS from a test CA, two database servers (PostgreSQL, MariaDB), Mailpit, and a headless browser in Chromium, Firefox and WebKit. One test names what the app needs; there is one VM test per combination `<idp>-<proxy>[-<db>]`. Offline, pinned, no secrets, nothing left on the builder but store paths.

In the lab it runs through a wrapper, `tests/testbed/`, with the lab's own pieces instead of the test bed's defaults:

| Part | In the lab's tests |
|---|---|
| Pocket ID | nixpkgs' 2.x for now; zummi's 3.x once the test bed speaks its admin API |
| nginx | [`modules/web-baseline.nix`](https://github.com/tioan/nixlab-docs/blob/main/modules/web-baseline.nix): security headers, default servers |
| Traefik | the same security headers (`lab.web.securityHeaders`), as grammi sends them |
| PostgreSQL | grammi's major version |
| Keycloak, MariaDB, Mailpit, browsers | the test bed's, from our nixpkgs |

## Run it { #run }

```bash
just testbed selftest
```

```bash
just testbed selftest keycloak-traefik-postgresql
```

Without combinations: all of the app's (the self-test has eight). Built on tummi as the untrusted user `agent-test`, a pair of combinations in about 4½ minutes, 8–9 GiB of VM memory per combination. Each output path holds a `report.md`: nixpkgs revision, the app's revision, the versions of provider, proxy, database, Mailpit and browsers, pass/fail per step. It goes into an upstream pull request as "Tested against …".

The default combination of each app (`pocket-id-nginx` with the first database) is also in `checks.x86_64-linux`, so `just test-vm`, the gate's `xcheck` and the nightly prebuild run it; the full matrix lives in `legacyPackages.x86_64-linux.testbed.<app>` and is never part of `checks`.

Through the agent gate (Kiro): `testbed <name> <app> [combo …]`, evaluated on gusto, built on tummi as for `xcheck` ([gusto](../../hosts/reference/gusto.md)).

## Add an app { #app }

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

## Apps in the lab { #apps }

- `opentodo`: OpenTodo's OIDC sign-in, SSO-only on and off (#1653).
- `intruvia`: Intruvia v0.6.0's native OIDC sign-in, `package` form built from the pinned source tag with PostgreSQL (#1652): `just testbed intruvia [combination ...]`, combinations `<idp>-<proxy>-postgresql`. Not tested: RFC 9207 `iss` in the callback (Strolch 2.9.0 does not read it), and the provider's session after sign-out (Intruvia ends only its own). The browser steps need the click forms of admin/nixos-testbed#5. The `image` form is dropped: the shipped image has the bytecode of the tag and runs on grammi.

## Try it in a real browser { #interactive }

```bash
run="${XDG_CACHE_HOME:-$HOME/.cache}/nixos-testbed/$(date +%s)"; mkdir -p "$run" && cd "$run" && nix run ~/Projects/homelab/nixlab#legacyPackages.x86_64-linux.testbed.selftest.keycloak-nginx-postgresql.driverInteractive; cd - && rm -rf "$run"
```

On an x86_64-linux machine with KVM. In the driver: `start_all()`, then `proxy.forward_port(8443, 443)`; on the machine with the browser point `idp.testbed.test` and `app.testbed.test` at that port's address and trust `ca.crt` from `nix build --print-out-paths ~/Projects/homelab/nixlab#legacyPackages.x86_64-linux.testbed.ca` on that same machine (the CA is generated at build time, so it is the one in that machine's store).

## Change the test bed itself { #develop }

The input is pinned by tag: `just bump testbed <tag>`, with a signed commit. Against a checkout: `--override-input testbed path:../nixos-testbed`. Changes to the test bed go to admin/nixos-testbed (public: neutral texts, see its `AGENTS.md`).
