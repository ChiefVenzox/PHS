# Latest PHS V0.1 results

Newest research: [System audit Phase 03](SystemAudit_Phase03_2026-12-04/TECHNICAL_REPORT.md), executed 2026-12-04 from public head `d97cc06c62c6607249ea369ee8a848350a7497f6a386e20ff684bc57dff46d2a`.

- Six learning, load, version, reference and token-allocation defects were reproduced before repair and pass focused tests after repair. Final Swift Release XCTest: **51/51**, retaining the previous 41 cases. Legacy arithmetic and token paths remain **PARTIAL**.
- All **90/90** available PHCL checkpoints restored, roundtripped semantically and continued learning. Five child-process interruption stages restored a complete old/new checkpoint; stale temporary files and power-loss durability remain open.
- Deterministic **100, 1,000 and 10,000** operation learning and inference-only reliability runs passed. Validated checkpoint writing measured **47.137 ms** median versus **0.314 ms** for a plain atomic write of existing bytes on the same process/filesystem; validation work differs.
- SD remains **40/40 answerable, 20/20 abstentions, 56/60 complete**. SR **20/20+4/4**, CA **16/16**, corrected EDL **58/66**. Isolated cardinality remains **20/20 observations + 20/20 answers**, while live cardinality is **BLOCKED**. Historical CC14/CD11 remain **FAIL** and were **NOT RUN** as full suites in Phase 03.
- Phase 03 gates: **9 PASS, 9 PARTIAL, 0 FAIL, 0 BLOCKED, 0 NOT RUN**. Original Δ_PHS **BLOCKED**; Stage B/C and Phase 04 **NOT RUN**. Private source/checkpoints are withheld, so independent public source-level reproduction is unavailable.

[Technical report](SystemAudit_Phase03_2026-12-04/TECHNICAL_REPORT.md) · [gate ledger](SystemAudit_Phase03_2026-12-04/RESEARCH_GATES.md) · [defect summary](SystemAudit_Phase03_2026-12-04/DEFECT_SUMMARY.csv) · [benchmark](SystemAudit_Phase03_2026-12-04/BENCHMARK_BEFORE_AFTER.csv) · [publication scope](SystemAudit_Phase03_2026-12-04/PUBLICATION_SCOPE.md) · [all results](RESULTS_INDEX.md)
