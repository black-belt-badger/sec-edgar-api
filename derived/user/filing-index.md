# Choose the primary document or the complete filing

A filing displays 0001.txt. Which link is safe to use, and what if the primary name is blank?

[API-09.r2](../developer/API-09.r2.md) · [API-15.r1](../developer/API-15.r1.md) · [API-16.r1](../developer/API-16.r1.md) · [API-17.r1](../developer/API-17.r1.md) · [API-02.r2](../developer/API-02.r2.md)

## What to expect

For the recorded Starbucks SC 13G/A (issuer 829224, accession 0000017283-01-000271), the sequence-1 link points to owner 17283. Only five exact tuples receive a correction without a lookup. An ordinary or nested name gives a candidate. A blank name gives no primary URL.

To check an original 0001.txt, use `preparePrimaryDocumentIndex`. Verify one matching sequence-1 row. For complete text, even with a blank name, use `prepareCompleteSubmissionIndex` and the unique complete row instead. Each decision is independent. The API prepares requests. Here the tests supply the index bytes.

For example, the blank-name 1996 fixture resolves to `0000021344-96-000006.txt`. Use the link with `prepareCompleteSubmission`. Require HTTP 200 for both complete operations and the indexed length and matching header for the body. Continue to [extract a sequence](extraction.md).

## Reproduce from the archive root

Read offline with no tools. To run the example, use the provided source tree with GHC 9.10.3, Stack 3.11.1 and the locked LTS 24.67 dependencies already prepared. The first dependency build may need network access. The replay uses local inputs.

```sh
stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124
```

From `test/DocumentIndexSpec.hs` in this archive

```haskell
  it "[complete-flat] resolves the advertised flat link with a blank primary" $ do
    (op, html) <- completeIndexFixture
    expectArchiveGet "/Archives/edgar/data/21344/000002134496000006/0000021344-96-000006-index.htm"
      (operationRequest op)
    Right link <- pure (interpretResponse op status200 html)
    completeSubmissionUrl link `shouldBe` "https://www.sec.gov/Archives/edgar/data/21344/0000021344-96-000006.txt"
```

### Recorded result

Excerpt from the earlier replay at `df97283e0e25f06a1f637f3231eef2ab400b6d1b`.

```text
[ownership] [primary-owner] matches the recorded sequence-1 index href for 0000017283-01-000271 [✔]
primary-no-table [✔]
complete-bad-utf8 [✔]
[complete-flat] resolves the advertised flat link with a blank primary [✔]
[fetch-opaque] prepares the advertised GET and returns exact bytes before enumeration [✔]
```

## What could change the result?

Try removing the document table or corrupting the UTF-8. Both lookups reject the bad index as `InvalidPayload`. The intact response succeeds. A valid primary row cannot replace missing complete evidence. The individual size remains unresolved. In one observation the index showed 7,682 bytes, the original block 7,691 and its text 7,477.

Archive inputs include `test/fixtures/filing-index/0000017283-01-000271.htm`, `test/fixtures/filing-index/0000021344-96-000006.htm`.

The linked model guides and `./ci/check-submissions` require a Git checkout. Use the command above in the archive.

[All tasks](index.md) · [Owner index](../developer/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
