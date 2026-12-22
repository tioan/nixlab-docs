# Shared sshd policy. The authorized keys themselves stay per host - each host
# has its own keypair on purpose - so this module only defines *who may log in
# from where*, never *with which key*.
{ config, lib, ... }:
let
  allowedUsers = [
    "admin"
    "root"
  ]
  ++ lib.optional (config.lab.ssh.userCA.keyFiles != [ ]) "agent"
  ++ config.lab.ssh.extraUsers;
in
{
  # User CA for the agent's short-lived certificates (off while its list is empty).
  imports = [ ./ssh-user-ca.nix ];

  options.lab.ssh.extraUsers = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    example = [ "agent-read" ];
    description = ''
      Accounts besides admin, root and the certificate user `agent` that log
      in by ssh and so belong in sshd's AllowUsers (admin/nixlab#1727). A
      service account with a `from=` or `restrict` key, not a person.
    '';
  };

  config.services.openssh = {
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
    # No TCP forwarding off the mesh (admin/nixlab#1727, decision 6a). Until
    # then admin could forward on the public address (aldrin, grammi, zummi,
    # sunni have one), so `ssh -J admin@<host> root@<host's own mesh address>`
    # reached this sshd on its mesh LocalAddress and root got in by key:
    # admin's key was effectively root's from the internet. That path (the
    # break-glass of admin/nixlab#360, decision 2a) is closed. Break-glass
    # while the mesh is down is now the provider console with the root
    # password, `just root-password-show <host>`.
    # Forwarding stays on for connections on the mesh LocalAddress: deploys,
    # `nix copy` and the push units use it.
    #
    # AllowUsers lists every account that logs in by ssh: admin, root (still
    # only on the mesh, see above), the certificate user `agent` when the
    # user CA is on, and what a host adds in lab.ssh.extraUsers (service
    # accounts with a `from=`/`restrict` key). Any other account is refused
    # before its keys are read.
    #
    # Verified with `sshd -T -C ...`:
    #   laddr=<public>          -> allowtcpforwarding no
    #   laddr=192.0.2.x / 2001:db8:203:0::… -> allowtcpforwarding yes
    #
    # NOTE: this must stay in extraConfig, not settings - the NixOS module
    # appends extraConfig after the generated settings, which is where sshd
    # requires Match blocks to live. Deploys therefore go over the mesh; see
    # the host addresses in the justfile.
    extraConfig = ''
      AllowUsers ${lib.concatStringsSep " " allowedUsers}
      AllowTcpForwarding no
      Match LocalAddress ${lib.concatStringsSep "," config.lab.mesh.networks}
        PermitRootLogin prohibit-password
        AllowTcpForwarding yes
    '';
  };
}
