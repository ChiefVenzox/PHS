# PHS-Compute — Native Swift and optional MLX

Responsibility: exact numerical aggregation on CPU with optional MLX acceleration. The current experimental memory scorer uses the measured CPU default; the existing MLX-enabled executable and GPU suite rebuilt and passed after this change. The earlier shared-prefix CPU/GPU score-parity result remains the accelerator evidence. The new memory path has no separately measured GPU benchmark, so no new CPU/GPU speed or energy claim is made.

At 10,000 distinct new payloads, ordinary incremental execution attempted 6,840,000 primitive transitions while combined prefix execution attempted 2,160,000 with the same final candidate scores. This is ordinary computational reuse and can be explained by memoization. Process RSS includes initialization and verification; logical temporary work counts do not measure allocations. No reliable energy measurement was made.
