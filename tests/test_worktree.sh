#!/bin/sh
# Worktree creation, adoption, identity checks, and concurrent-run isolation.
. "$(dirname -- "$0")/lib.sh"

repo=$(new_repo app)
cd "$repo" || exit 1
git remote add origin git@github.com:me/app.git

# Create: branch from pattern, path under ../{repo}.worktrees, no fetch.
coord run new APP-1
coord run get APP-1 repository
expect_out me/app "repository derived from origin"
coord worktree create APP-1 --slug "Fix Login: SSO & 2FA!" --no-fetch
expect_rc 0 "create worktree"
wt="$TMP_ROOT/app.worktrees/app-1"
expect_out "$wt" "worktree path"
run git -C "$wt" branch --show-current
expect_out agent/app-1-fix-login-sso-2fa "branch from pattern with sanitized slug"
coord run get APP-1 head_sha
expect_out "$(git rev-parse HEAD)" "head sha recorded"
coord worktree create APP-1 --slug again --no-fetch
expect_rc 3 "second worktree for same run refused"

# Identity check: only inside the run's worktree on its branch.
coord worktree check APP-1
expect_rc 1 "check from main checkout fails"
expect_err_has 'is not the run worktree' "worktree mismatch reported"
expect_err_has 'is not the run branch' "branch mismatch reported"
(cd "$wt" && "$COORD" worktree check APP-1 >/dev/null 2>&1)
RC=$?
expect_rc 0 "check inside worktree passes"
coord -C "$wt" worktree check APP-1
expect_rc 0 "-C runs the check in the worktree without cd"
coord -C "$TMP_ROOT/nope" worktree check APP-1
expect_rc 1 "-C with a missing directory"
git -C "$wt" checkout -q -b stray
(cd "$wt" && "$COORD" worktree check APP-1 >/dev/null 2>"$TMP_ROOT/err")
RC=$?; ERR=$(cat "$TMP_ROOT/err")
expect_rc 1 "check on wrong branch fails"
git -C "$wt" checkout -q agent/app-1-fix-login-sso-2fa
git -C "$wt" remote set-url origin git@github.com:someone/else.git
(cd "$wt" && "$COORD" worktree check APP-1 >/dev/null 2>"$TMP_ROOT/err")
RC=$?; ERR=$(cat "$TMP_ROOT/err")
expect_rc 1 "check with foreign origin fails"
expect_err_has 'origin is someone/else' "repository mismatch reported"
git remote set-url origin git@github.com:me/app.git
coord run pause APP-1 --reason r --decision d --options o --resume x
(cd "$wt" && "$COORD" worktree check APP-1 >/dev/null 2>"$TMP_ROOT/err")
RC=$?; ERR=$(cat "$TMP_ROOT/err")
expect_rc 1 "check on paused run fails"
expect_err_has 'run status is paused' "paused reported"
coord run resume APP-1

# State is shared across worktrees of the same repository.
(cd "$wt" && "$COORD" run list > "$TMP_ROOT/list")
run cat "$TMP_ROOT/list"
expect_out_has APP-1 "run visible from worktree"
(cd "$wt" && "$COORD" run new APP-1 >/dev/null 2>&1)
RC=$?
expect_rc 3 "duplicate refused from another worktree"

# Concurrent ticket gets its own branch and path.
coord run new APP-2
coord worktree create APP-2 --slug "Other work" --no-fetch
expect_rc 0 "second ticket worktree"
expect_out "$TMP_ROOT/app.worktrees/app-2" "distinct path"

# Existing branch blocks create.
coord run new APP-3
git branch agent/app-3-taken
coord worktree create APP-3 --slug taken --no-fetch
expect_rc 3 "existing branch refused"

# Adopt a prepared worktree (e.g. created by Herdr).
git worktree add -q -b feature/app-4 "$TMP_ROOT/prepared" main
coord run new APP-4
(cd "$TMP_ROOT/prepared" && "$COORD" worktree adopt APP-4 >/dev/null 2>&1)
RC=$?
expect_rc 0 "adopt prepared worktree"
coord run get APP-4 branch
expect_out feature/app-4 "adopted branch recorded"
coord run new APP-5
(cd "$TMP_ROOT/prepared" && "$COORD" worktree adopt APP-5 >/dev/null 2>"$TMP_ROOT/err")
RC=$?; ERR=$(cat "$TMP_ROOT/err")
expect_rc 3 "adopting another run's worktree refused"
expect_err_has 'belongs to run APP-4' "owner reported"
coord worktree adopt APP-5
expect_rc 3 "adopting the base branch refused"

# Base branch must exist.
coord run new APP-6
coord worktree create APP-6 --slug x --base nope --no-fetch
expect_rc 4 "missing base branch"

# Custom pattern and root from config.
printf 'project:\n  branch_pattern: "feat/{ticket-id}/{slug}"\n  worktree_root: "%s/custom"\n' "$TMP_ROOT" > .agent-workflow.yml
coord run new APP-7
coord worktree create APP-7 --slug "Custom" --no-fetch
expect_out "$TMP_ROOT/custom/app-7" "absolute worktree root"
coord run get APP-7 branch
expect_out feat/app-7/custom "custom branch pattern"

run git status --porcelain
expect_out '?? .agent-workflow.yml' "only the config is untracked in the main checkout"

finish
