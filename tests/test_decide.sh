#!/bin/sh
# Gate decisions: review score routing, CI failure classification, merge eligibility.
. "$(dirname -- "$0")/lib.sh"

repo=$(new_repo decide)
cd "$repo" || exit 1

review() { coord decide review --score "$1" --cycles "$2"; expect_out "$3" "review score=$1 cycles=$2"; }
ci() { coord decide ci --check "$1" --conclusion "$2" --relation "$3" --protection-allows "$4"; expect_out "$5" "ci $*"; }
merge() { coord decide merge --score "$1" --required-checks "$2" --blocking-comments "$3" --open-gates "$4" --approved "$5"; expect_out "$6" "merge $*"; }

# Review routing with defaults (max_fix_cycles 2).
review 1 0 fix
review 3 1 fix
review 3 2 pause:fix_limit_reached
review 4 0 pause:human_review
review 5 0 eligible
review unavailable 0 pause:score_unavailable
review 6 0 pause:score_unavailable
review '' 0 pause:score_unavailable
coord decide review --score 3
expect_rc 2 "cycles required"

# CI classification.
ci build success unknown unknown pass
ci build pending unknown unknown wait
ci build failure change no fix
ci build failure unrelated no pause:unrelated_failure
ci build failure unknown yes pause:uncertain_failure
ci lighthouse failure unknown yes pause:uncertain_failure
coord decide ci --check x --conclusion broken --relation change --protection-allows yes
expect_rc 2 "bad conclusion"

# Merge eligibility with defaults (human_approval).
merge 5 green 0 0 no await_approval
merge 5 green 0 0 yes merge
merge 5 failing 0 0 yes blocked:required_checks_failing
merge 5 pending 0 0 yes blocked:required_checks_pending
merge 5 green 1 0 yes blocked:blocking_comments
merge 5 green 0 1 yes blocked:open_gates
merge 4 green 0 0 yes blocked:review
merge unavailable green 0 0 yes blocked:review

# Project overrides change routing without touching the coordinator.
cat > .agent-workflow.yml <<'EOF'
verification:
  advisory_ci_checks:
    - lighthouse
review:
  greptile:
    score_1_to_3: human_review
    max_fix_cycles: 0
    score_5: human_review
release:
  merge_mode: auto_when_eligible
EOF
review 2 0 pause:human_review
review 5 0 pause:human_review
ci lighthouse failure unknown yes advisory
ci lighthouse failure unknown no pause:uncertain_failure
merge 5 green 0 0 no blocked:review

cat > .agent-workflow.yml <<'EOF'
release:
  merge_mode: auto_when_eligible
EOF
merge 5 green 0 0 no merge
merge 5 failing 0 0 no blocked:required_checks_failing

cat > .agent-workflow.yml <<'EOF'
review:
  greptile:
    enabled: false
release:
  merge_mode: auto_when_eligible
EOF
review 5 0 not_configured
merge unavailable green 0 0 no await_approval
merge unavailable green 0 0 yes merge

# Local Greptile mode: the score must belong to the PR head.
cat > .agent-workflow.yml <<'EOF'
review:
  greptile:
    mode: local
EOF
a=1111111111111111111111111111111111111111
b=2222222222222222222222222222222222222222
review 3 0 fix
coord decide merge --score 5 --required-checks green --blocking-comments 0 --open-gates 0 --approved yes
expect_rc 2 "local mode requires reviewed/head sha"
coord decide merge --score 5 --required-checks green --blocking-comments 0 --open-gates 0 --approved yes --reviewed-sha "$a" --head-sha "$a"
expect_out merge "local review of the head"
coord decide merge --score 5 --required-checks green --blocking-comments 0 --open-gates 0 --approved yes --reviewed-sha "$a" --head-sha "$b"
expect_out blocked:review_stale "head moved after local review"
coord decide merge --score 5 --required-checks failing --blocking-comments 0 --open-gates 0 --approved yes --reviewed-sha "$a" --head-sha "$b"
expect_out blocked:required_checks_failing "failing checks reported before staleness"
coord decide merge --score 4 --required-checks green --blocking-comments 0 --open-gates 0 --approved yes --reviewed-sha "$a" --head-sha "$a"
expect_out blocked:review "local score 4 still blocks"
coord decide merge --score 5 --required-checks green --blocking-comments 0 --open-gates 0 --approved yes --reviewed-sha 'HEAD' --head-sha "$a"
expect_rc 2 "non-hex sha rejected"

finish
