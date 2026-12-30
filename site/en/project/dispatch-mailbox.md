# Dispatch mailbox

The dispatch mailbox lets Claude Code on gusto read the state of `kiro-dispatch` and steer it, without you pasting log lines into a chat. This page explains what it is for, which way the connection goes, which verbs exist and how it is secured. The full verb tables and commands are in [`scripts/kiro-dispatch/README.md`](https://github.com/admin/nixlab/blob/main/scripts/kiro-dispatch/README.md); the background is [#1452](https://github.com/admin/nixlab/issues/1452). For the dispatcher itself see [Agent hand-over flow](agent-flow.md).

## Direction of the connection { #direction }

The work Mac, where `kiro-dispatch` runs, opens no port. Instead a launchd agent there connects out to gusto every 60 seconds, with a key of its own. It fetches the requests that are waiting, runs each one, and uploads the answers. Nothing on gusto can reach into the work Mac.

1. Claude Code on gusto queues a request with `dispatch-ctl` (a local file only).
2. Every 60 seconds the work Mac connects out and polls for pending requests.
3. It checks each verb again, runs it, and uploads the answer.
4. `dispatch-ctl` reads the answer from gusto's local files.

The connection goes directly over the LAN when both Macs are at home. Otherwise it goes through the NetBird reverse proxy on grammi, the same way as the [agent gate](../hosts/reference/gusto.md). If the work Mac sleeps or has no internet, a request stays unanswered and expires after 10 minutes.

## Reading and steering { #verbs }

On gusto, Claude Code uses `dispatch-ctl`. It touches only local files in `$XDG_STATE_HOME/dispatch-mailbox/` and never connects anywhere itself. Every answer says how old it is.

- **Read verbs** (`dispatch-ctl ask …`): `log`, `grep`, `runs`, `run`, `status`, `health`, `worktrees`, `denials`, `usage` and `clamshell`. They return the dispatcher's log, the newest runs, the state of launchd and the worker, the health of the login and token, the worktrees of the repos Kiro works in, sandbox denials of a run, Kiro's credits per issue, and the state of Clamshell. Only fixed names and numbers are accepted, never a pattern from the request.
- **Steering verbs** (`dispatch-ctl send …`): `pause` and `resume` (a paused dispatcher starts nothing, a running worker finishes), `run-now` (one cycle now), `stop-run` (end the running worker), `retry <issue>` (hand an issue back to Kiro) and `clean <worktree>` (remove a finished worktree the dispatcher made, only when it is clean and pushed and no dispatch run is active). `clean` refuses anything else with the reason. `clamshell-arm` and `clamshell-disarm` arm or disarm [Clamshell](https://clamshell.dev/), which keeps the work Mac awake with the lid closed.
- **Limits of the Clamshell verbs:** they work only while the work Mac is awake and online, so they cannot wake a sleeping Mac. After `clamshell-disarm` with the lid closed the Mac may sleep, and then it cannot be re-armed remotely.
- **Other commands:** `dispatch-ctl last` shows the newest request's answer, or why there is none; `dispatch-ctl verbs` lists the verbs.

Exit code 0 means answered, 1 refused or failed on the work Mac, 2 no answer yet, 64 bad usage. Steer only with the user's OK, as with the other steering tools.

## The key and its limits { #key }

The mailbox has a key of its own, separate from the agent gate's keys. It is a Secure Enclave key on the work Mac, kept in its own directory.

- **Forced command on gusto:** the key can run exactly one program, the mailbox handler. The handler knows only `poll` and `put <id>`, runs no shell, and writes only into its own directory, one file at a time. Uploads are size-capped, and only an answer of the known shape for a pending request is stored.
- **Checked at both ends:** the work Mac validates every request again against fixed verb lists, so a bad request from gusto does nothing. It also caps the size of each answer and drops log lines of unknown type.
- **Unreadable in the worker sandbox:** the sandbox of the headless Kiro run denies reads of the key's directory and cannot write the pause flag, so a run can neither send steering commands nor fake an answer.

## Set-up { #setup }

On the work Mac, after the key exists and gusto has its public half (how to make the key is at the top of the script):

```sh
scripts/kiro-dispatch/install-mailbox.sh             # from the main checkout
scripts/kiro-dispatch/install-mailbox.sh --print-plist
scripts/kiro-dispatch/install-mailbox.sh --uninstall
```

The script installs the launchd agent `de.admin.dispatch-mailbox`. Its log is in `$XDG_STATE_HOME/kiro-dispatch/mailbox.log`. The gusto side is declared in `hosts/gusto/dispatch-mailbox.nix`, the `dispatch-ctl` package is `dispatch-mailbox`.
