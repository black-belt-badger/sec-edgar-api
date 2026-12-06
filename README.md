# sec-edgar

Read a company's recent SEC EDGAR filings from Haskell. Supply a Central Index Key (CIK), select a filing, and fetch its primary document on demand. The package builds as a library.

Start with the [EDGAR data guide and four real JSON responses](examples/responses/README.md) to find a CIK from a ticker or name, choose a route, and understand the SEC’s scripted-access limits.

## Try it

With GHC 9.10.3 and Stack 3.11.1 installed, run `./scripts/verify.sh` to build the library and execute the example against local fixtures. To try the same function against the SEC, open a REPL from this checkout.

```console
stack repl sec-edgar:lib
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

## Coverage and access

The client reads `filings.recent` for one company. Older history shards, exhibits, ticker lookup and XBRL facts are outside the first release. Documents may contain HTML, XML or other formats. Network access is needed only for live queries and initial dependency installation.

Reuse one client per application. Its default transport spaces requests to at most eight starts per second per client, identifies requests with your User-Agent, and surfaces HTTP errors. Coordinate traffic from all processes against the SEC's published aggregate limit. A caller can inject a fixture transport with `clientWithFetcher`.

[SEC data APIs](https://www.sec.gov/search-filings/edgar-application-programming-interfaces) · [SEC archive layout and fair access](https://www.sec.gov/search-filings/edgar-search-assistance/accessing-edgar-data)
