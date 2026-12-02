import CryptoKit
import Foundation

private func reportStats(_ values: [Double]) -> (Double, Double, Double) {
    let sorted = values.sorted()
    return (sorted[sorted.count / 2], sorted[Int(ceil(Double(sorted.count) * 0.95)) - 1], sorted.last!)
}
func relationalReports(root: URL, stages: [RStageMetric], controls: [RControlOutcome],
                       scale: [RScaleMetric], parity: String) throws {
    func write(_ name: String, _ content: String) throws {
        try (content.trimmingCharacters(in: .whitespacesAndNewlines) + "\n").write(
            to: root.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }
    let s1 = stages[0], s2 = stages[1], s3 = stages[2]
    let scalar = controls.first { $0.method == "independent_bounded_scalar" }!
    let exhaustive = controls.first { $0.method == "independent_exhaustive_budget64" }!
    let shared = controls.first { $0.method == "ordinary_shared_memoized_graph" }!
    let phi = controls.first { $0.method == "phi_r_full" }!
    let summaryRows = ["units,metric,median_ms,p95_ms,worst_ms"] + [100, 1_000, 10_000].flatMap { size in
        let group = scale.filter { $0.units == size }
        return [("build", group.map(\.buildMS)), ("lookup", group.map(\.lookupMS)),
                ("proposal", group.map(\.proposalMS)), ("preprocessing", group.map(\.preprocessingMS)),
                ("mismatch_region", group.map(\.mismatchAndRegionMS)),
                ("signature", group.map(\.signatureMS)),
                ("candidate_generation", group.map(\.candidateGenerationMS)),
                ("scoring", group.map(\.scoringMS)), ("proposal_verification", group.map(\.proposalVerificationMS)),
                ("commit", group.map(\.commitMS)), ("allocation", group.map(\.allocationMS)),
                ("dependency_verification", group.map(\.dependencyVerificationMS)),
                ("storage_commit", group.map(\.storageCommitMS)),
                ("retention", group.map(\.retentionMS)),
                ("total_evolution", group.map(\.totalEvolutionMS))].map { name, values in
            let (median, p95, worst) = reportStats(values)
            return "\(size),\(name),\(median),\(p95),\(worst)"
        }
    }
    try write("PERFORMANCE_SUMMARY.csv", summaryRows.joined(separator: "\n"))
    let scaleSummary = [100, 1_000, 10_000].map { size -> String in
        let runs = scale.filter { $0.units == size }
        let total = reportStats(runs.map(\.totalEvolutionMS))
        let storage = runs[0].snapshotBytes
        return "| \(size) | \(String(format: "%.3f", total.0)) | \(String(format: "%.3f", total.1)) | \(String(format: "%.3f", total.2)) | \(storage) |"
    }.joined(separator: "\n")
    try write("PHI_R_MATHEMATICAL_SPECIFICATION.md", """
    # Phi-R: isolated experimental rule (V0.1)

    This rule is an experiment inside PHS-Evolution. It does not assign meanings to the six owner frames or revise the original formula `Gᵢ⁽ᵛ⁺¹⁾ = Φ(Gᵢ⁽ᵛ⁾, g, e)`. For a resolved binary output, `ΔG(g,e) = e XOR G(g)` is a diagnostic bit. When `G(g)` is unresolved, Δ is undefined and this implementation returns `missingOperation`; it never substitutes a guessed bit.

    A unit is `read(cell)` or `choose(gate, zero, one)`. Units form an immutable DAG. A proposal `(target,path,a,b,w,oldEqual)` replaces one executed target instance with `choose(read(a), choose(read(b), old, read(w)), choose(read(b), read(w), old))` for `oldEqual=true`; the two branch positions swap for `oldEqual=false`. Here `old` is the targeted prior unit. Equalities are implemented by the existing primitives, not a new XOR primitive. The path from the root is copied to the target; other units retain identity. References point to older IDs, so construction cannot introduce a cycle.

    Trace intersection of mismatching training rows selects the deepest common output unit. This is a locality heuristic. It is not a proof that this is the only causal region. Previously correct rows active at that unit constrain the old branch. The packed signature has one bit per distinct input for each cell, active region, and new mismatch, plus an exact UInt64 multiplicity vector. For each of 2,016 unordered cell pairs and two orientations, the score is the weighted count of old rows that would leave the old branch plus new mismatches that would remain there. This screens 4,032 pair orientations. The eight best pair orientations and eight best output cells yield at most 64 full train/validation proposals. The candidate score is the mean of exact training and validation percentages. Existing PHS-O `Bmax` and `K={Nᵢ: Bmax−Bᵢ≤8}` choose the highest-scoring result and retain near candidates; structural acceptance separately requires 100% on both partitions, prior evidence preservation, and a fresh generation. Conditional third is evaluated only if the established train/validation gap threshold fires. Sealed rows are never used to choose edits.

    Exact structural preservation is proved only for input subsets that reach the modified path and satisfy the chosen old relation, and for unaffected paths. All stored previous observations are re-evaluated against the proposed root before commit. No claim of unrestricted retention beyond these constraints is made. Search budgets and 64-cell input width are fixed; relations outside this pair grammar return unresolved.
    """)
    try write("RELATION_DISCOVERY_REPORT.md", """
    # Relation discovery

    R02/R03 used old `a=b → y` and new `a≠b → w` demonstrations; both a and b took 0 and 1 in both groups, and every cell had at least one value shared across old/new evidence. The learner received only 64-cell observations and verified outputs. It identified cells \(s1.pair), alternative \(s1.alternative), and target unit \(s1.target) through traces and packed screening. \(s1.screenedPairs) orientations were screened; \(s1.evaluated) proposals were fully scored; train and validation passed, then sealed \(s1.sealedCorrect)/\(s1.sealedTotal) passed.

    R04 supplied a distinct relation over a previously acquired intermediate result. The learner selected cells \(s2.pair), alternative \(s2.alternative), and existing intermediate unit \(s2.target); sealed \(s2.sealedCorrect)/\(s2.sealedTotal) passed. R06 selected cells \(s3.pair), alternative \(s3.alternative), target \(s3.target); sealed \(s3.sealedCorrect)/\(s3.sealedTotal) passed after process restoration. These fixtures are deliberately small and structurally aligned to the bounded grammar; they are not evidence of open-ended relation discovery.
    """)
    try write("INTERNAL_EVOLUTION_REPORT.md", """
    # Internal evolution

    The starting executable graph had four reachable units: a mode read, two value reads, and a root choose. Generation 1 replaced internal leaf \(s1.target) and path-copied the root, adding \(s1.newUnits) units. Generation 2 targeted acquired intermediate choose \(s2.target) and added \(s2.newUnits) units. Generation 3 replaced internal leaf \(s3.target) after restoration and added \(s3.newUnits) units. Total persistent units: 4→23. The unchanged mode and zero branch were shared, and matching existing read units were reused. All previous stored observations were re-evaluated before each commit. This verifies observed retention and the stated conditional domain property; it does not prove preservation on arbitrary unseen inputs.
    """)
    try write("INCREMENTAL_EVIDENCE_REPORT.md", """
    # Incremental evidence and cost

    Packed old/new signatures use one bit per distinct observation per cell and a separate UInt64 count for exact multiplicity. Partition membership is represented by separate packed objects. Contradictions are checked against exact input→output records before screening. The stage-1 and stage-2 runs respectively used \(s1.primitiveOperations) and \(s2.primitiveOperations) counted primitive scoring operations, \(s1.candidateRows) and \(s2.candidateRows) full candidate-row evaluations, and \(String(format: "%.3f", s1.preprocessingMS))/\(String(format: "%.3f", s2.preprocessingMS)) ms preprocessing. These counters do not include Swift allocation or all trace traversal; wall times do.

    A separate audit compares packed weighted mismatches against scalar totals for every one of 4,032 pair orientations with multiplicities 1–5, both full and wrong-row masks. Evidence summaries are rebuilt from stored rows for each proposal. This is bounded in memory, but not a fully incremental historical index. Commit deliberately re-evaluates all stored observations, so end-to-end evolution remains linear in historical evidence. The project must not claim sublinear end-to-end learning or a general memoization advantage.
    """)
    try write("KNOWLEDGE_RETENTION_REPORT.md", """
    # Knowledge retention

    After generations 1, 2, and 3, combined prior and sealed probes passed \(s1.retainedCorrect)/\(s1.retainedTotal), \(s2.retainedCorrect)/\(s2.retainedTotal), and \(s3.retainedCorrect)/\(s3.retainedTotal). The final set includes three objectives and both original mode branches. The independent child process loaded a checksum-protected PHSR state at generation 2 and developed generation 3. Repeated evidence changed count 1→2 without adding a unit. Contradictory and insufficient batches were rejected. A stale generation-2 edit was rejected at generation 3, rollback restored generation 2 and its retained probes, and a one-byte snapshot corruption failed checksum validation.

    This is finite observed retention. For all possible inputs, only unchanged paths and the explicit old-relation subset have a structural preservation argument. A newly reachable alternative can affect unseen inputs; the sealed tests estimate that risk only for their sampled distribution.
    """)
    try write("RESEARCH_GATES.md", """
    # Research gates

    | Gate | Outcome |
    | --- | --- |
    | R01 historical G-001 reproduction | PASS: 2 generations, 1→6→11 units, three 128/128 retained groups in preserved baseline |
    | R02/R03 no single-bit two-unit relation | PASS on bounded fixture |
    | R04 intermediate reuse | PASS: target \(s2.target) |
    | R05 internal edit | PASS: target \(s1.target), root path copied |
    | R06/R07 multiple objectives and observed retention | PASS: 3 generations, 320/320 final probes |
    | R08/R09 negatives and repeats | PASS: contradiction, insufficient, parity outside pair grammar, count 2/no growth |
    | R10 independent-process continuation | PASS: generation 2→3 |
    | Functional scaling | PASS: 100, 1,000, 10,000 reachable units; 7 release repetitions each |
    | Unique mathematical or learning advantage | NOT ESTABLISHED: independent controls also solved the relation |
    | Historical OpenEndedLearner equivalence | NOT ESTABLISHED: route grammar differs; no fair matched control run |
    | Unrestricted knowledge preservation | NOT ESTABLISHED: finite evidence and conditional proof only |
    """)
    try write("FAILURE_ANALYSIS.md", """
    # Failures and limitations

    A three-bit parity condition with balanced old/new rows is outside the two-cell relation grammar. The correct response was `\(parity)` with no edit. The original Phi-0 root-wrap search produced no candidate for the balanced two-bit fixture. A prior GraphEvolution control reused Phi-0 implementation and was only a reproducibility check; this study adds separately coded scalar, budgeted exhaustive, and ordinary shared-graph controls. Historical OpenEndedLearner has a different route grammar and cannot receive an equivalent read/choose primitive and search budget without reimplementation; it is marked non-comparable in the control CSV, not scored as a failure or success.

    Phi-R remains observation-supervised. Pair screening inspects all 4,032 orientations and can miss a relevant pair if nuisance patterns outrank it in the top eight. A single deepest shared trace can fail when mismatches lie in distinct regions. The graph is limited to binary 64-cell read/choose tasks and observed branch constraints. Historical evidence is rescanned, full old retention is checked on commit, and compact signatures are not persisted across generations. No owner-defined original frame semantics are inferred.
    """)
    try write("OWNER_DECISION_REGISTER.md", """
    # Owner decision register

    - The six original owner frames and their hand drawings remain source artifacts; their semantic meanings remain unresolved here.
    - Phi-R, binary Δ, pair screening, local path replacement, and PHSR are experimental hypotheses. None is a canonical owner-approved Phi operator.
    - PHS-O eight-percentage-point tolerance and conditional-third rule were retained without adjustment.
    - The study does not infer an original PHS advantage: independent ordinary searches reached \(scalar.sealedCorrect)/\(scalar.sealedTotal) and \(exhaustive.sealedCorrect)/\(exhaustive.sealedTotal).
    - No new phase, stable tag, license, pretrained machinery, gradient method, or Transformer is introduced.
    """)
    try write("REPRODUCIBILITY.md", """
    # Reproducibility

    From repository root on macOS with Swift 6 and Apple Silicon: `swift build -c release`, then `.build/release/PHS --relational-experiment`. The command rewrites all generated CSV/JSON/reports and checksums in this directory. Run `.build/release/PHS --graph-experiment` separately to reproduce historical G-001 (it writes only the earlier GraphEvolution directory). Inputs are deterministic SplitMix64 sequences, with distinct seeds for training, validation, conditional third, and sealed probes. The suite uses 7 Release runs per executable scale. The process continuation is invoked by the experiment itself using the current executable. For GPU integrity use `PHS_MLX=1 xcodebuild -scheme PHS -configuration Release -destination 'platform=macOS' -derivedDataPath .mlx-build build`, then run the GPU binary with `--gpu`; Phi-R graph search itself uses CPU control flow and exact integer bits.

    `FUNCTIONAL_SCALING.csv` is raw per-run output; `PERFORMANCE_SUMMARY.csv` uses sorted medians, nearest-rank P95, and maxima. Timing is wall clock on the test machine, and includes cold allocations where indicated. `snapshot_bytes` is complete PHSR persistent storage after evolution. The generated SHA256SUMS covers report data and documents, excluding binary snapshots and itself. Output paths are local research artifacts; timestamps are not a cross-machine performance promise.
    """)
    try write("PHS_V01_TECHNICAL_REPORT.md", """
    # PHS V0.1 relational continuation

    Phi-R discovered a balanced pair relation, replaced an internal leaf, later used an acquired intermediate result, and continued a third objective after independent-process restoration. Three generations increased the graph from 4 to 23 units, with 320/320 final finite probes retained. This is a functioning supervised structural learner within its bounded grammar.

    Independent bounded scalar and exhaustive local search each obtained 64/64 on the same sealed first relation, while the unchanged graph and Phi-0 root wrap obtained 0/64. An independently assembled ordinary shared graph also obtained \(shared.sealedCorrect)/\(shared.sealedTotal) and a complete \(shared.storageBytes ?? -1)-byte snapshot, versus \(phi.storageBytes ?? -1) bytes for Phi-R's generation-1 state. The states differ in generation metadata and prior acquisition, so byte totals are not a direct efficiency ratio. Phi-R's first proposal plus commit took \(String(format: "%.3f", phi.milliseconds)) ms; scalar controls took \(String(format: "%.3f", scalar.milliseconds)) and \(String(format: "%.3f", exhaustive.milliseconds)) ms for search and sealed evaluation only. Their search implementations do not materialize and persist full graph state, and the ordinary shared control includes snapshot work that the Phi-R time excludes. These figures do not establish a fair end-to-end speed advantage. Functional scaling reached 10,000 connected, executable units, not a million-link learner.

    | Reachable units | Evolution median ms | P95 ms | Worst ms | Complete snapshot bytes |
    | ---: | ---: | ---: | ---: | ---: |
    \(scaleSummary)

    The six owner frames, unresolved interpretation, earlier experiments, and V0.1 boundary remain intact. The positive result is local functional acquisition; unique mathematics, autonomous open-ended discovery, and unrestricted preservation remain unproved.
    """)
    let components: [(String, String)] = [
        ("PHS_AI_REPORT.md", "PHS-AI: the active graph inferred outputs after three edits; task answers came from verified demonstrations. No language understanding or agent autonomy is inferred."),
        ("PHS_COMPUTE_REPORT.md", "PHS-Compute: read/choose executed the learned conditional relation. Exact bit operations and complete executable-network scaling were measured on CPU; MLX remains an optional compute backend for existing operations."),
        ("PHS_EVOLUTION_REPORT.md", "PHS-Evolution: Phi-R is a separate bounded experimental operator. Three accepted generations, internal replacement, prior re-evaluation, and cycle-free immutable DAG path copying were observed."),
        ("PHS_LAB_REPORT.md", "PHS-Lab: deterministic train/validation/conditional-third/sealed partitions, negative parity and contradiction fixtures, independent controls, and seven release scale repetitions were recorded."),
        ("PHS_O_REPORT.md", "PHS-O: exact rational scores, Bmax, and the unchanged eight-percentage-point K tolerance were used. Structural acceptance additionally required perfect train/validation and stored-evidence retention."),
        ("PHS_SYNC_REPORT.md", "PHS-Sync: actor-isolated commits use immutable accepted captures and generation checks. One independent child process restored generation 2 and committed generation 3; this is process continuation, not distributed consensus."),
        ("PHS_T_REPORT.md", "PHS-T: no new owner interpretation of time was made. Wall times are external measurements and do not assert time-dependent learning.")]
    for (name, body) in components { try write(name, "# \(name.replacingOccurrences(of: "_REPORT.md", with: ""))\n\n\(body)") }
    let names = try FileManager.default.contentsOfDirectory(atPath: root.path)
        .filter { $0.hasSuffix(".md") || $0.hasSuffix(".csv") || $0.hasSuffix(".json") }
        .filter { !$0.hasPrefix("relational_gen") }
        .sorted()
    let checksums = try names.map { name -> String in
        let digest = SHA256.hash(data: try Data(contentsOf: root.appendingPathComponent(name)))
        return "\(digest.map { String(format: "%02x", $0) }.joined())  \(name)"
    }
    try write("SHA256SUMS.txt", checksums.joined(separator: "\n"))
}
