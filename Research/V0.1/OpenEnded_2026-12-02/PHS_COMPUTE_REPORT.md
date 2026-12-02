# PHS-Compute

The focused learner runs on native Swift CPU. The rebuilt optional MLX Release suite passed and retains CPU/GPU numerical parity in existing tests; this experiment does not add a GPU scoring path. The measured roughly 62 ms full path versus 36 ms cold control is one execution, not a throughput or energy result. CPU is appropriate for this small bounded workload.
