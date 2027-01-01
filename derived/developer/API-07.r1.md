# API-07.r1 · `Operations.prepareSubmissionsIndex`

When decoding the requested issuer's submissions index, the API shall check the issuer and recent rows and require an explicit filings.files array. It shall preserve names and repetitions in order, accepting only CIK{issuer10}-submissions-NNN.json with three ASCII suffix digits and ignoring counts and dates.

**Counterexample** · Accepting a missing or null list as empty, skipping a bad later name or filtering by date.

**Limit** · An empty array advertises no files. The list supplies no completeness or snapshot guarantee.

## Owner and scope

`lib / src/SEC/Edgar/Operations.hs / prepareSubmissionsIndex`

Source `A1` · #67 / 8201869646. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.prepareSubmissionsIndex`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.prepareHistoricalFile`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.HistoricalFile`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.historicalFileName`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.SubmissionsIndex`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.indexFiles`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.indexRecent`

`private` → `SEC.Edgar.Operations.submissionsRoot`

`private` → `SEC.Edgar.Operations.cikPath`

`private` → `SEC.Edgar.Operations.asciiDigit`

## Evidence and limits

Selected cases · `submissions-history files-empty/index files-missing/index files-null/index bad-later/index metadata/index`

`design/submissions/README.md` · 33 file cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --submissions-history`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
