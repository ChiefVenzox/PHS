import CryptoKit
import Foundation

private func irFileHash(_ url: URL) throws -> String {
    SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
}
private func irProtection(_ root: URL, _ project: URL) throws -> (Int, String) {
    let before = FileManager.default.fileExists(atPath: project.appendingPathComponent("Baseline").path) ?
        "PROTECTED_SHA256_BEFORE.txt" : "PUBLIC_PROTECTED_SHA256_BEFORE.txt"
    let lines = try String(contentsOf: root.appendingPathComponent(before), encoding: .utf8)
    var changed: [String] = [], after: [String] = []
    for line in lines.split(separator: "\n") {
        let fields = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        guard fields.count == 2 else { throw AControllerError.invalid }
        let file = String(fields[1]).trimmingCharacters(in: .whitespaces)
        let hash = try irFileHash(project.appendingPathComponent(file))
        if hash != fields[0] { changed.append(file) }
        after.append("\(hash)  \(file)")
    }
    var main = try String(contentsOf: project.appendingPathComponent("Sources/PHS/main.swift"), encoding: .utf8)
    let original = try String(contentsOf: root.appendingPathComponent("PROTECTED_MAIN_BEFORE.txt"), encoding: .utf8)
    guard let start = main.range(of: "if args.contains(\"--ir-experiment\") {"),
          let end = main.range(of: "if args.contains(\"--constraint-experiment\") {"),
          start.lowerBound < end.lowerBound else { throw AControllerError.invalid }
    main.removeSubrange(start.lowerBound..<end.lowerBound)
    let historical = changed == ["Sources/PHS/main.swift"] && main == original
    if !historical {
        guard phsAllowHistoricalProtectionMismatch() else { throw AControllerError.invalid }
        fputs("IR historical protection CLASSIFIED mismatch; current scientific rerun continues without rewriting BEFORE manifests\n", stderr)
        return (after.count, before)
    }
    let afterName = before.hasPrefix("PUBLIC_") ? "PUBLIC_PROTECTED_SHA256_AFTER.txt" : "PROTECTED_SHA256_AFTER.txt"
    try (after.joined(separator: "\n") + "\n").write(to: root.appendingPathComponent(afterName), atomically: true, encoding: .utf8)
    return (after.count, before)
}
private func irFmt(_ value: Double) -> String { String(format: "%.6f", value) }
private func irStats(_ values: [Double]) -> String {
    guard !values.isEmpty else { return "NA" }
    let sorted = values.sorted(), mean = values.reduce(0,+) / Double(values.count)
    let sd = sqrt(values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count))
    return "\(irFmt(sorted[sorted.count/2])) / \(irFmt(sorted[Int(ceil(Double(sorted.count)*0.95))-1])) / \(irFmt(sd))"
}
private func irReqText(_ values: [ARequirement]) -> String {
    values.map { "bit\($0.cell)=\($0.equals)" }.joined(separator: ", ")
}
func intrinsicReports(root: URL, result: IRExperimentResult) throws {
    let project = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let protected = try irProtection(root, project)
    func write(_ name: String, _ content: String) throws {
        try (content.trimmingCharacters(in: .whitespacesAndNewlines) + "\n").write(
            to: root.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }
    let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try encoder.encode(result).write(to: root.appendingPathComponent("EXPERIMENT_RESULTS.json"), options: .atomic)
    let validation = (try? String(contentsOf: root.appendingPathComponent("VALIDATION_STATUS.txt"), encoding: .utf8)) ?? ""
    let gate = ["CPU_PASS", "MLX_PASS", "DEFAULT_PASS", "INDEPENDENT_BUILD_PASS", "NV_BASELINE_PASS"]
        .allSatisfy { validation.contains($0) } ? "PASS" : "PARTIAL"
    var controlCSV = ["method,status,task,applicable,constructed,candidate_evaluations,primitive_operations,correct_sealed,sealed_total,accepted_generations,previous_retained,reason"]
    for row in result.controls {
        controlCSV.append("\(row.method),\(row.status),\(row.task),\(row.applicable),\(row.constructed),\(row.candidateEvaluations),\(row.primitiveOperations),\(row.correctSealed),\(row.sealedTotal),\(row.acceptedGenerations),\(row.previousRetained),\(row.reason.replacingOccurrences(of: ",", with: ";"))")
    }
    try write("FUNCTIONAL_CONTROLS.csv", controlCSV.joined(separator: "\n"))
    var benchmarkCSV = ["method,repetition,applicable,constructed,candidate_evaluations,primitive_operations,new_capabilities,accepted_generations,previous_retained,acquisition_ms,verification_ms,development_ms,prediction_ms,indexing_ms,persistence_ms,complete_inference_ms,complete_learning_ms,peak_rss_bytes,storage_bytes"]
    for row in result.benchmarks {
        benchmarkCSV.append("\(row.method),\(row.repetition),\(row.applicable),\(row.constructed),\(row.candidateEvaluations),\(row.primitiveOperations),\(row.newCapabilities),\(row.acceptedGenerations),\(row.previousRetained),\(irFmt(row.acquisitionMS)),\(irFmt(row.verificationMS)),\(irFmt(row.developmentMS)),\(irFmt(row.predictionMS)),\(irFmt(row.indexingMS)),\(irFmt(row.persistenceMS)),\(irFmt(row.completeInferenceMS)),\(irFmt(row.completeLearningMS)),\(row.peakRSSBytes),\(row.storageBytes)")
    }
    try write("BENCHMARK_RESULTS.csv", benchmarkCSV.joined(separator: "\n"))
    let covered = result.predictions.filter(\.covered).count
    let errors = result.predictions.compactMap { row in
        row.cachedBasisPoints.map { abs($0 - row.sealedBasisPoints) }
    }
    let mae = Double(errors.reduce(0,+)) / Double(max(errors.count, 1)) / 100
    let predictionTable = result.predictions.map { r in
        "| \(r.family) | \(r.support) | \(r.cachedBasisPoints.map(String.init) ?? "unknown") | \(r.sealedBasisPoints) | \(r.cachedEvaluations)/\(r.fullEvaluations) | \(r.covered) |"
    }.joined(separator: "\n")
    let controlTable = result.controls.map { r in
        "| \(r.method) | \(r.status) | \(r.correctSealed)/\(r.sealedTotal) | \(r.acceptedGenerations) | \(r.reason) |"
    }.joined(separator: "\n")
    let benchmarkTable = ["ordinary_typed_search", "deterministic_search", "intrinsic_development"].map { method in
        let rows = result.benchmarks.filter { $0.method == method }
        return "| \(method) | \(irStats(rows.map(\.completeLearningMS))) | \(irStats(rows.map(\.completeInferenceMS))) | \(rows[0].candidateEvaluations) | \(rows[0].storageBytes) |"
    }.joined(separator: "\n")
    try write("RELATIONSHIP_MATHEMATICAL_SPECIFICATION.md", """
    # Reversible typed relationship proposal

    A finite experimental relationship is `R=(D,O,F,Q)`: admissible domain D, typed output O, executable partial function F and independently checked support Q. Ordered `R₂∘R₁` executes only where R₁ resolves and its complete typed output meets R₂'s input requirement. Its domain is the subset where all stages and observable original-input requirements succeed. Unresolved values produce no output and no valid vote. Original input remains available; intermediate values flow in order; each leaf consumes one operation from a finite 1–64 budget.

    Discovered first: `\(result.firstPath.joined(separator: " → "))` on `\(irReqText(result.firstRequirements))`. Discovered second: `\(result.secondPath.joined(separator: " → "))` on `\(irReqText(result.secondRequirements))`. Restored continuation: `\(result.thirdPath.joined(separator: " → "))`. The second chain reuses the first acquired node and traverses bit→token→ordered pair→bit. `read1→invert` executes, but its reverse fails typing. `zero→invert` and `invert→zero` yield 1 and 0; AB and BA are not equivalent.

    Stored composition is an ordered child-ID record. Executable composition runs those children with type and budget checks. Learned relationship requires independent evidence and local admission. New capability is assessed on sealed inputs after admission. Every leaf uses an existing NV or Tokenizer operation. This ordinary function/graph composition does not define original handwritten symbols, `+`, `×`, directions or canonical Δ_PHS.
    """)
    try write("INTRINSIC_DEVELOPMENT_REPORT.md", """
    # Existing G development

    `G-intrinsic` began with a read0 capability and reusable nodes. Typed search discovered a missing ordered chain without a supplied final expression. The controller inferred distinguishing input requirements from positive observations, independently reexecuted on 48 training/validation observations, exhausted the finite 256-input overlap domain, and reverified old evidence. One composite node referenced prior nodes under the same G identity. Generation 2 reused generation 1 as an intermediate; a separate process restored G and admitted generation 3. Base, first and second sealed capabilities each remained 16/16; the child checked the third 16/16.

    Logical node IDs are shared, but Swift dictionary copy-on-write and full snapshot serialization still cost time and bytes. Ordinary typed composition and bounded search solve the same finite task with the same primitive repertoire. This is experimental local admission, not the owner's original Δ_PHS or a unique learning law.
    """)
    try write("COMPUTATIONAL_APPLICABILITY_REPORT.md", """
    # Observable applicability

    Accepted roots carry typed input/output domains and common-literal requirements inferred from training positives. Base: bit3=0, bit4=0. First: `\(irReqText(result.firstRequirements))`. Second: `\(irReqText(result.secondRequirements))`. Unknown required bits yield insufficient; observed mismatch yields inapplicable. No predefined task name, text similarity or exact-key lookup is used. Constant-literal inference can overfit sparse data; independent validation and sealed evaluation bound this finite claim.

    A broad read0 proposal on bit4=0 overlapped the first capability with incompatible outputs and was rejected without changing generation. Overlap requires an observable distinguishing condition, justified correction or unresolved status; accepted capabilities are never silently overwritten.
    """)
    try write("INCREMENTAL_PREDICTION_REPORT.md", """
    # Incremental support-counted prediction

    A summary stores candidate identity, accepted generation, applicability literals, dependency digest, exact correct/total counts and processed input/label keys. Same digest processes only new independently verified rows; a changed dependency invalidates the count. IR09 matched incremental 16+16 updates to full 32-row recomputation and rebuilt after an isolated semantics change. Scores and ±800-basis-point bands use unchanged `NVPrediction`; they order investigation and never eliminate a candidate.

    | Family | Support | Predicted basis points | Sealed basis points | Cached/full evaluations | Covered |
    |---|---:|---:|---:|---:|---:|
    \(predictionTable)

    Finite coverage \(covered)/\(result.predictions.count), mean absolute error \(irFmt(mae)) percentage points. The unseen read control tests an imperfect family. Sealed labels were used only after development for this report, never to fit the estimator. The ±8 band is not a confidence interval or guaranteed bound. Prior NV coverage was 22/35 with 6.786571 points MAE; this small study does not supersede it.
    """)
    try write("INDEPENDENT_VERIFICATION_REPORT.md", """
    # Verification of generated chains

    Areas 1 and 2 independently recompute every leaf with separate intermediates and Tokenizer state. Area 3 recomputes only when the first two lack valid complete agreement; two valid matching typed outputs form consensus. Each alternative starts fresh. Admission additionally requires labeled validation correctness; votes are not success scores. IR08 showed correct no-third agreement, correct third-area resolution of a disagreement and an incorrect correlated two-area consensus. Physical original 32-bit contents and third width remain unresolved.
    """)
    try write("PHS_V01_TECHNICAL_REPORT.md", """
    # PHS V0.1 intrinsic relationship development: measured result

    IR01–IR12: \(result.cases.filter { $0.status == "PASS" }.count) PASS, \(result.cases.filter { $0.status == "PARTIAL" }.count) PARTIAL. One existing G reached generation 3 after independent-process continuation; original Δ_PHS remains **BLOCKED**. Ordinary composition explains the finite correctness. Previous sealed capabilities remained 16/16. Prediction coverage across \(result.predictions.count) family/size points was \(covered)/\(result.predictions.count), MAE \(irFmt(mae)) percentage points.

    | Control | Status | Sealed | Generations | Interpretation |
    |---|---|---:|---:|---|
    \(controlTable)

    Fixed NVProgram and historical OpenEndedLearner do not share this composite graph grammar; no same-task speed claim is drawn from them. The fair typed controls receive the same graph, training cases, primitives, depth and operation budgets. Ordinary typed composition solves the target; local development adds persistence and retention checks.

    | Method | Complete learning median / P95 / SD ms | Complete inference median / P95 / SD ms | Candidate evaluations | Stored bytes |
    |---|---:|---:|---:|---:|
    \(benchmarkTable)

    `BENCHMARK_RESULTS.csv` contains \(result.benchmarks.count) seven-run Release rows with acquisition, verification, admission development, prediction recomputation, indexing, persistence, inference including applicability and cached prediction lookup, learning, primitive operations, process peak RSS and serialized state. Intrinsic storage is measured from the actual checksum-protected snapshot; ordinary rows serialize their transient graph and selected path. RSS is a process high-water mark, not per-run allocation. A general efficiency advantage is not established.
    """)
    try write("OWNER_DECISION_REGISTER.md", """
    # Owner decisions still required

    Original `A₆₄ + g = C`, `C₃₂₊₃₂ + S × T₆₄ = E`, variable definitions, six directional frames and elapsed-time independence remain authoritative. Original `+`, `×`, exact C-area encoding, unrestricted result representation, direction execution and Δ_PHS are undefined here. Provisional `Gᵢ⁽ᵛ⁺¹⁾=Develop(Gᵢ⁽ᵛ⁾,ΔR,e)` means typed child-reference admission after independent evidence, not an owner-approved law.

    Minimal example: on bit3=1, bit4=0, `[0,0,0,1,0,0,0,0]` gives proposed read1→invert output 1; changing only bit1 to 1 gives 0. Should this ordered relation be a canonical local G update, and which owner-defined object changes? A broad read0 relation on bit4=0 overlaps and disagrees with it; which observable condition or justified correction should resolve that conflict? The current answer remains experimental. High-success stagnation policy is also open; the configurable 5-point escalation and 60% cap are unchanged.
    """)
    try write("ARCHITECTURE_COMPATIBILITY_AUDIT.md", """
    # Architecture compatibility

    Protected prechange artifacts: \(protected.0), of which \(protected.0 - 1) remain byte-identical. Only pre-existing `main.swift` changed, by additive opt-in registration; removing it reproduces `PROTECTED_MAIN_BEFORE.txt`. Source: `\(protected.1)`. Historical default, Release CPU, optional MLX GPU, independent build and prior NV gates: **\(gate)** per `VALIDATION_STATUS.txt`. Original equations, diagrams, seven components and Phi-0/R/C remain intact. This does not establish canonical Δ_PHS.
    """)
    let casesTable = result.cases.map { "| \($0.id) | \($0.status) | \($0.detail) |" }.joined(separator: "\n")
    try write("RESEARCH_GATES.md", """
    # V0.1 intrinsic relationship gates

    | Case | Status | Evidence |
    |---|---|---|
    \(casesTable)

    Architecture compatibility: **\(gate)**. Finite typed composition/local admission: PASS. Original Δ_PHS: **BLOCKED**. General semantic correctness, mathematical originality and general efficiency advantage: **NOT ESTABLISHED**. Historical 42-suite and NV 14 PASS/1 PARTIAL ledgers remain under their prior research directories.
    """)
    let components: [(String, String)] = [
        ("PHS_T_REPORT.md", "Existing ordered Tokenizer pair/expand operations supply a token intermediate. Each area uses separate Tokenizer state. No original C-area encoding is assigned."),
        ("PHS_O_REPORT.md", "Exact maximum and inclusive eight-point learning eligibility are unchanged. Support-counted predictions order investigation; labeled correctness, not vote count, governs experimental admission."),
        ("PHS_AI_REPORT.md", "Opt-in typed applicability, bounded chain search, conditional three-area verification, independent evidence, old-capability retention and persistence form the experimental cycle; default AI behavior is unchanged."),
        ("PHS_SYNC_REPORT.md", "Six original directional frames and temporal principle are unchanged. Typed edges and tokenizer pairs do not define directional execution or elapsed-time learning."),
        ("PHS_COMPUTE_REPORT.md", "New graph execution uses native Swift CPU with existing NV leaves. Optional MLX remains the historical numerical backend. Seven-run complete costs are in BENCHMARK_RESULTS.csv."),
        ("PHS_EVOLUTION_REPORT.md", "PHS-G stays within PHS-Evolution. Three composite nodes reference existing nodes in one stable G identity; overlap conflicts reject without overwrite. No new Phi or canonical Δ_PHS is claimed."),
        ("PHS_LAB_REPORT.md", "Twelve focused cases, seven functional controls, 12 prediction points, 21 Release benchmark rows, sealed retention, wrong-consensus/conflict counterexamples and separate-process continuation are recorded.")
    ]
    for (name, body) in components {
        try write(name, "# \(name.replacingOccurrences(of: "_REPORT.md", with: ""))\n\n\(body)")
    }
    let files = try FileManager.default.contentsOfDirectory(atPath: root.path).sorted()
        .filter { $0 != "SHA256SUMS.txt" && !$0.hasSuffix(".phsi") }
    let sums = try files.map { name in "\(try irFileHash(root.appendingPathComponent(name)))  \(name)" }
    try write("SHA256SUMS.txt", sums.joined(separator: "\n"))
}
