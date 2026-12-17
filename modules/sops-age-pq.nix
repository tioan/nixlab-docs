# A post-quantum age identity for sops-nix (admin/nixlab#857, step 3).
#
# sops-nix normally derives the host's age key from its ed25519 SSH host key
# (ssh-to-age). That is an X25519 key with no post-quantum path, and the
# ciphertext sits in a Git repository for years (harvest now, decrypt
# later). This module gives the host a hybrid ML-KEM-768 + X25519 identity
# (`age-keygen -pq`, age >= 1.3) and hands it to sops-nix as
# sops.age.keyFile. sops-install-secrets reads it next to any SSH-derived
# keys still configured; set sops.age.sshKeyPaths = [ ] to use it alone
# (the lab does since #950, profiles/common.nix).
#
# The key is made on the host itself, at activation, before sops-nix
# installs the secrets - it never leaves the host (back it up with the
# host's other state). Next to it the public recipient (keyFile + ".pub",
# world-readable) for the admin to collect into .sops.yaml. An existing key
# is never replaced: a key placed there before the first activation (a new
# host whose recipient has to be known before its install) is kept.
#
# NixOS and nix-darwin alike: the activation hook differs, see `activation`.
{
  config,
  lib,
  pkgs,
  options,
  ...
}:
let
  cfg = config.services.sopsAgePq;
  key = lib.escapeShellArg cfg.keyFile;
  pub = lib.escapeShellArg "${cfg.keyFile}.pub";
  keygen = "${cfg.package}/bin/age-keygen";
  script = ''
    if [ ! -s ${key} ]; then
      echo "sops-age-pq: generating the host's post-quantum age key"
      mkdir -p "$(dirname ${key})"
      chmod 0700 "$(dirname ${key})"
      # age-keygen writes the key 0600; a temporary name, so an interrupted
      # run never leaves a half-written key behind for sops-nix.
      rm -f ${key}.tmp
      ${keygen} -pq -o ${key}.tmp 2>/dev/null
      mv ${key}.tmp ${key}
    fi
    ${keygen} -y ${key} > ${pub}.tmp
    chmod 0644 ${pub}.tmp
    mv ${pub}.tmp ${pub}
  '';
  isDarwin = options ? launchd;
in
{
  options.services.sopsAgePq = {
    enable = lib.mkEnableOption "a post-quantum (ML-KEM-768 + X25519) age identity for sops-nix";

    keyFile = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/sops-nix/key.txt";
      description = ''
        Where the host's post-quantum age identity lives; sops-nix gets it
        as sops.age.keyFile. The public recipient goes next to it, with
        ".pub" appended.
      '';
    };

    package = lib.mkPackageOption pkgs "age" { };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        assertions = [
          {
            assertion = lib.versionAtLeast cfg.package.version "1.3.0";
            message = "services.sopsAgePq: age ${cfg.package.version} cannot make post-quantum keys (needs 1.3.0)";
          }
        ];
        sops.age.keyFile = cfg.keyFile;
      }
      # NixOS: activation scripts run before the units a switch or a boot
      # starts, so before sops-install-secrets.service. Without
      # sops.useSystemdActivation sops-nix installs from an activation
      # script of its own, whose order against this one is not fixed.
      (lib.optionalAttrs (!isDarwin) {
        assertions = [
          {
            assertion = config.sops.useSystemdActivation;
            message = "services.sopsAgePq needs sops.useSystemdActivation, so the key exists before sops-nix reads it";
          }
        ];
        # Secrets with neededForUsers (root's password hash) are installed
        # from sops-nix's activation script setupSecretsForUsers, before the
        # users - and so far only after the key when sops-nix itself
        # generates it. It exists only when there are such secrets; the
        # mkIf is around the whole entry, or a host without such secrets
        # would get one with deps and no text.
        system.activationScripts = lib.mkMerge [
          { sops-age-pq = lib.stringAfter [ "specialfs" ] script; }
          (lib.mkIf (lib.any (s: s.neededForUsers) (lib.attrValues config.sops.secrets)) {
            setupSecretsForUsers.deps = [ "sops-age-pq" ];
          })
        ];
      })
      # nix-darwin: sops-nix installs the secrets at the end of
      # postActivation (and from a launchd daemon at boot); preActivation
      # runs before that.
      (lib.optionalAttrs isDarwin {
        system.activationScripts.preActivation.text = script;
      })
    ]
  );
}
