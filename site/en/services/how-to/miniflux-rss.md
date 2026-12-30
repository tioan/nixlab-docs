# RSS with Miniflux

Miniflux is the lab's feed reader on ursalia at `https://miniflux.homelab.example`, replacing the hosted Feedbin account (admin/nixlab#1556). Reeder Classic on macOS and iOS keeps working as the client, through Miniflux's Google Reader API. This page says how it is wired, how to log in the first time, how to move Feedbin's feeds over and how to set up the clients.

## Where things live

| What | Where |
| --- | --- |
| Host part (service, nginx, WAF, metrics, backup) and the reasoning | `hosts/ursalia/miniflux.nix` |
| ReactFlux, the three-pane web UI (static files) | `pkgs/reactflux.nix`, served by `hosts/ursalia/miniflux.nix` |
| VM test | `tests/miniflux.nix` (`just test-vm miniflux`) |
| Pocket ID client | `terraform/pocket-id/miniflux.tf` |
| OIDC client secret (sops, `just miniflux-oidc-secret`) | `hosts/ursalia/miniflux-oidc.yaml` |
| Break-glass admin password (sops, `just miniflux-secrets`) | `hosts/ursalia/miniflux.yaml` |
| Reverse proxy service, per-path access | `terraform/netbird/reverse-proxy.tf` (`local.path_services.miniflux`) |
| SSO groups `miniflux_users`, `miniflux_admins` | `terraform/netbird/people.tf` |
| Dashboard | `hosts/grammi/dashboards/apps/miniflux.json` |

Miniflux listens on `127.0.0.1:8150` only. nginx on ursalia answers `miniflux.homelab.example` inside the mesh; from the internet the NetBird proxy reaches an nginx listener on port 8101. The database is PostgreSQL on ursalia, in the nightly dump that the restic job to aldrin carries.

## Who gets in without the proxy's login

The web UI sits behind the proxy's SSO (`miniflux_users`, `miniflux_admins`). Three path prefixes pass without it, because the clients cannot do SSO and Miniflux checks its own credentials there:

| Prefix | What | Credential |
| --- | --- | --- |
| `/v1/` | REST API | API key (Settings > API Keys) |
| `/reader/` | Google Reader API (Reeder Classic, NetNewsWire) | integration username and password |
| `/accounts/` | `/accounts/ClientLogin` of the Google Reader API | integration username and password |

The proxy listener limits requests on these prefixes (429 above 10 per second per client address, and above 10 per minute on `/accounts/ClientLogin`), because Miniflux has no login rate limit. The Fever API is not on the list; it works inside the mesh only.

Repeated wrong passwords on `/accounts/ClientLogin` (six `401` answers) make CrowdSec ban the caller with `LePresidente/http-generic-401-bf` on every bypass path of ursalia. The home line is exempt from this scenario, any other address is not. When testing from elsewhere, send a few requests, not twenty, and lift a ban on ursalia with `cscli decisions delete --ip <address>`.

`/metrics` is not served through nginx. Everything else, including the OIDC login under `/oauth2/`, needs the proxy's SSO or the mesh.

## First login

1. After the merge, from `main`: `just netbird-apply`, `just pocketid-apply`, `just desec-names`, `just dns-push`. Then `just miniflux-secrets` and `just miniflux-oidc-secret`, commit the two sops files in a follow-up on `main`, and deploy ursalia with `just try-confirm`.
2. Copy the break-glass password into 1Password: `sops decrypt --extract '["miniflux_admin_password"]' hosts/ursalia/miniflux.yaml`. The account is called `breakglass`.
3. Open `https://miniflux.homelab.example`, press the "Homelab SSO" button and sign in with Pocket ID. Miniflux creates an ordinary user with your Pocket ID username.
4. Once this works, set `disableLocalAuth = true` in `hosts/ursalia/miniflux.nix` and deploy. The password form then disappears, the break-glass account with it. To get back in, run `miniflux -reset-password` on ursalia or set the flag to `false` for one deploy.

Miniflux has no group mapping: members of `miniflux_users` and `miniflux_admins` are all ordinary users. Admin rights (user management) belong to the break-glass account until you grant them to a user in Settings > Users.

If the callback ends in a 403 (upstream issue miniflux/v2#4259), note the time and look at the nginx journal on ursalia; the callback URL and `BASE_URL` must be exactly `https://miniflux.homelab.example/oauth2/oidc/callback` and `https://miniflux.homelab.example`.

## Move Feedbin's feeds over

1. In Feedbin: Settings > Account > Export subscriptions (OPML).
2. In Miniflux: Feeds > Import, choose the OPML file.

The OPML file carries feeds and folders, not the read state or the starred items. Both can be copied over the APIs: Feedbin lists unread and starred entries, and Miniflux takes old entries with their status and star through `POST /v1/feeds/{feedID}/entries/import`. This was done on 2026-12-19 with a one-off script (admin/nixlab#1556). Starred items of feeds that are no longer subscribed are in the disabled feed "Feedbin-Archiv"; deleting that feed deletes them. Keep the Feedbin account until the clients below work, then cancel it.

## Three panes in the browser: ReactFlux

[ReactFlux](https://github.com/electh/ReactFlux) shows folders and feeds on the left, the article list in the middle and the article on the right, on the same data as Miniflux's own web UI. It is at `https://miniflux.homelab.example/ReactFlux/`; from outside, the proxy's SSO comes first.

1. Open ReactFlux and choose "Sign in with Pocket ID". After the login, ReactFlux creates an API key of its own for this browser.
2. The browser keeps the key in its local storage, so each browser needs this once. To sign a device out, delete its key in Miniflux under Settings > API Keys; the name says "ReactFlux", the device and the time.
3. Settings > Appearance: "Article list layout" = Column for the three panes, "Article cover display mode" = Thumbnail for small images in the list.

The page may contact its own origin only (Content-Security-Policy); images and embedded players in articles still load from their sites. Feeds without an icon in Miniflux show a default icon, because the app would otherwise ask DuckDuckGo for it. Its update check and HLS video streams do not work for the same reason.

## Reeder Classic

Reeder Classic cannot do OIDC. It signs in with an integration password that you set in the Miniflux web UI:

1. Settings > Integrations > Google Reader: enable it, choose a username and a long password, save. Keep both in 1Password. This is not your SSO login.
2. In Reeder Classic (Mac and iPhone): add an account of type Google Reader (or the "Miniflux" entry if your version has one), server `https://miniflux.homelab.example`, the integration username and password.
3. NetNewsWire and Reeder Classic both use the Google Reader API; the Fever API is not reachable from outside.

The setup page of your Reeder version decides whether the server field wants the bare URL or the API endpoint `https://miniflux.homelab.example/reader/api/0/`; both end in the paths listed above. This was not tried on a device when the page was written.

## NetNewsWire

NetNewsWire is the open alternative: add an account of type "FreshRSS" (it speaks the Google Reader API), server `https://miniflux.homelab.example`, the same integration username and password.

## Read later in Readeck, keep links in Karakeep

Miniflux's "save" sends an article to every integration that is switched on. So only Readeck is set up as an integration, and Karakeep has a button of its own in ReactFlux.

- **Readeck:** create an API key there that may create bookmarks. In Miniflux, under Settings > Integrations, enter the URL `https://readeck.homelab.example` and the key. Leave the automatic push of new entries off, or every article ends up there. In ReactFlux the button is called "Save to Readeck". From ursalia, the name resolves to a mesh address, so the host sets `INTEGRATION_ALLOW_PRIVATE_NETWORKS`.
- **Karakeep:** create a key there under Settings > API Keys with the scope `bookmarks:readwrite`, run `just miniflux-karakeep-key`, commit the file and deploy ursalia. The button "Save to Karakeep" adds the article's address as a bookmark. nginx adds the key, the browser does not see it. Whoever uses the button saves into the Karakeep account the key belongs to.

## AI summaries (trial)

[miniflux-ai](https://github.com/Qetesh/miniflux-ai) puts German summaries on top of new unread articles of a few feeds. It checks every 15 minutes and uses the model `qwen3:14b` on zorlock, no article goes to a cloud. The feeds are listed in `hosts/ursalia/miniflux-ai.nix`.

- **Adding a feed:** put the website's address into `feeds` and, in the feed's Miniflux settings, switch on either full text or "ignore entry updates". Otherwise the next refresh overwrites the summary.
- **Key:** in Miniflux, create a key under Settings > API Keys, run `just miniflux-ai-key`, commit the file and deploy ursalia.
- **Switching it off:** `systemctl stop podman-miniflux-ai` stops it until the next deploy or reboot. The summaries are part of the stored article and stay there.

## Optional theme

Settings > Appearance > Custom CSS takes pasted CSS. A theme such as [modernflux](https://github.com/ryanccn/modernflux) can be pasted there (copy its stylesheet into the field, no `@import` of an external URL, which the lab keeps out of its pages). Check the theme's licence before copying it into a file in this repository.

## Operations

- **Metrics:** `miniflux_*` and Go runtime metrics on loopback, scraped by victoria on grammi (job `ursalia-miniflux`), dashboard Apps / Miniflux.
- **Updates:** nixpkgs ships the package. `PinnedPackageNewerRelease` fires when upstream has a release for a week and nixpkgs lags. Miniflux migrates its database on start, only forward. ReactFlux is built from a version tag. No alert reports a newer one, because upstream publishes no GitHub releases; only its security advisories are watched. The steps are in `pkgs/reactflux.nix`.
- **Restore:** the dump in `/var/backup/postgresql` (restic job to aldrin); see `hosts/ursalia/backup.nix` for the restore notes.
- **Removing it:** the steps are at the end of the header of `hosts/ursalia/miniflux.nix`.
