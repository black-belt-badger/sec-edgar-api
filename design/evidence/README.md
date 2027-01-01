# Review records for [sec-edgar-api #108](https://github.com/black-belt-badger/sec-edgar-api/issues/108)

The historical evidence comes from the local review on 1 January 2027.
The [original receipt](https://github.com/black-belt-badger/sec-edgar-api/blob/e529b469dcfe42ffada8db53f8dfd24ba17858bd/design/evidence/receipt.json)
preserves the 0.1.3.0 projection. For [#109](https://github.com/black-belt-badger/sec-edgar-api/issues/109)
`version`, `inputs`, `build` and `plan` describe the 0.1.3.1 projection and
its resolved profile. The earlier commands, logs, `proofPlan` and trace
remain historical. See [BBB #167](https://github.com/black-belt-badger/black-belt-badger/issues/167)
for the separate release checks.
The accepted EARS revision was `8f5d635b7ea6fe9c76994858077969ac4c7f38f1`.
The earlier executable checks ran at `df97283e0e25f06a1f637f3231eef2ab400b6d1b`.
Use the owning issue for the review and the [authority guide](../requirements/README.md)
for dated decisions. Historical hashes identify earlier runs only.

* `authority.tsv`, `qualified.tsv` and `obligations.tsv` preserve independent
  comparisons from the EARS review. They map source and owner to revision,
  declaration to decision, and invocation to scope and check. Clause hashes
  cover trigger, response, counterexample and limit, joined with tabs.
* `exports.tsv` is the GHC surface. `trace.tsv` records source hashes and
  constraints at the earlier check. `declarations.tsv` assigns compiler
  records to those contexts. See [the profile](../../ci/liquid/README.md)
  for exclusions. `cases.tsv` keeps family, key and reviewed selection
  together. A repeated spelling in another family cannot stand in for it.
* `tasks.json` selects runnable source regions and recorded output excerpts.
  `events.tsv` lists the observed replay path. The independently checked
  edge list in `receipt.json` limits the diagram to that path.
* `receipt.json` records prior commands with their log digests, both plans,
  the review window and the input hashes for this projection. The inputs
  include the current package descriptors and documentation. These can
  differ from the earlier proof inputs. The archive members list starts
  from the two reviewed distributions and includes the new maintained
  files. Generated members come from the renderer. The enclosing commit,
  archive hashes and final rerun logs belong in a separate review receipt.

Use the [edit map](../../.agents/HARNESS.md) from a checkout. Demonstrate
the affected case and a healthy neighbor on the new revision. Compare
fresh GHC, component, declaration, case and archive inventories both ways
before replacing snapshots or changing pins. Preserve the prior revision
and record omissions. Verify the review window against the actual date
before relying on the evidence. Reproduction checks the explicit as-of
date so a later build can reconstruct a historical view without a clock.
