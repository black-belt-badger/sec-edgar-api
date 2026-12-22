# AI-assisted contributions

Use the [contributor workflow](../CONTRIBUTING.md) whether you work directly
or use an assistant to draft changes, tests, or reviews. Agree on the
expected result in the issue, review the diff, and record verification
against the tested revision. Keep credentials, private request data, and
local session logs out of the checkout and review evidence.

## Preview project state

At closeout, compare the issue and review with the integration history,
the affected requirements or user documentation, and any release record.
Start with a read-only preview. For each affected claim, record the
evidence, the proposed correction, and the destination. Leave gaps pending
when the evidence is unavailable or ambiguous.

| State | Evidence |
| --- | --- |
| Planned | The issue records the proposed behavior and its acceptance criteria. Record any maintainer decision separately. |
| Integrated | A merged review identifies the resulting commit, and that commit is reachable from `main` and contains the change. Record the resulting commit after a squash as well as the tested candidate SHA. |
| Published | A public release record and available artifact identify the version containing the change. See the [publication checklist](https://github.com/black-belt-badger/sec-edgar-api/issues/8). |

A green build or an uploaded Hackage candidate establishes candidate
evidence. The [candidate checklist](https://github.com/black-belt-badger/sec-edgar-api/issues/7)
records that evidence before publication. Keep the issue or review as the
record of meaningful outcomes and update affected documentation once the
evidence supports the claim. Recheck the latest evidence before applying any
approved tracker updates.
