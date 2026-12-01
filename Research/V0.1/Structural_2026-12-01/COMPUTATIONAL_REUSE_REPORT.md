# Computational reuse

Shared prefix execution caches each intermediate `(x,y,bit)` state for a grid observation and lets descendant routes reuse it. The cache is scoped to one observation; it does not use expected sealed answers. Route execution attempts fell 98,496 → 31,104 for 258 candidates and 144 examples, with exact score parity. CPU scoring median fell 2.492 → 0.722667 ms; GPU scoring median fell 2.832791 → 1.127417 ms (21 runs each). Logical temporary payload increased 6,168 bytes. The cache avoids repeated work but adds state storage.

Temporal token addresses were not used as cache keys: there is no evidence that temporal assignment improves reuse beyond an ordinary route identity. A no-temporal/ordinary identifier implementation can use the same prefix plan. This distinction remains an open owner-mathematics question.
