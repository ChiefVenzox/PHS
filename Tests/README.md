# Executed checks

The current executable contains assertions for tokenizer roundtrip, original frame decode, selection margin, conditional validation, structural proposal behavior and persistence. Run `swift run -c release PHS` for the CPU suite. The deterministic research experiments are invoked with `--structural`, `--adaptive`, `--sustained` and `--policy`. The optional MLX suite uses `--gpu` after an MLX-enabled Xcode build. Evidence and limitations are in `Research/V0.1/`.
