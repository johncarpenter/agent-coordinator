# Quickstart: validate Jira ticket source

## Automated

```sh
sh tests/run.sh          # all suites, including tests/test_jira.sh
```

Expected: every suite passes; `test_jira.sh` covers the [coord-cli contract](contracts/coord-cli.md).

## Manual (helper only, no Jira needed)

In a scratch git repo with `origin` set:

```sh
printf 'project:\n  ticket_source: jira\n  jira_project: proj\n' > .agent-workflow.yml
coord config validate            # ok
coord run new proj-12            # prints PROJ-12-<timestamp>
coord run new OTHER-5            # exit 1, names project.jira_project
coord capabilities               # ticket_read, repo_pr, repo_checks, review_status
```

## End to end (agent session with a Jira integration)

1. Configure as above with a real project key.
2. `/coordinate start PROJ-123`.
3. Expect: capability discovery records `ticket_read via <jira tool>`, intake summarises the Jira
   issue, identity report names `PROJ-123` and its summary, worktree branch `agent/proj-123-<slug>`.
4. Without a Jira integration: the run stops before `run new`, naming `ticket_read`.
