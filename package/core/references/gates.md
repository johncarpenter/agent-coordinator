# Gates, routing, and message formats

## Pause events (always pause)

| Event | Stage | Reason key |
|-------|-------|------------|
| Ticket requirements missing or contradictory; repository ambiguous | intake | `requirements` |
| Spec Kit clarification questions | clarify | `clarification` |
| Material plan decision outside `harness.autonomous_decisions`, or a material deviation from the ticket | plan / implement | `plan_decision` |
| `decide review` returns any `pause:*` | review | `review` |
| Unresolved significant (blocking) review feedback after the fix-cycle budget | review | `review` |
| `decide ci` returns any `pause:*`; any proposal to change CI, tests policy, or branch protection | ci / verify | `ci` |
| `decide merge` returns `await_approval` or a `blocked:*` you cannot fix within the ticket | merge | `merge` |
| Deployment failed, or a deployment step needs an approval not already granted | deploy | `deploy` |
| A tool asks for approval, a required capability is missing, or live state contradicts the record | any | `tooling` / `state` |
| Nothing observed for 30 minutes while waiting | any | `timeout` |

## Review routing

**Extracting the Greptile score** — `review.greptile.mode: pr` (via `review_status`):

1. Find the most recent Greptile review or summary comment on the PR (author login contains
   `greptile`).
2. It must refer to the current PR head commit (posted after the last push, or names the head SHA).
3. Take an explicit score written as `N/5` (e.g. "Confidence Score: 4/5"). Exactly one score.
4. Anything else — no comment, older commit, no explicit `N/5`, conflicting numbers — the score is
   `unavailable`. **Never infer a score** from tone or finding counts.

**Extracting the Greptile score** — `review.greptile.mode: local` (via `review_local`):

1. Use the `greptile review --json` result (or the saved review for this commit from
   `greptile review show --json`) whose commit is the current `HEAD`.
2. The score is its `confidence` field, an integer 1–5. Missing, non-integer, failed review, or a
   review for another commit → `unavailable`.
3. Record the commit with the score: `review_sha=<HEAD sha>`. The PR is not reviewed by
   Greptile in this mode.

`$COORD run set T review_score=<N|unavailable> [review_sha=<sha>]` then
`$COORD decide review --score <N|unavailable> --cycles <review_cycles from $COORD run get T review_cycles>`:

| Token | Action |
|-------|--------|
| `fix` | Run one fix cycle, then re-review: `pr` mode → `@greptileai review` PR comment (or the repository's documented trigger); `local` mode → commit and rerun `greptile review` |
| `eligible` | Proceed: `local` mode → open/ready the PR; `pr` mode → CI/merge |
| `not_configured` | Greptile disabled: rely on CI + Codex + human merge approval |
| `pause:human_review` | Pause with: accepted findings (fixed), unresolved findings, suggested manual checks |
| `pause:fix_limit_reached` | Pause with the remaining findings and what each cycle changed |
| `pause:score_unavailable` | Pause and report exactly what was observed (links) |

**Codex and other reviewers**: actionable findings are fixed inside the same fix cycle. Count as
*blocking* any unresolved finding marked P0/P1, "blocking", "must fix", or a requested-changes
review. Blocking comments that you cannot resolve within the ticket → pause.

## CI routing

For each failing or pending check on the PR head, decide the relation to the diff first:

- `change` — the failure is in code/tests this run touched, or reproduces locally on the branch
  but not on the base.
- `unrelated` — fails identically on the base branch / recent base runs, or in components the diff
  does not touch, with evidence.
- `unknown` — anything else.

Ask GitHub (branch protection / required checks) whether merge is allowed with this check failing
→ `--protection-allows yes|no|unknown`.

`$COORD decide ci --check <name> --conclusion <c> --relation <r> --protection-allows <p>`:

| Token | Action |
|-------|--------|
| `pass` | Record evidence |
| `wait` | Keep watching |
| `advisory` | Record `evidence add T ci info "<check> advisory (configured)"`; not a blocker |
| `fix` | Fix in the run branch, rerun relevant checks locally and remotely |
| `pause:unrelated_failure` | Pause: failing check, evidence it is unrelated (base runs), proposed next step |
| `pause:uncertain_failure` | Pause: failing check, log excerpt, likely relation to the diff, proposed next step |

Never weaken/skip/delete tests, mark checks optional, or rewrite CI to get green.

## Merge routing

`$COORD decide merge --score <N|unavailable> --required-checks <green|failing|pending|unknown>
--blocking-comments <n> --open-gates <n> --approved <yes|no>`
(`local` mode also requires `--reviewed-sha <review_sha> --head-sha <current PR head SHA>`)

- `--required-checks green` only when every required check on the **current head** has concluded
  successfully (advisory ones excluded).
- `--open-gates` counts unresolved pauses/decisions in this run (normally 0 after resume).
- `--approved yes` only when the user explicitly approved merging this PR in this conversation.

| Token | Action |
|-------|--------|
| `merge` | Merge (workflow G) |
| `await_approval` | Pause for merge approval with PR, checks, review summary |
| `blocked:required_checks_*` | Go back to CI handling / keep waiting |
| `blocked:blocking_comments` | Go back to review handling |
| `blocked:open_gates` | Resolve the open gate first |
| `blocked:review_stale` | `local` mode: the head moved since the last local review; rerun it (workflow D step 3) |
| `blocked:review` | Review not eligible; follow review routing |

## Pause message format

```markdown
## ⏸ <T> paused at <stage>

**Decision needed**: <one sentence>

**Evidence**:
- <observed fact> (<link / command / SHA>)

**Options**:
- A — <option> (recommended: <why>)
- B — <option>

**Resume**: `/coordinate resume <T> <choice>`
```

## Completion / stop message format

```markdown
## ✅ <T> completed            (or: ## ⏹ <T> stopped)

<output of: $COORD report <T>>

**Next action**: <what the user should do, or "none">
```
