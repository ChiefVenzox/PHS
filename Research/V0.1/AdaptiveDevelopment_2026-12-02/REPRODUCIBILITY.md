# Reproduction

From repository root on Swift 6/macOS: `swift build -c release`, then `.build/release/PHS --adaptive-experiment`. The explicit flag runs the 15 focused cases, 28 matched-budget policy-control repetitions, 28 recursion/loop ablations and 21 seven-run benchmark samples, then writes these reports. The child process uses `--adaptive-restore-continue input.phsa output.phsa`. PHSA snapshots are local artifacts excluded from publication.

Tests use fixed synthetic optional-bit inputs and external trusted answers where indicated. Deterministic SplitMix64 seeds are recorded in source. B=80% and B=98% are computed from separate 50-row synthetic labeled fixtures with distinct six-bit inputs. Timings use `ContinuousClock`; median and nearest-rank P95 are over seven Release samples. Process RSS comes from `getrusage` and can inherit earlier peaks. Candidate set, evidence, operation budget and verifier are held fixed across four policy controls; their constructed ordering limits generality. Root and research SHA-256 manifests verify publication bytes.

Run normal default separately with `.build/release/PHS`. Optional MLX historical GPU check: `PHS_MLX=1 swift build -c release` then `.build/release/PHS --gpu`. The adaptive controller itself runs on Swift CPU; MLX does not implement the owner mathematics.
