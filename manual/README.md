# sec-edgar-api user manual

## Interpret a recorded Submissions response

The [Submissions quickstart](../examples/EdgarData.hs) follows one request from
preparation through interpretation. From the root of a public checkout or
unpacked source archive, use GHC 9.10.3 and Stack 3.11.1 on `PATH`. The first
build may download dependencies from the locked plan.

```sh
stack --system-ghc --no-install-ghc --lock-file error-on-write repl sec-edgar-api:lib sec-edgar-api:test:spec \
  --ghci-options='-e EdgarData.runSubmissions'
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

## Run as a downstream Cabal application

Use GHC 9.10.3 and cabal-install 3.16.1.0. Start at the root of either a
Git checkout or an unpacked Stack or Cabal source archive. Copy the
[application](../examples/EdgarData.hs) and its
[Cabal manifest](../examples/edgar-data.cabal) into a fresh application
directory. The manifest declares the library and every package that supplies
its imports. Cabal builds against the selected local source. The first build
may fetch dependencies.

```sh
api_source=$PWD
app=$(mktemp -d)
cp examples/EdgarData.hs examples/edgar-data.cabal "$app/"
printf 'packages: . "%s"\nconstraints: text-iso8601 >= 0.1.1.2\n' "$api_source" > "$app/cabal.project"
(cd "$app" && cabal run exe:edgar-data -- submissions "$api_source/examples/responses/submissions.json")
```

The application prints the GET, filing and HTTP 429 shown above. Once
`sec-edgar-api-0.1.0.0` is published on Hackage, use `packages: .` in the
application's project and keep the dependency constraint in
`edgar-data.cabal`. Keep the fixture path pointing to the unpacked recording.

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
[Client live setup](https://github.com/black-belt-badger/sec-edgar-client/blob/4e6e58420dbc2ca001f841c39d373b07a5be5aeb/manual/live-setup.md) ·
[Client filing walkthrough](https://github.com/black-belt-badger/sec-edgar-client/blob/4e6e58420dbc2ca001f841c39d373b07a5be5aeb/README.md#fetch-a-filing-on-demand)
