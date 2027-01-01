# AI-assisted contributions

## Edit and check the offline guide

Use the [requirements table](../design/requirements/requirements.tsv) for
wording and owners. Read `design/requirements/README.md` in the checkout
for authority and applicability. Only the maintainer can change scope.
The Haskell definitions own behavior. Edit package membership in
`package.yaml` and regenerate the root Cabal file with Hpack 0.39.6.
Keep existing lessons, tests and models at their own paths.

The checkout has one generator and a separate fault test. Use Linux x86-64
with Node 24.22.3 as pinned in `design/evidence/receipt.json`. It uses
only built-in modules. No package install, browser or diagram service is needed.
The renderer emits PlantUML, SVG and text from the same reviewed events.
It uses fixed coordinates and emits text without measuring local fonts.

```sh
export LC_ALL=C.UTF-8 TZ=UTC
node scripts/derive.mjs --offline --check
node scripts/check-views.mjs
```

For an intentional change, edit the scenario in `design/evidence/tasks.json`
or its cited source. Keep literal output from a reviewed replay. Rerun
affected checks before refreshing input SHA-256 values and the review date.
See `design/evidence/README.md` for the receipt rules. Run
`node scripts/derive.mjs --offline --write`, inspect the complete diff and
commit the reviewed outputs. Remove obsolete files explicitly after review.
Check the committed tree again. To compare a second empty directory, add
its path after `--write`. To inspect each fresh source extraction before
building, run `node scripts/derive.mjs --offline --archive ROOT`. Add the
directory containing the rendered module pages as the last argument to
check Haddock anchors. Keep the two archive reviews and hosted review separate.

Keep the [past](../design/past.md) append-only. Update the
[present](../design/present.md) deliberately and leave the
[future](../design/future.md) to the maintainer. A changed input, new
decision or elapsed review date retires affected evidence. Stop the
disputed claim and report the input, counterexample and impact to the
issue owner. Never fix a discrepancy by editing generated prose.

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

Follow the [BBB maintainer
policy](https://github.com/black-belt-badger/black-belt-badger/blob/main/docs/maintainer-policy.md).
The maintainer holds approval authority for this repository. Use the owning
issue to reach the maintainer and record the decision, scope and stopping point.
Agents may investigate, implement and test within that scope. Return to the
maintainer if the requirement, risk, scope or decision owner changes. Starting
or resuming parked work, running hosted checks, merging and publishing to
Hackage each require maintainer authorization. When the maintainer requests a
green draft PR, hand back the draft once CI passes.

An independent reviewer did not author the change. A technical verdict applies
to the recorded revision and supplies evidence for the maintainer’s decision.
Follow the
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

No approvals are currently delegated. A delegation is a dated decision on the
owning issue. Record the delegate, repositories, permitted actions, limits,
reserved decisions and expiry. Link the grant from this guide while it applies.
Check the latest entry for expiry, changes or revocation before acting. Record
any change at the same location and update the link here when the delegation
ends.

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
