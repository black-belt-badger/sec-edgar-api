# sec-edgar-api user manual

## Run as a downstream Cabal application

Use GHC 9.10.3 and cabal-install 3.16.1.0. Start in the unpacked
`sec-edgar-api-0.1.3.1` source directory. The [example
manifest](../examples/edgar-data.cabal) selects this exact API version.
Copy the application and its recorded inputs to a fresh directory:

```sh
app=$(mktemp -d)
cp examples/EdgarData.hs examples/edgar-data.cabal examples/responses/submissions*.json "$app/"
printf 'packages: .\n' > "$app/cabal.project"
(cd "$app" && cabal build exe:edgar-data)
```

This uses the Hackage index once 0.1.3.1 is indexed. For an unpacked
candidate, include its root explicitly in the project before building.
From that root, replace the `printf` above with
`printf 'packages: . "%s"\n' "$PWD" > "$app/cabal.project"`. With a populated cache, add
`--offline` to the build. Keep `app` set for the offline commands below.

See [check the indexed example](../CONTRIBUTING.md#check-the-indexed-example)
to verify the selected package source or use files already on disk.

## Interpret a recorded Submissions response

Run the [standalone application](#run-as-a-downstream-cabal-application).
It prints the prepared GET and reads the response from disk.

```sh
(cd "$app" && cabal run --offline exe:edgar-data -- submissions submissions.json)
```

The example prints these three lines after the build output.

```text
GET https://data.sec.gov/submissions/CIK0000829224.json
10-K  2024-11-20  0000829224-24-000057  https://www.sec.gov/Archives/edgar/data/829224/000082922424000057/sbux-20240929.htm
UnsuccessfulStatus: 429
```

1. Call `SEC.Edgar.parseCik "829224"` and handle `Nothing` as invalid
   input. Pass the resulting `Cik` to `SEC.Edgar.Operations.prepareSubmissions`.
   Inspect the prepared HTTPS GET using `operationRequest` and
   `Network.HTTP.Client`.
2. Keep the same operation for decoding. Supply `status200` from
   `Network.HTTP.Types.Status` and the lazy bytes from
   [submissions.json](../examples/responses/submissions.json). The recording
   contains two annual filings. The example uses `form` and `filedOn` to select
   the 2024 filing, then displays its `accession` and `documentUrl`.
3. Supply a simulated `status429` with a plain-text body to exercise the
   unsuccessful path. Match `Left (UnsuccessfulStatus status)` and inspect
   `statusCode status`. An executor would supply the actual status and body
   and decide how to surface or retry the failure.

All imports and both response branches are in
[`examples/EdgarData.hs`](../examples/EdgarData.hs). The Hspec suite and the
[archive consumer check](../CONTRIBUTING.md#review-a-source-archive) exercise
the same example. See the [fixture attribution](../examples/responses/README.md#capture-and-excerpt-boundaries)
for the capture date, original routes and excerpt boundaries.

## Check filing order

Use the same application to display every row of a
[synthetic response](../examples/responses/submissions-same-day.json).
All three filings share a date. The amendment precedes the original and
the accessions are deliberately out of numerical order.

```sh
(cd "$app" && cabal run --offline exe:edgar-data -- filings 123 submissions-same-day.json)
```

Compare the output with `filings.recent`. Each index describes one filing.
`form` keeps the `/A` suffix and an empty document still occupies a row.

```text
GET https://data.sec.gov/submissions/CIK0000000123.json
10-K/A  2024-11-20  0000000123-24-000002  https://www.sec.gov/Archives/edgar/data/123/000000012324000002/amended.htm
10-K  2024-11-20  0000000123-24-000001  https://www.sec.gov/Archives/edgar/data/123/000000012324000001/annual.htm
8-K  2024-11-20  0000000123-24-000003  (no primary document)
```

Now try the [same input with the last document cell removed](../examples/responses/submissions-misaligned.json).

```sh
(cd "$app" && cabal run --offline exe:edgar-data -- filings 123 submissions-misaligned.json)
```

Expect a nonzero exit with `InvalidPayload` and no filing rows. The decoder
rejects the whole response when `accessionNumber`, `form`, `filingDate` and
`primaryDocument` differ in length, even after two complete rows.

## Read advertised Submissions files

The historical-file operations were introduced in 0.1.1.0.
From the source archive root, use GHC 9.10.3 and Stack 3.11.1 to build the
[standalone consumer](../examples/SubmissionHistory.hs) against the local library.

```sh
stack --system-ghc --no-install-ghc --lock-file error-on-write build sec-edgar-api:lib
stack --system-ghc --no-install-ghc --lock-file error-on-write exec -- \
  ghc --make -i -hide-all-packages -Wall -Werror -package base -package bytestring \
    -package text -package http-client -package http-types -package sec-edgar-api \
    -main-is SubmissionHistory -outputdir .stack-work/history-objects \
    -o .stack-work/history examples/SubmissionHistory.hs
.stack-work/history
```

The [offline root](../examples/responses/submissions-history.json) has two
recent rows. The target `0000829224-20-000001` occurs only in the second
historical file. The consumer prints each prepared GET followed by the
accessions decoded from its local fixture.

```text
GET https://data.sec.gov/submissions/CIK0000829224.json
0000829224-25-000114
0000829224-24-000057
GET https://data.sec.gov/submissions/CIK0000829224-submissions-001.json
0000829224-23-000001
GET https://data.sec.gov/submissions/CIK0000829224-submissions-002.json
0000000123-20-000002
0000829224-20-000001
```

Use `prepareSubmissionsIndex cik` for the root. `indexRecent` returns the
same rows as `prepareSubmissions`. `indexFiles` preserves the order of
`filings.files`, including repeats. An empty array means no historical
requests. A missing array or invalid entry fails the index. The recent-only
operation continues to ignore this field.

Pass each opaque `HistoricalFile` to `prepareHistoricalFile`. Only names
matching `CIK` plus the ten-digit issuer CIK and `-submissions-NNN.json`
with three ASCII digits are accepted. Counts and date ranges are ignored.
The file contains top-level columns and usually omits `cik`. The operation
uses the root issuer for document URLs and checks any supplied `cik`.
Match each response to its request since the columns alone cannot prove
which file supplied them.

Use `historicalFileName` to identify a failed request. A 404 returns
`UnsuccessfulStatus` and a [short column](../examples/responses/submissions-history-short.json)
returns `InvalidPayload` for the entire file. Each operation handles one
response. To see the failure, run the same executable from a temporary
directory with a shorter second file.

```sh
history="$PWD/.stack-work/history"
work=$(mktemp -d)
mkdir -p "$work/examples/responses"
cp examples/responses/submissions-history.json examples/responses/CIK0000829224-submissions-001.json "$work/examples/responses/"
cp examples/responses/submissions-history-short.json "$work/examples/responses/CIK0000829224-submissions-002.json"
(cd "$work" && "$history")
```

The example exits with an error after printing the GET for file 002.
The root and file 001 have already been printed. Neither row from 002
appears. The [Client's `filingHistory`](https://github.com/black-belt-badger/sec-edgar-client/blob/536a995ae3acb287ab0a5f6e99bd359463b6a715/manual/filing-history.md#choose-the-scope)
returns a failure without a partial list.

## Choose an operation

[`SEC.Edgar.Operations`](../src/SEC/Edgar/Operations.hs) pairs each request
with a decoder. [`SEC.Edgar`](../src/SEC/Edgar.hs) supplies filing metadata
and identifiers. The [five-operation runner](../README.md#run-the-five-examples-offline)
uses only these public library modules.

| Prepare with | Typed result and example |
| --- | --- |
| `prepareTickerTable` | `TickerTable` supports exact, ASCII case-insensitive `lookupTicker` calls. `TickerMatch` gives zero matches, one issuer or candidates across distinct CIKs. `Issuer` carries the CIK, ticker and issuer title. The example resolves SBUX to STARBUCKS CORP, CIK 829224. |
| `prepareSubmissions cik` | `[Filing]` reconstructs `filings.recent` in source order. The example uses the ticker's CIK and finds the 10-K filed on 2024-11-20. |
| `prepareSubmissionsIndex cik` | `SubmissionsIndex` includes recent rows and [advertised files](#read-advertised-submissions-files). |
| `prepareHistoricalFile file` | `[Filing]` decodes one advertised file in source order. |
| `prepareCompanyConcept cik concept` | `UnitObservations` maps each reported unit to observations in source order. `Concept` pairs a case-sensitive taxonomy and tag. The example finds five filings reporting the 2024-09-29 assets balance of 31,339,300,000 USD. |
| `prepareCompanyFacts cik` | `CompanyFacts` indexes unit groups by `Concept` for one company. The example discovers tags and units, then reads an income duration and a share count. |
| `prepareFrame concept unit period` | `Frame` provides the verified unit and issuer rows with their own periods and accessions. The example reads Starbucks and Chipotle rows in one instant frame and joins the Starbucks row to the 2025 10-K by filer CIK and accession. |

Use `parseFramePeriod` to build an opaque `FramePeriod` from
`CY2024` (annual), `CY2024Q3` (quarterly) or `CY2024Q3I` (instant).
Quarters range from 1 to 4. For a ratio, pass `USD/shares` or
`USD-per-shares`. The request uses `USD-per-shares` and the result uses
`USD/shares`. The request encodes taxonomy, tag and unit as individual
path segments. `frameReportedCount` exposes the SEC's optional `pts`
metadata, which can describe the full upstream response in a local excerpt.
`FrameRow` includes the filer CIK, optional entity name, accession and
measurement.

`Measurement` uses an exact decimal `Scientific` value and a `Period` with
either an instant date or the supplied start and end dates. Company Concept
and Company Facts preserve repeated observations. Their `Observation` exposes
optional accession, filing date, form, fiscal year, fiscal period and frame
code. To find the filing date for a frame row, look for its accession in that
CIK's recent filings.

## Compare CIKs as keys

`parseCik` removes leading zeros. The `Eq` and `Ord` instances for `Cik`
use the remaining digits, so `"2"` and `"0000000002"` give the same
`Map` key or `Set` element. The order is lexicographic. `"10"` comes
before `"2"` because the first digit `1` comes before `2`.

Start GHCi in the [standalone application](#run-as-a-downstream-cabal-application)
with `(cd "$app" && cabal repl --offline exe:edgar-data)`. These inputs
are valid, so the example matches `Just` at the prompt.

```haskell
:set -XOverloadedStrings
import SEC.Edgar (parseCik, renderCik)
import qualified Data.Set as Set
Just two <- pure (parseCik "2")
Just padded <- pure (parseCik "0000000002")
Just ten <- pure (parseCik "10")

two == padded                 -- True
compare two padded            -- EQ
compare two ten               -- GT
let keys = Set.fromList [two, padded, ten]
map renderCik (Set.toAscList keys)  -- ["0000000010","0000000002"]
```

Rendering the keys after traversal preserves the set's order. To compare
CIKs numerically, call `renderCik` **before** comparing. Its fixed width
of ten digits aligns the digits by place value.

```haskell
compare (renderCik two) (renderCik ten)  -- LT
```

## Identifiers and errors

`Cik` and `Filing` are opaque. `parseCik` accepts one to ten ASCII digits
representing a positive identifier. `renderCik` pads it to ten digits for
data routes. Submissions checks the echoed CIK, the four consumed column
lengths, the dates, the accession format and primary document paths. A
`Filing` preserves the accession, form and filing date. An empty primary
document yields `documentUrl filing == Nothing`. Ordinary archive URLs use the unpadded issuer CIK, dashless accession and
validated document path. See [legacy primary document links](#legacy-primary-document-links)
for verified exceptions.

| Outcome from `interpretResponse` | What it means |
| --- | --- |
| `Left (UnsuccessfulStatus status)` | A status outside 200–299. This check runs before JSON decoding. |
| `Left (InvalidJson diagnostic)` | A successful status with a body that could not be decoded as JSON. |
| `Left (InvalidPayload diagnostic)` | The operation rejected the JSON value, filing index or complete submission text. Check the schema, identity, status and byte requirements for that operation. Submissions and Company Facts check the filer CIK. Company Concept also checks taxonomy and tag. Frames check taxonomy, tag, unit and calendar period. |
| `Right result` | The body passed the checks for the operation used to prepare the request. |

## Fetch a filing over HTTPS

The pure API prepares the request and interprets the response. The separate
`sec-edgar-client` package manages HTTPS execution, identifying User-Agent,
pacing and primary-document retrieval. Use one client with `Client.execute`
to send a prepared operation, or use `Client.recentFilings` and
`Client.readPrimaryDocument` for filing retrieval.
[Client live setup](https://github.com/black-belt-badger/sec-edgar-client/blob/536a995ae3acb287ab0a5f6e99bd359463b6a715/manual/live-setup.md) ·
[Client filing walkthrough](https://github.com/black-belt-badger/sec-edgar-client/blob/536a995ae3acb287ab0a5f6e99bd359463b6a715/manual/read-filing.md#read-the-first-available-8-k)

### Legacy primary document links

An index can display `0001.txt` while its link points to a different archive
filename. For the five verified rows in the [December 2026 evidence
ledger](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8202151499),
`documentUrl` uses the recorded sequence-1 link when the issuer, accession,
form and displayed name match. The Starbucks SC 13G/A points into the filing
party's directory. The Apple SC 13G/A points into the subject's directory.
No additional request is needed for these corrections. An ordinary or nested
filename still gives a candidate URL, and an empty filename gives `Nothing`.

To verify a short name against the current filing index, use
`preparePrimaryDocumentIndex` from `SEC.Edgar.Operations`. For example, with
`execute` and `readPrimaryDocument` from `SEC.Edgar.Client`:

```haskell
case preparePrimaryDocumentIndex filing of
  Nothing -> readPrimaryDocument client filing
  Just index -> do
    resolved <- execute client index
    case resolved of
      Left err -> pure (Left err)
      Right verified -> readPrimaryDocument client verified
```

This opt-in path costs one paced index GET for a row displaying `0001.txt`,
then one document GET only if the index verifies. It accepts a unique
sequence-1 row of the requested form and name in the Document Format Files
table. Both the requested issuer and the linked directory owner must appear
in the index, and the linked path must identify the same accession. Unsupported
layouts, absent evidence and ambiguous rows produce `InvalidPayload`.
No retry or complete-submission fallback is performed.

Existing Client callers can keep calling `readPrimaryDocument`. The five
corrected destinations change with this API, while the request count stays at
one per available URL. Other unverified short names retain the metadata-only
candidate unless the caller explicitly requests index verification. A document
GET that returns 404 yields `Left (ResponseError (UnsuccessfulStatus ...))`;
an empty filename yields `Right Nothing` without a GET. The ledger records
historical responses, not a guarantee of current availability.

## Complete submissions offline

Given a validated filing, interpret `prepareCompleteSubmissionIndex filing`
with its recorded index response. Inspect `completeSubmissionUrl` on the
returned link and interpret `prepareCompleteSubmission link` with the full
HTTP 200 response. Both operations are pure. The index must advertise a
unique matching accession filename, participant, archive path and byte count.

Pass the same accession and unmodified bytes to
`SEC.Edgar.Submission.parseSubmission`. Enumerate `submissionDocuments` in
source order or use `selectDocument 1` on a successful parse. A missing
sequence yields `Nothing`. A malformed submission fails as a whole.
`documentBlock` includes the DOCUMENT wrapper and original line endings.
`documentText` contains the bytes between the TEXT lines. Neither view
unescapes dashes, interprets HTML or decodes binary attachments.

The offline replay in `examples/submission/ReplaySubmission.hs` checks the
[18 recorded submissions and index rows](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8202151499).
Save the 18 complete texts under their accession filenames in one directory.
Compare the aggregate filename-sorted SHA-256 ledger with the fingerprint
in the linked study, then run from the package root:

```sh
stack exec -- runghc -isrc examples/submission/ReplaySubmission.hs /path/to/recordings
```

All 104 wrapped blocks are checked against independent offsets and lengths.
In the Starbucks subject filing the index lists 7,682 bytes for the individual
document and the original wrapped block spans 7,691. Selection uses the
markers and sequence. The complete submission has its own indexed size.
The parser accepts line-delimited SEC-DOCUMENT and SEC-HEADER records with
the recorded accession and count fields, optionally inside the historical
privacy-enhanced envelope. Other layouts need their own evidence.
