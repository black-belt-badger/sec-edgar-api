# Submissions row alignment and source order

To check the Haskell implementation directly, [replay the public decoder offline](#replay-the-public-decoder-offline).
The model check below runs separately.

Run the [CI check](../../ci/check-submissions) from a Git checkout on Linux
x86-64 with Stack 3.11.1, GHC 9.10.3, Java 21, curl and tar.

```sh
EXPECTED_SHA="$(git rev-parse HEAD)" ./ci/check-submissions
```

The first run downloads [Quint 0.35.1](https://github.com/quint-co/quint/releases/tag/v0.35.1)
and [Apalache 0.62.4](https://github.com/apalache-mc/apalache/releases/tag/v0.62.4)
into `$XDG_CACHE_HOME/quint-tlc` (normally `~/.cache/quint-tlc`). For offline use, set `QUINT_TOOLS_DIR`
to a directory containing `quint-linux-amd64` and `apalache.tgz`. The runner
checks both SHA-256 digests on every invocation. Quint translates
[Submissions.qnt](Submissions.qnt) to temporary TLA+ through a local
Apalache server. The pinned bundle supplies the TLC explicit-state checker.
The [workflow](../../.github/workflows/ci.yml) runs this separately from
the Haskell build and tests.

The [tools-only Stack project](../../ci/submissions/stack.yaml) pins
[`quint-tlc` at `1123271`](https://github.com/black-belt-badger/haskell-verification-tools/tree/11232715bd78db23b829c31a31bfcd56319689dd/quint-tlc).
The lock records the package tree. The verifier uses the threaded runtime for
the runner's bounded subprocess waits. With `EXPECTED_SHA` set, the launcher
checks the exact revision and working tree before Stack can run Hpack.

## Inputs and bounds

The model starts after a successful HTTP response and basic JSON decoding.
Requested and reported CIKs independently range over 123 and 829224 after
normalization. Each column independently has zero, one or two cells.
Each occupied position independently takes one of its listed values.

| Column | Cell choices | Distinct columns |
| --- | --- | ---: |
| `accessionNumber` | Valid accession ending in 000002 at index 0 or 000001 at index 1, or `invalid` at either index | 7 |
| `form` | `10-K/A` or `10-K` | 7 |
| `filingDate` | 2024-11-20 or 2024-11-19, including equal dates | 7 |
| `primaryDocument` | `amended.htm` at index 0 or `annual.htm` at index 1, empty text or `../elsewhere` at either index | 13 |

That gives 4 × 7 × 7 × 7 × 13 = 17,836 combinations. Two specific
three-filing inputs below bring the total to 17,838. The model uses a
private buffer while reading. Each step appends one complete valid row,
accepts the buffer at a simultaneous end, or rejects and clears it. A
terminal state repeats unchanged. TLC checks for deadlocks and must
exhaust 55,375 generated states, 37,537 distinct states and an empty queue.
Review changes in coverage before updating these counts.

## Replay the public decoder offline

The [replay](Replay.hs) reproduces the local experiment in
[PR #34](https://github.com/black-belt-badger/sec-edgar-api/pull/34).
Use a Git checkout on Linux with GHC 9.10.3 and Stack 3.11.1 on `PATH`
and the [build prerequisites](../../CONTRIBUTING.md#reproduce-the-linux-matrix).
From the root, build the local library and replay once per revision.
Stack may need network access to fill its cache from the locked plan.

```sh
stack --system-ghc --no-install-ghc --lock-file error-on-write build sec-edgar-api:lib
mkdir -p .stack-work/replay
stack --system-ghc --no-install-ghc --lock-file error-on-write exec -- \
  ghc --make -fforce-recomp -i -hide-all-packages -Wall -Wcompat -Werror \
    -package base -package aeson -package bytestring -package containers \
    -package text -package http-types -package sec-edgar-api \
    -outputdir .stack-work/replay -o .stack-work/replay/replay design/submissions/Replay.hs
```

Run this command from the same root, offline. It needs only the built
executable and the two [fixture files](#required-traces).

```sh
time .stack-work/replay/replay
```

Expect exit 0 and this summary.

```text
inputs=17838 accepted=147 InvalidPayload=17691 unexpected=0 mismatches=0
```

For each [bounded input](#inputs-and-bounds) and both original fixture
bodies, the replay calls `interpretResponse (prepareSubmissions cik)` with
HTTP 200. Independently, it checks the issuer, all four lengths and every
accession and document against the bounded choices before pairing cells
by position. It compares the ordered list of accessions, forms, dates and
optional URLs. Each nonempty document uses the unpadded requested CIK,
dashless accession and filename from that row.

For each matching issuer there is one empty success, 2 × 2 × 2 = 8
one-row successes (form, date, safe or empty document) and 8² = 64
two-row successes. The same-day fixture adds one, giving
2 × (1 + 8 + 64) + 1 = 147. The other 17,691 inputs, including the short
fixture, must each return `InvalidPayload`.

For the negative control, swap only the first two decoded filings of
the same-day fixture before the same comparison.

```sh
time .stack-work/replay/replay --swap-rows
```

Expect exit 1, `submissions-same-day.json: row order mismatch` with
the expected and observed rows, and the same summary except for
`mismatches=1`. The order diagnostic requires identical row values with
different positions.

On Linux with GHC 9.10.3 the positive run took 0.42 s elapsed and the
control 0.49 s, excluding setup and compilation. At that cost, a single
routine run alongside the default GHC build would be worthwhile for
catching decoder changes that leave the model untouched. This check stays
local for now. It exercises only the listed values and lengths after a
successful status, and cannot establish general decoder correctness.

## Properties and public decoder tests

The properties check the whole payload independently of the read cursor.
See [checkFiler, parseSubmissions and archiveUrl](../../src/SEC/Edgar/Internal.hs).
The [Hspec examples](../../test/OperationsSpec.hs) under `submissions`
exercise the public decoder using local bytes. Run them with the
[offline verifier](../../CONTRIBUTING.md#reproduce-the-linux-matrix).

| Property | Haskell observation |
| --- | --- |
| `issuerMatches` | A different echoed CIK fails, even with four empty columns. |
| `equalLengths` | Shortening any one column fails. A missing third document returns `InvalidPayload` after two valid rows. |
| `validRows`, `allOrNothing` | Four empty columns for the requested issuer return an empty list. A bad second accession even with an empty document, or an unsafe second path, rejects the entire response. |
| `sourceOrder` | The same-day example preserves the positions, accessions, forms including `/A`, and dates. The two-row example also distinguishes the dates. |
| `ownDocument` | An empty name retains a filing with `Nothing`. Each URL uses its own accession and document and the requested CIK, even when the accession starts with a different number. |

## Diagnosing a malformed middle row

The [offline Hspec experiment](../../test/FilingAlignmentSpec.hs) uses the
same-day and short-column fixtures above. In the three-row input it sets
the middle filing date to JSON null and gives the last filing a distinct
date. The public decoder returns `InvalidPayload` for the whole response.

A test-only diagnostic view keeps one slot per original row. It checks the
echoed CIK, requires all four columns and advances them together. In this
example it reports a null filing date at zero-based index 1. Index 2 still
contains accession `0000000123-24-000003`, form `8-K`, its own date and
an empty document. A short column, missing required field or unverifiable
issuer makes the entire diagnostic result unavailable.

**Decision for #45.** A separate diagnostic view is justified for inspecting
this kind of incomplete payload: a caller can distinguish a rejected row
from a filing that legitimately has no primary document. The experiment
only classifies null filing dates in recent filings. It does not establish
a general recovery rule or a need to ship a new operation. Callers that
require a complete filing list should keep using the strict decoder.

## Required traces

Both examples also run in the full safety check. The runner prints the
revision, coverage, matched state counts and accepted rows. It compares
every trace state with the corresponding fixture, including the row values.

- [Same-day rows](../../examples/responses/submissions-same-day.json)
  have lengths 3, 3, 3, 3. The deliberately false `noSameDay` must fail when
  `step` accepts `10-K/A`, `10-K`, then `8-K` with no URL for the final row.
- [Short document column](../../examples/responses/submissions-misaligned.json)
  has lengths 3, 3, 3, 2. The fault in `faultyStep` stops at the shortest
  column. Checking only `equalLengths` must expose the accepted two-row
  prefix. Haskell rejects this same input without returning a prefix.

Each trace requires TLC exit 12 and the named violation. A timeout,
compilation error, missing exploration or different failure fails the job.

The model represents a URL by its issuer, accession and document, or an
empty list when absent. It abstracts JSON types and syntax, CIK parsing,
calendar validation, the accession and safe-path grammars, URL formatting
and error diagnostics. The Haskell examples check concrete values including
the final URL strings. The finite search does not establish equivalence to
the Haskell implementation or cover arbitrary response lengths.
