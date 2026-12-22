# Implementation Plan: Jira Ticket Source

**Branch**: `002-jira-ticketing` | **Date**: 2026-12-20 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/002-jira-ticketing/spec.md`

## Summary

Add `jira` as a third `project.ticket_source` next to `linear` (default) and `local`. Jira issues
are handled exactly like Linear issues: the agent reads/comments through a Jira integration already
connected to the harness session (`ticket_read`/`ticket_write`), and the `coord` helper only
validates config, normalises IDs, and enforces the per-repository prefix via a new
`project.jira_project` key (the Jira counterpart of `project.linear_team`). Jira keys may contain
underscores, so the Jira ID pattern is `KEY-NUMBER` with `KEY` = `[A-Z][A-Z0-9_]*`. Atlassian API
tokens are added to the credential detector. Skill instructions, references, README, example config,
and both harness headers describe Jira alongside Linear and local.

## Technical Context

**Language/Version**: POSIX `sh` + `awk` (helper `package/core/scripts/coord`); Markdown instructions

**Primary Dependencies**: git ≥ 2.20; the harness's connected Jira/Atlassian integration (runtime, agent side only)

**Storage**: Run state under `<git-common-dir>/agent-coordinator/` (unchanged)

**Testing**: `sh tests/run.sh` (shell test suite, `tests/lib.sh` helpers)

**Target Platform**: macOS, Linux (OMP and Claude Code harnesses)

**Project Type**: CLI helper + agent skill package

**Performance Goals**: N/A (single-ticket, interactive)

**Constraints**: No network calls or credentials in `coord`; no new runtime dependencies; Linear and local behaviour unchanged

**Scale/Scope**: ~1 helper function change, 1 schema key, 1 secret pattern, 7 docs/instruction files, tests

## Constitution Check

| Principle | Status | Notes |
|-----------|--------|-------|
| I. Harness owns tools and credentials | PASS | Jira reached only via harness integrations; `coord` stays offline; Atlassian tokens added to secret detection; capability names unchanged (no server binding) |
| II. Clean, minimal installation | PASS | No new files installed, no new dependencies |
| III. Explicit, resumable state | PASS | Run records/reconcile unchanged; Jira IDs are ordinary ticket IDs |
| IV. Human gates real; bounded automation | PASS | No gate changes; write-back limited to existing optional comments |
| V. Evidence over assertion | PASS | Tool choice still recorded via `evidence add … tool` |
| VI. Project owns specifics | PASS | Source and project key come from `.agent-workflow.yml`, validated before work |

Post-design re-check: PASS (design adds one enum value, one string key, one regex branch).

## Project Structure

### Documentation (this feature)

```text
specs/002-jira-ticketing/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── config-schema.md
│   └── coord-cli.md
└── tasks.md
```

### Source Code (repository root)

```text
package/
├── core/
│   ├── defaults.yml                 # + project.jira_project
│   ├── scripts/coord                # schema enum, norm_ticket, run new prefix check, secret pattern
│   └── references/
│       ├── config.md                # jira keys + section
│       └── workflow.md              # Jira intake notes
├── harness/{omp,claude}/skill-header.md   # description: Linear or Jira
├── agent-workflow.example.yml
└── skill.md                         # capability table, actions
README.md
tests/
├── test_config.sh                   # jira accepted, unknown source still rejected, Atlassian token
└── test_jira.sh                     # new: ID normalisation, prefix, capabilities
```

**Structure Decision**: Extend the existing single package in place; no new modules.
