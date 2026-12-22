#!/bin/sh
# ticket_source: jira — Jira issue keys, project-key restriction, capabilities.
. "$(dirname -- "$0")/lib.sh"

repo=$(new_repo jira)
cd "$repo" || exit 1
printf 'project:\n  ticket_source: jira\n  jira_project: proj\n  linear_team: JOTIN\n' > .agent-workflow.yml

coord config validate
expect_rc 0 "jira source is valid"

# Keys are upper-cased; the configured project key applies, linear_team does not.
coord run new proj-12
expect_rc 0 "lower-case key accepted"
expect_out_has 'PROJ-12-' "key normalised to upper case"
coord run get PROJ-12 status
expect_out active "run recorded under the normalised key"
coord run new JOTIN-1
expect_rc 1 "linear_team ignored for jira"
expect_err_has 'does not belong to project.jira_project PROJ' "names the jira key"
coord run new PROJX-3
expect_rc 1 "key sharing a prefix with the project is refused"

# Malformed keys.
for bad in PROJ 12 PROJ-x 1PROJ-2 _PROJ-2 PROJ--2; do
  coord run new "$bad"
  expect_rc 2 "malformed key $bad rejected"
done
coord run new PROJ
expect_err_has 'expected e.g. PROJ-123' "jira example in error"

# Underscore keys are valid Jira project keys.
printf 'project:\n  ticket_source: jira\n  jira_project: my_proj\n' > .agent-workflow.yml
coord run new my_proj-7
expect_rc 0 "underscore key accepted"
expect_out_has 'MY_PROJ-7-' "underscore key normalised"
coord worktree create MY_PROJ-7 --slug "Fix login" --no-fetch
expect_rc 0 "worktree for jira key"
coord run get MY_PROJ-7 branch
expect_out agent/my_proj-7-fix-login "branch from jira key"

# Empty project key: any well-formed key.
printf 'project:\n  ticket_source: jira\n' > .agent-workflow.yml
coord run new OPS-1
expect_rc 0 "no project key restriction when empty"

# Ticket capabilities stay required for Jira.
coord capabilities
expect_out "$(printf 'ticket_read\nrepo_pr\nrepo_checks\nreview_status')" "jira keeps ticket capabilities"

# Linear is unchanged: no underscores in team keys.
printf 'project:\n  linear_team: my_proj\n' > .agent-workflow.yml
coord run new MY_PROJ-8
expect_rc 2 "linear rejects underscore keys"
expect_err_has 'expected e.g. JOTIN-123' "linear example in error"

finish
