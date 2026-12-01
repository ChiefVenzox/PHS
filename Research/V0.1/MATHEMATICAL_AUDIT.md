# Mathematical audit

## Owner-defined foundation

- `A₆₄ + g = C`; `C₃₂₊₃₂ + S × T₆₄ = E`; subscripts denote widths.
- A, g, C, S, T, E retain the definitions in `ORIGINAL_FOUNDATION_RECOVERY.md` and `ALGORITHM.md`.
- Ordered composition distinguishes AB from BA; the sketch shows recursive combination.
- Temporal assignment is part of the computational route; elapsed wall time must not change learning.
- Directional/line symbols and six bit patterns are transcribed from the image.
- Highest valid result is delivered; all candidates within eight percentage points of the maximum are retained for learning.

## Unresolved owner operators

No literal integer, Boolean, or bitwise definition for `+` or `×` is supplied. The recovered source implements token/time packing and path-program execution as provisional transformations; it does not implement conventional addition/multiplication under those symbols. PHS direction-to-operation assignments are also experimental.

## Provisional definitions and audit

### Ordered composition

Leaves are UTF-8 bytes 0…255. Each ordered pair receives a monotonically allocated ID starting at 256 and stores both child IDs. Repeated non-overlapping pair passes reduce a sequence; expansion uses a stack. Composition IDs are unique for ordered pairs within a tokenizer state, but whole-string canonicality is not claimed. IDs are deterministic for the same learning order, not globally canonical across differently ordered corpora. ID exhaustion currently traps at the `UInt32(exactly: …)!` allocation; a recoverable bounded-memory policy remains unimplemented.

### Temporal routing and 64-bit packing

For each encountered token ID, `timestamp` allocates a stable UInt64 counter value. `C` packs the low 32-bit time word and token ID into 64 bits. The implementation limits time to UInt32.max and traps on exhaustion. Repeated lookup returns the stored time; a 10 ms elapsed-time check passed. This is a logical counter, not physical time. Inference assigns route times to encountered output tokens and can grow the table; no eviction bound exists.

### Validation

Area 1 compares the low half to the trusted representation ID; area 2 compares the high half to trusted time. If either disagrees, area 3 rebuilds from the trusted values. The corruption suites recover selected single-, double-, and burst-bit patterns because the original is supplied. This mechanism is not autonomous error correction. With both reference values unavailable, both correctness checks cannot be independently performed.

### Learning scores and thresholds

Scores are exact rational percentages over nonempty labeled splits, with at most 1,000 examples per split. If train/check scores differ by more than `thirdValidationThreshold`, the third set is included in a three-way mean; otherwise the first two are averaged. That threshold is provisional. `learningTolerance` is a separate constant, initially 8 points, used for `K={N:Bmax−B(N)≤8}`. The example selects N4 at 98 and retains N2 at 94 and N4 at 98. Equal score ties select the lexicographically earliest route name.

The `Score` comparator uses full-width products, while addition/subtraction use ordinary Int64 products. The enforced small split limits keep current toy calculations in range; the general Int64 overflow precondition is not proven for arbitrary future extensions. Selection on an empty score dictionary traps, and a zero-score route can win because no absolute success threshold exists.

### Evolution

The proposed merge is a context dispatch over copies of near-maximum paths, with a global fallback. It is accepted only if none of the currently correct labeled examples in train/check/third regress and the merged labeled score strictly exceeds the best existing score. This gives a concrete finite test for the included toy tasks, not a general capability-preservation theorem. The split-derived branches are not a mathematically unique composition law.

### Complexity

Tokenizer passes are O(n) per reduction level plus dictionary lookup; repeated pair creation and recursive tree representation can produce O(n) definitions for high-variation inputs. Encoding uses O(n) transient sequence storage; decoding uses O(expanded bytes) output and stack space bounded by tree depth. The archive writer sorts definitions/routes for deterministic output, adding O(m log m) sorting for m records. MLX reduction input is O(paths×examples) Int32 storage and O(paths×examples) addition work.

## Experimentally verified and unresolved

The recovered experiment suite verified small exact-rational selection, six frame mappings, trusted-reference corruption recovery, two generations of the contextual merger, and CPU/GPU integer reduction equality. It did not settle the owner operators, semantic success, route ontology, independent intelligence, automatic unbounded discovery, or maximum-selection guarantees when candidates are unfinished.
