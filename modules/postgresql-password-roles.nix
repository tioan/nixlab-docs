# PostgreSQL roles that log in with a password over loopback TCP, the
# password from sops. For apps that cannot use the unix socket with peer
# auth: the Java apps on grammi (their JDBC driver cannot speak to the
# socket), the containers on ursalia. Used by hosts/grammi/postgresql.nix,
# hosts/ursalia/bambuddy.nix and hosts/ursalia/healthlog.nix; test:
# tests/postgresql-password-roles.nix.
{ config, lib, ... }:
{
  options.lab.postgresqlPasswordRoles = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    default = { };
    example.app = "app_db_password";
    description = ''
      Roles that log in with a password over loopback TCP, and the name of the
      sops secret each password comes from. <role>-db-password.service sets
      it; the app's unit requires and follows that unit. The role itself comes
      from services.postgresql.ensureUsers.
    '';
  };

  # PostgreSQL knows the role from ensureUsers but not its password
  # (pg_hba's default `host ... 127.0.0.1/32 md5`; enableTCPIP stays false,
  # which still listens on localhost). Run as the postgres user over the
  # socket, on every boot and when the secret's file changes.
  #
  # The password never is an argument of a process: psql itself reads it, in
  # \set's backquotes, and :'pw' quotes it as a literal, so any character
  # will do. `psql -v pw="$(cat …)"`, as ursalia did it until 2026-12-23,
  # put it into psql's argv, readable in /proc by every user of the host
  # (admin/nixlab#1729).
  #
  # Nor does it reach the journal when the ALTER ROLE fails: by default the
  # server logs a failed statement in full (log_min_error_statement), and
  # psql may quote it in its own error message (VERBOSITY). Without the role
  # the archive's password got there that way (admin/nixlab#879).
  config.systemd.services = lib.mapAttrs' (
    role: secret:
    lib.nameValuePair "${role}-db-password" {
      description = "Set the password of the PostgreSQL role ${role} from sops";
      wantedBy = [ "multi-user.target" ];
      requires = [ "postgresql.target" ];
      after = [ "postgresql.target" ];
      restartTriggers = [ config.sops.secrets.${secret}.sopsFile ];
      path = [ config.services.postgresql.package ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = "postgres";
        LoadCredential = "password:${config.sops.secrets.${secret}.path}";
      };
      # An empty password would only clear the role's, without an error.
      script = ''
        if [ ! -s "$CREDENTIALS_DIRECTORY/password" ]; then
          echo "the secret ${secret} is empty" >&2
          exit 1
        fi
        psql --no-psqlrc --set=ON_ERROR_STOP=1 --dbname postgres <<'SQL'
        \set VERBOSITY terse
        SET log_min_error_statement = panic;
        SET log_statement = 'none';
        SET log_min_duration_statement = -1;
        \set pw `cat "$CREDENTIALS_DIRECTORY/password"`
        ALTER ROLE "${role}" WITH LOGIN PASSWORD :'pw';
        SQL
      '';
    }
  ) config.lab.postgresqlPasswordRoles;
}
