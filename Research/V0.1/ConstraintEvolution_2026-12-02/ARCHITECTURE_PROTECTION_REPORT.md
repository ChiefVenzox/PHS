# Protected architecture check

The baseline was archived before changes in `Snapshots/pre_constraint_evolution_2026-12-02.tar.gz` in the recovery workspace. The archive has a separate SHA-256 file and excludes build caches and earlier snapshots. `PUBLIC_PROTECTED_SHA256_BEFORE.txt` records 30 pre-change artifacts; 29 retained byte-identical content. The only changed pre-existing file is Sources/PHS/main.swift, and removal of the two opt-in registration blocks reproduces its baseline bytes exactly: true. The original source, mathematical document, diagrams, Phi-0, Phi-R, and all other historical Swift files remain unchanged. The new Phi-C files are isolated additions.

Source protection: **PASS**. Runtime compatibility: **PASS** pending or following the separate CPU, MLX, default, and Phi-R checks recorded in `VALIDATION_STATUS.txt`. Phi-C is an optional experiment and cannot promote itself into canonical PHS mathematics.
