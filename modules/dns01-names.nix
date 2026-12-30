# Names a host answers ACME DNS-01 challenges for outside of
# security.acme.certs: a Caddy of its own (nix-darwin has no security.acme),
# or a DNS-01 proxy that writes challenges for other clients with this
# host's DNS provider token.
#
# Only a declaration - nothing here acts on it. Whatever scopes the host's
# token reads it together with security.acme.certs; in this lab that is
# lib.dns01Names (lib/outputs/dns01-names.nix), which feeds
# terraform/desec-tokens.
# Plain option module, so it works on NixOS and nix-darwin alike.
#
# Delegation (admin/nixlab#623): a name in a zone the host's token cannot
# write (another DNS account) gets its challenge delegated by CNAME into the
# host's own zone - `_acme-challenge.<name>` CNAME
# `_acme-challenge.<name>.<suffix>` - and the token is scoped to the target
# instead. lego follows the CNAME by itself. `dns01.resolve` maps a name to
# the one whose challenge the token writes; publishing the CNAMEs is up to
# the module that knows the certificates (modules/acme.nix in this lab).
{ config, lib, ... }:
let
  cfg = config.dns01;
  inZone = zone: name: name == zone || lib.hasSuffix ".${zone}" name;
in
{
  options.dns01 = {
    extraNames = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "app.example.org" ];
      description = ''
        Fully qualified names whose `_acme-challenge` TXT record this host
        writes besides the names of its `security.acme.certs`. Its DNS
        provider token needs write access to exactly these records.
      '';
    };

    delegation = {
      zones = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [ "customer.example" ];
        description = ''
          Zones this host's DNS provider token cannot write. A certificate
          name in one of them is answered through a CNAME from its
          `_acme-challenge` record to the same record under
          `delegation.suffix`.
        '';
      };
      suffix = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "host.example.org";
        description = ''
          A name in a zone the token can write, under which the delegated
          challenges live: `<name>.<suffix>`. Required when
          `delegation.zones` is not empty.
        '';
      };
    };

    resolve = lib.mkOption {
      type = lib.types.functionTo lib.types.str;
      readOnly = true;
      default =
        name:
        if lib.any (z: inZone z name) cfg.delegation.zones then
          "${name}.${cfg.delegation.suffix}"
        else
          name;
      defaultText = lib.literalExpression ''name: "<name>.''${delegation.suffix}" in a delegated zone, else name'';
      description = ''
        The name whose `_acme-challenge` record the token writes for a
        certificate name: the name itself, or its delegation target.
      '';
    };
  };

  config.assertions = [
    {
      assertion = cfg.delegation.zones == [ ] || cfg.delegation.suffix != null;
      message = "dns01.delegation.zones is set, dns01.delegation.suffix is not";
    }
  ];
}
