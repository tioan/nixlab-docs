# Module (generiert)

Automatisch erzeugt aus dem Kopfkommentar und den Optionen jedes Moduls unter `modules/` – Gegenstück zur [handgeschriebenen Übersicht](modules.md). Die Kommentare sind englisch, wie aller Code-Kommentar im Repo.

## acme-caa-options.nix

Options of the CAA check (admin/nixlab#411): a host's ACME clients, where
each keeps its account and which names it gets. Shared by the NixOS side
(modules/acme-caa.nix, a sandboxed systemd writer) and the Mac side
(modules/darwin/acme-caa.nix, a launchd job); see modules/acme-caa.nix for
what the check does.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/acme-caa-options.nix)

## acme-caa.nix

Reusable module: the ACME clients of a host, their accounts, and a check
that the CAA records still let each account renew (admin/nixlab#411).

Every public name is pinned by CAA (RFC 8657 accounturi +
validationmethods, generated from these clients' pinnedAccount by
modules/dns-caa.nix into dns/generated.js) to the Let's Encrypt
account and method of the client that gets its certificate. The price:
a new account - a lost state directory, a changed email in lego's account
path - can no longer renew until the record is changed. Two things here
keep that from happening quietly:


```
backupPaths  where each client keeps its account. Hosts add the list to
their restic paths, so a restored host comes back with the
same account instead of registering a new one.
the check    a textfile writer (modules/textfile-metrics-lab.nix) that
resolves the CAA records applying to each name the way
Let's Encrypt does (follow the CNAME, climb towards the
apex) and compares them with the account in use. Alerts:
hosts/grammi/alerting/security.nix (AcmeCaa*).
```


A client says where its account is in one of three ways:

```
accountJson  a JSON file holding the URI (lego, Caddy), by glob - the
lego directory name contains a hash of email, key type and
server that the NixOS module does not expose
accountKey   the account key itself (NetBird proxy's autocert stores no
URI); the check derives the URI from Let's Encrypt with a
`newAccount` + `onlyReturnExisting` request signed with it
accountUri   the URI as a string, for an account on a device the lab
does not manage (Home Assistant's add-on)
```


Root-only sources (account JSON, a 0700 state directory) are read by a
root ExecStartPre step that writes only the URI and the names into the
unit's runtime directory; a key reaches the sandboxed check as a
credential, never through the filesystem.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/acme-caa.nix)

## acme.nix

ACME defaults for every host that serves TLS.

DNS-01 against deSEC rather than HTTP-01: it needs no inbound port 80 for the
challenge and can issue for names that never resolve publicly.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/acme.nix)

## adguardhome-notify.nix

AdGuard Home as a Type=notify unit: systemd reports the service started
only once AdGuard Home has bound its DNS and plain HTTP listeners, and a
start fails when one of them cannot be bound - instead of "started" right
after exec and a crash later. Units ordered after it (the exporter, the
NetBird proxy's listener) then start against a server that answers.

Needs a package that sends READY=1 itself (passthru.sdNotify): stock AdGuard
Home does not, and the start would time out. pkgs.nixlab.adguardhome-ecs
carries the patch (0007 in pkgs/adguardhome-ecs, upstream request
AdguardTeam/AdGuardHome#8759). Tested by tests/adguardhome-notify.nix.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/adguardhome-notify.nix)

## advisory-watch.nix

Security advisories for services that are not pinned (admin/nixlab#649,
"advisory-only list"). Each service of the table below that is enabled on
the host is compared, by its running package version, with the published
GitHub security advisories of its project (services.pinnedReleases.advisories,
modules/pinned-releases.nix). No release-age metric: these services move
with the nightly update, so the question is only whether the version that
runs lies in an advisory's range - nixpkgs can be behind a fix.

Import it on every host that already runs the pinned-releases writers; the
table only picks up what the host has enabled.

Not here, on purpose:

- garage: lives on git.deuxfleurs.fr, no GitHub advisories.
- services with a pin of their own (immich, karakeep, mealie, netbird,
  opencloud, Pocket ID, stalwart, container pins): already covered there.
- logchef: own package and unit, no NixOS module to read `enable` from;
  hosts/grammi/logchef.nix adds itself to services.pinnedReleases.advisories.
- openinvento: a local image built from upstream main and branches
  (hosts/ursalia/openinvento.nix), no version number to compare.
- mosquitto: runs as a Home Assistant add-on, not on a NixOS host.
- nginx/OpenResty, Home Assistant add-ons and other projects without
  published GitHub advisories; CVEs without a GHSA id.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/advisory-watch.nix)

## agent-vm-lab.nix

The lab's part of the agent's throwaway VMs (flake output lib.agentVms.<host>,
booted on tummi by `vm-start` of the agent-test module, from the gate on
gusto: `vm start <name> <id> <host>`).

The generic part - the qemu-vm.nix import, sizes, QEMU's user network, SSH
for root on 10.0.2.15, the runner's throwaway key, curl - is the input
nixos-agent-gate's agent-vm module. This module is what only the lab's
hosts need to boot in QEMU, as for the restore test (tests/restore/vm.nix):
an empty disk and no secrets. The VM gets a fresh SSH host key, which
nothing in .sops.yaml is encrypted to, so sops-nix decrypts nothing and
units that need a secret fail. That is expected; `vm <id> failed` lists
them.

Hardware the VM does not have is switched off below: Secure Boot, the
LUKS volumes, the hardware watchdog, NetBird.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/agent-vm-lab.nix)

## alertmanager-bark.nix

Alertmanager -> Bark: a webhook receiver that pushes one notification per
alert group to the Bark iOS app through a bark-server, and replaces it when
the group resolves (alertmanager-bark.py). Point a webhook_config at
`services.alertmanagerBark.webhookUrl`.

The device key of the phone reaches the service as a credential
(LoadCredential), never its command line or environment. The receiver
listens on loopback only and serves its counters on /metrics at the same
address.

Tested by tests/alertmanager-bark.nix against a stand-in for bark-server.

**Optionen** (`services.alertmanagerBark`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: the Alertmanager webhook receiver that pushes to the Bark app |
| `serverUrl` | bark-server base URL. |
| `deviceKeyFile` | File with the device key the Bark app got when it registered with the server, read with LoadCredential. |
| `encryptionKeyFile` | File with the 32 ASCII characters that end-to-end encrypt title and body (AES-256-CBC), the same text as in the app's server settings. Read with LoadCredential. Null: pushes go out in plain text. |
| `titlePrefix` | First word of a firing notification's title, also the group the app files the notifications under and the start of their ids. |
| `metricPrefix` | Prefix of the metric names on /metrics (before `alert_bark_`). |
| `listenAddress` | Address the receiver listens on. |
| `port` | Port of the webhook (/alerts) and /metrics. |
| `webhookUrl` | URL for Alertmanager's webhook_config. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/alertmanager-bark.nix)

## alertmanager-github-issues.nix

Alertmanager -> GitHub issues: a webhook receiver that keeps one issue per
alert group, opened when the group fires, commented when its alerts change,
closed when it resolves and reopened when it fires again
(alertmanager-github-issues.py; admin/nixlab#920). Point a webhook_config
at `services.alertmanagerGithubIssues.webhookUrl`.

The token needs "Issues: read and write" on the one repository and nothing
else; it reaches the service as a credential (LoadCredential), never its
command line or environment. The receiver listens on loopback only and
serves its counters on /metrics at the same address.

With `alertmanagerUrl` set it also reconciles: a resolved notification
Alertmanager drops (one that falls into a mute time interval is never sent
afterwards) would leave its issue open, so every `reconcileInterval` the
receiver reads Alertmanager's active alerts and closes the issue of a group
missing from them twice in a row.

Tested by tests/alertmanager-github-issues.nix against a stand-in for the
GitHub API and Alertmanager.

**Optionen** (`services.alertmanagerGithubIssues`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: the Alertmanager webhook receiver that opens and closes GitHub issues |
| `repository` | Repository the issues are opened in. |
| `tokenFile` | File with a GitHub token allowed to read and write issues of `repository`, read with LoadCredential. |
| `apiUrl` | GitHub REST API base URL. |
| `labels` | Labels every issue gets. The first one is also how an open issue is found again when the state file has no entry for its group. |
| `hostLabelPrefix` | If set, an issue whose group has a `host` label also gets the label `<prefix><host>` - only if that label exists in the repository. |
| `titlePrefix` | Prefix of every issue title. |
| `metricPrefix` | Prefix of the metric names on /metrics (before `alert_issues_`). |
| `listenAddress` | Address the receiver listens on. |
| `port` | Port of the webhook (/alerts) and /metrics. |
| `alertmanagerUrl` | Alertmanager's base URL, read for the reconciliation (its /api/v2/alerts). null: no reconciliation, an issue whose resolved notification is lost stays open. |
| `reconcileInterval` | Seconds between two reconciliation passes. An issue is closed after two passes without its group, i.e. between one and two intervals after it resolved. |
| `groupBy` | The group_by labels of the route that leads here: the reconciliation derives a group's issue title from them, as Alertmanager's notifications carry them in groupLabels. |
| `runbookUrl` | The docs page that has an entry per alert (generated by docs/gen-alerts.py, anchor = the alert name in lower case). When set, every issue body ends with a link to its alert's anchor. Empty: no link. |
| `webhookUrl` | URL for Alertmanager's webhook_config. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/alertmanager-github-issues.nix)

## alertmanager-webhook-source.nix

The path of a webhook receiver script in a store directory that also holds
alertmanager_webhook.py, which it imports.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/alertmanager-webhook-source.nix)

## backup-mx.nix

Reusable module: a relay-only secondary MX with Postfix.

It accepts mail for a fixed set of domains while the primary MX is
unreachable, keeps it queued for days and hands it to the primary - and
only to the primary - once it is back. Nothing else leaves this host:
no local delivery, no outbound mail to the internet, no open relay.

What keeps it from becoming a spam and backscatter source:

- relay_recipient_maps: only the declared recipients are accepted;
  everything else is refused during the SMTP dialogue (550), so no
  bounce is ever sent to a forged sender for an unknown address.
- postscreen in front of smtpd: pregreet test and optional DNSBLs
  (dnsbl.*), before a single smtpd process starts.
- anvil rate limits per client, strict HELO and sender checks.
- SPF (spf.enable): a sender whose SPF says "fail" for the client's
  address is deferred (450), not refused. A real sender - a forwarder
  without SRS, a mailing list - retries, and every retry tries the
  primary first, which judges it as usual once it is back. Spam bots
  rarely retry. The primary cannot check SPF itself for mail relayed
  from here: it would check this host's address.
- default_transport and local_transport are error: transports. A
  message that expires in the queue (queueLifetime) cannot bounce
  anywhere either - its bounce fails at once and is dropped. The
  expiry is in the journal and in the exporter's
  postfix_qmgr_messages_expired_total.

The relay to the primary verifies its certificate (TLS level "verify",
the system CA bundle unless smtp_tls_CAfile is set elsewhere).

No lab values here: domains, recipients, names and certificate paths
come from the host (hosts/aldrin/backup-mx.nix). Test:
tests/backup-mx.nix (`just test-vm backup-mx`).

**Optionen** (`services.backupMx`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: a relay-only secondary MX (Postfix) |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/backup-mx.nix)

## bark-server.nix

bark-server (https://github.com/Finb/bark-server): takes pushes over HTTP
and hands them to Apple's push service for the Bark iOS app. nixpkgs has
the package but no module (checked 2026-12-17, 2.4.0).

A device key is all it takes to push to a phone, and all that is in the
data directory are the registrations (device key -> APNs token): lost, the
app registers again and gets a new key. The listener defaults to loopback,
so that a proxy in front decides who reaches /register.

**Optionen** (`services.barkServer`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: bark-server, the push server of the Bark iOS app |
| `package` | The bark-server package. |
| `listenAddress` | Address the server listens on. |
| `port` | Port the server listens on. |
| `url` | Base URL of the listener, for senders on this host. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/bark-server.nix)

## base.nix

Baseline every host in this lab shares: accounts, kernel hardening,
locale, console, time, and the handful of tools that should exist on any machine you might have to debug
from a VNC console at two in the morning.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/base.nix)

## blocklist-measure.nix

Measures what IP blocklists would add on top of CrowdSec, inbound, without
blocking anything (admin/nixlab#1456; it replaces v64-measure.nix of
#171, whose v64 list was dropped). Run for about 30 days per list, then
decide per list: block with guardrails, or drop it.

Each source is one list, one address or CIDR per line, fetched over HTTP(S)
from `url` (conditional: Last-Modified and ETag). Today the only source is
Q-Feeds' malware_ip, served by ursalia inside the lab (modules/qfeeds.nix,
#1455): no Q-Feeds key on this host. A source with `url = null` fetches
nothing and counts nothing until it is set.

Two counting points in the input hook, rules with `counter` and no verdict,
one counter per source, point and family:

```
pre   priority filter - 10, before CrowdSec's bouncer and the firewall:
every packet from a listed source.
post  priority filter + 10, after both: what CrowdSec and nixos-fw let
through - the traffic the list would actually have stopped in
addition.
```

Next to the counters: how many entries of each list CrowdSec's bouncer
sets hold as well, and, with more than one source, how many entries two
lists share.

NetBird's client watches for foreign input chains and puts an
`iifname "nb-mesh" accept` at the top of each, these two included (seen on
zummi 2026-11-15). Harmless here: accept only ends that base chain, CrowdSec
and nixos-fw still see the packet, and mesh sources are never on a list.

The table is this module's own, not in networking.nftables.tables: the
nftables service deletes and re-creates its declared tables on every
reload, which would empty the sets and reset the counters on each switch.
blocklist-table adds what is missing (`add` keeps existing sets and
counters) and rewrites the two chains, so a new source takes effect on the
next switch; loading a list only replaces its set contents, in one nft
transaction. Stopping blocklist-table (or removing this module) deletes the
table.

Never an empty set, and the last good list stays: a failed download, a
list with an unparsable line or fewer than minEntries entries is refused.
Nothing of a list's content goes to the log or the metrics (Q-Feeds EULA:
internal use only); the state directory is 0750.

**Optionen** (`services.blocklistMeasure`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: counting inbound traffic from sources on IP blocklists, never blocking |
| `sources` | The lists, by name. The name is part of nft identifiers and of the metric label `source`: a lowercase letter first (nft reads a leading digit as a number), then lowercase letters, digits and `_`, 32 characters at most. |
| `crowdsec` | CrowdSec bouncer's nft sets, for the overlap. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/blocklist-measure.nix)

## bulwark-plugins-module.nix

services.bulwark of NixOS/nixpkgs#574920 (plugins with a signing key,
plugin secrets dir, admin config dir; open on 2026-12-11), copied from
Cameo007's head commit
https://github.com/Cameo007/nixpkgs/blob/4219f3c4286db3f9dfbb686cc4ae30275336e8f2/nixos/modules/services/web-apps/bulwark.nix
until nixos-26.11 has it (admin/nixlab#1169). Used with
`disabledModules = [ "services/web-apps/bulwark.nix" ]` (hosts/sunni/webmail.nix).

Our changes to the copy (marked "lab:"):

- The plugin signing key is read through the credential the module loads
  for it, not from its own path: the service is a DynamicUser and the
  sops file is root's, so the raw path is unreadable in preStart and in
  the service (PLUGIN_SIGNING_KEY_FILE).
- Unused lambda argument `k` renamed (deadnix).
- The plugin registry is built by a derivation (jq over the manifests)
  instead of importJSON (import from derivation, see the place).
- A warning once nixpkgs' bulwark-plugins no longer comes from the
  hotfix (modules/hotfixes/bulwark-plugins.nix): nixpkgs has caught up,
  remove this file and the disabledModules line.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/bulwark-plugins-module.nix)

## bump-prs.nix

Reusable module: weekly pull requests that move flake inputs pinned by a
version tag (github:<owner>/<repo>/v1.2.3) to their newest tag
(admin/nixlab#837), and the same for container image pins
(modules/container-pins.nix, with `containerPinsDir`). For each such input of
`owners` with a newer tag, in a
clone of its own: a branch `<branchPrefix><input>-<tag>`, the tag edited in
flake.nix, `nix flake update <input>`, every host built, optionally
`nix flake check --no-build`, then push and a pull request. Never merged
here - that stays a person's call.

A pull request whose base has moved on is rebuilt on the current base by
the next run (force-push, only while every commit on the branch is this
job's own); a newer tag closes the older tag's pull request. Start the
unit by hand (`systemctl start bump-prs`) to refresh before a merge.

The tag must be annotated; for `verifiedOwners` also signed by a key
GitHub has verified, as `just bump` does by hand.

Credentials: one fine-grained GitHub token for `repository` only
(Contents and Pull requests: read and write), used for the API and for
git over https. Handed in with LoadCredential.

Container pins: one pull request per container of
<containerPinsDir>/<host>/container-images.json with a newer release tag in
its registry (modules/container-bump.sh, as `just container-bump`), tag and
digest moved, only that host built, the upstream release notes quoted.

The script is modules/bump-prs.sh; the test is tests/bump-prs.nix.

**Optionen** (`services.bumpPrs`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: weekly pull requests that bump tag-pinned flake inputs and container images to their newest tag |
| `repository` | GitHub repository (owner/name) of the flake the pull requests go to. |
| `baseBranch` | Branch the bumps start from and the pull requests target. |
| `owners` | GitHub owners whose tag-pinned inputs are bumped. |
| `verifiedOwners` | Owners whose new tags must carry a signature GitHub verified. Tags of the other owners only need to be annotated; their pull request says that the signature is not verified. |
| `branchPrefix` | Prefix of the bump branches: <prefix><input>-<tag>. |
| `hosts` | nixosConfigurations to build. null: every one the flake has. |
| `extraBuilds` | More builds a bump has to pass, e.g. the configurations of other platforms. |
| `flakeCheck` | Evaluate every output with `nix flake check --no-build` on each bump. |
| `verifyCommand` | Command run in the clone with the base branch's commit appended before anything is built on it; a non-zero exit stops the run. null: the base is not verified. |
| `containerPinsDir` | Directory of the repository holding <host>/container-images.json (modules/container-pins.nix): one pull request per container with a newer release tag. null: flake inputs only. |
| `skopeoPackage` | skopeo the run asks the registries with; another one only for tests. |
| `tokenFile` | GitHub token for `repository` only: Contents and Pull requests, read and write. Read with LoadCredential. |
| `nixPackage` | Nix the run uses; another one only for tests. |
| `githubUrl` | Git host (https) the repository is cloned from and pushed to; another one only for tests. |
| `githubApi` | GitHub API base URL; another one only for tests. |
| `gitAuthorName` | Author and committer name of the bump commits. |
| `gitAuthorEmail` | Author and committer email of the bump commits; how the job recognises its own branches. |
| `dates` | systemd calendar expression for the weekly run. |
| `after` | Units the run waits for when both are queued, e.g. a nightly build of the same flake. |
| `timeout` | TimeoutStartSec of a run: all bumps with their builds. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/bump-prs.nix)

## confirm-guard.nix

The nightly nixos-upgrade skips its run while a try-confirm is unconfirmed
(modules/confirm-guard.sh): there is no hold yet, so it would switch the
branch under test away while the rollback stays armed. A failing
ExecCondition is a skip, not a failure.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/confirm-guard.nix)

## container-pins.nix

Registry images for virtualisation.oci-containers, pinned by digest.

A tag - `latest` as much as `1.3.1` - is whatever the registry says it is
today; a digest is the content itself, the way a fetcher's hash is. Each pin
names the image, the tag its digest was read from (for people and for the
version check), the digest that is pulled, and the upstream repository the
version check looks for releases in. A container uses the pin's `ref`:


```
services.containerPins.images.app = {
image = "ghcr.io/example/app";
tag = "1.2.3";
digest = "sha256:0123...";
source = "https://github.com/example/app";
};
virtualisation.oci-containers.containers.app.image =
config.services.containerPins.images.app.ref;
```


With `enforce` (the default), every oci container on the host has to be
pinned by digest or built locally (pull = "never"), and none may carry
podman's auto-update label: `podman auto-update` would otherwise move the
image behind the configuration's back.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/container-pins.nix)

## crowdsec-dynamic-allow.nix

Reusable module: never let CrowdSec ban a client whose address is dynamic
but tracked by a DNS name (a dyndns name for a home line). admin/nixlab#444.

A postoverflow whitelist, not a parser whitelist and not a LAPI allowlist:

- Static whitelists cannot resolve names. CrowdSec's expr helper
  LookupHost() can, and in the postoverflow stage it only runs when a
  scenario has already overflowed - rarely, so one lookup each time costs
  nothing and is never stale beyond the record's TTL. No timer, no list
  to keep in sync, no token on the host.
- A failed lookup returns an empty list (LookupHost logs and swallows the
  error), so the exemption fails closed: the ban happens as before.
- The lookup runs inline in CrowdSec's output loop. With DNS down, an
  overflow of a listed scenario waits for the resolver's timeout (a few
  seconds through resolved), and overflows behind it - an attack
  included - wait with it. The scenario filter comes first, so only the
  listed scenarios ever look up, and only while DNS is down. Accepted:
  a ban seconds late, not a ban lost.
- LAPI allowlists (`cscli allowlists`) are also checked by the AppSec
  runner, which then skips the in-band block for that address entirely
  (pkg/acquisition/modules/appsec/appsec_runner.go in 1.7.8). Here the
  WAF still answers 403; only the ban that would follow is dropped.
- What this does not cover: the community blocklist and decisions added
  by hand, which only a LAPI allowlist filters.

IPv6: the name's AAAA is one address of the line; every device behind it
has its own from the delegated prefix, so the AAAA is widened to
ipv6PrefixLength. Likewise ipv4PrefixLength (32: just the address).

A whitelisted overflow is counted by CrowdSec itself, as
cs_node_wl_hits_ok_total{name="<whitelistName>"}. Whether the name
resolves at all is exported by a textfile writer, so a name that stopped
resolving - and with it the exemption - shows up before the next ban does.

**Optionen** (`services.crowdsecDynamicAllow`):

| Option | Beschreibung |
| --- | --- |
| `name` | DNS name whose A/AAAA records are never banned. null: no exemption. Resolved through the host's resolver whenever a scenario overflows. |
| `whitelistName` | Name of the postoverflow whitelist, also the `name` label of cs_node_wl_hits_ok_total. |
| `scenarios` | Scenarios whose overflows are dropped for the name's addresses. Empty: all of them. A list keeps the attack scenarios (brute force, CVEs, AppSec) banning, so a compromised device behind the line is still caught. |
| `ipv4PrefixLength` | Prefix length the A record is widened to. |
| `ipv6PrefixLength` | Prefix length the AAAA record is widened to: the delegated prefix of the line. |
| `expression` | The whitelist expression, for tests and documentation; null without a name. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/crowdsec-dynamic-allow.nix)

## crowdsec-intruvia.nix

CrowdSec reports its bans to Intruvia (hosts/grammi/intruvia.nix,
admin/nixlab#1322, phase 3): the HTTP notification plugin posts every alert
of the IP ban profile to https://intruvia.homelab.example/api/v1/crowdsec/events.
Read-only on Intruvia's side: it shows the events, it never bans.

Per host: a machine in Intruvia (Administration -> Machines, producer
CrowdSec, token scope event:ingest only), its token in
hosts/<host>/crowdsec-intruvia.yaml (`just intruvia-crowdsec-token <host>`).
Active only while that file exists AND Intruvia itself is on ("enabled" in
hosts/grammi/intruvia.json, the switch hosts/grammi/intruvia.nix uses):
turning Intruvia off also stops the reports, so no host keeps posting into
a missing service (#1400). This can be merged before any token exists.

The token never enters the Nix store: the plugin config (which the nixpkgs
module writes into the store) carries ${INTRUVIA_TOKEN}, and CrowdSec
expands environment variables in a notification config before it hands it
to the plugin (pkg/csplugin/broker.go, csstring.StrictExpand). The variable
comes from a sops template as crowdsec.service's EnvironmentFile.

Checking it: the next real ban shows up in Intruvia; delivery errors are in
crowdsec.service's journal. Not with `cscli notifications test intruvia`:
in CrowdSec 1.8.2 it pushes no alert to the plugin at all, and from a shell
without the variable it would send the placeholder (401). Not with
`cscli notifications reinject` either: Intruvia stores the same alert again
as a second event (tested 2026-12-13, Intruvia 0.3.0).

Only the default IP ban profile notifies: Intruvia accepts IP-scoped alerts
only and refuses a whole batch if one alert has another scope (Range, ...).
The profiles are the module's default list (checked 2026-12-13 on every
CrowdSec host: nothing else sets profiles), taken from the option's default
with one change, because a definition replaces the default list. Should
another module ever set profiles, both lists would be concatenated: then
this has to move there.

Delivery is best effort (the plugin's own retries, no queue on disk); a down
Intruvia costs events in the viewer, never a ban.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/crowdsec-intruvia.nix)

## crowdsec.nix

Things to know about the nixpkgs module (nixos-26.11), found the hard way:

- Its data_dir defaults to /var/lib/crowdsec/data; nixos-26.05 kept
  everything in /var/lib/crowdsec/state: the database (with the machine,
  the decisions and the hand-registered bouncers' keys), both credential
  files, console.yaml and the hub. This module keeps `state` for every
  host that came from 26.05; with the new default a switch would start
  with an empty database, every bouncer would be refused (nginx and
  Traefik fail open) and the host would register as a new machine. sunni
  started on 26.11 and keeps its own `data` (hosts/sunni).
- services.crowdsec-firewall-bouncer with registerBouncer.enable destroyed
  the engine's state directory on 26.05 (see the disabled block below);
  26.11's register unit looks fixed, but the bouncers' keys are in the
  database and in sops, so the hand-registered ones stay.
- The enrolment key is loaded as a credential into crowdsec-setup,
  crowdsec and crowdsec-update-hub alike: a missing or unreadable key
  stops all three (243/CREDENTIALS) - no CrowdSec, no AppSec, the
  bouncers pass everything.
- The generated config sets api.server.listen_uri to 127.0.0.1:8080 by
  default, which collides with anything else on that port - garage-ui here.
- Changing listen_uri does not update an already written
  local_api_credentials.yaml; delete it (and the machine) to have the setup
  script regenerate it, or the agent keeps dialling the old port.
- The module creates its directories via systemd.tmpfiles, not
  StateDirectory=. Removing /var/lib/crowdsec by hand breaks the unit's
  mount namespace until `systemd-tmpfiles --create` re-creates them.

---------------------------------------------------------------------------
CrowdSec, one self-contained Security Engine per host.

Each host runs all three parts locally: the agent (parses logs, applies
scenarios), the Local API on 127.0.0.1:8080 (holds decisions, pulls the
community blocklist), and the firewall bouncer (enforces them as nftables
rules). No host depends on the other - a deliberate choice for a two-host
setup, where a central LAPI would buy little beyond what the shared
community blocklist already covers, at the price of coupling both hosts to
one machine and to the mesh being up.

What this is actually for: SSH here is key-only with root confined to the
mesh (modules/ssh.nix), so the constant bot noise on port 22 cannot
succeed and CrowdSec mostly quiets the logs. The real target is port 443 -
pocket-id on zummi is an OIDC provider and the one place where credentials
can be guessed, and aldrin exposes Garage's S3 API.

**Optionen** (`services.crowdsecBuckets`):

| Option | Beschreibung |
| --- | --- |
| `vhost` | nginx virtualHost (attribute name) that serves the S3 API. It gets its own access log, and only lines from that log can be exempted. null: no bucket whitelist on this host. |
| `buckets` | Bucket names (path-style) whose ordinary traffic is not counted. |
| `logFile` | The vhost's access log, in nginx's combined format, for anything else that reads nginx's access logs. Matches /var/log/nginx/*.log, so CrowdSec and logrotate pick it up without further configuration. |
| `udpPorts` | UDP ports a banned address still reaches, if the host's firewall opens them. Only for protocols that authenticate every packet or give nothing away; the port of services.netbird.clients.mesh is added where that client exists. |
| `tcpRedirect` | A TCP port that leads a banned address to another listener, which offers only what it may keep. null: every TCP port is closed to it. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/crowdsec.nix)

## deploy.nix

How this lab ships and updates itself: every host keeps /etc/nixos as a
checkout of the private GitHub repo admin/nixlab, pulls from it on deploy,
and upgrades itself nightly - committing the refreshed flake.lock back.

Kept separate from git-deploy's modules/auto-upgrade.nix on purpose: that
module is the public mechanism (#327 item 6), this file is the lab's
policy - forge, deploy key, signers, reboot window.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/deploy.nix)

## dns-caa.nix

CAA pins from the ACME clients (admin/nixlab#839, #411): every client in
services.acmeCaa.clients (modules/acme-caa-options.nix) - names and
validation method, already there for the CAA check - with the account
it is pinned to becomes a client of services.dnscontrol.caa. The
dnscontrol input places the pins where Let's Encrypt reads CAA for each
name (the end of its CNAME chain, through wildcards) and merges the
clients of every name that ends there; dns/generated.js carries them.

A client of a new host with pendingFirstOrder gets no pin yet: its
account exists only after its first order. Pin it then (pinnedAccount,
`just dns-gen`, `just dns-push`) and drop the flag.

Platform-neutral: NixOS (profiles/common.nix) and nix-darwin (zorlock).

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/dns-caa.nix)

## dns-lab.nix

The lab's DNS declarations for the dnscontrol input (services.dnscontrol,
admin/nixlab#839):

- a host with public addresses (lab.publicAddress) gets A/AAAA records
  under its name in networking.domain;
- lab.dnsAliases: further names of the host's services in that zone,
  as CNAMEs to the host's name.
  lib.dnsRecords (lib/outputs/dns-records.nix) renders every host's
  declarations into dns/generated.js. Anything else (another zone, an
  apex) goes straight into services.dnscontrol.records.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/dns-lab.nix)

## dns01-names.nix

Names a host answers ACME DNS-01 challenges for outside of
security.acme.certs: a Caddy of its own (nix-darwin has no security.acme),
or a DNS-01 proxy that writes challenges for other clients with this
host's DNS provider token.

Only a declaration - nothing here acts on it. Whatever scopes the host's
token reads it together with security.acme.certs; in this lab that is
lib.dns01Names (lib/outputs/dns01-names.nix), which feeds
terraform/desec-tokens.
Plain option module, so it works on NixOS and nix-darwin alike.

Delegation (admin/nixlab#623): a name in a zone the host's token cannot
write (another DNS account) gets its challenge delegated by CNAME into the
host's own zone - `_acme-challenge.<name>` CNAME
`_acme-challenge.<name>.<suffix>` - and the token is scoped to the target
instead. lego follows the CNAME by itself. `dns01.resolve` maps a name to
the one whose challenge the token writes; publishing the CNAMEs is up to
the module that knows the certificates (modules/acme.nix in this lab).

**Optionen** (`dns01`):

| Option | Beschreibung |
| --- | --- |
| `extraNames` | Fully qualified names whose `_acme-challenge` TXT record this host writes besides the names of its `security.acme.certs`. Its DNS provider token needs write access to exactly these records. |
| `resolve` | The name whose `_acme-challenge` record the token writes for a certificate name: the name itself, or its delegation target. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/dns01-names.nix)

## docs-site.nix

The private docs site (flake package docs-site, built from docs/) on the
NetBird mesh under doku.homelab.example.

Who may read it is the allow list (option allow): the whole mesh by
default, in this lab only the admins' devices - the docs carry every
internal address and how the lab is run, which is more than everyone with
a device in the mesh needs to see. Enforced here in nginx because the
NetBird policies cannot tell this site apart from the other services on
the same hosts (terraform/netbird/admin-peers.tf has the reasoning).

Mesh-only like the other admin names: the name is a NetBird DNS zone with
one A record per host that imports this module
(terraform/netbird/mesh-services.tf), public DNS has no record, and the
vhost admits only mesh addresses. Certificate via DNS-01 (modules/acme.nix)

- each host gets its own; its deSEC token may write the challenge record
  once `just desec-names` and `just desec-apply` have run
  (terraform/desec-tokens).

Two more ways in, both optional and both only additions - the mesh way
above stays the one that does not depend on anything but the host
(decided 2026-10-23):

- Login from the internet (option login): a NetBird reverse proxy
  service with SSO (terraform/netbird/reverse-proxy.tf, doku_login)
  forwards to a listener of its own here. The proxy sends a secret
  header, and only requests that carry it get the docs - the admin
  workstations and the other servers reach this port over the mesh
  (people's devices did too, until to-servers was narrowed to 80/443 on
  2026-11-01), and without the header the admin-only rule would end at
  the port. doku.homelab.example/login
  leads there; without zummi (Pocket ID) and grammi (proxy) it is gone,
  which is fine for a way meant for a device without NetBird.
- The home LAN (option lan): the router answers doku.homelab.example with
  this host's LAN address, and every LAN device gets the docs except the
  ones on a deliberate deny list. A deny list by address only catches
  devices with a fixed one; guests and anything with a changing address
  are in.

On more than one host on purpose: the docs are what you read when
something is broken, so they must not depend on a single machine - least
of all on grammi, which runs the NetBird server and the reverse proxy.
Every host builds the site itself from its /etc/nixos checkout, so all of
them serve the same commit after a deploy or the nightly upgrade.

**Optionen** (`services.docsSite`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: the private docs site on the mesh |
| `package` | The built site - the flake's docs-site package. |
| `fqdn` | Name the site is served under (a mesh-only NetBird DNS zone). |
| `allow` | Addresses or networks nginx serves the site to; everyone else gets 403, with a page that says why and how a device gets in. Default: the whole mesh. The lab sets the admins' devices from terraform/netbird/admin-peers.json (flake.nix) - see the header of terraform/netbird/admin-peers.tf for why it is an address list. |
| `redirectPort` | Port of a listener (TLS 1.3, lab.web.proxyTls) that answers every request with a redirect to redirectTo, keeping the path - the target of the NetBird reverse proxy service for the same name, so a visitor from outside the mesh lands on the public docs. A port of its own because the proxy's peer has no address that is known in advance; the port is only open on the mesh (nb-mesh is a trusted interface) and admits only the mesh. null: no listener. |
| `redirectTo` | Where redirectPort sends visitors, without a trailing slash; the request path is appended. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/docs-site.nix)

## drain.nix

Reusable module: drain mode (admin/nixlab#1904). Before a host is powered
off for maintenance, `drain` makes it take no new work, and `drain idle`
says when the work that was running has ended.

State is /run/drain (first line the epoch second it was set, second line
the reason): a file on tmpfs, so a reboot ends the drain by itself.

What a drain holds back:

- the services in `services.drain.units` (timer-started ones, mostly):
  ConditionPathExists=!/run/drain makes systemd skip a start, without
  counting a failure. A run that has begun finishes.
- new Nix builds on this host, through a pre-build-hook that refuses with
  "host is draining". A derivation already building finishes; the next
  derivation of the same build is refused.
  What it does not touch: maintenance mode (modules/maintenance-lab.nix), the
  deploy hold (nixos-hold) and the push/pull dispatchers.

`drain idle` is the check for "safe to power off": no process of the build
users (group nixbld) and none of the held services active.

**Optionen** (`services.drain`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: drain mode (`drain` command, /run/drain) |
| `units` | Services (names without `.service`) that do not start while the host drains. A running one is not stopped, and `drain idle` waits for it. Services that always run cannot be held this way; leave them out. Backups are a matter of choice: one right before a shutdown may be wanted, so list them only where it is not. |
| `nixBuilds` | Refuse new Nix builds on this host while it drains (pre-build-hook). |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/drain.nix)

## firewall.nix

Shared firewall baseline for every homelab host.

Public surface is deliberately tiny: SSH plus HTTP(S). The NetBird mesh
interface is trusted by modules/netbird.nix; NetBird's own UDP port is
opened there too.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/firewall.nix)

## flake-input-lag.nix

Reusable module: how long a flake input locked to a branch has been left
behind (admin/nixlab#553). Inputs on a branch that is not in the nightly
update (disko, sops-nix, the Darwin inputs, Homebrew and its taps, the MCP
sources, ...) only move with a `nix flake update <input>` by hand, and
nothing else notices when their branch has moved on. Sibling of
modules/flake-input-tags.nix (inputs pinned by tag) and
modules/pinned-releases.nix (packages from hand-bumped nixpkgs pins).

The pins come from the flake.lock this system was built from (lockFile):
every direct input of type github whose ref is not a version tag
(v1.2.3 / 1.2.3 - those are flake-input-tags' job) and that is not in
`exclude`. A writer of modules/textfile-metrics.nix asks the GitHub API
for the head of each one's branch (one request per input and run, the
commit hash only; shared setup: modules/github-api.nix) and exports


```
<prefix>flake_input_behind_seconds{input,repo,ref,pinned}
```


0 while the locked revision is the head of its branch, else the age of the
locked revision (lastModified in flake.lock): how long the lock has been
standing still while the branch went on. Not the age of the first newer
commit - committer dates of merged commits are not monotonic. The script
is modules/flake-input-lag.sh.

**Optionen** (`services.flakeInputLag`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: the age of flake inputs left behind by their branch, as metrics |
| `lockFile` | flake.lock of the flake this system is built from. |
| `exclude` | Inputs not to watch: the ones the nightly update moves anyway, and the ones watched another way (a nixpkgs pin whose package is in services.pinnedReleases). |
| `inputs` | The watched inputs and their branches, as read from lockFile. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/flake-input-lag.nix)

## flake-input-tags.nix

Reusable module: how long a newer tag of a tag-pinned flake input has been
waiting (admin/nixlab#327, decision 4a). Inputs pinned by tag are bumped by
hand (`just bump`), so nothing else notices a new release of them.

The pins come from the flake.lock this system was built from (lockFile):
every direct input of type github whose owner is in `owners` and whose ref
is a version tag (v1.2.3 / 1.2.3). A writer of modules/textfile-metrics.nix
asks the GitHub API for each one's newest version tag, a few requests per
input and run (shared setup: modules/github-api.nix), and exports


```
<prefix>flake_input_newer_tag_age_seconds{input,repo,pinned,latest}
```


0 while the pin is the newest tag, else the newest tag's age. The script
is modules/flake-input-tags.sh.

**Optionen** (`services.flakeInputTags`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: the age of newer tags of tag-pinned flake inputs as metrics |
| `lockFile` | flake.lock of the flake this system is built from. |
| `owners` | GitHub owners whose tag-pinned inputs are watched. |
| `inputs` | The watched inputs and their pinned tags, as read from lockFile. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/flake-input-tags.nix)

## forwarding.nix

Filtered IP forwarding (networking.forwardFilter): the forward-filter
module of the input netbird-extras (github.com/tioan/nixos-netbird-extras,
admin/nixlab#763). Kept as a file of its own so that every importer -
modules/netbird.nix, the exit node, ursalia, cuckoosegg, gw-remote - keeps its
import; why the filter exists is in the module (admin/nixlab#311).

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/forwarding.nix)

## garage-buckets.nix

The buckets in Garage on aldrin this configuration writes to, each with
the one read-write key terraform/garage gives it.

Only a declaration - nothing here acts on it. lib.hostRoles
(lib/outputs/host-roles.nix) collects it into lib/host-roles.json (`garageBuckets`), which
terraform/garage/buckets.tf turns into bucket, key and permission, and
which aldrin reads for the CrowdSec bucket whitelist and the upload
metrics (hosts/aldrin/garage-buckets.nix). A bucket claimed by two
configurations fails lib.hostRoles. Plain option module, so it works on
NixOS and nix-darwin alike (admin/nixlab#1014).

Who sets it: every restic job on its own (modules/restic-lab.nix,
modules/darwin/restic-lab.nix), HealthLog's off-host copies
(hosts/ursalia/healthlog.nix) and gusto for Arq. A client outside this
flake would be declared by aldrin, the host serving it. The nix cache is
not here: it has two keys and a file of its own
(terraform/garage/nix-cache.tf).

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/garage-buckets.nix)

## ghostty-shell-integration.nix

Ghostty's prompt marks (OSC 133) for bash and zsh on every host:
Cmd+triple-click in Ghostty (gusto, hosts/gusto/home.nix) then selects one
command's output over SSH too, and Cmd+Up/Down jump between prompts. The
scripts are small files of their own (ghostty-osc133.bash, .zsh) so they
can be run in a real shell without Nix (scripts/ghostty-osc133). Ghostty's
own integration is not used: it ships in the ghostty package, which on
Linux pulls in GTK; modules/base.nix takes only the terminfo output.

programs.bash and programs.zsh, not environment.interactiveShellInit: the
latter is sourced by both shells, and each script is for one of them. The
zsh line does nothing on a host without programs.zsh.enable.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/ghostty-shell-integration.nix)

## git-deploy-lab.nix

The lab's settings for the hold of the input git-deploy
(github.com/tioan/nixos-git-deploy, #327 item 6): every NixOS host has the
deploy hold, named after the lab's recipes (`just try`, `just release`,
just/deploy.just). Metrics keep the prefix nixlab_ through
modules/textfile-metrics-lab.nix, which the alert rules on grammi
(hosts/grammi/alerting/units-updates.nix) and the Deploy holds panel read.

The three modules themselves are imported as the input's files, where
nixlab's own copies were before the move - hold.nix and
try-confirm-watchdog.nix in profiles/common.nix, auto-upgrade.nix in
profiles/pulled.nix - not as its nixosModules: those import
textfile-metrics in front of the module, and the import order decides the
order of environment.systemPackages, and with it every host's system path
(drvPath identical, #327 item 6). textfile-metrics comes in through
modules/textfile-metrics-lab.nix below.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/git-deploy-lab.nix)

## github-api.nix

Reusable module: the shared part of the textfile writers that poll the
GitHub API - modules/pinned-releases.nix, modules/flake-input-lag.nix and
modules/flake-input-tags.nix. Each one merges `services.githubApi.writer`
into its writer:


```
services.textfileMetrics.writers.<name> = lib.mkMerge [
config.services.githubApi.writer
{ script = ...; timer = ...; interval = ...; }
];
```


and starts its script with `. "$GITHUB_API_HELPER"` (modules/github-api.sh),
which brings `gh_get` and `gh_metrics`.

What the shared part settles:

- Started by the timer only (startOnActivation = false). A oneshot wanted
  by multi-user.target runs again on every switch-to-configuration -
  it starts all active targets, and a finished oneshot is inactive again -
  so every deploy fired all three writers at once, used up the 60
  unauthenticated requests an hour of the host's address, and the
  failed writers made the switch exit 4. The writers' timers are
  calendar timers for the same reason: a restarted monotonic timer
  whose OnBootSec has long passed fires at once, a calendar timer waits
  for its next slot.
- runOnChange: what the timer alone misses. A writer whose input is
  the running configuration (a package version, say) would show the
  old state until its next slot after a deploy. runOnChange.<writer> =
  [ files ] adds a unit <writer>-on-change that stays active after it
  ran (RemainAfterExit) and restarts the writer, without waiting for it.
  Its restart triggers are those files, so a switch restarts it - and
  fires the writer once - only when one of them changed; an unchanged
  switch leaves it be. Its first start after a boot (or after the switch
  that adds it) only leaves a mark in its runtime directory, so a boot
  does not fire the writers either.
- A rate limit is not a failure: gh_get ends the run with 75, which the
  unit counts as success (SuccessExitStatus). The previous metrics file
  stays, so its age shows in "Textfile writer freshness" and
  TextfileWriterStale fires if the limit outlasts three intervals.
  Every other error still fails the unit.
- On every successful run the writer exports what is left of the rate
  limit after its last GitHub API request:


```
<prefix>github_api_ratelimit_remaining{writer}
<prefix>github_api_ratelimit_limit{writer}
```



```
(limit: 60 without a token, 5000 with one), and for a token that
expires the Unix time of that, as GitHub names it in its answers:
```



```
<prefix>github_api_token_expiry_seconds{writer}
```

- tokenFile: an optional token, handed in with LoadCredential and sent
  only to `url` - never to Forgejo or raw.githubusercontent.com. For
  public repositories a fine-grained token without any permission is
  enough.

**Optionen** (`services.githubApi`):

| Option | Beschreibung |
| --- | --- |
| `url` | Base URL of the GitHub API; another one only for tests. |
| `tokenFile` | File with a GitHub token for the API requests (5000 instead of 60 an hour), read with LoadCredential. A fine-grained token without any permission reads public repositories. null: unauthenticated. |
| `runOnChange` | Writers to run once on a switch that changes one of the given files (see the header). The name is the writer's. |
| `writer` | The shared part of a GitHub-polling writer, to merge into services.textfileMetrics.writers.<name>. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/github-api.nix)

## host-network.nix

The host's network, described once (admin/nixlab#664): a host that sets
`nixlab.networking.interfaces` gets those links from systemd-networkd
(modules/networkd.nix, the generic part). This module is the lab's glue:
it collects the links other daemons own (`unmanaged`) from the modules that
create them, so a host never lists them itself.

LLDP (#662): a physical host announces itself on its wired links, so the
switch lists it by name on its port. Derived from inventory.json - the
host's `kind` is not "vm" and the interface's `medium` is "ethernet" -
unless the host sets `emitLLDP` itself. Rented and Proxmox VMs have no
switch of theirs to announce to.

A host without interfaces leaves the network to its own configuration -
remote-collector and cuckoosegg, on networkd with their own .network files
(remote-collector shares its file with the initrd). The guard for other
daemons' state (`unmanaged`, ManageForeign* = false) applies to them too.

Until #664 this module also rendered the same description for ifstate (the
rented VMs) and scripted DHCP with dhcpcd (the NUCs), picked per host by
`nixlab.networking.backend`; every host moved to networkd in stage 4, and
stage 5 removed the other renderers and the switch.

**Optionen** (`nixlab.networking`):

| Option | Beschreibung |
| --- | --- |
| `interfaces` | The host's links, configured by systemd-networkd; empty leaves the network to the host's own configuration. |
| `unmanaged` | Links other daemons own (globs), declared by the module that creates them; networkd leaves them alone. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/host-network.nix)

## hotfixes.nix

Package hotfixes that switch themselves off.

MANDATORY (rule of 2026-11-15, nixlab#321): every override that waits for
nixpkgs - "drop this once nixpkgs has ..." - goes through `hotfix`, never
a bare overrideAttrs with such a comment. Overrides that are meant to stay
(a local patch, a build variant, tests switched off) are not hotfixes and
stay plain overrides; their comment says so ("permanent, not a hotfix").
The Macs load this module too (profiles/darwin.nix).

A hotfix pins a package to a newer version (or adds a patch) until nixpkgs
catches up. Written by hand, it has to be removed by hand too - and since
the nightly auto-upgrade moves nixpkgs on its own, nobody notices the day
it becomes dead weight, or worse, the day it starts pinning an OLDER
version than nixpkgs ships. That happened with the paperless-ngx 3.3.2
bump on ursalia: nixos-unstable had 3.3.2 by 2026-10-23, the override
still said "drop me once it does" (found while adopting this module).

`hotfix` (a module argument, usable by any host module) applies an
override only while nixpkgs still needs it:


```
hotfix {
name = "sudo CVE-2025-32463";   # for the warning
pkg = prev.sudo;                # what nixpkgs ships
fixedVersion = "1.9.17p1";      # first version with the fix
fixPatch = "CVE-2025-32463";    # optional, see below
override = pkg: pkg.overrideAttrs (old: { ... });
}
```


It returns `pkg` untouched once pkg.version >= fixedVersion, or once one of
pkg.patches has `fixPatch` in its name - stable releases usually backport a
CVE as a patch without bumping the version. In every case evaluation warns
that the hotfix can go, so it does not linger; the override (and its src
hash) is then not evaluated at all.

A fix that no version number marks takes `fixedWhen` instead of (or next
to) fixedVersion: a boolean that turns true once nixpkgs has it, e.g. "the
package's own list of relaxed dependencies now names the one the override
relaxes". Pick a test that flips in the same
nixpkgs commit as the fix, so it cannot switch the hotfix off early.

Credits: the pattern is snowball's (BBBSnowball), offered for reuse on
2026-10-23 - version check plus CVE patch detection, one overlay per file:
https://github.com/BBBSnowball/nixcfg/tree/35264a74189686e8ce0231b4752f85225d0c9e00/hotfixes
Ours adds the warning: there the override goes quiet without telling anyone.

Hotfixes for packages from the host's own pkgs go into modules/hotfixes/,
one overlay per file, as `hotfix: final: prev: { <pkg> = hotfix { ... }; }`;
every file there is loaded on every NixOS host and every Mac. An overlay
is lazy: a host that does not use the package never evaluates it. Packages taken from another
nixpkgs (`inputs.<pin>.legacyPackages.${system}`) do not see these overlays - call
`hotfix` on them in the host module instead, or in one shared file when
several places take the package from the pin (lib/netbird-packages.nix).

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/hotfixes.nix)

## intel-gpu-metrics-lab.nix

The lab side of the intel-gpu-metrics module from the input
intel-gpu-metrics (github.com/tioan/nixos-intel-gpu-metrics, #327, item 2):
the bridge writes into its own sandboxed writer directory of
modules/textfile-metrics-lab.nix instead of the textfile root, root-owned
because the unit stays root. Metric names keep the module's default prefix
intel_gpu_ (not textfileMetrics.metricPrefix), which
hosts/grammi/dashboards/apps/immich.json reads.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/intel-gpu-metrics-lab.nix)

## lab.nix

Lab-wide constants that several modules and hosts need, declared once.
The values are set from inventory.json by profiles/common.nix and
profiles/pulled.nix;
this file only declares them, so the modules that read them stay free of
lab values.

The mesh ranges and the OIDC issuer (admin/nixlab#319), the S3 endpoint
of the restic jobs (modules/restic-lab.nix, #318) and the public addresses
(admin/nixlab#839): a host's own in lab.publicAddress, set in its
configuration, and every host's in lab.publicAddresses, read back from
lib/public-addresses.json (written by `just public-addresses` from the
configurations, so a host never has to evaluate another).

**Optionen** (`lab.mesh`):

| Option | Beschreibung |
| --- | --- |
| `ipv4` | IPv4 range of the mesh overlay every peer gets its address from. |
| `ipv6` | IPv6 range of the mesh overlay; null when it has none. |
| `networks` | Both ranges as a list, for allow lists. |
| `adminPeers` | Mesh addresses (IPv4 and IPv6) of the admin devices, the NetBird group admin-workstations (terraform/netbird/admin-peers.tf). `just netbird-apply` writes admin-peers.json; this option is the one place that turns it into a list for modules that need all of them (sshd's penalty exemption, modules/ssh.nix). Empty only before the first apply. |
| `ipv4` | This host's static public IPv4 address, without a prefix length; null for a host without one (behind NAT, a dynamic line). Collected for every host by the flake's lib.publicAddresses. |
| `ipv6` | This host's static public IPv6 address, without a prefix length; null for none. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/lab.nix)

## log-shipping.nix

Reusable module: ship this host's journald log and nginx's access log to a
central VictoriaLogs instance (grammi) via Vector. Switched on per host with
services.logShipping.enable (on every NixOS host: profiles/common.nix).

nginx access log: /var/log/nginx is drwxr-x--- nginx:nginx, same obstacle
CrowdSec and the nginxlog Prometheus exporter hit (see modules/crowdsec.nix,
modules/metrics.nix) - both already prove SupplementaryGroups = [ "nginx" ]
works fine under DynamicUser in this nixpkgs, so Vector gets the same
treatment below rather than the "not attempted yet" this module used to say.

Field mapping verified against a real payload (query against
/select/logsql/query): Vector's `journald` source renames journald's
MESSAGE field to its own lowercase `message` on the way in - the raw
uppercase journald field names (_SYSTEMD_UNIT, __REALTIME_TIMESTAMP, etc.)
survive untouched, but the message text itself does not, so _msg_field has
to point at the renamed field or VictoriaLogs can't find any content
("missing _msg field" for every entry). `timestamp` and `host` matched
already and needed no change. Vector's `file` source uses the same
`message`/`timestamp` field names for the raw log line and its own read
time, and stamps `.host` with the local hostname same as every other
source, so the nginx access log needs no separate _msg_field/_time_field -
it rides the same sink as journald.

**Optionen** (`services.logShipping`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: ship this host's journald log to grammi's VictoriaLogs via Vector |
| `victoriaLogsUrl` | Base URL of the VictoriaLogs instance to ship to. Over the NetBird mesh, same reasoning as services.metricsShipping.remoteWriteUrl. |
| `httpRetryStrategy` | Vector retry_strategy for every sink that writes to the ingest with httpAuth. |
| `httpAuth` | Vector `auth` block for basicAuth (null without), for other sinks or http_client sources on this host that reach the same ingest. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/log-shipping.nix)

## logging.nix

Log retention.

File logs are already handled: NixOS enables logrotate by default and the
nginx module ships its own rule (weekly, 26 rotations, compressed). That rule
rotates by rename plus `kill -USR1`, not copytruncate, which matters here -
CrowdSec tails /var/log/nginx/*.log and follows the new inode cleanly, and
the rotated access.log.1 does not match the glob, so nothing is read twice.

journald is the part nobody bounds: it rotates itself, not via logrotate, and
defaults to 10% of the filesystem capped at 4G. On zummi that had grown to
2.6G, most of it the constant SSH bot noise on port 22.

Deliberately capping the size rather than quieting sshd: that noise is
exactly what CrowdSec parses into ssh-bruteforce scenarios, so turning down
the log level would blind the detection to save disk that is not scarce.

nixos-26.11 replaced services.journald.extraConfig with
services.journald.settings.Journal (setting extraConfig fails an assertion).

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/logging.nix)

## loopback-v6-proxy.nix

Reusable module: answer on [::1] for a service that only listens on
127.0.0.1, so a loopback-only endpoint is dual stack like the rest of the lab.

Why a proxy: most exporters (prometheus_client, node-style Go exporters)
take exactly one listen address, and the family follows from it. Binding
"::" would cover both families but also the mesh interface, which is
trusted (modules/netbird.nix). systemd owns the
[::1] socket and starts systemd-socket-proxyd on the first connection, so
an idle endpoint costs nothing and the service itself stays untouched.

Scrapers keep using 127.0.0.1 (modules/metrics-shipping.nix): one scrape per
exporter, otherwise every series would arrive twice.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/loopback-v6-proxy.nix)

## maintenance-lab.nix

The lab side of maintenance mode, the input maintenance-mode
(github.com/tioan/nixos-maintenance-mode, #327, item 5):
German pages under the lab's name, one bypass cookie for every service
under the lab's domain, the token from sops.

The token: hosts/<host>/maintenance.yaml, the same on every host, made
with `just maintenance-token`; `just maintenance-key` copies it. Switching
from the workstation: `just maintenance <name> on|off|status`. Docs:
docs/site/*/how-to/maintenance.md.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/maintenance-lab.nix)

## mesh-names.nix

Names this host serves only over the mesh: each gets a NetBird DNS zone
of its own with an A and an AAAA record pointing at this peer, and no
public record (terraform/netbird/mesh-services.tf).

Only a declaration - nothing here acts on it. lib.hostRoles
(lib/outputs/host-roles.nix) collects it into lib/host-roles.json (`meshNames`), which
terraform/netbird reads; a name served by several hosts gets one record
per host. Plain option module, so it works on NixOS and nix-darwin alike.

Who sets it: lab.vhosts with meshOnly (modules/web-baseline.nix) and the
docs site (modules/docs-site.nix) on their own; everything else that
terminates TLS for a mesh name without lab.vhosts (a Caddy, Traefik)
sets it by hand (admin/nixlab#859).

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/mesh-names.nix)

## metrics-shipping.nix

Reusable module: scrape this host's own Prometheus exporters with vmagent
and remote_write them to a central VictoriaMetrics instance (grammi). Meant
to be dropped into any host's `modules` list unchanged and switched on per
host with services.metricsShipping.enable (see hosts/aldrin, hosts/zummi).

vmagent ships as part of the same `victoriametrics` package that provides
victoria-metrics/victoria-logs (nixpkgs builds all of VictoriaMetrics' Go
binaries from one derivation) - no separate NixOS module exists for it
upstream, hence the hand-rolled systemd unit below, in the same spirit as
git-deploy's modules/auto-upgrade.nix.

**Optionen** (`services.metricsShipping`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: ship this host's Prometheus exporters to grammi's VictoriaMetrics via vmagent |
| `remoteWriteUrl` | VictoriaMetrics remote_write endpoint, over the NetBird mesh. Mesh-only by design - see hosts/grammi/telemetry-ingest.nix, the ingest port is not in networking.firewall.allowedTCPPorts, only reachable over the trusted mesh interface. |
| `exporterPorts` | Local ports to scrape, named - this host's own services.prometheus.exporters.<name>.port values. The name becomes this target's `instance` label in VictoriaMetrics, so vmui shows e.g. "node"/"nginx" instead of an undifferentiated "127.0.0.1:9113". |
| `defaultExporters` | services.prometheus.exporters.<name> registered in exporterPorts automatically wherever they are enabled, so hosts list only their own extra exporters. |
| `exporterAddresses` | Loopback address to scrape per exporterPorts name, "127.0.0.1" where absent. For exporters that also answer on [::1] through modules/loopback-v6-proxy.nix: the lab prefers IPv6, so those are scraped there. IPv6 literals need their brackets. |
| `extraScrapeConfigs` | Additional vmagent scrape_configs, for targets exporterPorts cannot express - metrics_path is per job, so anything not on /metrics needs a job of its own. Named "<host>-<service>" like the crowdsec job. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/metrics-shipping.nix)

## metrics.nix

Per-node metrics exporters.

Every exporter here listens on 127.0.0.1 only (nixlab#15, decision 3b of
2026-11-01): each host's own vmagent scrapes them locally
(modules/metrics-shipping.nix) and no host scrapes another, so nothing
needs them on the mesh. Until 2026-11 they bound 0.0.0.0 and the firewall
kept them off the internet - which left them open to every mesh peer the
NetBird policies let through.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/metrics.nix)

## netbird-exit-node.nix

The lab side of the NetBird exit node (modules/exit-node.nix of the input
netbird-extras, github.com/tioan/nixos-netbird-extras, admin/nixlab#763).
aldrin and zummi import this file and set services.netbirdExitNode.{enable,
wanInterface}; which peers may use them and the IPv4/IPv6 routes are in
terraform/netbird/exit-nodes.tf.

Both hosts set their v6 address and default route statically, which is
what the module's accept_ra guard is for: seen on zummi under ifstate
(before #664), ens6 at 2 and the kernel logging "ICMPv6: RA:
ndisc_router_discovery failed to add default route" on every RA (216 a
day). networkd writes its 0 only when it configures the link
(modules/networkd.nix), so the guard stays for a client restart in
between (#664 stage 5).

The counters' first version counted the host's own WireGuard packets
(#367); seen on aldrin on 2026-10-25 that counters on the forward hook stay
at 0 behind NetBird's accept rules. Filtered forwarding: #311.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/netbird-exit-node.nix)

## netbird-group.nix

The NetBird group a host's setup key puts it in. Declared here, once, for
the NixOS client (modules/netbird.nix) and zorlock's nix-darwin one
(hosts/zorlock/netbird.nix). The flake collects it from every
configuration and container into lib/host-roles.json (lib.hostRoles,
`just host-roles`), which terraform/netbird reads to mint one setup key
per host - so a new host is in the account's list without editing Tofu.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/netbird-group.nix)

## netbird.nix

NetBird client, joining the homelab mesh (control plane: mesh.homelab.example,
hosts/grammi/netbird.nix; account: terraform/netbird). The only overlay
since Tailscale was removed (2026-11, admin/nixlab#360).

The host registers once with a single-use setup key from
hosts/<host>/netbird.yaml, written by `just netbird-key <host>` (24 h
valid). After that its identity lives in /var/lib/netbird-mesh/ and the
key is spent; a host only needs a new one after losing that state.

The peer shows up as <hostname>.peer.homelab.example with an address out of
192.0.2.0/24, in the group its setup key assigns
(services.netbirdMesh.setupKeyGroup, modules/netbird-group.nix): "servers"
by default, "hackspace-devices" for cuckoosegg, which only gets what
terraform/netbird/hackspace.tf grants.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/netbird.nix)

## networkd.nix

A host's network with systemd-networkd, described per interface: static
addresses with gateways (including the shapes rented VMs get - a /32 with
an on-link gateway outside every prefix, an IPv6 default route via
fe80::1) or DHCP with a client id of the MAC. Generic on purpose: no
addresses, names or lab values here, the host supplies them.

networkd shares the host with daemons that bring their own links, routes
and policy rules (VPN clients, container runtimes). It is told to leave
what it did not create alone: ManageForeign* = false in networkd.conf, so a
reload or restart does not flush other daemons' routes and rules, and the
links named in `unmanaged` are not configured at all. The latter matters
for container veths: systemd ships 80-container-ve.network (ve-*),
80-container-vb.network (vb-*) and 80-container-vz.network (vz-*), which
would put an address and a DHCP server on a veth that nspawn or NixOS
containers set up themselves.

That guard (`keepForeignState`) applies whenever networkd runs, also on a
host that writes its own .network files and leaves `enable` off: a VPN
client's rules are flushed there just the same.

**Optionen** (`networking.networkdHost`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: the host's network with systemd-networkd, from networking.networkdHost.interfaces |
| `interfaces` | The links networkd configures, by interface name. |
| `keepForeignState` | Leave routes, routing policy rules and next hops networkd did not create alone (ManageForeign* = false), and do not configure the links in `unmanaged`. On by default wherever networkd runs, with or without `enable`. |
| `kernelRouterAdvertisements` | Let the kernel act on router advertisements (accept_ra, autoconf) on links networkd does not manage. Off by default: networkd handles RAs itself on its links (IPv6AcceptRA, the kernel's accept_ra stays 0 there), and on the others an RA would add routes or addresses nobody declared. Applies wherever networkd runs. |
| `unmanaged` | Interface names (globs) networkd must not touch - links other daemons create and configure. Applied with `keepForeignState`. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/networkd.nix)

## networking.nix

Networking baseline the rented VMs share (profiles/public-vm.nix): DNS
over TLS. The host-specific part - which interface, which addresses, which
gateways - is each host's nixlab.networking.interfaces, configured by
systemd-networkd (modules/host-network.nix; ifstate until #664).

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/networking.nix)

## nix-cache-lab-settings.nix

The lab cache's constants, shared by the NixOS module
(modules/nix-cache-lab.nix) and the Darwin one
(modules/darwin/nix-cache-lab.nix), so they live in one place.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/nix-cache-lab-settings.nix)

## nix-cache-lab.nix

The lab's own binary cache: bucket nix-cache in Garage on aldrin
(terraform/garage/nix-cache.tf), filled every night by ursalia and read by
every host next to cache.nixos.org.

Why: the smaller hosts kept building what cache.nixos.org cannot have -
anything built against this flake's own pins, sops-nix's
sops-install-secrets above all, plus the hundreds of small configuration
derivations. On zummi (2 vCPU, 1.8 GiB) that Go build thrashed inside the
memory limits of nixos-upgrade and ran into its 2h timeout three nights in
a row (2026-10-29 to -31). Now ursalia updates flake.lock, builds every
host, uploads what it built and only then pushes the lock; the hosts pull
it in their own nightly upgrade and substitute instead of building.

The generic part - substituter, skip-when-unreachable and the upload
tool - is the input s3-binary-cache (github.com/tioan/nixos-s3-binary-cache,
#327, item 7). The lab's part, here:

- every host: endpoint, bucket and public key of the lab cache, and the
  read-only S3 key (secrets/nix-cache.yaml, one file for all hosts).
- with services.gitDeploy.prebuild (ursalia; the generic nightly lock
  update + build + push, admin/nixlab#739): its upload into this cache,
  with the read-write key and the signing key
  (hosts/ursalia/nix-cache.yaml), and the key it signs the lock with.
  Both files come from `just nix-cache-secrets`.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/nix-cache-lab.nix)

## nix.nix

Nix daemon and store housekeeping, shared by every host.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/nix.nix)

## no-redirects.nix

No ICMP redirects, in either direction (admin/nixlab#310). Imported by
modules/base.nix for every host and by the gw-remote container
(hosts/gw-remote/container.nix), whose network namespace has values of its
own - the host's never reach it. Only net.* keys, so it works inside a
container, where the rest of /proc/sys is read-only.

Nothing here learns its routes from redirects: routing is static or from
DHCP/RA (systemd-networkd, modules/networkd.nix) or NetBird's. Accepting them only lets
whoever shares a link rewrite a route; sending them tells the other side
of a tunnel about this host's routing, and on the forwarding hosts
(exit nodes, routing peers, gw-remote) every client sits behind a WireGuard
or OpenVPN link where a redirect has nothing to point to.

Globs, not just "all" and "default": for IPv4 the kernel combines "all"
with the interface's own value (OR for send_redirects, and for
accept_redirects on a host that does not forward), so an interface that
exists before systemd-sysctl runs keeps its 1 - seen on zummi, where
ens6/send_redirects was 1 under all=0. systemd-sysctl applies the glob to
every existing interface, "default" covers interfaces created later (the
tunnels, nb-mesh), and on hosts with udev its 99-systemd.rules reapplies
the glob to every new one as well.

rp_filter, forwarding and accept_ra are not set here: modules/firewall.nix,
modules/netbird-exit-node.nix / the hosts, and modules/networking.nix own
them.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/no-redirects.nix)

## opentodo.nix

Reusable module: OpenTodo (https://github.com/OpenTodoApp/OpenTodo), a
local-first task manager - one Go binary with the web app embedded, one
SQLite file in its data directory, no other service (admin/nixlab#1296).
Not in nixpkgs, so the package is pkgs/opentodo.nix (release binary).


```
services.opentodo = {
enable = true;
baseUrl = "https://opentodo.homelab.example";
};
```


The server is configured through OPENTODO_* environment variables only
(docs/self-hosting/configuration.md upstream). This module sets the ones
the lab decides; settings that go with the owner's account (SMTP, OIDC
and the like) come through `environmentFiles` (secrets, e.g. a sops
template) or `settings` (plain values).

State: DynamicUser with StateDirectory=opentodo, so the data directory is
/var/lib/private/opentodo (/var/lib/opentodo is a symlink to it) - that is
the path a backup has to name. It holds opentodo.db (SQLite, WAL),
push_vapid.pem (the web push key pair: lose it and every device that
enabled notifications has to subscribe again), attachments/ and
cache/maps (tiles, 200 MB at most, no backup needed).

Web push is on by default upstream and stays so here (`push`): the server
sends an encrypted payload to the push service the user's own browser
chose; it needs baseUrl on the public https address. The iOS relay
(OPENTODO_APPLE_RELAY) is not set by this module on purpose.

**Optionen** (`services.opentodo`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: OpenTodo, a local-first task manager |
| `package` | The OpenTodo server (pkgs/opentodo.nix). |
| `address` | Address the server listens on; loopback, a reverse proxy in front reaches it. |
| `port` | TCP port of the server. |
| `baseUrl` | The public https address people use, no path. Cookies are marked Secure, the origin check matches, emailed links and web push are built from it. A browser request for another host is refused. |
| `allowSignup` | Open registration to anyone who can reach the server; people join by invitation instead. |
| `setupCode` | `required`: while no owner exists, the setup screen asks for a code the server prints once in its log, so nobody can claim a fresh server before its operator. The value is a switch, not a secret. |
| `push` | Web push for reminders (OPENTODO_PUSH). |
| `maps` | Maps for task locations (OPENTODO_MAPS): the server fetches tiles from OpenFreeMap and asks Photon (komoot.io) for address search, without cookies, tokens or the viewer's address. |
| `settings` | Further OPENTODO_* variables, plain values (no secrets). |
| `environmentFiles` | Environment files for secrets (root reads them before the unit drops privileges). |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/opentodo.nix)

## opentodofamily.nix

Reusable module: OpenTodoFamily (https://github.com/OpenTodoApp/OpenTodoFamily),
chores, shopping, meals and calendars for a household on top of one
OpenTodo workspace (admin/nixlab#1637). One Go binary with the web app
embedded, one SQLite file; the household's data stays in OpenTodo. Not in
nixpkgs, so the package is pkgs/opentodofamily.nix (source build).


```
services.opentodofamily = {
enable = true;
publicUrl = "https://opentodofamily.homelab.example";
opentodoUrl = "http://127.0.0.1:7610";
secretKeyFile = config.sops.secrets.opentodofamily_secret_key.path;
};
```


Settings are OTF_* environment variables (docs/server.md upstream).

State: DynamicUser with StateDirectory=opentodofamily, so the data
directory is /var/lib/private/opentodofamily (/var/lib/opentodofamily is a
symlink to it), the path a backup names. It holds family.db (SQLite, WAL):
sign-ins, the people's `otw_` tokens sealed with the secret key, photos,
which lists and calendars the home uses. Without the key the copy is
useless, which is why the key does not live beside it: `secretKeyFile`
comes in through LoadCredential. Without `secretKeyFile` upstream writes
secret.key into the data directory on the first start; once a database
exists, a key file set later must be that same key.

The setup code is printed in the journal while no home is connected
(`code=XXXX-XXXX-XXXX`, base32); OTF_SETUP_CODE is not set here, so a
restart prints a new one and nothing about it is stored.

**Optionen** (`services.opentodofamily`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: OpenTodoFamily, a household app on top of OpenTodo |
| `package` | The OpenTodoFamily server (pkgs/opentodofamily.nix). |
| `address` | Address the server listens on; loopback, a reverse proxy in front reaches it. |
| `port` | TCP port of the server. |
| `publicUrl` | The address people open (OTF_PUBLIC_URL), no path. Requests for any other are refused. Only over https can phones install the app, use it offline and get notifications. |
| `opentodoUrl` | OpenTodo as this server reaches it (OTF_OPENTODO_URL); plain http only inside the network, loopback included. Set here, the app cannot change it. null: the owner enters it during setup. |
| `opentodoLink` | What \"Open OpenTodo\" opens (OTF_OPENTODO_LINK), when phones reach OpenTodo at another address than this server does. |
| `timeZone` | The home's time zone (TZ): it decides when a day is over. null: UTC. |
| `secretKeyFile` | File with the key that seals the stored tokens: 64 hexadecimal characters (`openssl rand -hex 32`). Passed as a credential, read by root, never part of the data directory. null: upstream makes secret.key beside the database. |
| `environmentFiles` | Environment files for further OTF_* settings (root reads them before the unit drops privileges). |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/opentodofamily.nix)

## optional-mounts.nix

Reusable module: a filesystem the host must boot without (nixlab#1327).

On 2026-12-13 aldrin's /data (the volume under Garage and OpenCloud) did not
mount within systemd's 90 s after the nightly reboot. As a plain fstab entry
it was required by local-fs.target, so the host dropped to emergency mode:
no sshd, no mesh, reachable only through the provider's console. The next
boot mounted it within seconds - slow provider storage, not a broken disk.

For every path declared here:

- The mount gets `nofail`: local-fs.target only wants it and is no longer
  ordered after it, so the boot does not wait for it at all. sshd, the mesh,
  nginx and everything else not on the volume come up as usual, and the
  mount may take its time (mountTimeout). Only multi-user.target itself
  waits for the start jobs of the units below, so for at most that long.
- Each unit in `units` requires the mount (RequiresMountsFor): it starts only
  once the mount is there, does not start at all if the mount fails, and is
  stopped if the volume is unmounted.
- The tmpfiles rules for paths on the volume (`tmpfiles`) are not in
  /etc/tmpfiles.d, where systemd-tmpfiles-setup would apply them at boot
  whether the volume is mounted or not - on 2026-12-13 it created
  /data/garage, /data/.snapshots and an OpenCloud subvolume on the root
  filesystem, under the mountpoint. A oneshot that requires the mount
  applies them instead, before the units start; a switch that changes the
  rules runs it again.

Whether each path is mounted is a metric, written every minute:


```
nixlab_optional_mount_mounted{mountpoint="/data"} 1
```


and OptionalMountMissing on grammi (hosts/grammi/alerting/hosts-services.nix)
fires while it is 0. Not UnitFailed: a volume whose device never shows up
leaves its mount unit inactive, not failed (tests/optional-mounts.nix), and
a switch clears a failed state while the volume is still missing.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/optional-mounts.nix)

## pinned-releases.nix

Reusable module: how long a newer upstream release of a pinned package has
been waiting. Packages taken from a nixpkgs pin that is bumped by hand
(flake.nix: nixpkgs-stalwart and its siblings) do not move with the nightly
update, and nothing else notices when upstream has moved on - the weekly
version check (pkgs/version-check) only reports it. Sibling of
modules/flake-input-tags.nix, which does the same for flake inputs pinned by
tag, and modules/flake-input-lag.nix, for inputs locked to a branch.


```
services.pinnedReleases.packages.readeck = {
version = config.services.readeck.package.version;
api = "https://codeberg.org/api/v1";   # Forgejo; GitHub by default
repo = "readeck/readeck";
};
```


Every per-service nixpkgs pin (flake input nixpkgs-<name>) needs an entry
named <name> in packages, branches or advisories on some host:
checks.pin-watch (checks/eval.nix) fails otherwise.

The version comes from the evaluated package, so it follows the pin by
itself. A writer of modules/textfile-metrics-lab.nix asks the forge's releases
API (GitHub and Forgejo/Gitea answer alike, one request per package and
run; the GitHub side shared with its siblings in modules/github-api.nix)
and exports


```
<prefix>pinned_newer_release_age_seconds{package,repo,pinned,latest}
```


0 while the pin is the newest stable release, else the age of the oldest
release newer than the pin. The script is modules/pinned-releases.sh.

Two more sources feed `packages` (admin/nixlab#553):

- containers: every pin of modules/container-pins.nix on this host with a
  GitHub `source`, its tag as the version (fromContainerPins);
- OpenTofu providers: the versions in the given .terraform.lock.hcl files,
  upstream at <owner>/terraform-provider-<name> (tofuLockFiles).

For a package that follows a stable nixpkgs branch on purpose (Pocket ID),
upstream is ahead most of a release cycle, so `packages` would fire all the
time. `branches` asks the branch instead: the version line of the package
file at the branch's head (raw.githubusercontent.com, one request) and,
when it is newer, the date of the last commit to that file (one API
request):


```
<prefix>pinned_branch_newer_version_age_seconds{package,repo,ref,pinned,latest}
```


0 while the branch has no newer version than the running one.

Security advisories (admin/nixlab#649): a second writer, pinned-advisories,
asks GitHub for the published security advisories of every package on
GitHub - `packages` (nixpkgs pins, container pins, OpenTofu providers) and
`advisories` - once a day and compares their vulnerable ranges with the
running version (modules/pinned-advisories.py):


```
<prefix>pinned_security_advisory{package,repo,ghsa,severity,pinned,match,acknowledged}
```


An advisory with an entry in acknowledgedAdvisories also carries
{checked,expires,reason}; it counts as acknowledged only until `expires`
(checked + 90 days, or the entry's recheck date, #1511).

1 while the running version is affected. A package of `branches` has the
repository of the branch as its repo (NixOS/nixpkgs), so it names the
project's own in advisoriesRepo. `advisories` holds packages that are not
pinned but public or behind the proxy, checked the same way without the
release-age metric. Advisories that are known and accepted go into
acknowledgedAdvisories, with the reason and the date of the check. Not covered: forges without an
advisory API (Codeberg/Forgejo: readeck), projects that publish no GitHub
advisories, and CVEs without a GHSA id.

**Optionen** (`services.pinnedReleases`):

| Option | Beschreibung |
| --- | --- |
| `packages` | Pinned packages whose newer upstream releases are watched, by name. |
| `branches` | Packages that follow a stable nixpkgs branch on purpose: watched for a newer version on that branch, by name. |
| `advisories` | Packages whose published GitHub security advisories are compared with the running version, by name. Filled from `packages` on GitHub and from `branches` with an advisoriesRepo; add the others here: services that are public or behind the proxy but not pinned (they move with the nightly update, but nixpkgs can be behind a fix). |
| `acknowledgedAdvisories` | Advisories that are known and accepted, by GHSA id. The series stays exported with acknowledged="1" and is left out of the alert PinnedPackageAdvisory, so an old advisory with a range that is wrong or not understood does not fire for good. Every entry needs a reason and the date it was checked: they are the record of the decision. An acknowledgement expires 90 days after that date (or after `recheck`): the advisory then counts as open again until it is checked anew. |
| `fromContainerPins` | Watch this host's container pins (modules/container-pins.nix) with a GitHub source, by their tag. |
| `tofuLockFiles` | OpenTofu lock files whose providers are watched (upstream: <owner>/terraform-provider-<name> on GitHub). |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/pinned-releases.nix)

## planned-reboot-due.nix

`planned-reboot-due`: exit 0 when a planned reboot should happen now, 1
otherwise (modules/planned-reboot.nix). A script of its own so that
tests/planned-reboot.nix can run it without a host.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/planned-reboot-due.nix)

## planned-reboot.nix

Reusable module: a planned reboot on one weekday, and a metric that says
whether a reboot is outstanding (admin/nixlab#708).

A host that only ever switches proves its configuration at the next cold
boot, with everything changed since the last one at once; routes and state
of old generations survive switches (#664). So: reboot once the boot is
older than `minAgeDays`, on `weekday`, within `window`. Reboots after a
new kernel or initrd stay with whoever deploys.

This module reboots nothing itself. `planned-reboot-due` answers whether
now is the moment; the unit that has just switched the host asks it
(git-deploy's modules/auto-upgrade.nix, modules/push-deploy.nix), so a failed or
held upgrade never ends in a reboot.

**Optionen** (`services.plannedReboot`):

| Option | Beschreibung |
| --- | --- |
| `weekday` | Day of the planned reboot; null for none. |
| `minAgeDays` | Only reboot when the last boot is at least this old. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/planned-reboot.nix)

## postgres-collation-metrics.nix

Collation version of every PostgreSQL database, as a metric (#1099).

PostgreSQL records the glibc version a database's text indexes were sorted
with. After a glibc bump (NixOS 26.11: 2.42 -> 2.44) it only warns on
connect, while the indexes may be inconsistent. The alert
PostgresCollationMismatch (hosts/grammi/alerting/hosts-services.nix) reads
this. The fix stays manual: rebuild the affected indexes, then
ALTER DATABASE ... REFRESH COLLATION VERSION.

Active on every host that runs PostgreSQL.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/postgres-collation-metrics.nix)

## postgresql-ensure.nix

A new services.postgresql.ensureDatabases / ensureUsers entry takes effect on
a switch, without a manual restart (admin/nixlab#2003, finding 2). Test:
tests/postgresql-ensure.nix.

Why nixpkgs' own way fails. postgresql-setup.service (a oneshot that runs
the ensure SQL) changes with every new entry, so a switch stops it and
starts it again. The stop job waits for everything bound to
postgresql.target to stop first (Paperless takes seconds). If anything
starts a unit that requires postgresql.target or postgresql-setup in that
time (on ursalia paperless-groups.timer, every minute), that start job
replaces the waiting stop job. postgresql-setup then stays active, the
later start does nothing, and switch-to-configuration does not report the
cancelled job: the database is missing and the app's *-dbsetup unit fails
with `database does not exist` (miniflux, 2026-12-18).

The fix: postgresql-setup is left alone on a switch, and a unit of our own
runs the same script. stopIfChanged = false makes the change one restart
job, which a concurrent start cannot cancel, and switch-to-configuration
finishes the restarts before it starts new units, so the database exists
before an app's *-dbsetup unit runs.

What a switch restarts after this, when an ensure entry changes:
postgresql-ensure.service only. postgresql.service, postgresql.target,
postgresql-setup.service and everything bound to them keep running.
Because postgresql-setup is no longer restarted on a switch, a change to
anything else in it (on ursalia Immich's ExecStartPost with the pgvectors
SQL) would wait for the next boot; the new unit takes over the whole
serviceConfig, ExecStartPost included, so it runs there instead.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/postgresql-ensure.nix)

## postgresql-password-roles.nix

PostgreSQL roles that log in with a password over loopback TCP, the
password from sops. For apps that cannot use the unix socket with peer
auth: the Java apps on grammi (their JDBC driver cannot speak to the
socket), the containers on ursalia. Used by hosts/grammi/postgresql.nix,
hosts/ursalia/bambuddy.nix and hosts/ursalia/healthlog.nix; test:
tests/postgresql-password-roles.nix.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/postgresql-password-roles.nix)

## proxy-backends.nix

The listeners on this host that a NetBird reverse proxy service outside
grammi dials (terraform/netbird/reverse-proxy.tf, admin/nixlab#2426).

A declaration next to the listener: the module that opens the port sets
lab.proxyBackends.<service>.port from the same let binding, so the port is
typed once. lib.proxyBackends (lib/outputs/proxy-backends.nix) collects
every host's entries, `just proxy-backends` writes them to
terraform/netbird/proxy-backends.json, which Tofu reads for the targets'
ports, and the flake check proxy-backends fails while that file is out of
date. That proves the JSON is fresh, not that Tofu applied it: the hosts
deploy by pull, so a merged port change without `just netbird-apply` goes
live in the night and the name answers 502. Run the apply right with the
change.

<service> is the key of the service in reverse-proxy.tf (underscores, as
in proxy-names.json). grammi's own services are not listed here: the proxy
dials them all at Traefik's apps entrypoint (hosts/grammi/proxy-services.json).

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/proxy-backends.nix)

## public-probes-targets.nix

What every public endpoint must answer, and from where it is probed - the
data behind modules/public-probes.nix (the probes on zummi and grammi) and
the PublicProbeMissing series in hosts/grammi/alerting/hosts-services.nix. admin/nixlab#169.

The endpoints come from inventory.json: every endpoint with exposure
"public" of a service that runs on a lab host. A new public endpoint
without an entry in `checks` below stops the evaluation, so nothing goes
public unprobed. Services without hosts (public-docs on GitHub Pages) are
not the lab's to watch.

Endpoints with a port (admin/nixlab#882): the mail listeners. Their check
comes from `portChecks` by port, not from `checks` by service - one
service (stalwart) serves the web UI on 443 and SMTP, submissions and
IMAPS on their own ports. The probe speaks just enough of the protocol to
see the banner and the certificate: SMTP says EHLO, STARTTLS and QUIT and
sends no mail; submissions and IMAPS read the banner over TLS and log out
without logging in.

Each check is probed twice, over IPv4 and over IPv6, without falling back
from one to the other: a broken AAAA record or IPv6 route shows as its own
failure instead of hiding behind a working IPv4.

Port 80 (admin/nixlab#234): it does nothing but redirect to https, for
every name. Probed for every web endpoint the lab serves itself - public
and mesh ones on their own host, proxy ones on the reverse proxy's host -
by name, and once per host and kind of address also with `Host:
localhost` and an unknown name, the two cases that once got a page
instead (modules/web-baseline.nix has the default servers). Mesh names
are probed from grammi, the rest as above. The appliances' own web
interfaces (LuCI, cameras) are probed from ursalia, see applianceProbes.

Public view, not the prober's (admin/nixlab#954): a public name can also
have a NetBird DNS zone that points it at the mesh address
(terraform/netbird/mesh-services.tf, mail.homelab.example), and the probers
are mesh peers. So probes of public and proxy names never resolve the
name themselves: they connect to the public address of the host the name
lands on (lab.publicAddresses, lib/public-addresses.json) and send the
name as Host header and TLS server name. Whether the public DNS points
the name at that address is a probe of its own per name and family
(dnsProbes), asked of the lab's upstream resolvers over DoT
(modules/public-probes.nix). Mesh names still resolve through the
prober's own resolver - inside the mesh that is the answer that counts.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/public-probes-targets.nix)

## public-probes.nix

Reusable module: probe the lab's public endpoints from outside, with
Prometheus' blackbox exporter. admin/nixlab#169.

What is probed and from which host comes from modules/public-probes-targets.nix
(the endpoints in inventory.json); each host probes the ones assigned to it.
The exporter listens on loopback only, and the probes are scraped by this
host's own scraper - vmagent (modules/metrics-shipping.nix) or, on grammi,
VictoriaMetrics itself - as one job, `<host>-public-probes`, with the labels

```
target     the endpoint's name, e.g. short.homelab.example
path       what was requested, e.g. /healthz
ip_family  4 or 6
service    the service id in inventory.json
```

on probe_success, probe_duration_seconds, probe_http_status_code and
probe_ssl_earliest_cert_expiry. Alerts PublicServiceDown,
PublicProbeMissing and ServedCertExpiring in hosts/grammi/alerting/hosts-services.nix,
dashboard Network / Public endpoints.

Local probes (`local`, admin/nixlab#1296): a service that no public probe
can reach, e.g. one behind the reverse proxy's SSO, is asked on its own
host, on loopback, by the same exporter - one job, `<host>-local-probes`,
the same labels (target is the attribute name) and an alert of its own,
LocalProbeDown. It shows whether the service answers, not whether the way
to it works.

Probes of public names connect to the public address from
lab.publicAddresses, not to what this host resolves (admin/nixlab#954,
see modules/public-probes-targets.nix); the public DNS records are
probed on their own, over DoT against the upstream resolvers of
systemd-resolved (services.resolved.settings.Resolve.DNS) - never the
host's stub, which serves NetBird's mesh zones and /etc/hosts.

Heartbeat (optional, `heartbeat.sopsFile`): every 5 minutes, if all of this
host's probes succeed, a ping to an external dead man's switch
(healthchecks.io). The ping asks the exporter directly, not
VictoriaMetrics, and needs neither grammi's alerting nor Home Assistant: a
failing endpoint, a dead exporter or a dead host all end in no ping, and
healthchecks.io notifies on its own channels.

**Optionen** (`services.publicProbes`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: probes of the public endpoints assigned to this host (modules/public-probes-targets.nix) |
| `local` | Services probed on this host over loopback, by the name that becomes the `target` label. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/public-probes.nix)

## push-deploy.nix

Nightly push deploys from this host to hosts that must not pull their own
configuration: built here from this host's checkout of the repo and
switched over SSH. For hosts on hardware or in places others control
(cuckoosegg in the Hackspace, remote-collector at Remote): no deploy key and no
checkout of the repo on them, so no auto-upgrade of their own.

Trust runs one way: this host holds a key for root on each target, never
the other way round - a compromised target gains nothing from this. The
mesh policy must let only this host reach the target's SSH for it.

One unit and timer per target, push-<name>. Each target's key is a sops
file of its own (keyFile, one secret <name>_push_key in it); until that
file exists the target is skipped, so the host evaluates either way.
Written as a reusable module (options, no lab values inside).

**Optionen** (`services.pushDeploy`):

| Option | Beschreibung |
| --- | --- |
| `flake` | Checkout of the flake the targets are built from. |
| `waitForUnit` | Unit whose run is waited out before building, so a target is built from what this host's own upgrade settled on and not from a half-updated flake.lock in the middle of it. null waits for nothing. |
| `rebootDueCommand` | Command run on the target after a switch without a new kernel or initrd: exit 0 reboots it, anything else does not. |
| `targets` | Hosts to build and switch, by their configuration name in the flake. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/push-deploy.nix)

## qemu-guest.nix

The QEMU guest agent on every host in this lab, with its RPC surface cut
down to what the hypervisor legitimately needs.

Why run it at all: the agent is the only way the hypervisor can quiesce our
filesystems before a provider-side snapshot (guest-fsfreeze-*) - without it
every such snapshot is crash-consistent and you find out how well that went
at restore time. It also gives a clean shutdown/reboot from the panel
instead of firing ACPI into the dark, and the IP display there. Costs a few
MB of RSS, which even zummi's 1.8 GiB can spare.

Why filter it: the virtio channel is unauthenticated by design - whoever
sits on the host side is root in the guest. That is no protection against
the hoster itself, who owns our RAM either way. It protects against the
realistic case: someone takes over the provider account and thereby has a
root shell on every host, with no SSH key, past CrowdSec, past the mesh -
and read access to /run/secrets, where sops-nix has already decrypted
everything. guest-exec and guest-file-* ARE that shell; the rest of the list
below is incidental.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/qemu-guest.nix)

## qfeeds-dns.nix

Reusable module: count what a Q-Feeds domain list (modules/qfeeds.nix)
would block in AdGuard Home beyond its current filters, without adding it
as a filter (admin/nixlab#1457, phase 1 of the lab's Q-Feeds plan).


```
qfeeds-dns.timer --> qfeeds-dns.service (textfile writer, sandboxed)
<listDirectory>/<feed>.txt                 the Q-Feeds list (group services.qfeeds.group)
GET <adguardUrl>/control/querylog          answered unfiltered queries since the last run
GET <referenceUrl>                         the reference list (HaGeZi TIF), daily, ETag
--> textfile metrics <prefix>qfeeds_dns_*    counts only
```


The script is modules/qfeeds-dns.py; its header has the rules. Nothing
here changes AdGuard: it reads the query log with an API login (GET only)
and never writes. A query counts when AdGuard answered it unfiltered and
its name or a parent domain is on the list.

Privacy (and the Q-Feeds EULA, modules/qfeeds.nix): no domain, client
name or address in a label, the log or the state - counts per client
group (clientGroups' names) and keyed hashes for the distinct counts.

Metrics, for the row "Threat feeds (Q-Feeds)" of
hosts/grammi/dashboards/security/nginx-security.json:


```
<prefix>qfeeds_dns_would_block_queries_total{group}   unfiltered queries on the list
<prefix>qfeeds_dns_checked_queries_total{group}       unfiltered queries checked
<prefix>qfeeds_dns_would_block_domains{window}        distinct list entries hit, 24h and 7d
<prefix>qfeeds_dns_list_entries                       0: no list (not licensed)
<prefix>qfeeds_dns_overlap_ratio{list}                share of the list the reference covers
<prefix>qfeeds_dns_overlap_entries{list}, reference_entries{list}
<prefix>qfeeds_dns_consecutive_failures, querylog_truncated_total
<prefix>qfeeds_dns_last_success_timestamp_seconds, reference_last_success_timestamp_seconds{list}
<prefix>qfeeds_dns_last_run_timestamp_seconds
```

**Optionen** (`services.qfeedsDns`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: counting what a Q-Feeds domain list would block in AdGuard Home |
| `feed` | The Q-Feeds domain feed to match, a list of services.qfeeds. |
| `adguardUrl` | AdGuard Home's web address, on loopback. |
| `adguardUser` | AdGuard Home login that reads the query log. |
| `adguardPasswordFile` | File with that login's password, read as a systemd credential. |
| `clientGroups` | Client groups for the counts: a name (the metric label) and its networks. Every other client is in defaultGroup. |
| `defaultGroup` | Group of the clients in none of clientGroups. |
| `referenceName` | Name of the reference list in the overlap metrics' label list. |
| `referenceUrl` | The list the static overlap is measured against: adblock rules (\|\|domain^) or plain domains. Best the same URL AdGuard filters with. |
| `referenceInterval` | Seconds between two fetches of the reference list. |
| `interval` | Minutes between two runs. |
| `backfill` | Seconds of query log the first run (and the first after the list came back) reads; later runs continue where the last one ended. |
| `maxEntries` | Query log entries read in one run at most; the older rest of a longer gap is skipped and counted (querylog_truncated_total). |
| `pageSize` | Query log entries per API request; another one only for tests. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/qfeeds-dns.nix)

## qfeeds.nix

Reusable module: fetch the Q-Feeds threat-intelligence feeds
(https://qfeeds.com, admin/nixlab#1455), for any licence tier, and keep
the last good list of each. Phase 1 of the lab's Q-Feeds plan: count
only - nothing here blocks traffic or DNS.


```
qfeeds-fetch.timer --> qfeeds-fetch.service (textfile writer, sandboxed)
GET <apiUrl>/licenses.php            feeds[]: feed_type, type, licensed, next_update
GET <apiUrl>/api?feed_type=<feed>    one entry per line, each licensed feed when due
--> <listDirectory>/<feed>.txt         the last good list, replaced atomically
--> textfile metrics <prefix>qfeeds_*  entries, licensed, last success, HTTP status, next_update
```


The script is modules/qfeeds-fetch.py; its header has the rules: at most
one poll every 20 minutes (Q-Feeds' rule) whatever the timer says, a
feed fetched only once its next_update has passed, every line validated,
a list refused when it is empty or shrinks by more than maxShrink, and
the last good list kept on any error.

The key: Authorization: Bearer, from apiKeyFile as a systemd credential.
Never the api_token= URL parameter, never argv, the log, the metrics or
the store. Tests use a fake key and a stub server (tests/qfeeds.nix).

Licence (EULA, https://qfeeds.com/enduser-license-agreement-eula/):
internal use only, no redistribution. So the lists stay readable by the
writer's user and group only (0750/0640), nothing of their content is
logged, and whatever serves them (listDirectory, group) must stay inside
the lab.

Metrics, for the alerts in hosts/grammi/alerting/security.nix and the
row "Threat feeds (Q-Feeds)" of hosts/grammi/dashboards/security/nginx-security.json:


```
<prefix>qfeeds_feed_entries{feed}                       entries in the current list
<prefix>qfeeds_feed_licensed{feed,type}                 1/0 from licenses.php
<prefix>qfeeds_feed_last_success_timestamp_seconds{feed}
<prefix>qfeeds_feed_next_update_timestamp_seconds{feed}
<prefix>qfeeds_last_success_timestamp_seconds           last poll that got through
<prefix>qfeeds_last_poll_timestamp_seconds
<prefix>qfeeds_last_http_status                         200, the error's status, 0 = no answer
<prefix>qfeeds_consecutive_failures
<prefix>qfeeds_list_max_age_seconds                     maxListAge, for QfeedsListStale
<prefix>qfeeds_last_run_timestamp_seconds
```


A failed poll is not a failed unit (UnitFailed would fire on the first
one): it counts in consecutive_failures, and QfeedsFetchFailing fires
after more than two in a row.

**Optionen** (`services.qfeeds`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: fetching the Q-Feeds threat-intelligence feeds |
| `apiKeyFile` | File with the Q-Feeds API key, read as a systemd credential. |
| `apiUrl` | Base URL of the Q-Feeds API; another one only for tests. |
| `interval` | Minutes between two runs of the timer. Q-Feeds allows a poll every 20 minutes at most; the script enforces that by itself, and a timer of exactly 20 would skip every other run on the second it starts early. |
| `query` | Extra parameters of every feed request (Q-Feeds knows diff, ipv6 and limit). Never the key: that goes in the header only. |
| `maxShrink` | A new list with fewer than (1 - maxShrink) times the last good list's entries is refused and the old one kept. To accept a list that shrank on purpose (a smaller tier), remove the old list file. |
| `maxListAge` | Seconds after the last accepted fetch of a licensed feed when QfeedsListStale fires on grammi; exported as a metric so the rule needs no copy of it. The Community tier updates less often and needs more (36 h). |
| `listDirectory` | Where the lists are, one <feed_type>.txt each, mode 0640. |
| `group` | Group that may read the lists; add a server's user to it to serve them. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/qfeeds.nix)

## restic-data.nix

Backs up a home host's whole data disk to Garage on aldrin, via restic
(modules/restic-lab.nix). The same job on tummi and ursalia, next to
whatever else the host backs up.

Its own bucket and key instead of a path in the host's existing repository:
data disks are measured in terabytes, and a nightly job for Paperless should
not wait for their prune and check, or share their retention.

Consistency: restic reads a read-only btrfs snapshot. It has to live on the
data disk itself (a snapshot cannot cross filesystems), and restic does not
descend from it into itself because a snapshot leaves nested subvolumes out.
If the disk is not mounted, /data is a plain directory on the root volume,
`btrfs subvolume snapshot` refuses it and the run fails - it cannot store an
empty disk as a backup.

Bandwidth: no --limit-upload, SQM cake on gruffi shapes uploads per host and
measured all of them passing through it (nixlab#180).

Verification (restic-verified, input nixos-restic-verified), different from the other jobs:

- minPercent 1: on a box for sorting files, moving a disk image away is
  normal. With the default every later run would fail, because the verified
  size it compares against only moves on a verified run.
- checkSubset 1%: 5% of 3 TB would be 150 GB through the home line each Sunday.

No restic exporter: the NixOS module runs one per host, and ursalia's watches
its Paperless repository. The verified metrics and the receiving side
(hosts/aldrin/s3-upload-metrics.nix) cover these jobs, see the alerts in
hosts/grammi/alerting/backups.nix.

Setting up a host:

```
enable it; the job declares its bucket in lab.garageBuckets
(modules/restic-lab.nix)
just host-roles, then just garage-apply (bucket and key) and deploy
aldrin first (CrowdSec whitelist, upload metrics)
just data-backup-secrets <host>
deploy the host, then once: restic-data init
```


Restoring: paths carry the snapshot's prefix. Use the snapshot ID from
nixlab_backup_verified_snapshot_info rather than `latest`, and --sparse so that
the holes of a sparse disk image stay holes:

```
restic-data restore <id> --sparse --target /root/restore --include /data/.restic-snapshot/<path>
```

**Optionen** (`services.resticData`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: the restic backup of the data disk to Garage on aldrin |
| `secretsFile` | sops file from `just data-backup-secrets <host>`. |
| `snapshotName` | Name of the snapshot below the data disk's mount point, for a host's Samba share to hide. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/restic-data.nix)

## restic-lab.nix

The lab's part of the restic jobs (#318): restic-s3 and restic-s3-sops from
the input restic-verified (github.com/tioan/nixos-restic-verified, #327) are
reusable and hold no lab values, this file fills them in for the lab. Like
the WAF (input crowdsec-waf) next to modules/waf-lab.nix.

- target: Garage on aldrin, the endpoint from inventory.json
  (lab.s3.endpoint, profiles/lab-s3.nix), region `garage`
- secrets: `hostSecrets` keeps the names from before restic-s3,
  one set per host (restic_password, garage_backup_key_id,
  garage_backup_secret_key, template restic-s3-env); every Garage job
  except the data jobs of modules/restic-data.nix uses them
- metrics: restic-verified writes into the textfile directory
  of modules/textfile-metrics.nix, with its prefix, so the alerts in
  hosts/grammi/alerting/backups.nix read the same series as always
- exporter: dual stack on loopback through modules/loopback-v6-proxy.nix,
  registered with modules/metrics-shipping.nix where that is enabled; a
  host that scrapes itself (grammi) registers it on its own

Retries: restic-verified's default retryAt (05:15, 07:15) lies
after the upgrade/reboot window at 04:00 (modules/deploy.nix).

Setting up a job: its bucket goes into lab.garageBuckets on its own (below),
`just host-roles`, then `just garage-apply` creates bucket and key
(terraform/garage/buckets.tf); the secrets into the job's sops file, deploy
(aldrin too: CrowdSec whitelist and upload metrics), then once
`restic-<job> init`.
The exporter's read-only key: terraform/garage/restic-exporter.tf, derived
from exporter.ownKey through lib/host-roles.json (`just host-roles`, then
`just garage-apply`), into sops with `just restic-exporter-secrets` (#312).

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/restic-lab.nix)

## restic-sqlite-steps.nix

The prepare/cleanup steps of modules/restic-sqlite.nix, on their own so
tests/restic-sqlite.nix can run them without a restic job.


```
databases: { <name> = "/path/to/file.db"; ... }
dir:       where the copies go, <dir>/<name>/<file name of the database>
```


prepare: a consistent copy of each database with SQLite's online backup
(.backup), safe while the service writes - WAL mode included - and checked
with PRAGMA quick_check; a missing database or a bad copy fails the step,
so the backup run fails instead of saving a broken copy. Runs as root, so
a -wal/-shm file sqlite3 had to create gets the database's owner back -
otherwise a service that opens its database later could not.
cleanup: removes the copies.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/restic-sqlite-steps.nix)

## restic-sqlite.nix

Reusable module: SQLite databases a restic job backs up as consistent
copies instead of the live files.


```
services.resticS3.jobs.aldrin.sqlite.readeck = "/var/lib/readeck/data/db.sqlite3";
```


Before the job reads, each database is copied with SQLite's online backup
into the job's runtime directory, /run/restic-backups-<job>/<name>/<file>,
which joins the job's paths; afterwards the copies are removed. A copy of
the live file - in a btrfs snapshot or not - can miss what is still in the
-wal file or catch a write halfway; .backup cannot. The steps are
modules/restic-sqlite-steps.nix, tested by tests/restic-sqlite.nix.

Restoring: take <name>/<file> from the snapshot, stop the service, put it
in place of the database, remove a stale -wal/-shm next to it, give it the
service's owner, start the service.

The service's other files (attachments, assets) stay the job's own `paths`;
the live database among them does no harm but is not the one to restore.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/restic-sqlite.nix)

## samba-mesh.nix

Samba for the NetBird mesh: the lab's SMB policy (SMB3 only, macOS
friendly, no guests, no NetBIOS, mesh clients only) and the passwords of
the Samba-only accounts from sops. Shares, the accounts themselves and
their file permissions stay with the host - ursalia's Paperless consume
share (hosts/ursalia/samba.nix), tummi's /data. Taken out of
hosts/ursalia/samba.nix when tummi got a share (2026-11-01).

Accounts are Samba-only (no shell, no login, no home); SMB authenticates
with NTLMv2 against a password hash, which Pocket ID (passkeys, no LDAP)
cannot serve. Their passwords: smb_password_<user> in the host's default
sops file, entered with `just secrets <host>`.

Reachable over the NetBird mesh only: smbd listens everywhere, the firewall
admits 445 only on the trusted nb-mesh (openFirewall stays off, the LAN
side has no 445), and "hosts allow" limits clients to the mesh. A host
may admit single LAN clients (extraClients) and open 445 for them itself.

**Optionen** (`services.sambaMesh`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: Samba for the NetBird mesh |
| `users` | Samba-only accounts whose SMB password is set from sops (smb_password_<user>) on every boot and switch. The system users themselves are declared by the host. |
| `minProtocol` | "server min protocol". Samba reads "SMB3" as SMB3_11 (3.1.1), so a client that offers only 3.0.2 gets STATUS_NOT_SUPPORTED at NEGOTIATE; "SMB3_02" admits 3.0.2 and everything newer. |
| `encrypt` | Global "server smb encrypt". "desired" still encrypts every client that can, and lets one that cannot in unencrypted (but signed, see "server signing"). A share cannot lower the global value, and the server refuses a non-encrypting client already at NEGOTIATE under "required". |
| `extraClients` | Clients outside the mesh admitted in "hosts allow", such as a scanner that speaks IPv4 on the LAN only. The host opens port 445 for them in its own firewall; this option does not. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/samba-mesh.nix)

## scan-inbox.nix

Reusable module: a scanner inbox that people sort by hand (nixlab#2200).

A document scanner can only write one file per batch into a network
folder. With a stack of receipts in the feeder that is one PDF of all of
them. This module turns such batches into one PDF per sheet and lets
people file each one with a drag:


```
scanDirs.<name>.path    the scanner's account writes its batches here, one
folder per kind of scan: a batch does not say
whether it was scanned on one side or on both, so
the folder does (pagesPerSheet)
reviewDir               scan-inbox (pkgs/scan-inbox) puts one PDF per
sheet here: blank sides dropped, pages upright
reviewDir/<drop box>    people move a PDF into one; scan-inbox copies it
into the box's target and removes it
```


The folders are meant to sit in a file share; the share itself is the
host's business. Rights, as POSIX ACLs:

- a scan folder: the scanWriters and the service, nobody else. People never
  see a half-written batch, and the scanner's account reads nothing but its
  own batches.
- reviewDir: the reviewers and the service, read and write.
- a drop box: every reviewer may open it and put files in, but a file
  that is created in it (copied in from outside) is readable only for its
  creator, the box's `owners` and the service. A share that hides what a
  user cannot read (Samba: hide unreadable) then shows the other
  reviewers an empty box. A file moved in from reviewDir keeps the rights
  it had there, for the seconds until it is collected. A box nobody else
  may even open would be hidden as a whole by such a share
  (tests/scan-inbox.nix shows both).

The target gets a new file, owned by the service: what the file was
allowed in the drop box does not travel with it. `supplementaryGroups` is
how the service may write there.

A split batch is kept in /var/lib/scan-inbox/processed for `keepDays`,
because dropping a blank side is the one step that loses something; a
batch that cannot be read lands in /var/lib/scan-inbox/failed. Both are
readable for the service and root only.

People with write access to reviewDir can delete or rename a drop box.
The service then stops with an error and its restart puts the folders and
their rights back (ExecStartPre runs the tmpfiles rules below).

Metrics (pkgs/scan-inbox/README.md), written to the textfile collector:
<prefix>scan_inbox_*; ScanInboxFailed on grammi
(hosts/grammi/alerting/hosts-services.nix) fires on a failed batch.

**Optionen** (`services.scanInbox`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: the scanner inbox |
| `package` | The scan-inbox package. |
| `user` | User the service runs as; created here. |
| `group` | Group of the service and of everything in its folders. |
| `scanDirs` | The folders the scanner writes its batches into, by a name of your choice. |
| `reviewDir` | Where the sheets wait for people. Its parent must exist. |
| `scanWriters` | Users that may write into the scanDirs: the scanner's accounts. |
| `reviewers` | Users that read and sort reviewDir. |
| `dropBoxes` | Folders in reviewDir whose files are handed on, by folder name. |
| `supplementaryGroups` | Groups that let the service write into the drop boxes' targets. |
| `keepDays` | How long a split batch is kept as it was scanned; 0 removes it at once. |
| `blankPercent` | A side with less than this share of dark pixels (percent) is blank. |
| `rotateConfidence` | Turn a side only if Tesseract's orientation confidence is at least this; the scale of Paperless' PAPERLESS_OCR_ROTATE_PAGES_THRESHOLD. |
| `settleSeconds` | A file that changed more recently is still being written. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/scan-inbox.nix)

## sops-age-pq.nix

A post-quantum age identity for sops-nix (admin/nixlab#857, step 3).

sops-nix normally derives the host's age key from its ed25519 SSH host key
(ssh-to-age). That is an X25519 key with no post-quantum path, and the
ciphertext sits in a Git repository for years (harvest now, decrypt
later). This module gives the host a hybrid ML-KEM-768 + X25519 identity
(`age-keygen -pq`, age >= 1.3) and hands it to sops-nix as
sops.age.keyFile. sops-install-secrets reads it next to any SSH-derived
keys still configured; set sops.age.sshKeyPaths = [ ] to use it alone
(the lab does since #950, profiles/common.nix).

The key is made on the host itself, at activation, before sops-nix
installs the secrets - it never leaves the host (back it up with the
host's other state). Next to it the public recipient (keyFile + ".pub",
world-readable) for the admin to collect into .sops.yaml. An existing key
is never replaced: a key placed there before the first activation (a new
host whose recipient has to be known before its install) is kept.

NixOS and nix-darwin alike: the activation hook differs, see `activation`.

**Optionen** (`services.sopsAgePq`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: a post-quantum (ML-KEM-768 + X25519) age identity for sops-nix |
| `keyFile` | Where the host's post-quantum age identity lives; sops-nix gets it as sops.age.keyFile. The public recipient goes next to it, with ".pub" appended. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/sops-age-pq.nix)

## ssh-user-ca.nix

SSH user certificates for the agent (admin/nixlab#1962, spec #1960): the
hosts trust the lab's user CA and accept two principals from it.

```
agent-read          -> user `agent`, forced command lab-agent-read: a fixed
list of read-only questions (version, failed, active,
journal, metrics), every one logged.
agent-root@<host>   -> root, forced command lab-agent-root: logs one JSON
line per command (key ID, serial, command line),
then runs it as a normal ssh command would, so
nix copy, nixos-rebuild --target-host and just try
keep working. A principal names one host, so a root
certificate for another host is refused here.
```

Off while `keyFiles` is empty: nothing in sshd changes then. The per-host
keys (authorized_keys.d) are not touched either way; root still logs in
only on the mesh address (modules/ssh.nix).

**Optionen** (`lab.ssh.userCA`):

| Option | Beschreibung |
| --- | --- |
| `keyFiles` | Public keys of the lab's SSH user CA, one file each (a second CA line lets a CA be replaced without a gap). Empty: no certificate is accepted and sshd stays as it was. Rollout is a separate step (admin/nixlab#1960); wiring the real key belongs there. |
| `maxValiditySeconds` | Longest certificate validity (end minus start) the wrappers accept; a certificate valid longer, or forever, is refused and the refusal logged. sshd has no such limit, so this is enforced after login, in both forced commands (admin/nixlab#1962, review point 3). The 30-minute certificates of the signing routine are well inside. |
| `readJournalUnits` | Units whose journal the read principal may fetch (exact names, no patterns). Allowlist, as for the agent gate: add a unit only after checking that its log holds no secrets. |
| `readMetrics` | Metric names the read principal may ask for with `metrics <name>` (exact names, no patterns, no arguments beyond the name). The answer is every series of that name from this host's own node_exporter on loopback. Allowlist: add a name only after checking that neither the name nor its labels carry secrets. |
| `metricsPort` | Loopback port of the node_exporter that `metrics <name>` reads. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/ssh-user-ca.nix)

## ssh.nix

Shared sshd policy. The authorized keys themselves stay per host - each host
has its own keypair on purpose - so this module only defines *who may log in
from where*, never *with which key*.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/ssh.nix)

## stalwart-dynamic-allow.nix

Reusable module: exempt a client whose address is dynamic but tracked by a
DNS name (a dyndns name for a home line) from Stalwart's automatic bans.
admin/nixlab#1019; the CrowdSec side is modules/crowdsec-dynamic-allow.nix.

Stalwart's AllowedIp takes fixed addresses and networks only (feature idea
for names: support.stalw.art/t/2768). An allowed address is never banned
(failed logins, RCPT abuse, loitering, scanner paths) and is not blocked
by an existing BlockedIp either: is_ip_blocked() asks is_ip_allowed()
first (crates/common/src/network/security.rs, Stalwart 1.2). It also skips
the spam filter's checks of the client address.

So a timer resolves the name and keeps the AllowedIp entries that carry
this module's reason in sync (modules/stalwart-dynamic-allow.py): the A
record widened to ipv4PrefixLength, the AAAA to ipv6PrefixLength (the
line's delegated prefix: every device behind it has its own address).
Each entry expires after `lifetime` and the run extends it when less than
half is left, so a name that stops resolving, or a timer that stops,
ends the exemption by itself. Stalwart reads AllowedIp, expiry included,
only when it builds its settings - at start and on the ReloadSettings
action, not on a write (crates/common/src/cache/reload.rs,
crates/jmap/src/registry/mapping/action.rs) - so a run that changed
anything asks for that reload, and the entries are not rewritten on every
run. Other AllowedIp entries are never touched.

Metrics (textfile writer): addresses resolved and entries in force per
family, the time of the last successful run.

**Optionen** (`services.stalwartDynamicAllow`):

| Option | Beschreibung |
| --- | --- |
| `name` | DNS name whose A/AAAA records Stalwart never bans. null: no exemption. |
| `reason` | The `reason` of the AllowedIp entries this module owns; entries with another reason are left alone. Changing it orphans the old entries until they expire. |
| `ipv4PrefixLength` | Prefix length the A record is widened to. |
| `ipv6PrefixLength` | Prefix length the AAAA record is widened to: the delegated prefix of the line. |
| `lifetime` | Seconds an entry stays in force without a successful run. The run extends it once less than half is left. |
| `url` | Stalwart's HTTP endpoint for stalwart-cli, reachable over loopback. |
| `apiKeyFile` | File with an API key, passed as a systemd credential; used instead of `user` and `passwordFile`. It needs the permissions `authenticate`, `sysAllowedIp{Get,Query,Create,Update,Destroy}`, `sysActionCreate` and `actionReloadSettings`. |
| `user` | Stalwart user allowed to manage AllowedIp (basic auth). |
| `passwordFile` | File with that user's password, passed as a systemd credential. |
| `package` | stalwart-cli matching the server. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/stalwart-dynamic-allow.nix)

## syslog-ingest.nix

Reusable module: a syslog input over TLS for this host's VictoriaLogs
(services.victorialogs), for a device that can send syslog but cannot run a
log shipper. RFC 5424 or RFC 3164 over TCP (RFC 5425 octet counting or line
breaks), TLS 1.3 only, IPv4 and IPv6. No UDP, no clear text.

Syslog has no authentication: whoever reaches the port can write, under any
name in the message. So the listener names the sender itself - `host` on
every line comes from here, the message's own name stays in `hostname`, the
address in `remote_ip` - and the module opens no firewall port. Reach it
through an interface the firewall trusts (a VPN), and let that network's
rules admit only the one sender. A second sender wants a listener of its
own.

The certificate is handed in as credentials (VictoriaLogs runs with
DynamicUser and cannot read /var/lib/acme), so a renewed one needs a
restart: add victorialogs.service to the certificate's reloadServices.

**Optionen** (`services.syslogIngest`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: a syslog input over TLS for this host's VictoriaLogs |
| `port` | TCP port of the listener (RFC 5425's by default). |
| `host` | `host` field of every line, whatever the message calls itself. |
| `certFile` | Certificate chain the sender verifies. |
| `keyFile` | Its private key. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/syslog-ingest.nix)

## telemetry-ingest.nix

Reusable module: vmauth as the one way in for metrics and logs from other
hosts, in front of a VictoriaMetrics and a VictoriaLogs that listen on
loopback only. Every sender is a user of its own (basic auth) and may
reach only the write paths it needs:


```
/api/v1/write    -> VictoriaMetrics (vmagent's remote write)
/insert/jsonline -> VictoriaLogs    (Vector's http sink)
/api/v1/query    -> VictoriaMetrics (only for users with query = true)
/api/v1/import/prometheus -> VictoriaMetrics (only for users with
textfile = true: a laptop pushing a textfile)
/opentelemetry/v1/metrics -> VictoriaMetrics (only for users with
otlp = true: an OpenTelemetry Collector pushing
OTLP metrics, protobuf over HTTP)
```


Everything else - other query APIs, vmui, delete_series, /metrics, /flags -
is answered by vmauth itself with 400 (no route) or 401 (no or wrong
credentials); its own internal endpoints listen on loopback only.

forceHost puts the sender's identity on everything it writes: extra_label
for VictoriaMetrics, extra_fields for VictoriaLogs. For logs the stream
fields are fixed here as well (logStreamFields): without them a sender
could send its own `_stream` field and keep a forged `host` in the stream
identity while only the plain field is replaced. vmauth's own query
arguments come first and VictoriaLogs reads the first, so a sender's
_stream_fields or extra_fields are ignored. All checked against VM
1.156.0 / VL 1.52.1 on 2026-11-15. Leave forceHost null only for a sender
that legitimately writes for other hosts (a scraper for devices that
cannot ship themselves); it keeps its own stream fields.

TLS (tls.listenAddress, nixlab#857): a second listener with TLS 1.3 only,
so the key exchange is the hybrid X25519MLKEM768 that Go offers by default
(Go >= 1.24; checked with vmauth 1.157.0 / Go 1.26: `openssl s_client
-groups X25519MLKEM768` negotiates it, TLS 1.2 is refused). The mesh
itself is WireGuard, X25519 only - without TLS, recorded traffic (every
host's journal, the senders' passwords) could be decrypted later.
Both listeners can run side by side while the senders move over;
vm_tcplistener_accepts_total{addr=...} shows who still uses the plain one.
The certificate is handed in as a credential (DynamicUser cannot read
/var/lib/acme), so a renewed one needs a restart: reloadServices on the
certificate.

The internal listener (internalListenAddress) follows the first entry of
vmauth's -tls flags (lib/httpserver/httpserver.go in VictoriaMetrics
1.157.0: Serve() reads -tls by index, and the internal listener is a
separate Serve() call, so its index is 0). With TLS only it speaks TLS
as well, with the same certificate - internalScheme says which, for
whoever scrapes it.

Passwords come from environmentFile, one variable per user
(envName below); vmauth replaces %{VAR} in its config with them, so
the config in the store holds no secret.

**Optionen** (`services.telemetryIngest`):

| Option | Beschreibung |
| --- | --- |
| `enable` | Enable: vmauth as the authenticated ingest endpoint for VictoriaMetrics and VictoriaLogs |
| `listenAddress` | Where vmauth accepts senders over plain HTTP (vmauth's default port); null for TLS only (tls.listenAddress). |
| `internalListenAddress` | vmauth's own /metrics, /health and /-/reload. Kept off listenAddress so senders cannot reach them. |
| `internalScheme` | What internalListenAddress speaks: vmauth gives it the first listener's TLS setting, so with TLS only it is HTTPS with the certificate of tls.certFile. A scraper has to verify that against the certificate's name, not the loopback address. |
| `metricsUrl` | VictoriaMetrics to forward to. |
| `logsUrl` | VictoriaLogs to forward to. |
| `logStreamFields` | VictoriaLogs stream fields forced for users with forceHost - the ones the senders use themselves (modules/log-shipping.nix). |
| `environmentFile` | KEY=VALUE file with one password per user, named TELEMETRY_<USER> (upper case, dashes as underscores). Read by systemd, so it may be root-only (a sops template). |
| `envName` | User name -> its variable in environmentFile, for whoever writes that file. |
| `users` | One entry per sender; the name is the basic-auth user name. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/telemetry-ingest.nix)

## telemetry-sender.nix

This lab's senders of metrics and logs: once hosts/<host>/telemetry.yaml
exists (`just telemetry-credentials`), vmagent and Vector ship to grammi's
vmauth (hosts/grammi/telemetry-ingest.nix, nixlab#15; HTTPS since #857) as the user
named after this host, instead of to VictoriaMetrics/-Logs directly.
Without the file nothing changes.

The password comes from sops; a host without sops of its own (the gw-remote
container, whose secrets aldrin mounts in) sets fromSops = false and
passwordFile instead.

**Optionen** (`services.telemetrySender`):

| Option | Beschreibung |
| --- | --- |
| `url` | grammi's ingest endpoint (vmauth). |
| `fromSops` | Take the password from hosts/<host>/telemetry.yaml via sops. |
| `passwordFile` | This host's ingest password; null keeps shipping without one, to the old ports. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/telemetry-sender.nix)

## textfile-metrics-lab.nix

The lab side of the textfile-metrics collection, the input
textfile-metrics (github.com/tioan/nixos-textfile-metrics, #327, item 3):
the sandbox profile, the textfile collector with its sandboxed writers, the
state-metrics jobs and the single writers. Every module that writes
textfile metrics or uses the sandbox profile imports this file, so the
lab's prefix is set wherever the options exist.

The lab's own metrics keep the prefix nixlab_, which the alert rules on
grammi (hosts/grammi/alerting/) and the dashboards read.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/textfile-metrics-lab.nix)

## waf-lab.nix

The lab's glue for the AppSec WAF (services.crowdsecWaf, our public flake
admin/nixos-crowdsec-waf, input crowdsec-waf): its names and packages, and
where the bouncer key lives. The WAF module itself takes the key as a
runtime path and knows nothing of sops or this repository's layout
(admin/nixlab#327, item 9).

`just waf-key <host>` registers the bouncer with the host's LAPI and writes
its key to hosts/<host>/waf.yaml (sops): crowdsec_nginx_bouncer_api_key on
an nginx host, crowdsec_traefik_bouncer_api_key on a Traefik host. Until
that file exists the AppSec engine runs, but no proxy asks it.

The Traefik plugin judges the client by X-Forwarded-For only when the peer
is the mesh: the NetBird reverse proxy reaches Traefik's apps entrypoint
from there (hosts/grammi/traefik.nix).

Plus the metrics for "AppSec unreachable" and "AppSec refuses the key": a
textfile writer (modules/textfile-metrics-lab.nix) runs the WAF module's probe
once a minute with the bouncer's key. Both bouncers fail open
(services.crowdsecWaf.failOpen), so without it an AppSec that is down would only
show as a WAF that never blocks. The alerts are WafAppsecDown and
WafAppsecProbeFailed (also for a missing key) in
hosts/grammi/alerting/security.nix.

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/waf-lab.nix)

## web-baseline.nix

What every web front of the lab does the same way: security headers, a
default server for names nobody serves, and the shape of a vhost.
admin/nixlab#308, #12, #234 and #319; docs: docs/site/*/explanation/
web-baseline.md.

Security headers (option lab.web.securityHeaders). The values are kept
once here; nginx renders them below, Traefik on grammi reads the same
attribute set (hosts/grammi/netbird.nix).

- nginx sets them at the http level, so every server and location
  inherits them - the vhosts of this module, the docs site, the proxy
  listeners and whatever comes next.
- A header the application sends itself wins: each one goes through a map
  on $upstream_http_<name>, and an empty value makes add_header skip it.
  OpenCloud's, paperless' and HealthLog's own (stricter) values stay as
  they are, without a second copy next to them.
- `always`, so the 503 maintenance page and nginx's own errors carry them
  too.
- nginx's add_header inheritance: a level that has an add_header of its
  own inherits none from above. Such a location has to repeat them
  (lab.web.nginx.headers); evaluation fails otherwise.

Default servers (#12, #234 decision 4a). A request for a name no vhost
serves used to land in the first vhost on that address - pocket-id on
zummi, OpenCloud on aldrin, with a 200. Now:

- 443: the TLS handshake is refused for an unknown or missing SNI
  (ssl_reject_handshake, no certificate needed); a known SNI with an
  unknown Host header is closed without an answer (444).
- 80: every Host is redirected to https://$host - port 80 does nothing
  else, whatever the name. What #234's port-80 probes check.

The vhost helper (option lab.vhosts) for the recurring shape: certificate
by DNS-01, forceSSL, proxy to a loopback port, websockets, mesh-only
allow/deny, maintenance and WAF registration. Or, with proxyListener, the
listener a NetBird reverse proxy service points at. Anything else of the
vhost goes into `nginx`, merged into services.nginx.virtualHosts as it is.

Proxy listeners speak TLS 1.3 (option lab.web.proxyTls, nixlab#857): the
mesh is WireGuard with X25519 only, so without TLS recorded traffic
between the NetBird proxy and its targets - documents, photos, session
cookies - could be decrypted later. nginx (OpenSSL >= 3.5) and the proxy
(Go >= 1.24) agree on X25519MLKEM768 by default. The certificate is
self-signed, one per host: for a peer target the proxy dials the peer's
mesh IP without SNI (NetBird 0.83: replaceHostByLookup in
management/internals/modules/reverseproxy/service/manager/manager.go) and
has no option to name the certificate it should expect, so it cannot
verify one anyway - the targets run with skip_tls_verify
(terraform/netbird/reverse-proxy.tf). Who is at the other end WireGuard
already ensures; TLS adds only the hybrid key exchange. Once NetBird can
verify a target by name (netbirdio/netbird discussion #7911), a DNS-01
certificate for the host's mesh name can take its place.

**Optionen** (`lab.web`):

| Option | Beschreibung |
| --- | --- |
| `securityHeaders` | Response headers every web front adds unless the application sent them itself. |

[Quelltext](https://github.com/tioan/nixlab-docs/blob/main/modules/web-baseline.nix)
