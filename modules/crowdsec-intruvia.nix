# CrowdSec reports its bans to Intruvia (hosts/grammi/intruvia.nix,
# admin/nixlab#1322, phase 3): the HTTP notification plugin posts every alert
# of the IP ban profile to https://intruvia.homelab.example/api/v1/crowdsec/events.
# Read-only on Intruvia's side: it shows the events, it never bans.
#
# Per host: a machine in Intruvia (Administration -> Machines, producer
# CrowdSec, token scope event:ingest only), its token in
# hosts/<host>/crowdsec-intruvia.yaml (`just intruvia-crowdsec-token <host>`).
# Active only while that file exists AND Intruvia itself is on ("enabled" in
# hosts/grammi/intruvia.json, the switch hosts/grammi/intruvia.nix uses):
# turning Intruvia off also stops the reports, so no host keeps posting into
# a missing service (#1400). This can be merged before any token exists.
#
# The token never enters the Nix store: the plugin config (which the nixpkgs
# module writes into the store) carries ${INTRUVIA_TOKEN}, and CrowdSec
# expands environment variables in a notification config before it hands it
# to the plugin (pkg/csplugin/broker.go, csstring.StrictExpand). The variable
# comes from a sops template as crowdsec.service's EnvironmentFile.
#
# Checking it: the next real ban shows up in Intruvia; delivery errors are in
# crowdsec.service's journal. Not with `cscli notifications test intruvia`:
# in CrowdSec 1.8.2 it pushes no alert to the plugin at all, and from a shell
# without the variable it would send the placeholder (401). Not with
# `cscli notifications reinject` either: Intruvia stores the same alert again
# as a second event (tested 2026-12-13, Intruvia 0.3.0).
#
# Only the default IP ban profile notifies: Intruvia accepts IP-scoped alerts
# only and refuses a whole batch if one alert has another scope (Range, ...).
# The profiles are the module's default list (checked 2026-12-13 on every
# CrowdSec host: nothing else sets profiles), taken from the option's default
# with one change, because a definition replaces the default list. Should
# another module ever set profiles, both lists would be concatenated: then
# this has to move there.
#
# Delivery is best effort (the plugin's own retries, no queue on disk); a down
# Intruvia costs events in the viewer, never a ban.
{
  config,
  lib,
  options,
  ...
}:
let
  host = config.networking.hostName;
  tokenFile = ../hosts + "/${host}/crowdsec-intruvia.yaml";
  hasToken = builtins.pathExists tokenFile;
  release = lib.importJSON ../hosts/grammi/intruvia.json;
  inherit (release) fqdn;
  intruviaOn = release.enabled or false;
  name = "intruvia";
  envVar = "INTRUVIA_TOKEN";
  defaultProfiles = (options.services.crowdsec.settings.type.getSubOptions [ ]).profiles.default;
in
{
  config = lib.mkIf (config.services.crowdsec.enable && hasToken && intruviaOn) {
    sops.secrets.crowdsec_intruvia_token = {
      sopsFile = tokenFile;
      restartUnits = [ "crowdsec.service" ];
    };
    sops.templates."crowdsec-intruvia.env" = {
      content = ''
        ${envVar}=${config.sops.placeholder.crowdsec_intruvia_token}
      '';
      restartUnits = [ "crowdsec.service" ];
    };
    # Read by systemd as root before the start; the file stays 0400 root.
    systemd.services.crowdsec.serviceConfig.EnvironmentFile = [
      config.sops.templates."crowdsec-intruvia.env".path
    ];

    services.crowdsec.settings = {
      notifications = [
        {
          type = "http";
          inherit name;
          log_level = "info";
          # The whole alert list as JSON, what Intruvia's receiver expects.
          format = ''
            {{ . | toJson }}
          '';
          url = "https://${fqdn}/api/v1/crowdsec/events";
          method = "POST";
          headers = {
            Authorization = "Bearer \${${envVar}}";
            "Content-Type" = "application/json";
          };
          # TLS verification stays on (the plugin's default).
        }
      ];
      # The module's default list (settings is a submodule, hence
      # getSubOptions), with notifications on the IP profile.
      profiles = map (
        p: if p.name == "default_ip_remediation" then p // { notifications = [ name ]; } else p
      ) defaultProfiles;
    };
  };
}
