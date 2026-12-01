# Failure Analysis

## Structural development

No-movement reached 62/128; best depth-1 route reached 68/128; depth-3 composition reached 128/128. Independently learned `right` and `diagonal` routes scored 57/128 and 67/128 on the final objective; their composition scored 128/128. Copying and relation union stayed at or below 67/128. Direct sequential execution without evolution also scored 128/128 with the exact same route. Route composition works, but evolution did not outperform its control; the evolutionary capability claim remains unproven.

## Transfer

The frozen route retained 100% on same-objective unseen grids and changed dimensions/start. A new target displacement without retraining scored 61/128 (47.66%), close to balanced-bit chance. The high 100% training/validation confidence is not a correctness probability and does not transfer to the changed task.

## Geometry

The offset table was assigned experimentally; no derivation from the original directional bit frames is known. Reversibility only proves consistency of the chosen grid mapping. This is not evidence that the owner's symbols mean those movements.

## Compute and resource measurement

The measured GPU scoring workload is slower than CPU. Most operations stay on CPU. Peak memory, allocation counts, and energy were not measured. EXP-041 stays NOT RUN.

## Persistence scope

Both PHSE and PHFE pass subprocess restart. PHFE Process B restores evidence, route records, tokenizer, active structures, and revision, reproduces the capability, adds 48 labeled observations, reevaluates, and saves continued state. It still admits no new capability during structural combination.

## Historical hashes

The original root manifest names four active source files. Current hashes for these files differ because the project was incrementally implemented in prior turns; the preserved `Baseline/PHS_v01_original.swift` hash matches its manifest entry, and baseline images/results and package/docs pass their checks. No original baseline/research artifact was overwritten in this iteration. `Snapshots/pre_functional_2026-12-01.tar.gz` is the recoverable pre-change project snapshot. Historical manifests were left untouched.
