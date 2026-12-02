# Owner mathematics audit

Preserved statements: `A₆₄ + g = C` and `C₃₂₊₃₂ + S × T₆₄ = E`. Subscripts denote bit widths. The meanings of addition, multiplication, temporal assignment, and the six direction frames remain open. Elapsed physical time does not affect learning.

If `A` ranges over all 2⁶⁴ values and `g` can independently assume at least two values, the pair domain has at least 2⁶⁵ states. No injective mapping from that domain into a standalone 64-bit `C` exists. Therefore exact recovery of both from `C` alone is impossible. A 64-bit sum, XOR, or concatenation truncated to 64 bits must collide. Reversibility requires at least one of: a restricted `(A,g)` domain, an external reference/state, a wider `C`, or a transformation that does not promise recovery of both.

Minimal alternatives for owner review:

1. **Reference model:** `C₆₄` is an address into separately persisted `(A,g)` records. Collision-free assignment requires exhaustion handling; the address is not the complete information.
2. **Restricted-payload model:** `A` and `g` occupy disjoint known subdomains whose combined entropy is at most 64 bits. Specify bounds, encoding, overflow, and whether `A` is a value or address.
3. **Wider transform:** `C` exceeds 64 bits, while `C₃₂₊₃₂` denotes a later checked projection. Define what projection preserves and where dropped information resides.
4. **Lossy semantic model:** `C₆₄` preserves only information needed for `E`. State explicitly that `(A,g)` cannot in general be reconstructed.

The current implementation's `(logicalAddress << 32) | tokenID` is a bounded reference-like prototype: two 32-bit fields, with address exhaustion checked. It is not a derivation of the owner's `+` law. Ordered route composition need not be reversible for final-cell extraction; grid movement can be undone as path state, but extracting only a bit loses coordinates and other cell information. The ordered bit-string domain preserves order (`AB ≠ BA`) and propagates intermediate strings; it likewise does not establish a canonical owner operation.

Open decisions: exact domain and width of `g`; whether `C` must be exactly 64 bits; required information in `C`; whether `A` is computational input or address; overflow/collision policy; meaning and reversibility of `+`, `×`, `S`, and `T₆₄`; framing of direction symbols; whether ordered composition must itself be reversible. No choice is made here.
