# API-02.r2 · `Operations.interpretResponse`

When the caller supplies status and bytes, the API shall return UnsuccessfulStatus outside 200–299 before inspecting bytes. On 2xx it shall apply the selected decoder, returning InvalidJson for malformed JSON and InvalidPayload for rejected data, including bad indexes or complete text.

**Counterexample** · Parsing a 429 body, treating HTML as JSON or admitting a 206 to either complete operation.

**Limit** · Only JSON operations distinguish syntax errors. API-16 and API-17 require 200. Laziness is a runtime check.

## Owner and scope

`lib / src/SEC/Edgar/Operations.hs / interpretResponse`

Source `P` · #67 / 8237205121 / 8237293983. [Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

## Follow the declarations

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.Operation`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.operationRequest`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.interpretResponse`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.OperationError`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.InvalidJson`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.InvalidPayload`

`SEC.Edgar.Operations` → `SEC.Edgar.Operations.UnsuccessfulStatus`

`private` → `SEC.Edgar.Operations.GetTarget`

`private` → `SEC.Edgar.Operations.dataApi`

`private` → `SEC.Edgar.Operations.requestTo`

`private` → `SEC.Edgar.Operations.getTarget`

`private` → `SEC.Edgar.Operations.get`

`private` → `SEC.Edgar.Operations.selectResponse`

`private` → `SEC.Edgar.Operations.segment`

## Evidence and limits

Selected cases · `request-response json/429/malformed json/200/schema primary/206/valid complete-text/206/valid`

`design/request-response/README.md` · 72 request and status cases in a finite model. Check actual bytes with Hspec.

Model replay (checkout only, including the model guide) · `./ci/check-submissions --request-response`

Hspec runtime suite (archive or checkout) · `stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124`

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

[Evidence index](index.md) · [Reader tasks](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
