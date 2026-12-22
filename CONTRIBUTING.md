# Contributing to sec-edgar-api

Use the owning GitHub issue to agree on scope and an observable acceptance
check. Work on a focused branch, discuss substantial API changes before
opening a pull request, and record user-visible changes in the
[changelog](CHANGELOG.md).

Every supported operation ships with a runnable example using only public
library imports. Show the prepared GET, supply a checked-in response and HTTP
status locally, and display a meaningful result. The Hspec suite exercises the
same example functions, and QuickCheck covers filing and operation invariants.
Include the examples and their inputs in the source archive. Preserve
attribution when updating the [recorded fixtures](examples/responses/README.md).

See the [package boundaries](design/architecture.md) for component responsibilities
and the [security policy](SECURITY.md) for private reporting.

## Find the right entry point

| Looking for | Start here |
| --- | --- |
| Requirements and acceptance evidence | The [owning issue](https://github.com/black-belt-badger/sec-edgar-api/issues), [package boundaries](design/architecture.md), and the corresponding tests and review. |
| Verified library usage | The [Submissions quickstart](manual/README.md#interpret-a-recorded-submissions-response) and [offline examples](README.md#run-the-five-examples-offline). |
| Build and review commands | [Reproduce the Linux matrix](#reproduce-the-linux-matrix) and [review a source archive](#review-a-source-archive). |
| Compare issue, source, and release evidence | [Preview project state](.agents/HARNESS.md#preview-project-state). |

## AI-assisted contributions

The [shared guidance](.agents/HARNESS.md) applies to human and assisted
contributions. Launch your assistant from the checkout root so it finds
the repository instructions. All entry points lead to [AGENTS.md](AGENTS.md).

| Assistant | Repository entry point |
| --- | --- |
| Codex | [AGENTS.md](AGENTS.md) |
| Claude Code | [CLAUDE.md](CLAUDE.md) imports `@AGENTS.md`. |
| Gemini CLI | [GEMINI.md](GEMINI.md) imports `@AGENTS.md`. |
| GitHub Copilot | [.github/copilot-instructions.md](.github/copilot-instructions.md) points to `AGENTS.md`. |

The build and review steps below run directly in a shell without an
assistant account or access to another organization repository.

## Reproduce the Linux matrix

Use Stack 3.11.1 (bundled Hpack 0.39.6), cabal-install 3.16.1.0, Git,
GNU gzip, GNU coreutils and zlib development headers (`zlib1g-dev` on Debian
and Ubuntu) on Linux. Put GHC 9.10.3, `runghc`, and Haddock first on `PATH`
for the default check. Clone over HTTPS and verify from the repository root.

```sh
GIT_TERMINAL_PROMPT=0 git -c credential.helper= clone https://github.com/black-belt-badger/sec-edgar-api.git
cd sec-edgar-api
EXPECTED_SHA="$(git rev-parse HEAD)" runghc ci/Verify.hs
```

Dependency setup may download public packages into Stack's cache according
to the checked-in plan and lockfile. Tests and examples use the
[recorded fixtures](examples/responses/README.md) for SEC responses.

CI uses Ubuntu 24.04 and GHC 9.2.8, 9.4.8, 9.6.7, 9.8.4,
9.10.3 and 9.12.4. On a pull request each compiler checks the exact head
and GitHub's proposed merge commit independently. Push and manual jobs
check the triggering commit. The ordinary pull request workflow uses a
read-only token and requires no repository secrets. To replay a job,
check out its SHA and put its GHC and Haddock first on `PATH`.

```sh
EXPECTED_SHA="$(git rev-parse HEAD)" runghc ci/Verify.hs 9.4.8
```

With no argument the verifier uses GHC 9.10.3 and `stack.yaml`. The other
versions use their checked-in plans and locks under `ci/stack/`, including
the older compilers' dependency overrides. Edit `package.yaml` and regenerate
the Cabal manifest with `hpack --force` using Hpack 0.39.6 when changing
package metadata.

The verifier runs the seeded, warnings-as-errors tests in the checkout
and independently from the Stack and Cabal archives, using the same locked
dependency plan throughout. It builds Haddock with source links and compiles
the packaged Submissions quickstart and five-operation runner using the
archive's installed library and dependency package databases. The printed
`.stack-work/verification` subdirectory contains the archives, extracted
builds, Haddocks and consumer binaries.

## Review a source archive

Use the reviewed checkout on Linux with GHC 9.10.3, Stack 3.11.1,
cabal-install 3.16.1.0, GNU gzip and GNU coreutils on `PATH`, and system zlib
development headers (`zlib1g-dev` on Debian and Ubuntu).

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
    exec --package zlib -- runghc -package=zlib -ici ci/ReviewArchive.hs \
    "$archive" "$expected_sha256" "$review_dir/source"
  cd "$review_dir/source/sec-edgar-api-0.1.0.0"
  stack --system-ghc --no-install-ghc --lock-file error-on-write \
    test --run-tests --rerun-tests --ghc-options="-Wall -Wcompat -Werror" \
    --test-arguments=--seed=9124 --haddock --no-haddock-deps
  # The consumer below uses the archive build and its locked dependencies.
  mkdir -p .stack-work/consumer
  stack --system-ghc --no-install-ghc --lock-file error-on-write exec -- \
    ghc --make -i -hide-all-packages -Wall -Werror \
    -package base -package bytestring -package containers -package scientific \
    -package text -package time -package http-client -package http-types \
    -package sec-edgar-api -main-is EdgarData.main \
    -outputdir .stack-work/consumer -o .stack-work/consumer/read-edgar examples/EdgarData.hs
  .stack-work/consumer/read-edgar submissions examples/responses/submissions.json
  .stack-work/consumer/read-edgar
)
```

The verifier checks a private copy against the recorded digest and a fresh
Cabal reference. It uses the Stack snapshot's zlib package to validate gzip
framing and every member's trailer through end of input. It checks tar
checksums, both tar end blocks and zero padding, and compares exact paths,
types and regular file bytes. Each archive is limited to 33 MiB compressed,
32 MiB expanded (including TAR padding), 128 TAR headers for files and
directories combined, and 16 MiB per file. Use ordinary octal modes with
owner read permission on files and owner read and search permissions on
directories. Files must have no execute bits, and both kinds must have no
special permission bits. Validation precedes staging, which writes the
checked bytes using the local umask. Compare the output with the
[Submissions quickstart](manual/README.md#interpret-a-recorded-submissions-response)
and [operation guide](manual/README.md#choose-an-operation).

Pass `--self-test` in place of the three archive arguments to run the archive
fixtures. Normal verification also runs these fixtures. They use GNU gzip
to produce gzip inputs and GNU coreutils for the digest check. The API and client
ship matching local copies of the archive parser, fixtures and review entry
point so each package can be reviewed from its checkout or Cabal archive.
Review changes to these files together and replay both package verifiers.
See the [paired archive issue](https://github.com/black-belt-badger/sec-edgar-api/issues/21)
for the contract and evidence.

Existing `scripts/Verify.hs` and `scripts/ReviewArchive.hs` commands forward
arguments to the corresponding entry points in `ci/`.

## Review and maintenance

Record the tested revision, commands and results, archive digests when
applicable, and any pending checks in the pull request. For documentation
changes, follow the rendered links in the checkout and in the unpacked
source archive. In particular, check that the README, contributor guide,
manual, examples, and assistant entry points still reach their targets.
The [library documentation review](https://github.com/black-belt-badger/sec-edgar-api/issues/19)
uses the offline quickstart and the archive checks above.

## Release review

Use the [candidate checklist](https://github.com/black-belt-badger/sec-edgar-api/issues/7)
to identify the upload archive by commit and digest, verify its consumers,
and record hosted candidate checks after approval. Carry forward the
anonymous checkout, both unpacked archives, the downstream Submissions run,
and the local Haddock and source-link checks. After upload, download the
candidate, check its digest, and follow its rendered package links while
signed out. Use the separate
[publication checklist](https://github.com/black-belt-badger/sec-edgar-api/issues/8)
for approval to publish and tag. Once indexed, repeat the
[downstream Submissions quickstart](manual/README.md#run-as-a-downstream-cabal-application)
using the public Hackage index and verify the permanent package and source
links. Repository and Hackage release permissions are reserved for these
approved release steps.
