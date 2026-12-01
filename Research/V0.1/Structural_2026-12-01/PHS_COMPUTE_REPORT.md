# PHS-Compute

CPU and optional MLX GPU Release measurements used identical 258-candidate scoring workloads. Ordinary vs shared prefix medians (21 runs): CPU 2.492 vs 0.722667 ms; GPU 2.832791 vs 1.127417 ms. The calibrated complete shared scoring policy measured 0.819166 ms CPU vs 1.021084 ms GPU and selected CPU with exact score parity. Run-to-run variation is in the CSV min/max columns. GPU only reduces completed match flags; route construction and execution remain CPU. MLX is optional.

The policy calibrates the actual scoring workload instead of forcing GPU use. No isolated GPU reduction benchmark is presented as end-to-end inference performance. Allocation counts, synchronization breakdown, energy and per-condition peak memory remain NOT RUN; the sustained process reports cumulative peak RSS only.
