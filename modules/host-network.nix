# The host's network, described once (admin/nixlab#664): a host that sets
# `nixlab.networking.interfaces` gets those links from systemd-networkd
# (modules/networkd.nix, the generic part). This module is the lab's glue:
# it collects the links other daemons own (`unmanaged`) from the modules that
# create them, so a host never lists them itself.
#
# LLDP (#662): a physical host announces itself on its wired links, so the
# switch lists it by name on its port. Derived from inventory.json - the
# host's `kind` is not "vm" and the interface's `medium` is "ethernet" -
# unless the host sets `emitLLDP` itself. Rented and Proxmox VMs have no
# switch of theirs to announce to.
#
# A host without interfaces leaves the network to its own configuration -
# remote-collector and cuckoosegg, on networkd with their own .network files
# (remote-collector shares its file with the initrd). The guard for other
# daemons' state (`unmanaged`, ManageForeign* = false) applies to them too.
#
# Until #664 this module also rendered the same description for ifstate (the
# rented VMs) and scripted DHCP with dhcpcd (the NUCs), picked per host by
# `nixlab.networking.backend`; every host moved to networkd in stage 4, and
# stage 5 removed the other renderers and the switch.
{
  config,
  lib,
  options,
  inventory,
  ...
}:
let
  cfg = config.nixlab.networking;

  # The host's inventory entry; a host without one (a test node) is treated
  # as a VM - nothing derived.
  inventoryHost = inventory.hosts.${config.networking.hostName} or { kind = "vm"; };
  physicalEthernet =
    name: inventoryHost.kind != "vm" && (inventoryHost.interfaces.${name}.medium or null) == "ethernet";
in
{
  imports = [
    ./networkd.nix
    (lib.mkRemovedOptionModule [ "nixlab" "networking" "backend" ] ''
      systemd-networkd is the only renderer since admin/nixlab#664 (stage 5):
      a host with nixlab.networking.interfaces runs networkd, drop the
      backend line.
    '')
  ];

  options.nixlab.networking = {
    interfaces = lib.mkOption {
      # The same schema modules/networkd.nix takes.
      inherit (options.networking.networkdHost.interfaces) type;
      default = { };
      description = ''
        The host's links, configured by systemd-networkd; empty leaves the
        network to the host's own configuration.
      '';
    };
    unmanaged = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = ''
        Links other daemons own (globs), declared by the module that creates
        them; networkd leaves them alone.
      '';
    };
  };

  config = lib.mkMerge [
    {
      # NetBird's interface (modules/netbird.nix, nb-mesh): the client
      # creates and configures it. NixOS containers (aldrin's gw-remote):
      # container@<name> creates the ve-* veth and its route, systemd's
      # 80-container-*.network would configure it as well. Podman's bridge
      # and netavark's veths: podman owns them.
      nixlab.networking.unmanaged =
        lib.mapAttrsToList (_: c: c.interface) config.services.netbird.clients
        ++ [
          "ve-*"
          "vb-*"
        ]
        ++ lib.optionals config.virtualisation.podman.enable [
          "podman*"
          "veth*"
        ];
    }

    (lib.mkIf (cfg.interfaces != { }) {
      networking.networkdHost = {
        enable = true;
        interfaces = lib.mapAttrs (
          name: i: i // { emitLLDP = if i.emitLLDP == null then physicalEthernet name else i.emitLLDP; }
        ) cfg.interfaces;
      };
    })

    # On every host, so the hosts with their own .network files
    # (remote-collector, cuckoosegg) keep NetBird's routes and rules 105/110 as
    # well: networkd.nix applies it wherever networkd runs.
    { networking.networkdHost = { inherit (cfg) unmanaged; }; }
  ];
}
