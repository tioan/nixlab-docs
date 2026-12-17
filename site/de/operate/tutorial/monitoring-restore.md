# Tutorial 6: Monitoring, Backup und Restore-Test

Das letzte Tutorial macht `demo` betriebsfähig: Der Host liefert Metriken, sichert seine Daten jede Nacht, und ein Restore beweist das Backup.

## Metriken und Backup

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

Das Passwort des Backups ist ein weiteres Secret in der Datei von `demo`:

```bash title="admin"
sops set hosts/demo/secrets.yaml '["restic"]' "\"$(openssl rand -hex 24)\""
git add hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
git commit -qm "demo: metrics and backup"
```

## Metriken

Der Node Exporter antwortet im Mesh:

```bash title="admin"
curl -fsS http://demo:9100/metrics | grep '^node_boot_time_seconds'
```

!!! note "Im Test nachgestellt"
    Im Test sammelt niemand die Metriken ein. In nixlab schickt vmagent auf jedem Host seine Metriken über das Mesh an VictoriaMetrics auf grammi (über vmauth, nur schreibend), Grafana zeigt die Werte, und Alerts werden zu GitHub-Issues ([Monitoring](../explanation/monitoring.md)).

## Sichern

Ein paar Daten, ein Backup von Hand statt in der Nacht, und der Snapshot, der dabei entstand:

```bash title="demo"
mkdir -p /var/lib/demo-data
echo "keep me" > /var/lib/demo-data/note.txt
systemctl start restic-backups-local.service
restic-local snapshots
```

`restic-local` ist der Wrapper, den NixOS für das Backup `local` anlegt: restic mit seinem Repository und Passwort.

## Wiederherstellen

Ein Backup zählt erst, wenn ein Restore geklappt hat. Die Datei verlieren und zurückholen:

```bash title="demo"
rm /var/lib/demo-data/note.txt
restic-local restore latest --target /
cat /var/lib/demo-data/note.txt
```

!!! note "Im Test nachgestellt"
    Das Repository ist ein Verzeichnis auf `demo` selbst, was kein echtes Backup sein sollte. In nixlab schreibt restic nach Garage S3 auf aldrin, und `just restore-test <host>` holt einen ganzen Host (heute grammi, zummi oder sunni) daraus in eine Wegwerf-VM zurück und misst, wie lange das dauert ([Restore testen](../how-to/restore-test.md)).

Damit endet der Lernpfad. Wie es weitergeht: die Abschnitte **Machen** und **Verstehen** jedes Themas, angefangen bei [Deployment & Betrieb](../explanation/deployment.md).
