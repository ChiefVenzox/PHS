# Structural evolution — 2026-12-01

The two-generation synthetic experiment remains at 20/40 to 40/40 held-out examples while earlier relations remain correct; stale proposals are rejected. Repeated identical learning attempts saturate after one accepted update (the 1,000 and 10,000 attempt results in `Reports/Learning_Cycle_Stress_M5_Release.csv`). This is expected for repeated evidence and is not evidence of continuous acquisition.

Current `evolve` makes copied paths, chooses a per-context best path, wraps them in a branch with a fallback, and accepts the proposal only on score improvement plus preservation. It does not perform recursive ordered route composition. Copying, union, and novel computational development have not been separated with a complete controlled ablation. EXP033 is therefore PARTIALLY VERIFIED; EXP034 remains NOT RUN. Archived generations remain in memory, so fewer active routes is not total memory reduction.
