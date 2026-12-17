# Tutorial 4: Den Dienst hinter SSO und Proxy stellen

Der Dienst aus Tutorial 3 ist nur fürs Mesh. Um ihn von außen zu erreichen, bekommt er einen öffentlichen Eingang: einen Reverse Proxy auf Port 80, der nach einer Anmeldung fragt, bevor er eine Anfrage weitergibt. Der Dienst selbst bleibt, wo er ist, auf Port 8080, nur im Mesh.

## Der Proxy

```nix title="lab/hosts/demo/proxy.nix"
# The public entrance: nginx on port 80 in front of the service, with a login.
{
  services.nginx.virtualHosts."demo.lab.example" = {
    default = true;
    listen = [
      {
        addr = "0.0.0.0";
        port = 80;
      }
    ];
    basicAuth.tutor = "practice-password";
    locations."/".proxyPass = "http://127.0.0.1:8080";
  };
  networking.firewall.allowedTCPPorts = [ 80 ];
}
```

```nix title="lab/hosts/demo/default.nix"
# demo: the first host of the practice lab.
{
  imports = [
    ./hardware-configuration.nix
    ./hello.nix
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
git commit -qm "demo: public entrance with a login"
```

## Ausprobieren

Ohne Anmeldung antwortet der Proxy mit 401, mit Anmeldung gibt er die Anfrage an den Dienst weiter:

```bash title="admin"
test "$(curl -s -o /dev/null -w '%{http_code}' http://demo/)" = 401
curl -fsS -u tutor:practice-password http://demo/
```

!!! note "Im Test nachgestellt"
    Der Test hat kein Pocket ID, deshalb steht ein Passwort (HTTP Basic Auth) für die Anmeldung, und es liegt im Klartext im Repository, was Tutorial 5 behebt. In nixlab ist der öffentliche Eingang der Reverse Proxy von NetBird auf grammi: Ein Dienst auf grammi bekommt einen Eintrag in `hosts/grammi/proxy-services.json` mit den Pocket-ID-Gruppen, die ihn nutzen dürfen, ein Dienst auf einem anderen Host eine Ressource in `terraform/netbird/reverse-proxy.tf`, und der Proxy schickt alle anderen zur Anmeldeseite von NetBird, die über Pocket ID anmeldet ([Neuen Dienst veröffentlichen](../../services/how-to/new-service.md), [Zugriff](../explanation/access.md)).

Weiter mit: [Tutorial 5: Ein Secret anlegen und rotieren](../../secrets/tutorial/first-secret.md).
