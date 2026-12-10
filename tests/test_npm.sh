#!/bin/sh
# npm packaging: the published tarball installs a working `coordinate` command.
. "$(dirname -- "$0")/lib.sh"

if ! command -v npm >/dev/null 2>&1; then
  printf 'skip %s (npm not installed)\n' "$(basename -- "$0")"
  exit 0
fi

# One version source of truth: package.json must match the installed VERSION marker.
pkg_version=$(awk -F'"' '$2 == "version" { print $4; exit }' "$ROOT/package.json")
run cat "$ROOT/package/core/VERSION"
expect_out "agent-coordinator $pkg_version" "package.json version matches VERSION"

# Pack exactly what would be published and install it into an isolated prefix.
(cd "$ROOT" && npm pack --silent --pack-destination "$TMP_ROOT" > "$TMP_ROOT/tarball") 2>/dev/null
tarball="$TMP_ROOT/$(cat "$TMP_ROOT/tarball")"
expect_true '[ -f "$tarball" ]' "npm pack produced a tarball"
run npm install --global --prefix "$TMP_ROOT/prefix" --offline --no-audit --no-fund --silent "$tarball"
expect_rc 0 "global install from tarball"

proj=$(new_repo npmproj)
mkdir -p "$proj/sub"
(cd "$proj/sub" && "$TMP_ROOT/prefix/bin/coordinate" install --here --harness claude > "$TMP_ROOT/out" 2>&1)
RC=$?; OUT=$(cat "$TMP_ROOT/out")
expect_rc 0 "installed CLI runs install --here"
run sh -c "git -C '$proj' status --porcelain --untracked-files=all | LC_ALL=C sort"
expect_out "$( { cd "$ROOT/package/core" && find . -type f | sed 's#^\./#?? .claude/skills/coordinate/#'; echo '?? .claude/skills/coordinate/SKILL.md'; } | LC_ALL=C sort)" \
  "npm-installed CLI writes every skill file"
expect_true '[ -x "$proj/.claude/skills/coordinate/scripts/coord" ]' "helper executable after npm strips modes"
(cd "$proj" && .claude/skills/coordinate/scripts/coord config validate >/dev/null 2>&1)
RC=$?
expect_rc 0 "installed helper runs"

finish
