#!/bin/sh
# ticket_source: local — Spec Kit feature folders as tickets, alias resolution, capabilities.
. "$(dirname -- "$0")/lib.sh"

repo=$(new_repo specs)
cd "$repo" || exit 1
mkspec() { mkdir -p "$repo/specs/$1" && printf '# %s\n' "$1" > "$repo/specs/$1/spec.md"; }
mkspec 004-billing
mkspec 005-billing-export
mkspec 010-billing
mkspec 006-auth
mkdir -p specs/007-draft   # no spec.md: not a spec
printf 'project:\n  ticket_source: local\n  linear_team: JOTIN\n' > .agent-workflow.yml

# Spec lookup by full name, number prefix, or name suffix.
coord spec find 004-billing
expect_out specs/004-billing "exact folder"
coord spec find 004
expect_out specs/004-billing "number prefix"
coord spec find auth
expect_out specs/006-auth "name suffix"
coord spec find billing
expect_rc 3 "ambiguous alias"
expect_err_has '004-billing 010-billing' "candidates listed"
coord spec find 007
expect_rc 4 "folder without spec.md is not a spec"
coord spec find ../etc
expect_rc 2 "path-like id rejected"

# Runs use the canonical folder name; linear_team does not apply to local specs.
coord run new 004
expect_rc 0 "start by number prefix"
expect_out_has '004-billing-' "run id uses the folder name"
coord run get 004-billing spec_dir
expect_out specs/004-billing "spec dir recorded"
coord run get 004 status
expect_out active "alias resolves to the existing run"
coord run new 004-billing
expect_rc 3 "same spec under another alias is a duplicate"
coord run new Auth
expect_rc 4 "case-sensitive: no spec called Auth"
coord run new 006-auth
expect_rc 0 "second spec runs independently"
coord run new 009-missing
expect_rc 4 "no spec, no run"

# Worktree branch from a local id.
coord worktree create 006 --slug "Auth" --no-fetch
expect_rc 0 "worktree for local spec"
coord run get 006 branch
expect_out agent/006-auth-auth "branch from spec folder"

# Capabilities: no ticket tools for local specs; review_local added in Greptile local mode.
coord capabilities
expect_out "$(printf 'repo_pr\nrepo_checks\nreview_status')" "ticket capabilities dropped"
printf 'project:\n  ticket_source: local\nreview:\n  greptile:\n    mode: local\n' > .agent-workflow.yml
coord capabilities
expect_out "$(printf 'repo_pr\nrepo_checks\nreview_status\nreview_local')" "review_local added"
rm .agent-workflow.yml
coord capabilities
expect_out "$(printf 'ticket_read\nrepo_pr\nrepo_checks\nreview_status')" "linear defaults unchanged"

finish
