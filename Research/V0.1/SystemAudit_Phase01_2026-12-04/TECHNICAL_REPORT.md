# PHS V0.1 system audit — Phase 01

Executed 2026-12-04 from verified public head `ca27ce16a3e295b98384276b151e31a1f972588bd666c34239bd6d4a34d6898e` in a separate private Swift package. This public release contains sanitized scientific evidence only. The implementation and checkpoint remain private, so independent public rerunning is unavailable.

## Confirmed findings

SD057–SD060 correctly abstained, but each contained two distinct observations under one subject and relation. The second was rejected as `contradictory`. The published 56/60 complete outcomes require all observations in a case to be accepted; 40/40 answerable and 20/20 negative response outcomes use separate denominators. The published seal and outputs were preserved. A separately versioned prospective replay after repair still measured 40/40, 20/20 and 56/60.

Two P0 defects were reproduced by failing native tests and repaired in the private implementation. A persisted unresolved conflict could be bypassed through a composed relation or an older parser route; a shared conflict preflight now blocks these routes, including after checkpoint restore. The exact rational candidate selector also accepted out-of-range scores such as 101%; it now excludes scores outside 0...100 before maximum and inclusive eight-point eligibility selection. The full native Release suite passes 30/30, up from 26/26 baseline.

The underlying cardinality problem is unresolved: different objects can be valid for greeting and ownership, but current logic treats every distinct second object as contradiction. Canonical single/multi/time-dependent relation evidence and plural query semantics have not been established. This is a **mathematical blocker**, not a repaired 60/60 outcome.

## Retention and historical compatibility

Prospective regression retained prior SR 20/20 plus 4/4 abstentions, CA 16/16 and corrected EDL 58/66. Historical paraphrases remain 1/10 and EDL wording challenges 0/8. Full CC01–CC14 reran as 11 PASS/2 PARTIAL/1 FAIL; CD01–CD15 as 10 PASS/4 PARTIAL/1 FAIL. CC14 uses an old protected-source allowlist; CD11 expects a global 100% score after one confirmation despite candidate-specific evidence. Those historical FAILs remain recorded.

## Computational evidence

An isolated 100-iteration cold restore+observe+answer protocol had median 11.5280215 ms and restored a 620,053-byte checkpoint each time. A separate persistent engine answered the same question 100 times at median 0.231958 ms, after one restore. These workloads differ and are not a causal before/after speed comparison. Several requested operation categories remain uninstrumented; see the cost ledger. CPU and optional MLX Release builds passed, but equivalent CPU/GPU symbolic performance was not established.

The 720 earlier factorial outcomes were 60 cases across 12 conditions, not 720 unique questions. The ordinary symbolic comparator matched the sealed cases but did not have the same historical capabilities or storage. No system-wide efficiency or general intelligence advantage is claimed. The seven components, six frames and original equations were preserved; original Δ_PHS remains **BLOCKED**. Phase 02 and Stage B/C were **NOT RUN**.
