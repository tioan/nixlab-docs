# Reusable module: the shared part of the textfile writers that poll the
# GitHub API - modules/pinned-releases.nix, modules/flake-input-lag.nix and
# modules/flake-input-tags.nix. Each one merges `services.githubApi.writer`
# into its writer:
#
#   services.textfileMetrics.writers.<name> = lib.mkMerge [
#     config.services.githubApi.writer
#     { script = ...; timer = ...; interval = ...; }
#   ];
#
# and starts its script with `. "$GITHUB_API_HELPER"` (modules/github-api.sh),
# which brings `gh_get` and `gh_metrics`.
#
# What the shared part settles:
#  - Started by the timer only (startOnActivation = false). A oneshot wanted
#    by multi-user.target runs again on every switch-to-configuration -
#    it starts all active targets, and a finished oneshot is inactive again -
#    so every deploy fired all three writers at once, used up the 60
#    unauthenticated requests an hour of the host's address, and the
#    failed writers made the switch exit 4. The writers' timers are
#    calendar timers for the same reason: a restarted monotonic timer
#    whose OnBootSec has long passed fires at once, a calendar timer waits
#    for its next slot.
#  - runOnChange: what the timer alone misses. A writer whose input is
#    the running configuration (a package version, say) would show the
#    old state until its next slot after a deploy. runOnChange.<writer> =
#    [ files ] adds a unit <writer>-on-change that stays active after it
#    ran (RemainAfterExit) and restarts the writer, without waiting for it.
#    Its restart triggers are those files, so a switch restarts it - and
#    fires the writer once - only when one of them changed; an unchanged
#    switch leaves it be. Its first start after a boot (or after the switch
#    that adds it) only leaves a mark in its runtime directory, so a boot
#    does not fire the writers either.
#  - A rate limit is not a failure: gh_get ends the run with 75, which the
#    unit counts as success (SuccessExitStatus). The previous metrics file
#    stays, so its age shows in "Textfile writer freshness" and
#    TextfileWriterStale fires if the limit outlasts three intervals.
#    Every other error still fails the unit.
#  - On every successful run the writer exports what is left of the rate
#    limit after its last GitHub API request:
#
#      <prefix>github_api_ratelimit_remaining{writer}
#      <prefix>github_api_ratelimit_limit{writer}
#
#    (limit: 60 without a token, 5000 with one), and for a token that
#    expires the Unix time of that, as GitHub names it in its answers:
#
#      <prefix>github_api_token_expiry_seconds{writer}
#  - tokenFile: an optional token, handed in with LoadCredential and sent
#    only to `url` - never to Forgejo or raw.githubusercontent.com. For
#    public repositories a fine-grained token without any permission is
#    enough.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.githubApi;
in
{
  options.services.githubApi = {
    url = lib.mkOption {
      type = lib.types.str;
      default = "https://api.github.com";
      description = "Base URL of the GitHub API; another one only for tests.";
    };

    tokenFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/run/secrets/github_metrics_token";
      description = ''
        File with a GitHub token for the API requests (5000 instead of 60
        an hour), read with LoadCredential. A fine-grained token without
        any permission reads public repositories. null: unauthenticated.
      '';
    };

    runOnChange = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf lib.types.path);
      default = { };
      example = lib.literalExpression "{ pinned-advisories = [ advisoriesFile ]; }";
      description = ''
        Writers to run once on a switch that changes one of the given
        files (see the header). The name is the writer's.
      '';
    };

    writer = lib.mkOption {
      type = lib.types.raw;
      readOnly = true;
      description = "The shared part of a GitHub-polling writer, to merge into services.textfileMetrics.writers.<name>.";
      default = {
        startOnActivation = false;
        path = [
          pkgs.curl
          pkgs.coreutils
          pkgs.gnugrep
          pkgs.gnused
        ];
        hardening.network = "any";
        unit = {
          after = [ "network-online.target" ];
          wants = [ "network-online.target" ];
          environment = {
            GITHUB_API = cfg.url;
            GITHUB_API_HELPER = "${./github-api.sh}";
          };
          serviceConfig = {
            # gh_get's exit code for a rate limit.
            SuccessExitStatus = 75;
            LoadCredential = lib.optional (cfg.tokenFile != null) "github-token:${cfg.tokenFile}";
          };
        };
      };
    };
  };
  config = lib.mkIf (cfg.runOnChange != { }) {
    assertions = lib.mapAttrsToList (name: _: {
      assertion = config.services.textfileMetrics.writers ? ${name};
      message = "services.githubApi.runOnChange.${name}: no textfile writer of that name.";
    }) cfg.runOnChange;

    systemd.services = lib.mapAttrs' (
      name: files:
      lib.nameValuePair "${name}-on-change" {
        description = "Run ${name} once after a switch that changed its inputs";
        wantedBy = [ "multi-user.target" ];
        restartTriggers = files;
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          # The mark survives the restarts, not the boot (/run).
          RuntimeDirectory = "${name}-on-change";
          RuntimeDirectoryPreserve = true;
          # restart, not start: a start merges into a run still in progress
          # with the old inputs (the same race as in git-deploy's refresh).
          ExecStart = pkgs.writeShellScript "${name}-on-change" ''
            if [ -e "$RUNTIME_DIRECTORY/started" ]; then
              exec ${config.systemd.package}/bin/systemctl restart --no-block ${name}.service
            fi
            touch "$RUNTIME_DIRECTORY/started"
          '';
        };
      }
    ) cfg.runOnChange;
  };
}
