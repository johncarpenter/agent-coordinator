# Quickstart & Validation: Harness-led Development Coordinator

## Prerequisites

- macOS or Linux with `sh`, `awk`, `git` ≥ 2.20
- OMP with a connected Linear integration and GitHub access (built-in `github` tool, `pr://`, or a
  GitHub MCP) — needed only for scenario 4
- A clone of this repository (`$COORD_SRC`)

## 1. Automated checks (helper + installer)

```sh
cd "$COORD_SRC"
sh tests/run.sh
```

Expected: every test file reports `ok`, final line `all tests passed`, exit 0.

## 2. Install / uninstall on a clean repository (SC-011)

```sh
tmp=$(mktemp -d) && git -C "$tmp" init -q -b main && git -C "$tmp" commit -q --allow-empty -m init
bin/coordinate install --harness omp "$tmp"   # or --harness claude → .claude/skills/coordinate/
git -C "$tmp" status --short        # only .omp/commands/coordinate.md and .omp/skills/coordinator/
(cd "$tmp" && "$COORD_SRC/bin/coordinate" install --here)   # idempotent: "already up to date", exit 0
bin/coordinate uninstall "$tmp"
git -C "$tmp" status --short        # empty
```

## 3. Helper smoke run inside the installed project

```sh
bin/coordinate install --harness omp --with-config "$tmp" && cd "$tmp"
git remote add origin git@github.com:me/demo.git
C="$PWD/.omp/skills/coordinator/scripts/coord"     # absolute: uncommitted files are not in worktrees
$C config validate                                   # ok
$C run new DEMO-1                                    # prints run id; repository me/demo from origin
$C run new DEMO-1                                    # exit 3, reports existing run
$C worktree create DEMO-1 --slug "Demo feature" --no-fetch   # prints ../<repo>.worktrees/demo-1
(cd "$($C run get DEMO-1 worktree)" && $C worktree check DEMO-1)   # ok
$C worktree check DEMO-1                             # exit 1: main checkout is not the run worktree
$C decide review --score 3 --cycles 2               # pause:fix_limit_reached
$C decide merge --score 5 --required-checks green --blocking-comments 0 --open-gates 0 --approved no
                                                     # await_approval (default human_approval)
$C run pause DEMO-1 --reason "Greptile 4/5" --decision "Approve merge?" --options "A approve; B fix" --resume "/coordinate resume DEMO-1 A"
$C report DEMO-1                                     # pause block + "Next action: /coordinate resume DEMO-1 A"
git status --short                                   # only .agent-workflow.yml and .omp/ — no run state
```

See [contracts/coord-cli.md](./contracts/coord-cli.md) for every token/exit code.

## 4. End-to-end scenario in OMP (prompt behavior)

In a pilot repository with the package installed and a real ready ticket:

1. `/coordinate start <TICKET>` → agent lists the capability source chosen for each required
   capability, fetches the ticket, reports ticket/repo/branch/worktree/next stage **before** any edit.
2. Re-run `/coordinate start <TICKET>` in another session → reports the existing run; no new branch.
3. Let it run through Spec Kit; if clarification is needed it pauses in the pause format.
4. After PR creation: `/coordinate status <TICKET>` shows PR, checks, review score, evidence.
5. With score 4 (or default human merge): confirm it pauses; `/coordinate resume <TICKET> approve`
   continues; deployment reported only after the deploy signal is observed.
6. `/coordinate stop <TICKET>` → stop recorded; branch/worktree/PR untouched.

Expected: every pause and completion includes stage, evidence, and next action; no credential is
requested or written.
