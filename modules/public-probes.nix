# Reusable module: probe the lab's public endpoints from outside, with
# Prometheus' blackbox exporter. admin/nixlab#169.
#
# What is probed and from which host comes from modules/public-probes-targets.nix
# (the endpoints in inventory.json); each host probes the ones assigned to it.
# The exporter listens on loopback only, and the probes are scraped by this
# host's own scraper - vmagent (modules/metrics-shipping.nix) or, on grammi,
# VictoriaMetrics itself - as one job, `<host>-public-probes`, with the labels
#   target     the endpoint's name, e.g. short.homelab.example
#   path       what was requested, e.g. /healthz
#   ip_family  4 or 6
#   service    the service id in inventory.json
# on probe_success, probe_duration_seconds, probe_http_status_code and
# probe_ssl_earliest_cert_expiry. Alerts PublicServiceDown,
# PublicProbeMissing and ServedCertExpiring in hosts/grammi/alerting/hosts-services.nix,
# dashboard Homelab / Public endpoints.
#
# Local probes (`local`, admin/nixlab#1296): a service that no public probe
# can reach, e.g. one behind the reverse proxy's SSO, is asked on its own
# host, on loopback, by the same exporter - one job, `<host>-local-probes`,
# the same labels (target is the attribute name) and an alert of its own,
# LocalProbeDown. It shows whether the service answers, not whether the way
# to it works.
#
# Probes of public names connect to the public address from
# lab.publicAddresses, not to what this host resolves (admin/nixlab#954,
# see modules/public-probes-targets.nix); the public DNS records are
# probed on their own, over DoT against the upstream resolvers of
# systemd-resolved (services.resolved.settings.Resolve.DNS) - never the
# host's stub, which serves NetBird's mesh zones and /etc/hosts.
#
# Heartbeat (optional, `heartbeat.sopsFile`): every 5 minutes, if all of this
# host's probes succeed, a ping to an external dead man's switch
# (healthchecks.io). The ping asks the exporter directly, not
# VictoriaMetrics, and needs neither grammi's alerting nor Home Assistant: a
# failing endpoint, a dead exporter or a dead host all end in no ping, and
# healthchecks.io notifies on its own channels.
{
  config,
  lib,
  pkgs,
  inventory,
  ...
}:
let
  cfg = config.services.publicProbes;
  host = config.networking.hostName;
  port = config.services.prometheus.exporters.blackbox.port;

  probes =
    lib.filter (p: p.prober == host)
      (import ./public-probes-targets.nix {
        inherit lib inventory;
        inherit (config.lab) publicAddresses;
      }).probes;

  # resolved's upstreams, "address#dot-name" (modules/networking.nix).
  # A DNS probe asks the first one of its own family, so the A and AAAA
  # probes of a name do not share one resolver's outage.
  upstreams = map (
    entry:
    let
      parts = lib.splitString "#" entry;
    in
    {
      address = lib.head parts;
      tlsName = if lib.length parts > 1 then lib.elemAt parts 1 else null;
      family = if lib.hasInfix ":" (lib.head parts) then "6" else "4";
    }
  ) (lib.toList (config.services.resolved.settings.Resolve.DNS or [ ]));
  resolverFor =
    family:
    let
      own = lib.filter (u: u.family == family) upstreams;
    in
    if own != [ ] then lib.head own else lib.head upstreams;

  # What the exporter is asked to probe: the URL (address:port for a TCP
  # probe), or for a DNS probe the resolver's DoT address.
  targetOf =
    p:
    if p.kind == "dns" then
      let
        r = resolverFor p.family;
      in
      "${if r.family == "6" then "[${r.address}]" else r.address}:853"
    else
      p.url;

  httpModule = p: {
    prober = "http";
    timeout = "10s";
    http = {
      method = "GET";
      valid_status_codes = p.status;
      preferred_ip_protocol = "ip${p.family}";
      ip_protocol_fallback = false;
      # The answer of the endpoint itself, not of wherever it points.
      follow_redirects = false;
    }
    // lib.optionalAttrs (p.body != [ ]) { fail_if_body_not_matches_regexp = p.body; }
    // lib.optionalAttrs (p.hostHeader != null) { headers.Host = p.hostHeader; }
    // lib.optionalAttrs (p.serverName != null) { tls_config.server_name = p.serverName; }
    // lib.optionalAttrs (p.location != null) {
      fail_if_header_not_matches = [
        {
          header = "Location";
          regexp = p.location;
        }
      ];
    };
  };

  # A mail listener (modules/public-probes-targets.nix, portChecks): TLS from
  # the start or after STARTTLS, the certificate checked against the
  # endpoint's name, so probe_ssl_earliest_cert_expiry is what the listener
  # serves.
  tcpModule = p: {
    prober = "tcp";
    timeout = "10s";
    tcp = {
      preferred_ip_protocol = "ip${p.family}";
      ip_protocol_fallback = false;
      inherit (p) tls;
      tls_config.server_name = p.serverName;
      query_response = p.queryResponse;
    };
  };

  # The record must be among the answers, after any CNAME the resolver
  # followed; blackbox matches each answer's text form,
  # "<name>.\t<ttl>\tIN\tA\t<address>".
  dnsModule =
    p:
    let
      r = resolverFor p.family;
      type = if p.family == "4" then "A" else "AAAA";
    in
    {
      prober = "dns";
      timeout = "10s";
      dns = {
        query_name = p.fqdn;
        query_type = type;
        transport_protocol = "tcp";
        dns_over_tls = true;
        preferred_ip_protocol = "ip${r.family}";
        ip_protocol_fallback = false;
        valid_rcodes = [ "NOERROR" ];
        validate_answer_rrs.fail_if_none_matches_regexp = [
          "\\tIN\\t${type}\\t${lib.escapeRegex p.address}$"
        ];
      }
      // lib.optionalAttrs (r.tlsName != null) { tls_config.server_name = r.tlsName; };
    };

  localModule = p: {
    prober = "http";
    timeout = "10s";
    http = {
      method = "GET";
      valid_status_codes = [ p.status ];
      preferred_ip_protocol = "ip4";
      ip_protocol_fallback = false;
      follow_redirects = false;
    }
    // lib.optionalAttrs (p.body != [ ]) { fail_if_body_not_matches_regexp = p.body; };
  };
  blackboxConfig = (pkgs.formats.yaml { }).generate "blackbox.yaml" {
    modules =
      lib.listToAttrs (
        map (
          p:
          lib.nameValuePair p.module (
            if p.kind == "dns" then
              dnsModule p
            else if p.kind == "tcp" then
              tcpModule p
            else
              httpModule p
          )
        ) probes
      )
      // lib.mapAttrs' (name: p: lib.nameValuePair "local-${name}" (localModule p)) cfg.local;
  };

  # One target per probe; the __param_ labels become the query of
  # /probe?module=...&target=..., so no relabeling is needed.
  scrapeConfig = {
    job_name = "${host}-public-probes";
    metrics_path = "/probe";
    scrape_interval = "1m";
    # Above the modules' 10 s, so a timeout shows as probe_success 0 and not
    # as a failed scrape.
    scrape_timeout = "15s";
    static_configs = map (p: {
      targets = [ "127.0.0.1:${toString port}" ];
      labels = {
        __param_module = p.module;
        __param_target = targetOf p;
        instance = "${p.fqdn}${p.path} IPv${p.family}";
        target = p.fqdn;
        inherit (p) path;
        ip_family = p.family;
        service = p.id;
      };
    }) probes;
  };

  localScrapeConfig = {
    job_name = "${host}-local-probes";
    metrics_path = "/probe";
    scrape_interval = "1m";
    scrape_timeout = "15s";
    static_configs = lib.mapAttrsToList (name: p: {
      targets = [ "127.0.0.1:${toString port}" ];
      labels = {
        __param_module = "local-${name}";
        __param_target = p.url;
        instance = "${name}${p.path}";
        target = name;
        inherit (p) path;
        ip_family = "4";
        service = name;
      };
    }) cfg.local;
  };
  scrapeConfigs = [ scrapeConfig ] ++ lib.optional (cfg.local != { }) localScrapeConfig;
  hasHeartbeat = cfg.heartbeat.sopsFile != null && builtins.pathExists cfg.heartbeat.sopsFile;
  secretName = "healthchecks_probe_url";

  heartbeat = pkgs.writeShellScript "public-probes-heartbeat" ''
    set -u
    curl=${pkgs.curl}/bin/curl
    ok=1
    ${lib.concatMapStrings (p: ''
      if ! "$curl" -sS --max-time 20 --get http://127.0.0.1:${toString port}/probe \
          --data-urlencode module=${p.module} --data-urlencode target=${lib.escapeShellArg (targetOf p)} \
          | ${pkgs.gnugrep}/bin/grep -qx 'probe_success 1'; then
        echo "${p.fqdn}${p.path} over IPv${p.family} failed" >&2
        ok=0
      fi
    '') probes}
    if [ "$ok" = 1 ]; then
      # A failed ping is not this unit's failure: healthchecks.io notifies
      # once pings stay away, an extra UnitFailed would only repeat it.
      # The URL is a secret: through a config file from a pipe (printf is a
      # shell builtin), never in curl's argv (admin/nixlab#1729).
      "$curl" -fsS --max-time 10 --retry 3 -o /dev/null \
        --config <(printf 'url = "%s"\n' "$(cat "$CREDENTIALS_DIRECTORY/ping-url")") \
        || echo "ping to the dead man's switch failed" >&2
    fi
  '';
in
{
  imports = [ ./textfile-metrics-lab.nix ];

  options.services.publicProbes = {
    enable = lib.mkEnableOption "probes of the public endpoints assigned to this host (modules/public-probes-targets.nix)";
    local = lib.mkOption {
      default = { };
      description = "Services probed on this host over loopback, by the name that becomes the `target` label.";
      example = lib.literalExpression ''
        {
          opentodo = {
            url = "http://127.0.0.1:7610/healthz";
            path = "/healthz";
          };
        }
      '';
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            url = lib.mkOption {
              type = lib.types.strMatching "http://127\\.0\\.0\\.1:[0-9]+/.*";
              description = "What to request, an IPv4 loopback URL.";
            };
            path = lib.mkOption {
              type = lib.types.str;
              description = "The `path` label, what the dashboards show next to the name.";
            };
            status = lib.mkOption {
              type = lib.types.int;
              default = 200;
              description = "The one status code that counts as success.";
            };
            body = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              description = "Regular expressions (Go RE2, multi-line) the body must all match.";
            };
          };
        }
      );
    };

    heartbeat.sopsFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      example = lib.literalExpression "./healthchecks-probe.yaml";
      description = ''
        sops file with the ping URL of an external dead man's switch under
        `${secretName}`, written by `just healthchecks-ping-url probe`. Until
        the file exists, no heartbeat runs.
      '';
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        assertions = [
          {
            assertion = lib.all (p: p.kind != "dns") probes || upstreams != [ ];
            message = "services.publicProbes: DNS probes need resolved's upstream resolvers (services.resolved.settings.Resolve.DNS)";
          }
          {
            assertion = probes != [ ];
            message = "services.publicProbes: no public endpoint is assigned to ${host} in modules/public-probes-targets.nix";
          }
        ];

        services.prometheus.exporters.blackbox = {
          enable = true;
          listenAddress = "127.0.0.1";
          configFile = blackboxConfig;
        };

        services.metricsShipping.extraScrapeConfigs = lib.mkIf config.services.metricsShipping.enable scrapeConfigs;
        services.victoriametrics.prometheusConfig.scrape_configs = lib.mkIf (
          !config.services.metricsShipping.enable
        ) scrapeConfigs;
      }

      (lib.mkIf hasHeartbeat {
        sops.secrets.${secretName}.sopsFile = cfg.heartbeat.sopsFile;

        systemd.services.public-probes-heartbeat = {
          description = "Ping the external dead man's switch while all public probes of ${host} succeed";
          after = [
            "network-online.target"
            "prometheus-blackbox-exporter.service"
          ];
          wants = [ "network-online.target" ];
          serviceConfig = {
            Type = "oneshot";
            DynamicUser = true;
            LoadCredential = [ "ping-url:${config.sops.secrets.${secretName}.path}" ];
            ExecStart = heartbeat;
          };
          # Asks the local blackbox exporter, then one HTTPS call out.
          hardening = {
            enable = true;
            level = "strict";
            network = "any";
          };
        };

        systemd.timers.public-probes-heartbeat = {
          wantedBy = [ "timers.target" ];
          timerConfig = {
            OnBootSec = "2min";
            OnUnitActiveSec = "5min";
          };
        };
      })
    ]
  );
}
