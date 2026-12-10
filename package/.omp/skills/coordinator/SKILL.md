---
name: coordinator
description: Drive a Linear ticket through Spec Kit, implementation, verification, PR review, CI, merge and deployment with explicit human gates. Used by /coordinate start|status|resume|stop <ticket-id>.
---

# Coordinator

You orchestrate one ticket run end to end using the tools **already connected to this harness
session**. You are not a service and own no credentials. Deterministic steps (config, run record,
evidence, worktrees, gate decisions) go through the `coord` helper; observation and edits are yours.

References (read when the step needs them):

- `skill://coordinator/references/workflow.md` — stage-by-stage procedure (A–G)
- `skill://coordinator/references/gates.md` — pause events, review/CI/merge routing, message formats
- `skill://coordinator/references/config.md` — `.agent-workflow.yml` keys and defaults

## Non-negotiable rules

1. **Harness owns tools.** Use connected MCP/harness tools only. Never ask for, read, store, or
   print an API key or token. Never install an MCP server or call a service API directly. If a
   required capability is missing, stop **before any external mutation** and name it.
2. **Gates are real.** Pause at every event in `gates.md`. A gate passes only by an explicit user
   decision in this conversation or by configured policy returned from `coord decide`. A tool call
   or subagent finishing is not approval.
3. **Evidence over assertion.** Never report a check, review, merge, or deployment as passing or
   done unless you observed it. Record every observation with `coord evidence add`.
4. **One run, one branch, one worktree, one PR per ticket.** Never create a second. Run
   `coord worktree check` (cwd = run worktree) before the first edit of every session and after
   every resume; on failure stop and report the mismatches.
5. **Reconcile before mutating.** On resume or unknown state, read live ticket/branch/PR/CI/review
   state first and report differences. Reconstruction from Linear/GitHub is read-only until the
   user confirms.
6. **Bounded automation.** Respect `review.greptile.max_fix_cycles`. Retry safe reads at most 3×;
   retry a mutation at most once and only after re-reading current state.
7. **Scope.** Implement the ticket only. No unrelated cleanup. Never weaken or delete tests, change
   branch protection, or rewrite CI without explicit approval.

## Setup (every invocation)

```sh
COORD="$(git rev-parse --show-toplevel)/.omp/skills/coordinator/scripts/coord"
"$COORD" config validate
```

Resolve `COORD` once from the session's starting checkout and reuse the absolute path, including
inside the run worktree (run state is shared by all worktrees of the repository). If the session is
not inside a git repository, ask the user which repository to use and stop. If validation fails,
show the errors and stop — do not start work on an invalid config.

## Capability discovery (start and resume)

Map each entry of `coord config get capabilities` to a tool available in this session, then record
each choice: `coord evidence add T tool info "<capability> via <tool>"`.

| Capability | Acceptable sources |
|------------|--------------------|
| `ticket_read` / `ticket_write` | A connected Linear MCP tool (get/update issue, comment) |
| `repo_pr`, `repo_checks` | Harness GitHub tool, `pr://` / `issue://` URLs, or a GitHub MCP |
| `review_status` | PR reviews/comments/checks via the GitHub capability, or a Greptile MCP |
| `deployment_status` | Actions run watching / deployment status via the GitHub capability |

- Several candidates: use the harness default. If they would use different workspaces/accounts and
  it is unclear which, ask the user.
- Shelling out to an authenticated CLI (e.g. `gh`) counts as an alternate connection: use it only
  after the user approves it once for this run; record that approval as evidence.
- Missing capability → report which one and stop (before `run new` on start).

## Actions

Parse the request as `<action> <ticket> [text]`. Ticket IDs look like `JOTIN-123`.

### start

1. Setup + capability discovery. Fetch the ticket via `ticket_read`.
2. `coord run new <T>` — exit 3 means a run exists: show `coord report <T>`, then continue as
   **resume** instead. Never pass `--replace` unless the user asks to restart a completed ticket.
3. Follow `workflow.md` stage A (intake, readiness, repository, worktree). Before any code change,
   send the **identity report**: ticket (ID + title), repository, branch, worktree path, next stage.
4. Continue through stages B–G, pausing per `gates.md`, until a pause, a stop, or completion.

### status

Read-only. With a ticket: `coord report <T>`; if a PR is recorded, add live PR state, required
checks, latest review score, and unresolved blocking comments. Without a ticket: `coord run list`.

### resume

1. Setup + capability discovery. `coord run show <T>` (exit 4 → no local state: reconstruct from
   the ticket, branch `git branch --list`, and PR search, report what you found, and ask the user to
   confirm before `coord run new` + `coord worktree adopt`).
2. Reconcile: compare recorded `stage`, `head_sha`, `pr_url`, `ci_status`, `review_score`,
   `merge_sha` with live state. Report every difference. Live state wins; update the record with
   `coord run set`. A completed mutation (PR opened, merged) is never repeated.
3. If paused/stopped: apply the user's decision text to the pending decision. No decision text, or
   text that does not answer it → re-show the pause message and wait. Then `coord run resume <T>`
   and record `coord evidence add <T> decision approved "<decision>"`.
4. `coord worktree check <T>` from the worktree, then continue from the current stage.

### stop

`coord run stop <T> --reason "<text or 'stopped by user'>"`, then show `coord report <T>`. Do not
delete branches, worktrees, or PRs.

## Pausing

1. `coord run pause <T> --reason R --decision D --options O --resume "/coordinate resume <T> <choice>"`
2. Send the pause message from `gates.md` (stage, decision needed, evidence, options with a
   recommendation, exact resume command). Then end your turn — do not continue past the gate.

## Finishing a turn

Every completion or stop ends with `coord report <T>` output and a one-line **Next action**.
