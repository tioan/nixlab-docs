# Names this host serves only over the mesh: each gets a NetBird DNS zone
# of its own with an A and an AAAA record pointing at this peer, and no
# public record (terraform/netbird/mesh-services.tf).
#
# Only a declaration - nothing here acts on it. lib.hostRoles
# (lib/outputs/host-roles.nix) collects it into lib/host-roles.json (`meshNames`), which
# terraform/netbird reads; a name served by several hosts gets one record
# per host. Plain option module, so it works on NixOS and nix-darwin alike.
#
# Who sets it: lab.vhosts with meshOnly (modules/web-baseline.nix) and the
# docs site (modules/docs-site.nix) on their own; everything else that
# terminates TLS for a mesh name without lab.vhosts (a Caddy, Traefik)
# sets it by hand (admin/nixlab#859).
{ lib, ... }:
{
  options.lab.meshNames = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    example = [ "app.homelab.example" ];
    description = ''
      Fully qualified names, directly below the mesh services' domain, that
      resolve to this host inside the mesh only.
    '';
  };
}
