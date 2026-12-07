# sec-edgar-api user manual

## Public interface

Import `SEC.Edgar.Operations` for the prepared GETs and `SEC.Edgar` for `Cik`, `Filing`, and their accessors. Use `Network.HTTP.Client` to inspect the prepared `Request` and `Network.HTTP.Types.Status` for the status supplied to the decoder.

| Prepare with | Result and contract |
| --- | --- |
| `prepareTickerTable` | `TickerTable` indexes the SEC catalogue for exact, ASCII case-insensitive `lookupTicker` calls. `TickerMatch` gives zero matches, one issuer, or identifiable candidates across distinct CIKs. |
| `prepareSubmissions cik` | `[Filing]` reconstructs the recent rows in source order. The shared decoder checks alignment and builds the document URL from the filer CIK, accession, and primary document. An empty primary document produces `Nothing`. |
| `prepareCompanyConcept cik concept` | `UnitObservations` maps each reported unit to its observations in source order. `Concept` pairs case-sensitive taxonomy and tag names. |
| `prepareCompanyFacts cik` | `CompanyFacts` indexes the same unit groups by `Concept` so callers can discover both measures and units. |
| `prepareFrame concept unit period` | `Frame` provides the verified unit and issuer rows with their own periods and accessions. Use `parseFramePeriod` to validate annual, quarterly, and instant calendar codes. For a ratio, pass `USD/shares` or `USD-per-shares`. The request uses `USD-per-shares` and the result uses `USD/shares`. |

`Operation a` associates one HTTPS GET with its decoder. Use `operationRequest` to inspect the prepared request. The transport supplies the identifying User-Agent. Pass the operation, status, and lazy bytes to `interpretResponse`. `OperationError` distinguishes unsuccessful HTTP statuses, malformed JSON, and invalid payloads. Invalid payload diagnostics include mismatched response identities. `parseCik` accepts one to ten ASCII digits representing a positive identifier. `renderCik` pads it to ten digits for data routes. Taxonomy, tag, and unit names are encoded individually as path segments.

`Measurement` uses exact decimal `Scientific` values and a `Period` with either an instant date or both duration dates. Company Concept and Company Facts keep repeated observations. Their `Observation` also exposes optional form, fiscal year, fiscal period, and frame code along with optional filing date and accession. Use a frame row’s CIK and accession to look up its filing date in submissions metadata when that filing is available. `frameReportedCount` exposes the SEC’s optional `pts` metadata, which describes the upstream response even when reading an excerpt.

## Package boundary

The main Cabal library exposes the façade modules `SEC.Edgar` and
`SEC.Edgar.Operations`. `SEC.Edgar.Internal` is a hidden implementation module.
The Hspec suite and [`examples/EdgarData.hs`](../examples/EdgarData.hs) use the
public façades. They exercise request preparation and response interpretation by
supplying a recorded body and HTTP status directly.

`EdgarData.main` is the entry point for the [offline quickstart](../README.md#run-the-five-examples-offline).
Cabal builds a library and the test suite shares the example source.

## Fetch a filing on demand

Use the matching [sec-edgar-client](https://github.com/black-belt-badger/sec-edgar-client)
release candidate for HTTPS requests. Import `Client`, `newClient`,
`recentFilings`, and `readPrimaryDocument` from `SEC.Edgar.Client`. Keep importing
`Cik`, `Filing`, and their accessors from `SEC.Edgar`. The client returns typed
errors for invalid identities, transport failures, unsuccessful HTTP statuses,
and malformed submissions. A missing primary document returns `Right Nothing`
without an archive request.

Supply an identifying User-Agent with an organization and monitored contact
email to `newClient`. Reuse the client to share request pacing across data and
archive requests. Call `recentFilings` for the company’s CIK and inspect each
filing’s form, date, accession and document URL. To read the most recent 8-K
with a primary document, select the first matching filing in the returned order
and pass it to `readPrimaryDocument`. The API decodes `filings.recent` for one
company. Documents may contain HTML, XML or other formats.

[SEC data APIs](https://www.sec.gov/search-filings/edgar-application-programming-interfaces) · [SEC archive layout and fair access](https://www.sec.gov/search-filings/edgar-search-assistance/accessing-edgar-data)
