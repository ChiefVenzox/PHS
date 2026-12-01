# Original foundation recovery

## Provenance and preservation

The user supplied `PHS_V0.1_Swift_MLX.zip` (SHA-256 `bd149d392597df31d27499502d41b813a512c796fff591237036e5995fcdec87`). Its `SHA256SUMS.txt` verified every archived file before any edit. The archive was extracted to `Recovery/PHS_V0.1/`; the earlier scaffold remains separately at the workspace root. The ZIP itself, `Baseline/`, both scans, `ALGORITHM.md`, `README.md`, and the original mathematical material were not edited. The recovered working copy has two compatibility/experimental code changes documented in `ARCHITECTURAL_DEVIATIONS.md`.

The pasted recovery brief was treated as the user's task. The ZIP README and ALGORITHM are project artifacts: their statements and commands were checked against source/build/run evidence, not assumed true just because they appear in a document.

## Recovered artifacts

- `ALGORITHM.md`, `README.md`, `Package.swift`
- `Baseline/PHS_v01_original.swift`, `Baseline/previous_results.txt`
- `Baseline/IMG_0001(1).jpeg`, `Baseline/IMG_0002(1).jpeg`
- `Sources/PHS/Core.swift`, `Compute.swift`, `Experiments.swift`, `main.swift`
- Prior CPU test/benchmark output and prior GPU status report

The archive manifest's original source hashes are preserved in the original `SHA256SUMS.txt`; current working hashes are in `Research/V0.1/RECOVERY_SHA256SUMS.txt`.

## Handwritten foundation observed

IMG_0001 contains the two equations `A₆₄ + g = C` and `C₃₂₊₃₂ + S × T₆₄ = E`, labels for A, g, C, S, T, E, and the six direction/line bit patterns. IMG_0002 draws an input split `A | B`, branches into ordered combinations such as AA, AB, BA, BB, and then shows further composition. The sketch asks about AB and BA as distinct compositions; it does not define arithmetic subtraction. The typed algorithm retains the original width interpretation and marks operator and route meanings as experimental where the drawings do not settle them.

## Original baseline report vs M5 rerun

The recovered prior CPU report was produced on Swift 6.2.1/Linux x86_64, not the target M5. The current machine reports Swift 6.4.3, Xcode 27.2, macOS 26.7.3, arm64, Apple M5 with 24 GB unified memory and Metal 4. The supplied Release CPU assertions reproduced successfully on this target. Exact stdout is retained in `Reports/CPU_Tests_M5_Release.txt` and copied to the raw report bundle.

One macOS 14 deployment build failure was found: `String(validating:as:)` was annotated macOS 15+. The recovered working source now uses `String(bytes:encoding:)`, which has the needed optional UTF-8 validation at the package's macOS 14 minimum. `Baseline/PHS_v01_original.swift` and the archive remain unchanged.

## Reproduction limits

The supplied test suite uses fixed/synthetic labeled operation families. Its held-out inputs use unseen values and are kept out of the evidence arrays, but they reuse known operation families. The reported 20/20 and 40/40 results are therefore narrow compositional tests, not independent natural-language or general-intelligence evidence.
