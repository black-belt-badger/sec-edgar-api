# AI-assisted contributions

Follow the [working agreement](workflow-v1.md) and [contributor workflow](../CONTRIBUTING.md)
for human and assisted contributions. Use the [review brief](agents/haskell-reviewer.md)
to check the public caller. Keep credentials, private request data and
local session logs out of the checkout and review evidence.
Keep v1 unchanged. Review any new version separately.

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
