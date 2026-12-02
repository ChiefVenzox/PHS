# Conditional majority mathematics

For three **independent**, identically distributed binary errors with probability p, the first two both err with probability p². When they disagree (probability 2p(1−p)), the third errs with probability p. Thus `P(incorrect majority)=p²+2p²(1−p)=3p²−2p³`. A third calculation is required exactly on first-two disagreement, so `E[calculations]=2+2p(1−p)`. This derivation assumes binary outputs, valid calculations, independent errors and equal p; it is not a reliability theorem for arbitrary neural workloads.

| Model | p | Seeds | Trials | Wrong majority / trials | Third / trials | Predicted wrong | Predicted calculations |
|---|---:|---:|---:|---:|---:|---:|---:|
| independent | 10.000000% | 3 | 30000 | 826/30000 | 5394/30000 | 0.028000 | 2.180000 |
| independent | 30.000000% | 3 | 30000 | 6464/30000 | 12525/30000 | 0.216000 | 2.420000 |
| independent | 50.000000% | 3 | 30000 | 14973/30000 | 15172/30000 | 0.500000 | 2.500000 |
| correlated | 10.000000% | 3 | 30000 | 2970/30000 | 0/30000 | not applicable | not applicable |
| correlated | 30.000000% | 3 | 30000 | 8918/30000 | 0/30000 | not applicable | not applicable |
| correlated | 50.000000% | 3 | 30000 | 14883/30000 | 0/30000 | not applicable | not applicable |

Simulations used 10,000 trials per seed/p/model, three seeds, an independent-error model and an identical-error correlated model. Aggregate independent wrong majorities: 22263/90000, third activations: 33091/90000. Correlated wrong majorities: 26771/90000; the identical-error model can agree incorrectly without activating the third. Controlled vote traces appear in `VERIFICATION_RESULTS.csv`.
