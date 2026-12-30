# Reusable module: count what a Q-Feeds domain list (modules/qfeeds.nix)
# would block in AdGuard Home beyond its current filters, without adding it
# as a filter (admin/nixlab#1457, phase 1 of the lab's Q-Feeds plan).
#
#   qfeeds-dns.timer --> qfeeds-dns.service (textfile writer, sandboxed)
#     <listDirectory>/<feed>.txt                 the Q-Feeds list (group services.qfeeds.group)
#     GET <adguardUrl>/control/querylog          answered unfiltered queries since the last run
#     GET <referenceUrl>                         the reference list (HaGeZi TIF), daily, ETag
#   --> textfile metrics <prefix>qfeeds_dns_*    counts only
#
# The script is modules/qfeeds-dns.py; its header has the rules. Nothing
# here changes AdGuard: it reads the query log with an API login (GET only)
# and never writes. A query counts when AdGuard answered it unfiltered and
# its name or a parent domain is on the list.
#
# Privacy (and the Q-Feeds EULA, modules/qfeeds.nix): no domain, client
# name or address in a label, the log or the state - counts per client
# group (clientGroups' names) and keyed hashes for the distinct counts.
#
# Metrics, for the row "Threat feeds (Q-Feeds)" of
# hosts/grammi/dashboards/security/nginx-security.json:
#
#   <prefix>qfeeds_dns_would_block_queries_total{group}   unfiltered queries on the list
#   <prefix>qfeeds_dns_checked_queries_total{group}       unfiltered queries checked
#   <prefix>qfeeds_dns_would_block_domains{window}        distinct list entries hit, 24h and 7d
#   <prefix>qfeeds_dns_list_entries                       0: no list (not licensed)
#   <prefix>qfeeds_dns_overlap_ratio{list}                share of the list the reference covers
#   <prefix>qfeeds_dns_overlap_entries{list}, reference_entries{list}
#   <prefix>qfeeds_dns_consecutive_failures, querylog_truncated_total
#   <prefix>qfeeds_dns_last_success_timestamp_seconds, reference_last_success_timestamp_seconds{list}
#   <prefix>qfeeds_dns_last_run_timestamp_seconds
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.qfeedsDns;
  qfeeds = config.services.qfeeds;
  name = "qfeeds-dns";
in
{
  imports = [
    ./textfile-metrics-lab.nix
    ./qfeeds.nix
  ];

  options.services.qfeedsDns = {
    enable = lib.mkEnableOption "counting what a Q-Feeds domain list would block in AdGuard Home";

    feed = lib.mkOption {
      type = lib.types.strMatching "[a-z0-9_]{1,64}";
      default = "malware_domains";
      description = "The Q-Feeds domain feed to match, a list of services.qfeeds.";
    };

    adguardUrl = lib.mkOption {
      type = lib.types.str;
      example = "http://127.0.0.1:3020";
      description = "AdGuard Home's web address, on loopback.";
    };

    adguardUser = lib.mkOption {
      type = lib.types.str;
      description = "AdGuard Home login that reads the query log.";
    };

    adguardPasswordFile = lib.mkOption {
      type = lib.types.str;
      description = "File with that login's password, read as a systemd credential.";
    };

    clientGroups = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf lib.types.str);
      default = { };
      example = {
        mesh = [ "100.64.0.0/10" ];
      };
      description = ''
        Client groups for the counts: a name (the metric label) and its
        networks. Every other client is in defaultGroup.
      '';
    };

    defaultGroup = lib.mkOption {
      type = lib.types.strMatching "[a-z0-9_]{1,32}";
      default = "lan";
      description = "Group of the clients in none of clientGroups.";
    };

    referenceName = lib.mkOption {
      type = lib.types.strMatching "[a-z0-9_]{1,32}";
      default = "hagezi_tif";
      description = "Name of the reference list in the overlap metrics' label list.";
    };

    referenceUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://raw.githubusercontent.com/hagezi/dns-blocklists/main/adblock/tif.txt";
      description = ''
        The list the static overlap is measured against: adblock rules
        (||domain^) or plain domains. Best the same URL AdGuard filters with.
      '';
    };

    referenceInterval = lib.mkOption {
      type = lib.types.ints.positive;
      default = 24 * 3600;
      description = "Seconds between two fetches of the reference list.";
    };

    interval = lib.mkOption {
      type = lib.types.ints.between 1 1440;
      default = 10;
      description = "Minutes between two runs.";
    };

    backfill = lib.mkOption {
      type = lib.types.ints.positive;
      default = 3600;
      description = ''
        Seconds of query log the first run (and the first after the list
        came back) reads; later runs continue where the last one ended.
      '';
    };

    maxEntries = lib.mkOption {
      type = lib.types.ints.positive;
      default = 200000;
      description = ''
        Query log entries read in one run at most; the older rest of a
        longer gap is skipped and counted (querylog_truncated_total).
      '';
    };

    pageSize = lib.mkOption {
      type = lib.types.ints.positive;
      default = 500;
      description = "Query log entries per API request; another one only for tests.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = qfeeds.enable;
        message = "services.qfeedsDns needs services.qfeeds (the list it matches).";
      }
      {
        assertion = !(cfg.clientGroups ? ${cfg.defaultGroup});
        message = "services.qfeedsDns.defaultGroup must not be one of clientGroups.";
      }
      {
        assertion = lib.all (g: builtins.match "[a-z0-9_]{1,32}" g != null) (
          lib.attrNames cfg.clientGroups
        );
        message = "services.qfeedsDns.clientGroups: names a-z, 0-9 and _ only (they are metric labels).";
      }
    ];

    services.textfileMetrics.enable = true;
    services.textfileMetrics.writers.${name} = {
      description = "Count what the Q-Feeds list ${cfg.feed} would block in AdGuard Home";
      # The script writes its metrics itself, also after a failed run.
      file = null;
      path = [ pkgs.python3 ];
      # AdGuard on loopback and the reference list on GitHub.
      hardening.network = "any";
      # By its timer only, as qfeeds-fetch: a run on every switch gains
      # nothing and a failure would fail the switch.
      startOnActivation = false;
      timer = {
        OnBootSec = "10min";
        OnUnitActiveSec = "${toString cfg.interval}min";
        RandomizedDelaySec = "1min";
      };
      unit = {
        after = [
          "network-online.target"
          "adguardhome.service"
        ];
        wants = [ "network-online.target" ];
        environment = {
          ADGUARD_URL = cfg.adguardUrl;
          ADGUARD_USER = cfg.adguardUser;
          LIST_FILE = "${qfeeds.listDirectory}/${cfg.feed}.txt";
          STATE_DIR = "/var/lib/${name}";
          METRIC_PREFIX = config.services.textfileMetrics.metricPrefix;
          REFERENCE_URL = cfg.referenceUrl;
          REFERENCE_NAME = cfg.referenceName;
          REFERENCE_INTERVAL = toString cfg.referenceInterval;
          CLIENT_GROUPS = builtins.toJSON cfg.clientGroups;
          DEFAULT_GROUP = cfg.defaultGroup;
          BACKFILL_SECONDS = toString cfg.backfill;
          MAX_ENTRIES = toString cfg.maxEntries;
          PAGE_SIZE = toString cfg.pageSize;
        };
        serviceConfig = {
          LoadCredential = [ "adguard-password:${cfg.adguardPasswordFile}" ];
          # Reads the lists (0640, modules/qfeeds.nix).
          SupplementaryGroups = [ qfeeds.group ];
          # Counters, cursor, hashes and the reference copy; writable
          # through StateDirectory despite ProtectSystem=strict.
          StateDirectory = name;
          StateDirectoryMode = "0700";
        };
      };
      script = ''
        exec python3 ${./qfeeds-dns.py}
      '';
    };
  };
}
