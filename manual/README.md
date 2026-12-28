# sec-edgar-api user manual

## Run as a downstream Cabal application

Use GHC 9.10.3, cabal-install 3.16.1.0 and curl. The
[application manifest](../examples/edgar-data.cabal) specifies
[`sec-edgar-api == 0.1.0.0`](https://hackage.haskell.org/package/sec-edgar-api-0.1.0.0).
Only the example application is local. Cabal resolves the library from
Hackage. No checkout, Client package or SEC connection is required.

Start in any directory. Download the [example](../examples/EdgarData.hs)
and its inputs from the same revision, then fetch and build the dependencies.
Keep `app` set for the offline commands below.

```sh
app=$(mktemp -d)
(
  set -eu
  cd "$app"
  examples=https://raw.githubusercontent.com/black-belt-badger/sec-edgar-api/a2dba9e2ec7403d10743f1747eee3e7b97a76752/examples
  for file in EdgarData.hs edgar-data.cabal responses/submissions.json \
      responses/submissions-same-day.json responses/submissions-misaligned.json
  do
    curl -fsSLO "$examples/$file"
  done
  printf 'packages: .\n' > cabal.project
  cabal update
  cabal build exe:edgar-data
)
```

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

## Choose an operation

[`SEC.Edgar.Operations`](../src/SEC/Edgar/Operations.hs) pairs each request
with a decoder. [`SEC.Edgar`](../src/SEC/Edgar.hs) supplies filing metadata
and identifiers. The [five-operation runner](../README.md#run-the-five-examples-offline)
uses only these public library modules.

| Prepare with | Typed result and example |
| --- | --- |
| `prepareTickerTable` | `TickerTable` supports exact, ASCII case-insensitive `lookupTicker` calls. `TickerMatch` gives zero matches, one issuer or candidates across distinct CIKs. `Issuer` carries the CIK, ticker and issuer title. The example resolves SBUX to STARBUCKS CORP, CIK 829224. |
| `prepareSubmissions cik` | `[Filing]` reconstructs `filings.recent` in source order. The example uses the ticker's CIK and finds the 10-K filed on 2024-11-20. |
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
document yields `documentUrl filing == Nothing`. Otherwise the archive URL
uses the unpadded filer CIK, dashless accession and validated document path.
The older history files referenced by `filings.files` are outside the
Submissions result.

| Outcome from `interpretResponse` | What it means |
| --- | --- |
| `Left (UnsuccessfulStatus status)` | A status outside 200–299. This check runs before JSON decoding. |
| `Left (InvalidJson diagnostic)` | A successful status with a body that could not be decoded as JSON. |
| `Left (InvalidPayload diagnostic)` | JSON failed a schema or identity check. Submissions and Company Facts check the filer CIK. Company Concept also checks taxonomy and tag. Frames check taxonomy, tag, unit and calendar period. |
| `Right result` | The body passed the checks for the operation used to prepare the request. |

## Fetch a filing over HTTPS

The pure API prepares the request and interprets the response. The separate
`sec-edgar-client` package manages HTTPS execution, identifying User-Agent,
pacing and primary-document retrieval. Use one client with `Client.execute`
to send a prepared operation, or use `Client.recentFilings` and
`Client.readPrimaryDocument` for filing retrieval.
[Client live setup](https://github.com/black-belt-badger/sec-edgar-client/blob/7464fb8366f0f94af82d319667646ec65ef9d1ad/manual/live-setup.md) ·
[Client filing walkthrough](https://github.com/black-belt-badger/sec-edgar-client/blob/7464fb8366f0f94af82d319667646ec65ef9d1ad/manual/read-filing.md#read-the-first-available-8-k)
