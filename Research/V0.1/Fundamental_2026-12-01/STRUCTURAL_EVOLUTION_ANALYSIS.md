# Structural evolution analysis

The bounded PHS-Sync search begins with one-step directional routes, then generates ordered sequences by appending another primitive. The selected depth-three route reached an output location unavailable to any one-step route. This is functional development relative to the experimental grid transition system.

The existing Engine's optimizer behaves differently: it copies eligible paths, selects copies per input tag, adds a branch dispatcher and fallback, evaluates preservation and score improvement, then activates the branch. This can reuse existing mappings, but it does not feed one route's output into another route. Route union and route composition therefore remain separate mechanisms.

The new grid route is not yet committed into Engine generations, and the prior engine structure is not functionally fused with it. Thus the experiment demonstrates a candidate-level composed computation, not an integrated structural neural evolution cycle. Active/archived path count is not a memory reduction measure. Search growth is exponential in depth and currently capped at three in the functional study.
