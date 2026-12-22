# Coordinator workflow (stages A–G)

`T` = ticket ID, `$COORD` = helper path from the Harness section of SKILL.md, `WT` = run worktree
(`$COORD run get T worktree`). After the worktree exists, run every shell command with cwd `WT`
and edit only files under `WT`. Set the stage when entering it: `$COORD run stage T <stage>`.
Record every observation: `$COORD evidence add T <kind> <result> "<summary>" [ref]`.

## A. Intake and readiness — stage `intake`

1. Read the ticket: title, description, acceptance criteria, labels, state, links (PRD/design
   docs — read the linked content you can access), and comments.
   **`ticket_source: local`**: the ticket is the spec folder (`$COORD run get T spec_dir`): read
   `spec.md` (title, user stories, acceptance scenarios, requirements, success criteria) plus
   `plan.md`, `tasks.md`, and other artifacts if present. There are no labels, states, comments,
   or write-back; skip the label/state part of step 2 and every `ticket_write` step.
   **`ticket_source: jira`**: the ticket is the Jira issue: summary, description, acceptance
   criteria (description section or custom field), labels, status, issue links, remote links, and
   comments. Prefer a rendered/Markdown view of rich text; otherwise interpret Atlassian Document
   Format or wiki markup yourself. Readiness uses the issue's labels and its status name.
2. **Readiness**: the ticket is ready when its state is in `project.ready_states` **or** it has
   `project.ready_label`. A manual `/coordinate start` may proceed without the label/state (record
   `evidence add T note info "readiness label bypassed by manual start"`), but never without
   content readiness:
   - a clear problem/goal, and
   - acceptance criteria or an unambiguous expected behaviour, and
   - no contradictions between ticket, linked docs, and comments.
   Missing or contradictory → pause (`gates.md` → requirements).
3. **Repository**: the run repository (`$COORD run get T repository`) comes from config or `origin`.
   If ticket metadata/links name a different repository, or several candidates match → pause and
   ask which one; never guess.
4. **Worktree**:
   - Session already inside a prepared ticket worktree (e.g. Herdr) whose branch is not the base
     branch → `$COORD worktree adopt T`.
   - Otherwise → `$COORD worktree create T --slug "<ticket or spec title>"`. Exit 3 (branch/path
     exists) → inspect it; if it belongs to this ticket, `cd` there and `adopt`; otherwise pause.
   - `local`: the worktree starts from the base branch, so the spec folder must exist there too. If
     `<WT>/<spec_dir>/spec.md` is missing (spec only uncommitted, or on another branch) → pause and
     ask the user to commit it to the base branch or say which branch to start from.
5. `$COORD -C "$WT" worktree check T` must print `ok`.
6. Send the **identity report** (ticket + title, repository, branch, worktree, next stage) before
   any edit. Optionally (if `ticket_write` is configured) comment on the ticket with the branch.

## B. Spec Kit — stages `specify` → `clarify` → `plan` → `tasks` → `analyze`

Run Spec Kit commands inside `WT` the way the Harness section of SKILL.md describes. The run branch
is authoritative: skip any Spec Kit hook or step that would create or switch git branches.

1. `specify` — input: ticket ID, title, description, acceptance criteria, and linked-doc summary.
   Use the constitution at `harness.constitution`. Record the feature dir:
   `$COORD run set T spec_dir=specs/<dir>`.
   **`local`: skip `specify`** — the spec already exists. Point Spec Kit at it by setting
   `feature_directory` in `<WT>/.specify/feature.json` to the recorded `spec_dir` (commit that file
   only if the repository already tracks it). Reuse an existing `plan.md`/`tasks.md` instead of
   regenerating them, but still run the material-decision check (step 3) on the plan.
2. `clarify` — only if the spec contains `[NEEDS CLARIFICATION]` markers or open questions that
   cannot be answered from the ticket. Pause with the focused questions (≤ 3). No questions → skip
   without asking for approval.
3. `plan` — after it is written, check for **material decisions**: a new product behaviour not in
   the ticket, an architecture change (new service/datastore/major dependency/public interface),
   security/auth/permission changes, data model or migration changes, or new recurring cost.
   Any category not listed in `harness.autonomous_decisions` → pause with the decision summary.
4. `tasks`.
5. `analyze` — when `harness.analyze_before_implementation` is true. CRITICAL findings → fix the
   artifacts if the fix is within the ticket, otherwise pause.
6. Commit the spec artifacts on the run branch.

## C. Implementation — stage `implement`

- Run the Spec Kit implement command against the task list in `WT`.
- Follow repository instructions (AGENTS.md / CLAUDE.md / constitution) and project commands.
- Update documentation per `verification.documentation`.
- Do not touch unrelated code. If the work requires leaving the plan materially → pause.
- Commit in coherent steps; `$COORD run set T head_sha=<HEAD sha>` (from `git rev-parse HEAD`).

## D. Verification and PR — stages `verify` → `pr`

1. Run each `verification.commands` entry in order in `WT`. Record each:
   `evidence add T check pass|fail "<command>: <one-line outcome>"`. Fix failures caused by the
   change and rerun; uncertain failures → pause (`gates.md` → CI).
2. **Base freshness preflight**: `git fetch origin <base_branch>`; check whether the branch is
   behind / conflicts (`git merge-tree` or a trial rebase).
   - `project.base_update: rebase` → `git rebase origin/<base>`; `merge` → `git merge origin/<base>`;
     `none` → report only.
   - Conflicts: resolve only when both sides are clearly attributable to this ticket's changes;
     otherwise abort the rebase/merge and pause.
   - After updating, rerun the affected verification commands and record them.
3. **Local Greptile review** — only when `review.greptile.mode` is `local` (stage `review`). Greptile
   reviews committed changes from the merge base to `HEAD`, so commit everything first.
   1. If `greptile review status --commit <HEAD sha>` exits 0, a review of this exact
      commit already exists: take it from `greptile review show --json` (recent reviews grouped by
      commit) instead of re-running. Exit 3 means one is still running: wait for it.
   2. Otherwise run `GREPTILE_NO_AUTO_INSTALL=1 greptile review -b <base_branch> --json` from `WT`
      (allow up to 10 minutes). Add `--instructions '<ticket focus>'` only if the ticket calls for it.
      Never pass `--include` — it sends files Greptile holds back as sensitive.
   3. Read the JSON `confidence` (integer 1–5) and the findings. Missing/non-integer → `unavailable`.
   4. `$COORD run set T review_score=<N|unavailable> review_sha=<HEAD sha>`;
      `$COORD evidence add T review info "greptile local <N>/5, <k> findings" <review id or link>`.
   5. Route with `$COORD decide review` (`gates.md` → review routing). `fix` → address actionable
      findings, commit, rerun affected verification commands, `$COORD run bump-cycles T`, and go
      back to step 3.1. `eligible` → continue to the PR. `pause:*` → open/update the PR as a **draft**
      (so the user can review it on GitHub), then pause with the findings.
4. **PR (create or update — never a second one)**: look up an open PR for the run branch first.
   - Exists → update title/body; `run set T pr_url=<url>` (same URL is idempotent).
   - None → push the branch and create the PR (draft if remote CI/review should start before it is
     ready), then `run set T pr_url=<url>`; `evidence add T pr info "opened PR" <url>`.
   - PR body:

     ```markdown
     ## <T>: <ticket or spec title>
     Ticket: <ticket URL>            (local: Spec: <link to spec.md on the branch>)

     ### Summary
     <what changed and why — 3-6 bullets>

     ### Acceptance criteria
     - [x] <criterion> — <how verified>

     ### Verification
     | Command / check | Result |
     |-----------------|--------|
     | `<command>` | pass/fail (observed) |

     ### Spec artifacts
     - spec / plan / tasks: <links to files on the branch>
     ```
5. Mark the PR ready for review when the implementation is coherent, local checks pass, and (in
   `local` mode) the local review routed to `eligible` or the user approved it.

## E. Review and remediation — stage `review`

- **`review.greptile.mode: pr`** — Greptile reviews the PR on GitHub. Follow `gates.md` → review
  routing. Per fix cycle: address actionable findings, reply/resolve the corresponding comments,
  push, rerun affected checks, `$COORD run bump-cycles T`, request re-review, and wait for the new score.
- **`review.greptile.mode: local`** — Greptile does **not** review the PR (the GitHub app may not be
  installed). Observe Codex and human review comments only, and fix them within the ticket. Any new
  commit on the branch after `review_sha` (review fixes, CI fixes, a base rebase) makes the local
  score stale: repeat stage D step 3 before merging (`decide merge` returns `blocked:review_stale`
  otherwise). Re-reviews count against the same `max_fix_cycles` budget only when they follow a
  `fix` decision.

## F. CI — stage `ci`

Watch required checks (`verification.required_ci_checks`, plus anything branch protection
requires) on the PR head. Classify each failure with `coord decide ci` per `gates.md` → CI.
`$COORD run set T ci_status=green|failing|pending|unknown` after each observation.

## G. Merge and deployment — stages `merge` → `deploy` → `done`

1. Compute `coord decide merge` (`gates.md` → merge); in `local` mode pass `--reviewed-sha` (the
   recorded `review_sha`) and `--head-sha` (current PR head). Only `merge` permits merging.
2. Merge via the GitHub capability; branch protection / merge queue remain authoritative — if
   GitHub refuses, record why and pause. Record `run set T merge_sha=<sha>` and evidence with the
   PR URL. Never merge twice: if `merge_sha` is set or the PR shows merged, skip to deployment.
3. Deployment per `release.deployment_signal`:
   - `none` → `run set T deploy_result=not_configured`; report that deployment is not observed.
   - `github_actions` → watch the workflow run named `release.deployment_target` for the merge
     commit; `github_deployments` → watch the deployment status for environment
     `release.deployment_target`.
   - Record `deploy_result` and `deploy_url` from what you observed. Failure, or a deployment step
     waiting for an approval the user has not granted → pause.
4. Optionally comment the outcome on the ticket (`ticket_write`). Write-back is comments only —
   never change a Linear state or perform a Jira status transition. `$COORD run complete T`, then
   finish with the report.

## Waiting

When waiting for CI, review, or deployment, poll at sensible intervals or use run-watching /
background commands, within the harness's command time limits (Harness section). If nothing new is
observed after 30 minutes, pause with what was observed instead of guessing.
