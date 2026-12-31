# Complete-submission fetch and extraction

[CompleteSubmission.qnt](CompleteSubmission.qnt) covers API-17.r1 through
API-19.r1 for [BBB #148](https://github.com/black-belt-badger/black-belt-badger/issues/148).
The [behavior inventory](../../ci/liquid/behaviors.tsv) records the model,
public Hspec witnesses and earlier refinement and replay evidence. Run the
new lane with Java 21 and the [pinned Submissions tools](../submissions/README.md).

```sh
EXPECTED_SHA="$(git rev-parse HEAD)" ./ci/check-submissions --complete-submission
```

## Model boundary

The fetch cases start with the accession and decoded length bound by the
[recorded flat index](../../test/fixtures/filing-index/0000021344-96-000006.htm).
The public test resolves that index and checks the prepared HTTPS GET
before supplying a response. The model fixes the indexed length at 528,013
and varies status (200, 206, 404), supplied length (empty, exact, one short
or one long), one of the three accession components, or count (zero or one).
It preserves a symbolic copy of the complete input on success. Its first
three body tokens supply the accession in the SEC-DOCUMENT filename,
SEC-HEADER filename and ACCESSION NUMBER field in that order. The count
token supplies the PUBLIC DOCUMENT COUNT. Together those tokens instantiate
the fixed mixed-ending header built by `completeHeader` in the witness.
`opaque-00-ff` denotes two consecutive bytes, hex 00 and FF. The fill token
denotes ASCII spaces to the decoded length (exact, one short or one long).
The 404 witness also supplies an unevaluable body to check precedence.
The matching-size opaque body passes fetch validation and fails a separate
call to the parser. Preparation and interpretation are offline.

The parse and slice cases start at an already recognized, matching synthetic
header with declared count one or two. The model collects at most two
DOCUMENT candidates in source order. The bounded metadata vocabulary has
one form, sequences 7 and 3, and one filename and description. Each raw
line token stands for a fixed byte slice from the synthetic tests. The
collector recognizes the structural markers and separates TEXT payload
from the DOCUMENT wrapper. In a failed enumeration the public result has
no documents or selection. The deliberately faulty prefix rule exposes
the earlier block in the later-failure case.

| Line tokens | Bytes represented |
| --- | --- |
| `document-crlf`, `document-lf`, `indent-end-document-crlf` | `<DOCUMENT>` with CRLF or LF, and two spaces then `</DOCUMENT>` with CRLF |
| `ex-10-lf`, `sequence-7-lf`, `sequence-3-lf` | `<TYPE>EX-10` and the respective `<SEQUENCE>` lines, each with LF |
| `filename-lf`, `description-lf` | `<FILENAME>ex.txt` and `<DESCRIPTION>Second exhibit`, each with LF |
| `text-crlf`, `indent-end-text-crlf` | `<TEXT>` with CRLF, and two spaces then `</TEXT>` with CRLF |
| `opaque-ff-crlf`, `nul-lf`, `dash-lf` | `<p>` then hex FF and CRLF, hex 00 and LF, and `- -opaque` with LF |
| `blank-lf`, `page-lf` | LF, and `PAGE 4` with LF |
| `sec-end-lf`, `sec-end-eof` | `</SEC-DOCUMENT>` with LF or end of input immediately after the marker |
| `pem-end-eof`, `junk-lf` | Historical envelope end marker at EOF, or `junk` with LF |
| `end-document-lf` | Fault-only normalized `</DOCUMENT>` with LF |

The signed flag denotes the fixed leading historical envelope marker in
the witness. Its only modeled effect is the required closing trailer.
The final line may end at EOF in the illustrated cases. The byte-token
alphabet, fixed metadata and named input cases bound the claim. The model
does not exercise arbitrary line splitting, whitespace normalization,
decimal or path parsing, arbitrary SGML, compression, transport, attachment
decoding, signatures or envelope trust. The Hspec witnesses exercise
real byte slices and diagnostics through the public Haskell API.

## Offline witnesses and state counts

| Case IDs | Public witness |
| --- | --- |
| `fetch-status`, `fetch-partial`, `fetch-short`, `fetch-long`, `fetch-document`, `fetch-header`, `fetch-accession`, `fetch-count`, `fetch-opaque` | [DocumentIndexSpec](../../test/DocumentIndexSpec.hs) distinguishes status, exact decoded length, each identity field, zero count and original byte return independent of enumeration. |
| `parse-order`, `parse-count-short`, `parse-count-long`, `parse-duplicate`, `parse-later`, `parse-nested-document`, `parse-unclosed-document`, `parse-nested-text`, `parse-unclosed-text`, `parse-no-end` | [SubmissionSpec](../../test/SubmissionSpec.hs) checks source order, repeated type and both metadata fields. Rejected cases compare the whole result with a specific `Left`. |
| `slice-exact`, `slice-gap`, `slice-signed-final`, `slice-unsigned-final`, `slice-signed-no-end`, `slice-unsigned-end`, `slice-trailing` | SubmissionSpec checks exact sequence selection and gap, exact wrapped and payload bytes, and both envelope and final-line success and failure boundaries. |

There are 26 initial states (9 fetch, 10 parse and 7 slice), with 15
disjoint named starts and 11 cases in `otherCasesInit`. Each start has
one deterministic terminal successor with its original case ID. The
terminal self-loops. The runner requires the exhausted counts
**78 generated, 52 distinct, 0 queued** under `operationContract`.

Each control starts twice from its named case. The allowed run reaches a
terminal state and violates `unfinished`. The faulty run violates
`operationContract`. The runner requires the exact named invariant and TLC
exit 12 for each run, compares both states including the full terminal
record, then prints the allowed and faulty terminal values as JSON.

| Control | Distinguishing terminal result |
| --- | --- |
| `wrongStatus` | Status 404 becomes a payload error. |
| `wrongPartial`, `wrongSize` | An exact-size 206 or a short 200 returns the supplied bytes. |
| `wrongDocument`, `wrongHeader`, `wrongAccession`, `wrongPositive` | One unchecked field allows the invalid bytes through. |
| `wrongEnumeration` | The matching opaque response fails during fetch. |
| `wrongCount`, `wrongDuplicate` | Enumeration returns both blocks despite an incorrect count or repeated sequence. |
| `wrongOrder`, `wrongLater` | Source order reverses, or an earlier block escapes a later TEXT failure. |
| `wrongWrapped`, `wrongPayload` | The wrapped close line changes, or the payload includes the page material. |
| `wrongGap`, `wrongTrailer` | Sequence 4 returns a document, or a signed envelope succeeds without its close. |
