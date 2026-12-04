# PHS V0.1 semantic discrimination and structural generalization

Executed 2026-12-04 from public baseline `a468eb88b0764df21253eca6a64135291b993a087f8bc389d44ae48146fe5995`. This is a private local Swift experiment. Source and checkpoints remain withheld, so the public repository cannot independently reproduce the run.

## Protocol

A 60-case synthetic evaluation, 40 answerable and 20 negative, was fixed before runtime changes at SHA-256 `a327b1489c7730c1e2af41c026c0c2828e16a8de6818dbe719aadd9813c409c7`. Training never read the target expressions. The first 12-cell factorial run started from the corrected checkpoint; its artifacts were preserved as exploratory when the retention requirement exposed the wrong continuation point. The final 12 cells each start from the identical preserved SR-C checkpoint. The corrected checkpoint is retained as a separate control.

Each final cell receives the same 75 grounding observations across greeted, ownedItem and writtenWork, 15 new lexical labels for three forward verb surfaces, and 30 role labels. Three already acquired passive surfaces are inherited equally from SR-C. The 120 new observations per cell are matched. For a fixed evidence condition, strict and ordinary policies receive byte-identical audit observations. Across evidence conditions the policy is fixed, while five role examples per arrangement and training family select either a reversed pair or a distinct ordinary pair. This changes information content, not count.

Each of three folds withholds one compatible relation family from new arrangement labels. The other two families supply three independently checked arrangements: prefixed passive fact, fronted inverse question and forward question. Relation lexemes and ordinary grounding are independently evidenced. The forward question role and optional permissive admission are reversible extensions of conceptual G. The permissive policy retains complete typed validation in two calculation areas; it removes only the reversed-pair prerequisite. The default remains strict.

## Fresh results

| Starting point or factorial cell | Correct / 40 | Wrong | Unanswered | Negative abstentions / 20 | New arrangement admissions |
|---|---:|---:|---:|---:|---:|
| Corrected checkpoint | 9 | 0 | 31 | 20 | 0 |
| SR-C checkpoint | 9 | 0 | 31 | 20 | 0 |
| Ordinary evidence, strict admission | 9 | 0 | 31 | 20 | 0 |
| Ordinary evidence, ordinary admission | 40 | 0 | 0 | 20 | 3 |
| Contrastive evidence, strict admission | 40 | 0 | 0 | 20 | 3 |
| Contrastive evidence, ordinary admission | 40 | 0 | 0 | 20 | 3 |

The same table holds in each held-out fold. The admitted cells resolve 31 answerable cases beyond SR-C. These are verified case outcomes, not 31 distinct structural rules: each cell admits three arrangement patterns and three independently evidenced lexical surfaces. On the answerable outcome scale, contrast changes strict-policy coverage by +31 and ordinary-policy coverage by 0; permissive admission changes ordinary-evidence coverage by +31 and contrastive-evidence coverage by 0. Their difference-in-differences is −31. This interaction follows the tested gate design. It does not prove contrast evidence intrinsically necessary.

The independent ordinary symbolic comparator matched the runtime on all 60 cases in every factorial cell. Its grammar prior is in source, and its model does not preserve the historical PHS capabilities, so its timing and storage are not an equivalent system-level efficiency comparison. Ordinary pattern induction and typed role binding fully explain the observed fresh-seal gain. No original learning law is inferred.

## Retention and limits

The final continuation retains the previous SR seal at 20/20 answerable and 4/4 abstentions, 16/16 earlier correct capability cases, corrected EDL at 58/66 with zero wrong and 3/3 unsupported abstentions, and historical paraphrases at 1/10. The original eight EDL wording challenges remain 0/8. The negative seal abstains on unsupported relations and temporal wording; it does not contain independently learned positive `hold`, `read`, or time-indexed relations. The primary seal omitted a dedicated reversed-role partition. A separate terminal interaction demonstrates direction, but it cannot repair that prospective design omission. The isolated historical CC and CD reruns still contain one FAIL each.

## Measured computation

Each PHS factorial cell ran in its own Release process with seven independently initialized training runs and 420 restored inference cases. The ordinary comparator ran seven Release model rebuilds and 420 inferences per cell. For example, writtenWork held out with ordinary evidence and ordinary admission had PHS training median/P95 119.517916/154.062250 ms, answer-only median/P95 0.537583/1.880416 ms, end-to-end restore/observe/answer median/P95 15.227833/38.809542 ms, peak process RSS 28,082,176 bytes and checkpoint 620,053 bytes. The ordinary control for the same cell measured 0.664500/1.275334 ms training and 0.006333/0.012708 ms inference, peak process RSS 7,847,936 bytes and a 346-byte task model. These execute different baseline capabilities and storage paths; no speed ranking is claimed.

`OPERATION_COUNTS.csv` records PHS input bytes, candidate counters, a verification lower bound, admission checks and serialized/restored bytes. Pattern comparisons, lexical lookups, binding attempts and relation traversals were not instrumented equivalently across the existing PHS paths; `ORDINARY_OPERATION_COUNTS.csv` records its own separately defined events. A universal primitive count would be fabricated. SD14 is PARTIAL with this exact gap.

The original equations A₆₄ + g = C and C₃₂₊₃₂ + S × T₆₄ = E are unchanged. Original Δ_PHS remains BLOCKED. Stages B and C remain NOT RUN. The observed advance is bounded symbolic transfer in the tested grammar, not general language understanding.
