# Development changelog

These entries describe development before the first Hackage publication.

## 0.1.0.0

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
