# Public API review

Start with the issue's caller and counterexample. Compare the proposed
diff with its base and report any regression with a file, line, input,
expected result and observed result. Mark untested claims and missing
regressions explicitly.

- Can the [standalone example](../../manual/README.md#run-as-a-downstream-cabal-application)
  still compile using only `SEC.Edgar` and `SEC.Edgar.Operations` from this
  library? Check exports, types, bounds, opaque constructors and version.
  Keep `SEC.Edgar.Internal` hidden and HTTPS execution in the Client.
- Check the prepared GET and interpret the supplied status and bytes with
  the same operation. Exercise non-2xx precedence, malformed JSON, identity
  mismatches and invalid payloads. For Submissions, check source order,
  amendment suffixes, unequal columns, missing documents and unsafe paths.
- Reproduce with the [recorded inputs](../../examples/responses/README.md)
  and [Hspec examples](../../test/OperationsSpec.hs). Look for a test that
  would fail on the counterexample and QuickCheck coverage of invariants.
  Run the [verifier](../../CONTRIBUTING.md#reproduce-the-linux-matrix)
  on the proposed revision, including both archive consumers. A separate
  [index run](../../CONTRIBUTING.md#check-the-indexed-example) checks the
  published version. Report which source each result covers.
