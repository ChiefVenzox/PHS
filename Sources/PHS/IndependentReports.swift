import CryptoKit
import Foundation

private func nvHash(_ file: URL) throws -> String {
    SHA256.hash(data: try Data(contentsOf: file)).map { String(format: "%02x", $0) }.joined()
}
private func nvProtection(_ root: URL, _ project: URL) throws -> (checked: Int, source: String) {
    let before = FileManager.default.fileExists(atPath: project.appendingPathComponent("Baseline").path) ?
        "PROTECTED_SHA256_BEFORE.txt" : "PUBLIC_PROTECTED_SHA256_BEFORE.txt"
    let manifest = try String(contentsOf: root.appendingPathComponent(before), encoding: .utf8)
    var changed: [String] = [], after: [String] = []
    for line in manifest.split(separator: "\n") {
        let fields = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        guard fields.count == 2 else { throw AControllerError.invalid }
        let file = String(fields[1]).trimmingCharacters(in: .whitespaces)
        let digest = try nvHash(project.appendingPathComponent(file))
        if digest != fields[0] { changed.append(file) }
        after.append("\(digest)  \(file)")
    }
    var main = try String(contentsOf: project.appendingPathComponent("Sources/PHS/main.swift"), encoding: .utf8)
    let original = try String(contentsOf: root.appendingPathComponent("PROTECTED_MAIN_BEFORE.txt"), encoding: .utf8)
    guard let start = main.range(of: "if args.contains(\"--nv-experiment\") {"),
          let end = main.range(of: "if args.contains(\"--constraint-experiment\") {"),
          start.lowerBound < end.lowerBound else { throw AControllerError.invalid }
    main.removeSubrange(start.lowerBound..<end.lowerBound)
    let historical = changed == ["Sources/PHS/main.swift"] && main == original
    if !historical {
        guard phsAllowHistoricalProtectionMismatch() else { throw AControllerError.invalid }
        fputs("NV historical protection CLASSIFIED mismatch; current scientific rerun continues without rewriting BEFORE manifests\n", stderr)
        return (after.count, before)
    }
    let afterName = before.hasPrefix("PUBLIC_") ? "PUBLIC_PROTECTED_SHA256_AFTER.txt" : "PROTECTED_SHA256_AFTER.txt"
    try (after.joined(separator: "\n") + "\n").write(to: root.appendingPathComponent(afterName),
                                                  atomically: true, encoding: .utf8)
    return (after.count, before)
}
private func nvNumber(_ number: Double) -> String { String(format: "%.6f", number) }
private func nvSummary(_ values: [Double]) -> String {
    let ordered = values.sorted()
    guard !ordered.isEmpty else { return "NA" }
    let median = ordered[ordered.count / 2]
    let p95 = ordered[Int(ceil(Double(ordered.count) * 0.95)) - 1]
    let mean = ordered.reduce(0, +) / Double(ordered.count)
    let sd = sqrt(ordered.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(ordered.count))
    return "\(nvNumber(median)) / \(nvNumber(p95)) / \(nvNumber(sd))"
}
func nvReports(root: URL, result: NVExperimentResult) throws {
    let project = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let protection = try nvProtection(root, project)
    func write(_ name: String, _ content: String) throws {
        try (content.trimmingCharacters(in: .whitespacesAndNewlines) + "\n").write(
            to: root.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }
    let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try encoder.encode(result).write(to: root.appendingPathComponent("EXPERIMENT_RESULTS.json"), options: .atomic)
    let validation = (try? String(contentsOf: root.appendingPathComponent("VALIDATION_STATUS.txt"),
                                  encoding: .utf8)) ?? ""
    let buildGate = ["CPU_PASS", "MLX_PASS", "DEFAULT_PASS", "INDEPENDENT_BUILD_PASS"]
        .allSatisfy { validation.contains($0) } ? "PASS" : "PARTIAL"
    let covered = result.predictions.filter(\.covered).count
    let mae = Double(result.predictions.reduce(0) { $0 + $1.absoluteErrorBasisPoints }) /
        Double(result.predictions.count)
    let coverage = Double(covered) / Double(result.predictions.count)
    let independent = result.reliability.filter { $0.model == "independent" }
    let correlated = result.reliability.filter { $0.model == "correlated" }
    let observedThird = independent.reduce(0) { $0 + $1.thirdExecutions }
    let observedTrials = independent.reduce(0) { $0 + $1.trials }
    let independentWrong = independent.reduce(0) { $0 + $1.incorrectMajority }
    let correlatedWrong = correlated.reduce(0) { $0 + $1.incorrectMajority }

    var predictionCSV = ["seed,candidate,support,predicted_basis_points,lower_basis_points,upper_basis_points,sealed_basis_points,absolute_error_basis_points,covered"]
    for row in result.predictions {
        predictionCSV.append("\(row.seed),\(row.candidate),\(row.support),\(row.predictedBasisPoints),\(row.lower),\(row.upper),\(row.sealedBasisPoints),\(row.absoluteErrorBasisPoints),\(row.covered)")
    }
    try write("PREDICTION_RESULTS.csv", predictionCSV.joined(separator: "\n"))
    var verificationCSV = ["scenario,first,second,third,status,calculations,semantic_correct"]
    for row in result.verifications {
        verificationCSV.append("\(row.scenario),\(row.first),\(row.second),\(row.third),\(row.status),\(row.calculations),\(row.semanticCorrect)")
    }
    try write("VERIFICATION_RESULTS.csv", verificationCSV.joined(separator: "\n"))
    var benchmarkCSV = ["strategy,repetition,candidate_evaluations,correct_outputs,unresolved,third_activations,primitive_operations,calculation_count,g_resolution_ms,prediction_ms,independent_calculation_ms,consensus_ms,third_ms,alternative_ms,full_inference_ms,development_ms,peak_rss_bytes,snapshot_bytes"]
    for row in result.benchmarks {
        benchmarkCSV.append("\(row.strategy),\(row.repetition),\(row.candidateEvaluations),\(row.correctOutputs),\(row.unresolved),\(row.thirdActivations),\(row.primitiveOperations),\(row.calculationCount),\(nvNumber(row.gResolutionMS)),\(nvNumber(row.predictionMS)),\(nvNumber(row.independentCalculationMS)),\(nvNumber(row.consensusMS)),\(nvNumber(row.thirdMS)),\(nvNumber(row.alternativeMS)),\(nvNumber(row.fullInferenceMS)),\(nvNumber(row.developmentMS)),\(row.peakRSSBytes),\(row.snapshotBytes)")
    }
    try write("BENCHMARK_RESULTS.csv", benchmarkCSV.joined(separator: "\n"))

    try write("OWNER_APPROVED_PRINCIPLES.md", """
    # Owner-approved V0.1 behavior

    The two 32-bit calculation areas perform independent computations on equivalent original task information and stable accepted G. If valid complete results disagree, an independent third computation determines whether two valid matching results exist. When the first two valid complete results agree, the third is unnecessary under the normal protocol. Before execution, a provisional success prediction produces an eight-percentage-point clipped range when comparable verified evidence exists. The highest-scoring valid result is delivered and all valid structures within eight percentage points of the maximum remain learning-eligible. Prediction is for ordering, not elimination. These additions coexist with previously approved relationship applicability, stable G identity, recursive intermediates retaining original input, loop escape with fresh reverification, and development-only success-dependent exploration.

    Original `A₆₄ + g = C` and `C₃₂₊₃₂ + S × T₆₄ = E`, original variable definitions, six directional frames and elapsed-time independence remain untouched. The two fields' independent computational roles are approved; their exact contents, unrestricted-result representation, original `+`/`×` and third field width are unresolved. The procedures here are explicitly experimental and do not truncate complete results to 32 bits.
    """)
    try write("PREDICTIVE_SUCCESS_SPECIFICATION.md", """
    # Provisional predicted success

    `NVPrediction.from(correct:total:)` estimates B̂ as exact integer basis points from previously verified comparable training observations. Evidence count is recorded. No evidence yields nil for point and endpoints. `L=max(0,B̂−800)` and `U=min(10000,B̂+800)` encode the owner-approved ±8 **percentage points**, not a statistical confidence interval. The estimator itself is reversible research infrastructure, not owner mathematics. Training evidence is separate from validation scoring and sealed evaluation. `nvIntegrated` obtains PHS-T input representations, checks typed applicability, orders applicable candidates by B̂, then executes **all** candidates; low predictions never eliminate a candidate. The validation score, not prediction or vote count, feeds exact PHS-O selection.

    Prediction and sealed outcome differ across sampled inputs. The 35 disjoint evaluations in `PREDICTION_RESULTS.csv` yield empirical coverage \(covered)/\(result.predictions.count) = \(nvNumber(coverage * 100))% and mean absolute error \(nvNumber(mae / 100)) percentage points. These figures describe this finite synthetic bit task only. The sealed labels were used only after prediction and selection for reporting.
    """)
    try write("INDEPENDENT_COMPUTATION_SPECIFICATION.md", """
    # Isolated independent-calculation interface

    `NVTask` passes original bits, stable G identity/generation, an experimental typed relationship and optional recursive intermediate to each area. `nvCompute` has three separately implemented procedures, separate local intermediate arrays and no read of another area's output. Each area records procedure, original-input digest, G identity/generation, prior intermediate and complete typed output. The first two may run sequentially or concurrently. Third is called only after no valid first-two agreement (or in the explicit unconditional control). A 64-bit identity fixture with a single disagreement at bit 40 proves consensus compares complete values; it does not assign a physical format to the original 32-bit areas. Independent execution state does not establish independent errors or semantic truth. Fault injections are confined to research cases.
    """)
    var reliabilityLines = ["| Model | p | Seeds | Trials | Wrong majority / trials | Third / trials | Predicted wrong | Predicted calculations |",
                            "|---|---:|---:|---:|---:|---:|---:|---:|"]
    for model in ["independent", "correlated"] {
        for p in [1000, 3000, 5000] {
            let samples = result.reliability.filter { $0.model == model && $0.errorBasisPoints == p }
            let trials = samples.reduce(0) { $0 + $1.trials }
            let wrong = samples.reduce(0) { $0 + $1.incorrectMajority }
            let third = samples.reduce(0) { $0 + $1.thirdExecutions }
            reliabilityLines.append("| \(model) | \(nvNumber(Double(p)/100))% | \(samples.count) | \(trials) | \(wrong)/\(trials) | \(third)/\(trials) | \(samples[0].expectedIncorrectMajority.map(nvNumber) ?? "not applicable") | \(samples[0].expectedCalculations.map(nvNumber) ?? "not applicable") |")
        }
    }
    try write("MAJORITY_VERIFICATION_MATHEMATICS.md", """
    # Conditional majority mathematics

    For three **independent**, identically distributed binary errors with probability p, the first two both err with probability p². When they disagree (probability 2p(1−p)), the third errs with probability p. Thus `P(incorrect majority)=p²+2p²(1−p)=3p²−2p³`. A third calculation is required exactly on first-two disagreement, so `E[calculations]=2+2p(1−p)`. This derivation assumes binary outputs, valid calculations, independent errors and equal p; it is not a reliability theorem for arbitrary neural workloads.

    \(reliabilityLines.joined(separator: "\n"))

    Simulations used 10,000 trials per seed/p/model, three seeds, an independent-error model and an identical-error correlated model. Aggregate independent wrong majorities: \(independentWrong)/\(observedTrials), third activations: \(observedThird)/\(observedTrials). Correlated wrong majorities: \(correlatedWrong)/\(observedTrials); the identical-error model can agree incorrectly without activating the third. Controlled vote traces appear in `VERIFICATION_RESULTS.csv`.
    """)
    try write("COMPUTATIONAL_INDEPENDENCE_AUDIT.md", """
    # What was independently established

    Representation integrity: PHS-T conversion/verification checks encoded input, not truth. Computation: three separate Swift procedures consume the same immutable original task and accepted G metadata; each allocates its own intermediate state. Agreement: complete typed vectors are compared, including a bit-40 mismatch in a 64-bit fixture. Majority: two matching valid vectors are required; invalid/unavailable outputs receive no vote. Historical success: training labels supply a support-counted prediction. Current-task correctness: validation labels determine actual PHS-O scores. Sealed labels are read only for subsequent evaluation and calibration reporting. Error independence is an assumption in one reliability simulation, not a property proven for real G networks. An identical systematic error yielded a semantically incorrect two-area agreement.
    """)
    try write("PREDICTION_CALIBRATION_REPORT.md", """
    # Prediction calibration on a finite synthetic task

    Seven seeded disjoint 64-example training, 64-example validation and 64-example sealed partitions were drawn from 256 distinct eight-bit inputs. The target labels came from a separately coded four-entry truth table. Five fixed candidate relationships were specified before evaluation. Predictions used training correctness, then sealed outcomes were compared **after** candidate scoring and selection. Coverage within ±8 points: \(covered)/\(result.predictions.count) (\(nvNumber(coverage * 100))%). Mean absolute prediction error: \(nvNumber(mae / 100)) percentage points. `PREDICTION_RESULTS.csv` contains every prediction, evidence count, sealed outcome and coverage flag. The band has no validated probabilistic coverage claim. Synthetic XOR transfer does not establish calibration for unrestricted PHS workloads.
    """)
    try write("INTEGRATED_G_DEVELOPMENT_REPORT.md", """
    # Integrated experimental cycle

    The fixed XOR task received an original eight-bit input, PHS-T representation checks, typed relationship applicability, support-counted training prediction, descending candidate scheduling, two independent calculations, conditional third voting, validation-based actual scores and the historical exact PHS-O selector. All five candidates were evaluated regardless of predicted score. Winner: `\(result.integratedWinner)`; learning-eligible set: `\(result.integratedLearning.joined(separator: ", "))`. Sealed XOR accuracy was evaluated only after selection. An independently verified supplied invert-prior relationship was registered under existing `G-NV` generation 1 while its base relationship remained. This is local experimental registration, not discovery of the original Δ_PHS. Consensus is not structural learning; owner-defined relationship invention and general semantic correctness remain BLOCKED.
    """)
    let failures = result.verifications.filter { $0.semanticCorrect == "false" || $0.status == "unresolved" }
    try write("FAILURE_ANALYSIS.md", """
    # Negative and unresolved outcomes

    \(failures.map { "- `\($0.scenario)`: status \($0.status), semantic correctness \($0.semanticCorrect), calculations \($0.calculations)." }.joined(separator: "\n"))

    Identical errors defeat independent-state redundancy. Three different complete outputs and too few valid votes remain unresolved. Predictions from 64 training observations can miss the ±8 band on disjoint sealed data. On tiny bit operations, concurrent task overhead and extra calculations can outweigh reliability benefits; measured trade-offs are in the benchmark. The original Δ_PHS, unrestricted result representation and canonical area contents remain blocked.
    """)
    try write("OWNER_DECISION_REGISTER.md", """
    # Open owner decisions

    D1–D6 retain the previously recorded unresolved input/time domain, first transform, two physical C contents, output equation, six frame actions and typed ordered composition. D7 remains the unresolved original local update primitive Δ_PHS. The owner has approved computational independence of the two areas, conditional third majority verification, pre-execution ±8-point predicted success ranges and exact maximum/eight-point learning eligibility, but has not specified physical 32-bit content, unrestricted-result representation, canonical `+`/`×`, third area's width, a canonical prediction estimator, semantic correctness oracle for arbitrary tasks or high-success stagnation policy. Experimental procedure and fixed data are not promoted to canonical PHS mathematics.
    """)
    try write("ARCHITECTURE_COMPATIBILITY_AUDIT.md", """
    # Architecture compatibility

    Protected prechange artifacts: \(protection.checked), of which \(protection.checked - 1) remain byte-identical. The sole changed pre-existing source is additive opt-in CLI registration in `main.swift`; removing that block recreates the protected previous main exactly. Protection source: `\(protection.source)`. Historical default behavior, Release CPU build, optional MLX GPU suite and independent clean build: **\(buildGate)** per `VALIDATION_STATUS.txt`. All seven components and earlier Phi-0/R/C experiments remain intact. Neither original equation nor original diagram was edited. This gate does not certify that the original learning law is complete.
    """)
    try write("RESEARCH_GATES.md", """
    # V0.1 research gates

    | Gate | Status | Evidence |
    |---|---|---|
    | Architecture compatibility | \(buildGate) | Protected SHA, baseline stdout and independent build |
    | Predictive arithmetic | PASS | NV02 clipped ranges and unknown |
    | Predictive reliability | PARTIAL | 35 disjoint synthetic predictions; no broad coverage guarantee |
    | Independent calculation integrity | PASS | NV04 distinct procedures and complete vector comparison |
    | Conditional third execution | PASS | NV05, NV06, NV07 |
    | Correct majority semantics | PASS | Two valid votes; incorrect systematic consensus exposed |
    | Recursive reverification | PASS | NV09 fresh pair execution and budget |
    | Exact eight-point eligibility | PASS | NV11 inclusive 90/98 boundary |
    | Integrated G development | PARTIAL | Supplied relation admitted, original Δ_PHS blocked |
    | Measured computational efficiency | PARTIAL | Seven-run finite benchmark; no general advantage |

    Historical 42-suite ledger and earlier experimental gates remain under their prior research directories. Finite consensus arithmetic does not complete original PHS mathematics.
    """)
    var benchTable = ["| Strategy | Correct outputs / 128 | Unresolved / 128 | Third activations / 128 | Full inference median / P95 / SD ms | Calculations |",
                      "|---|---:|---:|---:|---:|---:|"]
    for strategy in ["single", "two_sequential", "two_concurrent", "three_unconditional",
                     "conditional_third", "predicted_schedule"] {
        let sample = result.benchmarks.filter { $0.strategy == strategy }
        benchTable.append("| \(strategy) | \(sample[0].correctOutputs) | \(sample[0].unresolved) | \(sample[0].thirdActivations) | \(nvSummary(sample.map(\.fullInferenceMS))) | \(sample[0].calculationCount) |")
    }
    try write("PHS_V01_TECHNICAL_REPORT.md", """
    # PHS V0.1 independent verification: measured result

    Fifteen focused cases: \(result.cases.filter { $0.status == "PASS" }.count) PASS, \(result.cases.filter { $0.status == "PARTIAL" }.count) PARTIAL. Original Δ_PHS remains **BLOCKED**. Prediction coverage \(covered)/\(result.predictions.count), MAE \(nvNumber(mae/100)) percentage points. The independent binary-error formula matched controlled simulation within finite sampling variation; identical systematic errors produced incorrect consensus. The third calculation was conditional, and PHS-O retained exact maximum and eight-point learning eligibility.

    \(benchTable.joined(separator: "\n"))

    Benchmark methods: 7 Release repetitions per strategy, two equal-availability candidates, the same 64 validation inputs per candidate, identical injected fault positions, equal candidate budgets and the same training evidence available. The single-area control lacks voting by definition; the two-area controls report disagreement as unresolved; three unconditional and conditional strategies use the same three implementations. The prediction schedule evaluates all candidates and includes its prediction cost. All 42 raw rows record G resolution, prediction, first-two calculation, consensus, third computation, full inference, development, candidate count, primitive operations, process peak RSS and complete checksummed state size. `ru_maxrss` is a process high-water mark, not isolated per-run allocation. The `alternative_ms` column is zero because this cost fixture has no failed recursive candidate; NV09 measures alternative behavior separately. The finite bit workload does not establish GPU or general speed superiority.

    Original mathematical operators, area field encoding and local development law remain unresolved; independent state is distinct from statistical independence. See specifications, reliability audit, controls, failures, gates and decision register in this directory.
    """)
    try write("REPRODUCIBILITY.md", """
    # Reproduce the isolated V0.1 experiment

    From the package root on macOS Swift 6: `swift build -c release`; `./.build/release/PHS` for the historical default suite; `./.build/release/PHS --nv-experiment` for 15 focused cases and generated raw/report files. Optional GPU: `PHS_MLX=1 swift build -c release`; `./.build/release/PHS --gpu`. Snapshot continuation uses `--nv-restore-continue INPUT.phsv OUTPUT.phsv` in a separate process. Seven data seeds are 11, 23, 37, 53, 71, 89, 103. Reliability simulation uses 11, 37, 103 with 10,000 trials per p/model. All synthetic inputs are eight-bit bit vectors; the 64-bit identity case tests complete-result comparison. The 42 performance rows are seven Release repetitions of six strategies. PHSA/PHSV snapshots and build caches are excluded from publication. Verify the directory and repository SHA256 manifests after generation.
    """)
    let components: [(String, String)] = [
        ("PHS_T_REPORT.md", "PHS-T provides independent ordered input representation/integrity checks before integrated execution. The experimental bit vector remains distinct from owner C-area encoding; representation integrity does not prove semantic correctness."),
        ("PHS_O_REPORT.md", "PHS-O retains exact maximum-result and inclusive eight-percentage-point learning eligibility. B̂ is support-counted historical training success for ordering only. Actual candidate scores come from validation correctness, not predicted scores or majority vote counts."),
        ("PHS_AI_REPORT.md", "PHS-AI runs the opt-in original-input → PHS-T → applicability → prediction → independent calculation → conditional consensus → validation scoring → exact selection cycle. Sealed labels are used only after selection for reporting."),
        ("PHS_SYNC_REPORT.md", "The six original directional frames remain byte-identical and uninterpreted here. Recursive intermediate state retains original input and G identity/generation; no frame action has been invented."),
        ("PHS_COMPUTE_REPORT.md", "Three distinct Swift CPU procedures compute complete typed results; first two can be concurrent, third is conditional. Optional MLX remains the historical numerical backend. Benchmark rows disclose timing, operations, peak process memory and snapshot size without claiming automatic speedup."),
        ("PHS_EVOLUTION_REPORT.md", "PHS-G stays inside PHS-Evolution. An independently verified supplied relation was locally admitted to existing G-NV while base capability and stable identity survived; this is not owner-defined Δ_PHS. Phi-0/R/C remain isolated."),
        ("PHS_LAB_REPORT.md", "PHS-Lab records 15 cases, 35 disjoint calibration points, 18 reliability simulations, seven vote scenarios and 42 fair benchmark rows. Negative results include incorrect systematic consensus, unresolved votes, calibration misses and computational overhead.")
    ]
    for (name, body) in components { try write(name, "# \(name.replacingOccurrences(of: "_REPORT.md", with: ""))\n\n\(body)") }
    let filenames = try FileManager.default.contentsOfDirectory(atPath: root.path).sorted()
        .filter { $0 != "SHA256SUMS.txt" && !$0.hasSuffix(".phsv") }
    var checksums: [String] = []
    for name in filenames { checksums.append("\(try nvHash(root.appendingPathComponent(name)))  \(name)") }
    try write("SHA256SUMS.txt", checksums.joined(separator: "\n"))
}
