# Working on sec-edgar-api

This is a Haskell library for reading public SEC filings. Keep the public API small. Request preparation, response interpretation and filing URL validation belong here. The client library owns HTTP access. Product-specific analysis belongs with consumers. The tests compile examples/EdgarData.hs and supply local response fixtures. A normal test run must work without contacting the SEC.

Read the [README](README.md) for user entry points and [workflow](WORKFLOW.md) for task delivery. Build and verify with `runghc scripts/Verify.hs`. Keep tests close to the public behavior they cover. Use Hspec examples for observable outcomes and QuickCheck for invariants.

Keep credentials, personal account IDs and private run logs outside version control. The repository owns its requirements and acceptance evidence. Portfolio coordination happens in Agora.
