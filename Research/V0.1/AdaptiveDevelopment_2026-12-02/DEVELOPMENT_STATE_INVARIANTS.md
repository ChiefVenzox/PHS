# Accepted-state invariants

- Network identity persists through accepted local relation registration; generation/revision advance together. Older relationship records remain present.
- A proposal carries base generation and revision; stale admission fails before mutation. Invalid or unverified rows do not modify accepted state.
- Failure counters are scoped to development context and the accepted generation; successful verified registration resets the new generation's context. Ordinary successful inference does not increment a failure counter.
- Random state changes only on eligible development-mode draws; normal mode leaves it unchanged. Scores and verifier outcomes are never sampled.
- Recursive execution stores original input, typed intermediates and exact state keys; operation budget bounds recursion and task creation.
- PHSA payload includes accepted network, generation, revision, mode, justified score, policy, counters, random state and draw counts. SHA-256 checksum and restoration validation reject corruption. G-A14 compared independent child continuation byte for byte.

Registration is local in the **relationship list**, but Swift value-array copying and complete JSON persistence are not O(k) structural sharing. The bounded search is conventional infrastructure; the original local `Δ_PHS` remains undefined.
