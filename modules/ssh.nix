# Shared sshd policy. The authorized keys themselves stay per host - each host
# has its own keypair on purpose - so this module only defines *who may log in
# from where*, never *with which key*.
{ config, lib, ... }:
{
  services.openssh = {
    enable = true;

    # Only the declared keys (/etc/ssh/authorized_keys.d) count, never
    # ~/.ssh/authorized_keys: the installer's key sat in /root/.ssh on ursalia
    # unnoticed until 2026-10-16, and hoster images often leave one behind.
    # Anything that should log in belongs in the host's
    # openssh.authorizedKeys.keys.
    authorizedKeysInHomedir = false;

    settings.PasswordAuthentication = false;
    settings.KbdInteractiveAuthentication = false;

    # Post-quantum key exchange only (admin/nixlab#857): the NixOS default
    # also offers plain curve25519 and finite-field DH group exchange as a
    # fallback. Every client here is OpenSSH >= 10 (gusto, the push and
    # deploy units, the agent gate), which picks mlkem768x25519 anyway.
    # The list is shared with the Macs; the initrd sshd (remote-collector)
    # takes this setting over by itself.
    settings.KexAlgorithms = import ../lib/ssh-kex.nix;

    # Port 22 stays open to the internet, but only for unprivileged users
    # (i.e. admin, by key). root is refused for direct logins there.
    settings.PermitRootLogin = "no";
    # Penalty-free source addresses (admin/nixlab#1028). OpenSSH 9.8+ counts
    # failed and unauthenticated connections per source address and refuses
    # every new connection from it for up to 600 s once the account passes
    # 15 s. gusto's own ssh and the probes run from gusto (nc -z, a BatchMode
    # ssh without a usable key, an untouched YubiKey) come from the same mesh
    # address, so the probes locked the user's next ssh/rsync/nix-copy-closure
    # out (ursalia, 2026-11-29). The list is the admin devices' mesh
    # addresses, terraform/netbird/admin-peers.json via lab.mesh.adminPeers:
    # the NetBird group admin-workstations, whose devices pass the posture
    # checks and log in by key only. Brute-force protection is off for exactly
    # these addresses. After a new admin device or a changed address: `just
    # netbird-apply`, then deploy. Until then it is today's behaviour, never a
    # lockout. Left out when the list is empty: sshd refuses an empty value.
    settings.PerSourcePenaltyExemptList = lib.mkIf (config.lab.mesh.adminPeers != [ ]) (
      lib.concatStringsSep "," config.lab.mesh.adminPeers
    );

    # ...and re-permitted only for connections that arrive on the host's own
    # NetBird mesh address. LocalAddress rather than Address on purpose: it
    # keys on which local IP sshd accepted the connection on, which a remote
    # peer cannot spoof the way it could a source address. Ranges are the
    # mesh and its IPv6 overlay (lab.mesh, modules/lab.nix).
    #
    # Verified with `sshd -T -C ...`:
    #   laddr=<public>          -> permitrootlogin no
    #   laddr=192.0.2.x / 2001:db8:203:0::… -> permitrootlogin without-password
    #   laddr=<public>, addr spoofed into 192.0.2.0/24 -> permitrootlogin no
    #
    # Break-glass while the mesh is down (grammi gone, gusto off the mesh),
    # kept on purpose (admin/nixlab#360, decision 2a): admin may forward TCP
    # on the public address (aldrin, grammi, zummi have one), so
    #   ssh -i ~/.ssh/pub/<host>.homelab.example.pub \
    #     -J admin@<host>.homelab.example root@<host's own nb-mesh address>
    # reaches this sshd from the host itself, on its mesh LocalAddress, and
    # root gets in by key - no working mesh needed, only the address still on
    # nb-mesh (not after a reboot during the outage; then the provider
    # console with the root password, `just root-password-show <host>`).
    # Rehearsed 2026-11-15 on aldrin, zummi and grammi. It also means admin's
    # key is effectively root's from the internet; closing it (2b,
    # AllowTcpForwarding no off the mesh) belongs to the SSH hardening.
    #
    # NOTE: this must stay in extraConfig, not settings - the NixOS module
    # appends extraConfig after the generated settings, which is where sshd
    # requires Match blocks to live. Deploys therefore go over the mesh; see
    # the host addresses in the justfile.
    extraConfig = ''
      Match LocalAddress ${lib.concatStringsSep "," config.lab.mesh.networks}
        PermitRootLogin prohibit-password
    '';
  };
}
