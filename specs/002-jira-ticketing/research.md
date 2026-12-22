# Research: Jira Ticket Source

## Project-key config key

- **Decision**: New key `project.jira_project` (default `""`), used only when `ticket_source: jira`.
- **Rationale**: Mirrors `project.linear_team` one-to-one; existing configs keep working; each
  source's key is self-describing.
- **Alternatives**: Rename `linear_team` to a generic `ticket_prefix` — breaks existing configs and
  needs an alias (no shims policy). Reusing `linear_team` for Jira — misleading name.

## Jira issue-key format

- **Decision**: Jira IDs match `^[A-Z][A-Z0-9_]*-[0-9]+$` after upper-casing. Linear keeps
  `^[A-Z][A-Z0-9]*-[0-9]+$`.
- **Rationale**: Jira's default project-key rule is "starts with an uppercase letter, followed by
  uppercase letters, digits, or underscores". Linear team keys have no underscores; keeping its
  pattern avoids changing Linear behaviour (FR-010).
- **Alternatives**: One shared pattern with underscores — harmless but alters Linear validation.

## Reaching Jira

- **Decision**: Through whatever Jira/Atlassian integration the harness session has (e.g. the
  Atlassian Remote MCP, a community Jira MCP, or a signed-in `acli`/`jira` CLI run by the harness),
  mapped to the existing `ticket_read`/`ticket_write` capabilities.
- **Rationale**: Constitution I — no bundled clients or credentials; capability names stay
  provider-neutral, so config needs no change beyond the source.
- **Alternatives**: Separate `jira_read`/`jira_write` capabilities — needless config churn.

## Rich-text descriptions

- **Decision**: Agent reads the description/comments as rendered text or Markdown when the
  integration offers it; otherwise interprets Atlassian Document Format / wiki markup itself.
  Documented in `workflow.md` intake.
- **Rationale**: Pure agent-side concern; `coord` never sees ticket content.

## Readiness

- **Decision**: Unchanged rule: `ready_label` in issue labels, or issue status name in
  `ready_states` (case-sensitive match on the status name as shown by Jira).
- **Rationale**: Same semantics as Linear states.

## Write-back

- **Decision**: Comments only (branch at intake, outcome at finish), only when `ticket_write` is
  available. No automatic status transitions.
- **Rationale**: Matches Linear behaviour; Jira transitions are workflow-specific and risky.

## Credential detection

- **Decision**: Add Atlassian API token pattern `ATATT[A-Za-z0-9_=-]{15,}` to `SECRET_AWK`.
- **Rationale**: Atlassian Cloud API tokens start with `ATATT`; protects config/run records
  (SC-005) like `lin_api_` does for Linear.
