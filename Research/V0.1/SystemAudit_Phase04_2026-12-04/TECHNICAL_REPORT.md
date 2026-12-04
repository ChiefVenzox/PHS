# PHS V0.1 — System audit Phase 04

Executed 2026-12-04 from public baseline `4803eea03efa256473ac51d18ec000ae5ccaa137a51863873bf322ab70d3c1d7`. This publication reports computational profiling, memory and persistence optimization in the private Swift V0.1 implementation. No private source, checkpoints or datasets are included.

## Persistence optimization

The preserved pre-edit Release binary reproduced a 50.556 ms median validated checkpoint save in a separate run. The controlled Release A/B experiment interleaved 100 saves per mode on the same historical checkpoint after five warmups each. Both modes used the same binary and staged-save protocol. A repeated the full restore/canonical validation after exact temporary-file readback; B reused validation of the identical immutable bytes. A measured **53.275 ms median, 62.123 ms P95, 78.968 ms P99**. B measured **31.632 ms median, 35.336 ms P95, 39.238 ms P99**. The paired-workload median reduction is 40.6%. The pre-edit run and plain atomic writing of existing bytes are contextual results with different operation scopes.

Initial snapshot serialization cost 9.36 ms median and first restore/canonical validation 21.24 ms in A. The duplicated restore cost 21.35 ms. B still serializes, validates by restore/resnapshot, writes and synchronizes a temp file, reads it back, compares every byte to the validated snapshot, and replaces under a per-target lock. The second restore would receive the same bytes; skipping that deterministic duplicate is the stated equivalence argument. Native fault tests and five child-process SIGKILL stages preserved a complete old or new checkpoint. Concurrent same-target saves are rejected and stale temp cleanup is scoped to the locked target. Power-loss durability was **NOT RUN**.

## Computation and memory

On a single-fact CV fixture, 100 instrumented asks had 0.01552 ms median total versus 0.01479 ms uninstrumented. Relationship resolution cost 0.00875 ms median and independent verification 0.00260 ms. Actual counters recorded 200 independent area evaluations and 200 reference stores across 100 instrumented CV asks. An SD-checkpoint CL fixture measured 0.24535 ms instrumented versus 0.24456 ms uninstrumented; the CL and CV fixtures are different workloads. Parser-internal lexical lookup, argument binding, candidate generation and structural admission timing were not instrumented. The profile is **PARTIAL**.

The deterministic Phase 03 workload passed at 100, 1,000 and 10,000 operations, each followed by inference-only runs. At 10,000 learning operations: 1,005 active facts, 1,000 inactive facts, 7,941 token compositions, a 932,490-byte checkpoint, 76,136,448-byte peak process RSS, 0.012083 ms median latency, 2.971125 ms P95 and 11.473416 ms P99. Process RSS includes code, runtime, temporary data and allocator-held pages; it does not establish a leak or isolate PHS object ownership. No unproved G/evidence compaction or index rewrite was retained.

## Fairness, compatibility and limits

Eligible pending candidates now have monotonic insertion order. A native test inserts new candidates during one-at-a-time development and confirms that earlier pending candidates continue to receive opportunities. Queue-age distributions and long-run fairness remain unmeasured. The exact valid-score maximum and eight-point eligible set, independent calculation areas/references, seven PHS components, six directional frames and original equations remain protected.

Final Release XCTest passed **57/57**. All **90/90** available PHCL-v1 checkpoints restored, semantically roundtripped and continued learning. SD retained **40/40** answerable, **20/20** abstentions and **56/60** complete; SR **20/20+4/4**, CA **16/16**, corrected EDL **58/66**, and isolated experimental cardinality **20/20 observations + 20/20 answers**. Historical CC14 and CD11 remain **FAIL** and full suites were **NOT RUN** in this phase. SA-009/010/011 remain **OPEN** in older arithmetic/token routes. Live cardinality and original Delta_PHS remain **BLOCKED**. The 100,000-operation extension, MLX comparison, Stage B/C and Phase 05 were **NOT RUN**.

See [measured save stages](PERSISTENCE_STAGE_TIMINGS.csv), [A/B benchmark](BENCHMARK_BEFORE_AFTER.csv), [scaling](SCALING_RESULTS.csv), [operation counts](OPERATION_COUNTS.csv), [gate ledger](RESEARCH_GATES.md) and [publication scope](PUBLICATION_SCOPE.md).
