# Phase 04 research gates

| Gate | Status | Basis and limit |
|---|---|---|
| SA4-01 Baseline | PASS | Preserved executable and pre-edit measurements. |
| SA4-02 Legacy arithmetic/token safety | PARTIAL | SA-009/010/011 remain open on historical callers. |
| SA4-03 Computational profiling | PARTIAL | Actual CV/CL counters and on/off timing; parser internals and allocations incomplete. |
| SA4-04 Checkpoint cost | PASS | Same-transaction stage timing identifies duplicate restore. |
| SA4-05 Persistence optimization | PASS | 100 interleaved saves per mode; identical committed bytes and restore. |
| SA4-06 Interrupted writes | PASS | Five SIGKILL stages restored complete old/new state. |
| SA4-07 Stale temps/concurrency | PASS | Native cleanup and same-target rejection tests. |
| SA4-08 Allocation sources | PARTIAL | Process RSS and ownership audit; no allocator trace. |
| SA4-09 Copy reduction | PARTIAL | One duplicate parse removed; allocation bytes unmeasured. |
| SA4-10 G/evidence integrity | PARTIAL | Scaling and restores pass; full storage/compaction proof absent. |
| SA4-11 Index consistency | PARTIAL | Load/conflict/stress evidence; no exhaustive index equivalence. |
| SA4-12 Independent verification | PASS | Two-area/reference native and instrumented evidence. |
| SA4-13 Candidate fairness | PARTIAL | Continuous-insertion regression; wait-age distribution unmeasured. |
| SA4-14 Scaling | PASS | Equivalent 100/1,000/10,000 learning and inference-only workloads. |
| SA4-15 CPU/MLX | NOT RUN | No equivalent MLX symbolic kernel or justified numerical workload. |
| SA4-16 Compatibility/retention | PASS | 90/90 PHCL and SD/SR/CA/EDL retention. |
| SA4-17 Architecture/tests | PASS | 57/57 Release XCTest and protected architecture. |
| SA4-18 Publication integrity | PASS | Sanitized diff, phase and complete root manifests checked; remote head verified after push. |

**10 PASS, 7 PARTIAL, 0 FAIL, 0 BLOCKED, 1 NOT RUN.** Original Delta_PHS and live cardinality are separately BLOCKED.
