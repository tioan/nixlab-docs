# Reusable module: how long a flake input locked to a branch has been left
# behind (admin/nixlab#553). Inputs on a branch that is not in the nightly
# update (disko, sops-nix, the Darwin inputs, Homebrew and its taps, the MCP
# sources, ...) only move with a `nix flake update <input>` by hand, and
# nothing else notices when their branch has moved on. Sibling of
# modules/flake-input-tags.nix (inputs pinned by tag) and
# modules/pinned-releases.nix (packages from hand-bumped nixpkgs pins).
#
# The pins come from the flake.lock this system was built from (lockFile):
# every direct input of type github whose ref is not a version tag
# (v1.2.3 / 1.2.3 - those are flake-input-tags' job) and that is not in
# `exclude`. A writer of modules/textfile-metrics.nix asks the GitHub API
# for the head of each one's branch (one request per input and run, the
# commit hash only; shared setup: modules/github-api.nix) and exports
#
#   <prefix>flake_input_behind_seconds{input,repo,ref,pinned}
#
# 0 while the locked revision is the head of its branch, else the age of the
# locked revision (lastModified in flake.lock): how long the lock has been
# standing still while the branch went on. Not the age of the first newer
# commit - committer dates of merged commits are not monotonic. The script
# is modules/flake-input-lag.sh.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.flakeInputLag;
  lock = builtins.fromJSON (builtins.readFile cfg.lockFile);
  node = key: lock.nodes.${key};
  original = key: (node key).original or { };
  onBranch =
    name: key:
    let
      o = original key;
    in
    builtins.isString key
    && !(lib.elem name cfg.exclude)
    && (o.type or null) == "github"
    && builtins.match "v?[0-9]+([.][0-9]+)+" (o.ref or "") == null
    && ((node key).locked.rev or null) != null;
  watched = lib.filterAttrs onBranch lock.nodes.${lock.root}.inputs;
  inputsFile = pkgs.writeText "flake-input-lag" (
    lib.concatStrings (
      lib.mapAttrsToList (
        name: key:
        let
          o = original key;
          l = (node key).locked;
        in
        "${name} ${o.owner}/${o.repo} ${o.ref or "HEAD"} ${l.rev} ${toString l.lastModified}\n"
      ) watched
    )
  );
in
{
  imports = [
    ./textfile-metrics-lab.nix
    ./github-api.nix
  ];

  options.services.flakeInputLag = {
    enable = lib.mkEnableOption "the age of flake inputs left behind by their branch, as metrics";

    lockFile = lib.mkOption {
      type = lib.types.path;
      example = lib.literalExpression "./flake.lock";
      description = "flake.lock of the flake this system is built from.";
    };

    exclude = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [
        "nixpkgs"
        "nixpkgs-unstable"
      ];
      description = ''
        Inputs not to watch: the ones the nightly update moves anyway, and
        the ones watched another way (a nixpkgs pin whose package is in
        services.pinnedReleases).
      '';
    };

    inputs = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      readOnly = true;
      default = lib.mapAttrs (_: key: (original key).ref or "HEAD") watched;
      description = "The watched inputs and their branches, as read from lockFile.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.all (n: builtins.match "[A-Za-z0-9_-]+" n != null) (lib.attrNames watched);
        message = "services.flakeInputLag: input names must be [A-Za-z0-9_-]+ (they become metric labels).";
      }
      {
        assertion = lib.all (n: lock.nodes.${lock.root}.inputs ? ${n}) cfg.exclude;
        message = "services.flakeInputLag: exclude names an input that is not in lockFile (${lib.concatStringsSep ", " cfg.exclude}).";
      }
    ];

    services.textfileMetrics.writers.flake-input-lag = lib.mkMerge [
      config.services.githubApi.writer
      {
        description = "Age of flake inputs left behind by their branch";
        script = builtins.readFile ./flake-input-lag.sh;
        # Once a day, away from the 6-hourly slots of pinned-releases (00,
        # 06, ...) and flake-input-tags (03, 09, ...) and from the nightly
        # flake update (git-deploy-prebuild, 01:30): GitHub allows 60
        # requests an hour per address. A calendar timer, see
        # modules/github-api.nix.
        timer = {
          OnCalendar = "10:30";
          RandomizedDelaySec = "30min";
          FixedRandomDelay = "true";
          Persistent = "true";
        };
        interval = 24 * 3600;
        unit.environment = {
          INPUTS = "${inputsFile}";
          PREFIX = config.services.textfileMetrics.metricPrefix;
        };
      }
    ];
  };
}
