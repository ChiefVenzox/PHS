# PHS-Sync — reversible directional operator experiment

## Provisional domain and transitions

The isolated PHSBitGrid domain is a finite rectangular array of bits in {0,1}, width w, coordinate (x,y), current bit, ordered route, propagated destination bits, and undo trace. A frame is accepted only if its (length,bits) pair decodes to one of the six original PHS frames. The experiment assigns:

| Symbol | Frame | Δx, Δy | Inverse in this interpretation |
|---|---:|---:|---|
| Up | 1 | (0,-1) | Line |
| Right | 01 | (1,0) | Back |
| Diagonal | 010 | (1,1) | Double |
| Back | 10 | (-1,0) | Right |
| Line | 0100 | (0,1) | Up |
| Double line | 1010 | (-1,-1) | Diagonal |

A valid transition moves the cursor, reads the destination bit into current state, appends it to the propagated result, and appends the operation to the active route. A boundary failure or the 4,096-operation cap terminates without modifying state. A route ends when its finite operation list ends. Each move is O(1); route/undo trace storage is O(d) for d operations. The exact transition is reversible by its inverse move when both positions are in bounds; the full logged state is exactly reversible through undoLast.

These coordinate assignments are a new, unapproved interpretation; they do not redefine owner axioms. They were selected because they give six distinct state transitions and three inverse pairs, not recovered from a formal owner definition. See PHS_SYNC_OPERATORS.csv and PHS_SYNC_DISCOVERY_CPU.csv/_GPU.csv.

## Functional result

Search combined primitive operations without supplying the correct route. Depth 1 achieved 60/128 sealed; depth 3 selected diagonal.diagonal.up and achieved 128/128. The result changes the active state and intermediate bit trace, not just a string label. The experiment demonstrates a new behavior relative to one-step routes in this finite geometry. It does not establish that the owner intended this geometry or that the behavior transfers to another task domain. CPU/GPU route selection and scores were identical; the 21-sample full-workload GPU path was slower at both tested depths. See PHS_SYNC_DISCOVERY_CPU_21SAMPLE.csv and PHS_SYNC_DISCOVERY_GPU_21SAMPLE.csv.
