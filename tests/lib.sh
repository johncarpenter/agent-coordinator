# shellcheck shell=sh
# Shared helpers for coordinator tests. Source from a tests/test_*.sh file.

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
COORD="$ROOT/package/.omp/skills/coordinator/scripts/coord"
TMP_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/coord-test.XXXXXX")
TMP_ROOT=$(CDPATH='' cd -- "$TMP_ROOT" && pwd -P)
trap 'rm -rf "$TMP_ROOT"' EXIT

# Run the helper through $TEST_SHELL (default sh) so the suite can check POSIX portability.
printf '#!/bin/sh\nexec %s "%s" "$@"\n' "${TEST_SHELL:-sh}" "$COORD" > "$TMP_ROOT/coord"
chmod +x "$TMP_ROOT/coord"
COORD="$TMP_ROOT/coord"
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
export GIT_CONFIG_NOSYSTEM=1 HOME="$TMP_ROOT"
unset COORD_STATE_DIR COORD_CONFIG

FAILS=0
CHECKS=0
OUT=''
ERR=''
RC=0

fail() { FAILS=$((FAILS + 1)); printf '  FAIL: %s\n' "$*"; }

# run CMD... — capture stdout in OUT, stderr in ERR, exit status in RC.
run() {
  OUT=$("$@" 2>"$TMP_ROOT/.stderr")
  RC=$?
  ERR=$(cat "$TMP_ROOT/.stderr")
}

# coord ARGS... — run the helper.
coord() { run "$COORD" "$@"; }

expect_rc() { CHECKS=$((CHECKS + 1)); [ "$RC" -eq "$1" ] || fail "$2: expected exit $1, got $RC (stderr: $ERR)"; }
expect_out() { CHECKS=$((CHECKS + 1)); [ "$OUT" = "$1" ] || fail "$2: expected output '$1', got '$OUT'"; }
expect_out_has() {
  CHECKS=$((CHECKS + 1))
  case $OUT in *"$1"*) ;; *) fail "$2: output lacks '$1' (got: $OUT)" ;; esac
}
expect_out_lacks() {
  CHECKS=$((CHECKS + 1))
  case $OUT in *"$1"*) fail "$2: output unexpectedly contains '$1'" ;; esac
}
expect_err_has() {
  CHECKS=$((CHECKS + 1))
  case $ERR in *"$1"*) ;; *) fail "$2: stderr lacks '$1' (got: $ERR)" ;; esac
}
expect_true() { CHECKS=$((CHECKS + 1)); if ! eval "$1"; then fail "$2"; fi; }

# new_repo NAME — create a git repo with one commit on main; prints its path.
new_repo() {
  _p="$TMP_ROOT/$1"
  mkdir -p "$_p"
  git -C "$_p" init -q -b main
  git -C "$_p" commit -q --allow-empty -m init
  printf '%s\n' "$_p"
}

finish() {
  if [ "$FAILS" -eq 0 ]; then
    printf 'ok   %s (%d checks)\n' "$(basename -- "$0")" "$CHECKS"
    exit 0
  fi
  printf 'FAIL %s (%d of %d checks failed)\n' "$(basename -- "$0")" "$FAILS" "$CHECKS"
  exit 1
}
