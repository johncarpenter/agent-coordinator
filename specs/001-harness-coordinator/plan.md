# Implementation Plan: Harness-led Development Coordinator

**Branch**: `001-harness-coordinator` | **Date**: 2026-12-10 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/001-harness-coordinator/spec.md`

## Summary

Deliver an installable OMP package: one slash command (`/coordinate`), one skill (`coordinator`)
holding the workflow instructions and reference docs, a defaults file, and one POSIX shell helper
(`coord`) that performs the deterministic parts — config validation/merge, run-record persistence,
evidence logging, worktree creation/verification, and gate decisions (review score routing, CI
failure classification, merge eligibility). Linear/GitHub/Greptile access stays with the harness's
existing tools; the helper never touches the network except `git fetch` through the user's own git.
`bin/coordinate install|uninstall (--here | <dir>)` copies/removes the namespaced files in a target project.

## Technical Context

**Language/Version**: Markdown (command + skill instructions); POSIX `sh` + `awk` for helper scripts

**Primary Dependencies**: OMP (host harness), Git ≥ 2.20 (worktrees); no other runtime deps

**Storage**: Plain files under `<git-common-dir>/agent-coordinator/` (`run.env` key=value + `evidence.tsv` per ticket)

**Testing**: POSIX shell test runner (`tests/run.sh`) using temporary git repositories; documented scenario run in quickstart

**Target Platform**: macOS and Linux developer machines running OMP

**Project Type**: Installable agent tooling package (command + skill + CLI helper)

**Performance Goals**: Each `coord` invocation completes in < 1 s on a typical repo (excluding `git fetch`)

**Constraints**: No credentials stored or read; no services/daemons; no dependencies beyond harness, Git, POSIX shell; install footprint ≤ 2 project paths + optional config

**Scale/Scope**: One developer, tens of concurrent ticket runs per repository, multiple repositories

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Pre-design | Post-design |
|-----------|------|------------|-------------|
| I. Harness owns tools & credentials | Helper makes no Linear/GitHub API calls; no secrets in config/state; capabilities named logically | PASS | PASS — `coord` only runs `git`; secret-pattern rejection on config, `run set`, `evidence add` |
| II. Clean, minimal installation | Copy-only install, namespaced paths, delete-to-uninstall, state git-ignored, no extra deps | PASS | PASS — installs `.omp/commands/coordinate.md` + `.omp/skills/coordinator/`; state lives in `.git/` (never in working tree) |
| III. Explicit, resumable state | Recorded stage/outcome/next action; reconcile before mutating; per-run branch/worktree; pre-edit identity check | PASS | PASS — `run` verbs, `worktree check`, duplicate-run refusal |
| IV. Human gates real; bounded automation | Pause list enforced; fix-cycle limit; default human merge | PASS | PASS — `decide review/ci/merge` encode routing; `run pause` requires all pause fields |
| V. Evidence over assertion | Results recorded only from observed outcomes | PASS | PASS — `evidence add` requires result from fixed vocabulary; skill forbids unobserved claims |
| VI. Project owns specifics | Config + defaults; validation before work; no forks | PASS | PASS — `.agent-workflow.yml` over `defaults.yml`; unknown keys rejected |
| Quality gates | Scripts tested; prompt behavior scenario-validated; install/uninstall verified on clean repo | PASS | PASS — `tests/` + `quickstart.md` |

No violations; Complexity Tracking not required.

## Project Structure

### Documentation (this feature)

```text
specs/001-harness-coordinator/
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── coord-cli.md          # helper script command contract
│   ├── config-schema.md      # .agent-workflow.yml schema + defaults
│   └── slash-command.md      # /coordinate contract and pause/report format
└── tasks.md
```

### Source Code (repository root)

```text
package/                                  # rendered by `coordinate install --harness omp|claude`
├── core/                                 # copied into the skill dir for every harness
│   ├── VERSION                           # package marker + version
│   ├── defaults.yml                      # shared config defaults (schema source)
│   ├── references/
│   │   ├── workflow.md                   # stage-by-stage procedure
│   │   ├── gates.md                      # pause events, review/CI/merge routing, pause format
│   │   └── config.md                     # config reference
│   └── scripts/
│       └── coord                         # POSIX sh helper
├── skill.md                              # shared SKILL.md body (harness-neutral)
├── harness/
│   ├── omp/skill-header.md               # → .omp/skills/coordinator/SKILL.md header
│   ├── omp/files/.omp/commands/coordinate.md
│   └── claude/skill-header.md            # → .claude/skills/coordinate/SKILL.md header
└── agent-workflow.example.yml            # starter config (installed only with --with-config)

bin/
└── coordinate                            # CLI: install / uninstall / version (symlink-safe)
package.json                              # npm package `omp-coordinator`; bin `coordinate`
README.md

tests/
├── run.sh                                # test runner
├── lib.sh                                # assertions + temp repo helpers
├── test_config.sh
├── test_run.sh
├── test_decide.sh
├── test_worktree.sh
└── test_install.sh
```

**Structure Decision**: Single package directory mirrors the install target layout so install is
a plain copy. Tests live outside `package/` so they are never installed.

## Complexity Tracking

Not applicable — no constitution violations.
