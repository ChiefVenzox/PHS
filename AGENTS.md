# AGENTS.md

Instructions and verification commands for contributors and coding agents working on `ChiefVenzox/PHS`.

## Verification commands (CI parity)

Every pull request and push to `main` runs `.github/workflows/ci.yml`. Run the same checks locally before pushing:

### 1. Repository checksum verification (Linux / macOS)

Verify all tracked source and research artifact checksums in `SHA256SUMS.txt`:

```sh
# Linux (exact command run in CI)
sha256sum -c SHA256SUMS.txt

# macOS equivalent
shasum -a 256 -c SHA256SUMS.txt
```

### 2. Swift Release build, CPU suite, and safety suite (macOS 14+, Swift 6.0)

Keep `PHS_MLX` unset so SwiftPM builds the CPU executable without downloading external packages:

```sh
swift build -c release
swift run -c release PHS
swift run -c release PHS --safety-checks
```

- `swift run -c release PHS` runs the default CPU test suite (`Sources/PHS/main.swift`).
- `swift run -c release PHS --safety-checks` runs the public-source safety suite and exits `0` only when the report contains `" 0 FAIL"`.

## Repository guardrails

- **Tracked checksums**: `SHA256SUMS.txt` tracks 744 repository files, including all files under `Sources/PHS/`. Do not modify files under `Sources/PHS/` or `Package.swift` unless explicitly requested, as historical protected experiment drivers fail closed on source-hash mismatch.
- **Platform requirements**: `Sources/PHS/` imports `CryptoKit` and `Darwin` directly, so Swift builds target macOS 14+ (`Package.swift`).
- **Out-of-scope for PR CI**: Optional MLX GPU builds (`PHS_MLX=1`, `--gpu`) and long research experiment drivers (`--structural`, `--adaptive`, `--sustained`, `--policy`) are run manually and are not part of PR CI.
