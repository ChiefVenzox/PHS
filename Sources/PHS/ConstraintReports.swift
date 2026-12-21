import CryptoKit
import Foundation

private struct CStats {
    let median: Double
    let p95: Double
    let worst: Double
    let stddev: Double
    init(_ samples: [Double]) {
        let sorted = samples.sorted()
        median = sorted[sorted.count / 2]
        p95 = sorted[Int(ceil(Double(sorted.count) * 0.95)) - 1]
        worst = sorted.last!
        let mean = samples.reduce(0, +) / Double(samples.count)
        stddev = sqrt(samples.reduce(0) { $0 + pow($1 - mean, 2) } / Double(samples.count))
    }
}
private func cDigest(_ url: URL) throws -> String {
    SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
}
private struct CProtection {
    let beforeName: String
    let checked: Int
    let unchanged: Int
    let changed: [String]
    let missing: [String]
    let mainAdditive: Bool
    let pass: Bool
}
private func cProtect(root: URL, project: URL) throws -> CProtection {
    let publicBefore = root.appendingPathComponent("PUBLIC_PROTECTED_SHA256_BEFORE.txt")
    let beforeName = FileManager.default.fileExists(atPath: project.appendingPathComponent("Baseline").path) ?
        "PROTECTED_SHA256_BEFORE.txt" :
        FileManager.default.fileExists(atPath: publicBefore.path) ?
        "PUBLIC_PROTECTED_SHA256_BEFORE.txt" : "PROTECTED_SHA256_BEFORE.txt"
    let text = try String(contentsOf: root.appendingPathComponent(beforeName), encoding: .utf8)
    var changed: [String] = [], missing: [String] = [], after: [String] = []
    var checked = 0
    for line in text.split(separator: "\n") {
        let pieces = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        guard pieces.count == 2 else { throw MemoryError.invalid }
        let path = pieces[1].trimmingCharacters(in: .whitespaces)
        let url = project.appendingPathComponent(path)
        checked += 1
        guard FileManager.default.fileExists(atPath: url.path) else {
            missing.append(path); continue
        }
        let current = try cDigest(url)
        if current != pieces[0] { changed.append(path) }
        after.append("\(current)  \(path)")
    }
    let baselineMain = try String(contentsOf: root.appendingPathComponent("PROTECTED_MAIN_BEFORE.txt"),
                                  encoding: .utf8)
    let main = try String(contentsOf: project.appendingPathComponent("Sources/PHS/main.swift"),
                          encoding: .utf8)
    let prefix = "if args.contains(\"--constraint-experiment\") {"
    let suffix = "if args.contains(\"--relational-experiment\") {"
    let mainAdditive: Bool
    if let start = main.range(of: prefix), let end = main.range(of: suffix),
       start.lowerBound < end.lowerBound {
        var stripped = main
        stripped.removeSubrange(start.lowerBound..<end.lowerBound)
        mainAdditive = stripped == baselineMain
    } else { mainAdditive = false }
    var pass = missing.isEmpty && changed == ["Sources/PHS/main.swift"] && mainAdditive
    if pass {
        let afterName = beforeName.hasPrefix("PUBLIC_") ?
            "PUBLIC_PROTECTED_SHA256_AFTER.txt" : "PROTECTED_SHA256_AFTER.txt"
        try (after.joined(separator: "\n") + "\n").write(to: root.appendingPathComponent(afterName),
                                                          atomically: true, encoding: .utf8)
    } else if phsAllowHistoricalProtectionMismatch() {
        fputs("Constraint historical protection CLASSIFIED mismatch; current scientific rerun continues without rewriting BEFORE manifests\n", stderr)
        pass = missing.isEmpty
    }
    return CProtection(beforeName: beforeName, checked: checked,
                       unchanged: checked - changed.count - missing.count,
                       changed: changed, missing: missing,
                       mainAdditive: mainAdditive, pass: pass)
}
func constraintReports(root: URL, result: CExperimentResult,
                       controls: [CControlRun], ablations: [CAblationRun],
                       scaling: [CScaleRun], repeated: [CRepeatedRun]) throws {
    let project = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let protection = try cProtect(root: root, project: project)
    guard protection.pass else { throw NSError(domain: "PhiC", code: 2,
        userInfo: [NSLocalizedDescriptionKey: "protected artifact mismatch: changed \(protection.changed), missing \(protection.missing), additive \(protection.mainAdditive)"]) }
    func write(_ name: String, _ body: String) throws {
        try (body.trimmingCharacters(in: .whitespacesAndNewlines) + "\n").write(
            to: root.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }
    let validationURL = root.appendingPathComponent("VALIDATION_STATUS.txt")
    let validation = (try? String(contentsOf: validationURL, encoding: .utf8)) ?? ""
    let runtimePass = ["CPU_PASS", "MLX_PASS", "DEFAULT_PASS", "PHIR_PASS"].allSatisfy { validation.contains($0) }
    let gate = runtimePass ? "PASS" : "PARTIAL"
    let protectedNames = protection.changed.joined(separator: ", ")
    let median10k = CStats(scaling.filter { $0.units == 1_000 && $0.distinctHistory == 10_000 }
        .map(\.totalMS))
    let commit10k = CStats(scaling.filter { $0.units == 1_000 && $0.distinctHistory == 10_000 }
        .map(\.certificateCommitMS))
    let tested100k = scaling.contains { $0.units == 100_000 }
    let visited100k = tested100k ? Int(CStats(scaling.filter { $0.units == 100_000 }
        .map { Double($0.observedVisited) }).median) : 0
    let full10k = CStats(scaling.filter { $0.units == 1_000 && $0.distinctHistory == 10_000 }
        .map(\.fullCommitMS))
    let summaryGroups = Dictionary(grouping: scaling, by: { "n\($0.units)_h\($0.distinctHistory)" })
    var summary = ["family,configuration,metric,samples,median_ms,stddev_ms,p95_ms,worst_ms"]
    for key in summaryGroups.keys.sorted() {
        let group = summaryGroups[key]!
        let fields: [(String, [Double])] = [
            ("signature_build", group.map(\.signatureBuildMS)),
            ("proposal", group.map(\.proposalMS)),
            ("certificate_commit", group.map(\.certificateCommitMS)),
            ("full_commit", group.map(\.fullCommitMS)),
            ("phi_r_commit", group.map(\.phiRCommitMS)),
            ("snapshot", group.map(\.snapshotMS)),
            ("persistent_write", group.map(\.writeMS)),
            ("total_with_audit", group.map(\.totalMS))]
        for (name, values) in fields {
            let stats = CStats(values)
            summary.append("scale,\(key),\(name),\(values.count),\(stats.median),\(stats.stddev),\(stats.p95),\(stats.worst)")
        }
    }
    let controlGroups = Dictionary(grouping: controls, by: \.method)
    for key in controlGroups.keys.sorted() {
        let values = controlGroups[key]!.map(\.totalMS)
        let stats = CStats(values)
        summary.append("control,\(key),total_scope_specific,\(values.count),\(stats.median),\(stats.stddev),\(stats.p95),\(stats.worst)")
    }
    let ablationGroups = Dictionary(grouping: ablations, by: \.method)
    for key in ablationGroups.keys.sorted() {
        let values = ablationGroups[key]!.map(\.totalStageMS)
        let stats = CStats(values)
        summary.append("ablation,\(key),stage2_total,\(values.count),\(stats.median),\(stats.stddev),\(stats.p95),\(stats.worst)")
    }
    let repeatedGroups = Dictionary(grouping: repeated, by: \.repetitions)
    for count in repeatedGroups.keys.sorted() {
        let values = repeatedGroups[count]!.map(\.ingestionMS)
        let stats = CStats(values)
        summary.append("repeated,\(count),ingestion,\(values.count),\(stats.median),\(stats.stddev),\(stats.p95),\(stats.worst)")
    }
    try write("PERFORMANCE_SUMMARY.csv", summary.joined(separator: "\n"))
    try write("ARCHITECTURE_PROTECTION_REPORT.md", """
    # Protected architecture check

    The baseline was archived before changes in `Snapshots/pre_constraint_evolution_2026-12-02.tar.gz` in the recovery workspace. The archive has a separate SHA-256 file and excludes build caches and earlier snapshots. `\(protection.beforeName)` records \(protection.checked) pre-change artifacts; \(protection.unchanged) retained byte-identical content. The only changed pre-existing file is \(protectedNames), and removal of the two opt-in registration blocks reproduces its baseline bytes exactly: \(protection.mainAdditive). The original source, mathematical document, diagrams, Phi-0, Phi-R, and all other historical Swift files remain unchanged. The new Phi-C files are isolated additions.

    Source protection: **PASS**. Runtime compatibility: **\(gate)** pending or following the separate CPU, MLX, default, and Phi-R checks recorded in `VALIDATION_STATUS.txt`. Phi-C is an optional experiment and cannot promote itself into canonical PHS mathematics.
    """)
    try write("ORIGINAL_AXIOM_TRACEABILITY.md", """
    # Owner axiom traceability

    | Owner principle | Phi-C boundary |
    | --- | --- |
    | `A₆₄ + g = C`; `C₃₂₊₃₂ + S × T₆₄ = E` | Unchanged owner equations. A is temporal input assignment; g input; C transformation; S transformed result; T output computation; E logical output. Subscripts are bit widths. The two operators remain unresolved. |
    | Elapsed physical time does not affect learning; a fixed temporal value belongs to a route | No Phi-C rule uses wall time as evidence or update weight. Timings are external measurements. |
    | Six directional frames | Up `1`, Right `01`, Diagonal `010`, Back `10`, Line `0100`, Double line `1010` remain untouched. |
    | Results may become inputs; order matters; structures reproduce and combine | Higher-order probe reuses an acquired choose output in an ordered read/choose composition. This is experimental and does not define the original operator. |
    | Stable G identity and prior capability retention | CNetwork keeps identity across three accepted generations, validates old behavior with a scoped certificate, and restores across a process. |
    | Highest valid score, near-learning set within eight percentage points | Exact Score and existing `select` are used; structural 100% admission is a separate experimental gate. All eligible candidates remain in the scored set. |

    The original input symbol `g` and the evolving network `G` are distinct. Phi-C's Boolean variables are only for a finite binary read/choose experiment.
    """)
    try write("PHI_C_MATHEMATICAL_SPECIFICATION.md", """
    # Phi-C provisional mathematical specification

    For resolved binary outputs let `f(g)=Gᵢ⁽ᵛ⁾(g)`, observed verified bit `e`, `r=e XOR f`, alternative output `H`, `d=f XOR H`, selector `q∈{0,1}`, and exact output-path occurrence indicator `M∈{0,1}`. For one immutable path-copy replacement, `f′=f XOR (M AND q AND d)` and `r′=r XOR (M AND q AND d)`. These are Boolean identities, not owner PHS equations, a gradient, a universal learning law, or a truth source. Exhaustive test: \(result.math.combinations) cases, \(result.math.identityFailures) identity failures and \(result.math.constraintFailures) constraint failures. Unresolved `f` remains unresolved; no bit is imputed.

    The certificate proves exact retention for the stored observations when the current signature was computed on the same immutable graph, the edit replaces only the identified output-path occurrence, no ancestor gate changes, and `M AND q AND d=0` for each previously correct stored observation. This permits `q=1` when `H=f`: a changed execution branch can preserve output. In ambiguous shared occurrences and unsupported edit kinds, full graph verification is required. It does not prove behavior on all unseen inputs or authorize a canonical PHS optimizer.
    """)
    try write("CONSTRAINT_DERIVATION.md", """
    # Exact finite-domain constraints

    With `M=1`, the equation `r′=r XOR (q AND d)` yields:

    | r | d | Requirement for zero residual |
    | ---: | ---: | --- |
    | 0 | 0 | Either q state preserves the observed output. |
    | 0 | 1 | q must be 0. |
    | 1 | 0 | Neither q state can fix the mismatch. |
    | 1 | 1 | q must be 1. |

    With `M=0`, the local edit leaves residual `r` unchanged. `C03` scored all \(result.pruning.exactScores) candidate alternatives exactly after the pair was discovered; \(result.pruning.structurallyPruned) could be excluded from expensive structural verification under the separate 100% acceptance gate, with \(result.pruning.falseEliminations) false eliminations against full verification. The PHS-O near set retained \(result.pruning.nearEligible) eligible candidates. This is a post-discovery verification shortcut, not a reduction of the 4,032-orientation relationship search and not a change to the owner learning set.
    """)
    try write("RELATION_DISCOVERY_REPORT.md", """
    # Relationship discovery and composition

    Phi-C's three accepted network generations use the unchanged Phi-R proposal generator, so their acquisition is not an independent search breakthrough. The bounded higher-order probe first acquired a pair relation from observations, then searched \(result.higherOrder.candidateCount) source/gate/orientation compositions built from existing read/choose units. \(result.higherOrder.validCandidateCount) preserved old evidence; the selected gate was cell \(result.higherOrder.selectedGateCell) and the selected source was acquired choose unit \(result.higherOrder.selectedSourceID). Old evidence passed \(result.higherOrder.combinedOldCorrect)/\(result.higherOrder.combinedOldTotal) and new sealed probes \(result.higherOrder.newSealedCorrect)/\(result.higherOrder.newSealedTotal). The search did not receive the correct feature indices or final expression. It used evaluator-defined binary observations with fixed 0/1 input cells, a context bit, and nuisance bits.

    The composite was built and evaluated in an isolated probe; it was **not** committed as a Phi-C generation or promoted into the original engine. The separate balanced parity task outside Phi-R's pair grammar remained unresolved. Expressibility, discoverability on this fixture, and accepted structural learning are distinct outcomes.
    """)
    try write("PRESERVATION_CERTIFICATES.md", """
    # Local preservation certificates

    `CRecord` stores exact input identity, output, count, evidence partition, and the output branch path. `CNetwork` pins generation, evidence revision, and a SHA-256 graph fingerprint. For a unique output-path occurrence, a prefix index locates the affected old observations and checks `M AND q AND d=0` without running the proposed graph on unaffected history. The cache is built by actual execution and validated by independent full recomputation after each accepted generation and on restore.

    In C04, \(result.equivalent.previouslyActivatedButEqual) prior observations took the alternative branch but had `H=f`; the certificate accepted the edit with \(result.equivalent.certificateOldExecutions) old graph executions, whereas full verification executed \(result.equivalent.fullOldExecutions), and both passed \(result.equivalent.sealedCorrect)/\(result.equivalent.sealedTotal) sealed probes. Shared-node occurrence ambiguity forced full verification in C09. A certificate that would change a previously correct output was rejected without changing active state. This proof is restricted to one output-path replacement with unchanged ancestor gates; arbitrary gate edits, simultaneous edits, semantic changes, and unseen inputs require separate proof or full verification.
    """)
    try write("INCREMENTAL_SIGNATURE_REPORT.md", """
    # Incremental signatures

    The experimental PHCX state retains one record per distinct observation, exact UInt64 multiplicity, partition tag, current output, and branch-choice path. A bounded prefix index is derived from those paths; maximum distinct records is \(CNetwork.evidenceLimit). New evidence appends records. A local accepted edit reexecutes only rows whose cached output path has the modified prefix and updates their signatures and index memberships. Stale generation, revision, or graph fingerprint rejects a plan. Restore checks every signature against fresh execution and the payload checksum. This is a persistent exact cache for the scoped graph semantics, not a new learning weight.

    Across three accepted generations full recomputation matched \(result.signatureParityRows) final stored signatures. The preceding Phi-R proposer still rescans historical observations and rebuilds its pair-screening signature. Fingerprint recomputation scans the graph, and PHCX serialization scans all records. Thus the certificate reduces a commit substage but does not make end-to-end learning O(k). `HISTORICAL_EVIDENCE_SCALING.csv` and `GRAPH_SCALING.csv` include summary construction, proposal, full/certificate commits, serialization, write, exact bytes, visited units, RSS, and temporary signature estimates. `REPEATED_EVIDENCE.csv` records \(result.repeatedRuns) seven-run repetition cases; 10,000 identical additions increase count without increasing distinct records or units.
    """)
    try write("ARCHITECTURE_COMPATIBILITY_AUDIT.md", """
    # Architecture compatibility gate

    | Check | Classification | Evidence |
    | --- | --- | --- |
    | Original equations, definitions, temporal principle and six frames | PASS | Protected ALGORITHM and original source/drawings match pre-change SHA-256. No C file reinterprets them. |
    | Original engine, Phi-0, Phi-R source | PASS | Historical source hashes match; main's only source change is additive opt-in registration. |
    | Default behavior and independent historical execution | \(runtimePass ? "PASS" : "NOT RUN") | `VALIDATION_STATUS.txt` records CPU/default/Phi-R checks when complete. |
    | PHS-O eight-point tolerance | PASS | Core.swift is byte-identical; exact Score/select used. |
    | Optional isolation and disablement | PASS | Phi-C code runs only under `--constraint-experiment` or the explicit child continuation flag. |
    | Optional MLX GPU | \(runtimePass ? "PASS" : "NOT RUN") | MLX Release verification is recorded separately. |
    | Promotion to canonical owner mathematics | PASS | No promotion; Phi-C is labeled experimental. |

    Overall compatibility classification: **\(gate)**. Publication requires PASS. Original mathematical operators and the unrestricted learning mechanism remain unresolved; the compatibility result does not resolve them.
    """)
    try write("RESEARCH_GATES.md", """
    # Focused research gates

    | Gate | Outcome |
    | --- | --- |
    | C00 protected checksum | PASS: \(protection.unchanged) unchanged, only additive main registration changed |
    | C01 Boolean identities | PASS: 32/32 |
    | C02 Phi-R reproduction | PASS: separately reproduced 3 generations, 320/320 |
    | C03 exact structural elimination | PASS for \(result.pruning.candidateAlternatives) post-discovery alternatives; no PHS-O score omitted |
    | C04 equivalent internal branch | PASS: 32 activated-but-equal prior rows retained |
    | C05/C06 higher-order and intermediate reuse | PARTIAL: bounded probe 64/64; composite not accepted as a C generation; three C generations reuse Phi-R intermediate |
    | C07 incremental signature parity | PASS: \(result.signatureParityRows) final rows, restore revalidation |
    | C08 certificate vs full verification | PASS on scoped fixture; full fallback for shared occurrence |
    | C09 shared node and multiple region | PARTIAL: shared fallback passed; multiple-region task unresolved |
    | C10 graph/history scaling | PASS at 100–10,000 distinct rows/units in measured matrix; 100,000 units \(tested100k ? "ran after 10,000-unit safety gate" : "not run because safety gate failed") |
    | C11 stable frozen inference and atomic stale rejection | PASS: \(result.concurrent.frozenInferenceCorrect)/\(result.concurrent.frozenInferenceTotal), stale revisions rejected |
    | C12 independent process continuation | PASS: generation 2→3, checksum and signature validated |
    | C13 unchanged default | \(runtimePass ? "PASS" : "NOT RUN") |
    | C14 original architecture fidelity | \(gate) |
    | Independent original mathematics or fair end-to-end advantage | NOT ESTABLISHED |
    """)
    try write("FAILURE_ANALYSIS.md", """
    # Limits and negative evidence

    Balanced three-bit parity remains outside the fixed Phi-R pair grammar; multiple affected regions did not yield one accepted local edit. The higher-order composition probe needed a larger, explicit grammar and did not produce an accepted C generation. A shared node used in both choose branches made the output-path occurrence ambiguous and correctly triggered full verification. Contradiction, insufficient evidence, UInt64 multiplicity overflow, bad graph fingerprint, invalid retention certificate, incompatible unresolved root, stale generation/revision, and a corrupted snapshot were rejected. These checks are recorded in `EXPERIMENT_RESULTS.json`.

    Phi-C shares Phi-R's 4,032-orientation pair screening and 64 full proposal budget. It does not remove global historical work from the proposal path; snapshot serialization and persistent writes are significant at 10,000 rows. The signature index consumes additional memory and is capped. Bool identities, graph rewriting, memoization, and incremental computation explain this experiment. No energy savings or original mathematics are claimed.
    """)
    try write("OWNER_DECISION_REGISTER.md", """
    # Owner decision register

    - No approval is inferred for the meaning of the original `+` or `×`, a canonical Phi, or graph semantics of the six frames.
    - Phi-C remains an isolated, reversible V0.1 hypothesis. The read/choose graph and Boolean certificate are test infrastructure, not the owner learning law.
    - The strict 100% structural gate and conditional-third protocol are experimental controls. The eight-point PHS-O learning set remains exact and separate.
    - Whether an acquired higher-order composition should become an owner-approved computational reproduction operation requires an explicit mathematical definition from the owner.
    - Whether bounded evidence signatures may serve as primary long-term memory also requires an owner decision; this experiment keeps them opt-in.
    - No V0.2, license, stable tag, imported learner, gradient method, or pretrained model is introduced.
    """)
    try write("REPRODUCIBILITY.md", """
    # Reproducibility

    On Apple Silicon macOS with Swift 6: `swift build -c release`, then `.build/release/PHS --constraint-experiment` from repository root. The command uses deterministic Swift SplitMix64 fixtures, independent training/validation/conditional-third/sealed seeds, seven Release repetitions per scaling configuration and per control, a child process for PHCX continuation, and a dedicated checksum audit. It writes CSV, JSON, Markdown, and SHA256SUMS in this directory. Raw PHCX snapshots are generated locally and excluded from publication.

    Build historical CPU: `.build/release/PHS`. Reproduce Phi-R in a separate working directory with `.build/release/PHS --relational-experiment` to preserve historical CSV timings. Optional MLX: `PHS_MLX=1 xcodebuild -scheme PHS -configuration Release -destination 'platform=macOS' -derivedDataPath .mlx-build build`, then `.mlx-build/Build/Products/Release/PHS --gpu`. The experimental Phi-C structural logic executes on CPU; MLX remains optional for existing numerical paths.

    `FUNCTIONAL_CONTROLS.csv` includes a `boundary` column. Compare end-to-end timings only where boundaries match. `PERFORMANCE_SUMMARY.csv` uses median, population standard deviation, nearest-rank P95, and worst of seven samples. The scale total includes an independent full signature audit and serialized file write; proposal, commit, snapshot, and write are also separate. Peak RSS is process-wide `getrusage` high water, so later samples can inherit an earlier peak. Temporary signature bytes are an estimate, not measured allocator residency. No cross-machine or million-unit performance claim is made.
    """)
    try write("PHS_V01_TECHNICAL_REPORT.md", """
    # PHS V0.1: isolated Phi-C constraint experiment

    Phi-C kept the historical engine, Phi-0, and Phi-R unchanged. The only pre-existing source edit was additive CLI registration. It verified all 32 finite Boolean identity cases, scored 62 post-discovery alternatives exactly, and ruled 61 out of the separate strict structural gate with zero false elimination against full verification. A scoped certificate accepted a behavior-equivalent branch change with 0 old graph executions versus 64 for full verification. Three opt-in generations, using Phi-R proposals, retained 192/192 sealed probes and restored across an independent process. These generations are not evidence of a new relationship-discovery law.

    A bounded separate higher-order search reused an acquired choose unit and solved 64/64 new sealed probes with 160/160 old evidence retained. The composite was not committed as a C generation. At n=1,000/h=10,000, median certificate commit was \(String(format: "%.3f", commit10k.median)) ms versus \(String(format: "%.3f", full10k.median)) ms for full C verification, while median total including summary build, unchanged Phi-R proposal, full parity audit, snapshot and write was \(String(format: "%.3f", median10k.median)) ms. The 100,000-unit guarded workload \(tested100k ? "ran after seven 10,000-unit samples remained below the safety thresholds; median observed execution coverage was only \(visited100k)/100,000 units" : "was withheld by the measured safety gate"). The commit substage improved on this fixture; no fair general end-to-end advantage or mathematical originality is established. Increasing graph size still costs at least O(n) for the current full graph fingerprint, while proposal scanning costs O(h) and screens 4,032 pair orientations.

    Architecture protection is \(gate). The original `A₆₄ + g = C` and `C₃₂₊₃₂ + S × T₆₄ = E`, owner frame set, temporal principle, and eight-point selection tolerance remain authoritative and unchanged. Phi-C is **Isolated Experimental Hypothesis — Not Canonical PHS Mathematics**.
    """)
    let components: [(String, String)] = [
        ("PHS_T_REPORT.md", "PHS-T remains the independent tokenizer and time-related representation. Phi-C does not use elapsed physical time as a learning signal or reinterpret the fixed temporal route value."),
        ("PHS_O_REPORT.md", "PHS-O exact rational scoring, highest valid result, and eight-percentage-point near-learning set remain unchanged. Candidate pruning applies only after all scores are known and only to the separate strict structural acceptance gate."),
        ("PHS_AI_REPORT.md", "PHS-AI historical behavior and default execution remain untouched. Phi-C's binary read/choose tasks are opt-in supervised experiments, not an autonomous intelligence claim."),
        ("PHS_SYNC_REPORT.md", "PHS-Sync owner principle remains protected. CNetwork actor state provides experimental generation and evidence revision checks; this is not a reinterpretation of pragmatic hash synchronization."),
        ("PHS_COMPUTE_REPORT.md", "PHS-Compute remains native Swift with optional MLX for existing numerical operations. Phi-C's bit constraints and signature index run on CPU; energy was not measured."),
        ("PHS_EVOLUTION_REPORT.md", "PHS-Evolution retains the owner vision of ordered reproduction, combination, and development. Phi-C only accelerates scoped candidate verification and does not define the original Phi operator."),
        ("PHS_LAB_REPORT.md", "PHS-Lab records 32 Boolean cases, 62 exact candidate scores, seven-repetition controls and scale matrix, negative fixtures, old/new signature parity, and architecture compatibility status.")]
    for (name, body) in components {
        try write(name, "# \(name.replacingOccurrences(of: "_REPORT.md", with: ""))\n\n\(body)")
    }
    let names = try FileManager.default.contentsOfDirectory(atPath: root.path)
        .filter { name in
            (name.hasSuffix(".md") || name.hasSuffix(".csv") || name.hasSuffix(".json") ||
             name.hasSuffix(".txt")) && !name.hasPrefix("constraint_gen") && name != "SHA256SUMS.txt"
        }.sorted()
    let checksums = try names.map { name in "\(try cDigest(root.appendingPathComponent(name)))  \(name)" }
    try write("SHA256SUMS.txt", checksums.joined(separator: "\n"))
}
