# The listeners on this host that a NetBird reverse proxy service outside
# grammi dials (terraform/netbird/reverse-proxy.tf, admin/nixlab#2426).
#
# A declaration next to the listener: the module that opens the port sets
# lab.proxyBackends.<service>.port from the same let binding, so the port is
# typed once. lib.proxyBackends (lib/outputs/proxy-backends.nix) collects
# every host's entries, `just proxy-backends` writes them to
# terraform/netbird/proxy-backends.json, which Tofu reads for the targets'
# ports, and the flake check proxy-backends fails while that file is out of
# date. That proves the JSON is fresh, not that Tofu applied it: the hosts
# deploy by pull, so a merged port change without `just netbird-apply` goes
# live in the night and the name answers 502. Run the apply right with the
# change.
#
# <service> is the key of the service in reverse-proxy.tf (underscores, as
# in proxy-names.json). grammi's own services are not listed here: the proxy
# dials them all at Traefik's apps entrypoint (hosts/grammi/proxy-services.json).
{ config, lib, ... }:
let
  cfg = config.lab.proxyBackends;
  isLoopback =
    addr: addr == "localhost" || addr == "::1" || addr == "[::1]" || lib.hasPrefix "127." addr;
  # Every port an nginx vhost of this host serves TLS on at a non-loopback
  # address: the proxy dials the mesh address, so a loopback or plain-HTTP
  # listener on the same port does not count.
  nginxPorts = lib.unique (
    lib.concatMap (
      v:
      map (l: l.port) (lib.filter (l: (l.ssl or false) && !(isLoopback (l.addr or ""))) (v.listen or [ ]))
    ) (lib.attrValues (config.services.nginx.virtualHosts or { }))
  );
  notListened = lib.filterAttrs (_: b: !(lib.elem b.port nginxPorts)) cfg;
in
{
  options.lab.proxyBackends = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule {
        options.port = lib.mkOption {
          type = lib.types.port;
          example = 8099;
          description = "Port of the TLS listener the proxy dials on this host's mesh address.";
        };
      }
    );
    default = { };
    example = {
      karakeep.port = 8099;
    };
    description = ''
      NetBird reverse proxy services (their keys in
      terraform/netbird/reverse-proxy.tf) whose target is a listener on
      this host, with its port.
    '';
  };

  # A declared port without a TLS nginx listener on a non-loopback address
  # is a typo or a stale entry: the proxy would answer 502.
  config = lib.mkIf (cfg != { }) {
    assertions = [
      {
        assertion = notListened == { };
        message = "lab.proxyBackends: no TLS nginx listener (non-loopback) on the port of ${
          lib.concatStringsSep ", " (lib.mapAttrsToList (n: b: "${n} (${toString b.port})") notListened)
        }";
      }
    ];
  };
}
