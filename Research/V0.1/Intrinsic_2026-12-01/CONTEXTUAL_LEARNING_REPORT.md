# Contextual route experiment — 2026-12-01

A small labeled fixture models Turkish `yüz` with explicit `face` and `swim` context tags. A branch is assembled by selecting among existing PHS primitives using training labels only; two separate held-out examples are then evaluated. Result: 2/2 held-out in the fixture. The identical uncontextualized input with two conflicting outputs remains at 50% (`EXP032_035_audits.csv`).

This proves context-field dispatch can select different existing routes in a controlled example. It does not demonstrate semantic understanding or autonomous natural-language context extraction. Context tags are supplied as input structure, and the relation can only be distinguished when that context is present. Previous observations are retained in the contradictory case.
