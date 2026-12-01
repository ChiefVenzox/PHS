# MLX validation report

## Configuration and build

The recovered package pins MLX-Swift 0.29.1 behind `PHS_MLX=1`; Xcode resolved Swift Numerics 1.1.1. On Apple M5/macOS 26.7.3, Xcode 27.2 Release built the arm64 target and Metal shaders successfully. The native SwiftPM Release CPU product remains dependency-free. `--gpu` explicitly selects `Compute.gpu`; a CPU-only product exits with status 2 and the message `MLX GPU NOT BUILT. CPU-only build; no fake GPU results.` No silent CPU fallback occurred.

## What GPU executes

CPU constructs binary match flags. MLX constructs an Int32 `[paths, examples]` array, performs `sum(axis: 1, stream: .gpu)`, then `asArray(Int32.self)` materializes the result before timing stops. Materialization is the synchronization boundary. Tokenization, route execution, rational arithmetic, candidate selection, and evolution remain Swift CPU work. This is acceleration for row reduction, not a GPU AI core.

## Parity and performance

The GPU-mode experiment run compared CPU and GPU reduction results exactly for deterministic inputs and passed all assertions. The Release benchmark uses four matrix sizes and the median of seven synchronized measurements per backend.

| Match flags | Input bytes | CPU median | GPU median | Observation |
|---:|---:|---:|---:|---|
| 8 × 32 | 1,024 | 0.000375 ms | 0.217917 ms | GPU setup dominates |
| 64 × 256 | 65,536 | 0.027542 ms | 0.221250 ms | CPU faster |
| 256 × 1,024 | 1,048,576 | 0.480958 ms | 0.332000 ms | GPU about 1.45× faster in this run |
| 1,024 × 4,096 | 16,777,216 | 6.513208 ms | 1.039625 ms | GPU about 6.26× faster in this run |

Measurements varied across repeat invocations, especially around the 1 MiB crossover. The 16 MiB GPU win repeated consistently; small reductions were slower on GPU. These times include MLX array allocation/materialization and synchronization but do not isolate allocation, host transfer, kernel execution, or synchronization as separate stages. Flags are prebuilt, and end-to-end AI latency is not measured.

## Memory and remaining backend work

`/usr/bin/time -l` recorded 72,187,904-byte maximum process RSS during one GPU benchmark and 8,241,152 bytes for a CPU test process. These include process/runtime/library overhead; they are not an isolated unified-memory delta or GPU allocation measurement. Energy, sustained thermal performance, transfer-vs-compute timing, end-to-end candidate throughput, and memory scaling beyond these sizes were not measured.
