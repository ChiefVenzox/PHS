# PHS-O — structural optimizer

The owner-defined selection is unchanged: Bmax=max(Bi) and K={Ni | Bmax−Bi≤8}. Eight means percentage points. Engine output now exposes AnswerResolution; empty/invalid paths return an explicit unresolved state rather than fabricating a candidate. selectIfAvailable also models an empty candidate set. The legacy select helper still preconditions on non-empty input and is only used after candidate validation.

The directional task applies the same eight-point retention rule to average train/validation scores. At depth three, eight candidates fell within the margin. Scores remain label agreement, not objective correctness. The earlier 100% train/validation but 0% held-out example remains in the 42-suite ledger.

The existing Engine evolve function still copies selected paths and assembles context branches. It preserves tested rows and rejects stale proposals, but has no general success metric, calibration, or live integration with the new bit-grid interpreter.
