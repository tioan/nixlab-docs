---
title: netdebug – the network test box
---

# netdebug – the network test box

This page describes the network test box: a NanoPi R5S that runs NixOS headless for network debugging and testing (admin/nixlab#1861). It covers the layout, the port names, the fallback access, what to do when the box is lost and how to capture remotely. The behaviour is specified in `modules/netdebug/SPEC.md`; the module is `modules/netdebug/`, the programs are `pkgs/netdebug/`.

## Layout

The box has two sides, kept apart by a network namespace.

- The **test side** is the default namespace. It holds the two 2.5G ports `t1` and `t2`. A shell, also one reached over SSH, lands here.
- The **management side** is the namespace `mgmt`. It holds only the 1G port `mgmt` and a declared management uplink (a phone or USB adapter). DHCP, IPv4 link-local, mDNS, time sync, `nix-daemon` and, if enabled, NetBird run here.
- SSH listens in `mgmt` only. `sshd` itself runs on the test side, so a login shell sees the test ports.
- Nothing routes between the two sides. A namespace is no protection against root.

```mermaid
flowchart LR
  admin[Admin Mac] -- SSH, mDNS --> mgmt
  subgraph box[netdebug box]
    subgraph ns[namespace mgmt]
      mgmt[mgmt 1G]
    end
    subgraph test[test side]
      t1[t1 2.5G]
      t2[t2 2.5G]
      shell[login shell]
    end
  end
  t1 --- dut[network under test]
  t2 --- dut
```

The test ports start **passive**: link up, no address, not one frame sent. `netdebug-settings` changes their mode at run time; `netdebug-fw` opens the test firewall for a limited time.

## Port names and case labels

The names come from systemd `.link` files that match the hardware path, so they do not depend on probe order.

| Name | Speed | Case label | Side |
| --- | --- | --- | --- |
| `mgmt` | 1G | to be confirmed on the hardware | management |
| `t1` | 2.5G | to be confirmed on the hardware | test |
| `t2` | 2.5G | to be confirmed on the hardware | test |

The board layer sets the matches. The mapping to the labels is filled in after the hardware test of #1861.

## Fallback access

- **Status screen:** the first console (HDMI) shows the host name, the image version, the mDNS name and every port with its link state. The management addresses are on it, so you can read where to connect. It needs no login and shows no secret.
- **Direct cable:** the `mgmt` port takes an IPv4 link-local address (169.254.0.0/16) without a DHCP server. A Mac on a direct cable reaches it as `<hostname>.local`.
- **Serial console:** the serial port keeps a getty. How a login works there is still open (see `SPEC.md`, "Open questions"): the login user has no password.

## Read-only system

The system partition is never written while the box runs. Root is a tmpfs, the Nix store is a read-only squashfs image under a tmpfs overlay, and the journal stays in RAM. Only the partition `persist` survives a reboot: SSH host key, machine ID, saved clock, saved settings and, if enabled, the NetBird state. A power cut at any moment leaves a bootable system.

Updates mean writing the image again (SD card or rescue boot) until #2045 brings A/B updates.

## When the box is lost

The host key and, if enabled, the NetBird state lie **unencrypted** on `persist`. The board has no TPM. If the box is lost or stolen:

1. Remove its NetBird peer in the NetBird management (only if NetBird was enabled).
2. Drop its SSH host key from the known hosts of the admin machines.
3. Nothing else: the authorised keys on the box are public keys only, and the image holds no setup key.

## Remote capture with Wireshark

Wireshark runs on the Mac, not on the box. Capture over SSH with `dumpcap`, which the login user may run without root:

```sh
ssh netdebug@<hostname>.local dumpcap -i t1 -w - -q | wireshark -k -i -
```

Use a capture filter on the box (`-f 'not port 22'` is not needed: SSH runs on `mgmt`, not on the test port).

## Virtual box

`just netdebug-vm` is not there yet. Until then, the interactive test driver gives the same two-box setup:

```sh
nix build .#legacyPackages.x86_64-linux.netdebug-tests.isolation.driverInteractive
result/bin/nixos-test-driver
```
