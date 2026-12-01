# Evidence multiplicity audit

Policy A, used here, preserves the expanded-evidence score exactly. For a route `r`, unique payload `u` with multiplicity `m_u`, and correctness indicator `I(r,u)∈{0,1}`, the score is `100 × Σ_u m_u I(r,u) / Σ_u m_u`. Expanding each payload into `m_u` rows yields the same numerator and denominator. This identity holds independently for training, validation and conditional third evidence. The existing `Bmax`, eight-point set, threshold for third scoring and deterministic tie rule are then applied to the same exact rational scores.

The integrity command compared all 258 training, validation and final candidate scores, the eight-point set and conditional third decisions against the existing expanded `FunctionalEngine` oracle. A divergent train/validation fixture triggered conditional third scoring and also matched. Contradictory target labels remain distinct payloads. Context is stored separately even when the route scorer currently ignores it. Zero-count insertions, overflow and totals above the tested bound are rejected. Empty scoring partitions are rejected rather than assigned an invented score.

Policy B, in which a duplicate contributes no additional evidence weight, was **not** installed. It changes learning semantics and requires the owner's decision. The physical consolidation in Policy A leaves score weighting unchanged.
