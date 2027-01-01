# API-04.r1 · `Operations.lookupTicker`

When a caller looks up a symbol in the company_tickers.json table from www.sec.gov/files, the API shall reject malformed required rows and match whole symbols folding only ASCII letters. It shall return NoMatch, UniqueMatch or AmbiguousMatch according to the number of distinct CIKs.

**Counterexample** · Trimming the query, changing punctuation or treating duplicate rows for one CIK as ambiguity.

**Limit** · No title tie-break, table completeness or historical ownership guarantee.

## Owner and scope

`lib / src/SEC/Edgar/Operations.hs / lookupTicker`

Source `B1` · #67 / 8201869646. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.prepareTickerTable`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.lookupTicker`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.Issuer`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.issuerCik`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.issuerTicker`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.issuerTitle`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.TickerMatch`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.AmbiguousMatch`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.NoMatch`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.UniqueMatch`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.TickerTable`

`private` → `SEC.Edgar.Operations.foldTicker`

`private` → `SEC.Edgar.Operations.foldTickerCode`

## Evidence and limits

Selected cases · `cik-ticker distinct-ciks duplicate-cik punctuation-key malformed-required`

`design/cik-ticker/README.md` · 30 identity cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --cik-ticker`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
