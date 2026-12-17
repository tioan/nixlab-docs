# Reusable module: OpenTodoFamily (https://github.com/OpenTodoApp/OpenTodoFamily),
# chores, shopping, meals and calendars for a household on top of one
# OpenTodo workspace (admin/nixlab#1637). One Go binary with the web app
# embedded, one SQLite file; the household's data stays in OpenTodo. Not in
# nixpkgs, so the package is pkgs/opentodofamily.nix (source build).
#
#   services.opentodofamily = {
#     enable = true;
#     publicUrl = "https://opentodofamily.homelab.example";
#     opentodoUrl = "http://127.0.0.1:7610";
#     secretKeyFile = config.sops.secrets.opentodofamily_secret_key.path;
#   };
#
# Settings are OTF_* environment variables (docs/server.md upstream).
#
# State: DynamicUser with StateDirectory=opentodofamily, so the data
# directory is /var/lib/private/opentodofamily (/var/lib/opentodofamily is a
# symlink to it), the path a backup names. It holds family.db (SQLite, WAL):
# sign-ins, the people's `otw_` tokens sealed with the secret key, photos,
# which lists and calendars the home uses. Without the key the copy is
# useless, which is why the key does not live beside it: `secretKeyFile`
# comes in through LoadCredential. Without `secretKeyFile` upstream writes
# secret.key into the data directory on the first start; once a database
# exists, a key file set later must be that same key.
#
# The setup code is printed in the journal while no home is connected
# (`code=XXXX-XXXX-XXXX`, base32); OTF_SETUP_CODE is not set here, so a
# restart prints a new one and nothing about it is stored.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.opentodofamily;
in
{
  imports = [ ./textfile-metrics-lab.nix ];
  options.services.opentodofamily = {
    enable = lib.mkEnableOption "OpenTodoFamily, a household app on top of OpenTodo";
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.nixlab.opentodofamily;
      defaultText = lib.literalExpression "pkgs.nixlab.opentodofamily";
      description = "The OpenTodoFamily server (pkgs/opentodofamily.nix).";
    };
    address = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Address the server listens on; loopback, a reverse proxy in front reaches it.";
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 7620;
      description = "TCP port of the server.";
    };
    publicUrl = lib.mkOption {
      type = lib.types.strMatching "https?://[^/]+";
      example = "https://opentodofamily.homelab.example";
      description = ''
        The address people open (OTF_PUBLIC_URL), no path. Requests for any
        other are refused. Only over https can phones install the app, use it
        offline and get notifications.
      '';
    };
    opentodoUrl = lib.mkOption {
      type = lib.types.nullOr (lib.types.strMatching "https?://[^/]+");
      default = null;
      example = "http://127.0.0.1:7610";
      description = ''
        OpenTodo as this server reaches it (OTF_OPENTODO_URL); plain http
        only inside the network, loopback included. Set here, the app cannot
        change it. null: the owner enters it during setup.
      '';
    };
    opentodoLink = lib.mkOption {
      type = lib.types.nullOr (lib.types.strMatching "https?://[^/]+");
      default = null;
      example = "https://opentodo.homelab.example";
      description = "What \"Open OpenTodo\" opens (OTF_OPENTODO_LINK), when phones reach OpenTodo at another address than this server does.";
    };
    timeZone = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = config.time.timeZone;
      defaultText = lib.literalExpression "config.time.timeZone";
      description = "The home's time zone (TZ): it decides when a day is over. null: UTC.";
    };
    secretKeyFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = ''
        File with the key that seals the stored tokens: 64 hexadecimal
        characters (`openssl rand -hex 32`). Passed as a credential, read by
        root, never part of the data directory. null: upstream makes
        secret.key beside the database.
      '';
    };
    environmentFiles = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      default = [ ];
      description = "Environment files for further OTF_* settings (root reads them before the unit drops privileges).";
    };
  };
  config = lib.mkIf cfg.enable {
    systemd.services.opentodofamily = {
      description = "OpenTodoFamily household app";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      environment = {
        OTF_ADDR = "${cfg.address}:${toString cfg.port}";
        OTF_DATA_DIR = "/var/lib/opentodofamily";
        OTF_PUBLIC_URL = cfg.publicUrl;
      }
      // lib.optionalAttrs (cfg.opentodoUrl != null) { OTF_OPENTODO_URL = cfg.opentodoUrl; }
      // lib.optionalAttrs (cfg.opentodoLink != null) { OTF_OPENTODO_LINK = cfg.opentodoLink; }
      // lib.optionalAttrs (cfg.timeZone != null) { TZ = cfg.timeZone; }
      // lib.optionalAttrs (cfg.secretKeyFile != null) {
        OTF_SECRET_KEY_FILE = "%d/secret-key";
      };
      serviceConfig = {
        ExecStart = lib.getExe cfg.package;
        EnvironmentFile = cfg.environmentFiles;
        LoadCredential = lib.optional (cfg.secretKeyFile != null) "secret-key:${cfg.secretKeyFile}";
        DynamicUser = true;
        StateDirectory = "opentodofamily";
        StateDirectoryMode = "0700";
        UMask = "0077";
        Restart = "on-failure";
        RestartSec = "5s";
      };
      # The shared sandbox (textfile-metrics input), as for OpenTodo.
      # Outbound HTTPS for the browsers' push services; OpenTodo itself is
      # on loopback.
      hardening = {
        enable = true;
        level = "standard";
        network = "any";
      };
    };
  };
}
