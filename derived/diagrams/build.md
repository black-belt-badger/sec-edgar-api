# Selected profile dependencies

1. edgar-data → sec-edgar-api · version 0.1.3.1 (`exe:edgar-data depends on sec-edgar-api-0.1.3.1-inplace`)
2. sec-edgar-api → aeson · version 2.3.3.0 (`lib depends on aeson-2.3.3.0-45893609af7dc76f4b2f9db4c8c39569876b4eac0ac87d51e380a55b82ba7048`)
3. sec-edgar-api → tagsoup · version 0.14.8 (`lib depends on tagsoup-0.14.8-d47d7bc21d055442fa12401568b2bddf5291b7c7682c4cd77de2feefff2865f6`)

Source · `sec-edgar-api-0.1.3.1` profile plan SHA-256 `c30ee42e941e2f2d60add824f5aba33dbc6354c3067361828c3ff59ec78d4423`. Arrows point from the consumer to a direct dependency. These are build units. They establish no runtime service boundary.

[Return to the task](../user/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
