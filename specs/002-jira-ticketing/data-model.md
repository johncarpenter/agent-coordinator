# Data Model: Jira Ticket Source

## Config (`.agent-workflow.yml`)

| Key | Type | Default | Change |
|-----|------|---------|--------|
| `project.ticket_source` | enum `linear\|jira\|local` | `linear` | adds `jira` |
| `project.jira_project` | string | `""` | new; Jira project key (e.g. `PROJ`); empty = any key |
| `project.linear_team` | string | `""` | unchanged; ignored when source is `jira` or `local` |

Validation: unknown source → error listing `linear|jira|local`; credential-like values (including
`ATATT…` Atlassian tokens) rejected.

## Ticket ID

| Source | Pattern (after upper-casing) | Prefix key | Example |
|--------|------------------------------|------------|---------|
| `linear` | `[A-Z][A-Z0-9]*-[0-9]+` | `linear_team` | `JOTIN-123` |
| `jira` | `[A-Z][A-Z0-9_]*-[0-9]+` | `jira_project` | `PROJ-42`, `MY_PROJ-7` |
| `local` | spec folder name / alias | — | `004-billing` |

Prefix rule: when the prefix key is non-empty, the ticket must start with `<KEY upper-cased>-`;
otherwise `run new` exits 1.

## Capabilities

`ticket_read`/`ticket_write` apply to `linear` and `jira`; dropped only for `local`.

## Run record

Unchanged. `ticket` holds the normalised Jira key; branch/worktree derive from it as for Linear.
