# Working on sec-edgar-api

Read the [shared AI4SE guidance](.agents/HARNESS.md) and the
[contributor workflow](CONTRIBUTING.md) before editing. The contributor
workflow owns the build, verification, and review commands.

Keep the public API small and preserve the
[package boundaries](design/architecture.md) for request preparation,
response interpretation, and filing URL validation. Use Hspec examples for
observable behavior and QuickCheck for invariants. Exercise the public
examples with checked-in response fixtures.
