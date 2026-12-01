# Historical corrections, recorded separately

`Structural_2026-12-01/STRUCTURAL_DEVELOPMENT_REPORT.md` says “Twenty Release runs.” The actual `Sources/PHS/Structural.swift` loop uses `0..<21`, the associated CPU/GPU CSV files record `samples=21`, and the structural technical report says 21. The correct sample count is **21**. The historical report is retained unchanged; use this correction when citing its medians.

The prior sustained report used cumulative `ru_maxrss` across multiple cases in one process. The new matrix starts each case in a separate process; the values are still whole-process peaks, including setup and verification. No historical numeric result was silently replaced.

Re-running baseline CLI experiments for pre-change verification regenerated three historical CSV files. They were restored byte-for-byte from the pre-change snapshot immediately afterward, and the 323-file structural manifest verified again before source edits.
