# Incremental support-counted prediction

A summary stores candidate identity, accepted generation, applicability literals, dependency digest, exact correct/total counts and processed input/label keys. Same digest processes only new independently verified rows; a changed dependency invalidates the count. IR09 matched incremental 16+16 updates to full 32-row recomputation and rebuilt after an isolated semantics change. Scores and ±800-basis-point bands use unchanged `NVPrediction`; they order investigation and never eliminate a candidate.

| Family | Support | Predicted basis points | Sealed basis points | Cached/full evaluations | Covered |
|---|---:|---:|---:|---:|---:|
| first_composite | 8 | 10000 | 10000 | 8/8 | true |
| first_composite | 16 | 10000 | 10000 | 8/16 | true |
| first_composite | 32 | 10000 | 10000 | 16/32 | true |
| second_token_xor | 8 | 10000 | 10000 | 8/8 | true |
| second_token_xor | 16 | 10000 | 10000 | 8/16 | true |
| second_token_xor | 32 | 10000 | 10000 | 16/32 | true |
| base_read | 8 | 10000 | 10000 | 8/8 | true |
| base_read | 16 | 10000 | 10000 | 8/16 | true |
| base_read | 32 | 10000 | 10000 | 16/32 | true |
| unseen_read_control | 8 | 7500 | 5625 | 8/8 | false |
| unseen_read_control | 16 | 6875 | 5625 | 8/16 | false |
| unseen_read_control | 32 | 5625 | 5625 | 16/32 | true |

Finite coverage 10/12, mean absolute error 2.604167 percentage points. The unseen read control tests an imperfect family. Sealed labels were used only after development for this report, never to fit the estimator. The ±8 band is not a confidence interval or guaranteed bound. Prior NV coverage was 22/35 with 6.786571 points MAE; this small study does not supersede it.
