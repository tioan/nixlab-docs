# Tutorial 5: Ein Secret anlegen und rotieren

Das Passwort aus Tutorial 4 liegt im Klartext im Repository und damit auch im für alle lesbaren Nix-Store. Secrets im Lab sind Dateien, die mit [sops](https://github.com/getsops/sops) für age-Schlüssel verschlüsselt sind: einen für den Admin, einen für jeden Host, der das Secret braucht. Das Repository enthält immer nur die verschlüsselte Datei; der Host entschlüsselt sie bei der Aktivierung nach `/run/secrets/`.

## Zwei Schlüssel

Der Schlüssel des Admins entschlüsselt und bearbeitet jede Datei:

```bash title="admin"
mkdir -p ~/.config/sops/age
age-keygen -pq -o ~/.config/sops/age/keys.txt
age-keygen -y ~/.config/sops/age/keys.txt
```

!!! note "Im Test nachgestellt"
    In nixlab ist der Admin-Schlüssel der Wiederherstellungsschlüssel `admin-pq`, aufbewahrt in 1Password und auf Papier, nicht als Datei auf gusto: gusto kann Host-Secrets nicht lesen, und `just secrets <host>` bearbeitet sie auf dem Host und holt das Ergebnis zurück ([Secrets](../explanation/secrets.md)). Der Test legt eine einfache Schlüsseldatei dorthin, wo sops danach sucht, damit `admin` beide Seiten übernehmen kann.

Der Host erzeugt seinen eigenen Schlüssel bei der ersten Aktivierung mit `services.sopsAgePq` (`modules/sops-age-pq.nix`, dasselbe Modul wie in nixlab):

```nix title="lab/hosts/demo/keys.nix"
# demo's own post-quantum age key, made on demo at activation; sops-nix
# decrypts demo's secrets with it.
{
  services.sopsAgePq.enable = true;
  sops.useSystemdActivation = true;
  sops.age.sshKeyPaths = [ ];
}
```

```nix title="lab/hosts/demo/default.nix"
# demo: the first host of the practice lab.
{
  imports = [
    ./hardware-configuration.nix
    ./hello.nix
    ./keys.nix
    ./proxy.nix
  ];
  networking.hostName = "demo";
  environment.etc."lab-release".text = "demo, deployed from the practice lab\n";
  system.stateVersion = "26.11";
}
```

```bash title="admin"
git add hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
ssh root@demo cat /var/lib/sops-nix/key.txt.pub
```

Der letzte Befehl gibt den öffentlichen Schlüssel von `demo` aus, `age1pq1…`.

## Die verschlüsselte Datei

`.sops.yaml` sagt, für welche Schlüssel eine Datei verschlüsselt wird. Dann den Passwort-Hash schreiben und an Ort und Stelle verschlüsseln:

```bash title="admin"
admin_key=$(age-keygen -y ~/.config/sops/age/keys.txt)
demo_key=$(ssh root@demo cat /var/lib/sops-nix/key.txt.pub)
cat > .sops.yaml <<EOF
creation_rules:
  - path_regex: hosts/demo/secrets\.yaml$
    age: $admin_key,$demo_key
EOF
printf 'htpasswd: "tutor:%s"\n' "$(openssl passwd -apr1 first-password)" > hosts/demo/secrets.yaml
sops encrypt -i hosts/demo/secrets.yaml
grep -c ENC hosts/demo/secrets.yaml
sops decrypt --extract '["htpasswd"]' hosts/demo/secrets.yaml
```

Die Datei enthält jetzt `ENC[…]`-Werte und die Empfänger; nur der Admin und `demo` können sie lesen. Der Proxy liest die Anmeldung aus dem Secret statt aus dem Repository:

```nix title="lab/hosts/demo/proxy.nix"
# The public entrance: nginx on port 80 in front of the service, with a login.
{ config, ... }:
{
  sops.secrets.htpasswd = {
    sopsFile = ./secrets.yaml;
    owner = "nginx";
  };
  services.nginx.virtualHosts."demo.lab.example" = {
    default = true;
    listen = [
      {
        addr = "0.0.0.0";
        port = 80;
      }
    ];
    basicAuthFile = config.sops.secrets.htpasswd.path;
    locations."/".proxyPass = "http://127.0.0.1:8080";
  };
  networking.firewall.allowedTCPPorts = [ 80 ];
}
```

```bash title="admin"
git add .sops.yaml hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
test "$(curl -s -o /dev/null -w '%{http_code}' -u tutor:practice-password http://demo/)" = 401
curl -fsS -u tutor:first-password http://demo/
git commit -qm "demo: the login's password as a sops secret"
```

Auf `demo` ist das Secret eine Datei, die nur `nginx` lesen kann:

```bash title="demo"
ls -l /run/secrets/htpasswd
```

## Rotieren

Den Wert mit sops ändern und erneut deployen; das alte Passwort gilt nicht mehr:

```bash title="admin"
sops set hosts/demo/secrets.yaml '["htpasswd"]' "\"tutor:$(openssl passwd -apr1 second-password)\""
nixos-rebuild switch --flake .#demo --target-host root@demo
test "$(curl -s -o /dev/null -w '%{http_code}' -u tutor:first-password http://demo/)" = 401
curl -fsS -u tutor:second-password http://demo/
git commit -qam "demo: rotate the login's password"
```

In nixlab sind dieselben Schritte `just secrets <host>` (die Secrets eines Hosts bearbeiten) und [Schlüssel rotieren](../how-to/key-rotation.md) für die Schlüssel selbst; wohin Secrets gehören: [Secrets eintragen](../how-to/secrets.md).

Weiter mit: [Tutorial 6: Monitoring, Backup und Restore-Test](../../operate/tutorial/monitoring-restore.md).
