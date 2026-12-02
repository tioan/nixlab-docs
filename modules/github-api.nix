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
#    (limit: 60 without a token, 5000 with one).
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
}
