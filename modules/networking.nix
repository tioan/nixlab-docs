# Networking baseline the rented VMs share (profiles/public-vm.nix): DNS
# over TLS. The host-specific part - which interface, which addresses, which
# gateways - is each host's nixlab.networking.interfaces, configured by
# systemd-networkd (modules/host-network.nix; ifstate until #664).
let
  inherit (import ../resolvers.nix) ffmuc;
in
{
  # No router advertisements in the kernel: modules/networkd.nix
  # (kernelRouterAdvertisements, off on every networkd host since #664
  # stage 5). Routing on these hosts is static; networkd installs the
  # default routes, and the kernel's accept_ra stays 0 on every link, also
  # the ones networkd leaves to other daemons (nb-mesh, aldrin's ve-gw-remote).
  # Seen on zummi before (under ifstate): the provider's RAs collided with
  # the static ::/0 via fe80::1 (kernel log "ICMPv6: RA:
  # ndisc_router_discovery failed to add default route").

  # DNS resolution goes through systemd-resolved, encrypted with DNS-over-TLS
  # to Freifunk München. DoT rather than DoH because resolved speaks it
  # natively - DoH would mean running a second daemon (blocky, cloudflared,
  # adguardhome) that resolution then depends on.
  #
  # The `#dot.ffmuc.net` suffix is not decoration: it is the name resolved
  # validates the server certificate against. Without it there is a TLS
  # connection but no proof of who is on the other end.
  #
  # DNSOverTLS = "true" is strict on purpose. The "opportunistic" setting falls
  # back to plaintext whenever port 853 is unreachable, which means it protects
  # against a passive observer and not at all against anyone able to interfere
  # - the case actually worth defending against. The price is a real failure
  # mode: if 853 is blocked, name resolution stops rather than degrades, and
  # that takes ACME, restic and nix's substituters with it.
  #
  # DNSSEC stays off (the module default). The upstream resolver validates, and
  # the DoT connection already authenticates the path; local validation would
  # mostly add another way for resolution to fail.
  #
  # networking.nameservers is deliberately gone: settings.Resolve.DNS defaults
  # to it, and having both would leave two places claiming to define the
  # resolvers with only one of them in effect.
  services.resolved = {
    enable = true;
    settings.Resolve = {
      # Freifunk München (resolvers.nix).
      DNS = map (a: "${a}#${ffmuc.name}") ffmuc.addresses;
      DNSOverTLS = "true";

      # systemd ships compiled-in fallbacks (Cloudflare, Google, Quad9) that
      # apply when no DNS server is configured. They should never be reached
      # here, but leaving them in place means a configuration that fails to
      # apply resolves via Google instead of failing - quietly undoing both the
      # encryption and the choice of provider. Empty disables them.
      FallbackDNS = [ ];
    };
  };
}
