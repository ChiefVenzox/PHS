# PHSG persistence

`PHSG` is a separate versioned SHA-256 envelope. It stores network identity, active generation/root, all immutable unit records, archived and inactive roots, evidence payloads and multiplicities, exact bit summaries, and evidence boundaries. Restore checks checksums, contiguous IDs, link order, positive counts, summaries, DAG validity and accepted-evidence outputs.

The generation-1 and generation-2 snapshots were written by the main process. A separate process restored generation 1, acquired the second relation and produced a generation-2 snapshot byte-identical to uninterrupted execution. Frozen inference and restoration left snapshots unchanged. A separate rollback copy restored after reversing one accepted generation. Historical PHFE, PHSM, PHSC and PHSX formats remain untouched. PHSG is complete for this isolated G experiment, not a merged complete PHS engine containing tokenizer and older contexts.
