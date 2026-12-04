# PHS V0.1 — Integrated system audit Phase 05

Executed locally 2026-12-04 from private LanguagePilotWork. Public starting head `282605041283634a6bba3094c36aadd5123a5e368123630d5a8ee0d90f7e0c8e`. The Phase 04 Release executable, source hashes and all 90 checkpoint input hashes were preserved before edits. Baseline XCTest was 57/57; final Release XCTest is 61/61. Original PHS equations, seven components, six frames, G identity and mathematical blockers remain unchanged.

## Confirmed implementation repairs

SA-018: a symlink alias selected a second lock inode and could replace the alias while the canonical target was locked. The native test failed twice before repair. Persistence now resolves the target before lock and rename. The test and independent-process lock/SIGKILL/retry experiment pass; this proves the tested symlink form, not hardlink/case-folding equivalence or power-loss durability.

SA-019: independent area references from two different queries could be packed into a seemingly valid pair. The pre-repair native test failed. Pair resolution now requires adjacent area-1/area-2 computation IDs from one contiguous transaction. Valid pairs and cross-query rejection pass. References still lack stored query/candidate/version ownership, so the guarantee is bounded by the transaction invariant.

SA-020: direct mutation of `CLRuntime.conversation` left CL forward/inverse fact indices stale. Two assertions failed before repair. A count/generation guard now refreshes derived indices at CL entrypoints. Full keys and lookup values match a separately constructed authoritative-fact scan after learning, duplicate, rejection, contradiction, correction, structural and concept admission, rollback, restore, in-place load and direct CV mutation. Candidate dependencies were not exhaustively compared.

## Integration and compatibility

All 90 available PHCL-v1 checkpoints retained their SHA-256 input hashes and passed restore, semantic roundtrip and continued learning in separate child processes. Five current SIGKILL stages returned complete old/new state. Four bounded candidate arrival/budget/cap configurations drained; maximum observed wait was 12 turns and duplicate scheduling zero. These measurements do not establish universal starvation freedom. Full CC01–14 and CD01–15 reruns match baseline: CC 11 PASS/2 PARTIAL/1 FAIL and CD 10 PASS/4 PARTIAL/1 FAIL. CC14 and CD11 remain historical assertion failures. SD retention is 40/40 answerable, 20/20 negative abstentions and 56/60 complete.

The prehashed fresh integrated fixture contains 12 transactions. Singleword training passed 6/12: unseen multiword fact intake failed, cascading into answer, duplicate, correction-history and continued-learning failures. Independent multiword training examples, excluding sealed names/values, passed 12/12. This is evidence of limited sample transfer, not grounds to erase the negative condition. The fixture checks Unicode, response construction, conflict, rollback of old fact, restore, continued learning and unsupported-input rejection within its scope.

## Remaining risks

SA-009 nonoptional Score arithmetic, SA-010 nonoptional token wrappers and SA-011 silent `Tokenizer.encode` fallback remain OPEN in older reachable routes. `LEGACY_CALLER_COVERAGE.csv` records identified source sites and route classes; it is a source call-site inventory, not a verified dynamic call graph. No claim of complete migration is made. Checked active conversational and Engine routes are retained. SA-002 live cardinality and original Δ_PHS remain BLOCKED. The owner decision document names the missing semantics without implementing substitutes.

The current 100/1,000/10,000-operation deterministic workload passed all six learning/inference rows; 10,000 learning had 1,005 active/1,000 inactive facts, 7,941 compositions, one G ID, 932,490 checkpoint bytes, 78,938,112-byte peak process RSS, 0.011042 ms median, 2.404334 ms P95 and 4.065083 ms P99. RSS is process-wide and not structure ownership. The 100,000 extension was not justified while SA-009–011 and sparse transfer remain unresolved. CPU/MLX symbolic equivalence is NOT RUN because no equivalent supported workload exists. The instrumentation still omits parser lexical/binding internals, candidate generation/admission stage timings and allocation counts; complete resource attribution is PARTIAL.

Matched preserved-executable runs show a small Phase 04 P95 increase against Phase 03 in this sample, but the previous 2.971125 ms P95 did not recur. The workload combines corrections, restores and answers, so causality is not established. No optimization was retained in Phase 05 beyond the three correctness repairs.

The private report contains source/checkpoint hashes, per-file process results and implementation tests. The public copy contains aggregate measurements and sanitized findings only. Independent public source-level and checkpoint reproduction is unavailable by policy. Overall readiness is **PARTIAL — FURTHER REPAIR REQUIRED**.
