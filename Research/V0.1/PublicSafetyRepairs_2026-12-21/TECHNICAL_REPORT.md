# PHS V0.1 public-source safety repairs — technical report

Executed 2026-12-21 from public head `a6a2f07b96308334a106c1df9f98c2188f160e81c0eed3a1c0e9d53f2856f190`. Work remained in Swift and within V0.1. Original equations, six frames, owner artifacts and historical research directories were preserved. Original `Δ_PHS` remains **BLOCKED**. Live relation cardinality SA-002 remains **BLOCKED**. Stage B/C training and 100,000-operation scaling were not started.

## Why this repair exists

Phase 01–06 published defect registries and claimed private repairs. The public checkout still contained the original V0.1 `Core.swift` (`cb22678243178b7243cfefdef70acda01135191561551e80d81dbb81bd35349f`). Confirmed public-source defects were reproduced on that tree and repaired here so the published executable fails closed.

## Repairs

- **SA-003 / SA-004.** `selectIfAvailable` now ignores scores outside 0...100. `Score` decoding requires a canonical rational with `d > 0`. Exact eight-point eligibility uses 128-bit products and a 192-bit bound, so large denominators no longer trap. Unrepresentable checked subtraction returns `nil`.
- **SA-005 / SA-009 / SA-010 / SA-011.** Tokenizer pair, encode, decode, timestamp, conversion, verification and route-key operations have checked forms. Invalid children and unknown IDs fail without dictionary mutation. Learning callers in independent verification, adaptive development and OpenEnded acquisition use the checked APIs. Legacy nonoptional wrappers remain and still trap or fall back; they are compatibility APIs, not general-purpose safe entrypoints. macOS 14 has no `Int128`, so exact products use the new `WideInt` helpers.
- **SA-013 / SA-017.** Evidence append is checked. `Engine.observe` returns `false` without mutation when capacity is exceeded. `Engine.answer` rejects an invalid input shape before token allocation.
- **SA-001 / SA-012 / SA-014 / SA-015 / SA-016 / SA-019 / SA-020.** Conflicted keys abstain on parser and composed routes. Continuous acceptance learns a typed fact before appending evidence and leaves the snapshot unchanged when typed learning fails. In-place `/load` copies `evidenceBuckets` and clears the stale trace. Restore rejects rule version `< 1`. Consensus arena and computation counters commit only after a complete result. Pair resolution requires adjacent computation IDs. Answer rebuilds derived fact indexes from authoritative `CVEngine` facts.

`SA-018` is recorded as **NOT PRESENT IN PUBLIC SOURCE**: this checkout has no `Phase03Persistence.swift` lock/symlink implementation.

## Historical protection adapter

Protected historical drivers still require matching BEFORE hashes. After these source repairs, a strict rerun classifies NV and Adaptive as `invalid` and Constraint as a source-hash mismatch. Setting `PHS_ALLOW_HISTORICAL_PROTECTION_MISMATCH=1` continues the current scientific rerun, prints a classified-mismatch line, and does not rewrite BEFORE manifests. Historical directories in this publication were not rewritten.

## Executed validation

CPU Release `--safety-checks`: **14 PASS, 0 FAIL**. Default V0.1 CLI passed. OpenEnded, Graph, Relational, memory, Fundamental, integrated, structural, adaptive-task, sustained, policy, restart, validation-audit and intrinsic suites passed in a disposable workspace. Current historical reruns with the compatibility adapter: NV 14 PASS/1 PARTIAL; Adaptive 13 PASS/2 PARTIAL; Constraint sealed 192/192; CHAT 14 PASS/3 PARTIAL/0 FAIL; CL 9 PASS/3 PARTIAL/0 FAIL; CC 12 PASS/2 PARTIAL/0 FAIL; CD 11 PASS/4 PARTIAL/0 FAIL; IR 12 PASS. Those current CC/CD counts do not rewrite the historical CC14 and CD11 FAIL records. Optional MLX equivalence was **NOT RUN**. Public XCTest targets from the private Phase 06 tree are not in this package.

## Scope

This is a public-source safety and current-rerun repair. It does not define original `Δ_PHS`, establish live cardinality, claim a unique performance advantage, or convert historical FAIL/PARTIAL classifications into new mathematical results. Arbitrary direct calls to retained nonoptional Score and Tokenizer operators remain unsafe.
