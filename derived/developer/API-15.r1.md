# API-15.r1 · `Operations.preparePrimaryDocumentIndex`

When explicitly asked to resolve a primary document, the API shall offer the shared index GET only for an original 0001.txt, including known corrections. It shall require one sequence-1 row of the requested form and label, one matching anchor and one href to 0001.txt or the accession-prefixed name in a participant's dashless accession directory and return the updated filing.

**Counterexample** · Offering a lookup for blank or ordinary names or accepting duplicate, unrelated or exhibit evidence.

**Limit** · The primary row is independent of the complete row. Reading bytes takes a separate request.

## Owner and scope

`lib / src/SEC/Edgar/Operations.hs / preparePrimaryDocumentIndex`

Source `B2` · #67 / 8237205121 / 8237293983. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar` → `SEC.Edgar.documentUrl`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.preparePrimaryDocumentIndex`

`private` → `SEC.Edgar.Internal.digit`

`private` → `SEC.Edgar.Internal.documentUrl`

`private` → `SEC.Edgar.Internal.archiveUrl`

`private` → `SEC.Edgar.Internal.verifiedDocumentUrl`

`private` → `SEC.Edgar.Internal.archiveDirectory`

`private` → `SEC.Edgar.Internal.filingIssuer`

`private` → `SEC.Edgar.Internal.legacyIndexPath`

`private` → `SEC.Edgar.Internal.withDocumentUrl`

`private` → `SEC.Edgar.DocumentIndex.Row`

`private` → `SEC.Edgar.DocumentIndex.cells`

`private` → `SEC.Edgar.DocumentIndex.companyCik`

`private` → `SEC.Edgar.DocumentIndex.contents`

`private` → `SEC.Edgar.DocumentIndex.one`

`private` → `SEC.Edgar.DocumentIndex.documentRows`

`private` → `SEC.Edgar.DocumentIndex.resolveIndex`

## Evidence and limits

Selected cases · `document-index primary-plain primary-prefixed primary-duplicate primary-owner primary-bad-utf8`

`design/document-index/README.md` · 57 path and index cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --document-index`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
