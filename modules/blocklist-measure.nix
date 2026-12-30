# Measures what IP blocklists would add on top of CrowdSec, inbound, without
# blocking anything (admin/nixlab#1456; it replaces v64-measure.nix of
# #171, whose v64 list was dropped). Run for about 30 days per list, then
# decide per list: block with guardrails, or drop it.
#
# Each source is one list, one address or CIDR per line, fetched over HTTP(S)
# from `url` (conditional: Last-Modified and ETag). Today the only source is
# Q-Feeds' malware_ip, served by ursalia inside the lab (modules/qfeeds.nix,
# #1455): no Q-Feeds key on this host. A source with `url = null` fetches
# nothing and counts nothing until it is set.
#
# Two counting points in the input hook, rules with `counter` and no verdict,
# one counter per source, point and family:
#   pre   priority filter - 10, before CrowdSec's bouncer and the firewall:
#         every packet from a listed source.
#   post  priority filter + 10, after both: what CrowdSec and nixos-fw let
#         through - the traffic the list would actually have stopped in
#         addition.
# Next to the counters: how many entries of each list CrowdSec's bouncer
# sets hold as well, and, with more than one source, how many entries two
# lists share.
#
# NetBird's client watches for foreign input chains and puts an
# `iifname "nb-mesh" accept` at the top of each, these two included (seen on
# zummi 2026-11-15). Harmless here: accept only ends that base chain, CrowdSec
# and nixos-fw still see the packet, and mesh sources are never on a list.
#
# The table is this module's own, not in networking.nftables.tables: the
# nftables service deletes and re-creates its declared tables on every
# reload, which would empty the sets and reset the counters on each switch.
# blocklist-table adds what is missing (`add` keeps existing sets and
# counters) and rewrites the two chains, so a new source takes effect on the
# next switch; loading a list only replaces its set contents, in one nft
# transaction. Stopping blocklist-table (or removing this module) deletes the
# table.
#
# Never an empty set, and the last good list stays: a failed download, a
# list with an unparsable line or fewer than minEntries entries is refused.
# Nothing of a list's content goes to the log or the metrics (Q-Feeds EULA:
# internal use only); the state directory is 0750.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.blocklistMeasure;
  # Its own writer directory (modules/textfile-metrics-lab.nix), shared by the
  # four units below, which all run as this user.
  user = "blocklist-measure";
  textfileDir = config.services.textfileMetrics.directories.${user}.path;
  # Creates that directory before the sandbox needs it (see the option).
  prepareDir = config.services.textfileMetrics.directories.${user}.execStartPre;
  # nft needs CAP_NET_ADMIN and a netlink socket; nothing here needs more.
  sandbox =
    extra:
    lib.recursiveUpdate {
      enable = true;
      level = "strict";
      network = "netlink";
      capabilities = [ "CAP_NET_ADMIN" ];
      umask = "0022";
      writablePaths = [ "-${textfileDir}" ];
    } extra;
  stateDir = "/var/lib/blocklist-measure";
  helper = "${pkgs.python3}/bin/python3 -I ${./blocklist-measure.py}";
  table = "inet blocklist";
  names = lib.attrNames cfg.sources;
  listOf = name: "${stateDir}/${name}/list.txt";

  points = [
    {
      name = "pre";
      priority = "filter - 10";
    }
    {
      name = "post";
      priority = "filter + 10";
    }
  ];
  families = [
    {
      name = "ipv4";
      set = "v4";
      type = "ipv4_addr";
      addr = "ip";
    }
    {
      name = "ipv6";
      set = "v6";
      type = "ipv6_addr";
      addr = "ip6";
    }
  ];
  forEach = xs: f: lib.concatMapStrings f xs;

  # Idempotent: `add` leaves what exists alone (set contents, counter
  # values); the chains are flushed and filled again.
  skeleton = pkgs.writeText "blocklist-skeleton.nft" (
    ''
      add table ${table}
    ''
    + forEach names (
      s:
      forEach families (f: ''
        add set ${table} ${s}_${f.set} { type ${f.type}; flags interval; auto-merge; }
      '')
      + forEach points (p: forEach families (f: "add counter ${table} ${s}_${p.name}_${f.name}\n"))
    )
    + forEach points (
      p:
      ''
        add chain ${table} ${p.name} { type filter hook input priority ${p.priority}; policy accept; }
        flush chain ${table} ${p.name}
      ''
      + forEach names (
        s:
        forEach families (
          f:
          "add rule ${table} ${p.name} ${f.addr} saddr @${s}_${f.set} counter name \"${s}_${p.name}_${f.name}\"\n"
        )
      )
    )
  );

  overlapCmd = lib.concatStringsSep " " (
    [
      helper
      "overlap"
      "${textfileDir}/blocklist-overlap.prom"
      "ip"
      cfg.crowdsec.ipv4.table
      cfg.crowdsec.ipv4.set
      "ip6"
      cfg.crowdsec.ipv6.table
      cfg.crowdsec.ipv6.set
    ]
    ++ map (s: "${s}=${listOf s}") names
  );

  # Replaces one source's set contents in one transaction; counters keep
  # running. Nothing without a list; render refuses an empty one.
  load = s: ''
    if [ -s ${listOf s} ]; then
      if ${helper} render ${s} ${listOf s} ${stateDir}/${s}/load.nft ${textfileDir}/blocklist-list-${s}.prom; then
        nft -f ${stateDir}/${s}/load.nft
      else
        echo "${s}: list not loaded, the set keeps its contents"
      fi
    fi
  '';
  loadAll = ''
    ${forEach names load}
    ${overlapCmd} || echo "overlap failed, lists loaded anyway"
  '';

  # Start and reload of blocklist-table: the skeleton, then the cached lists.
  tableScript = pkgs.writeShellScript "blocklist-table" ''
    set -euo pipefail
    nft -f ${skeleton}
    ${loadAll}
  '';

  # Fetch (conditional, keeps the last good list), validate.
  fetch =
    s:
    let
      src = cfg.sources.${s};
    in
    if src.url == null then
      ''
        echo "${s}: no url configured, nothing fetched"
      ''
    else
      ''
        mkdir -p ${stateDir}/${s}
        (
          cd ${stateDir}/${s}
          # A failed download is not a failed run: the last good list stays.
          args=(--fail --silent --show-error --max-time 120 --max-filesize ${toString (256 * 1024 * 1024)}
                --remote-time --etag-save etag.new --output list.new --write-out '%{http_code}')
          if [ -s list.txt ]; then args+=(--time-cond list.txt); fi
          if [ -s etag ]; then args+=(--etag-compare etag); fi
          rm -f list.new etag.new
          if code=$(curl "''${args[@]}" ${lib.escapeShellArg src.url}); then
            if [ "$code" = 200 ] && ${helper} validate list.new ${toString src.minEntries}; then
              mv list.new list.txt
              mv etag.new etag
            elif [ "$code" = 304 ]; then
              echo "${s}: unchanged"
            else
              echo "${s}: keeping the previous list (HTTP $code)"
            fi
          else
            echo "${s}: download failed, keeping the previous list"
          fi
          rm -f list.new etag.new
        )
        if [ ! -s ${listOf s} ]; then
          echo "${s}: no list yet"
          missing=1
        fi
      '';
in
{
  imports = [ ./textfile-metrics-lab.nix ];

  options.services.blocklistMeasure = {
    enable = lib.mkEnableOption "counting inbound traffic from sources on IP blocklists, never blocking";

    sources = lib.mkOption {
      description = ''
        The lists, by name. The name is part of nft identifiers and of the
        metric label `source`: a lowercase letter first (nft reads a leading
        digit as a number), then lowercase letters, digits and `_`, 32
        characters at most.
      '';
      default = { };
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            url = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              description = ''
                Where the list is fetched from, one address or CIDR per line.
                null: nothing is fetched and the source counts nothing yet.
              '';
            };
            minEntries = lib.mkOption {
              type = lib.types.ints.positive;
              default = 1;
              description = "A downloaded list with fewer entries is refused and the last good one kept.";
            };
            description = lib.mkOption {
              type = lib.types.str;
              default = "";
              description = "What the list is, for the reader of the configuration.";
            };
          };
        }
      );
    };

    crowdsec = lib.mkOption {
      description = "CrowdSec bouncer's nft sets, for the overlap.";
      default = { };
      type = lib.types.submodule {
        options = lib.genAttrs [ "ipv4" "ipv6" ] (
          family:
          let
            bouncer = config.services.crowdsec-firewall-bouncer.settings;
          in
          {
            table = lib.mkOption {
              type = lib.types.str;
              default = bouncer.nftables.${family}.table;
              defaultText = lib.literalExpression "config.services.crowdsec-firewall-bouncer.settings.nftables.${family}.table";
              description = "The ${family} table of CrowdSec's bouncer.";
            };
            set = lib.mkOption {
              type = lib.types.str;
              default = bouncer."blacklists_${family}";
              defaultText = lib.literalExpression "config.services.crowdsec-firewall-bouncer.settings.blacklists_${family}";
              description = "The ${family} set of CrowdSec's bouncer.";
            };
          }
        );
      };
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = names != [ ];
        message = "services.blocklistMeasure: at least one source.";
      }
      {
        assertion = lib.all (s: builtins.match "[a-z][a-z0-9_]{0,31}" s != null) names;
        message = "services.blocklistMeasure.sources: names start with a lowercase letter, then lowercase letters, digits and _ (1-32 characters).";
      }
    ];

    users.users.${user} = {
      isSystemUser = true;
      group = user;
      description = "IP blocklist measurement";
    };
    users.groups.${user} = { };

    services.textfileMetrics.enable = true;
    services.textfileMetrics.directories.${user} = { };

    # The v64 measurement (#171) is gone: its textfile directory and its
    # cached list would survive the removal, and the collector would go on
    # exporting the last nixlab_v64_* values. Drop these two rules once
    # zummi has switched once without the v64 module (#1456).
    systemd.tmpfiles.rules = [
      "R ${dirOf textfileDir}/v64-measure - - - - -"
      "R /var/lib/v64-measure - - - - -"
    ];

    # The table itself. Started before anything that uses it, loads the
    # cached lists right away (a reboot or restart needs no download), and
    # deletes the table when stopped - removing this module removes it.
    # A changed unit (a new source, a new helper) is reloaded on a switch,
    # not restarted: the same idempotent script, so the counters survive.
    systemd.services.blocklist-table = {
      description = "nftables table for counting IP blocklists";
      after = [ "nftables.service" ];
      wantedBy = [ "multi-user.target" ];
      reloadIfChanged = true;
      path = [ pkgs.nftables ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = user;
        ExecStartPre = [ prepareDir ];
        StateDirectory = "blocklist-measure";
        StateDirectoryMode = "0750";
        ExecStart = tableScript;
        ExecReload = tableScript;
        ExecStop = "${pkgs.nftables}/bin/nft delete table ${table}";
      };
      hardening = sandbox { };
    };

    # Fetch every source with a url, then load.
    systemd.services.blocklist-update = {
      description = "Fetch the IP blocklists and load them, count only";
      requires = [ "blocklist-table.service" ];
      after = [
        "blocklist-table.service"
        "network-online.target"
      ];
      wants = [ "network-online.target" ];
      path = [
        pkgs.nftables
        pkgs.curl
      ];
      serviceConfig = {
        Type = "oneshot";
        User = user;
        ExecStartPre = [ prepareDir ];
        StateDirectory = "blocklist-measure";
        StateDirectoryMode = "0750";
      };
      # The download: IP sockets to anywhere, on top of the netlink one.
      hardening = sandbox {
        network = "any";
        addressFamilies = [ "AF_NETLINK" ];
      };
      script = ''
        set -euo pipefail
        missing=0
        ${forEach names fetch}
        ${loadAll}
        # A source with a url but no list at all (its first download
        # failed): a failed unit, so UnitFailed says so.
        exit "$missing"
      '';
    };

    systemd.timers.blocklist-update = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        # ursalia polls Q-Feeds every 30 minutes; an unchanged list costs
        # one 304 here.
        OnCalendar = "*:0/30";
        RandomizedDelaySec = "5min";
        Persistent = true;
        # Also shortly after boot or first deploy, for the initial download.
        OnActiveSec = "1min";
      };
    };

    # Counters every minute (cheap: no set elements listed), the overlap
    # every 15 minutes (lists the bouncer's ~75k elements).
    systemd.services.blocklist-metrics = {
      description = "IP blocklist counters for node_exporter's textfile collector";
      after = [ "blocklist-table.service" ];
      requisite = [ "blocklist-table.service" ];
      path = [
        pkgs.nftables
        pkgs.jq
      ];
      serviceConfig = {
        Type = "oneshot";
        User = user;
        ExecStartPre = [ prepareDir ];
      };
      hardening = sandbox { };
      script = ''
        set -euo pipefail
        out=${textfileDir}/blocklist-counters.prom
        nft -j list counters table ${table} | jq -r --argjson sources ${lib.escapeShellArg (builtins.toJSON names)} '
          [.nftables[] | select(.counter) | .counter
           | (.name | capture("^(?<s>.+)_(?<p>pre|post)_(?<f>ipv4|ipv6)$")) as $n
           | select(any($sources[]; . == $n.s))
           | {s: $n.s, p: $n.p, f: $n.f, bytes, packets}] as $c
          | "# HELP nixlab_blocklist_packets_total Packets from sources on a list, by list and counting point.",
            "# TYPE nixlab_blocklist_packets_total counter",
            ($c[] | "nixlab_blocklist_packets_total{source=\"\(.s)\",point=\"\(.p)\",family=\"\(.f)\"} \(.packets)"),
            "# HELP nixlab_blocklist_bytes_total Bytes from sources on a list, by list and counting point.",
            "# TYPE nixlab_blocklist_bytes_total counter",
            ($c[] | "nixlab_blocklist_bytes_total{source=\"\(.s)\",point=\"\(.p)\",family=\"\(.f)\"} \(.bytes)")
        ' > "$out.tmp"
        chmod 0644 "$out.tmp"
        mv "$out.tmp" "$out"
      '';
    };

    systemd.timers.blocklist-metrics = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "2min";
        OnUnitActiveSec = "1min";
      };
    };

    systemd.services.blocklist-overlap = {
      description = "Overlap of the IP blocklists with CrowdSec's decisions and with each other";
      after = [ "blocklist-table.service" ];
      requisite = [ "blocklist-table.service" ];
      path = [ pkgs.nftables ];
      serviceConfig = {
        Type = "oneshot";
        User = user;
        ExecStartPre = [ prepareDir ];
        StateDirectory = "blocklist-measure";
        StateDirectoryMode = "0750";
      };
      hardening = sandbox { };
      script = overlapCmd;
    };

    systemd.timers.blocklist-overlap = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "5min";
        OnUnitActiveSec = "15min";
      };
    };
  };
}
