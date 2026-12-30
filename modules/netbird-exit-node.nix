# The lab side of the NetBird exit node (modules/exit-node.nix of the input
# netbird-extras, github.com/tioan/nixos-netbird-extras, admin/nixlab#763).
# aldrin and zummi import this file and set services.netbirdExitNode.{enable,
# wanInterface}; which peers may use them and the IPv4/IPv6 routes are in
# terraform/netbird/exit-nodes.tf.
#
# Both hosts set their v6 address and default route statically, which is
# what the module's accept_ra guard is for: seen on zummi under ifstate
# (before #664), ens6 at 2 and the kernel logging "ICMPv6: RA:
# ndisc_router_discovery failed to add default route" on every RA (216 a
# day). networkd writes its 0 only when it configures the link
# (modules/networkd.nix), so the guard stays for a client restart in
# between (#664 stage 5).
#
# The counters' first version counted the host's own WireGuard packets
# (#367); seen on aldrin on 2026-10-25 that counters on the forward hook stay
# at 0 behind NetBird's accept rules. Filtered forwarding: #311.
{ inputs, ... }:
{
  imports = [
    "${inputs.netbird-extras}/modules/exit-node.nix"
    ./textfile-metrics-lab.nix
  ];

  # The lab's client (modules/netbird.nix): unit netbird-mesh, interface
  # nb-mesh.
  services.netbirdExitNode.client = "mesh";
  # Without the lab's nixlab_: the "Exit nodes" panels of
  # hosts/grammi/dashboards/network/netbird.json read netbird_exit_node_*.
  services.netbirdExitNode.metricPrefix = "";
}
