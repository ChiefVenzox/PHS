# PHS V0.1 architecture

The package remains one Swift executable to avoid artificial module overhead. Source files isolate experimental mechanisms through types and explicit CLI flags.

| Component | Responsibility | Boundary and limitation |
|---|---|---|
| PHS-T | UTF-8 byte IDs, ordered pair compositions, logical routes, PHR1 representation; exact observation payloads and occurrence runs | `Core.swift`, `Fundamental.swift`, `Memory.swift`, `Contextual.swift`; PHSC now contains tokenizer and temporal state, original `+` semantics open |
| PHS-O | Exact rational scoring, Bmax/K selection and conditional third validation; provisional per-cue evidence partitioning | `Core.swift`, `Functional.swift`, `Memory.swift`, `Contextual.swift`; eight-point tolerance unchanged, contextual success not owner-approved |
| PHS-AI | Input→route→candidate→output→learning→persistence cycle; controlled task-conditioned route acquisition | `Core.swift`, `Functional.swift`, `Memory.swift`, `Contextual.swift`; supplied cues enable four synthetic tasks, autonomous context inference absent |
| PHS-Sync | Original frames and isolated experimental bit-grid movements | `Directional.swift`; offsets unapproved by owner |
| PHS-Compute | Native Swift execution, optional MLX match-flag reduction, measured backend choice and prefix/cache reuse | `Compute.swift`, `Structural.swift`, `Memory.swift`, `Contextual.swift`; contextual execution uses CPU, no new GPU speed claim |
| PHS-Evolution | Path copying/combination, prefix-state reuse and experimental candidate construction | `Core.swift`, `Functional.swift`, `Structural.swift`, `Dynamic.swift`; construction and activation tracked separately, zero accepted functional generations |
| PHS-Lab | Deterministic examples, disjoint evaluation, controls, candidate traces, ledgers and failure records | `Experiments.swift`, `Contextual.swift`, `Dynamic.swift`, `Research/`; supplied task cues and one timing per stage limit interpretation |

The original equations and frames are preserved in `Original/` and `ALGORITHM.md`. Experimental geometry does not redefine their meanings. PHSE, PHFE and PHSM historical formats remain available. The experimental PHSC envelope contains tokenizer/temporal state, contextual evidence, fixed and dynamic candidate records, route choices and development events; it restored and continued across processes. It was larger than four independent complete PHFE controls. Training alone changes persistent tokenizer representations; development validation and sealed inference use ephemeral state. Context cues are supplied instructions, and task-to-route lookup matches the measured outputs.

`OpenEnded.swift` adds a separate anonymous-episode path and checksummed PHSX state. Training receives observable grid fields plus demonstrated output, never target coordinates. It scores fixed and bounded constructed routes together, then executes the selected generated route in inference. `OpenResearch.swift` measures fixed, cold-search, ordinary-sequence, ambiguity, retention and persistence controls. Constructed routes are functional, but ordinary composition and cold search explain the observed result. PHSX does not change PHFE, PHSM or PHSC. The owner mathematical foundation remains unresolved.
