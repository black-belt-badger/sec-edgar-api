# Development workflow

1. Start with the owning GitHub issue. Lead with an Executive Summary describing the result for a reader or user. List scope and a check that establishes completion. Use a Ready item for planned work.
2. Work on an issue branch in the project's worktree area. Keep the canonical main checkout clean. Direct implementation is the default for small changes.
3. Run `runghc scripts/Verify.hs` and review the diff against the base. Record what you actually tested and which external steps still need a live check.
4. Use a pull request for changes to an established main. Check CI on the current PR head, squash-merge under the agreed delivery authority, and remove the integrated task branch.
5. For a ZeroShot task, provide a bounded issue, fixture or runnable example, acceptance command and stop condition. Run under the chosen project profile when the owner selects it. Link run evidence from the issue and review the resulting commit before integration.

The private Agora portfolio tracks shared strategy. Each repository carries its own runnable instructions.

Every supported operation ships with a runnable example using only public library imports. Show the prepared GET, supply a checked-in response and HTTP status locally, and display a meaningful result. The Hspec suite exercises the same example functions. Include the examples and their inputs in the Cabal source archive.

## Review a source archive

Use the reviewed checkout on Linux with GHC 9.10.3, Stack 3.11.1,
cabal-install 3.16.1.0, GNU gzip and GNU coreutils on `PATH`, and system zlib
development headers (`zlib1g-dev` on Debian and Ubuntu). The current
`license: NONE` manifest uses Cabal for this local rehearsal.

```sh
review_dir="$(mktemp -d)"
cabal sdist --output-directory="$review_dir"
sha256sum "$review_dir/sec-edgar-api-0.1.0.0.tar.gz"
```

Set `archive` to the artifact under review and `expected_sha256` to its
recorded lowercase digest. Set `review_dir` to an existing scratch directory
with room for the archive. From the same checkout, run this rehearsal.

```sh
(
  set -eu
  stack --system-ghc --no-install-ghc --lock-file error-on-write \
    exec --package zlib -- runghc -package=zlib -iscripts scripts/ReviewArchive.hs \
    "$archive" "$expected_sha256" "$review_dir/source"
  cd "$review_dir/source/sec-edgar-api-0.1.0.0"
  runghc scripts/Verify.hs
  stack --system-ghc --no-install-ghc --lock-file error-on-write \
    haddock --no-haddock-deps --no-haddock-hyperlink-source sec-edgar-api:lib
  mkdir .stack-work/consumer
  stack --system-ghc --no-install-ghc --lock-file error-on-write exec -- \
    ghc --make -i -hide-all-packages -Wall -Werror \
    -package base -package bytestring -package containers -package scientific \
    -package text -package time -package http-client -package http-types \
    -package sec-edgar-api -main-is EdgarData.main \
    -outputdir .stack-work/consumer -o .stack-work/consumer/read-edgar examples/EdgarData.hs
  .stack-work/consumer/read-edgar
)
```

The verifier checks a private copy against the recorded digest and a fresh
Cabal reference. It uses the Stack snapshot's zlib package to validate gzip
framing and every member's trailer through end of input. It checks tar
checksums, both tar end blocks and zero padding, and compares exact paths,
types and regular file bytes. It creates the staging directory after
verification and writes the checked contents. The offline consumer prints
the SBUX ticker and CIK 829224 along with results from the other EDGAR examples.

Pass `--self-test` in place of the three archive arguments to run the archive
fixtures. Normal verification also runs these fixtures. They use GNU gzip
to produce gzip inputs and GNU coreutils for the digest check. The API and client
maintain identical local tooling so review works from either checkout and
its Cabal archive. When changing `SourceArchive.hs` or
`SourceArchiveFixtures.hs`, replay the fixtures in each package that carries
a copy, including the Ollama packages.
