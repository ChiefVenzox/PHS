# Ordered composition, inference, and capability

## Source boundary

`IMG_0002` shows an input split `A | B`, ordered `AA, AB, BA, BB`, further combinations, decomposition, a collective composition leading toward a maximum result, and `AB − BA?`. The mark between `AB` and `BA` is an open handwritten question, not an established subtraction function. `ALGORITHM.md` §1 explicitly warns against forcing numeric subtraction. The notes do not define an evaluator for `AB`, a decomposition inverse, a score for a composite, or a criterion of cognitive inference.

## Four distinct claims

| Claim | What would constitute evidence | What exists now |
| --- | --- | --- |
| Stored composition | An ordered pair identity and expansion back to members | `Tokenizer.pair`, `children`, `expand`: yes for ordered byte/token representation. `AB` and `BA` are distinct pair keys. |
| Executable composition | Typed output of one computation consumed by another on new input | `IntrinsicRoute.run` recursively passes child strings; `RUnit.choose` passes a computed bit to a branch. Both depend on provisional semantics. |
| Learned computational relationship | Evidence-driven selection of a relation that generalizes on a defined domain, with fair controls | Finite grid/Boolean demonstrations and fixed candidate grammar; no owner-defined relation or general learning law. |
| Developed computational capability | Persistent G reuses earlier computation, changes behavior where needed, preserves a stated prior domain, and handles new independent inputs | Experimental G/R/C generations and a separate higher-order probe exhibit bounded instances; original PHS update and applicability remain unresolved. |

`FunctionalEngine.develop` exhaustively enumerates frame sequences to its depth bound; `evolve` concatenates members that were already in that search space. `OpenEndedLearner.propose` concatenates acquired routes to length at most nine, with a 64-candidate cap and externally supplied episode/context. `GraphEvolution` edits an existing read/choose root under a fixed conditional grammar. `RelationalEvolution` searches a fixed two-cell equality relation and selected alternative; `ConstraintEvolution` calls that same proposer. These are different computational experiments and cannot together be called a recovered composition law. The higher-order Phi-C probe consumes an acquired `choose` result in a new composition but is constructed separately and is not an accepted Phi-C generation.

Minimal provisional consumer: `u=f_A(1)=2` for `f_A(x)=x+1`; `v=f_B(u)=4` for `f_B(x)=2x`. Reversing the order gives `f_A(f_B(1))=3`. This illustrates what an executable intermediate requires: typed output, connection to a later input, and execution, beyond the stored spelling `AB`. It does not assert the handwritten `A` and `B` denote these functions.

The maximum-result note can be related only to the separate owner selection invariant: the highest valid score is delivered and all structures within eight percentage points remain eligible for learning. A composed structure does not become capable merely by being in `K`; its behavior and validity must be defined. Decision D6 asks for the typed composition/decomposition operation and the evidence that makes a collective composition an inference.
