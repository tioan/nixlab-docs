# The lab's part of the agent's throwaway VMs (flake output lib.agentVms.<host>,
# booted on tummi by `vm-start` of the agent-test module, from the gate on
# gusto: `vm start <name> <id> <host>`).
#
# The generic part - the qemu-vm.nix import, sizes, QEMU's user network, SSH
# for root on 10.0.2.15, the runner's throwaway key, curl - is the input
# nixos-agent-gate's agent-vm module. This module is what only the lab's
# hosts need to boot in QEMU, as for the restore test (tests/restore/vm.nix):
# an empty disk and no secrets. The VM gets a fresh SSH host key, which
# nothing in .sops.yaml is encrypted to, so sops-nix decrypts nothing and
# units that need a secret fail. That is expected; `vm <id> failed` lists
# them.
#
# Hardware the VM does not have is switched off below: Secure Boot, the
# LUKS volumes, the hardware watchdog, NetBird.
{
  config,
  lib,
  options,
  ...
}:
{
  config = lib.mkMerge [
    {
      # The hostname stays the real one: modules pick the host's files by it.
      # disko's volumes do not exist; the root comes from qemu-vm.nix, a
      # plain ext4 disk. So no btrfs scrub, and no SSH in the initrd
      # (remote-collector), whose key QEMU's direct kernel boot cannot carry.
      boot.initrd.luks.devices = lib.mkForce { };
      services.btrfs.autoScrub.enable = lib.mkForce false;
      boot.initrd.network.enable = lib.mkForce false;
      boot.initrd.secrets = lib.mkForce { };
      # Provider addressing (modules/networking.nix) means nothing inside
      # QEMU's user network; its DHCP hands out 10.0.2.15.
      networking.ifstate.enable = lib.mkForce false;
      networking.useDHCP = lib.mkForce true;
      services.timesyncd.enable = lib.mkForce false;
      # As in tests/restore/vm.nix: not installed at all.
      systemd.services.${config.services.netbird.clients.mesh.service.name}.enable = lib.mkForce false;
      services.netbird.clients.mesh.login.enable = lib.mkForce false;
      # No nightly pull or reboot while the VM lives (modules/deploy.nix);
      # the unit itself stays, other units read its environment.
      systemd.timers.nixos-upgrade.enable = lib.mkForce false;
      # The pending-reboot metric (modules/planned-reboot.nix) compares the
      # booted system with /nix/var/nix/profiles/system, which a qemu-vm.nix
      # VM does not have - it would only fail in every `vm <id> failed`.
      systemd.services.reboot-metrics.enable = lib.mkForce false;
      systemd.timers.reboot-metrics.enable = lib.mkForce false;
    }
    # Only on the hosts that have them (profiles/home-nuc.nix, the
    # textfile-metrics module).
    (lib.optionalAttrs (options.boot ? lanzaboote) {
      boot.lanzaboote.enable = lib.mkForce false;
    })
    (lib.optionalAttrs (options.services ? hardwareWatchdog) {
      services.hardwareWatchdog.enable = lib.mkForce false;
    })
  ];
}
