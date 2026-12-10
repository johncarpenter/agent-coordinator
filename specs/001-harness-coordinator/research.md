# Research: Harness-led Development Coordinator

## R1. OMP command and skill mechanism

- **Decision**: Ship `.omp/commands/coordinate.md` (project file command) and
  `.omp/skills/coordinator/SKILL.md` (native project skill). The command parses `$1` (action) and
  `$2` (ticket) and instructs the agent to read `skill://coordinator` and follow it.
- **Rationale**: OMP discovers project commands from `<cwd>/.omp/commands/*.md` with `$1`/`$ARGUMENTS`
  substitution, and native skills from `.omp/skills/<name>/SKILL.md` (description required). Both
  are plain files — copy-install, delete-uninstall. Skill files are reachable as
  `skill://coordinator/<path>`, so references load on demand.
- **Alternatives**: OMP extension/plugin package (needs TypeScript build + plugin install; violates
  minimal install); custom TS tool (same); MCP server (explicit non-goal).

## R2. Helper script language and dependencies

- **Decision**: One POSIX `sh` script (`coord`) using `awk`, `git`, and coreutils only.
- **Rationale**: Constitution II limits runtime deps to harness, Git, POSIX shell. `sh`/`awk` exist on
  every macOS/Linux dev box; no install step. Bun/Node/Python/jq/yq are present on some machines but
  not guaranteed.
- **Alternatives**: Bun/TypeScript (OMP bundles a runtime but `bun` on PATH is not guaranteed);
  Python (version variance); jq/yq (not default-installed).

## R3. Config format and validation

- **Decision**: Keep YAML (`.agent-workflow.yml`, as in the design doc) restricted to a documented
  subset: block mappings, block lists of scalars, `[]`, plain/single/double-quoted scalars,
  comments. `coord` parses it with awk, merges over `defaults.yml`, rejects unknown keys, wrong
  types/enums, unsupported YAML constructs, and secret-like keys/values.
- **Rationale**: Matches the source design; subset keeps a dependency-free parser small and testable.
  `defaults.yml` doubles as the schema of known keys, so there is one source of truth.
- **Alternatives**: TOML (no dependency-free parser either, diverges from design); JSON (poor for
  hand-edited config with comments); full YAML (needs external parser).

## R4. Run state location and format

- **Decision**: `$(git rev-parse --git-common-dir)/agent-coordinator/runs/<TICKET>/run.env`
  (`key=value`, one per line, never sourced) and `evidence.tsv` (append-only). Override with
  `COORD_STATE_DIR` (tests).
- **Rationale**: The git common dir is shared by all worktrees of a repository, so duplicate-run
  detection works across concurrent worktrees; it is inside `.git/`, so it is never committed or
  shown by `git status` without touching `.gitignore`. Local files satisfy the design's "small local
  state file" preference; SQLite would add a dependency.
- **Alternatives**: `.agent-coordinator/` in the working tree (needs `.gitignore` edit, not shared
  across worktrees); SQLite (dependency); `~/.omp/...` (not scoped to the repository).

## R5. Worktree management and Herdr

- **Decision**: `coord worktree create` uses `git worktree add -b <branch> <path> <base>`; path from
  `project.worktree_root` (default `../{repo}.worktrees`) + lowercase ticket ID. `coord worktree adopt`
  registers an already-prepared worktree (e.g. created by Herdr) for the current session.
- **Rationale**: Plain git keeps the dependency set minimal; adopt-mode supports the design's
  preferred Herdr flow without depending on Herdr.
- **Alternatives**: Calling `herdr worktree` directly (adds optional dependency branch to the script).

## R6. Tool/capability discovery

- **Decision**: The skill maps logical capabilities to harness sources at run start:
  `ticket_read`/`ticket_write` → a connected Linear MCP tool; `repo_pr`/`repo_checks` → OMP's
  built-in `github` tool, `pr://` URLs, or a GitHub MCP; `review_status` → PR comments/reviews/checks
  (Greptile and Codex post there) or a Greptile MCP; `deployment_status` → Actions run watching or
  deployment status via the GitHub capability. The agent records the chosen source per capability as
  evidence. A shell `gh` call is a fallback only with explicit user approval, recorded once per run.
- **Rationale**: Keeps tool ownership with the harness (Principle I) while letting the user's several
  Linear integrations coexist; ambiguity in account/workspace → ask.
- **Alternatives**: Hard-code MCP server names (forbidden by spec FR-036).

## R7. Greptile score exposure

- **Decision**: Greptile posts its confidence score (`N/5`) in its PR summary comment/review. The skill
  reads the latest Greptile review/comment on the PR head commit and extracts an explicit `N/5`
  score; if none is present, ambiguous, or for an older commit, the score is *unavailable* → pause.
  `coord decide review` takes the extracted integer.
- **Rationale**: Works through any GitHub-capable tool; never infers a score (FR-026).
- **Alternatives**: Greptile API (would need a credential — forbidden).
- **Local mode**: `greptile review --json` (Greptile CLI ≥ 3.9) reviews committed changes from the
  merge base to `HEAD` and returns `confidence` (1–5) — the same scale, so `decide review` is
  unchanged. `greptile review status --commit <sha>` (exit 0 done, 3 running) detects an existing
  review. The CLI uses the user's own OAuth login (`~/.greptile/auth.json`), which the coordinator
  never reads. Because the PR is not reviewed in this mode, the score is bound to `review_sha` and
  `decide merge` blocks (`blocked:review_stale`) when the PR head moved.

## R11. Claude Code harness

- **Decision**: Install as one user-invoked skill `.claude/skills/coordinate/` (folder name = `/coordinate`;
  `disable-model-invocation: true`), rendered from the same body as the OMP skill plus a Claude-specific
  header. The header uses `$ARGUMENTS` for the request and `${CLAUDE_SKILL_DIR}` for the helper and
  references, and pre-approves only `Bash("${CLAUDE_SKILL_DIR}/scripts/coord" *)`.
- **Rationale**: Claude Code merged custom commands into skills and substitutes `$ARGUMENTS` and
  `${CLAUDE_SKILL_DIR}` in SKILL.md (code.claude.com/docs/en/skills). Observed: the `allowed-tools`
  rule only matches when the helper is invoked as its literal quoted path, not via a shell variable or
  `cd … &&` chain — hence the header instruction and the helper's `-C DIR` option.
- **Alternatives**: `.claude/commands/coordinate.md` (legacy format, no supporting files); a Claude
  plugin (heavier install, namespaced `/plugin:coordinate`).

## R12. Local Spec Kit specs as tickets

- **Decision**: `project.ticket_source: local` makes Spec Kit feature folders the tickets. IDs are folder
  names; `coord` resolves aliases (number prefix or name suffix) to the canonical folder, preferring
  existing runs, so duplicates are refused across aliases. No readiness status or write-back.
  `coord capabilities` drops `ticket_*`. The skill skips `specify` and points Spec Kit at the folder via
  `.specify/feature.json`.
- **Rationale**: Projects that keep specs in the repo need no ticket service; resolving aliases in the
  helper keeps duplicate detection deterministic.
- **Alternatives**: Path arguments (long, OS-specific); frontmatter IDs (requires editing specs);
  status write-back (user chose none).

## R8. Gate logic placement

- **Decision**: Review routing, CI failure classification, and merge eligibility are computed by
  `coord decide …` from observed inputs + config; the agent supplies observations, the script returns
  a single decision token.
- **Rationale**: These are the gates the design calls "critical"; moving them into a deterministic,
  tested script is exactly the escalation path the design prescribes, while observation stays with
  the AI/tools.
- **Alternatives**: Prompt-only (untestable, drift-prone).

## R9. Distribution and install

- **Decision**: Clone this repository; run `bin/coordinate install [--force] [--with-config] (--here | <project>)`
  and `bin/coordinate uninstall [--remove-config] [--purge-state] (--here | <project>)`. The CLI may be
  symlinked onto `PATH`; it resolves the package next to its real location. Install refuses to
  overwrite differing files without `--force`; uninstall only removes the skill dir when its `VERSION`
  marker identifies this package.
- **Rationale**: One command each, no global state, reviewable diff in the target project.
- **Distribution**: npm package `omp-coordinator` (`agent-coordinator` is taken) whose `bin` is the
  same shell CLI — `npm link`, `npm i -g github:…`, or `npx omp-coordinator`. npm manages the PATH
  link; Node is needed only where the installer runs, never in target projects. npm drops file modes,
  so `install` re-applies `chmod +x` to the helper.
- **Alternatives**: Go binary with embedded files (second language + release pipeline; reconsider if
  Windows or Node-less machines matter); OMP marketplace/plugin (heavier).

## R10. Testing approach

- **Decision**: Dependency-free shell test runner with temp git repos covering config, run lifecycle,
  decisions, worktrees, install/uninstall. Prompt behavior validated by the quickstart scenario.
- **Rationale**: Constitution quality gates; no bats/shellcheck available by default.
