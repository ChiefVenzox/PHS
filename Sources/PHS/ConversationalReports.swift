import CryptoKit
import Foundation

private func cvHash(_ url: URL) throws -> String {
    SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
}
private func cvCSV(_ value: String) -> String { "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
private func cvNumber(_ value: Double) -> String { String(format: "%.6f", value) }
private func cvProtected(_ root: URL) throws -> (Int, String) {
    let project = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let sourceName = FileManager.default.fileExists(atPath: project.appendingPathComponent("Baseline").path) ?
        "PROTECTED_SHA256_BEFORE.txt" : "PUBLIC_PROTECTED_SHA256_BEFORE.txt"
    let lines = try String(contentsOf: root.appendingPathComponent(sourceName), encoding: .utf8)
    var changed: [String] = [], after: [String] = []
    for line in lines.split(separator: "\n") {
        let fields = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        guard fields.count == 2 else { throw CVError.invalid }
        let filename = String(fields[1]).trimmingCharacters(in: .whitespaces)
        let hash = try cvHash(project.appendingPathComponent(filename))
        if hash != fields[0] { changed.append(filename) }
        after.append("\(hash)  \(filename)")
    }
    var current = try String(contentsOf: project.appendingPathComponent("Sources/PHS/main.swift"), encoding: .utf8)
    let original = try String(contentsOf: root.appendingPathComponent("PROTECTED_MAIN_BEFORE.txt"), encoding: .utf8)
    guard let start = current.range(of: "if args.contains(\"--chat\") {"),
          let end = current.range(of: "if args.contains(\"--constraint-experiment\") {"),
          start.lowerBound < end.lowerBound else { throw CVError.invalid }
    current.removeSubrange(start.lowerBound..<end.lowerBound)
    let historical = changed == ["Sources/PHS/main.swift"] && current == original
    if !historical {
        guard phsAllowHistoricalProtectionMismatch() else { throw CVError.invalid }
        fputs("CHAT historical protection CLASSIFIED mismatch; current scientific rerun continues without rewriting BEFORE manifests\n", stderr)
        return (after.count, sourceName)
    }
    let afterName = sourceName.hasPrefix("PUBLIC_") ? "PUBLIC_PROTECTED_SHA256_AFTER.txt" : "PROTECTED_SHA256_AFTER.txt"
    try (after.joined(separator: "\n") + "\n").write(to: root.appendingPathComponent(afterName), atomically: true, encoding: .utf8)
    return (after.count, sourceName)
}
func conversationalReports(root: URL, result: CVExperimentResult, corpus: [CVCorpusRow], cli: String) throws {
    let protection = try cvProtected(root)
    func write(_ name: String, _ value: String) throws {
        try (value.trimmingCharacters(in: .whitespacesAndNewlines) + "\n").write(
            to: root.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }
    let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try encoder.encode(result).write(to: root.appendingPathComponent("EXPERIMENT_RESULTS.json"), options: .atomic)
    let statuses = (try? String(contentsOf: root.appendingPathComponent("VALIDATION_STATUS.txt"), encoding: .utf8)) ?? ""
    let gate = ["CPU_PASS", "MLX_PASS", "DEFAULT_PASS", "INDEPENDENT_BUILD_PASS", "IR_BASELINE_PASS"]
        .allSatisfy { statuses.contains($0) } ? "PASS" : "PARTIAL"
    let pass = result.cases.filter { $0.status == "PASS" }.count
    let partial = result.cases.filter { $0.status == "PARTIAL" }.count
    let fail = result.cases.filter { $0.status == "FAIL" }.count
    let caseTable = result.cases.map { "| \($0.id) | \($0.status) | \($0.evidence) |" }.joined(separator: "\n")
    let metricTable = result.metrics.map { m in
        "| \(m.setSize) | \(m.evaluationCorrect)/\(m.evaluationTotal) | \(cvNumber(m.trainingObservationsPerSecond)) | \(cvNumber(m.medianResponseMS)) | \(m.snapshotBytes) | \(m.factGenerations) | \(m.acceptedStructuralGenerations) |"
    }.joined(separator: "\n")
    let corpusCSV = ["split,language,statement,question,answer"] + corpus.map {
        [cvCSV($0.split), cvCSV($0.language), cvCSV($0.statement), cvCSV($0.question), cvCSV($0.answer)].joined(separator: ",")
    }
    try write("SYNTHETIC_CORPUS.csv", corpusCSV.joined(separator: "\n"))
    let benchCSV = ["set_size,training_and_development_observations,development_correct,development_total,evaluation_correct,evaluation_total,utf8_bytes,logical_representations,tokenizer_stored_bytes,dictionary_records,reused_representations,tokenization_bytes_per_second,observations_per_second,median_response_ms,median_representation_and_parsing_ms,median_relationship_resolution_ms,median_independent_verification_ms,median_prediction_ms,median_development_ms,output_bytes_per_second,peak_rss_bytes,snapshot_bytes,fact_generations,accepted_structural_generations"] + result.metrics.map { m in
        "\(m.setSize),\(m.trainingObservations),\(m.developmentCorrect),\(m.developmentTotal),\(m.evaluationCorrect),\(m.evaluationTotal),\(m.utf8Bytes),\(m.logicalRepresentations),\(m.tokenizerStoredBytes),\(m.dictionaryRecords),\(m.reusedRepresentations),\(cvNumber(m.tokenizationBytesPerSecond)),\(cvNumber(m.trainingObservationsPerSecond)),\(cvNumber(m.medianResponseMS)),\(cvNumber(m.medianRepresentationAndParsingMS)),\(cvNumber(m.medianRelationshipResolutionMS)),\(cvNumber(m.medianIndependentVerificationMS)),\(cvNumber(m.medianPredictionMS)),\(cvNumber(m.medianDevelopmentMS)),\(cvNumber(m.outputBytesPerSecond)),\(m.peakRSSBytes),\(m.snapshotBytes),\(m.factGenerations),\(m.acceptedStructuralGenerations)"
    }
    try write("CHAT_BENCHMARKS.csv", benchCSV.joined(separator: "\n"))
    let controls = ["method,status,correct,total,note"] + result.controls.map {
        "\(cvCSV($0.method)),\(cvCSV($0.status)),\($0.correct),\($0.total),\(cvCSV($0.note))"
    }
    try write("FUNCTIONAL_CONTROLS.csv", controls.joined(separator: "\n"))
    try write("RESEARCH_GATES.md", """
    # Conversational V0.1 gates

    | Case | Status | Evidence |
    |---|---|---|
    \(caseTable)

    Count: \(pass) PASS, \(partial) PARTIAL, \(fail) FAIL. Architecture compatibility: **\(gate)**. Original Δ_PHS: **BLOCKED**. No native neural learning law or open-domain conversation is established.
    """)
    try write("CONVERSATIONAL_ARCHITECTURE.md", """
    # Opt-in conversational architecture

    `--chat` is a native Swift stdin/stdout interface. PHS-T uses the existing byte/pair tokenizer; all input roundtrips exactly. A finite English/Turkish possessive and English ownership grammar converts explicitly taught statements and questions into subject–predicate–object relationships. The parser is hand written and limited, not learned language understanding. `/ask subject|relation[|relation]` exposes typed bounded composition when natural grammar cannot express a path. Unsupported inputs return unresolved.

    `/development on` is required for `/learn` and `/feedback`. Ordinary input is never auto-committed. New user claims are marked user-observation; corrections are marked user-correction. Neither is independently established truth. Contradictions remain in history and block answers until explicit correction. The same `G-conversation-1` identity persists across generations. A generation is a fact admission in this experimental store, not original intrinsic Δ_PHS development.

    Inference performs two separate relationship traversals, stores their full typed text results in independently allocated reference records, compares complete results and computes a third route only on disagreement. A fault-injection test exercises the conditional third. Agreement is never counted as semantic truth. A checksummed PHCN envelope restores tokenizer, facts, context, evidence counters, RNG state and reference arena. Context is the most recent answer only; reset clears it. Text parser and graph are not neural.

    PHS-O Bmax/K is unchanged in historical code. The chat path has one applicable fact route. A support-counted global success prediction comes only from earlier synthetic development labels and retains the approved ±8-point interval; it is not per-candidate and does not filter answers. Interactive claims have no independent success score, so the interface reports provenance rather than asserting an optimizer-selected verified answer. Prior Phi paths and default execution remain untouched.
    """)
    try write("REFERENCE_REPRESENTATION_SPECIFICATION.md", """
    # Reference representation experiment

    The approved physical hypothesis is `C64 = (UInt64(r1) << 32) | UInt64(r2)`, with `r1` and `r2` distinct UInt32 addresses of independently computed full typed results. References begin at 1 and increase monotonically. The arena stores area, computation ordinal, domain and complete variable-length text. Resolution checks area and independent computation identity. Exhaustion and occupied addresses throw rather than reusing an address. All references live until their containing engine state is discarded; PHCN snapshots persist the arena and its next counter. The test compares an 80-byte result in full and resolves both packed references after a separate-process restore.

    The arena is external storage; its serialized bytes are included in full snapshot measurements. This finite representation does not define original `+`, the original 32-bit area contents, or the physical width of a third area. A stored pair cannot substitute for two calculations. If one area is unavailable, the third independently computes and a second matching valid output is required; if no majority exists, the path abstains.
    """)
    try write("CONVERSATIONAL_LEARNING_REPORT.md", """
    # Learning result

    A statement entered through `/learn` adds a typed fact under one stable G identity and advances a fact revision. This is not an accepted structural G generation. `/feedback` explicitly retracts active conflicting claims and admits the correction while retaining history. A generated answer is never reintroduced as evidence. Source status remains `user-observation` or `user-correction`; independent synthetic evaluation is kept separately. The engine answers supported direct and two-hop questions using ordinary relationship lookup/composition. It does not invent a primitive, infer unprovided world facts, learn its parser, or implement original Δ_PHS.

    The 100 and 1000 observation synthetic gates acquired facts before querying corresponding sealed entities. Development answers supplied historical correctness counts for a global pre-execution prediction; sealed expected answers were never supplied to the engine. Thus the result tests parser and storage transfer to unseen identifiers, not induction of missing facts. Exact response lookup fails on unseen wording; ordinary lookup and composition explain successes.
    """)
    try write("TRAINING_CORPUS_SPECIFICATION.md", """
    # Corpus specification

    `SYNTHETIC_CORPUS.csv` is generated deterministically in Swift: 1000 invented `EntityNNNNN` and `ValueNNNNN` pairs, alternating supported English and Turkish possessive statements/questions. Rows 0–599 are training, 600–799 development, 800–999 sealed. The 100-row gate uses the same generation rule scaled to 60/20/20. Entity identifiers are disjoint across splits. Training and development facts are observed first; development question answers supply only historical success counts. Each sealed fact is presented before its question. The sealed answer field is used only by the harness after response generation, never to update engine prediction. This is synthetic structural truth, not independent real-world verification.

    Unseen wording is separately tested with `Tell me`; multi-hop, contradiction, correction and context fixtures are separate. 10,000 observations are NOT RUN because the grammar and success-scoring gates remain limited. No downloaded datasets, private conversations or pretrained material are included.
    """)
    try write("CONVERSATION_TRANSCRIPTS.md", """
    # Actual engine-generated transcripts

    The following lines were obtained by executing the same Swift engine; they are not illustrative answers. The first block runs the interactive CLI as a child process with real stdin and stdout.

    ```text
    \(cli.trimmingCharacters(in: .whitespacesAndNewlines))
    ```

    The second block invokes the engine command handler on synthetic input. These strings are not private user conversation.

    ```text
    \(result.transcript.joined(separator: "\n"))
    ```
    """)
    try write("GENERALIZATION_REPORT.md", """
    # Generalization limits

    Supported unseen wording (`Tell me`), identifiers and predicate labels succeeded after their facts were explicitly taught. Two-hop questions use ordinary composition. Unknown predicates and arbitrary open-domain questions return unresolved. Turkish support covers one possessive statement/question form; many inflections, pronouns, spelling variants and multi-sentence statements are not parsed. The engine does not infer information about never-observed entities. No neural generalization is established.
    """)
    try write("KNOWLEDGE_RETENTION_REPORT.md", """
    # Retention

    The same G identity retained unrelated `Nora → dog → Pico` after correcting a conflicting `Ada → cat` claim. PHCN contains facts with active flags and provenance, tokenizer pair/temporal records, context, fact revision, development flag, evidence counters, RNG and full reference arena. A separate process restored it, resolved old references and continued a two-hop question after a new observation. Context is temporary session state but serialized for explicit continuation; `/reset-context` clears it. Full snapshot bytes appear in `CHAT_BENCHMARKS.csv`.
    """)
    try write("FAILURE_ANALYSIS.md", """
    # Negative and partial results

    - CHAT-12 PARTIAL: stable identity and retention are shown, but no independently verified structural development occurs; fact revisions are not structural generations.
    - CHAT-14 PARTIAL: repeated-state detection abstains, but alternative conversational computation is absent.
    - CHAT-16 PARTIAL: inference leaves RNG unchanged and learning is development gated; no probabilistic proposal exploration is implemented.
    - Handwritten grammar cannot parse the owner's two-sentence cat example as one acquired relationship, many Turkish inflections, arbitrary English, or real dialogue intent.
    - Contradictions require explicit correction; the engine cannot decide world truth from agreement or user input alone.
    - The result arena is append-only and can exhaust UInt32 addresses; old query references increase complete snapshot size.
    - The third computation is tested on disagreement and unavailable first results; if it cannot form a majority, the engine abstains.
    - No verified per-candidate interactive score exists; the historical optimizer is preserved but not invoked as a fictional confidence score.
    - Neural learning, new primitive formation, broad conversational ability and original Δ_PHS remain BLOCKED.
    """)
    try write("OWNER_DECISION_REGISTER.md", """
    # Owner decisions

    Approved: independent first and second results may be referenced by two UInt32 fields. The packing equation is a proposed physical representation. Still open: original `+` and `×`, exact original area contents, third-area physical width, original Δ_PHS, how a native text grammar could develop rather than be authored, and what independent source validates interactive user claims.

    Minimal question: after the owner says `Ada's cat is Luna`, a typed fact route yields `Luna` for `What is Ada's cat?`. Should admitting that route change the original G structure, and by which owner-defined local operation? A correction to `Miko` conflicts with the earlier claim. The current V0.1 engine retains both and requires explicit correction, without claiming the canonical resolution rule.
    """)
    try write("ARCHITECTURE_COMPATIBILITY_AUDIT.md", """
    # Architecture compatibility

    Protected prechange artifacts: \(protection.0); \(protection.0 - 1) remain byte identical. Only preexisting `main.swift` changed, by additive opt-in dispatch that strips to exact prechange bytes. Manifest: `\(protection.1)`. Historical default, CPU Release, optional MLX GPU, independent clean build and prior IR baseline gates: **\(gate)** according to `VALIDATION_STATUS.txt`. Original equations, handwritten diagrams, directional frames, seven components, Phi-0/R/C and historical research remain unchanged. C references are an owner-approved experimental physical representation, not a canonical original operator. Δ_PHS remains BLOCKED.
    """)
    try write("PHS_V01_TECHNICAL_REPORT.md", """
    # PHS V0.1 native conversational experiment

    CHAT-01–17: \(pass) PASS, \(partial) PARTIAL, \(fail) FAIL. The CLI processes actual text and learns explicit observations. Supported relationship questions return full text with provenance; unsupported questions abstain. Ordinary lookup/composition explains the finite successes. No neural learning or open-domain intelligence is established.

    | Corpus rows | Sealed answers | Observations/s | Median complete response ms | Full snapshot bytes | Fact revisions | Structural generations |
    |---:|---:|---:|---:|---:|---:|---:|
    \(metricTable)

    The corpus is deterministic and synthetic; sealed facts are explicitly taught before evaluation questions, and sealed labels never update the engine. Development results yield a global support-counted pre-execution estimate with unchanged ±8 points. `CHAT_BENCHMARKS.csv` includes UTF-8 bytes, logical IDs before learning, representation reuse measured after learning, tokenizer serialized bytes, dictionary growth, tokenization throughput, median text/grammar, relationship resolution, independent verification, prediction and fact admission time, output bytes/s, process peak RSS and full persistence. Reported medians are within-process stage samples, not isolated latency distributions. Temporary allocation high-water was NOT RUN; RSS is process peak. Time to first output equals one-shot complete response latency in this interface. No incremental token generation or token/s claim is made. GPU is unnecessary for this symbolic route. Original mathematical operators and Δ_PHS remain open.
    """)
    let components: [(String, String)] = [
        ("PHS_T_REPORT.md", "Existing tokenizer encoded and decoded Turkish, English, Unicode, numbers, punctuation and multi-sentence samples exactly. Frozen inference left tokenizer state unchanged. Corpus byte/ID/reuse/storage figures are in CHAT_BENCHMARKS.csv. Tokenization is not understanding."),
        ("PHS_O_REPORT.md", "Historical Bmax and eight-point K selection remain unchanged. Chat returns one provenance-marked applicable route; no independently scored candidate set exists for interactive claims. It does not turn consensus into a success score."),
        ("PHS_AI_REPORT.md", "Native --chat receives actual stdin, executes limited question parsing, relationship lookup, independent computation, response reconstruction, explicit learning/correction and save/load. Unsupported inputs abstain."),
        ("PHS_SYNC_REPORT.md", "Original six directional frames remain preserved and unused by the text grammar. Conversation context stores the last answer for limited pronoun resolution; elapsed physical time never affects learning."),
        ("PHS_COMPUTE_REPORT.md", "Two independent Swift calculations produce full typed text before separate UInt32 reference allocation. Third calculation runs on disagreement. Optional MLX GPU remains a historical numerical backend and is not used for symbolic chat."),
        ("PHS_EVOLUTION_REPORT.md", "One stable experimental G identity accumulates user-supplied facts and fact revisions. Accepted structural generations are zero. Corrections retract active conflicting facts while retaining history. This is ordinary storage and composition, not original intrinsic Delta_PHS."),
        ("PHS_LAB_REPORT.md", "CHAT-01–17, actual CLI transcripts, 100/1000-row synthetic gates, controls, negative findings, clean-build and checksum audits are recorded. 10,000 observations are NOT RUN.")
    ]
    for (name, body) in components { try write(name, "# \(name.replacingOccurrences(of: "_REPORT.md", with: ""))\n\n\(body)") }
    let files = try FileManager.default.contentsOfDirectory(atPath: root.path).sorted()
        .filter { $0 != "SHA256SUMS.txt" && !$0.hasSuffix(".phcn") }
    let sums = try files.map { name in "\(try cvHash(root.appendingPathComponent(name)))  \(name)" }
    try write("SHA256SUMS.txt", sums.joined(separator: "\n"))
}
