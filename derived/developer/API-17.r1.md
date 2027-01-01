# API-17.r1 · `Operations.prepareCompleteSubmission`

When the validated link is used to fetch complete text, the API shall require HTTP 200, exact indexed length after content decoding and a supported header with the same accession in both SEC-DOCUMENT and SEC-HEADER filenames and the accession field, plus a positive public document count. It shall return all supplied bytes unchanged.

**Counterexample** · Accepting a short body or wrong header, or demanding full enumeration at fetch time.

**Limit** · A matching body can still fail API-18 on a later block.

## Owner and scope

`lib / src/SEC/Edgar/Operations.hs / prepareCompleteSubmission`

Source `B2 P` · #67 / 8237205121 / 8237293983. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.prepareCompleteSubmission`

`private` → `SEC.Edgar.Operations.completeResponseSize`

`private` → `SEC.Edgar.Submission.Header.Result`

`private` → `SEC.Edgar.Submission.Header.checkSubmissionHeader`

`private` → `SEC.Edgar.Submission.Header.clean`

`private` → `SEC.Edgar.Submission.Header.field`

`private` → `SEC.Edgar.Submission.Header.linesWithEnds`

`private` → `SEC.Edgar.Submission.Header.positive`

`private` → `SEC.Edgar.Submission.Header.required`

`private` → `SEC.Edgar.Submission.Header.structural`

`private` → `SEC.Edgar.Submission.Header.submissionHeader`

## Evidence and limits

Selected cases · `complete-submission fetch-opaque fetch-short fetch-document fetch-header fetch-accession fetch-count`

`design/complete-submission/README.md` · 26 fetch and extraction cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --complete-submission`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
