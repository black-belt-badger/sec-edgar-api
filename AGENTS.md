# Working on sec-edgar-api

This is a Haskell library for reading public SEC filings. Keep the public API small. Source selection and on-demand HTTP access belong here. Product-specific analysis belongs with consumers. The tests compile examples/ReadFiling.hs and inject a synthetic transport. A normal test run must work without contacting the SEC.

Read the [README](README.md) for user entry points and [workflow](WORKFLOW.md) for task delivery. Build and verify with `stack --system-ghc --no-install-ghc --lock-file error-on-write test --ghc-options=-Werror`. Keep tests close to the public behavior they cover. Use Hspec examples for observable outcomes and QuickCheck for invariants.

Keep credentials, personal account IDs and private run logs outside version control. The repository owns its requirements and acceptance evidence. Portfolio coordination happens in Agora.
