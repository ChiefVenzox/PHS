# Reproducibility

The package product is the Swift executable `PHS`. From the project root on macOS with Swift 6, run:

```sh
swift build -c release
.build/release/PHS --context-trace
.build/release/PHS --validation-audit
.build/release/PHS --context-sequence
.build/release/PHS --dynamic-candidate
.build/release/PHS --context-restart-write /tmp/phs-context.phsc
.build/release/PHS --context-restart-read /tmp/phs-context.phsc
.build/release/PHS --memory-checks
swift run -c release PHS
PHS_MLX=1 xcodebuild -scheme PHS -configuration Release -destination 'platform=macOS' -derivedDataPath .mlx-build build
.mlx-build/Build/Products/Release/PHS --gpu
```

The focused failure baseline was reproduced before edits with `--memory-case original new_task 10000` and `--memory-case combined new_task 10000`. The new stage sequence uses training budgets 8, 16, 32, 64, 128 and 256 for each of four tasks, plus 32 disjoint validation and 16 disjoint conditional-third rows per task. Each stage has 128 sealed rows from a fourth seed. Seeds are constants in `Sources/PHS/Contextual.swift`; no target or expected bit is passed to `ContextualLearner.infer`. The no-cue contradiction uses one identical grid input under two incompatible supplied instructions.

`BENCHMARK_RESULTS.csv` is one Release invocation per stage and separates learning from verification time. `CONTEXTUAL_CONTROLS.csv` compares global fixed validation, objective-specific PHFE and unshared contextual scoring. `CANDIDATE_SCORE_TRACE.csv` gives exact rational scores for all 258 routes on the pre-change 10,000-observation failure fixture. `DYNAMIC_CANDIDATE_RESULTS.csv` records one isolated candidate/invalidation test. `COMPLETE_STORAGE_COMPARISON.csv` compares complete PHSC to four independent complete PHFE task snapshots and states the different dispatch semantics. Timings are descriptive, not medians; no energy measurement was made.

Raw build/test outputs and PHSC files are retained in the local `raw/` directory; public reports omit those files because logs may contain private machine paths. No Python, pretrained model, imported tokenizer or gradient optimizer was used. Historical CSVs, reports and owner originals were preserved.
