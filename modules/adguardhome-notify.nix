# AdGuard Home as a Type=notify unit: systemd reports the service started
# only once AdGuard Home has bound its DNS and plain HTTP listeners, and a
# start fails when one of them cannot be bound - instead of "started" right
# after exec and a crash later. Units ordered after it (the exporter, the
# NetBird proxy's listener) then start against a server that answers.
#
# Needs a package that sends READY=1 itself (passthru.sdNotify): stock AdGuard
# Home does not, and the start would time out. pkgs.nixlab.adguardhome-ecs
# carries the patch (0007 in pkgs/adguardhome-ecs, upstream request
# AdguardTeam/AdGuardHome#8759). Tested by tests/adguardhome-notify.nix.
{ config, lib, ... }:
let
  cfg = config.lab.adguardhome.sdNotify;
  inherit (config.services.adguardhome) package;
in
{
  options.lab.adguardhome.sdNotify.enable = lib.mkEnableOption ''
    systemd readiness notification (Type=notify) for services.adguardhome.
    The package must send READY=1 itself (passthru.sdNotify)'';

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = package.passthru.sdNotify or false;
        message = "lab.adguardhome.sdNotify needs a services.adguardhome.package that notifies systemd (passthru.sdNotify), such as pkgs.nixlab.adguardhome-ecs; ${package.name} would time out on start.";
      }
    ];

    systemd.services.adguardhome.serviceConfig = {
      Type = "notify";
      # AdGuard Home is ExecStart itself, no wrapper forks it.
      NotifyAccess = "main";
      # The notification socket is AF_UNIX, which the module's sandbox does
      # not allow: without it the notification fails with "address family
      # not supported by protocol" and the start times out. Appended to the
      # module's list.
      RestrictAddressFamilies = [ "AF_UNIX" ];
    };
  };
}
