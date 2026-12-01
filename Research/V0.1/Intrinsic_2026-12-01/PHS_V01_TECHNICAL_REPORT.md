# PHS V0.1 technical report — intrinsic continuation, 2026-12-01

## Scope and preservation

Work continued in the recovered `Recovery/PHS_V0.1` project. Before edits, the current source, package files, prior reports, and raw results were copied to `Snapshots/pre_intrinsic_2026-12-01/`; its SHA-256 manifest verified. Original `Baseline/`, images, and `ALGORITHM.md` were not edited. No V0.2 was started. No implementation change was made through Git. (A read-only `git status` query was inadvertently invoked once; no Git state changed.)

## Reproduction

Swift Release CPU suites passed. Existing storage reproduction matched: unary 258/32,768 bytes; periodic 270/32,768; Turkish Unicode 1,566/36,864; seeded ASCII 423,374/32,768 (12.920349x). In that existing test the training content and “holdout” content are the same repeated string, so it does not test unseen-content generalization. The CPU-only SwiftPM executable rejected `--gpu` with status 2, as designed. An explicit MLX 0.29.1 Release build and GPU test run succeeded with exact tested score parity.

## Implementation

Added `Intrinsic.swift` with (1) isolated admission based on measured record costs and recursive ordered pair composition; (2) a provisional recursive PHS route interpreter; and (3) context and held-out score counterexamples. Added `--intrinsic`. The existing tokenizer's mathematical/behavioral rules remain unchanged. `PHS` now conforms to `Hashable` so experimental route expressions can be structurally keyed.

## Findings

The cost-gated experiment records 0.0123x repetitive, 0.0656x periodic, 0.1331x synthetic Turkish, 0.0888x synthetic English, 0.3909x synthetic multilingual, 0.2169x synthetic code, 0.5443x deterministic high-variation ASCII, and 7.9847x seeded random bytes. These are synthetic fixtures and provisional serialization costs. Recursive routes execute at depth 32, but only concatenate. Context dispatch reaches 2/2 held-out labels where supplied context tags differ; without context a contradictory identical input remains at 50%. A separate selected route yields 100% evidence score and 0% held-out accuracy.

The final explicit MLX score-reduction run measured CPU/GPU medians of 0.000459/0.365833 ms at 1 KiB, 0.033667/0.393792 at 64 KiB, 0.580500/0.288250 at 1 MiB, and 6.590875/1.245708 at 16 MiB. This is not end-to-end AI latency.

## Status

New experiment statuses are appended to the preserved 25-suite ledger in `EXPERIMENT_RESULTS.json`. EXP038 whole-engine persistence and EXP041 sustained resource measurement remain NOT IMPLEMENTED/NOT RUN; EXP034 and EXP042 remain NOT RUN. The technical findings do not establish general intelligence, independent architectural originality, semantic understanding, or sustainable scaling.

## Reproduction commands

```sh
swift run -c release PHS
swift run -c release PHS --storage
swift run -c release PHS --intrinsic
PHS_MLX=1 xcodebuild -scheme PHS -configuration Release -destination 'platform=macOS' -derivedDataPath .mlx-build build
.mlx-build/Build/Products/Release/PHS --gpu
.mlx-build/Build/Products/Release/PHS --gpu --bench
```
