# Contract: `/coordinate` slash command

```text
/coordinate start <ticket-id>
/coordinate status [<ticket-id>]
/coordinate resume <ticket-id> [<decision text>]
/coordinate stop <ticket-id> [<reason>]
```

OMP exposes this as `.omp/commands/coordinate.md` delegating to the `coordinator` skill; Claude Code
exposes it as the user-invoked skill `.claude/skills/coordinate/` (`$ARGUMENTS` carries the request).
Both render the same skill body; only the harness section (helper path, tool sources, time limits)
differs.

- `status` without a ticket lists all runs (`coord run list`).
- `resume` may carry the user's decision for the pending gate (e.g. `approve`, `option B`, an answer).
- Unknown action or missing ticket → print usage; take no action.

## Behavior per action

| Action | Must | Must not |
|--------|------|----------|
| `start` | Validate config; discover capabilities; fetch ticket; check readiness; detect existing run (resume/report instead); create run + worktree; report ticket/repo/branch/worktree/next stage before editing; proceed through workflow until a gate or completion | Edit code before the identity report; create a second run/branch/PR |
| `status` | Print `coord report` plus live PR/CI/review state if a PR exists (read-only) | Mutate anything |
| `resume` | Load record; reconcile with live ticket/branch/PR/CI/review; report differences; apply the user's decision to the pending gate; continue | Repeat completed mutations; pass a gate without explicit decision text or configured policy |
| `stop` | Record stop reason; report final state and how to resume | Delete branches, worktrees, or PRs |

## Pause message format (every pause)

```markdown
## ⏸ <TICKET> paused at <stage>

**Decision needed**: <one sentence>

**Evidence**:
- <observed fact with link/ref>

**Options**:
- A — <option> (recommended: <why>)
- B — <option>

**Resume**: `/coordinate resume <TICKET> <choice>`
```

## Completion message format

```markdown
## ✅ <TICKET> <completed|stopped>

<coord report output>

**Next action**: <what the user should do, or "none">
```
