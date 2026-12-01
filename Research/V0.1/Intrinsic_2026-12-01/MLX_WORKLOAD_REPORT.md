# MLX workload report — 2026-12-01

MLX 0.29.1 Release built with explicit `PHS_MLX=1`; the GPU suite ran using the explicit GPU backend. CPU/GPU parity passed for candidate-score aggregation. `GPU_Benchmark.log` records seven-sample medians for reduction calls. Input correctness flags are created before timing; the measured operation is not route execution, representation comparison, end-to-end candidate selection, or learning.

Observed CPU/GPU medians from the final rebuild: 1 KiB 0.000459/0.365833 ms; 64 KiB 0.033667/0.393792 ms; 1 MiB 0.580500/0.288250 ms; 16 MiB 6.590875/1.245708 ms. The GPU loses at small sizes and wins for larger arrays in this run. This does not establish a stable crossover threshold. Full route workload, repeated independent batches, memory, and energy remain unmeasured. The GPU result was not a CPU fallback.
