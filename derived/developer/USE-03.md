# USE-03 · `Caller`

When supplying or reporting a response set, the caller shall match requests and responses, keep evidence for completeness or availability claims, distinguish filtered emptiness from failure, consult the filing index on missing or failed primary links and identify separate, extracted and transformed bytes.

**Counterexample** · Inferring provenance from a successful decode or silently substituting another document.

**Limit** · Caller duty. The API cannot authenticate the source.

## Owner and scope

Caller responsibility outside the library.

Source `A1 B2` · #67 / 8201869646 §3 duty / §1 context. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Evidence and limits

Selected cases · `submissions-history echo-absent/historical`

`design/submissions/README.md` · 33 file cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --submissions-history`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
