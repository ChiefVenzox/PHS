# Adaptive task acquisition

Condition A (same objective, unseen inputs) and B (same displacement, changed grid/start) retain the previous 128/128 results. The prior zero-shot changed objective was 61/128; arbitrary new objectives cannot be inferred without observations.

For condition C, two new labeled subtasks independently taught `right` and `diagonal`. A later final task supplied separate training/validation observations. Cold exhaustive depth-2 search used 42 candidates, 11,232 primitive attempts and median 0.358 ms; the prior-structure candidate set used 2 candidates, 576 attempts and median 0.020833 ms. Both achieved 128/128 on a sealed set. The prior subtasks cost 12 candidate evaluations in total and are recorded separately; excluding that acquisition cost would overstate savings. With structural combination disabled, two individual routes reached 67/128. Ordinary sequential composition had the same candidate set, cost and accuracy as the warm mechanism. This is transfer of learned route pieces and search narrowing, not evolution beyond sequence.

Only fixed geometric bit-extraction families were tested. Context-dependent objectives and unrelated task families remain NOT RUN. Final labels were used only by the evaluator after route selection.
