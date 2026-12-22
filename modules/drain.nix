# Reusable module: drain mode (admin/nixlab#1904). Before a host is powered
# off for maintenance, `drain` makes it take no new work, and `drain idle`
# says when the work that was running has ended.
#
# State is /run/drain (first line the epoch second it was set, second line
# the reason): a file on tmpfs, so a reboot ends the drain by itself.
#
# What a drain holds back:
#   - the services in `services.drain.units` (timer-started ones, mostly):
#     ConditionPathExists=!/run/drain makes systemd skip a start, without
#     counting a failure. A run that has begun finishes.
#   - new Nix builds on this host, through a pre-build-hook that refuses with
#     "host is draining". A derivation already building finishes; the next
#     derivation of the same build is refused.
# What it does not touch: maintenance mode (modules/maintenance-lab.nix), the
# deploy hold (nixos-hold) and the push/pull dispatchers.
#
# `drain idle` is the check for "safe to power off": no process of the build
# users (group nixbld) and none of the held services active.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.drain;
  stateFile = "/run/drain";

  drainCli = pkgs.writeShellApplication {
    name = "drain";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.procps
      pkgs.systemd
    ];
    text = ''
      state=${stateFile}
      units=(${lib.escapeShellArgs cfg.units})

      usage() {
        echo "usage: drain [start] [reason...] | idle | status | stop" >&2
        exit 2
      }

      need_root() {
        [ "$(id -u)" = 0 ] || { echo "drain: needs root" >&2; exit 1; }
      }

      # Prints what still runs and returns 1; returns 0 when nothing does.
      busy() {
        local found=0 u state_of
        if pgrep -G nixbld >/dev/null 2>&1; then
          echo "nix builds running (processes of group nixbld)"
          found=1
        fi
        for u in "''${units[@]}"; do
          state_of=$(systemctl show -p ActiveState --value "$u.service")
          case "$state_of" in
            inactive|failed) ;;
            *) echo "$u.service is $state_of"; found=1 ;;
          esac
        done
        [ "$found" = 0 ]
      }

      cmd=''${1:-status}
      [ $# -eq 0 ] || shift
      case "$cmd" in
        start)
          need_root
          reason=''${*:-no reason given}
          reason=''${reason//$'\n'/ }
          umask 022
          printf '%s\n%s\n' "$(date +%s)" "$reason" > "$state.tmp"
          mv "$state.tmp" "$state"
          echo "draining: $reason"
          ;;
        stop)
          need_root
          rm -f "$state"
          echo "not draining"
          ;;
        status)
          if [ -e "$state" ]; then
            since=$(head -n 1 "$state")
            reason=$(tail -n +2 "$state")
            echo "draining since $(date -d "@$since" '+%F %T') ($reason)"
          else
            echo "not draining"
          fi
          if out=$(busy); then
            echo "idle"
          else
            echo "busy:"
            printf '%s\n' "  ''${out//$'\n'/$'\n'  }"
          fi
          ;;
        idle)
          # Exit 0 only for a drained host without running work: an idle host
          # that is not draining can get work at any moment.
          [ -e "$state" ] || { echo "not draining" >&2; exit 3; }
          if out=$(busy); then
            echo "idle"
          else
            echo "busy:" >&2
            printf '%s\n' "  ''${out//$'\n'/$'\n'  }" >&2
            exit 1
          fi
          ;;
        *) usage ;;
      esac
    '';
  };

  preBuildHook = pkgs.writeShellScript "drain-pre-build-hook" ''
    if [ -e ${stateFile} ]; then
      echo "host is draining ($(${pkgs.coreutils}/bin/tail -n +2 ${stateFile})): no new builds, see 'drain status'" >&2
      exit 1
    fi
  '';
in
{
  imports = [ ./textfile-metrics-lab.nix ];

  options.services.drain = {
    enable = lib.mkEnableOption "drain mode (`drain` command, /run/drain)";

    units = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "paperless-groups" ];
      description = ''
        Services (names without `.service`) that do not start while the host
        drains. A running one is not stopped, and `drain idle` waits for it.
        Services that always run cannot be held this way; leave them out.
        Backups are a matter of choice: one right before a shutdown may be
        wanted, so list them only where it is not.
      '';
    };

    nixBuilds = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Refuse new Nix builds on this host while it drains (pre-build-hook).";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ drainCli ];

    systemd.services = lib.genAttrs cfg.units (_: {
      unitConfig.ConditionPathExists = "!${stateFile}";
    });

    nix.settings.pre-build-hook = lib.mkIf cfg.nixBuilds "${preBuildHook}";

    # A forgotten drain shows at login ...
    environment.interactiveShellInit = ''
      if [ -r ${stateFile} ]; then
        echo "WARNING: this host is draining: $(tail -n +2 ${stateFile}) - 'drain stop' ends it" >&2
      fi
    '';

    # ... and as a metric: 1 while draining, with the time it began.
    services.textfileMetrics.writers.drain-metrics = {
      description = "Drain mode for node_exporter's textfile collector";
      file = "drain.prom";
      script = ''
        active=0
        since=0
        if [ -r ${stateFile} ]; then
          active=1
          read -r since < ${stateFile} || since=0
        fi
        echo "# HELP nixlab_drain_active 1 while the host drains (/run/drain exists)."
        echo "# TYPE nixlab_drain_active gauge"
        echo "nixlab_drain_active $active"
        echo "# HELP nixlab_drain_since_timestamp_seconds Unix time the current drain began, 0 when not draining."
        echo "# TYPE nixlab_drain_since_timestamp_seconds gauge"
        echo "nixlab_drain_since_timestamp_seconds $since"
      '';
      timer = {
        OnBootSec = "1min";
        OnUnitActiveSec = "1min";
      };
    };
  };
}
