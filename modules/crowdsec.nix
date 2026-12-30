# Things to know about the nixpkgs module (nixos-26.11), found the hard way:
#   - Its data_dir defaults to /var/lib/crowdsec/data; nixos-26.05 kept
#     everything in /var/lib/crowdsec/state: the database (with the machine,
#     the decisions and the hand-registered bouncers' keys), both credential
#     files, console.yaml and the hub. This module keeps `state` for every
#     host that came from 26.05; with the new default a switch would start
#     with an empty database, every bouncer would be refused (nginx and
#     Traefik fail open) and the host would register as a new machine. sunni
#     started on 26.11 and keeps its own `data` (hosts/sunni).
#   - services.crowdsec-firewall-bouncer with registerBouncer.enable destroyed
#     the engine's state directory on 26.05 (see the disabled block below);
#     26.11's register unit looks fixed, but the bouncers' keys are in the
#     database and in sops, so the hand-registered ones stay.
#   - The enrolment key is loaded as a credential into crowdsec-setup,
#     crowdsec and crowdsec-update-hub alike: a missing or unreadable key
#     stops all three (243/CREDENTIALS) - no CrowdSec, no AppSec, the
#     bouncers pass everything.
#   - The generated config sets api.server.listen_uri to 127.0.0.1:8080 by
#     default, which collides with anything else on that port - garage-ui here.
#   - Changing listen_uri does not update an already written
#     local_api_credentials.yaml; delete it (and the machine) to have the setup
#     script regenerate it, or the agent keeps dialling the old port.
#   - The module creates its directories via systemd.tmpfiles, not
#     StateDirectory=. Removing /var/lib/crowdsec by hand breaks the unit's
#     mount namespace until `systemd-tmpfiles --create` re-creates them.
#
# ---------------------------------------------------------------------------
# CrowdSec, one self-contained Security Engine per host.
#
# Each host runs all three parts locally: the agent (parses logs, applies
# scenarios), the Local API on 127.0.0.1:8080 (holds decisions, pulls the
# community blocklist), and the firewall bouncer (enforces them as nftables
# rules). No host depends on the other - a deliberate choice for a two-host
# setup, where a central LAPI would buy little beyond what the shared
# community blocklist already covers, at the price of coupling both hosts to
# one machine and to the mesh being up.
#
# What this is actually for: SSH here is key-only with root confined to the
# mesh (modules/ssh.nix), so the constant bot noise on port 22 cannot
# succeed and CrowdSec mostly quiets the logs. The real target is port 443 -
# pocket-id on zummi is an OIDC provider and the one place where credentials
# can be guessed, and aldrin exposes Garage's S3 API.
{
  config,
  options,
  lib,
  pkgs,
  inventory,
  ...
}:
let
  # Groups whose log directories CrowdSec reads (see the bottom of the file).
  logGroups =
    lib.optional config.services.nginx.enable "nginx"
    ++ lib.optional config.services.traefik.enable "traefik";

  buckets = config.services.crowdsecBuckets;

  # What a banned address still reaches (services.crowdsecBanPass).
  pass = config.services.crowdsecBanPass;
  bouncer = config.services.crowdsec-firewall-bouncer;
  # A connection the redirect below sent to the lifeline's port, as opposed
  # to one that dials that port itself.
  redirected = "tcp dport ${toString pass.tcpRedirect.to} ct original proto-dst ${toString pass.tcpRedirect.port} accept";
  # The bouncer's table for one family, as nixpkgs' module writes it
  # (createRulesets), plus the accepts before the drop and the redirect.
  bouncerTable =
    {
      family,
      addrType,
      set,
      chain,
    }:
    {
      inherit family;
      content = ''
        set ${set} {
          type ${addrType}
          flags timeout
        }

        chain ${chain} {
          type filter hook input priority filter; policy accept;
          ${lib.optionalString (pass.udpPorts != [ ])
            "udp dport { ${
              lib.concatMapStringsSep ", " toString (lib.sort lib.lessThan (lib.unique pass.udpPorts))
            } } accept"
          }
          ${lib.optionalString (pass.tcpRedirect != null) redirected}
          ${family} saddr @${set} drop
        }
      ''
      + lib.optionalString (pass.tcpRedirect != null) ''

        chain ${chain}-redirect {
          type nat hook prerouting priority dstnat; policy accept;
          ${family} saddr @${set} fib daddr type local tcp dport ${toString pass.tcpRedirect.port} redirect to :${toString pass.tcpRedirect.to}
        }
      '';
    };

  # The home line: its dyndns name (kept current by gruffi,
  # openwrt/gruffi/ddns-home.sh) and the prefix it delegates.
  home = inventory.uplinks.home;

  # For the nightly hub upgrade (see crowdsec-update-hub below), all read from
  # the nixpkgs module instead of repeated here. cscli is the package's own,
  # which finds the config in /etc/crowdsec itself.
  csSettings = config.services.crowdsec.settings.config;
  cscli = lib.getExe' config.services.crowdsec.package "cscli";
  csPaths = csSettings.config_paths;
  hubDirs = lib.unique [
    csPaths.hub_dir
    csPaths.data_dir
  ];
  dbPath = csSettings.db_config.db_path;
  # The WAF (input crowdsec-waf, modules/waf-lab.nix) brings its own
  # loopback whitelist (neverBanLoopback); without it, lab-hosts carries
  # loopback.
  wafCoversLoopback =
    options.services ? crowdsecWaf
    && config.services.crowdsecWaf.enable
    && config.services.crowdsecWaf.neverBanLoopback;
in
{
  imports = [
    ./crowdsec-dynamic-allow.nix
    # Bans to Intruvia on grammi, once the host has its token (#1322).
    ./crowdsec-intruvia.nix
  ];

  # S3 clients look like scanners to the HTTP scenarios (see the whitelist
  # below), so their bucket traffic is exempted - but only on the vhost that
  # serves the buckets, recognised by its own access log.
  options.services.crowdsecBuckets = {
    vhost = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "s3.example.org";
      description = ''
        nginx virtualHost (attribute name) that serves the S3 API. It gets
        its own access log, and only lines from that log can be exempted.
        null: no bucket whitelist on this host.
      '';
    };

    buckets = lib.mkOption {
      type = lib.types.listOf (lib.types.strMatching "[a-z0-9][a-z0-9-]*");
      default = [ ];
      example = [
        "backups"
        "nix-cache"
      ];
      description = "Bucket names (path-style) whose ordinary traffic is not counted.";
    };

    logFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      readOnly = true;
      default =
        if config.services.crowdsecBuckets.vhost == null then
          null
        else
          "/var/log/nginx/${config.services.crowdsecBuckets.vhost}.log";
      defaultText = lib.literalExpression ''"/var/log/nginx/''${vhost}.log"'';
      description = ''
        The vhost's access log, in nginx's combined format, for anything else
        that reads nginx's access logs. Matches /var/log/nginx/*.log, so
        CrowdSec and logrotate pick it up without further configuration.
      '';
    };
  };

  # Opening a dashboard is a burst of API requests (see the whitelist below).
  options.services.crowdsecGrafana.traefikRouter = lib.mkOption {
    type = lib.types.nullOr (lib.types.strMatching "[A-Za-z0-9_-]+@[a-z]+");
    default = null;
    example = "grafana@file";
    description = ''
      Traefik router, as its access log names it, that carries only
      signed-in Grafana traffic. Successful reads of Grafana's API through it
      are not counted. null: no exemption on this host.
    '';
  };

  # The firewall bouncer drops everything from a banned address. These stay
  # open to it, so that a ban costs a mesh peer the host's services and not
  # its mesh (see the bouncer's tables below).
  options.services.crowdsecBanPass = {
    udpPorts = lib.mkOption {
      type = lib.types.listOf lib.types.port;
      default = [ ];
      example = [ 51820 ];
      description = ''
        UDP ports a banned address still reaches, if the host's firewall opens
        them. Only for protocols that authenticate every packet or give
        nothing away; the port of services.netbird.clients.mesh is added where
        that client exists.
      '';
    };

    tcpRedirect = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.submodule {
          options = {
            port = lib.mkOption {
              type = lib.types.port;
              example = 443;
              description = "TCP port a banned address dials.";
            };
            to = lib.mkOption {
              type = lib.types.port;
              example = 8444;
              description = ''
                Local port its new connections end at instead. Reachable only
                through the redirect, never directly.
              '';
            };
          };
        }
      );
      default = null;
      description = ''
        A TCP port that leads a banned address to another listener, which
        offers only what it may keep. null: every TCP port is closed to it.
      '';
    };
  };

  config = {
    # Never ban the home line for noise (admin/nixlab#444). Its address is
    # dynamic, so it cannot go into homelab/lab-hosts below; the dyndns name
    # is resolved when a scenario overflows (modules/crowdsec-dynamic-allow.nix).
    # Only the scenarios that banned it before - a workstation running
    # `tofu apply`, a load test of the public path, a client sending junk -
    # so SSH and mail brute force, CVE probes and the WAF's own scenarios
    # still ban a compromised device or a guest at home. The exception is
    # guessing passwords against a web login that answers 401, exempt since
    # 2026-12-23 (see the list below). If that turns out too narrow, the
    # fallback is scenarios = [ ] (all of them).
    # http-admin-interface-probing since 2026-12-06 (admin/nixlab#853): the
    # public-path test of the webmail on sunni (/admin, /api/admin) banned
    # the home line on sunni - IMAP and submission included.
    services.crowdsecDynamicAllow = {
      name = home.dyndnsName or null;
      whitelistName = "homelab/home-line";
      ipv6PrefixLength = home.ipv6PrefixLength;
      scenarios = [
        "crowdsecurity/http-crawl-non_statics"
        "crowdsecurity/http-probing"
      ]
      ++ lib.optionals config.services.nginx.enable [
        "crowdsecurity/http-admin-interface-probing"
        "homelab/http-malformed-request"
        # Wrong passwords on a bypass path (Miniflux's /accounts/ClientLogin,
        # admin/nixlab#2003): six 401 banned the home line on ursalia, and a
        # mistyped client password at home would do the same.
        "LePresidente/http-generic-401-bf"
      ];
    };

    services.crowdsec = lib.mkMerge [
      {
        enable = true;

        # Refreshes the hub index daily; the override further down upgrades the
        # installed items against it and reloads the engine only when that
        # changed something (#487).
        autoUpdateService = true;

        hub.collections = [
          # sshd parsers + brute-force scenarios, plus the base linux set.
          "crowdsecurity/linux"
        ]
        ++ lib.optional config.services.nginx.enable "crowdsecurity/nginx"
        ++ lib.optional config.services.traefik.enable "crowdsecurity/traefik"
        # Postfix and postscreen parsers, SMTP brute-force and relay-probe
        # scenarios (the backup MX, modules/backup-mx.nix).
        ++ lib.optional config.services.postfix.enable "crowdsecurity/postfix";
      }

      # The engine config.
      {
        settings.config = {
          # Where the database, the credentials, console.yaml and the hub live.
          # nixos-26.05's directory, kept so the switch to 26.11 finds the
          # machine, the decisions and the bouncers' keys (see the top of the
          # file); the module's own default is /var/lib/crowdsec/data. A host
          # that started on 26.11 sets its own value.
          config_paths.data_dir = lib.mkDefault "/var/lib/crowdsec/state";

          # Each host runs its own Local API (the module's default).
          api.server.enable = true;

          # Off CrowdSec's default 127.0.0.1:8080, which collides with garage-ui on
          # aldrin - that listens on 8080 (served on the mesh by nginx).
          # Kept identical on both hosts so the two stay comparable, and so a
          # bouncer's api_url does not have to differ per host.
          api.server.listen_uri = "127.0.0.1:8081";

          # CrowdSec's own Prometheus metrics (parsed lines per source, bucket
          # overflows, alerts, active decisions per origin), on loopback like
          # every exporter (modules/metrics.nix, nixlab#15): the host's own
          # vmagent scrapes them there (modules/metrics-shipping.nix).
          prometheus.listen_addr = "127.0.0.1";
        };
      }

      # Local parsers, scenarios and acquisitions.
      {
        settings = {
          # Never ban the lab's own machines.
          #
          # This is not cosmetic: zummi's restic job backs up to
          # s3:https://s3.aldrin.homelab.example nightly at 02:30, over aldrin's *public*
          # address and therefore straight through nginx and into CrowdSec. A backup
          # run is an S3 client issuing a large burst of requests, which is exactly
          # the shape of crowdsecurity's http-dos / http-crawl scenarios. Without
          # this whitelist CrowdSec would eventually ban zummi on aldrin and the
          # backups would fail quietly - services.restic simply errors and nobody
          # looks.
          #
          # The addresses are listed for the whole lab rather than per host, so each
          # machine also refuses to ban the other. The mesh ranges cover anything
          # arriving over NetBird, which is trusted at the firewall anyway.
          #
          # Loopback too (#4): the firewall bouncer's input chain drops by source
          # address with no exception for lo, so a ban on 127.0.0.1 would cut
          # everything this host's services say to each other. grammi's own
          # clients reach its Traefik over loopback, so their requests are
          # judged by AppSec under that address. On a host with the WAF its
          # whitelist <ruleNamespace>/loopback covers it (wafCoversLoopback).
          parsers.s02Enrich = [
            {
              name = "homelab/lab-hosts";
              description = "Never ban the lab's own machines";
              whitelist = {
                reason = "own infrastructure";
                # Every host's public addresses (lab.publicAddresses, from
                # lib/public-addresses.json), then loopback v6.
                ip =
                  lib.concatMap (
                    a:
                    lib.filter (x: x != null) [
                      a.ipv4
                      a.ipv6
                    ]
                  ) (builtins.attrValues config.lab.publicAddresses)
                  ++ lib.optional (!wafCoversLoopback) "::1";
                # The NetBird mesh (both ranges) and loopback.
                cidr = config.lab.mesh.networks ++ lib.optional (!wafCoversLoopback) "127.0.0.0/8";
              };
            }
          ]
          # S3 buckets (services.crowdsecBuckets), by path rather than by IP,
          # because a client's address may be dynamic. Every S3 client looks like
          # a scanner:
          #  - A Nix binary cache: a substituter asks for one narinfo per store
          #    path it might need, and most of them are 404 by design.
          #    crowdsecurity/http-probing banned a whole home network on
          #    2026-10-31, minutes into the first nightly prebuild.
          #  - restic: its GETs for many distinct objects are
          #    http-crawl-non_statics to the letter. Bans every 4 h from 2026-11-07
          #    made a nightly backup fail and lost another client's uploads.
          # Three conditions, all of them needed:
          #  - The line comes from the S3 vhost's own log (evt.Line.Src is the
          #    file, nothing a client can influence). With one access log for all
          #    vhosts, a scanner prefixing its probes with a bucket path was exempt
          #    on every vhost of the host (#307).
          #  - The path is one of the buckets.
          #  - The status is one ordinary bucket traffic produces: 2xx/3xx, 404
          #    for a cache miss, 5xx when the backend is down and clients retry
          #    (restic, nix-cache, an S3 SDK, two weeks of aldrin's log). 400,
          #    401, 403 and 405 - wrong keys, unsigned probes - still count.
          ++ lib.optional (buckets.vhost != null && buckets.buckets != [ ]) {
            name = "homelab/s3-buckets";
            description = "Ordinary S3 client traffic against the buckets";
            whitelist = {
              reason = "S3 bucket traffic";
              expression = [
                "evt.Line.Src == '${buckets.logFile}' && evt.Meta.log_type == 'http_access-log' && evt.Parsed.request matches '^/(${lib.concatStringsSep "|" buckets.buckets})([/?]|$)' && evt.Meta.http_status matches '^([235][0-9][0-9]|404)$'"
              ];
            };
          }
          # NetBird's machine traffic on grammi - REST API, gRPC (signal/
          # management), relay and WebSocket proxy, by Traefik router name
          # (hosts/grammi/netbird.nix). All of it is authenticated (API token,
          # WireGuard keys), there is nothing to guess - but `tofu apply` alone
          # fetches dozens of distinct /api/... paths within seconds, exactly the
          # shape of crowdsecurity/http-crawl-non_statics. It banned the home IP on
          # 2026-10-18 (and the day before), which locked the workstation out of
          # the mesh. The login (/oauth2/), the dashboard and /api/setup stay
          # under CrowdSec. (With nginx this was a separate log CrowdSec skipped.)
          # The -lifeline routers are the same traffic from a banned address
          # (services.crowdsecBanPass, hosts/grammi/netbird.nix).
          ++ lib.optional config.services.traefik.enable {
            name = "homelab/netbird-machine-traffic";
            description = "NetBird API/gRPC/relay through Traefik - authenticated machine traffic";
            whitelist = {
              reason = "NetBird machine traffic";
              expression = [
                "evt.Meta.log_type == 'http_access-log' && evt.Parsed.traefik_router_name matches '^mesh-(grpc|relay|api)(-lifeline)?@'"
              ];
            };
          }
          # Grafana's API on grammi: opening a dashboard, or a script reading
          # them one by one, asks for many distinct /api/... names within
          # seconds, which is what crowdsecurity/http-crawl-non_statics counts
          # (capacity 40, one leaks every 0.5 s). On 2026-12-27 it banned an
          # admin who had signed in through the proxy's SSO, and with the ban
          # went that client's mesh (admin/nixlab#2477). Replayed over 14 days
          # of Traefik's log that was the scenario's only overflow; without
          # these requests Grafana fills its bucket to 9 of 40 at most.
          # As narrow as that allows:
          #  - the signed-in router only; the public dashboards
          #    (grafana-public@file) stay under CrowdSec and the WAF,
          #  - below /api/, and only reads that succeeded: writes, probes that
          #    end in 4xx and failed logins still count.
          # Not for VictoriaMetrics, VictoriaLogs or LogChef: in 30 days they
          # had 143, 10 and 47 requests, with few distinct names.
          ++ lib.optional (config.services.crowdsecGrafana.traefikRouter != null) {
            name = "homelab/grafana-api";
            description = "Reads of Grafana's API by signed-in users";
            whitelist = {
              reason = "signed-in Grafana API reads";
              expression = [
                "evt.Meta.log_type == 'http_access-log' && evt.Parsed.traefik_router_name == '${config.services.crowdsecGrafana.traefikRouter}' && evt.Parsed.request startsWith '/api/' && evt.Parsed.verb in ['GET', 'HEAD'] && evt.Meta.http_status matches '^[23][0-9][0-9]$'"
              ];
            };
          };

          # Clients whose request line is not HTTP at all - a TLS handshake on a
          # plain port, binary junk - get a 400 from nginx and nothing else.
          # crowdsecurity/nginx-logs parses such lines through a fallback pattern
          # without a verb. crowdsecurity/http-probing counts them, but only past
          # 10 distinct paths within about 10 s (replayed on aldrin); real
          # scanners send a handful at a time, so they never filled its bucket
          # (#13). Only nginx: Traefik's parser has no such fallback, and
          # well-formed 400s are left alone on purpose - API clients produce
          # plenty of them (NetBird's on grammi, OIDC token errors).
          #
          # 4 within about 30 min. Replayed against two weeks of aldrin's and
          # zummi's logs this caught 13 and 31 sources, none of them our own; a
          # threshold of 6 per minute caught 5 and 25, and on aldrin only sources
          # other scenarios had already caught. Custom scenarios are not shared
          # with the community blocklist, so a wrong ban stays local.

          scenarios = lib.optional config.services.nginx.enable {
            type = "leaky";
            name = "homelab/http-malformed-request";
            description = "Requests that are not HTTP at all (nginx 400 without a request line)";
            filter = "evt.Meta.log_type == 'http_access-log' && evt.Parsed.program == 'nginx' && evt.Meta.http_status == '400' && evt.Parsed.verb == ''";
            groupby = "evt.Meta.source_ip";
            capacity = 3;
            leakspeed = "10m";
            blackhole = "5m";
            labels = {
              service = "http";
              confidence = 2;
              spoofable = 0;
              classification = [ "attack.T1595" ];
              behavior = "http:scan";
              label = "Malformed HTTP requests";
              remediation = true;
            };
          };

          acquisitions = [
            {
              source = "journalctl";
              journalctl_filter = [ "_SYSTEMD_UNIT=sshd.service" ];
              labels.type = "syslog";
            }
          ]
          ++ lib.optional config.services.nginx.enable {
            source = "file";
            filenames = [ "/var/log/nginx/*.log" ];
            # Logs a vhost deliberately keeps away from CrowdSec: authenticated
            # machine traffic whose request pattern trips the HTTP scenarios (first
            # case: NetBird's API/gRPC on grammi, see hosts/grammi/netbird.nix).
            # Still in the glob for logrotate, which only knows /var/log/nginx/*.log.
            exclude_regexps = [ "\\.no-crowdsec\\.log$" ];
            labels.type = "nginx";
          }
          # Postfix logs through syslog into the journal of its unit, every
          # daemon (smtpd, postscreen, qmgr) under its own identifier.
          ++ lib.optional config.services.postfix.enable {
            source = "journalctl";
            journalctl_filter = [ "_SYSTEMD_UNIT=postfix.service" ];
            labels.type = "syslog";
          }
          # Traefik's JSON access log (hosts/grammi/traefik.nix): only what Traefik
          # itself terminates - mesh.homelab.example and the "apps" entrypoint.
          ++ lib.optional config.services.traefik.enable {
            source = "file";
            filenames = [ "/var/log/traefik/access.log" ];
            labels.type = "traefik";
          };
        };
      }

      {
        # Console enrolment. This is what separates CrowdSec from fail2ban: the
        # host reports its own alerts (attacker IP, scenario, timestamp) and in
        # return receives the community blocklist, i.e. addresses that already
        # misbehaved elsewhere - blocking them before they ever reach us.
        #
        # The token is an account-level enrolment key from app.crowdsec.net; the
        # same value goes into every host's secrets.yaml. The module enrols in
        # its own crowdsec-setup unit, but only with Central API credentials
        # (next option), and loads the key as a credential into all three
        # CrowdSec units: without the file none of them starts (see the top).
        settings.console.enrollKeyFile = config.sops.secrets."crowdsec_enroll_token".path;

        # Without this the setup never registers with the Central API: no
        # community blocklist and no enrolment. In the data directory, the one
        # place besides the config directory the units may write to.
        settings.config.api.server.online_client.credentials_path =
          "${csSettings.config_paths.data_dir}/online_api_credentials.yaml";

        # The log groups (see the end of this block): the module adds them to
        # the user's groups and to the unit's SupplementaryGroups. It has no
        # default, so it is set on every host, empty where there is nothing to
        # read.
        #
        # nginx needs this: /var/log/nginx is drwxr-x--- nginx nginx, so without
        # membership in that group the glob cannot even list the directory and
        # crowdsec reports "No matching files for pattern /var/log/nginx/*.log"
        # while the files are plainly there. The logs themselves are 0640
        # nginx:nginx, i.e. group-readable, so membership is enough - no
        # permission changes on nginx's side. The alternative would be to have
        # nginx log to journald and read it with a journalctl filter, which
        # sidesteps file permissions entirely - worth revisiting if the log
        # paths ever move. Same for Traefik's access log: /var/log/traefik is
        # 0750 traefik:traefik (hosts/grammi/traefik.nix).
        extraGroups = logGroups;
      }
    ];

    # A server-level access_log replaces the inherited one, so the bucket
    # vhost's lines leave the shared access log for its own file.
    services.nginx.virtualHosts = lib.mkIf (buckets.vhost != null) {
      ${buckets.vhost}.extraConfig = ''
        access_log ${buckets.logFile} combined;
      '';
    };

    # Setting extraConfig above would silently create a mistyped vhost.
    assertions = lib.optional (buckets.vhost != null) {
      assertion = config.services.nginx.virtualHosts.${buckets.vhost}.locations != { };
      message = "services.crowdsecBuckets.vhost: no nginx virtualHost \"${buckets.vhost}\" with locations on this host";
    };

    # DISABLED - services.crowdsec-firewall-bouncer with registerBouncer.enable
    # is broken against services.crowdsec in this nixpkgs (crowdsec 1.7.7,
    # bouncer 0.0.34). Two separate faults, both upstream:
    #
    #  1. The register unit invokes the raw `cscli` from the package
    #     (lib.getExe' config.services.crowdsec.package "cscli") instead of the
    #     wrapper the crowdsec module builds. The raw binary insists on
    #     /etc/crowdsec/config.yaml, which the module never creates - the
    #     directory holds only subdirectories. Registration therefore always
    #     fails with "while reading yaml file: open /etc/crowdsec/config.yaml:
    #     no such file or directory", no API key is written, and the bouncer
    #     itself then dies at 243/CREDENTIALS looking for that key.
    #
    #  2. Worse, the register unit declares
    #     StateDirectory = "crowdsec-firewall-bouncer-register crowdsec"
    #     together with DynamicUser = true, while crowdsec.service uses the same
    #     `crowdsec` state directory without DynamicUser. systemd migrates
    #     /var/lib/crowdsec to /var/lib/private/crowdsec and leaves a symlink,
    #     after which crowdsec cannot start at all ("mkdir /var/lib/crowdsec:
    #     file exists"). Merely enabling the bouncer breaks the engine.
    #
    # Hence: register the bouncer by hand with `cscli bouncers add`, keep the key
    # in sops, and hand it over via secrets.apiKeyPath. That avoids both faults -
    # the register unit is only generated when registerBouncer.enable is set, and
    # the bouncer's own unit carries no StateDirectory that could collide.
    #
    # api_url needs no setting: it derives from
    # services.crowdsec.settings.config.api.server.listen_uri, so it follows the
    # move to :8081 automatically.
    #
    # Written against 26.05 (crowdsec 1.7.7, bouncer 0.0.34). 26.11's register
    # unit runs `cscli` from the package with the crowdsec user and no
    # StateDirectory, so both faults look fixed there - not tried, because the
    # keys below are registered in the database that data_dir keeps.
    #
    # The key differs per host - each host runs its own LAPI - so each
    # secrets.yaml carries its own value under the same name.
    services.crowdsec-firewall-bouncer = {
      enable = true;

      # Not a mkEnableOption - this defaults to true, and the module asserts that
      # it is mutually exclusive with secrets.apiKeyPath. Turning it off is what
      # keeps the destructive register unit from being generated at all.
      registerBouncer.enable = false;

      secrets.apiKeyPath = config.sops.secrets."crowdsec_bouncer_api_key".path;

      # The tables are declared below instead.
      createRulesets = false;
    };

    # The bouncer's nftables tables. nixpkgs' module writes them with one rule,
    # "drop everything from a banned address", and no room for another. That
    # drop also took the mesh: WireGuard to this host at once, and on grammi,
    # where NetBird's management, signal and relays live, the client's whole
    # mesh within about 90 minutes (admin/nixlab#2477).
    #
    # An accept has to sit in the bouncer's own chain, before its drop: the
    # chain has the priority of nixos-fw's input chain, a drop is final in any
    # base chain, and an accept only ends its own. So these accepts open
    # nothing by themselves, nixos-fw still judges the packet.
    #
    # The names are the ones the bouncer fills (set-only), read from its
    # settings. NetBird puts an accept for its interface at the top of both
    # chains at runtime.
    #
    # The redirect is NAT, which looks at a connection's first packet only:
    # one that was open when the ban came is dropped like before, and the
    # client's next one ends at the lifeline; after the ban, new ones are
    # normal again.
    networking.nftables.tables = lib.mkIf (bouncer.settings.mode == "nftables") {
      ${bouncer.settings.nftables.ipv4.table} = bouncerTable {
        family = "ip";
        addrType = "ipv4_addr";
        set = bouncer.settings.blacklists_ipv4;
        inherit (bouncer.settings.nftables.ipv4) chain;
      };
      ${bouncer.settings.nftables.ipv6.table} = bouncerTable {
        family = "ip6";
        addrType = "ipv6_addr";
        set = bouncer.settings.blacklists_ipv6;
        inherit (bouncer.settings.nftables.ipv6) chain;
      };
    };

    # The redirect's target is open to redirected connections only.
    networking.firewall.extraInputRules = lib.mkIf (pass.tcpRedirect != null) ''
      ${redirected}
    '';

    services.crowdsecBanPass.udpPorts = lib.optional (
      config.services.netbird.clients ? mesh
    ) config.services.netbird.clients.mesh.port;

    # A reload of nftables deletes and recreates every declared table, the
    # bouncer's sets with it, and the bouncer never notices: it asks the LAPI
    # for changes only and fills the sets once, at its own start. After a
    # deploy that touched any firewall rule, no earlier ban was enforced until
    # then (shown in tests/crowdsec-bouncer-pass.nix). So the reload ends with
    # its restart.
    # try-restart: one stopped on purpose stays stopped. --no-block: it is
    # ordered after nftables.service, which is still reloading here. `-`: the
    # firewall is loaded by then, whatever becomes of this step.
    systemd.services.nftables = lib.mkIf (bouncer.settings.mode == "nftables") {
      serviceConfig.ExecReload = lib.mkAfter [
        "-${config.systemd.package}/bin/systemctl try-restart --no-block crowdsec-firewall-bouncer.service"
      ];
    };

    # Upstream's unit sets no Restart, so systemd's defaults apply: Restart=no
    # and 5 starts in 10 s. A bouncer that fails once - at boot without a
    # network link it exits with "bouncer stream halted" (#803) - then stays
    # down, and nftables enforces no CrowdSec decisions until someone restarts
    # it by hand (#888). on-failure, not always: a deliberate `systemctl stop`
    # stays stopped. No start limit: it keeps retrying every 30 s for as long
    # as the cause lasts. Upstream sets none of these, so no mkForce.
    systemd.services.crowdsec-firewall-bouncer = {
      startLimitIntervalSec = 0;
      serviceConfig = {
        Restart = "on-failure";
        RestartSec = 30;
      };
    };

    sops.secrets."crowdsec_bouncer_api_key" = { };

    # The nixpkgs module links local parsers, scenarios and whitelists as
    # <n>-nixos-generated.yaml (tmpfiles L+) and never removes a link it no
    # longer asks for: an item taken out of a list leaves its file behind, and
    # so did the 26.05 module's links with the store hash in the name, which a
    # host keeps from before the switch. The name inside stays the same, and
    # the old file went on shadowing the new one: grammi's addresses were in
    # homelab/lab-hosts on zummi and it was banned anyway (2026-11-08). So
    # before the start, drop every store link no tmpfiles rule asks for. The
    # same goes for homelab/detect-only after a switch to block.
    # Before the module's own `crowdsec -t` (mkBefore): a stale link can make
    # that config test fail, and then nothing would ever remove the link
    # (tests/crowdsec-state.nix). `+` for root, the unit runs as crowdsec.
    systemd.services.crowdsec.serviceConfig.ExecStartPre = lib.mkBefore [
      "+${pkgs.writeShellScript "crowdsec-prune-links" ''
        set -eu
        ${config.systemd.package}/bin/systemd-tmpfiles --create --prefix=/etc/crowdsec
        ${pkgs.findutils}/bin/find /etc/crowdsec -type l -lname '/nix/store/*' -print |
          while read -r link; do
            ${pkgs.gnugrep}/bin/grep -qFs -- "$link" /etc/tmpfiles.d/*.conf || ${pkgs.coreutils}/bin/rm -v -- "$link"
          done
      ''}"
    ];

    # Nightly hub refresh: upgrade, then reload only if that changed anything
    # (#487).
    #
    # nixpkgs' 26.05 crowdsec-update-hub.service ran `cscli hub update`, which
    # only fetches .index.json; installed items stayed as they were. Its own
    # ExecStartPost (`systemctl reload crowdsec`) never worked: first "Access
    # denied" (the unit does not run as root - hence `+` below), then "Job type
    # reload is not applicable", because nixpkgs cleared the ExecReload of
    # upstream's unit and set none. Until #487 we restarted instead, and that
    # restart was the real upgrade: crowdsec.service's setup script runs
    # `cscli collections install`, which re-downloads installed items the new
    # index marks as outdated. But a restart leaves the AppSec listener
    # (127.0.0.1:7422) down for 10-40 s - setup script, `crowdsec -t` with the
    # CRS, start - and the bouncers pass everything unchecked meanwhile. Up to
    # 2026-11-19 that was 38 of 50 nginx "AppSec check: connection refused"
    # lines in 30 days, while only ~4 of 19 nights actually changed anything.
    #
    # Now the unit runs `cscli hub upgrade` itself (items and data files), and
    # reloads the engine only if the content of a file in the hub or data
    # directory changed. A reload is SIGHUP: crowdsec 1.7.8
    # handles it (cmd/crowdsec/serve.go, HandleSignals -> shutdown +
    # reloadHandler), skipping setup script and process start, so the listener
    # is down for the engine's own re-init only. It still drops it, and the
    # in-memory buckets go too, same as a restart.
    #
    # The upgrade runs as the unit's user, not as root, so no file under the
    # state directory ends up root-owned. Only the systemctl call needs `+`;
    # the two steps talk through a flag file in the unit's RuntimeDirectory.
    #
    # Since 26.11 the module's unit runs `hub update` and `hub upgrade` itself
    # and then always reloads; so ExecStart is cut back to the index update
    # here, and the steps below upgrade and reload when needed.
    systemd.services.crowdsec-update-hub.serviceConfig = {
      ExecStart = lib.mkForce [ "${cscli} --warning hub update" ];
      RuntimeDirectory = "crowdsec-update-hub";
      ExecStartPost = lib.mkForce [
        "${pkgs.writeShellScript "crowdsec-hub-upgrade" ''
          set -eu
          # Content, not timestamps: for a data file past its 7-day shelf life
          # the downloader fetches it again and, if the content is the same,
          # still bumps its times (go-cs-lib downloader, os.Chtimes), so mtime
          # and ctime both claim a change that is not there.
          # The LAPI database lives in the data directory and changes all the
          # time; *.etag files are the downloader's cache validators.
          snapshot() {
            ${pkgs.findutils}/bin/find ${lib.escapeShellArgs hubDirs} -type f \
              ! -path ${lib.escapeShellArg dbPath} ! -path ${lib.escapeShellArg "${dbPath}-*"} ! -name '*.etag' -print0 |
              ${pkgs.coreutils}/bin/sort -zu | ${pkgs.findutils}/bin/xargs -0r ${pkgs.coreutils}/bin/sha256sum
          }
          snapshot >"$RUNTIME_DIRECTORY/before"
          ${cscli} --error hub upgrade
          snapshot >"$RUNTIME_DIRECTORY/after"
          if changed=$(${pkgs.diffutils}/bin/diff "$RUNTIME_DIRECTORY/before" "$RUNTIME_DIRECTORY/after"); then
            echo "hub upgrade changed nothing, no reload"
          else
            echo "hub upgrade changed:"
            echo "$changed" | ${pkgs.gnused}/bin/sed -n 's/^> [0-9a-f]*  //p'
            ${pkgs.coreutils}/bin/touch "$RUNTIME_DIRECTORY/reload"
          fi
        ''}"
        # try-reload-or-restart: a deliberately stopped engine stays stopped.
        "+${pkgs.writeShellScript "crowdsec-hub-reload" ''
          set -eu
          if [ -e "$RUNTIME_DIRECTORY/reload" ]; then
            ${config.systemd.package}/bin/systemctl try-reload-or-restart crowdsec.service
          fi
        ''}"
      ];
    };

    # Must exist in *each* host's secrets.yaml before the first rebuild, or
    # activation fails. Note that this machine's own SSH host key is the only
    # thing that can decrypt it locally - so the secret has to be added with
    # `sops` on the host itself and the result committed back to the repo. That
    # step is easy to forget; garage_ui_oidc_client_secret sat uncommitted on
    # aldrin for a day for exactly this reason.
    sops.secrets."crowdsec_enroll_token" = { };
  };
}
