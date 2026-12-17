# Test a branch on a host before merging

A topic is deployed from its worktree to a host and merged into main only once it works there. Without precautions that lasts until 04:00: the nightly upgrade builds `/etc/nixos` – that is, main – and quietly switches the host back. A `just deploy` from another topic does the same. `just try` therefore sets a **hold** on the host that every way back to main honours ([`hold.nix`](https://github.com/tioan/nixos-git-deploy/blob/v0.1.0/modules/hold.nix) from the input [git-deploy](https://github.com/tioan/nixos-git-deploy)).

## Flow { #flow }

From the topic's worktree, in a real terminal – the recipes need SSH and do not work via `!` in the Claude app:

```bash
cd .worktrees/<topic>
git rebase origin/main
just try ursalia
```

`just try <host>`:

1. refuses with uncommitted changes (the hold names a commit), on main, or when the branch is not based on the current `origin/main` – otherwise the test would roll back what others merged meanwhile;
2. refuses when **another** branch already holds the host (the same branch may deploy again);
3. builds on ursalia and switches like `just deploy-push`;
4. writes `/etc/nixos-hold` on the host: branch, commit, time, from where.

If it works, merge and deploy:

```bash
git switch main && git merge --ff-only <topic> && git push
just deploy ursalia
```

`just deploy` (`rebuild`, to be exact) sees that the held commit is now in `/etc/nixos`, lifts the hold and builds as usual.

If it does not: back to main with

```bash
just release ursalia
just deploy ursalia
```

## With automatic rollback: `just try-confirm` { #confirm }

For changes that can cut the host off – network, NetBird, SSH, firewall – there is a variant with a dead-man switch:

```bash
just try-confirm ursalia        # 5 minutes to confirm
just try-confirm ursalia 10     # 10 minutes
```

1. Same checks and build as `just try`, but nothing is switched by nixos-rebuild.
2. On the host, a timer is armed first: after the deadline it switches back to the generation that is running now.
3. Then the branch is activated with `switch-to-configuration test`, as a unit of its own on the host – the activation survives a dropped SSH session. `test` leaves the boot default alone: a reboot or a hang also ends up in the old generation.
4. The workstation waits until it reaches the host over the mesh again and the activation has finished, and asks **Keep it? [y/N]**.
5. Only `y` stops the timer, sets the system profile and boot entry and writes the hold as `just try` does. Anything else – `n`, no answer, no connection – and the host rolls itself back at the deadline (`n` does it right away).

When the host answers under a different name afterwards (a rename), `via` names the address to deploy to; the confirmation always goes to `<host>.peer.homelab.example`. That was the case at ursalia's cut-over (2026-10-29), when the NUC still answered as ursalia-next:

```bash
just try-confirm ursalia 10 root@ursalia-next.peer.homelab.example   # or via=root@…
```

### While the confirmation is open { #confirm-guard }

There is no hold until the confirmation, but the armed rollback protects the try ([`confirm-guard.sh`](https://github.com/tioan/nixlab-docs/blob/main/modules/confirm-guard.sh)). While `nixos-confirm-rollback.timer` is active on the host:

- `just sync`, `rebuild`, `deploy`, `check`, `try` and `deploy-push` refuse and print when the rollback fires. Answer the open `try-confirm` or wait for the rollback.
- The nightly `nixos-upgrade` and ursalia's push to cuckoosegg skip their run.

Before this, a `just deploy` of main replaced an unconfirmed try without a word, and the rollback stayed armed. The guard looks when a command starts: a try armed while a deploy is already building is not seen. `nixos-rebuild` by hand on the host is not covered either.

### Back by reboot: `rollback=reboot` { #confirm-reboot }

After a change of the network stack, switching back can leave state of both generations behind – addresses, routes, links the new manager created. For that there is a second way back ([#664](https://github.com/admin/nixlab/issues/664)):

```bash
just try-confirm tummi 10 rollback=reboot
```

When the deadline passes (or the answer is `n`), the host reboots instead of switching back. As with switching back, the reboot waits for an activation that is still running. It only lands in the old generation because the activation with `switch-to-configuration test` leaves the boot default alone. So before arming, the host checks where a reboot would lead and refuses unless it is the running generation:

- `/nix/var/nix/profiles/system` must be the running generation (otherwise there was a `boot` or `switch` since).
- systemd-boot and lanzaboote (aldrin, grammi, tummi, ursalia): the default entry according to `bootctl list` – one-shot entry and `bootctl set-default` included – must have `init=<running generation>/init`.
- GRUB (zummi): `grub.cfg` boots entry 0, `grubenv` has no `next_entry` (`grub-reboot`), and the first entry has `init=<running generation>/init`.
- Any other boot loader: refused.

It does not check that the reboot gets through without a person: the NUCs unlock via TPM, the VMs have no LUKS. After `y` it is the same as in the default mode – timer off, system profile and boot entry set, hold written. It does not confirm once the host is already shutting down.

For a change of the network stack, use `rollback=reboot`: the default mode is not enough. Rehearsed on tummi (dhcpcd → networkd, [#664](https://github.com/admin/nixlab/issues/664), 2026-11-27), switching back twice left networkd state behind, and rebooting twice started clean:

- Once, systemd started `systemd-networkd` again from its socket right after the switch had stopped it, from a unit that no longer existed. That networkd runs without any `.network` file and with the default `networkd.conf`, which would also manage NetBird's routes and rules.
- Both times the unplugged cable port stayed up with a link-local address until the next boot.

If such a try ended with the default mode by mistake, a plain reboot cleans up.

The answer is what proves a person reached the host after the change, so `try-confirm` refuses to start without a terminal on stdin – a piped `y` would confirm blind. Before the activation and again before confirming, it checks that the rollback timer is armed; if the new generation runs without it, it stops with a loud error and the command to go back by hand ([#368](https://github.com/admin/nixlab/issues/368)). The host side is tested in VMs, the reboot mode with a real boot loader (systemd-boot and GRUB): `just test-vm try-confirm`.

The pattern – apply, check from outside, keep only when confirmed within a deadline, revert otherwise – comes from snowball (BBBSnowball): [`firewall-update.sh`](https://github.com/BBBSnowball/nixcfg/blob/35264a74189686e8ce0231b4752f85225d0c9e00/hosts/sonline0/firewall-update.sh) does it for iptables rules; `try-confirm` does it for a whole NixOS generation.

### Second net: the watchdog { #confirm-watchdog }

The timer only fires at the deadline. When a try cuts the host off completely, a second net takes the same way back sooner ([#664](https://github.com/admin/nixlab/issues/664), [`try-confirm-watchdog.nix`](https://github.com/tioan/nixos-git-deploy/blob/v0.1.0/modules/try-confirm-watchdog.nix)). It runs on every NixOS host and only while a try is open:

- **What it watches:** two servers on the mesh (grammi, ursalia, aldrin – never the host itself) and the next hops of the IPv4 and IPv6 default routes (on the VMs the on-link gateway and `fe80::1`). The mesh names are resolved and every target is pinged once when the try is armed. Targets that do not answer then are left out (on cuckoosegg and remote-collector, which reach no server in the mesh, the gateway stays); if none answers, there is no watchdog. Afterwards it pings the addresses only, so broken DNS alone does not count as cut off.
- **When it fires:** when **none** of the targets has answered for 3 minutes (one round every 10 s, 2 s per ping). A single peer that is down or a brief outage changes nothing. A try with less than 5 minutes (cut-off + 2 min) gets no watchdog.
- **What it does:** a journal line (`journalctl -u nixos-confirm-watchdog`, also `-b -1` after the reboot) and then the same as the answer `n`: it starts `nixos-confirm-rollback.service` and stops the timer. With `rollback=reboot` the host reboots into the old generation, otherwise it switches back – in both cases after an activation that is still running has finished.
- **Armed and disarmed with the timer:** the arm script starts the watchdog of the **running** (old) generation as a transient unit `nixos-confirm-watchdog.service`, bound to the timer (`BindsTo=`). It ends when the timer fires, on `n`, and on `y` – the keep script stops it explicitly before the timer and refuses to confirm if it is still there. A switch does not touch it, a reboot ends it.
- **Only from the running generation:** a host gets it once a generation with the module is running there (after its deploy); a try of a branch that brings it along runs without one.

`just try-confirm` shows it in its first line, e.g. `armed (reboot): back to … at 14:02:10 unless confirmed - watchdog on <peer address> … after 180s`; without one it says why (`no watchdog: …`). The VM test covers an open try cut off (reboot into the old generation before the timer), a confirmed try (no watchdog any more) and an outage shorter than the cut-off (nothing happens).

### Snapshot before and after: `just net-snapshot` { #net-snapshot }

For a change of the network stack ([#664](https://github.com/admin/nixlab/issues/664)), keep the host's network state before the change and compare it with the state after:

```bash
just net-snapshot tummi before        # before try-confirm
just try-confirm tummi 10 rollback=reboot
just net-snapshot tummi after         # in a second terminal, before answering y
just net-diff tummi before after
```

A snapshot holds `ip -j addr`, the IPv4 and IPv6 routes of every table, both rule lists, `resolvectl status` and the NetBird status. They are stored under `.net-snapshots/<host>/<UTC time>[-label].json` in the main checkout, also when the recipe runs from a worktree. The directory is gitignored: the snapshots contain public addresses and the IPv6 prefix of the home line.

From NetBird only an allowlist leaves the host: the host's own address, name, networks and DNS servers, whether management and signal are connected, and per peer its name, address, networks, state and connection type. Keys, ICE endpoints, relay addresses, handshake times, counters, events and the profile name are dropped on the host itself (`scripts/net-snapshot.sh`). Anything a newer NetBird adds is dropped too.

`just net-diff` compares the two snapshots after normalising them (`scripts/net-snapshot-normalize.jq`). It prints `same state` and exits 0 when nothing differs. Each argument is a file, a file name in the host's directory or a label (the newest snapshot with it); without arguments it compares the two newest. Before the diff it prints how many NetBird peers are connected in each snapshot. Ignored because they change without the state changing:

- time and generation of the snapshot, interface indexes (also in resolvectl's `Link N`)
- address lifetimes and `protocol` (`kernel_ll` appears once networkd has touched a link)
- temporary IPv6 addresses and their routes in the `local` table
- the `protocol` of routes (static, dhcp, ra, kernel – #664 expects only this to change) and their `expires`
- the gateway of router-advertised (`ra`) routes other than the default route: with several routers advertising one prefix (a Thread network's border routers) it is whoever advertised last. The route itself is still compared; shortly after a boot it can be missing – then take another snapshot a little later
- resolved's `Current DNS Server`, which moves between the DoT servers
- connection state and type of NetBird peers (lazy connections go idle)
- the order of lists

Expected diffs that remain: on the hosts that come from dhcpcd (tummi, ursalia), the SLAAC address can change, because dhcpcd and the kernel generate the stable address differently. dhcpcd also sets `noprefixroute` on its addresses, networkd does not. The check `nix build .#checks.<system>.net-snapshot` runs the host script against stand-ins (no NetBird field outside the allowlist) and the normalisation against sample snapshots.

## Security key prompts { #pin }

With the YubiKey plugged in, `ssh` asks once per host for the key and then keeps a master connection open for an hour (`ControlPersist 1h` in `hosts/gusto/ssh.nix`). Since git-deploy v0.3.5 every deploy rides it ([#1077](https://github.com/admin/nixlab/issues/1077)): the CLI sets `NIXOS_REBUILD_SSH_DEFAULT_OPTS` to empty, which stops nixos-rebuild-ng from opening a master of its own per run. A `just try` or `just deploy-push` therefore asks once for ursalia and once for the target, and no more within the hour. `just try-confirm` asks one more time just before `Keep it?`: it logs in over a connection of its own, because the old master surviving the change does not prove that a new login still works. If that login fails (the key busy or not found, a prompt left too long), it offers to try again while the timer leaves time. Answer a prompt within 2 minutes – sshd closes a connection that has not authenticated by then (`LoginGraceTime`), and the touch after that ends in "Connection closed". A master whose connection died notices within 45 s (`ServerAliveInterval 15`, `ServerAliveCountMax 3`).

## What honours the hold { #honoured }

| Path | With a hold |
| --- | --- |
| nightly `nixos-upgrade` | skipped (`ExecCondition`, not a failure): no flake update, no switch, no reboot. If the held commit has reached `/etc/nixos` meanwhile, it lifts the hold and runs. |
| `just rebuild`/`deploy`/`ship`/`deploy-all` | refused, unless the held commit is in the freshly pulled `/etc/nixos` – then the hold goes and the deploy runs |
| `just deploy-push <host>` | the same rule against the local checkout's `HEAD`; it refuses uncommitted changes, so `HEAD` is what gets deployed, and stops when it cannot ask the host for its hold (only a host without `nixos-hold` at all, a fresh one at its bootstrap, counts as unheld) |
| ursalia's nightly push to cuckoosegg | skipped, unless the held commit is in ursalia's `/etc/nixos` |

The rule is the same everywhere: a hold blocks as long as what is about to be deployed does not contain the held commit. A **rebase merge** rewrites the commit – then nothing recognises the merge, and the hold has to go with `just release <host>`.

## cuckoosegg { #cuckoosegg }

`just try cuckoosegg` works the same way, the hold lives on cuckoosegg. After the merge there is no `just deploy cuckoosegg`: either ursalia's push at 06:30 takes over once ursalia's checkout has the merge (`just deploy ursalia` or `just sync ursalia`), or right away from main with `just deploy-push cuckoosegg`.

## Seeing who holds what { #status }

- `just holds` – every NixOS host at once
- login shell on the host – a warning line, after 48 h with a pointer to `just release`
- Grafana "Homelab / Hosts Overview", panel **Deploy holds (just try)** – metric `nixlab_deploy_hold_since_timestamp_seconds{branch,commit}`, orange while a hold exists, red after 48 h. The lab has no real alerting; the panel is the reminder.

## Limits { #limits }

- **Tofu** (`netbird-apply`, `desec-apply`, `pocketid-apply`) has one state and is applied from main only. A topic that changes Tofu cannot be tested ahead this way.
- **Macs** (gusto, zorlock) are not covered – they have no nightly upgrade that would roll back.
- **Two topics on one host** at the same time do not work: the second `just try` refuses until the first is merged or released.
- A host from before the hold module knows no hold; the first `just try` on it brings the module along.
- **`try-confirm` and the nightly upgrade:** there is no hold until the confirmation. A run that starts while the rollback is armed is skipped ([the guard](#confirm-guard)); one already running when the try is armed is not stopped, so don't start a try at 04:00.

Next: [Test a restore](restore-test.md).
