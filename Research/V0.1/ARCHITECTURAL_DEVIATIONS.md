# Architectural deviations from the recovered foundation

## Earlier scaffold compared with recovered PHS

| Area | Earlier workspace scaffold | Recovered V0.1 source |
|---|---|---|
| Tokenizer | Byte pairs and a simple in-memory dictionary; exact-input temporal routing; its byte-pair encoding did not reproduce the recovered tokenizer's repeated non-overlapping learning pass. | Repeated left-to-right ordered composition; UInt32 pair identities; per-token UInt64 logical times; `C=(time<<32)|id`; recursive expansion. |
| Validation | Two halves were compared with a supplied UInt64 or each other. | Low 32 bits check token ID, high 32 bits check logical time, and a conditional third area reconstructs from the trusted ID/time. These checks depend on trusted reference state. |
| PHS symbols | Length-prefixed symbols could round-trip but did not execute. | Symbols are instructions in `Path.run`: provisional assignments select left/right, concatenate/reverse, preserve the whole input, or return the previous value. They are still not a physical routing network. |
| PHS-O | One scalar score per candidate, followed by a flat relation union. | Separate train/check scores; conditional third score; exact rational average; name tie-break; inclusive 8-point retention; contextual branch composition and fallback. |
| Evolution | A set union of `input→output` strings that rejected conflicting mappings. | Copies near paths; selects a path for each training context; creates a branch with fallback; checks earlier labeled capabilities; requires strictly better evidence score; archives old generation. |
| AI core | Tokenizer, selector, and route actor were not one inference/evolution flow. | `Engine.answer` tokenizes, assigns routes, validates packed values, selects the maximum result; `Engine.learn` computes a proposal in a detached task and rechecks revision before activation. |
| MLX | No implementation. | Optional MLX array row reduction for match flags only. Route execution, tokenization, score arithmetic, and evolution remain Swift. |
| Persistence | None. | The original Engine still has no whole-model persistence. This work adds a provisional tokenizer sample archive and fresh-tokenizer rehydration test only. |

## Current working-copy changes

1. Replaced the macOS 15-only `String(validating:as:)` call in the recovered `Sources/PHS/Core.swift` with the compatible optional `String(bytes:encoding:)` initializer. This is a deployment compatibility fix; the baseline copy and original ZIP are intact.
2. Separated `learningTolerance` from `thirdValidationThreshold`. Both are provisionally set to eight, but the code no longer makes them the same variable. The test suite checks the 8-point third-area boundary and separately checks the learning-set boundary.
3. Added a provisional, deterministic PHS sample archive format with restart reconstruction, malformed/truncated input rejection, and complete file-size measurements.
4. Added finite primitive-symbol route enumeration with duplicate suppression. It discovered diagonal, back, and line programs from the existing PHS symbols; this is not open-ended semantic route invention.
5. Added 1,000/10,000 post-convergence attempt stress runs. Only the first attempt activates a structural change; later calls are no-ops, so this does not satisfy 1,000/10,000 successful learning generations.

No baseline mathematical artifact was replaced. No Git operation was used.

## Preserved single-file prototype compared with the recovered multi-file source

`Baseline/PHS_v01_original.swift` is a 330-line earlier prototype and remains byte-for-byte unchanged. The recovered `Sources/PHS/` implementation is an expanded port, not a direct copy of that baseline:

- The baseline has no `Compute` abstraction or MLX dependency. The recovered project adds CPU/MLX Int32 row reduction and routes path scoring through that backend.
- The baseline has no evidence append operation, route-offer API, or revision counter. The recovered engine adds `observe`, `offer`, and revision validation before/after detached evolution.
- The baseline score comparator multiplies Int64 values directly; the recovered version compares full-width products. Score addition/subtraction still rely on bounded experimental input sizes.
- The baseline shares one `tolerance` constant between third-area trigger and learning retention. The recovered source originally retained this; this continuation separates the same initial value into two constants and tests their boundaries independently.
- The recovered test suite adds seeded stress strings, all one- and two-bit patterns, second-generation learning, holdout checks, stale-revision rejection, and reduction benchmarks.
- The current work adds PHS1 serialized tokenizer state and finite PHS primitive discovery; neither exists in the preserved single-file baseline.

These are source-level implementation changes. The original equations and symbol patterns remain in the unchanged `ALGORITHM.md` and handwritten baseline images.
