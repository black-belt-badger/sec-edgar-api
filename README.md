# sec-edgar-api

Resolve a ticker, read recent SEC EDGAR filings, or inspect a reported figure with its unit, period, and source. The package builds as a Haskell library.

## Run the five examples offline

From a clean checkout with GHC 9.10.3 and Stack 3.11.1 on your PATH, run the following command at the repository root. Stack uses the pinned snapshot for dependencies. The examples supply HTTP 200 and checked-in responses.

```console
stack --system-ghc --no-install-ghc --lock-file error-on-write repl sec-edgar-api:lib sec-edgar-api:test:spec --ghci-options='-e EdgarData.main'
```

The first example resolves `SBUX` to STARBUCKS CORP, CIK 829224. The next example uses that CIK in `/submissions/CIK0000829224.json` and finds the 10-K filed on November 20, 2024. Its accession is `0000829224-24-000057` and the archive URL identifies `sbux-20240929.htm`.

The same program reads five filings reporting the September 29, 2024 assets balance of 31,339,300,000 USD, discovers tags and units in Company Facts, and reads Starbucks and Chipotle rows in the calendar frame. It joins the Starbucks frame row to the 2025 10-K in Submissions by accession. [Haskell examples](examples/EdgarData.hs) · [Endpoint guide and local responses](examples/responses/README.md)

## Public interface

Import `SEC.Edgar.Operations` for the prepared GETs and `SEC.Edgar` for `Cik`, `Filing`, their accessors, and the on-demand filing client. Use `Network.HTTP.Client` to inspect the prepared `Request` and `Network.HTTP.Types.Status` for the status supplied to the decoder.

| Prepare with | Result and contract |
| --- | --- |
| `prepareTickerTable` | `TickerTable` indexes the SEC catalogue for exact, ASCII case-insensitive `lookupTicker` calls. `TickerMatch` gives zero matches, one issuer, or identifiable candidates across distinct CIKs. |
| `prepareSubmissions cik` | `[Filing]` reconstructs the recent rows in source order. The shared decoder checks alignment and builds the document URL from the filer CIK, accession, and primary document. An empty primary document produces `Nothing`. |
| `prepareCompanyConcept cik concept` | `UnitObservations` maps each reported unit to its observations in source order. `Concept` pairs case-sensitive taxonomy and tag names. |
| `prepareCompanyFacts cik` | `CompanyFacts` indexes the same unit groups by `Concept` so callers can discover both measures and units. |
| `prepareFrame concept unit period` | `Frame` provides the verified unit and issuer rows with their own periods and accessions. Use `parseFramePeriod` to validate annual, quarterly, and instant calendar codes. For a ratio, pass `USD/shares` or `USD-per-shares`. The request uses `USD-per-shares` and the result uses `USD/shares`. |

`Operation a` associates one inspectable request with its decoder. Pass the operation, status, and lazy bytes to `interpretResponse`. `OperationError` distinguishes unsuccessful HTTP statuses, malformed JSON, and invalid payloads. Invalid payload diagnostics include mismatched response identities. `Cik` represents a positive identifier and `renderCik` pads it to ten digits for data routes. Taxonomy, tag, and unit names are encoded individually as path segments.

`Measurement` uses exact decimal `Scientific` values and a `Period` with either an instant date or both duration dates. Company Concept and Company Facts keep repeated observations. Their `Observation` also exposes optional form, fiscal year, fiscal period, and frame code in addition to the displayed filing date and accession. A frame row’s filing date comes from joining its accession to filing metadata. `frameReportedCount` exposes the SEC’s optional `pts` metadata, which describes the upstream response even when reading an excerpt.

## Fetch a filing on demand

Open a REPL from this checkout to run the existing `SEC.Edgar` client against the SEC.

```console
stack repl sec-edgar-api:lib
```

```haskell
:set -XOverloadedStrings
:load examples/ReadFiling.hs
import SEC.Edgar
import qualified Data.ByteString.Lazy as Bytes
client <- newClient "Your Organization you@example.com"
Just starbucks <- pure (parseCik "829224")
filing <- firstEightK client starbucks
print (Bytes.length <$> filing)
```

Replace the example contact with your organization and monitored email before making a live request. The [example source](examples/ReadFiling.hs) selects the first readable 8-K in the SEC's recent-filings order. The result contains the original document bytes. Use `recentFilings` to inspect form, filing date, accession number, and source URL before choosing a document. An absent primary document yields `Nothing`; transport failures and malformed submissions raise exceptions.

The client reads `filings.recent` for one company. Documents may contain HTML, XML or other formats. Historical submissions shards, exhibits, exchange and fund catalogues, and company-name matching are outside the library’s current coverage.

Reuse one client per application. Its default transport spaces requests to at most eight starts per second per client, identifies requests with your User-Agent, and surfaces HTTP errors. Coordinate traffic from all processes against the SEC's published aggregate limit. A caller can inject a fixture transport with `clientWithFetcher`.

Run `runghc scripts/Verify.hs` to build the library and exercise the examples with the Hspec and QuickCheck suites. The examples and their local inputs are included in the Cabal source archive. See the [source archive rehearsal](WORKFLOW.md#review-a-source-archive) to verify and build a candidate.

[SEC data APIs](https://www.sec.gov/search-filings/edgar-application-programming-interfaces) · [SEC archive layout and fair access](https://www.sec.gov/search-filings/edgar-search-assistance/accessing-edgar-data)
