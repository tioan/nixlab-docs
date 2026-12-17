# Collation version of every PostgreSQL database, as a metric (#1099).
#
# PostgreSQL records the glibc version a database's text indexes were sorted
# with. After a glibc bump (NixOS 26.11: 2.42 -> 2.44) it only warns on
# connect, while the indexes may be inconsistent. The alert
# PostgresCollationMismatch (hosts/grammi/alerting/hosts-services.nix) reads
# this. The fix stays manual: rebuild the affected indexes, then
# ALTER DATABASE ... REFRESH COLLATION VERSION.
#
# Active on every host that runs PostgreSQL.
{ config, lib, ... }:
let
  job = "postgres-collation";
  # The user services.stateMetrics creates for the job; peer auth needs a
  # role of the same name. pg_database is readable without any GRANT.
  role = "state-${job}";
  metric = "${config.services.textfileMetrics.metricPrefix}postgresql_collation_mismatch";
in
{
  imports = [ ./textfile-metrics-lab.nix ];

  config = lib.mkIf config.services.postgresql.enable {
    services.postgresql.ensureUsers = [ { name = role; } ];

    systemd.services."state-metrics-${job}".after = [ "postgresql.target" ];

    services.stateMetrics.jobs.${job} = {
      description = "PostgreSQL collation versions";
      # Databases without a recorded version (template0, C locale) have
      # nothing that could go stale.
      script = ''
        echo "# HELP ${metric} 1 if the database was created with another collation version than the system provides."
        echo "# TYPE ${metric} gauge"
        pgQuery postgres "
          SELECT format('${metric}{datname=\"%s\"} %s', datname,
                        (datcollversion <> pg_database_collation_actual_version(oid))::int)
          FROM pg_database
          WHERE datcollversion IS NOT NULL
          ORDER BY datname"
      '';
    };
  };
}
