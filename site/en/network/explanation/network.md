# Network

- **NetBird mesh** (`192.0.2.0/24` and `2001:db8:203:0::/64`, peer names under `peer.homelab.example`): control plane on grammi, login via Pocket ID. Private range (RFC 1918) instead of CGNAT, because tailscaled dropped packets from 100.64/10 while both clients ran in parallel; renumbering now would move every peer.
- **Groups:** `servers` (all hosts except cuckoosegg), `hackspace-devices`, `remote-devices` (gw-remote, [site gateway](site-gateway.md)), `admin-workstations` (MacBook), plus person groups from Pocket ID.
- **Home LAN** (`198.51.100.0/24`): routed through ursalia (metric 100), with the two Apple TVs as fallback (group `home-routers`, metric 200, own setup key via `just netbird-router-key`, owned by nobody, in no policy); for group `home-lan`, not for devices that are already at home (posture check `not-at-home`). Rosenpass is off mesh-wide for good (since 2026-10-24, deprecated upstream, see [macOS hosts](../../hosts/explanation/macos-hosts.md#netbird-on-the-two-macs)); "Quantum-Resistance" in the Apple TVs' app belongs off as well.
- **Travel router** (Mudi 7, GL.iNet GL-E5800): peer `mudi7`, group `travel-routers`, own setup key via `just netbird-key-mudi7`, owned by nobody and in no policy for now. The OpenWrt package only ships NetBird 0.24.3; the binary is swapped by hand for the `linux_arm64` release at the mesh's version (`terraform/netbird/travel-router.tf`).
- **TECHO5** (Echo Show 8 on the TECHO5 firmware, for now the test unit "TECHO5 Test"): group `techo5`, own setup key via `just netbird-key-techo5`, pasted on the device's setup page (Network → NetBird), owned by nobody. Home Assistant reaches the ESPHome API (TCP 6053), `admin-workstations` the setup page (TCP 8181), SSH and ping; TECHO5's own firewall lets in nothing more from the mesh anyway, and the device takes no DNS or routes from it. As a test device that is often off it is not counted among the expected peers (`terraform/netbird/techo5.tf`).
- **ursalia's uplink:** since 2026-11-02 a 2.5G cable (`enp46s0`, `hosts/ursalia/lan.nix`) into the home LAN's main network, DHCP without a reservation. The WLAN (Intel AX211, `modules/home-wifi.nix`) is off: on the Flint 4 the association failed because the 5 GHz network advertises SAE H2E, and wpa_supplicant needs the passphrase in its own configuration for that, which `ext_password` keeps out of it ("SAE: Could not find PT for group 19"). WLAN as a standby next to the cable is left out on purpose: both links up at once is what NetBird handled badly on the M720q.
- **zorlock's uplink:** WLAN as well (`en1`, Broadcom); `hosts/zorlock/wifi.nix` makes sure `homelab` is a preferred network (`networksetup`, only ever adds it, passphrase via sops in `hosts/zorlock/wifi.yaml`). nix-darwin has no Wi-Fi module; band choice stays with macOS.
- **Exit nodes and IPv6:** aldrin and zummi as exit nodes for the group `exit-nodes`; the mesh is dual stack (`2001:db8:203:0::/64`) – see [Exit nodes & IPv6](#exit-nodes).
- **Hackspace:** routed through cuckoosegg for `hackspace-access`. cuckoosegg itself may only reach grammi's ingest (TCP 8437, vmauth: write only, as itself) and may only be reached from the MacBook via SSH.
- **Hackspace names per device:** the domain resource `hackspace-names` (`*.internal.hackspace.example`, since 2026-11-13) gives `hackspace-access` devices outside the Hackspace the Hackspace router's internal view: A records and ULAs instead of public GUAs only. The NetBird client sends the queries to the DNS forwarder on cuckoosegg and routes every answered address, IPv4 and IPv6, through cuckoosegg. Selected by default; switch it off in the Networks menu or with `netbird networks deselect hackspace-names` to get the public view back. Inside the Hackspace the posture check `not-in-hackspace` applies. The apex `internal.hackspace.example` stays public. cuckoosegg takes DNS only from the Hackspace router via DHCPv4, not from router advertisements – a second device in VLAN 10 announces itself as DNS server there and returns no A records.
- **Break-glass while the mesh is down** (grammi gone, gusto off the mesh): for the hosts with a public address (aldrin, grammi, zummi), jump through admin on the host's public name to the host's own mesh address, `ssh -i ~/.ssh/pub/<host>.homelab.example.pub -J admin@<host>.homelab.example root@<own nb-mesh address>` (the address: `ip -4 -o addr show dev nb-mesh` as admin). root gets in because the connection arrives on the mesh address (`modules/ssh.nix`); no working mesh is needed, only the address still on `nb-mesh` – not after a reboot during the outage. Then: provider console (realtox: aldrin, grammi; IONOS: zummi) with the root password from `just root-password-show <host>`. Both rehearsed on 2026-11-15. Tailscale, the earlier break-glass, is gone since [nixlab#360](https://github.com/admin/nixlab/issues/360).

## Exit nodes & IPv6 { #exit-nodes }

aldrin and zummi are exit nodes: a client can send all its traffic, IPv4 and IPv6, through one of them and then appears on the internet with that host's public address. The two sit with different providers (realtox in Düsseldorf, IONOS in Berlin), hence two separate routes instead of one HA route – the client picks its way out. Configuration: `terraform/netbird/exit-nodes.tf` (routes, policy) and `modules/netbird-exit-node.nix` (hosts); which hosts get routes follows from `services.netbirdExitNode.enable` via `lib/host-roles.json`.

<figure class="nx-diagram">
<svg viewBox="0 0 680 420" role="img" aria-label="A client in the group exit-nodes sends all its IPv4 and IPv6 traffic through the NetBird tunnel to either aldrin or zummi; the exit node masquerades it to its public addresses at realtox or IONOS" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-teal rect{fill:#e1f5ee;stroke:#0f6e56}.nx-teal .nx-t{fill:#04342c}.nx-teal .nx-s{fill:#0f6e56}.nx-blue rect{fill:#e6f1fb;stroke:#185fa5}.nx-blue .nx-t{fill:#042c53}.nx-blue .nx-s{fill:#185fa5}.nx-coral rect{fill:#faece7;stroke:#993c1d}.nx-coral .nx-t{fill:#4a1b0c}.nx-coral .nx-s{fill:#993c1d}</style>
<text class="nx-t" x="16" y="24">Exit nodes: one client, two ways out</text>
<text class="nx-s" x="16" y="42">The client picks one of the two, v4 and v6 always together</text>
<text class="nx-s" x="86" y="72" text-anchor="middle">Client</text>
<text class="nx-s" x="266" y="72" text-anchor="middle">NetBird mesh</text>
<text class="nx-s" x="446" y="72" text-anchor="middle">Exit node</text>
<text class="nx-s" x="596" y="72" text-anchor="middle">Internet as</text>
<path class="nx-line" d="M156 180 H176"/><path class="nx-line" d="M170 176 L176 180 L170 184"/>
<path class="nx-line" d="M356 180 H366 V120 H376"/><path class="nx-line" d="M370 116 L376 120 L370 124"/>
<path class="nx-line" d="M366 180 V240 H376"/><path class="nx-line" d="M370 236 L376 240 L370 244"/>
<path class="nx-line" d="M516 120 H528"/><path class="nx-line" d="M522 116 L528 120 L522 124"/>
<path class="nx-line" d="M516 240 H528"/><path class="nx-line" d="M522 236 L528 240 L522 244"/>
<a data-target="exit-nodes-use" tabindex="0" role="link" class="nx-teal"><rect x="16" y="145" width="140" height="70" rx="8" stroke-width="1"/><text class="nx-t" x="86" y="168" text-anchor="middle">Client</text><text class="nx-s" x="86" y="185" text-anchor="middle">group exit-nodes</text><text class="nx-s" x="86" y="202" text-anchor="middle">app or CLI</text></a>
<a data-target="mesh-ipv6" tabindex="0" role="link" class="nx-gray"><rect x="176" y="135" width="180" height="90" rx="8" stroke-width="1"/><text class="nx-t" x="266" y="159.5" text-anchor="middle">WireGuard tunnel</text><text class="nx-s" x="266" y="176.5" text-anchor="middle">192.0.2.0/24</text><text class="nx-s" x="266" y="193.5" text-anchor="middle">2001:db8:203:0::/64</text><text class="nx-s" x="266" y="210.5" text-anchor="middle">0.0.0.0/0 + ::/0</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-blue"><rect x="376" y="90" width="140" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="446" y="108" text-anchor="middle">aldrin</text><text class="nx-s" x="446" y="125" text-anchor="middle">exit-aldrin</text><text class="nx-s" x="446" y="142" text-anchor="middle">NAT44 + NAT66</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-blue"><rect x="376" y="210" width="140" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="446" y="228" text-anchor="middle">zummi</text><text class="nx-s" x="446" y="245" text-anchor="middle">exit-zummi</text><text class="nx-s" x="446" y="262" text-anchor="middle">NAT44 + NAT66</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-coral"><rect x="528" y="90" width="136" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="596" y="108" text-anchor="middle">realtox</text><text class="nx-s" x="596" y="125" text-anchor="middle">203.0.113.11</text><text class="nx-s" x="596" y="142" text-anchor="middle">2001:db8:11::2</text></a>
<a data-target="exit-nodes-hosts" tabindex="0" role="link" class="nx-coral"><rect x="528" y="210" width="136" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="596" y="228" text-anchor="middle">IONOS</text><text class="nx-s" x="596" y="245" text-anchor="middle">203.0.113.10</text><text class="nx-s" x="596" y="262" text-anchor="middle">2001:db8:10::1</text></a>
<a data-target="exit-nodes-who" tabindex="0" role="link" class="nx-gray"><rect x="16" y="300" width="204" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="118" y="318" text-anchor="middle">Who may</text><text class="nx-s" x="118" y="335" text-anchor="middle">Pocket ID group exit-nodes</text><text class="nx-s" x="118" y="352" text-anchor="middle">policy → exit-node-access</text></a>
<a data-target="exit-nodes-use" tabindex="0" role="link" class="nx-gray"><rect x="238" y="300" width="204" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="340" y="318" text-anchor="middle">Choice in the client</text><text class="nx-s" x="340" y="335" text-anchor="middle">skip_auto_apply: off until picked</text><text class="nx-s" x="340" y="352" text-anchor="middle">one toggle for v4 and v6</text></a>
<a data-target="exit-nodes-monitoring" tabindex="0" role="link" class="nx-gray"><rect x="460" y="300" width="204" height="60" rx="8" stroke-width="1"/><text class="nx-t" x="562" y="318" text-anchor="middle">Counters → Grafana</text><text class="nx-s" x="562" y="335" text-anchor="middle">nftables, postrouting</text><text class="nx-s" x="562" y="352" text-anchor="middle">Homelab / NetBird</text></a>
<text class="nx-s" x="16" y="390">Without a choice nothing changes: the client reaches the internet through its own uplink as before.</text>
<text class="nx-s" x="16" y="406">The overlay is ULA; the public addresses only come in through masquerade on the exit node.</text>
</svg>
</figure>

### Who may { #exit-nodes-who }

The Pocket ID group `exit-nodes`. Someone joins by being added to the group in Pocket ID (auth.homelab.example); within a minute the [group sync](access.md#group-sync) carries the membership over to the NetBird group of the same name and so to all of the person's devices. The policy `exit-nodes` lets only this group into the routes' access group `exit-node-access`. Deliberately not everyone: whoever uses an exit node shows up with the server's address.

### Using them { #exit-nodes-use }

The routes are present on every device of the group but off (`skip_auto_apply`) until one is picked – in the NetBird app under "Exit Node" or "Networks", or on the CLI:

```bash
netbird networks select exit-aldrin
```

```bash
netbird networks deselect exit-aldrin
```

Each exit node has two routes, `exit-aldrin` (`0.0.0.0/0`) and `exit-aldrin-v6` (`::/0`). A client from 0.81 on pairs them by name and shows them as one entry "0.0.0.0/0, ::/0": one toggle moves v4 and v6, no IPv6 leaks past the exit node through the client's own uplink. Check with `curl -4 ifconfig.co` and `curl -6 ifconfig.co`.

### On the hosts { #exit-nodes-hosts }

Routing and NAT are set up by the NetBird client itself: masquerade for v4 (NAT44) and v6 (NAT66) to the host's public addresses, the policy's ACL in its own nftables table. `modules/netbird-exit-node.nix` additionally turns on forwarding for both families, so it does not depend on the client. Reverse-path filtering stays "strict".

**Forwarding is filtered** (`modules/forwarding.nix`, #311) on every host that routes – aldrin, zummi, ursalia, cuckoosegg: the NixOS firewall's forward chain drops by default and lets new connections through along the pairs each role names, plus DNAT port forwards and ICMPv6 (except into nb-mesh, see the guard below) (exit node: nb-mesh → public interface; routing peer: nb-mesh → LAN; plus the gw-remote container to the internet on aldrin and the podman bridge on ursalia). A guard chain of its own drops anything new *into* nb-mesh from any other interface, ICMPv6 included. Why: NetBird's forward chain only judges traffic coming out of the mesh, and NetBird masquerades traffic from outside into the mesh as the routing host – before the filter, a device in the home LAN, in the Hackspace or on-link in a provider network reached mesh peers as that host by setting a single route (shown with a namespace neighbour on all four hosts). `just test-vm forwarding` checks the module in VMs, `just forward-probe <host>` repeats the neighbour test on the live host.

Why NAT66 rather than public addresses for the clients: a client's overlay address holds mesh-wide, whatever the exit node – a GUA out of aldrin's network would leave through zummi with a foreign source address. Besides, neither host has a routed prefix: aldrin's /64 is on-link, zummi has a /128.

### Dual stack in the mesh { #mesh-ipv6 }

Since 2026-10-25 the whole mesh is dual stack. Next to its address out of `192.0.2.0/24`, every peer gets one out of the ULA `2001:db8:203:0::/64` (`ipv6_enabled_groups` = All, `terraform/netbird/main.tf`). Peer names under `peer.homelab.example` and the service names (`garage-ui`, `dokumente`, `doku`, `ollama`, `acme`, `terraform/netbird/mesh-services.tf`) have AAAA next to A; NetBird serves AAAA only to peers that have v6 themselves. The Apple TVs (client 0.66) stay on v4.

The range sits next to `192.0.2.0/24` everywhere: root SSH (`modules/ssh.nix`), CrowdSec's whitelist, the docs site, garage-ui on aldrin, Paperless and Samba on ursalia, Traefik's `trustedIPs` on grammi, Caddy on zorlock. `admin-peers.json` lists v4 and v6 per device. A new allow list for the mesh gets both ranges.

When the groups in `ipv6_enabled_groups` change, NetBird hands out new v6 addresses. Tofu reads the services' AAAA records at plan time, so after such a change, or for a newly registered peer, it takes a second `just netbird-apply`.

### Monitoring { #exit-nodes-monitoring }

Each exit node counts the forwarded traffic per family and direction in an nftables table of its own and hands it to node_exporter as `netbird_exit_node_bytes_total` / `netbird_exit_node_packets_total`. In the dashboard "Homelab / NetBird", the section "Exit nodes" shows throughput and volume. The counters hang off `postrouting`, not `forward`: the NetBird client puts `iifname nb-mesh accept` at the top of every foreign forward chain, so counters behind it would never be reached.

### Provider from PR #215 { #netbird-provider-pr215 }

The released NetBird provider (up to v0.0.11) knows neither `ipv6_enabled_groups` nor `network_range_v6` and resets them on every apply of the account settings ([#243](https://github.com/netbirdio/terraform-provider-netbird/issues/243)). Until [PR #215](https://github.com/netbirdio/terraform-provider-netbird/pull/215) is released, `pkgs/terraform-provider-netbird.nix` builds the provider from v0.0.11 plus that PR and `terraform/netbird/env.sh` swaps it in through `dev_overrides`; Tofu warns about it on every run. To undo: remove the package file, its lines in `pkgs/default.nix` and in `ownPlatforms` (`flake.nix`) and the block in `env.sh`, then `tofu init -upgrade` ([open item](../../project/open-items.md)).

## DNS with AdGuard Home { #adguard }

AdGuard Home on ursalia (`hosts/ursalia/adguardhome.nix`, since 2026-11-01) filters DNS for the home LAN and for every person's device in the mesh. Upstream is the same DoT connection to Freifunk München as on every host. Chosen over Pi-hole (no DoT to the upstream without an extra service) and Technitium (configuration only through UI/API, kept in `/var/lib` instead of the flake).

| Who | How | Protocol |
| --- | --- | --- |
| Home LAN | gruffi hands out itself by DHCP and forwards to ursalia (except mgmt, [gruffi](../../hosts/reference/gruffi.md)) | DNS on 53 (redirected to 5354 by nftables), DoT/DoQ on 853 (`dns.homelab.example`), DoH through nginx (`https://dns.homelab.example/dns-query`) |
| People's devices in the mesh (`homelab`, `homelab_admins`) | NetBird nameserver group `adguard`, primary (`terraform/netbird/nameservers.tf`) | DNS on 5354 over the mesh address (policies `to-dns-udp`/`to-dns-tcp`, ursalia only); the hop runs inside WireGuard |
| Servers, Apple TVs, cuckoosegg, Home Assistant | not at all – their own resolver policy or the router | – |

- **Port 5354 instead of 53:** resolved's stub holds `127.0.0.53:53`, and AdGuard cannot open TCP on `0.0.0.0:53` next to it. Turning the stub off is no option (NixOS points `/etc/resolv.conf` at it), fixed addresses would need the mesh IP in the repo and `ip_nonlocal_bind` for the whole host. Hence: AdGuard on 5354, in the LAN nftables redirects 53 there, the NetBird group uses 5354 directly. On ursalia itself test with `dig @127.0.0.1 -p 5354`.
- **Mesh names** (`peer.homelab.example`, the zones from `mesh-services.tf`) are answered by the NetBird client itself and never reach AdGuard.
- **Hackspace names** (`*.internal.hackspace.example`) go to the forwarder on cuckoosegg instead of AdGuard while the resource `hackspace-names` is selected – see above.
- **The router's names:** AdGuard forwards `doku.homelab.example`, `mqtt.homelab.example` and `.lan` to the Flint 4, for the LAN only – see [below](#adguard-router-names).
- **ursalia itself** does not resolve through AdGuard but through the router directly (DHCP DNS ignored): an AdGuard failure must not take ursalia's NetBird and the route into the home LAN with it.
- **Configuration from Nix only** (`mutableSettings = false`): changes in the UI are gone after a restart. The UI is for the query log (7 days), statistics and a quick unblock.
- **Admin UI** at `adguard.homelab.example`: reverse proxy with SSO for `homelab_admins`, then AdGuard's own login (user `admin`). Both: besides the proxy, the admin workstations reach the listener on ursalia (port 8096, every port), and AdGuard should not depend on the policies staying this narrow – without its own login it would be open to anyone talking to that port directly.
- **Password:** plaintext only in 1Password; ursalia gets only the bcrypt hash (`hosts/ursalia/adguardhome.yaml`), which AdGuard puts into its configuration on start. New password: `just adguardhome-password`, store it in 1Password, commit, deploy ursalia.
- **Break-glass** without Pocket ID and the proxy: `ssh -L 3020:127.0.0.1:3020 root@ursalia.peer.homelab.example`, then `http://127.0.0.1:3020` with the password from 1Password.
- **ursalia down, in the mesh:** the nameserver group has FFMUC (`5.1.66.255`) as second server. NetBird asks it after AdGuard failed or did not answer within 2.5 s, so an outage costs the blocking, not name resolution. NetBird does not fall back to the device's own DNS by itself (macOS client 0.85.2, 2026-12-18). A failed server moves to the end of the list, so a client may stay unfiltered after ursalia is back, until its DNS configuration changes or NetBird restarts. In the LAN, gruffi takes over: it forwards to AdGuard and resolves by itself when AdGuard does not answer (nixlab#105).
- **gruffi** hands out itself as the DNS server and forwards to AdGuard with the client's address as ECS (`openwrt/gruffi/uci.nix`). For IPv6 ursalia has a fixed address in the home network's ULA, `<ULA /64>::53` on the cable (derived from `sites.home.ipv6Ula` and `ipv6SubnetId`, `hosts/ursalia/adguardhome.nix`). ursalia itself takes no announced DNS servers, neither by DHCPv4 nor by RA/DHCPv6.

### The router's names: conditional forwarding { #adguard-router-names }

Some names are answered by the router itself with a LAN address (a local entry), so they work directly at home and without internet – e.g. `mqtt.homelab.example` → Home Assistant. Since AdGuard is the LAN's DNS server, no device asks the router directly any more. AdGuard therefore passes these names on to the router (*conditional forwarding*) instead of knowing the addresses itself:

```nix
upstream_dns = [
  "tls://dot.ffmuc.net"                                   # everything else
  "[/doku.homelab.example/mqtt.homelab.example/lan/]198.51.100.1"  # these names: the router
];
```

- **Syntax:** `[/name1/name2/]server` applies to the names listed *and all names below them*; the most specific match wins. `[/sub.name/]#` takes a subname out again (back to the normal upstream).
- **Order of a query:** AdGuard's rewrites (here only `dns.homelab.example`) → blocklists → cache → matching upstream. What goes to the router is filtered too.
- **Why forwarding rather than rewrites:** the entries stay in *one* place, the router. No IP duplicated in the repo, changes on the router take effect at once – except for the cache: AdGuard keeps the answer for its TTL; if impatient: UI → Settings → DNS settings → Clear cache.
- **LAN only:** for the mesh ranges (`192.0.2.0/24`, `2001:db8:203:0::/64`) AdGuard has a persistent client "NetBird mesh" with upstreams of its own – ffmuc only. A client's own upstreams *replace* the global list entirely, so the forwarding line is absent there. A phone on the road gets the public answer for `mqtt.homelab.example` (reverse proxy) instead of 198.51.100.168, which it cannot reach from there.
- **Reverse lookups** (PTR for private addresses) also go to the router via `local_ptr_upstreams`, which knows the DHCP names; private PTR queries never leave the house.

**Adding a new local name:**

1. Create the entry on the router (Flint 4).
2. Add the name to the forwarding line in `hosts/ursalia/adguardhome.nix`, deploy ursalia. AdGuard does not know by itself which names the router overrides – without this step the LAN gets the public answer.
3. Check, in the LAN and in the mesh:

```bash
dig +short mqtt.homelab.example @ursalia.peer.homelab.example -p 5354
```

NetBird's counterpart are nameserver groups with `domains` (match domains): the same idea one level up, per peer group instead of per client address.

### Clients behind gruffi: ECS client identification { #adguard-ecs }

When a forwarder asks AdGuard on behalf of its clients, AdGuard sees only the forwarder: query log, statistics, per-client rules and upstreams all apply to it. For the home networks, which resolve through gruffi's dnsmasq (nixlab#105, option 4a′), AdGuard therefore takes the client's address from an EDNS Client Subnet (ECS) option that dnsmasq adds (`add-subnet=32,128`).

- **Patched AdGuard Home:** `use_client_addr_from_ecs` is not in any release yet. ursalia runs nixpkgs' AdGuard Home with eight patches (`pkgs/adguardhome-ecs/`, `pkgs.nixlab.adguardhome-ecs`). It is a permanent override, not a [hotfix](../../operate/how-to/hotfix.md); nixlab#416 tracks removing it once AdGuard Home ships it.
- **Only from trusted senders:** AdGuard believes ECS only from `trusted_proxies` (loopback for nginx, and gruffi's address in the server network) and only with a host prefix (`/32`, `/128`). Anyone else's ECS is ignored and removed, so a client cannot pose as another one. gruffi must send from exactly the trusted address (`server=<AdGuard>@<address>`): from any other address its queries show up as gruffi, not as the devices. gruffi's dnsmasq also needs `strip-subnet`, otherwise it passes on an ECS option the client sent itself.
- **Not passed on:** AdGuard removes the ECS option it used before forwarding, so LAN addresses never reach ffmuc. Without that patch, AdGuard passes ECS on unchanged, even with `edns_client_subnet` disabled (measured, nixlab#105).
- **dnsmasq cache:** with `add-subnet`, dnsmasq 2.93 answers nothing from its cache, so no answer is shared between clients and every query reaches AdGuard's log. `cachesize=0` is not needed.
- **Rate limit per client:** AdGuard's `ratelimit` counts the sender, so everything behind gruffi would share one limit. Our patch 0008 counts the ECS client instead. Over the limit such a query is not dropped but answered *truncated* (TC): the device asks again over TCP, which is not limited, and gets a filtered answer. A silent drop would look like an outage to gruffi's dnsmasq, which would send the retry to its unfiltered fallback (measured 2026-12-10: with a limit of 5 per second, 25 of 30 queries at once). So the limit slows a noisy device down, it does not lock it out.
- **Direct clients** (the mesh, DoT/DoH, in the server network queries to AdGuard's address) are unaffected.

**Credits:** the option is by elkrammer (Mauricio Massa), AdguardTeam/AdGuardHome#8571 ([0ebb59f](https://github.com/elkrammer/AdGuardHome/commit/0ebb59f02e9aa4593b2c64c61d34255beb6d2a0c), [1d449c0](https://github.com/elkrammer/AdGuardHome/commit/1d449c0460489a3affda5df80f6451bf6caf6b5f), [19e67b4](https://github.com/elkrammer/AdGuardHome/commit/19e67b4a25e6f92955551bfbddaffbc00fda4e1e)). The trusted-sender check, the host-prefix rule and per-client upstreams ([709e201](https://github.com/admin/AdGuardHome/commit/709e201890bdf0ea18516c422e224c265be0c78f), merged into #8571) and the removal before forwarding ([b18395b](https://github.com/admin/AdGuardHome/commit/b18395bd9b0ef862ec3dfd1303f77c7a3699ea68)) and of ECS from untrusted senders ([7891212](https://github.com/admin/AdGuardHome/commit/7891212c64491928a488be88bd5c61ba470ee073)), both elkrammer/AdGuardHome#2, are ours.

Next: [Access](access.md).
