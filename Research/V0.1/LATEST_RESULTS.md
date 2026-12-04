# Latest PHS V0.1 results

Newest research: [System audit Phase 04](SystemAudit_Phase04_2026-12-04/TECHNICAL_REPORT.md), executed 2026-12-04 from public head `4803eea03efa256473ac51d18ec000ae5ccaa137a51863873bf322ab70d3c1d7`.

- Interleaved Release validated saves on the same checkpoint: repeated-restore control **53.275 ms** median; validated byte-reuse **31.632 ms** median over 100 saves per mode. The first restore/canonical validation and exact temp-file readback remain. Five process-interruption stages and native fault/concurrency tests passed. Power-loss durability was **NOT RUN**.
- Release XCTest **57/57**; historical PHCL-v1 compatibility **90/90**. Deterministic 100/1,000/10,000 learning and inference-only workloads passed. At 10,000 learning operations, peak process RSS was **76,136,448 bytes** and checkpoint size **932,490 bytes**; allocator ownership and leak status were not established.
- SD **40/40 answerable, 20/20 abstentions, 56/60 complete**; SR **20/20+4/4**, CA **16/16**, corrected EDL **58/66**, isolated cardinality **20/20+20/20** retained. Historical CC14/CD11 remain **FAIL** and full suites were **NOT RUN** this phase.
- Phase 04 gates: **10 PASS, 7 PARTIAL, 0 FAIL, 0 BLOCKED, 1 NOT RUN**. SA-009/010/011 remain OPEN. Live cardinality and original Delta_PHS remain **BLOCKED**. CPU/MLX equivalence, Stage B/C and Phase 05 were **NOT RUN**.
- The public result excludes private source and checkpoints; independent public source-level reproduction is unavailable.

[Technical report](SystemAudit_Phase04_2026-12-04/TECHNICAL_REPORT.md) · [gate ledger](SystemAudit_Phase04_2026-12-04/RESEARCH_GATES.md) · [A/B benchmark](SystemAudit_Phase04_2026-12-04/BENCHMARK_BEFORE_AFTER.csv) · [publication scope](SystemAudit_Phase04_2026-12-04/PUBLICATION_SCOPE.md) · [all results](RESULTS_INDEX.md)
