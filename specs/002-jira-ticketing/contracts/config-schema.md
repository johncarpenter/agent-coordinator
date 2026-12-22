# Contract: config schema delta

Extends `specs/001-harness-coordinator/contracts/config-schema.md`.

```yaml
project:
  ticket_source: jira        # linear (default) | jira | local
  jira_project: PROJ         # Jira project key; empty = accept any key
```

- `coord config validate` accepts `ticket_source: jira`; any other unknown value fails with
  `expected one of linear|jira|local`.
- `coord config get project.jira_project` prints the value (default empty).
- A value matching an Atlassian API token (`ATATT…`) in any key fails validation as a credential.
