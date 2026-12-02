import Foundation

private struct ScaleRNG {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }
}
private func scaleMS(_ duration: Duration) -> Double {
    let p = duration.components
    return Double(p.seconds) * 1000 + Double(p.attoseconds) / 1e15
}
private func scaleGraph(_ count: Int) -> (RUnit, [Int: RUnit]) {
    var units: [Int: RUnit] = [:]
    var leafIndex = 0
    func make(_ operation: RUnit.Operation) -> RUnit {
        let id = units.count
        let node = RUnit(id, operation)
        units[id] = node
        return node
    }
    func build(leaves: Int, depth: Int) -> RUnit {
        if leaves == 1 {
            let cell = 10 + leafIndex % 10
            leafIndex += 1
            return make(.read(cell))
        }
        let gate = make(.read(20 + depth))
        let zero = build(leaves: (leaves + 1) / 2, depth: depth + 1)
        let one = build(leaves: leaves / 2, depth: depth + 1)
        return make(.choose(gate, zero, one))
    }
    let root = build(leaves: (count + 2) / 3, depth: 0)
    return (root, units)
}
private func reachableIDs(_ root: RUnit) -> Set<Int> {
    var seen: Set<Int> = []
    func visit(_ node: RUnit) {
        guard seen.insert(node.id).inserted else { return }
        if case .choose(let gate, let zero, let one) = node.operation {
            visit(gate); visit(zero); visit(one)
        }
    }
    visit(root)
    return seen
}
private func scaleRows(equal: Bool, count: Int, seed: UInt64) -> [GDemo] {
    var rng = ScaleRNG(state: seed)
    return (0..<count).map { index in
        var cells = (0..<64).map { _ in UInt8(truncatingIfNeeded: rng.next() & 1) }
        let a = UInt8(index & 1)
        cells[0] = a; cells[1] = equal ? a : 1 - a
        for gate in 20..<40 { cells[gate] = 0 }
        if !equal { cells[55] = 1 - cells[10] }
        return GDemo(input: FunctionalObservation(cells: cells, width: 8,
                                                   start: GridPosition(x: 0, y: 0)),
                     output: equal ? cells[10] : cells[55])
    }
}
private func scaleOffPath(_ root: RUnit, count: Int, seed: UInt64) -> [GDemo] {
    var rng = ScaleRNG(state: seed)
    return (0..<count).map { _ in
        var cells = (0..<64).map { _ in UInt8(truncatingIfNeeded: rng.next() & 1) }
        cells[20] = 1
        let input = FunctionalObservation(cells: cells, width: 8, start: GridPosition(x: 0, y: 0))
        return GDemo(input: input, output: root.trace(input).0!)
    }
}

struct RScaleMetric: Codable {
    let units: Int
    let repeatIndex: Int
    let buildMS: Double
    let lookupMS: Double
    let proposalMS: Double
    let mismatchAndRegionMS: Double
    let signatureMS: Double
    let candidateGenerationMS: Double
    let preprocessingMS: Double
    let scoringMS: Double
    let proposalVerificationMS: Double
    let commitMS: Double
    let allocationMS: Double
    let dependencyVerificationMS: Double
    let storageCommitMS: Double
    let retentionMS: Double
    let totalEvolutionMS: Double
    let snapshotBytes: Int
    let newUnits: Int
    let verifiedRows: Int
    let sealedCorrect: Int
    let retainedCorrect: Int
}
func relationalScaling(root: URL) async throws -> [RScaleMetric] {
    var results: [RScaleMetric] = []
    for size in [100, 1_000, 10_000] {
        for repetition in 0..<7 {
            let buildStart = ContinuousClock.now
            let (graph, units) = scaleGraph(size)
            guard units.count == size, reachableIDs(graph).count == size else { throw MemoryError.invalid }
            let seed = UInt64(size * 100 + repetition * 10)
            let prior = scaleRows(equal: true, count: 64, seed: seed)
            let network = try RNetwork(identity: "G-R-scale-\(size)-\(repetition)", root: graph,
                                       units: units, evidence: prior)
            let buildMS = scaleMS(buildStart.duration(to: .now))
            let train = scaleRows(equal: false, count: 64, seed: seed + 1)
            let valid = scaleRows(equal: false, count: 32, seed: seed + 2)
            let third = scaleRows(equal: false, count: 24, seed: seed + 3)
            let sealed = scaleRows(equal: false, count: 64, seed: seed + 4)
            let offPath = scaleOffPath(graph, count: 128, seed: seed + 5)
            let accepted = await network.capture()
            let lookupStart = ContinuousClock.now
            let target = accepted.root.trace(train[0].input).1.last!
            guard accepted.units[target] != nil else { throw MemoryError.invalid }
            let lookupMS = scaleMS(lookupStart.duration(to: .now))
            let evolutionStart = ContinuousClock.now
            let proposalStart = ContinuousClock.now
            let result = proposeRelational(accepted, train: train, validation: valid, third: third)
            let proposalMS = scaleMS(proposalStart.duration(to: .now))
            guard let proposal = result.proposal else { throw MemoryError.invalid }
            let committed = try await network.commit(proposal)
            guard committed.0 else { throw MemoryError.invalid }
            let retentionStart = ContinuousClock.now
            let after = await network.capture()
            let sealedCorrect = sealed.reduce(0) { $0 + (after.infer($1.input) == $1.output ? 1 : 0) }
            let retainedCorrect = (prior + offPath).reduce(0) { $0 + (after.infer($1.input) == $1.output ? 1 : 0) }
            let retentionMS = scaleMS(retentionStart.duration(to: .now))
            guard sealedCorrect == sealed.count, retainedCorrect == prior.count + offPath.count else {
                throw MemoryError.invalid
            }
            let totalEvolutionMS = scaleMS(evolutionStart.duration(to: .now))
            let snapshotBytes = try await network.snapshot().count
            results.append(RScaleMetric(units: size, repeatIndex: repetition, buildMS: buildMS,
                                        lookupMS: lookupMS, proposalMS: proposalMS,
                                        mismatchAndRegionMS: proposal.analysisMS,
                                        signatureMS: proposal.signatureMS,
                                        candidateGenerationMS: proposal.candidateGenerationMS,
                                        preprocessingMS: proposal.preprocessingMS,
                                        scoringMS: proposal.scoringMS,
                                        proposalVerificationMS: proposal.verificationMS,
                                        commitMS: committed.3, allocationMS: committed.4,
                                        dependencyVerificationMS: committed.5,
                                        storageCommitMS: committed.6, retentionMS: retentionMS,
                                        totalEvolutionMS: totalEvolutionMS,
                                        snapshotBytes: snapshotBytes, newUnits: committed.1,
                                        verifiedRows: committed.2, sealedCorrect: sealedCorrect,
                                        retainedCorrect: retainedCorrect))
        }
    }
    let header = "units,repeat,build_ms,lookup_ms,proposal_ms,mismatch_region_ms,signature_ms,candidate_generation_ms,preprocessing_ms,scoring_ms,proposal_verification_ms,commit_ms,allocation_ms,dependency_verification_ms,storage_commit_ms,retention_ms,total_evolution_ms,snapshot_bytes,new_units,verified_rows,sealed_correct,retained_correct"
    let lines = [header] + results.map { m in
        "\(m.units),\(m.repeatIndex),\(m.buildMS),\(m.lookupMS),\(m.proposalMS),\(m.mismatchAndRegionMS),\(m.signatureMS),\(m.candidateGenerationMS),\(m.preprocessingMS),\(m.scoringMS),\(m.proposalVerificationMS),\(m.commitMS),\(m.allocationMS),\(m.dependencyVerificationMS),\(m.storageCommitMS),\(m.retentionMS),\(m.totalEvolutionMS),\(m.snapshotBytes),\(m.newUnits),\(m.verifiedRows),\(m.sealedCorrect),\(m.retainedCorrect)"
    }
    try (lines.joined(separator: "\n") + "\n").write(
        to: root.appendingPathComponent("FUNCTIONAL_SCALING.csv"), atomically: true, encoding: .utf8)
    return results
}
