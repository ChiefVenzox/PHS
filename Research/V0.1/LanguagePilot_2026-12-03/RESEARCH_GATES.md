# Native Language Learning Pilot: research gates

| Status | Count | Basis |
|---|---:|---|
| PASS | 7 | Narrow executed milestone gates in the private original ledger |
| PARTIAL | 7 | Bounded evidence or incomplete scope |
| FAIL | 0 | Executed negative research outcome |
| BLOCKED | 0 | Unestablished mathematical claim where separately gated |
| NOT RUN | 2 | Functional advancement gate did not justify execution |

These counts are the original phase ledger totals. Original Δ_PHS remains BLOCKED separately; Stage B/C remain NOT RUN where relevant. Consult the technical report and raw CSV for the measured scope.

| Gate | Status | Evidence and limit |
|---|---|---|
| LP01 redundant admission | PASS | XCTest repeated an already covered `keeps` family; generation did not advance and redundancy was counted. A structurally different but unproven rule is deferred rather than declared globally equivalent. |
| LP02 versioned success | PARTIAL | Five distinct confirmations yielded one candidate-specific 10,000-bp record; four positive and one negative yielded 8,000 bp. One confirmation left the score unknown; the old global live score stayed nil. Version and context-source are in the key, but a live version-transition feedback isolation test is still missing. |
| LP03 eight-point development | PARTIAL | Exact 100/92/91 boundary retained; eligible proposal IDs and queue restore from a checkpoint; pending entries receive separate independent-area rechecks. Rechecks reuse admission validation labels, so independent held-out development is not established. |
| LP04 contextual ambiguity | PARTIAL | A learned topic question answered after one antecedent, abstained with two, and answered after an explicit `/context topic` selection. The system did not learn an autonomous clarification strategy. |
| LP05 greetings and introductions | PASS | XCTest induced a Turkish greeting response template and transferred it to an unseen name. Stage A acquired a Turkish introduction fact/question structure. A follow-up trained speaker context on five synthetic identities and acquired `Benim adım X.` / `Benim adım ne?` under the same G. These are fixed supervised surfaces. |
| LP06 concept definitions | PARTIAL | `Bilgisayar nedir?` returned the supplied definition from an unseen entity fixture. It did not generate an explanatory account beyond stored value retrieval. |
| LP07 multiword responses | PASS | Five supervised examples induced a subject/value output structure; `What is Zara's pet?` returned `Zara's pet is Fox.`. A second learned output structure returned `Bana adının Deniz olduğunu söyledin.` after the user supplied a name fact. These are learned templates grounded in stored facts, not open-ended sentence composition. |
| LP08 response transfer | PASS | The response structure transferred to a sealed name and pet value; checkpoint restoration retained the behavior. |
| LP09 unseen composition | PASS | A separately supervised `pet>color` question route traversed two existing fact relations for five sealed subject/pet/color combinations (5/5). Ordinary indexed composition is the control; no new operation was invented. |
| LP10 numerical transfer | PARTIAL | A learned count relation returned a sealed stored number. Three unseen addition questions abstained; ordinary Swift `+` control produced 5, 11 and 24. Reusable arithmetic acquisition and operation formation remain BLOCKED. |
| LP11 feedback-driven exploration | PASS | In a controlled XCTest with five distinct task feedback events and no injected score, candidate-specific score was 8,000 bp; the seeded policy made 8 draws and explored 2 distinct proposals. This does not establish an adaptive benefit. |
| LP12 100 observations | PARTIAL | Swift-authored Stage A ingested 100 unique English/Turkish observations (60 train, 40 validation) over 20 fixed surface families, in two resumable batch sessions. Sealed entity interpretation was 20/20 and answers 10/10; unseen wording answered 0/10. The staged corpus lacks several requested dimensions, including corrections, contradictions and multiple-sentence inputs, so its diversity gate is incomplete. |
| LP13 1,000 observations | NOT RUN | The predeclared functional gate requires at least 50% unseen wording; Stage A reached 0/10. Scaling the fixed templates would not answer the open language question. |
| LP14 10,000 observations | NOT RUN | The same gate failed before Stage B; larger synthetic repetition was not justified. |
| LP15 restored conversation | PASS | The Stage A PHCL checkpoint loaded in a separate `PHS --chat --state` process; pet, concept and two-hop questions answered. The later `self-intro-g.phcl` restored in a second process and answered `Benim adım ne?` with `Bana adının Deniz olduğunu söyledin.`. A new 13-line batch segment resumed the same G, retaining the pet response while acquiring `study`. The Stage A CLI interrupted at 60/127 lines and resumed to a checkpoint byte-identical to the original Stage A checkpoint. Unsupported memory, arithmetic and broad greeting prompts abstained. |
| LP16 architecture and retention | PARTIAL | Original artifacts, `ALGORITHM.md`, `Core.swift`, and `Directional.swift` match the pre-pilot hashes; only four expected baseline files changed. Twelve LP XCTest cases pass. The optional MLX Release build and existing `--gpu` V0.1 runtime assertions passed. Legacy CC/CD reruns retain 11/14 and 10/15 PASS respectively; CC14's pre-pilot byte check and CD11's obsolete global-score assertion fail under the authorized changes. Historical behavioral gates otherwise retain their reported statuses. |
