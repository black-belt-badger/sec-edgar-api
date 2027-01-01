# USE-01 · `Caller`

When sending prepared requests, the caller shall supply accurate organization and monitored contact details, share a Client where used, coordinate traffic across applications and machines under current policy, use bulk archives for broad backfills and handle throttling explicitly.

**Counterexample** · Assuming preparation, printable identity or per-client pacing enforces aggregate compliance.

**Limit** · Caller duty. No compliance check by this library.

## Owner and scope

Caller responsibility outside the library.

Source `C D B3` · #67 / 8201869646 §3 duty / §1 context. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Evidence and limits

Selected cases · `request-response ticker`

`design/request-response/README.md` · 72 request and status cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --request-response`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
