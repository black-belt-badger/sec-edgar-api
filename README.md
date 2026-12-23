# sec-edgar-api

Prepare HTTPS GETs for SEC EDGAR and interpret the supplied HTTP status and
response bytes in pure Haskell. Resolve a ticker, read recent filings, or
inspect a reported figure and its provenance. For live requests, use the
[sec-edgar-client filing walkthrough](https://github.com/black-belt-badger/sec-edgar-client/blob/7464fb8366f0f94af82d319667646ec65ef9d1ad/manual/read-filing.md#read-the-first-available-8-k).

## Try a recorded Submissions response

Start with the [offline quickstart](https://github.com/black-belt-badger/sec-edgar-api/blob/175c0dcaff648eaeb360ad418c8468b15ef1ae82/manual/README.md#interpret-a-recorded-submissions-response)
to prepare a Starbucks request, decode the recorded annual filing and handle
a simulated HTTP 429. Use the same source in a
[separate Cabal application](https://github.com/black-belt-badger/sec-edgar-api/blob/175c0dcaff648eaeb360ad418c8468b15ef1ae82/manual/README.md#run-as-a-downstream-cabal-application).
The source archive ships the manual, application and
[attributed fixtures](https://github.com/black-belt-badger/sec-edgar-api/blob/175c0dcaff648eaeb360ad418c8468b15ef1ae82/examples/responses/README.md).

## Run the five examples offline

Use GHC 9.10.3 and Stack 3.11.1 on `PATH`. From the checkout or unpacked
source archive root, use the locked Stack plan to run all five examples.

```sh
stack --system-ghc --no-install-ghc --lock-file error-on-write repl sec-edgar-api:lib sec-edgar-api:test:spec \
  --ghci-options='-e EdgarData.main'
```

The [operation guide](https://github.com/black-belt-badger/sec-edgar-api/blob/175c0dcaff648eaeb360ad418c8468b15ef1ae82/manual/README.md#choose-an-operation) describes what each
example returns. The first run may download build dependencies. The examples
read local files and supply recorded statuses and bodies.

## Install

Build from a [public Git checkout](https://github.com/black-belt-badger/sec-edgar-api/blob/175c0dcaff648eaeb360ad418c8468b15ef1ae82/CONTRIBUTING.md#reproduce-the-linux-matrix)
or an unpacked candidate archive today. To use the library in a Cabal
application, declare `sec-edgar-api == 0.1.0.0` and add the checkout or
unpacked source to the project as shown in the
[downstream example](https://github.com/black-belt-badger/sec-edgar-api/blob/175c0dcaff648eaeb360ad418c8468b15ef1ae82/manual/README.md#run-as-a-downstream-cabal-application).
After the planned first release is indexed on Hackage, Cabal can resolve
the same dependency from the public index.

## Contribute

See the [contributor workflow](https://github.com/black-belt-badger/sec-edgar-api/blob/175c0dcaff648eaeb360ad418c8468b15ef1ae82/CONTRIBUTING.md) for toolchain setup,
verification, archive review and the approval steps for the first release.

[Development changelog](https://github.com/black-belt-badger/sec-edgar-api/blob/175c0dcaff648eaeb360ad418c8468b15ef1ae82/CHANGELOG.md) · [Security reporting](https://github.com/black-belt-badger/sec-edgar-api/blob/175c0dcaff648eaeb360ad418c8468b15ef1ae82/SECURITY.md) ·
[MIT licence](https://github.com/black-belt-badger/sec-edgar-api/blob/175c0dcaff648eaeb360ad418c8468b15ef1ae82/LICENSE)
