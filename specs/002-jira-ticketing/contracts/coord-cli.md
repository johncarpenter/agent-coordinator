# Contract: `coord` CLI delta for `ticket_source: jira`

Extends `specs/001-harness-coordinator/contracts/coord-cli.md`. All commands taking `TICKET`:

| Input | Result |
|-------|--------|
| `proj-12` | normalised to `PROJ-12` |
| `MY_PROJ-7` | accepted (underscore allowed for Jira only) |
| `PROJ` / `12` / `PROJ-x` | exit 2 `invalid ticket id` |

`coord run new TICKET`:

| `jira_project` | Ticket | Result |
|----------------|--------|--------|
| `proj` | `PROJ-12` | exit 0, run created |
| `PROJ` | `OTHER-5` | exit 1 `ticket OTHER-5 does not belong to project.jira_project PROJ` |
| `""` | any valid key | exit 0 |

`linear_team` is ignored when `ticket_source: jira`.

`coord capabilities`: same as `linear` (configured list, `ticket_read`/`ticket_write` kept).

Linear (`ticket_source: linear`) behaviour is unchanged, including rejecting `MY_PROJ-7`.
