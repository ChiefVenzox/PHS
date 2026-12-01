# PHS-Lab — component boundaries and measurements

1. PHS-T: ordered byte compositions, admission, decode, and measured persistence (AdmissionLibrary, PHR1). Verified on eight deterministic train/holdout fixtures; temporary allocations and broad natural corpora remain unmeasured.
2. PHS-O: candidate score validation, max selection, eight-point retention, and unresolved-state return (Evidence, selectIfAvailable, Engine.answer). Exact labels only; no objective correctness oracle.
3. PHS-AI: actor lifecycle and output/evolution orchestration (Engine). It does not yet integrate PHSBitGrid route discovery.
4. PHS-Sync: frame decoding and bounded grid state transitions (PHSBitGrid). All six transitions and three inverse pairs are tested; provisional geometry demonstrates composition beyond one-step reach.
5. PHS-Compute: CPU control-flow, CPU/GPU integer aggregation (Compute). GPU was slower at both depths in the final 21-sample full-workload run; it does not execute directional moves. An earlier 7-sample comparison varied, so no stable crossover is claimed.
6. PHS-Evolution: accepted/rejected path state and existing branch evolution. Reproduction and context dispatch are implemented; their distinction from general development remains open.
7. PHS-Lab: deterministic partitions, raw CSV/logs, serialized files, integrity checks, checksums, and reports.

The 42-entry experiment ledger is preserved. This iteration adds focused priority studies without increasing the suite count. Whole-engine snapshot is verified in-process and across actor reconstruction, not by killing and restarting a separate process.

## Explicit component contracts

| Component | Mathematical responsibility | Implementation boundary | Principal invariant | Measurement in this iteration |
|---|---|---|---|---|
| PHS-T | Ordered byte-pair identity and lossless expansion; cost-based retention of repeated structures | Tokenizer in Core.swift; isolated AdmissionLibrary and PHR1 codec in Fundamental.swift | Expanding any accepted token stream restores the exact input bytes; IDs have one ordered pair definition | Eight independent train/holdout pairs, complete disk bytes, hash-verified roundtrip |
| PHS-O | Compare exact evidence scores, return a maximum, retain every candidate within eight percentage points | Score, Evidence, selectIfAvailable, Engine.answer | Returned route has maximum measured score; K uses the fixed eight-point threshold; empty set is unresolved | Selection example, empty-set branch, depth-three candidate retention count of eight |
| PHS-AI | Orchestrate input, representation, route evaluation, result, and detached evolution | Engine actor in Core.swift | A proposal commits only against its captured revision and a selected route must execute on the input | Existing two-generation heldout task and stale-commit interleaving |
| PHS-Sync | Transition a finite bit-grid cursor/current bit from decoded directional frames | Isolated PHSBitGrid in Directional.swift | Out-of-bounds moves leave state unchanged; frame decode is exact; undo restores the whole prior state | Six transition/inverse pairs; depth-one versus depth-three sealed extraction task |
| PHS-Compute | Sum candidate match flags with exact integer arithmetic | Compute.swift; MLX used only for aggregation | CPU and GPU sums match exactly; GPU must be explicitly selected | 21-sample candidate scoring medians and parity; GPU slower in final workload run |
| PHS-Evolution | Propose structure, validate preservation/improvement, accept atomically or record rejection | evolve plus Engine revision guard and EvolutionRecord | Stale revision cannot replace newer active paths; prior successful relations are checked for preservation | Two synthetic generations, accepted/rejected persistence, concurrent stale commit |
| PHS-Lab | Produce deterministic inputs, separate selection from sealed evaluation, and retain evidence | Fundamental.swift, Intrinsic.swift, versioned report/raw directories | Sealed answers do not enter candidate creation or scoring; records verify exact bytes and integrity | Fixed seeds, train/validation/sealed split, 42-row ledger, SHA-256 manifests |
