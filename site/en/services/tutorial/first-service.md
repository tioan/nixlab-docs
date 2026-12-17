# Tutorial 3: Publish the first service, mesh only

A service on a host is a NixOS module in the host's directory. This one is a small web page, and it is meant for the lab's own devices only: its port is open on the mesh interface and nowhere else.

## The service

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

`default.nix` imports it:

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

## Deploy and try it

From `admin`, which is in the mesh:

```bash title="admin"
git add hosts/demo
nixos-rebuild switch --flake .#demo --target-host root@demo
curl -fsS http://demo:8080/
git commit -qm "demo: hello service, mesh only"
```

On `demo`, the service listens on all addresses, but the firewall lets port 8080 in on `eth1` only:

```bash title="demo"
ss -ltn | grep ':8080'
iptables -S nixos-fw | grep 'dport 8080'
```

!!! note "Replayed in the test"
    The test network (`eth1`) stands in for the NetBird mesh. In nixlab the mesh interface is `nb-mesh`, and which device may reach which port is also a NetBird policy (`terraform/netbird`, see [Network](../../network/explanation/network.md)). Where a service belongs and how it gets a name: [Publish a new service](../how-to/new-service.md).

Next: [Tutorial 4: Put the service behind SSO and the proxy](../../network/tutorial/sso-proxy.md).
