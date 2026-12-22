# Agent Coordinator

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

A harness-led workflow for coding agents — **OMP** (oh-my-pi) and **Claude Code** — that takes a
Linear or Jira ticket through Spec Kit, implementation, verification, Greptile/PR review, CI, merge,
and deployment, pausing for human judgment at defined gates.

It is not a service. It is a slash command/skill that tells the agent what to do, and a small
POSIX shell helper for the deterministic parts (config validation, run records, worktrees, gate
decisions). Linear, Jira, GitHub, and review tools are used through the integrations already connected
to your agent session; the coordinator never asks for or stores credentials.

## Install

Get the `coordinate` command (npm package `omp-coordinator`; needs Node only on the machine that
runs the installer, never in your projects):

```sh
# from GitHub (npm ≥ 12 blocks git installs by default; --allow-git=all permits this one)
npm install -g github:johncarpenter/agent-coordinator --allow-git=all

# or from a clone (updates live as you pull)
git clone https://github.com/johncarpenter/agent-coordinator.git
cd agent-coordinator && npm link
```

Then, inside any project:

```sh
coordinate install --here [--harness omp|claude] [--with-config]
```

`--here` installs into the git repository containing the current directory; you can also pass a
repository root instead (`coordinate install /path/to/project`). Without `--harness`, the installer
uses the harness already installed, or the one whose directory exists (`.omp/` or `.claude/`), and
asks you to choose when it can't tell. `coordinate help` lists all options. `coordinate` is a POSIX
shell script (macOS/Linux); running `bin/coordinate` from a clone works too.

Installs exactly:

| Harness | Path | Purpose |
|---------|------|---------|
| OMP | `.omp/commands/coordinate.md` | `/coordinate` entry point |
| OMP | `.omp/skills/coordinator/` | Workflow instructions, references, defaults, `scripts/coord` helper |
| Claude Code | `.claude/skills/coordinate/` | `/coordinate` skill: the same instructions, references, defaults, and helper |
| both | `.agent-workflow.yml` | Only with `--with-config`, only if absent |

Commit these files so ticket worktrees branched from the base include them. Re-running
`coordinate install` upgrades in place; it refuses to overwrite files you modified unless you pass
`--force`. Install one harness per repository unless you use both (OMP also loads `.claude/skills`).

Requirements: `sh`, `awk`, `git` ≥ 2.20, and an agent session with GitHub access — OMP: the
built-in `github` tool, `pr://` URLs, or a GitHub MCP; Claude Code: a GitHub MCP or the `gh` CLI —
plus a Linear or Jira integration unless you use local specs (below).

### Claude Code notes

- The skill pre-approves only its own helper (`allowed-tools`); `gh`, `git push`, `greptile`, and
  edits still go through your normal permission prompts.
- Ticket worktrees live outside the project directory (`../<repo>.worktrees/` by default). When asked,
  run `/add-dir <worktree>`, or start `claude` inside the worktree and run `/coordinate resume <ticket>`.

## Uninstall

```sh
coordinate uninstall --here [--harness omp|claude] [--remove-config] [--purge-state]
```

Removes only the installed files (and, on request, the config and local run records).

## Use

```text
/coordinate start JOTIN-123
/coordinate status [JOTIN-123]
/coordinate resume JOTIN-123 [decision]
/coordinate stop JOTIN-123 [reason]
```

`start` validates the project config, picks the session's tools for each needed capability, fetches
the ticket, creates a run plus an isolated branch/worktree, reports before editing, then runs Spec
Kit → implementation → checks → (local Greptile review) → PR → review/CI → merge → deployment. It
pauses when requirements are unclear, a plan makes a material decision, Greptile scores 4 (or 1–3
beyond the fix budget, or the score is unavailable), CI failures are uncertain, merge needs approval
(the default), or deployment fails. Every pause says what is needed and the exact
`/coordinate resume` command.

To work on several tickets at once, run one agent session per ticket worktree (Herdr works well);
each run owns its own branch and worktree, and run state is shared across worktrees so duplicates
are refused.

## Tickets: Linear, Jira, or local specs

Linear is the default ticket source. For Jira, connect a Jira integration to your agent session
(e.g. the Atlassian MCP) and set:

```yaml
project:
  ticket_source: jira
  jira_project: PROJ            # optional: refuse keys from other projects
  ready_states: [Ready for Dev] # optional: Jira statuses that count as ready
```

Then `/coordinate start PROJ-123` works exactly as for a Linear ticket: the issue is read through
your Jira integration, and the optional `ticket_write` capability adds branch/outcome comments
(never status transitions).

For a project whose work is described in Spec Kit folders in the repository, set:

```yaml
project:
  ticket_source: local
  local_specs_dir: specs        # specs/<name>/spec.md
```

Then `/coordinate start 004-billing` (or a unique alias such as `004` or `billing`) runs that spec:
no ticket service connection is needed, `specify` is skipped, existing `plan.md`/`tasks.md` are reused, and
nothing is written back to the spec. The spec must be committed on the base branch.

## Greptile: on the PR or local

| `review.greptile.mode` | Where Greptile reviews | Needs |
|------------------------|------------------------|-------|
| `pr` (default) | The pull request, via Greptile's GitHub app | The app installed on the repository |
| `local` | The branch before the PR is opened, via `greptile review --json`; the PR gets no Greptile review | The [`greptile` CLI](https://www.npmjs.com/package/greptile) signed in with `greptile login` |

Both use the same 1–5 confidence routing (fix and re-review for 1–3 up to `max_fix_cycles`, pause on
4, eligible on 5). In `local` mode any commit after the reviewed one — review fixes, CI fixes, a
rebase — makes the score stale, and merge is blocked until the new head is reviewed again.

## Configure

Optional `.agent-workflow.yml` at the repository root; omitted keys use
[`defaults.yml`](package/core/defaults.yml). Reference:
[`references/config.md`](package/core/references/config.md).

```sh
<skill dir>/scripts/coord config validate   # check   (.omp/skills/coordinator or .claude/skills/coordinate)
<skill dir>/scripts/coord config show       # effective values
```

## Run state

Local, never committed: `<git-common-dir>/agent-coordinator/runs/<TICKET>/` (`run.env` +
`evidence.tsv`). Inspect with `coord report <TICKET>` or `/coordinate status`.

## Develop

```sh
npm test                              # = sh tests/run.sh: helper, installer, npm packaging tests
TEST_SHELL=dash dash tests/run.sh     # POSIX portability check
npm pack --dry-run                    # files that would be published
```

Bump `version` in `package.json` and `package/core/VERSION` together (a test enforces it).

Package layout: `package/core/` is copied into the skill directory for every harness;
`package/skill.md` is the shared skill body; `package/harness/<name>/skill-header.md` supplies each
harness's frontmatter and tool notes, and `package/harness/<name>/files/` any extra files.

Design: [`harness-coordinator-spec.md`](harness-coordinator-spec.md); feature spec, plan, and
contracts: [`specs/001-harness-coordinator/`](specs/001-harness-coordinator/).

## Contributing

Issues and pull requests are welcome. Please run `npm test` before opening a PR and keep changes
within the principles in [`.specify/memory/constitution.md`](.specify/memory/constitution.md)
(harness owns tools, minimal install, explicit gates).

## License

[MIT](LICENSE) © John Carpenter
