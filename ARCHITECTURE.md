# PHS V0.1 architecture

The package remains one Swift executable to avoid artificial module overhead. Source files isolate experimental mechanisms through types and explicit CLI flags.

| Component | Responsibility | Boundary and limitation |
|---|---|---|
| PHS-T | UTF-8 byte IDs, ordered pair compositions, logical routes, PHR1 representation | `Core.swift`, `Fundamental.swift`; exact `+` semantics open |
| PHS-O | Exact rational scoring, Bmax/K selection and third validation | `Core.swift`, `Functional.swift`; scores depend on labeled historical evidence |
| PHS-AI | Input→route→candidate→output→learning→persistence cycle | `Core.swift`, `Functional.swift`, `Persistence.swift`, `Restart.swift`; grid task synthetic |
| PHS-Sync | Original frames and isolated experimental bit-grid movements | `Directional.swift`; offsets unapproved by owner |
| PHS-Compute | Native Swift execution, optional MLX match-flag reduction, measured backend choice | `Compute.swift`, `Structural.swift`; GPU route execution not implemented |
| PHS-Evolution | Path copying/combination and prefix-state reuse | `Core.swift`, `Functional.swift`, `Structural.swift`; no new capability beyond ordinary sequence shown |
| PHS-Lab | Deterministic examples, controls, ablations, ledgers and raw results | `Experiments.swift`, `Sustained.swift`, `Research/`; broader validation open |

The original equations and frames are preserved in `Original/` and `ALGORITHM.md`. Experimental geometry does not redefine their meanings. PHSE and PHFE states have checksummed persistence and independent-process restart evidence.
