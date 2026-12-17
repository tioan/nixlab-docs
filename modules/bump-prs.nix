# Reusable module: weekly pull requests that move flake inputs pinned by a
# version tag (github:<owner>/<repo>/v1.2.3) to their newest tag
# (admin/nixlab#837), and the same for container image pins
# (modules/container-pins.nix, with `containerPinsDir`). For each such input of
# `owners` with a newer tag, in a
# clone of its own: a branch `<branchPrefix><input>-<tag>`, the tag edited in
# flake.nix, `nix flake update <input>`, every host built, optionally
# `nix flake check --no-build`, then push and a pull request. Never merged
# here - that stays a person's call.
#
# A pull request whose base has moved on is rebuilt on the current base by
# the next run (force-push, only while every commit on the branch is this
# job's own); a newer tag closes the older tag's pull request. Start the
# unit by hand (`systemctl start bump-prs`) to refresh before a merge.
#
# The tag must be annotated; for `verifiedOwners` also signed by a key
# GitHub has verified, as `just bump` does by hand.
#
# Credentials: one fine-grained GitHub token for `repository` only
# (Contents and Pull requests: read and write), used for the API and for
# git over https. Handed in with LoadCredential.
#
# Container pins: one pull request per container of
# <containerPinsDir>/<host>/container-images.json with a newer release tag in
# its registry (modules/container-bump.sh, as `just container-bump`), tag and
# digest moved, only that host built, the upstream release notes quoted.
#
# The script is modules/bump-prs.sh; the test is tests/bump-prs.nix.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.bumpPrs;
  tf = config.services.textfileMetrics;
  dir = tf.directories.bump-prs;

  extraBuilds = pkgs.writeText "bump-prs-extra-builds" (
    lib.concatMapStrings (
      b: "${b.installable} ${if b.store == null then "-" else b.store}\n"
    ) cfg.extraBuilds
  );

  containerBump = pkgs.writeShellApplication {
    name = "container-bump";
    runtimeInputs = [
      cfg.skopeoPackage
      pkgs.jq
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.gawk
    ];
    text = builtins.readFile ./container-bump.sh;
  };

  script = pkgs.writeShellApplication {
    name = "bump-prs";
    runtimeInputs = [
      cfg.nixPackage
      containerBump
      pkgs.git
      pkgs.jq
      pkgs.curl
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.gnused
      pkgs.gawk
    ];
    text = builtins.readFile ./bump-prs.sh;
  };
in
{
  imports = [ ./textfile-metrics-lab.nix ];

  options.services.bumpPrs = {
    enable = lib.mkEnableOption "weekly pull requests that bump tag-pinned flake inputs and container images to their newest tag";

    repository = lib.mkOption {
      type = lib.types.strMatching "[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+";
      example = "my-account/my-flake";
      description = "GitHub repository (owner/name) of the flake the pull requests go to.";
    };

    baseBranch = lib.mkOption {
      type = lib.types.str;
      default = "main";
      description = "Branch the bumps start from and the pull requests target.";
    };

    owners = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      example = [ "my-account" ];
      description = "GitHub owners whose tag-pinned inputs are bumped.";
    };

    verifiedOwners = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = cfg.owners;
      defaultText = lib.literalExpression "config.services.bumpPrs.owners";
      description = ''
        Owners whose new tags must carry a signature GitHub verified. Tags
        of the other owners only need to be annotated; their pull request
        says that the signature is not verified.
      '';
    };

    branchPrefix = lib.mkOption {
      type = lib.types.str;
      default = "bump/";
      description = "Prefix of the bump branches: <prefix><input>-<tag>.";
    };

    hosts = lib.mkOption {
      type = lib.types.nullOr (lib.types.listOf lib.types.str);
      default = null;
      description = "nixosConfigurations to build. null: every one the flake has.";
    };

    extraBuilds = lib.mkOption {
      type = lib.types.listOf (
        lib.types.submodule {
          options = {
            installable = lib.mkOption {
              type = lib.types.str;
              example = "darwinConfigurations.mac.system";
              description = "Flake attribute to build besides the hosts.";
            };
            store = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              example = "ssh-ng://builder@mac";
              description = "Store to build it in (with --eval-store auto), e.g. a machine of another platform. null: here.";
            };
          };
        }
      );
      default = [ ];
      description = "More builds a bump has to pass, e.g. the configurations of other platforms.";
    };

    flakeCheck = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Evaluate every output with `nix flake check --no-build` on each bump.";
    };

    verifyCommand = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = lib.literalExpression ''"''${lib.getExe config.services.gitDeploy.autoUpgrade.verifySignatures.package} --verify"'';
      description = ''
        Command run in the clone with the base branch's commit appended
        before anything is built on it; a non-zero exit stops the run.
        null: the base is not verified.
      '';
    };

    containerPinsDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "hosts";
      description = ''
        Directory of the repository holding <host>/container-images.json
        (modules/container-pins.nix): one pull request per container with a
        newer release tag. null: flake inputs only.
      '';
    };

    skopeoPackage = lib.mkOption {
      type = lib.types.package;
      default = pkgs.skopeo;
      defaultText = lib.literalExpression "pkgs.skopeo";
      description = "skopeo the run asks the registries with; another one only for tests.";
    };

    tokenFile = lib.mkOption {
      type = lib.types.str;
      example = "/run/secrets/bump_prs_token";
      description = ''
        GitHub token for `repository` only: Contents and Pull requests,
        read and write. Read with LoadCredential.
      '';
    };

    nixPackage = lib.mkOption {
      type = lib.types.package;
      default = config.nix.package;
      defaultText = lib.literalExpression "config.nix.package";
      description = "Nix the run uses; another one only for tests.";
    };

    githubUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://github.com";
      description = "Git host (https) the repository is cloned from and pushed to; another one only for tests.";
    };

    githubApi = lib.mkOption {
      type = lib.types.str;
      default = "https://api.github.com";
      description = "GitHub API base URL; another one only for tests.";
    };

    gitAuthorName = lib.mkOption {
      type = lib.types.str;
      default = "${config.networking.hostName} bump-prs";
      defaultText = lib.literalExpression ''"''${config.networking.hostName} bump-prs"'';
      description = "Author and committer name of the bump commits.";
    };

    gitAuthorEmail = lib.mkOption {
      type = lib.types.str;
      example = "bump-prs@example.org";
      description = "Author and committer email of the bump commits; how the job recognises its own branches.";
    };

    dates = lib.mkOption {
      type = lib.types.str;
      default = "Sun 10:00";
      description = "systemd calendar expression for the weekly run.";
    };

    after = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "git-deploy-prebuild.service" ];
      description = "Units the run waits for when both are queued, e.g. a nightly build of the same flake.";
    };

    timeout = lib.mkOption {
      type = lib.types.str;
      default = "4h";
      description = "TimeoutStartSec of a run: all bumps with their builds.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.textfileMetrics.enable = true;
    services.textfileMetrics.directories.bump-prs = { };

    users.users.bump-prs = {
      isSystemUser = true;
      group = "bump-prs";
      home = "/var/lib/bump-prs";
    };
    users.groups.bump-prs = { };

    # The builds go through the daemon, which a host may restrict
    # (allowed-users); allowed, not trusted. Where the option is at its
    # default ("*"), name the other users there as well.
    nix.settings.allowed-users = [ "bump-prs" ];

    systemd.services.bump-prs = {
      description = "Pull requests for flake inputs and container images pinned by tag";
      after = [ "network-online.target" ] ++ cfg.after;
      wants = [ "network-online.target" ];
      restartIfChanged = false;
      environment = {
        REPOSITORY = cfg.repository;
        BASE = cfg.baseBranch;
        GITHUB_API = cfg.githubApi;
        GITHUB_URL = cfg.githubUrl;
        OWNERS = toString cfg.owners;
        VERIFIED_OWNERS = toString cfg.verifiedOwners;
        BRANCH_PREFIX = cfg.branchPrefix;
        HOSTS = toString (if cfg.hosts == null then [ ] else cfg.hosts);
        EXTRA_BUILDS = "${extraBuilds}";
        FLAKE_CHECK = if cfg.flakeCheck then "1" else "0";
        CONTAINER_DIR = if cfg.containerPinsDir == null then "" else cfg.containerPinsDir;
        VERIFY_CMD = if cfg.verifyCommand == null then "" else cfg.verifyCommand;
        METRICS_FILE = "${dir.path}/bump-prs.prom";
        WRITE_PROM = lib.getExe tf.writeProm;
        PREFIX = tf.metricPrefix;
        HOME = "/var/lib/bump-prs";
        # Anonymous registry requests: without this, skopeo looks for a login
        # file under /run that the job's user cannot read. The file need not
        # exist.
        REGISTRY_AUTH_FILE = "/var/lib/bump-prs/registry-auth.json";
        GIT_AUTHOR_NAME = cfg.gitAuthorName;
        GIT_AUTHOR_EMAIL = cfg.gitAuthorEmail;
        GIT_COMMITTER_NAME = cfg.gitAuthorName;
        GIT_COMMITTER_EMAIL = cfg.gitAuthorEmail;
      };
      serviceConfig = {
        Type = "oneshot";
        User = "bump-prs";
        Group = "bump-prs";
        StateDirectory = "bump-prs";
        ExecStartPre = dir.execStartPre;
        ExecStart = lib.getExe script;
        LoadCredential = [ "github-token:${cfg.tokenFile}" ];
        TimeoutStartSec = cfg.timeout;
        PrivateTmp = true;
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        # The metrics directory, read-only under ProtectSystem otherwise;
        # tmpfiles below makes sure it exists when the namespace is set up.
        ReadWritePaths = [ dir.path ];
        ProtectHome = true;
        Nice = 10;
      };
    };

    systemd.tmpfiles.rules = [ "d ${dir.path} 0755 bump-prs bump-prs -" ];

    systemd.timers.bump-prs = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = cfg.dates;
        Persistent = true;
      };
    };

    # The builds have no GC root until they are done.
    systemd.services.nix-gc.after = lib.mkIf config.nix.gc.automatic [ "bump-prs.service" ];
  };
}
