# Package boundaries

[`SEC.Edgar`](../src/SEC/Edgar.hs) exposes opaque identifiers and filing
metadata. [`SEC.Edgar.Operations`](../src/SEC/Edgar/Operations.hs) pairs each
prepared HTTPS GET with a pure status and payload decoder. The hidden
[`SEC.Edgar.Internal`](../src/SEC/Edgar/Internal.hs) module validates
Submissions rows and constructs archive URLs from the filer CIK, accession
and primary document. Its constructors stay inside the library.
The [public examples](../examples/EdgarData.hs) supply recorded inputs
through the same interface as a downstream application.

`SEC.Edgar.Client` owns HTTPS execution, User-Agent configuration, pacing
and primary-document retrieval. Consumer applications own product-specific
analysis, such as selecting the observation available at a historical date.
See the [Client handoff](../manual/README.md#fetch-a-filing-over-https).
