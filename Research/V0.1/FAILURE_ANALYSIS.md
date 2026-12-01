# Failure analysis

## Original implementation compatibility

The first M5 Release compile failed because a UTF-8 initializer in the recovered working source required macOS 15 while `Package.swift` targets macOS 14. Replacing it with the older optional UTF-8 decoding initializer fixed the deployment mismatch; Release CPU and Xcode/MLX builds then succeeded. The original ZIP and `Baseline/` copies remain intact.

## Compression is distribution-dependent

The complete serialized format compresses the repetitive and tested Turkish phrase holdouts because repeated ordered compositions share a small dictionary. It expands a seeded high-variation ASCII holdout to 423,374 bytes from 32,768 raw bytes (12.92×). Dictionary cost is the primary failure mode in that case. This falsifies any broad claim that PHS-T is generally memory- or storage-efficient. Runtime Swift dictionaries cost more than the recorded serialized representation.

## Evolution saturates

The current merger requires a strictly higher score than existing active paths. Once it reaches 100% on the fixed labeled splits, it cannot propose another accepted generation on unchanged evidence. In repeated 1,000/10,000 attempt runs, one initial structural update was accepted and all subsequent attempts were no-ops. This exposes a mismatch between a strictly-improving finite score and a requirement for indefinite continuous structural evolution. No conventional optimizer is substituted.

## Contradictory observations

The same input with mutually exclusive outputs scores 50%. The current score and route machinery cannot resolve identical-context contradictions without additional context or a defined uncertainty rule. This limitation is observed and remains unresolved.

## Maximum and invalid candidates

The selector assumes a nonempty candidate-score dictionary and calls `max()!`; an empty set traps. It has no separate invalid-result type. Zero is a valid score and may win. The existing tests document zero/tie behavior but do not make empty candidate selection safe.

## Validation common-mode limits

Bit corruption recovery uses trusted original ID/time values. The prototype is not an independent error-correcting code. Missing references, invalid IDs through public APIs, common-mode reference corruption, and broad adversarial matrices are not fully covered.

## GPU crossover

MLX incurs substantial dispatch/materialization costs for small rows and is not a universal accelerator. Around 1 MiB, observed ordering varied between runs; only the largest 16 MiB workload showed a repeatable improvement in the captured runs. A runtime automatic crossover policy is not implemented.
