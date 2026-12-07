# Working on sec-edgar-api

Keep the public API small. Follow the [package boundaries](../design/architecture.md) when changing request preparation, response interpretation or filing URL validation. Keep tests close to the public behavior they cover. Use Hspec examples for observable outcomes and QuickCheck for invariants. The tests compile [`EdgarData`](../examples/EdgarData.hs) and supply local response fixtures. Normal verification runs without contacting the SEC.

Read the [README](../README.md) for user entry points and the [contributor workflow](../CONTRIBUTING.md) for verification and delivery. Run `runghc ci/Verify.hs` before proposing a change. Keep credentials, personal account IDs and private run logs outside version control. The repository owns its requirements and acceptance evidence. Portfolio coordination happens in Agora.

Keep user instructions in `manual/`, architecture decisions in `design/`, and agent guidance in `memory/`. Link to the owning document from other entry points. Keep runnable examples in `examples/` and verification tooling in `ci/`.
