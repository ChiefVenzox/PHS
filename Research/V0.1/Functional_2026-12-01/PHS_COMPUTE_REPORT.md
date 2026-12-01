# PHS-Compute — Integrated Workload

Release runs use native Swift. MLX is optional and only reduces completed candidate match flags; route construction, tokenization, grid transitions, and most inference are CPU work. On the fixed 258-route integrated workload, final 21-run medians were 6.920458 ms CPU and 8.634166 ms GPU. GPU did not cross over. A 128-call inference batch measured 0.987916 ms CPU and 1.008042 ms GPU in single samples; inference route execution is CPU, so these small differences are not evidence of a GPU speedup.

GPU and CPU selected identical route/scores and achieved identical sealed results. Peak memory, allocation counts, synchronization breakdown, and complete learning latency were not profiled. Thus integrated resource efficiency remains unestablished; use CPU for this workload.
