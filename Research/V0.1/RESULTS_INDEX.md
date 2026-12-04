# PHS V0.1 research results index

Public baseline before this publication: 0a079ea43d8fecf005808ea69e767ef48bc5b522a2fa9cccd3103ee262c58b0e. Execution date for the six new private milestones: 2026-12-03. Research publication commit: a7009b84991fceb93df0d64fbb9498eb139467df14d3a6160c11abe1e28ca667. Private implementation and checkpoints remain withheld, so independent public reproduction of these six milestones is unavailable.

| Phase | PASS | PARTIAL | FAIL | BLOCKED | NOT RUN | Principal measured result | Retention | Evidence | Publication commit |
|---|---:|---:|---:|---:|---:|---|---|---|---|
| [Native Language Learning Pilot](LanguagePilot_2026-12-03/TECHNICAL_REPORT.md) | 7 | 7 | 0 | 0 | 2 | sealed_answers 10/10; unseen_wording_answers 0/10 | Checkpoint resumed byte-identically after an interrupted batch; a later 13-line continuation retained the earlier pet response. Complete historical behavioral retention was not proven. | [CSV](LanguagePilot_2026-12-03/BENCHMARK_RESULTS.csv), [validation](LanguagePilot_2026-12-03/FINAL_VALIDATION.md) | a7009b84991fceb93df0d64fbb9498eb139467df14d3a6160c11abe1e28ca667 |
| [Semantic Generalization](SemanticGeneralization_2026-12-03/TECHNICAL_REPORT.md) | 8 | 5 | 0 | 0 | 0 | graded_answers 11/11; unsupported_abstentions 4/4 | Prior pet, definition, self-introduction and fact-revision examples worked; full prior behavior was not exhaustively retested. | [CSV](SemanticGeneralization_2026-12-03/BENCHMARK_RESULTS.csv), [validation](SemanticGeneralization_2026-12-03/FINAL_VALIDATION.md) | a7009b84991fceb93df0d64fbb9498eb139467df14d3a6160c11abe1e28ca667 |
| [Conceptual Abstraction](ConceptualAbstraction_2026-12-03/TECHNICAL_REPORT.md) | 10 | 5 | 0 | 0 | 0 | answerable_correct 12/22; answerable_wrong 0/22 | 16 prior native tests passed; historical CC/CD distributions remained 11/2/1 and 10/4/1; complete behavioral preservation was not established. | [CSV](ConceptualAbstraction_2026-12-03/BENCHMARK_RESULTS.csv), [validation](ConceptualAbstraction_2026-12-03/FINAL_VALIDATION.md) | a7009b84991fceb93df0d64fbb9498eb139467df14d3a6160c11abe1e28ca667 |
| [Computational Bottleneck Recovery](ComputationalBottleneck_2026-12-03/TECHNICAL_REPORT.md) | 11 | 1 | 0 | 0 | 0 | fresh_before_correct 5/7; fresh_after_correct 7/7 | 16/16 previously correct CA outcomes retained. CC14 and CD11 kept their historic FAIL status. | [CSV](ComputationalBottleneck_2026-12-03/BENCHMARK_RESULTS.csv), [validation](ComputationalBottleneck_2026-12-03/FINAL_VALIDATION.md) | a7009b84991fceb93df0d64fbb9498eb139467df14d3a6160c11abe1e28ca667 |
| [Evidence-Driven Learning](EvidenceDrivenLearning_2026-12-03/TECHNICAL_REPORT.md) | 8 | 3 | 1 | 0 | 0 | answerable_correct 51/66; answerable_wrong 7/66 | 16/16 earlier correct CA outcomes retained. | [CSV](EvidenceDrivenLearning_2026-12-03/BENCHMARK_RESULTS.csv), [validation](EvidenceDrivenLearning_2026-12-03/FINAL_VALIDATION.md) | a7009b84991fceb93df0d64fbb9498eb139467df14d3a6160c11abe1e28ca667 |
| [Multiword Position Correctness Recovery](MultiwordCorrectness_2026-12-03/TECHNICAL_REPORT.md) | 10 | 1 | 1 | 1 | 2 | fresh_before_expected_outcomes 5/11; fresh_after_expected_outcomes 11/11 | 16/16 prior CA outcomes on replayed checkpoint; legacy position value preserved. Protected original artifacts and core sources match known hashes. | [CSV](MultiwordCorrectness_2026-12-03/BENCHMARK_RESULTS.csv), [validation](MultiwordCorrectness_2026-12-03/FINAL_VALIDATION.md) | a7009b84991fceb93df0d64fbb9498eb139467df14d3a6160c11abe1e28ca667 |
| [Semantic role transfer](SemanticRoleTransfer_2026-12-03/TECHNICAL_REPORT.md) | 13 | 3 | 0 | 0 | 0 | sealed C 20/20 answerable; 24/24 full outcomes | 16/16 earlier correct cases; EDL 58/66 unchanged | [CSV](SemanticRoleTransfer_2026-12-03/BENCHMARK_RESULTS.csv), [validation](SemanticRoleTransfer_2026-12-03/FINAL_VALIDATION.md) | 3b218ef |
| [Semantic discrimination](SemanticDiscrimination_2026-12-04/TECHNICAL_REPORT.md) | 11 | 5 | 0 | 0 | 0 | three folds: admitted 40/40 answerable, 20/20 abstain; ordinary control matches | prior SR 20/20, CA 16/16, EDL 58/66 | [CSV](SemanticDiscrimination_2026-12-04/GENERALIZATION_RESULTS.csv), [validation](SemanticDiscrimination_2026-12-04/FINAL_VALIDATION.md) | 14e8ec5 |
| [System audit Phase 01](SystemAudit_Phase01_2026-12-04/TECHNICAL_REPORT.md) | 3 | 14 | 0 | 1 | 0 | two reproduced P0 defects repaired; SD 40/40 answerable, 20/20 abstain, 56/60 complete unchanged | 30/30 XCTest; prior SR 20/20+4/4, CA 16/16, EDL 58/66; CC14/CD11 still FAIL | [gates](SystemAudit_Phase01_2026-12-04/RESEARCH_GATES.md), [costs](SystemAudit_Phase01_2026-12-04/OPERATION_COUNTS.csv) | 72f40a4 |
| [System audit Phase 02](SystemAudit_Phase02_2026-12-04/TECHNICAL_REPORT.md) | 8 | 8 | 0 | 1 | 0 | exact selector and malformed-token repairs; isolated cardinality fixture 20/20 observations and 20/20 answers; live SA-002 BLOCKED | 41/41 XCTest; SD 40/40 answerable, 20/20 abstain, 56/60 full; SR 20/20+4/4, CA 16/16, EDL 58/66; CC14/CD11 still FAIL | [gates](SystemAudit_Phase02_2026-12-04/RESEARCH_GATES.md), [costs](SystemAudit_Phase02_2026-12-04/BENCHMARK_BEFORE_AFTER.csv), [manifest correction](SystemAudit_Phase02_2026-12-04/PUBLICATION_INTEGRITY_CORRECTION.md) | d97cc06 |
| [System audit Phase 03](SystemAudit_Phase03_2026-12-04/TECHNICAL_REPORT.md) | 9 | 9 | 0 | 0 | 0 | six confirmed transaction/reference defects fixed; 90/90 PHCL restores and five interruption stages pass; legacy paths partial | 51/51 XCTest; SD 40/40 answerable, 20/20 abstain, 56/60 full; SR 20/20+4/4, CA 16/16, EDL 58/66; historical CC14/CD11 FAIL | [gates](SystemAudit_Phase03_2026-12-04/RESEARCH_GATES.md), [costs](SystemAudit_Phase03_2026-12-04/BENCHMARK_BEFORE_AFTER.csv), [checkpoints](SystemAudit_Phase03_2026-12-04/CHECKPOINT_COMPATIBILITY_SUMMARY.csv) | this publication |

Original Δ_PHS remains BLOCKED for every phase. Stage B/C remained NOT RUN where functional gates failed. These are phase gate counts; the original law and scale decisions are stated separately when outside a phase ledger.

## Earlier published V0.1 directories

These 18 existing directories were preserved without modifying or re-auditing their historical measurements. Their gate counts and baseline commits must be read from their own reports; this index marks those fields NOT RE-AUDITED rather than inventing values.

| Existing phase | Gate counts | Historical report |
|---|---|---|
| AdaptiveDevelopment_2026-12-02 | NOT RE-AUDITED | [report](AdaptiveDevelopment_2026-12-02/PHS_V01_TECHNICAL_REPORT.md) |
| ConstraintEvolution_2026-12-02 | NOT RE-AUDITED | [report](ConstraintEvolution_2026-12-02/PHS_V01_TECHNICAL_REPORT.md) |
| ContextualDevelopment_2026-12-03 | NOT RE-AUDITED | [report](ContextualDevelopment_2026-12-03/PHS_V01_TECHNICAL_REPORT.md) |
| Contextual_2026-12-02 | NOT RE-AUDITED | [report](Contextual_2026-12-02/PHS_V01_TECHNICAL_REPORT.md) |
| ContinuousConversation_2026-12-03 | NOT RE-AUDITED | [report](ContinuousConversation_2026-12-03/PHS_V01_TECHNICAL_REPORT.md) |
| ConversationalIntelligence_2026-12-03 | NOT RE-AUDITED | [report](ConversationalIntelligence_2026-12-03/PHS_V01_TECHNICAL_REPORT.md) |
| ConversationalStructuralLearning_2026-12-03 | NOT RE-AUDITED | [report](ConversationalStructuralLearning_2026-12-03/PHS_V01_TECHNICAL_REPORT.md) |
| Functional_2026-12-01 | NOT RE-AUDITED | [report](Functional_2026-12-01/PHS_V01_TECHNICAL_REPORT.md) |
| Fundamental_2026-12-01 | NOT RE-AUDITED | [report](Fundamental_2026-12-01/PHS_V01_TECHNICAL_REPORT.md) |
| GraphEvolution_2026-12-02 | NOT RE-AUDITED | [report](GraphEvolution_2026-12-02/PHS_V01_TECHNICAL_REPORT.md) |
| IndependentVerification_2026-12-03 | NOT RE-AUDITED | [report](IndependentVerification_2026-12-03/PHS_V01_TECHNICAL_REPORT.md) |
| IntrinsicRelationshipDevelopment_2026-12-03 | NOT RE-AUDITED | [report](IntrinsicRelationshipDevelopment_2026-12-03/PHS_V01_TECHNICAL_REPORT.md) |
| Intrinsic_2026-12-01 | NOT RE-AUDITED | [report](Intrinsic_2026-12-01/PHS_V01_TECHNICAL_REPORT.md) |
| Memory_2026-12-02 | NOT RE-AUDITED | [report](Memory_2026-12-02/PHS_V01_TECHNICAL_REPORT.md) |
| OpenEnded_2026-12-02 | NOT RE-AUDITED | [report](OpenEnded_2026-12-02/PHS_V01_TECHNICAL_REPORT.md) |
| OriginalFoundation_2026-12-02 | NOT RE-AUDITED | [report](OriginalFoundation_2026-12-02/PHS_V01_TECHNICAL_REPORT.md) |
| RelationalEvolution_2026-12-02 | NOT RE-AUDITED | [report](RelationalEvolution_2026-12-02/PHS_V01_TECHNICAL_REPORT.md) |
| Structural_2026-12-01 | NOT RE-AUDITED | [report](Structural_2026-12-01/PHS_V01_TECHNICAL_REPORT.md) |
