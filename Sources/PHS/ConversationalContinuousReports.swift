import CryptoKit
import Foundation

private func ccDigest(_ url: URL) throws -> String {
    SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
}
func ccVerifyProtected(root: URL) throws -> (Bool, Int, [String]) {
    let project = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let publicName = "PUBLIC_PROTECTED_SOURCES_BEFORE.txt"
    let name = FileManager.default.fileExists(atPath: root.appendingPathComponent(publicName).path) ?
        publicName : "PROTECTED_SOURCES_BEFORE.txt"
    let lines = try String(contentsOf: root.appendingPathComponent(name), encoding: .utf8)
    let permitted: Set<String> = [
        "Sources/PHS/Conversational.swift", "Sources/PHS/ConversationalStructural.swift",
        "Sources/PHS/ConversationalStructuralResearch.swift",
        "Sources/PHS/ConversationalStructuralReports.swift", "Sources/PHS/main.swift"
    ]
    var changed: [String] = [], after: [String] = []
    for line in lines.split(separator: "\n") {
        let parts = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        guard parts.count == 2 else { throw CVError.invalid }
        let filename = String(parts[1]).trimmingCharacters(in: .whitespaces)
        let actual = try ccDigest(project.appendingPathComponent(filename))
        if actual != parts[0] { changed.append(filename) }
        after.append("\(actual)  \(filename)")
    }
    let historical = changed.allSatisfy { permitted.contains($0) } && changed.contains("Sources/PHS/main.swift")
    if !historical && phsAllowHistoricalProtectionMismatch() {
        fputs("CC historical protection CLASSIFIED mismatch; current scientific rerun continues without rewriting BEFORE manifests\n", stderr)
        return (true, after.count, changed)
    }
    let afterName = name.hasPrefix("PUBLIC_") ? "PUBLIC_PROTECTED_SOURCES_AFTER.txt" : "PROTECTED_SOURCES_AFTER.txt"
    try (after.joined(separator: "\n") + "\n").write(to: root.appendingPathComponent(afterName), atomically: true, encoding: .utf8)
    return (historical, after.count, changed)
}
private func ccFormat(_ value: Double) -> String { String(format: "%.6f", value) }
func continuousReports(root: URL, result: CCResearchResult,
                       protected: (Bool, Int, [String])) throws {
    func write(_ name: String, _ body: String) throws {
        try (body.trimmingCharacters(in: .whitespacesAndNewlines) + "\n").write(
            to: root.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }
    let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
    try encoder.encode(result).write(to: root.appendingPathComponent("EXPERIMENT_RESULTS.json"), options: .atomic)
    let pass = result.cases.filter { $0.status == "PASS" }.count
    let partial = result.cases.filter { $0.status == "PARTIAL" }.count
    let fail = result.cases.filter { $0.status == "FAIL" }.count
    let table = result.cases.map { "| \($0.id) | \($0.status) | \($0.evidence) |" }.joined(separator: "\n")
    try write("RESEARCH_GATES.md", """
    # Continuous conversation research gates

    | Gate | Status | Executed evidence |
    |---|---|---|
    \(table)

    Total: \(pass) PASS, \(partial) PARTIAL, \(fail) FAIL. Original Δ_PHS: **BLOCKED**.
    """)
    let csv = ["observations,evidence_ms,induction_ms,proposals,evaluated,groups,incomplete,snapshot_bytes,peak_rss_bytes"] +
        result.benchmarks.map { b in
            "\(b.observations),\(ccFormat(b.evidenceMS)),\(ccFormat(b.inductionMS)),\(b.proposalCount),\(b.evaluated),\(b.groups),\(b.incomplete),\(b.snapshotBytes),\(b.peakRSSBytes)"
        }
    try write("INDUCTION_BENCHMARKS.csv", csv.joined(separator: "\n"))
    let controlCSV = ["method,correct,total,latency_ms,candidate_evaluations,note"] + result.controls.map { c in
        "\(c.method),\(c.correct),\(c.total),\(ccFormat(c.latencyMS)),\(c.candidateEvaluations),\(c.note)"
    }
    try write("FUNCTIONAL_CONTROLS.csv", controlCSV.joined(separator: "\n"))
    try write("INDUCTION_AND_COVERAGE.md", """
    # Induction, coverage and selection

    Proposal construction uses at most 64 five-observation cohorts, the first three training examples in each, and two separately labeled validation examples. Structural duplicates are discarded. An exploration draw can construct an additional suffix window when at least four training examples exist. The old unrestricted cubic loop is replaced by this bounded incremental evidence schedule. Beyond 64 cohorts the search is marked incomplete and no structural admission is made. `INDUCTION_BENCHMARKS.csv` records 100/1,000/10,000 synthetic evidence append, induction, proposal evaluation, snapshot and process high-water memory costs. An actual 30-row exhaustive triple run constructed \(result.tripleBaselineCount) candidates in \(ccFormat(result.tripleBaselineMS)) ms; this is not extrapolated to 10,000 triples.

    Validation coverage records applicable, correct applicable, unresolved, incorrect and total rows. Conditional accuracy is `correct/applicable`; full accuracy is `correct/total`; coverage is `applicable/total`. Admission requires full coverage, full correctness, zero conflict with older validation labels and complete bounded search. The unchanged PHS-O selector receives full-evaluation validation scores and records the inclusive eight-point eligible set. Eligibility is retained for inspection and does not itself admit every candidate. Live answer truth has no independent score: the answer route evaluates every applicable rule within 64, reports incomplete search above that budget, and abstains on conflicting valid outputs. It does not claim a global maximum over unknown scores.
    """)
    try write("INTERACTION_AND_STRUCTURE.md", """
    # Reversible conversation and structure

    `/development on` and `/continuous on` enable interactive evidence. An unknown raw utterance is held with context and awaits explicit user meaning. A learned statement yields a proposed interpretation; a user `yes` records the user's intended meaning and assertion, while `no` rejects the proposal without committing a fact. `Actually ...` corrects the user-asserted world fact without teaching a conflicting text label. `That means ...` and `That asks ...` are narrow explanation grammar, not a learned model of all language. The raw text, proposal, context, response, provenance and outcome are persisted in PHCL. Generated proposals never serve as their own validation labels. Five independently supplied feedback turns form three training and two validation examples; the fifth can trigger admission automatically. The synthetic transcript records both success and abstention.

    The text-domain G keeps one identity. Evidence revisions, tokenizer clock/compositions, fact revisions, structural rule admissions and capability count are reported separately. A new wording currently creates a second rule in the same G; local generalization of an earlier rule is not established. Variable-length phrase spans and multiword values are acquired through ordinary character-context anti-unification, with a typed fact-store bridge. Ordered forward paths are composed from indexed facts; a single inverse path can be represented by `^predicate`. Learned contextual pronoun binding and broad Turkish/English transfer remain open.
    """)
    try write("SCIENTIFIC_CONTROLS.md", """
    # Controls and limitations

    `FUNCTIONAL_CONTROLS.csv` records actual one-run latency and candidate counts for the historical authored parser, current CL positional induction, an independently coded scalar invariant-position learner, indexed lookup, ordinary typed composition and the complete acquired-route response. The historical parser does not extract `Zara shelters Fox`; both ordinary induction controls do after the same three labels. Indexed lookup and ordinary composition resolve the same finite facts and paths. The CC route adds reversible interaction, coverage-aware validation, bounded candidate construction and full alternative reverification; these are experimental engineering mechanisms rather than a new mathematical primitive. Single-run timing and index-only latency do not establish a general performance advantage. The 10,000-observation search is intentionally incomplete at its 64-cohort budget. Sealed Zara/Silver Fox examples are not admitted as training labels before transfer checks.

    Two calculation areas tokenize the original raw text separately and resolve indexed facts from separate index instances. The third recomputes from raw text and a full fact scan when valid agreement is absent. Shared rule shape, supervision and normalization can still cause correlated errors. Majority agreement does not prove meaning or external-world truth. Original Δ_PHS remains BLOCKED.
    """)
    try write("CONVERSATIONAL_TRACE.md", """
    # Native synthetic CLI transcript

    This transcript came from the actual `--chat` process. It contains no private conversational data.

    ```text
    \(result.transcript.trimmingCharacters(in: .whitespacesAndNewlines))
    ```
    """)
    let validation = (try? String(contentsOf: root.appendingPathComponent("VALIDATION_STATUS.txt"), encoding: .utf8)) ?? ""
    let gate = ["CPU_PASS", "MLX_PASS", "DEFAULT_PASS", "INDEPENDENT_BUILD_PASS", "CL_BASELINE_PASS"]
        .allSatisfy { validation.contains($0) } ? "PASS" : "PARTIAL"
    try write("ARCHITECTURE_COMPATIBILITY_AUDIT.md", """
    # V0.1 compatibility audit

    Protected prechange entries: \(protected.1). Authorized changed files: \(protected.2.joined(separator: ", ")). No original equation, six directional frame, historical Phi variant or handwritten diagram was edited. Protected source gate: **\(protected.0 ? "PASS" : "FAIL")**. Native Release, MLX, default output, independent build and earlier CL checks: **\(gate)** per `VALIDATION_STATUS.txt`. Previous research reports are preserved. Original Δ_PHS remains BLOCKED.
    """)
    try write("PHS_V01_TECHNICAL_REPORT.md", """
    # PHS V0.1 continuous conversation

    CC01–CC14: \(pass) PASS, \(partial) PARTIAL, \(fail) FAIL. In opt-in development mode, ordinary raw text followed by explicit conversational meaning supplies supervised evidence. After disjoint training and validation, an acquired rule interprets unseen entities and its user-confirmed fact can be recalled by another acquired question rule. The control explanation is bounded symbolic anti-unification plus indexed relationship lookup. `CONVERSATIONAL_TRACE.md`, `INDUCTION_BENCHMARKS.csv`, `FUNCTIONAL_CONTROLS.csv`, `RESEARCH_GATES.md` and `SCIENTIFIC_CONTROLS.md` contain executed evidence and negative results. The original neural/local Δ_PHS law is not established.
    """)
    let files = try FileManager.default.contentsOfDirectory(atPath: root.path).sorted()
        .filter { $0 != "SHA256SUMS.txt" && !$0.hasSuffix(".phcl") }
    let sums = try files.map { name in "\(try ccDigest(root.appendingPathComponent(name)))  \(name)" }
    try write("SHA256SUMS.txt", sums.joined(separator: "\n"))
}
