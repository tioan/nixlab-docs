# NetBird client, joining the homelab mesh (control plane: mesh.homelab.example,
# hosts/grammi/netbird.nix; account: terraform/netbird). The only overlay
# since Tailscale was removed (2026-11, admin/nixlab#360).
#
# The host registers once with a single-use setup key from
# hosts/<host>/netbird.yaml, written by `just netbird-key <host>` (24 h
# valid). After that its identity lives in /var/lib/netbird-mesh/ and the
# key is spent; a host only needs a new one after losing that state.
#
# The peer shows up as <hostname>.peer.homelab.example with an address out of
# 192.0.2.0/24, in the group its setup key assigns
# (services.netbirdMesh.setupKeyGroup, modules/netbird-group.nix): "servers"
# by default, "hackspace-devices" for cuckoosegg, which only gets what
# terraform/netbird/hackspace.tf grants.
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  nb = import ../lib/netbird-packages.nix {
    inherit lib inputs;
    inherit (pkgs.stdenv.hostPlatform) system;
  };

  # services.netbird.clients.mesh -> service netbird-mesh, CLI wrapper
  # `netbird-mesh`, interface nb-mesh, hardened user/group netbird-mesh.
  client = config.services.netbird.clients.mesh;

  # The client's own Prometheus endpoint (netbird 0.80+, off by default):
  # management/signal connected, peers connected P2P vs relayed, latency per
  # direct peer, sync/login durations. 9191 is upstream's default.
  metricsPort = 9191;

  # Written by `just netbird-key <host>`. Optional on purpose: a host that
  # imports this module before its key is committed still evaluates (and
  # its nightly autoUpgrade still builds) - the client just stays logged
  # out, with a warning, instead of the whole configuration failing.
  setupKeyFile = ../hosts/${config.networking.hostName}/netbird.yaml;
  hasSetupKey = builtins.pathExists setupKeyFile;

  # A peer without sops of its own (the gw-remote container on aldrin, which
  # has no host key to decrypt with) gets the key as a plain file instead:
  # its host decrypts hosts/<peer>/netbird.yaml and mounts it in.
  externalKey = config.services.netbirdMesh.setupKeyPath;

  pqMlkem = config.services.netbirdMesh.pqMlkem;
  # The client's view of the ML-KEM exchange as metrics (see the job below).
  pqMetric = "${config.services.textfileMetrics.metricPrefix}netbird_pq";
  pqWatchPeers = config.services.netbirdMesh.pqWatchPeers;
  # The watched peers' lines, appended to the job's jq program only when
  # there are any - every other host keeps the job unchanged. A peer is
  # found by the first label of its FQDN; one missing from the status
  # counts as not connected.
  pqWatchJq = lib.optionalString (pqWatchPeers != [ ]) ''
    ,
              ((.peers.details // []) as $all
              | ($watch | map(. as $n | {key: $n, value: ([$all[] | select((.fqdn // "" | split(".")[0]) == $n)][0] // {})}) | from_entries) as $w
              | "# HELP ${pqMetric}_peer_connected 1 if the watched peer is connected.",
                "# TYPE ${pqMetric}_peer_connected gauge",
                ($watch[] as $n | "${pqMetric}_peer_connected{peer=\"\($n)\"} \(if $w[$n].status == "Connected" then 1 else 0 end)"),
                "# HELP ${pqMetric}_peer_quantum_resistant 1 if the watched peer is connected and its last WireGuard handshake used the post-quantum PSK.",
                "# TYPE ${pqMetric}_peer_quantum_resistant gauge",
                ($watch[] as $n | "${pqMetric}_peer_quantum_resistant{peer=\"\($n)\"} \(if $w[$n].status == "Connected" and ($w[$n].quantumResistance // false) then 1 else 0 end)"))'';
  pqWatchArgs = lib.optionalString (
    pqWatchPeers != [ ]
  ) " --argjson watch ${lib.escapeShellArg (builtins.toJSON pqWatchPeers)}";

  # Per-peer traffic from `netbird status --json` (job netbird-status below).
  statusJq = import ../lib/netbird-status-metrics.nix {
    prefix = config.services.textfileMetrics.metricPrefix;
  };
in
{
  imports = [
    ./forwarding.nix
    ./netbird-group.nix
    ./textfile-metrics-lab.nix
    {
      options.services.netbirdMesh.setupKeyPath = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "/run/secrets/netbird-setup-key";
        description = "Setup key as a file decrypted elsewhere, instead of hosts/<host>/netbird.yaml through this host's sops.";
      };
      options.services.netbirdMesh.managementUrl = lib.mkOption {
        type = lib.types.str;
        default = "https://mesh.homelab.example:443";
        example = "https://netbird.homelab.example:443";
        description = ''
          The control plane the client dials (NB_MANAGEMENT_URL). An option
          so a single host can move to the new name first (admin/nixlab#600,
          step ii) while the rest stay on mesh.homelab.example. Whether the daemon
          follows a changed value or keeps the URL stored at its first login
          is the open point that host checks.
        '';
      };
      options.services.netbirdMesh.pqMlkem = lib.mkOption {
        type = lib.types.enum [
          "off"
          "permissive"
          "strict"
        ];
        default = "off";
        description = ''
          NetBird's post-quantum PSK (hybrid X25519 + ML-KEM-1024, client
          0.85+, netbirdio/netbird#7098). permissive: a PQ key with every
          peer that offers one, classic WireGuard with the rest. strict:
          no tunnel to a peer without ML-KEM. off: the daemon's own setting
          (off unless someone ran `netbird-mesh up --enable-pq-mlkem`).
        '';
      };
      options.services.netbirdMesh.pqWatchPeers = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        example = [ "homeassistant" ];
        description = ''
          Peers (the first label of their mesh name) whose tunnel to this
          host must carry the post-quantum PSK. The metrics job then also
          writes, per peer, whether it is connected and whether its last
          handshake used the PQ PSK - in permissive mode a pair falls back
          to classic WireGuard without a word, and this is what an alert
          can watch. Needs pqMlkem on both sides.
        '';
      };
    }
  ];

  # Client from the same pin as the server (0.80 there, 26.05 ships 0.71):
  # one version across the mesh, bumped together with
  # `nix flake update nixpkgs-netbird`.
  services.netbird.package = nb.netbird;

  services.netbird.clients.mesh = {
    # Root - not the module's default "hardened" user.
    # Hardened, the client could neither serve peer.homelab.example names (no
    # CAP_NET_BIND_SERVICE for :53 - "bind: permission denied") nor hand them
    # to systemd-resolved: the module's answer to that is a polkit rule, and
    # polkit is off on these hosts, so every SetLinkDNS call came back
    # "Permission denied" (both seen on grammi's first start). Turning on
    # polkit lab-wide for this, or a pile of extra capabilities, buys less
    # than it costs; the daemon holds CAP_NET_ADMIN either way.
    hardened = false;

    # WireGuard. openFirewall (module default) opens it on the public
    # interfaces: NAT traversal works without it, an open port makes direct connections
    # reliable when the other side sits behind a strict NAT.
    port = 51820;

    login = {
      enable = hasSetupKey || externalKey != null;
      # Picked up through LoadCredential by netbird-mesh-login.service, which
      # runs `netbird up` only while the client still reports NeedsLogin -
      # so a spent or expired key in sops is harmless once registered.
      setupKeyFile =
        if externalKey != null then
          externalKey
        else
          lib.mkIf hasSetupKey config.sops.secrets."netbird_setup_key".path;
    };
  };

  warnings =
    lib.optional (!hasSetupKey && externalKey == null)
      "netbird: no hosts/${config.networking.hostName}/netbird.yaml - the client runs but cannot register; run `just netbird-key ${config.networking.hostName}`.";

  # The module's login script only acts on "NeedsLogin" and otherwise waits
  # for "Connected" - after one failed `netbird up` the daemon sits in
  # "LoginFailed" and the script loops forever (grammi, first deploy: the
  # login unit hung `nixos-rebuild switch` until it failed). Same script,
  # but LoginFailed counts as "try again", and it gives up after ten
  # minutes instead of never, so a deploy cannot hang on it.
  #
  # Also wanted by multi-user.target, not only by the client unit: the module
  # hangs it off netbird-mesh.service, so a key that arrives while the client
  # already runs (cuckoosegg, 2026-10-18: image first, key on the next
  # deploy) never triggers a login - switch only starts what a started or
  # restarted unit wants. With multi-user.target the switch starts the new
  # unit; on a registered host it finds "Connected" and exits at once.
  systemd.services."${client.service.name}-login" = lib.mkIf client.login.enable {
    wantedBy = [ "multi-user.target" ];
    serviceConfig.TimeoutStartSec = "10min";
    script = lib.mkForce ''
      status() { '${lib.getExe client.wrapper}' status 2>&1 || :; }
      until status | grep --quiet ': Connected\|NeedsLogin\|LoginFailed'; do sleep 1; done
      until status | grep --quiet ': Connected'; do
        '${lib.getExe client.wrapper}' up && break
        echo "netbird up failed, retrying in 15 s" >&2
        sleep 15
      done
    '';
  };

  # NB_MANAGEMENT_URL is the env form of `netbird up --management-url`; the
  # module's wrapper (`netbird-mesh`, also used by the login service) sets it,
  # without it the client would register with NetBird's cloud.
  services.netbird.clients.mesh.environment = {
    NB_MANAGEMENT_URL = config.services.netbirdMesh.managementUrl;
  }
  # Quantum resistance via ML-KEM (Rosenpass's successor, see
  # RosenpassEnabled below; admin/nixlab#1081). The daemon reads these from
  # its environment (the module's wrapper, which also runs `service run`),
  # and they win over the value `up` saved in its profile. Set only when
  # asked for, so "off" leaves the wrapper - and every host's client -
  # unchanged. The exchange binds UDP 51833 on the overlay address, inside
  # the tunnel: nb-mesh is a trusted interface here, nothing to open.
  // lib.optionalAttrs (pqMlkem != "off") {
    NB_ENABLE_PQ_MLKEM = "true";
    NB_PQ_MLKEM_STRICT = lib.boolToString (pqMlkem == "strict");
  };

  # The exchange as metrics, on every host (not in gw-remote's container on
  # aldrin, which has no collector of its own):
  # whether it is on and strict, and how many connected peers have a PQ key
  # (`quantumResistance` per peer: the last WireGuard handshake ran with
  # the ML-KEM PSK). The client's own metrics endpoint (:9191) has none of
  # it. Per-peer status is only given to the daemon's own user (root here,
  # `hardened = false` above) since 0.83 - any other user gets the summary
  # without peers - hence root, with a capability list that keeps it from
  # everything else.
  # After the daemon, or the first run at boot finds no socket yet. Ordering
  # only, no `wants`: this runs every minute and would start a daemon that
  # was stopped on purpose (a failover test, nixlab#219) within a minute.
  systemd.services.state-metrics-netbird-pq = lib.mkIf (!config.boot.isContainer) {
    after = [ "${client.service.name}.service" ];
  };
  services.stateMetrics.jobs.netbird-pq = lib.mkIf (!config.boot.isContainer) {
    description = "NetBird ML-KEM exchange";
    intervalSeconds = 60;
    user = "root";
    capabilities = [ "CAP_DAC_READ_SEARCH" ];
    path = [ pkgs.jq ];
    script = ''
      '${lib.getExe client.wrapper}' status --json | jq -r '
        [(.peers.details // [])[] | select(.status == "Connected")] as $up
        | "# HELP ${pqMetric}_mlkem_enabled 1 if the client runs the ML-KEM exchange.",
          "# TYPE ${pqMetric}_mlkem_enabled gauge",
          "${pqMetric}_mlkem_enabled \(if .mlkemEnabled then 1 else 0 end)",
          "# HELP ${pqMetric}_mlkem_strict 1 if the client refuses peers without ML-KEM.",
          "# TYPE ${pqMetric}_mlkem_strict gauge",
          "${pqMetric}_mlkem_strict \(if .mlkemStrict then 1 else 0 end)",
          "# HELP ${pqMetric}_peers_connected Connected peers.",
          "# TYPE ${pqMetric}_peers_connected gauge",
          "${pqMetric}_peers_connected \($up | length)",
          "# HELP ${pqMetric}_peers_quantum_resistant Connected peers whose last WireGuard handshake used a post-quantum PSK.",
          "# TYPE ${pqMetric}_peers_quantum_resistant gauge",
          "${pqMetric}_peers_quantum_resistant \([$up[] | select(.quantumResistance)] | length)"${pqWatchJq}
      '${pqWatchArgs}
    '';
  };

  # Per-peer traffic, path and last handshake (admin/nixlab#1604): what
  # the client's :9191 endpoint lacks, program and series in
  # lib/netbird-status-metrics.nix; zorlock runs the same program from
  # launchd (hosts/zorlock/netbird.nix). A job of its own rather than more
  # lines in netbird-pq, so StateMetricsStale names what stopped. Root and
  # ordering for the same reasons as netbird-pq above.
  systemd.services.state-metrics-netbird-status = lib.mkIf (!config.boot.isContainer) {
    after = [ "${client.service.name}.service" ];
  };
  services.stateMetrics.jobs.netbird-status = lib.mkIf (!config.boot.isContainer) {
    description = "NetBird per-peer traffic";
    intervalSeconds = 60;
    user = "root";
    capabilities = [ "CAP_DAC_READ_SEARCH" ];
    path = [ pkgs.jq ];
    script = ''
      '${lib.getExe client.wrapper}' status --json | jq -r ${lib.escapeShellArg statusJq}
    '';
  };

  # Per host, next to its secrets.yaml (rule in .sops.yaml).
  sops.secrets."netbird_setup_key" = lib.mkIf (hasSetupKey && externalKey == null) {
    sopsFile = setupKeyFile;
    restartUnits = [ "${client.service.name}-login.service" ];
  };

  # The local metrics setting below lands in config.d, which the module does
  # not watch - without this it would only take effect at the next reboot.
  systemd.services.${client.service.name}.restartTriggers = [
    config.environment.etc."${client.dir.baseName}/config.d/50-nixos.json".text
  ];

  # Turned on through config.json, the only place the daemon reads it from
  # (the CLI equivalent is `netbird up --enable-local-metrics`). The module
  # merges this into /var/lib/netbird-mesh/config.json from
  # /etc/netbird-mesh/config.d/50-nixos.json in the unit's preStart - but
  # does not restart the unit when that file changes, hence the
  # restartTrigger above, or the setting would only take effect at the next
  # reboot. Loopback only; vmagent scrapes it like every other exporter
  # (job = host, instance = "netbird"). grammi has no vmagent and scrapes it
  # in hosts/grammi/netbird.nix.
  services.netbird.clients.mesh.config = {
    LocalMetricsEnabled = true;
    LocalMetricsAddress = "127.0.0.1:${toString metricsPort}";

    # Quantum resistance: Rosenpass is off for good. Upstream deprecated it
    # with NetBird 0.82.0 (docs.netbird.io/client/post-quantum-cryptography),
    # and its re-keying left tunnels dead while both sides reported
    # "Connected (P2P)" (netbirdio/netbird#3107, #3121; history in
    # admin/nixlab#6). zorlock sets the same in its login job
    # (hosts/zorlock/netbird.nix), the apps by hand. The merge into
    # config.json never removes keys, so an old RosenpassPermissive = true
    # may stay there, harmlessly.
    RosenpassEnabled = false;
  };
  services.metricsShipping.exporterPorts.netbird = metricsPort;

  # systemd-networkd leaves NetBird's state alone: nb-mesh is unmanaged
  # (modules/host-network.nix reads its name from here), and the routes in
  # table 7120 and the policy rules 105/110 stay as foreign state
  # (ManageForeign* = false, modules/networkd.nix).

  # Trusted, so everything a host serves only to the mesh needs no port
  # opening of its own (modules/firewall.nix opens 22/80/443 publicly).
  # Who may connect is decided by NetBird's policies (terraform/netbird:
  # any peer -> servers), which the client enforces in its own nftables
  # table before this firewall sees the packet.
  networking.firewall.trustedInterfaces = [ client.interface ];

  # On hosts that forward (modules/forwarding.nix): nothing from outside the
  # mesh may open connections into it - NetBird's own forward chain only
  # judges traffic coming out of the mesh (admin/nixlab#311).
  networking.forwardFilter.overlayInterfaces = [ client.interface ];
}
