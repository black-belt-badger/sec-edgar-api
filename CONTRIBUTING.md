# Contributing to sec-edgar-api

Discuss substantial API changes before opening a focused pull request.
Retain the typed prepared-operation contracts and document user-visible
changes in the [changelog](CHANGELOG.md).

Use GHC 9.10.3, Stack 3.11.1 and Hpack 0.39.6. Edit `package.yaml`, regenerate
`sec-edgar-api.cabal` with `hpack --force` and follow the
[development workflow](WORKFLOW.md). Add Hspec coverage through public
imports, use local responses, and keep SEC traffic and
personal contact information out of automated tests.

Preserve attribution when updating the [recorded fixtures](examples/responses/README.md).
Use the [security policy](SECURITY.md) for private reporting.
