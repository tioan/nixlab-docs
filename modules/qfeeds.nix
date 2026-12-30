# Reusable module: fetch the Q-Feeds threat-intelligence feeds
# (https://qfeeds.com, admin/nixlab#1455), for any licence tier, and keep
# the last good list of each. Phase 1 of the lab's Q-Feeds plan: count
# only - nothing here blocks traffic or DNS.
#
#   qfeeds-fetch.timer --> qfeeds-fetch.service (textfile writer, sandboxed)
#     GET <apiUrl>/licenses.php            feeds[]: feed_type, type, licensed, next_update
#     GET <apiUrl>/api?feed_type=<feed>    one entry per line, each licensed feed when due
#   --> <listDirectory>/<feed>.txt         the last good list, replaced atomically
#   --> textfile metrics <prefix>qfeeds_*  entries, licensed, last success, HTTP status, next_update
#
# The script is modules/qfeeds-fetch.py; its header has the rules: at most
# one poll every 20 minutes (Q-Feeds' rule) whatever the timer says, a
# feed fetched only once its next_update has passed, every line validated,
# a list refused when it is empty or shrinks by more than maxShrink, and
# the last good list kept on any error.
#
# The key: Authorization: Bearer, from apiKeyFile as a systemd credential.
# Never the api_token= URL parameter, never argv, the log, the metrics or
# the store. Tests use a fake key and a stub server (tests/qfeeds.nix).
#
# Licence (EULA, https://qfeeds.com/enduser-license-agreement-eula/):
# internal use only, no redistribution. So the lists stay readable by the
# writer's user and group only (0750/0640), nothing of their content is
# logged, and whatever serves them (listDirectory, group) must stay inside
# the lab.
#
# Metrics, for the alerts in hosts/grammi/alerting/security.nix and the
# row "Threat feeds (Q-Feeds)" of hosts/grammi/dashboards/security/nginx-security.json:
#
#   <prefix>qfeeds_feed_entries{feed}                       entries in the current list
#   <prefix>qfeeds_feed_licensed{feed,type}                 1/0 from licenses.php
#   <prefix>qfeeds_feed_last_success_timestamp_seconds{feed}
#   <prefix>qfeeds_feed_next_update_timestamp_seconds{feed}
#   <prefix>qfeeds_last_success_timestamp_seconds           last poll that got through
#   <prefix>qfeeds_last_poll_timestamp_seconds
#   <prefix>qfeeds_last_http_status                         200, the error's status, 0 = no answer
#   <prefix>qfeeds_consecutive_failures
#   <prefix>qfeeds_list_max_age_seconds                     maxListAge, for QfeedsListStale
#   <prefix>qfeeds_last_run_timestamp_seconds
#
# A failed poll is not a failed unit (UnitFailed would fire on the first
# one): it counts in consecutive_failures, and QfeedsFetchFailing fires
# after more than two in a row.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.qfeeds;
  name = "qfeeds-fetch";
  stateDir = "/var/lib/qfeeds";
in
{
  imports = [ ./textfile-metrics-lab.nix ];

  options.services.qfeeds = {
    enable = lib.mkEnableOption "fetching the Q-Feeds threat-intelligence feeds";

    apiKeyFile = lib.mkOption {
      type = lib.types.str;
      example = "/run/secrets/qfeeds_api_key";
      description = "File with the Q-Feeds API key, read as a systemd credential.";
    };

    apiUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://api.qfeeds.com";
      description = "Base URL of the Q-Feeds API; another one only for tests.";
    };

    interval = lib.mkOption {
      type = lib.types.ints.between 21 1440;
      default = 30;
      description = ''
        Minutes between two runs of the timer. Q-Feeds allows a poll every
        20 minutes at most; the script enforces that by itself, and a timer
        of exactly 20 would skip every other run on the second it starts
        early.
      '';
    };

    query = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      example = {
        ipv6 = "1";
      };
      description = ''
        Extra parameters of every feed request (Q-Feeds knows diff, ipv6
        and limit). Never the key: that goes in the header only.
      '';
    };

    maxShrink = lib.mkOption {
      type = lib.types.numbers.between 0 1;
      default = 0.5;
      description = ''
        A new list with fewer than (1 - maxShrink) times the last good
        list's entries is refused and the old one kept. To accept a list
        that shrank on purpose (a smaller tier), remove the old list file.
      '';
    };

    maxListAge = lib.mkOption {
      type = lib.types.ints.positive;
      default = 12 * 3600;
      description = ''
        Seconds after the last accepted fetch of a licensed feed when
        QfeedsListStale fires on grammi; exported as a metric so the rule
        needs no copy of it. The Community tier updates less often and
        needs more (36 h).
      '';
    };

    listDirectory = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      default = "${stateDir}/lists";
      description = "Where the lists are, one <feed_type>.txt each, mode 0640.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      default = name;
      description = "Group that may read the lists; add a server's user to it to serve them.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        # The key in a URL ends up in logs (Q-Feeds' own advice); feed_type
        # is the script's.
        assertion =
          lib.intersectLists (lib.attrNames cfg.query) [
            "api_token"
            "feed_type"
          ] == [ ];
        message = "services.qfeeds.query: api_token and feed_type are not allowed (the key goes in the header only).";
      }
    ];

    services.textfileMetrics.enable = true;
    services.textfileMetrics.writers.${name} = {
      description = "Fetch the Q-Feeds threat-intelligence feeds";
      # The script writes the lists and its metrics itself, also after a
      # failed poll.
      file = null;
      path = [ pkgs.python3 ];
      hardening.network = "any";
      # Started by its timer only: a run on every switch would poll early
      # (the script then only rewrites the metrics) and a failure would
      # fail the switch. A monotonic timer whose OnBootSec has passed fires
      # at once when it is first started.
      startOnActivation = false;
      timer = {
        OnBootSec = "5min";
        OnUnitActiveSec = "${toString cfg.interval}min";
        RandomizedDelaySec = "2min";
      };
      unit = {
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        environment = {
          API_URL = cfg.apiUrl;
          LIST_DIR = cfg.listDirectory;
          STATE_FILE = "${stateDir}/state.json";
          METRIC_PREFIX = config.services.textfileMetrics.metricPrefix;
          MAX_SHRINK = toString cfg.maxShrink;
          MAX_LIST_AGE = toString cfg.maxListAge;
          QUERY = builtins.toJSON cfg.query;
        };
        serviceConfig = {
          LoadCredential = [ "api-key:${cfg.apiKeyFile}" ];
          # The lists and the poll state; writable through StateDirectory
          # despite ProtectSystem=strict.
          StateDirectory = "qfeeds";
          StateDirectoryMode = "0750";
        };
      };
      script = ''
        exec python3 ${./qfeeds-fetch.py}
      '';
    };
  };
}
