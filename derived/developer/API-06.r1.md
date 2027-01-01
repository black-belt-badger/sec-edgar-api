# API-06.r1 · `Internal.parseFilingRows`

When decoding recent or historical columns, the API shall align accession, form, filing date and primary filename by position, preserving repeats, source order and amendment suffixes. It shall accept four empty arrays and reject missing, invalid or unequal columns as a whole.

**Counterexample** · Returning a truncated prefix or reordering equal-date rows.

**Limit** · Alignment also has a separate Submissions replay. filedOn records filingDate, independent of capture time.

## Owner and scope

`lib / src/SEC/Edgar/Internal.hs / parseFilingRows`

Source `A1 P` · #67 / 8201869646. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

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

## Evidence and limits

Selected cases · `submissions-history empty-recent/recent short-recent/index short-history/historical`

`design/submissions/README.md` · 33 file cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --submissions-history`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
