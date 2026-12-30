# AI-assisted contributions

Follow the [working agreement](workflow-v1.md) and [contributor workflow](../CONTRIBUTING.md)
for human and assisted contributions. Use the [review brief](agents/haskell-reviewer.md)
to check the public caller. Keep credentials, private request data and
local session logs out of the checkout and review evidence.
Keep v1 unchanged. Review any new version separately.

## Verification handoff

For [BBB #66](https://github.com/black-belt-badger/black-belt-badger/issues/66),
use the Git checkout and read the accepted
[API obligations](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983)
before inspecting results. Record a prediction, a distinguishing counterexample
and an unknown. Follow the checkout-only guide at `ci/liquid/README.md`.
Edit authored sources, update the reviewed invocation and behavior inventories
when their scope changes, then regenerate disposable evidence with
`ci/check-liquid --prepare` and `ci/check-liquid`. Compare the old and new
contexts, declarations and exports. Keep activation separate from domain proofs.
The profile and its evidence are outside the source distribution. Ordinary
verification still uses the default Stack plan and `runghc ci/Verify.hs`.

## Human decisions and agent reviews

Marek is the sole human maintainer of SEC/EDGAR API and currently holds all
approval authority. Record his decision, scope and stopping point on the owning
issue. Agents may investigate, implement and test within that scope. Return to
Marek if the requirement, risk, scope or decision owner changes. Starting or
resuming parked work, running hosted checks, merging and publishing to Hackage
each require his authorization. If he asks for a green draft PR, hand him the
draft once CI passes.

Independent reviews give Marek technical evidence for his decision. Follow the
[public API review brief](agents/haskell-reviewer.md). When a change calls for
both contract and failure reviews, use distinct reviewers on the same candidate
and dependency pins. Link the owning decision from the PR. Record the base and
head SHAs, pins, each reviewer's identity and role, verdict, commands or other
evidence, and open findings. Recheck affected evidence when the inputs change.

For a decoder change, identify the offline fixture and observed result. Link
CI for the head and proposed merge, and identify which source archives and
standalone consumers were tested. After an authorized merge, record push CI
on the landed SHA. Record downstream acceptance and indexed Hackage
publication when each is verified. See [Preview project state](#preview-project-state).

Marek has delegated no approvals. When a contributor joins, record their name
and role here. Marek may delegate specific decisions in a dated issue entry
naming the person, projects, permitted decisions, limits and decisions he
reserves. Link that decision here and update both records if the delegation
changes or ends.

## Preview project state

Start with a read-only comparison. For each affected claim record the date,
evidence, gap, proposed correction and destination. Leave gaps pending when
evidence is unavailable or ambiguous.

| State | Evidence |
| --- | --- |
| Intent | Compare the issue's acceptance criteria and owner decisions with the diff, tests, manual and PR at its tested head SHA. |
| Integration | Read the merged PR's resulting SHA, including after a squash. Check the change on `main` below and match the [CI push run](https://github.com/black-belt-badger/sec-edgar-api/actions/workflows/ci.yml) and attempt to that SHA. Record missing checks separately. |
| Publication | Compare the release record and tag with the [indexed source, digest and example](../CONTRIBUTING.md#check-the-indexed-example). Inspect the hosted README and its links separately. |

For a merged change, set `result` to the landed SHA and `path` to the
affected file. Check reachability, the actual change and later reversals.

```sh
git fetch origin main
tip=$(git rev-parse FETCH_HEAD)
git show -s --format='%H %T %P' "$result"
git merge-base --is-ancestor "$result" "$tip"
git diff "$result^1" "$result" -- "$path"
git log -p "$result..$tip" -- "$path"
```

A green build or an uploaded Hackage candidate establishes candidate
evidence. See the [candidate checklist](https://github.com/black-belt-badger/sec-edgar-api/issues/7).
For example, [#8](https://github.com/black-belt-badger/sec-edgar-api/issues/8)
records publication of 0.1.0.0 on 2026-12-23. Later edits to the checkout's
README take a separate release to reach the hosted package. Recheck evidence
before applying authorized corrections and read back the result.
