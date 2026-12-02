# Failure analysis

The new learner successfully constructs a route beyond the fixed depth-three plan, but G7 fails. The 1,300-proposal cold control uses the same six primitives and roughly the same total candidate-evaluation budget as the learner's three acquisitions; it also scores 128/128. Ordinary concatenation of acquired routes yields the selected nine-step program. A supplied context phrase selects the relation, so autonomous context discovery remains absent.

The cold control measures only new-task search, while the full learner's 157,478 candidate evaluations include prior acquisition. The CSV marks this difference. An independently executed ordinary sequence control includes prior acquisition and reaches the same 128/128 with fewer candidate evaluations and primitive operations. Lookup resource cost and control persistent storage are `NA`; memoization has no repeated rows in this fixture. No speed or memory advantage is claimed.

The experiment covers only grid final-cell extraction. A preliminary cap of eight operations prevented composition of the acquired three-step component routes. Raising the bounded experimental cap to nine allowed the third relation; this was a representation limit in the experiment, not evidence for a new learning principle. The original mathematical operators remain unresolved.
