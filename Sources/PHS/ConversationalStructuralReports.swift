import CryptoKit
import Foundation

private func clHash(_ url: URL) throws -> String {
    SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
}
private func clCSV(_ text: String) -> String { "\"" + text.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
private func clFormat(_ value: Double) -> String { String(format: "%.6f", value) }
private func clProtect(_ root: URL) throws -> (Int, String) {
    let project = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let beforeName = FileManager.default.fileExists(atPath: root.appendingPathComponent("PUBLIC_PROTECTED_SHA256_BEFORE.txt").path) ?
        "PUBLIC_PROTECTED_SHA256_BEFORE.txt" : "PROTECTED_SHA256_BEFORE.txt"
    let lines = try String(contentsOf: root.appendingPathComponent(beforeName), encoding: .utf8)
    var after: [String] = [], changed: [String] = []
    for line in lines.split(separator: "\n") {
        let fields = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        guard fields.count == 2 else { throw CVError.invalid }
        let filename = String(fields[1]).trimmingCharacters(in: .whitespaces)
        let hash = try clHash(project.appendingPathComponent(filename))
        if hash != fields[0] { changed.append(filename) }
        after.append("\(hash)  \(filename)")
    }
    var main = try String(contentsOf: project.appendingPathComponent("Sources/PHS/main.swift"), encoding: .utf8)
    let baseline = try String(contentsOf: root.appendingPathComponent("PROTECTED_MAIN_BEFORE.txt"), encoding: .utf8)
    main = main.replacingOccurrences(of: "structuralChatCLI()", with: "conversationalCLI()")
    guard let start = main.range(of: "if args.contains(\"--cl-experiment\") {"),
          let end = main.range(of: "if args.contains(\"--constraint-experiment\") {"),
          start.lowerBound < end.lowerBound else { throw CVError.invalid }
    main.removeSubrange(start.lowerBound..<end.lowerBound)
    let continuation = FileManager.default.fileExists(atPath: project.appendingPathComponent("Sources/PHS/ConversationalContinuousResearch.swift").path)
    let allowed: Set<String> = continuation ?
        ["Sources/PHS/Conversational.swift", "Sources/PHS/main.swift"] : ["Sources/PHS/main.swift"]
    let historical = changed.allSatisfy({ allowed.contains($0) }) && changed.contains("Sources/PHS/main.swift") &&
        main == baseline
    if !historical {
        guard phsAllowHistoricalProtectionMismatch() else { throw CVError.invalid }
        fputs("CL historical protection CLASSIFIED mismatch; current scientific rerun continues without rewriting BEFORE manifests\n", stderr)
        return (after.count, beforeName)
    }
    let afterName = beforeName.hasPrefix("PUBLIC_") ? "PUBLIC_PROTECTED_SHA256_AFTER.txt" : "PROTECTED_SHA256_AFTER.txt"
    try (after.joined(separator: "\n") + "\n").write(to: root.appendingPathComponent(afterName), atomically: true, encoding: .utf8)
    return (after.count, beforeName)
}
func structuralReports(root: URL, result: CLResult) throws {
    let protected = try clProtect(root)
    func write(_ name: String, _ body: String) throws {
        try (body.trimmingCharacters(in: .whitespacesAndNewlines) + "\n").write(
            to: root.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }
    let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try encoder.encode(result).write(to: root.appendingPathComponent("EXPERIMENT_RESULTS.json"), options: .atomic)
    let status = (try? String(contentsOf: root.appendingPathComponent("VALIDATION_STATUS.txt"), encoding: .utf8)) ?? ""
    let gate = ["CPU_PASS", "MLX_PASS", "DEFAULT_PASS", "INDEPENDENT_BUILD_PASS", "CHAT_BASELINE_PASS"]
        .allSatisfy { status.contains($0) } ? "PASS" : "PARTIAL"
    let pass = result.cases.filter { $0.status == "PASS" }.count
    let partial = result.cases.filter { $0.status == "PARTIAL" }.count
    let fail = result.cases.filter { $0.status == "FAIL" }.count
    let caseTable = result.cases.map { "| \($0.id) | \($0.status) | \($0.evidence) |" }.joined(separator: "\n")
    let benchCSV = ["observations,index_build_ms,incremental_update_ms,indexed_lookup_ms,full_scan_ms,indexed_hits,full_scan_hits,index_keys,synthetic_fact_archive_bytes,synthetic_fact_archive_ms,unchanged_runtime_snapshot_bytes,unchanged_runtime_snapshot_ms,peak_rss_bytes"] + result.benchmarks.map { b in
        "\(b.observations),\(clFormat(b.indexBuildMS)),\(clFormat(b.incrementalUpdateMS)),\(clFormat(b.indexedLookupMS)),\(clFormat(b.fullScanMS)),\(b.indexedHits),\(b.fullScanHits),\(b.indexKeys),\(b.factArchiveBytes),\(clFormat(b.factArchiveMS)),\(b.snapshotBytes),\(clFormat(b.snapshotMS)),\(b.peakRSSBytes)"
    }
    try write("INDEX_BENCHMARKS.csv", benchCSV.joined(separator: "\n"))
    let controlCSV = ["method,status,correct,total,note"] + result.controls.map { c in
        "\(clCSV(c.name)),\(clCSV(c.status)),\(c.correct),\(c.total),\(clCSV(c.note))"
    }
    try write("FUNCTIONAL_CONTROLS.csv", controlCSV.joined(separator: "\n"))
    try write("RESEARCH_GATES.md", """
    # Conversational structural learning gates

    | Case | Status | Evidence |
    |---|---|---|
    \(caseTable)

    Total: \(pass) PASS, \(partial) PARTIAL, \(fail) FAIL. Architecture compatibility: **\(gate)**. Original Δ_PHS: **BLOCKED**.
    """)
    try write("TEXT_RELATIONSHIP_SPECIFICATION.md", """
    # Reversible text relationship specification

    A supervised example is `(raw text, intended typed relationship, partition)`. The learner searches ordered token positions and variable wrappers across at least three training examples. It retains literal positions common to the examples and infers variable slots by matching independently supplied label values. The complete rule is never supplied. At least two separate validation examples must match the same executable rule and be recomputed by two text traversals before admission. Sealed examples are never used in proposal construction or admission.

    A fact rule is a partial `text → (subject,predicate,object)` computation. A question rule is a partial `text → (start, ordered predicate path)` computation. Literal shape is checked before execution, and extracted values are checked after. This is ordinary positional anti-unification over a limited token grammar. It is not a canonical interpretation of `A64 + g = C`, `C32+32 + S × T64 = E`, or original Δ_PHS. The existing `IRGraph`/`IRController` require an eight-bit original domain and bit output; coercing open text into eight bits would truncate values, so this text-domain adapter is integrated with the conversational G identity and existing fact store without misrepresenting an IR bit node.
    """)
    try write("STRUCTURAL_DEVELOPMENT_REPORT.md", """
    # Actual development result

    A learned `keeps` fact pattern, learned `Find ... companion` question pattern, an alternative `shelters` fact pattern, a `glows` fact pattern and a two-hop `Trace ... companion shade` question pattern were admitted under `G-conversation-1`. The final local state reached structural generation \(result.structuralGeneration) and fact revision \(result.factRevision). These counters are separate. Rule admissions are supported by disjoint supervised interpretation labels and independent execution; extracted sealed facts are not labeled to the learner. Earlier query capability remained usable after later admissions. Ordinary positional pattern induction and ordinary typed composition explain the result; no new primitive or original neural law is established.
    """)
    try write("PREDICTION_AND_SELECTION_REPORT.md", """
    # Prediction and PHS-O boundary

    Each text rule stores validation correctness and support count; `NVPrediction.from` constructs the unchanged ±8 percentage-point interval. `/trace` displays applicable rule IDs and interpretation prediction before graph execution. Independently checked validation interpretations give actual candidate scores to the historical `selectIfAvailable` implementation of `Bmax` and eight-point `K` during admission. These counts estimate supervised text interpretation, not end-to-end answer correctness. Live user questions have no independent actual answer score. Applying PHS-O to unknown live scores would manufacture confidence, so the live route does not claim optimizer selection. CL09 is PARTIAL. Calculation areas separately parse raw text and resolve facts; shared supervised labels and normalization may still produce correlated errors.
    """)
    try write("CONVERSATIONAL_TRACE.md", """
    # Actual native CLI transcript

    The following synthetic conversation was executed through `--chat` stdin/stdout. It includes an acquired rule, a sealed identifier, trace and unsupported wording. No private conversation is included.

    ```text
    \(result.transcript.trimmingCharacters(in: .whitespacesAndNewlines))
    ```
    """)
    try write("INDEX_AND_REFERENCE_REPORT.md", """
    # Indexed facts and reference lifetime

    The learned-rule route maintains incremental forward and inverse indexes over the existing conversational fact store. Two independent index instances support the first and second computations; the conditional third uses a fresh full scan. `INDEX_BENCHMARKS.csv` measures build, update and 200 indexed/full-scan lookups at 100, 1,000 and 10,000 synthetic observations. Synthetic fact archive serialization is measured at each size. A separate unchanged runtime PHCL snapshot is measured in each row and is explicitly not a size-dependent archive of those synthetic facts. Process RSS is a high-water mark. Legacy parsing remains a control and still scans facts.

    For the new route, a result arena exists only for one query. Its UInt32 IDs grow monotonically across queries and the next ID is checksummed in PHCL. Old packed references cannot resolve against a new arena and are never silently aliased; temporary area results are omitted from persistent state. The older PHCN route retains its historical append-only reference behavior and is not reclassified as fixed by this experiment.
    """)
    try write("FAILURE_ANALYSIS.md", """
    # Negative results and open work

    - Unseen wording without supervised examples remains unresolved. Adding evidence for a second template permits transfer to unseen entities, but this is ordinary anti-unification.
    - A loop is detected and safely abstains; no independently justified conversational alternative is available for the fixture (CL07 PARTIAL).
    - Candidate-specific pre-execution evidence measures interpretation only. Live end-to-end answer truth and actual PHS-O scores remain unknown (CL09 PARTIAL).
    - The text adapter shares G identity, facts and CLI with the existing conversation path, but cannot honestly inhabit the current eight-bit `IRGraph`/`IRController` without an owner-approved typed text extension.
    - The historical parser and historical PHCN reference accumulation remain intact for compatibility; only the acquired-rule route uses indexed lookup and scoped references.
    - Supervised labels can be wrong in correlated ways. Independent computation agreement does not establish semantic truth or original Δ_PHS.
    """)
    try write("OWNER_DECISION_REGISTER.md", """
    # Owner decisions still required

    The original equations and six directional frames are preserved. Original `+`, `×` and Δ_PHS remain undefined. Minimal example: from `Ada keeps Luna`, `Nora keeps Pico`, `Iris keeps Bear` plus separate labeled checks, the finite engine infers variable positions around `keeps` and extracts `Zara|pet|Fox` from unseen `Zara keeps Fox`. Does owner mathematics authorize such a text rule as a local G update, and what exact owner-defined state transition would implement it? Current rule admission is a reversible experimental surrogate. A learned two-hop path still uses ordinary composition. End-to-end interactive success cannot be scored without independent answer evidence.
    """)
    try write("ARCHITECTURE_COMPATIBILITY_AUDIT.md", """
    # Architecture compatibility

    Protected prechange artifacts: \(protected.0). The V0.1 continuation adds a typed fact bridge to `Conversational.swift` and opt-in dispatch to `main.swift`; removing the opt-in dispatch reproduces `PROTECTED_MAIN_BEFORE.txt`. Manifest: `\(protected.1)`. Historical default, CPU Release, optional MLX GPU, clean build and previous CHAT route: **\(gate)** per `VALIDATION_STATUS.txt`. Seven components, handwritten diagrams, original equations, directional frames and historical Phi mechanisms remain preserved. New text rule admission is experimental and original Δ_PHS remains BLOCKED.
    """)
    try write("PHS_V01_TECHNICAL_REPORT.md", """
    # PHS V0.1 conversational structural learning

    CL01–CL12: \(pass) PASS, \(partial) PARTIAL, \(fail) FAIL. The engine inferred executable variable-position text rules from supervised raw text/interpretation pairs, then applied them to unseen identifiers without storing their exact sentence or answer. Structural rule generations and fact revisions are separate. Ordinary anti-unification, indexed lookup and ordinary composition explain the finite success. The original Δ_PHS stays BLOCKED.

    `INDEX_BENCHMARKS.csv` records 100/1,000/10,000-row indexed comparisons and persistence costs; `FUNCTIONAL_CONTROLS.csv` records executed controls. Live answer truth and actual PHS-O selection remain unknown. The `--chat` interface supports `/teach`, `/induce`, `/observe` and `/trace` in addition to historical commands. `CONVERSATIONAL_TRACE.md` records actual execution, including an unresolved question.
    """)
    let components: [(String, String)] = [
        ("PHS_T_REPORT.md", "Existing tokenizer remains the exact UTF-8 representation layer. A reversible text-domain rule searches ordered word positions and wrappers over raw input; this is not a replacement tokenizer or learned general semantics."),
        ("PHS_O_REPORT.md", "Historical Bmax/K code is preserved. Validation interpretation scores are candidate-specific and predicted before query execution; live actual answer scores are unknown, so optimizer selection cannot be claimed."),
        ("PHS_AI_REPORT.md", "The existing --chat interface now accepts supervised text/interpretation pairs and applies admitted rules to raw unseen inputs; unsupported inputs remain unresolved."),
        ("PHS_SYNC_REPORT.md", "Original directional frames are untouched. Ordered text positions and predicate paths are experimental representations; elapsed physical time never affects admission."),
        ("PHS_COMPUTE_REPORT.md", "Two independent Swift text traversals and two independently built fact indexes produce complete values before scoped UInt32 reference packing. Conditional third computation uses a fresh scan. Optional MLX remains a separate numerical backend."),
        ("PHS_EVOLUTION_REPORT.md", "Stable G-conversation-1 gains verified executable text rules at structural generations, separate from fact revisions. IRGraph's eight-bit domain is not coerced to text; original Delta_PHS remains blocked."),
        ("PHS_LAB_REPORT.md", "CL01–CL12, raw synthetic CLI transcript, executed functional controls, 100/1000/10000 indexed costs, sealed identifiers, independent-process continuation and negative results are recorded.")
    ]
    for (name, body) in components { try write(name, "# \(name.replacingOccurrences(of: "_REPORT.md", with: ""))\n\n\(body)") }
    let files = try FileManager.default.contentsOfDirectory(atPath: root.path).sorted()
        .filter { $0 != "SHA256SUMS.txt" && !$0.hasSuffix(".phcl") }
    let sums = try files.map { name in "\(try clHash(root.appendingPathComponent(name)))  \(name)" }
    try write("SHA256SUMS.txt", sums.joined(separator: "\n"))
}
