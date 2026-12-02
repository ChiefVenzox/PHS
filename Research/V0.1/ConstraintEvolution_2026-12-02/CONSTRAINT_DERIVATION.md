# Exact finite-domain constraints

With `M=1`, the equation `r′=r XOR (q AND d)` yields:

| r | d | Requirement for zero residual |
| ---: | ---: | --- |
| 0 | 0 | Either q state preserves the observed output. |
| 0 | 1 | q must be 0. |
| 1 | 0 | Neither q state can fix the mismatch. |
| 1 | 1 | q must be 1. |

With `M=0`, the local edit leaves residual `r` unchanged. `C03` scored all 62 candidate alternatives exactly after the pair was discovered; 61 could be excluded from expensive structural verification under the separate 100% acceptance gate, with 0 false eliminations against full verification. The PHS-O near set retained 1 eligible candidates. This is a post-discovery verification shortcut, not a reduction of the 4,032-orientation relationship search and not a change to the owner learning set.
