# Lab-wide constants that several modules and hosts need, declared once.
# The values are set from inventory.json by profiles/common.nix and
# profiles/pulled.nix;
# this file only declares them, so the modules that read them stay free of
# lab values.
#
# The mesh ranges and the OIDC issuer (admin/nixlab#319), the S3 endpoint
# of the restic jobs (modules/restic-lab.nix, #318) and the public addresses
# (admin/nixlab#839): a host's own in lab.publicAddress, set in its
# configuration, and every host's in lab.publicAddresses, read back from
# lib/public-addresses.json (written by `just public-addresses` from the
# configurations, so a host never has to evaluate another).
{ config, lib, ... }:
let
  cfg = config.lab;
in
{
  options.lab.mesh = {
    ipv4 = lib.mkOption {
      type = lib.types.str;
      example = "100.64.0.0/10";
      description = "IPv4 range of the mesh overlay every peer gets its address from.";
    };

    ipv6 = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "fd12:3456:789a:1::/64";
      description = "IPv6 range of the mesh overlay; null when it has none.";
    };

    networks = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      readOnly = true;
      default = [ cfg.mesh.ipv4 ] ++ lib.optional (cfg.mesh.ipv6 != null) cfg.mesh.ipv6;
      defaultText = lib.literalExpression "[ config.lab.mesh.ipv4 config.lab.mesh.ipv6 ]";
      description = "Both ranges as a list, for allow lists.";
    };
    adminPeers = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = lib.flatten (
        builtins.attrValues (builtins.fromJSON (builtins.readFile ../terraform/netbird/admin-peers.json))
      );
      defaultText = lib.literalExpression "every address in terraform/netbird/admin-peers.json";
      description = ''
        Mesh addresses (IPv4 and IPv6) of the admin devices, the NetBird group
        admin-workstations (terraform/netbird/admin-peers.tf). `just
        netbird-apply` writes admin-peers.json; this option is the one place
        that turns it into a list for modules that need all of them (sshd's
        penalty exemption, modules/ssh.nix). Empty only before the first apply.
      '';
    };
  };

  options.lab.oidc.issuer = lib.mkOption {
    type = lib.types.str;
    example = "https://auth.example.org";
    description = ''
      Issuer URL of the lab's OIDC provider (Pocket ID), without a trailing
      slash. Discovery, authorize and token endpoints hang off it.
    '';
  };

  options.lab.s3.endpoint = lib.mkOption {
    type = lib.types.str;
    example = "https://s3.example.org";
    description = "URL of the lab's S3 store (Garage), without a bucket.";
  };

  options.lab.publicAddress = {
    ipv4 = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "192.0.2.10";
      description = ''
        This host's static public IPv4 address, without a prefix length;
        null for a host without one (behind NAT, a dynamic line). Collected
        for every host by the flake's lib.publicAddresses.
      '';
    };

    ipv6 = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "2001:db8::10";
      description = "This host's static public IPv6 address, without a prefix length; null for none.";
    };
  };

  options.lab.publicAddresses = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule {
        options = {
          ipv4 = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
          };
          ipv6 = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
          };
        };
      }
    );
    default = { };
    example = {
      web1 = {
        ipv4 = "192.0.2.10";
        ipv6 = "2001:db8::10";
      };
    };
    description = ''
      Every host's static public addresses by host name, for allow lists
      that cover the other hosts too. Set from a file the configurations
      are rendered into, not by reading other hosts' configurations.
    '';
  };
}
