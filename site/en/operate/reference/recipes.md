# just recipes

| Recipe | Purpose |
| --- | --- |
| `just try <host>` | Deploy the current topic branch to a host and hold it there until the branch is merged ([Test a branch before merging](../how-to/try-branch.md)) |
| `just try-confirm <host> [minutes] [via]` | Like `try`, but rolls itself back unless the host is reached and confirmed within the deadline ([with automatic rollback](../how-to/try-branch.md#confirm)) |
| `just net-snapshot <host> [label]` / `net-diff <host> [before] [after]` | Snapshot of a host's network state (addresses, routes, rules, DNS, NetBird allowlist) under `.net-snapshots/`, and its normalised diff ([snapshot before and after](../how-to/try-branch.md#net-snapshot)) |
| `just release <host>` / `holds` | Drop a hold without merging / list every hold |
| `just reboot-zorlock` / `zorlock-authrestart-password` | Restart zorlock now with an authenticated restart (from the home LAN) / store the password for it in sops |
| `just test-vm [name …]` | The NixOS VM tests (`checks.x86_64-linux`, one per `tests/*.nix` with a test driver), built on ursalia: all of them, or only the ones named; the rows below are the ones with a page of their own |
| `just test-vm restic-verified` | Forced backup failures in a throwaway VM on ursalia ([When a backup counts as successful](../explanation/monitoring.md#backup-verified)) |
| `just test-vm gw-remote-private-users` | gw-remote in a user namespace in a throwaway VM on ursalia: OpenVPN, nftables, WireGuard inside, then the switch back without one |
| `just test-vm forwarding` | The forward filter in throwaway VMs on ursalia: nothing from a neighbour into the overlay or onto a container bridge ([Exit nodes](../../network/explanation/network.md)) |
| `just testbed <app> [combo …]` | The test bed's combinations of an app (`legacyPackages.x86_64-linux.testbed.<app>`), built on tummi as `agent-test`: all, or the ones named; each output has a `report.md` ([Test an app against OIDC providers, proxies and databases](../how-to/testbed.md)) |
| `just forward-probe <host>` | Live check on a routing host: a namespace neighbour must not reach the mesh; runtime only, cleans up |
| `just restore-test <host> [isolation]` | Restore grammi, zummi or sunni from restic into a throwaway VM on ursalia without network and measure the RTO ([Test a restore](../how-to/restore-test.md)) |
| `just check <host>` | `git pull` + `nixos-rebuild dry-activate` |
| `just secrets <host>` / `pull-secrets <host>` | Edit host secrets on the host and fetch them back |
| `just topology` | Regenerate the topology dashboard (otherwise `nix flake check` fails) |
| `just inventory` | Show the validated inventory with everything derived ([Inventory](../../hosts/reference/inventory.md)) |
| `just inventory-test` | Check `inventory.json`, run the validator tests, check the schema is fresh |
| `just inventory-schema` | Regenerate `inventory.schema.json` after a format change |
| `just inventory-diagram` | Regenerate the diagram of all fields on [Inventory schema](../../hosts/reference/inventory-schema.md) after a format change |
| `just inventory-collect [--force] [host …]` | Fetch SSH host keys, interfaces (MAC, medium, link-local) and hardware (vendor, model, product id, serial) from the devices into `inventory.json` – fills gaps and reports differences; `--force` takes the device values |
| `just services [--json]` | What the inventory's services run, from the host configurations: version, license, language ([Software view](../../hosts/reference/inventory.md#software)) |
| `just sbom [host …]` | SBOM (CycloneDX, SPDX, CSV) of the running system of each host into `sbom/` ([Software view](../../hosts/reference/inventory.md#software)) |
| `just wifi-qr [ssid]` | A WLAN of gruffi: SSID, PSK, encryption and a QR code to join it, from `openwrt/gruffi/uci.nix` and its `secrets.yaml` (prints the PSK); without an SSID the list of WLANs |
| `just known-hosts` | Write `~/.ssh/known_hosts.nixlab` from the inventory – for a workstation outside this repo; gusto gets the keys system-wide |
| `just netbird-plan` / `netbird-apply` | Change the NetBird account; apply also rewrites `expected-peers.json` (commit it, deploy grammi) and `admin-peers.json` (commit it, deploy aldrin and ursalia) |
| `just netbird-proxy-certs` | Get proxy services without a certificate one and bring the dashboard up to date (NetBird #7118); runs at the end of `netbird-apply` |
| `just netbird-key <host>` | New setup key for a host, 24 h to deploy – a targeted `tofu apply` of that one key; tofu shows the plan and asks first, like every `netbird-key*` recipe |
| `just netbird-key-techo5` | Setup key for a TECHO5 device (Echo Show 8) onto the Mac's clipboard, never printed; valid 24 h, steps in `terraform/netbird/techo5.tf` |
| `just netbird-import` | Rebuild the Tofu state from the account – only needed when git does not have it either ([Tofu state](../../hosts/explanation/nixos-opentofu.md#state)) |
| `just netbird-renew-token` | Renew the service user token (valid 90 days; alert NetbirdTokenExpiring three weeks before) |
| `just tf-state-passphrase` | Once: the passphrase for the Tofu states into `terraform/secrets.yaml` (never overwrites) |
| `just tf-state-rekey` | New random state passphrase, every state rewritten with it and committed together with `terraform/secrets.yaml`; in the main checkout on main, then push. The old ciphertexts stay in git history |
| `just telemetry-credentials [user]` | Passwords for grammi's metrics/log ingest (vmauth, one user per sender in `hosts/grammi/telemetry-ingest.json`): adds the missing ones, or a new one for `user`; written into `hosts/grammi/telemetry-ingest.yaml` and the sender's `telemetry.yaml`, never printed |
| `just github-key <host>` | New GitHub deploy key for a host (key via sops, registration via Tofu) |
| `just github-plan` / `github-apply` | Change the repositories and deploy keys on GitHub |
| `just garage-plan` / `garage-apply` | Change the buckets, keys and permissions in Garage on aldrin (`terraform/garage`) |
| `just host-backup-secrets <host>` | Copy the Garage key of the bucket `<host>-backups` from Tofu state (output `backup_keys`; only keys created there, an imported one is refused) and a new repository password into `hosts/<host>/backup.yaml`, the password also onto the clipboard for 1Password – once, after `garage-apply` |
| `just data-backup-secrets <host>` | The same for the bucket `<host>-data-backups` into `hosts/<host>/backup-data.yaml` (`modules/restic-data.nix`) – once per host, after `garage-apply` |
| `just garage-admin-token` | Copy Garage's admin token from aldrin into `terraform/secrets.yaml` over SSH – once per workstation key, and again after rotating it |
| `just spamhaus-dqs-key` | Spamhaus DQS key for aldrin's backup MX (`hosts/aldrin/backup-mx.nix`), read without echo and set on aldrin (the workstation cannot open its `secrets.yaml`), then copied back; also to rotate it. Then commit and deploy aldrin |
| `just desec-key <host>` / `desec-verify` | Rotate a deSEC token (account from the host's names), or check the scopes from every host |
| `just desec-expiry` | Write when the lifetime-limited tokens expire: the ACME tokens (ursalia, zorlock) to `terraform/desec-tokens/acme-expiry.json`, DNSControl's tokens and the dyndns token to `token-expiry.json`; runs after `desec-apply`, `desec-key`, `desec-dnscontrol-key` and `desec-ddns-key` (commit them, deploy grammi; alert DesecTokenExpiring 30 days before) |
| `just pocketid-api-key` / `pocketid-api-key-expiry` | Store Tofu's Pocket ID API key in `terraform/secrets.yaml` and write its expiry to `terraform/pocket-id/api-key-expiry.json` (the second recipe alone only refreshes the date, from an admin device; `pocketid-plan` and `pocketid-apply` run it first). Commit both files, deploy grammi; alert PocketIdApiKeyExpiring 30 days before |
| `just mdm-ca` | Root CA, device CA, webhook certificate and API key of the Apple MDM server, once (`secrets/mdm-*`, `hosts/grammi/nanohub.yaml`); refuses to run again, a new CA locks out every enrolled device |
| `just desec-plan [account]` / `desec-apply [account]` | Tofu for one deSEC account's tokens from `terraform/desec-accounts.json` (default `homelab`, else `remote`) |
| `just desec-remote-adopt` | Once: create the tokens in the Remote's deSEC account (empty state only) |
| `just desec-dnscontrol-key [account]` | A deSEC account's DNSControl token (that account's zones only, `terraform/modules/desec-zone-token`) into `dns/creds.sops.json`, under the key `dnscontrolCreds` from `terraform/desec-accounts.json` (`desec` for `homelab`, `desec_remote` for `remote`) |
| `just desec-ddns-key` | Mint the home line's dyndns token (only its A and AAAA) into `openwrt/gruffi/secrets.yaml` |
| `just gruffi-ddns-token` | Put the dyndns token on the running gruffi after a rotation with `just desec-ddns-key` (from gusto, LAN or mesh) |
| `just dns-gen` | Rewrite `dns/generated.js` from the host configurations (`services.dnscontrol`); then `dns-preview`, `dns-push` |
| `just dns-check`, `just dns-preview`, `just dns-push` | DNSControl on `dns/`: offline check, preview, push after a confirmation (credentials via sops) |
| `just host-roles` | Rewrite `lib/host-roles.json` from the host configurations (deploy type for the `justfile`'s `hosts`/`push_hosts`, NetBird setup key group, exit nodes and mesh-only names for `terraform/netbird`, deploy key for `terraform/github`, maintenance mode for `maintenance_hosts`: `maintenance`, `maintenance-token`); then `netbird-plan` and `github-key <host>` for a new host |
| `just proxy-backends` | Rewrite `terraform/netbird/proxy-backends.json` from the host configurations (`lab.proxyBackends`: host and port of each listener the NetBird proxy dials outside grammi, read by `reverse-proxy.tf`); then `netbird-plan` |
| `just public-addresses` | Rewrite `lib/public-addresses.json` from the hosts' `lab.publicAddress` (CrowdSec allow list, deSEC token pins); then deploy the public VMs and `desec-apply` |
| `just desec-names` | Rewrite `terraform/desec-tokens/acme-names.json` from the flake (the names each token may write); then `desec-apply` |
| `just nanokvm-mcp-key` | Store the NanoKVM Go+ MCP API key encrypted for ursalia (then commit, deploy ursalia) |
| `just nanokvm-cert` | Fetch the NanoKVM Go+'s CA (Rigel firmware) as ursalia sees it and pin it after comparing (then commit, deploy ursalia) |
| `just kvm-bridge setup\|start\|stop\|status\|log` | Claude Code bridge to the NanoKVM Go+ on ursalia: set up once, start, stop, state, log |
| `just mac-diff [host]` / `mac-switch [host]` | Macs (default gusto, or zorlock over SSH): show what a switch would change (nvd, Homebrew removals/installs), or switch with a summary – see [macOS hosts](../../hosts/explanation/macos-hosts.md) |
| `just atuin-key-save` / `atuin-key-restore` | gusto's Atuin key into `hosts/gusto/atuin.yaml` (once, after `atuin register`), or back to `~/.local/share/atuin/key` after a reinstall (mode 0600, refuses to overwrite); never printed |
| `just apps [term] [--host h]` / `just apps install\|uninstall <name>…` / `apps-list [host]` / `apps-rm <name> [host]` | Software of a Mac (`hosts/<host>/apps.json`): a round of searching nixpkgs, Homebrew and the App Store, adding (after a pin check) and removing, then one switch and one commit; install or uninstall exact names like brew; list; remove one entry – on gusto also as `apps`, `apps-list`, `apps-rm` from any directory, see [Software on the Macs](../how-to/software.md) |
| `just mac-upgrade` | On gusto: update the Homebrew pins, switch, `brew upgrade`, NetBird version next to the mesh pin; commit `flake.lock` |
| `just builder-status` / `builder-up` / `builder-down` | zorlock's aarch64-linux builder VM: show its state, start it ahead of builds, stop it now – optional, builds start it and it stops after 15 idle minutes; see [Build for aarch64-linux](../../hosts/how-to/aarch64-builds.md) |
| `just upgrade-macos [host]` | Install a Mac's pending macOS updates and restart (default gusto, or zorlock over SSH); asks for the owner's password and `[y/N]` first. For zorlock only when its LAN address answers from here, then waits until zorlock is back in the mesh – see [macOS hosts](../../hosts/explanation/macos-hosts.md) |
| `just container-bump <host> <name> [tag]` | Pin a container image to the newest release tag's digest (or the given tag's) in `hosts/<host>/container-images.json`; then commit and deploy ([Update a container image](../../services/how-to/container-images.md)) |
| `just gc <host>` | Run the nightly garbage collection now (keeps the last 10 generations) |
| `just docs` | Build this documentation: private PDFs (de/en, local only, gitignored) and the anonymised public version (README, PDFs, site sources, modules) in `public-docs/` (gitignored clone of `nixlab-docs`), committed and pushed there; GitHub builds the site from it |
| `just docs-serve` | Build the private site with real values locally and serve it at `http://127.0.0.1:8000` |

Recipes that need sops get the workstation's age key from 1Password through `SOPS_AGE_KEY_CMD`. On gusto home-manager sets it and `op` unlocks through the 1Password app (Touch ID); sops, tofu and age come from the devShell (direnv in the checkout). Where the variable is unset, the tofu recipes and `_dns01proxy-key` fall back to the one `secret-read` call in the `sops_workstation_key_cmd` variable of the `justfile`. Without that setup:

```bash
eval $(op signin) && export SOPS_AGE_KEY_CMD='op read "op://<vault>/<item>/password"' && just netbird-plan
```

Next: [Troubleshooting](troubleshooting.md).
