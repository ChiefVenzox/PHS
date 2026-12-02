# Concurrent inference and evolution

Inference captures an immutable accepted root before a detached background proposal begins. In the focused test, 1,000 frozen-root inferences were correct without evolution and 1,000 were correct while a second proposal task was active; a start signal and completion check observed overlap. The recorded single-run batch latencies were roughly 0.5–0.6 ms and should not be treated as a general latency comparison. Proposal, validation and commit costs are separated in `EVOLUTION_BENCHMARKS.csv`; 21-run stage totals and variability are in `PERFORMANCE_SUMMARY.csv`.

The actor alone commits the root swap after checking the current generation and evidence. A stale generation-0 proposal and an invalid generation-1 edit were rejected, leaving the accepted snapshot unchanged. This proves the tested race boundary. Multiple concurrent writers and long-running failure recovery were not stress-tested.
