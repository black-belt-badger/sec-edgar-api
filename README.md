# sec-edgar-api

**Using this source archive?** Start at [the offline guide](derived/user/index.md)
(`derived/user/index.md`) for filing links, complete text and history. Follow the
[declaration index](derived/developer/index.md) to the owner and limits.
These paths apply to this source preview. The earlier indexed 0.1.3.0 archive
predates the guide. New hosted links await release checks.

Prepare HTTPS GETs for SEC EDGAR and interpret the supplied HTTP status and
response bytes in pure Haskell. Resolve a ticker, read recent filings, or
inspect a reported figure and its provenance.

## Install

Use [sec-edgar-api 0.1.3.0](https://hackage.haskell.org/package/sec-edgar-api-0.1.3.0)
from Hackage for legacy filing links and complete submissions.

```cabal
build-depends: sec-edgar-api == 0.1.3.0
```

The [complete submission example](https://github.com/black-belt-badger/sec-edgar-api/blob/892f15e51620d8788a1ae8442ea205a4f881eb67/manual/README.md#complete-submissions-offline)
shows how to prepare a request and extract documents offline. See the
[legacy link guide](https://github.com/black-belt-badger/sec-edgar-api/blob/892f15e51620d8788a1ae8442ea205a4f881eb67/manual/README.md#legacy-primary-document-links)
for the five verified corrections and explicit filing-index lookup.

Using `Cik` as a map or set key? The [CIK comparison example](https://github.com/black-belt-badger/sec-edgar-api/blob/892f15e51620d8788a1ae8442ea205a4f881eb67/manual/README.md#compare-ciks-as-keys)
shows why `10` sorts before `2` and how to get numeric order with `renderCik`.

## Try a recorded Submissions response

Build the [standalone Cabal application](https://github.com/black-belt-badger/sec-edgar-api/blob/892f15e51620d8788a1ae8442ea205a4f881eb67/manual/README.md#run-as-a-downstream-cabal-application) with the example files in the source archive.
The [offline quickstart](https://github.com/black-belt-badger/sec-edgar-api/blob/892f15e51620d8788a1ae8442ea205a4f881eb67/manual/README.md#interpret-a-recorded-submissions-response)
prepares a GET, finds the 2024 Starbucks 10-K in a
[recorded response](https://github.com/black-belt-badger/sec-edgar-api/blob/32533759d35be130eb291b886a12b94543e6dab2/examples/responses/README.md#capture-and-excerpt-boundaries)
and handles a simulated HTTP 429. Then
[check filing order](https://github.com/black-belt-badger/sec-edgar-api/blob/892f15e51620d8788a1ae8442ea205a4f881eb67/manual/README.md#check-filing-order)
with a same-day amendment and see why a short column fails. None of these
commands sends a request to the SEC. For live requests, use the
[sec-edgar-client filing walkthrough](https://github.com/black-belt-badger/sec-edgar-client/blob/7464fb8366f0f94af82d319667646ec65ef9d1ad/manual/read-filing.md#read-the-first-available-8-k).

## Run the five examples offline

Use GHC 9.10.3 and Stack 3.11.1 on `PATH`. From the checkout or unpacked
source archive root, use the locked Stack plan to run all five examples.

```sh
stack --system-ghc --no-install-ghc --lock-file error-on-write repl sec-edgar-api:lib sec-edgar-api:test:spec \
  --ghci-options='-e EdgarData.main'
```

The [operation guide](https://github.com/black-belt-badger/sec-edgar-api/blob/892f15e51620d8788a1ae8442ea205a4f881eb67/manual/README.md#choose-an-operation) describes what each
example returns. The first run may download build dependencies. The examples
read local files and supply recorded statuses and bodies.

## Contribute

For approval, delegation and review evidence, see the [contributor decision guide](https://github.com/black-belt-badger/sec-edgar-api/blob/892f15e51620d8788a1ae8442ea205a4f881eb67/.agents/HARNESS.md#human-decisions-and-agent-reviews).

See the [contributor workflow](https://github.com/black-belt-badger/sec-edgar-api/blob/892f15e51620d8788a1ae8442ea205a4f881eb67/CONTRIBUTING.md) for toolchain setup,
verification and release review. To test unpublished changes,
[compare a Git checkout or candidate](https://github.com/black-belt-badger/sec-edgar-api/blob/892f15e51620d8788a1ae8442ea205a4f881eb67/CONTRIBUTING.md#compare-a-git-checkout-or-candidate)
with the indexed library.

[Security reporting](https://github.com/black-belt-badger/sec-edgar-api/blob/32533759d35be130eb291b886a12b94543e6dab2/SECURITY.md) ·
[MIT licence](https://github.com/black-belt-badger/sec-edgar-api/blob/32533759d35be130eb291b886a12b94543e6dab2/LICENSE)
