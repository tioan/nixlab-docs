# Eine App gegen OIDC-Provider, Proxies und Datenbanken testen

Der Teststand ([admin/nixos-testbed](https://github.com/tioan/nixos-testbed), #1552) führt den End-to-End-Test einer App als NixOS-VM-Tests aus: zwei OIDC-Provider (Pocket ID, Keycloak), zwei Reverse Proxies (nginx, Traefik) mit TLS aus einer Test-CA, zwei Datenbankserver (PostgreSQL, MariaDB), Mailpit und ein Headless-Browser in Chromium, Firefox und WebKit. Ein Test nennt, was die App braucht; es gibt einen VM-Test pro Kombination `<idp>-<proxy>[-<db>]`. Offline, gepinnt, ohne Geheimnisse, auf dem Builder bleiben nur Store-Pfade.

Im Lab läuft er über einen Wrapper, `tests/testbed/`, mit den eigenen Teilen des Labs statt der Vorgaben des Teststands:

| Teil | In den Tests des Labs |
|---|---|
| Pocket ID | vorerst das 2.x aus nixpkgs; zummis 3.x, sobald der Teststand dessen Admin-API spricht |
| nginx | [`modules/web-baseline.nix`](https://github.com/tioan/nixlab-docs/blob/main/modules/web-baseline.nix): Sicherheits-Header, Default-Server |
| Traefik | dieselben Sicherheits-Header (`lab.web.securityHeaders`), wie grammi sie sendet |
| PostgreSQL | die Major-Version von grammi |
| Keycloak, MariaDB, Mailpit, Browser | die des Teststands, aus unserem nixpkgs |

## Ausführen { #run }

```bash
just testbed selftest
```

```bash
just testbed selftest keycloak-traefik-postgresql
```

Ohne Kombination: alle der App (der Selbsttest hat acht). Gebaut auf tummi als unprivilegierter Benutzer `agent-test`, ein Paar Kombinationen in etwa 4½ Minuten, 8–9 GiB VM-Speicher pro Kombination. Jeder Ausgabepfad enthält eine `report.md`: nixpkgs-Revision, Revision der App, Versionen von Provider, Proxy, Datenbank, Mailpit und Browsern, bestanden/fehlgeschlagen pro Schritt. Sie kommt als „Tested against …“ in einen Upstream-PR.

Die Standard-Kombination jeder App (`pocket-id-nginx` mit der ersten Datenbank) steht auch in `checks.x86_64-linux`, damit `just test-vm`, das `xcheck` des Gates und der nächtliche Prebuild sie ausführen; die volle Matrix liegt in `legacyPackages.x86_64-linux.testbed.<app>` und gehört nie zu `checks`.

Über das Agent-Gate (Kiro): `testbed <name> <app> [combo …]`, ausgewertet auf gusto, gebaut auf tummi wie bei `xcheck` ([gusto](../../hosts/reference/gusto.md)).

## Eine App anschließen { #app }

Eine neue Datei unter `tests/testbed/` (oder neben dem Paket der App) ruft `mkTest` des Wrappers auf, und `flake.nix` nimmt sie in `legacyPackages.x86_64-linux.testbed` auf und ihre Standard-Kombination in `checks`:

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

Die App kommt als `module` (ein NixOS-Modul, das `config.testbed.app.context` liest), `package` (ein Paket und eine Befehlszeile, gestartet von einer generischen Unit) oder `image` (ein OCI-Image-Archiv, `dockerTools.pullImage` per Digest). Um eine Änderung zu testen, bevor Upstream sie mergt, baut man die Form `package` aus dem Upstream-Quelltext an einem gepinnten Commit mit den Patch-Dateien. Die Argumente, die Fixtures (Benutzer alice, bob, carol, dave, erin; Clients `<app>-confidential` und `<app>-public`) und der Skript-Helfer (`tb.login`, `tb.logout`, `tb.login_url`, `tb.expect_claim`, `tb.mail_last`) stehen in der [README](https://github.com/tioan/nixos-testbed#readme) des Teststands.

## Apps im Lab { #apps }

- `opentodo`: OIDC-Anmeldung von OpenTodo, SSO-only an und aus (#1653).
- `intruvia`: native OIDC-Anmeldung von Intruvia v0.6.0, Form `package`, aus dem gepinnten Quell-Tag gebaut, mit PostgreSQL (#1652): `just testbed intruvia [Kombination ...]`, Kombinationen `<idp>-<proxy>-postgresql`. Nicht getestet: RFC 9207 `iss` im Callback (Strolch 2.9.0 liest es nicht) und die Sitzung des Providers nach dem Abmelden (Intruvia beendet nur die eigene). Die Browser-Schritte brauchen die Klick-Formen aus admin/nixos-testbed#5. Die Form `image` entfällt: Das ausgelieferte Image hat denselben Bytecode wie der Tag und läuft auf grammi.

## Im echten Browser ausprobieren { #interactive }

```bash
run="${XDG_CACHE_HOME:-$HOME/.cache}/nixos-testbed/$(date +%s)"; mkdir -p "$run" && cd "$run" && nix run ~/Projects/homelab/nixlab#legacyPackages.x86_64-linux.testbed.selftest.keycloak-nginx-postgresql.driverInteractive; cd - && rm -rf "$run"
```

Auf einer x86_64-linux-Maschine mit KVM. Im Driver: `start_all()`, dann `proxy.forward_port(8443, 443)`; auf der Maschine mit dem Browser `idp.testbed.test` und `app.testbed.test` auf die Adresse dieses Ports zeigen lassen und `ca.crt` aus `nix build --print-out-paths ~/Projects/homelab/nixlab#legacyPackages.x86_64-linux.testbed.ca` auf derselben Maschine vertrauen (die CA entsteht beim Bauen, es ist also die im Store dieser Maschine).

## Den Teststand selbst ändern { #develop }

Der Input ist per Tag gepinnt: `just bump testbed <tag>`, mit signiertem Commit. Gegen einen Checkout: `--override-input testbed path:../nixos-testbed`. Änderungen am Teststand gehen nach admin/nixos-testbed (öffentlich: neutrale Texte, siehe dort `AGENTS.md`).
