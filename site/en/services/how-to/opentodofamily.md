# Run OpenTodoFamily

OpenTodoFamily is the household side of [OpenTodo](opentodo.md): chores, shopping, meals, dates and calendars, with a shared screen for a kitchen tablet. It runs on grammi next to OpenTodo at `https://opentodofamily.homelab.example` (admin/nixlab#1637). The household's data stays in OpenTodo, in one workspace; OpenTodoFamily keeps only sign-ins, each person's OpenTodo token (sealed), photos and a few ids in its own SQLite file.

## Where things are

| What | Where |
| --- | --- |
| Package (source build of the tag) | `pkgs/opentodofamily.nix` |
| Module (unit, hardening, settings) | `modules/opentodofamily.nix` |
| Host part, decisions, probe, metrics | `hosts/grammi/opentodofamily.nix` |
| Token key (sops, `just opentodofamily-key`) | `hosts/grammi/opentodofamily.yaml` |
| Reverse proxy name, SSO groups, Traefik port | `hosts/grammi/proxy-services.json` |
| DNS record (CNAME to `netbird-proxy.homelab.example`) | `dns/generated.js` (`just dns-gen`) |
| Backup | `hosts/grammi/backup.nix` |
| Dashboard (with OpenTodo) | `hosts/grammi/dashboards/opentodo.json`, Homelab / OpenTodo |
| VM test | `tests/opentodofamily.nix` (`just test-vm opentodofamily`) |

The unit listens on `127.0.0.1:7620` only, behind the NetBird reverse proxy with SSO for the groups `homelab` and `homelab_admins`, like OpenTodo. The data directory is `/var/lib/private/opentodofamily` (`DynamicUser`, `StateDirectory`, mode 0700).

## Settings and why

| Setting | Value | Reason |
| --- | --- | --- |
| `OTF_PUBLIC_URL` | `https://opentodofamily.homelab.example` | Requests for any other address are refused. Only over https can phones install the app, use it offline and get notifications. |
| `OTF_OPENTODO_URL` | `http://127.0.0.1:7610` | OpenTodo on loopback; plain http is allowed upstream for a local address. Set here, the app cannot change it. |
| `OTF_OPENTODO_LINK` | `https://opentodo.homelab.example` | What "Open OpenTodo" opens on a phone. |
| `OTF_SECRET_KEY_FILE` | the sops key, as a credential | Seals the stored tokens. Kept out of the data directory and so out of the backup, as upstream asks. |
| `OTF_SETUP_CODE` | not set | The code comes from the journal (decision 3a, 2026-12-16): nothing permanent to keep. |
| `TZ` | `Europe/Berlin` | Decides when a day is over. |

## Signing in under SSO-only

OpenTodo runs SSO-only (`OPENTODO_OIDC_SSO_ONLY=true`, see [single sign-on](opentodo.md#single-sign-on)), and OpenTodoFamily signs in with an OpenTodo password; sign-in with OpenTodo's SSO is [OpenTodoApp/OpenTodoFamily#1](https://github.com/OpenTodoApp/OpenTodoFamily/issues/1), still open. Decided on 2026-12-16 (1a):

- **The owner** ("Calla") has a password, exempt from SSO-only. With it the owner connects the home and adds people (Home, Add, With an account), because OpenTodoFamily shares the home's lists with them, which a workspace token cannot do.
- **Members** got their account at their first Pocket ID sign-in and have no password. Each makes a token in OpenTodo, Settings, API tokens: limited to the home's workspace, with full access (not read-only). In OpenTodoFamily they choose sign-in with a token and paste it, once per device. OpenTodoFamily refuses a token that reaches further than the home's workspace or cannot write. Revoking the token "OpenTodoFamily" in OpenTodo signs that device out.
- **The kitchen tablet** is signed in once by the owner and marked as the shared screen.

## First start

1. `just dns-gen` is in the PR; push the record with `just dns-push` before the deploy.
2. Back up OpenTodo first if the deploy also updates it (its migrations only go forward), then deploy grammi.
3. `just netbird-apply` for the proxy service.
4. `just opentodofamily-setup-code` stores the setup code of the current run in 1Password (item "OpenTodoFamily setup code", vault Private), never on screen. A restart prints a new one.
5. In OpenTodo the owner creates a workspace for the home (Settings, Workspaces, New workspace) and adds who lives there by email. OpenTodoFamily offers only a workspace the owner owns, never the personal default one; without one it says "You do not own a workspace yet". With no outgoing email the invitation shows only in the member's notifications (the bell next to their name), where they accept it.
6. Open the name, sign in through the proxy, enter the code. The owner signs in with the OpenTodo password and picks the workspace. Enter the code soon after step 4: a restart in between (the nightly upgrade, a sops change) makes it stale.
7. Home, Add, With an account brings the members in; it asks for the owner's OpenTodo password. If 1Password offers a login it saved for `opentodofamily.homelab.example`, that one is not the OpenTodo password ("The password is not right."): use the owner's OpenTodo login.

If OpenTodo or OpenTodoFamily says it cannot reach the server after the proxy's SSO session ran out, reload once past the cache (Shift+Cmd+R, or a private window). The app's service worker answers the `?session_token=` address from its cache, so the proxy never sets its cookie.

## Backup

The restic job of grammi saves `/var/lib/private/opentodofamily` from the btrfs snapshot, like OpenTodo. It holds `family.db` with its WAL. The key is not in it: it is in `hosts/grammi/opentodofamily.yaml`, and a database copy is useless without it. Everything the household entered is in OpenTodo and its backup. If `family.db` is lost, connect the home again with the same workspace and choose "Use it" for each list; photos have to be chosen again and everyone signs in again.

Rotating the key means everyone signs in again: stop the unit, move `family.db` away, remove the sops file, `just opentodofamily-key`, commit, deploy.

## Monitoring

- `GET /healthz` answers `{"ok":true}` without a sign-in; the blackbox exporter on grammi asks it over loopback (`services.publicProbes.local.opentodofamily`, alert `LocalProbeDown`).
- `services.stateMetrics.jobs.opentodofamily` reads `family.db` read-only every 5 minutes: `opentodofamily_people`, `opentodofamily_devices{kind}` (phone, shared, helper), `opentodofamily_notification_devices`, plus `opentodofamily_data_bytes{app}` and `opentodofamily_build_info{app,version}` for both apps. Counts only, no names.
- Dashboard Homelab / OpenTodo shows both apps.
- `services.pinnedReleases` reports a release older than a week (`PinnedPackageNewerRelease`) and published advisories.

## Update

Upstream releases often. Read `CHANGELOG.md` first: until 1.0 a new 0.x may need a step.

1. In `pkgs/opentodofamily.nix` set `version` and `commit`, set the three hashes to `lib.fakeHash` and build one round each (`nix build .#packages.x86_64-linux.opentodofamily`), pasting what nix reports. The steps are in the file's header.
2. `just test-vm opentodofamily`, then deploy grammi.
3. Check Settings, OpenTodo in the app for the version, or the dashboard's Versions.

Next: [Mealie recipes on a techo5 Show](mealie-techo5.md).
