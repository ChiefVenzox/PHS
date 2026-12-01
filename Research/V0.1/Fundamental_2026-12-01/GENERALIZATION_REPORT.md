# Generalization audit

The primary positive result is a bounded bit-grid task. Candidate sequences are generated from all six PHS directions to depth three. Learning uses 96 independently seeded grids and validation uses 48 different grids. The selected expression is frozen before 128 sealed examples are scored. It achieves 128/128, versus 60/128 for the best depth-one route. The correct sequence was not manually inserted.

The task itself is narrowly structured: expected output is the bit at coordinate (3,2), starting from (1,1). Therefore the result establishes generalization only within this fixed translation family and bit-grid distribution. It does not generalize to another width, grid topology, target, symbolic operation, or natural-language task.

The earlier 100% internal route that produced 0% on held-out evidence remains a counterexample to treating score as correctness. The Turkish context experiment also uses supplied tags rather than inferred meaning. PHS-AI has not demonstrated independent task acquisition outside these controlled labels.
