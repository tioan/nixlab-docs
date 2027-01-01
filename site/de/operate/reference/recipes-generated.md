# just-Rezepte (generiert)

Automatisch erzeugt aus dem `justfile`: jedes Rezept mit dem Kommentar darüber – Gegenstück zur [handgeschriebenen Auswahl](recipes.md). Die Kommentare sind englisch.

## `just commit message`

Commit all changes with a message. No-op on a clean tree, so that `ship` /
`ship-all` stay usable for re-deploying an already-committed state instead of
failing on git commit's exit 1.

## `just push`

Push to the origin remote (GitHub, admin/nixlab)

## `just merge branch`

Merge a PR branch (as pushed to origin) into main with a signed merge
commit and push. GitHub sees the PR's commits on main and marks it
merged; the branch itself is left alone. The lint checks, the public
docs check and the cheap eval checks run on the merge result first and a
red one stops before the push: nothing else runs them before the nightly
prebuild (whose gate then holds back flake.lock) or `just docs`.

## `just seal`

Put a signed empty commit on top of main and push - the way out when an
unsigned commit is the tip (a merge on github.com) and the hosts refuse
to upgrade. Signing it vouches for everything below it: look first.

## `just sync host`

Pull the latest config on a remote host, no rebuild. A modified flake.lock
there is always the leftover of a nightly upgrade that never finished
(git-deploy's modules/auto-upgrade.nix) - never built, never activated - and would
make `git pull` refuse; discard it first. The pull is the same signature-
checked one as the nightly upgrade (auto-upgrade-git-pull, #304): an
unsigned tip on main is refused here too - sign it with `just seal`.

## `just rebuild host`

Refuses while `just try` holds the host on a branch that /etc/nixos does
not contain yet; once it does (merged and pulled), the hold is lifted and
the rebuild runs. Every NixOS host has nixos-hold (modules/git-deploy-lab.nix).
Rebuild a remote host from its current /etc/nixos checkout

## `just check host`

Pull + dry-activate on a remote host without changing anything

## `just deploy host`

Pull + rebuild on a remote host in one go

## `just ship host message`

Commit, push, then deploy to one host

## `just ship-all message`

Commit, push, then deploy to every host

## `just deploy-all`

(ohne Kommentar)

## `just try host`

Builds and switches it like deploy-push, then holds the host there
(services.gitDeploy.hold) - the nightly upgrade, `just deploy` from main
and ursalia's push to cuckoosegg leave it alone until the branch is
merged. Run it from the topic's worktree. Requires a committed tree (the
hold names a commit) based on the current origin/main, since anything
older would roll back what others merged meanwhile. Refuses while another
branch holds the host. After merging, `just deploy <host>` lifts the hold
(cuckoosegg: ursalia's nightly push once its checkout has the merge).
Tofu (netbird-apply & co.) is not covered: one state, applied from main.
Try the current topic branch on a host before merging it to main

## `just release host`

E.g. when the attempt is abandoned. Does not switch anything back - run
`just deploy <host>` (or `just deploy-push cuckoosegg` from main) for that.
Drop a host's `just try` hold without merging

## `just drained host`

Exit 0 only when the host drains and nothing it holds back still runs.

## `just undrain host`

(ohne Kommentar)

## `just holds`

Every `just try` hold on every NixOS host. The pulled hosts directly over
the mesh; the push hosts through their builder, because only it reaches
their SSH (the NetBird push policies): one call, so one touch of the
security key for all of them, and its helper push-deploy-holds
(modules/push-deploy.nix) prints their lines (admin/nixlab#873).

## `just pve-image host pve`

Build a host's Proxmox image (vzdump .vma.zst) on ursalia and copy it
into the dump directory of a Proxmox host, ready for qmrestore - see
docs/install-cuckoosegg.md. The image stays only in ursalia's store
(unrooted, the nightly GC takes it). Copied in two hops through a temp
file here rather than `scp -3`: the Proxmox host may ask for a password,
and scp -3 cannot prompt for one (seen with vogon2, 2026-10-18).

## `just gc host`

Run the host's nightly garbage collection now (modules/nix.nix): keeps the
last 10 system generations, then collects everything they do not need.

## `just openinvento-image`

Build an OpenInvento test image on ursalia and roll it out on the test system
openinvento-dev.homelab.example, no deploy needed. It never touches the real
instance openinvento.homelab.example: that one has an image name of its own and
gets images through `just openinvento-release` only. Merges upstream main with
the refs listed one per line in ~/Projects/upstream/openinvento/testbuild.refs
(outside every repo; origin/pr/N means the current head of that upstream PR)
in the local throwaway branch test/ursalia, never pushed. Runs the backend
tests, copies the database, restarts, checks /api/health. Conflicts stop it;
resolved ones are replayed by rerere. Keeps the last 3 images and database
copies. OPENINVENTO_NO_RESTART=1 only builds and tags, for the first build
before the container exists.

## `just openinvento-release sha`

Take the image the test system runs over to the real OpenInvento instance,
openinvento.homelab.example - the only way an image gets there. Refuses any other
image, tries its migrations on a copy of the real database first, then asks;
only "release" goes on. Copies the database, restarts, checks /api/health.
Keeps the last 10 images and database copies (*.keep files stay).

## `just openinvento-dev-reset`

Delete all data of the test system openinvento-dev and fill it with invented
sample data (scripts/openinvento-sample.py). Accounts come back at the next
login. The instance name is fixed: it cannot hit the real one.

## `just mac-upgrade`

Update the Homebrew pins (Homebrew itself and every tap: flake input
nix-homebrew plus every input from a github:<owner>/homebrew-<name>
repository - homebrew-core, homebrew-cask, netbirdio-tap and whatever
`apps` pinned since; read from flake.lock) and hyprmac (HyprMac's own
flake: its version follows its cask, and Nix is its only updater), switch, then
`brew upgrade` what is installed, list the formulae and casks new in the
taps since the last pins (what `brew update` would have printed) - and
print the NetBird client version here next to the mesh's
(nixpkgs-netbird; bump that one deliberately, server first, see
flake.nix). Only on the workstation: the result is a
flake.lock change to commit like any other update; zorlock has no
Homebrew. Nothing else in flake.lock moves.

## `just apps *args`

Search, add and remove software in one round, then switch and commit.
Optional start term; another Mac with --host <host>. Or a subcommand:
install, uninstall (remove, rm), list, search.

## `just sync-zorlock`

Pull the latest config on zorlock, no rebuild

## `just rebuild-zorlock`

Rebuild zorlock from its current /etc/nixos checkout (no pull, no summary)

## `just check-zorlock`

Pull + show what a switch would change on zorlock

## `just deploy-zorlock`

Pull + switch zorlock, with the summary

## `just ship-zorlock message`

Commit, push, then deploy to zorlock

## `just builder-up`

Start the builder VM ahead of a build: a connection to vzvm on 31022 boots
the guest, is held until its sshd answers, and restarts the idle timer.

## `just builder-down`

Stop the builder VM now instead of after the idle time: SIGTERM makes vzvm
shut the guest down cleanly and exit; launchd starts it again (wiping the
data disk), listening for the next build.

## `just builder-status`

Whether the builder VM runs: vzvm's launchd state and pid (only the
top-level keys, one tab deep - nested entries have states of their own)
and vzvm's last events from the unified log (booting / stopping guest).

## `just reboot-zorlock`

Restart zorlock with an authenticated restart, now: the same script as the
weekly job (hosts/zorlock/reboot.nix), with the password from its sops
secret - nothing to type. From the home LAN, for the way back.

## `just zorlock-authrestart-password`

Write hosts/zorlock/authrestart.yaml: the password of zorlock's user, for
the authenticated restart (hosts/zorlock/reboot.nix). Asked for here
without echo, twice, never an argument. Commit it and deploy zorlock.

## `just claude-token-zorlock`

Write hosts/zorlock/claude.yaml from a token of `claude setup-token`
(run that first; it needs the browser login). Asked for here without
echo, never an argument. Commit it and deploy zorlock.

## `just version-check-run`

Start the weekly full run now (collect, Claude); log in /var/log/version-check.log

## `just version-check-fetch`

Copy every run from zorlock to .version-check/ in the checkout

## `just atuin-key-save`

Once, after `atuin register` against the server: store the client's key.

## `just atuin-key-restore`

After a reinstall: put the key back before `atuin login`. Refuses to
overwrite a key that is already there (a different key would make the
synced history unreadable for this client).

## `just topology`

Regenerate hosts/grammi/dashboards/hosts/topology.json from the flake (see
topology.nix). Run after adding a host, exporter or vhost; `nix flake check`
fails until you do. Via a temp file, so a failed eval leaves the old JSON.

## `just agent-context`

Regenerate docs/agent-context.md, the lab architecture for coding agents
(hosts, services, proxy apps, OIDC clients; lib/agent-context.nix). Run
after changing inventory.json, lib/host-roles.json, proxy-services.json or
terraform/pocket-id/; `nix flake check` fails until you do. Via a temp
file, like topology.

## `just inventory`

Show the validated lab inventory (inventory.json) with everything derived
from it - effective sites, reverse relations, upstream, unattended boot,
service dependencies, costs.
Fails with the list of all errors if inventory.json is invalid.

## `just inventory-test`

Check inventory.json, run the validator's tests
(the homelab-inventory input's, tests/inventory-lab.nix) and
compare the host keys with .sops.yaml - the inventory part of
`nix flake check`, without evaluating any host.

## `just services *args`

What the inventory's services run, read from the host configurations
(mkSoftware of the homelab-inventory input): per service name, version, license and language, as a
table; `just services --json` gives everything, the direct dependencies
included. Evaluates every host with a service that has a package path,
so it takes a while; fails if one of those paths leads nowhere.

## `just sbom *hosts`

SBOM of what runs on a host: CycloneDX, SPDX and CSV of the runtime
closure of /run/current-system, by sbomnix, into sbom/<host>.* (ignored
by git). Without hosts: every managed host. sbomnix runs where the system
is - on gusto itself, on the others over the mesh (root, zorlock as
admin) - pinned to the host's own nixpkgs, so the first run there
fetches it (~180 MB, collected by the next GC). Nixpkgs metadata
(licenses, descriptions) is left out: it is only there for a flake
reference, not for a running system; `just services` has the licenses of
the services. Go and Rust modules inside a package are not in the SBOM -
Nix fetches them in one piece.

## `just inventory-schema`

Regenerate inventory.schema.json (editor completion/hover for
inventory.json) from the spec (the homelab-inventory input plus the lab's
fields in lib/inventory-lab.nix). Run after changing a field there; `nix flake check` fails until you do. Via a temp file, like topology.

## `just inventory-diagram`

Render the inventory's format as a diagram - every section with its
fields, an arrow per reference - into
docs/site/common/diagrams/inventory-schema.svg, for the docs page
reference/inventory-schema.md. The Graphviz source comes from the spec
(lib.inventory.diagramDot); its hash is stamped into the SVG, and
checks.inventory-diagram fails until you rerun this after a format change.

## `just inventory-collect *args`

Collect what the devices can tell about themselves into inventory.json:
SSH host keys, interfaces (name, MAC, wifi/ethernet, link-local) and, for
hardware that is not virtual, vendor, model, product id and serial.
Managed hosts over the mesh (root, zorlock as admin); unmanaged devices
their host keys, at their first fixed IPv4 address, and for those with a
Linux shell the OS family from a login (/etc/os-release).

```
just inventory-collect                  all devices, fill in what is missing
just inventory-collect ursalia beryl    only these
just inventory-collect --force ursalia  overwrite with what the device reports
```

Without --force a value that differs is only printed - a changed host key
should be a decision. Values the device does not report (network, ipv4,
notes, interfaces it no longer has) are never touched, not even with
--force.

## `just known-hosts`

Write the SSH host keys from inventory.json to ~/.ssh/known_hosts.nixlab
for the workstation (the hosts get them via flake.nix). ssh reads the file
once ~/.ssh/config has, under "Host *":

```
UserKnownHostsFile ~/.ssh/known_hosts ~/.ssh/known_hosts.nixlab
```

## `just docs`

Build the project documentation in German and English: the private PDFs
docs/nixlab-documentation.private.{de,en}.pdf (local only, gitignored)
from the site pages in docs/site/, and the anonymised public version
(README.md, README.de.md, PDFs, site sources, modules/) into public-docs/,
the gitignored clone of the public repo admin/nixlab-docs in the main
checkout, whose workflow builds the site on GitHub Pages - see
docs/build.sh and docs/anonymize.sed. Aborts if any real value would slip
through, or if the public site does not build.

Publishes only from the current origin/main with a clean tree (nixlab#314):
from a branch, build for review with NIXLAB_DOCS_NO_PUSH=1.

Zensical from the Mac's nixpkgs, like the docs-site package takes the
caller's (nixpkgs-next until the 26.11 bump, nixlab#434).

WeasyPrint without its test suite: it is not in the binary cache for
aarch64-darwin, and building it locally segfaults in pytest (2026-10-19);
the runtime itself is not affected.

Fonts pinned from the flake (DejaVu Sans, Bold, Mono) through a dedicated
FONTCONFIG_FILE: without it WeasyPrint on the Mac saw only regular DejaVu
Sans - no bold headings, no monospace code - and with macOS' own fonts the
PDF would depend on the machine it is built on. Liberation Sans for the
inventory schema diagram: Graphviz measures its cells with Helvetica,
and Liberation Sans has the same widths - with DejaVu long field names
ran over their cells.

Then the private site doku.homelab.example: its hosts (services.docs-site in
inventory.json - aldrin for the mesh, ursalia for the home LAN) build it
from their own checkout, so they are deployed (`just deploy`: git pull and
a full rebuild - whatever else is new on main goes out too). Only when
main is pushed and nothing is uncommitted - otherwise the hosts would
build something other than this checkout, so the deploy is skipped with a
note. A host that fails does not stop the others; the recipe fails at the
end and names it. NIXLAB_DOCS_NO_DEPLOY=1 skips the deploy.

## `just prose *files`

Advisory grammar and spelling hints (ltex-cli-plus, offline) for the docs
pages changed against origin/main, or for the files given. Never fails
because of findings; the blocking part is the prose-style check (Vale).

## `just docs-serve`

Preview the private docs site - what doku.homelab.example serves (real values,
install guides) - from the working tree, uncommitted changes included, at
http://127.0.0.1:8000. Ctrl-C stops it. English at /, German at /de/.

## `just flake-check`

Every check of this flake for this machine's system (nixlab#324). On the
Mac: the pure evaluations - every host's system derivation, inventory,
OpenWrt settings, generated files - and the small darwin builds, a couple
of minutes. The NixOS VM tests exist for x86_64-linux only: `just test-vm`.

## `just test-vm *names`

The NixOS VM tests under checks.x86_64-linux, built on ursalia: all of them,
or only the ones named. Which checks are VM tests is read from the flake
(lib.vmTests: x86_64-linux only, with a test driver), so a new test needs
no edit here.

```
just test-vm                  all, about 15 min
just test-vm forwarding       one
```

## `just testbed app *combos`

The test bed (#1552, tests/testbed/): combinations of an app's tests under
legacyPackages.x86_64-linux.testbed.<app>, built on tummi as the untrusted
user agent-test (like the gate's xcheck); every combination, or the ones
named, two at a time. Each output holds a report.md with the versions
tested against.

```
just testbed selftest                               all eight
just testbed selftest keycloak-traefik-postgresql   one
```

## `just test-netdebug *names`

The VM tests of the network test box (#1861, tests/netdebug/), under
legacyPackages.x86_64-linux.netdebug-tests and not among the checks until
the module passes them; built on ursalia, all of them or the ones named.

```
just test-netdebug              all seven
just test-netdebug selftest     the test bed against itself
```

## `just test-stalwart-upgrade`

The rehearsal of a Stalwart upgrade on sunni (#1668), a template outside
the checks (#2176): first set `previousPackage` in tests/stalwart-oidc.nix
to the release sunni runs. Built on ursalia.

## `just forward-probe host`

Live check of the forward filter on a routing host (#311): a namespace on
the host plays an on-link neighbour and tries to reach the host's metrics
endpoint on grammi over the mesh. Must end "blocked" everywhere. The neighbour's address is one NetBird
would masquerade on that host: inside the routed network on ursalia (home
LAN, outside the DHCP pool) and cuckoosegg (a Hackspace range), any address
on the exit nodes. Runtime only, cleans up after itself.

## `just tf-state-passphrase`

Generate the state passphrase into terraform/secrets.yaml (sops, never on
disk in plaintext). Refuses to overwrite: without the old passphrase the
committed states cannot be read any more.

## `just tf-encrypt-states`

Once, 2026-10-24: rewrite every module's plaintext state encrypted and
commit the four of them. Reads plaintext through the unencrypted fallback
(TF_ENCRYPTION_MIGRATE); the plaintext only passes through the pipe.
Each old state stays next to it as <state>.pre-encryption (gitignored) -
delete those once every plan shows no changes. Skips states that are
already encrypted.

## `just tf-state-rekey`

Change the state passphrase (admin/nixlab#313): a new random one, every
module's state rewritten with it, then the swap in terraform/secrets.yaml -
states and secrets file in one commit. Run in the main checkout on main,
with no other tofu work in flight, then push.

Never loses a state: the new passphrase is stored first (as
tf_state_passphrase_next), each state is read with either passphrase and
written with the new one, and only checked with the new one alone before
the swap. Interrupted? Run it again - it picks up the stored next one.

What it cannot do: the old ciphertexts stay in git history, in every
host's checkout. If the old passphrase was weak, rotate what the states
hold as well (NetBird PAT and setup keys, Garage keys, deSEC tokens,
Pocket ID clients) - the new passphrase only protects what comes after.

## `just desec-migrate-state`

Once, 2026-10-18: copy the state from its old name (terraform.tfstate,
implicit default backend) to desec.tfstate, which the explicit backend
reads from now on. The old file stays as a backup. Refuses if the new one
already exists.

## `just desec-names`

Regenerate terraform/desec-tokens/acme-names.json - per host the names its
deSEC token may answer DNS-01 challenges for - from the flake
(lib.dns01Names). Run after adding a certificate name; `nix flake check`
fails until you do, and `just desec-apply` grants the new name. Via a temp
file, so a failed eval leaves the old JSON.

## `just public-addresses`

The hosts' static public addresses (lab.publicAddress) into
lib/public-addresses.json: the hosts' allow lists (lab.publicAddresses,
modules/crowdsec.nix) and the deSEC token pins read it. The flake check
public-addresses fails while the file is behind.

## `just host-roles`

Per host how it is deployed, its NetBird setup key group, its GitHub
deploy key, its restic exporter's bucket and whether it runs maintenance
mode (lib.hostRoles) into lib/host-roles.json: the justfile's hosts,
push_hosts and maintenance_hosts, terraform/netbird's setup keys,
terraform/github's deploy keys and terraform/garage's exporter keys read
it. The flake check host-roles fails while the file is behind -
after adding a host, run this, then the plans of those modules.

## `just proxy-backends`

The listeners the NetBird reverse proxy dials outside grammi, per service
with host and port (lib.proxyBackends, lab.proxyBackends in the host
modules), into terraform/netbird/proxy-backends.json, which
reverse-proxy.tf reads for the targets' ports. The flake check
proxy-backends fails while the file is behind - after changing a
listener's port, run this, then `just netbird-plan` (admin/nixlab#2426).

## `just desec-expiry`

Write when the deSEC tokens with a lifetime expire: the ACME tokens that
cannot be pinned (admin/nixlab#359) to terraform/desec-tokens/acme-expiry.json
as Unix seconds per host, and DNSControl's token of each account plus
gruffi's dyndns token (admin/nixlab#1613) to terraform/desec-tokens/
token-expiry.json as account -> token -> Unix seconds. grammi exports both
as nixlab_desec_token_expiry_seconds (hosts/grammi/desec-token-expiry.nix),
the alert DesecTokenExpiring warns 30 days ahead. Reads the states of both
accounts. Runs after every desec-apply, desec-key, desec-dnscontrol-key and
desec-ddns-key; commit the files and deploy grammi when they changed. Via
temp files, so a failed `tofu output` leaves the old JSON in place.

## `just desec-key host`

Mint a fresh ACME token for one host and write it straight into
hosts/<host>/desec.yaml, encrypted for that host (and the admin key) per
.sops.yaml - from `tofu output` into `sops encrypt`, never on disk in
plaintext, no SSH. Same pattern as netbird-key. Replaces the host's
existing token (the old one stops working at once - deploy the host right
after) or creates it if the host is new. A plain apply rather than
-target: replacing a token replaces its policies too, and a deSEC token
without policies has full write access to the account - the policies must
never lag behind. tofu shows the whole plan and asks first.
The account is the one whose zones hold the host's names
(acme-names.json); a host with names in two accounts is refused, as lego
takes one token per host.

## `just desec-remote-adopt`

The Remote account's first apply: creates the DNSControl token (and an ACME
token for every host with a name in remote.example) in an empty state.
Refuses once the state holds anything - then it is desec-plan/desec-apply
remote. Needs terraform/desec-remote/secrets.yaml (README.md there).

## `just desec-ddns-key`

Mint the home line's dyndns token (desec_token.ddns_home: may write only
the A and AAAA of uplinks.home.dyndnsName, admin/nixlab#444) and set it as
desec_ddns_token in openwrt/gruffi/secrets.yaml - from `tofu output` into
`sops set`, never printed, never on disk in plaintext. Replaces an existing
token (the old one stops working at once - run gruffi-ddns-token right
after). A plain apply, as with desec-key: the policies must never lag.

## `just desec-verify`

Verify each host's token actually enforces its scope - see
terraform/desec-tokens/verify-scope.sh. Needs no bootstrap token, only
the state; talks to deSEC from each host over the mesh.

## `just gruffi-ddns-token`

Put the home line's dyndns token on the running gruffi: after a rotation
(`just desec-ddns-key`), which makes the old token stop working at once.
The token comes from sops, straight into a 0600 file over SSH, never
printed. The updater itself (ddns-home.sh, its helper ddns-home-request,
hotplug script, collector, uci settings, cron entry) comes with the image
(gen-files.sh, 90-gruffi) and was copied by hand until then (nixlab#451,
docs/site/*/reference/gruffi.md); this recipe no longer installs it.
The recipe then drops the updater's state so one request goes out with the
new token, and says whether the name is in sync. Needs the LAN or the mesh:
run it from gusto in a terminal, not from Claude's pane.

## `just gruffi-acme-account-save`

--- gruffi: ACME account keys (nixlab#830) -----------------------------------
acme.sh's account keys (production and staging) from the running gruffi
into openwrt/gruffi/secrets.yaml, from where gen-files.sh puts them back
into every image. Through a pipe into `sops set`: never printed, never on
disk in plaintext. Run again only if gruffi has new accounts on purpose.
Needs the LAN or the mesh.

## `just gruffi-acme-account-check`

Do the saved keys give the accounts gruffi uses? Registers with each key
from sops in a temporary directory on gruffi - what a flashed router does
with its first order. Let's Encrypt answers a known key with its account.
The certificate, /etc/acme and uhttpd are not touched.

## `just gruffi-uapi-install`

Install uapi on the running gruffi - again after every `sysupgrade -n`
until the image carries it. The APK is uapi's release, pinned with its
sha256 in openwrt/gruffi/uapi.json and checked here before it leaves the
Mac; uapi is ucode only, one APK for every architecture. --no-network:
apk takes the dependencies only from what gruffi has installed (live
packages come from the image's build tree, never a feed - ABI drift), so
a missing one stops the install with nothing changed. The package's hook
adds /api/v4 to uhttpd.main and restarts uhttpd: LuCI is gone for seconds.

## `just gruffi-uapi-token`

A uapi token for terraform/gruffi-dns: may only write gruffi's DNS records
(dhcp:domains, dhcp:cnames) and only from gusto - its LAN address
(inventory.json) and its mesh addresses (terraform/netbird/admin-peers.json).
Minted on gruffi, straight from ssh into sops, never printed. Replaces the
previous token "terraform"; again after every `sysupgrade -n`, which drops
/etc/config/uapi.

## `just gruffi-dns-records`

Regenerate terraform/gruffi-dns/records.json - the names gruffi answers
itself - from openwrt/gruffi/uci.nix (dnsRecords). Run after changing an
exposure lan endpoint in the inventory; `nix flake check` fails until you
do. Via a temp file, so a failed eval leaves the old JSON.

## `just gruffi-dns-plan`

(ohne Kommentar)

## `just gruffi-dns-apply`

(ohne Kommentar)

## `just gruffi-dns-adopt`

The first run against an empty state: the import blocks adopt the image's
sections (main.tf, from_image), the rest are created. tofu shows the plan
and asks before it writes anything - expect only imports and creates, no
change and no destroy. Refuses once the state holds anything.

## `just pocketid-plan`

(ohne Kommentar)

## `just pocketid-apply`

(ohne Kommentar)

## `just pocketid-api-key`

Store a Pocket ID API key (Pocket ID admin UI -> Settings -> API Keys) in
terraform/secrets.yaml, for terraform/pocket-id and terraform/netbird.
Pocket ID keys expire: create a new one before the old one's date and run
this again. Then it writes the key's expiry to
terraform/pocket-id/api-key-expiry.json (pocketid-api-key-expiry); commit
both files and deploy grammi.

## `just pocketid-api-key-expiry`

Read when the stored Pocket ID API key expires (GET /api/api-keys with the
key itself, so only from an admin device, hosts/zummi/pocket-id-nginx.nix)
and write it to terraform/pocket-id/api-key-expiry.json as Unix seconds,
no secret: {"schema": 1, "keys": {"tofu": <seconds>}}. grammi exports it as
nixlab_pocketid_api_key_expiry_timestamp_seconds
(hosts/grammi/pocketid-api-key-expiry.nix); the alert PocketIdApiKeyExpiring
warns 30 days ahead. The list holds the keys of the key's own user and the
API does not say which one is the caller, so the earliest expiry counts:
delete old keys in the admin UI. The key goes to curl through its config on
stdin, never on a command line. Via a temp file, so a failed call leaves
the old JSON in place.

## `just pocketid-api-key-move`

Once, 2026-10-22: move the Pocket ID API key from terraform/netbird/
secrets.yaml, where it sat while netbird was its only user, to the shared
terraform/secrets.yaml. Refuses if the shared file already exists.

## `just garage-plan`

(ohne Kommentar)

## `just garage-apply`

(ohne Kommentar)

## `just garage-admin-token`

Copy Garage's admin token from aldrin (hosts/aldrin/secrets.yaml, which the
workstation key cannot read) into terraform/secrets.yaml - over SSH straight
into sops, never printed. Again after rotating garage_admin_token.

## `just github-plan`

(ohne Kommentar)

## `just github-apply`

(ohne Kommentar)

## `just github-key host`

New deploy key for a host's /etc/nixos checkout: generates an ed25519 key
pair in a temp dir, writes the private half sops-encrypted for the host
(and the admin key) to hosts/<host>/github.yaml and the public half to
hosts/<host>/github-deploy.pub, then registers it on GitHub - read-only or
not per lib/host-roles.json (githubDeployKey; a new host needs
`just host-roles` first). The temp dir is removed on exit. The old
key stops working with the apply, so commit and deploy right after.

## `just netbird-server-secrets`

Generate the NetBird server's three secrets and encrypt them straight into
hosts/grammi/netbird-server.yaml. Encrypting only needs the public keys in
.sops.yaml, so this runs here, without SSH, and nothing plaintext touches
the disk: the values exist only inside this pipe (printf is a shell
builtin, so they never show up in another process's argv either).
Refuses to overwrite - losing netbird_store_encryption_key means
recreating every setup key and API token, so rotating is a deliberate
`rm` first, never a side effect.

## `just netbird-setup-owner`

Create the NetBird owner account, once, right after the first deploy.

/api/setup is open to anyone until the first account exists, so nginx
never forwards it (see netbird.nix); this goes over SSH to the loopback
listener instead. The server is started with NB_SETUP_PAT_ENABLED=true, so
the same call also returns a Personal Access Token for the owner - it goes
straight into terraform/netbird/secrets.yaml (workstation key, like the
deSEC bootstrap token) and is never printed. terraform/netbird uses it to
bootstrap; it expires after 30 days.

## `just netbird-proxy-token`

Create the access token netbird-proxy registers with (hosts/grammi/
netbird-proxy.nix) and encrypt it straight into
hosts/grammi/netbird-proxy.yaml - from the server's stdout through this
pipe into sops, never on disk in plaintext. `admin token create` prints
the plain token only once; the server keeps a hash. Refuses to overwrite:
rotating means revoking the old one first
(ssh root@grammi... netbird-server-admin token list / token revoke <id>),
then `rm` the file and run this again.

## `just netbird-plan`

(ohne Kommentar)

## `just netbird-apply`

(ohne Kommentar)

## `just netbird-expected-peers`

Write the expected peers per host (terraform/netbird/expected-peers.tf)
to terraform/netbird/expected-peers.json, which grammi exposes as the
metric netbird_expected_peers. Runs after every netbird-apply; commit the
file and deploy grammi when it changed. Via a temp file, so a failed
`tofu output` leaves the old JSON in place.

## `just netbird-admin-peers`

Write the mesh addresses of the admin devices - the group
admin-workstations (terraform/netbird/admin-peers.tf) to terraform/netbird/admin-peers.json - the allow list of
the private docs site on aldrin and ursalia (flake.nix, docs-site) and of
pocket-id's admin paths on zummi (hosts/zummi/pocket-id.nix). Runs
after every netbird-apply; when the file changed, commit it and deploy
aldrin, ursalia and zummi. Via a temp file, and refuses an empty list: an empty
allow list would lock every admin out (the module asserts it as well).

## `just netbird-group-sync-json`

Write what the group sync on grammi needs (terraform/netbird/group-sync.tf:
person groups in Tofu's order, people, grammi's mesh addresses) to
terraform/netbird/group-sync.json. Runs after every netbird-apply; when
the file changed, commit it and deploy grammi (the sync) and zummi (the
addresses nginx lets read Pocket ID's users).

## `just netbird-group-sync-pocketid-key`

The group sync's Pocket ID API key into hosts/grammi/
netbird-group-sync-pocketid.yaml. The key belongs to the Pocket ID admin
user netbird-group-sync (no passkey, nothing but this key); create it in
a browser session as that user (log in with a login code from the admin
UI), name "netbird-group-sync", expiry one year. Old keys of that user:
delete them, the expiry alert looks at the earliest. Encrypting needs
only the public keys.

## `just netbird-group-sync`

Run the group sync on grammi now instead of waiting for its timer (every minute),
and show what it did.

## `just netbird-geolite-refresh`

Fetch the current GeoLite files for netbird-server now (alert
NetbirdGeoliteBehind, hosts/grammi/netbird-geolite.nix). grammi does this
weekly by itself (netbird-geolite-refresh.timer, #1401) when upstream has
newer files; this runs the same script on grammi with --force, whatever
upstream's date. It moves the files aside and restarts netbird-server -
which interrupts the mesh's management for as long as the download takes
(peers keep their tunnels, new logins and changes wait). If the server has
not loaded new files after 5 minutes, the old ones go back and it is
restarted with them. Details: hosts/grammi/netbird-geolite-refresh.sh.

## `just netbird-import`

Adopt what the NetBird account already has into Tofu state: looks each
resource up through the API by name and runs `tofu import` for it,
skipping whatever the state already knows (safe to re-run). For a lost or
fresh state against an existing account; the Default policy imports
itself through the import block in main.tf. The setup keys' plaintext
cannot be recovered (NetBird only returns it on creation) - the keys are
adopted so `netbird-key` replaces them properly, and simply have no value
in `setup_keys` until then. Afterwards run `just netbird-plan`.

## `just netbird-pocketid-client`

Store the Pocket ID OIDC client for NetBird (created by hand in Pocket ID,
callback https://mesh.homelab.example/oauth2/callback) in
terraform/netbird/secrets.yaml. `sops set --value-stdin` keeps both values
out of every process's argv; the workstation key decrypts the file, so
this needs no SSH.

## `just netbird-proxy-validate`

Have NetBird validate the reverse proxy's custom domains - one per zone,
terraform/netbird/reverse-proxy.tf: it resolves validation.<zone>, which
must be a CNAME to proxy.homelab.example (DNSControl), within 48 h of the
domain's creation. The check runs in the background on grammi, through
grammi's resolvers (ffmuc) - a name asked for before deSEC served it is
cached there as missing for up to an hour (SOA minimum 3600). So: push
DNS a few minutes ahead; this re-triggers every 30 s for up to 15 min and
stops once every custom domain is validated. Then `just netbird-apply`.

## `just netbird-proxy-certs`

Get every NetBird reverse proxy service its certificate and make the
dashboard show it. Works around netbird discussion #7118, hit for every
new service so far (the grammi names 2026-10-19, doku 2026-10-20): the
proxy only fetches a new name's certificate (ACME tls-alpn-01) on the
first request from outside, and even then never reports it to the
management server - the dashboard hangs at "Issuing certificate..."
until netbird-proxy restarts, finds the certificate on disk and reports
it. So: for every service without certificate_issued_at, request it once
through the proxy's public address (retrying while the certificate is
being issued - the first requests fail the TLS handshake), then restart
netbird-proxy on grammi once and check again. Does nothing when every
service has its certificate; runs at the end of `just netbird-apply`.
A new name has to be in public DNS first (DNSControl, a few minutes
ahead), or Let's Encrypt cannot reach the proxy for it.

## `just netbird-debug-upload-secret`

Secret path segment for the public way in to the upload server
(https://mesh.homelab.example/debug-upload/<secret>/, hosts/grammi/
netbird-debug-upload.nix): random hex straight into hosts/grammi/
netbird-debug-upload.yaml, never printed. Commit it and deploy grammi;
only jobs running right then notice a change.
New secret path for NetBird debug bundle uploads.

## `just telemetry-ingest-public-secret`

Secret path segment for the public write-only way into vmauth that the work
Mac uses (https://mesh.homelab.example/ingest/<secret>/api/v1/import/prometheus,
hosts/grammi/telemetry-ingest-public.nix, admin/nixlab#1370): random hex
straight into hosts/grammi/telemetry-ingest-public.yaml, never printed.
Commit it, deploy grammi, then put the URL into the work Mac's env file
(KIRO_VM_URL): read the secret with `sops decrypt --extract
'["telemetry_ingest_public_path"]' hosts/grammi/telemetry-ingest-public.yaml`.
New secret path for the work Mac's public telemetry ingest.

## `just netbird-debug-bundle-list`

Stored bundles on grammi: key, size, upload time. Nothing else.

## `just netbird-debug-bundle-dns key`

The DNS-related lines of a bundle - resolved domains, the status' DNS
lines, and matching lines of the client and app logs. Runs on grammi; the
zip (with the peer's private key) never comes over.
Show only the DNS-related lines of a stored bundle.

## `just netbird-debug-bundle-rm key`

Delete a bundle before its 24 h are up.

## `just netbird-rotate-token`

Move the service user's token (netbird_token.terraform) from Tofu state
into terraform/netbird/secrets.yaml and drop the owner's setup token, so
the recipes stop depending on a personal account. Run once after the
first `just netbird-apply`, and again after replacing the token (yearly,
see main.tf). `tofu output -json` of a string is already the JSON string
`sops set` wants, so the value goes pipe to pipe. Refuses an empty value -
an imported token has none, its plaintext only exists at creation.

## `just netbird-renew-token`

Replace the service user's token (every 90 days, when NetbirdTokenExpiring fires) and
store the new one: the replace authenticates with the current token, then
netbird-rotate-token swaps it in secrets.yaml.

## `just netbird-key host`

Mint a fresh one-off setup key for one host and write it straight into
hosts/<host>/netbird.yaml, encrypted for that host (and the admin key)
per .sops.yaml - piped from `tofu output` into `sops encrypt`, never on
disk in plaintext. The key is valid for 24 h and single use; run this
right before deploying the host's NetBird client, and again whenever the
host has to re-register (reinstall, lost state). A targeted `tofu apply`
(#394): only this one key is replaced, and tofu shows the plan and asks
before it applies - none of the netbird-key* recipes passes -auto-approve.

## `just netbird-router-key`

Mint a fresh setup key for the home LAN's fallback routers (the two Apple
TVs, group home-routers - see terraform/netbird/home-lan.tf) and put it on
the Mac's clipboard: never printed, never on disk. Universal Clipboard
hands it to the iPhone, whose keyboard prompt for the Apple TV can paste
it (Settings > Change Server > https://mesh.homelab.example:443 > Add this
device with a setup key). Reusable for two registrations, valid for 24 h;
run it again when an Apple TV has to re-register. A targeted `tofu apply`
of that one key; tofu asks before it applies.

## `just netbird-key-homeassistant`

Setup key for Home Assistant's NetBird add-on (terraform/netbird/
home-assistant.tf): creates group and key only - the rest of the module
needs the registered peer - and puts the key on the Mac's clipboard.
One-off, valid for 24 h; run again if HA ever has to re-register.

## `just netbird-key-gruffi`

Setup key for gruffi (terraform/netbird/gruffi.tf), on the Mac's clipboard:
never printed, never on disk. The join command is in that file. One-off,
valid for 24 h; run again after every `sysupgrade -n`.

## `just netbird-key-mudi7`

Setup key for the Mudi 7 travel router (terraform/netbird/
travel-router.tf), on the Mac's clipboard: never printed, never on disk.
Paste it on the Mudi at the silent `read -s` prompt of the join command
in that file. One-off, valid for 24 h; run again if it has to re-register.

## `just netbird-key-chummi`

Setup key for chummi, the Slate 7 Pro travel router on OpenWrt
(terraform/netbird/travel-router.tf), on the Mac's clipboard: never
printed, never on disk. The join command (pbpaste into ssh) is in that
file. One-off, valid for 24 h; run again after every `sysupgrade -n`.

## `just netbird-key-cubbi`

Setup key for cubbi, the fallback router (terraform/netbird/
fallback-router.tf), on the Mac's clipboard: never printed, never on
disk. The join command (pbpaste into ssh) is in that file. One-off, valid
for 24 h; run again after every `sysupgrade -n`.

## `just netbird-key-nanokvm`

Setup key for the NanoKVM Go+ (terraform/netbird/nanokvm.tf), on the
Mac's clipboard: never printed, never on disk. Its web UI only knows
NetBird Cloud via SSO, so it joins from the web UI's terminal - the join
command is in that file. One-off, valid for 24 h; run again if it has to re-register.

## `just netbird-key-techo5`

Setup key for a TECHO5 device (Echo Show 8 on the TECHO5 firmware,
terraform/netbird/techo5.tf), on the Mac's clipboard: never printed,
never on disk. Paste it on the device's setup page (Network > NetBird) -
the steps are in that file. One-off, valid for 24 h; run again if it has
to re-register.

## `just netbird-proxy-smoke`

Smoke test of the proxy's per-path access (terraform/netbird/reverse-proxy.tf,
local.path_services) from the public side: every request goes to the
proxy's public address with --resolve, because this machine resolves the
service names through the mesh (to ursalia), which is not what a visitor
sees. Run it after every apply that touches a path service and during
proxy maintenance too (`just proxy-maintenance`): the statuses below hold
in both states, only the body differs (the maintenance page for bypass).

Expectations: sso = redirect to the login (mesh.homelab.example), open = past
the login (any status except sso and 403 - the backend decides), own =
open, but a redirect of the application's own is fine, app =
like open, and a 404 must carry the application's JSON, block = 403,
bad = 400 (path traversal is refused by the proxy). The forged
X-NetBird-User header goes along on every request: bypass and block must
not let it turn a request into an SSO one, and the SSO paths must not
take it for a login.

## `just intruvia-secret`

The database password, one value, encrypted straight into
hosts/grammi/intruvia.yaml (same pipe as netbird-debug-upload-secret: the
value only exists inside it). Refuses to overwrite: the password is also set
on the PostgreSQL role at every start of intruvia-db-password.service, so
rotating is `rm` the file, run this, deploy - a deliberate step.

## `just maxmind-secret`

MaxMind account ID and licence key (free GeoLite account) for Intruvia's own
GeoIP source (hosts/grammi/intruvia-geoipupdate.nix, #1504), encrypted
straight into hosts/grammi/maxmind.yaml. The values are read from the
environment (MAXMIND_ACCOUNT_ID, MAXMIND_LICENSE_KEY, e.g. through `op run`)
and reach jq through pipes only, never argv. Refuses to overwrite.

## `just intruvia-oidc-secret`

The Pocket ID client's secret (terraform/pocket-id/intruvia.tf) from Tofu
state into hosts/grammi/intruvia-oidc.yaml. The file's existence switches
the sign-in on (hosts/grammi/intruvia.nix).

## `just intruvia-password`

Sets a new password for the initial administrator (`admin`) and stores it in
the 1Password login "Intruvia admin" (vault Private, tag intruvia, user
admin, so 1Password fills the sign-in form), never on
screen: upstream prints a label line and the password on the next line;
that line goes ssh -> variable -> jq (env) -> op on stdin
(scripts/op-store-secret.sh).
The first start prints one too, but its output is dropped on purpose (log
driver none, no password in the journal or in VictoriaLogs), so this is how
to get a login the first time; later it is the way out of a lost password.
Stops the service for the few seconds the reset needs: it takes the
runtime lock and fails while the application holds it. Upstream's own tool
(intruvia-reset-viewer-password in the image); it replaces the hash only.

## `just intruvia-crowdsec-token host`

A host's Intruvia ingest token for CrowdSec (modules/crowdsec-intruvia.nix):
create the machine in Intruvia (Administration -> Machines, producer
CrowdSec, scope event:ingest only), then paste the token shown once
(tokenId:tokenValue) at the prompt. It goes straight into
hosts/<host>/crowdsec-intruvia.yaml (sops), never into argv or the shell
history. Commit the file, deploy the host. Reports flow only while
"enabled" is true in hosts/grammi/intruvia.json.
It also asks for the token's expiry date (shown with the machine in
Intruvia) and writes it, as midnight UTC of that day, into
hosts/grammi/intruvia-tokens.json: grammi exports it and
IntruviaTokenExpiring warns 30 days ahead (nixlab#1322, phase 4). grammi's
evaluation fails for a host with a token file and no date there.

## `just secrets host`

Edit a host's sops secrets, then bring the result back into the repo.

Secrets have to be edited *on the host*: each secrets.yaml is encrypted to
that machine's post-quantum age key (/var/lib/sops-nix/key.txt,
modules/sops-age-pq.nix) plus the offline recovery key, neither of which
lives on this workstation. `ssh -t` is required, otherwise sops gets no TTY
and the editor never opens.

## `just pull-secrets host`

Copy a host's secrets.yaml back into the repo and clean the host's checkout.

Without this the edit only ever exists on the machine, the repo drifts, and
`just sync` later refuses to pull over the local modification. That is
exactly how garage_ui_oidc_client_secret ended up uncommitted on aldrin.

## `just push-key host`

Key for ursalia's nightly push deploy of a push host (cuckoosegg,
remote-collector; hosts/ursalia/push-deploy.nix): private half encrypted into
hosts/ursalia/push-<host>.yaml (ursalia + admin, see .sops.yaml), public
half into hosts/<host>/push-key.pub. ssh-keygen needs a file, so the
private key exists in plaintext only in a private temp dir for the
seconds this runs. Rotating = run it again, then deploy the host (new
public key) before ursalia (new private key) - or the next night's push
fails.

## `just root-password host`

root's console password for a NixOS host (modules/base.nix, users are
immutable since admin/nixlab#310). A random one: 24 characters, letters
and digits without y/z (the console keymap is German, a VNC client's
often is not) and without 0/O/o/1/l/I - about 136 bits. Two files, both
encrypted here (encrypting needs only the public keys, see .sops.yaml):

```
hosts/<host>/root-password.yaml        yescrypt hash, host + admin -
what the host reads
hosts/<host>/root-password-plain.yaml  the password, workstation +
admin - for `just
root-password-show <host>`,
`root-password-copy` and
`root-password-type`
```

The password goes from /dev/urandom through pipes into mkpasswd and sops
only: no argument (ps would show it), no file, no output. Changing it =
run this again, commit both files, deploy the host.

## `just root-password-show host`

Print root's console password for a host (from `just root-password`).
Needs the workstation key (SOPS_AGE_KEY_CMD, hosts/gusto/home.nix). Run
it yourself in Ghostty - not as a `!` command in the Claude app, whose
output goes into the conversation. The password is meant for a console,
not for a log or a chat.

## `just root-password-copy host`

The same password onto the Mac's clipboard, never printed. For consoles
that take a paste; the provider console of zummi (IONOS) takes single keys
only, so use `just root-password-type <host>` there. Read into a variable
first: a failed decrypt leaves the clipboard as it was.

## `just nanokvm-mcp-key`

Store the NanoKVM Go+'s MCP API key for the Claude Code bridge on ursalia
(hosts/ursalia/claude-remote.nix). The key is shown in the KVM's web UI
under Settings > MCP once MCP is on; it is read silently here and goes
straight into hosts/ursalia/nanokvm-mcp.yaml (sops, ursalia + admin -
encrypting needs only the public keys). Commit, then deploy ursalia.

## `just nanokvm-cert`

Fetch the CA of the NanoKVM Go+ (Rigel firmware) as ursalia's nginx sees it
and pin it (hosts/ursalia/nanokvm-go.crt, claude-remote.nix). Rigel sends
its server certificate first and the CA that issued it last; the CA stays
when the server certificate changes. Shows the pinned and the offered one
side by side; only on "y" is the file replaced. Compare the SHA-256
fingerprint first with the web UI (Settings, Paired devices, KVM
certificate), opened over the mesh - a certificate taken over the network
is only as good as that check. Commit, then deploy ursalia.

## `just maintenance-key`

Copy the bypass token to the clipboard - never printed. Taken from grammi's
decrypted secret over SSH: the workstation has no key for the hosts' sops
files. Paste it at https://<name>/_maintenance/bypass; the cookie then
holds for every name under homelab.example for 12 h.

## `just maintenance-token`

Create the bypass token once and write it to every host that runs the
module (hosts/<host>/maintenance.yaml, sops). The same token everywhere,
since the cookie covers all of homelab.example. Refuses to overwrite: rotating
means `rm hosts/*/maintenance.yaml`, running this again, and deploying
those hosts. The hosts are maintenance_hosts (lib/host-roles.json: the
NixOS configurations with services.maintenanceMode.enable; the flake
check host-roles keeps the file current). Commit, then deploy.

## `just waf-key host`

Register the WAF's bouncer - nginx-appsec, or traefik-appsec on a host
with Traefik - with a host's CrowdSec LAPI and store its key in
hosts/<host>/waf.yaml (sops, host + admin - see modules/waf-lab.nix).
The key goes from cscli on the host straight into `sops encrypt` here,
never printed or on disk in plaintext. Refuses to overwrite: rotating
means `cscli bouncers delete <name>` on the host, `rm` the file, and
running this again. Commit, then deploy the host.

## `just docs-login-key`

New key for the private docs from the internet: the NetBird proxy sends it
to aldrin's login listener, which serves only requests that carry it
(modules/docs-site.nix, terraform/netbird/reverse-proxy.tf). Written to
both sides - aldrin's secrets.yaml only opens with aldrin's host key, so
that one is set on aldrin and copied back (as in `just secrets`). Then
commit both, just netbird-apply and deploy aldrin.

## `just spamhaus-dqs-key`

Spamhaus DQS key for the backup MX's DNSBL (hosts/aldrin/backup-mx.nix,
admin/nixlab#853): read from the terminal without echo, set on aldrin
(its secrets.yaml only opens with aldrin's own age key, as in
docs-login-key) and copied back. Also the way to rotate it. Then commit
hosts/aldrin/secrets.yaml and deploy aldrin.

## `just gw-remote-pki`

OpenVPN keys for gw-remote (hosts/gw-remote/container.nix, issue #84): a CA of
its own, the server certificate, one client certificate per uplink
profile of the Remote site's ER7206 and the tls-crypt key - encrypted
straight into hosts/gw-remote/secrets.yaml (server side, for aldrin) and
hosts/gw-remote/clients.yaml (workstation only), never on disk in plaintext.
The CA key is thrown away: a new client means a new CA and new profiles
for both uplinks, which is cheaper than keeping a CA key safe for years.
RSA, not EC: which OpenVPN the ER7206 runs is not documented. Refuses to
overwrite; delete both files to start over.

## `just gw-remote-ovpn uplink out`

The ER7206's OpenVPN client profile for one uplink (uplink1, uplink2 -
hosts/gw-remote/site.json), with certificate, key and the tls-auth key
inline, as the Omada controller imports it (VPN > VPN Client > OpenVPN,
bound to that uplink's WAN). Kept to what the ER7206 takes: its client
silently drops a profile with tls-crypt, the controller wants an IP as
the server (aldrin's, from DNS), and newer options are left out. Written to <out> with mode 600 - it is the client's
login, delete it after the import. Needs the workstation key (1Password).

## `just dns01proxy-key-homeassistant`

Password for an account on dns01proxy (hosts/grammi/dns01proxy.nix):
random, its bcrypt hash into that account's sops file on grammi. The old
password stops working with the next deploy of grammi. Writing the hash
needs no 1Password - encrypting only takes the public keys.

```
homeassistant  password on the Mac's clipboard, for the Let's Encrypt
add-on (httpreq_password); hash: hosts/grammi/dns01proxy.yaml
gruffi         password into openwrt/gruffi/secrets.yaml
(dns01proxy_password, sops set: needs the workstation key),
for acme.sh (openwrt/gruffi/uci.nix, `just gruffi-acme`);
hash: hosts/grammi/dns01proxy-gruffi.yaml
shelly         password into the file named by the argument (mode 0600,
its directory 0700), for shelly-cert-push (nixlab#386);
hash: hosts/grammi/dns01proxy-shelly.yaml
```

## `just dns01proxy-key-gruffi`

(ohne Kommentar)

## `just shelly-cert-push-password file`

The existing password of dns01proxy's account `shelly` (the file that
`dns01proxy-key-shelly` wrote) into ursalia's sops file for the runner
(hosts/ursalia/shelly-cert-push.nix). Nothing is minted: grammi's hash
keeps matching. The value goes through a pipe, never into argv.

## `just shelly-cert-push-account-backup`

Backup of shelly-cert-push's ACME account (the key behind the CAA pin in
hosts/grammi/dns01proxy.nix) from ursalia's state directory into a sops file
of its own. The NixOS config never declares it as a secret, so it does not
land on any disk; only the workstation and admin keys can open it, ursalia
cannot. Restore:
`sops decrypt --extract '["shelly_cert_push_account_json"]' <file>` into
/var/lib/private/shelly-cert-push/account.json, mode 0600. The key goes
through a pipe, never into argv or the terminal.

## `just dns01proxy-key-shelly out`

The file: where the consumer reads the password (httpreqPasswordFile). It
is written before the hash, so a failure leaves grammi on the old one.

## `just luci-cert-push-setup`

Everything luci-cert-push on ursalia needs from secrets (nixlab#389), in one
go because the pieces belong together: a fresh password for dns01proxy's
account `luci` (hash: hosts/grammi/dns01proxy-luci.yaml), and a fresh SSH
key for the OpenWrt devices (private key and the password into
hosts/ursalia/luci-cert-push.yaml, public key into
hosts/ursalia/luci-cert-push.pub, which the device images read: their
authorized_keys line is restricted to the certificate installer). Running it
again rotates both; the devices take the new public key with their next
image or by hand. Writing needs no 1Password - encrypting only takes the
public keys. The values go through files in a private temporary directory
and pipes, never into argv.

## `just alerting-webhook-key`

Webhook for Alertmanager on grammi (hosts/grammi/alerting.nix): a random
webhook ID onto the Mac's clipboard, for the trigger of HA's automation
"nixlab Alertmanager", and the full URL into hosts/grammi/alerting.yaml.
The ID is the only thing that keeps others from posting fake alerts, so
it never goes through a terminal. The old ID stops working once HA has
the new one; deploy grammi right after.

## `just alert-issues-token`

GitHub token for the alert issues (hosts/grammi/alerting.nix,
modules/alertmanager-github-issues.nix, nixlab#920) into
hosts/grammi/alert-issues.yaml. Create it on github.com: Settings ->
Developer settings -> Fine-grained tokens, resource owner admin, only
repository admin/nixlab, permission "Issues: Read and write" (Metadata
read-only comes with it), nothing else. Copy it, run this, commit the
file, deploy grammi. Renew it the same way before it expires
(AlertIssuesFailing goes to HA once GitHub refuses it).

## `just bump-prs-token`

GitHub token for the weekly bump pull requests (modules/bump-prs.nix,
nixlab#837) into hosts/ursalia/bump-prs.yaml. Create it with this
pre-filled form, choose "Only select repositories" -> admin/nixlab, then
Generate and copy:
https://github.com/settings/personal-access-tokens/new?name=nixlab+bump-prs&description=ursalia+bump-prs+(nixlab%23837)&target_name=admin&expires_in=366&contents=write&pull_requests=write
Permissions: "Contents" and "Pull requests", read and write (Metadata
read-only comes with it), nothing else. Run this, commit the file, deploy
ursalia. Renew it the same way before it expires (BumpPrsStale fires
once runs fail).

## `just ntfy-alerting host`

ntfy.sh topic and access token for a host's Alertmanager (remote-collector,
hosts/remote-collector/alerting.nix, #804) from the Mac's clipboard into
hosts/<host>/ntfy.yaml, one after the other; neither shows in a terminal,
and the clipboard is cleared after each. First copy the topic URL
(https://ntfy.sh/<topic>, a long random topic name: on an unreserved
topic whoever knows it can read and post), then the access token of the
ntfy.sh account (Account -> Access tokens, tk_...). The recipe adds
?template=alertmanager, ntfy's built-in template for Alertmanager's
webhook. Subscribe to the topic in the ntfy app. Commit the file, then
`just deploy-push <host>`.

## `just bark-device-key`

Device key of the Bark app (hosts/grammi/alerting.nix,
modules/alertmanager-bark.nix) from the Mac's clipboard into
hosts/grammi/bark.yaml, then clears the clipboard; the key never shows in a
terminal - whoever has it can push to the phone. In the app, add the server
https://bark.homelab.example (phone on NetBird), copy the test URL it shows (the
bare key works too), then run this. Commit the file, run `just topology`
(the receiver's scrape job), deploy grammi.

## `just bark-encryption-key`

End-to-end encryption key of the Bark pushes (modules/alertmanager-bark.py,
#1806): 32 random printable ASCII characters (the app takes the text, not
bytes), encrypted into hosts/grammi/bark.yaml next to the device key and put
on the Mac's clipboard once, to paste into the server's settings in the app
(Encryption: AES256, mode CBC, padding pkcs7, the key; IV is sent per push).
Needs the device key to exist already and decrypts the file (YubiKey or
1Password). Run it again to rotate: paste the new key into the app too.

## `just bambuddy-metrics-token`

Token for ursalia's scrape of Bambuddy's Prometheus endpoint
(hosts/ursalia/bambuddy-metrics.nix, #266): a random token onto the Mac's
clipboard - paste it into Bambuddy's settings (Prometheus: switch it on,
set the token) - and, encrypted, into hosts/ursalia/bambuddy-metrics.yaml
for vmagent. Switch the endpoint on with this token BEFORE ursalia is
deployed with the file, or the scrape gets a 404 (TargetDown). With the
endpoint on and no token it is open: never leave the token empty. The
token never shows in a terminal. Needs no 1Password - encrypting only takes
the public keys. Run it again to rotate: the same two steps.

## `just ha-metrics-token`

Token for grammi's scrape of Home Assistant's metrics (hosts/grammi/
ha-metrics.nix): create a long-lived access token in HA (user profile ->
Security, name "grammi metrics"), copy it, then run this. It takes the
token from the clipboard into hosts/grammi/ha-metrics.yaml and clears the
clipboard; the token never shows in a terminal.

## `just agent-work-token`

Read-only GitHub token of grammi's agent work exporter
(hosts/grammi/agent-work.nix, #1566): a fine-grained token of admin,
repository access to the board repos of agents/repos.json, permissions
Metadata, Contents and Pull requests read-only, nothing else. Saved in
1Password as an API Credential named "agent-work GitHub token" in the
vault Private (field credential). Read from there into
hosts/grammi/agent-work.yaml; nothing is printed. Commit, then deploy grammi.

## `just iot-sim-credentials`

Login of the IoT SIM collector (hosts/grammi/iot-sim.nix, #1763): a portal
user of its own at https://portal.iot-sim.tech (Users -> Add new User,
role Company User, password set through the invitation), saved in 1Password
as a Login named "iot-sim collector" in the vault Private. Reads it from
there into hosts/grammi/iot-sim.yaml; nothing is printed. Commit, then
deploy grammi.

## `just grafana-shares-token`

Token for the list of public dashboards (hosts/grammi/grafana-shares.nix,
#320, #407): on grammi, through Grafana's API on loopback with the local
admin, it adds the service account "public-shares" (role Viewer) unless it
exists, creates a token without expiry and pipes it straight into
hosts/grammi/grafana-shares.yaml - the token is never printed and never
sits in a variable on either side. Running it again rotates: a new token,
the older ones stay valid until deleted in Grafana (Administration ->
Users and access -> Service accounts -> public-shares) after the deploy.
Commit, then deploy grammi.

## `just healthlog-secrets`

HealthLog's own secrets on ursalia (hosts/ursalia/healthlog.nix): random
ENCRYPTION_KEY, API_TOKEN_HMAC_KEY and database password into
hosts/ursalia/healthlog.yaml. Once only - a new ENCRYPTION_KEY makes every
encrypted field in the database unreadable (rotation is HealthLog's
ENCRYPTION_KEYS keyring, not this). The encryption key goes onto the
clipboard for 1Password; it is the one value a database backup cannot
replace.

## `just healthlog-oidc-secret`

HealthLog's OIDC client secret (terraform/pocket-id/healthlog.tf) from Tofu
state into hosts/ursalia/healthlog-oidc.yaml. Run after pocketid-apply has
created (or replaced) the client.

## `just vaultwarden-oidc-secret`

Vaultwarden's OIDC client secret (terraform/pocket-id/vaultwarden.tf) from
Tofu state into hosts/ursalia/vaultwarden-oidc.yaml. Run after pocketid-apply
has created (or replaced) the client.

## `just adguard-api-password user`

Password of one of AdGuard Home's API users on ursalia (apiUsers in
hosts/ursalia/adguardhome.nix: metrics for the exporter, intercept for
ph-intercept): random, known to the host only, so nothing goes to
1Password. Writes the password and its bcrypt hash to
hosts/ursalia/adguard-<user>.yaml. Also the rotation: run again, commit,
deploy ursalia.

## `just adguardhome-password`

AdGuard Home's admin password on ursalia (hosts/ursalia/adguardhome.nix):
random, onto the clipboard for 1Password - the only place the plaintext is
kept - and only its bcrypt hash into hosts/ursalia/adguardhome.yaml. Also
the rotation: run again, store the new one, commit, deploy ursalia.

## `just bambuddy-secrets`

Bambuddy's database password on ursalia (hosts/ursalia/bambuddy.nix):
random, into hosts/ursalia/bambuddy.yaml. Once only: the role would get a
new password on deploy, the running container would keep the old one.

## `just bambuddy-oidc-secret`

Bambuddy's OIDC client secret (terraform/pocket-id/bambuddy.tf) from Tofu
state into hosts/ursalia/bambuddy-oidc.yaml. Run after pocketid-apply has
created (or replaced) the client.

## `just openinvento-secrets instance`

OpenInvento's secrets on ursalia (hosts/ursalia/openinvento.nix): Django's
SECRET_KEY and the metrics API key, format <8 chars>.<32 chars> like the keys
OpenInvento generates itself. Once per instance (openinvento or the test
system openinvento-dev); rotating a value: `sops set`, deploy.

## `just openinvento-oidc-secret instance`

OpenInvento's OIDC client secret (terraform/pocket-id/openinvento.tf) from
Tofu state into hosts/ursalia/<instance>-oidc.yaml. Run after pocketid-apply
has created (or replaced) the client.

## `just immich-oidc-secret`

Immich's OIDC client secret (terraform/pocket-id/immich.tf) from Tofu state
into hosts/ursalia/immich-oidc.yaml. Until that file exists, Immich runs
with OAuth off (hosts/ursalia/immich.nix).

## `just karakeep-secrets`

Karakeep's secrets on ursalia (hosts/ursalia/karakeep.nix): better-auth's
NEXTAUTH_SECRET, Meilisearch's master key and the bearer token of both
metrics endpoints. Once; rotating a value: `sops set`, deploy.

## `just karakeep-oidc-secret`

Karakeep's OIDC client secret (terraform/pocket-id/karakeep.tf) from Tofu
state into hosts/ursalia/karakeep-oidc.yaml. Until that file exists,
Karakeep runs with OAuth off (hosts/ursalia/karakeep.nix).

## `just readeck-secrets`

Readeck's secret key on ursalia (hosts/ursalia/readeck.nix): signs
sessions and tokens. Once; rotating it signs everybody out and voids every
API token: `sops set`, deploy.

## `just readeck-oidc-secret`

Readeck's OIDC client secret (terraform/pocket-id/readeck.tf) from Tofu
state into hosts/ursalia/readeck-oidc.yaml. Until that file exists, Readeck
runs with OIDC off (hosts/ursalia/readeck.nix).

## `just miniflux-secrets`

Miniflux's break-glass admin password on ursalia (hosts/ursalia/miniflux.nix).
Once; copy it into 1Password afterwards (`sops decrypt --extract
'["miniflux_admin_password"]' hosts/ursalia/miniflux.yaml`). Miniflux only
creates the admin while it does not exist, so a later change of this value
does not change the password: use the web UI or `miniflux -reset-password`.

## `just miniflux-oidc-secret`

Miniflux's OIDC client secret (terraform/pocket-id/miniflux.tf) from Tofu
state into hosts/ursalia/miniflux-oidc.yaml. Until that file exists,
Miniflux runs with OIDC off (hosts/ursalia/miniflux.nix).

## `just miniflux-ai-key`

API key for miniflux-ai (hosts/ursalia/miniflux-ai.nix): made in Miniflux
under Settings > API Keys, read silently here. Commit, then deploy ursalia.

## `just miniflux-karakeep-key`

Karakeep API key for ReactFlux's "Save to Karakeep" button (hosts/ursalia/
miniflux.nix): made in Karakeep under Settings > API Keys with the scope
bookmarks:readwrite, read silently here. Commit, then deploy ursalia.

## `just opentodo-oidc-secret`

OpenTodo's OIDC client secret (terraform/pocket-id/opentodo.tf) from Tofu
state into hosts/grammi/opentodo-oidc.yaml (hosts/grammi/opentodo.nix).

## `just traccar-oidc-secret`

(ohne Kommentar)

## `just traccar-db-secret`

The password of Traccar's PostgreSQL role (hosts/grammi/traccar.nix): 48
hex characters, which reach jq through a pipe, never its argv (#401).

## `just opentodofamily-key`

OpenTodoFamily's key on grammi (hosts/grammi/opentodofamily.nix,
admin/nixlab#1637): 64 hex characters that seal the people's stored
OpenTodo tokens in family.db. Once, before the first start: a database
made with one key cannot be opened with another, so rotating means
"everyone signs in again" (stop the unit, move family.db away, run this
with the file removed, deploy). The key goes only into the sops file,
never to the backup (upstream docs/server.md).

## `just shortener-secrets`

short.homelab.example's secrets on aldrin (hosts/aldrin/shortener.nix): Chhoto's API key and the
master key that keeps login sessions across restarts. Once; rotating a value:
`sops set`, deploy.

## `just shortener-insert-key header_file`

short.homelab.example's insert-only API key (the `create` entry of CHHOTO_GRANULAR_API_KEYS,
hosts/aldrin/shortener.nix, nixlab#652): a key that may only add links. Makes a new key; aldrin gets only
its SHA512 hash, in hosts/aldrin/shortener-insert.yaml. The plain key goes nowhere
but <header_file>, as a curl header line (`curl -H @<header_file>`), mode 0600,
so it never shows in argv or a log. Running it again rotates the key: commit,
deploy aldrin, and the old key stops working.

## `just shortener-oidc-secret`

short.homelab.example's OIDC client secret (terraform/pocket-id/shortener.tf) from Tofu state into
hosts/aldrin/shortener-oidc.yaml. Run after pocketid-apply has created (or replaced)
the client.

## `just mail-archiver-secrets`

The mail archive's own secrets on ursalia (hosts/ursalia/mail-archiver.nix):
random database password, the password of the local admin (whose login is
off) and the key that encrypts the mailboxes' app passwords in the database,
into hosts/ursalia/mail-archiver.yaml. Once only - with a new key the stored
app passwords are unreadable and every account needs its password again. The
key ends on the clipboard for 1Password.

## `just mail-archiver-oidc-secret`

The mail archive's OIDC client secret (terraform/pocket-id/mail-archiver.tf)
from Tofu state into hosts/ursalia/mail-archiver-oidc.yaml. Run after
pocketid-apply has created the client, and again after a rotation.

## `just healthlog-offhost`

HealthLog's off-host copies (hosts/ursalia/healthlog.nix): bucket
"healthlog-backups" in Garage on aldrin, a key "healthlog-backup" that may
read and write only that bucket, and a lifecycle rule expiring every object
after 30 days (HealthLog never expires anything itself). Through Garage's
admin API v2 on aldrin, with the token from terraform/secrets.yaml like
terraform/garage (terraform/lib.sh, garage_env); setting lifecycle needs
the owner flag, which the key holds only for that one call. Key and secret
go straight into hosts/ursalia/healthlog-offhost.yaml together with a new
random BACKUP_ENCRYPTION_KEY, which also lands on the clipboard for
1Password - without it the objects are unreadable. Once only: it refuses
when the file or the bucket exists. Ran on 2026-10-26; bucket, key and
permission are in terraform/garage since, the lifecycle rule is not (the
provider has none). Should it ever run again, import the new bucket and key
there (terraform/garage/README.md). New buckets go through terraform/garage.

## `just host-backup-secrets host`

The key of bucket <host>-backups from Tofu state (output backup_keys; only
keys created there have their secret in it, an imported one is refused) plus
a new repository password into hosts/<host>/backup.yaml, straight into sops,
never printed. Refuses to overwrite: a new password would
lock out the existing repository. The password also goes onto the Mac's
clipboard, for a copy outside the host (1Password) - like HealthLog's key.

## `just data-backup-secrets host`

The key of bucket <host>-data-backups from Tofu state (output backup_keys,
as above) plus a new repository
password into hosts/<host>/backup-data.yaml (modules/restic-data.nix), straight
into sops, never printed. Refuses to overwrite: a new password would lock out
the existing repository.

## `just nix-cache-secrets`

The nix cache's secrets (modules/nix-cache-lab.nix): both S3 keys from
terraform/garage (nix-cache.tf, output nix_cache_keys) and a new signing key

- from `tofu output` and `nix key generate-secret` straight into sops, never
  on disk in plain text. The read key goes to secrets/nix-cache.yaml (every
  substituting host), push key and signing key to hosts/ursalia/nix-cache.yaml.
  Once only: a new signing key invalidates everything already in the cache,
  so it refuses while either file exists. Prints the public key, which goes
  into modules/nix-cache-lab.nix.

## `just prebuild-signing-key`

Key with which ursalia's git-deploy-prebuild signs its nightly flake.lock
commit (admin/nixlab#304, git-signers.nix: lock-only). Generated in a
temp dir, removed on exit: the private half goes sops-encrypted to
hosts/ursalia/git-signing.yaml, the public half to
hosts/ursalia/git-signing.pub. Rotating = run it again, commit, then
deploy every host before ursalia's next prebuild (02:30) - hosts with the
old list refuse the new signature until then.

## `just darwin-builder-key`

Key with which ursalia's nightly prebuild builds the Darwin configurations
on zorlock (admin/nixlab#837): user nix-builder there, untrusted, the key
limited to `nix-daemon --stdio` from the mesh (modules/darwin/
nix-build-user.nix). Generated in a temp dir, removed on exit: the private
half goes sops-encrypted to hosts/ursalia/darwin-builder.yaml, the public
half to hosts/ursalia/darwin-builder.pub, which zorlock reads. Rotating =
run it again, commit, deploy zorlock first, then ursalia.

## `just mail-api-keys`

A new set of API keys for sunni's own units at Stalwart, into
hosts/sunni/stalwart-keys.yaml (admin/nixlab#1418): the first time that
file turns the fallback admin off, later it rotates the keys
(hosts/sunni/stalwart-api-keys.nix has the steps). Stalwart makes the
keys; they go from the host through pipes into sops only. The old set
keeps working until `just mail-api-keys-prune`.

## `just mail-api-keys-prune`

Only after the deploy with the new set: deletes every key but the
deployed ones.

## `just opentodo-smtp-secret`

(ohne Kommentar)

## `just openinvento-smtp-secret`

(ohne Kommentar)

## `just sops-rotate-all`

Every sops file in the repo to the recipients .sops.yaml names now, with a
new data key (admin/nixlab#950): `sops updatekeys` alone keeps the data
key, and the Git history has it under the old recipients - only `sops
rotate` makes a new one. Values already in the history stay as exposed as
they were (#951). Uses the recovery key admin-pq, a recipient of every
file, from 1Password; it stays in this process's environment and is never
written or printed. Prints file names and counts only; ends with every
file decrypting once more with admin-pq. Commit the result as a commit of
its own: after a rebase, drop it and run this again.

## `just bulwark-flag-sync-passwords`

App passwords for sunni's flag colour sync (hosts/sunni/bulwark-flag-sync.nix,
#1094): one per account with `flagSync = true` in lib/mail.nix. They work
only from sunni itself and only for the sync's JMAP calls (APP_PASSWORD in
bulwark-flag-sync.py). Also the rotation: TextfileWriterStale fires if the
deploy takes longer than three runs of the sync.

## `just mail-resort-passwords`

App passwords for sunni's one-time mail sort (hosts/sunni/mail-resort.nix,
#1132, decision 2a), also used by the archive sort and the snooze job: one
per receiving account in lib/mail.nix. They work only from sunni itself and
only for the sort's JMAP calls (APP_PASSWORD in
pkgs/mail-resort/mail_resort.py).

## `just mail-upstream-passwords`

App passwords for sunni's upstream mail digest (hosts/sunni/mail-upstream.nix,
#1597): one per personal account (receiving, not ops@). They work only from
sunni itself and only for reading (Mailbox/get, Email/query, Email/get:
APP_PASSWORD in scripts/mail-upstream/mail_upstream.py).

## `just mail-resort-revoke`

Removes the sort's app passwords from every receiving account (#1132,
after the run is checked). Then delete hosts/sunni/mail-resort.yaml and
drop mail-resort.nix from hosts/sunni/configuration.nix in one commit.

## `just mail-resort mode`

Runs sunni's one-time mail sort (hosts/sunni/mail-resort.nix, #1132) and
prints its report: folder names and counts only, never message content.

```
just mail-resort dryrun          plan, changes nothing
just mail-resort apply-<n>       moves, if the plan has exactly n moves
just mail-resort revert-<log>    puts the moves of a log back
```

## `just dect-keys`

WireGuard keys for the mobile DECT box and its gateway (hosts/gw-dect/,
openwrt/fritz7412-dect/, issue #1762): one key pair per side and a
pre-shared key, plus a root password for the box (LuCI). The gateway's
private and pre-shared key go into hosts/gw-dect/secrets.yaml (aldrin
mounts them into the container), the box's into
openwrt/fritz7412-dect/secrets.yaml (workstation only, apply.sh fills them
into the script); the public keys go into hosts/gw-dect/box.json. Nothing
is on disk in plaintext outside a 0700 temporary directory. Refuses to
overwrite; delete both files to start over (the box then needs a new run of
apply.sh).

## `just apple-profile device outdir *flags`

Write a configuration profile (.mobileconfig) with the Wi-Fi of an Apple
device from inventory.json into `outdir`, an absolute path outside the repo,
to be installed by hand (admin/nixlab#2267, scripts/apple-profile.py). The
file holds the passphrase: delete it after installing. Needs the workstation
key (YubiKey or 1Password). With --dns: encrypted DNS away from home instead,
no secret and no key.

## `just mdm-ca`

Create the MDM server's CA, its two certificates and its secrets, once
(scripts/mdm-ca.sh). Encrypting only: needs no YubiKey.

## `just dns-gen`

The records the host configurations declare (services.dnscontrol) into
dns/generated.js, which dnsconfig.js loads; the flake check dns-records
fails while it is behind (admin/nixlab#839).

## `just dns-check`

(ohne Kommentar)

## `just dns-preview *args`

(ohne Kommentar)

## `just dns-push *args`

Shows the preview first and asks before anything is written to deSEC.

## `just repos-sync *args`

Bring this Mac's repo checkouts to the layout of agents/repos.json. A dry
run: it prints every planned clone, move and remote change and changes
nothing; add --apply to act. It never deletes a checkout and never touches
one with uncommitted or unpushed work, with worktrees, or that Claude Code
keys its memory by; it reports those. Names on the command line add repos
the area rules do not mirror (path, owner/name or name); --root DIR sets the
directory the repos live under (default ~/Projects); --unlisted shows the
checkouts under the areas that the list lacks.

## `just agents-public *args`

The neutral AGENTS.md of the public repos (agents/AGENTS.public.md, one source
for every repo with `public: true`; admin/nixlab#1384). `check` compares each
repo's default branch with it; `open` shows the PRs it would open, with
--apply it opens them; `text` prints the source.

## `just security-alerts *args`

Open Dependabot and code-scanning alerts and advisories of the admin/* repos
in agents/repos.json -> one issue per repo in admin/nixlab, on the board
(admin/nixlab#1512). A dry run unless --apply.

## `just board-add-missing *args`

Open issues of the board repos (board: true in agents/repos.json) that are not
on the project "nixlab backlog" (admin/nixlab#1391). A dry run: it lists them;
add --apply to add them, with no Agent, Step or Priority. kiro-dispatch does
the same at the start of every run.

## `just agents-test`

Check agents/repos.json (keys, areas, rules) and run the tests of the
project board scripts, the dispatcher, repos-sync, agents-public, upstream-scan,
due-followups, central-start and the session skills (scripts/agent-skills,
admin/nixlab#1361).

## `just default`

List available recipes
