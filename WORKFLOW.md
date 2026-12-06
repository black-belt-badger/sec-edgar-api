# Development workflow

1. Start with the owning GitHub issue. Lead with an Executive Summary describing the result for a reader or user. List scope and a check that establishes completion. Use a Ready item for planned work.
2. Work on an issue branch in the project's worktree area. Keep the canonical main checkout clean. Direct implementation is the default for small changes.
3. Run `stack --system-ghc --no-install-ghc --lock-file error-on-write test --ghc-options=-Werror` and review the diff against the base. Record what you actually tested and which external steps still need a live check.
4. Use a pull request for changes to an established main. Check CI on the current PR head, squash-merge under the agreed delivery authority, and remove the integrated task branch.
5. For a ZeroShot task, provide a bounded issue, fixture or runnable example, acceptance command and stop condition. Run under the chosen project profile when the owner selects it. Link run evidence from the issue and review the resulting commit before integration.

The private Agora portfolio tracks shared strategy. Each repository carries its own runnable instructions.

Every supported operation ships with a runnable example using only public library imports. Show the prepared GET, supply a checked-in response and HTTP status locally, and display a meaningful result. The Hspec suite exercises the same example functions. Include the examples and their inputs in the Cabal source archive.
