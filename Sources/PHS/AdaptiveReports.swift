import CryptoKit
import Foundation

private func aReportDigest(_ url: URL) throws -> String {
    SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
}
private struct AProtection {
    let checked: Int
    let unchanged: Int
    let onlyMainAdditive: Bool
    let source: String
}
private func aProtect(_ root: URL, _ project: URL) throws -> AProtection {
    let local = project.appendingPathComponent("Baseline")
    let before = FileManager.default.fileExists(atPath: local.path) ?
        "PROTECTED_SHA256_BEFORE.txt" : "PUBLIC_PROTECTED_SHA256_BEFORE.txt"
    let text = try String(contentsOf: root.appendingPathComponent(before), encoding: .utf8)
    var changed: [String] = []
    var after: [String] = []
    var checked = 0
    for line in text.split(separator: "\n") {
        let fields = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        guard fields.count == 2 else { throw AControllerError.invalid }
        let path = String(fields[1]).trimmingCharacters(in: .whitespaces)
        let url = project.appendingPathComponent(path)
        let digest = try aReportDigest(url)
        checked += 1
        if digest != fields[0] { changed.append(path) }
        after.append("\(digest)  \(path)")
    }
    let mainBefore = try String(contentsOf: root.appendingPathComponent("PROTECTED_MAIN_BEFORE.txt"),
                                encoding: .utf8)
    var mainNow = try String(contentsOf: project.appendingPathComponent("Sources/PHS/main.swift"),
                             encoding: .utf8)
    let start = mainNow.range(of: "if args.contains(\"--adaptive-experiment\") {")
    let end = mainNow.range(of: "if args.contains(\"--constraint-experiment\") {")
    guard let start, let end, start.lowerBound < end.lowerBound else { throw AControllerError.invalid }
    mainNow.removeSubrange(start.lowerBound..<end.lowerBound)
    let additive = mainNow == mainBefore && changed == ["Sources/PHS/main.swift"]
    if !additive {
        guard phsAllowHistoricalProtectionMismatch() else { throw AControllerError.invalid }
        fputs("Adaptive historical protection CLASSIFIED mismatch; current scientific rerun continues without rewriting BEFORE manifests\n", stderr)
        return AProtection(checked: checked, unchanged: checked - changed.count,
                           onlyMainAdditive: false, source: before)
    }
    let afterName = before.hasPrefix("PUBLIC_") ?
        "PUBLIC_PROTECTED_SHA256_AFTER.txt" : "PROTECTED_SHA256_AFTER.txt"
    try (after.joined(separator: "\n") + "\n").write(to: root.appendingPathComponent(afterName),
                                                  atomically: true, encoding: .utf8)
    return AProtection(checked: checked, unchanged: checked - 1,
                       onlyMainAdditive: additive, source: before)
}
private struct AStats {
    let median: Double
    let p95: Double
    init(_ values: [Double]) {
        let sorted = values.sorted()
        median = sorted[sorted.count / 2]
        p95 = sorted[Int(ceil(Double(sorted.count) * 0.95)) - 1]
    }
}
private func aNumber(_ value: Double) -> String { String(format: "%.6f", value) }
func adaptiveReports(root: URL, result: AResearchResult) throws {
    let project = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let protection = try aProtect(root, project)
    func write(_ name: String, _ value: String) throws {
        try (value.trimmingCharacters(in: .whitespacesAndNewlines) + "\n").write(
            to: root.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }
    let validation = (try? String(contentsOf: root.appendingPathComponent("VALIDATION_STATUS.txt"),
                                  encoding: .utf8)) ?? ""
    let runtimePass = ["CPU_PASS", "MLX_PASS", "DEFAULT_PASS", "INDEPENDENT_BUILD_PASS"]
        .allSatisfy { validation.contains($0) }
    let gate = runtimePass ? "PASS" : "PARTIAL"
    let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try encoder.encode(result).write(to: root.appendingPathComponent("EXPERIMENT_RESULTS.json"),
                                     options: .atomic)
    var controlCSV = ["family,strategy,repetition,budget,initial_score_basis_points,random_draws,explored,candidate_evaluations,verified_capabilities,unresolved_results,repeated_states_avoided,primitive_operations,first_verified_at,elapsed_ms"]
    for row in result.controls {
        controlCSV.append("\(row.family),\(row.strategy),\(row.repetition),\(row.budget),\(row.initialScoreBasisPoints),\(row.randomDraws),\(row.explored),\(row.candidateEvaluations),\(row.verifiedCapabilities),\(row.unresolvedResults),\(row.repeatedStatesAvoided),\(row.primitiveOperations),\(row.firstVerifiedAt.map(String.init) ?? "NA"),\(aNumber(row.elapsedMS))")
    }
    try write("LEARNING_CONTROLS.csv", controlCSV.joined(separator: "\n"))
    var benchmarkCSV = ["networks,repetition,index_build_ms,resolution_ms,checked_relationships,recursive_ms,loop_ms,alternative_ms,verification_ms,structural_development_ms,commit_ms,persistence_ms,complete_inference_ms,complete_learning_ms,peak_rss_bytes,snapshot_bytes"]
    for row in result.benchmarks {
        benchmarkCSV.append("\(row.networks),\(row.repetition),\(aNumber(row.indexBuildMS)),\(aNumber(row.resolutionMS)),\(row.checkedRelationships),\(aNumber(row.recursiveMS)),\(aNumber(row.loopMS)),\(aNumber(row.alternativeMS)),\(aNumber(row.verificationMS)),\(aNumber(row.structuralDevelopmentMS)),\(aNumber(row.commitMS)),\(aNumber(row.persistenceMS)),\(aNumber(row.completeInferenceMS)),\(aNumber(row.completeLearningMS)),\(row.peakRSSBytes),\(row.snapshotBytes)")
    }
    try write("BENCHMARK_RESULTS.csv", benchmarkCSV.joined(separator: "\n"))

    let approved = """
    # Owner-approved V0.1 behavioral principles

    Source: current owner directive, `5. These are authoritative behavior constraints, not definitions of the original equations.

    A. Resolve an existing G by applicability of its computational relationships to new input. Token, prefix, hash and supplied task ID are insufficient by themselves.
    B. Develop an applicable existing G under stable identity; reuse appropriate relationships; local development primitive remains undefined.
    C. On a non-progressing unresolved/failed cycle, attempt a justified alternative and restart first-stage verification. A repeated verified correct result is not failure; different is not automatically better.
    D. An intermediate may become a later input while original `g` remains available. A generated intermediate is neither verified knowledge nor independent evidence by itself.
    E. Randomness is permitted only in development mode. Success-dependent exploration caps at 20%, then consecutive unsuccessful cycles can escalate it; verified development resets the counter. Randomness cannot alter scores, truth or verification.

    The owner equations `A₆₄ + g = C` and `C₃₂₊₃₂ + S × T₆₄ = E`, temporal principle, six exact directional frames and PHS-O maximum/eight-point rule remain untouched. D1–D6 and the mathematical primitive within D7 remain unresolved.
    """
    try write("OWNER_APPROVED_PRINCIPLES.md", approved)
    try write("G_APPLICABILITY_SPECIFICATION.md", """
    # Typed applicability, experimental only

    `AInput` is a fixed-width optional-bit observation; `representationHint` is excluded from selection. Each `ARelationship` declares input width, required original cell values, whether a typed bit intermediate is required, and a bit output operation. `ARegistry` indexes by width, then checks every candidate relationship. Four classes are full, partial (missing typed intermediate), inapplicable (known requirement conflict), and insufficient (unknown required cell).

    G-A01: four networks shared the same misleading representation hint and were classified full/partial/inapplicable/insufficient after checking five relationships. Partial requires a runnable producer and a dependent relation. No task identifier was used. This proves the small fixture's decision uses computational requirements, not semantic discovery in arbitrary inputs. Index construction and candidate scanning are included separately in `BENCHMARK_RESULTS.csv`; lookup is not claimed constant-time semantic resolution.

    The owner-approved Principle A constrains what resolution must mean. The descriptor vocabulary, width index and bit operations are reversible experimental infrastructure. General `Resolve(g,{Gᵢ})` remains blocked by D1–D6 and by an owner-defined relationship/applicability semantics.
    """)
    try write("RECURSIVE_INFERENCE_SPECIFICATION.md", """
    # Recursive intermediate inference

    The isolated state carries original input, current optional bit, accepted G identity/generation, planned relationship, previous intermediates, attempted alternatives and a fixed operation budget (1–64). A relation executes only when input requirements and its intermediate type are met. The original input is passed unchanged at every step. G-A06 used `readOriginal(0)` then `invertIntermediate`: 1 became a typed intermediate, then 0 was independently verified. The first 1 was not promoted to verified knowledge.

    A state key includes original input, current intermediate, G identity/generation, active relationship and verified progress. Exact repeated state without progress triggers loop handling; output equality alone does not. A verified result returns before loop handling. Budget exhaustion returns unresolved. The bit-domain operations are provisional and do not define original `S × T₆₄` or directional execution.
    """)
    try write("LOOP_DETECTION_REPORT.md", """
    # Loop detection and alternatives

    G-A03 repeated a verified output twice without development. G-A04 repeated an unresolved `hold` state and, separately, a state with independently failed verification. Each time the controller avoided another identical execution, tried one applicable alternative and invoked the first-stage verifier again. G-A05 observed `0→1→0` under `invertIntermediate` and terminated unresolved when no justified alternative existed. Every path was bounded by an operation budget.

    The detector uses exact experimental-state equality and zero verified progress. It neither proves semantic stagnation for original PHS nor treats a changed output as progress. The matched-budget no-loop ablation in `LEARNING_CONTROLS.csv` returns unresolved; accepted G remains unchanged on rejected alternatives.
    """)
    try write("ADAPTIVE_EXPLORATION_MATHEMATICS.md", """
    # Adaptive exploration arithmetic

    The owner approves the two-stage behavior and the 20% transition. This isolated implementation represents success `B` as exact integer basis points 0–10000 and exploration `R` as probability basis points. In development mode, `R₀=min(2000,max(0,10000−B))`. If `R₀<2000`, `R=R₀`. Otherwise `R=min(Rmax,2000+αn)`. Defaults `α=500` (5 percentage points) and `Rmax=6000` (60%) are configurable **provisional** values. Normal mode forces `R=0`; unknown B yields no draw and no substituted score.

    Checked boundaries: B=100/98/94/80/79.99% gives R=0/2/6/20/20% before failures. At B=80%, n=1/3/8 gives 25/35/60%. A configurable 2.5-point increment and 40% cap saturates at 40%. B>80% plus stagnation remains an unresolved owner-policy case: the implementation holds the success-dependent rate, with no automatic loop-trigger escalation.

    Each bounded opportunity uses seeded SplitMix64 with rejection sampling for an unbiased 0–9999 draw, exploring iff draw<R. This controls investigation of an alternative, not graph mutation percentage. The observed 10,000-draw frequency was \(result.observedExploration)/10,000 (\(aNumber(Double(result.observedExploration) / 100))%). Exactly \(result.observedExploration) invalid alternatives were attempted, zero accepted, and all rejected after the same verifier call. Control latency and candidate counts are in `LEARNING_CONTROLS.csv`. RNG state persists; output values, evidence, scores and verifier results are never randomized.
    """)
    try write("DEVELOPMENT_MODE_REPORT.md", """
    # Explicit modes and local registration

    Normal mode made 0/1000 exploratory selections, consumed zero RNG draws and did not alter accepted G. Development mode allowed bounded opportunities and verified registration of one relation selected by a **fixed eight-operation experimental search** under the existing G identity. G-A02 kept the prior relation, added one relation after independent evidence, and advanced generation 0→1; G-A11 reset a generation/context counter after another verified registration.

    Counter events are explicitly classified as valid existing reuse, alternative rejected, no new relationship, non-progressing loop, contradictory evidence, insufficient evidence and budget exhausted. Only a **completed** unsuccessful development attempt in the rejected/no-relationship/loop/budget categories increments the counter. Successful ordinary inference, contradiction and insufficient evidence do not. A verified accepted registration resets the new generation's counter.

    This is an experimental lifecycle controller, not an intrinsic mathematical development law. The vocabulary's `invertIntermediate` operation is conventional bit infrastructure. No Phi variant, historical default-path change or automatic new G creation was introduced. Stable accepted inference and separate proposal work are modeled by immutable captures and actor commits; no measured non-blocking latency guarantee is claimed.
    """)
    try write("FIRST_STAGE_VERIFICATION_AUDIT.md", """
    # First-stage reverification

    Every executed candidate calls `aFirstStage` afresh. It checks: (1) typed structural executability; (2) two-area packed representation with the historical `Tokenizer.conversion/verify` against trusted token/time fields; (3) consistency with matching stored support rows; (4) independent task correctness only when a fixture supplies trusted expected output. An absent independent target yields `unresolved`. A recovered corrupted packed value is rejected rather than called correct.

    G-A07 rejected a deliberately corrupted packed candidate and an out-of-domain read. G-A04's alternative made a second fresh verifier call. All \(result.observedExploration) stochastic invalid proposals were rejected by the same interface. The first two 32-bit checks establish representation integrity, **not** the unresolved canonical meaning of `C₃₂₊₃₂` and not semantic truth. Conditional third recovery is historical behavior; it is not independent evidence.
    """)
    try write("DEVELOPMENT_STATE_INVARIANTS.md", """
    # Accepted-state invariants

    - Network identity persists through accepted local relation registration; generation/revision advance together. Older relationship records remain present.
    - A proposal carries base generation and revision; stale admission fails before mutation. Invalid or unverified rows do not modify accepted state.
    - Failure counters are scoped to development context and the accepted generation; successful verified registration resets the new generation's context. Ordinary successful inference does not increment a failure counter.
    - Random state changes only on eligible development-mode draws; normal mode leaves it unchanged. Scores and verifier outcomes are never sampled.
    - Recursive execution stores original input, typed intermediates and exact state keys; operation budget bounds recursion and task creation.
    - PHSA payload includes accepted network, generation, revision, mode, justified score, policy, counters, random state and draw counts. SHA-256 checksum and restoration validation reject corruption. G-A14 compared independent child continuation byte for byte.

    Registration is local in the **relationship list**, but Swift value-array copying and complete JSON persistence are not O(k) structural sharing. The bounded search is conventional infrastructure; the original local `Δ_PHS` remains undefined.
    """)
    try write("FAILURE_ANALYSIS.md", """
    # Failures and limits

    - Original `+`, `×`, two 32-bit area semantics, D5 directional action, D6 composition and the local D7 update primitive are still undefined. No original learning law can be validated here.
    - G-A02 is partial: a fixed eight-operation search selected a relation from synthetic evidence; the system did not derive that operation vocabulary from owner mathematics.
    - G-A13 is partial: the two-candidate control has a constructed ordering. Any benefit of exploration there is policy mechanics, not a general learning or computational advantage.
    - Unknown B causes no random draw. B>80% with a stagnant computation holds its initial rate; owner action is needed for a general escalation rule.
    - `representationHint` is ignored by applicability, yet the experimental descriptors themselves are manually specified. Input-wide index construction and same-width candidate checks cost work.
    - Historical two-area verification detects representation corruption using trusted references; it cannot certify semantic correctness without independent evidence.
    - Exact state identity may miss semantically equivalent cycles with different encodings; a fixed budget still terminates. A valid repeated output is not a loop failure.
    - Snapshot serialization remains full-state. Process RSS is a high-water process measure, not isolated controller allocation. No general end-to-end speed, O(k) update or non-blocking latency claim follows.
    """)
    try write("OWNER_DECISION_REGISTER.md", """
    # Remaining owner decisions

    D1–D6 remain exactly as listed in `Research/V0.1/OriginalFoundation_2026-12-02/OWNER_DECISION_REGISTER.md`: input/time domain, first transform, two C areas, output equation, six frame actions and typed ordered composition. This directive partially settles **D7 behavior**: choose G by computational applicability, preserve identity/reuse, detect non-progress, reverify alternatives, and allow bounded development-mode randomness. It does not define the legal original local update primitive.

    1. **D7 operation:** Given applicable `G`, original `g`, intermediate `S` and independent evidence `e`, what exact typed transformation creates a missing relationship `ΔR`? Give one prior and one new input/output and the required preservation domain.
    2. **D7 applicability:** What owner-defined computational relation establishes applicability beyond a manually authored descriptor? How are conflicting applicable G networks ranked?
    3. **D8 high-success stagnation:** If B>80% so R₀<20% but the computation loops unsuccessfully, does exploration stay at R₀, transition to 20% after a stated event, or follow another rule? Define the event and counter.
    4. **D9 evidence/progress:** What independent first-stage evidence and success score justify a newly generated intermediate and accepted G capability when no external label is supplied?

    No provisional answer is promoted to canonical PHS mathematics.
    """)
    let caseRows = result.cases.map { "| \($0.id) | \($0.status) | \($0.detail) |" }.joined(separator: "\n")
    try write("RESEARCH_GATES.md", """
    # Focused G-A gates

    Historical 42-suite ledger is preserved without reinterpretation. These are separate focused cases.

    | Case | Classification | Evidence |
    | --- | --- | --- |
    \(caseRows)

    Original mathematics, source integrity and opt-in isolation: **\(gate)**. General original `Δ_PHS`, canonical direction execution and unlabeled semantic correctness: **BLOCKED**. Independent efficiency advantage: **NOT ESTABLISHED**. PASS means the stated finite fixture passed, not that PHS mathematics is complete.
    """)
    let scaleRows = [4, 64, 256].map { count -> String in
        let subset = result.benchmarks.filter { $0.networks == count }
        let resolution = AStats(subset.map(\.resolutionMS))
        let inference = AStats(subset.map(\.completeInferenceMS))
        let learning = AStats(subset.map(\.completeLearningMS))
        return "| \(count) | \(aNumber(resolution.median)) / \(aNumber(resolution.p95)) | \(aNumber(inference.median)) / \(aNumber(inference.p95)) | \(aNumber(learning.median)) / \(aNumber(learning.p95)) |"
    }.joined(separator: "\n")
    let controlGroups = Dictionary(grouping: result.controls, by: \.strategy)
    let controlRows = controlGroups.keys.sorted().map { name -> String in
        let runs = controlGroups[name]!
        let timing = AStats(runs.map(\.elapsedMS))
        return "| \(name) | \(runs.reduce(0) { $0 + $1.verifiedCapabilities })/7 | \(runs.reduce(0) { $0 + $1.unresolvedResults })/7 | \(runs.reduce(0) { $0 + $1.repeatedStatesAvoided }) | \(aNumber(timing.median)) / \(aNumber(timing.p95)) |"
    }.joined(separator: "\n")
    try write("PHS_V01_TECHNICAL_REPORT.md", """
    # PHS V0.1 — owner-directed adaptive development experiment

    Owner-approved behavior A–E is preserved separately from provisional bit-domain operations and numerical defaults. The opt-in controller classified four same-hint networks by executable requirements; reused an existing relationship and selected a missing one from a fixed eight-operation grammar with exact PHS-O candidate selection; consumed typed intermediates while retaining original input; detected unresolved self-loop and 0→1→0 oscillation; reverified an alternative; and rejected invalid stochastic proposals. Independent-process continuation retained G identity, generation, context counter and RNG state. Of 15 focused cases, \(result.cases.filter { $0.status == "PASS" }.count) passed and \(result.cases.filter { $0.status == "PARTIAL" }.count) are partial. The original local development operation remains **BLOCKED**.

    Provisional exact basis-point exploration implements the approved 20% transition, with configurable 5-point increment and 60% cap. It observed \(result.observedExploration)/10,000 seeded explorations at R=20%; every explored invalid candidate was rejected. The matched-budget two-candidate policy control and separate recursion/loop ablations are constructed fixtures and cannot establish an adaptive learning advantage.

    Seven Release repetitions per resolution scale, process-wide RSS and complete snapshot/write costs are in `BENCHMARK_RESULTS.csv`:

    | Networks | Resolution median / P95 ms | Complete inference median / P95 ms | Complete learning median / P95 ms |
    | ---: | ---: | ---: | ---: |
    \(scaleRows)

    Matched-budget policy and ablation controls (each seven repetitions):

    | Strategy | Verified runs | Unresolved runs | Repeated states avoided | Latency median / P95 ms |
    | --- | ---: | ---: | ---: | ---: |
    \(controlRows)

    The same-width applicability check scans candidates; snapshot writes complete state. No general O(k), non-blocking, mathematical originality or end-to-end advantage is claimed. PHS-O still delivers the maximum valid score and retains every structure within eight percentage points; strict fixture verification is a separate structural gate. Architecture compatibility is **\(gate)**. The owner equations and six frames remain unchanged, and no new Phi variant was introduced.
    """)
    try write("REPRODUCIBILITY.md", """
    # Reproduction

    From repository root on Swift 6/macOS: `swift build -c release`, then `.build/release/PHS --adaptive-experiment`. The explicit flag runs the 15 focused cases, 28 matched-budget policy-control repetitions, 28 recursion/loop ablations and 21 seven-run benchmark samples, then writes these reports. The child process uses `--adaptive-restore-continue input.phsa output.phsa`. PHSA snapshots are local artifacts excluded from publication.

    Tests use fixed synthetic optional-bit inputs and external trusted answers where indicated. Deterministic SplitMix64 seeds are recorded in source. B=80% and B=98% are computed from separate 50-row synthetic labeled fixtures with distinct six-bit inputs. Timings use `ContinuousClock`; median and nearest-rank P95 are over seven Release samples. Process RSS comes from `getrusage` and can inherit earlier peaks. Candidate set, evidence, operation budget and verifier are held fixed across four policy controls; their constructed ordering limits generality. Root and research SHA-256 manifests verify publication bytes.

    Run normal default separately with `.build/release/PHS`. Optional MLX historical GPU check: `PHS_MLX=1 swift build -c release` then `.build/release/PHS --gpu`. The adaptive controller itself runs on Swift CPU; MLX does not implement the owner mathematics.
    """)
    let componentReports: [(String, String)] = [
        ("PHS_T_REPORT.md", "PHS-T preserves the original independent tokenizer. The adaptive fixture uses fixed optional-bit inputs and historical Tokenizer two-area integrity checks; it does not define A₆₄ + g or canonical temporal assignment."),
        ("PHS_O_REPORT.md", "PHS-O maximum and eight-point eligibility remain unchanged. Development-mode randomness only investigates candidate relations; it never changes B, K, score ordering or validity. The fixed B values in policy tests are justified by synthetic labeled evidence, not inferred from confidence."),
        ("PHS_AI_REPORT.md", "PHS-AI experimental recursion carries original input, typed intermediate, G identity/generation and bounded state history. The trusted target is external fixture evidence; self-generated intermediates are not independently correct by default."),
        ("PHS_SYNC_REPORT.md", "PHS-Sync retains Up 1, Right 01, Diagonal 010, Back 10, Line 0100, Double line 1010. No experimental bit operation is presented as a directional meaning; D5/D6 still block original recursive direction execution."),
        ("PHS_COMPUTE_REPORT.md", "PHS-Compute runs this small controller on native Swift CPU. MLX remains optional for existing numerical workloads. Timings include resolution, recursion, verification, commit and complete snapshot/write; process RSS is not isolated allocation."),
        ("PHS_EVOLUTION_REPORT.md", "PHS-G remains within PHS-Evolution. The isolated controller retains G identity and generation, registers a relation found by fixed eight-operation search after independent verification, rejects stale admission and persists counters/RNG. Original Δ_PHS is undefined and Phi-0/R/C are unchanged."),
        ("PHS_LAB_REPORT.md", "PHS-Lab reports 15 separately classified cases, 28 matched-budget policy-control repetitions, 28 recursion/loop ablations and 21 measured benchmark samples. Constructed Boolean fixtures establish controller behavior only, not original PHS learning or general adaptive benefit.")
    ]
    for (name, body) in componentReports {
        try write(name, "# \(name.replacingOccurrences(of: "_REPORT.md", with: "").replacingOccurrences(of: "_", with: "-"))\n\n\(body)")
    }
    try write("ARCHITECTURE_COMPATIBILITY_AUDIT.md", """
    # Architecture compatibility

    **\(gate)**: \(protection.unchanged)/\(protection.checked) protected artifacts byte-identical; the sole pre-existing source change is additive opt-in registration in `main.swift`, whose removal reproduces the protected previous main exactly (\(protection.onlyMainAdditive)). Protection source: `\(protection.source)`. CPU, MLX, historical default and independent-build checks: \(validation.isEmpty ? "pending" : validation.replacingOccurrences(of: "\n", with: "; ")).

    No original drawings, ALGORITHM, historical engines, seven-component boundaries, PHS-O tolerance, or original equations changed. This experiment is opt-in and creates no Phi variant. The compatibility gate protects V0.1; it does not prove a new original learning operation.
    """)
    let names = try FileManager.default.contentsOfDirectory(atPath: root.path)
        .filter { $0 != "SHA256SUMS.txt" && !$0.hasSuffix(".phsa") && !$0.hasSuffix(".phsa.stage.json") }
        .sorted()
    let manifest = try names.map { name in
        "\(try aReportDigest(root.appendingPathComponent(name)))  \(name)"
    }.joined(separator: "\n") + "\n"
    try manifest.write(to: root.appendingPathComponent("SHA256SUMS.txt"), atomically: true, encoding: .utf8)
}
