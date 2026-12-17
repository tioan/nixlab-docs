# Nightly push deploys from this host to hosts that must not pull their own
# configuration: built here from this host's checkout of the repo and
# switched over SSH. For hosts on hardware or in places others control
# (cuckoosegg in the Hackspace, remote-collector at Remote): no deploy key and no
# checkout of the repo on them, so no auto-upgrade of their own.
#
# Trust runs one way: this host holds a key for root on each target, never
# the other way round - a compromised target gains nothing from this. The
# mesh policy must let only this host reach the target's SSH for it.
#
# One unit and timer per target, push-<name>. Each target's key is a sops
# file of its own (keyFile, one secret <name>_push_key in it); until that
# file exists the target is skipped, so the host evaluates either way.
# Written as a reusable module (options, no lab values inside).
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.pushDeploy;
  withKey = lib.filterAttrs (_: t: builtins.pathExists t.keyFile) cfg.targets;
  secretName = name: "${name}_push_key";
  # push-deploy-holds: `nixos-hold status` of every target, read-only, for
  # `just holds` on the workstation (admin/nixlab#873). The workstation does
  # not reach the targets' SSH (only this host may, see above), so it asks
  # this host once and gets one line per target. Same key and options as the
  # push units; only `nixos-hold status` runs on the target. What comes back
  # passes an allowlist (the two answers nixos-hold gives, plain characters
  # only) - anything else is reported as unexpected, never shown.
  holdsHelper = pkgs.writeShellApplication {
    name = "push-deploy-holds";
    runtimeInputs = [
      pkgs.openssh
      pkgs.coreutils
      pkgs.gnugrep
    ];
    text = lib.concatStrings (
      lib.mapAttrsToList (
        name: t:
        if withKey ? ${name} then
          ''
            rc=0
            out=$(ssh -i ${config.sops.secrets.${secretName name}.path} -o IdentitiesOnly=yes \
              -o BatchMode=yes -o ConnectTimeout=10 ${t.address} nixos-hold status 2>/dev/null) || rc=$?
            out=$(printf '%s\n' "$out" | head -n 1)
            case $rc in
              0)
                if ! printf '%s' "$out" | grep -Eqx '(no hold|held by branch [A-Za-z0-9 ._:/()+@-]+)'; then
                  out="unexpected answer (not shown)"
                fi
                ;;
              255) out="unreachable from ${config.networking.hostName} (ssh failed)" ;;
              *) out="error (exit $rc)" ;;
            esac
            printf '%-10s %s\n' ${lib.escapeShellArg name} "$out"
          ''
        else
          ''
            printf '%-10s %s\n' ${lib.escapeShellArg name} "no push key yet"
          ''
      ) cfg.targets
    );
  };
in
{
  # The helper above, on every host that pushes, also before a target has
  # its key (it then says so).
  imports = [
    { config.environment.systemPackages = lib.mkIf (cfg.targets != { }) [ holdsHelper ]; }
  ];
  options.services.pushDeploy = {
    flake = lib.mkOption {
      type = lib.types.str;
      default = "/etc/nixos";
      description = "Checkout of the flake the targets are built from.";
    };

    waitForUnit = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = "nixos-upgrade.service";
      description = ''
        Unit whose run is waited out before building, so a target is built
        from what this host's own upgrade settled on and not from a
        half-updated flake.lock in the middle of it. null waits for nothing.
      '';
    };

    rebootDueCommand = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "planned-reboot-due";
      description = ''
        Command run on the target after a switch without a new kernel or
        initrd: exit 0 reboots it, anything else does not.
      '';
    };

    targets = lib.mkOption {
      default = { };
      description = "Hosts to build and switch, by their configuration name in the flake.";
      type = lib.types.attrsOf (
        lib.types.submodule (
          { name, ... }:
          {
            options = {
              address = lib.mkOption {
                type = lib.types.str;
                example = "root@target.example.org";
                description = "SSH destination (user@host).";
              };
              keyFile = lib.mkOption {
                type = lib.types.path;
                description = ''
                  sops file holding the private key as ${secretName name}.
                  The target is skipped while the file does not exist.
                '';
              };
              onCalendar = lib.mkOption {
                type = lib.types.str;
                example = "06:30";
                description = "When the push runs (systemd OnCalendar).";
              };
            };
          }
        )
      );
    };
  };

  config = lib.mkIf (withKey != { }) {
    sops.secrets = lib.mapAttrs' (
      name: t: lib.nameValuePair (secretName name) { sopsFile = t.keyFile; }
    ) withKey;

    # The targets' SSH host keys are pinned, since this runs unattended and
    # nobody would notice a changed key: from inventory.json
    # (hosts.<name>.sshHostKeys) into every host's known_hosts.

    systemd.services = lib.mapAttrs' (
      name: t:
      lib.nameValuePair "push-${name}" {
        description = "Build ${name} from ${cfg.flake} and switch it over SSH";
        after = [
          "network-online.target"
          "netbird-mesh.service"
        ];
        wants = [ "network-online.target" ];
        # Not touched by switch-to-configuration: only the timer starts it.
        restartIfChanged = false;
        path = [
          config.system.build.nixos-rebuild
          config.nix.package
          pkgs.git
          pkgs.openssh
          pkgs.coreutils
        ];
        serviceConfig = {
          Type = "oneshot";
          # A first build of a new nixpkgs can take a while; never hang forever.
          TimeoutStartSec = "2h";
          Nice = 10;
        };
        script = ''
          ${lib.optionalString (cfg.waitForUnit != null) ''
            while systemctl is-active --quiet ${cfg.waitForUnit}; do sleep 60; done
          ''}
          export NIX_SSHOPTS="-i ${
            config.sops.secrets.${secretName name}.path
          } -o IdentitiesOnly=yes -o ConnectTimeout=30"

          # An unconfirmed `just try-confirm ${name}` has no hold yet: skip
          # tonight rather than switch under its armed rollback
          # (confirm-guard.sh). Any other failure fails the unit.
          rc=0
          ssh $NIX_SSHOPTS ${t.address} ${lib.escapeShellArg (builtins.readFile ./confirm-guard.sh)} || rc=$?
          case $rc in
            0) ;;
            1) echo "push-${name}: skipping"; exit 0 ;;
            *) exit "$rc" ;;
          esac

          # `just try ${name}` holds it on a topic branch (modules/
          # deploy-hold.nix). The hold lives on the target, the history here:
          # a held commit already in this checkout's HEAD has been merged, so
          # the hold is lifted and the push goes ahead; otherwise skip tonight.
          # `|| true`: a host without nixos-hold yet has no hold either.
          read -r branch commit < <(ssh $NIX_SSHOPTS ${t.address} 'nixos-hold get 2>/dev/null || true') || true
          if [ -n "''${commit:-}" ]; then
            if git -C ${cfg.flake} merge-base --is-ancestor "$commit" HEAD 2>/dev/null; then
              echo "push-${name}: branch $branch ($commit) is merged, lifting the hold"
              ssh $NIX_SSHOPTS ${t.address} nixos-hold clear
            else
              echo "push-${name}: ${name} is held by branch $branch at $commit, skipping"
              exit 0
            fi
          fi

          nixos-rebuild switch --flake ${cfg.flake}#${name} --target-host ${t.address} --use-substitutes

          # A new kernel or initrd only takes effect after a reboot - same
          # rule as system.autoUpgrade.allowReboot on the lab's own hosts.
          # One minute of grace so this SSH session ends cleanly.
          ssh $NIX_SSHOPTS ${t.address} '
            booted=$(readlink /run/booted-system/{initrd,kernel,kernel-modules})
            built=$(readlink /nix/var/nix/profiles/system/{initrd,kernel,kernel-modules})
            if [ "$booted" != "$built" ]; then
              echo "${name}: kernel/initrd changed, rebooting in 1 min"
              shutdown -r +1
            elif ${if cfg.rebootDueCommand == null then "false" else cfg.rebootDueCommand}; then
              shutdown -r +1
            fi
          '
        '';
      }
    ) withKey;

    # Persistent: a night missed (host off) is made up at the next boot.
    systemd.timers = lib.mapAttrs' (
      name: t:
      lib.nameValuePair "push-${name}" {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = t.onCalendar;
          RandomizedDelaySec = "10min";
          Persistent = true;
        };
      }
    ) withKey;
  };
}
