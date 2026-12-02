# Owner decisions that block original PHS learning

These are questions, not requests to approve an existing Phi implementation. Each refers to a worked candidate and counterexample in `ORIGINAL_MATHEMATICAL_FOUNDATION.md`. Answering D1–D4 and D7 is prerequisite to deriving an original PHS computation; D5–D6 then determine its structural language. No option is selected here.

| Priority | Decision | Answerable question | Why it blocks |
| --- | --- | --- | --- |
| D1 | Input and time | What exact type/bit width is `g`; what receives `A₆₄` (event, value, or structure route); do equal values share an `A`? | Defines the domain of the first equation and G lookup. |
| D2 | First transform | In `A₆₄ + g = C`, what operation is `+`, what is `C`'s total width, and must `(A,g)` be recoverable from `C`? If yes, where is information beyond 64 bits stored? | Prevents a silent collision or invented packing law. |
| D3 | Two areas | What does each 32-bit area of `C₃₂₊₃₂` contain, in what order, and is the pair all of `C` or a projection? What independent reference makes a third check meaningful? | Determines an executable representation and verification rule. |
| D4 | Output equation | Is `T₆₄` an executable computation, a reference to one, or a numeric value? Define `S × T₆₄`, the outer `+`, and the type/validity of `E`. | Needed to evaluate and compare candidate answers. |
| D5 | Directions | For each of the six exact frame codes, what state transition (if any) does it denote? How are adjacent frames segmented? | Labels alone cannot generate or execute a PHS program. |
| D6 | Composition | What is the typed operation behind `AA, AB, BA, BB`; what does `AB − BA?` ask; when does a composition's output become another structure's input? | Distinguishes storage from inference and capability. |
| D7 | Intrinsic G | Given new `(g,e)` and existing `{Gᵢ}`, what rule determines applicable `G`, permitted local change, preservation domain, and acceptance of `G′`? | No original update law is available; fixed grammar search cannot stand in for it. |

**Selection invariant requiring no reinterpretation:** `Bmax = max(B₁,...,Bₙ)`; `K = {Nᵢ : Bmax − Bᵢ ≤ 8}`. The maximum valid result is delivered and all eligible structures may keep learning. Owner clarification is still needed for the original score `Bᵢ` and validity predicate; this does not license a 100% acceptance replacement.

Suggested response format for each decision: choose a reading or provide a new definition, give one input and expected output, and state whether exact reversal is required. A decision can remain open; implementation will then remain blocked at that boundary.
