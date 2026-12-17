# Alertmanager -> GitHub issues: a webhook receiver that keeps one issue per
# alert group, opened when the group fires, commented when its alerts change,
# closed when it resolves and reopened when it fires again
# (alertmanager-github-issues.py; admin/nixlab#920). Point a webhook_config
# at `services.alertmanagerGithubIssues.webhookUrl`.
#
# The token needs "Issues: read and write" on the one repository and nothing
# else; it reaches the service as a credential (LoadCredential), never its
# command line or environment. The receiver listens on loopback only and
# serves its counters on /metrics at the same address.
#
# With `alertmanagerUrl` set it also reconciles: a resolved notification
# Alertmanager drops (one that falls into a mute time interval is never sent
# afterwards) would leave its issue open, so every `reconcileInterval` the
# receiver reads Alertmanager's active alerts and closes the issue of a group
# missing from them twice in a row.
#
# Tested by tests/alertmanager-github-issues.nix against a stand-in for the
# GitHub API and Alertmanager.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.alertmanagerGithubIssues;
  receiver = import ./alertmanager-webhook-source.nix { inherit lib; };
in
{
  options.services.alertmanagerGithubIssues = {
    enable = lib.mkEnableOption "the Alertmanager webhook receiver that opens and closes GitHub issues";

    repository = lib.mkOption {
      type = lib.types.strMatching "[^/]+/[^/]+";
      example = "owner/repo";
      description = "Repository the issues are opened in.";
    };

    tokenFile = lib.mkOption {
      type = lib.types.path;
      example = "/run/secrets/alert_issues_github_token";
      description = ''
        File with a GitHub token allowed to read and write issues of
        `repository`, read with LoadCredential.
      '';
    };

    apiUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://api.github.com";
      description = "GitHub REST API base URL.";
    };

    labels = lib.mkOption {
      type = lib.types.nonEmptyListOf lib.types.str;
      default = [ "alert" ];
      description = ''
        Labels every issue gets. The first one is also how an open issue is
        found again when the state file has no entry for its group.
      '';
    };

    hostLabelPrefix = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "host:";
      description = ''
        If set, an issue whose group has a `host` label also gets the label
        `<prefix><host>` - only if that label exists in the repository.
      '';
    };

    titlePrefix = lib.mkOption {
      type = lib.types.str;
      default = "[alert]";
      description = "Prefix of every issue title.";
    };

    metricPrefix = lib.mkOption {
      type = lib.types.str;
      default = "";
      example = "nixlab_";
      description = "Prefix of the metric names on /metrics (before `alert_issues_`).";
    };

    listenAddress = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Address the receiver listens on.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 9098;
      description = "Port of the webhook (/alerts) and /metrics.";
    };

    alertmanagerUrl = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "http://127.0.0.1:9093";
      description = ''
        Alertmanager's base URL, read for the reconciliation (its
        /api/v2/alerts). null: no reconciliation, an issue whose resolved
        notification is lost stays open.
      '';
    };

    reconcileInterval = lib.mkOption {
      type = lib.types.ints.positive;
      default = 600;
      description = ''
        Seconds between two reconciliation passes. An issue is closed after
        two passes without its group, i.e. between one and two intervals
        after it resolved.
      '';
    };

    groupBy = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "alertname"
        "host"
      ];
      description = ''
        The group_by labels of the route that leads here: the reconciliation
        derives a group's issue title from them, as Alertmanager's
        notifications carry them in groupLabels.
      '';
    };

    webhookUrl = lib.mkOption {
      type = lib.types.str;
      readOnly = true;
      default = "http://${cfg.listenAddress}:${toString cfg.port}/alerts";
      description = "URL for Alertmanager's webhook_config.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services.alertmanager-github-issues = {
      description = "Alertmanager webhook receiver for GitHub issues";
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      serviceConfig = {
        ExecStart = lib.escapeShellArgs (
          [
            (lib.getExe pkgs.python3)
            "-I"
            (receiver "alertmanager-github-issues.py")
            "--listen"
            "${cfg.listenAddress}:${toString cfg.port}"
            "--api"
            cfg.apiUrl
            "--repository"
            cfg.repository
            "--token-file"
            "/run/credentials/alertmanager-github-issues.service/github-token"
            "--state-file"
            "/var/lib/alertmanager-github-issues/issues.json"
            "--title-prefix"
            cfg.titlePrefix
            "--metric-prefix"
            cfg.metricPrefix
          ]
          ++ lib.optionals (cfg.alertmanagerUrl != null) [
            "--alertmanager-api"
            cfg.alertmanagerUrl
            "--reconcile-interval"
            (toString cfg.reconcileInterval)
            "--group-by"
            (lib.concatStringsSep "," cfg.groupBy)
          ]
          ++ lib.optionals (cfg.hostLabelPrefix != null) [
            "--host-label-prefix"
            cfg.hostLabelPrefix
          ]
          ++ lib.concatMap (l: [
            "--label"
            l
          ]) cfg.labels
        );
        LoadCredential = [ "github-token:${cfg.tokenFile}" ];
        DynamicUser = true;
        StateDirectory = "alertmanager-github-issues";
        Restart = "on-failure";
        RestartSec = "10s";
      };
    };
  };
}
