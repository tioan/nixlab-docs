# Agent hand-over flow

Work in the lab passes between Kiro, Claude Code and the user through an issue and three fields of the project "nixlab backlog", not through labels or chat. This page shows that flow as a picture; the binding rules are in `AGENTS.md` ("Division of work between agents"), the dispatcher's details in `scripts/kiro-dispatch/README.md`, Kiro's limits and handover steps in [#617](https://github.com/admin/nixlab/issues/617), the background in [#1337](https://github.com/admin/nixlab/issues/1337).

## Overview

Each box shows the Step, who acts (Agent) and what happens there; its colour says who acts. A click on a box leads to its section below, anywhere else the diagram opens enlarged.

<figure class="nx-diagram">
<svg viewBox="0 0 680 770" role="img" aria-label="The hand-over of an issue between Kiro, Claude Code and the user: Ready, In progress, PR open, merge, Deploy pending, Check pending and Done, with the side paths for a question, for rework of a PR, Status Waiting and the cleanup at the end of a run" xmlns="http://www.w3.org/2000/svg">
<style>.nx-t{font-family:'DejaVu Sans',sans-serif;font-size:14px;font-weight:bold;fill:#2c2c2a}.nx-s{font-family:'DejaVu Sans',sans-serif;font-size:11px;fill:#5f5e5a}.nx-line{fill:none;stroke:#888780;stroke-width:1.4}.nx-gray rect{fill:#f1efe8;stroke:#888780}.nx-gray .nx-t{fill:#2c2c2a}.nx-gray .nx-s{fill:#5f5e5a}.nx-purple rect{fill:#eeedfe;stroke:#534ab7}.nx-purple .nx-t{fill:#26215c}.nx-purple .nx-s{fill:#534ab7}.nx-teal rect{fill:#e1f5ee;stroke:#0f6e56}.nx-teal .nx-t{fill:#04342c}.nx-teal .nx-s{fill:#0f6e56}.nx-coral rect{fill:#faece7;stroke:#993c1d}.nx-coral .nx-t{fill:#4a1b0c}.nx-coral .nx-s{fill:#993c1d}</style>
<path class="nx-line" d="M160 76 V110"/><path class="nx-line" d="M156 104 L160 110 L164 104"/>
<path class="nx-line" d="M160 166 V200"/><path class="nx-line" d="M156 194 L160 200 L164 194"/>
<text class="nx-s" x="168" y="187">kiro-dispatch picks it up</text>
<path class="nx-line" d="M160 256 V290"/><path class="nx-line" d="M156 284 L160 290 L164 284"/>
<text class="nx-s" x="168" y="277">PR pushed</text>
<path class="nx-line" d="M160 346 V380"/><path class="nx-line" d="M156 374 L160 380 L164 374"/>
<text class="nx-s" x="168" y="367">review done</text>
<path class="nx-line" d="M160 436 V470"/><path class="nx-line" d="M156 464 L160 470 L164 464"/>
<text class="nx-s" x="168" y="457">merged</text>
<path class="nx-line" d="M160 526 V560"/><path class="nx-line" d="M156 554 L160 560 L164 554"/>
<text class="nx-s" x="168" y="547">deployed</text>
<path class="nx-line" d="M160 616 V650"/><path class="nx-line" d="M156 644 L160 650 L164 644"/>
<text class="nx-s" x="168" y="637">function confirmed</text>
<path class="nx-line" d="M300 228 H380"/><path class="nx-line" d="M374 224 L380 228 L374 232"/>
<text class="nx-s" x="340" y="222" text-anchor="middle">question</text>
<path class="nx-line" d="M520 200 V166"/><path class="nx-line" d="M516 172 L520 166 L524 172"/>
<text class="nx-s" x="528" y="187">Claude Code asks</text>
<path class="nx-line" d="M380 138 H300"/><path class="nx-line" d="M306 134 L300 138 L306 142"/>
<text class="nx-s" x="340" y="132" text-anchor="middle">answer</text>
<path class="nx-line" d="M300 308 H380"/><path class="nx-line" d="M374 304 L380 308 L374 312"/>
<text class="nx-s" x="340" y="302" text-anchor="middle">changes</text>
<path class="nx-line" d="M380 328 H300"/><path class="nx-line" d="M306 324 L300 328 L306 332"/>
<text class="nx-s" x="340" y="344" text-anchor="middle">pushed</text>
<a data-target="fields" tabindex="0" role="link" class="nx-gray"><rect x="20" y="20" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="44" text-anchor="middle">Issue (agent-task)</text><text class="nx-s" x="160" y="62" text-anchor="middle">Claude Code, after the user's OK</text></a>
<a data-target="pick-up" tabindex="0" role="link" class="nx-purple"><rect x="20" y="110" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="134" text-anchor="middle">Step Ready</text><text class="nx-s" x="160" y="152" text-anchor="middle">Agent Kiro · Status Ready</text></a>
<a data-target="pick-up" tabindex="0" role="link" class="nx-purple"><rect x="20" y="200" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="224" text-anchor="middle">Step In progress</text><text class="nx-s" x="160" y="242" text-anchor="middle">Agent Kiro · one headless run</text></a>
<a data-target="review" tabindex="0" role="link" class="nx-teal"><rect x="20" y="290" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="314" text-anchor="middle">Step PR open</text><text class="nx-s" x="160" y="332" text-anchor="middle">Agent Claude · /agent-review</text></a>
<a data-target="review" tabindex="0" role="link" class="nx-coral"><rect x="20" y="380" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="404" text-anchor="middle">Merge</text><text class="nx-s" x="160" y="422" text-anchor="middle">the user decides</text></a>
<a data-target="deploy" tabindex="0" role="link" class="nx-teal"><rect x="20" y="470" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="494" text-anchor="middle">Step Deploy pending</text><text class="nx-s" x="160" y="512" text-anchor="middle">Claude or User · deploy</text></a>
<a data-target="deploy" tabindex="0" role="link" class="nx-teal"><rect x="20" y="560" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="584" text-anchor="middle">Step Check pending</text><text class="nx-s" x="160" y="602" text-anchor="middle">Claude or User · live check</text></a>
<a data-target="deploy" tabindex="0" role="link" class="nx-gray"><rect x="20" y="650" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="160" y="674" text-anchor="middle">Status Done</text><text class="nx-s" x="160" y="692" text-anchor="middle">issue closed, with a comment</text></a>
<a data-target="questions" tabindex="0" role="link" class="nx-coral"><rect x="380" y="110" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="134" text-anchor="middle">User answers</text><text class="nx-s" x="520" y="152" text-anchor="middle">back to Kiro: Ready or PR open</text></a>
<a data-target="questions" tabindex="0" role="link" class="nx-teal"><rect x="380" y="200" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="224" text-anchor="middle">Step Question</text><text class="nx-s" x="520" y="242" text-anchor="middle">Agent Claude · numbered in the issue</text></a>
<a data-target="review" tabindex="0" role="link" class="nx-purple"><rect x="380" y="290" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="314" text-anchor="middle">Rework</text><text class="nx-s" x="520" y="332" text-anchor="middle">Agent Kiro · PR open, same branch</text></a>
<a data-target="fields" tabindex="0" role="link" class="nx-gray"><rect x="380" y="470" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="494" text-anchor="middle">Status Waiting</text><text class="nx-s" x="520" y="512" text-anchor="middle">only for upstream or a date</text></a>
<a data-target="cleanup" tabindex="0" role="link" class="nx-gray"><rect x="380" y="560" width="280" height="56" rx="8" stroke-width="1"/><text class="nx-t" x="520" y="584" text-anchor="middle">End of a run</text><text class="nx-s" x="520" y="602" text-anchor="middle">clean up, the rest listed in #1405</text></a>
<g class="nx-purple"><rect x="20" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="42" y="743">Kiro acts</text>
<g class="nx-teal"><rect x="140" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="162" y="743">Claude Code acts</text>
<g class="nx-coral"><rect x="290" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="312" y="743">the user acts</text>
<g class="nx-gray"><rect x="420" y="732" width="14" height="14" rx="3" stroke-width="1"/></g><text class="nx-s" x="442" y="743">start, end, notes</text>
</svg>
</figure>

## Fields { #fields }

The project "nixlab backlog" (number 1) carries the state of every item in three single-select fields plus its Status:

| Field | Values | Says |
| --- | --- | --- |
| Agent | `Kiro`, `Claude`, `Claude worker`, `User` | who acts next. `Claude` is always an interactive Claude Code session, `Claude worker` the headless one ([#1563](https://github.com/admin/nixlab/issues/1563)). |
| Step | `Ready` → `In progress` → `PR open` → `Deploy pending` → `Check pending`, and `Question` | where the work stands; `Question` while a question waits for an answer |
| Priority | `High`, `Normal`, `Low` | how urgent; unset counts as `Normal`, `High` is meant to be rare |
| Status | `Ready`, `In progress`, `Done`, `Waiting` | `Ready` while waiting to start, `In progress` from pick-up to the confirmed check, `Done` after it. `Waiting` only for something outside: upstream or a follow-up date. |

Waiting on the user is `Agent = User`, not Status `Waiting`. An issue is closed only after its function is confirmed, so commits and PRs say `refs #n`, never `fixes #n`. GitHub closes on any form of `close`, `fix` or `resolve` directly before an issue number, negated ones included, so no PR title, body or commit message has that wording; `/agent-review` reports it.

Claude Code proposes every handover to the user first and creates the issue (template `agent-task`) only after their OK, with `Agent = Kiro` and `Step = Ready`. Mixed tasks are split: Kiro gets the part it can do, Claude Code the rest.

## Pick-up { #pick-up }

`kiro-dispatch` runs on the work Mac every 15 minutes and starts Kiro by itself, headless and in a sandbox:

- It takes items with `Agent = Kiro` and `Step = Ready`, or `Step = PR open` for rework of Kiro's own PR. Order: Priority first, then rework before new work, then the queue in [#1405](https://github.com/admin/nixlab/issues/1405), then the issue number.
- Three limits (since [#2150](https://github.com/admin/nixlab/issues/2150)). Build lane: at most 12 open Kiro PR slots (one per issue, `PR_SLOT_LIMIT`); when it is full, no new build run starts, and one `High` item may take a thirteenth slot. In progress: at most 2 items `Agent = Kiro` in `In progress` (`IN_PROGRESS_LIMIT`), the running one plus one left behind by a crash. Plan lane: while the build lane is full, the dispatcher starts a plan-only run on the next `Ready` item without a plan. It makes no branch, commit or PR, writes one plan comment marked `<!-- kiro-plan -->` with at most 4 numbered questions (`<!-- kiro-plan: more -->` when more points wait for a later round) and sets `Agent = Claude, Step = Question`; a topic that needs no decision gets a short plan and stays `Kiro / Ready`. No plan run starts while 15 issues with a Kiro plan wait in `Question` (`OPEN_QUESTION_LIMIT`). Items of Claude Code or the user and items with Status `Waiting` do not count. Rework still starts at every limit, since it adds no item.
- On pick-up it sets `Step` and Status to `In progress`. One run handles one issue, in a worktree of its own. Kiro does every part it can at once; a question blocks only the part it is about.
- The worker cannot write the project: it names the fields it wants in a result file, and the dispatcher sets them and reads them back (never `Agent = Kiro`, never a Status).

For the length of a run, both dispatchers arm [Clamshell](https://clamshell.dev/) if it is disarmed, so closing the lid does not stop the worker, and disarm it afterwards; a session someone else armed stays. The off switch and the failure cases are in [`scripts/kiro-dispatch/README.md`](https://github.com/admin/nixlab/blob/main/scripts/kiro-dispatch/README.md).

For debugging and steering the dispatcher from gusto, see [Dispatch mailbox](dispatch-mailbox.md).

The headless Claude worker (`kiro-dispatch --backend claude`, on gusto) works the same way for items with `Agent = Claude worker`, with a limit of 1 item of its own; while the mode in [#1405](https://github.com/admin/nixlab/issues/1405) is `kiro-over-budget` it also takes Kiro's `Ready` items.

## Mode { #mode }

When one agent runs short, the other takes over ready work, always with the user choosing each move. The mode is the line `Mode: normal | kiro-over-budget | claude-near-limit (date, …)` at the top of [#1405](https://github.com/admin/nixlab/issues/1405), written only by `/rebalance`; a line older than 2 days counts as `normal`.

- **`kiro-over-budget`** (Kiro above 100 % of its plan credits): ready Kiro items may go to `Agent = Claude`, and the Claude worker takes Kiro's `Ready` items by itself. Kiro's dispatcher then does rework only. When the user accepts the overage, the line carries `overage accepted` and the mode counts as `normal` until Kiro is back within its plan.
- **`claude-near-limit`** (Claude at 80 % of its week or more, more than a day to the reset): non-Claude-only items move back to Kiro. If both modes apply, `claude-near-limit` wins.
- **Start condition of the Claude worker:** a run starts only while Claude's weekly limit is below 60 % in a reading at most 6 h old. Only in its burn mode, a local switch on gusto that the user alone sets, does it have no WIP limit, start below 95 % and take Kiro's `Ready` items from the back of the queue.

## Questions { #questions }

Kiro asks the user nothing directly, in no chat and not through `Agent = User`:

1. A plan for a large change, an unclear point or any other question goes into the issue as a comment, the questions numbered, each with the options Kiro sees.
2. The item goes to `Agent = Claude, Step = Question`.
3. Claude Code takes the questions to the user (German, options 1a/1b) and writes the answers back into the issue.
4. It hands back with `Agent = Kiro` and `Step = Ready`, or `PR open` for rework of its open PR. Never `In progress`: the dispatcher does not pick such an item up, and it blocks one of Kiro's two slots.

## Review and rework { #review }

With the PR open (title `Kiro: …`, `refs #n`, a section `## Claude steps`), the item is `Agent = Claude, Step = PR open`. Claude Code reviews it first (`/agent-review`), then the user decides:

- **Changes needed:** the review goes into the PR and the item back to `Agent = Kiro, Step = PR open`. The dispatcher treats it as rework: it merges `origin/main` into the PR's branch, Kiro works the comments in on that branch and pushes without force, and the item returns to `Agent = Claude, Step = PR open`.
- **Claude worker PRs:** title `Claude worker: …`, branch `claudew-*`, with `refs #n` and `## Claude steps` as for Kiro. They are reviewed with `/agent-review --claude`; rework goes back to `Agent = Claude worker, Step = PR open`.
- **Public repos** (`public: true`): no PR names an agent. The branch is `task-<n>-<slug>`, the title conventional (`docs:`, `fix:`, `feat:`) and the section `## Maintainer steps` with the same content. The dispatcher, `/agent-inbox` and `/agent-review` find these PRs by the branch prefix and the board item, not by the title.
- **Automatic returns:** Before the user sees a PR, two cases go back to the worker without asking the user (not in public repos): a PR that conflicts with `main` (its rework run merges `main`), and points the worker has to change, at most twice per PR; after that the user decides.
- **Merge:** the user merges. Nobody else merges, and no agent pushes to `main`.

## Merge, deploy and check { #deploy }

After the merge the item is `Agent = Claude, Step = Deploy pending`, or `Agent = User` where only the user can act (for example `install.sh` on the work Mac). Claude Code runs the deploy (`just try-confirm`, `just mac-switch`) and the steps under `## Claude steps`, then `Step = Check pending` until the function is confirmed. Only then does the issue get Status `Done` and is closed, with a comment that says what was checked. If it cannot be confirmed yet, the issue stays open and notes the pending check.

## Cleanup { #cleanup }

At the end of a run the dispatcher removes, without asking, only what that run made and no longer needs: its worktree once the branch is pushed and the tree is clean, and local branches it made whose PR is merged with exactly that commit. Never removed automatically: uncommitted or unpushed work, anything on lab hosts, anything another run or session may still use, any permanent deletion. Those are listed in Kiro's coordination issue, [#1405](https://github.com/admin/nixlab/issues/1405); Claude Code checks that list at the start of each session and weekly and asks the user.
