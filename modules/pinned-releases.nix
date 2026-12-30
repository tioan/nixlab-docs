# Reusable module: how long a newer upstream release of a pinned package has
# been waiting. Packages taken from a nixpkgs pin that is bumped by hand
# (flake.nix: nixpkgs-stalwart and its siblings) do not move with the nightly
# update, and nothing else notices when upstream has moved on - the weekly
# version check (pkgs/version-check) only reports it. Sibling of
# modules/flake-input-tags.nix, which does the same for flake inputs pinned by
# tag, and modules/flake-input-lag.nix, for inputs locked to a branch.
#
#   services.pinnedReleases.packages.readeck = {
#     version = config.services.readeck.package.version;
#     api = "https://codeberg.org/api/v1";   # Forgejo; GitHub by default
#     repo = "readeck/readeck";
#   };
#
# Every per-service nixpkgs pin (flake input nixpkgs-<name>) needs an entry
# named <name> in packages, branches or advisories on some host:
# checks.pin-watch (checks/eval.nix) fails otherwise.
#
# The version comes from the evaluated package, so it follows the pin by
# itself. A writer of modules/textfile-metrics-lab.nix asks the forge's releases
# API (GitHub and Forgejo/Gitea answer alike, one request per package and
# run; the GitHub side shared with its siblings in modules/github-api.nix)
# and exports
#
#   <prefix>pinned_newer_release_age_seconds{package,repo,pinned,latest}
#
# 0 while the pin is the newest stable release, else the age of the oldest
# release newer than the pin. The script is modules/pinned-releases.sh.
#
# Two more sources feed `packages` (admin/nixlab#553):
#  - containers: every pin of modules/container-pins.nix on this host with a
#    GitHub `source`, its tag as the version (fromContainerPins);
#  - OpenTofu providers: the versions in the given .terraform.lock.hcl files,
#    upstream at <owner>/terraform-provider-<name> (tofuLockFiles).
#
# For a package that follows a stable nixpkgs branch on purpose (Pocket ID),
# upstream is ahead most of a release cycle, so `packages` would fire all the
# time. `branches` asks the branch instead: the version line of the package
# file at the branch's head (raw.githubusercontent.com, one request) and,
# when it is newer, the date of the last commit to that file (one API
# request):
#
#   <prefix>pinned_branch_newer_version_age_seconds{package,repo,ref,pinned,latest}
#
# 0 while the branch has no newer version than the running one.
#
# Security advisories (admin/nixlab#649): a second writer, pinned-advisories,
# asks GitHub for the published security advisories of every package on
# GitHub - `packages` (nixpkgs pins, container pins, OpenTofu providers) and
# `advisories` - once a day and compares their vulnerable ranges with the
# running version (modules/pinned-advisories.py):
#
#   <prefix>pinned_security_advisory{package,repo,ghsa,severity,pinned,match,acknowledged}
#
# An advisory with an entry in acknowledgedAdvisories also carries
# {checked,expires,reason}; it counts as acknowledged only until `expires`
# (checked + 90 days, or the entry's recheck date, #1511).
#
# 1 while the running version is affected. A package of `branches` has the
# repository of the branch as its repo (NixOS/nixpkgs), so it names the
# project's own in advisoriesRepo. `advisories` holds packages that are not
# pinned but public or behind the proxy, checked the same way without the
# release-age metric. Advisories that are known and accepted go into
# acknowledgedAdvisories, with the reason and the date of the check. Not covered: forges without an
# advisory API (Codeberg/Forgejo: readeck), projects that publish no GitHub
# advisories, and CVEs without a GHSA id.
{
  config,
  lib,
  options,
  pkgs,
  ...
}:
let
  cfg = config.services.pinnedReleases;

  packagesFile = pkgs.writeText "pinned-releases" (
    lib.concatStrings (
      lib.mapAttrsToList (name: p: "${name} ${p.api} ${p.repo} ${p.version}\n") cfg.packages
    )
  );
  branchesFile = pkgs.writeText "pinned-branches" (
    lib.concatStrings (
      lib.mapAttrsToList (name: b: "${name} ${b.repo} ${b.ref} ${b.file} ${b.version}\n") cfg.branches
    )
  );

  advisoriesFile = pkgs.writeText "pinned-advisories" (
    lib.concatStrings (lib.mapAttrsToList (name: a: "${name} ${a.repo} ${a.version}\n") cfg.advisories)
  );
  acknowledgedFile = pkgs.writeText "pinned-advisories-acknowledged.json" (
    builtins.toJSON cfg.acknowledgedAdvisories
  );
  # Container pins whose source is a GitHub repository.
  containerPins =
    if options.services ? containerPins then config.services.containerPins.images else { };
  githubRepo = url: builtins.match "https://github[.]com/([^/]+/[^/]+)/?" url;
  onGithub = _: p: p.source != null && githubRepo p.source != null;
  fromContainers = lib.mapAttrs' (name: p: {
    name = "container-${name}";
    value = {
      version = p.tag;
      repo = builtins.head (githubRepo p.source);
    };
  }) (lib.filterAttrs onGithub containerPins);

  # provider "registry.opentofu.org/<owner>/<name>" { version = "x.y.z" ...
  # One entry per owner and name; two lock files with the same provider
  # carry the same version (one `tofu init -upgrade` each) or the later file
  # wins.
  tofuProviderRe = ''provider "[^"/]+/([^"/]+)/([^"/]+)" [{][^}]*version += "([^"]+)"'';
  tofuProvider = m: {
    owner = builtins.elemAt m 0;
    type = builtins.elemAt m 1;
    version = builtins.elemAt m 2;
  };
  tofuProviders =
    file:
    map tofuProvider (
      builtins.filter builtins.isList (builtins.split tofuProviderRe (builtins.readFile file))
    );
  fromTofu = builtins.listToAttrs (
    map (p: {
      name = "tofu-${lib.toLower p.owner}-${p.type}";
      value = {
        inherit (p) version;
        repo = "${p.owner}/terraform-provider-${p.type}";
      };
    }) (lib.concatMap tofuProviders cfg.tofuLockFiles)
  );
in
{
  imports = [
    ./textfile-metrics-lab.nix
    ./github-api.nix
  ];

  options.services.pinnedReleases = {
    packages = lib.mkOption {
      default = { };
      description = "Pinned packages whose newer upstream releases are watched, by name.";
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            version = lib.mkOption {
              type = lib.types.str;
              example = lib.literalExpression "config.services.readeck.package.version";
              description = "The running version, usually read from the package.";
            };
            api = lib.mkOption {
              type = lib.types.str;
              default = config.services.githubApi.url;
              defaultText = lib.literalExpression "config.services.githubApi.url";
              example = "https://codeberg.org/api/v1";
              description = "API base of the forge: GitHub's, or a Forgejo/Gitea instance's /api/v1.";
            };
            repo = lib.mkOption {
              type = lib.types.str;
              example = "readeck/readeck";
              description = "owner/name of the upstream repository on that forge.";
            };
          };
        }
      );
    };

    branches = lib.mkOption {
      default = { };
      description = "Packages that follow a stable nixpkgs branch on purpose: watched for a newer version on that branch, by name.";
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            version = lib.mkOption {
              type = lib.types.str;
              example = lib.literalExpression "config.services.pocket-id.package.version";
              description = "The running version, usually read from the package.";
            };
            repo = lib.mkOption {
              type = lib.types.str;
              default = "NixOS/nixpkgs";
              description = "owner/name of the GitHub repository with the branch.";
            };
            ref = lib.mkOption {
              type = lib.types.str;
              example = "nixos-26.05";
              description = "The branch the pin follows; read it from flake.lock so it moves with the pin.";
            };
            file = lib.mkOption {
              type = lib.types.str;
              example = "pkgs/by-name/po/pocket-id/package.nix";
              description = "The package file in that repository; its first `version = \"...\"` line counts.";
            };
            advisoriesRepo = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              example = "pocket-id/pocket-id";
              description = "owner/name of the project's own repository on GitHub: its published security advisories are compared with the running version. null: none.";
            };
          };
        }
      );
    };

    advisories = lib.mkOption {
      default = { };
      description = ''
        Packages whose published GitHub security advisories are compared with
        the running version, by name. Filled from `packages` on GitHub and from
        `branches` with an advisoriesRepo; add the others here: services that
        are public or behind the proxy but not pinned (they move with the
        nightly update, but nixpkgs can be behind a fix).
      '';
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            repo = lib.mkOption {
              type = lib.types.str;
              example = "grafana/grafana";
              description = "owner/name of the project's repository on GitHub.";
            };
            version = lib.mkOption {
              type = lib.types.str;
              example = lib.literalExpression "config.services.grafana.package.version";
              description = "The running version, usually read from the package.";
            };
          };
        }
      );
    };
    acknowledgedAdvisories = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            reason = lib.mkOption {
              type = lib.types.str;
              description = "What was checked and why the advisory does not apply, on one line.";
            };
            checked = lib.mkOption {
              type = lib.types.str;
              example = "2026-12-15";
              description = "Date of that check, YYYY-MM-DD.";
            };
            recheck = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              example = "2027-01-31";
              description = "Last day the acknowledgement holds, YYYY-MM-DD. null: 90 days after checked.";
            };
          };
        }
      );
      default = { };
      example = {
        "GHSA-xxxx-xxxx-xxxx" = {
          reason = "the range names another project's version; not ours";
          checked = "2026-12-15";
        };
      };
      description = ''
        Advisories that are known and accepted, by GHSA id. The series stays
        exported with acknowledged="1" and is left out of the alert
        PinnedPackageAdvisory, so an old advisory with a range that is wrong
        or not understood does not fire for good. Every entry needs a reason
        and the date it was checked: they are the record of the decision. An
        acknowledgement expires 90 days after that date (or after `recheck`):
        the advisory then counts as open again until it is checked anew.
      '';
    };
    fromContainerPins = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Watch this host's container pins (modules/container-pins.nix) with a GitHub source, by their tag.";
    };

    tofuLockFiles = lib.mkOption {
      type = lib.types.listOf lib.types.path;
      default = [ ];
      example = lib.literalExpression "[ ../terraform/netbird/.terraform.lock.hcl ]";
      description = "OpenTofu lock files whose providers are watched (upstream: <owner>/terraform-provider-<name> on GitHub).";
    };
  };

  config = lib.mkMerge [
    {
      services.pinnedReleases.packages = lib.mkMerge [
        (lib.mkIf cfg.fromContainerPins fromContainers)
        fromTofu
      ];
      services.pinnedReleases.advisories = lib.mkMerge [
        (lib.mapAttrs (_: p: { inherit (p) repo version; }) (
          lib.filterAttrs (_: p: p.api == config.services.githubApi.url) cfg.packages
        ))
        (lib.mapAttrs (_: b: {
          repo = b.advisoriesRepo;
          inherit (b) version;
        }) (lib.filterAttrs (_: b: b.advisoriesRepo != null) cfg.branches))
      ];
    }
    (lib.mkIf (cfg.advisories != { }) {
      assertions = [
        {
          assertion = lib.all (n: builtins.match "[A-Za-z0-9_-]+" n != null) (lib.attrNames cfg.advisories);
          message = "services.pinnedReleases.advisories: names must be [A-Za-z0-9_-]+ (they become metric labels).";
        }
        {
          assertion = lib.all (
            a:
            builtins.match "[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+" a.repo != null
            && builtins.match "[^ ]+" a.version != null
          ) (lib.attrValues cfg.advisories);
          message = "services.pinnedReleases.advisories: repo must be owner/name, version without spaces.";
        }
        {
          assertion = lib.all (ghsa: builtins.match "GHSA(-[2-9cfghjmpqrvwx]{4}){3}" ghsa != null) (
            lib.attrNames cfg.acknowledgedAdvisories
          );
          message = "services.pinnedReleases.acknowledgedAdvisories: the names must be GHSA ids.";
        }
        {
          assertion = lib.all (a: builtins.match "[^\n]+" a.reason != null) (
            lib.attrValues cfg.acknowledgedAdvisories
          );
          message = "services.pinnedReleases.acknowledgedAdvisories: every entry needs a reason, on one line.";
        }
        {
          assertion =
            let
              isDate = d: builtins.match "20[0-9]{2}-(0[1-9]|1[0-2])-(0[1-9]|[12][0-9]|3[01])" d != null;
            in
            lib.all (a: isDate a.checked && (a.recheck == null || isDate a.recheck)) (
              lib.attrValues cfg.acknowledgedAdvisories
            );
          message = "services.pinnedReleases.acknowledgedAdvisories: checked and recheck must be dates, YYYY-MM-DD.";
        }
      ];
      # The versions come from the running packages: a deploy that changes
      # one is checked right away, not at the next 07:30.
      services.githubApi.runOnChange.pinned-advisories = [
        advisoriesFile
        acknowledgedFile
      ];
      services.textfileMetrics.writers.pinned-advisories = lib.mkMerge [
        config.services.githubApi.writer
        {
          description = "Published security advisories that affect pinned or watched packages";
          script = builtins.readFile ./pinned-advisories.sh;
          path = [
            pkgs.jq
            pkgs.python3Minimal
          ];
          # Once a day, an hour after pinned-releases' slot of 06:00 and
          # away from the other writers (03:00, 10:30): GitHub allows 60
          # unauthenticated requests an hour per address, one request per
          # package and run (more for a repository with over 100 advisories).
          timer = {
            OnCalendar = "*-*-* 07:30:00";
            RandomizedDelaySec = "30min";
            FixedRandomDelay = "true";
            Persistent = "true";
          };
          interval = 24 * 3600;
          unit.environment = {
            ADVISORIES = "${advisoriesFile}";
            ACKNOWLEDGED = "${acknowledgedFile}";
            MATCHER = "${./pinned-advisories.py}";
            PREFIX = config.services.textfileMetrics.metricPrefix;
          };
        }
      ];
    })

    (lib.mkIf (cfg.packages != { } || cfg.branches != { }) {
      assertions = [
        {
          assertion = lib.all (n: builtins.match "[A-Za-z0-9_-]+" n != null) (
            lib.attrNames cfg.packages ++ lib.attrNames cfg.branches
          );
          message = "services.pinnedReleases: package names must be [A-Za-z0-9_-]+ (they become metric labels).";
        }
        {
          assertion = lib.all (
            p:
            builtins.match "[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+" p.repo != null
            && builtins.match "[^ ]+" p.api != null
            && builtins.match "[^ ]+" p.version != null
          ) (lib.attrValues cfg.packages);
          message = "services.pinnedReleases: repo must be owner/name, api and version without spaces.";
        }
        {
          assertion = lib.all (
            b:
            builtins.match "[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+" b.repo != null
            && builtins.match "[A-Za-z0-9_./-]+" b.ref != null
            && builtins.match "[A-Za-z0-9_./-]+" b.file != null
            && builtins.match "[^ ]+" b.version != null
          ) (lib.attrValues cfg.branches);
          message = "services.pinnedReleases.branches: repo must be owner/name, ref, file and version without spaces.";
        }
      ];

      services.githubApi.runOnChange.pinned-releases = [
        packagesFile
        branchesFile
      ];
      services.textfileMetrics.writers.pinned-releases = lib.mkMerge [
        config.services.githubApi.writer
        {
          description = "Age of newer upstream releases of pinned packages";
          script = builtins.readFile ./pinned-releases.sh;
          path = [ pkgs.jq ];
          # Every 6 h, 3 h apart from flake-input-tags: GitHub allows 60
          # unauthenticated requests an hour per address, and the writers
          # share ursalia's. A calendar timer, not OnBootSec/OnUnitActiveSec:
          # see modules/github-api.nix.
          timer = {
            OnCalendar = "00/6:00";
            RandomizedDelaySec = "30min";
            FixedRandomDelay = "true";
            Persistent = "true";
          };
          interval = 6 * 3600;
          unit.environment = {
            PACKAGES = "${packagesFile}";
            BRANCHES = "${branchesFile}";
            PREFIX = config.services.textfileMetrics.metricPrefix;
          };
        }
      ];
    })
  ];
}
