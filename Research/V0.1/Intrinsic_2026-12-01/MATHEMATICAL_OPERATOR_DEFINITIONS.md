# Operator definitions and status

## Owner-defined foundation

Preserved: `A₆₄ + g = C`; `C₃₂₊₃₂ + S × T₆₄ = E`; 64/32 denote bit widths; elapsed physical time does not alter learning; temporal assignment is associated with a fixed computational route; PHS symbols retain their given bit frames; selection uses maximum score and inclusive 8-point tolerance.

## Existing provisional definitions

Tokenizer composition is ordered pair expansion `(left,right) → id`; IDs are allocated sequentially. Route address packs the low 32 bits of time and the representation ID. Path primitives currently select left/right, concatenate in either order, return the whole framed input, and use `double` as a terminator. Evidence score is exact-match fraction over labeled train/check rows, with a third set conditionally included when train/check gap exceeds a separate provisional threshold of eight points. None is established as owner-approved mathematical semantics.

## New isolated experimental definitions

Admission criterion: create a persistent pair only when observed current-stream saving `uses × 8 bytes` exceeds 24 bytes (12 composition + 12 temporal route record), iterating compositions for at most 32 rounds. Recursive route test uses ordered functional composition where the prior output becomes the next left input. Context experiment uses the first framed field as the dispatch key and picks among existing primitive paths using training labels. These definitions are reversible hypotheses; they do not redefine `+`, `×`, temporal mathematics, or PHS axioms.
