# Typed applicability, experimental only

`AInput` is a fixed-width optional-bit observation; `representationHint` is excluded from selection. Each `ARelationship` declares input width, required original cell values, whether a typed bit intermediate is required, and a bit output operation. `ARegistry` indexes by width, then checks every candidate relationship. Four classes are full, partial (missing typed intermediate), inapplicable (known requirement conflict), and insufficient (unknown required cell).

G-A01: four networks shared the same misleading representation hint and were classified full/partial/inapplicable/insufficient after checking five relationships. Partial requires a runnable producer and a dependent relation. No task identifier was used. This proves the small fixture's decision uses computational requirements, not semantic discovery in arbitrary inputs. Index construction and candidate scanning are included separately in `BENCHMARK_RESULTS.csv`; lookup is not claimed constant-time semantic resolution.

The owner-approved Principle A constrains what resolution must mean. The descriptor vocabulary, width index and bit operations are reversible experimental infrastructure. General `Resolve(g,{Gᵢ})` remains blocked by D1–D6 and by an owner-defined relationship/applicability semantics.
