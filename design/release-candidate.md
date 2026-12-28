# EDGAR 0.1.0.0 paired release preparation

This is a historical record from 2026-12-23. The replacements for issues
#26 and #27 have a separate
[paired review receipt](review-26-27.md) and [manifest](review-26-27.json).
At that review the Client and coordinated release were on **HOLD** pending
[Client #21](https://github.com/black-belt-badger/sec-edgar-client/issues/21).
Later that day, [API #8](https://github.com/black-belt-badger/sec-edgar-api/issues/8)
confirmed publication of [sec-edgar-api 0.1.0.0](https://hackage.haskell.org/package/sec-edgar-api-0.1.0.0).

The original candidate preparation record follows.

[API #20](https://github.com/black-belt-badger/sec-edgar-api/issues/20),
[API #7](https://github.com/black-belt-badger/sec-edgar-api/issues/7) and
[Client #4](https://github.com/black-belt-badger/sec-edgar-client/issues/4)
share the same archive and downstream evidence.

| Package | Source revision | Native-linked review branch |
| --- | --- | --- |
| API | `3c4dec435b14e4d15c1a3ed2d964ee5bb1129863` | `issue-7-release-candidate` |
| Client | `6566e123e1da09029a7bc4c5b75e43cc9c58df64` | `issue-4-release-candidate` |

Both checkouts are under `/home/marek/Projects/black-belt-badger/repos`.
API #20's `issue-20-paired-release-verification` carries the initial API
input and dependency corrections. API #7 includes that commit and the
final API documentation corrections. This record sits outside the source
distribution, so its commit is separate from the archived package inputs.

The retained [local release run](/var/tmp/9rove-marek/edgar-paired-release/run.D3si27/final) contains the
[shared receipt](/var/tmp/9rove-marek/edgar-paired-release/run.D3si27/final/RECEIPT.md), the
[machine-readable manifest](/var/tmp/9rove-marek/edgar-paired-release/run.D3si27/final/manifest.json), both exact source
and Haddock archives, plans, verification logs and the downstream replay.
The Hackage source candidates are the Cabal artifacts under
`artifacts/source/`. Review the two source archives and both docs bundles
against both owning checkouts. The Stack alternatives under
`artifacts/stack/` serve the source-inventory comparison.

The archive-tooling baselines remain recorded in
[archive-integrity.md](archive-integrity.md). After integration, the three
issues should point to the same shared receipt and identify the candidate
hashes. The hosted candidate upload, download and rendering checks require
candidate approval. API publication is [#8](https://github.com/black-belt-badger/sec-edgar-api/issues/8).
Client publication and the indexed consumer are
[Client #5](https://github.com/black-belt-badger/sec-edgar-client/issues/5).
