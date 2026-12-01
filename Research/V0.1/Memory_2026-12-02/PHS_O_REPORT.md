# PHS-O — Structural Optimizer

Responsibility: exact candidate scoring and the owner selection rule `Bmax=max(B_i)`, `K={N_i:Bmax−B_i≤8}`. The conditional third-score threshold and averaging formula remain provisional implementation choices. Policy A weights each occurrence exactly as the expanded baseline; Policy B (unique-information weighting) was not activated.

All 258 train/validation/final scores, tie handling, the eight-point set and conditional third decisions matched the expanded oracle in deterministic integrity fixtures. Every scored memory benchmark case matched an independent full recomputation. A zero-score maximum can still select a candidate; semantic validity is not established by ranking alone. The fixed validation objective causes the new-task experiment to remain at 66/128 despite 10,000 new-task observations.
