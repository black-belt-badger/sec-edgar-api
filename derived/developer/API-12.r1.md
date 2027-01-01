# API-12.r1 · `Operations.parseObservation`

When decoding a measurement or an observation, the API shall preserve the Scientific value and measured end, using an instant without a start and a duration with one. Observations shall retain available accession, form, filing date, fiscal year, fiscal period and frame, leaving absent context absent.

**Counterexample** · Rounding decimals or substituting the period end for the filing date.

**Limit** · Period, filing date and the date of observation or retrieval answer different questions. No as-of selection.

## Owner and scope

`lib / src/SEC/Edgar/Operations.hs / parseObservation`

Source `A2 A3` · #67 / 8201869646. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.Measurement`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.measurementPeriod`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.measurementValue`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.Observation`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.observationAccession`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.observationFiledOn`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.observationFiscalPeriod`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.observationFiscalYear`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.observationForm`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.observationFrame`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.observationMeasurement`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.Period`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.Duration`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.Instant`

`private` → `SEC.Edgar.Operations.parseUnits`

`private` → `SEC.Edgar.Operations.parseObservation`

`private` → `SEC.Edgar.Operations.makeMeasurement`

`private` → `SEC.Edgar.Operations.parseMeasurement`

## Evidence and limits

Selected cases · `xbrl concept-units facts-groups frame-shared-date`

`design/xbrl/README.md` · 30 concept, facts and frame cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --xbrl`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
