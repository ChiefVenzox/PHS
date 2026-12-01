# PHS V0.1 architecture

The package remains one Swift executable to avoid artificial module overhead. Source files isolate experimental mechanisms through types and explicit CLI flags.

| Component | Responsibility | Boundary and limitation |
|---|---|---|
| PHS-T | UTF-8 byte IDs, ordered pair compositions, logical routes, PHR1 representation; isolated exact observation payloads and occurrence runs | `Core.swift`, `Fundamental.swift`, `Memory.swift`; PHSM omits tokenizer and temporal tables, exact `+` semantics open |
| PHS-O | Exact rational scoring, Bmax/K selection and conditional third validation; experimental multiplicity-preserving cache | `Core.swift`, `Functional.swift`, `Memory.swift`; fixed validation and dependent historical third evidence limit new-task claims |
| PHS-AI | Input→route→candidate→output→learning→persistence cycle; isolated incremental evidence update | `Core.swift`, `Functional.swift`, `Memory.swift`, `Persistence.swift`, `Restart.swift`; grid task synthetic and new-task acquisition failed |
| PHS-Sync | Original frames and isolated experimental bit-grid movements | `Directional.swift`; offsets unapproved by owner |
| PHS-Compute | Native Swift execution, optional MLX match-flag reduction, measured backend choice and experimental prefix/cache reuse | `Compute.swift`, `Structural.swift`, `Memory.swift`; memory path uses CPU, GPU route execution not implemented |
| PHS-Evolution | Path copying/combination, prefix-state reuse and experimental structure retention | `Core.swift`, `Functional.swift`, `Structural.swift`, `Memory.swift`; zero accepted new generations in the sustained matrix |
| PHS-Lab | Deterministic examples, process-isolated resource cases, controls, ablations and ledgers | `Experiments.swift`, `Sustained.swift`, `Memory.swift`, `Research/`; one timing per memory case and broader validation open |

The original equations and frames are preserved in `Original/` and `ALGORITHM.md`. Experimental geometry does not redefine their meanings. PHSE and PHFE states retain their checksummed persistence and independent-process restart evidence. The separate PHSM envelope verifies exact counts, order and cached results across an independent restart, but is not a substitute for full PHFE state. Frozen `FunctionalEngine` inference now leaves persistent state unchanged; `develop()` can still learn tokenizer representations from validation.
