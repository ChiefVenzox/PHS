# Latest PHS V0.1 results

Newest research: [System audit Phase 05](SystemAudit_Phase05_2026-12-04/TECHNICAL_REPORT.md), executed 2026-12-04 from public head `282605041283634a6bba3094c36aadd5123a5e368123630d5a8ee0d90f7e0c8e`.

- Three confirmed implementation defects were reproduced and repaired: equivalent symlink checkpoint lock bypass, cross-query reference pairing, and stale CL fact indices after direct CV mutation. Release XCTest **61/61**, PHCL-v1 independent-process compatibility **90/90**, process interruption **5/5**.
- Fresh prehashed 12-case integrated study: **6/12** with singleword training, **12/12** with independent multiword training. The sparse transfer failure remains a capability limit.
- Full historical reruns: CC **11 PASS/2 PARTIAL/1 FAIL** and CD **10 PASS/4 PARTIAL/1 FAIL**. CC14 and CD11 remain **FAIL**. SD retains **40/40 answerable**, **20/20 abstentions**, **56/60 complete**.
- Four bounded fairness configurations drained without duplicate scheduling. Current 100/1,000/10,000 learning and inference-only workloads passed. Matched preserved Release runs show only a small Phase 04 P95 increase in this sample; its cause is unproven.
- Gates: **8 PASS, 12 PARTIAL, 0 FAIL, 0 BLOCKED, 0 NOT RUN**. SA-009/010/011 remain OPEN. Live cardinality and original Δ_PHS remain **BLOCKED**. Overall readiness: **PARTIAL — FURTHER REPAIR REQUIRED**. Stage B/C and 100,000-operation extension were **NOT RUN**.
- The public result excludes private source, checkpoints and sealed fixture text; independent public source-level reproduction is unavailable.

[Technical report](SystemAudit_Phase05_2026-12-04/TECHNICAL_REPORT.md) · [gates](SystemAudit_Phase05_2026-12-04/RESEARCH_GATES.md) · [readiness](SystemAudit_Phase05_2026-12-04/SYSTEM_READINESS_VERDICT.md) · [all results](RESULTS_INDEX.md)
