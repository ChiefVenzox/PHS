# Reproduce the focused V0.1 study

Swift 6 and macOS 14+ are required for this project. From the project root:

```sh
swift run -c release PHS --open-experiment
swift run -c release PHS --open-restart-read Research/V0.1/OpenEnded_2026-12-02/raw/open.phsx
swift run -c release PHS --open-restart-continue Research/V0.1/OpenEnded_2026-12-02/raw/open.phsx Research/V0.1/OpenEnded_2026-12-02/raw/open.continued.phsx
swift run -c release PHS --validation-audit
swift run -c release PHS --memory-checks
swift run -c release PHS
PHS_MLX=1 xcodebuild -scheme PHS -configuration Release -destination 'platform=macOS' -derivedDataPath .mlx-build build
./.mlx-build/Build/Products/Release/PHS --gpu
```

`--open-experiment` uses deterministic seeds and rewrites only this iteration's generated CSV, JSON, and PHSX file. It does not access sealed labels during acquisition. The two older formats and historical research directories are not rewritten by this mode. A recoverable 227 MB pre-change archive and SHA-256 sidecar were retained in the local research workspace; the archive is omitted from the public repository because of its size. The prior 432-file manifest verified before editing; the new source changes naturally invalidate two entries in that historical manifest, which is preserved as historical evidence.

Runtime timings in CSV are one sample on this machine and are not general performance claims. CPU and MLX Release suites passed after the changes. Fixed, cold, and ordinary sequential controls are independently executed. Lookup resource cost is not independently benchmarked. Memoization has no repeated rows in this fixture and uses the sequential execution's resource result; component reuse is the same ordinary sequence algorithm. Control persistent storage was not separately measured and is `NA`.
