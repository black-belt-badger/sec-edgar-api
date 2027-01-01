# API-16.r1 · `Operations.prepareCompleteSubmissionIndex`

When explicitly asked for complete text for any filing, even with no primary, the API shall prepare the shared index GET and require HTTP 200 and one complete row with one advertised &lt;accession&gt;.txt link, matching label and positive decimal size of at most 19 digits. It shall bind the accession, flat or dashless participant path and decoded length in an opaque link exposing the HTTPS URL.

**Counterexample** · Accepting a duplicate, wrong owner, wrong accession, zero size or partial status.

**Limit** · The whole-file size has no implication for an individual block.

## Owner and scope

`lib / src/SEC/Edgar/Operations.hs / prepareCompleteSubmissionIndex`

Source `B2` · #67 / 8237205121 / 8237293983. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.prepareCompleteSubmissionIndex`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.CompleteSubmissionLink`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.completeSubmissionUrl`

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

`private` → `SEC.Edgar.DocumentIndex.completeLink`

`private` → `SEC.Edgar.DocumentIndex.decimalSize`

`private` → `SEC.Edgar.DocumentIndex.validIndexedSize`

## Evidence and limits

Selected cases · `document-index complete-flat complete-nested complete-duplicate size-zero complete-partial`

`design/document-index/README.md` · 57 path and index cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --document-index`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
