# Development changelog

## 0.1.3.1

- Follow the [offline guide](https://github.com/black-belt-badger/sec-edgar-api/blob/d3b4ac78f689ddffc6161d5477669403762bcb33/derived/user/index.md) in `derived/user/index.md` to
  check a filing index, extract a document by sequence and replay a failure
  in the second history file. The [declaration index](https://github.com/black-belt-badger/sec-edgar-api/blob/d3b4ac78f689ddffc6161d5477669403762bcb33/derived/developer/index.md)
  in `derived/developer/index.md` connects public names to tests and limits.
- Clarify when a filing index or complete submission yields `InvalidPayload`.
  Add checks for ambiguous index rows, response status and exact byte counts.
  The public interface and dependency bounds are unchanged.

## 0.1.3.0

- Resolve complete submission text from its filing index and extract original
  document bytes offline by accession and sequence.

## 0.1.2.0

- Correct five verified legacy primary document links and add an explicit
  filing-index lookup for rows displaying `0001.txt`.

- Carry forward the published 0.1.1.0 revision 1 bounds for base, containers,
  time and the test suite’s QuickCheck dependency. LTS 24.67 remains the default.

## 0.1.1.0

- Add `prepareSubmissionsIndex` for recent rows and issuer-checked historical
  file references, and `prepareHistoricalFile` for one such file.
  The [offline example](https://github.com/black-belt-badger/sec-edgar-api/blob/2ee4510682e6856e05dd196f833f462659ada593/examples/SubmissionHistory.hs) reads the two files
  advertised by the recorded issuer. The target accession occurs only in the
  second file. `prepareSubmissions` continues to return recent filings.
- Show how CIKs compare as map or set keys and how to use `renderCik`
  for numeric order.
- Document installation from Hackage and add an offline example for
  same-day filings, amendments and misaligned columns.

## 0.1.0.0

Published on Hackage on 2026-12-23. See the [release checks](https://github.com/black-belt-badger/sec-edgar-api/issues/8).

- Added typed prepared GETs and response interpretation for the SEC ticker
  table, Submissions, Company Concept, Company Facts and Frames.
- Added opaque filing metadata and validated primary-document URLs.
  `documentUrl` yields `Nothing` for an empty primary document.
- Moved HTTPS execution, User-Agent configuration, pacing and
  primary-document retrieval to the separate
  [sec-edgar-client package](https://github.com/black-belt-badger/sec-edgar-client).
- Shipped five offline examples with attributed response excerpts and
  fixture-backed Hspec and QuickCheck coverage. Added a downstream Cabal
  walkthrough for Submissions and an unsuccessful response.
- Adopted MIT with existing attribution and added Cabal metadata,
  dependency bounds and release documentation.
