# Feature Specification: Harness-led Development Coordinator

**Feature Branch**: `001-harness-coordinator`

**Created**: 2026-12-10

**Status**: Draft

**Input**: User description: "@harness-coordinator-spec.md — a reusable, harness-led workflow that takes a prepared Linear ticket through specification, implementation, verification, pull request review, and deployment, stopping for human judgment at defined exceptions. Entry point `/coordinate start <ticket-id>`; uses the harness's existing tool integrations; project-specific policy lives in repository config."

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Start a ticket run from its identifier (Priority: P1)

A developer working in the harness types `/coordinate start JOTIN-123`. The coordinator finds the ticket using whichever ticket-tracker integration is already connected to the session, identifies the target repository, reads that repository's workflow configuration and project context, checks readiness, creates an isolated branch and working copy, and reports the selected ticket, repository, branch/working copy, and next stage before changing any code. It then proceeds through specification, clarification (only when needed), planning, task breakdown, and implementation.

**Why this priority**: Removing manual context-carrying from ticket to implementation is the core value; every later stage depends on a correctly resolved, isolated run.

**Independent Test**: In a repository with a valid workflow config and one connected ticket-tracker integration, start a run for a ready ticket and confirm the coordinator reports the correct ticket/repository/branch, produces spec, plan, and task artifacts, and implements changes in the isolated working copy—without any coordinator-specific credential.

**Acceptance Scenarios**:

1. **Given** a valid ticket ID and exactly one connected ticket-tracker integration, **When** the user runs `/coordinate start <ticket-id>`, **Then** the coordinator retrieves the correct ticket without asking for a separate credential.
2. **Given** ticket metadata that maps to more than one repository, **When** the run starts, **Then** the coordinator asks the user to choose and makes no changes until answered.
3. **Given** a ticket that lacks the configured ready state/label, **When** the user starts it manually, **Then** the label requirement may be bypassed but readiness checks (sufficient, non-contradictory information) still run.
4. **Given** a ticket with missing or contradictory requirements, **When** intake or specification runs, **Then** the coordinator pauses with focused questions.
5. **Given** a plan that introduces a material product, architecture, security, data, migration, or cost decision outside configured autonomy, **When** planning completes, **Then** the coordinator pauses for review; otherwise it continues without a redundant approval prompt.
6. **Given** a required capability (ticket read, code-host access) is not available in the session, **When** the run starts, **Then** the coordinator stops before mutating any external state and names the missing capability.

---

### User Story 2 - Inspect, pause, and resume a run safely (Priority: P1)

A developer runs `/coordinate status`, `/coordinate resume`, or `/coordinate stop` for a ticket. The coordinator loads the recorded run state, reconciles it against the live ticket, branch, pull request, and check/review state, and only then acts. Every pause reports the current stage, the decision needed, concise evidence, options with a recommendation, and the exact resume action.

**Why this priority**: The workflow will routinely pause for human judgment; without reliable resume, automation creates duplicate branches/PRs or unclear states, which is the problem being solved.

**Independent Test**: Pause a run mid-workflow, then resume it; confirm no second branch or PR is created, and that a status request reports stage, evidence, and next action.

**Acceptance Scenarios**:

1. **Given** an active run with an open PR, **When** the user resumes, **Then** the coordinator checks live state and does not open a second PR or repeat any completed mutation.
2. **Given** an existing active run for a ticket, **When** the user issues `start` for the same ticket, **Then** the coordinator resumes or reports the existing run instead of creating a duplicate.
3. **Given** local run state is missing, **When** the user resumes, **Then** the coordinator reconstructs state read-only from the ticket and code host and reports the reconciliation before any mutation.
4. **Given** the session's working directory, branch, repository, or ticket do not match the run record, **When** any editing step would begin, **Then** the coordinator stops.
5. **Given** any run, **When** the user requests status, **Then** the response includes current stage, latest evidence, any pending decision, and the next action.

---

### User Story 3 - Verify and open a single reviewable pull request (Priority: P2)

After implementation, the coordinator runs the repository's configured local checks, records each command and outcome, checks the branch against the current base for staleness/conflicts, updates it per policy, and creates or updates one pull request linked to the ticket containing a summary, acceptance criteria, verification results, and links to the specification artifacts.

**Why this priority**: Produces the reviewable deliverable; depends on Story 1 but is independently valuable even without automated review handling.

**Independent Test**: Complete an implementation in a pilot repository and confirm exactly one PR exists, linked to the ticket, with recorded verification evidence that matches actual command outcomes.

**Acceptance Scenarios**:

1. **Given** configured verification commands, **When** verification runs, **Then** each command, result, and output summary is recorded, and no check is reported as passing unless it actually passed.
2. **Given** the branch is behind the base, **When** preparing the PR, **Then** the coordinator updates it per configured policy and reruns affected checks.
3. **Given** a base conflict not safely attributable to the task, **When** updating the branch, **Then** the coordinator pauses.
4. **Given** an existing PR for the run, **When** the PR step runs again, **Then** the existing PR is updated rather than a new one opened.

---

### User Story 4 - Route review and CI signals with bounded remediation (Priority: P2)

The coordinator observes CI checks and automated review signals (Codex, Greptile). It fixes actionable findings for low scores within a bounded number of cycles, pauses for manual review on a score of 4, treats a score of 5 as merge-eligible only when all other gates pass, and classifies CI failures as change-related, configured advisory, or uncertain.

**Why this priority**: Automates the highest-volume handoff (review/fix loops) while keeping humans on judgment calls.

**Independent Test**: Simulate PRs receiving review scores of 2, 4, and 5 and a mix of CI outcomes; confirm routing matches configuration and that fix cycles stop at the configured limit.

**Acceptance Scenarios**:

1. **Given** a review score of 1–3, **When** review completes, **Then** the coordinator addresses actionable findings, replies/resolves comments, and requests re-review, up to the configured cycle limit (default 2), then pauses if the score is still 1–3.
2. **Given** a score of 4, **When** review completes, **Then** the coordinator pauses with accepted findings, unresolved findings, and suggested manual checks, and continues only after explicit user approval.
3. **Given** a score of 5 but a failing required check or a human-merge policy, **When** evaluating merge, **Then** the coordinator does not merge.
4. **Given** the score cannot be retrieved or its meaning is unclear, **When** review is evaluated, **Then** the coordinator does not infer a score and pauses with what it observed.
5. **Given** a failing check plausibly caused by the change, **When** CI completes, **Then** the coordinator fixes it and reruns relevant checks.
6. **Given** a failing check that the repository config explicitly marks advisory and branch protection permits merge, **When** CI completes, **Then** it is reported as advisory only.
7. **Given** a failure of uncertain cause or scope, **When** CI completes, **Then** the coordinator pauses with the failing check, evidence, likely relation to the diff, and a proposed next action, and does not weaken tests, alter branch protection, or broadly rewrite CI.

---

### User Story 5 - Merge and observe deployment (Priority: P3)

When all gates pass, the coordinator merges according to policy (human approval by default; auto-merge only when explicitly configured), then observes the configured deployment signal and reports the result with a link.

**Why this priority**: Completes the end-to-end flow but is lowest risk to defer; manual merge remains viable.

**Independent Test**: With merge mode set to human approval, confirm the coordinator pauses before merge; with auto-merge configured and all gates green, confirm it merges and reports the observed deployment outcome.

**Acceptance Scenarios**:

1. **Given** the default merge policy, **When** all gates pass, **Then** the coordinator pauses for human merge approval.
2. **Given** a successful merge, **When** deployment has not been observed, **Then** the coordinator does not claim deployment succeeded.
3. **Given** a deployment failure or a deployment step requiring new approval, **When** observed, **Then** the coordinator pauses and reports it.

---

### User Story 6 - Reuse across repositories and concurrent tickets (Priority: P3)

A second repository with different test, check, and deployment conventions adopts the coordinator by adding its own config and project context only. Several tickets can run at once, each in its own branch, working copy, and coding session.

**Why this priority**: Multiplies value but builds on the single-run workflow.

**Independent Test**: Run the coordinator in two repositories with different configs and confirm each uses its own commands and signals; run two tickets concurrently and confirm their files and branches never overlap.

**Acceptance Scenarios**:

1. **Given** a second repository with its own config, **When** a run starts there, **Then** its verification commands, required checks, and deployment signal are used without modifying the coordinator.
2. **Given** two active tickets, **When** both run, **Then** each has a unique branch and working copy and no two coding sessions share a working directory or branch.

---

### Edge Cases

- Multiple connected ticket-tracker integrations: use the harness's default selection; ask if the choice changes the workspace/account and is ambiguous.
- Tool timeout or transient failure: retry safe reads automatically; retry mutations only a bounded number of times and only after checking current state.
- A tool or agent requests approval mid-run: surface it to the user and wait.
- Repository config is invalid or contains unsupported fields: explain the problem before starting work.
- Repository config contains anything resembling credentials or secrets: reject it.
- Shared mutable resources (dev database, fixed local port) across concurrent runs: require project-specified isolation or serialize.
- Failures unrelated to the ticket (broad CI/infrastructure breakage): compare with baseline/flaky guidance; pause rather than attempt broad repair.
- User issues `stop`: run is marked stopped with reason; no further mutations occur until resumed.

## Requirements *(mandatory)*

### Functional Requirements

**Entry and tool use**

- **FR-001**: The coordinator MUST be invoked from within the harness via `start`, `status`, `resume`, and `stop` actions, with the ticket ID as the only required input to `start`.
- **FR-002**: The coordinator MUST use the ticket-tracker, code-host, and review integrations already available in the harness session and MUST NOT require its own credentials or provide replacement integrations.
- **FR-003**: When a required capability is unavailable, the coordinator MUST stop before mutating external state and name the missing capability; it MUST NOT fall back to an unconfigured alternate connection.

**Intake**

- **FR-004**: The coordinator MUST read the ticket, linked requirements/design documents, acceptance criteria, labels, and repository context.
- **FR-005**: The coordinator MUST resolve exactly one repository from ticket metadata, links, or configured mapping, and ask the user when more than one matches.
- **FR-006**: The coordinator MUST confirm the ticket is in the configured ready state or carries the configured ready label; manual start MAY bypass the label but MUST NOT bypass content readiness checks.
- **FR-007**: Before any code change, the coordinator MUST report the selected ticket, repository, branch/working copy, and next stage.

**Isolation and run records**

- **FR-008**: Each run MUST use a unique branch and isolated working copy, following the repository's branch naming convention when configured.
- **FR-009**: Before editing, the coordinator MUST verify the working directory, branch, repository, and ticket match the run record, and stop on mismatch.
- **FR-010**: The coordinator MUST detect an existing active run for a ticket and resume or report it rather than creating duplicate branches or PRs.
- **FR-011**: Each run MUST persist: ticket ID, repository, run ID, current stage, timestamps, pause/terminal reason, branch/working copy, latest commit, specification artifact locations, verification commands and outcomes, PR link, review score/findings, CI status, merge commit, deployment result, and pending decision with resume instructions.
- **FR-012**: Run state MUST be stored locally outside committed source by default and MUST NOT contain credentials.
- **FR-013**: When local state is missing, the coordinator MUST reconstruct it read-only from the ticket tracker and code host and report the reconciliation before any mutation.
- **FR-014**: Resume MUST check live ticket, branch, PR, and CI/review state before acting and MUST NOT repeat completed mutations.

**Specification and implementation**

- **FR-015**: The coordinator MUST run the repository's specification workflow (specify, clarify when needed, plan, tasks, consistency analysis when configured, implement) using the ticket and project context.
- **FR-016**: The coordinator MUST pause with focused questions when clarification is required and MUST continue without a redundant approval prompt when it is not.
- **FR-017**: The coordinator MUST pause when the plan introduces a material product, architecture, security, data, migration, or cost decision outside configured autonomy.
- **FR-018**: Implementation MUST follow repository instructions, update documentation as required by config, and MUST NOT expand into unrelated cleanup.

**Verification and pull request**

- **FR-019**: The coordinator MUST run configured local checks and record command, result, and output summary for each, and MUST NOT report a check as passing unless it passed.
- **FR-020**: Before opening a PR, the coordinator MUST check the branch against the current base, update it per configured policy, resolve conflicts only when safely attributable to the task (otherwise pause), and rerun affected checks.
- **FR-021**: The coordinator MUST create or update exactly one PR per run, linked to the ticket, containing summary, acceptance criteria, verification results, and links to specification artifacts; it MAY open it as a draft to trigger remote checks.

**Review and CI**

- **FR-022**: The coordinator MUST observe CI and automated review status (including Greptile score when available).
- **FR-023**: For score 1–3 the coordinator MUST address actionable findings, respond to comments, and request re-review, limited to the configured cycle count (default 2), then pause if unresolved.
- **FR-024**: For score 4 the coordinator MUST pause with accepted findings, unresolved findings, and suggested manual checks, and continue only on explicit user approval.
- **FR-025**: A score of 5 MUST make a run merge-eligible only when required checks are green, no blocking review comments remain, and merge policy permits.
- **FR-026**: An unavailable or ambiguous score MUST cause a pause; the coordinator MUST NOT infer a score.
- **FR-027**: CI failures MUST be classified as change-related (fix and rerun), configured advisory (report only, when config and branch protection allow), or uncertain (pause with evidence and proposal).
- **FR-028**: The coordinator MUST NOT weaken or delete tests, change branch protection, or broadly rewrite CI without explicit approval.

**Merge and deployment**

- **FR-029**: Merge MUST default to human approval; auto-merge is permitted only when explicitly configured and all gates pass. The code host's required checks, branch protection, and merge queue are the authoritative merge gate.
- **FR-030**: After merge the coordinator MUST observe the configured deployment signal and report the result with a link when available, and MUST NOT claim deployment success from merge alone.

**Pauses and reporting**

- **FR-031**: The coordinator MUST pause for: missing/conflicting requirements or unresolved clarification; material plan deviation; score 4, unresolved significant review feedback, or unavailable/ambiguous score; CI failures of unclear scope or proposed CI/test policy changes; human merge approval; deployment failure or new deployment approvals; tool approval requests.
- **FR-032**: Every pause MUST report current stage, decision needed, concise evidence, options with a recommendation, and the exact resume action; every completion MUST report final state, evidence, and next action.
- **FR-033**: A configured human gate MUST NOT be passed merely because a tool call or agent finished.

**Configuration**

- **FR-034**: Each repository MAY provide a workflow config covering project mapping, base branch, ready label, branch pattern, specification workflow settings, verification commands, required and advisory checks, documentation expectations, review routing and cycle limits, merge mode, and deployment signal; shared defaults apply to omitted fields.
- **FR-035**: The coordinator MUST validate the config and explain invalid or unsupported fields before starting work.
- **FR-036**: Config MUST NOT contain credentials or bind capabilities to a specific integration name; it MAY declare the logical capabilities needed.
- **FR-037**: Retries MUST be automatic only for safe reads; mutations MUST use bounded retries preceded by a current-state check.

**Installation**

- **FR-038**: The coordinator MUST install into a project by copying a small, documented set of namespaced files, with no services, databases, global installs, or post-install hooks, and MUST refuse to overwrite differing existing files unless forced.
- **FR-039**: Uninstalling MUST remove exactly the installed files and leave all other project files untouched; transient run state MUST never appear in the project's tracked or untracked working files.

**Harnesses and local review**

- **FR-040**: The coordinator MUST be installable for OMP or Claude Code from one shared set of workflow instructions; the installer MUST choose the harness explicitly or by unambiguous detection, and refuse to guess otherwise.
- **FR-041**: A repository MUST be able to select local Greptile review (`review.greptile.mode: local`), where the branch is reviewed with the user's signed-in Greptile CLI before the PR is opened and the PR receives no Greptile review; the same 1–5 score routing and fix-cycle limit apply.
- **FR-042**: In local review mode a score MUST apply only to the commit it reviewed; merge MUST be blocked while the PR head differs from the reviewed commit.
- **FR-043**: A repository MUST be able to use local Spec Kit feature folders as its tickets (`project.ticket_source: local`) with no ticket service: the user names a spec by folder name or a unique alias, each spec has at most one non-completed run regardless of alias, the specify stage is skipped, and no status is written back.

### Key Entities

- **Ticket**: The work item in the tracker; identifier, description, acceptance criteria, labels, state, links to requirements and repository.
- **Run**: One coordinated attempt on a ticket; run ID, stage, status (active, paused, stopped, completed, failed), timestamps, pause reason, pending decision, resume action.
- **Repository Workflow Config**: Per-repository policy; verification commands, required/advisory checks, review routing, merge mode, deployment signal, naming conventions.
- **Working Copy**: The isolated branch and checkout bound to one run; path, branch, latest commit.
- **Evidence Record**: Verification command outcomes, review scores/findings, CI results, merge commit, deployment result, specification artifact locations.
- **Pull Request**: The single reviewable change for a run, linked to the ticket.
- **Human Gate**: A defined pause point requiring explicit user decision before continuing.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A developer can start a run with only a ticket ID and reach a reported "ticket/repository/branch/next stage" summary in under 2 minutes, with zero additional credential setup.
- **SC-002**: For ready tickets with no blockers, 100% of runs proceed from start to an open, ticket-linked PR without manual handoffs between tools.
- **SC-003**: Across resumed runs, 0 duplicate branches or PRs are created.
- **SC-004**: 100% of pauses include stage, decision needed, evidence, recommendation, and resume action.
- **SC-005**: 0 merges occur with failing required checks, an unresolved human gate, or (under default policy) without human approval.
- **SC-006**: Automated review-fix loops never exceed the configured cycle limit.
- **SC-007**: 0 reported "passing" checks or "successful" deployments lack a corresponding observed result.
- **SC-008**: A second repository with different conventions is onboarded by adding only its config and project context, with no coordinator changes.
- **SC-009**: Manual coordination effort between ticket intake and merge-ready PR is reduced by at least 50% as reported by the user over the pilot.
- **SC-010**: 0 credentials appear in project config or run records.
- **SC-011**: Installing into, and uninstalling from, a clean repository each complete with one command and leave `git status` showing only the installed files (install) or no changes (uninstall).
- **SC-012**: The same ticket workflow runs from `/coordinate` in both OMP and Claude Code with no change other than the install's `--harness` choice.

## Assumptions

- The first target harness is OMP; the design should remain adaptable to other harnesses.
- The harness session already has authenticated ticket-tracker (Linear), code-host (GitHub), and review (Greptile/Codex) integrations available.
- Repositories use Spec Kit for specification; repositories without it are out of scope for the first version.
- Greptile scores use a 1–5 scale where 5 is best.
- "Material" plan deviation criteria will use the listed categories (product, architecture, security, data, migration, cost) until refined per project.
- Delivery is staged: (1) single-run start/status/resume/stop with config validation; (2) verification, PR, CI/review loop and gates; (3) concurrent runs, multi-project, optional ready-label trigger.
- Out of scope: hosted service, dashboard, multi-user queue, replacing existing tools, automatic resolution of product ambiguity, broad unrelated CI repair, credential management.
- Herdr is the preferred local session/working-copy manager but users may prepare a working copy manually.
- Open implementation choices (command packaging, config format/schema, how review scores are exposed, state storage format, pilot repositories) are deferred to planning.
