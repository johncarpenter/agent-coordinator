# Contract: `.agent-workflow.yml`

Optional, at the repository root. Every omitted key takes the default below (the package's
`defaults.yml` is the canonical copy). Unknown keys are errors.

## Supported YAML subset

Block mappings (2-space or consistent indentation), block lists of scalars (`- item`), empty list
`[]`, plain / `'single'` / `"double"` quoted scalars, `#` comments. Not supported (error): tabs in
indentation, flow mappings `{}`, non-empty flow lists, anchors/aliases, multi-line scalars (`|`, `>`),
multiple documents.

## Keys

| Key | Type | Default | Allowed / notes |
|-----|------|---------|-----------------|
| `version` | int | `1` | must be `1` |
| `project.ticket_source` | enum | `linear` | `linear` \| `local` (Spec Kit folders as tickets) |
| `project.local_specs_dir` | string | `specs` | Root of local specs: `<dir>/<name>/spec.md` |
| `project.linear_team` | string | `""` | Ticket prefix expected for this repo (e.g. `JOTIN`); empty = any |
| `project.github_repository` | string | `""` | `owner/name`; empty = derive from `origin` |
| `project.base_branch` | string | `main` | |
| `project.ready_label` | string | `agent-ready` | |
| `project.ready_states` | list | `[]` | Ticket states treated as ready (e.g. `Todo`) |
| `project.branch_pattern` | string | `agent/{ticket-id}-{slug}` | must contain `{ticket-id}` |
| `project.worktree_root` | string | `../{repo}.worktrees` | `{repo}` = main checkout dir name; relative to main checkout |
| `project.base_update` | enum | `rebase` | `rebase` \| `merge` \| `none` |
| `harness.spec_workflow` | enum | `speckit` | `speckit` |
| `harness.constitution` | string | `.specify/memory/constitution.md` | |
| `harness.analyze_before_implementation` | bool | `true` | |
| `harness.autonomous_decisions` | list | `[]` | subset of `product`, `architecture`, `security`, `data`, `migration`, `cost` — categories that do **not** pause |
| `verification.commands` | list | `[]` | Local check commands, run in order |
| `verification.required_ci_checks` | list | `[]` | Check names required green before merge (branch protection remains authoritative) |
| `verification.advisory_ci_checks` | list | `[]` | Checks that may be reported advisory when branch protection allows |
| `verification.documentation` | string | `""` | Documentation expectation for implementation |
| `review.codex.enabled` | bool | `true` | Observe Codex review comments |
| `review.greptile.enabled` | bool | `true` | |
| `review.greptile.mode` | enum | `pr` | `pr` (GitHub app reviews the PR) \| `local` (`greptile` CLI reviews the branch before the PR; no PR review) |
| `review.greptile.score_1_to_3` | enum | `fix_and_rerun` | `fix_and_rerun` \| `human_review` |
| `review.greptile.max_fix_cycles` | int | `2` | 0–5 |
| `review.greptile.score_4` | enum | `human_review` | `human_review` |
| `review.greptile.score_5` | enum | `eligible_for_merge` | `eligible_for_merge` \| `human_review` |
| `release.merge_mode` | enum | `human_approval` | `human_approval` \| `auto_when_eligible` |
| `release.deployment_signal` | enum | `none` | `none` \| `github_actions` \| `github_deployments` |
| `release.deployment_target` | string | `""` | Workflow name or environment name to observe |
| `capabilities` | list | `[ticket_read, repo_pr, repo_checks, review_status]` | subset of `ticket_read`, `ticket_write`, `repo_pr`, `repo_checks`, `review_status`, `review_local`, `deployment_status`; `review_local` is required implicitly in `local` mode |

## Secret rejection

Validation fails if any key's last segment is `token|secret|password|passwd|api_key|apikey|credential(s)|private_key`
or ends in `_token|_secret|_password` (case-insensitive), or any value contains a known secret shape: `gh[pousr]_…`
(≥ 20 chars), `github_pat_…` (≥ 30), `lin_api_…` (≥ 20), `sk-…` (≥ 23), `xox[abprs]-…` (≥ 15), `AKIA…` (≥ 20),
or `-----BEGIN … PRIVATE KEY`. The same check applies to run-record values, pause fields, and evidence entries.
