# Webmail plugins (Bulwark)

Bulwark on sunni runs seven plugins (admin/nixlab#1169, #1287). They are declared in `hosts/sunni/webmail.nix` (`services.bulwark.plugins`), never in Bulwark's admin dashboard, which is off. Changes go through Nix and a deploy.

## What runs

| Plugin | What it does here |
| --- | --- |
| spam-score | shows Stalwart's score and headers of a message. The verdict is not reliable: the plugin expects SpamAssassin headers, Stalwart writes `X-Spam-Score: ham\|spam, score=…` |
| send-checks | warns before sending when the text has an IBAN, a card number, a keyword or a pattern, or an attachment of a blocked type. Only warns, never blocks |
| reply-all-guardrail | asks before a reply-all to more than 5 recipients. Forced on (`forceEnabled`), the users' own threshold cannot go above 5 |
| calendar-agenda | agenda widget |
| timezones | time zones next to the clock; settings are per user |
| paperless | search, preview and upload to Paperless on ursalia |
| snooze | puts a message aside until a date (folder `Wiedervorlage`, keyword `snooze-…`); the job on sunni brings it back, see [Snooze mail](mail-snooze.md). The lab's own plugin from `admin/bulwark-snooze`, built in `hosts/sunni/webmail.nix`, not in the hotfix file |

Not wanted, on purpose: external-recipient-warning, nextcloud, gravatar, ai-assistant, translate, languagetool, block-domain, quarantine-release, impersonation-notice, mail-memory, birthdays. PGP and S/MIME need their own sandbox subdomain and are tracked apart.

## How it is built

- Packages and the module come from NixOS/nixpkgs#574920 (open), as a hotfix until it is in the channel: `modules/hotfixes/bulwark-plugins.nix` (the six plugins) and `modules/bulwark-plugins-module.nix` (a copy of the PR's module, switched in with `disabledModules`). A warning at evaluation tells when `pkgs.bulwark-plugins` no longer carries the lab marker: then remove the copy and its `disabledModules` line.
- Two changes against the PR: the signing key is passed as a systemd credential (the service is a DynamicUser and cannot read the sops file), and the plugin registry is built with `jq` instead of `importJSON` (import from derivation breaks evaluation on the Macs).
- Plugin settings become `plugin-config/<name>.json` in the Nix store. **No secrets there.**
- Every plugin bundle is signed at start (`preStart`) with the Ed25519 key `bulwark_plugin_signing_key` from `hosts/sunni/bulwark.yaml`.
- The browser loads bundles and settings from `/api/admin/plugins/<id>/bundle` and `…/config`. nginx opens exactly these two paths, GET and HEAD only; the rest of `/api/admin` stays 404.
- "Outside the organisation" for send-checks: the domains of `lib/mail.nix` (`policies.organisation.externalMail.domains`, derived) plus the domains of the user's own addresses. The sender label and recipient warning of Bulwark stay off.

## Add or remove a plugin

1. Add or remove the entry in `services.bulwark.plugins` (`{ package = pkgs.bulwark-plugins.<name>; config = { … }; }`). New plugins also need a recipe in the hotfix file until nixpkgs has it.
2. `just try sunni`, check in the browser, `just merge <branch>`, deploy from `main`.
3. A deploy restarts `bulwark.service`: all webmail accounts sign in again.

## Paperless

The plugin talks to the `dokumente.*` mesh name of ursalia through Bulwark's server-side proxy.

- The proxy refuses private addresses; the origin is allowed by name (`PLUGIN_PROXY_PRIVATE_ORIGINS`, taken from `lib/host-roles.json`). The path sunni to ursalia is covered by the `servers-to-servers` policy (TCP 443).
- ursalia buffers uploads on `= /api/documents/post_document/` (`proxy_request_buffering on`): the proxy streams chunked bodies, which Django would read as empty ("No file was submitted").
- **Each user connects their own API token** in Bulwark's settings. It is not in the repo. The token is stored encrypted with the session secret, which rotates monthly: **enter it again after every rotation.** After a restore of sunni's state it must be entered again as well; `/var/lib/bulwark/` is not in the backup.
- The Paperless user behind the token is no superuser and needs: UI settings view; documents view and add; tags, correspondents, document types, storage paths view; tasks view.

## Rotate the signing key

1. Make a key: `openssl genpkey -algorithm ed25519`, written into `hosts/sunni/bulwark.yaml` with `scripts/sops-write.sh` (never print it).
2. Deploy. The bundles are signed again at start.

## WAF

`webmail.homelab.example` stays in detect. Exceptions for the plugin routes are in place: CRS 911100 off for PUT and DELETE on `/api/plugin-secrets`, and POST bodies of `/api/plugin-proxy` are not inspected (uploads up to 100 MB). Look for hits of these paths in the AppSec log before switching to block. See [WAF](../../network/explanation/waf.md).

## Checks after a change

- `https://webmail.homelab.example/api/admin/plugins/<id>/bundle` answers 401 without a login, `/api/admin`, `/api/admin/plugins` and `/api/admin/config` answer 404, PUT and DELETE on `…/config` 404.
- In the browser: the plugins are listed, the console shows no CSP or frame errors, send-checks warns for a test IBAN to an external address (do not send), reply-all-guardrail asks above 5 recipients.

Next: [Run and update OpenTodo](opentodo.md).
