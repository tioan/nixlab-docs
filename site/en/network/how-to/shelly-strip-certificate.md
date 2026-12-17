# Certificate for a Shelly power strip

`shelly-strip-og-flur` (Flur 1. OG, name `shelly-strip-og-flur.homelab.example`) is prepared for a Let's Encrypt certificate from `services.shelly-cert-push` on ursalia (nixlab#386), but has none yet. **Every renewal reboots the strip**, and its outputs power homeassistant, the hue bridge, ursalia itself (output 1), gruffi (2) and glasfasermodem-2 (3). Hence a maintenance window, started by hand: the device entry `og-flur` is **not** in `hosts/ursalia/shelly-cert-push.nix` until then (the module has no switch per device, a listed device is renewed by the next timer run).

Decision 2026-12-11: `enhanced_security` is switched on for this strip too, like on the first one (it cannot be undone without a factory reset; the reason it was left off first was the strip's role). Port 80 then answers 307 to `https://<name>/` and `web.http` becomes `redirect`. The tool sets it only when it pushes a certificate, so the strip gets it with a forced renewal (`renew -force -device og-flur`, a second reboot).

## Prepared already { #prepared }

Inventory service `shelly-strip-og-flur-web` (the A record to 203.0.113.19 on gruffi, `just gruffi-dns-apply`), the name in `terraform/desec-tokens/acme-names.json` (`just desec-apply`), the allow list of the dns01proxy account `shelly` on grammi, the CAA pin to the production ACME account (`just dns-push`), gruffi's firewall rule ursalia → strip on tcp 80 and 443 (derived from the same services, `lib/shelly-strip-services.nix`).

## Window { #window }

Before, from a terminal with the YubiKey (Ghostty):

```bash
ssh ursalia 'sudo systemctl stop shelly-cert-push.timer'
```

1. Merge the PR that adds the device entry (`name = "og-flur"`, address from the inventory, `hostnames = [ "shelly-strip-og-flur.homelab.example" ]`, `renew.enhanced_security` and `set-auth` stay off), deploy ursalia. The timer stays stopped.
2. Read-only first (no push, no reboot):

```bash
ssh ursalia 'sudo $(systemctl cat shelly-cert-push | sed -n "s/^ExecStart=//p") -dry-run -device og-flur'
```

   The command appends the flags to the unit's own `ExecStart` (binary and config in the store) and runs as root; a dry run changes nothing and never contacts the CA.
3. Watch in a second window: `ping` to ursalia, gruffi and homeassistant.
4. The real run through `systemd-run`, so it survives a dropped SSH session (ursalia hangs on output 1 of this strip and may glitch with the relay):

```bash
ssh ursalia 'sudo systemd-run --unit=shelly-cert-og-flur --property=Type=oneshot systemctl start shelly-cert-push.service'
```

   The service renews every device without a valid certificate; with only this one needing it, that is the strip. Follow with `journalctl -u shelly-cert-push -f`.
5. After: `shelly-cert-push status`, TLS through the name (`curl -sv https://shelly-strip-og-flur.homelab.example/rpc/Shelly.GetStatus` should verify), all four outputs on, Home Assistant entities of the strip available, grammi's `ShellyCert*` alerts quiet.
6. Start the timer again: `ssh ursalia 'sudo systemctl start shelly-cert-push.timer'`.

Then, in a follow-up PR: `web.http` of `shelly-strip-og-flur` to `redirect` with the new `gap` text (as on the first strip). Pitfalls from the first window: deploy grammi **before** the first run (its allow list otherwise answers 403, nothing is touched), and a deploy of ursalia starts the timer again - stop it again right after the switch.

## Rollback { #rollback }

`shelly-cert-push remove -device og-flur` takes the certificate off the strip (a second reboot), then take the device entry out again.

## If ursalia does not come back { #stuck }

Power from output 1 stays on across the reboot (`initial_state` restore_last, all outputs on). If ursalia is gone for more than a few minutes: `gruffi-power-watchdog` is a dry run only, so go to the strip's own page (`http://203.0.113.19/`, from the private network or the mesh) and switch outputs by hand.

Next: [Network](../explanation/network.md).
