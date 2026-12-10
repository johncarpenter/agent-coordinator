# Data Model: Harness-led Development Coordinator

All persisted data is local plain text under the state root
`<git-common-dir>/agent-coordinator/` (override: `COORD_STATE_DIR`). Nothing here is committed.

```text
agent-coordinator/
├── runs/<TICKET>/run.env         # Run record (key=value)
├── runs/<TICKET>/evidence.tsv    # Evidence log (append-only)
└── archive/<RUN_ID>/             # Replaced completed runs (run.env + evidence.tsv)
```

## Ticket ID

- `linear` source: pattern `^[A-Za-z][A-Za-z0-9]*-[0-9]+$`; normalized to upper case (`jotin-123` → `JOTIN-123`).
- `local` source: a Spec Kit folder name under `project.local_specs_dir` (`^[A-Za-z0-9][A-Za-z0-9._-]*$`,
  case kept). An alias resolves, in order, to: an exact run; a unique run named `<alias>-*`/`*-<alias>`;
  an exact spec folder; a unique spec folder named `<alias>-*`/`*-<alias>`. Several matches → exit 3.
- Used as the run directory name; anything else is rejected (prevents path injection).

## Run record (`run.env`)

One `key=value` per line; value runs to end of line; newlines in values are replaced with spaces.
The file is parsed, never `source`d. Unknown keys are rejected on write.

| Field | Set by | Description |
|-------|--------|-------------|
| `run_id` | `run new` | `<TICKET>-<UTC yyyymmddHHMMSS>` |
| `ticket` | `run new` | Normalized ticket ID |
| `repository` | `run new` / `run set` | `owner/name`; defaults to `project.github_repository` |
| `status` | lifecycle verbs only | `active` \| `paused` \| `stopped` \| `completed` |
| `stage` | `run stage` | See stages below |
| `created_at`, `updated_at` | automatic | ISO-8601 UTC |
| `base_branch` | `run new` | From config `project.base_branch` |
| `branch`, `worktree` | `worktree create/adopt` | Branch name; absolute physical worktree path |
| `head_sha` | `worktree *` / `run set` | Latest commit SHA observed |
| `spec_dir` | `run set` | Spec Kit feature dir (relative to worktree) |
| `pr_url` | `run set` | The single PR for this run |
| `review_score` | `run set` | Last observed Greptile score `1`–`5` or `unavailable` |
| `review_cycles` | `run bump-cycles` | Completed automated fix cycles (integer, starts 0) |
| `review_sha` | `run set` | Commit the recorded `review_score` belongs to (`local` Greptile mode) |
| `ci_status` | `run set` | `green` \| `failing` \| `pending` \| `unknown` |
| `merge_sha` | `run set` | Merge commit SHA after observed merge |
| `deploy_result` | `run set` | `succeeded` \| `failed` \| `pending` \| `not_configured` |
| `deploy_url` | `run set` | Link to deployment run/environment |
| `pause_reason`, `pending_decision`, `pause_options`, `resume_action` | `run pause` / cleared by `run resume` | Pause payload (all required together) |
| `stop_reason` | `run stop` | Why the run was stopped |

**Validation**: values containing secret-like patterns are rejected (see config-schema contract).

### Stages

`intake → specify → clarify → plan → tasks → analyze → implement → verify → pr → review → ci → merge → deploy → done`

`clarify` and `analyze` are optional. Stages may move backward (e.g. `review → implement` for a fix
cycle). The stage is descriptive; gates are enforced by `decide` and the skill, not by stage order.

### Status transitions

```mermaid
stateDiagram-v2
  [*] --> active: run new
  active --> paused: run pause
  paused --> active: run resume
  active --> stopped: run stop
  paused --> stopped: run stop
  stopped --> active: run resume
  active --> completed: run complete
  completed --> [*]
```

- `run new` refuses (exit 3) while a record exists with status `active`/`paused`/`stopped`.
- `run new --replace` is allowed only for `completed`; the old record moves to `archive/<RUN_ID>/`.

## Evidence entry (`evidence.tsv`)

Tab-separated: `timestamp	kind	result	summary	ref`. Tabs/newlines in fields become spaces.

| Field | Values |
|-------|--------|
| `kind` | `tool`, `spec`, `check`, `branch`, `pr`, `ci`, `review`, `decision`, `merge`, `deploy`, `note` |
| `result` | `pass`, `fail`, `pending`, `skipped`, `info`, `approved`, `blocked` |
| `summary` | One-line human summary (e.g. command + outcome) |
| `ref` | Optional URL/path/SHA |

## Workflow config (`.agent-workflow.yml`)

Optional file at the repository root, merged over the package `defaults.yml`. Full schema in
[contracts/config-schema.md](./contracts/config-schema.md).

## Relationships

- One **Ticket** has at most one non-completed **Run** per repository.
- One **Run** owns one branch, one worktree, at most one PR, and many **Evidence** entries.
- A **Run** reads one effective **Workflow config** (from its worktree root).
