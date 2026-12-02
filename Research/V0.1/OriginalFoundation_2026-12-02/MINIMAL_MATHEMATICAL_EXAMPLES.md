# Minimal examples and counterexamples

These are type-checking and falsification examples, not claimed PHS operators. The candidate meanings and owner questions are detailed in `ORIGINAL_MATHEMATICAL_FOUNDATION.md`.

1. **Width obstruction:** independent `A∈{0,...,2⁶⁴−1}` and `g∈{0,1}` make `2⁶⁵` input pairs. If `C` is exactly 64 bits and must recover both, the pigeonhole principle forces a collision. A reference table, restricted domain, wider representation, or explicitly lossy transform avoids that demand in different ways.
2. **Time:** present `g=AB` twice with no new evidence. An event-address interpretation assigns `A=7,8`; a value-address interpretation reuses `A=7`. In either case the delivered answer must not change merely because the second presentation came later in physical time.
3. **Two areas:** `C=(0x00000001,0x00000002)` could mean address/payload, two processing lanes, or two checks. Comparing the areas to each other does not detect a common wrong value. Specify independent references before claiming verification.
4. **Output computation:** if `S=AB` and `T` denotes reverse, execution gives `BA`; if `T` is only numeric ID 9, multiplying the characters by 9 is undefined. A stored handle must resolve to executable behavior.
5. **Frame segmentation:** the bit string `1010` can be a single Double-line `1010` or two Back `10` frames. The implementation's `(length,bits)` frame resolves this representation ambiguity but does not define what Double-line does.
6. **Ordered storage:** store `pair(A,B)=p₁` and `pair(B,A)=p₂`; expansion yields `AB` and `BA`. This proves order and reversibility of the representation only, not cognitive inference.
7. **Executable composition:** provisionally let `f_A(x)=x+1` and `f_B(x)=2x`. Then `f_B(f_A(1))=4` and `f_A(f_B(1))=3`. The intermediate result `f_A(1)=2` is actually consumed by `f_B`. The handwritten `A/B` are not asserted to be these functions.
8. **Reuse and development:** let an established provisional `G(x)=x₀` produce a bit. A new row with `x₀=0, x₁=1, expected=1` demands a changed relation. An edited `G′(x)=if x₂ then x₁ else x₀` may pass selected old rows where `x₂=0`, but its gate, domain and acceptance are externally chosen. It is a useful counterexample to the claim that retaining old rows derives an intrinsic original-PHS operation.
9. **Owner selection:** `B=(94,90,85)` yields `Bmax=94`, `K={N₁,N₂}` and delivery from `N₁`, provided it is valid. Requiring every candidate to score 100% would wrongly discard both eligible learning structures.

**Probe decision:** no new executable original-operator probe was run. The owner source does not define the required operand domains and operations. Examples 1, 5, 6 and 9 are checkable consequences of widths, framing, ordered storage, and the specified selection rule; examples 2–4, 7–8 distinguish provisional interpretations. An original intrinsic-G experiment is classified **BLOCKED pending D1–D7** rather than filled with another optimizer.
