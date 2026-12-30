# Reusable module: a scanner inbox that people sort by hand (nixlab#2200).
#
# A document scanner can only write one file per batch into a network
# folder. With a stack of receipts in the feeder that is one PDF of all of
# them. This module turns such batches into one PDF per sheet and lets
# people file each one with a drag:
#
#   scanDirs.<name>.path    the scanner's account writes its batches here, one
#                           folder per kind of scan: a batch does not say
#                           whether it was scanned on one side or on both, so
#                           the folder does (pagesPerSheet)
#   reviewDir               scan-inbox (pkgs/scan-inbox) puts one PDF per
#                           sheet here: blank sides dropped, pages upright
#   reviewDir/<drop box>    people move a PDF into one; scan-inbox copies it
#                           into the box's target and removes it
#
# The folders are meant to sit in a file share; the share itself is the
# host's business. Rights, as POSIX ACLs:
#
# - a scan folder: the scanWriters and the service, nobody else. People never
#   see a half-written batch, and the scanner's account reads nothing but its
#   own batches.
# - reviewDir: the reviewers and the service, read and write.
# - a drop box: every reviewer may open it and put files in, but a file
#   that is created in it (copied in from outside) is readable only for its
#   creator, the box's `owners` and the service. A share that hides what a
#   user cannot read (Samba: hide unreadable) then shows the other
#   reviewers an empty box. A file moved in from reviewDir keeps the rights
#   it had there, for the seconds until it is collected. A box nobody else
#   may even open would be hidden as a whole by such a share
#   (tests/scan-inbox.nix shows both).
#
# The target gets a new file, owned by the service: what the file was
# allowed in the drop box does not travel with it. `supplementaryGroups` is
# how the service may write there.
#
# A split batch is kept in /var/lib/scan-inbox/processed for `keepDays`,
# because dropping a blank side is the one step that loses something; a
# batch that cannot be read lands in /var/lib/scan-inbox/failed. Both are
# readable for the service and root only.
#
# People with write access to reviewDir can delete or rename a drop box.
# The service then stops with an error and its restart puts the folders and
# their rights back (ExecStartPre runs the tmpfiles rules below).
#
# Metrics (pkgs/scan-inbox/README.md), written to the textfile collector:
# <prefix>scan_inbox_*; ScanInboxFailed on grammi
# (hosts/grammi/alerting/hosts-services.nix) fires on a failed batch.
{
  config,
  lib,
  pkgs,
  utils,
  ...
}:
let
  cfg = config.services.scanInbox;
  metrics = config.services.textfileMetrics.directories.scan-inbox;
  stateDir = "/var/lib/scan-inbox";
  tmpfilesName = "20-scan-inbox";
  scanPaths = lib.mapAttrsToList (_: scan: scan.path) cfg.scanDirs;

  folder = {
    inherit (cfg) user group;
    # setgid: whatever is created inside takes the service's group, not the
    # creator's primary group, which share accounts tend to have in common.
    mode = "2770";
  };
  acl = entries: { argument = lib.concatStringsSep "," entries; };
  # "a", not "a+": the ACL is exactly this list. A drop box is created inside
  # reviewDir and would otherwise keep the default entries it inherits there.
  rights =
    { enter, inherit' }:
    acl (
      map (u: "u:${u}:rwx") enter
      ++ [ "m::rwx" ]
      ++ map (u: "d:u:${u}:rwx") (lib.unique (inherit' ++ [ cfg.user ]))
      ++ [ "d:m::rwx" ]
    );
in
{
  imports = [ ./textfile-metrics-lab.nix ];

  options.services.scanInbox = {
    enable = lib.mkEnableOption "the scanner inbox";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.nixlab.scan-inbox;
      defaultText = lib.literalExpression "pkgs.nixlab.scan-inbox";
      description = "The scan-inbox package.";
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "scan-inbox";
      description = "User the service runs as; created here.";
    };
    group = lib.mkOption {
      type = lib.types.str;
      default = "scan-inbox";
      description = "Group of the service and of everything in its folders.";
    };

    scanDirs = lib.mkOption {
      description = "The folders the scanner writes its batches into, by a name of your choice.";
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            path = lib.mkOption {
              type = lib.types.path;
              description = "The folder. Its parent must exist.";
            };
            pagesPerSheet = lib.mkOption {
              type = lib.types.ints.positive;
              description = ''
                Pages the scanner writes per sheet: 2 for a profile that scans
                both sides, 1 for one that scans the front only. The scanner's
                own blank-page removal must be off, or the pages of a duplex
                scan no longer pair up.
              '';
            };
          };
        }
      );
    };
    reviewDir = lib.mkOption {
      type = lib.types.path;
      description = "Where the sheets wait for people. Its parent must exist.";
    };
    scanWriters = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Users that may write into the scanDirs: the scanner's accounts.";
    };
    reviewers = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Users that read and sort reviewDir.";
    };

    dropBoxes = lib.mkOption {
      default = { };
      description = "Folders in reviewDir whose files are handed on, by folder name.";
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            target = lib.mkOption {
              type = lib.types.path;
              description = "The folder the files are copied into.";
            };
            owners = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              description = ''
                Reviewers that may read every file created in this box. The
                others can put files in and see only their own.
              '';
            };
          };
        }
      );
    };

    supplementaryGroups = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "paperless" ];
      description = "Groups that let the service write into the drop boxes' targets.";
    };

    keepDays = lib.mkOption {
      type = lib.types.ints.unsigned;
      default = 14;
      description = "How long a split batch is kept as it was scanned; 0 removes it at once.";
    };

    blankPercent = lib.mkOption {
      type = lib.types.float;
      default = 0.05;
      description = "A side with less than this share of dark pixels (percent) is blank.";
    };
    rotateConfidence = lib.mkOption {
      type = lib.types.float;
      default = 9.0;
      description = ''
        Turn a side only if Tesseract's orientation confidence is at least
        this; the scale of Paperless' PAPERLESS_OCR_ROTATE_PAGES_THRESHOLD.
      '';
    };
    settleSeconds = lib.mkOption {
      type = lib.types.ints.positive;
      default = 5;
      description = "A file that changed more recently is still being written.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions =
      lib.mapAttrsToList (name: box: {
        assertion = lib.all (u: lib.elem u cfg.reviewers) box.owners;
        message = "services.scanInbox.dropBoxes.${name}.owners: not all of them are reviewers";
      }) cfg.dropBoxes
      ++ [
        {
          assertion = lib.all (name: !lib.hasInfix "/" name && !lib.hasPrefix "." name) (
            lib.attrNames cfg.dropBoxes
          );
          message = "services.scanInbox.dropBoxes: a name is a plain, visible folder name";
        }
        {
          assertion = scanPaths != [ ] && lib.allUnique (scanPaths ++ [ cfg.reviewDir ]);
          message = "services.scanInbox.scanDirs: at least one, each a folder of its own";
        }
      ];

    users.groups.${cfg.group} = { };
    users.users.${cfg.user} = {
      isSystemUser = true;
      inherit (cfg) group;
      description = "scan-inbox, splits scanned batches";
    };

    systemd.tmpfiles.settings.${tmpfilesName} = {
      ${cfg.reviewDir} = {
        d = folder;
        a = rights {
          enter = cfg.reviewers;
          inherit' = cfg.reviewers;
        };
      };
      "${stateDir}/failed".d = folder // {
        mode = "0700";
      };
      "${stateDir}/processed".d = folder // {
        mode = "0700";
        age = lib.mkIf (cfg.keepDays > 0) "${toString cfg.keepDays}d";
      };
    }
    // lib.genAttrs scanPaths (_: {
      d = folder;
      a = rights {
        enter = cfg.scanWriters;
        inherit' = [ ];
      };
    })
    // lib.mapAttrs' (
      name: box:
      lib.nameValuePair "${cfg.reviewDir}/${name}" {
        d = folder;
        a = rights {
          enter = cfg.reviewers;
          inherit' = box.owners;
        };
      }
    ) cfg.dropBoxes;

    services.textfileMetrics.directories.scan-inbox = {
      inherit (cfg) user group;
    };

    systemd.services.scan-inbox = {
      description = "Split scanned batches into one PDF per sheet and hand filed ones on";
      wantedBy = [ "multi-user.target" ];
      # A change of folders or rights applies with the restart.
      restartTriggers = [ (builtins.toJSON config.systemd.tmpfiles.settings.${tmpfilesName}) ];
      serviceConfig = {
        User = cfg.user;
        Group = cfg.group;
        SupplementaryGroups = cfg.supplementaryGroups;
        StateDirectory = "scan-inbox";
        StateDirectoryMode = "0700";
        ExecStartPre = [
          metrics.execStartPre
          # Also after someone removed a drop box: see the header.
          "+${config.systemd.package}/bin/systemd-tmpfiles --create /etc/tmpfiles.d/${tmpfilesName}.conf"
        ];
        ExecStart = utils.escapeSystemdExecArgs (
          [
            (lib.getExe cfg.package)
            "watch"
            "--review-dir"
            cfg.reviewDir
            "--failed-dir"
            "${stateDir}/failed"
            "--state-dir"
            stateDir
            "--textfile"
            "${metrics.path}/scan-inbox.prom"
            "--metric-prefix"
            config.services.textfileMetrics.metricPrefix
            "--blank-percent"
            (toString cfg.blankPercent)
            "--rotate-confidence"
            (toString cfg.rotateConfidence)
            "--settle-seconds"
            (toString cfg.settleSeconds)
          ]
          ++ lib.optionals (cfg.keepDays > 0) [
            "--processed-dir"
            "${stateDir}/processed"
          ]
          ++ lib.concatMap (scan: [
            "--scan-dir"
            "${scan.path}=${toString scan.pagesPerSheet}"
          ]) (lib.attrValues cfg.scanDirs)
          ++ lib.concatLists (
            lib.mapAttrsToList (name: box: [
              "--drop"
              "${cfg.reviewDir}/${name}=${box.target}"
            ]) cfg.dropBoxes
          )
        );
        Restart = "always";
        RestartSec = "5s";
        # Rendering and Tesseract take the cores for a moment; whatever else
        # runs on the host goes first.
        Nice = 10;
      };
      hardening = {
        enable = true;
        level = "strict";
        writablePaths = [
          cfg.reviewDir
          "-${metrics.path}"
        ]
        ++ scanPaths
        ++ lib.mapAttrsToList (_: box: box.target) cfg.dropBoxes;
        # The metrics file has to stay readable for node_exporter; what
        # lands in the folders gets its mode set explicitly.
        umask = "0022";
      };
    };
  };
}
