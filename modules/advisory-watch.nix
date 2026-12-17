# Security advisories for services that are not pinned (admin/nixlab#649,
# "advisory-only list"). Each service of the table below that is enabled on
# the host is compared, by its running package version, with the published
# GitHub security advisories of its project (services.pinnedReleases.advisories,
# modules/pinned-releases.nix). No release-age metric: these services move
# with the nightly update, so the question is only whether the version that
# runs lies in an advisory's range - nixpkgs can be behind a fix.
#
# Import it on every host that already runs the pinned-releases writers; the
# table only picks up what the host has enabled.
#
# Not here, on purpose:
#  - garage: lives on git.deuxfleurs.fr, no GitHub advisories.
#  - services with a pin of their own (immich, karakeep, mealie, netbird,
#    opencloud, Pocket ID, stalwart, container pins): already covered there.
#  - logchef: own package and unit, no NixOS module to read `enable` from;
#    hosts/grammi/logchef.nix adds itself to services.pinnedReleases.advisories.
#  - openinvento: a local image built from upstream main and branches
#    (hosts/ursalia/openinvento.nix), no version number to compare.
#  - mosquitto: runs as a Home Assistant add-on, not on a NixOS host.
#  - nginx/OpenResty, Home Assistant add-ons and other projects without
#    published GitHub advisories; CVEs without a GHSA id.
{ config, lib, ... }:
let
  svc = config.services;

  # name (becomes the metric label package) -> project and running version.
  # `enabled` is read first, so the package of a disabled service is never
  # evaluated. `acknowledged` (GHSA id -> reason and date of the check)
  # holds advisories that were read and do not apply; the reason is the
  # record of the decision, so say what was checked. Entries expire as
  # services.pinnedReleases.acknowledgedAdvisories says. Nothing else is
  # acknowledged: a real hit stays an alert until the version moves.
  table = {
    grafana = {
      enabled = svc.grafana.enable;
      repo = "grafana/grafana";
      version = svc.grafana.package.version;
      acknowledged = {
        "GHSA-8xmm-x63g-f6xv" = {
          reason = "GeoMap SVG stored XSS (CVE-2022-23552); the advisory's range is >=8.1 with no patched version, NVD names the fix as 8.5.16, 9.2.10 and 9.3.4";
          checked = "2026-12-15";
        };
        "GHSA-8wjh-59cw-9xh4" = {
          reason = "Forward OAuth Identity token (CVE-2022-21673); the advisory text names 8.3.4 and 7.5.13 as patched, its patched-versions field is empty and the range > 7.2.0 has no upper bound";
          checked = "2026-12-15";
        };
      };
    };
    traefik = {
      enabled = svc.traefik.enable;
      repo = "traefik/traefik";
      version = svc.traefik.package.version;
    };
    victoriametrics = {
      enabled = svc.victoriametrics.enable;
      repo = "VictoriaMetrics/VictoriaMetrics";
      version = svc.victoriametrics.package.version;
    };
    victorialogs = {
      enabled = svc.victorialogs.enable;
      repo = "VictoriaMetrics/VictoriaLogs";
      version = svc.victorialogs.package.version;
    };
    alertmanager = {
      enabled = svc.prometheus.alertmanager.enable;
      repo = "prometheus/alertmanager";
      version = svc.prometheus.alertmanager.package.version;
    };
    crowdsec = {
      enabled = svc.crowdsec.enable;
      repo = "crowdsecurity/crowdsec";
      version = svc.crowdsec.package.version;
      acknowledged = {
        "GHSA-g9hc-g4w6-4mfx" = {
          reason = "notification-splunk plugin skips TLS verification, no fixed version; no notification plugin is configured on any host (modules/crowdsec.nix)";
          checked = "2026-12-03";
        };
        "GHSA-rh69-4vqj-9gj8" = {
          reason = "kubernetes-audit webhook datasource, fixed in 1.8.0; the acquisitions here are journalctl and file (modules/crowdsec.nix) and appsec on grammi (input crowdsec-waf)";
          checked = "2026-12-03";
        };
        "GHSA-g2x2-jgfg-pg7g" = {
          reason = "HTTP acquisition datasource, fixed in 1.8.0; the acquisitions here are journalctl and file (modules/crowdsec.nix) and appsec on grammi (input crowdsec-waf), no http source";
          checked = "2026-12-03";
        };
      };
    };
    adguardhome = {
      enabled = svc.adguardhome.enable;
      repo = "AdguardTeam/AdGuardHome";
      version = svc.adguardhome.package.version;
    };
    paperless-ngx = {
      enabled = svc.paperless.enable;
      repo = "paperless-ngx/paperless-ngx";
      version = svc.paperless.package.version;
    };
    grist = {
      enabled = svc.grist.enable or false;
      repo = "gristlabs/grist-core";
      version = svc.grist.package.version;
    };
    immich-public-proxy = {
      enabled = svc.immich-public-proxy.enable or false;
      repo = "alangrainger/immich-public-proxy";
      version = svc.immich-public-proxy.package.version;
    };
    chhoto-url = {
      enabled = svc.chhoto-url.enable or false;
      repo = "SinTan1729/chhoto-url";
      version = svc.chhoto-url.package.version;
    };
  };
in
{
  imports = [ ./pinned-releases.nix ];

  config.services.pinnedReleases = {
    advisories = lib.mkMerge (
      lib.mapAttrsToList (
        name: s:
        lib.mkIf s.enabled {
          ${name} = { inherit (s) repo version; };
        }
      ) table
    );
    acknowledgedAdvisories = lib.mkMerge (
      lib.mapAttrsToList (_: s: lib.mkIf s.enabled (s.acknowledged or { })) table
    );
  };
}
