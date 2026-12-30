# The lab's DNS declarations for the dnscontrol input (services.dnscontrol,
# admin/nixlab#839):
#  - a host with public addresses (lab.publicAddress) gets A/AAAA records
#    under its name in networking.domain;
#  - lab.dnsAliases: further names of the host's services in that zone,
#    as CNAMEs to the host's name.
# lib.dnsRecords (lib/outputs/dns-records.nix) renders every host's
# declarations into dns/generated.js. Anything else (another zone, an
# apex) goes straight into services.dnscontrol.records.
{ config, lib, ... }:
let
  a = config.lab.publicAddress;
  domain = config.networking.domain;
in
{
  options.lab.dnsAliases = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule {
        options.ttl = lib.mkOption {
          type = lib.types.nullOr lib.types.ints.positive;
          default = null;
          description = "TTL in seconds; null keeps the zone's default.";
        };
      }
    );
    default = { };
    example = {
      "cloud.homelab.example" = { };
    };
    description = ''
      Public names (fully qualified, in networking.domain) of services on
      this host: each becomes a CNAME to the host's own name.
    '';
  };

  config = {
    assertions = map (fqdn: {
      assertion = lib.hasSuffix ".${domain}" fqdn;
      message = "lab.dnsAliases: ${fqdn} is not in ${domain}";
    }) (lib.attrNames config.lab.dnsAliases);

    services.dnscontrol.address = lib.mkIf (a.ipv4 != null || a.ipv6 != null) {
      zone = domain;
      name = config.networking.hostName;
      inherit (a) ipv4 ipv6;
    };

    services.dnscontrol.records = lib.mapAttrsToList (fqdn: alias: {
      zone = domain;
      name = lib.removeSuffix ".${domain}" fqdn;
      type = "CNAME";
      value = config.networking.hostName;
      inherit (alias) ttl;
    }) config.lab.dnsAliases;
  };
}
