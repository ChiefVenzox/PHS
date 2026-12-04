# PHS V0.1 System Audit Phase 02 — mathematical correctness and boundary safety

Executed 2026-12-04 against public baseline `72f40a4965c0a2f0450fdc6e129a0a3c83ffc86e7ba158679c65002a5d68e982`. Research implementation and checkpoints remain private, so the public materials support audit of reported outcomes but do not enable independent source-level reproduction.

Before edits, the private Swift Release native suite passed 30/30. The original semantic-discrimination checkpoint and seal retained 40/40 answerable cases, 20/20 appropriate negative abstentions, and 56/60 complete outcomes. Prior SR 20/20 plus 4/4 abstentions, CA 16/16, corrected EDL 58/66, and historical paraphrases 1/10 were reproduced. The preserved SD checkpoint SHA-256 is `1af5c4cad9075d698201c4b4229901f370e559c51242b7cb3105ff72a90b4a45`.

## Relation integrity

The live observation route assumes one object per subject and relation without an established cardinality constraint, causing a second potentially valid value to be classified as contradictory. An isolated reversible ledger was tested against an independently sealed 20-case fixture (`2dd44058654c343c45a07687bbf83aeaeffe69363fde484e91457cec4992fc93`): 20/20 observation outcomes and 20/20 answers. It distinguishes duplicates, explicitly scoped single-value constraints, unknown cardinality, corrections, negation, inverse and composed lookups, and ambiguous unique questions. Any/all/count questions remain unsupported. This model was **not** promoted to live inference. An owner-established constraint source and correction/query semantics remain necessary; SA-002 is **BLOCKED**. The original 56/60 complete SD result remains unchanged.

## Arithmetic and token boundaries

Two mathematical defects were reproduced before repair: near-equal rational scores with very large denominators trapped during eight-point eligibility, and malformed/noncanonical rational JSON decoded. Exact full-width comparison and validated decoding now pass boundary tests. Candidate selection still rejects out-of-range scores and preserves the inclusive eight-point set. Checked arithmetic helpers were added, but legacy arithmetic operators remain bounded-domain assumptions; arbitrary extreme-input safety is **PARTIAL**.

Two token defects were reproduced before repair: an unallocated child identifier was accepted into a pair, and decoding an unknown identifier trapped. Checked pair allocation, optional decode, transactional encoding, and checked logical-time allocation now reject synthetic exhaustion or malformed references without partial dictionary mutation. The valid Unicode/Turkish roundtrip and frozen-state tests still pass. Some legacy nonoptional wrappers and nonthrowing encoding paths remain **PARTIAL**.

The new focused tests also reject malformed tokenizer state, corrupted/truncated checkpoints, aliased/reversed independent-area references, and a malformed rational embedded in an otherwise correctly checksummed engine checkpoint. Failed typed observation and correction preserve fact and token state. Interrupted-process persistence and exhaustive historical checkpoint-format replay were **NOT RUN**.

## Verification and cost

Final Release native XCTest passed **41/41**: the original 30 plus 11 Phase 02 tests. CPU and optional MLX Swift Release builds passed; MLX runtime speed was **NOT RUN**. Postchange SR, CA, EDL and SD retention counts matched baseline. Historical CC14 and CD11 remain **FAIL**.

Equivalent 100-iteration cold restore+observe+answer medians were 11.733854 ms before and 11.571583 ms after. Equivalent warm answer medians were 0.237083 ms before and 0.230437 ms after. These are separate runs; the prechange p95 was not recorded. Postchange-only diagnostics were restore 10.6795625 ms, observation 0.7561875 ms, answer verification 0.2463125 ms, and persistence 8.439875 ms. No causal speedup is claimed. See [benchmark](BENCHMARK_BEFORE_AFTER.csv).

The 17 Phase 02 gates are **8 PASS, 8 PARTIAL, 0 FAIL, 1 BLOCKED, 0 NOT RUN**. Original Δ_PHS remains **BLOCKED**. Seven PHS components, six directional frames, A₆₄ + g = C, C₃₂₊₃₂ + S × T₆₄ = E, and PHS-G inside PHS-Evolution were preserved. Stage B/C and Phase 03 were **NOT RUN**. See [gates](RESEARCH_GATES.md), [defects](DEFECT_SUMMARY.md), and the [publication integrity correction](PUBLICATION_INTEGRITY_CORRECTION.md).
