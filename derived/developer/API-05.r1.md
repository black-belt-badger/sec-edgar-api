# API-05.r1 · `Operations.prepareSubmissions`

When the caller requests recent filings, the API shall check the requested issuer and decode the recent section alone under API-06, ignoring filings.files.

**Counterexample** · Reading older files or failing on an invalid descriptor alone.

**Limit** · A recent result cannot establish an issuer's entire history.

## Owner and scope

`lib / src/SEC/Edgar/Operations.hs / prepareSubmissions`

Source `A1` · #67 / 8201869646. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar` → `SEC.Edgar.Internal.Filing`

`SEC.Edgar` → `SEC.Edgar.accession`

`SEC.Edgar` → `SEC.Edgar.form`

`SEC.Edgar` → `SEC.Edgar.filedOn`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.prepareSubmissions`

`private` → `SEC.Edgar.Internal.accession`

`private` → `SEC.Edgar.Internal.form`

`private` → `SEC.Edgar.Internal.filedOn`

`private` → `SEC.Edgar.Internal.checkFiler`

`private` → `SEC.Edgar.Internal.parseSubmissions`

`private` → `SEC.Edgar.Internal.parseFilingRows`

`private` → `SEC.Edgar.Internal.alignFilingRows`

`private` → `SEC.Edgar.Internal.FilingRows`

`private` → `SEC.Edgar.Internal.FilingEnd`

`private` → `SEC.Edgar.Internal.FilingMismatch`

`private` → `SEC.Edgar.Internal.FilingRow`

`private` → `SEC.Edgar.Internal.rowAccessions`

`private` → `SEC.Edgar.Internal.rowDates`

`private` → `SEC.Edgar.Internal.rowDocuments`

`private` → `SEC.Edgar.Internal.rowForms`

`private` → `SEC.Edgar.Operations.submissionsRoot`

`private` → `SEC.Edgar.Operations.cikPath`

## Evidence and limits

Selected cases · `submissions-history files-missing/recent bad-later/recent wrong-empty-root/recent`

`design/submissions/README.md` · 33 file cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --submissions-history`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
