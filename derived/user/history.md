# Look beyond recent filings

Can a missing list of older files mean the same thing as an empty list?

[API-05.r1](../developer/API-05.r1.md) · [API-06.r1](../developer/API-06.r1.md) · [API-07.r1](../developer/API-07.r1.md) · [API-08.r1](../developer/API-08.r1.md) · [USE-03](../developer/USE-03.md)

## What to expect

For recent rows alone, use `prepareSubmissions`. For history, `prepareSubmissionsIndex` requires a list. Follow `indexFiles` in order with `prepareHistoricalFile`. Counts and dates do not choose the files. The example prints prepared URLs and reads synthetic history from disk. The target 0000829224-20-000001 occurs only in file 002.

## Reproduce from the archive root

Read offline with no tools. To run the example, use the provided source tree with GHC 9.10.3, Stack 3.11.1 and the locked LTS 24.67 dependencies already prepared. The first dependency build may need network access. The replay uses local inputs.

```sh
stack --system-ghc --no-install-ghc --lock-file error-on-write build sec-edgar-api:lib
stack --system-ghc --no-install-ghc --lock-file error-on-write exec -- \
  ghc --make -i -hide-all-packages -Wall -Werror -package base -package bytestring \
    -package text -package http-client -package http-types -package sec-edgar-api \
    -main-is SubmissionHistory -outputdir .stack-work/history-objects \
    -o .stack-work/history examples/SubmissionHistory.hs
.stack-work/history
```

From `examples/SubmissionHistory.hs` in this archive

```haskell
indexExample :: Cik -> IO SubmissionsIndex
indexExample cik = fixture "submissions-history.json" (prepareSubmissionsIndex cik)

fileExample :: HistoricalFile -> IO [Filing]
fileExample file = fixture (T.unpack (historicalFileName file)) (prepareHistoricalFile file)
```

### Recorded result

Excerpt from the earlier replay at `df97283e0e25f06a1f637f3231eef2ab400b6d1b`.

```text
GET https://data.sec.gov/submissions/CIK0000829224.json
0000829224-25-000114
0000829224-24-000057
GET https://data.sec.gov/submissions/CIK0000829224-submissions-001.json
0000829224-23-000001
GET https://data.sec.gov/submissions/CIK0000829224-submissions-002.json
0000000123-20-000002
0000829224-20-000001
```

## What could change the result?

An omitted list fails the index read while an empty array succeeds. [Replace file 002 in a temporary copy](../../manual/README.md#read-advertised-submissions-files) with `submissions-history-short.json`. The example prints the earlier rows and the GET for 002, then exits with `InvalidPayload` before printing either row from 002. The Client’s `filingHistory` returns the failure without a partial list. The advertised files cannot establish completeness.

Archive inputs include `examples/responses/submissions-history.json`, `examples/responses/CIK0000829224-submissions-001.json`, `examples/responses/CIK0000829224-submissions-002.json`, `examples/responses/submissions-history-short.json`.

The linked model guides and `./ci/check-submissions` require a Git checkout. Use the command above in the archive.

### Example files

The relative links open the extracted files. The versioned online addresses require publication.

[examples/SubmissionHistory.hs](../../examples/SubmissionHistory.hs) · Online source `https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/src/examples/SubmissionHistory.hs`

[examples/responses/submissions-history.json](../../examples/responses/submissions-history.json) · Online source `https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/src/examples/responses/submissions-history.json`

[examples/responses/CIK0000829224-submissions-001.json](../../examples/responses/CIK0000829224-submissions-001.json) · Online source `https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/src/examples/responses/CIK0000829224-submissions-001.json`

[examples/responses/CIK0000829224-submissions-002.json](../../examples/responses/CIK0000829224-submissions-002.json) · Online source `https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/src/examples/responses/CIK0000829224-submissions-002.json`

[examples/responses/submissions-history-short.json](../../examples/responses/submissions-history-short.json) · Online source `https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/src/examples/responses/submissions-history-short.json`

[All tasks](index.md) · [Owner index](../developer/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
