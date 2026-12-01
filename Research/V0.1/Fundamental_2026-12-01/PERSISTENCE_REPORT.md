# Whole-engine persistence — experimental result

PHSE version 1 now serializes Tokenizer composition and temporal records, active paths, archived generations, generation/revision, all train/check/third evidence, backend identity, original PHS frames plus the isolated grid operator definitions, and accepted/rejected evolution events. Events include candidate structure, score/validation provenance when accepted, reason, and revision. The file is atomically written and contains a SHA-256 digest.

The focused run saved 4,339 bytes; filesystem size matched exactly. Actor reconstruction from the file produced byte-identical deterministic serialization, identical active/archive/generation state, and the same output/T64 for a preexisting input. Truncated snapshots and modified payloads were rejected. A concurrent inference task completed while an observation was committed; its stale learning proposal was rejected and generation stayed unchanged.

Limitations: restart was simulated by reconstructing a second Engine in the same process; process termination/relaunch was not executed. No crash-at-commit or filesystem fault injection, large state growth, multi-writer persistence, or peak memory measurement was run. GPU-backend snapshots require a compatible GPU build; the decoder rejects an unavailable backend rather than silently switching to CPU.
