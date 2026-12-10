---
description: "Task list for the harness-led development coordinator"
---

# Tasks: Harness-led Development Coordinator

**Input**: Design documents from `/specs/001-harness-coordinator/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/, quickstart.md

**Tests**: Required for helper scripts and installer by the constitution (Development Workflow & Quality Gates).

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: User story from spec.md (US1–US6)

## Phase 1: Setup

- [X] T001 Create package layout `package/.omp/commands/`, `package/.omp/skills/coordinator/{references,scripts}/`, `tests/`
- [X] T002 [P] Create `package/.omp/skills/coordinator/VERSION` (marker `agent-coordinator` + version `0.1.0`)
- [X] T003 [P] Create test harness `tests/lib.sh` (assertions, temp git repo helper) and `tests/run.sh` (runs every `tests/test_*.sh`)

## Phase 2: Foundational (blocks all stories)

- [X] T004 Write `package/.omp/skills/coordinator/defaults.yml` with every key and default from contracts/config-schema.md
- [X] T005 Implement `coord` core in `package/.omp/skills/coordinator/scripts/coord`: dispatch, exit codes, path resolution (worktree root, git common dir, state root), ticket normalization, secret-pattern check
- [X] T006 Implement YAML-subset parser, defaults merge, `config validate|show|get` (types, enums, unknown keys, unsupported constructs, secrets) in `coord`
- [X] T007 [P] Write `tests/test_config.sh` covering defaults, overrides, list replacement, unknown key, bad enum, bad int, tabs/flow-map rejection, secret key/value rejection, `get` of unknown key (exit 4)

**Checkpoint**: config layer passes tests.

## Phase 3: User Story 1 — Start a ticket run (P1) 🎯 MVP

**Goal**: `/coordinate start <ticket>` resolves the ticket via harness tools, creates an isolated run, reports before editing, and drives Spec Kit → implementation.

**Independent Test**: quickstart §3 (helper) + §4 steps 1 and 3.

- [X] T008 [US1] Implement `run new|show|get|set|stage|list` and run.env read/write (never sourced) in `coord`
- [X] T009 [US1] Implement `evidence add|list` in `coord`
- [X] T010 [US1] Implement `worktree create` (branch pattern, slug sanitize, worktree root, optional fetch, conflict exit 3) and `worktree adopt` in `coord`
- [X] T011 [P] [US1] Write `tests/test_run.sh` (new/duplicate/replace, set validation incl. forbidden fields and secrets, stage enum, evidence vocab) and `tests/test_worktree.sh` (create, existing branch → 3, adopt guards)
- [X] T012 [US1] Write `package/.omp/skills/coordinator/SKILL.md`: hard rules, capability discovery, action dispatch, start procedure (intake/readiness, identity report, Spec Kit stages, material-decision pause, implementation scope)
- [X] T013 [P] [US1] Write `package/.omp/skills/coordinator/references/workflow.md` with stage-by-stage procedure and `coord` calls per stage
- [X] T014 [P] [US1] Write `package/.omp/commands/coordinate.md` (frontmatter, argument hint, usage, delegation to skill)

## Phase 4: User Story 2 — Inspect, pause, resume safely (P1)

**Goal**: status/resume/stop with reconciliation and a uniform pause format.

**Independent Test**: quickstart §3 pause/report lines; §4 steps 2, 5, 6.

- [X] T015 [US2] Implement `run pause|resume|stop|complete|bump-cycles` with status-transition rules in `coord`
- [X] T016 [US2] Implement `worktree check` (active status, worktree, branch, origin repository) in `coord`
- [X] T017 [US2] Implement `report` (Markdown, pause block, last 10 evidence, next action) in `coord`
- [X] T018 [P] [US2] Extend `tests/test_run.sh` (transitions, pause field requirements, report content) and `tests/test_worktree.sh` (check pass + each mismatch)
- [X] T019 [US2] Add status/resume/stop procedures and reconciliation rules (read-only reconstruction) to `SKILL.md`

## Phase 5: User Story 3 — Verify and open a single PR (P2)

**Goal**: configured checks recorded as evidence; base freshness preflight; one PR per run.

**Independent Test**: quickstart §4 step 4.

- [X] T020 [US3] Document verification, base-update policy, conflict handling, and PR create-or-update (body template with ticket, acceptance criteria, evidence, spec links) in `references/workflow.md`

## Phase 6: User Story 4 — Review and CI routing (P2)

**Goal**: bounded remediation and explicit gates driven by `coord decide`.

**Independent Test**: `tests/test_decide.sh`; quickstart §3 decide lines.

- [X] T021 [US4] Implement `decide review|ci|merge` in `coord` per contracts/coord-cli.md
- [X] T022 [P] [US4] Write `tests/test_decide.sh` covering every row of the three decision tables, including config overrides
- [X] T023 [P] [US4] Write `package/.omp/skills/coordinator/references/gates.md`: pause events, Greptile score extraction rules, review/CI/merge routing via `decide`, pause/completion formats

## Phase 7: User Story 5 — Merge and deployment (P3)

**Independent Test**: quickstart §4 step 5.

- [X] T024 [US5] Document merge procedure (decide merge, authoritative branch protection, record merge SHA) and deployment observation per `release.deployment_signal` in `references/workflow.md`

## Phase 8: User Story 6 — Reuse across repos and concurrency (P3)

**Independent Test**: two configs produce different `config show`; two runs get distinct branches/worktrees (`tests/test_worktree.sh`).

- [X] T025 [P] [US6] Write `package/.omp/skills/coordinator/references/config.md` (user-facing config reference) and `package/agent-workflow.example.yml`
- [X] T026 [US6] Add concurrency test to `tests/test_worktree.sh` (two tickets, adopt refuses another run's branch)

## Phase 9: Installation & Polish

- [X] T027 Implement `bin/coordinate install` (`--here` or repo root, copy, idempotent, refuse differing files without `--force`, `--with-config`, chmod helper, symlink-safe package lookup)
- [X] T028 Implement `bin/coordinate uninstall` (VERSION-marker guard, remove installed paths only, prune empty `.omp` dirs, `--remove-config`, `--purge-state`)
- [X] T029 [P] Write `tests/test_install.sh` (clean install status, idempotence, `--here` from subdirectory, symlinked CLI, usage errors, conflict refusal, force, uninstall leaves clean tree, foreign skill guard)
- [X] T030 [P] Write `README.md` (what it is, install/uninstall, usage, config, state location, design principles)
- [X] T031 Run `sh tests/run.sh` and quickstart §2–§3; fix discrepancies; update quickstart to match observed behavior
- [X] T032 Add `package.json` (`omp-coordinator`, `bin.coordinate` → `bin/coordinate`, `files`) and `tests/test_npm.sh` (version parity, pack → global install → `install --here` works)

## Phase 10: Claude Code harness and local Greptile review

- [X] T033 Split `package/` into `core/` (shared skill files), `skill.md` (shared body), and `harness/{omp,claude}/` headers/files; render per harness in `bin/coordinate install --harness omp|claude` with detection and refusal when ambiguous
- [X] T034 Write `package/harness/claude/skill-header.md` (`/coordinate` skill, `$ARGUMENTS`, `${CLAUDE_SKILL_DIR}`, `allowed-tools` for the helper, worktree `/add-dir` guidance) and make `skill.md`/references harness-neutral
- [X] T035 Add `coord -C DIR`, `review.greptile.mode` (`pr|local`), `review_local` capability, `review_sha` field, and `decide merge --reviewed-sha/--head-sha` → `blocked:review_stale`
- [X] T036 Document the local review loop in `references/workflow.md`, `gates.md`, `config.md`
- [X] T037 Tests: per-harness install footprint/detection/uninstall, mode config, local-mode merge decisions, `-C`, `review_sha`; smoke `/coordinate status` in OMP and Claude Code

## Phase 11: Local Spec Kit specs as tickets

- [X] T038 Add `project.ticket_source` (`linear|local`) and `project.local_specs_dir`; source-aware ticket resolution (aliases, duplicate-safe), `run new` spec check + `spec_dir`, `coord spec find`, `coord capabilities`
- [X] T039 Skill/workflow: capability list from `coord capabilities`, local intake (spec folder, no readiness/write-back), skip `specify`, `.specify/feature.json`, spec-on-base check, PR spec link; config/README docs
- [X] T040 Tests: `tests/test_local_specs.sh` (lookup, ambiguity, aliases → one run, missing spec, capabilities) and `ticket_source` enum

## Dependencies

- Phase 1 → Phase 2 → all stories. US1 before US2 (shares run record). US3/US5 are documentation over US1/US2 primitives. US4 needs Phase 2 only. Phase 9 needs the package complete.
- [P] tasks touch distinct files.

## Implementation Strategy

MVP = Phases 1–4 (single run with safe pause/resume). Then US4 gates, US3/US5 procedures, US6, install.
