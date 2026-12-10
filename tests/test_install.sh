#!/bin/sh
# `coordinate install|uninstall`: per-harness footprint, detection, idempotence, conflicts, targeting.
. "$(dirname -- "$0")/lib.sh"

CLI="$ROOT/bin/coordinate"
cli() { run "${TEST_SHELL:-sh}" "$CLI" "$@"; }
untracked() { run sh -c "git -C '$1' status --porcelain --untracked-files=all | LC_ALL=C sort"; }
core_files() { # skill dir prefix
  for f in SKILL.md VERSION defaults.yml references/config.md references/gates.md references/workflow.md scripts/coord; do
    printf '?? %s/%s\n' "$1" "$f"
  done
}
OMP_FILES=$( { printf '?? .omp/commands/coordinate.md\n'; core_files .omp/skills/coordinator; } | LC_ALL=C sort)
CLAUDE_FILES=$(core_files .claude/skills/coordinate | LC_ALL=C sort)

# ---- OMP layout
proj=$(new_repo proj)
cli install --harness omp "$proj"
expect_rc 0 "install omp"
untracked "$proj"
expect_out "$OMP_FILES" "omp install adds exactly the omp files"
expect_true '[ -x "$proj/.omp/skills/coordinator/scripts/coord" ]' "helper executable"
run head -n 3 "$proj/.omp/skills/coordinator/SKILL.md"
expect_out_has 'name: coordinator' "omp skill frontmatter"
run grep -c 'Harness: OMP' "$proj/.omp/skills/coordinator/SKILL.md"
expect_out 1 "omp harness section rendered once"

cli install "$proj"
expect_rc 0 "reinstall detects omp from the existing install"
expect_out_has '(omp) already up to date' "reinstall is a no-op"

# --here resolves the repository root from any subdirectory.
mkdir -p "$proj/src/deep"
(cd "$proj/src/deep" && "${TEST_SHELL:-sh}" "$CLI" install --here > "$TMP_ROOT/out" 2>&1)
RC=$?; OUT=$(cat "$TMP_ROOT/out")
expect_rc 0 "install --here from a subdirectory"
expect_out_has "already up to date in $proj" "--here targets the repository root"
(cd "$TMP_ROOT" && "${TEST_SHELL:-sh}" "$CLI" install --here >/dev/null 2>&1)
RC=$?
expect_rc 1 "--here outside a git repository"

# A symlink on PATH finds the package next to the real script.
mkdir -p "$TMP_ROOT/bin"
ln -s "$CLI" "$TMP_ROOT/bin/coordinate"
run "$TMP_ROOT/bin/coordinate" version
expect_out "$(cat "$ROOT/package/core/VERSION")" "symlinked CLI resolves package"

# Usage errors.
cli install
expect_rc 2 "missing target"
cli install --here "$proj"
expect_rc 2 "--here and a directory together"
cli install --purge-state "$proj"
expect_rc 2 "uninstall-only flag rejected by install"
cli install --harness codex "$proj"
expect_rc 2 "unknown harness"
cli frobnicate
expect_rc 2 "unknown command"

# The installed helper works from the project and keeps state out of the working tree.
(cd "$proj" && .omp/skills/coordinator/scripts/coord run new PROJ-1 >/dev/null)
untracked "$proj"
expect_out_lacks 'agent-coordinator' "run state not in working tree"

# Modified command file is protected unless --force.
printf 'local edit\n' >> "$proj/.omp/commands/coordinate.md"
cli install "$proj"
expect_rc 1 "modified file blocks install"
expect_err_has '.omp/commands/coordinate.md' "conflict named"
cli install --force "$proj"
expect_rc 0 "force overwrites"
run cmp -s "$ROOT/package/harness/omp/files/.omp/commands/coordinate.md" "$proj/.omp/commands/coordinate.md"
expect_rc 0 "command restored"

# Stale files from an older version are removed on upgrade.
printf 'old\n' > "$proj/.omp/skills/coordinator/references/old.md"
cli install "$proj"
expect_true '[ ! -e "$proj/.omp/skills/coordinator/references/old.md" ]' "stale file removed"

# --with-config creates a valid config once and never overwrites it.
cli install --with-config "$proj"
expect_out_has 'created .agent-workflow.yml' "config created"
(cd "$proj" && .omp/skills/coordinator/scripts/coord config validate >/dev/null 2>&1)
RC=$?
expect_rc 0 "example config validates"
printf 'version: 1\n' > "$proj/.agent-workflow.yml"
cli install --with-config "$proj"
expect_out_has 'kept existing .agent-workflow.yml' "config kept"

# Uninstall removes exactly the package; config and state only on request.
cli uninstall "$proj"
expect_rc 0 "uninstall"
untracked "$proj"
expect_out '?? .agent-workflow.yml' "only the user's config remains"
expect_true '[ -d "$proj/.git/agent-coordinator" ]' "state kept by default"
(cd "$proj/src" && "${TEST_SHELL:-sh}" "$CLI" uninstall --here --remove-config --purge-state >/dev/null 2>&1)
untracked "$proj"
expect_out '' "clean tree after full uninstall --here"
expect_true '[ ! -e "$proj/.git/agent-coordinator" ]' "state purged"

# Unrelated .omp content is preserved.
mkdir -p "$proj/.omp/commands"
printf 'mine\n' > "$proj/.omp/commands/other.md"
cli install "$proj"
expect_rc 0 "existing .omp/ selects omp"
cli uninstall "$proj"
expect_true '[ -f "$proj/.omp/commands/other.md" ]' "other commands untouched"

# A foreign skill with the same name is never replaced or removed silently.
mkdir -p "$proj/.omp/skills/coordinator"
printf -- '---\nname: coordinator\ndescription: someone else\n---\n' > "$proj/.omp/skills/coordinator/SKILL.md"
cli install "$proj"
expect_rc 1 "foreign skill blocks install"
cli uninstall "$proj"
expect_rc 1 "foreign skill reported by uninstall"
expect_true '[ -f "$proj/.omp/skills/coordinator/SKILL.md" ]' "foreign skill kept"

# A directory target must be a repository root.
cli install --harness omp "$proj/src"
expect_rc 1 "non-root target refused"
cli install --harness omp "$TMP_ROOT"
expect_rc 1 "non-git target refused"

# ---- Claude Code layout
cproj=$(new_repo cproj)
cli install "$cproj"
expect_rc 1 "no .omp/.claude and no --harness: refuses to guess"
expect_err_has 'pass --harness' "detection failure explains"
mkdir -p "$cproj/.claude"
cli install "$cproj"
expect_rc 0 "existing .claude/ selects claude"
expect_out_has '(claude) installed' "claude harness reported"
untracked "$cproj"
expect_out "$CLAUDE_FILES" "claude install adds exactly the claude skill files"
skill_md="$cproj/.claude/skills/coordinate/SKILL.md"
run sed -n 2p "$skill_md"
expect_out 'name: coordinate' "claude skill name makes /coordinate"
run grep -c 'disable-model-invocation: true' "$skill_md"
expect_out 1 "claude skill is user-invoked only"
run grep -c 'Coordinator request: `$ARGUMENTS`' "$skill_md"
expect_out 1 "claude skill receives arguments"
run grep -c 'skill://' "$skill_md"
expect_out 0 "no OMP-only URLs in the claude skill"
expect_true '[ -x "$cproj/.claude/skills/coordinate/scripts/coord" ]' "claude helper executable"
(cd "$cproj" && .claude/skills/coordinate/scripts/coord config validate >/dev/null 2>&1)
RC=$?
expect_rc 0 "claude-installed helper runs"

# Both harnesses in one repo: allowed explicitly, with a warning; detection then needs --harness.
cli install --harness omp "$cproj"
expect_rc 0 "second harness installs explicitly"
expect_err_has 'also installed for claude' "second harness warns"
cli install "$cproj"
expect_rc 1 "ambiguous upgrade needs --harness"
cli uninstall --harness omp "$cproj"
expect_rc 0 "uninstall one harness"
expect_true '[ ! -e "$cproj/.omp" ] && [ -f "$skill_md" ]' "only the omp files removed"
cli uninstall "$cproj"
untracked "$cproj"
expect_out '' "uninstall removes the claude install"
expect_true '[ ! -e "$cproj/.claude" ]' "empty .claude pruned"

finish
