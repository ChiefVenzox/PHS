# Phase 06 research gates — 2026-12-04

| Gate | Status | Executed evidence and limit |
|---|---|---|
| SA6-01 caller inventory | PASS | All 106 inherited rows reconciled; 13 additional relevant sites recorded. Ledger totals: 65 MIGRATED_AND_TESTED, 45 BOUNDED_AND_PROVEN, 6 COMPATIBILITY_ONLY_AND_ISOLATED, 3 UNREACHABLE_WITH_EVIDENCE. This is static source and executable entrypoint coverage, not an exhaustive dynamic call graph. |
| SA6-02 arithmetic failure reproduction | PARTIAL | Checked boundary probes reject Int64 overflow, zero division and Int64.min magnitude. The trapping legacy operators were not invoked in the main test process; no current production crash was observed. |
| SA6-03 arithmetic caller safety | PASS | Reachable score domains are fixed fixtures or enforced 1,000, 20,000, or 100,008 row limits. The largest conservative three-score intermediate numerator is 300072005760153600 and denominator 1000240019200512, both below Int64.max. General direct calls to original internal operators remain unsafe. |
| SA6-04 exact selection | PASS | Invalid percentages excluded; fractional scores just inside, on, and outside the inclusive eight-point boundary tested. Candidate-specific evidence is unchanged on failure. |
| SA6-05 token and address paths | PASS | Reachable callers use checked token, time, conversion, verification and route APIs. Restored clock exhaustion, malformed child/address, unknown ID, composition limit and invalid archive rejection tested. |
| SA6-06 encoding failure | PASS | Reachable learning uses encodeChecked; raw UTF-8 fallback remains in an isolated compatibility wrapper with no production source caller. Three inherited Fundamental rows resolve to AdmissionLibrary.encode. |
| SA6-07 cross-component propagation | PARTIAL | Functional, Contextual, OpenEnded, archive and CLI research paths were tested. IndependentVerification returns an empty selection on representation failure in its fixed short-input fixture; no separate injected NV failure result was executed. |
| SA6-08 transaction integrity | PASS | Byte-identical snapshots after injected Functional, Contextual and OpenEnded failures; archive tokenizer unchanged; 90 checkpoint input hashes unchanged. |
| SA6-09 native regression | PASS | Final Release XCTest 70/70, preserving the original 61. CPU Release build and default CLI passed. |
| SA6-10 checkpoint compatibility | PASS | 90/90 separate child process restore and continued learning; Phase 05 result CSV byte identical after rerun. Five interruption stages passed. |
| SA6-11 prior capabilities | PARTIAL | SD, SR, CA, corrected EDL, CC/CD, sparse/supported integrated, OpenEnded, Fundamental, Graph and Relational current reruns retained measured outcomes. NV and Adaptive legacy drivers returned `invalid`; Constraint legacy driver rejected changed source hashes. Those three current drivers are not retention proof. |
| SA6-12 performance | PASS | 31-sample Release medians/P95 for exact arithmetic, encoding/decoding, address and verification; separate failure paths. Full OpenEnded transaction compared preserved and current Release binaries, including process startup and file I/O. |
| SA6-13 defect closure | PASS | SA-009, SA-010 and SA-011 FIXED for identified reachable V0.1 executable paths under explicit bounds and isolation. No claim of safe arbitrary direct operator/wrapper calls. |
| SA6-14 architecture and publication integrity | PASS | Seven components, original equations and protected artifacts retained; sanitized evidence and manifests prepared for separate public checkout, with private source and checkpoints excluded. |

Gate totals: **11 PASS, 3 PARTIAL, 0 FAIL, 0 BLOCKED, 0 NOT RUN**. Separate standing status: live cardinality **BLOCKED**, original Δ_PHS **BLOCKED**. Optional MLX equivalence **NOT RUN**. Historical CC14 and CD11 remain **FAIL** in their own gate sets.
