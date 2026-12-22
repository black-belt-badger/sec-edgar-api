# sec-edgar-api

Resolve a ticker, read recent SEC EDGAR filings, or inspect a reported figure with its unit, period, and source. The package builds as a Haskell library.

Use `sec-edgar-api` for the typed contracts and filing data. If your
application also uses the shared operation executor, declare
`sec-edgar-client` alongside it. Before the first Hackage release, use
locally supplied candidate source archives to exercise the pair. The
[candidate checklist](https://github.com/black-belt-badger/sec-edgar-api/issues/7)
and [publication checklist](https://github.com/black-belt-badger/sec-edgar-api/issues/8)
track separate steps.

## Run the five examples offline

From a clean checkout with GHC 9.10.3 and Stack 3.11.1 on your PATH, run the following command at the repository root. Stack uses the pinned snapshot for dependencies. The examples supply HTTP 200 and checked-in responses.

```console
stack --system-ghc --no-install-ghc --lock-file error-on-write repl sec-edgar-api:lib sec-edgar-api:test:spec --ghci-options='-e EdgarData.main'
```

The first example resolves `SBUX` to STARBUCKS CORP, CIK 829224. The next example uses that CIK in `/submissions/CIK0000829224.json` and finds the 10-K filed on November 20, 2024. Its accession is `0000829224-24-000057` and the archive URL identifies `sbux-20240929.htm`.

The same program reads five filings reporting the September 29, 2024 assets balance of 31,339,300,000 USD, discovers tags and units in Company Facts, and reads Starbucks and Chipotle rows in the calendar frame. It joins the Starbucks frame row to the 2025 10-K in Submissions by accession. [Haskell examples](examples/EdgarData.hs) · [Endpoint guide and local responses](examples/responses/README.md)

Read the [user manual](manual/README.md) for the public interface and the
filing retrieval walkthrough.

## Verify a change

Run `runghc ci/Verify.hs` to build and test the library, both source archives,
and the packaged offline examples. See the [contributor workflow](CONTRIBUTING.md)
for prerequisites, the six Linux compiler plans and standalone archive review.

We use AI-assisted software engineering (AI4SE) to help draft and review
changes. Contributors review the diff and run the same offline checks
whether they work directly or with an assistant. The
[contributor workflow](CONTRIBUTING.md#ai-assisted-contributions) explains
how assistants find the shared instructions. An assistant subscription is optional.

[Development changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md) ·
[Security reporting](SECURITY.md) · [MIT licence](LICENSE)
