# Review sec-edgar-api-0.1.3.1

[Reader tasks](../user/index.md) · [Replay and boundaries](../diagrams/replay.md) · [Build dependencies](../diagrams/build.md)

[Approved library decisions](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983) dated 30 December 2026. See the source key in the checkout guide at `design/requirements/README.md`. USE entries describe caller duties.

Selected refinements and finite replays leave parsing and byte handling to runtime checks. Individual document size is unresolved. No live availability follows.

The [manifest](../manifest.json) records input and output digests. Check the [requirements](../../design/requirements/requirements.tsv) against the original decisions before revising them.

## Decisions

[API-01.r1](API-01.r1.md) · [API-02.r2](API-02.r2.md) · [API-03.r1](API-03.r1.md) · [API-04.r1](API-04.r1.md) · [API-05.r1](API-05.r1.md) · [API-06.r1](API-06.r1.md) · [API-07.r1](API-07.r1.md) · [API-08.r1](API-08.r1.md) · [API-09.r2](API-09.r2.md) · [API-10.r1](API-10.r1.md) · [API-11.r1](API-11.r1.md) · [API-12.r1](API-12.r1.md) · [API-13.r1](API-13.r1.md) · [API-14.r1](API-14.r1.md) · [API-15.r1](API-15.r1.md) · [API-16.r1](API-16.r1.md) · [API-17.r1](API-17.r1.md) · [API-18.r1](API-18.r1.md) · [API-19.r1](API-19.r1.md) · [USE-01](USE-01.md) · [USE-02](USE-02.md) · [USE-03](USE-03.md)

## Public declarations

Each route names the module that exposes the declaration. The next column names its definition. Haddock links are online only. Test these destinations against this build before publication.

Route | Definition | Decisions | Haddock
--- | --- | --- | ---
`SEC.Edgar` | `SEC.Edgar.accession` | [API-05.r1](API-05.r1.md) · [API-06.r1](API-06.r1.md) · [API-08.r1](API-08.r1.md) | [v:accession](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar.html#v:accession)
`SEC.Edgar` | `SEC.Edgar.documentUrl` | [API-09.r2](API-09.r2.md) · [API-15.r1](API-15.r1.md) | [v:documentUrl](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar.html#v:documentUrl)
`SEC.Edgar` | `SEC.Edgar.filedOn` | [API-05.r1](API-05.r1.md) · [API-06.r1](API-06.r1.md) · [API-08.r1](API-08.r1.md) | [v:filedOn](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar.html#v:filedOn)
`SEC.Edgar` | `SEC.Edgar.form` | [API-05.r1](API-05.r1.md) · [API-06.r1](API-06.r1.md) · [API-08.r1](API-08.r1.md) | [v:form](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar.html#v:form)
`SEC.Edgar` | `SEC.Edgar.Internal.parseCik` | [API-03.r1](API-03.r1.md) | [v:parseCik](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar.html#v:parseCik)
`SEC.Edgar` | `SEC.Edgar.Internal.renderCik` | [API-03.r1](API-03.r1.md) | [v:renderCik](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar.html#v:renderCik)
`SEC.Edgar` | `SEC.Edgar.Internal.Cik` | [API-03.r1](API-03.r1.md) | [t:Cik](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar.html#t:Cik)
`SEC.Edgar` | `SEC.Edgar.Internal.Filing` | [API-05.r1](API-05.r1.md) · [API-06.r1](API-06.r1.md) · [API-08.r1](API-08.r1.md) | [t:Filing](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar.html#t:Filing)
`SEC.Edgar.Submission` | `SEC.Edgar.Submission.description` | [API-18.r1](API-18.r1.md) | [v:description](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Submission.html#v:description)
`SEC.Edgar.Submission` | `SEC.Edgar.Submission.documentBlock` | [API-19.r1](API-19.r1.md) | [v:documentBlock](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Submission.html#v:documentBlock)
`SEC.Edgar.Submission` | `SEC.Edgar.Submission.documentText` | [API-19.r1](API-19.r1.md) | [v:documentText](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Submission.html#v:documentText)
`SEC.Edgar.Submission` | `SEC.Edgar.Submission.documentType` | [API-18.r1](API-18.r1.md) | [v:documentType](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Submission.html#v:documentType)
`SEC.Edgar.Submission` | `SEC.Edgar.Submission.filename` | [API-18.r1](API-18.r1.md) | [v:filename](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Submission.html#v:filename)
`SEC.Edgar.Submission` | `SEC.Edgar.Submission.parseSubmission` | [API-18.r1](API-18.r1.md) | [v:parseSubmission](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Submission.html#v:parseSubmission)
`SEC.Edgar.Submission` | `SEC.Edgar.Submission.selectDocument` | [API-19.r1](API-19.r1.md) | [v:selectDocument](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Submission.html#v:selectDocument)
`SEC.Edgar.Submission` | `SEC.Edgar.Submission.sequenceNumber` | [API-18.r1](API-18.r1.md) | [v:sequenceNumber](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Submission.html#v:sequenceNumber)
`SEC.Edgar.Submission` | `SEC.Edgar.Submission.submissionAccession` | [API-18.r1](API-18.r1.md) | [v:submissionAccession](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Submission.html#v:submissionAccession)
`SEC.Edgar.Submission` | `SEC.Edgar.Submission.submissionDocuments` | [API-18.r1](API-18.r1.md) | [v:submissionDocuments](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Submission.html#v:submissionDocuments)
`SEC.Edgar.Submission` | `SEC.Edgar.Submission.Submission` | [API-18.r1](API-18.r1.md) | [t:Submission](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Submission.html#t:Submission)
`SEC.Edgar.Submission` | `SEC.Edgar.Submission.SubmissionDocument` | [API-18.r1](API-18.r1.md) | [t:SubmissionDocument](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Submission.html#t:SubmissionDocument)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.completeSubmissionUrl` | [API-16.r1](API-16.r1.md) | [v:completeSubmissionUrl](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:completeSubmissionUrl)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.historicalFileName` | [API-07.r1](API-07.r1.md) · [API-08.r1](API-08.r1.md) | [v:historicalFileName](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:historicalFileName)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.interpretResponse` | [API-01.r1](API-01.r1.md) · [API-02.r2](API-02.r2.md) | [v:interpretResponse](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:interpretResponse)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.lookupTicker` | [API-04.r1](API-04.r1.md) | [v:lookupTicker](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:lookupTicker)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.operationRequest` | [API-01.r1](API-01.r1.md) · [API-02.r2](API-02.r2.md) | [v:operationRequest](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:operationRequest)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.parseFramePeriod` | [API-13.r1](API-13.r1.md) · [API-14.r1](API-14.r1.md) | [v:parseFramePeriod](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:parseFramePeriod)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.prepareCompanyConcept` | [API-10.r1](API-10.r1.md) · [API-11.r1](API-11.r1.md) | [v:prepareCompanyConcept](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:prepareCompanyConcept)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.prepareCompanyFacts` | [API-10.r1](API-10.r1.md) · [API-11.r1](API-11.r1.md) | [v:prepareCompanyFacts](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:prepareCompanyFacts)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.prepareCompleteSubmission` | [API-17.r1](API-17.r1.md) | [v:prepareCompleteSubmission](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:prepareCompleteSubmission)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.prepareCompleteSubmissionIndex` | [API-16.r1](API-16.r1.md) | [v:prepareCompleteSubmissionIndex](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:prepareCompleteSubmissionIndex)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.prepareFrame` | [API-13.r1](API-13.r1.md) · [API-14.r1](API-14.r1.md) | [v:prepareFrame](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:prepareFrame)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.prepareHistoricalFile` | [API-07.r1](API-07.r1.md) · [API-08.r1](API-08.r1.md) | [v:prepareHistoricalFile](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:prepareHistoricalFile)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.preparePrimaryDocumentIndex` | [API-15.r1](API-15.r1.md) | [v:preparePrimaryDocumentIndex](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:preparePrimaryDocumentIndex)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.prepareSubmissions` | [API-05.r1](API-05.r1.md) · [API-06.r1](API-06.r1.md) | [v:prepareSubmissions](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:prepareSubmissions)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.prepareSubmissionsIndex` | [API-07.r1](API-07.r1.md) · [API-08.r1](API-08.r1.md) | [v:prepareSubmissionsIndex](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:prepareSubmissionsIndex)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.prepareTickerTable` | [API-04.r1](API-04.r1.md) | [v:prepareTickerTable](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:prepareTickerTable)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.CompanyFacts` | [API-10.r1](API-10.r1.md) · [API-11.r1](API-11.r1.md) | [t:CompanyFacts](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:CompanyFacts)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.CompleteSubmissionLink` | [API-16.r1](API-16.r1.md) | [t:CompleteSubmissionLink](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:CompleteSubmissionLink)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.Concept` | [API-10.r1](API-10.r1.md) · [API-11.r1](API-11.r1.md) | [t:Concept](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:Concept)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.Concept` | [API-10.r1](API-10.r1.md) · [API-11.r1](API-11.r1.md) | [v:Concept](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:Concept)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.Frame` | [API-13.r1](API-13.r1.md) · [API-14.r1](API-14.r1.md) | [t:Frame](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:Frame)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.Frame` | [API-13.r1](API-13.r1.md) · [API-14.r1](API-14.r1.md) | [v:Frame](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:Frame)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.frameReportedCount` | [API-13.r1](API-13.r1.md) · [API-14.r1](API-14.r1.md) | [v:frameReportedCount](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:frameReportedCount)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.frameRows` | [API-13.r1](API-13.r1.md) · [API-14.r1](API-14.r1.md) | [v:frameRows](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:frameRows)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.frameUnit` | [API-13.r1](API-13.r1.md) · [API-14.r1](API-14.r1.md) | [v:frameUnit](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:frameUnit)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.FramePeriod` | [API-13.r1](API-13.r1.md) · [API-14.r1](API-14.r1.md) | [t:FramePeriod](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:FramePeriod)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.FrameRow` | [API-13.r1](API-13.r1.md) · [API-14.r1](API-14.r1.md) | [t:FrameRow](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:FrameRow)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.FrameRow` | [API-13.r1](API-13.r1.md) · [API-14.r1](API-14.r1.md) | [v:FrameRow](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:FrameRow)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.frameAccession` | [API-13.r1](API-13.r1.md) · [API-14.r1](API-14.r1.md) | [v:frameAccession](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:frameAccession)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.frameCik` | [API-13.r1](API-13.r1.md) · [API-14.r1](API-14.r1.md) | [v:frameCik](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:frameCik)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.frameEntityName` | [API-13.r1](API-13.r1.md) · [API-14.r1](API-14.r1.md) | [v:frameEntityName](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:frameEntityName)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.frameMeasurement` | [API-13.r1](API-13.r1.md) · [API-14.r1](API-14.r1.md) | [v:frameMeasurement](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:frameMeasurement)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.HistoricalFile` | [API-07.r1](API-07.r1.md) · [API-08.r1](API-08.r1.md) | [t:HistoricalFile](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:HistoricalFile)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.Issuer` | [API-04.r1](API-04.r1.md) | [t:Issuer](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:Issuer)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.Issuer` | [API-04.r1](API-04.r1.md) | [v:Issuer](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:Issuer)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.issuerCik` | [API-04.r1](API-04.r1.md) | [v:issuerCik](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:issuerCik)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.issuerTicker` | [API-04.r1](API-04.r1.md) | [v:issuerTicker](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:issuerTicker)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.issuerTitle` | [API-04.r1](API-04.r1.md) | [v:issuerTitle](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:issuerTitle)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.Measurement` | [API-12.r1](API-12.r1.md) | [t:Measurement](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:Measurement)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.Measurement` | [API-12.r1](API-12.r1.md) | [v:Measurement](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:Measurement)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.measurementPeriod` | [API-12.r1](API-12.r1.md) | [v:measurementPeriod](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:measurementPeriod)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.measurementValue` | [API-12.r1](API-12.r1.md) | [v:measurementValue](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:measurementValue)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.Observation` | [API-12.r1](API-12.r1.md) | [t:Observation](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:Observation)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.Observation` | [API-12.r1](API-12.r1.md) | [v:Observation](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:Observation)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.observationAccession` | [API-12.r1](API-12.r1.md) | [v:observationAccession](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:observationAccession)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.observationFiledOn` | [API-12.r1](API-12.r1.md) | [v:observationFiledOn](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:observationFiledOn)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.observationFiscalPeriod` | [API-12.r1](API-12.r1.md) | [v:observationFiscalPeriod](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:observationFiscalPeriod)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.observationFiscalYear` | [API-12.r1](API-12.r1.md) | [v:observationFiscalYear](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:observationFiscalYear)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.observationForm` | [API-12.r1](API-12.r1.md) | [v:observationForm](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:observationForm)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.observationFrame` | [API-12.r1](API-12.r1.md) | [v:observationFrame](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:observationFrame)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.observationMeasurement` | [API-12.r1](API-12.r1.md) | [v:observationMeasurement](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:observationMeasurement)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.Operation` | [API-01.r1](API-01.r1.md) · [API-02.r2](API-02.r2.md) | [t:Operation](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:Operation)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.OperationError` | [API-01.r1](API-01.r1.md) · [API-02.r2](API-02.r2.md) | [t:OperationError](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:OperationError)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.InvalidJson` | [API-01.r1](API-01.r1.md) · [API-02.r2](API-02.r2.md) | [v:InvalidJson](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:InvalidJson)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.InvalidPayload` | [API-01.r1](API-01.r1.md) · [API-02.r2](API-02.r2.md) | [v:InvalidPayload](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:InvalidPayload)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.UnsuccessfulStatus` | [API-01.r1](API-01.r1.md) · [API-02.r2](API-02.r2.md) | [v:UnsuccessfulStatus](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:UnsuccessfulStatus)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.Period` | [API-12.r1](API-12.r1.md) | [t:Period](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:Period)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.Duration` | [API-12.r1](API-12.r1.md) | [v:Duration](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:Duration)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.Instant` | [API-12.r1](API-12.r1.md) | [v:Instant](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:Instant)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.SubmissionsIndex` | [API-07.r1](API-07.r1.md) · [API-08.r1](API-08.r1.md) | [t:SubmissionsIndex](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:SubmissionsIndex)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.indexFiles` | [API-07.r1](API-07.r1.md) · [API-08.r1](API-08.r1.md) | [v:indexFiles](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:indexFiles)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.indexRecent` | [API-07.r1](API-07.r1.md) · [API-08.r1](API-08.r1.md) | [v:indexRecent](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:indexRecent)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.TickerMatch` | [API-04.r1](API-04.r1.md) | [t:TickerMatch](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:TickerMatch)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.AmbiguousMatch` | [API-04.r1](API-04.r1.md) | [v:AmbiguousMatch](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:AmbiguousMatch)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.NoMatch` | [API-04.r1](API-04.r1.md) | [v:NoMatch](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:NoMatch)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.UniqueMatch` | [API-04.r1](API-04.r1.md) | [v:UniqueMatch](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#v:UniqueMatch)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.TickerTable` | [API-04.r1](API-04.r1.md) | [t:TickerTable](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:TickerTable)
`SEC.Edgar.Operations` | `SEC.Edgar.Operations.UnitObservations` | [API-10.r1](API-10.r1.md) · [API-11.r1](API-11.r1.md) | [t:UnitObservations](https://hackage-content.haskell.org/package/sec-edgar-api-0.1.3.1/docs/SEC-Edgar-Operations.html#t:UnitObservations)

## Historical evidence

EARS checkpoint `8f5d635b7ea6fe9c76994858077969ac4c7f38f1`. Earlier offline run `df97283e0e25f06a1f637f3231eef2ab400b6d1b` on 2027-01-01. Earlier profile plan SHA-256 `3f2c74598bd821a4a2e5f696d4608d56aad235a20165dfd1325360223667beb6`. GHC 9.10.3, LTS 24.67, Stack 3.11.1, cabal-install 3.16.1.0, Hpack 0.39.6, Liquid Haskell 0.9.10.1.2, Z3 4.13.3, Java 21 and Quint 0.35.1.

The alignment replay compared 17,838 inputs and caught a row swap. The earlier checkout and archive suites passed 333 examples each. Historical README replay covers 11 links and eight anchors only.

These observations describe the stated inputs. Changed archives, new documentation and hosted access need separate checks. A zero constraint count shows activation only.

**request-response** · `design/request-response/README.md` · 72 request and status cases in a finite model. Check actual bytes with Hspec.

**cik-ticker** · `design/cik-ticker/README.md` · 30 identity cases in a finite model. Check actual bytes with Hspec.

**submissions-history** · `design/submissions/README.md` · 33 file cases in a finite model. Check actual bytes with Hspec.

**xbrl** · `design/xbrl/README.md` · 30 concept, facts and frame cases in a finite model. Check actual bytes with Hspec.

**document-index** · `design/document-index/README.md` · 57 path and index cases in a finite model. Check actual bytes with Hspec.

**complete-submission** · `design/complete-submission/README.md` · 26 fetch and extraction cases in a finite model. Check actual bytes with Hspec.

## Check the evidence in a checkout

Read `design/requirements/README.md` for source keys and `ci/liquid/README.md` for proof assumptions. Prepare locked tools separately. Pass the clean revision as `EXPECTED_SHA` before replay.

```sh
ci/check-liquid --prepare
./ci/check-submissions
./ci/check-submissions --request-response
./ci/check-submissions --cik-ticker
./ci/check-submissions --submissions-history
./ci/check-submissions --xbrl
./ci/check-submissions --document-index
./ci/check-submissions --complete-submission
runghc ci/Verify.hs
bash ci/haddock/published/replay.sh
ci/check-liquid
```

## Declarations and contexts

The constraint counts below come from `df97283e0e25f06a1f637f3231eef2ab400b6d1b`. See [BBB #167](https://github.com/black-belt-badger/black-belt-badger/issues/167) for release checks.

The checkout records `design/evidence/declarations.tsv` and `design/evidence/cases.tsv` list 500 declaration records and 248 group and case pairs. The branch ledger has 89 events. Check module membership separately in each invocation.

Invocation | Module | Source | In archive | Constraints
--- | --- | --- | --- | ---
`lib` | `SEC.Edgar.Internal` | `src/SEC/Edgar/Internal.hs` | shipped | 86
`lib` | `SEC.Edgar` | `src/SEC/Edgar.hs` | shipped | 0
`lib` | `SEC.Edgar.DocumentIndex` | `src/SEC/Edgar/DocumentIndex.hs` | shipped | 8
`lib` | `SEC.Edgar.Submission.Header` | `src/SEC/Edgar/Submission/Header.hs` | shipped | 0
`lib` | `SEC.Edgar.Submission` | `src/SEC/Edgar/Submission.hs` | shipped | 814
`lib` | `SEC.Edgar.Operations` | `src/SEC/Edgar/Operations.hs` | shipped | 29377
`test:spec` | `EdgarData` | `examples/EdgarData.hs` | shipped | 0
`test:spec` | `SubmissionHistory` | `examples/SubmissionHistory.hs` | shipped | 0
`test:spec` | `DocumentIndexSpec` | `test/DocumentIndexSpec.hs` | shipped | 0
`test:spec` | `FilingAlignmentSpec` | `test/FilingAlignmentSpec.hs` | shipped | 0
`test:spec` | `FilingsSpec` | `test/FilingsSpec.hs` | shipped | 0
`test:spec` | `OperationsSpec` | `test/OperationsSpec.hs` | shipped | 0
`test:spec` | `SubmissionSpec` | `test/SubmissionSpec.hs` | shipped | 0
`test:spec` | `Main` | `test/Spec.hs` | shipped | 0
`exe:edgar-data` | `EdgarData` | `examples/EdgarData.hs` | shipped | 0
`exe:check-submissions` | `Main` | `ci/submissions/app/Main.hs` | checkout | 0
`consumer-data` | `EdgarData` | `examples/EdgarData.hs` | shipped | 0
`consumer-history` | `SubmissionHistory` | `examples/SubmissionHistory.hs` | shipped | 0
`manual-history` | `SubmissionHistory` | `examples/SubmissionHistory.hs` | shipped | 0
`replay-model` | `Main` | `design/submissions/Replay.hs` | checkout | 0
`replay-bytes` | `SEC.Edgar.Submission.Header` | `src/SEC/Edgar/Submission/Header.hs` | shipped | 0
`replay-bytes` | `SEC.Edgar.Submission` | `src/SEC/Edgar/Submission.hs` | shipped | 814
`replay-bytes` | `Main` | `examples/submission/ReplaySubmission.hs` | shipped | 0
`archive` | `SourceArchiveFixtures` | `ci/SourceArchiveFixtures.hs` | shipped | 197
`archive` | `Main` | `ci/ArchiveReview.hs` | shipped | 2
`archive-launcher` | `Main` | `ci/ReviewArchive.hs` | shipped | 0
`verify` | `Main` | `ci/Verify.hs` | shipped | 0
`guard` | `Main` | `ci/PythonGuard.hs` | shipped | 0
`forward-review` | `Main` | `scripts/ReviewArchive.hs` | shipped | 0
`forward-verify` | `Main` | `scripts/Verify.hs` | shipped | 0

## Excluded from proof

`OperationsSpec` · `spec` · `Large Hspec tree exceeded five minutes`

`OperationsSpec` · `chipotleCik` · `Fixture assertion uses error on invalid CIK`

`OperationsSpec` · `framePeriod` · `Fixture assertion uses error on invalid period`

`SourceArchiveFixtures` · `archiveFixturesWith` · `Word8 sort error in generated fixture constraints`

`SourceArchiveFixtures` · `appendEmptyMembers` · `Word8 sort error in gzip fixture construction`

## Tools and examples

`lib` · API-01–19. The package shall expose only the three public routes in bindings.tsv. Counterexample · Allow importing Internal. Check · `LOCAL.hidden`

`test:spec` · API-01–19 USE-01–03. The driver shall run the examples, alignment properties and identifier, operation, index and submission specifications. Counterexample · Drop the malformed-column witness. Check · `LOCAL.test`

`exe:edgar-data` · API-01–06 API-09 API-10–14 USE-02. The example shall use public imports and show the prepared GET and decoded result for each of the five examples. Counterexample · Require a hidden module or live network. Check · `LOCAL.example`

`consumer-data` · API-01–06 API-09 API-10–14 USE-02. The verifier shall build EdgarData and check ordered success and short-column failure without partial output. Counterexample · Print the valid prefix. Check · `LOCAL.example`

`consumer-history` · API-01–03 API-06–08 USE-03. The installed consumer shall check the request paths and accession order. Counterexample · Sort or omit a batch. Check · `LOCAL.consumer`

`manual-history` · API-01–03 API-06–08 USE-03. The example shall build with the documented minimal dependencies. Counterexample · Depend on the test database. Check · `LOCAL.manual`

`exe:check-submissions` · API-01–19. The runner shall check its stated invariants, reachable results and expected faults. Counterexample · Ignore missing cases or an unrelated checker error. Check · `LOCAL.quint`

`replay-model` · API-06. The replay shall distinguish swapped same-day rows. Counterexample · Accept the right length in the wrong order. Check · `design/submissions/README.md`

`replay-bytes` · API-18/19 USE-03. The replay shall check the 104 blocks against the recorded manifest. Counterexample · Accept 99 merged blocks. Check · `LOCAL.blocks`

`archive` · Source distribution. The reviewer shall check the digest, bounded reads, entries and contents before staging. Counterexample · Accept a bad trailer or read beyond the budget. Check · `LOCAL.archive`

`archive-launcher` · Source distribution. The launcher shall forward the request and outcome. Counterexample · Swallow a refusal. Check · `LOCAL.forward`

`forward-review` · Source distribution. The wrapper shall delegate to the archive reviewer. Counterexample · Change its exit status. Check · `LOCAL.forward`

`forward-verify` · Build. The wrapper shall preserve the compiler argument and result. Counterexample · Select another plan. Check · `LOCAL.forward`

`verify` · Build. The verifier shall test the checkout and both archives, build Haddock and check installed consumers and visibility. Counterexample · Accept a missing archive. Check · `LOCAL.verify`

`guard` · Build. The guard shall enforce the empty Python inventory on each. Counterexample · Skip one distribution. Check · `LOCAL.guard`

`ci/check-liquid` · Proof. The driver shall check modules by context, detect an omitted example and refuse the false refinement. Counterexample · Count a successful compile alone. Check · `LOCAL.activation`

`ci/check-submissions` · Models. The launcher shall use the locked Stack runner for the selected group. Counterexample · Confuse plugin activation with model execution. Check · `LOCAL.quint`

`ci/review-archive` · Source distribution. The launcher shall use the separate archive plan. Counterexample · Stage an unchecked archive. Check · `LOCAL.archive`

`ci/package-docs` · Documentation. The tool shall check the public modules, local targets and source links. Counterexample · Accept a missing source page. Check · `CONTRIBUTING.md`

`ci/haddock/published/replay.sh` · Documentation. The replay shall reject a stale redirect with HTTP 200 and a missing anchor. Counterexample · Trust the final status alone. Check · `LOCAL.published`

`.github/workflows/ci.yml` · Build. The workflow shall separate compiler, model and archive checks on the assigned revisions. Counterexample · Use a passing job from another revision. Check · `CONTRIBUTING.md`

## Generator

Documentation maintainers own `scripts/derive.mjs` and `scripts/check-views.mjs`. Both are checkout-only Node programs outside Liquid Haskell. Run the latter to test offline generation, inventory drift, links and refusals. With local history through the EARS checkpoint, add `--git` to test the committed and staged outputs in a disposable copy.

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
