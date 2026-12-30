# A new services.postgresql.ensureDatabases / ensureUsers entry takes effect on
# a switch, without a manual restart (admin/nixlab#2003, finding 2). Test:
# tests/postgresql-ensure.nix.
#
# Why nixpkgs' own way fails. postgresql-setup.service (a oneshot that runs
# the ensure SQL) changes with every new entry, so a switch stops it and
# starts it again. The stop job waits for everything bound to
# postgresql.target to stop first (Paperless takes seconds). If anything
# starts a unit that requires postgresql.target or postgresql-setup in that
# time (on ursalia paperless-groups.timer, every minute), that start job
# replaces the waiting stop job. postgresql-setup then stays active, the
# later start does nothing, and switch-to-configuration does not report the
# cancelled job: the database is missing and the app's *-dbsetup unit fails
# with `database does not exist` (miniflux, 2026-12-18).
#
# The fix: postgresql-setup is left alone on a switch, and a unit of our own
# runs the same script. stopIfChanged = false makes the change one restart
# job, which a concurrent start cannot cancel, and switch-to-configuration
# finishes the restarts before it starts new units, so the database exists
# before an app's *-dbsetup unit runs.
#
# What a switch restarts after this, when an ensure entry changes:
# postgresql-ensure.service only. postgresql.service, postgresql.target,
# postgresql-setup.service and everything bound to them keep running.
# Because postgresql-setup is no longer restarted on a switch, a change to
# anything else in it (on ursalia Immich's ExecStartPost with the pgvectors
# SQL) would wait for the next boot; the new unit takes over the whole
# serviceConfig, ExecStartPost included, so it runs there instead.
{ config, lib, ... }:
let
  setup = config.systemd.services.postgresql-setup;
in
{
  config = lib.mkIf config.services.postgresql.enable {
    systemd.services.postgresql-setup.restartIfChanged = false;

    systemd.services.postgresql-ensure = {
      description = "PostgreSQL ensureDatabases and ensureUsers, re-run on a switch";
      wantedBy = [ "multi-user.target" ];
      requires = [ "postgresql.service" ];
      after = [
        "postgresql.service"
        "postgresql-setup.service"
      ];
      stopIfChanged = false;
      inherit (setup) script path;
      # PATH is generated from `path`, so it is not taken over.
      environment = removeAttrs setup.environment [ "PATH" ] // {
        PGPORT = toString config.services.postgresql.settings.port;
      };
      # Only what is not generated from the options above (After=, Requires=).
      unitConfig = lib.filterAttrs (n: _: n == "RequiresMountsFor") setup.unitConfig;
      # ExecStart is generated from `script`, so it is not taken over.
      serviceConfig = removeAttrs setup.serviceConfig [ "ExecStart" ] // {
        Type = "oneshot";
        RemainAfterExit = true;
        User = "postgres";
        Group = "postgres";
      };
    };
  };
}
