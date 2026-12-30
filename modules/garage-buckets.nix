# The buckets in Garage on aldrin this configuration writes to, each with
# the one read-write key terraform/garage gives it.
#
# Only a declaration - nothing here acts on it. lib.hostRoles
# (lib/outputs/host-roles.nix) collects it into lib/host-roles.json (`garageBuckets`), which
# terraform/garage/buckets.tf turns into bucket, key and permission, and
# which aldrin reads for the CrowdSec bucket whitelist and the upload
# metrics (hosts/aldrin/garage-buckets.nix). A bucket claimed by two
# configurations fails lib.hostRoles. Plain option module, so it works on
# NixOS and nix-darwin alike (admin/nixlab#1014).
#
# Who sets it: every restic job on its own (modules/restic-lab.nix,
# modules/darwin/restic-lab.nix), HealthLog's off-host copies
# (hosts/ursalia/healthlog.nix) and gusto for Arq. A client outside this
# flake would be declared by aldrin, the host serving it. The nix cache is
# not here: it has two keys and a file of its own
# (terraform/garage/nix-cache.tf).
{ lib, ... }:
{
  options.lab.garageBuckets = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule (
        { name, ... }:
        {
          options = {
            key = lib.mkOption {
              type = lib.types.str;
              default = lib.removeSuffix "s" name;
              defaultText = lib.literalMD "the bucket name without a trailing `s`";
              description = ''
                Name of the bucket's key in Garage. Must stay as it is once
                created: the provider cannot rename a key and replaces it
                instead, which breaks the consumer holding its secret.
              '';
            };

            uploadPrefix = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              example = "snapshots/";
              description = ''
                Object prefix whose successful uploads aldrin counts
                (services.s3UploadMetrics): one object per run under it.
                "" counts every object, null leaves the bucket out.
              '';
            };
          };
        }
      )
    );
    default = { };
    example = {
      "host-backups".uploadPrefix = "snapshots/";
    };
    description = ''
      Garage buckets (global alias) this configuration writes to, by name.
    '';
  };
}
