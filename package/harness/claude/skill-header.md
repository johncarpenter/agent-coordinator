---
name: coordinate
description: Drive a Linear or Jira ticket through Spec Kit, implementation, verification, Greptile/PR review, CI, merge and deployment with explicit human gates. Usage /coordinate start|status|resume|stop <ticket-id>.
argument-hint: "start|status|resume|stop <ticket-id> [decision or reason]"
disable-model-invocation: true
allowed-tools: Bash("${CLAUDE_SKILL_DIR}/scripts/coord" *)
---

# Coordinator

Coordinator request: `$ARGUMENTS`

If the action is missing or unknown, or the ticket is missing where required, reply with this
usage and take no other action:

```text
/coordinate start <ticket-id>
/coordinate status [<ticket-id>]
/coordinate resume <ticket-id> [decision]
/coordinate stop <ticket-id> [reason]
```

## Harness: Claude Code

- **Helper**: wherever this skill writes `$COORD`, type the full quoted path instead —
  `"${CLAUDE_SKILL_DIR}/scripts/coord" <args>` — as its own Bash command: no variable assignment, no
  `cd … &&` or other chaining. That exact form is pre-approved by this skill; use
  `"${CLAUDE_SKILL_DIR}/scripts/coord" -C "<dir>" …` when a command must run in the worktree.
- **Worktree access**: the run worktree is usually outside this session's working directory. Before
  editing there, ask the user to run `/add-dir <worktree>` (or to start a new Claude Code session
  inside the worktree and run `/coordinate resume <T>`), then continue.
- **References**: read `${CLAUDE_SKILL_DIR}/references/<file>` (e.g. `${CLAUDE_SKILL_DIR}/references/gates.md`).
- **GitHub**: a GitHub MCP server or the `gh` CLI, through Claude Code's normal permission prompts.
- **Spec Kit**: invoke the repository's Spec Kit skills/commands (e.g. `/speckit.specify` or
  `speckit-specify`) with the Skill tool, from the run worktree. If they are not available, read the
  command file under `.claude/` and follow its instructions.
- **Long waits**: Bash calls time out after 2 minutes by default (10 maximum). Run `greptile review`
  with a 600000 ms timeout; watch CI and deployments with `run_in_background` commands or short
  polling checks rather than one long blocking call.
- **Questions**: use AskUserQuestion for pause options when it helps; the pause message format still applies.

