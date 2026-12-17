# bark-server (https://github.com/Finb/bark-server): takes pushes over HTTP
# and hands them to Apple's push service for the Bark iOS app. nixpkgs has
# the package but no module (checked 2026-12-17, 2.4.0).
#
# A device key is all it takes to push to a phone, and all that is in the
# data directory are the registrations (device key -> APNs token): lost, the
# app registers again and gets a new key. The listener defaults to loopback,
# so that a proxy in front decides who reaches /register.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.barkServer;
in
{
  options.services.barkServer = {
    enable = lib.mkEnableOption "bark-server, the push server of the Bark iOS app";

    package = lib.mkOption {
      type = lib.types.package;
      # Its access log writes every request's URL and body to stdout, device
      # keys and APNs tokens included, and there is no switch for that
      # (2.4.0, router.go). The route pattern stays in the line.
      default = pkgs.bark-server.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace router.go --replace-fail ' => ''${url} ''${body}' ""
        '';
      });
      defaultText = lib.literalExpression "pkgs.bark-server, without URL and body in its access log";
      description = "The bark-server package.";
    };

    listenAddress = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Address the server listens on.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 8096;
      description = "Port the server listens on.";
    };

    url = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      default = "http://${cfg.listenAddress}:${toString cfg.port}";
      description = "Base URL of the listener, for senders on this host.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services.bark-server = {
      description = "bark-server, push server of the Bark app";
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      environment = {
        BARK_SERVER_ADDRESS = "${cfg.listenAddress}:${toString cfg.port}";
        BARK_SERVER_DATA_DIR = "/var/lib/bark-server";
      };
      serviceConfig = {
        ExecStart = lib.getExe cfg.package;
        DynamicUser = true;
        StateDirectory = "bark-server";
        StateDirectoryMode = "0700";
        Restart = "on-failure";
        RestartSec = "10s";
      };
    };
  };
}
