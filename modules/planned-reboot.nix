# Reusable module: a planned reboot on one weekday, and a metric that says
# whether a reboot is outstanding (admin/nixlab#708).
#
# A host that only ever switches proves its configuration at the next cold
# boot, with everything changed since the last one at once; routes and state
# of old generations survive switches (#664). So: reboot once the boot is
# older than `minAgeDays`, on `weekday`, within `window`. Reboots after a
# new kernel or initrd stay with whoever deploys.
#
# This module reboots nothing itself. `planned-reboot-due` answers whether
# now is the moment; the unit that has just switched the host asks it
# (git-deploy's modules/auto-upgrade.nix, modules/push-deploy.nix), so a failed or
# held upgrade never ends in a reboot.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.plannedReboot;
  due = import ./planned-reboot-due.nix { inherit pkgs; } {
    inherit (cfg) weekday minAgeDays;
    inherit (cfg.window) lower upper;
  };
in
{
  imports = [ ./textfile-metrics-lab.nix ];

  options.services.plannedReboot = {
    weekday = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "Mon"
          "Tue"
          "Wed"
          "Thu"
          "Fri"
          "Sat"
          "Sun"
        ]
      );
      default = null;
      description = "Day of the planned reboot; null for none.";
    };

    minAgeDays = lib.mkOption {
      type = lib.types.ints.positive;
      # Two days, not six: on a weekly slot a boot younger than this skips a
      # whole week, so the longest gap between two reboots is just under
      # 7 + minAgeDays days. With six that was 13 days and RebootOverdue
      # (10 days) fired first - zorlock, 2026-12-12. Two still keeps a host
      # from rebooting again right after a kernel reboot.
      default = 2;
      description = "Only reboot when the last boot is at least this old.";
    };

    window = {
      lower = lib.mkOption {
        type = lib.types.str;
        default = "04:00";
        description = "Earliest time (HH:MM) of a planned reboot.";
      };
      upper = lib.mkOption {
        type = lib.types.str;
        default = "06:00";
        description = "Time (HH:MM) from which no planned reboot starts any more.";
      };
    };
  };

  config = {
    environment.systemPackages = [ due ];

    # Pending: what only a reboot changes differs from the booted system -
    # the comparison of system.autoUpgrade.allowReboot. booted-system
    # against current-system as a whole would be true after nearly every
    # switch.
    services.textfileMetrics.writers.reboot-metrics = {
      description = "Pending reboot for node_exporter's textfile collector";
      file = "reboot.prom";
      script = ''
        booted=$(readlink /run/booted-system/{initrd,kernel,kernel-modules})
        built=$(readlink /nix/var/nix/profiles/system/{initrd,kernel,kernel-modules})
        pending=0
        [ "$booted" = "$built" ] || pending=1
        echo "# HELP nixlab_reboot_pending 1 while kernel, initrd or modules of the system profile differ from the booted ones."
        echo "# TYPE nixlab_reboot_pending gauge"
        echo "nixlab_reboot_pending $pending"
        echo "# HELP nixlab_planned_reboot_info The host's planned reboot day."
        echo "# TYPE nixlab_planned_reboot_info gauge"
        echo "nixlab_planned_reboot_info{weekday=\"${
          if cfg.weekday == null then "none" else cfg.weekday
        }\"} 1"
      '';
      timer = {
        OnBootSec = "1min";
        OnUnitActiveSec = "15min";
      };
    };
  };
}
