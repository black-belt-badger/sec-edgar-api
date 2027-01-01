# Pass 1 · Liquid Haskell activation

The [pilot](https://github.com/black-belt-badger/black-belt-badger/issues/66)
starts with the API at 0.1.3.0. This is a separate, checkout-only maintainer
profile. Normal builds, Haddock, release archives and consumers continue to
use the existing plans, with LTS 24.67 as the default. The profile uses a
frozen Cabal solve on the same GHC 9.10.3. A green ordinary build does not
establish plugin activation.

## Reproduce from a clean Git checkout

Use Linux x86-64, GHC 9.10.3, cabal-install 3.16.1.0, GNU coreutils, Bash,
Git, jq, zlib development headers and Z3 4.13.3. One way to provision Z3
locally on Debian 13 without installing a system package is

```sh
tools=$(mktemp -d)
curl -fsSL https://deb.debian.org/debian/pool/main/z/z3/z3_4.13.3-1_amd64.deb -o "$tools/z3.deb"
echo "4330fbffdcb23b708fa3008cde5ba00f63fe0a75bd67ac469ce16f2bd4213a1d  $tools/z3.deb" | sha256sum -c - &&
  dpkg-deb -x "$tools/z3.deb" "$tools"
export PATH="$tools/usr/bin:$PATH"
```

From the repository root, populate Cabal's signed index and provision the
profile once. Preparation can fetch packages from Hackage and Git.
Then run the offline check.

```sh
cabal update
ci/check-liquid --prepare
ci/check-liquid
```

The [Liquid project](cabal.project) builds `check-submissions` with `quint-tlc`
from `cc4356b55854d5daab1cca5e33d0de0033c88d1b`. The runner's Liquid
receipt records plugin activation.
For model results and counterexamples, run `./ci/check-submissions`
with the [Stack plan](../submissions/stack.yaml). It uses `quint-tlc` from
`11232715bd78db23b829c31a31bfcd56319689dd`. Both builds report
`0.1.0.0`, but their source trees differ.

The [project](cabal.project) and [freeze](cabal.project.freeze) pin the
checker, boot library, fixpoint and transitive dependencies. Use the same
compiler and solver for both steps. Rerun preparation after editing Haskell
inputs or changing the plan. For a clean rebuild move the ignored
`ci/liquid/dist-newstyle` aside. Never edit a receipt to fix a failure.

## Review a run

Read the evidence path printed by the command. Require successful exit and
the final activation message. A partial directory records a failed attempt.
Retain the directory locally. Commands and plans contain local paths.

* Compare [modules.tsv](modules.tsv), the reviewed source assignments in
  dependency order, with [contexts](contexts), the invocation list. The four
  Cabal components use actual plan unit IDs. Eleven direct invocations give
  their own package sets. Each context gets its own interface directory.
  The two archive consumers are represented against the local public
  library with the verifier's package visibility. The normal verifier
  separately compiles both consumers from each admitted distribution.
  The manual also compiles SubmissionHistory with a smaller package set.
  The generated Hidden.hs import is an intentional GHC rejection in the
  ordinary verifier. It cannot produce a positive activation receipt.
* `tracked`, `shipped` and `built` reconcile the checkout, Cabal source list
  and observed Cabal interfaces. The model replay and Quint runner are
  checkout-only. Hpack owns the root and runner manifests. Cabal-generated
  Paths and PackageInfo files are generator outputs. Their digests, the
  CPP outputs and the Hspec-generated driver appear in `generated.sha256`.
  The preprocessor and third-party libraries are trusted dependencies.
* `receipts.tsv` gives context, module, source, SHA-256 and the plugin's
  reported constraint count. Inspect the matching command, full type dump,
  interface and units. `declarations.tsv` indexes top-level signatures,
  including private helpers and selectors, types, constructors and instances.
  `exports.tsv` records the route, including re-exports from
  `SEC.Edgar.Internal`. Review multi-line types in the log. Nested local
  definitions belong to their enclosing declaration.
* The disposable probe first compiles a well-typed zero with plain GHC.
  Require a Liquid Haskell failure at `passOnePositive` for zero and a
  successful check with a positive constraint count for one. The omission
  control removes only the standalone executable receipt. Inspect
  `omission.diff` for the lost context even though Hspec and the archive
  consumer still use the same file. A missing dependency or tool failure
  is inconclusive and stops the check.

## Activation limits

Expect 24 hand-authored sources, 22 in the root distribution, and 30 module
invocations in 15 contexts. Up to four run concurrently. All use `--fast`
(no polymorphic type application inference), including the control.
`--no-annotations` avoids HTML side effects. Operations alone disables
positivity checking because http-client's Request contains a callback taking
a Request. This leaves positivity unproved for that module.

[exclusions.tsv](exclusions.tsv) names five unverified bindings in two
test and archive modules. Read each reason before accepting the result.
Only the private copies in these contexts receive appended Liquid Haskell
`ignore` comments. Compare the original digest in the receipt to the staged
source and the context's `checked.sha256` to its annotated copy. Compare
`excluded.tsv` with the reviewed list. No library binding is excluded.
The Hspec assertion tree, two partial fixture helpers, archive reader and
fixture construction still require ordinary tests and archive checks.
Solver warnings (including inferred false predicates) are retained in logs.
No conclusion about reachability or correctness follows from those counts.

## Change and coverage rules

Start with the [approved amendments](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983)
and [verification design](https://github.com/black-belt-badger/black-belt-badger/issues/68#issuecomment-8202533717).
[behaviors.tsv](behaviors.tsv) is a review inventory of distinguishing
branches, owners and witness locations. Owner names for library code omit
the `SEC.Edgar.` prefix. Client owns transport and traversal. Callers own
identity, aggregate access, selection and provenance (USE-01–03). API-01
through API-19 apply here. Only API-02 and API-09 are at revision 2.

[assignments.tsv](assignments.tsv) records the reviewed ID, owner and
distinguishing input for each behavior. Review those triples against the
decision and the actual declaration before updating them. The preflight
compares both directions with multiplicity, so exchanging two existing
owners or repeating an input in place of another fails. For the shared
index, also compare the model guide with the approved revisions.

Review old and new context, declaration and export sets in both directions
before accepting an inventory edit. Check the owner against the witness.
In particular, moving API-05 to `prepareSubmissionsIndex` would change the
outcome for a missing files list. The original Submissions
model covers ordinary filenames. DocumentIndex separately covers the
recorded subject 829224 and owner 17283. Individual index size, wrapped
block length and text length remain distinct.

Activation checks plugin execution. Zero reported constraints are possible.
The Pass 2 sections below identify the domain refinements actually checked.
Other matrix compilers, the opt-in LTS 25.3
plan, generated Cabal modules, third-party code and external shell tools
are outside this profile. Record failed, stale or absent checks as gaps.
A full check needs the completed receipts and the intended control failures.

## Pass 2 · Numeric CIK guard

The checked implementation is `numericCikInRange` in
[`SEC.Edgar.Internal`](../../src/SEC/Edgar/Internal.hs). Its Boolean result
is equivalent to membership in the closed interval 1 through 9,999,999,999.
This bounds the decoder's integer input before decimal conversion. The
ticker table and Frame rows share the numeric decoder. The checker changes
the upper comparison to strict in an isolated copy and requires the intended
refinement error at the guard.

The proof covers the predicate after Aeson's numeric decoding. Decimal
conversion, padding, textual parsing, and caller behavior have ordinary test
coverage. A ticker associated with the wrong issuer could still satisfy
the numeric refinement. `OperationsSpec` exercises both inclusive endpoints
and out-of-range values through the public offline ticker operation.

## Pass 2 · CIK padding width

`renderCik` uses the private `padCikDigits` helper between Text unpacking
and packing. The checked character-list result has length ten whenever the
input has at most ten characters, and preserves the length of longer inputs.
The opaque public CIK parser admits at most ten ASCII digits before removing
leading zeros. The one-short control changes the actual padding count from
ten minus the input width to nine minus the width and requires a refinement
error on that implementation.

The refinement checks length. It leaves the zero character, preserved suffix,
Text conversion and parser boundary to ordinary checks. `FilingsSpec`
compares the public output at each of the ten valid input widths and checks
the existing round-trip and rejection cases. A different fill character
could satisfy the width refinement while failing the public output check.

## Pass 2 · CIK padding content

The character-list result of `padCikDigits` now equals the reflected
`cikPaddingSpec` model. The model describes exactly the required number of
leading zero characters followed by the unchanged input suffix. The recursive
production helper checks that equality and its length. The checker uses
isolated copies to reject one-short padding, a nonzero fill, and a
same-length overwrite of the first suffix character. It also retains the
earlier numeric range control.

The refinement applies between Text unpacking and packing. The public
parser, Text conversion and API behavior are exercised by ordinary tests.
The model is exported only from the package's hidden Internal module.

## Pass 2 · CIK parsing removes the leading zeros

`parseCik` uses `stripCikZeros` after validating the raw input. The
refinement checks that putting back exactly the number of characters removed,
as leading zeros, reconstructs the original list. A nonempty suffix cannot
start with another zero. Together these properties preserve the other digits
in their original order, including zeros inside or at the end of the suffix.

The checker rejects two faulty versions of the actual worker. One leaves a
leading zero and one overwrites the first suffix digit. The proof covers
character lists. `FilingsSpec` exercises the `Text` boundary, including
internal and trailing zeros, rejection of all zeros, and the raw input width.

## Pass 2 · CIK input acceptance

`parseCik` passes up to eleven raw characters to `parseCikDigits`. Eleven
characters are enough to reject every overlong input without traversing
the rest of the text. Liquid Haskell checks that the worker succeeds
exactly when the raw length is one to ten, every character has a code
point from 48 through 57, and the checked zero-stripper returns a
nonempty suffix. With the suffix proof above, this means at least one
digit is nonzero.

The checker rejects mutations that raise the width limit, admit the colon
after ASCII nine, or accept an all-zero result. The contract treats
`ord` as the code-point operation and checks comparisons on its result.
`FilingsSpec` exercises the public conversion boundary, including the
eleven-character cutoff, non-ASCII digits and the positive endpoints.

## Pass 2 · Operation requests, responses and ticker keys

[Operations](../../src/SEC/Edgar/Operations.hs) stays in the existing library
context in [modules.tsv](modules.tsv). The API-01, API-02 and API-04 rows of
[behaviors.tsv](behaviors.tsv) identify the proof and replay sites.

| Public boundary and source owner | Evidence | Residual gap |
| --- | --- | --- |
| `operationRequest` extracts the request in `Operation`. `prepareTickerTable` uses `get` directly. `prepareSubmissions` and `prepareSubmissionsIndex` use `submissionsRoot`. `prepareHistoricalFile`, `prepareCompanyConcept`, `prepareCompanyFacts` and `prepareFrame` use `dataApi` and `get`. Their routes use `cikPath`, the validated historical filename, or the applicable `conceptPath`, `segment`, unit and period handling. | `getTarget` checks GET, TLS, port 443 and exact forwarding of the supplied authority and path. `OperationsSpec` inspects the final requests. | The proof starts with the supplied authority and route. Host literals, path building and escaping, `Char8.pack`, `requestTo`'s http-client record, query defaults and absent User-Agent are exercised at the public boundary. The Client or caller owns transport and identity. |
| `preparePrimaryDocumentIndex`, `prepareCompleteSubmissionIndex` and `prepareCompleteSubmission` use `requestTo` directly. The routes come from `Internal.legacyIndexPath`, `Internal.archiveDirectory` and the path bound in `CompleteSubmissionLink` respectively. | The same `getTarget` refinement and full request assertions in `DocumentIndexSpec`. | Archive routing and index interpretation rely on runtime fixtures. |
| `interpretResponse` extracts `statusCode` and delegates selection to `selectResponse`. | The refinement checks which argument is returned for every code. `OperationsSpec` supplies bodies that throw if evaluated on 199, 300 and 429, and exercises 200, 206 and 299. | Extraction from http-types' `Status` and non-evaluation of the rejected body are runtime observations. |
| `get` maps Aeson decoding failure to `InvalidJson` and parser failure to `InvalidPayload`. `preparePrimaryDocumentIndex` passes successful statuses to `DocumentIndex.resolveIndex`. The two complete operations require exactly 200 before applying `DocumentIndex.completeLink` or the size and `Submission.Header.checkSubmissionHeader` checks. | `OperationsSpec` distinguishes malformed JSON from wrong shape and issuer. `DocumentIndexSpec` exercises valid primary index HTML on 206 and valid inputs rejected on 206 by both complete decoders. | Aeson, schema and identity checks, HTML, and complete byte/header validation have their own runtime evidence. |
| `prepareTickerTable` traverses required issuer rows, including `Internal.parseNumericCik`, and builds the two-level index. `lookupTicker` classifies the results by the number of issuers. Both use `foldTicker`. | `foldTickerCode` checks that exactly ASCII A through Z are translated by 32 and every other code is preserved. `OperationsSpec` checks whole keys, punctuation, non-ASCII, repeated CIKs, distinct-CIK ambiguity and whole-table rejection when a row is bad. | The proof covers code-point arithmetic. `ord`, `chr`, `Text.map`, Aeson row traversal, key equality and Map grouping have runtime witnesses. The contract leaves the duplicate row's displayed title unspecified. |

The checker mutates the production method, swaps the routing inputs, excludes
299 from success and excludes Z from folding in separate copies. Each
control must report `UNSAFE` with a refinement mismatch at the expected
implementation site.

## Pass 3 · Request preparation and response classification

The [bounded Quint model and offline replay](../../design/request-response/README.md)
cover API-01.r1 and API-02.r2 in the existing Quint and Hspec lanes.
Model checks cover 12 concrete request targets and 60 status/decoder-class
cases, with reachable trigger and fault controls. Hspec runs the same IDs
through the public operations using the existing fixture inputs. The
throwing-body checks observe non-evaluation at the Haskell boundary.
See the linked case tables for the distinctions between model and runtime
evidence. The Pass 2 refinements and their controls still apply.

## Pass 3 · CIK normalization and ticker lookup

The [bounded Quint model and offline replay](../../design/cik-ticker/README.md)
cover API-03.r1 and API-04.r1 with 13 text inputs, five numeric catalogue
boundaries and 12 ticker cases. Model checks cover reachable triggers and
named faults. The existing Hspec suites independently exercise the same IDs
through the public API. The lexical `Ord Cik` and JSON conversion witnesses
remain runtime checks alongside the Pass 2 refinements.

## Pass 2 · Submissions and filing alignment

[Internal.parseFilingRows](../../src/SEC/Edgar/Internal.hs) reads the four
required columns and passes their typed lists to `alignFilingRows`. Both
recent entry points and the historical-file operation use this parser.
For finite, fully defined lists, the pure result ends in `FilingEnd` exactly
when the four lengths agree. In that case the checked row count equals the
input length. Each of four independent projections also reconstructs its
entire input list. Length rules out missing or extra rows. The projections
check each cell at its original position, including row order, repeats and
the association between columns.

The parser consumes the aligned spine, validates each row and fails on
`FilingMismatch`. That marker follows the aligned prefix, so an invalid
accession or path in the prefix still takes diagnostic precedence over a
later length mismatch. The refinement covers the pure alignment boundary.
Public tests check Aeson decoding, parser failure propagation, the emitted
`Filing` fields and diagnostics. The checker mutates the actual alignment
helper in three isolated copies. The mutants accept a premature end, use the
next document in the current row, or reverse adjacent rows. The last two
faults preserve the count and must fail the projection refinements.

| Requirement | Offline evidence and boundary |
| --- | --- |
| API-05 | `OperationsSpec` checks the recent GET, root issuer and success with absent or malformed `filings.files`. The typed operation prepares one request. Transport and any subsequent requests stay with the caller or Client. |
| API-06 | The alignment refinement checks count, positions and same-column values after Aeson conversion. `OperationsSpec` checks same-day amendments, four empty arrays, and unequal lengths. `FilingAlignmentSpec` checks null cells and missing required keys through the public operation. Its separate diagnostic experiment is outside the production refinement. Date parsing and row validation remain runtime checks. |
| API-07 | `OperationsSpec` checks explicit empty and invalid file lists, a bad later descriptor, issuer-specific filename validation, and ordered advertised names with duplicates. The index represents advertised files. The response supplies no guarantee of completeness. |
| API-08 | `OperationsSpec` checks the prepared historical GET and top-level rows using the index issuer. An absent echo succeeds, a matching echo produces the same result, and a null or contradictory echo fails. A response without the echo cannot authenticate which file supplied the rows. |

The [bounded Submissions replay](../../design/submissions/README.md#replay-the-public-decoder-offline)
checks the recent response shape against an independent positional comparison,
including the checked-in same-day and misaligned fixtures. Its finite inputs
give no coverage of file descriptors or historical bodies. The shared parser
continues to validate accessions and paths and to produce the existing
candidate URLs. The filing path and index checks below cover those boundaries.

## Pass 2 · Filing paths and document indexes

[`DocumentIndex.one`](../../src/SEC/Edgar/DocumentIndex.hs) checks the
candidate lists supplied by the index interpreter. Its result succeeds
exactly when the list is a singleton, and the successful result equals
that list's only element. Both link selectors use it for applicable rows,
anchors and hrefs. The shared index reader uses it for the accession
header, document table and column header. The proof starts after each
candidate list has been assembled.

`validIndexedSize` checks that the supplied width is 1 through 19 and
the decoded `Integer` is strictly positive. Width is checked before the
numeric value is demanded. The interpreter supplies the width of the
trimmed cell text and decodes ASCII decimals, supplying zero for
nondecimal text. The refinement covers the width and value predicate.
Text extraction, trimming, the ASCII test and decimal conversion have
runtime evidence.

The checker mutates the production implementations in isolated copies.
`index-first-counterexample` selects the first of multiple candidates.
`index-width-counterexample` admits a twentieth digit.
`index-zero-counterexample` accepts zero. Every mutation must change the
source and report a refinement mismatch at the changed implementation.

| Requirement | Offline evidence and boundary |
| --- | --- |
| API-09 | `OperationsSpec` checks the three ASCII accession fields, blank primary retention, nested relative names and malformed paths via the public Submissions operation. `DocumentIndexSpec` checks the recorded 829224 filing with owner 17283 and checks nearby accessions, forms, names and issuers for ordinary issuer paths. JSON decoding, accession and path admission, the recorded lookup and URL rendering have runtime witnesses. |
| API-15 | `DocumentIndexSpec` replays five recorded sequence-1 results and checks the prepared issuer index GET, accepted filename spellings, and refused accession, participant, sequence, form, label and path mismatches. Blank and ordinary primary names produce no index request. HTML decoding, participant evidence and the match criteria are runtime boundaries around the exact-one proof. |
| API-16 | `DocumentIndexSpec` checks blank-primary eligibility, flat and nested complete-text hrefs, HTTP 200 selection, wrong accession and participant evidence, and missing or duplicate matching rows. The size witness checks positive endpoints, leading zeros and malformed, zero or overlong size cells through the index operation. The proof applies to candidate selection and the width and value predicate. Link construction and HTML interpretation have runtime witnesses. |

These checks use recorded index HTML and synthetic variants. The complete
link evidence ends at the prepared operation's index result. Fetching the
complete text and interpreting its header or document bytes are separate
behaviors.

## Pass 2 · Complete submission fetch and extraction

The public operation passes the numeric HTTP status, the length of the
caller-supplied decoded bytes and the indexed size to `completeResponseSize`.
Its refinement admits exactly status 200 and equal lengths.
`complete-status-counterexample` admits 206 and
`complete-size-counterexample` admits a short body. The helper takes
numbers. The tests exercise their connection to the HTTP status, lazy
ByteString length and index row. They also check that a 404 with a
truncated body yields the outer unsuccessful-status error.

`parseSubmission` applies `checkDocumentCount` to the list returned by
the collector after the closing markers. Its refinement requires a
successful result exactly when the declared count equals the list length,
and requires that result to contain the same list. The checker separately
accepts too few documents (`submission-count-counterexample`) and drops the
entire list on successful count validation (`submission-result-counterexample`).
Each mutation must change the implementation and fail at the changed
line with a Liquid Type Mismatch.

| Requirement | Offline evidence and boundary |
| --- | --- |
| API-17 | `DocumentIndexSpec` uses the recorded index with a synthetic body of the advertised size. It checks the GET, 200 and exact byte equality, 206, one-byte-short and one-byte-long bodies, and failures at each accession check and a zero count. The successful body lacks document blocks and fails full extraction. Runtime evidence covers header validation and original-byte return. The caller supplies decoded bytes and performs HTTP transport. |
| API-18 | `SubmissionSpec` checks source order using sequences 7 and 3 of the same type. A valid first block followed by a duplicate, truncated or nested block yields a diagnostic with no partial result. The count proof starts with the collected list. Header and boundary recognition, sequence uniqueness, and reversal of the collector's accumulator have runtime witnesses. |
| API-19 | `SubmissionSpec` checks a missing sequence in a gap and exact block and TEXT bytes, including indented markers, a page label after TEXT, mixed endings, opaque bytes and dash escaping. The historical envelope is framing. `ReplaySubmission.hs` separately checks 104 wrapped slices, TEXT lengths and present-sequence selection against 18 hash-checked recordings. The synthetic witness checks TEXT content byte for byte. |

## Pass 2 · Company Concept, Company Facts and Frames

`parseFramePeriod` passes the input's code points to `validFrameCode`.
The Boolean refinement accepts exactly `CY`, four ASCII digits and either
an empty suffix, `Q1`–`Q4`, or `Q1I`–`Q4I`. The grammar covers year
shape, including `0000` and `9999`. It makes no claim about calendar
validity or data availability. The checker separately admits quarter 5 and
allows an extra trailing code point after an instant suffix. Both
mutations must fail at the changed implementation. `OperationsSpec`
exercises `Text` unpacking, code-point conversion and original code
forwarding into the request, with malformed, Unicode and trailing inputs.

Company Concept, Company Facts and Frame rows share `parseMeasurement`.
After decoding, `makeMeasurement` checks that the period projects back to
the supplied optional start and required end, and that the measurement
projects back to the supplied `Scientific`. For `Period`, only `Instant`
projects an absent start and only `Duration` projects a present start.
The checker swaps the two duration dates and requires a refinement
mismatch. The proof treats decoded dates and decimals as supplied values.
It does not cover Aeson decoding, `Day` validation, `Scientific`
representation, or whether the reported dates describe the requested period.

| Requirement | Offline evidence and boundary |
| --- | --- |
| API-10 | The recorded Concept example checks the GET and five comparative filings. A two-unit payload checks independent units, a later observation before earlier repeats, and all optional fields. Separate requests reject wrong issuer, taxonomy and tag, including case changes. |
| API-11 | The recorded Facts example checks discovery and routing. A payload with the same tag under two taxonomies checks independent values, a present empty unit and an absent unit. A wrong issuer fails. |
| API-12 | The two-unit Concept witness exercises a missing start, an explicit null start, a supplied start equal to the end and a long decimal. It compares all supplied and omitted observation fields. Recorded Facts and the ratio frame also exercise distinct duration endpoints. |
| API-13 | The public calendar tests check the grammar and request route. Ratio tests use both supported input spellings, the URL spelling in requests and the slash spelling in responses. The decoder rejects wrong taxonomy, tag, unit or period. |
| API-14 | The recorded frame has two ordered rows and reports `pts = 5752`. A second payload omits `pts` and row names and has two issuers sharing an end date. The example joins by issuer and accession, with a separate witness for a matching accession from the wrong issuer. |

These public tests use the same prepared operations as callers. Case-sensitive
echo comparison, ratio spelling, Aeson schema and traversal, Map indexing,
array order and optional fields are runtime boundaries. Units are keys and
optional values remain optional. The decoder supplies neither conversions
nor an as-of selection among observations. Frame counts describe reported
metadata and express no guarantee about completeness of the supplied rows.
