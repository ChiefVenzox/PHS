# Tokenizer representation and storage analysis

## Experimental archive

To measure physical storage instead of token counts alone, this V0.1 experiment writes a deterministic `PHS1` file containing a format/version header, training/holdout lengths, composition records, temporal route records, all six length/bit symbol frames, and an eight-byte packed route/ID record per holdout token. IDs are represented within the packed record; the separate four-byte-per-ID column is informational and is not double-counted in the file total. Files were decoded through a fresh `Tokenizer.restorePHSRecord` state; bytes were deterministic across repeated builds, and a truncated archive was rejected.

This is a provisional serializer, not an approved mathematical axiom. The measured file sizes include all records listed above and the composition dictionary learned from training data. Filesystem byte size matched `Data.count`. Filesystem allocation blocks, Swift Dictionary heap capacity, allocator overhead, and model-wide route archive storage are not included in serialized file bytes; whole-process RSS is separately measured.

## Release M5 results

| Corpus pattern | Training bytes | Holdout raw bytes | Holdout tokens | Composition records | Packed route/ID stream | Dictionary + route + symbols + metadata | File bytes | File/raw |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Unary `A` | 32,768 | 32,768 | 1 | 15 | 8 | 250 | 258 | 0.007874 |
| Periodic `ABCD` | 32,768 | 32,768 | 1 | 16 | 8 | 262 | 270 | 0.008240 |
| Turkish/Unicode phrase | 36,864 | 36,864 | 1 | 124 | 8 | 1,558 | 1,566 | 0.042480 |
| Seeded high-variation ASCII | 32,768 | 32,768 | 16,625 | 20,293 | 133,000 | 290,374 | 423,374 | 12.920349 |

The packed stream holds an eight-byte route/ID value per token; the ID is its low 32-bit component and is not counted twice. Composition and route rows use 12 bytes each without redundant per-table headers because the counts are in the 46-byte file header. The listed components now sum exactly to the serialized file size.

These measurements demonstrate **logical token reduction and physical file compression for the tested repetitive/phrase corpora**, and severe expansion for the high-variation sample. They do not show general compression or intelligence. The dictionary itself is included in every ratio. The phrase corpora are deliberately regular; their holdout repeats the same composition pattern but is a distinct data segment. The seeded ASCII holdout is generated from a separate deterministic seed.

## Limitations

- Archive parsing/reconstruction is implemented and tested in the same executable; process exit/restart orchestration is not tested.
- Encoding/decoding throughput in the storage suite is one pass per corpus, not a statistically repeated benchmark.
- Raw training bytes are not stored in each holdout record; the learned dictionary is stored. The report includes `training_bytes` as metadata and includes the full dictionary cost.
- Runtime heap use of the dictionaries, persistent multi-generation route archives, energy, and compression on broad held-out corpora remain unmeasured.
- High-variation composition can create many internal tree records even when a later token sequence is short. Token count alone is not a memory-saving measure.

The raw exact file measurements and `.phs` samples are under `Research/V0.1/raw/tokenizer_storage/`; the CSV is `Reports/Tokenizer_Storage_M5_Release.csv`.
