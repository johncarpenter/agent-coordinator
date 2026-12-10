#!/bin/sh
# `coordinate install|uninstall`: footprint, idempotence, conflicts, targeting, installed helper.
. "$(dirname -- "$0")/lib.sh"

proj=$(new_repo proj)
CLI="$ROOT/bin/coordinate"
cli() { run "${TEST_SHELL:-sh}" "$CLI" "$@"; }

cli install "$proj"
expect_rc 0 "install"
run git -C "$proj" status --porcelain --untracked-files=all
expect_out "$(cd "$ROOT/package" && find .omp -type f | LC_ALL=C sort | sed 's/^/?? /')" \
  "install adds exactly the package files"
expect_true '[ -x "$proj/.omp/skills/coordinator/scripts/coord" ]' "helper executable"

cli install "$proj"
expect_rc 0 "reinstall"
expect_out_has 'already up to date' "reinstall is a no-op"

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
expect_out "$(cat "$ROOT/package/.omp/skills/coordinator/VERSION")" "symlinked CLI resolves package"

# Usage errors.
cli install
expect_rc 2 "missing target"
cli install --here "$proj"
expect_rc 2 "--here and a directory together"
cli install --purge-state "$proj"
expect_rc 2 "uninstall-only flag rejected by install"
cli frobnicate
expect_rc 2 "unknown command"

# The installed helper works from the project and keeps state out of the working tree.
(cd "$proj" && .omp/skills/coordinator/scripts/coord run new PROJ-1 >/dev/null)
run git -C "$proj" status --porcelain --untracked-files=all
expect_out_lacks 'agent-coordinator' "run state not in working tree"

# Modified command file is protected unless --force.
printf 'local edit\n' >> "$proj/.omp/commands/coordinate.md"
cli install "$proj"
expect_rc 1 "modified file blocks install"
expect_err_has '.omp/commands/coordinate.md' "conflict named"
cli install --force "$proj"
expect_rc 0 "force overwrites"
run cmp -s "$ROOT/package/.omp/commands/coordinate.md" "$proj/.omp/commands/coordinate.md"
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
run git -C "$proj" status --porcelain --untracked-files=all
expect_out '?? .agent-workflow.yml' "only the user's config remains"
expect_true '[ -d "$proj/.git/agent-coordinator" ]' "state kept by default"
(cd "$proj/src" && "${TEST_SHELL:-sh}" "$CLI" uninstall --here --remove-config --purge-state >/dev/null 2>&1)
run git -C "$proj" status --porcelain --untracked-files=all
expect_out '' "clean tree after full uninstall --here"
expect_true '[ ! -e "$proj/.git/agent-coordinator" ]' "state purged"

# Unrelated .omp content is preserved.
mkdir -p "$proj/.omp/commands"
printf 'mine\n' > "$proj/.omp/commands/other.md"
cli install "$proj"
cli uninstall "$proj"
expect_true '[ -f "$proj/.omp/commands/other.md" ]' "other commands untouched"

# A foreign skill with the same name is never replaced or removed silently.
mkdir -p "$proj/.omp/skills/coordinator"
printf -- '---\nname: coordinator\ndescription: someone else\n---\n' > "$proj/.omp/skills/coordinator/SKILL.md"
cli install "$proj"
expect_rc 1 "foreign skill blocks install"
cli uninstall "$proj"
expect_rc 1 "foreign skill blocks uninstall"
expect_true '[ -f "$proj/.omp/skills/coordinator/SKILL.md" ]' "foreign skill kept"

# A directory target must be a repository root.
cli install "$proj/src"
expect_rc 1 "non-root target refused"
cli install "$TMP_ROOT"
expect_rc 1 "non-git target refused"

finish
