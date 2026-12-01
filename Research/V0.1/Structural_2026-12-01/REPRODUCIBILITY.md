# Reproducibility

From `Recovery/PHS_V0.1`:

```sh
swift run -c release PHS --structural
swift run -c release PHS --adaptive
swift run -c release PHS --sustained
swift run -c release PHS --policy
PHS_MLX=1 xcodebuild -scheme PHS -configuration Release -destination 'platform=macOS' -derivedDataPath .mlx-build build
.mlx-build/Build/Products/Release/PHS --gpu --structural
.mlx-build/Build/Products/Release/PHS --policy
```

All generators use deterministic Swift seeds in `Sources/PHS/Structural.swift` and `Sustained.swift`. Twenty-one Release timings are recorded for shared/cold/warm scoring. `getrusage` peak RSS is cumulative across the sustained process. Final labels remain in the harness. No Git command was used during research.
