# Public-source safety repair final validation

## Source

- Public baseline: `a6a2f07b96308334a106c1df9f98c2188f160e81c0eed3a1c0e9d53f2856f190`.
- Pre-repair public `Core.swift`: `cb22678243178b7243cfefdef70acda01135191561551e80d81dbb81bd35349f`.
- Historical research files listed in the pre-repair root `SHA256SUMS.txt` still match those hashes.

## Separate requested checks

- CPU Release build: **PASS**.
- `--safety-checks`: **PASS 14/14**.
- Default V0.1 CLI: **PASS**. MLX GPU tests: **NOT RUN**.
- OpenEnded, Graph, Relational, memory, Fundamental, integrated, structural, adaptive-task, sustained, policy, restart, validation-audit, intrinsic: **PASS** in a disposable workspace.
- Strict NV / Adaptive / Constraint historical drivers: **FAIL closed** on protection mismatch, as required.
- Compatibility reruns with `PHS_ALLOW_HISTORICAL_PROTECTION_MISMATCH=1`: **PASS** for NV, Adaptive, Constraint, CHAT, CL, CC, CD and IR. BEFORE manifests were not rewritten.
- Historical CC14 and CD11 FAIL records remain in their original directories.
- SA-018: **NOT PRESENT IN PUBLIC SOURCE**.
- Live cardinality and original `Δ_PHS`: **BLOCKED**.
- Stage B/C and 100,000-operation scaling: **NOT RUN**.

## Publication boundary

This publication includes the repaired public Swift source, the `--safety-checks` suite, current-rerun logs and sanitized reports. Historical research directories and protected BEFORE manifests were preserved.
