# Reproducibility

Project root: `Recovery/PHS_V0.1`. Swift 6.4.3, macOS arm64, Xcode Release, MLX Swift 0.29.1 optional.

```sh
swift run -c release PHS
swift run -c release PHS --integrated
swift run -c release PHS --restart-test
swift run -c release PHS --integrated
# The integrated run includes PHFE Process A writer exit and independent Process B restore/continue.
PHS_MLX=1 xcodebuild -scheme PHS -configuration Release -destination 'platform=macOS' -derivedDataPath .mlx-build build
.mlx-build/Build/Products/Release/PHS --gpu
.mlx-build/Build/Products/Release/PHS --gpu --integrated
```

Train/validation/third/sealed task fixtures and seeds are explicit in `Sources/PHS/Functional.swift`. Sealed expected bits are held by the harness and comparison happens after inference. GPU reduces score flags only; it does not execute the directional route. Raw stdout and build logs are in `raw/`.

No Git operations were performed. No Python or third-party tokenizer, optimizer, gradient method, pretrained model, transformer, attention, or external evolutionary algorithm is used. `Snapshots/pre_functional_2026-12-01.tar.gz` predates implementation changes in this iteration and is SHA-256 accompanied.
