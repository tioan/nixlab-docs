# Tutorial 5: Create and rotate a secret

The password from tutorial 4 sits in the repository in plain text, and through it in the world-readable nix store. Secrets in the lab are files encrypted with [sops](https://github.com/getsops/sops) to age keys: one for the admin, one for each host that needs the secret. The repository only ever holds the encrypted file; the host decrypts it at activation, into `/run/secrets/`.

## Two keys

The admin's key decrypts and edits every file:

```bash title="admin"
mkdir -p ~/.config/sops/age
age-keygen -pq -o ~/.config/sops/age/keys.txt
age-keygen -y ~/.config/sops/age/keys.txt
```

!!! note "Replayed in the test"
    In nixlab the admin key is the recovery key `admin-pq`, kept in 1Password and on paper, not as a file on gusto: gusto cannot read host secrets, and `just secrets <host>` edits them on the host and fetches the result back ([Secrets](../explanation/secrets.md)). The test keeps a plain key file where sops looks for one, so `admin` can do both sides.

The host makes its own key the first time it activates with `services.sopsAgePq` (`modules/sops-age-pq.nix`, the same module as in nixlab):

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

The last command prints demo's public key, `age1pq1…`.

## The encrypted file

`.sops.yaml` says which keys a file is encrypted to. Then write the password hash and encrypt it in place:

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

The file now holds `ENC[…]` values and the recipients; only the admin and `demo` can read it. The proxy reads the login from the secret instead of the repository:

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

On `demo` the secret is a file only `nginx` can read:

```bash title="demo"
ls -l /run/secrets/htpasswd
```

## Rotate it

Change the value with sops and deploy again; the old password stops working:

```bash title="admin"
sops set hosts/demo/secrets.yaml '["htpasswd"]' "\"tutor:$(openssl passwd -apr1 second-password)\""
nixos-rebuild switch --flake .#demo --target-host root@demo
test "$(curl -s -o /dev/null -w '%{http_code}' -u tutor:first-password http://demo/)" = 401
curl -fsS -u tutor:second-password http://demo/
git commit -qam "demo: rotate the login's password"
```

In nixlab the same steps are `just secrets <host>` (edit a host's secrets) and [Rotate keys](../how-to/key-rotation.md) for the keys themselves; where secrets go: [Add secrets](../how-to/secrets.md).

Next: [Tutorial 6: Monitoring, backup and restore test](../../operate/tutorial/monitoring-restore.md).
