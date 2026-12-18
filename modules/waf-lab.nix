# The lab's glue for the AppSec WAF (services.crowdsecWaf, our public flake
# admin/nixos-crowdsec-waf, input crowdsec-waf): its names and packages, and
# where the bouncer key lives. The WAF module itself takes the key as a
# runtime path and knows nothing of sops or this repository's layout
# (admin/nixlab#327, item 9).
#
# `just waf-key <host>` registers the bouncer with the host's LAPI and writes
# its key to hosts/<host>/waf.yaml (sops): crowdsec_nginx_bouncer_api_key on
# an nginx host, crowdsec_traefik_bouncer_api_key on a Traefik host. Until
# that file exists the AppSec engine runs, but no proxy asks it.
#
# The Traefik plugin judges the client by X-Forwarded-For only when the peer
# is the mesh: the NetBird reverse proxy reaches Traefik's apps entrypoint
# from there (hosts/grammi/traefik.nix).
#
# Plus the metrics for "AppSec unreachable" and "AppSec refuses the key": a
# textfile writer (modules/textfile-metrics-lab.nix) runs the WAF module's probe
# once a minute with the bouncer's key. Both bouncers fail open
# (services.crowdsecWaf.failOpen), so without it an AppSec that is down would only
# show as a WAF that never blocks. The alerts are WafAppsecDown and
# WafAppsecProbeFailed (also for a missing key) in
# hosts/grammi/alerting/security.nix.
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.services.crowdsecWaf;
  keyFile = ../hosts + "/${config.networking.hostName}/waf.yaml";
  prefix = config.services.textfileMetrics.metricPrefix;
  hasKey = builtins.pathExists keyFile;
  onTraefik = config.services.traefik.enable;
  # The key of whichever bouncer this host runs; null until `just waf-key`.
  bouncerKey = if onTraefik then cfg.traefik.apiKeyFile else cfg.nginx.apiKeyFile;
in
{
  imports = [ inputs.crowdsec-waf.nixosModules.default ];

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        # The lab's names, kept from before the module had options for
        # them: rule names in alerts, exclusions in the host files
        # ("homelab/no-server-side-scripts"), metric names in the alerts and
        # dashboards on grammi (nixlab_waf_*). The packages come through the
        # flake's overlay, so a `hotfix` (modules/hotfixes.nix) reaches them.
        services.crowdsecWaf = {
          ruleNamespace = "homelab";
          metricPrefix = "nixlab_";
          luaBouncerPackage = pkgs.nixlab.crowdsec-lua-bouncer;
          traefikPluginPackage = pkgs.nixlab.crowdsec-traefik-plugin;
        };

        services.textfileMetrics.writers.waf-appsec-up = {
          description = "Whether the AppSec WAF answers and accepts the bouncer key";
          hardening.network = "loopback";
          timer = {
            OnBootSec = "1min";
            OnUnitActiveSec = "1min";
          };
          # With the key the probe sends a full request and checks for a 200;
          # without one it only opens a connection (the module's
          # probe.package). The key comes in as a credential: the sops file
          # stays readable by its owner only.
          # A plain string on purpose: as an indented string the leading space
          # counts as indentation and is stripped, which glued the argument
          # onto the program path (admin/nixlab#452).
          script =
            lib.escapeShellArgs [ (lib.getExe cfg.probe.package) ]
            + lib.optionalString (bouncerKey != null) " \"$CREDENTIALS_DIRECTORY/bouncer-key\"";
          unit.serviceConfig.LoadCredential = lib.optional (bouncerKey != null) "bouncer-key:${bouncerKey}";
        };

        # Whether this host has a bouncer key at all. Without one the probe
        # only opens a connection and reports up=1, so WafAppsecProbeFailed
        # stays quiet (#1047). Fixed at build time by the presence of
        # hosts/<host>/waf.yaml: it says "just waf-key has not run", not
        # whether the key works (the probe covers that). Only the 1 or 0 is
        # exported, never the key.
        services.textfileMetrics.writers.waf-appsec-key = {
          description = "Whether the AppSec bouncer of this host has a key configured";
          hardening.network = "loopback";
          timer = {
            OnBootSec = "1min";
            OnUnitActiveSec = "1min";
          };
          script = ''
            echo "# HELP ${prefix}waf_appsec_key_configured Whether a bouncer key for the AppSec WAF is configured on this host (1) or not yet (0)."
            echo "# TYPE ${prefix}waf_appsec_key_configured gauge"
            echo "${prefix}waf_appsec_key_configured ${if bouncerKey != null then "1" else "0"}"
          '';
        };
      }

      (lib.mkIf (hasKey && !onTraefik) {
        sops.secrets.crowdsec_nginx_bouncer_api_key = {
          sopsFile = keyFile;
          restartUnits = [ "nginx.service" ];
        };
        services.crowdsecWaf.nginx.apiKeyFile = config.sops.secrets.crowdsec_nginx_bouncer_api_key.path;
      })
      (lib.mkIf (hasKey && onTraefik) {
        sops.secrets.crowdsec_traefik_bouncer_api_key = {
          sopsFile = keyFile;
          owner = config.services.traefik.user or "traefik";
          restartUnits = [ "traefik.service" ];
        };
        services.crowdsecWaf.traefik = {
          enable = true;
          apiKeyFile = config.sops.secrets.crowdsec_traefik_bouncer_api_key.path;
          trustedProxies = config.lab.mesh.networks;
        };
      })
    ]
  );
}
