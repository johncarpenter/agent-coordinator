---
name: coordinator
description: Drive a Linear or Jira ticket through Spec Kit, implementation, verification, Greptile/PR review, CI, merge and deployment with explicit human gates. Used by /coordinate start|status|resume|stop <ticket-id>.
---

# Coordinator

## Harness: OMP

- **Request**: given by the `/coordinate` command as `<action> <ticket> [text]`.
- **Helper**: resolve once from the session's starting checkout and reuse the absolute path everywhere,
  including inside the run worktree:
  `COORD="$(git rev-parse --show-toplevel)/.omp/skills/coordinator/scripts/coord"`
- **References**: read `skill://coordinator/references/<file>` (e.g. `skill://coordinator/references/gates.md`).
- **GitHub**: the harness `github` tool, `pr://` / `issue://` URLs, or a GitHub MCP; `gh` via the shell
  is acceptable when the harness approves the call.
- **Spec Kit**: run a Spec Kit command by reading `.omp/commands/speckit.<name>.md` in the run worktree
  and executing its instructions with the stated arguments.
- **Long waits**: use run-watching tools or background jobs for CI, reviews, and `greptile review`
  (can take 10+ minutes).

