# Failure analysis — fundamental priority work

- The original symbolic arithmetic operators remain undefined. The new bit-grid movement vectors are hypotheses, not recovered owner semantics.
- The first temporal ablation accidentally included both ileri and geri examples but only an up path; it produced 50% in every mode and did not isolate temporal contribution. That output is preserved as PHS_TEMPORAL_ABLATION.csv. The corrected V2 ablation uses both existing branch directions and yields 100% for temporal, ID-only, and raw-input paths. This confirms no accuracy contribution from timestamps in this task; the time measurements are small and noisy.
- Cost-gated composition does not transfer A-trained composition to B. In the independent high-variation and random partitions it selected direct storage, which avoids expansion but adds 90 bytes of framing per file. In the natural-text fixtures, a learned library frequently failed to help the distinct holdout and selected direct preservation.
- PHS-T results are synthetic repeated phrases, not an independent broad-language corpus. Temporary working memory is not measured.
- Candidate route search is bounded brute-force composition of six provisional operations. It found a sealed 128/128 result for one known grid family; exponential search cost and single-task construction limit the conclusion.
- PHS-AI Engine does not yet integrate the bit-grid route learner. The separate capability task is not an end-to-end learning result.
- PHS-O score remains observational agreement, not truth. Explicit unresolved states avoid fabricated output, but the score itself is not calibrated.
- Whole-engine persistence passes in-process restoration and corruption checks but not a process-kill/relaunch test, crash consistency campaign, or sustained scale test.
- MLX helps candidate score aggregation at depth 3 in one small workload but slows depth 1. Directional operations remain CPU-bound.
- The previous context route experiment uses supplied labels and cannot infer Turkish lexical meaning.
