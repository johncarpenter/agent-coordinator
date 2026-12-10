# Contract: `coord` helper CLI

Installed at `.omp/skills/coordinator/scripts/coord`. POSIX `sh`; needs `git`, `awk`.
Never contacts Linear/GitHub/review services; the only network operation is an optional
`git fetch` of the base branch through the user's own git configuration.

## Conventions

- Run from inside the target repository (main checkout or any worktree), or pass `-C DIR` as the
  first argument to run as if started in `DIR` (lets harnesses avoid `cd … &&` chains).
- Config: `<worktree root>/.agent-workflow.yml` merged over `<skill dir>/defaults.yml`
  (override path with `--file` on `config` commands or `COORD_CONFIG`).
- State root: `<git-common-dir>/agent-coordinator` (override `COORD_STATE_DIR`).
- Output: machine-readable lines on stdout; diagnostics on stderr prefixed `coord: `.

### Exit codes

| Code | Meaning |
|------|---------|
| 0 | Success |
| 1 | Validation failed / identity check failed |
| 2 | Usage error |
| 3 | Conflict (existing run, existing branch/worktree, run in wrong status) |
| 4 | Not found (run, key) |

## Config

| Command | Output |
|---------|--------|
| `coord config validate [--file F]` | `ok` (exit 0) or one `coord: <path>: <problem>` per issue (exit 1) |
| `coord config show [--file F]` | Effective config, one `key=value` per scalar; list items as `key[]=item`; empty list as `key[]` |
| `coord config get KEY [--file F]` | Scalar value, or one line per list item; exit 4 if KEY unknown |

`show`/`get` exit 1 if the config is invalid.

## Run record

| Command | Behavior |
|---------|----------|
| `coord run new TICKET [--repo OWNER/NAME] [--replace]` | Create record (`status=active`, `stage=intake`); prints `run_id`. Exit 3 + prints existing record summary if a non-completed run exists; `--replace` archives a completed run |
| `coord run show TICKET` | Prints `run.env` |
| `coord run get TICKET FIELD` | Prints one field value (empty if unset) |
| `coord run set TICKET FIELD=VALUE…` | Updates data fields (not `status`, `run_id`, `ticket`, `created_at`, pause fields) |
| `coord run stage TICKET STAGE` | Sets stage (must be a known stage) |
| `coord run bump-cycles TICKET` | Increments `review_cycles`; prints new value |
| `coord run pause TICKET --reason R --decision D --options O --resume A` | All four required and non-empty; `status=paused`; logs evidence `decision/blocked` |
| `coord run resume TICKET` | `paused`/`stopped` → `active`; clears pause fields; logs evidence |
| `coord run stop TICKET --reason R` | → `stopped` |
| `coord run complete TICKET` | `active` → `completed` |
| `coord run list` | `TICKET<TAB>status<TAB>stage<TAB>branch<TAB>updated_at` per run |

## Local specs and capabilities

| Command | Behavior |
|---------|----------|
| `coord spec find ID` | Prints `<local_specs_dir>/<name>` for the exact or unique alias match (`<dir>/<name>/spec.md` must exist); exit 3 ambiguous (candidates listed), 4 none |
| `coord capabilities` | Effective required capabilities: `capabilities` minus `ticket_read`/`ticket_write` when `ticket_source=local`, plus `review_local` when Greptile runs in `local` mode |

With `ticket_source=local`, every `TICKET` argument is resolved as described in the data model, and
`run new` requires the spec folder (exit 4 otherwise) and records `spec_dir`.

## Evidence

| Command | Behavior |
|---------|----------|
| `coord evidence add TICKET KIND RESULT SUMMARY [REF]` | Append entry (kinds/results per data model) |
| `coord evidence list TICKET` | Print `evidence.tsv` |

## Worktree

| Command | Behavior |
|---------|----------|
| `coord worktree create TICKET --slug S [--base B] [--no-fetch]` | Branch from `project.branch_pattern` (`{ticket-id}` → lowercase ticket, `{slug}` → sanitized S); path `<worktree_root>/<ticket lowercase>`; base `origin/B` if present after fetch, else local `B`. Exit 3 if branch or path already exists. Records `branch`, `worktree`, `head_sha`; prints worktree path |
| `coord worktree adopt TICKET` | Records current worktree root + branch (refuses the main checkout's base branch, detached HEAD, or a branch/worktree owned by another non-completed run — exit 3) |
| `coord worktree check TICKET` | Exit 0 and `ok` only if: run exists and is `active`; current worktree root == recorded `worktree`; current branch == recorded `branch`; `origin` URL contains recorded `repository` (when set). Otherwise exit 1 listing each mismatch |

## Decisions

Each prints exactly one token on stdout (exit 0), using effective config.

### `coord decide review --score S --cycles K`

`S` ∈ `1..5` or `unavailable`.

| Condition | Token |
|-----------|-------|
| `review.greptile.enabled=false` | `not_configured` |
| S not an integer 1–5 | `pause:score_unavailable` |
| S ∈ 1–3, policy `fix_and_rerun`, K < `max_fix_cycles` | `fix` |
| S ∈ 1–3, K ≥ `max_fix_cycles` | `pause:fix_limit_reached` |
| S ∈ 1–3, policy `human_review` | `pause:human_review` |
| S = 4 | `pause:human_review` |
| S = 5, policy `eligible_for_merge` | `eligible` |
| S = 5, policy `human_review` | `pause:human_review` |

### `coord decide ci --check NAME --conclusion C --relation R --protection-allows P`

`C` ∈ `success|failure|cancelled|timed_out|pending`; `R` ∈ `change|unrelated|unknown`;
`P` ∈ `yes|no|unknown`.

| Condition (first match) | Token |
|-------------------------|-------|
| C = `success` | `pass` |
| C = `pending` | `wait` |
| NAME ∈ `verification.advisory_ci_checks` and P = `yes` | `advisory` |
| R = `change` | `fix` |
| R = `unrelated` | `pause:unrelated_failure` |
| otherwise | `pause:uncertain_failure` |

### `coord decide merge --score S --required-checks G --blocking-comments N --open-gates M --approved A [--reviewed-sha R --head-sha H]`

`G` ∈ `green|failing|pending|unknown`; `A` ∈ `yes|no`. `R`/`H` (hex SHAs) are required when
Greptile is enabled with `review.greptile.mode=local`, and ignored otherwise.

| Condition (first match) | Token |
|-------------------------|-------|
| G ≠ `green` | `blocked:required_checks_<G>` |
| N > 0 | `blocked:blocking_comments` |
| M > 0 | `blocked:open_gates` |
| `local` mode and R ≠ H | `blocked:review_stale` |
| greptile enabled and `decide review` (cycles ignored) ≠ `eligible` | `blocked:review` |
| A = `yes` | `merge` |
| `release.merge_mode=auto_when_eligible` and greptile enabled | `merge` |
| otherwise | `await_approval` |

## Report

`coord report TICKET` prints Markdown: ticket, run ID, status, stage, repository, branch, worktree,
PR, review score/cycles, CI, merge, deployment; pause block (reason, decision, options, resume
action) when paused; last 10 evidence entries; and a **Next action** line.
