# Which filing link should I follow?

Start with the filing metadata. The API prepares GETs and interprets supplied responses. Your program owns delivery. For CIK comparison, ticker lookup and XBRL examples, see the [operation guide](../../manual/README.md#choose-an-operation).

## [Choose the primary document or the complete filing](filing-index.md)

A filing displays 0001.txt. Which link is safe to use, and what if the primary name is blank?

## [Extract one sequence without changing the bytes](extraction.md)

If sequences arrive as 7 then 3, does asking for 4 give the fourth block?

## [Look beyond recent filings](history.md)

Can a missing list of older files mean the same thing as an empty list?

## Before replay

Read offline with no tools. To run the example, use the provided source tree with GHC 9.10.3, Stack 3.11.1 and the locked LTS 24.67 dependencies already prepared. The first dependency build may need network access. The replay uses local inputs.

[Offline sequence](../diagrams/replay.md) · [Declarations and evidence](../developer/index.md)

## Find a decision

[API-01.r1](../developer/API-01.r1.md) · `Operations.operationRequest` · When a caller prepares an operation

[API-02.r2](../developer/API-02.r2.md) · `Operations.interpretResponse` · When the caller supplies status and bytes

[API-03.r1](../developer/API-03.r1.md) · `Internal.parseCik` · When a caller supplies CIK text

[API-04.r1](../developer/API-04.r1.md) · `Operations.lookupTicker` · When a caller looks up a symbol in the company_tickers.json table from www.sec.gov/files

[API-05.r1](../developer/API-05.r1.md) · `Operations.prepareSubmissions` · When the caller requests recent filings

[API-06.r1](../developer/API-06.r1.md) · `Internal.parseFilingRows` · When decoding recent or historical columns

[API-07.r1](../developer/API-07.r1.md) · `Operations.prepareSubmissionsIndex` · When decoding the requested issuer's submissions index

[API-08.r1](../developer/API-08.r1.md) · `Operations.prepareHistoricalFile` · When a caller uses one advertised descriptor

[API-09.r2](../developer/API-09.r2.md) · `Internal.archiveUrl` · When decoding the primary field, including an empty string

[API-10.r1](../developer/API-10.r1.md) · `Operations.prepareCompanyConcept` · When decoding Company Concept

[API-11.r1](../developer/API-11.r1.md) · `Operations.prepareCompanyFacts` · When decoding Company Facts

[API-12.r1](../developer/API-12.r1.md) · `Operations.parseObservation` · When decoding a measurement or an observation

[API-13.r1](../developer/API-13.r1.md) · `Operations.prepareFrame` · When a caller selects a frame

[API-14.r1](../developer/API-14.r1.md) · `Operations.prepareFrame` · When a frame is valid

[API-15.r1](../developer/API-15.r1.md) · `Operations.preparePrimaryDocumentIndex` · When explicitly asked to resolve a primary document

[API-16.r1](../developer/API-16.r1.md) · `Operations.prepareCompleteSubmissionIndex` · When explicitly asked for complete text for any filing, even with no primary

[API-17.r1](../developer/API-17.r1.md) · `Operations.prepareCompleteSubmission` · When the validated link is used to fetch complete text

[API-18.r1](../developer/API-18.r1.md) · `Submission.parseSubmission` · When a caller parses supplied bytes against an expected accession

[API-19.r1](../developer/API-19.r1.md) · `Submission.selectDocument` · When a caller selects a numeric sequence in a checked submission

[USE-01](../developer/USE-01.md) · `Caller` · When sending prepared requests

[USE-02](../developer/USE-02.md) · `Caller` · When selecting or joining results

[USE-03](../developer/USE-03.md) · `Caller` · When supplying or reporting a response set

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.0` source preview. Hosting pending.
