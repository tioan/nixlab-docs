# The lab cache's constants, shared by the NixOS module
# (modules/nix-cache-lab.nix) and the Darwin one
# (modules/darwin/nix-cache-lab.nix), so they live in one place.
{
  endpoint = "s3.aldrin.homelab.example";
  bucket = "nix-cache";
  region = "garage";
  profile = "nix-cache";
  publicKey = "nixlab-cache-1:35bg4nbWA0xHBwd46mt1cLsvzo33eA5bisTWFp2196s=";
  # The read-only S3 key, one file for every host that substitutes.
  readKeyFile = ../secrets/nix-cache.yaml;
}
