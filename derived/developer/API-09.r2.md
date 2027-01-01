# API-09.r2 · `Internal.archiveUrl`

When decoding the primary field, including an empty string, the API shall validate the 10–2–6 ASCII digit accession even for an empty name, return Nothing for that empty name and reject unsafe segments. For safe paths it shall use the unpadded requested CIK and dashless accession, except for the five recorded issuer, accession and form matches for literal 0001.txt where it shall use the recorded owner and prefixed name.

**Counterexample** · Dropping blank rows, forcing owner 829224 for 0000017283-01-000271 or prefixing every short name.

**Limit** · The subject can differ from owner 17283. No date cutoff, I/O or availability promise.

## Owner and scope

`lib / src/SEC/Edgar/Internal.hs / archiveUrl`

Source `A1 B2` · #67 / 8237205121 / 8237293983. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar` → `SEC.Edgar.documentUrl`

`private` → `SEC.Edgar.Internal.digit`

`private` → `SEC.Edgar.Internal.documentUrl`

`private` → `SEC.Edgar.Internal.archiveUrl`

`private` → `SEC.Edgar.Internal.verifiedDocumentUrl`

`private` → `SEC.Edgar.Internal.archiveDirectory`

`private` → `SEC.Edgar.Internal.filingIssuer`

`private` → `SEC.Edgar.Internal.legacyIndexPath`

`private` → `SEC.Edgar.Internal.withDocumentUrl`

## Evidence and limits

Selected cases · `document-index blank nested ownership ownership-form invalid-segment`

`design/document-index/README.md` · 57 path and index cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --document-index`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
