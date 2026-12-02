# Directional semantics audit

## The exact owner frames

| Direction | Bits | Length | Source |
| --- | --- | ---: | --- |
| Up | `1` | 1 | `IMG_0001`; `ALGORITHM.md` §2 |
| Right | `01` | 2 | same |
| Diagonal | `010` | 3 | same |
| Back | `10` | 2 | same |
| Line | `0100` | 4 | same |
| Double line | `1010` | 4 | same |

`Core.swift` `PHS.frame` and `PHS.decode` preserve the six exact `(length,bits)` pairs. This is a valid representation check. The bit strings are not a prefix-free code: `10·10 = 1010`, so frame boundaries or lengths are necessary. The handwritten page does not define a state transition from any code.

## Executable uses and provenance

| Code path | Assigned action | Source of action | Audit judgment |
| --- | --- | --- | --- |
| `Core.swift` `Path.run` | Up takes left input, Right right input, Diagonal concatenates `a+b`, Back concatenates `b+a`, Line returns whole input, Double terminates | Prototype switch over labels | Predetermined string operations; not derived from frame bits. |
| `Intrinsic.swift` `IntrinsicRoute.run` | Reapplies left/right/concatenation and feeds child results into parent; Double is unavailable | Explicit recursive interpreter | Demonstrates a provisional intermediate consumer; not original frame semantics. |
| `Directional.swift` `experimentalGridOperators` and `PHSBitGrid.step` | Coordinate deltas `(0,-1),(1,0),(1,1),(-1,0),(0,1),(-1,-1)` | Manually assigned geometry | Real state transitions inside the isolated grid experiment, but geometry is not derived from bit codes. |
| `Functional.swift` and `OpenEnded.swift` | Enumerate and execute bounded frame sequences with the grid mapping | Fixed route grammar plus supplied demonstrations/context | A learned route in this geometry, not proof that the original directions mean movement. |
| `GraphEvolution.swift`, `RelationalEvolution.swift`, `ConstraintEvolution.swift` | `read(cell)` and `choose(gate,zero,one)` DAG; some edge roles carry frame labels | Manually chosen Boolean graph ports | Operational graph capability, not a derivation of all six original frames. |

Thus current programs *use* the frames as labels and faithfully retain their bit representations. No implementation computes its action from the bit pattern under an owner-defined law. For example, replacing the Up frame's bits with another valid label while keeping the switch case would preserve `Path.run` behavior; that action depends on the case name. This is a source-level audit argument, not a new runtime result.

**Decision D5:** define the state on which one frame acts, the transition for each of six codes, and how a sequence is segmented. Until then, geometric movement, string operations, and graph ports remain separate provisional interpretations. No mapping is promoted here.
