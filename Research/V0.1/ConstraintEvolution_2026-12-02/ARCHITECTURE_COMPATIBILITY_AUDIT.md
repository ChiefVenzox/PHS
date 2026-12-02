# Architecture compatibility gate

| Check | Classification | Evidence |
| --- | --- | --- |
| Original equations, definitions, temporal principle and six frames | PASS | Protected ALGORITHM and original source/drawings match pre-change SHA-256. No C file reinterprets them. |
| Original engine, Phi-0, Phi-R source | PASS | Historical source hashes match; main's only source change is additive opt-in registration. |
| Default behavior and independent historical execution | PASS | `VALIDATION_STATUS.txt` records CPU/default/Phi-R checks when complete. |
| PHS-O eight-point tolerance | PASS | Core.swift is byte-identical; exact Score/select used. |
| Optional isolation and disablement | PASS | Phi-C code runs only under `--constraint-experiment` or the explicit child continuation flag. |
| Optional MLX GPU | PASS | MLX Release verification is recorded separately. |
| Promotion to canonical owner mathematics | PASS | No promotion; Phi-C is labeled experimental. |

Overall compatibility classification: **PASS**. Publication requires PASS. Original mathematical operators and the unrestricted learning mechanism remain unresolved; the compatibility result does not resolve them.
