# Reading EDGAR’s four public data APIs

The SEC documents four read-only JSON route families on `data.sec.gov`. Three start with a filer’s Central Index Key (CIK). The fourth, Frames, starts with a financial measure and a calendar period. All four work without an account or API key. The filing archive, reference files and bulk downloads supply additional data. EDGAR Next is a separate API for submitting filings and managing filers. [Public data API reference](https://www.sec.gov/search-filings/edgar-application-programming-interfaces) · [EDGAR Next toolkit](https://api.edgarfiling.sec.gov/docs)

| Question | GET path on `https://data.sec.gov` | Captured JSON |
| --- | --- | --- |
| What did this filer submit? | `/submissions/CIK{cik10}.json` | [Submissions](submissions.json) |
| What values did this company report for one financial measure? | `/api/xbrl/companyconcept/CIK{cik10}/{taxonomy}/{tag}.json` | [Company Concept](companyconcept.json) |
| Which standardized measures did this company report? | `/api/xbrl/companyfacts/CIK{cik10}.json` | [Company Facts](companyfacts.json) |
| Which companies reported this measure for roughly the same period? | `/api/xbrl/frames/{taxonomy}/{tag}/{unit}/{period}.json` | [Frames](frames.json) |

## Find a CIK

For a known ticker, start with the SEC’s ticker table. Run this command
with `jq` from the directory containing the bundled JSON excerpts.

```sh
jq '.[] | select(.ticker == "SBUX")' company_tickers.json
```

The observed row was `{"cik_str":829224,"ticker":"SBUX","title":"STARBUCKS CORP"}`. The outer object key is a table index. Despite the field name, `cik_str` was a JSON number. The submissions response used a padded string for `cik` and the XBRL responses used numbers. The Haskell example resolves the ticker from the [local ticker excerpt](company_tickers.json) and uses the resulting CIK to prepare the path `/submissions/CIK0000829224.json`. [SEC ticker file](https://www.sec.gov/files/company_tickers.json) · [SEC guidance on mapping coverage](https://www.sec.gov/about/webmaster-frequently-asked-questions#developers)

| What you know | Where to look |
| --- | --- |
| Ticker and exchange | The exchange-aware table includes name, CIK, ticker and exchange. Match the listing and check the returned company name. Several share classes can identify the same filer. [Exchange-aware mapping](https://www.sec.gov/files/company_tickers_exchange.json) |
| Part of a company, fund or person’s name | Use the SEC’s name lookup. For an offline name index, use the historical name–CIK list. One CIK can appear under several names. [Interactive CIK Lookup](https://www.sec.gov/search-filings/cik-lookup) · [Historical name–CIK list](https://www.sec.gov/Archives/edgar/cik-lookup-data.txt) |
| An existing filing | The filing detail identifies the filer and its CIK. An accession identifies a submission; its prefix may identify a filing agent. Use the filer’s CIK in an archive path. [SEC archive and accession conventions](https://www.sec.gov/search-filings/edgar-search-assistance/accessing-edgar-data) |

A CIK stays with its filer and is never recycled. The SEC updates ticker associations periodically and disclaims completeness and accuracy. Keep the matched filer name and CIK with an observation, particularly if your starting point is a historical ticker. [EDGAR identifiers](https://www.sec.gov/search-filings/edgar-search-assistance/accessing-edgar-data) · [Ticker FAQ](https://www.sec.gov/about/webmaster-frequently-asked-questions#developers)

## Read the four responses together

The examples follow Starbucks’ total assets at September 29, 2024. The captured value is **31,339,300,000 USD**. Run the commands from this directory. They read the checked-in JSON offline.

### 1. Submissions finds the report

Company metadata sits at the top level. Under `filings.recent`, the SEC returns parallel arrays. The fields at index `i` describe one filing. Keep their indices together when sorting or filtering. `filingDate` is the filing date, `reportDate` is the report period date and `acceptanceDateTime` is the acceptance timestamp. The 2024 10-K in this example has a September 29 report date and a November 20 filing date.

```sh
jq '.filings.recent as $r | range(0; $r.form | length) as $i
    | {form: $r.form[$i], filed: $r.filingDate[$i],
       accession: $r.accessionNumber[$i], document: $r.primaryDocument[$i]}' submissions.json
```

The initial response includes at least a year of recent history or 1,000 filings, whichever covers more filings. When older history exists, `filings.files[]` supplies file names and date ranges. Resolve a referenced file under `https://data.sec.gov/submissions/`. The filing document itself is a separate archive retrieval: use the **unpadded filer CIK**, the **dashless accession**, and the `primaryDocument` path. `sec-edgar-api` decodes the recent index and provides validated document URLs. `sec-edgar-client` fetches the selected primary document. [Example 2024 10-K](https://www.sec.gov/Archives/edgar/data/829224/000082922424000057/sbux-20240929.htm) · [Submissions documentation](https://www.sec.gov/search-filings/edgar-application-programming-interfaces)

### 2. Company Concept follows one measure through filings

A concept is a taxonomy and a tag, here `us-gaap/Assets`. The response groups observations by unit. Each observation has a value, a measurement date or interval, and filing provenance. `accn` joins to Submissions’ `accessionNumber`. `fy` and `fp` describe the filing’s fiscal context. Read `start` and `end` for the period measured. Some observations have a `frame` key.

```sh
jq '.units.USD[] | {end, val, filed, form, accn, frame}' companyconcept.json
```

Five filings carry the same 2024 balance, including three 2025 quarterlies. They are five reports of one balance. Keep filing provenance when choosing the figure available on a historical date; summing these observations would count the balance five times. [SEC concept endpoint](https://data.sec.gov/api/xbrl/companyconcept/CIK0000829224/us-gaap/Assets.json)

### 3. Company Facts discovers measures and units

Company Facts groups the same sort of observations under `facts[taxonomy][tag].units[unit]`. Use it once to discover reported tags and units or read many measures for one issuer. For a known tag, Company Concept usually costs less bandwidth. The three XBRL endpoints aggregate standard-taxonomy facts applying to the whole entity. Custom issuer tags, segment facts and narrative disclosures may require the original filing. [SEC XBRL coverage](https://www.sec.gov/search-filings/edgar-application-programming-interfaces)

```sh
jq '.facts | with_entries(.value |= keys)' companyfacts.json
jq '.facts["us-gaap"].NetIncomeLoss.units.USD[] | {start, end, val}' companyfacts.json
```

The excerpt includes an instant balance (`Assets`), a duration (`NetIncomeLoss`) and a share count (`dei/EntityCommonStockSharesOutstanding`). The income observation has both a start and an end. The share count uses shares and its own measurement date. [SEC facts endpoint](https://data.sec.gov/api/xbrl/companyfacts/CIK0000829224.json)

### 4. Frames compares issuers

Supply taxonomy, tag, unit and calendar period. The SEC selects one last-filed observation per reporting entity that best fits the requested calendar period. `CY2024` requests an annual duration, `CY2024Q3` requests a quarterly duration, and `CY2024Q3I` requests an instant. Match the period kind to the concept. The SEC allows roughly 365 ± 30 days for annual durations and 91 ± 30 for quarterly durations. The observed EarningsPerShareBasic frame used `USD-per-shares` in the URL and returned `USD/shares` as its unit. [SEC frame and unit conventions](https://www.sec.gov/search-filings/edgar-application-programming-interfaces)

```sh
jq '.data[] | {entityName, cik, end, val, accn}' frames.json
```

Our instant frame contains Starbucks at September 29 and Chipotle at September 30. Check each observation’s own date. The Starbucks row points to accession `0000829224-25-000114`, a **November 2025** 10-K repeating the **September 2024** balance. A current frame can answer a historical-period comparison. To reconstruct what an observer knew on a particular date, select filings by their availability at that date and keep the source accession. [2025 10-K containing the comparative balance](https://www.sec.gov/Archives/edgar/data/829224/000082922425000114/sbux-20250928.htm)

## Programmatic access

Follow the [Client handoff](../../manual/README.md#fetch-a-filing-over-https)
for live requests. Consult the SEC for current
[developer and reuse guidance](https://www.sec.gov/about/webmaster-frequently-asked-questions#developers)
and [fair access rules](https://www.sec.gov/about/privacy-information).
For backfills covering many filers, use the SEC's
[bulk download directory](https://www.sec.gov/Archives/edgar/daily-index/bulkdata/)
and [Company Facts archive](https://www.sec.gov/Archives/edgar/daily-index/xbrl/companyfacts.zip).

## Capture and excerpt boundaries

The [history root](submissions-history.json) reuses the four consumed
columns of the two recorded recent rows below. Its file list and both
historical responses ([first](CIK0000829224-submissions-001.json),
[second](CIK0000829224-submissions-002.json)) are synthetic. The
[short variant](submissions-history-short.json) omits the second document
cell. See the [history example](../../manual/README.md#read-advertised-submissions-files).

The [same-day](submissions-same-day.json) and [misaligned](submissions-misaligned.json)
examples for CIK 123 are synthetic. They test [filing order and column lengths](../../manual/README.md#check-filing-order)
separately from the SEC recordings below.

All four source requests returned HTTP 200 on **December 6, 2026 UTC**. The local files are valid JSON excerpts. Values, field names, types and selected row order come from the responses. Descriptive paragraphs and most rows are omitted. Counts below describe the four data API payloads at capture time. The live URLs can change as new reports arrive.

| Source response | Original payload | Kept in this directory |
| --- | ---: | --- |
| [Submissions](https://data.sec.gov/submissions/CIK0000829224.json) | 159,919 bytes | Selected identity fields, all recent columns for two 10-K rows out of 1,000, and the original historical-file reference. |
| [Company Concept](https://data.sec.gov/api/xbrl/companyconcept/CIK0000829224/us-gaap/Assets.json) | 20,455 bytes | All five USD observations for the balance date out of 151 USD observations. |
| [Company Facts](https://data.sec.gov/api/xbrl/companyfacts/CIK0000829224.json) | 4,239,414 bytes | Three of 574 taxonomy/tag combinations, with the five Assets observations and one example each for income and shares. |
| [Frames](https://data.sec.gov/api/xbrl/frames/us-gaap/Assets/USD/CY2024Q3I.json) | 767,050 bytes | Two issuer rows. The original `pts: 5752` describes the full response. |

The ticker excerpt preserves four unmodified rows from the December 6, 2026 capture. Its numbered object keys come from the source table.

The Haskell decoder follows the SEC’s columnar filings layout and unit-grouped XBRL layout. It reads a measurement’s `end` and `val`, plus `start` for durations. Company Concept and Company Facts retain filing metadata when present. Frames require the row’s CIK and accession for source identification. Descriptions, labels and frame location metadata are outside the response types.

Run the [five offline examples](../../README.md#run-the-five-examples-offline)
with these fixtures.

The five HTML excerpts in `test/fixtures/filing-index/` preserve the accession
header, full Document Format Files table and company-name blocks from the
SEC indexes listed in the [five-issuer evidence ledger](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8202151499).
The index pages were retrieved on 30 December 2026. Navigation and unrelated
sections were omitted. The tests replay the historical rows and links offline.
