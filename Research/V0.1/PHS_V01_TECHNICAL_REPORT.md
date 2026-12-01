# PHS V0.1 technical report — recovered foundation

## Recovery and preservation

The original package was recovered from the supplied ZIP and extracted beside (not over) the earlier scaffold. Every archived checksum verified before modifications. The original ZIP, baseline source, handwritten images, and mathematical documents remain unchanged. The recovered working copy remains V0.1; no Git operations were performed.

## Implementation changes

Release compatibility fix for macOS 14; separation of the learning and third-validation thresholds; deterministic PHS1 sample serialization with dictionary and temporal route records; fresh-tokenizer archive restoration and malformed/truncated archive rejection; finite route enumeration from existing primitive symbols with duplicate suppression; and post-convergence 1,000/10,000 attempt stress instrumentation. Details are in `ARCHITECTURAL_DEVIATIONS.md`.

## Experiments and results

The supplied CPU Release experiment suite passed on the M5. The GPU-selected suite also passed with exact integer CPU/GPU reduction parity. Two structural generations reproduced the reported synthetic holdout numbers, 10/20→20/20 and 20/40→40/40. Contradictory labels remained 50%, as expected by the original failure note. Primitive enumeration found three novel single-operation routes after recognizing two existing duplicates.

Tokenizer storage produced 258 bytes for a 32,768-byte unary holdout, 270 bytes for periodic ABCD, 1,566 bytes for the tested Turkish/Unicode phrase, and 423,374 bytes for a 32,768-byte seeded high-variation ASCII holdout. All files include the learned dictionary, temporal table, symbol frames, and metadata. Compression is therefore demonstrated only for the tested low-entropy patterns; high-variation data expands 12.92×.

The 1,000/10,000 post-convergence invocations each accepted only one initial structural update, followed by no-op learning attempts. They do not constitute 1,000/10,000 successful evolution cycles.

MLX 0.29.1 reduction medians showed GPU losses at 1 KiB and 64 KiB, a run-dependent result near 1 MiB, and a repeated win at 16 MiB (paired run: CPU 6.513 ms, GPU 1.040 ms). CPU/GPU row-reduction is not full AI throughput. Peak RSS was 8,241,152 bytes in one CPU test process and 72,187,904 bytes in one GPU benchmark process; these values include runtime/library overhead.

## Evidence boundary and remaining V0.1 work

The experiment ledger gives per-suite classifications. The strongest limitations are unresolved owner operators, no semantic success criterion, input-dependent compression, limited synthetic holdouts, no 1,000/10,000 accepted generations, incomplete whole-model persistence, no absolute rejection threshold, no invalid/empty-set handling, no broad concurrency stress, and no energy measurement. More V0.1 research is required; this report does not declare PHS successful or ready for V0.2.

## Commands used

```sh
swift run -c release PHS
swift run -c release PHS --bench
swift run -c release PHS --storage
swift run -c release PHS --cycles
PHS_MLX=1 xcodebuild -scheme PHS -configuration Release -destination 'platform=macOS' -derivedDataPath .mlx-build build
./.mlx-build/Build/Products/Release/PHS --gpu
./.mlx-build/Build/Products/Release/PHS --gpu --bench
```

Raw stdout/stderr and exact result files are under `Reports/` and `Research/V0.1/raw/`.
