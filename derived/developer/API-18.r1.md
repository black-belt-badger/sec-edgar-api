# API-18.r1 · `Submission.parseSubmission`

When a caller parses supplied bytes against an expected accession, the API shall validate the header and enumerate the supported line-delimited submission, including the optional historical envelope, in source order. It shall require positive unique sequences, nonempty types, matching count and unambiguous DOCUMENT and TEXT boundaries and closing markers, preserve optional filenames and descriptions and return Left on any defect.

**Counterexample** · Sorting by sequence, dropping repeated types or publishing a prefix after nested or truncated input.

**Limit** · No request, arbitrary archive support or signature verification.

## Owner and scope

`lib / src/SEC/Edgar/Submission.hs / parseSubmission`

Source `B2 Study` · #67 / 8237205121 / 8237293983. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Submission` → `SEC.Edgar.Submission.Submission`

`SEC.Edgar.Submission` → `SEC.Edgar.Submission.SubmissionDocument`

`SEC.Edgar.Submission` → `SEC.Edgar.Submission.parseSubmission`

`SEC.Edgar.Submission` → `SEC.Edgar.Submission.submissionAccession`

`SEC.Edgar.Submission` → `SEC.Edgar.Submission.submissionDocuments`

`SEC.Edgar.Submission` → `SEC.Edgar.Submission.sequenceNumber`

`SEC.Edgar.Submission` → `SEC.Edgar.Submission.documentType`

`SEC.Edgar.Submission` → `SEC.Edgar.Submission.filename`

`SEC.Edgar.Submission` → `SEC.Edgar.Submission.description`

`private` → `SEC.Edgar.Submission.Header.Result`

`private` → `SEC.Edgar.Submission.Header.checkSubmissionHeader`

`private` → `SEC.Edgar.Submission.Header.clean`

`private` → `SEC.Edgar.Submission.Header.field`

`private` → `SEC.Edgar.Submission.Header.linesWithEnds`

`private` → `SEC.Edgar.Submission.Header.positive`

`private` → `SEC.Edgar.Submission.Header.required`

`private` → `SEC.Edgar.Submission.Header.structural`

`private` → `SEC.Edgar.Submission.Header.submissionHeader`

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

Selected cases · `complete-submission parse-order parse-count-short parse-duplicate parse-later parse-nested-text`

`design/complete-submission/README.md` · 26 fetch and extraction cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --complete-submission`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
