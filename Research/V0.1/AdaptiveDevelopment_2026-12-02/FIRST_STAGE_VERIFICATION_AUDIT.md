# First-stage reverification

Every executed candidate calls `aFirstStage` afresh. It checks: (1) typed structural executability; (2) two-area packed representation with the historical `Tokenizer.conversion/verify` against trusted token/time fields; (3) consistency with matching stored support rows; (4) independent task correctness only when a fixture supplies trusted expected output. An absent independent target yields `unresolved`. A recovered corrupted packed value is rejected rather than called correct.

G-A07 rejected a deliberately corrupted packed candidate and an out-of-domain read. G-A04's alternative made a second fresh verifier call. All 2033 stochastic invalid proposals were rejected by the same interface. The first two 32-bit checks establish representation integrity, **not** the unresolved canonical meaning of `C₃₂₊₃₂` and not semantic truth. Conditional third recovery is historical behavior; it is not independent evidence.
