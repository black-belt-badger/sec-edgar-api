# Development changelog

These entries describe development before the first Hackage publication.

## Unreleased

- Moved on-demand filing transport to `SEC.Edgar.Client`. The API retains
  filing metadata, prepared requests and pure response interpretation.
- Adopted MIT with existing attribution and added Cabal metadata,
  dependency bounds and release documentation.

## 0.1.0.0

- Added typed prepared GETs and response interpretation for the SEC ticker
  table, Submissions, Company Concept, Company Facts and Frames.
- Added filing selection and primary-document retrieval with an identifying
  User-Agent and paced requests. An absent primary document yields `Nothing`.
- Shipped five offline examples with attributed response excerpts and
  fixture-backed Hspec and QuickCheck coverage.
