# Recursive intermediate inference

The isolated state carries original input, current optional bit, accepted G identity/generation, planned relationship, previous intermediates, attempted alternatives and a fixed operation budget (1–64). A relation executes only when input requirements and its intermediate type are met. The original input is passed unchanged at every step. G-A06 used `readOriginal(0)` then `invertIntermediate`: 1 became a typed intermediate, then 0 was independently verified. The first 1 was not promoted to verified knowledge.

A state key includes original input, current intermediate, G identity/generation, active relationship and verified progress. Exact repeated state without progress triggers loop handling; output equality alone does not. A verified result returns before loop handling. Budget exhaustion returns unresolved. The bit-domain operations are provisional and do not define original `S × T₆₄` or directional execution.
