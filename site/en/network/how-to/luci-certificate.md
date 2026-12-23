# Certificate for the LuCI of an OpenWrt device

The LuCI of the OpenWrt devices on the management network (APs, switches) gets a Let's Encrypt certificate from ursalia (nixlab#389). The devices run no ACME client: `hosts/ursalia/luci-cert-push.nix` orders one certificate per device through dns01proxy on grammi and pushes it over SSH. Names are the device names under the lab domain (`ap-dachboden.homelab.example`), answered only by gruffi's dnsmasq; they show up in the CT logs. cubbi is the exception: ursalia reaches it over the mesh, and its name is its NetBird peer name (`cubbi.peer.homelab.example`).

## How it works { #how }

- **Order:** `security.acme.certs.<name>` on ursalia, with lego's `httpreq` provider against `https://acme.homelab.example:8446` (dns01proxy account `luci`, allowed only for the device names). It is ursalia's own ACME account, so its CAA pin already covers the names. The deSEC token of ursalia does not widen: the certificates do not use the `desec` provider.
- **Push:** the textfile writer `luci-cert-push` runs every 6 hours. It compares the certificate ursalia holds with the one the device serves on 443. If they differ, it sends chain and key over SSH to the forced command `/usr/libexec/luci-cert-install` (`openwrt/luci-cert-install.sh`), which writes uhttpd's certificate files (`uhttpd.main.cert` and `.key`, `/etc/uhttpd.crt` and `.key` by default) and restarts uhttpd. A factory reset or a new image is repaired by the next run.
- **The SSH key** is restricted in the device's `authorized_keys` (`restrict,command=...`, `openwrt/ap/gen-files.sh`): it can install a certificate and do nothing else. The device's host key is pinned from the inventory.
- **Access:** gruffi's firewall rules ursalia → device on tcp 22 and 443 (from the same inventory services); for a device with a `mesh` endpoint a NetBird policy instead (cubbi: `ursalia-to-cubbi`). The proxy is reached through the NetBird policy `shelly-runner-acme`, which covers ursalia.
- **Metrics and alerts:** `nixlab_luci_cert_push_synced`, `_push_success`, `_not_after_timestamp_seconds`; alert `LuciCertNotSynced`. The certificate's renewal itself is watched by `CertExpiring`, a silent timer by `TextfileWriterStale`.

## A new device { #new-device }

1. Inventory: a service `luci-<host>-web` with one `lan` endpoint (the name) and `"hosts": ["<host>"]`; the host needs `sshHostKeys` and a fixed IPv4 address. Reached over the mesh: a `mesh` endpoint with the peer name instead, no fixed address, a NetBird policy ursalia → device on 22 and 443; `just gruffi-dns-apply` and gruffi's rules do not apply then.
2. `just desec-names` (the name goes to grammi's token), `just desec-apply`, `just dns-gen` (the CAA pin), `just dns-push`, `just gruffi-dns-apply` (the A record).
3. Deploy grammi (account allow list), gruffi (firewall rules), ursalia.
4. The device needs the installer and the runner's public key: a new image (for the access points and cubbi: `openwrt/ap/gen-files.sh` and `openwrt/cubbi/gen-files.sh` install `/usr/libexec/luci-cert-install` and the `authorized_keys` line; `openwrt/gs1900-8hp/gen-files.sh` does not, so switches need the manual way for now), or by hand: copy `openwrt/luci-cert-install.sh` to `/usr/libexec/luci-cert-install` (mode 755) and add `restrict,command="/usr/libexec/luci-cert-install" <contents of hosts/ursalia/luci-cert-push.pub>` to `/root/.ssh/authorized_keys`.
5. Check: `systemctl start luci-cert-push` on ursalia, then `curl -sv https://<name>/` verifies, and `nixlab_luci_cert_push_synced` is 1.

## First setup { #setup }

`just luci-cert-push-setup` mints the proxy password and the SSH key and writes `hosts/ursalia/luci-cert-push.yaml`, `hosts/ursalia/luci-cert-push.pub` and `hosts/grammi/dns01proxy-luci.yaml`. Until the first file exists, the ursalia module does nothing. Then: deploy grammi (the account), `just dns-gen` and `just dns-push` (the CAA pin comes first), deploy ursalia.

Next: [Network](../explanation/network.md).
