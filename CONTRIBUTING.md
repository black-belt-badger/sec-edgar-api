# Contributing to sec-edgar-api

For the offline guide, see [reader tasks](derived/user/index.md),
[claims and declarations](derived/developer/index.md) and the
[requirements table](design/requirements/requirements.tsv).
The source guide at `design/requirements/README.md` is checkout only.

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
| Verified library usage | The [indexed application](manual/README.md#run-as-a-downstream-cabal-application), [filing order check](manual/README.md#check-filing-order) and [offline examples](README.md#run-the-five-examples-offline). |
| Build and review commands | [Reproduce the Linux matrix](#reproduce-the-linux-matrix) and [review a source archive](#review-a-source-archive). |
| Compare issue, source, and release evidence | [Preview project state](.agents/HARNESS.md#preview-project-state). |

## AI-assisted contributions

The [working agreement](.agents/workflow-v1.md) and the guidance on
[human decisions and agent reviews](.agents/HARNESS.md#human-decisions-and-agent-reviews)
apply to human and assisted contributions. Before editing, check for existing
work and verify the numbered branch in the issue's Development section
against `git status --short --branch`. All entry points lead to
[AGENTS.md](AGENTS.md) at the checkout root.

| Assistant | Repository entry point |
| --- | --- |
| Codex | [AGENTS.md](AGENTS.md) |
| Claude Code | [CLAUDE.md](CLAUDE.md) imports `@AGENTS.md`. |
| Gemini CLI | [GEMINI.md](GEMINI.md) imports `@AGENTS.md`. |
| GitHub Copilot | [.github/copilot-instructions.md](.github/copilot-instructions.md) points to `AGENTS.md`. |

The build and review steps below run directly in a shell without an
assistant account or access to another organization repository.

## Check the indexed example

Follow the [standalone Cabal walkthrough](manual/README.md#run-as-a-downstream-cabal-application)
through the [filing order check](manual/README.md#check-filing-order).
To test the example files in this checkout or an unpacked source archive,
replace the application setup block with these commands from its root.

```sh
app=$(mktemp -d)
cp examples/EdgarData.hs examples/edgar-data.cabal examples/responses/submissions*.json "$app/"
printf 'packages: .\n' > "$app/cabal.project"
(cd "$app" && cabal update && cabal build exe:edgar-data)
```

Inspect the plan with `jq`. Record the index state from `cabal update`, the
selected source, version, digest, commands and results with the review.

```sh
jq '.["install-plan"][] | select(.style == "local" or .["pkg-name"] == "sec-edgar-api")
    | {name: .["pkg-name"], version: .["pkg-version"], source: .["pkg-src"].type,
       repository: .["pkg-src"].repo, sha256: .["pkg-src-sha256"]}' "$app/dist-newstyle/cache/plan.json"
```

Only `edgar-data` should be local. Confirm the plan selects
`sec-edgar-api-0.1.3.1` as a Hackage `repo-tar` and compare the tarball digest
with the reviewed release archive. For unpublished changes use the local candidate
as described below.

### Compare a Git checkout or candidate

Use a fresh application directory
and replace the `printf` above with `printf 'packages: . "%s"\n' "$PWD" > "$app/cabal.project"`
from the checkout or extracted candidate root. Repeat the build and offline
commands. This time expect a local library and record its Git SHA or archive
digest separately.

To run just the recorded Submissions example against the local library
with the locked Stack plan, use the toolchain below from the same root.

```sh
stack --system-ghc --no-install-ghc --lock-file error-on-write repl sec-edgar-api:lib sec-edgar-api:test:spec \
  --ghci-options='-e EdgarData.runSubmissions'
```

## Reproduce the Linux matrix

Use Stack 3.11.1 (bundled Hpack 0.39.6), cabal-install 3.16.1.0, Git,
GNU tar, GNU gzip, GNU coreutils and zlib development headers (`zlib1g-dev` on Debian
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
9.10.3, 9.12.4 and 9.12.5. On a pull request each compiler checks the exact head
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

GHC 9.12.5 uses the locked [LTS 25.3 plan](ci/stack/9.12.5.yaml),
including the snapshot’s QuickCheck 2.17.1.0. To check LTS 25.3, put
GHC 9.12.5 on `PATH` and run `runghc ci/Verify.hs 9.12.5`.
The default plan uses LTS 24.67 and GHC 9.10.3.

The verifier requires a Linux C compiler (`cc`). The archive read tool uses
GHC 9.10.3 independently of the matrix compiler. When another GHC leads
`PATH`, set `SEC_EDGAR_VERIFY_TOOLS_GHC_BIN` to the directory containing
the GHC 9.10.3 executable. The verifier runs the seeded, warnings-as-errors tests in the checkout
and independently from the Stack and Cabal archives, using the same locked
dependency plan throughout. It builds Haddock with source links and compiles
the packaged Submissions quickstart and five-operation runner using the
archive's installed library and dependency package databases. It also
builds the [history consumer](manual/README.md#read-advertised-submissions-files)
and checks its prepared GETs and accessions from both archives. It runs
the same-day example and checks that the short column produces
`InvalidPayload` without printing a partial result. The printed
`.stack-work/verification` subdirectory contains the archives, extracted
builds, Haddocks and consumer binaries.

In a Git checkout, run `./ci/check-submissions` to reproduce the
separate Quint and TLC job. See `design/submissions/README.md` for the
toolchain, finite bounds and corresponding Hspec examples. The Haskell
build and tests run independently of the model checker.

### Check the Python inventory

The GHC 9.10.3 verifier checks the Git index and the exact Cabal and Stack
archives admitted by the source checker. Stage intended changes first,
including hidden files. Unstaged edits can affect packaging but are outside
the Git scan. From a Git checkout, run just the packaging and guard checks with

```sh
runghc ci/Verify.hs --python-guard
```

The separate `ci/python-guard` Stack project pins
[the Haskell guard](https://github.com/black-belt-badger/haskell-verification-tools/tree/c1c7c9ee3c836aaab9975f8d2d08b8297e173105/python-guard)
and its package tree. The verifier records `python-guard.jsonl` in the
printed evidence directory. Review the staged `.python-guard.jsonl` against
the observed inventory. Retire a row or lower its count in the same change
that removes the corresponding file or call. Never refresh the policy to
approve a new caller. Negative tests use a disposable Git repository.

Local checks use HEAD. Set `PYTHON_GUARD_BASE` to a fetched full commit ID
to replay CI. Both PR jobs use the PR base, main pushes use the previous
tip and manual runs use the fetched main branch. Only the pre-adoption tip
`ed8c7f4ec68168c7cd9a0de33a842e6f7511bcc3` permits initial validation
against the reviewed policy blob pinned in `ci/PythonGuard.hs`.

The API maintainer owns this inventory for
[API #55](https://github.com/black-belt-badger/sec-edgar-api/issues/55)
and [Arkalos #112](https://github.com/black-belt-badger/arkalos/issues/112).
The following paths were traced on 29 December 2026.

| Phase | Caller and artifact | Required Python launches |
| --- | --- | ---: |
| Checkout, archive admission and installed consumers | `ci/Verify.hs` builds the Haskell reviewer and runs the shared archive read harness with its C probe. Both source distributions run the offline examples. | 0 |
| Submissions | `ci/check-submissions` runs the separate Stack verifier, Quint, Apalache and TLC. | 0 |
| Documentation packaging | The [paired release procedure](#package-and-check-hackage-documentation) runs the pinned Haskell packer from a source extract. | 0 |
| Documentation verification | The same entry point checks the pair in each locale. | 0 |

[PR #59](https://github.com/black-belt-badger/sec-edgar-api/pull/59) retired
the archive reader subprocess present at
[`396cb13`](https://github.com/black-belt-badger/sec-edgar-api/blob/396cb13f53a8564004392e9df41dc1b8e5785a07/ci/Verify.hs#L68).
[API #58](https://github.com/black-belt-badger/sec-edgar-api/issues/58) retires
the documentation packer and its parser. The Python inventory now expects
zero entries in the Git index and both source distributions.

Recheck changes to launchers, CI, tool pins, package versions, archive
membership or documentation commands. Repeat the matrix verifier and the
Submissions check without Python. Exercise the documentation commands from
both API extracts. Trace executable names only. The static scan cannot identify every computed command. Keep arguments and machine
paths out of shared evidence.

## Review a source archive

Use the reviewed checkout on Linux with GHC 9.10.3, Stack 3.11.1,
cabal-install 3.16.1.0, GNU gzip and GNU coreutils on `PATH`, and system zlib
development headers (`zlib1g-dev` on Debian and Ubuntu).

```sh
review_dir="$(mktemp -d)"
cabal sdist --output-directory="$review_dir"
sha256sum "$review_dir/sec-edgar-api-0.1.3.1.tar.gz"
```

Set `archive` to the artifact under review and `expected_sha256` to its
recorded lowercase digest. Set `review_dir` to an existing scratch directory
with room for the archive. From the same checkout, run this rehearsal.

```sh
(
  set -eu
  bash ci/review-archive \
    "$archive" "$expected_sha256" "$review_dir/source"
  cd "$review_dir/source/sec-edgar-api-0.1.3.1"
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
Cabal reference. Both direct validation and private copying read at most 33 MiB
from the source plus one byte to distinguish an exact-limit archive from
a larger input. It uses the Stack snapshot's zlib package to validate gzip
framing and every member's trailer through end of input. It checks tar
checksums, both tar end blocks and zero padding, and compares exact paths,
types and regular file bytes. Each archive is limited to 33 MiB compressed,
32 MiB expanded (including TAR padding), 256 TAR headers for files and
directories combined, and 16 MiB per file. Use ordinary octal modes with
owner read permission on files and owner read and search permissions on
directories. Files must have no execute bits, and both kinds must have no
special permission bits. Validation precedes staging, which writes the
checked bytes using the local umask. Compare the output with the
[Submissions quickstart](manual/README.md#interpret-a-recorded-submissions-response)
and [operation guide](manual/README.md#choose-an-operation).

Pass `--self-test` in place of the three archive arguments to run the archive
fixtures. Normal verification also runs these fixtures. They use GNU gzip
to produce gzip inputs and GNU coreutils for the digest check.
The full verifier also runs the shared Haskell `check-archive-reads` tool
against its compiled review command and Cabal archive. The tools-only
`ci/archive-read/stack.yaml` and lock pin both `archive-read-check` and the
shared `source-archive` library. Both plans ship in the source archive.
The reviewer uses the shared SEC/EDGAR policy for digest checking and staging.
The read harness checks regular-file read budgets and descriptor offsets,
including exact-limit staging, refusal after at most one extra byte, and
chunked Linux FIFO input with an unread tail. This repository owns the fixture
inventory and read-control expectations.
See the [paired archive issue](https://github.com/black-belt-badger/sec-edgar-api/issues/21)
for the contract and evidence.

Existing `scripts/Verify.hs` and `scripts/ReviewArchive.hs` commands forward
arguments to the corresponding entry points in `ci/`.

## Package and check Hackage documentation

For [API 0.1.3.1](https://github.com/black-belt-badger/sec-edgar-api/issues/109),
use the selected source archive and a provisional local Client 0.1.3.1
archive. Keep the companion separate from the API release. Record both
digests and the exact local plan. The
[previous paired rehearsal](https://github.com/black-belt-badger/sec-edgar-api/blob/e529b469dcfe42ffada8db53f8dfd24ba17858bd/CONTRIBUTING.md#package-and-check-hackage-documentation)
uses the two published 0.1.3.0 archives. Use the launcher and policy from this checkout for both
packages. The policy covers all three public API modules, including
`SEC.Edgar.Submission`, and `SEC.Edgar.Client`. The original
[0.1.0.0 fixture](https://github.com/black-belt-badger/haskell-verification-tools/blob/3343d41ea514df9a37af570ab24595cf23b74a38/checks/haddock/replay.sh)
predates the submission module and requires its historical policy.

Use Linux, Stack 3.11.1, `cmark-gfm`, cabal-install 3.16.1.0,
and GHC 9.10.3 with Haddock. Use the same source tarballs
for the documentation build and the packaging step. In a fresh scratch
directory, unpack both Cabal source archives and set `packages:` in
`cabal.project` to the two unpacked package directories. Build both packages
together so Haddock can resolve the API interfaces from the paired source.

```sh
cabal haddock --offline -j2 --haddock-for-hackage all
```

With Cabal 3.16.1.0, the first pass generates the interfaces in Hackage
layout. Within this disposable project's `dist-newstyle/build`, locate
the API library's `doc/html` directory and the Client private library's
`l/client-internal/doc/html` directory. In those two directories, respectively,
create these relative symlinks so Cabal can find the generated interfaces
on the second pass.

```sh
ln -s sec-edgar-api-0.1.3.1-docs "$api_html/sec-edgar-api"
ln -s sec-edgar-client-0.1.3.1-docs/client-internal "$client_internal_html/sec-edgar-client"
cabal haddock --offline -j2 --haddock-for-hackage --haddock-option=--pretty-html all
```

Set `tool` to the absolute path of `ci/package-docs` in this checkout.
The published Client 0.1.3.0 launcher uses an older policy that omits
`SEC.Edgar.Submission`. Set `source_dir` to the directory containing both
Cabal source tarballs and `output` to a separate, existing output directory.
The launcher uses the tools-only lock under `ci/haddock` and the SEC/EDGAR
policy alongside it. First use can download and build the pinned tool.
After setup, packing and link checking use local files.

Use `pack-checked` to check the policy against the selected public library
before emitting each bundle. Run it from the paired Cabal project. Use the
descriptor unpacked from the same source archive, a digest identifying that
archive, and the target and compiler used for the Haddock build. The example
uses `x86_64-linux`; set `target` to the actual build target. Neither 0.1.3.1
descriptor declares Cabal flags.

```sh
set -eu
target=x86_64-linux
compiler="ghc-$(ghc --numeric-version)"
for locale in C C.utf8; do
  mkdir -p "$output/$locale"
  for package in sec-edgar-api sec-edgar-client; do
    name="$package-0.1.3.1"
    set -- --base-version 4.20.2.0
    if [ "$package" = sec-edgar-client ]; then
      set -- "$@" --private-source "$client_internal_html/$name-docs/client-internal/src/SEC.Edgar.Client.Internal.html"
    fi
    source="$source_dir/$name.tar.gz"
    digest=$(sha256sum "$source")
    LC_ALL="$locale" bash "$tool" pack-checked "$name/$package.cabal" "${digest%% *}" "$target" "$compiler" \
      "$source" "dist-newstyle/$name-docs.tar.gz" "$output/$locale/$name-docs.tar.gz" "$@"
  done
  LC_ALL="$locale" bash "$tool" check \
    "$output/$locale/sec-edgar-api-0.1.3.1-docs.tar.gz" \
    "$output/$locale/sec-edgar-client-0.1.3.1-docs.tar.gz" --regression
done
```

Use an installed UTF-8 locale for the second check. Packaging includes
local files linked from Markdown, `.html` and `.htm` pages, CSS, and SVG.
It follows relative and same-package Hackage documentation links, HTML
`object` data, stylesheet imports, responsive image candidates, and SVG
`href`, `xlink:href`, and CSS references, including `xml-stylesheet` links. It repairs generated links and
discards an unreferenced generated `Paths` page. The offline check re-extracts the pair,
scans exported files for machine paths, and checks local and paired links
and anchors, including Source, Contents and search assets. The bundle supplies its own
module Contents page. External dependency and support links are
outside the offline check. The regression inserts an escaped machine path
and separately removes a required source page to verify both refusals.
It also checks literal and percent-encoded UTF-8 links with the target
present and verifies the broken-link diagnostic after removing the target.
It follows a Markdown link through a `.htm` page to its linked page, a
stylesheet and imported assets. It verifies responsive candidates from
`img`, `source` and CSS `image-set()`, and rejects missing candidates,
missing linked pages, missing stylesheet assets and removed HTML anchors.
Both packages are checked for missing `object` data, missing nested SVG
assets, inline SVG XLink targets, missing SVG element IDs, and missing
targets of same-package Hackage documentation links.
Repeat packaging with the same generated inputs in a second output
directory and compare the tarballs byte for byte before recording hashes.

## Check the published README links

Run the offline replay with GHC 9.10.3, Stack 3.11.1 and `jq`.

```sh
bash ci/haddock/published/replay.sh
```

The replay checks 11 revision-pinned GitHub links and eight rendered
anchors from the published API 0.1.3.0 README. It rejects both a stale
quickstart redirect with HTTP 200 and a missing anchor. Find the
[recorded responses](https://github.com/black-belt-badger/sec-edgar-api/blob/e529b469dcfe42ffada8db53f8dfd24ba17858bd/ci/haddock/published/responses.json)
at `ci/haddock/published/responses.json` in the source archive.
The locked Haddock tool may need a dependency download on first setup.
The replay uses local responses for all documentation requests.

Pass `--live` explicitly to check the declared Hackage and GitHub URLs
using anonymous HTTPS. This mode checks the live links without running
the synthetic failure cases. Both modes target 0.1.3.0 only.

For 0.1.3.1 check the README and changes independently at each
[release gate](https://github.com/black-belt-badger/black-belt-badger/issues/167).
Compare each linked revision with the corresponding archive file and
check the rendered section. Test the guide paths from both unpackings.
For the hosted package, check source files, Haddock anchors and source
links separately. Record the final URLs and identify any routes that
require permanent publication.

## Review and maintenance

Use the [public API review brief](.agents/agents/haskell-reviewer.md).
Record the base and tested revisions, commands and results, archive digests when
applicable, and any pending checks in the pull request. For documentation
changes, follow the rendered links in the checkout and in the unpacked
source archive. In particular, check that the README, contributor guide,
manual, examples, and assistant entry points still reach their targets.
The [library documentation review](https://github.com/black-belt-badger/sec-edgar-api/issues/19)
uses the offline quickstart and the archive checks above.
Before handoff, [compare intent, integration and publication](.agents/HARNESS.md#preview-project-state).
Keep outstanding acceptance visible even if a closing reference would
close the issue on merge.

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
