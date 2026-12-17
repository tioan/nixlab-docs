# Reusable module: vmauth as the one way in for metrics and logs from other
# hosts, in front of a VictoriaMetrics and a VictoriaLogs that listen on
# loopback only. Every sender is a user of its own (basic auth) and may
# reach only the write paths it needs:
#
#   /api/v1/write    -> VictoriaMetrics (vmagent's remote write)
#   /insert/jsonline -> VictoriaLogs    (Vector's http sink)
#   /api/v1/query    -> VictoriaMetrics (only for users with query = true)
#   /api/v1/import/prometheus -> VictoriaMetrics (only for users with
#                       textfile = true: a laptop pushing a textfile)
#   /opentelemetry/v1/metrics -> VictoriaMetrics (only for users with
#                       otlp = true: an OpenTelemetry Collector pushing
#                       OTLP metrics, protobuf over HTTP)
#
# Everything else - other query APIs, vmui, delete_series, /metrics, /flags -
# is answered by vmauth itself with 400 (no route) or 401 (no or wrong
# credentials); its own internal endpoints listen on loopback only.
#
# forceHost puts the sender's identity on everything it writes: extra_label
# for VictoriaMetrics, extra_fields for VictoriaLogs. For logs the stream
# fields are fixed here as well (logStreamFields): without them a sender
# could send its own `_stream` field and keep a forged `host` in the stream
# identity while only the plain field is replaced. vmauth's own query
# arguments come first and VictoriaLogs reads the first, so a sender's
# _stream_fields or extra_fields are ignored. All checked against VM
# 1.156.0 / VL 1.52.1 on 2026-11-15. Leave forceHost null only for a sender
# that legitimately writes for other hosts (a scraper for devices that
# cannot ship themselves); it keeps its own stream fields.
#
# TLS (tls.listenAddress, nixlab#857): a second listener with TLS 1.3 only,
# so the key exchange is the hybrid X25519MLKEM768 that Go offers by default
# (Go >= 1.24; checked with vmauth 1.157.0 / Go 1.26: `openssl s_client
# -groups X25519MLKEM768` negotiates it, TLS 1.2 is refused). The mesh
# itself is WireGuard, X25519 only - without TLS, recorded traffic (every
# host's journal, the senders' passwords) could be decrypted later.
# Both listeners can run side by side while the senders move over;
# vm_tcplistener_accepts_total{addr=...} shows who still uses the plain one.
# The certificate is handed in as a credential (DynamicUser cannot read
# /var/lib/acme), so a renewed one needs a restart: reloadServices on the
# certificate.
#
# The internal listener (internalListenAddress) follows the first entry of
# vmauth's -tls flags (lib/httpserver/httpserver.go in VictoriaMetrics
# 1.157.0: Serve() reads -tls by index, and the internal listener is a
# separate Serve() call, so its index is 0). With TLS only it speaks TLS
# as well, with the same certificate - internalScheme says which, for
# whoever scrapes it.
#
# Passwords come from environmentFile, one variable per user
# (envName below); vmauth replaces %{VAR} in its config with them, so
# the config in the store holds no secret.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.telemetryIngest;

  # "gw-remote" -> "TELEMETRY_GW_Remote"
  envName = name: "TELEMETRY_" + lib.toUpper (lib.replaceStrings [ "-" ] [ "_" ] name);

  route = paths: target: {
    src_paths = paths;
    url_prefix = target;
  };

  # vmauth's array flags: one value per listener, in the same order; an
  # empty value for the plain one.
  listeners =
    lib.optional (cfg.listenAddress != null) {
      addr = cfg.listenAddress;
      tls = false;
    }
    ++ lib.optional (cfg.tls.listenAddress != null) {
      addr = cfg.tls.listenAddress;
      tls = true;
    };
  perListener = flag: f: map (l: "-${flag}=${f l}") listeners;
  # The internal listener's TLS setting is the first listener's (see above).
  internalTls = listeners != [ ] && (builtins.head listeners).tls;
  credDir = "/run/credentials/vmauth.service";

  withArg = url: arg: if arg == null then url else "${url}?${arg}";

  userConfig = name: u: {
    username = name;
    password = "%{${envName name}}";
    url_map =
      lib.optionals u.write [
        (route [ "/api/v1/write" ] (
          withArg cfg.metricsUrl (if u.forceHost == null then null else "extra_label=host=${u.forceHost}")
        ))
        (route [ "/insert/jsonline" ] (
          withArg cfg.logsUrl (
            if u.forceHost == null then
              null
            else
              "extra_fields=host=${u.forceHost}&_stream_fields=${lib.concatStringsSep "," cfg.logStreamFields}"
          )
        ))
      ]
      ++ lib.optional u.textfile (
        route [ "/api/v1/import/prometheus" ] (
          withArg cfg.metricsUrl (if u.forceHost == null then null else "extra_label=host=${u.forceHost}")
        )
      )
      # extra_label works on VictoriaMetrics' OTLP handler like on the other
      # ingest paths: the labels it sets override the sender's resource
      # attributes of the same name.
      ++ lib.optional u.otlp (
        route [ "/opentelemetry/v1/metrics" ] (
          withArg cfg.metricsUrl (if u.forceHost == null then null else "extra_label=host=${u.forceHost}")
        )
      )
      ++ lib.optional u.query (route [ "/api/v1/query" ] cfg.metricsUrl);
  };

  authConfig = (pkgs.formats.yaml { }).generate "vmauth.yaml" {
    users = lib.mapAttrsToList userConfig cfg.users;
  };
in
{
  imports = [ ./textfile-metrics-lab.nix ];

  options.services.telemetryIngest = {
    enable = lib.mkEnableOption "vmauth as the authenticated ingest endpoint for VictoriaMetrics and VictoriaLogs";

    listenAddress = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = ":8427";
      description = ''
        Where vmauth accepts senders over plain HTTP (vmauth's default
        port); null for TLS only (tls.listenAddress).
      '';
    };

    tls = {
      listenAddress = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = ":8437";
        description = ''
          Where vmauth accepts senders over HTTPS (TLS 1.3 only); null for
          none. Needs certFile and keyFile.
        '';
      };
      certFile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "/var/lib/acme/ingest.example.org/fullchain.pem";
        description = "Certificate chain for tls.listenAddress, read by systemd (may be root-only).";
      };
      keyFile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "/var/lib/acme/ingest.example.org/key.pem";
        description = "Its private key, read by systemd (may be root-only).";
      };
    };

    internalListenAddress = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1:8426";
      description = ''
        vmauth's own /metrics, /health and /-/reload. Kept off
        listenAddress so senders cannot reach them.
      '';
    };

    internalScheme = lib.mkOption {
      type = lib.types.enum [
        "http"
        "https"
      ];
      readOnly = true;
      default = if internalTls then "https" else "http";
      defaultText = lib.literalMD ''"https" when only tls.listenAddress is set, else "http"'';
      description = ''
        What internalListenAddress speaks: vmauth gives it the first
        listener's TLS setting, so with TLS only it is HTTPS with the
        certificate of tls.certFile. A scraper has to verify that against
        the certificate's name, not the loopback address.
      '';
    };

    metricsUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://127.0.0.1:8428";
      description = "VictoriaMetrics to forward to.";
    };

    logsUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://127.0.0.1:9428";
      description = "VictoriaLogs to forward to.";
    };

    logStreamFields = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "host"
        "_SYSTEMD_UNIT"
      ];
      description = ''
        VictoriaLogs stream fields forced for users with forceHost - the
        ones the senders use themselves (modules/log-shipping.nix).
      '';
    };

    environmentFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        KEY=VALUE file with one password per user, named
        TELEMETRY_<USER> (upper case, dashes as underscores). Read by
        systemd, so it may be root-only (a sops template).
      '';
    };

    envName = lib.mkOption {
      type = lib.types.functionTo lib.types.str;
      readOnly = true;
      default = envName;
      description = "User name -> its variable in environmentFile, for whoever writes that file.";
    };

    users = lib.mkOption {
      default = { };
      description = "One entry per sender; the name is the basic-auth user name.";
      type = lib.types.attrsOf (
        lib.types.submodule (
          { name, ... }: {
            options = {
              write = lib.mkOption {
                type = lib.types.bool;
                default = true;
                description = "May write metrics (/api/v1/write) and logs (/insert/jsonline).";
              };
              textfile = lib.mkOption {
                type = lib.types.bool;
                default = false;
                description = ''
                  May POST Prometheus text to /api/v1/import/prometheus - the
                  way for a sender that pushes a textfile (a laptop's usage
                  exporter) instead of running vmagent. Metrics only: no logs,
                  no remote write. `host` is forced like for write.
                '';
              };
              otlp = lib.mkOption {
                type = lib.types.bool;
                default = false;
                description = ''
                  May POST OTLP metrics (protobuf over HTTP) to
                  /opentelemetry/v1/metrics - for a sender that runs an
                  OpenTelemetry Collector, such as Claude Code's on gusto
                  (admin/nixlab#1376). Metrics only, no logs or traces.
                  `host` is forced like for write.
                '';
              };
              query = lib.mkOption {
                type = lib.types.bool;
                default = false;
                description = "May run instant queries (/api/v1/query) - reads every series.";
              };
              forceHost = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = name;
                description = ''
                  `host` forced onto everything this user writes; null keeps the
                  sender's own (for a sender that writes on behalf of others).
                '';
              };
            };
          }
        )
      );
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.users == { } || cfg.environmentFile != null;
        message = "services.telemetryIngest: users need an environmentFile with their passwords.";
      }
    ]
    ++ [
      {
        assertion = listeners != [ ];
        message = "services.telemetryIngest: set listenAddress, tls.listenAddress or both.";
      }
      {
        assertion = cfg.tls.listenAddress == null || (cfg.tls.certFile != null && cfg.tls.keyFile != null);
        message = "services.telemetryIngest.tls: listenAddress needs certFile and keyFile.";
      }
    ]
    ++ lib.mapAttrsToList (name: u: {
      # vmauth refuses to start with a user that has no url_map at all.
      assertion = u.write || u.query || u.textfile || u.otlp;
      message = "services.telemetryIngest.users.${name}: neither write, textfile, otlp nor query - remove the user instead.";
    }) cfg.users;

    systemd.services.vmauth = {
      description = "vmauth - authenticated ingest for VictoriaMetrics and VictoriaLogs";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      serviceConfig = {
        ExecStart = lib.concatStringsSep " " (
          [
            "${pkgs.victoriametrics}/bin/vmauth"
            "-auth.config=${authConfig}"
          ]
          ++ perListener "httpListenAddr" (l: l.addr)
          ++ lib.optionals (cfg.tls.listenAddress != null) (
            perListener "tls" (l: lib.boolToString l.tls)
            ++ perListener "tlsCertFile" (l: lib.optionalString l.tls "${credDir}/tls-cert")
            ++ perListener "tlsKeyFile" (l: lib.optionalString l.tls "${credDir}/tls-key")
            ++ perListener "tlsMinVersion" (l: lib.optionalString l.tls "TLS13")
          )
          ++ [
            "-httpInternalListenAddr=${cfg.internalListenAddress}"
            # Not -logInvalidAuthTokens: it logs the whole Basic token, i.e. a
            # sender's password whenever its user name is mistyped. Rejections
            # are counted at vmauth_http_request_errors_total{reason=...}.
          ]
        );
        EnvironmentFile = lib.mkIf (cfg.environmentFile != null) cfg.environmentFile;
        LoadCredential = lib.mkIf (cfg.tls.listenAddress != null) [
          "tls-cert:${cfg.tls.certFile}"
          "tls-key:${cfg.tls.keyFile}"
        ];
        DynamicUser = true;
        Restart = "on-failure";
        RestartSec = "5s";
      };
      # The shared sandbox (hardening.nix in textfile-metrics): the ingest listens on
      # the mesh, the backends are on loopback.
      hardening = {
        enable = true;
        level = "strict";
        network = "any";
      };
      # A changed password needs a restart (the environment is read at
      # start): restartUnits on whatever writes environmentFile. A changed
      # user list changes ExecStart and restarts anyway.
    };
  };
}
