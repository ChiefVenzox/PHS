# PHS V0.1 independent verification: measured result

Fifteen focused cases: 14 PASS, 1 PARTIAL. Original Δ_PHS remains **BLOCKED**. Prediction coverage 22/35, MAE 6.786571 percentage points. The independent binary-error formula matched controlled simulation within finite sampling variation; identical systematic errors produced incorrect consensus. The third calculation was conditional, and PHS-O retained exact maximum and eight-point learning eligibility.

| Strategy | Correct outputs / 128 | Unresolved / 128 | Third activations / 128 | Full inference median / P95 / SD ms | Calculations |
|---|---:|---:|---:|---:|---:|
| single | 95 | 0 | 0 | 2.253250 / 2.341042 / 0.036211 | 128 |
| two_sequential | 84 | 16 | 0 | 4.494875 / 4.571209 / 0.063164 | 256 |
| two_concurrent | 84 | 16 | 0 | 5.789417 / 6.028459 / 0.089081 | 256 |
| three_unconditional | 95 | 0 | 128 | 6.759334 / 6.875375 / 0.058428 | 384 |
| conditional_third | 95 | 0 | 16 | 4.778375 / 4.808792 / 0.044940 | 272 |
| predicted_schedule | 95 | 0 | 16 | 9.419500 / 9.559209 / 0.081297 | 272 |

Benchmark methods: 7 Release repetitions per strategy, two equal-availability candidates, the same 64 validation inputs per candidate, identical injected fault positions, equal candidate budgets and the same training evidence available. The single-area control lacks voting by definition; the two-area controls report disagreement as unresolved; three unconditional and conditional strategies use the same three implementations. The prediction schedule evaluates all candidates and includes its prediction cost. All 42 raw rows record G resolution, prediction, first-two calculation, consensus, third computation, full inference, development, candidate count, primitive operations, process peak RSS and complete checksummed state size. `ru_maxrss` is a process high-water mark, not isolated per-run allocation. The `alternative_ms` column is zero because this cost fixture has no failed recursive candidate; NV09 measures alternative behavior separately. The finite bit workload does not establish GPU or general speed superiority.

Original mathematical operators, area field encoding and local development law remain unresolved; independent state is distinct from statistical independence. See specifications, reliability audit, controls, failures, gates and decision register in this directory.
