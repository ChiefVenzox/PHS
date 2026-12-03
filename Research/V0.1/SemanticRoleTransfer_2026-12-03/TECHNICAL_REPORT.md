# Semantic role acquisition and structural transfer — V0.1 research report

Execution date: 2026-12-03. Public baseline commit: 4f81a47971aeb2b57798126c9f462f231cd362ec86b32350f3d387515002bf51. This report summarizes a private local Swift experiment. Its implementation and checkpoints are withheld, so the public source tree cannot independently rerun it.

## Objective and prior baseline

Test whether supervised typed argument roles in the existing conceptual G transfer a learned linguistic arrangement across existing executable relations. The corrected prior evaluation was 58/66 correct, 0 wrong and 8 unanswered, with 3/3 unsupported abstentions. Its eight substantially novel wording and role challenges were 0/8; historical paraphrases were 1/10.

## Method and implementation boundary

A 24-case synthetic evaluation was fixed and hashed before runtime changes. A narrow, reversible role-pattern extension was admitted within the existing conceptual G, using independent train and validation labels, reversed-role contrasts, separately evidenced relation lexemes and complete typed interpretation checks. The two learned arrangement patterns used greeted and ownedItem evidence; writtenWork supplied lexical evidence but no arrangement examples. Each calculation area parsed the original input and executed its own typed relation path. No new Phi or original learning law was defined.

All three conditions restored the same corrected checkpoint. Each received 25 question observations and 25 grounding facts per each of eight relation families, plus ten supplemental fact labels and fifteen lexical concept labels. A repeated familiar forms; B presented diverse forms and passive labels without reversed contrasts; C presented diverse forms, contrastive passive labels and inverse-question role labels. Counts match, while the semantic content of labels differs. This matters for causal interpretation.

## Executed results

| Condition | Answerable correct | Wrong | Unanswered | Appropriate abstentions | Full expected outcomes |
|---|---:|---:|---:|---:|---:|
| Corrected baseline | 10/20 | 0 | 10 | 4/4 | 13/24 |
| A: repetition | 10/20 | 0 | 10 | 4/4 | 13/24 |
| B: diverse wording | 12/20 | 0 | 8 | 4/4 | 15/24 |
| C: contrastive roles | 20/20 | 0 | 0 | 4/4 | 24/24 |

C resolved two fresh writtenWork transfer cases and two reversed-role controls without writtenWork arrangement training. Prior correct capability retention remained 16/16. The corrected 69-case EDL set remained 58/66 correct, 0 wrong, 8 unanswered and 3/3 unsupported abstentions. The original eight EDL challenges remained 0/8; historical paraphrases remained 1/10. No 1,000- or 10,000-observation stage was run.

## Ordinary controls and negative findings

An independently coded ordinary symbolic parser matched 14/14 selected C outcomes; ordinary typed two-hop composition passed 2/2. A permissive ordinary binder using B's labels, without the contrast admission gate, met 8/12 selected outcomes. Thus B's evidence already supports some passive binding under a different admission rule. C's gain cannot be assigned solely to evidence diversity or treated as mathematical originality. The relation lexemes were independently labeled rather than discovered from raw language. The eight historical challenges still lack sufficient supported wording and grammar.

## Measured resources

Seven independent CPU Release training runs per condition and 168 inference samples per condition were recorded on Apple M5, macOS 26.7.3, arm64, Swift 6.4.3. Complete training plus persistence median/P95: A 132.551625/201.946083 ms, B 145.696041/150.378750 ms, C 143.058875/146.011333 ms. Maximum process RSS was 18,759,680, 19,398,656 and 19,316,736 bytes. Checkpoint sizes were 487,591, 560,847 and 558,413 bytes. Answer-only and end-to-end inference median/P95 are in BENCHMARK_RESULTS.csv. These conditions use different routes and checkpoint sizes, so the timings are not a speed ranking. Complete equivalent primitive-operation counts and matched internal stage costs were not measured; the ordinary comparator has a source-level grammar prior.

## Mathematical boundary

The protected equations A₆₄ + g = C and C₃₂₊₃₂ + S × T₆₄ = E were not changed. Supervised role binding, pattern induction and typed lookup are ordinary symbolic mechanisms. Original Δ_PHS remains BLOCKED. The experiment establishes bounded structural reuse in the tested synthetic grammar, not general conversational or neural learning.
