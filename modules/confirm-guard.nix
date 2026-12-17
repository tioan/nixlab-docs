# The nightly nixos-upgrade skips its run while a try-confirm is unconfirmed
# (modules/confirm-guard.sh): there is no hold yet, so it would switch the
# branch under test away while the rollback stays armed. A failing
# ExecCondition is a skip, not a failure.
{
  config,
  lib,
  pkgs,
  ...
}:
{
  systemd.services.nixos-upgrade = lib.mkIf config.system.autoUpgrade.enable {
    serviceConfig.ExecCondition = lib.mkAfter [
      (pkgs.writeShellScript "nixos-confirm-guard" ''
        PATH=${config.systemd.package}/bin:$PATH
        ${builtins.readFile ./confirm-guard.sh}
      '')
    ];
  };
}
