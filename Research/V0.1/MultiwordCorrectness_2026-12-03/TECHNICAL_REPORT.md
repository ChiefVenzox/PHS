# Multiword Position Correctness Recovery — scientific report

Execution date: 2026-12-03. Baseline public commit: 0a079ea43d8fecf005808ea69e767ef48bc5b522a2fa9cccd3103ee262c58b0e. This is a sanitized account of a private local Swift V0.1 experiment; the private implementation and checkpoints are not in this public tree.

## Objective and baseline

Correct silent truncation of multiword Turkish position values while preserving legacy behavior.

EDL dose 25: 51/66 correct, 7 wrong, 8 unanswered. Every wrong answer arose from truncated position facts.

## Implementation and mathematical assumptions

Versioned the existing position rule with an evidence-gated complete-value mode. Reconstructed 25 active EDL position facts from original synthetic source observations in a new checkpoint and independently replayed dose 25. Old checkpoint bytes remain unchanged.

The experimental supervision, typed lookup, templates and composition are ordinary symbolic infrastructure. They do not establish an original neural learning law. The seven PHS components and original equations A₆₄ + g = C and C₃₂₊₃₂ + S × T₆₄ = E were treated as protected constraints. Original Δ_PHS remains BLOCKED.

## Method and boundaries

Eleven-case fresh seal fixed and hashed before code repair. Before/after used identical synthetic cases and source baseline, with after using evidence-backed migration. Original and confirmatory EDL sets were rerun against replayed correction, and the original set against migrated correction.

Hardware and software for the final correction validation: Apple M5; macOS 26.7.3; arm64; Apple Swift 6.4.3; Release; CPU, optional MLX runtime validated. Prior milestone figures are historical local measurements; hardware/configuration details in older private artifacts were not all standardized. Do not compare their timings as matched workloads.

## Executed results

Fresh seal 5/11 before and 11/11 after; after had 0 wrong and 0 unresolved/rejected. Original EDL rerun 58/66 correct, 0 wrong, 8 unanswered, 3/3 unsupported abstain. Confirmatory and migrated reruns matched. Prior retention 16/16.

## Ordinary controls

Single-word home and legacy landmark-only Zara cases remained correct in the fresh seal; ambiguous two-site and negated location observations rejected; unsupported question abstained. Older EDL results remain unchanged.

## Negative findings and implementation defects

Eight answerable EDL questions still abstain, including held-out wording and role challenges. Repair is parsing correctness, not improved semantic learning. Historical CC/CD suites were not freshly rerun for this repair.

## Previous capability retention

16/16 prior CA outcomes on replayed checkpoint; legacy position value preserved. Protected original artifacts and core sources match known hashes.

## Remaining blockers and next objective

Original Δ_PHS BLOCKED. Stage B/C NOT RUN. The public source tree does not contain this private implementation.

Do not scale until independent wording and role evidence gates pass.

## Validation

23/23 Release XCTest; CPU/MLX Release build and GPU runtime assertions passed. Fresh seal hash verified. See FINAL_VALIDATION.md and the machine-readable CSV files in this directory. Checkpoint files and source remain private.
