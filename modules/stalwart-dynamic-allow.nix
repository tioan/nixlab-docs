# Reusable module: exempt a client whose address is dynamic but tracked by a
# DNS name (a dyndns name for a home line) from Stalwart's automatic bans.
# admin/nixlab#1019; the CrowdSec side is modules/crowdsec-dynamic-allow.nix.
#
# Stalwart's AllowedIp takes fixed addresses and networks only (feature idea
# for names: support.stalw.art/t/2768). An allowed address is never banned
# (failed logins, RCPT abuse, loitering, scanner paths) and is not blocked
# by an existing BlockedIp either: is_ip_blocked() asks is_ip_allowed()
# first (crates/common/src/network/security.rs, Stalwart 1.2). It also skips
# the spam filter's checks of the client address.
#
# So a timer resolves the name and keeps the AllowedIp entries that carry
# this module's reason in sync (modules/stalwart-dynamic-allow.py): the A
# record widened to ipv4PrefixLength, the AAAA to ipv6PrefixLength (the
# line's delegated prefix: every device behind it has its own address).
# Each entry expires after `lifetime` and the run extends it when less than
# half is left, so a name that stops resolving, or a timer that stops,
# ends the exemption by itself. Stalwart reads AllowedIp, expiry included,
# only when it builds its settings - at start and on the ReloadSettings
# action, not on a write (crates/common/src/cache/reload.rs,
# crates/jmap/src/registry/mapping/action.rs) - so a run that changed
# anything asks for that reload, and the entries are not rewritten on every
# run. Other AllowedIp entries are never touched.
#
# Metrics (textfile writer): addresses resolved and entries in force per
# family, the time of the last successful run.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.stalwartDynamicAllow;
  prefix = config.services.textfileMetrics.metricPrefix;
  # What stalwart-cli reads the login from.
  secretVariable = if cfg.apiKeyFile != null then "STALWART_TOKEN" else "STALWART_PASSWORD";
in
{
  imports = [ ./textfile-metrics-lab.nix ];

  options.services.stalwartDynamicAllow = {
    name = lib.mkOption {
      type = lib.types.nullOr (lib.types.strMatching "([a-z0-9]([a-z0-9-]*[a-z0-9])?\\.)+[a-z]{2,}");
      default = null;
      example = "home-ip.example.org";
      description = "DNS name whose A/AAAA records Stalwart never bans. null: no exemption.";
    };

    reason = lib.mkOption {
      type = lib.types.str;
      default = "dynamic address of ${cfg.name} (stalwart-dynamic-allow)";
      defaultText = lib.literalExpression ''"dynamic address of ''${name} (stalwart-dynamic-allow)"'';
      description = ''
        The `reason` of the AllowedIp entries this module owns; entries with
        another reason are left alone. Changing it orphans the old entries
        until they expire.
      '';
    };

    ipv4PrefixLength = lib.mkOption {
      type = lib.types.ints.between 0 32;
      default = 32;
      description = "Prefix length the A record is widened to.";
    };

    ipv6PrefixLength = lib.mkOption {
      type = lib.types.ints.between 0 128;
      default = 64;
      description = "Prefix length the AAAA record is widened to: the delegated prefix of the line.";
    };

    lifetime = lib.mkOption {
      type = lib.types.ints.positive;
      default = 86400;
      description = ''
        Seconds an entry stays in force without a successful run. The run
        extends it once less than half is left.
      '';
    };

    url = lib.mkOption {
      type = lib.types.str;
      example = "http://127.0.0.1:8080";
      description = "Stalwart's HTTP endpoint for stalwart-cli, reachable over loopback.";
    };

    apiKeyFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        File with an API key, passed as a systemd credential; used instead of
        `user` and `passwordFile`. It needs the permissions `authenticate`,
        `sysAllowedIp{Get,Query,Create,Update,Destroy}`, `sysActionCreate`
        and `actionReloadSettings`.
      '';
    };

    user = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "admin";
      description = "Stalwart user allowed to manage AllowedIp (basic auth).";
    };

    passwordFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "File with that user's password, passed as a systemd credential.";
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.stalwart-cli;
      defaultText = lib.literalExpression "pkgs.stalwart-cli";
      description = "stalwart-cli matching the server.";
    };
  };

  config = lib.mkIf (cfg.name != null) {
    assertions = [
      {
        assertion = (cfg.apiKeyFile != null) != (cfg.user != null && cfg.passwordFile != null);
        message = "services.stalwartDynamicAllow needs either apiKeyFile or user and passwordFile.";
      }
    ];

    services.textfileMetrics.enable = true;
    services.textfileMetrics.writers.stalwart-dynamic-allow = {
      description = "Stalwart AllowedIp entries for ${cfg.name}";
      path = [
        cfg.package
        pkgs.python3
      ];
      # Stalwart and the resolver's stub, both on loopback.
      hardening.network = "loopback";
      unit = {
        after = [ "stalwart.service" ];
        environment = {
          NAME = cfg.name;
          REASON = cfg.reason;
          LIFETIME = toString cfg.lifetime;
          IPV4_PREFIX_LENGTH = toString cfg.ipv4PrefixLength;
          IPV6_PREFIX_LENGTH = toString cfg.ipv6PrefixLength;
          METRIC_PREFIX = prefix;
          STALWART_URL = cfg.url;
          # stalwart-cli keeps a cache under $HOME/.cache; the unit's private /tmp.
          HOME = "/tmp";
        }
        // lib.optionalAttrs (cfg.apiKeyFile == null) { STALWART_USER = cfg.user; };
        serviceConfig.LoadCredential = [
          "secret:${if cfg.apiKeyFile != null then cfg.apiKeyFile else cfg.passwordFile}"
        ];
      };
      script = ''
        ${secretVariable}=$(< "$CREDENTIALS_DIRECTORY/secret")
        export ${secretVariable}
        python3 ${./stalwart-dynamic-allow.py}
      '';
    };
  };
}
