# API-10.r1 · `Operations.prepareCompanyConcept`

When decoding Company Concept, the API shall check the issuer and case-sensitive taxonomy and tag and retain separate units with all observations in array order.

**Counterexample** · Folding a mismatched tag, converting units or choosing the latest observation.

**Limit** · The caller chooses among amendments.

## Owner and scope

`lib / src/SEC/Edgar/Operations.hs / prepareCompanyConcept`

Source `A2` · #67 / 8201869646. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.prepareCompanyConcept`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.Concept`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.prepareCompanyFacts`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.CompanyFacts`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.UnitObservations`

`private` → `SEC.Edgar.Operations.cikPath`

`private` → `SEC.Edgar.Operations.conceptPath`

`private` → `SEC.Edgar.Operations.checkConcept`

`private` → `SEC.Edgar.Operations.checkField`

`private` → `SEC.Edgar.Operations.parseUnits`

`private` → `SEC.Edgar.Operations.parseObservation`

## Evidence and limits

Selected cases · `xbrl concept-units concept-tag concept-taxonomy`

`design/xbrl/README.md` · 30 concept, facts and frame cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --xbrl`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
