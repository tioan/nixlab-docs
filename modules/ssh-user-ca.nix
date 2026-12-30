# SSH user certificates for the agent (admin/nixlab#1962, spec #1960): the
# hosts trust the lab's user CA and accept two principals from it.
#   agent-read          -> user `agent`, forced command lab-agent-read: a fixed
#                          list of read-only questions (version, failed, active,
#                          journal, metrics), every one logged.
#   agent-root@<host>   -> root, forced command lab-agent-root: logs one JSON
#                          line per command (key ID, serial, command line),
#                          then runs it as a normal ssh command would, so
#                          nix copy, nixos-rebuild --target-host and just try
#                          keep working. A principal names one host, so a root
#                          certificate for another host is refused here.
# Off while `keyFiles` is empty: nothing in sshd changes then. The per-host
# keys (authorized_keys.d) are not touched either way; root still logs in
# only on the mesh address (modules/ssh.nix).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.lab.ssh.userCA;
  enabled = cfg.keyFiles != [ ];

  # Key ID and serial of the certificate this connection logged in with.
  # ExposeAuthInfo writes "publickey <cert line>" to $SSH_USER_AUTH.
  certInfo = pkgs.writeShellApplication {
    name = "lab-cert-info";
    runtimeInputs = [
      pkgs.openssh
      pkgs.coreutils
      pkgs.gnused
      pkgs.gnugrep
      pkgs.jq
    ];
    text = ''
      tmp=$(mktemp)
      trap 'rm -f "$tmp"' EXIT
      sed -n 's/^publickey //p' "''${SSH_USER_AUTH:?no SSH_USER_AUTH}" | grep -m1 'cert-v01' > "$tmp"
      out=$(ssh-keygen -L -f "$tmp")
      id=$(sed -n 's/^ *Key ID: "\(.*\)"$/\1/p' <<<"$out")
      serial=$(sed -n 's/^ *Serial: \([0-9]*\)$/\1/p' <<<"$out")
      # "Valid: from <t0> to <t1>" or "Valid: forever"; both times are local
      # time, so their difference is the lifetime. null: no end or no start.
      valid=$(sed -n 's/^ *Valid: from \(.*\) to \(.*\)$/\1|\2/p' <<<"$out")
      life=null
      if [[ -n $valid ]]; then
        t0=$(date -d "''${valid%%|*}" +%s)
        t1=$(date -d "''${valid##*|}" +%s)
        life=$((t1 - t0))
      fi
      jq -cn --arg id "$id" --arg serial "$serial" --argjson life "$life" \
        '{keyid: $id, serial: ($serial | tonumber), lifetime: $life}'
    '';
  };

  # JSON line to the journal; refusing to run when it cannot be written.
  # A certificate valid longer than maxValiditySeconds (or without an end)
  # turns the verdict into refused-lifetime: sshd itself has no such limit.
  logLine = tag: ''
    info=$(${lib.getExe certInfo})
    life=$(jq -r '.lifetime' <<<"$info")
    if [[ $life == null || $life -gt ${toString cfg.maxValiditySeconds} ]]; then
      verdict=refused-lifetime
    fi
    line=$(jq -cn --argjson info "$info" --arg cmd "$cmd" --arg verdict "$verdict" \
      '{v: 1} + $info + {command: $cmd, verdict: $verdict}')
    logger -t ${tag} -p auth.notice -- "$line"
  '';

  readWrapper = pkgs.writeShellApplication {
    name = "lab-agent-read";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.util-linux
      pkgs.systemd
      pkgs.curl
      pkgs.gawk
    ];
    text = ''
      cmd="''${SSH_ORIGINAL_COMMAND:-}"
      verdict=refused
      # Plain words only: no quoting, no shell syntax.
      if [[ -n $cmd && $cmd =~ ^[A-Za-z0-9@._:-]+( [A-Za-z0-9@._:-]+)*$ ]]; then
        read -ra w <<<"$cmd"
        # No leading dash: the name must not reach systemctl as an option.
        unit_ok() { [[ ''${1:-} =~ ^[A-Za-z0-9@][A-Za-z0-9@_.:-]*\.(service|timer)$ ]]; }
        journal_ok() {
          unit_ok "$1" || return 1
          case "$1" in
            ${lib.optionalString (cfg.readJournalUnits != [ ])
              "${lib.concatMapStringsSep "|" lib.escapeShellArg cfg.readJournalUnits}) return 0 ;;"
            }
            *) return 1 ;;
          esac
        }
        # Exact metric names only; the series come from this host's own
        # node_exporter on loopback.
        metric_ok() {
          case "$1" in
            ${lib.optionalString (cfg.readMetrics != [ ])
              "${lib.concatMapStringsSep "|" lib.escapeShellArg cfg.readMetrics}) return 0 ;;"
            }
            *) return 1 ;;
          esac
        }
        case "''${w[0]}:''${#w[@]}" in
          version:1) verdict=ok ;;
          metrics:2) metric_ok "''${w[1]}" && verdict=ok ;;
          failed:1) verdict=ok ;;
          active:2) unit_ok "''${w[1]}" && verdict=ok ;;
          journal:2) journal_ok "''${w[1]}" && verdict=ok ;;
          *) ;;
        esac
      fi
      ${logLine "lab-agent-read"}
      if [[ $verdict == refused-lifetime ]]; then
        echo "lab-agent-read: refused, certificate valid longer than ${toString cfg.maxValiditySeconds} s" >&2
        exit 126
      fi
      if [[ $verdict != ok ]]; then
        echo "lab-agent-read: refused. Allowed: version | failed | active <unit> | journal <unit> (allowlisted units) | metrics <name> (allowlisted names)" >&2
        exit 126
      fi
      case "''${w[0]}" in
        version) readlink /run/current-system ;;
        failed) systemctl --failed --no-legend --plain --no-pager ;;
        active) systemctl is-active "''${w[1]}" ;;
        journal) journalctl --no-pager -n 200 --since -7d -u "''${w[1]}" ;;
        metrics)
          curl -fsS --max-time 5 "http://127.0.0.1:${toString cfg.metricsPort}/metrics" \
            | awk -v n="''${w[1]}" 'index($0, n "{") == 1 || index($0, n " ") == 1'
          ;;
      esac
    '';
  };

  rootWrapper = pkgs.writeShellApplication {
    name = "lab-agent-root";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.util-linux
    ];
    text = ''
      cmd="''${SSH_ORIGINAL_COMMAND:-}"
      verdict=run
      ${logLine "lab-agent-root"}
      if [[ $verdict != run ]]; then
        echo "lab-agent-root: refused, certificate valid longer than ${toString cfg.maxValiditySeconds} s" >&2
        exit 126
      fi
      if [[ -z $cmd ]]; then
        exec "$SHELL" -l
      fi
      exec "$SHELL" -c "$cmd"
    '';
  };

  host = config.networking.hostName;
in
{
  options.lab.ssh.userCA = {
    keyFiles = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      default = [ ];
      example = lib.literalExpression "[ ../hosts/gusto/ssh/yubikey/lab-user-ca-s.pub ]";
      description = ''
        Public keys of the lab's SSH user CA, one file each (a second CA line
        lets a CA be replaced without a gap). Empty: no certificate is
        accepted and sshd stays as it was. Rollout is a separate step
        (admin/nixlab#1960); wiring the real key belongs there.
      '';
    };
    maxValiditySeconds = lib.mkOption {
      type = lib.types.ints.positive;
      default = 3600;
      description = ''
        Longest certificate validity (end minus start) the wrappers accept;
        a certificate valid longer, or forever, is refused and the refusal
        logged. sshd has no such limit, so this is enforced after login, in
        both forced commands (admin/nixlab#1962, review point 3). The
        30-minute certificates of the signing routine are well inside.
      '';
    };
    readJournalUnits = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "nixos-upgrade.service"
        "nix-gc.service"
        "sshd.service"
      ];
      description = ''
        Units whose journal the read principal may fetch (exact names, no patterns).
        Allowlist, as for the agent gate: add a unit only after checking
        that its log holds no secrets.
      '';
    };
    readMetrics = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "node_load1"
        "node_load5"
        "node_load15"
        "node_boot_time_seconds"
        "node_time_seconds"
        "node_memory_MemTotal_bytes"
        "node_memory_MemAvailable_bytes"
        "node_filesystem_size_bytes"
        "node_filesystem_avail_bytes"
        "node_cpu_seconds_total"
        "node_network_receive_bytes_total"
        "node_network_transmit_bytes_total"
      ];
      description = ''
        Metric names the read principal may ask for with `metrics <name>`
        (exact names, no patterns, no arguments beyond the name). The answer
        is every series of that name from this host's own node_exporter on
        loopback. Allowlist: add a name only after checking that neither
        the name nor its labels carry secrets.
      '';
    };
    metricsPort = lib.mkOption {
      type = lib.types.port;
      default = 9100;
      description = "Loopback port of the node_exporter that `metrics <name>` reads.";
    };
  };

  config = lib.mkIf enabled {
    assertions = [
      {
        assertion = lib.all (n: builtins.match "[a-zA-Z_:][a-zA-Z0-9_:]*" n != null) cfg.readMetrics;
        message = "lab.ssh.userCA.readMetrics: only plain metric names (letters, digits, _ and :).";
      }
    ];

    services.openssh = {
      settings = {
        # Joined at build time (no import-from-derivation), a newline after
        # each file in case one lacks it.
        TrustedUserCAKeys = toString (
          pkgs.runCommand "lab-user-ca-keys" { } ''
            for f in ${lib.escapeShellArgs cfg.keyFiles}; do
              cat "$f"
              echo
            done > $out
          ''
        );
        # A user without a file here accepts no certificate at all.
        AuthorizedPrincipalsFile = "/etc/ssh/authorized_principals.d/%u";
        ExposeAuthInfo = true;
      };
    };

    users.users.agent = {
      isNormalUser = true;
      description = "Agent (read-only, SSH certificate)";
      extraGroups = [ "systemd-journal" ];
    };

    # A mode makes etc copy the file instead of linking into /nix/store: with
    # StrictModes sshd refuses a principals file whose path runs through a
    # group-writable directory, and /nix/store (1775 root:nixbld) is one.
    environment.etc."ssh/authorized_principals.d/agent" = {
      mode = "0644";
      text = ''
        restrict,command="${lib.getExe readWrapper}" agent-read
      '';
    };
    environment.etc."ssh/authorized_principals.d/root" = {
      mode = "0644";
      text = ''
        restrict,pty,command="${lib.getExe rootWrapper}" agent-root@${host}
      '';
    };
  };
}
