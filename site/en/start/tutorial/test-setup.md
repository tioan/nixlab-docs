# Tutorial 0: The test setup

The tutorials do not touch the real lab. Each one runs in a NixOS VM test with two machines, against a small *practice lab* that is shaped like nixlab:

| Machine | Stands in for | Has |
| --- | --- | --- |
| `admin` | gusto, the admin workstation | a checkout of the practice lab, git, sops, age, `nixos-rebuild` |
| `demo` | a new host | a bare NixOS install with SSH, nothing else |

The tutorials build on each other: tutorial 3 starts where tutorial 2 ended. The test `tutorial-<n>` runs tutorials 0 to *n* in order, so every tutorial is checked with everything it builds on.

## How to read the code blocks

A code block's title says where it runs:

- **`admin`** or **`demo`**: a command on that machine. The test runs exactly these blocks, in this order; they start in `~/lab` once the checkout exists.
- **`lab/…`**: a file in the practice lab; write it with this content.
- **`gusto`**: what you would type in the real lab. The test does not run these.

!!! note "Replayed in the test"
    The test has no internet, no GitHub, no YubiKey and no NetBird. The practice lab comes from a local git repository, the admin key is a plain age key file, and the test network stands in for the mesh. Each tutorial says where it replays something.

## Run a tutorial

On gusto, the tests build on ursalia:

```bash title="gusto"
just test-vm tutorial-0
```

`just test-vm tutorial-6` runs all of them. The logs show each tutorial as a subtest with the output of every block.

## The first step

From `admin`, reach `demo` over SSH. The admin key is set up by the test, as it is on gusto:

```bash title="admin"
ssh root@demo hostname
```

The answer is `demo`.

Next: [Tutorial 1: Understand and check out the lab](check-out.md).
