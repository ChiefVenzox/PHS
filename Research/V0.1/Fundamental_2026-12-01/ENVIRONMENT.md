# Environment and toolchain

- MacBook Pro, Apple M5, 10 CPU cores (4 performance + 6 efficiency), 24 GB unified memory
- macOS 26.7.3, build 25G342
- Swift 6.4.3, target arm64-apple-macos26.0
- Xcode 27.2, build 27B52
- Metal 4
- MLX-Swift 0.29.1, resolved by `PHS_MLX=1`; Swift Numerics 1.1.1
- Target package deployment: macOS 14; one API mismatch was fixed in the working copy

One CPU test Release process had 8,241,152 bytes maximum RSS. One GPU benchmark Release process had 72,187,904 bytes maximum RSS. One storage analysis process had 14,270,464 bytes maximum RSS. These include executable, Swift runtime, allocator, and MLX where applicable; they are not isolated library or unified-memory allocation measurements. No energy measurement was collected.
