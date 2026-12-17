# Tutorial 4: Put the service behind SSO and the proxy

The service from tutorial 3 is for the mesh only. To reach it from outside, it gets a public entrance: a reverse proxy on port 80 that asks for a login before it passes a request on. The service itself stays where it is, on port 8080, mesh only.

## The proxy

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

## Try it

Without a login the proxy answers 401, with one it passes the request to the service:

```bash title="admin"
test "$(curl -s -o /dev/null -w '%{http_code}' http://demo/)" = 401
curl -fsS -u tutor:practice-password http://demo/
```

!!! note "Replayed in the test"
    The test has no Pocket ID, so a password (HTTP basic auth) stands in for the login, and it sits in the repository in plain text, which tutorial 5 fixes. In nixlab the public entrance is NetBird's reverse proxy on grammi: a service on grammi gets an entry in `hosts/grammi/proxy-services.json` with the Pocket ID groups that may use it, a service on another host a resource in `terraform/netbird/reverse-proxy.tf`, and the proxy sends everyone else to NetBird's login page, which signs in through Pocket ID ([Publish a new service](../../services/how-to/new-service.md), [Access](../explanation/access.md)).

Next: [Tutorial 5: Create and rotate a secret](../../secrets/tutorial/first-secret.md).
