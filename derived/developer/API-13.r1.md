# API-13.r1 · `Operations.prepareFrame`

When a caller selects a frame, the API shall accept CYyyyy, CYyyyyQq and CYyyyyQqI with four ASCII year digits and quarter 1–4, map slash and -per- ratio spellings to the same route and check taxonomy, tag, unit and calendar echoes.

**Counterexample** · Accepting Q5 or ignoring a mismatched unit.

**Limit** · Syntax does not establish data availability.

## Owner and scope

`lib / src/SEC/Edgar/Operations.hs / prepareFrame`

Source `A3` · #67 / 8201869646. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.prepareFrame`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.parseFramePeriod`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.FramePeriod`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.Frame`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.frameReportedCount`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.frameRows`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.frameUnit`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.FrameRow`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.frameAccession`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.frameCik`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.frameEntityName`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.frameMeasurement`

`private` → `SEC.Edgar.Operations.conceptPath`

`private` → `SEC.Edgar.Operations.checkConcept`

`private` → `SEC.Edgar.Operations.checkField`

`private` → `SEC.Edgar.Operations.validFrameCode`

`private` → `SEC.Edgar.Operations.validFrameQuarter`

`private` → `SEC.Edgar.Operations.validFrameSuffix`

`private` → `SEC.Edgar.Operations.validFrameYearAndSuffix`

`private` → `SEC.Edgar.Operations.frameYearDigit`

## Evidence and limits

Selected cases · `xbrl frame-ratio-wire frame-ratio-payload frame-period frame-unit`

`design/xbrl/README.md` · 30 concept, facts and frame cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --xbrl`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
