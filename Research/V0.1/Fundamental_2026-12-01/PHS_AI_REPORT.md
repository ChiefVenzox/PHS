# PHS-AI — computational intelligence core

The existing actor still performs tokenization, timestamped route lookup, route filtering, evidence scoring, output, and asynchronous evolution. Its behavior is supervised exact-label selection over the existing string-path primitive set. The provisional PHS-Sync grid task is a separate implementation boundary, not yet wired into Engine.answer.

In that controlled task, 6 primitive symbols generated candidate expressions up to depth 3 (258 candidates total). Selection used 96 learning and 48 validation grids only. It selected diagonal.diagonal.up, scoring 100% on both. A sealed 128-grid partition was evaluated after route freeze: 128/128. The best depth-1 expression scored 60/128. This is evidence that composition of the provisional directional transitions can reach a location unavailable in one move. It does not establish general learning, broad task transfer, or semantic understanding. Data construction defines the target as the bit at coordinate (3,2); the route itself is found by bounded enumeration, not manually inserted.

Failures and limits: the task has one known geometric operation family; maximum search depth is fixed at three; labels are supplied; search cost grows exponentially; and this interpreter is not part of the production Engine selection path.
