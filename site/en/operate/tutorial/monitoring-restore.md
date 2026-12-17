# Tutorial 6: Monitoring, backup and restore test

The last tutorial makes `demo` something one can run: it reports metrics, backs its data up every night, and the backup is proven by a restore.

## Metrics and backup

```nix title="lab/hosts/demo/monitoring.nix"
# Host metrics for the monitoring, mesh only.
{
  services.prometheus.exporters.node.enable = true;
  networking.firewall.interfaces.eth1.allowedTCPPorts = [ 9100 ];
}
```

```nix title="lab/hosts/demo/backup.nix"
# A nightly restic backup of demo's data, its password a sops secret.
{ config, ... }:
{
  sops.secrets.restic.sopsFile = ./secrets.yaml;
  services.restic.backups.local = {
    repository = "/var/backup/restic";
    passwordFile = config.sops.secrets.restic.path;
    paths = [ "/var/lib/demo-data" ];
    initialize = true;
    timerConfig.OnCalendar = "daily";
  };
}
```

```nix title="lab/hosts/demo/default.nix"
# demo: the first host of the practice lab.
{
  imports = [
    ./hardware-configuration.nix
    ./backup.nix
    ./hello.nix
    ./keys.nix
    ./monitoring.nix
    ./proxy.nix
  ];
  networking.hostName = "demo";
  environment.etc."lab-release".text = "demo, deployed from the practice lab\n";
  system.stateVersion = "26.11";
}
```

The backup's password is one more secret in demo's file:

```bash title="admin"
sops set hosts/demo/secrets.yaml '["restic"]' "\"$(openssl rand -hex 24)\""
git add hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
git commit -qm "demo: metrics and backup"
```

## Metrics

The node exporter answers on the mesh:

```bash title="admin"
curl -fsS http://demo:9100/metrics | grep '^node_boot_time_seconds'
```

!!! note "Replayed in the test"
    Nothing collects the metrics in the test. In nixlab vmagent on every host sends its metrics over the mesh to VictoriaMetrics on grammi (through vmauth, write only), Grafana shows them and alerts become GitHub issues ([Monitoring](../explanation/monitoring.md)).

## Back up

Some data, a backup run by hand instead of waiting for the night, and the snapshot it made:

```bash title="demo"
mkdir -p /var/lib/demo-data
echo "keep me" > /var/lib/demo-data/note.txt
systemctl start restic-backups-local.service
restic-local snapshots
```

`restic-local` is the wrapper NixOS makes for the backup `local`: restic with its repository and password.

## Restore

A backup counts only once a restore worked. Lose the file and get it back:

```bash title="demo"
rm /var/lib/demo-data/note.txt
restic-local restore latest --target /
cat /var/lib/demo-data/note.txt
```

!!! note "Replayed in the test"
    The repository is a directory on `demo` itself, which no real backup should be. In nixlab restic writes to Garage S3 on aldrin, and `just restore-test <host>` brings a whole host (today grammi, zummi or sunni) back from it into a throwaway VM and measures how long that takes ([Test a restore](../how-to/restore-test.md)).

That is the end of the learning path. Where to go from here: the **Do** and **Understand** sections of each topic, starting with [Deployment & operations](../explanation/deployment.md).
