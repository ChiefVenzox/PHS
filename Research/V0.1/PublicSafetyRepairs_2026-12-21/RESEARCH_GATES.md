# Public-source safety repair gates — 2026-12-21

| Gate | Status | Executed evidence and limit |
|---|---|---|
| PSR-01 confirmed public defects | PASS | `--safety-checks` 14/14: SA-001, SA-003, SA-004, SA-005, SA-012, SA-013, SA-014, SA-015, SA-016, SA-017, SA-019, SA-020, NV-INT, NV-FAIL. |
| PSR-02 native retention | PASS | Default CLI, OpenEnded, Graph, Relational, memory, Fundamental, integrated, structural, adaptive-task, sustained, policy, restart, validation-audit and intrinsic suites passed in a disposable workspace. |
| PSR-03 historical protection default | PASS | Strict NV, Adaptive and Constraint reruns still fail closed on protected-hash mismatch. BEFORE manifests were not rewritten. |
| PSR-04 current historical rerun | PASS | With `PHS_ALLOW_HISTORICAL_PROTECTION_MISMATCH=1`, NV 14/1, Adaptive 13/2, Constraint 192/192, CHAT 14/3/0, CL 9/3/0, CC 12/2/0, CD 11/4/0 and IR 12/0 completed. Current CC/CD counts do not rewrite historical CC14/CD11 FAIL records. |
| PSR-05 publication integrity | PASS | Historical `Research/` hashes still match the pre-repair `SHA256SUMS.txt`. Original equations, frames and owner artifacts were not edited. |
| PSR-06 residual API risk | PARTIAL | Checked callers fail closed. Legacy nonoptional Score and Tokenizer wrappers remain and can still trap or fall back. SA-018 is not present in this public source. |
| PSR-07 standing blockers | BLOCKED | Live cardinality SA-002 and original `Δ_PHS` remain BLOCKED. |
| PSR-08 deferred work | NOT RUN | Optional MLX equivalence, Stage B/C training, sparse 6/12 transfer and 100,000-operation scaling were not started. |

Gate totals: **5 PASS, 1 PARTIAL, 0 FAIL, 1 BLOCKED, 1 NOT RUN**. Separate standing status: live cardinality **BLOCKED**, original Δ_PHS **BLOCKED**.
