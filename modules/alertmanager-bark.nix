# Alertmanager -> Bark: a webhook receiver that pushes one notification per
# alert group to the Bark iOS app through a bark-server, and replaces it when
# the group resolves (alertmanager-bark.py). Point a webhook_config at
# `services.alertmanagerBark.webhookUrl`.
#
# The device key of the phone reaches the service as a credential
# (LoadCredential), never its command line or environment. The receiver
# listens on loopback only and serves its counters on /metrics at the same
# address.
#
# Tested by tests/alertmanager-bark.nix against a stand-in for bark-server.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.alertmanagerBark;
  receiver = import ./alertmanager-webhook-source.nix { inherit lib; };
in
{
  options.services.alertmanagerBark = {
    enable = lib.mkEnableOption "the Alertmanager webhook receiver that pushes to the Bark app";

    serverUrl = lib.mkOption {
      type = lib.types.str;
      example = "http://127.0.0.1:8096";
      description = "bark-server base URL.";
    };

    deviceKeyFile = lib.mkOption {
      type = lib.types.path;
      example = "/run/secrets/bark_device_key";
      description = ''
        File with the device key the Bark app got when it registered with the
        server, read with LoadCredential.
      '';
    };

    titlePrefix = lib.mkOption {
      type = lib.types.str;
      default = "alert";
      description = ''
        First word of a firing notification's title, also the group the app
        files the notifications under and the start of their ids.
      '';
    };

    metricPrefix = lib.mkOption {
      type = lib.types.str;
      default = "";
      example = "nixlab_";
      description = "Prefix of the metric names on /metrics (before `alert_bark_`).";
    };

    listenAddress = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Address the receiver listens on.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 9099;
      description = "Port of the webhook (/alerts) and /metrics.";
    };

    webhookUrl = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      default = "http://${cfg.listenAddress}:${toString cfg.port}/alerts";
      description = "URL for Alertmanager's webhook_config.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services.alertmanager-bark = {
      description = "Alertmanager webhook receiver for the Bark app";
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        ExecStart = lib.escapeShellArgs [
          (lib.getExe pkgs.python3)
          "-I"
          (receiver "alertmanager-bark.py")
          "--listen"
          "${cfg.listenAddress}:${toString cfg.port}"
          "--server"
          cfg.serverUrl
          "--device-key-file"
          "/run/credentials/alertmanager-bark.service/device-key"
          "--title-prefix"
          cfg.titlePrefix
          "--metric-prefix"
          cfg.metricPrefix
        ];
        LoadCredential = [ "device-key:${cfg.deviceKeyFile}" ];
        DynamicUser = true;
        Restart = "on-failure";
        RestartSec = "10s";
      };
    };
  };
}
