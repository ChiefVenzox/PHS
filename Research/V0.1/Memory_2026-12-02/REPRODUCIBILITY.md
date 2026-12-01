# Reproducibility

From the project root, Swift 6 on macOS:

```sh
swift build -c release
.build/release/PHS --memory-checks
.build/release/PHS --validation-audit
.build/release/PHS --memory-case combined identical 10000
.build/release/PHS --memory-case original identical 10000
.build/release/PHS --memory-case combined new_task 10000
.build/release/PHS --memory-restart-write /tmp/phs-memory.phsm
.build/release/PHS --memory-restart-read /tmp/phs-memory.phsm
swift run -c release PHS
PHS_MLX=1 xcodebuild -scheme PHS -configuration Release -destination 'platform=macOS' -derivedDataPath .mlx-build build
.mlx-build/Build/Products/Release/PHS --gpu
```

The matrix runner invokes `--memory-case MODE CONDITION COUNT` once per process. Modes: `original`, `consolidated_full`, `incremental`, `combined`. Conditions: `identical`, `patterns`, `new_relationship`, `contradiction`, `context`, `new_task`. Counts: 100, 1,000, 10,000; 100,000 only for the three memory modes with identical observations. The matrix header is in `BENCHMARK_RESULTS.csv`; all row seeds are fixed in `Sources/PHS/Memory.swift`. The `original` mode uses expanded `PHFE`; the other modes use experimental `PHSM`. No Python, external model, gradient optimizer or pretrained tokenizer is used.

Each row is one Release process. `learning_ms` covers update and candidate selection, plus full rebuild only in `consolidated_full`; parity verification follows the timed update. `inference_ms` covers old-task and, where present, new-objective sealed evaluation. Peak RSS is whole-process and includes setup, verification and serialization. There is no direct heap-allocation or energy measurement. Raw process logs and PHSM restart states are retained in the local research workspace and omitted from public distribution because logs can include private machine paths. The earlier Structural research CSVs were preserved unchanged after baseline reproduction.
