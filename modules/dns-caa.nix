# CAA pins from the ACME clients (admin/nixlab#839, #411): every client in
# services.acmeCaa.clients (modules/acme-caa-options.nix) - names and
# validation method, already there for the CAA check - with the account
# it is pinned to becomes a client of services.dnscontrol.caa. The
# dnscontrol input places the pins where Let's Encrypt reads CAA for each
# name (the end of its CNAME chain, through wildcards) and merges the
# clients of every name that ends there; dns/generated.js carries them.
#
# A client of a new host with pendingFirstOrder gets no pin yet: its
# account exists only after its first order. Pin it then (pinnedAccount,
# `just dns-gen`, `just dns-push`) and drop the flag.
#
# Platform-neutral: NixOS (profiles/common.nix) and nix-darwin (zorlock).
{ config, lib, ... }:
let
  allClients = lib.attrByPath [ "services" "acmeCaa" "clients" ] { } config;
  pending = lib.filterAttrs (_: c: c.pendingFirstOrder) allClients;
  clients = lib.filterAttrs (_: c: !c.pendingFirstOrder) allClients;
  account = c: if c.accountUri != null then c.accountUri else c.pinnedAccount;
in
{
  assertions =
    lib.mapAttrsToList (name: c: {
      assertion = account c != null;
      message = "services.acmeCaa.clients.${name}: set pinnedAccount, the account its CAA pin allows (modules/dns-caa.nix).";
    }) clients
    ++ lib.mapAttrsToList (name: c: {
      assertion = account c == null;
      message = "services.acmeCaa.clients.${name}: pinnedAccount is set, drop pendingFirstOrder (modules/dns-caa.nix).";
    }) pending;

  warnings = lib.mapAttrsToList (
    name: _:
    "services.acmeCaa.clients.${name}: no CAA pin yet (pendingFirstOrder). After the first order: pinnedAccount, `just dns-gen`, `just dns-push`, drop the flag (modules/dns-caa.nix)."
  ) pending;

  services.dnscontrol.caa = lib.mkIf (clients != { }) {
    # deSEC's minimum TTL (it raises anything lower), so a wrong pin is
    # quick to undo.
    ttl = 900;
    clients = lib.mapAttrs (_: c: {
      accountUri = account c;
      inherit (c) method names;
    }) clients;
  };
}
