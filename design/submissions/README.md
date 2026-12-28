# Submissions row alignment and source order

Run the [CI check](../../ci/check-submissions.py) from a Git checkout on Linux
x86-64 with Python 3.12+, Java 21, curl and tar.

```sh
python3 ci/check-submissions.py
```

The first run downloads [Quint 0.35.1](https://github.com/quint-co/quint/releases/tag/v0.35.1)
and [Apalache 0.62.4](https://github.com/apalache-mc/apalache/releases/tag/v0.62.4)
into `.stack-work/submissions-tools`. For offline use, set `QUINT_TOOLS_DIR`
to a directory containing `quint-linux-amd64` and `apalache.tgz`. The runner
checks both SHA-256 digests on every invocation. Quint translates
[Submissions.qnt](Submissions.qnt) to temporary TLA+ through a local
Apalache server. The pinned bundle supplies the TLC explicit-state checker.
The [workflow](../../.github/workflows/ci.yml) runs this separately from
the Haskell build and tests.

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

## Required traces

Both examples also run in the full safety check. The runner prints the
revision, tool versions, coverage, traces and elapsed time. It compares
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
