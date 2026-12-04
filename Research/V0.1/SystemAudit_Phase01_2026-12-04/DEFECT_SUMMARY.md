# Defect summary and reproducibility boundary

| ID | Severity | Classification | Outcome |
|---|---|---|---|
| SA-001 | P0 | Confirmed conflict-route defect | Fixed; composed, parser and restored routes abstain under unresolved conflict |
| SA-002 | P0 | Mathematical cardinality blocker | Open; valid multiple objects are currently rejected without relation-specific evidence |
| SA-003 | P0 | Confirmed invalid-score defect | Fixed; scores outside 0...100 cannot win or enter the near set |
| SA-004 | P1 | Arithmetic risk | Extreme exact-rational overflow bounds not established |
| SA-005 | P1 | Tokenizer boundary risk | Exhaustion and malformed ID paths need checked APIs and boundary tests |
| SA-006 | P1 | Measurement bottleneck | Repeated restoration identified as isolation protocol cost; warm workload measured separately |
| SA-007/008 | P2 | Historical incompatibilities | CC14 and CD11 FAIL retained and classified |

The P0 reproductions used deterministic synthetic fixtures and failing native assertions before repair; they are not evidence that a live user encountered the defect. Source, fixtures, exact private checkpoint and per-case private observations are withheld. Public rerunning cannot be claimed.
