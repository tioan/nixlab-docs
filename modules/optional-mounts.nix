# Reusable module: a filesystem the host must boot without (nixlab#1327).
#
# On 2026-12-13 aldrin's /data (the volume under Garage and OpenCloud) did not
# mount within systemd's 90 s after the nightly reboot. As a plain fstab entry
# it was required by local-fs.target, so the host dropped to emergency mode:
# no sshd, no mesh, reachable only through the provider's console. The next
# boot mounted it within seconds - slow provider storage, not a broken disk.
#
# For every path declared here:
#
# - The mount gets `nofail`: local-fs.target only wants it and is no longer
#   ordered after it, so the boot does not wait for it at all. sshd, the mesh,
#   nginx and everything else not on the volume come up as usual, and the
#   mount may take its time (mountTimeout). Only multi-user.target itself
#   waits for the start jobs of the units below, so for at most that long.
# - Each unit in `units` requires the mount (RequiresMountsFor): it starts only
#   once the mount is there, does not start at all if the mount fails, and is
#   stopped if the volume is unmounted.
# - The tmpfiles rules for paths on the volume (`tmpfiles`) are not in
#   /etc/tmpfiles.d, where systemd-tmpfiles-setup would apply them at boot
#   whether the volume is mounted or not - on 2026-12-13 it created
#   /data/garage, /data/.snapshots and an OpenCloud subvolume on the root
#   filesystem, under the mountpoint. A oneshot that requires the mount
#   applies them instead, before the units start; a switch that changes the
#   rules runs it again.
#
# Whether each path is mounted is a metric, written every minute:
#
#   nixlab_optional_mount_mounted{mountpoint="/data"} 1
#
# and OptionalMountMissing on grammi (hosts/grammi/alerting/hosts-services.nix)
# fires while it is 0. Not UnitFailed: a volume whose device never shows up
# leaves its mount unit inactive, not failed (tests/optional-mounts.nix), and
# a switch clears a failed state while the volume is still missing.
{
  config,
  lib,
  pkgs,
  utils,
  ...
}:
let
  cfg = config.services.optionalMounts;
  prefix = config.services.textfileMetrics.metricPrefix;

  setupName = path: "optional-mount-setup-${utils.escapeSystemdPath path}";

  rulesFile =
    path: opts:
    pkgs.writeText "${setupName path}.conf" (lib.concatStringsSep "\n" opts.tmpfiles + "\n");
in
{
  imports = [ ./textfile-metrics-lab.nix ];

  options.services.optionalMounts = lib.mkOption {
    default = { };
    description = ''
      Filesystems the host boots without, by mount point. The device and type
      come from the host's own `fileSystems` entry; this only adds the mount
      options. No assertion that the entry exists: a VM variant of the host
      (the agent VMs, `vmVariant`) replaces `fileSystems` with its own, and
      there the units simply find the path on the root filesystem.
    '';
    type = lib.types.attrsOf (
      lib.types.submodule (
        { config, ... }:
        {
          options = {
            units = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              example = [ "garage" ];
              description = "Services (names without .service) that live on this filesystem.";
            };
            tmpfiles = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              example = [ "d /data/garage 0750 garage garage - -" ];
              description = ''
                tmpfiles.d lines for paths on this filesystem, applied only while
                it is mounted. Do not also declare them in `systemd.tmpfiles`.
              '';
            };
            deviceTimeout = lib.mkOption {
              type = lib.types.str;
              default = "90s";
              description = "How long to wait for the device to appear (x-systemd.device-timeout).";
            };
            mountTimeout = lib.mkOption {
              type = lib.types.str;
              default = "10min";
              description = ''
                How long the mount itself may take (x-systemd.mount-timeout).
                Generous on purpose: the boot does not wait for it, only the
                units on the filesystem do.
              '';
            };
            mountOptions = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              readOnly = true;
              internal = true;
              description = ''
                The options this module adds to the fileSystems entry, for a VM
                test whose fileSystems the test driver replaces.
              '';
            };
          };
          config.mountOptions = [
            "nofail"
            "x-systemd.device-timeout=${config.deviceTimeout}"
            "x-systemd.mount-timeout=${config.mountTimeout}"
          ];
        }
      )
    );
  };

  config = lib.mkIf (cfg != { }) {

    fileSystems = lib.mapAttrs (_: opts: { options = opts.mountOptions; }) cfg;

    # mountpoint(1) reads the mount table; the writer's sandbox sees mounts
    # that appear after it started (its namespace follows the host's).
    services.textfileMetrics.writers.optional-mounts = {
      description = "whether the optional filesystems are mounted, for node_exporter's textfile collector";
      file = "optional-mounts.prom";
      path = [ pkgs.util-linux ];
      script = ''
        echo "# HELP ${prefix}optional_mount_mounted 1 if the optional filesystem is mounted (modules/optional-mounts.nix)."
        echo "# TYPE ${prefix}optional_mount_mounted gauge"
        ${lib.concatMapStrings (path: ''
          if mountpoint -q ${lib.escapeShellArg path}; then v=1; else v=0; fi
          echo '${prefix}optional_mount_mounted{mountpoint="${path}"}' "$v"
        '') (lib.attrNames cfg)}
      '';
      timer = {
        OnBootSec = "1min";
        OnUnitActiveSec = "1min";
      };
    };

    systemd.services = lib.mkMerge (
      lib.mapAttrsToList (
        path: opts:
        let
          setup = setupName path;
        in
        {
          ${setup} = lib.mkIf (opts.tmpfiles != [ ]) {
            description = "tmpfiles rules for ${path}, once it is mounted";
            unitConfig.RequiresMountsFor = [ path ];
            # A changed rule set runs the rules again on the next switch.
            restartTriggers = [ (rulesFile path opts) ];
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              ExecStart = "${config.systemd.package}/bin/systemd-tmpfiles --create ${rulesFile path opts}";
            };
          };
        }
        // lib.genAttrs opts.units (_: {
          unitConfig.RequiresMountsFor = [ path ];
          # Wants, not Requires: restarting the setup after a rule change must
          # not restart the services with it. Whether they may run at all is
          # decided by RequiresMountsFor above.
          wants = lib.optional (opts.tmpfiles != [ ]) "${setup}.service";
          after = lib.optional (opts.tmpfiles != [ ]) "${setup}.service";
        })
      ) cfg
    );
  };
}
