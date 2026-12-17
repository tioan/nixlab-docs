# The NetBird group a host's setup key puts it in. Declared here, once, for
# the NixOS client (modules/netbird.nix) and zorlock's nix-darwin one
# (hosts/zorlock/netbird.nix). The flake collects it from every
# configuration and container into lib/host-roles.json (lib.hostRoles,
# `just host-roles`), which terraform/netbird reads to mint one setup key
# per host - so a new host is in the account's list without editing Tofu.
{ lib, ... }:
{
  options.services.netbirdMesh.setupKeyGroup = lib.mkOption {
    type = lib.types.str;
    default = "servers";
    example = "hackspace-devices";
    description = ''
      NetBird group the host's setup key assigns (terraform/netbird,
      setup_key_groups). "servers" for the lab's own hosts; a host on
      hardware others administer or at another site gets a lesser group.
    '';
  };
}
