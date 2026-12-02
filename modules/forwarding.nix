# Filtered IP forwarding (networking.forwardFilter): the forward-filter
# module of the input netbird-extras (github.com/tioan/nixos-netbird-extras,
# admin/nixlab#763). Kept as a file of its own so that every importer -
# modules/netbird.nix, the exit node, ursalia, cuckoosegg, gw-remote - keeps its
# import; why the filter exists is in the module (admin/nixlab#311).
{ inputs, ... }:
{
  imports = [ "${inputs.netbird-extras}/modules/forward-filter.nix" ];
}
