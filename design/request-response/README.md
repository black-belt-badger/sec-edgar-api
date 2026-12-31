# Pass 3 · Request preparation and response classification

[BBB #66](https://github.com/black-belt-badger/black-belt-badger/issues/66)
uses API-01.r1 and API-02.r2 from the
[approved Draft 3](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983).
The caller takes a prepared HTTPS GET and supplies the corresponding HTTP
status and bytes. A distinguishing case is an otherwise valid 206. The
primary index can succeed, while both complete operations require exactly
200 and return `InvalidPayload` on 206. A 429 must win even if decoding would fail.

## Bounds and claims

[RequestResponse.qnt](RequestResponse.qnt) chooses one of 72 inputs at
initialization. One transition prepares the target or classifies the
response. The terminal state repeats. The runner requires complete TLC
exploration with 216 generated states, 144 distinct states and an empty
queue. There are 72 initial states, 72 terminal states and one successor
from each state.

- **Requests (12)** use one concrete target per operation except Concept and
  Frame, which each have a second case for an API-owned spelling. The
  invariant checks GET, TLS, 443, authority, path, empty query and absent
  User-Agent.
- **Responses (60)** use six numeric status codes (199, 200, 206, 299, 300,
  429) crossed with ten family/body pairs. JSON has valid, malformed,
  schema and issuer classes. The primary index, complete index and complete
  text each have valid and invalid payload classes. The model calls the
  latter class `schema` for uniform case IDs. The status rule uses the
  closed interval 200–299 and has priority over the body class and complete
  policy. Successful JSON distinguishes syntax and payload errors. A
  primary index delegates every in-band status, and both complete operations
  delegate only 200.

The model uses supplied decoder classes and concrete route strings. The
Haskell tests exercise public constructors, request fields, routing and
escaping, fixture bytes, issuer and payload validation, and response
construction. Non-forcing of an unsuccessful body is observed by supplying
a throwing thunk to `interpretResponse`. The finite decision model
doesn't observe evaluation, status reason text, JSON syntax, HTML parsing,
byte length, header matching, arbitrary routes and codes, live transport,
identity configuration or pacing. The model inputs and runner stay in the
checkout; the Hspec witnesses use existing packaged fixtures.

## Replay the cases

Use Linux with Stack 3.11.1, GHC 9.10.3, Java 21 and the
[pinned quint-tlc tool cache](../submissions/README.md). Run from the
checkout root with an exact committed revision. The compiler and runner use
a local loopback connection during model translation.

```sh
EXPECTED_SHA="$(git rev-parse HEAD)" ./ci/check-submissions --request-response
stack --system-ghc --no-install-ghc --lock-file error-on-write test sec-edgar-api:test:spec \
  --ghc-options='-Wall -Wcompat -Werror' --test-arguments='--seed=9124 --match "Pass 3"'
```

The existing Quint head and merge jobs run the separate Submissions check
first, then this model. The replay runs as ordinary Hspec in the existing
verification jobs and from both source archives. Expect 75 Hspec examples
(72 direct cases, one additional lazy-body example with three codes, and
two wrong-output checks).

### Request case IDs

The [OperationsSpec](../../test/OperationsSpec.hs) and
[DocumentIndexSpec](../../test/DocumentIndexSpec.hs) groups `Pass 3 requests`
and `Pass 3 archive requests` use the model's operation IDs as example names.
Each independently asserts a concrete path and the full default request.

| Authority | IDs | Constructed input |
| --- | --- | --- |
| `www.sec.gov` | `ticker` | Company ticker catalogue |
| `data.sec.gov` | `submissions`, `history-index`, `history-file`, `facts` | CIK 829224 and the second advertised historical file |
| `data.sec.gov` | `concept`, `concept-escaped`, `frame`, `frame-compound` | Ordinary Assets, literal `custom/name` and `Tag?#`, a quarterly instant, and a quarterly duration with unit `USD/shares` |
| `www.sec.gov` | `primary-index`, `complete-index`, `complete-text` | Legacy filing/index fixtures for CIK 21344 and the advertised flat complete text path |

### Response case IDs

Each row below runs at all six named status contexts. The tests compare the
returned status or error constructor, and compare the success result to
fixture-specific expected values.

| Model family | Hspec group | Body IDs and representative inputs |
| --- | --- | --- |
| `json` | `Pass 3 json` | `valid` recorded ticker table with independent SBUX identity, `malformed` a truncated object, `schema` an array in place of the table, `issuer` recorded Submissions requested for a different CIK |
| `primary` | `Pass 3 archive responses` | `valid` recorded sequence-1 index with expected URL, `schema` empty HTML |
| `complete-index` | `Pass 3 archive responses` | `valid` recorded complete index with expected flat URL, `schema` empty HTML |
| `complete-text` | `Pass 3 archive responses` | `valid` synthetic matching header and the recorded byte length with byte equality, `schema` the same input truncated by one byte |

### Reachability and counterexamples

The runner requires TLC exit 12 at each named trigger on the correct action
and at the intended property on the faulty action. It checks the input in
both states and the relevant terminal output. A timeout, compilation failure,
unreached guard, unexpected invariant or different trace fails the check.

| Trigger on the correct action | Named fault and property | Correct → faulty |
| --- | --- | --- |
| `noRouteTrigger` · `concept-escaped` | `wrongRoute` violates `requestPrepared` | `data.sec.gov` → `www.sec.gov` |
| `noPrecedenceTrigger` · JSON 429 malformed | `wrongPrecedence` violates `statusFirst` | `UnsuccessfulStatus` → `InvalidJson` |
| `noUpperBoundTrigger` · JSON 299 valid | `wrongUpperBound` violates `statusFirst` | success → `UnsuccessfulStatus` |
| `noJsonTrigger` · JSON 200 malformed | `wrongJson` violates `jsonClassification` | `InvalidJson` → `InvalidPayload` |
| `noPrimaryTrigger` · primary 206 valid | `wrongPrimary` violates `primaryClassification` | success → `InvalidPayload` |
| `noCompleteIndexTrigger` · complete-index 206 valid | `wrongCompleteIndex` violates `completeClassification` | `InvalidPayload` → success |
| `noCompleteTextTrigger` · complete-text 206 valid | `wrongCompleteText` violates `completeClassification` | `InvalidPayload` → success |

The runtime controls substitute the concept authority and reclassify the
observed JSON syntax error in the test only. The same field and constructor
comparisons distinguish both substitutions from the expected results.

## Worker measurements

On Linux with GHC 9.10.3, the offline pinned Cabal profile built the spec
and runner in 5.54 s. Direct seeded Hspec replay ran in 0.044 s (75 examples),
and the full Hspec binary ran in 0.182 s (153 examples). These elapsed times
exclude setup. Quint 0.35.1 typechecking took 1.09 s. Its TypeScript
simulator checked 1,500 seeded two-step traces in 1.57 s and found all seven
reachability witnesses and seven named fault violations in 15.98 s total.
A second run recorded all 72 distinct inputs from 1,500 traces in 1.72 s.
The simulator measurements are separate from the exhaustive TLC check.
TLC translation requires a loopback socket and awaits the exact-head host
receipt.
