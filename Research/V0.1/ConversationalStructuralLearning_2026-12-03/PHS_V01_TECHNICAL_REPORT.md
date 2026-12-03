# PHS V0.1 conversational structural learning

CL01–CL12: 9 PASS, 3 PARTIAL, 0 FAIL. The engine inferred executable variable-position text rules from supervised raw text/interpretation pairs, then applied them to unseen identifiers without storing their exact sentence or answer. Structural rule generations and fact revisions are separate. Ordinary anti-unification, indexed lookup and ordinary composition explain the finite success. The original Δ_PHS stays BLOCKED.

`INDEX_BENCHMARKS.csv` records 100/1,000/10,000-row indexed comparisons and persistence costs; `FUNCTIONAL_CONTROLS.csv` records executed controls. Live answer truth and actual PHS-O selection remain unknown. The `--chat` interface supports `/teach`, `/induce`, `/observe` and `/trace` in addition to historical commands. `CONVERSATIONAL_TRACE.md` records actual execution, including an unresolved question.
