# Source-level audit

| Source | Finding and action |
|---|---|
| `Core.swift` | `Score` uses exact reduced rationals with fixed-width `Int64` arithmetic. The memory experiment imposes a 100,008-occurrence partition bound and rejects larger counts. Tokenizer composition is reversible but `encode(..., learn:true)` changes persistent definitions. No original operator was redefined. |
| `Functional.swift` | `observeAndDevelop` appends every training row; `develop` rescans all train/validation evidence and learns token definitions from both. This explains repeated computation and validation representation leakage. `infer(..., learnTokens:false)` now uses an ephemeral tokenizer so frozen evaluation does not mutate the persistent snapshot. The append-only path remains the control. |
| `Structural.swift` | Shared-prefix route execution evaluates the same 258 candidates with fewer primitive transitions. This is a within-batch computational optimization; the new memory cache extends reuse across successive evidence updates. |
| `Sustained.swift` | The old sustained loop stored 10,000 raw rows and gathered cumulative process RSS across cases. Its CSV remains historical; the new matrix runs each case in a separate process. |
| `Persistence.swift` and `Restart.swift` | PHSE/PHFE envelopes and prior restart checks remain available. PHSM is a separate checked envelope, with independent-process write/read and an explicit non-destructive legacy migration helper. Full tokenizer/temporal state integration remains open. |
| `Intrinsic.swift` | Existing admission and contextual route experiments are separate from the grid memory experiment. They do not make the grid scorer context aware. |
| `Directional.swift` | The geometric table remains provisional; frames and inverse labels were not changed. |
| `ALGORITHM.md` | Original equations and owner statements remain intact. Their `+`, `×`, directional and temporal meanings are unresolved; see `OWNER_DECISION_REGISTER.md`. |

No historical research file or original handwritten artifact was edited to hide a negative result. The iteration's new measurements and correction notes are separate files.
