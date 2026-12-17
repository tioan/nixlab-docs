# Reusable module: OpenTodo (https://github.com/OpenTodoApp/OpenTodo), a
# local-first task manager - one Go binary with the web app embedded, one
# SQLite file in its data directory, no other service (admin/nixlab#1296).
# Not in nixpkgs, so the package is pkgs/opentodo.nix (release binary).
#
#   services.opentodo = {
#     enable = true;
#     baseUrl = "https://opentodo.homelab.example";
#   };
#
# The server is configured through OPENTODO_* environment variables only
# (docs/self-hosting/configuration.md upstream). This module sets the ones
# the lab decides; settings that go with the owner's account (SMTP, OIDC
# and the like) come through `environmentFiles` (secrets, e.g. a sops
# template) or `settings` (plain values).
#
# State: DynamicUser with StateDirectory=opentodo, so the data directory is
# /var/lib/private/opentodo (/var/lib/opentodo is a symlink to it) - that is
# the path a backup has to name. It holds opentodo.db (SQLite, WAL),
# push_vapid.pem (the web push key pair: lose it and every device that
# enabled notifications has to subscribe again), attachments/ and
# cache/maps (tiles, 200 MB at most, no backup needed).
#
# Web push is on by default upstream and stays so here (`push`): the server
# sends an encrypted payload to the push service the user's own browser
# chose; it needs baseUrl on the public https address. The iOS relay
# (OPENTODO_APPLE_RELAY) is not set by this module on purpose.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.opentodo;
  onOff = b: if b then "on" else "off";
in
{
  imports = [ ./textfile-metrics-lab.nix ];
  options.services.opentodo = {
    enable = lib.mkEnableOption "OpenTodo, a local-first task manager";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.nixlab.opentodo;
      defaultText = lib.literalExpression "pkgs.nixlab.opentodo";
      description = "The OpenTodo server (pkgs/opentodo.nix).";
    };
    address = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Address the server listens on; loopback, a reverse proxy in front reaches it.";
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 7610;
      description = "TCP port of the server.";
    };
    baseUrl = lib.mkOption {
      type = lib.types.strMatching "https://[^/]+";
      example = "https://opentodo.homelab.example";
      description = ''
        The public https address people use, no path. Cookies are marked
        Secure, the origin check matches, emailed links and web push are
        built from it. A browser request for another host is refused.
      '';
    };
    allowSignup = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Open registration to anyone who can reach the server; people join by invitation instead.";
    };
    setupCode = lib.mkOption {
      type = lib.types.enum [
        "off"
        "required"
      ];
      default = "required";
      description = ''
        `required`: while no owner exists, the setup screen asks for a code
        the server prints once in its log, so nobody can claim a fresh
        server before its operator. The value is a switch, not a secret.
      '';
    };
    push = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Web push for reminders (OPENTODO_PUSH).";
    };
    maps = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Maps for task locations (OPENTODO_MAPS): the server fetches tiles
        from OpenFreeMap and asks Photon (komoot.io) for address search,
        without cookies, tokens or the viewer's address.
      '';
    };
    settings = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      example = {
        OPENTODO_SESSION_DAYS = "30";
      };
      description = "Further OPENTODO_* variables, plain values (no secrets).";
    };
    environmentFiles = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      default = [ ];
      description = "Environment files for secrets (root reads them before the unit drops privileges).";
    };
  };
  config = lib.mkIf cfg.enable {
    systemd.services.opentodo = {
      description = "OpenTodo task manager";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      environment = {
        OPENTODO_ADDR = "${cfg.address}:${toString cfg.port}";
        OPENTODO_DATA_DIR = "/var/lib/opentodo";
        OPENTODO_BASE_URL = cfg.baseUrl;
        OPENTODO_ALLOW_SIGNUP = lib.boolToString cfg.allowSignup;
        OPENTODO_SETUP_CODE = cfg.setupCode;
        OPENTODO_PUSH = onOff cfg.push;
        OPENTODO_MAPS = onOff cfg.maps;
      }
      // lib.optionalAttrs (config.time.timeZone != null) { TZ = config.time.timeZone; }
      // cfg.settings;
      serviceConfig = {
        ExecStart = lib.getExe cfg.package;
        EnvironmentFile = cfg.environmentFiles;
        DynamicUser = true;
        StateDirectory = "opentodo";
        StateDirectoryMode = "0700";
        UMask = "0077";
        # A web restore ends the process with status 75 and expects the
        # supervisor to start it again (upstream docs, Backups).
        Restart = "on-failure";
        RestartSec = "5s";
      };
      # The shared sandbox (textfile-metrics input). Level standard like
      # Mealie: not tried at strict yet. Outbound HTTPS is needed for the
      # map providers, the browsers' push services and later OIDC and SMTP.
      hardening = {
        enable = true;
        level = "standard";
        network = "any";
      };
    };
  };
}
