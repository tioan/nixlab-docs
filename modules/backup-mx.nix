# Reusable module: a relay-only secondary MX with Postfix.
#
# It accepts mail for a fixed set of domains while the primary MX is
# unreachable, keeps it queued for days and hands it to the primary - and
# only to the primary - once it is back. Nothing else leaves this host:
# no local delivery, no outbound mail to the internet, no open relay.
#
# What keeps it from becoming a spam and backscatter source:
#   - relay_recipient_maps: only the declared recipients are accepted;
#     everything else is refused during the SMTP dialogue (550), so no
#     bounce is ever sent to a forged sender for an unknown address.
#   - postscreen in front of smtpd: pregreet test and optional DNSBLs
#     (dnsbl.*), before a single smtpd process starts.
#   - anvil rate limits per client, strict HELO and sender checks.
#   - SPF (spf.enable): a sender whose SPF says "fail" for the client's
#     address is deferred (450), not refused. A real sender - a forwarder
#     without SRS, a mailing list - retries, and every retry tries the
#     primary first, which judges it as usual once it is back. Spam bots
#     rarely retry. The primary cannot check SPF itself for mail relayed
#     from here: it would check this host's address.
#   - default_transport and local_transport are error: transports. A
#     message that expires in the queue (queueLifetime) cannot bounce
#     anywhere either - its bounce fails at once and is dropped. The
#     expiry is in the journal and in the exporter's
#     postfix_qmgr_messages_expired_total.
#
# The relay to the primary verifies its certificate (TLS level "verify",
# the system CA bundle unless smtp_tls_CAfile is set elsewhere).
#
# No lab values here: domains, recipients, names and certificate paths
# come from the host (hosts/aldrin/backup-mx.nix). Test:
# tests/backup-mx.nix (`just test-vm backup-mx`).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.backupMx;
  inherit (lib) mkOption types;

  # texthash: read by the daemons at start, no postmap step.
  relayRecipients = pkgs.writeText "backup-mx-relay-recipients" (
    lib.concatMapStrings (r: "${r} OK\n") cfg.recipients
  );
  relayDomains = pkgs.writeText "backup-mx-relay-domains" (
    lib.concatMapStrings (d: "${d} OK\n") cfg.domains
  );

  # With a key, the DNSBL names carry it as their first label (Spamhaus
  # DQS: <key>.zen.dq.spamhaus.net). postscreen names the list in its
  # reply to a rejected client, so the reply map strips that label again.
  dnsblReplyMap = pkgs.writeText "backup-mx-dnsbl-reply" ''
    /^[^.]+\.(.+)$/ $1
  '';
  keyPlaceholder = "@KEY@";

  # policyd-spf (spf-engine): MAIL FROM "fail" is a reject, which
  # defer_if_reject in front of it turns into 450. HELO is not judged,
  # only recorded; a Received-SPF header goes along to the primary.
  spfConfig = pkgs.writeText "backup-mx-policyd-spf.conf" ''
    debugLevel = 1
    TestOnly = 1
    HELO_reject = False
    Mail_From_reject = Fail
    PermError_reject = False
    TempError_Defer = False
    skip_addresses = 127.0.0.0/8,::ffff:127.0.0.0/104,::1
    Header_Type = SPF
    Hide_Receiver = Yes
  '';
in
{
  options.services.backupMx = {
    enable = lib.mkEnableOption "a relay-only secondary MX (Postfix)";

    hostname = mkOption {
      type = types.str;
      example = "mx2.example.org";
      description = ''
        The name this MX answers as (myhostname, HELO towards the primary,
        SMTP banner) - the name the domains' MX records point at, and the
        name of the certificate in tls.
      '';
    };

    domains = mkOption {
      type = types.nonEmptyListOf types.str;
      example = [ "example.org" ];
      description = "Domains accepted and relayed to the primary.";
    };

    recipients = mkOption {
      type = types.nonEmptyListOf types.str;
      example = [
        "alice@example.org"
        "@catchall.example.org"
      ];
      description = ''
        Valid recipients, as full addresses or "@domain" for a domain
        that takes every local part. Anything else in domains is refused
        with 550 during the SMTP dialogue. Address extensions
        (recipientDelimiter) are stripped before the lookup.
      '';
    };

    recipientDelimiter = mkOption {
      type = types.str;
      default = "+";
      description = ''
        Separator of address extensions (alice+tag@...), as the primary
        understands them; "" for none.
      '';
    };

    primary = {
      host = mkOption {
        type = types.str;
        example = "mx1.example.org";
        description = ''
          The primary MX. Mail goes to this name directly (no MX lookup),
          and its certificate must be valid for it.
        '';
      };
      port = mkOption {
        type = types.port;
        default = 25;
        description = "SMTP port of the primary.";
      };
    };

    queueLifetime = mkOption {
      type = types.str;
      default = "14d";
      description = ''
        How long a message waits for the primary before it is dropped
        (maximal_queue_lifetime).
      '';
    };

    retryInterval = mkOption {
      type = types.str;
      default = "30m";
      description = ''
        Longest wait between two delivery attempts of a deferred message
        (maximal_backoff_time) - at most this long after the primary is
        back, the queue drains. The first retry is after 5 minutes.
      '';
    };

    messageSizeLimit = mkOption {
      type = types.ints.positive;
      default = 50 * 1024 * 1024;
      description = ''
        Largest message accepted, in bytes. Not above the primary's limit,
        or the relay fails for good on every message in between.
      '';
    };

    listenAddresses = mkOption {
      type = types.listOf types.str;
      default = [ "all" ];
      example = [
        "192.0.2.25"
        "2001:db8::25"
      ];
      description = ''
        Addresses SMTP listens on (inet_interfaces). With one address per
        family, Postfix also sends from it. IPv6 addresses in brackets.
      '';
    };

    openFirewall = mkOption {
      type = types.bool;
      default = false;
      description = "Open TCP 25 in the firewall.";
    };

    tls = {
      certFile = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "/var/lib/acme/mx2.example.org/fullchain.pem";
        description = ''
          Certificate chain for STARTTLS, read by Postfix as root at the
          start of each smtpd. null offers no STARTTLS.
        '';
      };
      keyFile = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "/var/lib/acme/mx2.example.org/key.pem";
        description = "Private key belonging to tls.certFile.";
      };
    };

    rateLimits = {
      connections = mkOption {
        type = types.ints.positive;
        default = 10;
        description = "Simultaneous connections per client.";
      };
      connectionsPerMinute = mkOption {
        type = types.ints.positive;
        default = 30;
        description = "New connections per client and minute.";
      };
      messagesPerMinute = mkOption {
        type = types.ints.positive;
        default = 30;
        description = "Messages per client and minute.";
      };
      recipientsPerMinute = mkOption {
        type = types.ints.positive;
        default = 60;
        description = "Recipients per client and minute.";
      };
    };

    dnsbl = {
      sites = mkOption {
        type = types.listOf types.str;
        default = [ ];
        example = [ "${keyPlaceholder}.zen.dq.spamhaus.net=127.0.0.[2..11]*3" ];
        description = ''
          postscreen_dnsbl_sites, with weights. "${keyPlaceholder}" stands
          for the content of keyFile. Public resolvers get no answers from
          most lists (Spamhaus among them): use a list's key-based access
          then.
        '';
      };
      threshold = mkOption {
        type = types.ints.positive;
        default = 3;
        description = "postscreen_dnsbl_threshold: score from which a client is refused.";
      };
      keyFile = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "/run/secrets/spamhaus-dqs-key";
        description = ''
          File with the DNSBL access key (one line), put in place of
          "${keyPlaceholder}" in sites when Postfix's configuration is
          written - never into the Nix store. Postfix's replies to refused
          clients name the list without the key.
        '';
      };
    };

    spf.enable = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Check SPF of the envelope sender against the connecting client
        (policyd-spf) and defer (450) a "fail" instead of accepting it.
        Other results pass, with a Received-SPF header for the primary.
      '';
    };

    metrics = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = ''
          Run the Postfix exporter (services.prometheus.exporters.postfix)
          on 127.0.0.1: queue depth and age per queue, accepted and
          rejected mail, delivery results.
        '';
      };
      port = mkOption {
        type = types.port;
        default = 9154;
        description = "Exporter port on 127.0.0.1.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = (cfg.tls.certFile == null) == (cfg.tls.keyFile == null);
        message = "services.backupMx.tls: set certFile and keyFile together.";
      }
      {
        assertion = cfg.dnsbl.keyFile != null || !(lib.any (lib.hasInfix keyPlaceholder) cfg.dnsbl.sites);
        message = "services.backupMx.dnsbl.sites uses ${keyPlaceholder}, but dnsbl.keyFile is not set.";
      }
      {
        # A recipient outside domains would never be relayed, and a domain
        # without any recipient refuses everything - both are typos.
        assertion = lib.all (
          r: builtins.elem (lib.last (lib.splitString "@" r)) cfg.domains
        ) cfg.recipients;
        message = "services.backupMx.recipients: every address must belong to one of services.backupMx.domains.";
      }
    ];

    services.postfix = {
      enable = true;
      # No local mail on this host: nothing may hand mail to it but the
      # network (cron, smartd and friends would otherwise try to send
      # through the relay to the primary, or fail at default_transport).
      setSendmail = lib.mkDefault false;

      settings.main = {
        myhostname = cfg.hostname;
        myorigin = cfg.hostname;
        inet_interfaces = cfg.listenAddresses;
        inet_protocols = "all";
        smtpd_banner = "$myhostname ESMTP";

        # Nothing is delivered here; mail for the domains goes to the
        # primary, everything else nowhere.
        mydestination = "";
        local_recipient_maps = "";
        local_transport = "error:local delivery is disabled";
        default_transport = "error:this host relays to its primary MX only";
        mynetworks = [
          "127.0.0.0/8"
          "[::1]/128"
        ];
        relay_domains = [ "texthash:${relayDomains}" ];
        relay_recipient_maps = [ "texthash:${relayRecipients}" ];
        relay_transport = "relay:[${cfg.primary.host}]:${toString cfg.primary.port}";
        recipient_delimiter = cfg.recipientDelimiter;

        # The queue: days of waiting, frequent retries once the primary
        # is back.
        maximal_queue_lifetime = cfg.queueLifetime;
        bounce_queue_lifetime = cfg.queueLifetime;
        minimal_backoff_time = "5m";
        maximal_backoff_time = cfg.retryInterval;
        queue_run_delay = "5m";
        message_size_limit = cfg.messageSizeLimit;

        # Towards the primary: verified TLS only.
        smtp_tls_security_level = "verify";
        smtp_tls_verify_cert_match = [ "hostname" ];
        smtp_tls_loglevel = 1;
        smtp_helo_name = cfg.hostname;

        # From the internet.
        smtpd_helo_required = true;
        disable_vrfy_command = true;
        smtpd_relay_restrictions = [
          "permit_mynetworks"
          "reject_unauth_destination"
        ];
        smtpd_recipient_restrictions = [
          "reject_non_fqdn_recipient"
          "reject_unauth_destination"
          "reject_unlisted_recipient"
        ]
        ++ lib.optionals cfg.spf.enable [
          # Last: only valid recipients reach the SPF lookup, and its
          # reject becomes a deferral.
          "defer_if_reject"
          "check_policy_service unix:private/policyd-spf"
        ];
        smtpd_helo_restrictions = [
          "reject_invalid_helo_hostname"
          "reject_non_fqdn_helo_hostname"
        ];
        smtpd_sender_restrictions = [
          "reject_non_fqdn_sender"
          "reject_unknown_sender_domain"
        ];
        smtpd_data_restrictions = [ "reject_unauth_pipelining" ];
        smtpd_recipient_limit = 100;
        smtpd_hard_error_limit = 10;
        smtpd_client_connection_count_limit = cfg.rateLimits.connections;
        smtpd_client_connection_rate_limit = cfg.rateLimits.connectionsPerMinute;
        smtpd_client_message_rate_limit = cfg.rateLimits.messagesPerMinute;
        smtpd_client_recipient_rate_limit = cfg.rateLimits.recipientsPerMinute;
        anvil_rate_time_unit = "60s";

        # postscreen: pregreet test and DNSBLs, all before the 220
        # greeting. The deep protocol tests (after 220) are left out:
        # they defer every new client once, which only delays mail that
        # already waited for the primary.
        postscreen_access_list = [ "permit_mynetworks" ];
        postscreen_greet_action = "enforce";
        postscreen_dnsbl_action = "enforce";
        postscreen_dnsbl_threshold = cfg.dnsbl.threshold;
      }
      // lib.optionalAttrs (cfg.dnsbl.sites != [ ] && cfg.dnsbl.keyFile == null) {
        postscreen_dnsbl_sites = cfg.dnsbl.sites;
      }
      // lib.optionalAttrs cfg.spf.enable {
        # The spawned checker stays for many requests (policyd-spf's own
        # recommendation); the default 1000s would kill it mid-session.
        "policyd-spf_time_limit" = "3600s";
      }
      // lib.optionalAttrs (cfg.dnsbl.keyFile != null) {
        postscreen_dnsbl_reply_map = "regexp:${dnsblReplyMap}";
      }
      // lib.optionalAttrs (cfg.tls.certFile != null) {
        smtpd_tls_chain_files = [
          cfg.tls.keyFile
          cfg.tls.certFile
        ];
        smtpd_tls_security_level = "may";
        smtpd_tls_received_header = true;
        smtpd_tls_loglevel = 1;
      };

      # postscreen on port 25, smtpd behind it.
      settings.master = {
        smtp_inet = {
          command = lib.mkForce "postscreen";
          maxproc = 1;
        };
        smtpd = {
          type = "pass";
          command = "smtpd";
        };
        dnsblog = {
          maxproc = 0;
          command = "dnsblog";
        };
        policyd-spf = lib.mkIf cfg.spf.enable {
          command = "spawn";
          # spawn switches to user= itself, which needs root.
          privileged = true;
          maxproc = 0;
          args = [
            "user=nobody"
            "argv=${lib.getExe' pkgs.spf-engine "policyd-spf"}"
            "${spfConfig}"
          ];
        };
        tlsproxy = {
          maxproc = 0;
          command = "tlsproxy";
        };
      };
    };

    # The DNSBL key goes into main.cf at runtime. postfix-setup links
    # main.cf from the store on every run; postconf -e replaces that link
    # with an edited copy (it writes a temp file and renames it).
    systemd.services.postfix-setup.postStart = lib.mkIf (cfg.dnsbl.keyFile != null) ''
      key=$(tr -d '[:space:]' < ${lib.escapeShellArg cfg.dnsbl.keyFile})
      if [ -z "$key" ]; then
        echo "backup-mx: DNSBL key file is empty" >&2
        exit 1
      fi
      sites=${lib.escapeShellArg (lib.concatStringsSep ", " cfg.dnsbl.sites)}
      ${lib.getExe' config.services.postfix.package "postconf"} -c /var/lib/postfix/conf -e \
        "postscreen_dnsbl_sites = ''${sites//${keyPlaceholder}/$key}"
      # The copy holds the key: readable by Postfix, not by everyone.
      chgrp ${config.services.postfix.group} /var/lib/postfix/conf/main.cf
      chmod 0640 /var/lib/postfix/conf/main.cf
    '';

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ 25 ];

    services.prometheus.exporters.postfix = lib.mkIf cfg.metrics.enable {
      enable = true;
      listenAddress = "127.0.0.1";
      inherit (cfg.metrics) port;
    };
  };
}
