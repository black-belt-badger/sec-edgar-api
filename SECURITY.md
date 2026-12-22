# Security policy

Report issues in response decoding, request preparation or archive URL
validation here. The
[Client security policy](https://github.com/black-belt-badger/sec-edgar-client/blob/4e6e58420dbc2ca001f841c39d373b07a5be5aeb/SECURITY.md)
covers request identification and filing transport.

Send suspected vulnerabilities privately to
[Marek Dudek](mailto:marek.dudek@gmail.com), or use GitHub's private
vulnerability reporting if enabled on the repository. Include the package
version or commit, affected operation, impact and a minimal offline
reproducer. Keep credentials, private requests or responses, and details
that would expose users out of public issues.

The maintainer will review impact and coordinate disclosure with the reporter.

The checked examples use attributed SEC response excerpts. Use synthetic
data for new security reproducers.

For Cabal projects using Aeson with `text-iso8601`, require
`text-iso8601 >= 0.1.1.2` in the project constraints. The checked Stack plan
already uses the patched parser. [HSEC-2026-0007](https://haskell.github.io/security-advisories/advisory/HSEC-2026-0007.html)
