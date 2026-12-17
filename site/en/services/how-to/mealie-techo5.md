# Mealie recipes on a techo5 Show
The catalog add-on **techo5-mealie** (nachtschatt3n/techo5-mealie) shows Mealie's shopping list, meal plan and recipes on an Echo Show running techo5: one page per step with that step's ingredients in bold, a timer per duration named in the step, keep-awake while cooking, and "next step" by voice through Home Assistant (admin/nixlab#1544, #1545). This page says how the Show reaches Mealie and how to set it up.
## Where things are
| What | Where |
| --- | --- |
| Port of the API entrypoint | `hosts/grammi/mealie-api.json` |
| Traefik entrypoint `mealie-api` and router | `hosts/grammi/traefik.nix` |
| Why there is a second way in | `hosts/grammi/mealie.nix` (top comment) |
| NetBird group `mealie-api` and policy `techo5 -> mealie-api` | `terraform/netbird/mealie-api.tf` |
| The Shows' NetBird group `techo5` | `terraform/netbird/techo5.tf` |
| Token for an account that cannot sign in itself | `scripts/mealie-api-token.sh` |
## How the Show reaches Mealie
The add-on calls only paths under `/api/` and sends a Mealie API token as `Authorization: Bearer`. `mealie.homelab.example` does not work for it: the reverse proxy's SSO answers with its sign-in page, and the `apps` entrypoint (:8090) routes by Host name, which the Show cannot send because it takes no DNS from the mesh. So grammi has a Traefik entrypoint of its own, `mealie-api` on port 8092, with one router, `PathPrefix(/api/)` to Mealie and no Host match. Everything else on that port answers 404.

That port skips the SSO, so the NetBird policy `techo5-mealie-api` lets only the group `techo5` reach it, TCP 8092 to grammi alone. The admin workstations reach it as well, through `admin-to-servers`, like every port on grammi. Grammi's firewall opens only 80 and 443 outside the mesh, so the port is not on the internet. It is plain HTTP, inside WireGuard. Mealie's token check is the authentication.
## Set it up
1. Deploy grammi, then `just netbird-apply`. The output `mealie_api_address` of `terraform/netbird` is the address for the add-on, `http://<grammi mesh IP>:8092`.
2. Check from a peer in `techo5` (or an admin workstation): `curl -s http://<grammi mesh IP>:8092/api/app/about` returns Mealie's JSON with its version; `curl -s -o /dev/null -w '%{http_code}' http://<grammi mesh IP>:8092/` is `404`.
3. Mealie tokens have no scopes and carry all rights of their user. So the token comes from a Mealie user of its own, `kitchen-show`, in the household whose meal plan and shopping lists the Show should see (Homelab, decision 15a on #1545). It is a Mealie account without Pocket ID: Mealie's sign-in goes through the reverse proxy's SSO, which admits only `homelab` and `homelab_admins`. A Mealie admin creates it under Admin, Users, Create (auth method Mealie, a random password nobody keeps, no permissions). Then `scripts/mealie-api-token.sh kitchen-show techo5-kitchen "Mealie kitchen-show (techo5)" "<note>"` mints the token on grammi with Mealie's own code and stores it in 1Password as a Login item, never on screen. The token is not kept in the repo or sops: no host reads it, only the add-on, which keeps it as a `secret` setting on the device (decision 2b). Revoking is deleting the token or the user in Mealie.
4. On the Show's setup page: System, Add-ons, Mealie. Consent, enter the address and the token, press Test. It should say "Mealie 3.31.0, signed in" (or the current version).
5. Home Assistant: the add-on's voice blueprint `blueprints/automation/techo5_mealie_by_voice.yaml`, and a Tessera tile that runs the action `esphome.<node>_addon_command` with `addon: techo5-mealie`, `command: show`, `args: {"page": "today"}` (#1545).
## Troubleshooting
- Test says "a sign-in page in front of it": the address is `mealie.homelab.example`, use the mesh IP and port 8092.
- Test cannot connect: the Show is not in the NetBird group `techo5`, or `just netbird-apply` has not run.
- 401: the token was revoked, or its user was deleted or removed from `mealie_user`.

Next: [Services](../reference/services.md).
