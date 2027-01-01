# USE-02 · `Caller`

When selecting or joining results, the caller shall retain the CIK, accession, unit, measured period and filing date needed for the question and decide how to treat amendments, duplicates, delays and missing data.

**Counterexample** · Inferring an as-of answer from the first row or joining on a date alone.

**Limit** · Caller duty. The example's selection is local.

## Owner and scope

Caller responsibility outside the library.

Source `A1 A2 A3 B1` · #67 / 8201869646 §3 duty / §1 context. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Evidence and limits

Selected cases · `xbrl frame-shared-date`

`design/xbrl/README.md` · 30 concept, facts and frame cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --xbrl`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
