# Working on sec-edgar-api

Read the [edit map](.agents/HARNESS.md) and keep the maintained
[past](design/past.md), [present](design/present.md) and [future](design/future.md)
outside the generated tree. Follow the [requirements](design/requirements/requirements.tsv)
and the [evidence index](derived/developer/index.md).

Before editing, read the [Haskell working agreement v1](.agents/workflow-v1.md),
[human decisions and agent reviews](.agents/HARNESS.md#human-decisions-and-agent-reviews)
and [contributor workflow](CONTRIBUTING.md).
Confirm the issue's outcome, counterexample, stopping point and numbered
GitHub Development branch.

Keep the public API small and preserve the [package boundaries](design/architecture.md).
Exercise public examples with checked-in fixtures. Use Hspec for observable
behavior and QuickCheck for invariants. Follow the
[public API review brief](.agents/agents/haskell-reviewer.md) and the
contributor guide for [setup, verification and CI](CONTRIBUTING.md#reproduce-the-linux-matrix),
[example checks](CONTRIBUTING.md#check-the-indexed-example) and
[review](CONTRIBUTING.md#review-and-maintenance).

For CI, release tooling or package membership changes, check the
[Python inventory](CONTRIBUTING.md#check-the-python-inventory) against
the Git index and both source distributions. Reduce the policy with each
removal. Preserve the separate Submissions and archive read checks.
