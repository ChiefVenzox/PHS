# Network invariants

- A `GUnit` has a stable ID and immutable operation. A new unit references only earlier IDs; restoration rejects missing or forward references and thus cycles.
- The active root and archived roots share unchanged unit objects. IDs are never reused, including after rollback. A rollback keeps the abandoned root as an inactive historical structure and restores prior evidence summary and evidence boundary.
- The graph reads only observable 64-bit inputs. Demonstrated output bits are evidence; hidden target-cell indices and sealed answers remain in the fixture generator.
- Every accepted evidence row has a positive exact multiplicity. Repeated known observations increment its count without adding units or duplicate payloads. Contradictory and insufficient inputs are rejected.
- The per-cell all-zero/all-one summary is exact for accepted evidence. It proves old rows take the prior root when the outer mode guard is added. The summary is updated with new evidence and checked from evidence during restoration.
- The actor is the sole owner of the active root and generation. Immutable captured roots remain valid during background proposal work. A stale or invalid proposal cannot swap the root.
- The checksum envelope `PHSG` stores the complete experimental graph, archived and inactive roots, evidence, multiplicities, summaries and generation. It does not replace PHFE, PHSM, PHSC or PHSX.

The graph has no recurrent edges, hidden mutable unit state or unbounded execution. Structural validity alone does not establish truth: sealed correctness is measured separately.
