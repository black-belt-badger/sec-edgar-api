# Pass 3 · CIK normalization and ticker lookup

[BBB #66](https://github.com/black-belt-badger/black-belt-badger/issues/66)
uses API-03.r1 and API-04.r1 from the
[approved Draft 3](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983).
The caller parses a textual CIK or interprets a company catalogue response
and queries it by ticker. The textual inputs `2` and `0000000002` identify
the same issuer. `00000000002` fails at the raw width check. A duplicate
ticker row for CIK 7 still gives one match. A valid row for the requested
ticker cannot salvage a catalogue containing a malformed required row.

## Finite inputs and offline replay

[CikTicker.qnt](CikTicker.qnt) chooses one of 30 explicit inputs. One step
decides the result, and the terminal state repeats. The runner requires
90 generated states, 60 distinct states and an empty queue. These are the
30 initial states, the 30 terminal states and one successor per state,
counting the initial states in the generated total. The model calculates
results from the rules and compares them with literal expectations for
each input.

The CIK model takes code points, checks raw width and ASCII admission,
removes leading zeros, rejects zero and pads the surviving digits with
zeroes. Numeric issuer CIKs use a pair representing billions and the
nonnegative remainder modulo a billion. Pair comparison expresses the
inclusive numeric interval using integers within TLC's supported range.
The ticker model takes decoded rows, including a flag for structural
validity. It validates every row before lookup, folds code points A–Z,
compares whole keys and counts distinct CIKs. Issuers in a model result
use a stable representation of the finite set; issuer ordering and
duplicate title choice are outside the Pass 3 lookup comparison.

The matching Hspec examples build inputs and assert results independently
of Quint. They use `parseCik`, `renderCik`, the result of the public
`prepareTickerTable` operation at HTTP 200 and `lookupTicker`. The table
observations compare the constructors and padded issuer CIKs, preserving
multiplicity when comparing the ambiguity candidates. Choices of duplicate titles
are unconstrained. The cases use synthetic rows with the existing JSON
fixture helper and never fetch the SEC catalogue.

| Hspec group | Model IDs and observations |
| --- | --- |
| [Pass 3 CIK text](../../test/FilingsSpec.hs) (13) | `empty`, `zero`, `padded-zero`, `eleven-leading-zero`, `eleven-nonzero`, `colon` and `non-ascii-digit` reject. `one`, `two` and `two-padded` render ten positions; the two spellings of 2 give equal CIKs. `suffix` and `suffix-padded` render `0001020300` with the original suffix. `max-text` renders all ten nines. |
| [Pass 3 CIK numeric ticker rows](../../test/OperationsSpec.hs) (5) | `numeric-negative` (−1), `numeric-zero` (0) and `numeric-overflow` (10,000,000,000) yield `InvalidPayload`. `numeric-minimum` (1) and `numeric-maximum` (9,999,999,999) each yield a unique issuer with the padded CIK. |
| [Pass 3 ticker lookup](../../test/OperationsSpec.hs) (12) | `empty-catalogue` yields no match. `ascii-edges` matches `@AZ[Ä` as `@az[Ä` for CIK 7. `punctuation-before-a`, `punctuation-after-z` and `non-ascii-case` change a preserved code point and miss. `punctuation-key` finds only the dash key for CIK 9. `prefix`, `leading-space` and `trailing-space` miss. `duplicate-cik` gives one issuer (7), and `distinct-ciks` gives both (7 and 8). `malformed-required` puts a row missing its title alongside the valid matching row and yields `InvalidPayload`. |

Other runtime witnesses in `FilingsSpec` check all ten input widths and
probe the distinction between lexical `Ord Cik` and numeric ordering of
padded renderings. For example, the canonical `10` sorts before `2` while
the padded rendering of 2 sorts before that of 10. `OperationsSpec`
checks Aeson's fractional CIK refusal, catalogue object-key permutation,
the recorded SBUX identity and the operation's request and response
classification. Those examples cover runtime details that the model
abstracts away, including `Text` and JSON decoding. The graph covers only
the listed input domain. It offers no exhaustive claim about catalogue
data, the JSON parser or the full range of CIK text and ticker symbols.

## Reachability and counterexamples

TLC must violate each named trigger on the allowed action and the target
property on its paired faulty action. The runner requires exit 12 at
the named invariant and verifies the case ID, pending state and terminal
result of each two-state trace.

| Trigger on the allowed action | Fault and violated property | Allowed → faulty |
| --- | --- | --- |
| `noRawWidthTrigger` · `eleven-leading-zero` | `wrongRawWidth`, `textNormalization` | refused → `0000000002` |
| `noSuffixTrigger` · `suffix-padded` | `wrongSuffix`, `textNormalization` | `0001020300` → `0001020301` |
| `noNumericMaximumTrigger` · `numeric-maximum` | `wrongNumericMaximum`, `numericBoundary` | unique 9,999,999,999 → `InvalidPayload` |
| `noFoldZTrigger` · `ascii-edges` | `wrongFoldZ`, `tickerLookup` | unique 7 → `NoMatch` |
| `noPrefixTrigger` · `prefix` | `wrongPrefix`, `tickerLookup` | `NoMatch` → ambiguous 7, 8, 9 |
| `noDuplicateTrigger` · `duplicate-cik` | `wrongDuplicate`, `tickerLookup` | unique 7 → ambiguous 7, 7 |
| `noDistinctTrigger` · `distinct-ciks` | `wrongDistinct`, `tickerLookup` | ambiguous 7, 8 → unique 7 |
| `noMalformedTrigger` · `malformed-required` | `wrongMalformed`, `tickerLookup` | `InvalidPayload` → unique 7 |

## Run the checks

Use Stack 3.11.1, GHC 9.10.3, Java 21 and the
[pinned Quint 0.35.1 and Apalache 0.62.4 tools](../submissions/README.md).
Run from the checkout root. The exact-revision model command requires a
clean committed checkout and a local loopback socket for translation.

```sh
EXPECTED_SHA="$(git rev-parse HEAD)" ./ci/check-submissions --cik-ticker
stack --system-ghc --no-install-ghc --lock-file error-on-write test sec-edgar-api:test:spec \
  --ghc-options='-Wall -Wcompat -Werror' \
  --test-arguments='--seed=9124 --match "Pass 3 CIK" --match "Pass 3 ticker lookup"'
```

The existing Quint head and merge jobs run this model after the separate
Submissions and request/response checks. Hspec runs in the existing
library verification jobs and both source archives. Model inputs and
the model runner are checkout-only.

## Worker measurements

The prewarmed pinned Cabal profile built the candidate Hspec suite and
runner with GHC 9.10.3 and warnings as errors in 16.91 s, then rebuilt the
runner after the trace representation update in 5.27 s. The offline
replay took 0.01 s for 30 examples. The full seeded Hspec suite took
0.17 s for 183 examples. Both runs had zero failures.

Quint 0.35.1 typechecked in 1.40 s. Its seeded TypeScript simulator
checked all three invariants in 600 traces in 2.18 s, visiting all 30
case IDs. A further 28.17 s covered all eight reachable triggers and
eight corresponding fault violations, including both states and expected
outputs. These are elapsed worker measurements on Linux. Exhaustive TLC
and its timing require the coordinator's exact-SHA check. The worker's
model runner was blocked at local socket creation.
