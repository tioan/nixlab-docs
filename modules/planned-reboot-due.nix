# `planned-reboot-due`: exit 0 when a planned reboot should happen now, 1
# otherwise (modules/planned-reboot.nix). A script of its own so that
# tests/planned-reboot.nix can run it without a host.
{ pkgs }:
{
  weekday,
  minAgeDays,
  lower,
  upper,
}:
pkgs.writeShellApplication {
  name = "planned-reboot-due";
  runtimeInputs = [ pkgs.coreutils ];
  # PLANNED_REBOOT_UPTIME and PLANNED_REBOOT_NOW stand in for /proc/uptime
  # and the clock in the test.
  text = ''
    weekday=${pkgs.lib.escapeShellArg (toString weekday)}
    [ -n "$weekday" ] || exit 1
    read -r up _ < "''${PLANNED_REBOOT_UPTIME:-/proc/uptime}"
    now=''${PLANNED_REBOOT_NOW:-now}
    [ "$(LC_ALL=C date -d "$now" +%a)" = "$weekday" ] || exit 1
    time=$(date -d "$now" +%H:%M)
    [[ ! "$time" < ${pkgs.lib.escapeShellArg lower} && "$time" < ${pkgs.lib.escapeShellArg upper} ]] || exit 1
    [ "''${up%.*}" -ge ${toString (minAgeDays * 86400)} ] || exit 1
    echo "planned reboot due: booted $(( ''${up%.*} / 86400 )) days ago, $weekday is this host's day"
  '';
}
