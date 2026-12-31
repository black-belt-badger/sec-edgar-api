# Pass 3 filing paths and document indexes

[DocumentIndex.qnt](DocumentIndex.qnt) covers API-09.r3, API-15.r2 and
API-16.r2 in the [behavior inventory](../../ci/liquid/behaviors.tsv) for
[BBB #66](https://github.com/black-belt-badger/black-belt-badger/issues/66).
The existing job runs the lane on the pull request head, proposed merge and
main push. Use Java 21 and the [pinned tools](../submissions/README.md).

```sh
EXPECTED_SHA="$(git rev-parse HEAD)" ./ci/check-submissions --document-index
```

The model uses one Submissions filing at a time and compares accession,
prepared request suffix, resolved URL suffix and canonical decimal size
digits where applicable. Paths are segment lists under
`https://www.sec.gov/Archives/edgar/data/`. An empty list denotes absence.
Accession inputs carry the widths of the hyphen-separated fields and a
representative final code point. Other digits are ASCII in these cases.
The joined folder and derived filenames are fixture tokens. The ordinary
path cases include one or two segments and a parent-segment rejection.
The correction cases cover one recorded subject and owner with a change
to each identifying field.

Index cases represent the decoded accession header, one or two participant
links and up to two representative rows per operation. Participant links
carry normalized display and link CIKs. Primary cases assume HTTP 200 and
carry the row sequence, form, label and target. Complete cases compare
HTTP 200 and 206, with flat or accession-nested targets. They retain raw
size code points up to width 20 and compare the bound size as decimal
digits after removing leading zeroes. This keeps 19-digit sizes exact
without requiring a large integer in the model.

| Case IDs | Public offline witness |
| --- | --- |
| `blank`, `short-prefix`, `short-year`, `short-serial`, `extra-field`, `nonascii-accession` | [OperationsSpec](../../test/OperationsSpec.hs) checks the retained accession with neither URL nor primary request, and the accession diagnostic for each rejected spelling. |
| `invalid-segment` | OperationsSpec checks the path diagnostic for a parent segment. |
| `ordinary`, `nested` | [DocumentIndexSpec](../../test/DocumentIndexSpec.hs) checks the Microsoft issuer folder despite a different accession prefix, the exact filename, and absence of an index request. |
| `ownership`, `ownership-accession`, `ownership-form`, `ownership-name`, `ownership-issuer` | Checks the recorded owner and prefixed filename, one change to each field of the correction, and the requested-issuer GET for legacy names. |
| `primary-owner`, `primary-prefixed`, `primary-plain` | Checks the subject GET and owner response with the recorded index, and both accepted sequence-one filenames on a neighboring accession with matching evidence. |
| `primary-no-sequence`, `primary-duplicate`, `primary-form`, `primary-label`, `primary-header`, `primary-participant`, `primary-company-link`, `primary-folder`, `primary-filename` | Mutates the checked-in Coca-Cola index one field at a time and classifies rejection through the public operation. |
| `complete-flat`, `complete-nested`, `complete-partial` | Checks the recorded flat link with a blank primary, the recorded nested owner link, and refusal of the valid flat index at HTTP 206. |
| `complete-header`, `complete-participant`, `complete-filename`, `complete-missing`, `complete-duplicate` | Mutates the recorded subject index to check accession, advertised participant, filename and row selection. |
| `size-one`, `size-max`, `size-padded`, `size-zero`, `size-wide`, `size-nonascii`, `size-empty` | Replays the subject index with size cell replacements. Checks accepted URLs and opaque link equality for binding and padding, and the size diagnostic for rejected text. |

The witnesses use checked-in index HTML and bounded synthetic Submissions
rows, with offline response interpretation. The model assumes the ordinary
document table, column layout and anchor structure. HTML tokenization,
ambiguous headers or anchors, general path and accession parsing, other
recorded correction tuples, HTTP status precedence, and API-17–19 complete
text fetching and parsing are outside this model's bounds. The runtime
suite exercises additional cases.

## Exhaustive check and controls

The runner requires 123 generated states, 82 distinct states and an empty
queue for the 41 initial cases. Each initial state has one successor.
The terminal state repeats unchanged. The invariant compares the full
terminal projection with an independent expected outcome table.

Named initializers and the nondeterministic initializer for all other cases
form a partition, following [Xbrl.qnt](../xbrl/Xbrl.qnt). Each named
initializer also supplies a paired control. The runner requires the exact
named TLC violation with exit 12, the initial pending state and the
expected full terminal result in each two-state trace. The correct step
violates `unfinished` to witness reachability. The faulty step violates
`operationContract`.

| Case | Fault |
| --- | --- |
| `nonascii-accession` | Skip the ASCII check. |
| `ownership-form` | Correct a filing despite a different form. |
| `ownership` | Prepare the index GET on the owner instead of the subject. |
| `primary-duplicate`, `complete-duplicate` | Select the first matching row when a second is present. |
| `primary-company-link` | Trust the displayed CIK despite a different company link. |
| `complete-partial` | Accept the index at HTTP 206. |
| `complete-flat` | Require a primary name for the complete index. |
| `size-wide`, `size-zero` | Admit a 20-digit size or a zero size in separate runs. |
