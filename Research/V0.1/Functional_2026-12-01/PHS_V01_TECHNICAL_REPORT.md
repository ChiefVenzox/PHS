# PHS V0.1 — Functional Integration Report

## Scope

This is a V0.1 continuation based on `Fundamental_2026-12-01`. The six original PHS frames, owner selection rule, original Engine, existing research, and 42-entry experiment ledger were preserved. Geometry is an opt-in experimental subsystem. No version advance or change to unresolved owner mathematics was made.

## Integrated run

The new `--integrated` path executes a complete finite bit-grid cycle: acquire dimensions/start/cells; encode ordered input with PHS-T; assign temporal routes; validate packed low/high 32-bit token/time fields; use third labeled validation only when train/check gap exceeds the 8-point threshold; enumerate and execute directional routes; score and select Bmax; deliver the selected output; retain all candidates within eight points; run copy/concatenation controls; and serialize PHFE state. Labels for sealed evaluation remain in the external harness.

Selected route: `diagonal.diagonal.up`. Evaluated expressions: 258 (all sequences at depths 1–3). Train/validation: 100%/100%. Sealed fixed task: 128/128. Changed dimensions/start but same relative displacement: 128/128. New displacement without retraining: 61/128. Near-maximum routes retained: 8. New combinations admitted: 0. Previous route capabilities preserved: yes. Geometry remains an unapproved hypothesis.

Internal confidence (100%) derives from labeled train and validation evidence; it is not a probability. Structural validity and candidate agreement are separately recorded. The harness computes task accuracy after inference. The shifted task result shows internal confidence can remain high while objective accuracy falls near chance.

## Persistence

PHFE wrote an actual serialized 78,643-byte experimental state including tokenizer, routes, train/check/third evidence, backend, depth, active/archive data, and version/revision metadata. Filesystem size equaled serialized size. Byte-identical restore and corrupt/truncated rejection passed. Its independent Process A saved 70,952 bytes and exited; Process B restored, reproduced output/route, added 48 observations, reevaluated, and saved 97,194 bytes. Separately, the existing PHSE Engine passed its Process A/Process B continued-learning experiment: 4,867 bytes restored; output/T64 matched uninterrupted execution; post-observation state was 6,759 bytes; corrupted and truncated inputs rejected.

## Compute

On the fixed integrated workload, Release development/scoring medians were 6.920458 ms CPU versus 8.634166 ms GPU. A 128-call inference batch was 0.987916 ms CPU and 1.008042 ms GPU in single samples; the route itself remains CPU. These measurements do not show a stable GPU crossover. Peak memory, allocations, energy, and prolonged growth remain unmeasured.

## Structural learning and generalization

Independently learned `right` and `diagonal` routes each performed below 70/128 on a final task, while their ordered composition solved 128/128. Copy and relation-union controls scored at most 67/128. Direct sequential execution matched the composed result exactly at 128/128, so structural evolution did not beat its control. Same-objective route reuse transfers across unseen inputs and grid dimensions, but a changed objective does not. Exhaustive enumeration cost remains 258 candidates; no reduction in subsequent search cost has been demonstrated.

## Integrity and limits

Before edits, the project was archived as `Snapshots/pre_functional_2026-12-01.tar.gz` (1.5 MB compressed) and SHA-256 recorded. The historical manifest’s four mutable source mismatches were verified as prior implementation changes; owner baseline and other checked original artifacts remain intact. Historical manifests were not rewritten. The 42-entry ledger is preserved; EXP-042 now records partial sealed-task evidence (status counts: 1 falsified, 1 not implemented, 4 not run, 29 partially verified, 7 verified).

Still open: owner definitions for `+`, `×`, and directional symbols; label-independent success; conflicting maxima; useful temporal computation; new capability beyond sequential composition; efficient route reuse; naturalistic transfer; and resource bounds. This does not complete the architecture.
