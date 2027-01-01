# API requirements for 0.1.3.0

A caller deciding whether to fetch history should compare API-05 with
API-07 in [the requirements](requirements.tsv). Try the same recent rows
with `files` omitted, then with `files: []`. Follow
[OperationsSpec](../../test/OperationsSpec.hs) and the
[history replay](../submissions/README.md) to see which result authorizes
a conclusion about advertised files. Owner names omit the `SEC.Edgar.`
prefix. USE rows are duties of the caller.

## Authority and scope

[Marek's 30 December 2026 decision](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237293983)
adopts [Draft 2 §§1, 3, 5–6](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8201869646)
as amended by [Draft 3](https://github.com/black-belt-badger/black-belt-badger/issues/67#issuecomment-8237205121)
for the 0.1.3.0 pilot. UTF-8 SHA-256 without a trailing newline

* Draft 2 (29 December) `8a73e4b12bac3f8d2e6f7ee70b087c5d8d439eceb76ddc0f8640b27ac2ee29c4`
* Draft 3 (30 December) `b35fc1fd4c9f264e88c6249e4f6a57dbaf32beb6fb01b7401a4b46400f7edc15`

API-02 and API-09 supersede their r1 wording at r2. API-15–19 and
CLIENT-12 start at r1. Other library IDs retain r1. USE-01–03 retain
their Draft 2 IDs and wording scope without adding a revision suffix.
Only the maintainer can change meaning. Keep prior decisions when adding
evidence or renaming a declaration. Reopen affected claims on conflicting
observations, changed inputs or revised guidance.

The source keys give context retrieved on 29 December 2026. Exact validation,
ordering, errors and request policy are library decisions.

* [EDGAR APIs](https://www.sec.gov/search-filings/edgar-application-programming-interfaces)
  covers Submissions, updates and bulk data (A1), Company Concept and
  Company Facts (A2) and Frames (A3).
* [Accessing EDGAR Data](https://www.sec.gov/search-filings/edgar-search-assistance/accessing-edgar-data)
  covers CIK and ticker associations (B1), archive paths, history and
  corrections (B2) and fair access and identification (B3).
* [Developer Resources, Fair Access](https://www.sec.gov/about/developer-resources)
  (C) and the [Internet Security Policy](https://www.sec.gov/privacy.htm)
  (D) described ten requests per second per user across machines on that
  date. Check current policy before use.
* P covers [HTTP §§8.4, 10.1.5, 15.2–3](https://www.rfc-editor.org/rfc/rfc9110.html),
  [429 §4](https://www.rfc-editor.org/rfc/rfc6585.html#section-4),
  [gzip §2.2](https://www.rfc-editor.org/rfc/rfc1952.html#section-2.2)
  and [JSON §§4–6](https://www.rfc-editor.org/rfc/rfc8259.html#section-4).
* Study refers to the five-issuer observations in Draft 2 §4 and the
  Draft 3 limits. Sample counts do not estimate archive-wide behavior.

## Shared filing index protocol for API-15 and API-16

When either lookup is available, the API shall prepare an HTTPS GET on
`www.sec.gov/Archives/edgar/data/<issuer>/<dashless accession>/<accession>-index.htm`
using the requested issuer without padding. When interpreting that response,
[documentRows](../../src/SEC/Edgar/DocumentIndex.hs) shall require UTF-8,
one matching accession header, the requested issuer among the linked
participants, one Document Format Files table and one heading row with
`Seq`, `Description`, `Document`, `Type`, `Size` in order. The selected
link owner shall be a listed participant. The accession prefix can differ
from both issuer and owner. Missing, duplicate or wrong evidence fails
with InvalidPayload. The two operations validate their own rows independently.

The [index witnesses](../document-index/README.md) include both operations
for each of the eight shared faults. The five recorded exceptions apply
only to the exact tuples in `Internal.verifiedDocumentUrl`. The remaining
40 short-name observations were unchecked. For Starbucks as subject,
the individual index says 7,682 bytes, the original block measures 7,691
and text measures 7,477. This discrepancy remains open. Only the complete
row's size constrains API-17. See the [fetch and parse cases](../complete-submission/README.md).
A 2024 period end can appear in a filing from 2025. Neither date specifies
when the fixture was captured.

## Example responsibilities

The Applies column in [support.tsv](support.tsv) names the decisions each
program uses. The Check column identifies the local obligation. A program
can use one part of a decision without testing all its branches.

* Both `exe:edgar-data` and `consumer-data` use
  [EdgarData.printFiling](../../examples/EdgarData.hs) to show the
  API-09 URL or `(no primary document)`. The same-day fixture shows
  both outcomes. Neither path downloads a document.
* [SubmissionHistory](../../examples/SubmissionHistory.hs) parses the CIK,
  pairs each displayed GET with its fixture and prints accessions in order.
  The installed consumer checks the paths and rows. The manual build checks
  compilation against the documented dependencies.

## Reading and maintaining these records

[requirements.tsv](requirements.tsv) owns each EARS clause once across
the participating functions. Read Trigger and Response together. Unwanted
gives a distinguishing failure. Witness gives the model group followed
by selected case keys. Follow the ID to the full input, expected effect,
forbidden effect and check in [behaviors.tsv](../../ci/liquid/behaviors.tsv).
Compare the owner and event against [assignments.tsv](../../ci/liquid/assignments.tsv).
Keep independent expectations separate from the implementation.

[bindings.tsv](bindings.tsv) groups spellings by public route and defining
module. Slash-separated numbers share the first prefix and refer to the
revisions in the requirements table. These groups describe participants.
The Owner column identifies the responsible decision point. Instances follow
their type. A shared spelling covers both type and constructor where defined.
Only constructors exported by the Haskell module are public.
`private` marks implementation support.

[support.tsv](support.tsv) gives local obligations for the build and tools.
Each declaration outside the library inherits its module's role in **each**
[invocation](../../ci/liquid/contexts), including repeated builds of the
same source. Join [modules.tsv](../../ci/liquid/modules.tsv) on the context
and module for the exact path. Resolve LOCAL checks in the behavior table.
Compare the inventory with the GHC declaration and export reports, actual
plans, tracked files and both distributions as described in the
[profile guide](../../ci/liquid/README.md). Hpack owns the root Cabal file.
Cabal's Paths and PackageInfo modules and the discovered test driver belong
to the generating component. They carry no independent public promises.
Third-party tools remain external. Fixtures and expected results belong to
their consuming test or example. A script's forwarding obligation gives no
assurance about a remote service.

Use the [contributor commands](../../CONTRIBUTING.md) to check changed
inputs. Keep a separate diagnostic for each missing ID, stale revision,
swapped owner, missing context or skipped witness, then replay an unaffected
case. Preserve [exclusions](../../ci/liquid/exclusions.tsv) beside the
results. A zero-constraint receipt shows activation only. Check local
tool obligations against the recorded runs before inferring coverage.

## Evidence on 1 January 2027

Local [API #108](https://github.com/black-belt-badger/sec-edgar-api/issues/108)
reconciliation at `c591e798af09a98141f362a648038482aad9306c` uses the full
run on `df97283e0e25f06a1f637f3231eef2ab400b6d1b`. Only the maintainer
profile guide changed between them. The GHC 9.10.3 profile plan SHA-256 was
`3f2c74598bd821a4a2e5f696d4608d56aad235a20165dfd1325360223667beb6`.
The default remains LTS 24.67. See the profile guide for the separate
Liquid and Stack tool revisions.

* All 30 module checks ran across 15 contexts, including manual-history.
  The increase from 14 came from the separate archive-launcher in
  `acc205d823066eb46b346df4192746f3ea115f88`. This register adds no
  compiler context. Five exclusions remain and Operations disables positivity
  checking for Request callbacks. Liquid checked selected properties of
  alignment, padding, status choice, size, uniqueness, period syntax and
  counts. The false refinement and 26 implementation faults were refused.
  JSON, HTML, byte boundaries, lexical ordering and example joins still
  need runtime checks.
* The checkout and both archives each passed 333 examples. The six named
  case sets cover [request-response](../request-response/README.md) (72),
  [cik-ticker](../cik-ticker/README.md) (30), submissions-history (33),
  [xbrl](../xbrl/README.md) (30), document-index (57) and complete-submission
  (26). The separate alignment replay matched 17,838 inputs and caught
  the row swap. These finite checks cannot prove arbitrary input behavior.
* The standalone model runner and alignment replay stay in the checkout.
  The original 18 captures for the block replay are external. Keep the
  recorded 104-block observation separate from these fixture runs. The
  historical link replay covers 11 links and eight anchors only. Release
  packing, hosted access and a new indexed build are outside this record.
