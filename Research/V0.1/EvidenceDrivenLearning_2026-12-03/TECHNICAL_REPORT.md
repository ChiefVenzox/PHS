# Evidence-Driven Learning — scientific report

Execution date: 2026-12-03. Baseline public commit: 0a079ea43d8fecf005808ea69e767ef48bc5b522a2fa9cccd3103ee262c58b0e. This is a sanitized account of a private local Swift V0.1 experiment; the private implementation and checkpoints are not in this public tree.

## Objective and baseline

Measure sample efficiency of labeled question surfaces and grounding facts without changing runtime learning architecture.

CB fresh 7/7, historical 1/10, prior retention 16/16.

## Implementation and mathematical assumptions

Added private Swift experiment driver and focused test; runtime parser remained unchanged for this experiment.

The experimental supervision, typed lookup, templates and composition are ordinary symbolic infrastructure. They do not establish an original neural learning law. The seven PHS components and original equations A₆₄ + g = C and C₃₂₊₃₂ + S × T₆₄ = E were treated as protected constraints. Original Δ_PHS remains BLOCKED.

## Method and boundaries

Independent restores at doses 0, 5, 10, 25, 50, 100 labeled questions per each of eight families, accompanied by equal fact observations. Dose 25 used 200 question labels and 200 facts. Final 69-case set included 66 answerable and three unsupported. Initial seal was revised after a dose-zero check and partial failed attempt; confirmatory new-entity set was sealed before a full rerun, but reused known templates.

Hardware and software for the final correction validation: Apple M5; macOS 26.7.3; arm64; Apple Swift 6.4.3; Release; CPU, optional MLX runtime validated. Prior milestone figures are historical local measurements; hardware/configuration details in older private artifacts were not all standardized. Do not compare their timings as matched workloads.

## Executed results

Selected dose 25: 51/66 correct, 7 wrong, 8 unanswered, 3/3 unsupported abstain. Held-out prefix/suffix 7/8, new arrangement/role challenges 0/8, historical 1/10. Scores plateaued after dose 25. Confirmatory set repeated the scores.

## Ordinary controls

Ordinary symbolic pattern plus typed composition also scored 54/69 including three abstentions. Exact lookup scored 3/69. Complete operation costs were not matched.

## Negative findings and implementation defects

All seven wrong answers were truncated multiword position values in the existing fact parser. The original final evaluation was not strictly blind. Larger doses repeated five templates per family.

## Previous capability retention

16/16 earlier correct CA outcomes retained.

## Remaining blockers and next objective

Original Δ_PHS BLOCKED; Stage B/C NOT RUN due seven wrong, 0/8 held-out novel wording/roles and insufficient new composition.

Repair multiword position extraction and re-evaluate the same checkpoint and fresh seal.

## Validation

22/22 Release XCTest; CPU/MLX Release and GPU assertions passed at the time. See FINAL_VALIDATION.md and the machine-readable CSV files in this directory. Checkpoint files and source remain private.
