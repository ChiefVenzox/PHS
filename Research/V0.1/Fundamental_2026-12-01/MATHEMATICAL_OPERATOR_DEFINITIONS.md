# Mathematical operator definitions — V0.1 status

## Owner-defined, preserved

The original equations A₆₄ + g = C and C₃₂₊₃₂ + S × T₆₄ = E remain as written. The subscripts are widths. Physical elapsed time is not a learning parameter. The six directional frames and the maximum-score/eight-point selection rule are preserved.

## Existing implementation assumptions

Tokenizer composition is ordered pair identity over UTF-8 bytes. The current string Path maps directions to left/right extraction, concatenation, whole-input return, or a terminator. Evidence is exact-match agreement across labeled sets; third validation is triggered by a provisional train/check gap. Temporal IDs are stable addresses. These are not owner-approved meanings for the original equations or direction symbols.

## Isolated PHS-Sync hypothesis

For finite grid state X=(cells,w,(x,y),q,route,trace), each frame decodes to one displacement vector. A valid move changes (x,y) by that vector, sets q to the destination bit, appends q to propagated bits, and appends the operation to the route. Domain requires every cell in {0,1}, width positive, current coordinate valid, and destination in bounds. Invalid movement leaves state unchanged and terminates that route. Inverse pairs are Up/Line, Right/Back, and Diagonal/Double under the chosen vectors. Runtime per move O(1); trace storage O(d). Candidate family count through depth d is sum(6^i, i=1..d); at d=3 there are 258 routes.

Consequences: route sequences can reach displacements no single direction reaches. The selected depth-three route extracted the target bit on all sealed examples in the controlled task. This does not establish the owner's intended operator semantics. A different owner definition could change behavior and reversibility.

## Isolated PHS-T admission hypothesis

In the experimental binary record, a packed route unit costs 8 bytes, each ordered pair record 12, each temporal record 12, and headers/frames/integrity are measured directly. Admission tests observed non-overlapping pair reuse against 24 bytes of pair+route cost; composition repeats for at most 32 rounds. The serializer selects direct bytes whenever the complete direct file is no larger than the complete composed file. Complexity per pass is O(n) over current token count; memory is O(n+r), where r is retained definitions. This is a local heuristic, not a globally optimal coding theorem.

## Persistence envelope

PHSE version 1 stores a sorted-key JSON engine state behind a magic/version/length header and SHA-256 payload digest. Decode validates the digest, schema/backend, route identity, evidence bounds, tokenizer IDs, acyclic child ordering, and temporal uniqueness. This is reversible serialization, not learning.
