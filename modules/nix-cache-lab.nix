# The lab's own binary cache: bucket nix-cache in Garage on aldrin
# (terraform/garage/nix-cache.tf), filled every night by ursalia and read by
# every host next to cache.nixos.org.
#
# Why: the smaller hosts kept building what cache.nixos.org cannot have -
# anything built against this flake's own pins, sops-nix's
# sops-install-secrets above all, plus the hundreds of small configuration
# derivations. On zummi (2 vCPU, 1.8 GiB) that Go build thrashed inside the
# memory limits of nixos-upgrade and ran into its 2h timeout three nights in
# a row (2026-10-29 to -31). Now ursalia updates flake.lock, builds every
# host, uploads what it built and only then pushes the lock; the hosts pull
# it in their own nightly upgrade and substitute instead of building.
#
# The generic part - substituter, skip-when-unreachable and the upload
# tool - is the input s3-binary-cache (github.com/tioan/nixos-s3-binary-cache,
# #327, item 7). The lab's part, here:
#   - every host: endpoint, bucket and public key of the lab cache, and the
#     read-only S3 key (secrets/nix-cache.yaml, one file for all hosts).
#   - with services.gitDeploy.prebuild (ursalia; the generic nightly lock
#     update + build + push, admin/nixlab#739): its upload into this cache,
#     with the read-write key and the signing key
#     (hosts/ursalia/nix-cache.yaml), and the key it signs the lock with.
# Both files come from `just nix-cache-secrets`.
{
  config,
  lib,
  inputs,
  ...
}:

let
  endpoint = "s3.aldrin.homelab.example";
  bucket = "nix-cache";
  region = "garage";
  publicKey = "nixlab-cache-1:35bg4nbWA0xHBwd46mt1cLsvzo33eA5bisTWFp2196s=";

  # Where nix finds the S3 keys. root's default location, so an interactive
  # or SSH-run `nixos-rebuild` finds it too: nix as root uses the store
  # directly and substitutes itself, without the daemon. Units get it
  # through AWS_SHARED_CREDENTIALS_FILE instead (the generic module sets it
  # for nix-daemon and nixos-upgrade), since systemd sets no HOME for them.
  credentials = "/root/.aws/credentials";
  awsEnv.AWS_SHARED_CREDENTIALS_FILE = credentials;

  prebuild = config.services.gitDeploy.prebuild;
in
{
  imports = [
    inputs.s3-binary-cache.nixosModules.default
    # The nightly prebuild itself, generic (admin/nixlab#739): the input
    # git-deploy's module file (not nixosModules.prebuild, which would bring
    # textfile-metrics a second time); only enabled on ursalia
    # (hosts/ursalia/configuration.nix).
    "${inputs.git-deploy}/modules/prebuild.nix"
  ];

  config = lib.mkMerge [
    {
      sops.secrets.nix_cache_read_key_id.sopsFile = ../secrets/nix-cache.yaml;
      sops.secrets.nix_cache_read_secret_key.sopsFile = ../secrets/nix-cache.yaml;

      sops.templates."nix-cache-aws-credentials" = {
        path = credentials;
        mode = "0400";
        content = ''
          [${config.services.s3BinaryCache.profile}]
          aws_access_key_id = ${config.sops.placeholder.nix_cache_read_key_id}
          aws_secret_access_key = ${config.sops.placeholder.nix_cache_read_secret_key}
        '';
      };

      services.s3BinaryCache = {
        enable = true;
        inherit
          endpoint
          bucket
          region
          publicKey
          ;
        profile = "nix-cache";
        credentialsFile = credentials;
        # Most of what ursalia uploads are small configuration derivations
        # marked allowSubstitutes = false, which the hosts otherwise built all
        # again: 349-507 per host on the nixpkgs bump of 2026-11-17 (aldrin
        # 13 min, 1.3 GiB swap). Measured on zummi (aldrin's toplevel,
        # admin/nixlab#326): 283 local builds down to 18, a few MB from the
        # cache. With aldrin's S3 unreachable the lookups cost little: Nix
        # 2.34's S3 store is its curl download (download-attempts,
        # connect-timeout 5; retry-attempts=1 from 2.35 on, #698), one lookup
        # fails after ~30 s and the cache is disabled for 60 s - aldrin's
        # toplevel on zummi with the cache unreachable: dry run 34 s with,
        # 31 s without this option; real build 23 min 54 s, against 22 min
        # 38 s with no lab cache at all. The nightly upgrade skips the cache
        # outright when it does not answer (skipWhenUnreachable,
        # admin/nixlab#460).
        alwaysAllowSubstitutes = true;
      };
    }

    (lib.mkIf prebuild.enable {
      sops.secrets.nix_cache_push_key_id.sopsFile = ../hosts/ursalia/nix-cache.yaml;
      sops.secrets.nix_cache_push_secret_key.sopsFile = ../hosts/ursalia/nix-cache.yaml;
      sops.secrets.nix_cache_signing_key.sopsFile = ../hosts/ursalia/nix-cache.yaml;
      # SSH key for the flake.lock commit (`just prebuild-signing-key`),
      # lock-only in git-signers.nix. root-only, like the deploy key.
      sops.secrets.git_signing_key = {
        sopsFile = ../hosts/ursalia/git-signing.yaml;
        mode = "0400";
        owner = "root";
      };

      # The rclone remote for the upload, as environment variables
      # (RCLONE_CONFIG_<NAME>_<OPTION>) rather than a config file.
      sops.templates."nix-cache-push.env".content = ''
        RCLONE_CONFIG_NIXCACHE_ACCESS_KEY_ID=${config.sops.placeholder.nix_cache_push_key_id}
        RCLONE_CONFIG_NIXCACHE_SECRET_ACCESS_KEY=${config.sops.placeholder.nix_cache_push_secret_key}
      '';

      services.gitDeploy.prebuild = {
        signingKeyFile = config.sops.secrets.git_signing_key.path;
        # The paths cache.nixos.org has stay out (the input's upload tool).
        uploadCommand = lib.concatStringsSep " " [
          (lib.getExe config.services.s3BinaryCache.upload.package)
          "--stage ${prebuild.stateDir}/stage --remote nixcache:${bucket}"
          "--signing-key ${config.sops.secrets.nix_cache_signing_key.path} --prune-days 14"
          "--priority ${toString config.services.s3BinaryCache.priority}"
        ];
      };

      systemd.services.git-deploy-prebuild = {
        environment = awsEnv // {
          RCLONE_CONFIG_NIXCACHE_TYPE = "s3";
          RCLONE_CONFIG_NIXCACHE_PROVIDER = "Other";
          RCLONE_CONFIG_NIXCACHE_ENDPOINT = "https://${endpoint}";
          RCLONE_CONFIG_NIXCACHE_REGION = region;
          RCLONE_CONFIG_NIXCACHE_FORCE_PATH_STYLE = "true";
        };
        serviceConfig.EnvironmentFile = config.sops.templates."nix-cache-push.env".path;
      };
      # root's nix substitutes itself (see credentials above).
      systemd.services.git-deploy-flake-check-vm.environment = lib.mkIf (
        prebuild.flakeCheck.enable && prebuild.flakeCheck.vmTestsAttr != null
      ) awsEnv;
    })
  ];
}
