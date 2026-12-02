# Anonymous episodes

`AnonymousDemo` contains `FunctionalObservation(cells,width,start)` and one observed output bit. It contains no target coordinate. Episode IDs `episode-73`, `episode-19`, and `episode-42` are opaque strings, not Swift enum cases. Training, validation, conditional third, and sealed rows use distinct deterministic seeds; equality checks reject overlap among the first three partitions. The sealed rows remain in the harness.

The 64/32/16 demonstration partitions acquired east-twice and north-once, then a new four-east-one-north relation. Exact context strings select a relation at inference. Unknown context and absent context across conflicting routes abstain. An additional sparse 1/1/1 episode was rejected because candidate routes agreed on demonstrations but disagreed on unlabeled one-hot probes. A conflicting output for an identical observable input in train and validation was rejected as partition overlap. These probes test the provisional final-cell function; they are not a general proof of ambiguity for arbitrary programs.

This still relies on a supplied episode boundary and supplied context phrase. It does not infer that boundary or derive the phrase from raw observations. A direct context-to-route lookup matches correctness, so context routing itself is not an intrinsic capability gain.
