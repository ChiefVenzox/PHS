# Mathematical Operator Definitions — V0.1 Status

## Preserved owner statements

`A₆₄ + g = C` and `C₃₂₊₃₂ + S × T₆₄ = E`; subscripts denote widths. Physical elapsed time does not affect learning. Symbols remain Up `1`, Right `01`, Diagonal `010`, Back `10`, Line `0100`, Double line `1010`. Selection remains Bmax and the inclusive eight-point set K. Structural evolution remains `Nnew = E(N₁,…,Nₖ)`.

## Prototype meanings (experimental only)

PHS-T maps UTF-8 bytes to UInt32 IDs; ordered pairs define compositions. A logical timestamp is assigned per ID and packed as high time/low ID. Validation compares these fields against trusted table values. This is address checking and reference-based repacking, not autonomous error correction.

PHS-Sync grid hypothesis: zero-based integer coordinates `(x,y)` with positive x right and positive y down; rectangular row-major bit array; state is `(cells,width,height,position,currentBit,route,trace)`. Input is a grid plus start coordinate; output is the current cell’s bit after route execution. The six symbols use unit offsets documented in `PHS_SYNC_REPORT.md`. Ordered composition concatenates symbols and preserves their frame-bit sequence. A frame must exactly match one original symbol; stepping off-grid rejects without state mutation; undo restores position and bit. Integrated search terminates at depth 3 (the lower-level simulator rejects beyond 4096 steps). These movement meanings do not follow from the owner's frames and require explicit approval before being treated as foundational.

## Owner decisions still required

1. For `A₆₄ + g = C`, example `A=5, g=3`: should `+` mean numeric addition (`C=8`), ordered bit/representation composition, or another PHS operation? Specify operands and output domain.
2. For `C₃₂₊₃₂ + S × T₆₄ = E`, example `C=(id=7,time=5), S=3, T=2`: should `×` mean numeric multiplication, route application, or composition? Define what `+` does to those results and what E’s type is.
3. For an exact frame `010` at coordinate `(2,2)`, should it move to `(3,3)` as this hypothesis assumes, encode a different relation, or remain uninterpreted? Approve or reject the entire offset table and boundary rule.
4. When two routes each score 98 but return different values for the same unseen input, should deterministic name order deliver one, should both be delivered, or should output remain unresolved? Define abstention/tie behavior.
