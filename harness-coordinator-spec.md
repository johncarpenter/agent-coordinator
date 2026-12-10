# Harness-led Development Coordinator

**Status:** Draft for implementation handoff  
**Date:** 2026-12-10  
**Intended first harness:** OMP (oh-my-pi), with a design that can later be adapted to another harness

## 1. Summary

Build a reusable, harness-led workflow that takes a prepared Linear ticket through specification, implementation, verification, pull request review, and deployment while stopping for human judgment at defined exceptions.

The coordinator is not a separate agent runtime and does not own Linear, GitHub, or review-tool credentials. It is an OMP slash command that starts an AI-orchestrated workflow, supported by reusable skill instructions and optional deterministic helper scripts. The harness receives a ticket identifier, discovers and uses the MCP/tool integrations already available in that session, and drives the workflow. This avoids hard-coding one of the user's several Linear MCP integrations into a standalone coordinator.

The user-facing entry point is conceptually:

```text
/coordinate start JOTIN-123
```

The harness resolves `JOTIN-123` through an available Linear tool, identifies the repository, reads its local workflow configuration and project context, then proceeds. It must not require a separate Linear API key or duplicate MCP configuration.

### What the coordinator package contains

- **Slash command:** user-facing entry point and argument handling, e.g. `commands/coordinate.md` for OMP's file-based command mechanism.
- **Coordinator skill:** reusable instructions for the state sequence, tool discovery, decisions, pause/resume behavior, and reporting. The slash command should invoke/follow these instructions; the skill is not another service.
- **Existing MCPs/tools:** Linear, GitHub, Greptile, and any other connected capabilities, selected and called by the harness. The coordinator should inspect available tools and use the appropriate capability. It must not install or implement replacement MCP servers as part of the default design.
- **Project config/context:** repository-specific workflow policy, project instructions, and test/deploy conventions.
- **Optional helper scripts:** narrow, deterministic operations such as validating config, creating/checking a worktree, or persisting run state. Scripts should not make independent Linear/GitHub API calls or own credentials when the harness already supplies those capabilities.

The slash command is therefore a prompt-driven orchestration entry point: the AI is expected to carry out workflow steps by calling the harness's tools and invoking project skills. It is not, by itself, a deterministic workflow engine. Critical gates must be stated explicitly, checked against tool results, and recorded before proceeding. If later experience shows a step is unreliable or needs strict guarantees, move that specific step into a script or harness extension rather than replacing the whole workflow with a new coordinator service.

## 2. Problem

The current process works but requires the user to manually carry context and completion signals between Linear, OMP/Spec Kit, GitHub, Codex review, Greptile, CI, merge, and deployment. This creates repeated coordination work and makes it easy to miss a handoff or leave a run in an unclear state.

The intended result is to automate routine transitions and keep human attention for ambiguity, plan changes, high-risk review findings, and CI failures that need judgment.

## 3. Goals

1. Start work from a ticket identifier supplied to the harness.
2. Let the harness use its existing MCP and tool connections for Linear, GitHub, and other services.
3. Run the existing Spec Kit flow: specify, clarify when necessary, plan, tasks, implement.
4. Create an isolated branch/worktree and produce a reviewable pull request with test and documentation evidence.
5. Observe available CI and review signals, including Greptile's score when available.
6. Automatically handle bounded, low-risk remediation and pause at explicit human gates.
7. Support project-specific commands and policies through repository configuration, without forking the coordinator for each project.
8. Persist enough run state and evidence to resume safely after a pause or interrupted session.

## 4. Non-goals for the first version

- Replacing Linear, GitHub, OMP, Spec Kit, Codex, or Greptile.
- Building a hosted orchestration service, dashboard, or multi-user job queue.
- Running work without the harness having access to the required MCP/tool integrations.
- Automatically resolving product ambiguity or approving a meaningful change to the agreed plan.
- Allowing an agent to merge when required checks are failing or a human gate is unresolved.
- Automatically repairing broad CI/test infrastructure failures unrelated to the ticket.

## 5. Design principles

- **Harness owns tools:** MCP discovery, selection, authentication, and calls remain within OMP (or the active harness). The coordinator instructs the harness to use available tools; it does not implement a competing Linear/GitHub MCP client.
- **Project owns its specifics:** test commands, required checks, risk rules, documentation expectations, and deploy signals live in each repository's config.
- **Workflow is explicit:** every run has a known stage, outcome, and next action.
- **Pause on uncertainty:** missing tools, ambiguous requirements, conflicting state, or uncertain failures produce a concise escalation instead of guessed actions.
- **Bound automation:** automated review-fix loops and retries have hard limits.
- **Evidence travels with the PR:** link the ticket, spec artifacts, checks, review summaries, and deployment result.
- **Human approval is a real gate:** do not continue through a configured gate merely because a tool call or agent has completed.

## 6. User experience

### Start

```text
/coordinate start <ticket-id>
```

The ticket ID is the only required user input. The harness:

1. Checks which Linear, GitHub, and repository tools it can use.
2. Fetches the ticket through the selected available Linear integration.
3. Resolves the repository from ticket metadata, links, or configured project mapping. If multiple repositories match, ask the user.
4. Reads repository-level coordinator config and project context.
5. Reports the selected ticket, repository, branch/worktree, and next stage before making code changes.

### Concurrent tickets

- Each active ticket gets a unique branch, Git worktree, and coding OMP session. Never run two coding sessions for different tickets against the same working directory or branch.
- Herdr is the preferred local session/worktree manager. A dispatcher session may create the worktree and start a coding session rooted in it; alternatively, the user may start OMP directly in a prepared worktree and invoke `/coordinate start <ticket-id>` there.
- The coding session must verify its working directory, branch, repository, and ticket association before editing. If they do not match the run record, stop.
- Concurrent tickets may share the repository's Git object database through worktrees, but their checked-out files and branches remain isolated. Shared mutable resources (such as a dev database or fixed local port) require project-specific isolation or serialized execution.
- Before creating a run, detect an existing active run for the same ticket and resume or report it; do not silently create duplicate branches/PRs.

### Continue and inspect

The workflow should support equivalent commands or prompts:

```text
/coordinate status <ticket-id>
/coordinate resume <ticket-id>
/coordinate stop <ticket-id>
```

Resume must load recorded state and check the live ticket, branch, PR, and CI/review state before taking an action. It must not blindly repeat a completed mutation such as opening a second PR or re-merging.

## 7. Workflow and gates

### A. Intake and readiness

- Read the ticket, relevant linked PRD/design, acceptance criteria, labels, and repo/project context.
- Confirm the ticket is in a configured ready state or has the configured `agent-ready` label. Manual `start` may be allowed to bypass the label, but must not bypass the readiness checks.
- Confirm the ticket has enough information to begin. Ask the user if required inputs are absent or contradictory.
- Establish a run record and isolated branch/worktree. Use the repository's prescribed branch convention when configured.

### B. Spec Kit

- Run the repository's Spec Kit commands through OMP.
- Generate/update the specification, plan, and task list using the ticket and local constitution/context.
- Run the configured consistency/analyze step when present.
- If clarification is needed, pause and present focused questions. If no clarification is needed, continue without a redundant approval prompt.
- If the plan introduces a material product, architecture, security, data, migration, or cost decision outside configured autonomy, pause for review.

### C. Implementation

- Execute the approved task list in the isolated worktree.
- Follow repo instructions, coding standards, and project-specific commands.
- Update documentation required by the project config.
- Do not expand scope to unrelated cleanup.

### D. Verification and PR

- Run configured local checks and record command, result, and relevant output summary.
- Before opening a PR, fetch the current base branch and check whether the task branch is behind or has conflicts. Rebase/merge the base only according to configured policy; if conflicts occur, resolve only when safely attributable to the task, otherwise pause. Rerun affected checks after updating the branch.
- Create or update a single PR linked to the ticket; include a concise summary, acceptance criteria, verification results, and links to the spec artifacts.
- Prefer opening a draft PR once the implementation is coherent if doing so helps trigger remote CI or review tools. The pre-PR check is a freshness/conflict preflight, not the authoritative mergeability decision.
- Do not report tests as passing unless the corresponding command or CI check actually passed.

### E. Review and remediation

- Observe Codex and Greptile review status through available tools or PR state.
- For Greptile score 1–3: address actionable findings, reply/resolve comments as appropriate, and request another review. Limit to a configured number of cycles (default: 2). If the score remains 1–3 after the limit, pause for the user.
- For score 4: pause for manual code review and testing. Summarize accepted findings, unresolved findings, and suggested manual checks. Continue only after explicit user approval.
- For score 5: eligible to proceed to merge only if required CI checks are green, no blocking review comments remain, and repository merge policy permits it.
- If the score cannot be retrieved or its meaning is unclear, do not infer a score; pause and report what was observed.

### F. CI failure handling

- If a failing check is plausibly caused by the change, fix it and rerun the relevant checks.
- If failure appears unrelated or pre-existing, compare against available baseline/history and known flaky-test guidance.
- A known non-blocking check may be reported as advisory only when the repository config explicitly identifies it as such and branch protection allows merge.
- Do not weaken/delete tests, change branch protection, or broadly rewrite CI to make a run pass without explicit approval.
- When the cause or scope is uncertain, pause with the failing check, evidence, likely relation to the diff, and a proposed next action.

### G. Merge and deployment

- Merge only under the configured policy. The first version should default to human approval before merge; an explicit project policy may permit auto-merge after a 5/5 review and green required checks.
- Treat GitHub's PR checks, branch protection, and (if enabled) merge queue as the authoritative merge gate. A pre-PR local check cannot guarantee that the PR will remain current or pass checks against the eventual target branch.
- After merge, observe the configured deployment workflow or signal.
- Report the deployment result and link to the deployment run or environment when available.
- Never claim deployment succeeded based only on a successful merge.

## 8. Human approval events

The coordinator must pause for:

- Missing or conflicting requirements, or unresolved Spec Kit clarification.
- A material deviation from the ticket or an unapproved plan decision.
- Greptile score 4, unresolved significant review feedback, or a score unavailable/ambiguous.
- CI failures with unclear scope or a proposed change to CI/test policy.
- Merge when human merge approval is configured.
- Deployment failure or any deployment action requiring an approval not already granted by the repo's normal workflow.

Each pause should contain: current stage, decision needed, concise evidence, options/recommendation, and the exact resume action.

## 9. Project configuration

Each participating repository may include `.agent-workflow.yml`. Shared coordinator defaults apply when a field is omitted. The coordinator should validate the config and explain invalid or unsupported fields before starting work.

Illustrative config (field names are proposed, not yet a committed schema):

```yaml
version: 1

project:
  linear_team: JOTIN
  github_repository: org/repository
  base_branch: main
  ready_label: agent-ready
  branch_pattern: "agent/{ticket-id}-{slug}"

harness:
  spec_workflow: speckit
  constitution: .specify/memory/constitution.md
  analyze_before_implementation: true

verification:
  commands:
    - "pnpm lint"
    - "pnpm test"
    - "pnpm build"
  required_ci_checks:
    - build
    - unit-tests
  advisory_ci_checks: []
  documentation: "Update docs when user-visible behavior or operations change"

review:
  greptile:
    enabled: true
    score_1_to_3: fix_and_rerun
    max_fix_cycles: 2
    score_4: human_review
    score_5: eligible_for_merge

release:
  merge_mode: human_approval  # human_approval | auto_when_eligible
  deployment_signal: github_actions
```

Configuration must not contain MCP credentials, API keys, or provider secrets. Tool selection remains a harness responsibility. Project config may state which logical capabilities are needed (e.g. Linear issue read, GitHub PR/check access, Greptile review status), but not bind those capabilities to one MCP server name.

## 10. Run state and artifacts

Each run should persist:

- Ticket ID and resolved repository.
- Run ID, current stage, timestamps, and terminal/pause reason.
- Branch/worktree path and latest commit SHA.
- Spec/plan/task artifact paths.
- Local verification commands and outcomes.
- PR URL, review score/findings, CI status, merge SHA, and deployment result as observed.
- Pending human decision and resume instructions.

Prefer a small local state file under a coordinator-managed run directory, with ticket and PR links as the shared record. Do not commit transient run state unless a repo explicitly wants it. The PR should contain durable review evidence and links to project artifacts. State should be safe to reconstruct from Linear/GitHub when local state is missing, but reconstruction must be read-only until confirmed.

## 11. Failure behavior

- **No suitable MCP tool:** stop before mutating external state; tell the user which capability is missing. Do not switch to a direct API client or alternate connection without configuration/authorization.
- **Multiple candidate tools:** use the harness's configured/default selection; if tool choice changes which workspace or account is used and is ambiguous, ask the user.
- **Tool timeout/transient failure:** retry only safe reads automatically; use bounded retries for mutations and check current state before retrying.
- **Lost/unknown run state:** inspect live ticket, branch, PR, checks, and comments; report reconciliation before resuming mutations.
- **Agent blocked or tool asks for approval:** surface the approval request to the user and wait.

## 12. Acceptance criteria

1. Given a valid ticket ID and one available Linear MCP integration, `/coordinate start <ticket-id>` retrieves the correct ticket without requiring a coordinator-specific Linear credential.
2. The coordinator resolves one repository from ticket/config context or asks when ambiguous.
3. It reads repo config and uses that repo's Spec Kit context and verification commands.
4. It creates an isolated branch/worktree and avoids duplicate branches/PRs on resume.
5. It proceeds automatically through specification, planning, tasks, implementation, verification, and PR creation when there are no configured blockers.
6. It pauses with actionable questions when ticket/spec clarification is required.
7. Greptile score routing follows configured behavior, with bounded fix cycles and explicit 4/5 handling.
8. A score of 5 alone is insufficient to merge when required CI is failing or merge policy requires human approval.
9. CI failures are classified as change-related, configured advisory, or uncertain; uncertain failures pause rather than triggering broad cleanup.
10. Every pause and completion reports current state, evidence, and the next action.
11. A second repository with different test/deploy conventions can use the same coordinator by changing only repo config and project context.
12. No credentials are stored in project config or run artifacts.

## 13. Suggested implementation slices

### Slice 1: Harness-native coordinator

- Implement as an OMP slash command plus reusable coordinator skill, not a standalone daemon or new MCP server.
- Support `start`, `status`, `resume`, and `stop` for one active ticket run at a time.
- Discover and use the harness's existing Linear/GitHub tools.
- Add config validation and a clear state/evidence report.
- Start manually with a ticket ID; no webhook listener.

### Slice 2: Reliable PR loop

- Add project-defined verification commands and PR creation.
- Observe GitHub CI and Codex/Greptile review signals.
- Add bounded review remediation and the human approval gates.

### Slice 3: Multi-project and background intake

- Support multiple simultaneous ticket runs, isolated worktrees, and run recovery.
- Add optional Linear `agent-ready` webhook/poll trigger only if desired.
- Keep the harness as the MCP/tool owner even if a lightweight local dispatcher is added.

## 14. Open implementation decisions

These are implementation choices for the handoff, not blockers to the workflow design:

- Exact OMP command/extension mechanism and packaging/distribution.
- Whether project config is YAML or TOML and final schema validation approach.
- How Greptile score and review completion are exposed in the connected GitHub/Greptile tools.
- Exact risk criteria for a "material" plan deviation.
- Which repositories, CI checks, and deployment signals are first pilot targets.
- Whether slice 1 uses local state files or a small SQLite database.

