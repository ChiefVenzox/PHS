# Functional Transfer Report

Conditions were frozen before sealed evaluation; all use deterministic seeds. A: same learned displacement, unseen cells, 128/128. B: same displacement with new grid dimensions and start position, 128/128. C: new displacement `(1,2)` with no retraining, 61/128. Candidate selection used only train/validation (and conditional third evidence); sealed expected bits were not passed to the engine.

The first two results show route reuse under the same relative operator rule. They do not show generalization to a new computational objective. Condition C is 47.66%, consistent with chance on a balanced random binary target. All 258 routes were exhaustively evaluated during development; a stored route can be reused without repeating that search, but the experiment did not compare an equivalent fresh search budget or show accumulated knowledge lowering total computation. See `FUNCTIONAL_TRANSFER.csv`.
