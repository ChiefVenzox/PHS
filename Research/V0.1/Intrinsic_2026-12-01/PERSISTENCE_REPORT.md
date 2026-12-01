# Whole-engine persistence — 2026-12-01

EXP038 is **NOT IMPLEMENTED**. The existing PHS1 record persists tokenizer definitions, temporal routes, framing, and one encoded text sample with malformed/truncated rejection. It does not serialize the whole Engine: active paths, generations, accepted/rejected proposals, accumulated evidence, archive, or revision state are absent. Process-termination restoration of the complete engine and concurrent-inference persistence are consequently unverified. The actor and stale-revision guard are in-memory only.
