# The lab's settings for the hold of the input git-deploy
# (github.com/tioan/nixos-git-deploy, #327 item 6): every NixOS host has the
# deploy hold, named after the lab's recipes (`just try`, `just release`,
# just/deploy.just). Metrics keep the prefix nixlab_ through
# modules/textfile-metrics-lab.nix, which the alert rules on grammi
# (hosts/grammi/alerting/units-updates.nix) and the Deploy holds panel read.
#
# The three modules themselves are imported as the input's files, where
# nixlab's own copies were before the move - hold.nix and
# try-confirm-watchdog.nix in profiles/common.nix, auto-upgrade.nix in
# profiles/pulled.nix - not as its nixosModules: those import
# textfile-metrics in front of the module, and the import order decides the
# order of environment.systemPackages, and with it every host's system path
# (drvPath identical, #327 item 6). textfile-metrics comes in through
# modules/textfile-metrics-lab.nix below.
{
  imports = [
    ./textfile-metrics-lab.nix
    ./confirm-guard.nix
  ];

  services.gitDeploy.hold = {
    enable = true;
    commands = {
      try = "just try";
      release = "just release $(hostname)";
    };
  };
}
