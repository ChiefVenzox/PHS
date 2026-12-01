# PHS-O — Independent Success Measurement

The owner’s rule is unchanged: `Bmax = max(Bᵢ)` and learn every eligible candidate in `K = {Nᵢ : Bmax − Bᵢ ≤ 8}`. The integrated cycle selected the highest-scoring route and retained eight near-maximum candidates. For its selected route, train and validation scores were both 100%; the sealed accuracy was independently calculated by the harness after inference.

Scores here are retrospective fit scores over labeled train/validation rows. They are not computed from an unlabeled input alone and are not probabilities. Inference also logs structural validity (input shape/domain) and observational consistency (fraction of eligible candidates agreeing on output). Sealed task accuracy is a fourth, external measure. In the illustrated call, structural validity, consistency, confidence, and correctness all happen to be high; condition C demonstrates that 100% internal confidence can coexist with only 61/128 accuracy on a changed objective.

Incompatible equal-scoring candidates remain possible. Current deterministic route-name ordering resolves output delivery, but no semantic tie-break or abstention threshold is defined by the owner. Zero-score selection remains an inherited limitation.
