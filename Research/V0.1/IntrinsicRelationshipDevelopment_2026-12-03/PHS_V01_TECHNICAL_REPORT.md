# PHS V0.1 intrinsic relationship development: measured result

IR01–IR12: 12 PASS, 0 PARTIAL. One existing G reached generation 3 after independent-process continuation; original Δ_PHS remains **BLOCKED**. Ordinary composition explains the finite correctness. Previous sealed capabilities remained 16/16. Prediction coverage across 12 family/size points was 10/12, MAE 2.604167 percentage points.

| Control | Status | Sealed | Generations | Interpretation |
|---|---|---:|---:|---|
| historical_fixed_NVProgram | PARTIAL | 8/16 | 0 | Fixed candidate population lacks ordered composition; best training hits 18/32. Different candidate grammar, no speed comparison. |
| historical_OpenEndedLearner | NOT RUN | 0/0 | 0 | Historical grid-route learner has different input and primitive grammar; direct same-task comparison would violate equal-capability control. |
| ordinary_function_composition | PASS | 16/16 | 0 | Same primitives, training rows, depth and operation budgets; no accepted persistent generation. |
| ordinary_typed_graph_execution | PASS | 16/16 | 0 | Same primitives, training rows, depth and operation budgets; no accepted persistent generation. |
| existing_reuse_without_commit | PASS | 16/16 | 0 | Same primitives, training rows, depth and operation budgets; no accepted persistent generation. |
| deterministic_bounded_search | PASS | 16/16 | 0 | Same primitives, training rows, depth and operation budgets; no accepted persistent generation. |
| experimental_intrinsic_development | PASS | 16/16 | 1 | Same output with one accepted local generation; ordinary composition also solves it. |

Fixed NVProgram and historical OpenEndedLearner do not share this composite graph grammar; no same-task speed claim is drawn from them. The fair typed controls receive the same graph, training cases, primitives, depth and operation budgets. Ordinary typed composition solves the target; local development adds persistence and retention checks.

| Method | Complete learning median / P95 / SD ms | Complete inference median / P95 / SD ms | Candidate evaluations | Stored bytes |
|---|---:|---:|---:|---:|
| ordinary_typed_search | 39.094167 / 39.285250 / 0.185753 | 1.631458 / 1.689833 / 0.026071 | 560 | 9214 |
| deterministic_search | 73.738375 / 74.171667 / 0.211954 | 1.629375 / 1.702083 / 0.028850 | 1360 | 9214 |
| intrinsic_development | 83.334083 / 84.713542 / 0.530405 | 1.651916 / 1.742125 / 0.033268 | 1360 | 13938 |

`BENCHMARK_RESULTS.csv` contains 21 seven-run Release rows with acquisition, verification, admission development, prediction recomputation, indexing, persistence, inference including applicability and cached prediction lookup, learning, primitive operations, process peak RSS and serialized state. Intrinsic storage is measured from the actual checksum-protected snapshot; ordinary rows serialize their transient graph and selected path. RSS is a process high-water mark, not per-run allocation. A general efficiency advantage is not established.
