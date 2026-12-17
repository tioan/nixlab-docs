# Tutorial 3: Den ersten Dienst nur im Mesh veröffentlichen

Ein Dienst auf einem Host ist ein NixOS-Modul im Verzeichnis des Hosts. Dieser hier ist eine kleine Webseite, und er ist nur für die eigenen Geräte des Labs gedacht: Sein Port ist auf der Mesh-Schnittstelle offen und sonst nirgends.

## Der Dienst

```nix title="lab/hosts/demo/hello.nix"
# A small web service, reachable only from the mesh.
{ pkgs, ... }:
{
  services.nginx = {
    enable = true;
    virtualHosts.hello = {
      listen = [
        {
          addr = "0.0.0.0";
          port = 8080;
        }
      ];
      root = pkgs.writeTextDir "index.html" "hello from demo\n";
    };
  };
  # The port is open on the mesh interface only, not on the public one.
  networking.firewall.interfaces.eth1.allowedTCPPorts = [ 8080 ];
}
```

`default.nix` bindet ihn ein:

```nix title="lab/hosts/demo/default.nix"
# demo: the first host of the practice lab.
{
  imports = [
    ./hardware-configuration.nix
    ./hello.nix
  ];
  networking.hostName = "demo";
  environment.etc."lab-release".text = "demo, deployed from the practice lab\n";
  system.stateVersion = "26.11";
}
```

## Deployen und ausprobieren

Von `admin` aus, das im Mesh ist:

```bash title="admin"
git add hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
curl -fsS http://demo:8080/
git commit -qm "demo: hello service, mesh only"
```

Auf `demo` lauscht der Dienst auf allen Adressen, aber die Firewall lässt Port 8080 nur auf `eth1` herein:

```bash title="demo"
ss -ltn | grep ':8080'
iptables -S nixos-fw | grep 'dport 8080'
```

!!! note "Im Test nachgestellt"
    Das Testnetz (`eth1`) steht für das NetBird-Mesh. In nixlab heißt die Mesh-Schnittstelle `nb-mesh`, und welches Gerät welchen Port erreicht, ist zusätzlich eine NetBird-Policy (`terraform/netbird`, siehe [Netzwerk](../../network/explanation/network.md)). Wohin ein Dienst gehört und wie er einen Namen bekommt: [Neuen Dienst veröffentlichen](../how-to/new-service.md).

Weiter mit: [Tutorial 4: Den Dienst hinter SSO und Proxy stellen](../../network/tutorial/sso-proxy.md).
