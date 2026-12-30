# Manage Apple devices with the MDM server

NanoHUB on grammi manages Apple devices over Apple's MDM protocol: it installs profiles and reads device information. It is a pilot with one Apple TV, `apple-tv-schlafzimmer` (admin/nixlab#2268).

## Where things are

| What | Where |
| --- | --- |
| Package, module | `pkgs/nanohub.nix`, `modules/nanohub` |
| Host part, public routes, probe | `hosts/grammi/nanohub.nix` |
| Public paths | `terraform/netbird/reverse-proxy.tf` (`mdm_paths`) |
| Certificates (public) | `secrets/mdm-ca.crt`, `mdm-intermediate.crt`, `mdm-webhook.crt`, `mdm-push.pem` |
| Keys (sops) | `hosts/grammi/nanohub.yaml`, `secrets/mdm-push.yaml`, `secrets/mdm-ca.yaml` (root key, never on a host) |
| Dashboard | Apps / Apple MDM |
| VM test | `just test-vm nanohub` |

## What is public

A device cannot sign in at the proxy, so two routes of `mdm.homelab.example` are open:

- `PUT /mdm/`: takes only messages signed with a certificate of our CA.
- `/scep/mdm`: gives a device its certificate, for a one-time challenge that is valid for one hour.

Everything else is a 404, also after the login and from the mesh. The API is only for root on grammi.

The server may install profiles and read information. It may not lock or erase a device: these rights are left out of the profile, and Apple does not allow adding them later.

## Enrol a device

1. On the Mac, make a profile. The name is the device's name in `inventory.json`:

    ```bash
    ssh grammi sudo nanohub-enroll apple-tv-schlafzimmer > ~/Downloads/apple-tv-schlafzimmer.mobileconfig
    ```

2. Install it on the device within an hour, on an Apple TV with Apple Configurator on the Mac.
3. The dashboard shows one more device after at most five minutes.
4. Delete the file. Until it is used or an hour has passed, it enrols whoever has it.

To leave, remove the profile on the device.

## When a certificate expires

The alert MdmCertificateExpiring comes 30 days ahead and names the certificate.

- **push:** renew it in the Apple Push Certificates Portal with the same Apple Account, never create a new one: that has another topic, and every device would have to be enrolled again. Replace `secrets/mdm-push.pem`, deploy grammi.
- **device:** make a new profile with `nanohub-enroll` and install it on the device. Not tried yet; if the device refuses it, remove the old profile first.
- **scep, webhook:** valid until 2031, the root until 2036. There is no recipe to renew them yet. Both are signed by the root, so the devices stay enrolled.
