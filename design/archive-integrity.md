# EDGAR source archive integrity

[API #21](https://github.com/black-belt-badger/sec-edgar-api/issues/21) covers
both packages. The release tooling now bounds the compressed input it copies
or reads and checks portable permissions on the original TAR entries. The
library APIs and the Client Stack dependency pin are unchanged.

| Checkout | Integrated baseline | Tested packaging revision |
| --- | --- | --- |
| `sec-edgar-api` | `5bfa0dcfb7d632060b50ccdeece24f6764910cf2` | `ef322ade69c93faefc042223149b02638ca0e64d` |
| `sec-edgar-client` | `fd3f5da0de6fd3bfcd80a43026cad2a4e0f9469f` | `1a96e3f1c693c9becdeb83d6cd75f3b8756e5a3e` |

Both checkouts are under `/home/marek/Projects/black-belt-badger/repos`, on
`issue-21-archive-integrity`. API #21's GitHub Development section links
both repository branches. The integrated baselines have successful
six-compiler main runs for [API](https://github.com/black-belt-badger/sec-edgar-api/actions/runs/51061225649)
and [Client](https://github.com/black-belt-badger/sec-edgar-client/actions/runs/51061282458).
This receipt and the Client receipt live outside
the respective sdist manifests so recording the digests does not change
the measured package contents.

## Four build paths

| Package and producer | Validation before staging | Consumer from the staged archive |
| --- | --- | --- |
| API, Stack with forced Hpack | Cabal's `sdist --list-only` plus exact checkout bytes | Installed API compiles the Submissions quickstart and runs all five recorded operations. |
| API, Cabal | Same inventory and byte checks | Same API consumer from a separate build and package database. |
| Client, Stack with forced Hpack | Same checks using the Client checkout and manifest | Offline tutorials and installed Client consumer run. The latter resolves SBUX and checks rejection of an empty User-Agent. |
| Client, Cabal | Same inventory and byte checks | Same Client consumers from a separate build and package database. |

Both verifiers check that Hpack leaves the committed manifest unchanged,
run `cabal check`, execute the shared fixtures, and run the seeded strict
suite in the checkout and in each staged build. The archive builds retain
the compiler-specific Stack lock and check Haddock. API checks the source
pages. Client checks its documentation index with source hyperlinks disabled
by the existing build configuration. Both consumers check that a private
module remains hidden. Client's six checked-in Stack plans still use public
API revision `4904dc8c1c21a92f51cb18a9d3ae500de18754c8`. The two-archive
Cabal consumer described below exercises the tested source pair directly.

The build path requires exactly the regular-file inventory under the expected
package root and compares each file's bytes with a regular file in the
checkout. Explicit directories are optional and must be ancestors of expected
files. For manual digest review, the verifier bounds and copies the input to
a private scratch file, verifies its recorded SHA-256, builds a fresh Cabal
reference, and compares exact normalized paths, kinds, regular-file sizes and
bytes. That path requires the reference directory inventory. The Cabal
archives explicitly record the package root and the Stack archives omit it.
API Stack adds an explicit `src/` ancestor. Client Stack adds six ancestor
directories, under `app/`, `internal/` and `src/`. All regular paths match.
Both Stack archives passed the build path and were rejected before staging
by the stricter manual Cabal-reference comparison. Use the Cabal artifacts
for that review.

## Format, staging and budgets

- Gzip framing is required. Concatenated gzip members are accepted. zlib
  checks each member's CRC and uncompressed size trailer through EOF, and the
  verifier rejects extra data or a damaged or incomplete member.
- TAR accepts regular files (NUL or `0` typeflag) and directories (`5`).
  The parser accepts the POSIX ustar name/prefix form, the GNU ustar magic
  and the empty legacy magic. Paths consist of printable ASCII components
  separated by slashes, with no empty, dot or dot-dot components, backslashes
  or colons. One final slash on a directory is stripped. Duplicate normalized
  paths and file-as-parent paths fail. Other types, including links, device
  entries and extension records, fail.
- TAR header checksums, payload lengths, directory size zero, zero member
  padding, two zero end blocks and whole zero padding blocks after them are
  required. A kind, inventory or byte mismatch fails before staging.
- Validation completes before a new staging directory is made. The verifier
  writes already validated bytes into a fresh tree with the local umask and
  removes that tree if staging raises an exception. TAR ownership,
  timestamps and permissions are discarded when writing the tree. Gzip, TAR, digest,
  comparison, build, test and consumer failures propagate as a nonzero exit.
  The failing archive's consumer does not start after a verification error.

[Arkalos #18](https://github.com/black-belt-badger/arkalos/issues/18) describes
the difference between a file inventory and the archive resource budget.
EDGAR retains 128 total TAR entries including explicit directories,
16 MiB per file, and 32 MiB for the full expanded TAR including padding.
The fixture passes 127 files plus a directory and 128 files alone. It rejects
the same 128-file inventory with an added directory. It also checks the
per-file and expanded TAR boundaries.

[Arkalos #19](https://github.com/black-belt-badger/arkalos/issues/19) documents
how staging can hide an unusable original mode. EDGAR now requires
ordinary octal permission fields, owner read permission for files and owner
read and search permissions for explicit directories. Source files are
consumed as data or passed to the documented compiler and interpreter
commands, so execute bits on regular files are rejected. Special permission
bits are rejected for both kinds. Owner write and group/other read or write
permissions do not determine acceptance. Review compares bytes and kinds
after checking each entry against this policy. Staging applies local
permissions. The fixture accepts modes 0400 and 0500 and stages those entries
as 0600 and 0700 under umask 077. Separate cases reject unreadable files,
executable and special bits, and unreadable or unsearchable directories.

[Arkalos #20](https://github.com/black-belt-badger/arkalos/issues/20) records
the compressed-input gap. EDGAR now limits compressed input to 33 MiB per
archive, including all concatenated members, their headers and trailers.
This gives 1 MiB of headroom above the expanded limit for gzip overhead.
The stream reader and the private copy each enforce that limit and check
EOF at the boundary. The fixture holds expanded content constant, with valid
empty gzip members carrying extra header fields to reach exactly 33 MiB and
one byte above it. This bounds archive input and expanded bytes. It makes
no claim about an elapsed-time deadline for filesystem or decompression
operations.

These decisions are scoped to EDGAR. The measured candidates fit every
budget and their original permissions pass directly. They are suitable for
local release-candidate review after the paired change is integrated and the
final source pair is selected.

## Keeping the tooling aligned

Compare `ci/SourceArchive.hs`, `ci/SourceArchiveFixtures.hs` and
`ci/ReviewArchive.hs` byte for byte across the two reviewed revisions.
Review both diffs together and run both package verifiers. Each package ships
its own checker and fixtures, including the public review entry point, so one
checkout or Cabal archive suffices to replay it. Each package keeps its
own locked build plans and consumers. Both independent reviewers should
inspect both checkouts and the combined change.

## Local verification

Linux used GHC 9.10.3 at
`/home/marek/.ghcup/ghc/9.10.3/bin/ghc-9.10.3`, Stack 3.11.1 (Hpack
0.39.6), Cabal 3.16.1.0, GNU gzip 1.13, GNU coreutils 9.7, system zlib 1.3.1
and the locked Haskell zlib 0.7.1.1. The shared Stack root was
`/home/marek/.stack`. Before running the full checks, both baseline fixture
suites and the updated suites compiled and linked through that compiler and
Stack cache, with the updated fixture executables run from fresh scratch
directories. The manifest and lock selected their dependencies.

```sh
export STACK_ROOT=/home/marek/.stack
export PATH="/home/marek/.ghcup/ghc/9.10.3/bin:$PATH"
export TMPDIR="$(mktemp -d /var/tmp/9rove-marek/edgar-21.XXXXXX)"
stack --system-ghc --no-install-ghc --lock-file error-on-write \
  exec --package zlib -- ghc -Wall -Wcompat -Werror -package zlib -ici \
  -outputdir "$TMPDIR/objects" -o "$TMPDIR/check-archive" ci/ReviewArchive.hs
"$TMPDIR/check-archive" --self-test
EXPECTED_SHA="$(git rev-parse HEAD)" runghc ci/Verify.hs
```

To select another compiler, use
`PATH="/home/marek/.ghcup/ghc/$version/bin:$PATH"` and run
`EXPECTED_SHA="$(git rev-parse HEAD)" runghc ci/Verify.hs "$version"`.
For the standalone checker, add `--stack-yaml "ci/stack/$version.yaml"` to
the Stack invocation and use a separate object directory and executable
per version. Each plan and lock is part of the checkout.

Both packages completed the full verifier on GHC 9.2.8, 9.4.8 and 9.10.3.
Each run passed 27 examples in the checkout and 27 in each archive, with
Haddock and installed consumers. Standalone checkers compiled with
`-Wall -Wcompat -Werror` and passed the fixtures on all six supported
compilers (also 9.6.7, 9.8.4 and 9.12.4). The extra full-verifier runs
stopped during 9.6.7 dependency compilation after recording the three
completed versions. The full hosted candidate matrix is pending.
See `verify-<version>.log` and `strict-fixtures-<version>.log` in the
package log directories below.

With each fresh Cabal candidate the compiled review command accepted the
recorded digest and staged the intact archive. For each package, an altered
copy replaced the first character in `README.md` with `X` (same length).
GNU `gzip -dc`, `tar --delete`, `tar -rf` and `gzip -nc` changed that member
in the archive. Review with the intact digest failed on SHA-256. Review with
the altered file's own digest failed on the README byte comparison, and
`--check-source` failed on the same comparison. All six commands exited
nonzero and left their proposed staging paths absent. Repacking each
intact README with TAR mode 000 and the same bytes also failed both entry
points before staging. The baseline source checkers accepted those archives
and staged each README as mode 0644 under umask 022. Both Cabal archives
independently ran the packaged
`scripts/ReviewArchive.hs --self-test` through Stack with zlib.

The GHC 9.10.3 logs and standalone checkers are in
`/var/tmp/9rove-marek/edgar-21.candidate.sec-edgar-api.j3OTjf` and
`/var/tmp/9rove-marek/edgar-21.candidate.sec-edgar-client.xA26Cz`.
The corresponding package directories retain the staged builds, Haddocks,
consumers and tarballs under `.stack-work/verification/9.10.3-kyF2Ug`
and `.stack-work/verification/9.10.3-88mvZB`, respectively.

| GHC 9.10.3 artifact | Files + dirs | Gzip bytes | Expanded bytes | SHA-256 |
| --- | ---: | ---: | ---: | --- |
| API Stack | 47 + 13 | 41399 | 180736 | `9585250ead85b50b33f201f69c915338046ae80d23d1569ce19da687d13332c3` |
| API Cabal | 47 + 13 | 41677 | 180736 | `d61653847156d66781a62c15618f64caf1a1e1e426ea1ec3e3d2e15bb8c3dd46` |
| Client Stack | 71 + 20 | 49105 | 235008 | `89789577338c4f0e034b2bf1057c5f8aced87831eecb04e61cc5d9d288a25618` |
| Client Cabal | 71 + 15 | 50062 | 232448 | `f3b943e586a0572bb627a27357783ce3378282b66202ea682b799cbb79aba63e` |

The baseline archives measured 39,576 to 48,263 compressed bytes.
Every measured baseline and tested archive had regular mode 0644 and
explicit directory mode 0755. Counts came from `tar -tvzf`, expanded
sizes from `gzip -dc | wc -c`, and digests from `sha256sum`.

The Client manual's separate Cabal application built from the two Cabal
archives in a clean project directory, with its documented dependency
constraints and the cached package index and dependencies. Cabal's
`plan.json` records both EDGAR libraries as local tarballs and resolves
`text-iso8601-0.2.0.0`, `crypton-x509-1.11.1` and
`crypton-x509-validation-1.11.0`. From the fresh project directory, the
replay used the three files from the packaged Client responses.

```sh
fixture="$PWD/sec-edgar-client-0.1.0.0/examples/responses"
cabal run --offline -j2 filing-replay -- \
  "$fixture/recent-eight-k.json" "$fixture/primary-eight-k.htm" "$fixture/submissions.json"
```

It printed
`Read 137 fixture bytes`, `No readable 8-K`, `Recorded HTTP 503` and
`Missing primary document: no archive request`. The project, solver plan,
log and executable are under `/var/tmp/9rove-marek/edgar-21.cabal-pair.9SgNdq`.

## Release follow-up

Carry this receipt into [API #7](https://github.com/black-belt-badger/sec-edgar-api/issues/7),
[Client #4](https://github.com/black-belt-badger/sec-edgar-client/issues/4) and
the shared [API #20](https://github.com/black-belt-badger/sec-edgar-api/issues/20)
check. Add the durable backlink from both candidate tickets once the receipt
has a published Git commit URL. Local archive digests describe the tested
artifacts, and the candidate tasks still own selection and generation from
the final integrated source pair, hosted head and merge checks, independent
review, the release manifest, approved Hackage candidate download and digest
review, and post-index consumer checks.
