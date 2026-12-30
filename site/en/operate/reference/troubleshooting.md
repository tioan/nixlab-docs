# Troubleshooting

- After a `nixos-rebuild`, `systemctl --failed` says nothing about the past – the switch clears failed states. Use `journalctl -u <unit>` instead.
- Mesh down (grammi gone, gusto off the mesh): root on aldrin, grammi, sunni and zummi only through the provider console with `just root-password-show <host>`. The IONOS console (zummi) takes no paste: click into the black picture first, then let `just root-password-type zummi` type the password – see [break-glass](../../network/explanation/network.md).
- Network of a NixOS host (systemd-networkd since #664): `networkctl` lists the links – managed ones `routable (configured)`, `nb-mesh`, `ve-*`, `podman*` `unmanaged` on purpose; `networkctl status <if>` shows addresses, routes and the `.network` file, `journalctl -u systemd-networkd` the history. Routes and policy rules of NetBird are foreign state networkd leaves alone (`ManageForeign* = false`). Change the network only with `just try-confirm <host> 10 rollback=reboot` ([Test a branch on a host before merging](../how-to/try-branch.md)); if a host does not come back, the boot menu's previous generation, then the provider console (VMs) or the local console (NUCs).
- Tofu recipes refuse to run against an empty state, so no second `servers` group or set of tokens gets created.
- WLAN on tummi: `iw dev wlo1 link` shows band, signal and PHY mode. The router's 5 GHz radio is on channel 36-48 (no DFS) with a 100 TU beacon interval; band, signal, rates and PHY mode also go to VictoriaMetrics (node_exporter `wifi` collector plus `wifi_link_*`), Grafana dashboard "Network / Wi-Fi".
- After a network change NetBird can keep a dead P2P path for minutes while still showing `Connected` (seen on ursalia, 2026-10-19). Fix: `systemctl restart netbird-mesh` on the host; if the mesh is down, through the provider console on aldrin, grammi, sunni and zummi, on the home hosts (ursalia, tummi) only from the home LAN or on site.
- A proxy service hangs at "Issuing certificate…" in the NetBird dashboard or fails the TLS handshake from outside ("internal error"): `just netbird-proxy-certs` – requests the names without a certificate from outside and restarts `netbird-proxy` on grammi (NetBird discussion #7118). Also runs at the end of `just netbird-apply`.
- A host restarted with no shutdown in the journal: look for the hardware watchdog in the previous boot, `journalctl -b -1 -k | grep -i watchdog` ("watchdog did not stop!" means some process armed it and let go without the magic close). Where `services.hardwareWatchdog` is on, systemd holds the device and any other process gets EBUSY; `fuser -v /dev/watchdog0` shows who holds it, `wdctl` the timeout. Test: `kill -SEGV 1` must reset the host within one timeout (#117).

## One client loses a host: a ban or an outage { #crowdsec-ban }

A CrowdSec ban looks like an outage from the banned address, and only from there. Before anything else, ask from another host:

```bash
ssh aldrin 'ping -c 2 grammi.homelab.example; curl -sm 8 -o /dev/null -w "%{http_code}\n" https://mesh.homelab.example/'
```

If grammi answers there (`200`), it is up and the client is banned. On grammi a banned client keeps the mesh ([what stays open](../../network/explanation/access.md#crowdsec-ban)), so the ban can be found and lifted over it. `decisions list` shows the host's own bans with address, scenario and time left:

```bash
ssh grammi cscli decisions list
```

```bash
ssh grammi cscli decisions delete --ip <address>
```

Without any mesh, `admin` gets in on the public addresses, but not from the banned address to grammi itself: go through aldrin, with agent forwarding, because sshd allows no TCP forwarding on the public address (`-J` works only while the mesh link to aldrin is up). sudo asks for the password:

```bash
ssh -A -t -o User=admin -o HostName=aldrin.homelab.example -o HostKeyAlias=aldrin.peer.homelab.example aldrin ssh -t -o HostKeyAlias=grammi admin@grammi.homelab.example sudo cscli decisions list
```

```bash
ssh -A -t -o User=admin -o HostName=aldrin.homelab.example -o HostKeyAlias=aldrin.peer.homelab.example aldrin ssh -t -o HostKeyAlias=grammi admin@grammi.homelab.example sudo cscli decisions delete --ip <address>
```

A ban by a scenario ends by itself after 4 hours.

Next: [Network & access](../../network/index.md).
