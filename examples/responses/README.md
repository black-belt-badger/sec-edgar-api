# Reading EDGAR’s four public data APIs

The SEC documents four read-only JSON route families on `data.sec.gov`. Three start with a filer’s Central Index Key (CIK). The fourth, Frames, starts with a financial measure and a calendar period. All four work without an account or API key. The filing archive, reference files and bulk downloads supply additional data. EDGAR Next is a separate API for submitting filings and managing filers. [Public data API reference](https://www.sec.gov/search-filings/edgar-application-programming-interfaces) · [EDGAR Next toolkit](https://api.edgarfiling.sec.gov/docs)

| Question | GET path on `https://data.sec.gov` | Captured JSON |
| --- | --- | --- |
| What did this filer submit? | `/submissions/CIK{cik10}.json` | [Submissions](submissions.json) |
| What values did this company report for one financial measure? | `/api/xbrl/companyconcept/CIK{cik10}/{taxonomy}/{tag}.json` | [Company Concept](companyconcept.json) |
| Which standardized measures did this company report? | `/api/xbrl/companyfacts/CIK{cik10}.json` | [Company Facts](companyfacts.json) |
| Which companies reported this measure for roughly the same period? | `/api/xbrl/frames/{taxonomy}/{tag}/{unit}/{period}.json` | [Frames](frames.json) |

## Find a CIK

For a known ticker, download the SEC’s ticker table and look up the symbol locally. Set `SEC_USER_AGENT` to an identifying string with your organization and a monitored contact email. This example fetches the table once. Further lookups can use the same local copy.

```sh
curl --fail --silent --show-error --compressed \
  --user-agent "${SEC_USER_AGENT:?Set your organization and contact email}" \
  https://www.sec.gov/files/company_tickers.json -o company_tickers.json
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

| Question | SEC guidance and practical consequence |
| --- | --- |
| Can a program call the APIs? | Yes. Public queries need no API key. Declare the program with an identifying HTTP `User-Agent`; the SEC’s example supplies an organization and contact email. Fetch the data needed for the query. The SEC restricts unclassified bots and excessive automation. [Developer FAQ](https://www.sec.gov/about/webmaster-frequently-asked-questions#developers) · [Developer Resources](https://www.sec.gov/about/developer-resources) |
| How much traffic? | The current ceiling is **10 requests per second in total for a user, across machines**. Count API calls, archive requests, lookups and retries against the shared budget. `sec-edgar-client` spaces starts by 125 ms per `Client` (eight per second). Independent clients or processes can collectively exceed the ceiling. [SEC Internet Security Policy](https://www.sec.gov/about/privacy-information) |
| What if requests are limited? | The SEC can restrict the originating IP addresses. Its policy specifies ten minutes below the threshold before resuming after excessive traffic. For a rate-related block, pause the shared workload. For a persistent “Access Denied,” the FAQ asks for the error and IP address when contacting the webmaster. [Security policy](https://www.sec.gov/about/privacy-information) · [Access-denied FAQ](https://www.sec.gov/about/webmaster-frequently-asked-questions#developers) |
| Can the browser fetch directly? | The SEC documents no CORS support for `data.sec.gov`. Fetch from a backend or native client and serve the desired result to the browser. [API reference](https://www.sec.gov/search-filings/edgar-application-programming-interfaces) |
| What about a large backfill? | Cache reusable lookup files. For many issuers use the nightly ZIPs, refreshed around 3 a.m. US Eastern. On-demand queries suit one filer or one frame. [Submissions ZIP](https://www.sec.gov/Archives/edgar/daily-index/bulkdata/submissions.zip) · [Company facts ZIP](https://www.sec.gov/Archives/edgar/daily-index/xbrl/companyfacts.zip) |
| How fresh are the results? | SEC typical processing delays are under one second for submissions metadata and under one minute for XBRL. The FAQ separately gives roughly one to three minutes for a filing document to appear on the website. Peak load can extend either delay. [API update schedule](https://www.sec.gov/search-filings/edgar-application-programming-interfaces) · [Website availability FAQ](https://www.sec.gov/about/webmaster-frequently-asked-questions#developers) |
| Can the examples be reused? | The SEC FAQ expressly permits access to and reuse of EDGAR public filing content and government-created website content. It identifies exceptions for some website assets, such as licensed stock photos. [Reuse FAQ](https://www.sec.gov/about/webmaster-frequently-asked-questions) |

## Capture and excerpt boundaries

All four source requests returned HTTP 200 on **December 6, 2026 UTC**. The local files are valid JSON excerpts. Values, field names, types and selected row order come from the responses. Descriptive paragraphs and most rows are omitted. Counts below describe the four data API payloads at capture time. The live URLs can change as new reports arrive.

| Source response | Original payload | Kept in this directory |
| --- | ---: | --- |
| [Submissions](https://data.sec.gov/submissions/CIK0000829224.json) | 159,919 bytes | Selected identity fields, all recent columns for two 10-K rows out of 1,000, and the original historical-file reference. |
| [Company Concept](https://data.sec.gov/api/xbrl/companyconcept/CIK0000829224/us-gaap/Assets.json) | 20,455 bytes | All five USD observations for the balance date out of 151 USD observations. |
| [Company Facts](https://data.sec.gov/api/xbrl/companyfacts/CIK0000829224.json) | 4,239,414 bytes | Three of 574 taxonomy/tag combinations, with the five Assets observations and one example each for income and shares. |
| [Frames](https://data.sec.gov/api/xbrl/frames/us-gaap/Assets/USD/CY2024Q3I.json) | 767,050 bytes | Two issuer rows. The original `pts: 5752` describes the full response. |

The ticker excerpt preserves four unmodified rows from the December 6, 2026 capture. Its numbered object keys come from the source table.

The Haskell decoder follows the SEC’s columnar recent-filings layout and unit-grouped XBRL layout. It reads a measurement’s `end` and `val`, plus `start` for durations. Company Concept and Company Facts retain filing metadata when present. Frames require the row’s CIK and accession for source identification. Descriptions, labels, frame location metadata, and the submissions history-file references are outside the response types.

See the [repository tutorial](../../README.md#run-the-five-examples-offline) for a single command that runs the five examples with these fixtures.
