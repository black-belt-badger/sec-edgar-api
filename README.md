# sec-edgar-api

Prepare HTTPS GETs for SEC EDGAR and interpret the supplied HTTP status and
response bytes in pure Haskell. Resolve a ticker, read recent filings, or
inspect a reported figure and its provenance.

Start with the [offline guide](https://github.com/black-belt-badger/sec-edgar-api/blob/ec6389954aa9868476b79408029d0c29204b9b26/derived/user/index.md) for filing links,
complete text and history. In the source archive, open `derived/user/index.md`.
The [declaration index](https://github.com/black-belt-badger/sec-edgar-api/blob/ec6389954aa9868476b79408029d0c29204b9b26/derived/developer/index.md) in
`derived/developer/index.md` lists public names, tests and limits.

## Install

Once indexed, use [sec-edgar-api 0.1.3.1](https://hackage.haskell.org/package/sec-edgar-api-0.1.3.1)
from Hackage for legacy filing links and complete submissions.

```cabal
build-depends: sec-edgar-api == 0.1.3.1
```

The [complete submission example](https://github.com/black-belt-badger/sec-edgar-api/blob/ec6389954aa9868476b79408029d0c29204b9b26/manual/README.md#complete-submissions-offline)
shows how to prepare a request and extract documents offline. See the
[legacy link guide](https://github.com/black-belt-badger/sec-edgar-api/blob/ec6389954aa9868476b79408029d0c29204b9b26/manual/README.md#legacy-primary-document-links)
for the five verified corrections and explicit filing-index lookup.

Using `Cik` as a map or set key? The [CIK comparison example](https://github.com/black-belt-badger/sec-edgar-api/blob/ec6389954aa9868476b79408029d0c29204b9b26/manual/README.md#compare-ciks-as-keys)
shows why `10` sorts before `2` and how to get numeric order with `renderCik`.

## Try a recorded Submissions response

Build the [standalone Cabal application](https://github.com/black-belt-badger/sec-edgar-api/blob/ec6389954aa9868476b79408029d0c29204b9b26/manual/README.md#run-as-a-downstream-cabal-application) with the files under `examples/` in the source archive.
See `manual/README.md` for the local build and indexed instructions.
The [offline quickstart](https://github.com/black-belt-badger/sec-edgar-api/blob/ec6389954aa9868476b79408029d0c29204b9b26/manual/README.md#interpret-a-recorded-submissions-response)
prepares a GET, finds the 2024 Starbucks 10-K in a
[recorded response](https://github.com/black-belt-badger/sec-edgar-api/blob/ec6389954aa9868476b79408029d0c29204b9b26/examples/responses/README.md#capture-and-excerpt-boundaries)
and handles a simulated HTTP 429. Then
[check filing order](https://github.com/black-belt-badger/sec-edgar-api/blob/ec6389954aa9868476b79408029d0c29204b9b26/manual/README.md#check-filing-order)
with a same-day amendment and see why a short column fails. None of these
commands sends a request to the SEC. For live requests, use the
[sec-edgar-client filing walkthrough](https://github.com/black-belt-badger/sec-edgar-client/blob/536a995ae3acb287ab0a5f6e99bd359463b6a715/manual/read-filing.md#read-the-first-available-8-k).

## Run the five examples offline

Use GHC 9.10.3 and Stack 3.11.1 on `PATH`. From the checkout or unpacked
source archive root, use the locked Stack plan to run all five examples.

```sh
stack --system-ghc --no-install-ghc --lock-file error-on-write repl sec-edgar-api:lib sec-edgar-api:test:spec \
  --ghci-options='-e EdgarData.main'
```

The [operation guide](https://github.com/black-belt-badger/sec-edgar-api/blob/ec6389954aa9868476b79408029d0c29204b9b26/manual/README.md#choose-an-operation) describes what each
example returns. The first run may download build dependencies. The examples
read local files and supply recorded statuses and bodies.

## Contribute

For approval, delegation and review evidence, see the [contributor decision guide](https://github.com/black-belt-badger/sec-edgar-api/blob/ec6389954aa9868476b79408029d0c29204b9b26/.agents/HARNESS.md#human-decisions-and-agent-reviews).

See the [contributor workflow](https://github.com/black-belt-badger/sec-edgar-api/blob/ec6389954aa9868476b79408029d0c29204b9b26/CONTRIBUTING.md) for toolchain setup,
verification and release review. To test unpublished changes,
[compare a Git checkout or candidate](https://github.com/black-belt-badger/sec-edgar-api/blob/ec6389954aa9868476b79408029d0c29204b9b26/CONTRIBUTING.md#compare-a-git-checkout-or-candidate)
with the indexed library.

[Security reporting](https://github.com/black-belt-badger/sec-edgar-api/blob/ec6389954aa9868476b79408029d0c29204b9b26/SECURITY.md) ·
[MIT licence](https://github.com/black-belt-badger/sec-edgar-api/blob/ec6389954aa9868476b79408029d0c29204b9b26/LICENSE)
