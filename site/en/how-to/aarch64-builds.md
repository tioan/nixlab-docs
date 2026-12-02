# Build for aarch64-linux

The lab has no ARM server. Builds for `aarch64-linux` – a package for an ARM board, `nixpkgs-review` on aarch64, an image – run in a NixOS VM on **zorlock**: nix-darwin's Linux builder (`nix.linux-builder`), native aarch64 under QEMU with Apple's hypervisor, 6 cores, 8 GiB RAM (admin/nixlab#793). Chosen on 2026-12-02 over buying hardware: a Raspberry Pi or an RK3588 board is an order of magnitude slower than the M6.

## Build { #build }

From gusto, in a real terminal (SSH to zorlock with the YubiKey):

```bash
nix build --eval-store auto --store ssh-ng://zorlock <installable>
```

for example `nixpkgs#legacyPackages.aarch64-linux.hello`. The flake is evaluated on gusto, the build runs on zorlock: its nix-daemon hands every `aarch64-linux` derivation to the VM. That works as an ordinary, untrusted client – nothing in `trusted-users` changes. The result stays in zorlock's store; `nix copy --from ssh-ng://zorlock <path>` fetches it if it is needed on gusto.

Large `nixpkgs-review` runs still belong on gusto, not zorlock: their results would fill the disk Ollama and paperless-gpt need.

## The VM runs only while it is used { #on-demand }

Ollama needs most of zorlock's 32 GB and evicts models when free RAM runs low, and QEMU keeps guest memory it once touched until the VM stops. So the VM is not running all the time (`modules/darwin/linux-builder-on-demand.nix`):

- **Start:** the nix-daemon connects to `linux-builder` on `127.0.0.1:31022`. A socket-activated launchd job listens there, starts the VM if it is down, waits for the guest's sshd and passes the connection on to QEMU (`127.0.0.1:31023`). The first build after a pause waits for the boot, about 10–30 seconds.
- **Stop:** a watchdog looks every minute; after 15 minutes without a connection to the VM it stops it.
- **Disk:** ephemeral – wiped at every start, so nothing piles up inside the VM.

Both log to `/var/log/linux-builder-on-demand.log` on zorlock (`proxy: starting the VM`, `idle: … stopping the VM`). The guest system is the one cache.nixos.org has built; only QEMU's port forward differs, bound to `127.0.0.1` – nixpkgs' default listens on every interface.

| Recipe | What it does |
| --- | --- |
| `just builder-status` | Whether the VM job runs, its pid, and whether a QEMU process is left |
| `just builder-up` | Start the VM ahead of a batch of builds, through the proxy (counts as activity) |
| `just builder-down` | Stop the VM now instead of after 15 minutes |

The recipes are optional; a build starts the VM by itself.

## Pitfalls { #pitfalls }

**Never test with `--rebuild` or `--check`.** Nix builds check mode on the machine that runs the build and never asks a remote builder – zorlock then answers:

```text
error: Cannot build '…-hello-2.12.3.drv'.
       Reason: platform mismatch
       Required system: 'aarch64-linux'
       Current system: 'aarch64-darwin'
```

Without `--rebuild`, `hello` would only come from the cache and not test the VM either. To test the VM, build something no cache has:

```bash
nix build --eval-store auto --store ssh-ng://zorlock --print-out-paths --impure --expr 'derivation { name = "builder-test-${toString builtins.currentTime}"; system = "aarch64-linux"; builder = "/bin/sh"; args = [ "-c" "echo ok > $out" ]; }'
```

**The warning `ignoring the client-specified setting 'store'`** comes from zorlock's daemon echoing gusto's client settings and is harmless. The same goes for `builders`: it is a restricted setting, so gusto's empty `builders =` does not reach zorlock.

**`--builders` from gusto does not help either** – also restricted for an untrusted client. The VM is used because zorlock's own `/etc/nix/machines` lists it.
