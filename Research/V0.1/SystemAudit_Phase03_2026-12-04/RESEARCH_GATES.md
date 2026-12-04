# System audit Phase 03 gates

| Gate | Status | Measured basis or limit |
|---|---|---|
| SA3-01 Baseline | PASS | Phase 02 head and 41/41 native baseline verified; SD checkpoint hash preserved. |
| SA3-02 Arithmetic | PARTIAL | Exact checked operations and 1,000 seeded properties pass; historical unchecked operators remain. |
| SA3-03 Legacy token paths | PARTIAL | Active paths checked; older nonthrowing/nonoptional wrappers remain. |
| SA3-04 Failure propagation | PARTIAL | Current failure fixtures pass; full legacy caller migration incomplete. |
| SA3-05 Learning transactions | PARTIAL | Six reproduced defects fixed; exhaustive CL and historical fault matrix absent. |
| SA3-06 G identity/version | PASS | Invalid version rejected; 90/90 available PHCL checkpoints pass semantic replay. |
| SA3-07 Rollback/dependencies | PARTIAL | Injected precommit rejection and concept rollback pass; exhaustive dependencies unproven. |
| SA3-08 Candidate isolation | PASS | Eight-point selection, candidate-specific evidence, separate development and bounded queue pass. |
| SA3-09 Independent references | PARTIAL | Alias/reversal and half-consensus checks pass; correlated semantic errors remain possible. |
| SA3-10 Interrupted persistence | PARTIAL | Five SIGKILL stages restore old/new valid state; stale temp and power loss unresolved. |
| SA3-11 Historical compatibility | PASS | 90/90 available PHCL checkpoints restore, roundtrip and continue learning; other formats absent. |
| SA3-12 Long-running reliability | PASS | 100/1,000/10,000 deterministic learning and inference-only operations pass. |
| SA3-13 Exploration/fairness | PARTIAL | Seeded 20% proposal rate and one-slot queue pass; continuous-insertion fairness unresolved. |
| SA3-14 Capability retention | PASS | SD, SR, CA, EDL and experimental cardinality counts match prior measurements. |
| SA3-15 Native tests | PASS | Release XCTest 51/51, including all prior 41. |
| SA3-16 Comparable cost | PARTIAL | Cold/warm and write medians/P95 measured; admission not isolated. |
| SA3-17 Architecture | PASS | Seven components and original equations retained; mathematical blockers not promoted. |
| SA3-18 Public integrity | PASS | Sanitized evidence and complete phase/root SHA-256 coverage verified. |

Totals: **9 PASS, 9 PARTIAL, 0 FAIL, 0 BLOCKED, 0 NOT RUN**. Separately, live relation cardinality SA-002 and original Δ_PHS remain **BLOCKED**. Historical CC14/CD11 remain **FAIL** and were **NOT RUN** as complete suites in this phase.
