# API-03.r1 · `Internal.parseCik`

When a caller supplies CIK text, the API shall accept exactly one to ten ASCII digits representing a positive value, discard leading zeros, render ten digits and order the unpadded digits lexically.

**Counterexample** · Accepting zero or sorting 2 before 10.

**Limit** · FilingsSpec checks lexical Ord separately. The route convention specifies padding only.

## Owner and scope

`lib / src/SEC/Edgar/Internal.hs / parseCik`

Source `A1 B1` · #67 / 8201869646. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar` → `SEC.Edgar.Internal.Cik`

`SEC.Edgar` → `SEC.Edgar.Internal.parseCik`

`SEC.Edgar` → `SEC.Edgar.Internal.renderCik`

`private` → `SEC.Edgar.Internal.allCikAsciiDigits`

`private` → `SEC.Edgar.Internal.cikAsciiDigits`

`private` → `SEC.Edgar.Internal.cikPaddingSpec`

`private` → `SEC.Edgar.Internal.numericCikInRange`

`private` → `SEC.Edgar.Internal.padCikDigits`

`private` → `SEC.Edgar.Internal.parseCikDigits`

`private` → `SEC.Edgar.Internal.parseNumericCik`

`private` → `SEC.Edgar.Internal.prependCikZeros`

`private` → `SEC.Edgar.Internal.stripCikZeros`

## Evidence and limits

Selected cases · `cik-ticker two two-padded non-ascii-digit zero`

`design/cik-ticker/README.md` · 30 identity cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --cik-ticker`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
