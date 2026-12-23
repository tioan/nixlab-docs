# The lab side of maintenance mode, the input maintenance-mode
# (github.com/tioan/nixos-maintenance-mode, #327, item 5):
# German pages under the lab's name, one bypass cookie for every service
# under the lab's domain, the token from sops.
#
# The token: hosts/<host>/maintenance.yaml, the same on every host, made
# with `just maintenance-token`; `just maintenance-key` copies it. Switching
# from the workstation: `just maintenance <name> on|off|status`. Docs:
# docs/site/*/how-to/maintenance.md.
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.services.maintenanceMode;
  host = config.networking.hostName;

  tokenFile = ../hosts + "/${host}/maintenance.yaml";
  hasToken = builtins.pathExists tokenFile;

  # Every name with a switch on this host, for the flag `all`.
  names = lib.unique (
    map (
      n:
      let
        inherit (config.services.nginx.virtualHosts.${n}) serverName;
      in
      if serverName != null then serverName else n
    ) cfg.nginx.vhosts
    ++ cfg.traefik.names
  );
in
{
  imports = [
    # The lab's textfile-metrics setup; the input's `hardening` module is
    # the same file (follows), imported once.
    ./textfile-metrics-lab.nix
    inputs.maintenance-mode.nixosModules.sops
  ];

  config = lib.mkIf cfg.enable {
    warnings =
      lib.optional (!hasToken)
        "maintenance: no hosts/${host}/maintenance.yaml - the bypass cookie is disabled; run `just maintenance-token`.";

    # The names in maintenance as a metric, for the probe panels of
    # hosts/grammi/dashboards/ (hosts-overview.json, public-endpoints.json).
    services.textfileMetrics.enable = true;
    services.textfileMetrics.writers.web-maintenance = {
      description = "Web names in maintenance for node_exporter's textfile collector";
      file = "web-maintenance.prom";
      script = lib.escapeShellArgs (
        [
          pkgs.runtimeShell
          "${./web-maintenance-metrics.sh}"
          "/var/lib/maintenance"
        ]
        ++ names
      );
      timer = {
        OnBootSec = "2min";
        OnUnitActiveSec = "1min";
        AccuracySec = "5s";
      };
    };

    services.maintenanceMode = {
      language = "de";
      page.brand = "nixlab";
      # Where the key is: the lab's sops secret.
      texts."200".text =
        "Mit dem Schlüssel aus sops (maintenance_bypass_token) setzt diese Seite ein Cookie für alle Dienste unter @SCOPE@.";

      bypass = {
        # The name from before the extraction, so cookies already set
        # keep working.
        cookieName = "nixlab_maint_bypass";
        cookieDomain = "homelab.example";
      };

      sops = lib.mkIf hasToken {
        enable = true;
        file = tokenFile;
      };
    };
  };
}
