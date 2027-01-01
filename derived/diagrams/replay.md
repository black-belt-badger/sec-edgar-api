# Offline replay

1. History example → Index decoder · Read the root (`examples/SubmissionHistory.hs`)
2. History example → File decoder · Read 001 (`examples/responses/CIK0000829224-submissions-001.json`)
3. History example → File decoder · Read 002 (`examples/responses/CIK0000829224-submissions-002.json`)

The consumer and decoder run in one process. A printed GET represents a prepared request only. The fixture files supply every response.

[Return to the task](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.0` source preview. Hosting pending.
