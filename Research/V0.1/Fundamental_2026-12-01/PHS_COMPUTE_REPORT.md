# PHS-Compute — Swift and MLX

Release CPU and explicit MLX 0.29.1 GPU builds passed. Existing CPU/GPU tests retained exact score aggregation parity. The new PHS-Sync candidate benchmark includes candidate enumeration, CPU directional route execution, correctness-flag construction, aggregation, selection, and GPU synchronization. GPU only sums completed match flags; movement itself remains serial CPU code.

Final 21-sample medians at depth 1 (6 candidates, 96 train + 48 validation rows): CPU 0.240709 ms, GPU 1.002875 ms. At depth 3 (258 candidates): CPU 5.668459 ms, GPU 7.060166 ms. GPU selected the same route and scores as CPU. In this final full workload run, GPU was slower at both depths; an earlier 7-sample run showed a small depth-three GPU win, so the timing is workload-sensitive and not yet stable. The CPU executed all directional operations; no route execution acceleration is established.

The previous 1 KiB–16 MiB reduction benchmark remains in Research/V0.1/Intrinsic_2026-12-01/BENCHMARK_RESULTS.csv. Peak unified memory, energy, and repeated-run crossover stability remain unmeasured.
