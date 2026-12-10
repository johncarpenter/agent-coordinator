# Agent Coordinator

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

A harness-led workflow for OMP (oh-my-pi) that takes a Linear ticket
through Spec Kit, implementation, verification, PR review, CI, merge, and deployment — pausing for
human judgment at defined gates.

It is not a service. It is a slash command plus a skill that tell the agent what to do, and a small
POSIX shell helper for the deterministic parts (config validation, run records, worktrees, gate
decisions). Linear, GitHub, and review tools are used through the integrations already connected
to your OMP session; the coordinator never asks for or stores credentials.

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
coordinate install --here [--with-config]
```

`--here` installs into the git repository containing the current directory; you can also pass a
repository root instead (`coordinate install /path/to/project`). `coordinate help` lists all options.
`coordinate` is a POSIX shell script (macOS/Linux); running `bin/coordinate` from a clone works too.

Installs exactly:

| Path | Purpose |
|------|---------|
| `.omp/commands/coordinate.md` | `/coordinate` entry point |
| `.omp/skills/coordinator/` | Workflow instructions, references, defaults, `scripts/coord` helper |
| `.agent-workflow.yml` | Only with `--with-config`, only if absent |

Commit these files so ticket worktrees branched from the base include them. Re-running
`coordinate install` upgrades in place; it refuses to overwrite files you modified unless you pass
`--force`.

Requirements: `sh`, `awk`, `git` ≥ 2.20, and an OMP session with a Linear integration and GitHub
access (the built-in `github` tool, `pr://` URLs, or a GitHub MCP).

## Uninstall

```sh
coordinate uninstall --here [--remove-config] [--purge-state]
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
Kit → implementation → checks → PR → review/CI → merge → deployment. It pauses when requirements
are unclear, a plan makes a material decision, Greptile scores 4 (or 1–3 beyond the fix budget, or
the score is unavailable), CI failures are uncertain, merge needs approval (the default), or
deployment fails. Every pause says what is needed and the exact `/coordinate resume` command.

To work on several tickets at once, run one OMP session per ticket worktree (Herdr works well);
each run owns its own branch and worktree, and run state is shared across worktrees so duplicates
are refused.

## Configure

Optional `.agent-workflow.yml` at the repository root; omitted keys use
[`defaults.yml`](package/.omp/skills/coordinator/defaults.yml). Reference:
[`references/config.md`](package/.omp/skills/coordinator/references/config.md).

```sh
.omp/skills/coordinator/scripts/coord config validate   # check
.omp/skills/coordinator/scripts/coord config show       # effective values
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

Bump `version` in `package.json` and `package/.omp/skills/coordinator/VERSION` together (a test
enforces it).

Design: [`harness-coordinator-spec.md`](harness-coordinator-spec.md); feature spec, plan, and
contracts: [`specs/001-harness-coordinator/`](specs/001-harness-coordinator/).

## Contributing

Issues and pull requests are welcome. Please run `npm test` before opening a PR and keep changes
within the principles in [`.specify/memory/constitution.md`](.specify/memory/constitution.md)
(harness owns tools, minimal install, explicit gates).

## License

[MIT](LICENSE) © John Carpenter
