#!/bin/sh
# Run records: creation, duplicates, field rules, lifecycle transitions, evidence, report.
. "$(dirname -- "$0")/lib.sh"

repo=$(new_repo runs)
cd "$repo" || exit 1
state="$repo/.git/agent-coordinator/runs"

# Creation: state lives in the git dir, never in the working tree.
coord run new demo-1 --repo me/demo
expect_rc 0 "new run"
expect_out_has 'DEMO-1-' "run id echoes normalized ticket"
expect_true '[ -f "$state/DEMO-1/run.env" ]' "run record under .git/agent-coordinator"
run git status --porcelain
expect_out '' "working tree stays clean"
coord run get DEMO-1 status
expect_out active "initial status"
coord run get DEMO-1 stage
expect_out intake "initial stage"
coord run get DEMO-1 base_branch
expect_out main "base branch from config"

coord run new '../etc'
expect_rc 2 "path-like ticket rejected"

# No duplicate runs for a ticket.
coord run new DEMO-1
expect_rc 3 "duplicate run refused"
expect_out_has 'status=active' "duplicate reports existing run"
expect_err_has 'already has a run (status: active)' "duplicate explains"

# Ticket must match the configured team.
printf 'project:\n  linear_team: jotin\n' > .agent-workflow.yml
coord run new OTHER-5
expect_rc 1 "foreign team prefix refused"
coord run new JOTIN-5 --repo me/demo
expect_rc 0 "matching team prefix accepted (case-insensitive)"
rm .agent-workflow.yml

# Field rules.
coord run set DEMO-1 pr_url=https://github.com/me/demo/pull/7 review_score=3 ci_status=pending
expect_rc 0 "set data fields"
coord run set DEMO-1 pr_url=https://github.com/me/demo/pull/8
expect_rc 3 "second PR url refused"
coord run set DEMO-1 pr_url=https://github.com/me/demo/pull/7
expect_rc 0 "same PR url is idempotent"
coord run set DEMO-1 status=completed
expect_rc 1 "status not settable"
coord run set DEMO-1 review_score=7
expect_rc 1 "score out of range"
coord run set DEMO-1 ci_status=greenish
expect_rc 1 "bad ci status"
coord run set DEMO-1 review_sha=abc123def
expect_rc 0 "review sha recorded"
coord run set DEMO-1 review_sha=HEAD
expect_rc 1 "review sha must be hex"
coord run set DEMO-1 deploy_url=https://x?token=ghp_abcdefghijklmnopqrstuvwxyz0123
expect_rc 1 "secret value refused"
coord run set DEMO-1 'review_score=4' 'ci_status=nope'
expect_rc 1 "batch validated before writing"
coord run get DEMO-1 review_score
expect_out 3 "failed batch wrote nothing"

coord run stage DEMO-1 shipping
expect_rc 1 "unknown stage"
coord run stage DEMO-1 plan
expect_rc 0 "known stage"

# Evidence vocabulary and secrets.
coord evidence add DEMO-1 check pass "pnpm test: 120 passed" "ci/log"
expect_rc 0 "evidence add"
coord evidence add DEMO-1 vibes pass "x"
expect_rc 1 "unknown evidence kind"
coord evidence add DEMO-1 check great "x"
expect_rc 1 "unknown evidence result"
coord evidence add DEMO-1 note info "key sk-abcdefghijklmnopqrstuvwxyz"
expect_rc 1 "secret evidence refused"
coord evidence list DEMO-1
expect_out_has "$(printf 'check\tpass\tpnpm test: 120 passed\tci/log')" "evidence listed"

# Pause requires the full payload.
coord run pause DEMO-1 --reason "score 4" --decision "approve?"
expect_rc 2 "partial pause refused"
coord run pause DEMO-1 --reason "Greptile 4/5" --decision "Manual review needed" \
  --options "A approve; B request fixes" --resume "/coordinate resume DEMO-1 A"
expect_rc 0 "pause"
coord run get DEMO-1 status
expect_out paused "paused status"
coord run stage DEMO-1 merge
expect_rc 3 "no stage change while paused"
coord report DEMO-1
expect_out_has '### Paused' "report pause block"
expect_out_has 'Manual review needed' "report decision"
expect_out_has '**Next action**: /coordinate resume DEMO-1 A' "report next action is resume action"
expect_out_has 'pnpm test: 120 passed' "report shows evidence"

coord run resume DEMO-1
expect_rc 0 "resume"
coord run get DEMO-1 pending_decision
expect_out '' "pause fields cleared"
coord run resume DEMO-1
expect_out 'already active' "resume active is a no-op"

coord run stop DEMO-1
expect_rc 2 "stop needs reason"
coord run stop DEMO-1 --reason "deprioritized"
expect_rc 0 "stop"
coord report DEMO-1
expect_out_has '**Next action**: /coordinate resume DEMO-1' "stopped next action"
coord run complete DEMO-1
expect_rc 3 "cannot complete stopped run"
coord run resume DEMO-1
expect_rc 0 "resume from stopped"

coord run bump-cycles DEMO-1
expect_out 1 "first cycle"
coord run bump-cycles DEMO-1
expect_out 2 "second cycle"

coord run list
expect_out_has "$(printf 'DEMO-1\tactive\tplan')" "list row"

# Completion and replacement.
coord run complete DEMO-1
expect_rc 0 "complete"
coord report DEMO-1
expect_out_has '**Next action**: none' "completed next action"
coord run new DEMO-1
expect_rc 3 "completed run needs --replace"
old=$(cat "$state/DEMO-1/run.env" | awk -F= '$1 == "run_id" { print $2 }')
sleep 1
coord run new DEMO-1 --replace
expect_rc 0 "replace completed run"
expect_true '[ -f "$repo/.git/agent-coordinator/archive/$old/run.env" ]' "old run archived"
coord run get DEMO-1 review_cycles
expect_out 0 "fresh record"

coord run show NOPE-1
expect_rc 4 "missing run"

finish
