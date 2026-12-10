<!--
Sync Impact Report
- Version change: (unversioned template) → 1.0.0
- Modified principles: placeholders replaced with:
  I. Harness Owns Tools and Credentials
  II. Clean, Minimal Installation
  III. Explicit, Resumable Workflow State
  IV. Human Gates Are Real; Automation Is Bounded
  V. Evidence Over Assertion
  VI. Project Owns Its Specifics
- Added sections: Package Constraints; Development Workflow & Quality Gates; Governance
- Removed sections: none
- Templates: plan/spec/tasks templates read the constitution at runtime; no edits made here
- Deferred TODOs: none
-->

# Agent Coordinator Constitution

## Core Principles

### I. Harness Owns Tools and Credentials

The coordinator is a set of agentic instructions (slash command, skill, optional helper scripts)
executed by the host harness, initially OMP. It MUST use the MCP/tool integrations already
available in the harness session for Linear, GitHub, review tools, and similar services.

- It MUST NOT ship, install, or require its own MCP servers, API clients, or credentials.
- Helper scripts MUST NOT call Linear/GitHub APIs directly or read provider secrets.
- Project config and run state MUST NOT contain credentials, API keys, or tokens, and MUST NOT
  bind a capability to a specific MCP server name.
- A missing capability MUST stop the run before any external mutation and be reported by name.

Rationale: the user already has several connected integrations; duplicating them adds
credentials, drift, and ambiguity about which account is used.

### II. Clean, Minimal Installation

The coordinator installs into a coding project as a small set of plain files.

- Installation MUST be a copy of documented files into documented locations (e.g. a command
  file, a skill directory, an optional config file); no daemons, services, databases, global
  installs, or post-install hooks.
- Runtime dependencies MUST be limited to what the harness, Git, and a POSIX shell provide;
  any additional dependency requires a written justification in the plan.
- Installed files MUST be namespaced so they do not collide with or overwrite project files,
  and uninstalling MUST be achievable by deleting those files.
- Transient run state MUST live in a single coordinator-managed, git-ignored directory and
  MUST NOT be committed unless a repository explicitly opts in.
- Prefer prompt instructions; move a step into a deterministic script only when it needs
  guarantees the prompt cannot give, and keep each script narrow.

Rationale: adoption across many repositories depends on a footprint that is easy to review,
install, update, and remove.

### III. Explicit, Resumable Workflow State

- Every run MUST have a recorded stage, outcome, and next action.
- Resume MUST reconcile recorded state with live ticket, branch, PR, and CI/review state before
  any mutation, and MUST NOT repeat completed mutations (second PR, second branch, re-merge).
- When local state is missing, reconstruction MUST be read-only until the user confirms.
- Each run MUST use its own branch and worktree; the session MUST verify directory, branch,
  repository, and ticket match the run record before editing.

Rationale: the workflow pauses often; unsafe resume is the main way automation creates mess.

### IV. Human Gates Are Real; Automation Is Bounded

- The coordinator MUST pause on uncertainty: missing/conflicting requirements, material plan
  deviations, ambiguous or unavailable review scores, CI failures of unclear scope, configured
  merge approval, and deployment failures or new approvals.
- A gate MUST NOT be passed because a tool call or agent finished; only explicit approval or
  configured policy passes it.
- Review-fix loops and retries MUST have hard limits (default 2 fix cycles). Only safe reads
  retry automatically.
- Merge MUST default to human approval and MUST NOT occur with failing required checks or an
  unresolved gate. Tests, branch protection, and CI MUST NOT be weakened without approval.
- Each pause MUST state stage, decision needed, evidence, options with recommendation, and the
  exact resume action.

Rationale: automation handles routine transitions; humans keep judgment calls.

### V. Evidence Over Assertion

- No check, review result, merge, or deployment MAY be reported as successful unless the
  corresponding command, CI check, or signal was observed to succeed.
- Verification commands, outcomes, review findings, and deployment results MUST be recorded and
  linked from the PR alongside the ticket and spec artifacts.

Rationale: the PR is the durable shared record; unverified claims break trust in the loop.

### VI. Project Owns Its Specifics

- Test commands, required/advisory checks, risk rules, documentation expectations, branch
  conventions, merge mode, and deployment signals MUST come from repository config and project
  context, with shared defaults for omitted fields.
- Config MUST be validated before work starts; invalid or unsupported fields MUST be explained.
- Adopting a new repository MUST require only config and project context, never a coordinator
  fork.

Rationale: one coordinator across many projects with different conventions.

## Package Constraints

- Deliverables are: one slash command, one coordinator skill, a documented config schema with
  defaults, and optional narrow helper scripts. Anything else requires plan-level justification.
- Non-goals: hosted orchestration, dashboards, multi-user queues, webhook listeners in the first
  version, replacing Linear/GitHub/OMP/Spec Kit/Codex/Greptile, and repairing unrelated CI.
- Harness-specific details MUST be isolated so the workflow can later be adapted to another
  harness.

## Development Workflow & Quality Gates

- Changes follow Spec Kit: specify, clarify when needed, plan, tasks, implement.
- Plans MUST include a Constitution Check against Principles I–VI; violations require a recorded
  justification in Complexity Tracking.
- Helper scripts MUST have automated tests; prompt-driven behavior MUST be validated by a
  documented scenario run in a sample repository.
- Installation and uninstallation MUST be verified on a clean repository before release.
- Scope stays on the ticket; no unrelated cleanup.

## Governance

This constitution supersedes other practices for this repository. Amendments require a PR that
updates this file, states the version bump and rationale in the Sync Impact Report, and notes
impact on dependent templates and docs. Versioning follows semantic versioning: MAJOR for removed
or redefined principles, MINOR for added principles/sections or materially expanded guidance,
PATCH for clarifications. Every plan and review MUST check compliance; unjustified complexity is
rejected. `harness-coordinator-spec.md` is the source design reference.

**Version**: 1.0.0 | **Ratified**: 2026-12-10 | **Last Amended**: 2026-12-10
