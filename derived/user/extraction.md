# Extract one sequence without changing the bytes

If sequences arrive as 7 then 3, does asking for 4 give the fourth block?

[API-18.r1](../developer/API-18.r1.md) · [API-19.r1](../developer/API-19.r1.md) · [USE-03](../developer/USE-03.md)

## What to expect

Use `parseSubmission` with the expected accession and unchanged bytes. Inspect `submissionDocuments` in source order. `selectDocument 3` finds sequence 3. `documentBlock` includes the wrapper and line endings. `documentText` preserves the bytes inside the TEXT markers. The fixture is assembled locally in the spec.

## Reproduce from the archive root

Read offline with no tools. To run the example, use the provided source tree with GHC 9.10.3, Stack 3.11.1 and the locked LTS 24.67 dependencies already prepared. The first dependency build may need network access. The replay uses local inputs.

```sh
stack --system-ghc --no-install-ghc --lock-file error-on-write test --test-arguments=--seed=9124
```

From `test/SubmissionSpec.hs` in this archive

```haskell
  it "[slice-exact] selects sequence 3 and preserves its complete block and exact payload" $ do
    Right sub <- pure (parse two)
    fmap documentBlock (selectDocument 7 sub) `shouldBe` Just a
    fmap documentBlock (selectDocument 3 sub) `shouldBe` Just b
    fmap documentText (selectDocument 3 sub) `shouldBe` Just payload
  it "[slice-gap] returns no document for sequence 4" $ do
    Right sub <- pure (parse two)
    selectDocument 4 sub `shouldBe` Nothing
```

### Recorded result

Excerpt from the earlier replay at `df97283e0e25f06a1f637f3231eef2ab400b6d1b`.

```text
[parse-order] preserves nonascending sequences, repeated type and optional fields [✔]
[slice-exact] selects sequence 3 and preserves its complete block and exact payload [✔]
[slice-gap] returns no document for sequence 4 [✔]
```

## What could change the result?

Sequence 4 returns `Nothing`. A malformed later block rejects the entire parse, even after a successful fetch. The separate historical 104-block study needs external recordings. This example needs none.

Archive inputs include `test/SubmissionSpec.hs`.

The linked model guides and `./ci/check-submissions` require a Git checkout. Use the command above in the archive.

[All tasks](index.md) · [Owner index](../developer/index.md)

---

Generated from `design/requirements/` and `design/evidence/` with `node scripts/derive.mjs --offline --write`. `sec-edgar-api-0.1.3.1` source archive.
