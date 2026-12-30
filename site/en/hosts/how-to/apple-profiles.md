# Wi-Fi and DNS profiles for Apple devices

`just apple-profile` writes a configuration profile (`.mobileconfig`) for one Apple device: its Wi-Fi, or with `--dns` encrypted DNS away from home. You install it by hand; there is no MDM server ([admin/nixlab#2267](https://github.com/admin/nixlab/issues/2267)). Code: `scripts/apple-profile.py`.

## Create the Wi-Fi file

On gusto, in the repo:

```sh
just apple-profile iphone-example ~/Downloads
```

- The device is a host in `inventory.json`: a Mac laptop, an iPhone, an iPad or an Apple TV with one Wi-Fi interface. Its network there decides the SSID: `home-private` is `homelab`, `home-iot` is `gummiglen` (`openwrt/wlans.nix`).
- The passphrase comes from `openwrt/gruffi/secrets.yaml`, so the workstation key is needed (YubiKey or 1Password).
- A device with a DHCP reservation gets the private Wi-Fi address turned off, because the reservation is for the hardware address. On all others the profile leaves it to the device. `--private-address` chooses it, see below.
- `--json` prints the path, identifiers and payloads instead (`schemaVersion` 1), never the passphrase.

!!! note "The file holds the passphrase in plain text"
    The recipe refuses to write into a git checkout. Delete the file after installing, on the device too.

## Private Wi-Fi address

```sh
just apple-profile iphone-example ~/Downloads --private-address off
```

Apple's profile format has only one switch for it, on or off:

| Value | What the profile does |
| --- | --- |
| `off` | Turns the private address off; the device uses its hardware address. |
| `fixed` | Turns the private address on. For a new network with strong security, like all of ours, the device then takes **Fixed** by itself. |
| `rotating` | Turns the private address on. No profile can select **Rotating**: set it by hand on the device after installing, the command says so. |

- With `fixed` or `rotating`, a DHCP reservation no longer matches and the device gets another IP address. The command warns about it.
- If the device already knew the Wi-Fi, or if it is a Mac, check the value after installing: Apple describes turning it on only for iOS, watchOS and visionOS. It can be changed on the device at any time.
- Not on Apple TV: tvOS has no such switch.
- Give the option again when you create the file again, for a new passphrase for example.

## Create the DNS file { #dns }

```sh
just apple-profile iphone-example ~/Downloads --dns
```

This writes a second, separate profile, `iphone-example-dns.mobileconfig`. It is for the time NetBird is off: the device then sends its DNS queries over TLS to Freifunk München (`resolvers.nix`), without AdGuard's filtering.

- **Devices:** iPhone, iPad and Mac with version 27 or later. Apple TV and Watch have no such setting, the recipe refuses them.
- **No secret:** the file needs no workstation key and holds no passphrase.
- **At home:** on the Wi-Fi `homelab` the setting is off, and AdGuard answers as before. The rule goes by the Wi-Fi name. On a cable or on another Wi-Fi at home, the setting is on.
- **With NetBird on:** NetBird's DNS wins: mesh names resolve and AdGuard sees the queries (tested on iphone-example, 2026-12-24). Apple's schema has no rule for this, so check it again after a major iOS or NetBird update.
- **Fallback:** `AllowFailover` is on. If Freifunk München does not answer, the device uses the DNS server of the network it is in, unencrypted and without a notice. Without the fallback, there would be no DNS at all in a network that blocks DNS over TLS, and the sign-in page of a hotel Wi-Fi might not open.

## Install it

### iPhone, iPad

1. Send the file with AirDrop and accept it.
2. Open Settings, tap **Profile Downloaded** (or General > VPN & Device Management).
3. Tap **Install**, enter the passcode and confirm the warning: the profile is not signed.

### Mac

1. Double-click the file.
2. Open System Settings > General > Device Management, double-click the profile and install it.

### Apple TV

Install the file with Apple Configurator on the Mac, with the Apple TV paired in it. Do not choose **Prepare**: that erases the device.

## Change or remove it

- **New passphrase or DNS server:** create the file again and install it the same way. The identifiers stay the same, so it replaces the installed profile.
- **Remove:** delete the profile where it is listed. Wi-Fi and DNS are separate profiles, so one can go without the other. Without the Wi-Fi profile, the device forgets this Wi-Fi, unless it also knows it from joining by hand.

## Work devices

The recipe also works for the devices under the employer's MDM. That MDM may forbid profiles installed by hand, and it can list the installed ones by name. If it forbids them, join the Wi-Fi by hand (`just wifi-qr homelab`).

The DNS profile may conflict with the employer's VPN: names that exist only inside it may not resolve. The recipe prints a note about this. If it happens, remove the DNS profile.
