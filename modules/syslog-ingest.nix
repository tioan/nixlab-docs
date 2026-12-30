# Reusable module: a syslog input over TLS for this host's VictoriaLogs
# (services.victorialogs), for a device that can send syslog but cannot run a
# log shipper. RFC 5424 or RFC 3164 over TCP (RFC 5425 octet counting or line
# breaks), TLS 1.3 only, IPv4 and IPv6. No UDP, no clear text.
#
# Syslog has no authentication: whoever reaches the port can write, under any
# name in the message. So the listener names the sender itself - `host` on
# every line comes from here, the message's own name stays in `hostname`, the
# address in `remote_ip` - and the module opens no firewall port. Reach it
# through an interface the firewall trusts (a VPN), and let that network's
# rules admit only the one sender. A second sender wants a listener of its
# own.
#
# The certificate is handed in as credentials (VictoriaLogs runs with
# DynamicUser and cannot read /var/lib/acme), so a renewed one needs a
# restart: add victorialogs.service to the certificate's reloadServices.
{ config, lib, ... }:
let
  cfg = config.services.syslogIngest;
  # The credential's path spelt out: the victorialogs module escapes "%",
  # so systemd's %d would not reach it.
  credential = name: "/run/credentials/victorialogs.service/${name}";
in
{
  options.services.syslogIngest = {
    enable = lib.mkEnableOption "a syslog input over TLS for this host's VictoriaLogs";

    port = lib.mkOption {
      type = lib.types.port;
      default = 6514;
      description = "TCP port of the listener (RFC 5425's by default).";
    };

    host = lib.mkOption {
      type = lib.types.str;
      example = "kvm";
      description = "`host` field of every line, whatever the message calls itself.";
    };

    certFile = lib.mkOption {
      type = lib.types.str;
      example = "/var/lib/acme/logs.example.org/fullchain.pem";
      description = "Certificate chain the sender verifies.";
    };

    keyFile = lib.mkOption {
      type = lib.types.str;
      example = "/var/lib/acme/logs.example.org/key.pem";
      description = "Its private key.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.victorialogs.extraOptions = [
      # The listener is IPv4 only without it.
      "-enableTCP6"
      "-syslog.listenAddr.tcp=:${toString cfg.port}"
      "-syslog.tls"
      "-syslog.tlsCertFile=${credential "syslog-cert"}"
      "-syslog.tlsKeyFile=${credential "syslog-key"}"
      "-syslog.useRemoteIP.tcp"
      "-syslog.extraFields.tcp=${builtins.toJSON { inherit (cfg) host; }}"
      # The default adds proc_id: a stream per process ID.
      "-syslog.streamFields.tcp=${
        builtins.toJSON [
          "host"
          "app_name"
        ]
      }"
    ];

    systemd.services.victorialogs.serviceConfig.LoadCredential = [
      "syslog-cert:${cfg.certFile}"
      "syslog-key:${cfg.keyFile}"
    ];
  };
}
