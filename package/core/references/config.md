# `.agent-workflow.yml` reference

Optional file at the repository root. Omitted keys use the package defaults
(`defaults.yml` in this skill's directory). Check a config with `coord config validate`; see the effective
values with `coord config show`.

Never put credentials in this file — keys or values that look like tokens are rejected. Tool choice
belongs to the harness: `capabilities` names *what* is needed, never *which* MCP server.

## Keys

| Key | Default | Meaning |
|-----|---------|---------|
| `version` | `1` | Schema version (must be 1) |
| `project.ticket_source` | `linear` | `linear`: tickets are Linear issues. `jira`: tickets are Jira issues. `local`: tickets are Spec Kit feature folders in this repository (no ticket service) |
| `project.local_specs_dir` | `specs` | Where `local` specs live: `<dir>/<name>/spec.md` |
| `project.linear_team` | `""` | `linear`: ticket prefix for this repo (e.g. `JOTIN`); other prefixes are refused |
| `project.jira_project` | `""` | `jira`: Jira project key for this repo (e.g. `PROJ`); other keys are refused |
| `project.github_repository` | `""` | `owner/name`; empty → derived from `origin` |
| `project.base_branch` | `main` | PR target and worktree base |
| `project.ready_label` | `agent-ready` | Label that marks a ticket ready |
| `project.ready_states` | `[]` | Ticket states (Jira: status names, e.g. `Ready for Dev`) that also count as ready |
| `project.branch_pattern` | `agent/{ticket-id}-{slug}` | Must contain `{ticket-id}`; `{slug}` = sanitized title |
| `project.worktree_root` | `../{repo}.worktrees` | Where worktrees go; `{repo}` = main checkout dir name |
| `project.base_update` | `rebase` | `rebase` \| `merge` \| `none` before opening/updating the PR |
| `harness.spec_workflow` | `speckit` | Spec workflow (only `speckit`) |
| `harness.constitution` | `.specify/memory/constitution.md` | Project principles used by Spec Kit |
| `harness.analyze_before_implementation` | `true` | Run Spec Kit analyze before implementing |
| `harness.autonomous_decisions` | `[]` | Plan decision categories that do not pause: `product`, `architecture`, `security`, `data`, `migration`, `cost` |
| `verification.commands` | `[]` | Local checks, in order |
| `verification.required_ci_checks` | `[]` | Checks that must be green before merge |
| `verification.advisory_ci_checks` | `[]` | Checks reportable as advisory when branch protection allows |
| `verification.documentation` | `""` | Documentation expectation |
| `review.codex.enabled` | `true` | Observe Codex review comments |
| `review.greptile.enabled` | `true` | Use Greptile score routing |
| `review.greptile.mode` | `pr` | `pr`: Greptile's GitHub app reviews the PR. `local`: the `greptile` CLI reviews the branch before the PR is opened, and the PR gets no Greptile review |
| `review.greptile.score_1_to_3` | `fix_and_rerun` | or `human_review` |
| `review.greptile.max_fix_cycles` | `2` | 0–5 automated fix cycles |
| `review.greptile.score_4` | `human_review` | Always human review |
| `review.greptile.score_5` | `eligible_for_merge` | or `human_review` |
| `release.merge_mode` | `human_approval` | or `auto_when_eligible` (needs Greptile 5/5 + green checks) |
| `release.deployment_signal` | `none` | `none` \| `github_actions` \| `github_deployments` |
| `release.deployment_target` | `""` | Workflow name or environment to observe |
| `capabilities` | `ticket_read, repo_pr, repo_checks, review_status` | Needed capabilities: also `ticket_write`, `deployment_status`. `coord capabilities` prints the effective list: `ticket_*` dropped for `local` specs (kept for Linear and Jira), `review_local` added for local Greptile reviews |

## Supported YAML

Block mappings, `- item` lists of plain values, `[]`, quoted strings, `#` comments. Not supported:
tabs, `{…}`, `[a, b]`, anchors, `|`/`>` blocks, multiple documents.

## Example

```yaml
version: 1
project:
  linear_team: JOTIN
  github_repository: org/repository
verification:
  commands:
    - pnpm lint
    - pnpm test
  required_ci_checks:
    - build
    - unit-tests
review:
  greptile:
    mode: local        # review with the greptile CLI before the PR; no Greptile GitHub app needed
release:
  deployment_signal: github_actions
  deployment_target: deploy-production
```

## Local Spec Kit specs instead of Linear

With `project.ticket_source: local`, `/coordinate start <id>` takes a Spec Kit feature folder under
`project.local_specs_dir` instead of a Linear issue: the full folder name (`004-billing`) or a unique
alias — its number (`004`) or its name (`billing`). `coord spec find <id>` shows what an id
resolves to. The coordinator skips `specify`, reuses existing `plan.md`/`tasks.md`, needs no ticket
tools, and never writes back to the spec for status. The spec must be committed on the base branch
so the run worktree contains it. `project.linear_team` and the ready label/states are ignored.
A shorter branch name often reads better here: `branch_pattern: "agent/{ticket-id}"`.

## Local Greptile reviews

`review.greptile.mode: local` needs the `greptile` CLI (`npm i -g greptile`, or the one bundled
with Greptile's Claude Code plugin) signed in once by you with `greptile login`. The coordinator
never handles Greptile credentials. The CLI reviews committed changes from the merge base to
`HEAD` and reports a `confidence` score 1–5, routed exactly like the PR score. Any later commit
makes that score stale, so the coordinator re-reviews before merging. The CLI sends anonymous
usage telemetry by default; set `GREPTILE_TELEMETRY_DISABLED=1` in your environment to turn it off.
