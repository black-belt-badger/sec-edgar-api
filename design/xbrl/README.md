# Pass 3 XBRL operation cases

[Xbrl.qnt](Xbrl.qnt) covers API-10.r1 through API-14.r1 in the
[behavior inventory](../../ci/liquid/behaviors.tsv) for
[BBB #66](https://github.com/black-belt-badger/black-belt-badger/issues/66).
The pinned Quint/TLC runner executes the XBRL lane alongside the four
existing lanes on the pull request head, proposed merge and main push.
Use Java 21 and the [pinned Submissions toolchain](../submissions/README.md).

```sh
EXPECTED_SHA="$(git rev-parse HEAD)" ./ci/check-submissions --xbrl
```

The operation cases start at HTTP 200 with representative decoded payload
fields. CIKs use numeric identities 829224 and 1058090. The dates are
tokens for typed calendar days. Values retain a signed coefficient as
text and a base-ten exponent. The model compares the pair exactly and
doesn't perform decimal arithmetic. Within these bounds, an empty text
field or year zero represents absent provenance, and an empty or
singleton list represents the optional reported frame count. JSON
missing and null start fields share the decoded absence case.

Company Concept has two units with at most three observations per unit.
Company Facts has two taxonomies, up to two tags per taxonomy, and up to
two units per tag, including an empty unit. The model projects unit
groups into a list using a fixed fixture order for keys. Each group's
observations retain source order. The public API returns maps keyed by
unit or by concept and unit. Frame cases use one or two rows, and the
route projection records the unit and calendar period segments. The
grammar cases keep the original spelling beside its code points, with
lengths from zero through ten. The grammar decision uses the code points
and the accepted result retains the spelling.

Each case below names an example in [OperationsSpec](../../test/OperationsSpec.hs).
The grammar examples use the code itself as the ID in the `[period …]`
label. `[period ]` identifies the empty code.

| Behavior | Case IDs | Public offline witness |
| --- | --- | --- |
| API-10.r1 and API-12.r1 | `concept-units` | Compares both unit groups and all observations. The first USD row has distinct start and end dates, a negative 21-digit coefficient and all six provenance fields. Two identical rows follow with a null start and partial provenance. The EUR row has no start or provenance. |
| API-10.r1 | `concept-cik`, `concept-taxonomy`, `concept-tag` | Replays the checked-in Company Concept response with a different CIK, uppercased taxonomy or lowercased tag and checks the corresponding payload diagnostic. |
| API-11.r1 | `facts-groups`, `facts-cik` | Compares the complete map for two taxonomies sharing Assets/USD, a second tag sharing USD and a present empty EUR unit. The wrong-issuer example replays the checked-in Company Facts response. |
| API-13.r1 | `CY0000`, `CY9999`, `CY0000Q1`, `CY9999Q2I`, `CY0000Q3`, `CY9999Q4I` | Parses the code and checks the prepared GET includes its original spelling. |
| API-13.r1 | Empty code, `cy2024`, `CY202`, `CY02024`, `CY２０２４`, `CY2024I`, `CY2024Q0`, `CY2024Q5`, `CY2024Q1i`, `CY2024Q4II` | Checks that the public parser refuses each code. |
| API-12.r1 and API-13.r1 | `frame-ratio-wire`, `frame-ratio-payload` | Checks the full prepared GET for both caller spellings and the complete frame with slash unit, supplied count, filing identity and an exact fractional duration. |
| API-13.r1 | `frame-taxonomy`, `frame-tag`, `frame-unit`, `frame-period` | Replays the checked-in Frames response with one wrong requested field and checks its payload diagnostic. |
| API-14.r1 | `frame-count`, `frame-shared-date` | Compares the frame metadata and complete ordered rows. The recording reports 5752 points with two rows. The same-date payload omits the count and names and keeps both distinct CIK/accession pairs. |

The offline replay exercises the actual public response decoder, typed
`Day` and `Scientific` values, JSON optional fields, and prepared HTTP
requests. The existing Company Facts example also checks a typed duration,
and the public grammar tests cover every allowed suffix at both year
endpoints plus additional malformed codes. The model checks the bounded
operation decisions. JSON shape, general text encoding, arbitrary
decimal representations and other dates and code points are outside
its domain.

## Exhaustive check and controls

The lane pins 30 initial cases, 90 generated states, 60 distinct
states and an empty queue. Each initial state has one successor and the
terminal state repeats unchanged. The invariant compares the full
terminal result with a fixture outcome table.

Each control uses the same case in a reachable trace under the correct
step and a trace under the faulty step. The runner requires two states
and the named invariant violation with TLC exit 12 in each trace.
`unfinished` witnesses the correct terminal state.
`operationContract` rejects the faulty terminal state. The runner
checks the case ID, outcome kind, matching initial states and distinct
terminal results.

| Case | Fault |
| --- | --- |
| `concept-cik`, `facts-cik` | Accept the payload for a different filer. |
| `concept-taxonomy` | Accept a case-folded taxonomy. |
| `concept-units` | Drop the duplicate, swap the supplied dates, round the value, or drop partial provenance in separate runs. |
| `facts-groups` | Key groups by tag and unit alone. |
| `CY2024Q5` | Accept a fifth quarter. |
| `CY2024Q4II` | Accept trailing code points after the quarter I. |
| `frame-unit` | Ignore the echoed unit. |
| `frame-ratio-wire` | Use the payload spelling in the path. |
| `frame-count` | Replace the reported count with the row count. |
| `frame-shared-date` | Collapse distinct rows by end date. |
