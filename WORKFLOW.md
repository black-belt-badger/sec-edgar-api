# Development workflow

1. Start with the owning GitHub issue. Lead with an Executive Summary describing the result for a reader or user. List scope and a check that establishes completion. Use a Ready item for planned work.
2. Work on an issue branch in the project's worktree area. Keep the canonical main checkout clean. Direct implementation is the default for small changes.
3. Run `runghc scripts/Verify.hs` and review the diff against the base. Record what you actually tested and which external steps still need a live check.
4. Use a pull request for changes to an established main. Check CI on the current PR head, squash-merge under the agreed delivery authority, and remove the integrated task branch.
5. For a ZeroShot task, provide a bounded issue, fixture or runnable example, acceptance command and stop condition. Run under the chosen project profile when the owner selects it. Link run evidence from the issue and review the resulting commit before integration.

The private Agora portfolio tracks shared strategy. Each repository carries its own runnable instructions.

Every supported operation ships with a runnable example using only public library imports. Show the prepared GET, supply a checked-in response and HTTP status locally, and display a meaningful result. The Hspec suite exercises the same example functions. Include the examples and their inputs in the Cabal source archive.

## Reproduce the Linux matrix

Use Stack 3.11.1 (bundled Hpack 0.39.6), cabal-install 3.16.1.0, Git,
GNU tar, gzip and coreutils on Linux. Put the selected GHC and its Haddock
first on `PATH`. CI uses Ubuntu 24.04 and GHC 9.2.8, 9.4.8, 9.6.7, 9.8.4,
9.10.3 and 9.12.4. On a pull request each compiler checks the exact head
and GitHub's proposed merge commit independently. Push and manual jobs
check the triggering commit. To replay a job, check out its SHA and run:

```sh
EXPECTED_SHA="$(git rev-parse HEAD)" runghc scripts/Verify.hs 9.4.8
```

With no argument the verifier uses GHC 9.10.3 and `stack.yaml`. The other
versions use their checked-in plans and locks under `ci/stack/`, including
the older compilers' dependency overrides. Edit `package.yaml` and regenerate
the Cabal manifest with Hpack 0.39.6 when changing package metadata.

The verifier runs the seeded, warnings-as-errors tests in the checkout
and independently from the Stack and Cabal archives, using the same locked
dependency plan throughout. It builds Haddock and compiles the five packaged
examples using only the archive's installed library and dependency package
databases. The examples, including those exercised through the filing tests,
use offline fixtures. The printed `.stack-work/verification` subdirectory
contains the archives, extracted builds, Haddocks and consumer binaries.

This is a local release rehearsal. Stack's sdist check is skipped because
the manifest still declares `license: NONE`. The owner must select a license
and complete the package metadata before the Hackage checks in
[issue #7](https://github.com/black-belt-badger/sec-edgar-api/issues/7).
