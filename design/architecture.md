# Package boundaries

[`SEC.Edgar`](../src/SEC/Edgar.hs) exposes filing identifiers and metadata. [`SEC.Edgar.Operations`](../src/SEC/Edgar/Operations.hs) pairs each prepared HTTPS GET with a status and payload decoder. The hidden `SEC.Edgar.Internal` module validates submission rows and constructs archive URLs from the filer CIK, accession and primary document. These operations are exercised offline by the [public examples](../examples/EdgarData.hs).

`SEC.Edgar.Client` in [sec-edgar-client](https://github.com/black-belt-badger/sec-edgar-client) owns HTTPS execution, User-Agent configuration, pacing and primary-document retrieval. Consumer applications own product-specific analysis, such as selecting the observation available at a historical date.
