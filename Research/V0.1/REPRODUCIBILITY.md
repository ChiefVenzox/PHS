# Reproducibility

## Build/run commands

```sh
swift run -c release PHS
swift run -c release PHS --bench
swift run -c release PHS --storage
swift run -c release PHS --cycles
PHS_MLX=1 xcodebuild -scheme PHS -configuration Release -destination 'platform=macOS' -derivedDataPath .mlx-build build
./.mlx-build/Build/Products/Release/PHS --gpu
./.mlx-build/Build/Products/Release/PHS --gpu --bench
```

The CPU Release package is dependency-free. The MLX package is resolved only when `PHS_MLX=1`. The CPU-only binary's `--gpu` guard exits 2 and prints an explicit no-fallback message.

## Determinism and raw evidence

Seeded generators are used for string and reduction workloads. The PHS1 archive sorts representation and route records, and the storage experiment compares a second independently reconstructed tokenizer/archive byte-for-byte. The four serialized files and stdout are retained under `raw/`. The original archive manifest is not changed; `RECOVERY_SHA256SUMS.txt` records the archive, pre-edit source hashes from that manifest, and current source hashes.

The reduction benchmark uses seven measurements and reports the median; it is sensitive to scheduling, thermal state, and first-use GPU initialization. A paired CPU/GPU run is recorded in `BENCHMARK_RESULTS.csv`. No previous Linux result is treated as an M5 result.
