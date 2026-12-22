# Feature Specification: Jira Ticket Source

**Feature Branch**: `002-jira-ticketing`

**Created**: 2026-12-20

**Status**: Draft

**Input**: User description: "Start a branch to enable ticketing through jira, in the same manner that is enabled for linear"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Run the coordinator on a Jira issue (Priority: P1)

A developer whose team tracks work in Jira configures the project to use Jira as its ticket source
and runs `/coordinate start PROJ-123`. The coordinator reads the Jira issue (title, description,
acceptance criteria, labels, status, links, comments) through the Jira integration already
connected to the agent session, and carries it through the same workflow a Linear ticket follows:
intake, readiness, spec, implementation, verification, review, CI, merge, deployment.

**Why this priority**: This is the feature. Without it, Jira teams cannot use the coordinator.

**Independent Test**: Configure `ticket_source: jira` with a project key, start a run on an
existing Jira issue in a session with a Jira integration, and confirm the run reaches the first
human gate with the issue content correctly used in intake.

**Acceptance Scenarios**:

1. **Given** a project configured for Jira with key `PROJ`, **When** the user starts `PROJ-123`,
   **Then** the coordinator fetches that issue and creates a run for it.
2. **Given** a project configured for Jira with key `PROJ`, **When** the user starts `OTHER-5`,
   **Then** the run is refused because the issue belongs to a different project key.
3. **Given** lower-case input `proj-123`, **When** the run starts, **Then** the ID is normalised
   to `PROJ-123` as with Linear IDs.
4. **Given** a Jira-configured project, **When** no Jira integration is available in the session,
   **Then** the run stops before any external mutation and names the missing ticket capability.

---

### User Story 2 - Readiness from Jira labels and statuses (Priority: P2)

The team marks work ready using either a label or a workflow status (e.g. "Ready for Dev"). The
coordinator applies the same readiness rule as for Linear: ready when the issue has
`ready_label` or its status is in `ready_states`.

**Why this priority**: Needed for gating, but a manual start can proceed without it (existing
behaviour).

**Independent Test**: Start runs on one issue with the ready label, one in a ready status, and one
with neither; confirm the first two are ready and the third is recorded as a manual override.

**Acceptance Scenarios**:

1. **Given** an issue labelled `agent-ready`, **When** intake runs, **Then** it is considered ready.
2. **Given** an issue whose status is listed in `ready_states`, **When** intake runs, **Then** it
   is considered ready.

---

### User Story 3 - Write-back to the Jira issue (Priority: P3)

Where Linear runs optionally comment on the ticket (branch created, outcome), Jira runs do the
same on the Jira issue when a write-capable Jira integration is present.

**Why this priority**: Optional in the existing workflow; useful traceability, not blocking.

**Independent Test**: Complete a run with write access and confirm the branch and outcome comments
appear on the Jira issue; repeat without write access and confirm the run still completes.

**Acceptance Scenarios**:

1. **Given** write access, **When** the worktree is created, **Then** a comment with the branch
   name is added to the issue.
2. **Given** read-only access, **When** the run reaches a write-back step, **Then** it is skipped
   and reported, not failed.

---

### Edge Cases

- Project keys containing digits or underscores (e.g. `AB2`, `MY_PROJ`) must be accepted.
- Configuring `ticket_source: jira` without a project key: behave the same as Linear with an empty
  team (no prefix restriction) — documented, not an error.
- Issue does not exist or is not visible to the connected account: stop and report, no run created.
- Resume/reconcile reads live Jira state read-only before any mutation, as for Linear.
- Jira description in rich-text/markup formats must still yield readable intake content.
- Switching an existing project between `linear` and `jira` does not affect completed run records.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Configuration MUST accept `jira` as a value of `project.ticket_source`, alongside
  `linear` and `local`; `linear` remains the default.
- **FR-002**: Configuration MUST provide a Jira project key setting, analogous to
  `project.linear_team`, that restricts which ticket IDs are accepted.
- **FR-003**: Ticket IDs for Jira MUST follow the `KEY-NUMBER` form, be upper-cased, and be refused
  when the key does not match the configured project key.
- **FR-004**: The coordinator MUST read and update Jira issues only through integrations already
  connected to the harness session; it MUST NOT ship, require, or store Jira credentials or call
  Jira directly from helper scripts (constitution).
- **FR-005**: Readiness MUST use the existing `ready_label` / `ready_states` rule against Jira
  labels and statuses.
- **FR-006**: All workflow stages that read or optionally write the ticket for Linear MUST behave
  equivalently for Jira (intake, reconciliation on resume, branch comment, outcome comment).
- **FR-007**: A missing Jira read capability MUST stop the run before any external mutation and be
  reported by name; a missing write capability MUST only skip optional write-back steps.
- **FR-008**: Branch naming, run records, reports, and gates MUST work unchanged with Jira IDs.
- **FR-009**: Documentation (README, configuration reference, example config, skill instructions
  for every supported harness) MUST describe the Jira option alongside Linear and local.
- **FR-010**: Existing Linear and local behaviour MUST remain unchanged.

### Key Entities

- **Ticket source**: Which system the "ticket" lives in — `linear`, `jira`, or `local`.
- **Jira project key**: Prefix identifying the Jira project this repository serves (e.g. `PROJ`).
- **Jira issue**: The ticket; key, summary, description, labels, status, links, comments.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A Jira team can go from setting the ticket source to starting a first run in under
  5 minutes using only the documentation.
- **SC-002**: 100% of ticket-handling workflow steps available for Linear have a Jira equivalent or
  a documented, deliberate exclusion.
- **SC-003**: All existing Linear and local-spec automated checks pass unchanged.
- **SC-004**: IDs from a foreign project key are refused in 100% of attempts.
- **SC-005**: No configuration file, run record, or helper script contains Jira credentials.

## Assumptions

- Jira is reached via whatever Jira/Atlassian integration (e.g. an MCP) the user has connected,
  exactly as Linear is today; no specific server name is bound.
- Both Jira Cloud and Data Center are supported insofar as the connected integration supports them.
- One Jira project key per repository, mirroring one Linear team per repository.
- Write-back is limited to comments, as for Linear; no automatic Jira status transitions.
- Jira sprints, epics, story points, and custom fields are out of scope beyond being readable
  intake context.
