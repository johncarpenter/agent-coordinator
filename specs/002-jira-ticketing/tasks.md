# Tasks: Jira Ticket Source

**Input**: Design documents from `specs/002-jira-ticketing/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/

**Tests**: Required — constitution: helper scripts MUST have automated tests.

## Format: `[ID] [P?] [Story] Description`

## Phase 1: Foundational (helper config)

- [x] T001 Add `jira` to `project.ticket_source` enum and new `project.jira_project str -` key in SCHEMA in package/core/scripts/coord
- [x] T002 [P] Add `jira_project: ""` default in package/core/defaults.yml
- [x] T003 Add Atlassian API token pattern (`ATATT…`) to `SECRET_AWK` in package/core/scripts/coord

**Checkpoint**: `coord config validate` accepts `ticket_source: jira`.

## Phase 2: User Story 1 — Run the coordinator on a Jira issue (P1) 🎯 MVP

### Tests

- [x] T004 [P] [US1] Create tests/test_jira.sh: ID normalisation (`proj-12` → `PROJ-12`, `MY_PROJ-7` accepted, malformed rejected), `jira_project` prefix enforcement, `linear_team` ignored, empty key accepts any, capabilities keep `ticket_read`, Linear still rejects underscores
- [x] T005 [P] [US1] Update tests/test_config.sh: `ticket_source: jira` valid, unknown source error lists `linear|jira|local`, `ATATT…` value rejected as credential

### Implementation

- [x] T006 [US1] Jira ID pattern (underscore allowed) in `norm_ticket` in package/core/scripts/coord
- [x] T007 [US1] Select prefix key by source (`linear_team` / `jira_project`) in `cmd_run_new` in package/core/scripts/coord; update header comments
- [x] T008 [US1] package/skill.md: capability table (Jira integration for `ticket_read`/`ticket_write`), `jira` in Actions list and `start` step 1, resume reconstruction wording
- [x] T009 [P] [US1] package/harness/omp/skill-header.md and package/harness/claude/skill-header.md: description says Linear or Jira ticket

**Checkpoint**: `tests/test_jira.sh` passes; agent instructions route Jira tickets.

## Phase 3: User Story 2 — Readiness from Jira labels and statuses (P2)

- [x] T010 [US2] package/core/references/workflow.md intake: Jira notes (status name for `ready_states`, labels for `ready_label`, rich-text description handling)

## Phase 4: User Story 3 — Write-back to the Jira issue (P3)

- [x] T011 [US3] package/core/references/workflow.md: Jira write-back is comments only, never status transitions; skipped when `ticket_write` missing

## Phase 5: Polish & docs

- [x] T012 [P] package/core/references/config.md: `ticket_source` row, `jira_project` row, "Jira" section
- [x] T013 [P] package/agent-workflow.example.yml: `ticket_source` comment and `jira_project` key
- [x] T014 [P] README.md: intro, requirements, "Tickets" section covering Jira
- [x] T015 Run `sh tests/run.sh` and the quickstart manual scenario

## Dependencies

T001 → T006/T007 → T004/T005 green. T008–T014 independent of code. T015 last.
