# Loop detection and alternatives

G-A03 repeated a verified output twice without development. G-A04 repeated an unresolved `hold` state and, separately, a state with independently failed verification. Each time the controller avoided another identical execution, tried one applicable alternative and invoked the first-stage verifier again. G-A05 observed `0→1→0` under `invertIntermediate` and terminated unresolved when no justified alternative existed. Every path was bounded by an operation budget.

The detector uses exact experimental-state equality and zero verified progress. It neither proves semantic stagnation for original PHS nor treats a changed output as progress. The matched-budget no-loop ablation in `LEARNING_CONTROLS.csv` returns unresolved; accepted G remains unchanged on rejected alternatives.
