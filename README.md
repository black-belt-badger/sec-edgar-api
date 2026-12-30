# sec-edgar-api

Prepare HTTPS GETs for SEC EDGAR and interpret the supplied HTTP status and
response bytes in pure Haskell. Resolve a ticker, read recent filings, or
inspect a reported figure and its provenance.

## Install

For the verified legacy filing links, use the following dependency:

```cabal
build-depends: sec-edgar-api == 0.1.2.0
```

To test the release candidate before publication, include its source archive
in your application's `cabal.project` and select
`build-depends: sec-edgar-api == 0.1.3.0` in its manifest:

```cabal
packages: . ./sec-edgar-api-0.1.3.0.tar.gz
```

The development candidate adds complete submission retrieval and extraction. See the
[legacy link guide](https://github.com/black-belt-badger/sec-edgar-api/blob/469a3664ee79e02a88c6badb8ef0f51effc2441f/manual/README.md#legacy-primary-document-links)
for the five verified corrections and explicit filing-index lookup.

Using `Cik` as a map or set key? The [CIK comparison example](https://github.com/black-belt-badger/sec-edgar-api/blob/865f98aa29a011ef1f07a359fc3a5115aecea6f9/manual/README.md#compare-ciks-as-keys)
shows why `10` sorts before `2` and how to get numeric order with `renderCik`.

## Try a recorded Submissions response

Build the standalone Cabal application described in `manual/README.md` in the source archive.
The [offline quickstart](https://github.com/black-belt-badger/sec-edgar-api/blob/32533759d35be130eb291b886a12b94543e6dab2/manual/README.md#interpret-a-recorded-submissions-response)
prepares a GET, finds the 2024 Starbucks 10-K in a
[recorded response](https://github.com/black-belt-badger/sec-edgar-api/blob/32533759d35be130eb291b886a12b94543e6dab2/examples/responses/README.md#capture-and-excerpt-boundaries)
and handles a simulated HTTP 429. Then
[check filing order](https://github.com/black-belt-badger/sec-edgar-api/blob/32533759d35be130eb291b886a12b94543e6dab2/manual/README.md#check-filing-order)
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

The [operation guide](https://github.com/black-belt-badger/sec-edgar-api/blob/32533759d35be130eb291b886a12b94543e6dab2/manual/README.md#choose-an-operation) describes what each
example returns. The first run may download build dependencies. The examples
read local files and supply recorded statuses and bodies.

## Contribute

See the [contributor workflow](https://github.com/black-belt-badger/sec-edgar-api/blob/32533759d35be130eb291b886a12b94543e6dab2/CONTRIBUTING.md) for toolchain setup,
verification and release review. To test unpublished changes,
[compare a Git checkout or candidate](https://github.com/black-belt-badger/sec-edgar-api/blob/32533759d35be130eb291b886a12b94543e6dab2/CONTRIBUTING.md#compare-a-git-checkout-or-candidate)
with the indexed library.

[Security reporting](https://github.com/black-belt-badger/sec-edgar-api/blob/32533759d35be130eb291b886a12b94543e6dab2/SECURITY.md) ·
[MIT licence](https://github.com/black-belt-badger/sec-edgar-api/blob/32533759d35be130eb291b886a12b94543e6dab2/LICENSE)
