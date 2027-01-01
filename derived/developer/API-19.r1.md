# API-19.r1 · `Submission.selectDocument`

When a caller selects a numeric sequence in a checked submission, the API shall return the matching document or Nothing and preserve the exact DOCUMENT block with wrapper lines and their endings. The text view shall contain only bytes between TEXT marker lines, with original line endings and dash escaping.

**Counterexample** · Selecting by position or type, decoding attachments or including trailing page lines in text.

**Limit** · Individual index size remains unresolved. Separate downloads may differ.

## Owner and scope

`lib / src/SEC/Edgar/Submission.hs / selectDocument`

Source `Study` · #67 / 8237205121 / 8237293983. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Submission` → `SEC.Edgar.Submission.selectDocument`

`SEC.Edgar.Submission` → `SEC.Edgar.Submission.documentBlock`

`SEC.Edgar.Submission` → `SEC.Edgar.Submission.documentText`

`private` → `SEC.Edgar.Submission.Result`

`private` → `SEC.Edgar.Submission.Document`

`private` → `SEC.Edgar.Submission.checkDocumentCount`

`private` → `SEC.Edgar.Submission.collect`

`private` → `SEC.Edgar.Submission.parseBlock`

`private` → `SEC.Edgar.Submission.storedDescription`

`private` → `SEC.Edgar.Submission.storedDocumentBlock`

`private` → `SEC.Edgar.Submission.storedDocumentText`

`private` → `SEC.Edgar.Submission.storedDocumentType`

`private` → `SEC.Edgar.Submission.storedFilename`

`private` → `SEC.Edgar.Submission.storedSequence`

## Evidence and limits

Selected cases · `complete-submission slice-exact slice-gap slice-signed-final`

`design/complete-submission/README.md` · 26 fetch and extraction cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --complete-submission`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
