#!/bin/sh
# Config parsing, defaults merge, and validation.
. "$(dirname -- "$0")/lib.sh"

repo=$(new_repo cfg)
cd "$repo" || exit 1
cfgfile="$repo/.agent-workflow.yml"
write_cfg() { printf '%s\n' "$1" > "$cfgfile"; }

# Defaults apply when no config exists.
coord config validate
expect_rc 0 "defaults validate"
coord config get project.base_branch
expect_out main "default base branch"
coord config get verification.commands
expect_rc 0 "empty list get"
expect_out '' "empty list prints nothing"

# Overrides: scalars, lists replace defaults wholesale, quoting, comments.
write_cfg '# project config
version: 1
project:
  base_branch: "release"   # quoted with comment
  github_repository: org/app
verification:
  commands:
    - pnpm lint
    - "pnpm test -- --run"
  advisory_ci_checks:
capabilities:
- ticket_read
review:
  greptile:
    max_fix_cycles: 3'
coord config validate
expect_rc 0 "valid override config"
coord config get project.base_branch
expect_out release "quoted scalar override"
coord config show
expect_out_has 'verification.commands[]=pnpm lint' "first list item"
expect_out_has 'verification.commands[]=pnpm test -- --run' "quoted list item"
expect_out_has 'verification.advisory_ci_checks[]' "null list becomes empty list"
expect_out_has 'review.greptile.max_fix_cycles=3' "nested override"
expect_out_has 'review.greptile.score_4=human_review' "sibling default kept"
coord config get capabilities
expect_out ticket_read "list replaces default list"

# Each invalid config fails validation with a pointed message.
invalid() { # yaml expected-stderr description
  write_cfg "$1"
  coord config validate
  expect_rc 1 "$3"
  expect_err_has "$2" "$3"
}
invalid 'project:
  foo: bar' 'project.foo: unknown key' "unknown key"
invalid 'release:
  merge_mode: sometimes' 'expected one of human_approval|auto_when_eligible' "bad enum"
invalid 'review:
  greptile:
    max_fix_cycles: 9' 'expected an integer in 0..5' "int out of range"
invalid 'harness:
  analyze_before_implementation: yes' 'expected true or false' "non-boolean"
invalid "project:
	base_branch: main" 'tab used for indentation' "tab indentation"
invalid 'project: {base_branch: main}' 'unsupported YAML construct' "flow mapping"
invalid 'verification:
  commands:
    - name: lint' 'lists of mappings are not supported' "list of mappings"
invalid 'project:
  linear_token: abc' 'looks like a credential' "secret-like key"
invalid 'project:
  github_repository: ghp_abcdefghijklmnopqrstuvwxyz0123' 'value looks like a credential' "secret-like value"
invalid 'project:
  jira_project: ATATT3xFfGF0abcdefghij0123' 'value looks like a credential' "Atlassian API token value"
invalid 'project:
  branch_pattern: "agent/{slug}"' 'must contain {ticket-id}' "branch pattern without ticket"
invalid 'capabilities:
  - linear_mcp_server' 'expected one of' "capability bound to a server name"
invalid 'review:
  greptile:
    mode: both' 'expected one of pr|local' "unknown greptile mode"
invalid 'project:
  ticket_source: github' 'expected one of linear|jira|local' "unknown ticket source"
invalid 'project: main' 'project: expected a mapping' "scalar where mapping expected"
invalid 'verification:
  documentation:
    - a' 'expected a scalar value, got a list' "list where scalar expected"
invalid 'project:
  base_branch: main
project:
  ready_label: x' 'duplicate key project' "duplicate key"

# show/get refuse to emit an invalid config.
write_cfg 'release:
  merge_mode: sometimes'
coord config show
expect_rc 1 "show on invalid config"
coord config get release.merge_mode
expect_rc 1 "get on invalid config"

# Lookup errors.
rm -f "$cfgfile"
coord config get project.nope
expect_rc 4 "unknown key lookup"
coord config validate --file "$repo/missing.yml"
expect_rc 4 "explicit missing file"

# Local Greptile mode and its capability are accepted.
write_cfg 'review:
  greptile:
    mode: local
capabilities:
  - ticket_read
  - review_local'
coord config get review.greptile.mode
expect_out local "greptile local mode"
rm -f "$cfgfile"
coord config get review.greptile.mode
expect_out pr "greptile mode defaults to pr"

finish
