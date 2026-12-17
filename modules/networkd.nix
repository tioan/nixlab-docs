# A host's network with systemd-networkd, described per interface: static
# addresses with gateways (including the shapes rented VMs get - a /32 with
# an on-link gateway outside every prefix, an IPv6 default route via
# fe80::1) or DHCP with a client id of the MAC. Generic on purpose: no
# addresses, names or lab values here, the host supplies them.
#
# networkd shares the host with daemons that bring their own links, routes
# and policy rules (VPN clients, container runtimes). It is told to leave
# what it did not create alone: ManageForeign* = false in networkd.conf, so a
# reload or restart does not flush other daemons' routes and rules, and the
# links named in `unmanaged` are not configured at all. The latter matters
# for container veths: systemd ships 80-container-ve.network (ve-*),
# 80-container-vb.network (vb-*) and 80-container-vz.network (vz-*), which
# would put an address and a DHCP server on a veth that nspawn or NixOS
# containers set up themselves.
#
# That guard (`keepForeignState`) applies whenever networkd runs, also on a
# host that writes its own .network files and leaves `enable` off: a VPN
# client's rules are flushed there just the same.
{ config, lib, ... }:
let
  cfg = config.networking.networkdHost;

  gatewayType = lib.types.submodule {
    options = {
      address = lib.mkOption {
        type = lib.types.str;
        example = "192.0.2.1";
        description = ''
          The gateway of a default route; the address family picks the
          route (0.0.0.0/0 or ::/0).
        '';
      };
      onLink = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          The gateway is on this link although no address of the interface
          covers it (a /32, or an IPv6 gateway outside the /64). Not needed
          for a link-local gateway such as fe80::1.
        '';
      };
      preferredSource = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "2001:db8:1::25";
        description = ''
          Source address for traffic over this default route (networkd
          PreferredSource=). For a link with several addresses of the same
          family where only one may be the sender, e.g. a routed prefix next
          to a provider link address with someone else's reverse DNS. Routes
          the kernel adds for the interface's own prefixes do not get it.
        '';
      };
    };
  };

  interfaceType = lib.types.submodule {
    options = {
      addresses = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [
          "192.0.2.10/32"
          "2001:db8::10/64"
        ];
        description = "Static addresses with prefix length.";
      };
      gateways = lib.mkOption {
        type = lib.types.listOf gatewayType;
        default = [ ];
        description = "Default routes, one per address family at most.";
      };
      dhcp = {
        enable = lib.mkEnableOption "DHCPv4 on this interface, with the MAC as client id";
        routeMetric = lib.mkOption {
          type = lib.types.nullOr lib.types.ints.unsigned;
          default = null;
          example = 4000;
          description = ''
            Metric of the routes from DHCPv4 and from router advertisements;
            null keeps networkd's default (1024). A higher value makes the
            link a fallback behind another one.
          '';
        };
      };
      acceptRA = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Router advertisements: SLAAC addresses, routes, and DHCPv6 when the
          router asks for it. Off for static setups, where an advertisement
          would only add a second default route.
        '';
      };
      useDNS = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Take DNS servers from DHCPv4, router advertisements (RDNSS) and
          DHCPv6 as per-link DNS in resolved.
        '';
      };
      emitLLDP = lib.mkOption {
        type = lib.types.nullOr lib.types.bool;
        default = null;
        description = ''
          Announce the host over LLDP to the nearest bridge (the switch port
          it is plugged into; EmitLLDP = "nearest-bridge"). null leaves it
          to networkd, which does not announce; receiving is networkd's
          default either way (`networkctl lldp`).
        '';
      };
      requiredForOnline = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          network-online.target waits for this link to be routable. Off for a
          fallback link that may have no cable.
        '';
      };
    };
  };

  isV6 = lib.hasInfix ":";

  # networking.tempAddresses -> networkd: "default" prefers the temporary
  # address as source (use_tempaddr 2), "enabled" the public one (1).
  privacyExtensions =
    {
      default = "yes";
      enabled = "prefer-public";
      disabled = "no";
    }
    .${config.networking.tempAddresses};

  network =
    name: i:
    let
      dhcpRouteMetric = lib.optionalAttrs (i.dhcp.routeMetric != null) {
        RouteMetric = i.dhcp.routeMetric;
      };
    in
    {
      matchConfig.Name = name;
      address = i.addresses;
      routes = map (
        g:
        {
          Gateway = g.address;
        }
        // lib.optionalAttrs g.onLink { GatewayOnLink = true; }
        // lib.optionalAttrs (g.preferredSource != null) { PreferredSource = g.preferredSource; }
      ) i.gateways;
      networkConfig = {
        DHCP = if i.dhcp.enable then "ipv4" else "no";
        IPv6AcceptRA = i.acceptRA;
      }
      # Temporary addresses as networking.tempAddresses asks for, spelled out
      # for networkd to write into the link's use_tempaddr. Not "kernel" (what
      # NixOS's own 99-*.network files use): with networkd on, NixOS drops its
      # udev rule that sets use_tempaddr per link, so a link that exists before
      # systemd-sysctl applies default.use_tempaddr keeps 0 (seen in the VM
      # test). networkd's default (no) would drop them as well. The stable
      # SLAAC address stays EUI-64 either way, as it was with dhcpcd.
      // lib.optionalAttrs i.acceptRA { IPv6PrivacyExtensions = privacyExtensions; }
      // lib.optionalAttrs (i.emitLLDP == true) { EmitLLDP = "nearest-bridge"; };
      dhcpV4Config = lib.mkIf i.dhcp.enable (
        {
          ClientIdentifier = "mac";
          UseDNS = i.useDNS;
        }
        // dhcpRouteMetric
      );
      ipv6AcceptRAConfig = lib.mkIf i.acceptRA ({ UseDNS = i.useDNS; } // dhcpRouteMetric);
      # DUID-LL (the link's MAC) instead of networkd's DUID-EN (derived from
      # the machine id): a DHCPv6 server that reserves by MAC (odhcpd, dnsmasq)
      # finds the client only when its DUID carries the MAC. Like the MAC as
      # DHCPv4 client id, it keeps the lease across reinstalls and initrd/
      # system, and it is what dhcpcd sent before (DUID-LLT).
      dhcpV6Config = lib.mkIf i.acceptRA {
        UseDNS = i.useDNS;
        DUIDType = "link-layer";
      };
      linkConfig = {
        RequiredForOnline = if i.requiredForOnline then "routable" else "no";
      }
      # A DHCP link with RA turns routable as soon as SLAAC gives it a global
      # IPv6 address, often before the DHCPv4 lease: network-online.target
      # would then be reached without the IPv4 address, gateway and (on a home
      # LAN) the only DNS server. Seen on ursalia's first cold boot with
      # networkd: online 16 s before the lease, crowdsec's hub update failed
      # on DNS and the firewall bouncer gave up. dhcpcd waited for IPv4 too.
      // lib.optionalAttrs (i.requiredForOnline && i.dhcp.enable) {
        RequiredFamilyForOnline = "ipv4";
      };
    };
in
{
  options.networking.networkdHost = {
    enable = lib.mkEnableOption "the host's network with systemd-networkd, from networking.networkdHost.interfaces";
    interfaces = lib.mkOption {
      type = lib.types.attrsOf interfaceType;
      default = { };
      description = "The links networkd configures, by interface name.";
    };
    keepForeignState = lib.mkOption {
      type = lib.types.bool;
      default = config.systemd.network.enable;
      defaultText = lib.literalExpression "config.systemd.network.enable";
      description = ''
        Leave routes, routing policy rules and next hops networkd did not
        create alone (ManageForeign* = false), and do not configure the
        links in `unmanaged`. On by default wherever networkd runs, with or
        without `enable`.
      '';
    };
    kernelRouterAdvertisements = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Let the kernel act on router advertisements (accept_ra, autoconf) on
        links networkd does not manage. Off by default: networkd handles RAs
        itself on its links (IPv6AcceptRA, the kernel's accept_ra stays 0
        there), and on the others an RA would add routes or addresses
        nobody declared. Applies wherever networkd runs.
      '';
    };
    unmanaged = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "wg0"
        "ve-*"
      ];
      description = ''
        Interface names (globs) networkd must not touch - links other
        daemons create and configure. Applied with `keepForeignState`.
      '';
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      assertions =
        lib.concatLists (
          lib.mapAttrsToList (name: i: [
            {
              assertion = lib.length (lib.filter isV6 (map (g: g.address) i.gateways)) <= 1;
              message = "networking.networkdHost.interfaces.${name}: more than one IPv6 gateway";
            }
            {
              assertion = lib.length (lib.filter (a: !isV6 a) (map (g: g.address) i.gateways)) <= 1;
              message = "networking.networkdHost.interfaces.${name}: more than one IPv4 gateway";
            }
            {
              # NixOS turns every networking.interfaces entry into its own
              # 40-<name>.network with DHCP forced; networkd would use only
              # one of the two files.
              assertion = !(config.networking.interfaces ? ${name});
              message = "networking.networkdHost.interfaces.${name}: also set in networking.interfaces, describe it in one place";
            }
          ]) cfg.interfaces
        )
        ++ [
          {
            assertion = lib.all (n: !(lib.elem n cfg.unmanaged)) (lib.attrNames cfg.interfaces);
            message = "networking.networkdHost: an interface is both configured and unmanaged";
          }
        ];

      networking.useNetworkd = true;
      networking.useDHCP = false;

      # Ahead of NixOS's 40-<name> (networking.interfaces), see the assertion.
      systemd.network.networks = lib.mapAttrs' (
        name: i: lib.nameValuePair "30-${name}" (network name i)
      ) cfg.interfaces;
    })

    # The kernel's own RA handling, for the links networkd does not configure
    # (a VPN client's, container veths, links created later): "default" is
    # what a new link starts with. Writing "all" does not reach an existing
    # link for accept_ra (only forwarding propagates that way), so a link that
    # exists before systemd-sysctl runs, or before a switch that adds these
    # lines, keeps its value until it is created again - seen on ursalia
    # after the deploy: podman0 still at 2, the NetBird client's raise, until
    # the next boot. networkd writes 0 on its own links anyway.
    #
    # A routing VPN client can turn a 1 into 2, which accepts RAs despite
    # forwarding: the NetBird client does it on conf.default and every link
    # but lo and its own before it enables IPv6 forwarding, and leaves 0
    # alone (bumpAcceptRA in
    # client/internal/routemanager/systemops/v6forwarding_linux.go,
    # netbirdio/netbird v0.82.0). With 0 here a container behind a veth
    # cannot hand the host an IPv6 default route.
    (lib.mkIf (config.systemd.network.enable && !cfg.kernelRouterAdvertisements) {
      boot.kernel.sysctl = {
        "net.ipv6.conf.all.accept_ra" = 0;
        "net.ipv6.conf.default.accept_ra" = 0;
        "net.ipv6.conf.all.autoconf" = 0;
        "net.ipv6.conf.default.autoconf" = 0;
      };
    })

    (lib.mkIf cfg.keepForeignState {
      systemd.network.config.networkConfig = {
        ManageForeignRoutes = false;
        ManageForeignRoutingPolicyRules = false;
        ManageForeignNextHops = false;
      };

      # Ahead of systemd's own 80-*.network. A host's own file that sorts
      # earlier and matches the same link (by type, say) still wins: networkd
      # takes the first matching file.
      systemd.network.networks."10-unmanaged" = lib.mkIf (cfg.unmanaged != [ ]) {
        matchConfig.Name = lib.concatStringsSep " " cfg.unmanaged;
        linkConfig.Unmanaged = true;
      };
    })
  ];
}
