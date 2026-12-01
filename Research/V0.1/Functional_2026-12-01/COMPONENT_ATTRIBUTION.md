# Component Attribution

| Component | Iteration work | Implementation/evidence |
|---|---|---|
| PHS-T | Existing independent tokenizer used in the integrated cycle; token IDs, ordered composition, temporal routes, and two-field checks are persisted. Actual PHR1 storage experiments are preserved. | `Sources/PHS/Functional.swift`, `PHS_T_REPORT.md`, Fundamental `PHS_T_ACTUAL_STORAGE_V3.csv` |
| PHS-O | Uses the existing Bmax and inclusive eight-point candidate set; separates fit confidence, structural validity, candidate agreement, and evaluator accuracy. | `Sources/PHS/Functional.swift`, `PHS_O_REPORT.md` |
| PHS-AI | Opt-in end-to-end Engine configuration and output/inference/evolution/state cycle; original Engine remains available. | `Sources/PHS/Functional.swift`, `Sources/PHS/main.swift`, `PHS_AI_REPORT.md`, `INTEGRATED_ENGINE_REPORT.md` |
| PHS-Sync | Isolated bit-grid movement hypothesis, exact-frame decode, ordered route execution, inverse/undo behavior, route search. | `Sources/PHS/Directional.swift`, `Sources/PHS/Functional.swift`, `PHS_SYNC_REPORT.md` |
| PHS-Compute | Native Swift route/token execution and optional MLX reduction of completed match flags; CPU/GPU measured separately. | `Sources/PHS/Functional.swift`, `Sources/PHS/Compute.swift`, `PHS_COMPUTE_REPORT.md`, `BENCHMARK_RESULTS.csv` |
| PHS-Evolution | Reproduction, independent subtask route combination, copying/union/sequential controls, preservation checks, and explicit no-advantage result. | `Sources/PHS/Functional.swift`, `Sources/PHS/Restart.swift`, `PHS_EVOLUTION_REPORT.md`, `EVOLUTION_CONTROLS.csv` |
| PHS-Lab | Frozen train/validation/sealed splits, 21-sample Release runs, ablations, ledger updates, raw outputs, and integrity checks. | `Sources/PHS/Functional.swift`, `Sources/PHS/main.swift`, this research directory |

No original mathematical principle was modified. The experimental coordinate map remains unapproved and outside the original Engine.
