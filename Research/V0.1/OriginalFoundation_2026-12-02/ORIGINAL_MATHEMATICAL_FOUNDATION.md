# Original PHS mathematical foundation — V0.1 decision boundary

## Source and status

The primary evidence is `Baseline/IMG_0001(1).jpeg`, `Baseline/IMG_0002(1).jpeg`, and `ALGORITHM.md` in the recovery workspace. The images were inspected directly. `ALGORITHM.md` is a typed project account that explicitly separates owner statements from experimental completions; it does not turn its prototype definitions into owner axioms. No original artifact was edited. Subscripts in `A₆₄ + g = C` and `C₃₂₊₃₂ + S × T₆₄ = E` are bit widths, not powers. Lowercase input `g` is distinct from evolving structure `G`.

Verified from the first page: `A` is instantaneous input time, `g` input, `C` transformation, `S` transformed result, `T` output computation, and `E` the resulting logical answer. The page describes converting text, number, and symbol inputs, but does not specify their mathematical type. Elapsed physical time is not a learning weight. The second page shows ordered `A | B`, `AA`, `AB`, `BA`, `BB`, further composition, and a question about `AB − BA?`; the dash is not an established subtraction operator. The drawings do not define `+`, `×`, execution semantics, a loss function, or a complete G update.

## F1 — Temporal assignment `A₆₄`

- **Exact source:** image 1 labels `A = Anlık girdi zamanı`; `ALGORITHM.md` §1 says `Zaman farkı öğrenmeyi etkilemez; sabit değerle ilişkilendirilen zaman bir yoldur` (time difference does not affect learning; time associated with a fixed value is a route).
- **Established:** time participates in addressing/association, with a 64-bit annotation. Wall-clock delay must not itself change learned behavior.
- **Ambiguity:** whether one `A` identifies an input event, a token/value, or a reusable route; assignment, equality, and overflow are undefined.
- **Candidate readings and minimal outputs (all provisional):** (a) event identity: two presentations of `g=AB` at logical events 7 and 8 yield `A=7` and `A=8`; (b) stable value identity: both presentations resolve to `A=7`; (c) structure-specific route: `AB` under structures `G₁,G₂` yields route keys `(7,G₁)` and `(7,G₂)`. None follows uniquely from the note.
- **Required invariants:** stable lookup under the chosen identity relation; no silent key reuse; elapsed delay cannot change a result on otherwise identical state/evidence.
- **Counterexample:** if an event counter changes `A` and scoring directly uses `A₂−A₁`, waiting alone changes a prediction, contrary to the temporal principle.
- **Computation/storage:** event keys grow with events; value keys grow with distinct values; structure-scoped keys grow with value–structure associations. All require an exhaustion policy.
- **Owner decision:** What object receives `A`, when are two assignments equal, and may `A` affect execution or only resolution?

## F2 — Domain of `g` and transformation `A₆₄ + g = C`

- **Exact source:** image 1 writes `A⁶⁴ + g = C` and labels `g = girdi`, `C = dönüştürme`; `ALGORITHM.md` §1 transcribes `A₆₄ + g = C` and says the exact arithmetic semantics remain open.
- **Established:** input and temporal assignment participate in a transformation. Neither `g`'s type/width nor the meaning of `+` or `C`'s total width is fixed.
- **Candidate readings:** (a) reference: `(A=7,g=AB)` is stored externally and `C=42` is its assigned handle; (b) restricted packing: if `A` is restricted to 32 bits and `g` to 32 bits, `A=1,g=2` gives `C=0x0000000100000002`; (c) lossy task projection: `(A=7,g=AB)` and `(A=8,g=AB)` both give `C=hash(AB)` when time is irrelevant to the task. These are examples, not adopted operators.
- **Required invariants:** declare whether recovery of `(A,g)` is required; if so, injectivity on the allowed domain and explicit collision/overflow behavior. Preserve the distinction between time and content.
- **Counterexample:** if `A` ranges over all `2⁶⁴` values and `g` has two independent values, at least `2⁶⁵` pairs exist. No standalone 64-bit `C` can encode them injectively. Truncated addition or XOR necessarily collides. This does **not** prove that the drawing requires a standalone 64-bit `C`.
- **Computation/storage:** a reference needs an external table; restricted packing needs domain limits; lossy projection may discard information required for later reuse. Current `Tokenizer.conversion` packs a 32-bit logical address and 32-bit token ID with a table and is only a prototype.
- **Owner decision:** What is the exact domain of `g`, what does `+` do, how wide is `C`, and what must be recoverable from it?

## F3 — The two 32-bit areas of `C₃₂₊₃₂`

- **Exact source:** image 1 writes `C` with `32+32` above it; `ALGORITHM.md` §1 says neural processing first applies two 32-bit areas and a third verification if needed.
- **Established:** two 32-bit areas are intended. Their contents, ordering, coupling, and relation to the first `C` are unspecified.
- **Candidate readings:** (a) address/payload fields: `(upper=1, lower=2)` holds route 1 and payload 2; (b) two transformations: `(u,v)=(1,2)` enters `f₁(u)=3`, `f₂(v)=4` before combination; (c) two verification views: `(1,2)` is checked independently against two trusted references, returning pass/fail pairs. Each produces a different computational object.
- **Required invariants:** say whether the pair is an exact partition, an interpreted projection, or two parallel views; specify endian/order and what the optional third check can validate without an independent reference.
- **Counterexample:** two copies of the same incorrect 32-bit value can agree with each other while both are wrong; two-area agreement alone is not error correction.
- **Computation/storage:** a packed pair uses 64 bits plus any reference table; two transformations require their definitions and intermediate storage; verification needs independent expected values or redundancy.
- **Owner decision:** What does each area contain, and is `C₃₂₊₃₂` the whole `C` or a projection of it?

## F4 — `S × T₆₄` and generation of `E`

- **Exact source:** image 1 writes `C₃₂₊₃₂ + S × T⁶⁴ = E`, labels `S = Sonuç (dönüştürülen)`, `T = çıktı hesaplaması`, `E = Ekrana verilen mantıklı yanıt`; `ALGORITHM.md` §1 says the highest success score is delivered.
- **Established:** a transformed result and an output computation participate in producing a logical answer. The written `×` and outer `+` are not defined arithmetic or composition laws. `T₆₄` has a 64-bit annotation.
- **Candidate readings:** (a) executable route handle: `S=AB`, `T=reverse` (ID 9) gives `E=BA`; (b) output computation as callable transform: `S=2`, `T(s)=3s` gives `E=6`; (c) arithmetic reading: `S=2,T=3,C=4` gives `E=4+2×3=10`. These outputs illustrate incompatible readings, not owner intent.
- **Required invariants:** specify types of `S`, `T`, `E`, evaluation order, and how the owner maximum-score rule selects among valid answer structures. A route ID alone cannot execute without an associated definition.
- **Counterexample:** if `T=9` is merely a route ID, numeric multiplication `S×9` does not implement that route. An answer with high historical score may still be wrong on a new input; the rule needs a validity domain.
- **Computation/storage:** executable `T` needs stored code/graph and evaluation cost; a handle needs a resolution table; arithmetic requires numeric types. The existing `Engine.answer` selects a path and returns its result, but this does not derive the second equation.
- **Owner decision:** What mathematical object is `T₆₄`, what do `×` and the outer `+` mean, and how does the selected structure produce `E`?

## F5 — Directional frames

- **Exact source:** image 1 shows up `1`, right `01`, diagonal `010`, back `10`, line `0100`, double line `1010`; `ALGORITHM.md` §2 records the same mapping and explicitly labels executable roles experimental.
- **Established:** six ordered framed codes exist. Length accompanies bits in the implementation.
- **Candidate readings:** (a) symbolic vocabulary: `1` names Up without an execution rule; (b) grid movement: Up from `(1,1)` leads to `(1,0)`; (c) graph port: Up selects a gate input in a three-port node. Only (a) is directly entailed by the frame notation; (b,c) are prototypes.
- **Required invariants:** retain exact bits and lengths, preserve order, specify segmentation and invalid-frame behavior before executable interpretation.
- **Counterexample:** `1010` can be one Double-line frame or two Back `10` frames without lengths/boundaries. Therefore raw concatenated bits do not uniquely decode a program.
- **Computation/storage:** framed symbolic storage needs lengths; movement needs geometry and boundary rules; ports need node/edge semantics. No timing or accuracy result identifies the owner meaning.
- **Owner decision:** Do the six codes denote movement, structural relations, operations, or only labels pending another law? What does one frame do to computational state?

## F6 — Ordered composition and inference

- **Exact source:** image 2 shows `A | B`, `AA`, `AB`, `BA`, `BB`, later longer combinations and `AB − BA?`; `ALGORITHM.md` §1 says these are bit compositions rather than mandatory numeric subtraction.
- **Established:** order matters; a result may be composed again. The sketch mentions decomposition, cognitive inference, collective composition and reaching a maximum result but supplies no formal inference operator or score for a composed structure.
- **Candidate readings:** (a) stored pair: `pair(A,B)=p₁` expands to `AB`, whereas `pair(B,A)=p₂` expands to `BA`; (b) executable function composition: with `f_A(x)=x+1`, `f_B(x)=2x`, `f_B∘f_A(1)=4` while `f_A∘f_B(1)=3`; (c) graph reuse: `u=f_A(x)`, `v=f_B(u)` passes a computed intermediate into a later node. Only ordered representation is already implemented without a new semantic rule.
- **Required invariants:** explicit input/output types, order, decomposition rule, and a criterion for when a new composition is a learned capability rather than a stored expression.
- **Counterexample:** saving the string `AB` does not establish that executing it computes anything or generalizes beyond the stored example.
- **Computation/storage:** pair DAGs can share definitions but need an executor for functional behavior; exhaustive compositions grow rapidly with depth; reusable graph nodes need dependency and validity information.
- **Owner decision:** What operation combines `A` and `B`, what does `AB − BA?` ask computationally, and what observable relation certifies inference?

## F7 — Intrinsic `G` resolution and development

- **Exact source:** `ALGORITHM.md` §1 says old routes combine while evolving; the second sketch carries combinations forward. The current owner brief states that established `G` should be resolved and reused when a new input arrives.
- **Established:** development should preserve useful prior structure and make intermediate computation available; the original notes do not give a complete update operator or a rule for choosing among matching G structures.
- **Candidate readings:** (a) resolve a stored structure by exact input key, then apply a defined local edit; (b) resolve by a learned applicability relation, then develop a shared substructure. For example `G₁(A)=AB` and new input `B` might select `G₁` by a declared relation or leave it inapplicable; the notes do not decide. Current fixed-grammar search is a third **implementation**, not a recovered owner law.
- **Required invariants:** stable G identity; explicit applicability and evidence semantics; unchanged substructures preserved; old accepted behavior maintained on its stated domain; generation changes atomically; output inference uses a stable generation.
- **Counterexample:** choosing an unrelated new graph with the same output on one example does not demonstrate development of prior `G`; a graph that preserves finitely stored rows may still fail on unobserved inputs.
- **Computation/storage:** exact-key lookup can be indexed but may miss related inputs; learned applicability requires a defined feature/relation and its own evaluation cost; local edits may share memory, while current proposal scanning, full fingerprints, and serialization remain global.
- **Owner decision:** Define `resolve_PHS(g,{Gᵢ})` and a permitted local development operation `Δ_PHS(G,g,e)→G′`, including its applicability and preservation criterion. Until these are defined, an intrinsic original-PHS learning experiment is **BLOCKED**.

## Selection rule, separate from structural acceptance

The owner rule is `Bmax = max(B₁, B₂, ..., Bₙ)` and `K = {Nᵢ : Bmax − Bᵢ ≤ 8}`. The highest-scoring valid result is delivered; all members of `K` remain eligible for learning. For scores `94, 90, 85`, the delivered score is `94` and the learning set contains the `94` and `90` structures. The prototype's exact rational `Score` and `selectIfAvailable` implement this threshold for supplied candidate scores. The formula for deriving all `Bᵢ` from original PHS mathematics and the validity predicate are not fixed. A 100% structural admission check in Phi-R or Phi-C is an experimental preservation policy; it does not replace `K`.
