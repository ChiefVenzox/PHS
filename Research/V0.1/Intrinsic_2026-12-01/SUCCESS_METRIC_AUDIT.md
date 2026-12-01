# Success metric audit — 2026-12-01

Structural validity, bit-level validity, internal evidence score, and held-out accuracy remain distinct. Existing rational score selection honors `Bmax` and the owner-defined inclusive eight-point learning set. The third-validation trigger is a separate provisional eight-point threshold.

EXP032 deliberately selects `.right` from a training/validation row where it scores 100%, then evaluates a separate held-out row with a different expected output: 0%. The held-out answer is never consulted during selection. Thus internal score is evidence agreement, not verified correctness. Equal/zero-score selection still deterministically chooses by route name if valid candidates exist; empty candidate maps currently force-unwrap and are not a safe user-facing no-answer state. No justified candidate must remain an unresolved answer, not an invented output. Conflicting candidates and calibration are not independently resolved by this mechanism.
