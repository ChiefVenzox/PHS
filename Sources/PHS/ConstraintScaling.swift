import Darwin
import Foundation

private struct CScaleRNG {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }
}
private func csMS(_ interval: Duration) -> Double {
    let c = interval.components
    return Double(c.seconds) * 1000 + Double(c.attoseconds) / 1e15
}
private func csGraph(_ count: Int) -> (RUnit, [Int: RUnit]) {
    var units: [Int: RUnit] = [:]
    var leaf = 0
    func make(_ op: RUnit.Operation) -> RUnit {
        let node = RUnit(units.count, op); units[node.id] = node; return node
    }
    func build(_ leaves: Int, _ depth: Int) -> RUnit {
        if leaves == 1 {
            let cell = 10 + leaf % 10
            leaf += 1
            return make(.read(cell))
        }
        let gate = make(.read(20 + depth))
        let left = build((leaves + 1) / 2, depth + 1)
        let right = build(leaves / 2, depth + 1)
        return make(.choose(gate, left, right))
    }
    return (build((count + 2) / 3, 0), units)
}
private func csReachable(_ root: RUnit) -> Set<Int> {
    var seen: Set<Int> = []
    func walk(_ node: RUnit) {
        guard seen.insert(node.id).inserted else { return }
        if case .choose(let gate, let zero, let one) = node.operation {
            walk(gate); walk(zero); walk(one)
        }
    }
    walk(root)
    return seen
}
private func csVisited(_ root: RUnit, _ input: FunctionalObservation, _ seen: inout Set<Int>) {
    seen.insert(root.id)
    if case .choose(let gate, let zero, let one) = root.operation {
        csVisited(gate, input, &seen)
        if let bit = gate.trace(input).0 { csVisited(bit == 0 ? zero : one, input, &seen) }
    }
}
private func csRows(root: RUnit, localized: Bool, equal: Bool, count: Int, seed: UInt64) -> [GDemo] {
    var rng = CScaleRNG(state: seed)
    return (0..<count).map { index in
        var cells = (0..<64).map { _ in UInt8(truncatingIfNeeded: rng.next() & 1) }
        if localized {
            let a = UInt8(index & 1)
            cells[0] = a; cells[1] = equal ? a : 1 - a
            for gate in 20..<40 { cells[gate] = 0 }
            if !equal { cells[55] = 1 - cells[10] }
        } else {
            cells[20] = 1 // A distributed, unaffected half-tree workload.
        }
        let input = FunctionalObservation(cells: cells, width: 8, start: GridPosition(x: 0, y: 0))
        return GDemo(input: input, output: localized && !equal ? cells[55] : root.trace(input).0!)
    }
}
private func csPeakRSSBytes() -> Int64 {
    var usage = rusage()
    let result = getrusage(RUSAGE_SELF, &usage)
    return result == 0 ? Int64(usage.ru_maxrss) : -1
}

struct CScaleRun: Codable {
    let units: Int
    let distinctHistory: Int
    let repetition: Int
    let structurallyReachable: Int
    let observedVisited: Int
    let signatureBuildMS: Double
    let proposalMS: Double
    let certificateCommitMS: Double
    let fullCommitMS: Double
    let phiRCommitMS: Double
    let certificateOldExecuted: Int
    let fullOldExecuted: Int
    let affectedRefreshed: Int
    let sealedCorrect: Int
    let retentionCorrect: Int
    let signatureParityRows: Int
    let snapshotMS: Double
    let writeMS: Double
    let totalMS: Double
    let snapshotBytes: Int
    let signatureBytesEstimate: Int
    let peakRSSBytes: Int64
}
private func csOne(units count: Int, history h: Int, repetition: Int) async throws -> CScaleRun {
    let (graph, units) = csGraph(count)
    guard units.count == count, csReachable(graph).count == count else { throw MemoryError.invalid }
    let seed = UInt64(count * 200 + h * 17 + repetition * 11)
    let targetOld = csRows(root: graph, localized: true, equal: true, count: 64, seed: seed)
    let distributedOld = csRows(root: graph, localized: false, equal: true,
                                count: h - 64, seed: seed + 1)
    let old = targetOld + distributedOld
    guard Set(old.map(\.input)).count == h else { throw MemoryError.invalid }
    let train = csRows(root: graph, localized: true, equal: false, count: 64, seed: seed + 2)
    let validation = csRows(root: graph, localized: true, equal: false, count: 32, seed: seed + 3)
    let third = csRows(root: graph, localized: true, equal: false, count: 24, seed: seed + 4)
    let sealed = csRows(root: graph, localized: true, equal: false, count: 64, seed: seed + 5)
    let offSealed = csRows(root: graph, localized: false, equal: true, count: 128, seed: seed + 6)
    var visited: Set<Int> = []
    for row in old + train + validation { csVisited(graph, row.input, &visited) }
    let accepted = RAccepted(identity: "G-C-scale-\(count)-\(h)-\(repetition)", generation: 0,
                             root: graph, units: units,
                             evidence: old.map { RCounted(demo: $0, count: 1) })
    let totalStart = ContinuousClock.now
    let buildStart = ContinuousClock.now
    let network = try CNetwork(accepted)
    let signatureBuildMS = csMS(buildStart.duration(to: .now))
    let capture = await network.capture()
    let proposalStart = ContinuousClock.now
    let discovery = proposeRelational(capture.accepted, train: train,
                                       validation: validation, third: third)
    let proposalMS = csMS(proposalStart.duration(to: .now))
    guard let proposal = discovery.proposal else { throw MemoryError.invalid }
    let plan = CPlan(proposal, token: capture.token)
    let certified = try await network.commit(plan, certificate: true)
    guard certified.accepted else { throw MemoryError.invalid }
    let after = await network.capture()
    let sealedCorrect = sealed.reduce(0) { $0 + (after.accepted.infer($1.input) == $1.output ? 1 : 0) }
    let retentionCorrect = (old + offSealed).reduce(0) { $0 + (after.accepted.infer($1.input) == $1.output ? 1 : 0) }
    guard sealedCorrect == sealed.count, retentionCorrect == old.count + offSealed.count else { throw MemoryError.invalid }
    let parity = await network.auditSignatures()
    guard parity.0 else { throw MemoryError.invalid }
    let snapshotStart = ContinuousClock.now
    let snapshot = try await network.snapshot()
    let snapshotMS = csMS(snapshotStart.duration(to: .now))
    let destination = URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("phs-c-scale-\(count)-\(h)-\(repetition).phcx")
    let writeStart = ContinuousClock.now
    try snapshot.write(to: destination, options: .atomic)
    let writeMS = csMS(writeStart.duration(to: .now))
    try FileManager.default.removeItem(at: destination)
    let totalMS = csMS(totalStart.duration(to: .now))
    let noCert = try CNetwork(accepted)
    let full = try await noCert.commit(plan, certificate: false)
    guard full.accepted else { throw MemoryError.invalid }
    let phiR = try RNetwork(identity: accepted.identity, root: graph, units: units, evidence: old)
    let phiRResult = try await phiR.commit(proposal)
    guard phiRResult.0 else { throw MemoryError.invalid }
    return CScaleRun(units: count, distinctHistory: h, repetition: repetition,
                     structurallyReachable: units.count, observedVisited: visited.count,
                     signatureBuildMS: signatureBuildMS, proposalMS: proposalMS,
                     certificateCommitMS: certified.commitMS,
                     fullCommitMS: full.commitMS, phiRCommitMS: phiRResult.3,
                     certificateOldExecuted: certified.oldExecuted,
                     fullOldExecuted: full.oldExecuted,
                     affectedRefreshed: certified.affectedRefreshed,
                     sealedCorrect: sealedCorrect, retentionCorrect: retentionCorrect,
                     signatureParityRows: parity.1, snapshotMS: snapshotMS,
                     writeMS: writeMS, totalMS: totalMS, snapshotBytes: snapshot.count,
                     signatureBytesEstimate: await network.signatureBytesEstimate(),
                     peakRSSBytes: csPeakRSSBytes())
}
func constraintScaling(root: URL) async throws -> [CScaleRun] {
    var results: [CScaleRun] = []
    for (n, h) in [(100, 1_000), (1_000, 100), (1_000, 1_000),
                   (1_000, 10_000), (10_000, 1_000)] {
        for repetition in 0..<7 {
            results.append(try await csOne(units: n, history: h, repetition: repetition))
        }
    }
    let safe10k = results.filter { $0.units == 10_000 && $0.distinctHistory == 1_000 }
        .allSatisfy { $0.totalMS < 100 && $0.peakRSSBytes > 0 && $0.peakRSSBytes < 256 * 1_024 * 1_024 }
    if safe10k {
        for repetition in 0..<7 {
            results.append(try await csOne(units: 100_000, history: 1_000, repetition: repetition))
        }
    }
    let header = "units,distinct_history,repeat,structurally_reachable,observed_visited,signature_build_ms,proposal_ms,certificate_commit_ms,full_commit_ms,phi_r_commit_ms,certificate_old_executed,full_old_executed,affected_refreshed,sealed_correct,retention_correct,signature_parity_rows,snapshot_ms,write_ms,total_ms,snapshot_bytes,signature_bytes_estimate,peak_rss_bytes"
    func line(_ m: CScaleRun) -> String {
        "\(m.units),\(m.distinctHistory),\(m.repetition),\(m.structurallyReachable),\(m.observedVisited),\(m.signatureBuildMS),\(m.proposalMS),\(m.certificateCommitMS),\(m.fullCommitMS),\(m.phiRCommitMS),\(m.certificateOldExecuted),\(m.fullOldExecuted),\(m.affectedRefreshed),\(m.sealedCorrect),\(m.retentionCorrect),\(m.signatureParityRows),\(m.snapshotMS),\(m.writeMS),\(m.totalMS),\(m.snapshotBytes),\(m.signatureBytesEstimate),\(m.peakRSSBytes)"
    }
    let historical = results.filter { $0.units == 1_000 }
    let graph = results.filter { $0.distinctHistory == 1_000 }
    try ([header] + historical.map(line)).joined(separator: "\n").appending("\n").write(
        to: root.appendingPathComponent("HISTORICAL_EVIDENCE_SCALING.csv"), atomically: true, encoding: .utf8)
    try ([header] + graph.map(line)).joined(separator: "\n").appending("\n").write(
        to: root.appendingPathComponent("GRAPH_SCALING.csv"), atomically: true, encoding: .utf8)
    return results
}

struct CRepeatedRun: Codable {
    let repetitions: Int
    let sample: Int
    let distinctRecords: Int
    let recordedMultiplicity: UInt64
    let ingestionMS: Double
    let snapshotMS: Double
    let snapshotBytes: Int
    let unitCount: Int
    let signatureParityRows: Int
}
func constraintRepeatedScaling(root: URL) async throws -> [CRepeatedRun] {
    var results: [CRepeatedRun] = []
    let read = RUnit(0, .read(11))
    let old = rRows(.baseOne, count: 64, seed: 2)
    let accepted = RAccepted(identity: "G-C-repeated", generation: 0, root: read,
                             units: [0: read], evidence: old.map { RCounted(demo: $0, count: 1) })
    for repetitions in [100, 1_000, 10_000] {
        for sample in 0..<7 {
            let network = try CNetwork(accepted)
            let begin = ContinuousClock.now
            for _ in 0..<repetitions { try await network.observeRepeated(old[0]) }
            let ingestionMS = csMS(begin.duration(to: .now))
            let capture = await network.capture()
            guard capture.accepted.evidence[0].count == UInt64(repetitions + 1) else { throw MemoryError.invalid }
            let snapshotStart = ContinuousClock.now
            let bytes = try await network.snapshot().count
            let snapshotMS = csMS(snapshotStart.duration(to: .now))
            let parity = await network.auditSignatures()
            guard parity.0 else { throw MemoryError.invalid }
            results.append(CRepeatedRun(repetitions: repetitions, sample: sample,
                distinctRecords: capture.accepted.evidence.count,
                recordedMultiplicity: capture.accepted.evidence[0].count,
                ingestionMS: ingestionMS, snapshotMS: snapshotMS,
                snapshotBytes: bytes, unitCount: await network.unitCount(),
                signatureParityRows: parity.1))
        }
    }
    let header = "repetitions,sample,distinct_records,recorded_multiplicity,ingestion_ms,snapshot_ms,snapshot_bytes,unit_count,signature_parity_rows"
    let lines = [header] + results.map { m in
        "\(m.repetitions),\(m.sample),\(m.distinctRecords),\(m.recordedMultiplicity),\(m.ingestionMS),\(m.snapshotMS),\(m.snapshotBytes),\(m.unitCount),\(m.signatureParityRows)"
    }
    try (lines.joined(separator: "\n") + "\n").write(
        to: root.appendingPathComponent("REPEATED_EVIDENCE.csv"), atomically: true, encoding: .utf8)
    return results
}
