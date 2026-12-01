# Reproduction — fundamental priority iteration

## Environment

Use the recovered package at Recovery/PHS_V0.1 on the recorded Apple M5/macOS environment. The package target is a Swift executable. SwiftPM builds CPU-only unless PHS_MLX=1 is passed to Xcode; GPU requests fail explicitly in CPU-only builds.

## Commands

CPU integrated suite, PHS1 storage reproduction, and fundamental experiments:

    swift run -c release PHS
    swift run -c release PHS --storage
    swift run -c release PHS --fundamental

Explicit MLX Release build and GPU tasks:

    PHS_MLX=1 xcodebuild -scheme PHS -configuration Release -destination 'platform=macOS' -derivedDataPath .mlx-build build
    .mlx-build/Build/Products/Release/PHS --gpu
    .mlx-build/Build/Products/Release/PHS --gpu --fundamental
    .mlx-build/Build/Products/Release/PHS --gpu --bench

The bit-grid task uses deterministic fixed seeds in Directional.swift. Its learning, validation, and sealed partitions use separate seed values. Candidate enumeration receives only learning and validation rows. The selected route is frozen before the sealed examples are evaluated. PHS-T training and holdout are separate inputs; high-variation ASCII and raw-byte partitions use independent deterministic seeds. Every PHR1 file is read back, integrity-checked, and byte-compared to its original input.

Raw executions are stored under raw/. PHS_SYNC_BENCHMARK_CPU.csv and PHS_SYNC_BENCHMARK_GPU.csv contain seven-sample medians. PHR1 raw files are under raw/actual_storage_v3/. Whole-engine save/restore output is raw/whole_engine.phse. The snapshot and current-source/report SHA-256 manifests are checked separately.

No Git commands or Python execution were used in this iteration. The prior iteration's accidental read-only Git status query is documented in its technical report.
