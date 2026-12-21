# Latest PHS V0.1 results

Newest research: [Public-source safety repairs](PublicSafetyRepairs_2026-12-21/TECHNICAL_REPORT.md), executed 2026-12-21 from public head `a6a2f07b96308334a106c1df9f98c2188f160e81c0eed3a1c0e9d53f2856f190`.

- Confirmed public-source defects in scoring, tokenizer boundaries, evidence capacity, conversational transactions, checkpoint restore and derived indexes were repaired. CPU Release `--safety-checks`: **14 PASS, 0 FAIL**.
- Default CLI and the disposable native retention suites passed. Current historical reruns require `PHS_ALLOW_HISTORICAL_PROTECTION_MISMATCH=1` and a disposable workspace; strict NV, Adaptive and Constraint drivers still fail closed on protected-hash mismatch. BEFORE manifests and historical research hashes were preserved.
- Current compatibility reruns: NV **14 PASS/1 PARTIAL**, Adaptive **13 PASS/2 PARTIAL**, Constraint sealed **192/192**, CHAT **14/3/0**, CL **9/3/0**, CC **12/2/0**, CD **11/4/0**, IR **12/0**. Historical CC14 and CD11 FAIL records remain in their original directories.
- Residual limits: legacy nonoptional Score and Tokenizer wrappers remain unsafe for arbitrary direct calls; SA-018 is not present in this public source; optional MLX **NOT RUN**. Live cardinality and original Δ_PHS remain **BLOCKED**.

[Technical report](PublicSafetyRepairs_2026-12-21/TECHNICAL_REPORT.md) · [gates](PublicSafetyRepairs_2026-12-21/RESEARCH_GATES.md) · [safety checks](PublicSafetyRepairs_2026-12-21/SAFETY_CHECK_RESULTS.csv) · [all results](RESULTS_INDEX.md)

Previous published audit: [System audit Phase 06](SystemAudit_Phase06_2026-12-04/TECHNICAL_REPORT.md).
