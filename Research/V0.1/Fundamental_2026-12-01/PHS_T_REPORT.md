# PHS-T — intrinsic representation control

## Implementation

AdmissionLibrary in Sources/PHS/Fundamental.swift keeps ordered pair structures in memory during an input pass and creates reusable IDs only when observed disjoint pair occurrences save more packed stream bytes than the 24-byte composition-plus-route record. It composes for at most 32 rounds. Before persistence, it compares the measured composed file against a direct raw-byte record and selects the smaller complete record. The previous PHS1 tokenizer remains intact.

The experimental PHR1 serializer stores an explicit header, training-byte count, pair definitions, per-used-ID temporal routes, the six PHS frames, a packed token stream or direct raw payload, and SHA-256 integrity data. It writes physical files and restores the data through the matching parser. All eight train/held-out pairs round-tripped; filesystem byte counts matched serialized byte counts. Results: PHS_T_ACTUAL_STORAGE_V3.csv; files: raw/actual_storage_v3/.

## Findings

Cold-start records chose direct preservation in all eight fixtures, costing about 1.005–1.007× raw bytes due to 90 bytes of framing and integrity data. A dictionary trained on ABCD repeated could encode a held-out BCDA stream at 0.033× raw size; training plus separately decodable held-out files totaled 0.025×. Repeated A did not transfer to repeated B: the holdout selected direct storage, and the two-file total was 0.511×. Turkish, English, multilingual, and code training fixtures composed compactly, but their distinct held-out sentences mostly selected direct storage. Independent high-variation ASCII and random-byte partitions selected direct preservation, with a two-file ratio of 1.005×.

This identifies exact-pattern reuse as a strong contributor and cross-content composition as weak in these examples. Corpora are synthetic repeated fixtures, not representative natural-language collections. The record serializer is experimental; peak heap, candidate temporary allocations, encoding throughput, and production crash recovery are not measured. Direct mode preserves arbitrary bytes with framing overhead; it does not compress them.
