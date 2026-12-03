# Semantic Generalization: research gates

| Status | Count | Basis |
|---|---:|---|
| PASS | 8 | Narrow executed milestone gates in the private original ledger |
| PARTIAL | 5 | Bounded evidence or incomplete scope |
| FAIL | 0 | Executed negative research outcome |
| BLOCKED | 0 | Unestablished mathematical claim where separately gated |
| NOT RUN | 0 | Functional advancement gate did not justify execution |

These counts are the original phase ledger totals. Original Δ_PHS remains BLOCKED separately; Stage B/C remain NOT RUN where relevant. Consult the technical report and raw CSV for the measured scope.

| Gate | Status | Evidence and limit |
|---|---|---|
| SG01 historical failures | PASS | CC14 and CD11 independently reproduced before and after the semantic patch. CC14 is the pre-CC protected-file allowlist mismatch involving `Core.swift`; CD11 expects a global 100% score after one confirmation. |
| SG02 regression recovery | PARTIAL | No answer-capability loss was demonstrated. Old CC/CD distributions are unchanged, and native tests retain fact revision and feedback behavior. CC14 and CD11 deliberately remain FAIL under their unchanged historical assertions. |
| SG03 native regression tests | PASS | All 12 LP XCTest cases remain; four new tests cover stable relationship development and composition, unsupported equivalence, candidate-specific feedback, and historical local fact revision. Final 16/16 passed. |
| SG04 supervised equivalence | PASS | Five separately supervised question surfaces used 3 train and 2 validation examples each. All developed prior relationships rather than appending new question rules; fresh entity queries were answered. This is bounded labeled surface equivalence. |
| SG05 fragment recombination | PASS | Independently validated pet prefix and suffix variants produced one untaught combined question shape, answered correctly for 3/3 sealed entities. One shape does not establish open grammar composition. |
| SG06 existing relationship development | PASS | G remained `G-conversation-1`, rule count remained 23, and pet question ID `text-rule-2` advanced to version 3. Prior versions are in relationship history; checkpoint restore retained the new behavior. |
| SG07 unsupported equivalence | PASS | One cohort with a deliberately incorrect validation label did not change the relationship version. Four unsupported questions abstained; no unsupported factual answer appeared in the graded run. |
| SG08 corpus diversity | PARTIAL | V2 has 100 unique rows across all ten requested categories, with train/validation/diagnostic/sealed partitions. Only 25 rows supplied equivalence supervision; 19/20 sealed category probes remained unresolved, so category acquisition is incomplete. |
| SG09 fresh wording generalization | PARTIAL | The fresh composed wording scored 3/3 over one surface shape; learned alternative wording scored 5/5 on new entities. The original ten failed paraphrases remained 0/10 coverage and ungraded abstentions. Breadth is insufficient for a general wording claim. |
| SG10 prior capability retention | PARTIAL | Existing pet, definition, self-introduction and fact revision examples still worked; 16 native tests passed. CC/CD behavioral gate counts did not fall, but their historical failing gates remain and the full prior capability space was not retested. |
| SG11 grounded sentences | PASS | The retained pet sentence template answered an exact and a newly learned alternative question with new entity/value combinations. The ordinary template-substitution control also passed; this is not general generation. |
| SG12 checkpoint continuation | PASS | `stage-a-v2.batch` continued the prior PHCL without resetting G; separate `--chat --state` restored the new checkpoint and answered pet, concept and Turkish self-introduction questions. |
| SG13 architecture, privacy, integrity | PARTIAL | Original protected mathematical/source artifacts remain hash-identical and all work is local private. CPU Release and XCTest passed. CC14's older audit remains FAIL; optional MLX and final checksum results are recorded in `FINAL_VALIDATION.md`. |
