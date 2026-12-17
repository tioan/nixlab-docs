# Build for aarch64-linux

The lab has no ARM server. Builds for `aarch64-linux` – a package for an ARM board, `nixpkgs-review` on aarch64, an image – run in a NixOS VM on **zorlock**: nix-darwin's Linux builder (`nix.linux-builder`) in its VZ variant `darwin.linux-builder-vz`: native aarch64 on Apple's Virtualization.framework, 6 cores, 8 GiB RAM (admin/nixlab#793). Chosen on 2026-12-02 over buying hardware: a Raspberry Pi or an RK3588 board is an order of magnitude slower than the M6.

## Build { #build }

From gusto, in a real terminal (SSH to zorlock with the YubiKey):

```bash
nix build --eval-store auto --store ssh-ng://zorlock <installable>
```

for example `nixpkgs#legacyPackages.aarch64-linux.hello`. The flake is evaluated on gusto, the build runs on zorlock: its nix-daemon hands every `aarch64-linux` derivation to the VM. That works as an ordinary, untrusted client – nothing in `trusted-users` changes. The result stays in zorlock's store; `nix copy --from ssh-ng://zorlock <path>` fetches it if it is needed on gusto.

Large `nixpkgs-review` runs still belong on gusto, not zorlock: their results would fill the disk Ollama and paperless-gpt need.

## The VM runs only while it is used { #on-demand }

Ollama needs most of zorlock's 32 GB and evicts models when free RAM runs low. So the VM is not running all the time – nixpkgs' VZ builder does this by itself, without a lab module:

- **Start:** `vzvm`, the small launchd service that runs the VM, listens on `127.0.0.1:31022`, where the nix-daemon connects to `linux-builder`. The first connection boots the guest and is held until its sshd answers, about 12 seconds.
- **Stop:** after 15 minutes without a connection `vzvm` powers the guest off (`virtualisation.vz.idleTimeout`; nixpkgs' default is 10 minutes). The next build boots it again.
- **Disk:** ephemeral – wiped when the launchd job starts (switch, reboot, `just builder-down`), not between on-demand boots; in between, the guest's own garbage collection keeps it in bounds.

`vzvm` logs to the unified log (subsystem `systems.applicative.vzvm`: `incoming connection; booting guest`, `no connections for 900s; stopping guest`). The guest system is the one cache.nixos.org has built; cores, memory, disk size and the idle time are read only on the host. Rosetta stays on (the default): turning it off would change the guest, and the VM refuses to start without Rosetta on zorlock.

Until 2026-12 this was QEMU plus a socket-activation proxy of the lab's own (`modules/darwin/linux-builder-on-demand.nix`); the same idea as an option for nix-darwin (nix-darwin/nix-darwin#1922) was closed in favour of the VZ builder.

| Recipe | What it does |
| --- | --- |
| `just builder-status` | Whether `vzvm` runs, its pid, and its last events (guest booting or stopping) |
| `just builder-up` | Boot the VM ahead of a batch of builds (counts as activity) |
| `just builder-down` | Stop the VM now instead of after 15 minutes (wipes the disk) |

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

Next: [NixOS & OpenTofu](../explanation/nixos-opentofu.md).
