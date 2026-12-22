# Run and update OpenTodo

OpenTodo is a local-first task manager: one Go binary with the web app embedded and one SQLite file. It runs on grammi next to Mealie and Grist at `https://opentodo.homelab.example` (admin/nixlab#1296). This page says how it is wired, what was decided about push and maps, how it is backed up and watched, and how to update it.

## Where things are

| What | Where |
| --- | --- |
| Package (release binary, linux amd64 and arm64) | `pkgs/opentodo.nix` |
| Module (unit, hardening, settings) | `modules/opentodo.nix` |
| Host part, decisions, probe, single sign-on | `hosts/grammi/opentodo.nix` |
| Pocket ID client | `terraform/pocket-id/opentodo.tf` |
| OIDC client secret (sops, `just opentodo-oidc-secret`) | `hosts/grammi/opentodo-oidc.yaml` |
| SMTP password (sops, `just opentodo-smtp-secret`) | `hosts/grammi/opentodo-smtp.yaml` |
| Reverse proxy name, SSO groups, Traefik port | `hosts/grammi/proxy-services.json` |
| DNS record (CNAME to `netbird-proxy.homelab.example`) | `dns/generated.js` (`just dns-gen`) |
| Backup | `hosts/grammi/backup.nix` |

The unit listens on `127.0.0.1:7610` only. The NetBird reverse proxy reaches it through Traefik's `apps` entrypoint and enforces SSO for the groups `homelab` and `homelab_admins` ([publish a service](new-service.md#public-behind-the-reverse-proxy)). The data directory is `/var/lib/private/opentodo` (`DynamicUser`, `StateDirectory`, mode 0700).

**Short name:** `todo.homelab.example` answers every request with a permanent redirect (301 for GET, 308 for other methods) to the same path and query on `https://opentodo.homelab.example`, like `rezepte` for `mealie` (entry `todo` with `redirectTo` in `hosts/grammi/proxy-services.json`, admin/nixlab#1869). `opentodo.homelab.example` stays the canonical name: `OPENTODO_BASE_URL`, the Pocket ID client and the `opentodo-api` entrypoint do not change. Check on grammi: `curl -s -o /dev/null -w '%{http_code} %{redirect_url}\n' -H 'Host: todo.homelab.example' 'http://127.0.0.1:8090/x?y=1'` prints `301 https://opentodo.homelab.example/x?y=1`. Use a GET: a HEAD request (`curl -I`) gets a 308.

## Settings and why

| Setting | Value | Reason |
| --- | --- | --- |
| `OPENTODO_BASE_URL` | `https://opentodo.homelab.example` | Cookies get `Secure`, the origin check matches, web push is built from it. A request for another host is refused. |
| `OPENTODO_ALLOW_SIGNUP` | `false` | People join by invitation. |
| `OPENTODO_SETUP_CODE` | `required` | Nobody can claim the empty server before you. The value is a switch, not a secret, so no sops entry is needed. |
| `OPENTODO_PUSH` | on | Web push goes to the push service the user's own browser chose, encrypted, with ids only unless the device opts in to titles. |
| `OPENTODO_APPLE_RELAY` | not set | No iOS push relay (decided 2026-12-13, follow-up #1306). The iOS app schedules its reminders locally. |
| `OPENTODO_MAPS` | on | The server fetches tiles from OpenFreeMap and asks Photon (komoot.io) for address search, without cookies, tokens or the viewer's address. The providers see viewed areas and typed search text, never accounts or task content. |

## First start

1. Deploy grammi, then `just dns-push` and `just netbird-apply` as in [publish a service](new-service.md#public-behind-the-reverse-proxy).
2. `just opentodo-setup-code` stores the setup code of the current run in 1Password (item "OpenTodo setup code", vault Private), never on screen. It works once; a restart without an owner prints a new one, so run the recipe again then.
3. Open the name, sign in through the proxy, enter the code and create the owner.
4. Check that the iOS relay is off: in Settings the owner setting `push.apple_relay` must be empty. The docs say that this setting, not the variable, turns the relay on; this was not checked on a running server yet.
5. Switch on the local backup under Settings, Server, Backups (see [Backup](#backup)).

Outgoing mail is described under [Outgoing mail](#outgoing-mail).

## Single sign-on

OpenTodo signs people in with Pocket ID, behind the proxy's SSO (admin/nixlab#1662). The client `opentodo` is in `terraform/pocket-id/opentodo.tf`: confidential, PKCE, redirect URI `https://opentodo.homelab.example/api/v1/auth/oidc/callback`, groups `homelab` and `homelab_admins` like the proxy. The host sets `OPENTODO_OIDC_ISSUER`, `_CLIENT_ID`, `_DISPLAY_NAME` and `_SSO_ONLY`, and the secret through a sops template; set this way, the fields are locked in Settings, People, Single sign-on.

- **New people** (decided 2026-12-16): they get a member account at their first "Sign in with Pocket ID", without an invitation ("Allow new accounts via SSO", on in Settings, People, Single sign-on). OpenTodo only does that for a verified email, and Pocket ID sends `email_verified` from each person's "Email verified" flag: tick it in Pocket ID's admin UI (Users, the person) when you create the person. It is off by default on purpose (`EMAILS_VERIFIED` is not set on zummi): people may change their own address there, and a changed address loses the flag. Without the flag the sign-in ends with "did not confirm a verified email address". Who may sign in at all is the client's group check (`homelab`, `homelab_admins`).
- **Linking existing accounts:** OpenTodo never links the owner or admins by email; they sign in with the password once and connect Pocket ID under Settings, Account, Security, Linked accounts (the owner "Calla" did so on 2026-12-16). "Link Pocket ID" links whichever Pocket ID account the browser is signed in to: sign in to Pocket ID as the same person first, or use a private window. On 2026-12-16 the owner account got a second person's identity that way; check the list under Linked accounts afterwards and unlink anything that is not yours. Data stays with the account; from then on the identity is matched by issuer and `sub`, not by email.
- **SSO only** (`OPENTODO_OIDC_SSO_ONLY=true`): refuses password and passkey sign-in for everyone except the owner. On since 2026-12-16; an admin who is not linked cannot get in with the password any more. API tokens keep working; OpenTodoFamily (#1637) then needs a workspace token instead of a member's password ([Run OpenTodoFamily](opentodofamily.md#signing-in-under-sso-only)).
- **Break-glass:** the owner keeps the password form at `/?owner=1`. If Pocket ID is down, set `OPENTODO_OIDC_SSO_ONLY = "false"` in `hosts/grammi/opentodo.nix` and deploy: the environment wins over the stored switch.
- **Lost owner password:** `just opentodo-owner-reset-link` runs `opentodo reset-owner-password` on grammi (as the unit's user, in its mount namespace) and stores the single-use link, valid 24 hours, in the 1Password item "OpenTodo owner reset link", never on screen. Open it, set the password, keep it as a Login item, delete the link item.
- **Rotating the secret:** `tofu apply -replace=pocketid_client.opentodo` in `terraform/pocket-id`, then `just opentodo-oidc-secret`, commit, deploy grammi.

## Test of the sign-in { #testbed }

`tests/testbed/opentodo.nix` tests the sign-in against Pocket ID and Keycloak, behind nginx and Traefik, in Chromium, Firefox and WebKit ([test bed](../../operate/how-to/testbed.md), admin/nixlab#1653). It uses `modules/opentodo.nix` as it is, at the version `pkgs/opentodo.nix` pins (1.21.1).

```bash
just testbed opentodo
```

What it shows about the settings:

- **Needed for OIDC:** `OPENTODO_BASE_URL` on https (the redirect URI is `<base URL>/api/v1/auth/oidc/callback`), `OPENTODO_OIDC_ISSUER`, `_CLIENT_ID` and `_CLIENT_SECRET`. The server fetches the issuer's discovery document itself, without a proxy, and trusts the system CA store.
- **New accounts:** a first sign-in makes a member account only with "Allow new accounts via SSO" (panel) or `OPENTODO_ALLOW_SIGNUP=true`. The test uses the variable, because the panel switch lives in the database; grammi uses the switch.
- **Groups:** OpenTodo has no group mapping and no group restriction. Someone without a group (carol) is kept out only by the provider: Pocket ID refuses her through the client's allowed groups, as on grammi; Keycloak, as the test bed sets it up, does not check the client's groups, and carol gets a member account. bob of the viewers group gets the same member account as alice.
- **Unverified email** (dave): refused with `oidc_email_unverified`.
- **SSO only on:** password sign-in and password registration are refused with 403 `sso_required`; the owner keeps the password, OIDC works as before. **Off:** a local account signs up and signs in with its password next to OIDC. With open sign-up and outgoing mail, the registration answers 202 `verificationRequired` and mails a link `<base URL>/verify/<token>`; `POST /api/v1/auth/verify/<token>` creates the account.
- **Sign-out** ends the OpenTodo session only. The provider session ends too only with the panel switch "Sign out of … too", for both Pocket ID and Keycloak.
- **Mail:** a password reset arrives through `OPENTODO_SMTP_HOST` and `_FROM`.
- **Rate limits:** Pocket ID answers the one-time code exchange with 429 after about eight sign-ins in a row from one address, and OpenTodo answers `/api/v1/auth/oidc/start` with 429 `rate_limited` after about twelve quick ones. The script pauses 12 seconds before each sign-in. A run of all four combinations takes about 15 minutes.

## Outgoing mail

Invitations, password resets and the weekly digest go out through Stalwart on sunni: `sunni.homelab.example`, port 465, TLS, as its own sender account `opentodo@homelab.example` (send-only, `lib/mail.nix`). The sender is `OpenTodo <opentodo@homelab.example>`. The host sets the `OPENTODO_SMTP_*` variables only once `hosts/grammi/opentodo-smtp.yaml` exists, because OpenTodo stops at startup on a partial configuration; until then a build warning says that no mail is sent.

1. `just mail-app-password opentodo@homelab.example OpenTodo` creates an app password on sunni and keeps it in 1Password.
2. `just opentodo-smtp-secret` copies it into the sops file, through pipes only. Commit the file, deploy grammi.
3. As the owner, press "Send test email" under Settings, Server, Outgoing email. The panel shows the stage that failed; the fields are read-only there, because the variables win.

The app password can be revoked on its own (`just mail-app-password-revoke opentodo@homelab.example OpenTodo`) without touching other services. To rotate it, revoke, create a new one and run the recipe again.

## Backup

The restic job of grammi saves `/var/lib/private/opentodo` from the read-only btrfs snapshot of `/`, like Grist and Grafana. The snapshot is taken at one instant, so SQLite sees it as a power cut and replays its WAL on the next start. It holds `opentodo.db`, `push_vapid.pem` and the attachments. The map cache `cache/` (200 MB at most) is excluded.
On top of the snapshot copy, switch on OpenTodo's own local backup (decided 2026-12-14, #1307 review). It is an owner setting stored in the database, not an environment variable, so Nix cannot set it: after the first start the owner opens Settings, Server, Backups, picks the local destination (the data directory, so restic saves the archives with the rest, nothing is excluded except `cache/`) and keeps a few days (for example 7). Check the setting names against the running version.

Which one to restore from: the restic snapshot is the default, it holds everything (database, `push_vapid.pem`, attachments) and has the restore test of the host. OpenTodo's own archive is the quick way back for a damaged database or an accidental deletion, restored in the web app (the process then ends with status 75 and systemd restarts it, `Restart=on-failure`), and the fallback when a snapshot copy of the SQLite file does not open.
`push_vapid.pem` belongs with the database. Without it every device that enabled notifications has to subscribe again.
Restore, with the service stopped (paths as in `hosts/grammi/backup.nix`):

```sh
systemctl stop opentodo
restic restore latest --target /root/restore --include /snapshots/restic-grammi/var/lib/private/opentodo
# move the files into /var/lib/private/opentodo, remove opentodo.db-wal and opentodo.db-shm if they are stale
systemctl start opentodo
```

Devices merge their newer edits back on the next sync ([upstream: after a restore](https://github.com/OpenTodoApp/OpenTodo/blob/main/docs/backups.md#after-a-restore-devices)).

## Monitoring

OpenTodo has no Prometheus endpoint. `GET /healthz` needs no login and returns `{"status":"ok","version":…}`; since 1.21.1 the version is empty without a session or API token. The proxy's SSO hides it from the public probes, so the blackbox exporter on grammi asks it over loopback (`services.publicProbes.local.opentodo`). Alert `LocalProbeDown` fires after 5 minutes; the dashboard row is "Services on their own host" in Homelab / Public endpoints. The release age and the published advisories come from `services.pinnedReleases` (`PinnedPackageNewerRelease`).

## Update

Nothing moves the package by itself, and `just bump` only moves our own flake inputs. `PinnedPackageNewerRelease` says when a release is a week old. Read the release notes first: migrations only go forward, and the server takes a backup before it runs them.

1. Set `version` in `pkgs/opentodo.nix` and both hashes from the release's `SHA256SUMS`, checked against the downloaded files (the recipe is in the file's header).
2. `nix build .#opentodo`, then deploy grammi.
3. Check the version under Settings, About, or on the dashboard Homelab / OpenTodo (Versions); `/healthz` names it only with a token since 1.21.1. `journalctl -u opentodo` shows the line `opentodo listening`.

A source build (Go and the `web/` npm build) replaces the release binary in a later step.

## Home Assistant and techo5

Home Assistant's OpenTodo integration ([OpenTodoApp/opentodo-homeassistant](https://github.com/OpenTodoApp/opentodo-homeassistant), HACS) turns the lists into `todo.` entities and a "Tasks" calendar; the techo5 Shows show them in their built-in To-do tab and under Next up on the clock (admin/nixlab#1463).

- **Path, mesh only:** Home Assistant takes no DNS from the mesh and the proxy's SSO would answer `opentodo.homelab.example` with its sign-in page, so it dials grammi's mesh IP on a Traefik entrypoint of its own, `opentodo-api` (port in `hosts/grammi/opentodo-api.json`, 8093), which passes `/api/` and `/healthz` (the integration checks it before the token) and nothing else (everything else is Traefik's 404). The NetBird policy `home-assistant-opentodo-api` (`terraform/netbird/opentodo-api.tf`) lets only the group `home-assistant` reach it, and `techo5-opentodo-api` the group `techo5` for the Shows' add-on `techo5-opentodo`, which uses an API token of its own per Show; the admin workstations reach every port on grammi anyway (`admin-to-servers`). Plain HTTP inside WireGuard; there is no bypass path at the reverse proxy, and the API stays off the internet.
- **Address:** `tofu output opentodo_api_address` (`http://<grammi mesh IP>:8093`), the integration's server URL.
- **Host check:** none needed. `OPENTODO_BASE_URL` only refuses cookie-authenticated writes from a browser page under another name (`Origin`); the integration sends a bearer token without `Origin`.
- **Token:** an OpenTodo API token "Home Assistant" with Full access, so a tap on the Show completes the task (decided 2026-12-14). It lives in 1Password and in Home Assistant only, never on the Shows.
- **Lists on the Show:** Today, Inbox and a chosen set of projects (`esphome.<node>_todo_lists` or the setup page's Screen tab); Home Assistant may still get every project. The "Tasks" calendar is a calendar source of the Show.
- **No webhook:** the integration polls every 2 minutes, so OpenTodo's protection against requests to private networks stays on.

Check from Home Assistant's host (mesh): `curl -s -H "Authorization: Bearer <token>" http://<grammi mesh IP>:8093/api/v1/me` answers 200 with JSON; from a server peer (ursalia) the port does not connect.

## Open

- Apps, CalDAV, MCP and calendar feeds from outside the mesh cannot pass the proxy's SSO (Home Assistant has its own way in, see above). They need bypass paths in `terraform/netbird/reverse-proxy.tf` (`/api/`, `/dav/`, `/.well-known/caldav`, `/mcp`, `/feeds/`) once they are used; `/healthz` itself cannot be a bypass there, because the helper takes paths that end in `/` or a file name.

Next: [Run OpenTodoFamily](opentodofamily.md).
