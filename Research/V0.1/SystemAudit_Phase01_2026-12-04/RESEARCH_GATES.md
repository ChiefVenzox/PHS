# Phase 01 gate ledger

| Gate | Status | Finding |
|---|---|---|
| SA01 inventory | PARTIAL | Source/test inventory and dependency map; exhaustive dead-code proof absent |
| SA02 architecture/math | PARTIAL | Original equations/frames preserved; unresolved operators remain |
| SA03 representation | PARTIAL | Unicode/frozen roundtrip passed; boundary handling open |
| SA04 selection | PARTIAL | Invalid score fixed; extreme rational overflow open |
| SA05 semantics | PARTIAL | Conflict bypass fixed; broad semantics not exhaustively checked |
| SA06 SD discrepancy | PASS | Correct answer versus complete transaction denominators explained |
| SA07 cardinality | BLOCKED | Canonical evidence-backed relation constraints undefined |
| SA08 independence | PARTIAL | Reference checks pass; shared interpretation risk remains |
| SA09 checkpoint | PARTIAL | Corruption/truncation rejected; broader fuzzing open |
| SA10 G integrity | PARTIAL | Existing tests pass; all rollback paths not audited |
| SA11 exploration | PARTIAL | Candidate-specific tests pass; starvation/stagnation open |
| SA12 historical | PASS | Full CC/CD suites rerun and FAILs classified |
| SA13 costs | PARTIAL | Cold/warm measured; multiple operation categories uninstrumented |
| SA14 fault tests | PARTIAL | Four added native cases; requested matrix incomplete |
| SA15 P0 recovery | PARTIAL | Two P0 fixes; cardinality blocked |
| SA16 retention | PARTIAL | 30/30 XCTest and measured SD/SR/CA/EDL retention; whole-system proof absent |
| SA17 science | PARTIAL | Historical denominators preserved; all leakage controls not independently rerun |
| SA18 publication | PASS | Sanitized report in separate public checkout; private implementation withheld |

**3 PASS, 14 PARTIAL, 0 FAIL, 1 BLOCKED, 0 NOT RUN.** Historical CC14 and CD11 independently remain FAIL. Original Δ_PHS BLOCKED. Stage B/C and Phase 02 NOT RUN.
