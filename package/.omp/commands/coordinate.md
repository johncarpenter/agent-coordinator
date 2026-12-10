---
description: Coordinate a ticket through spec, implementation, PR review, CI, merge and deploy with human gates
argument-hint: "start|status|resume|stop <ticket-id> [decision or reason]"
---

Coordinator request: `$ARGUMENTS`

Read `skill://coordinator` now and follow it exactly for this request:

- first word = action (`start`, `status`, `resume`, `stop`)
- second word = ticket ID (optional only for `status`)
- remaining text = the user's decision (`resume`) or stop reason (`stop`)

If the action is missing or unknown, or the ticket is missing where required, reply with this
usage and take no other action:

```text
/coordinate start <ticket-id>
/coordinate status [<ticket-id>]
/coordinate resume <ticket-id> [decision]
/coordinate stop <ticket-id> [reason]
```
