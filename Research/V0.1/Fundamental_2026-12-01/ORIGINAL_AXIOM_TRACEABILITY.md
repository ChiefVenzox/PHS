# Original axiom traceability

| Owner-defined statement | Current representation | Status and boundary |
|---|---|---|
| A₆₄ + g = C | Preserved in ALGORITHM.md and recovery reports | Addition semantics remain unresolved; no implementation claims this equation is executed. |
| C₃₂₊₃₂ + S × T₆₄ = E | Preserved | Addition and multiplication semantics remain unresolved; width is not interpreted as exponentiation. |
| Time is associated with a fixed computational route; elapsed physical time does not alter learning | Tokenizer timestamp map and UInt64 packed route ID | Stable addressing is verified; temporal contribution to learning is not. The ablation found no accuracy contribution over identity-only and raw-input routes. |
| Ordered bit composition | Tokenizer pairs and reversible byte expansion | Ordered IDs and roundtrip are implemented; the legacy tokenizer still learns every pair. Cost admission is isolated in PHS-T. |
| PHS direction frames: 1, 01, 010, 10, 0100, 1010 | Frame constants in PHS | Exact encodings preserved. Grid displacement semantics in PHS-Sync are provisional and unapproved. |
| Bmax=max(Bi); K={Ni : Bmax−Bi≤8} | Score selection and selectIfAvailable | Eight-point learning retention remains unchanged. Empty candidate selection now has an explicit unresolved result. |
| Successful routes reproduce, develop, and combine | Existing Engine.evolve plus the separate depth-limited grid search | Engine branch evolution is provisional reproduction/dispatch. Functional composition was demonstrated only in the isolated bit-grid interpreter. |

The PHR1/PHSE file formats, cost threshold, bit-grid displacements, exact-match evidence scoring, and route search bounds are newly proposed experimental definitions, not owner-approved axioms.
