import Foundation

private func ccMS(_ interval: Duration) -> Double {
    let c = interval.components
    return Double(c.seconds) * 1000 + Double(c.attoseconds) / 1e15
}
private struct CCBitPack {
    let bits: [[UInt64]]
    let weights: [UInt64]
    let count: Int
    init(_ records: [RCounted]) {
        count = records.count
        weights = records.map(\.count)
        var columns = Array(repeating: Array(repeating: UInt64(0), count: (count + 63) / 64), count: 64)
        for (index, entry) in records.enumerated() {
            let mask = UInt64(1) << (index % 64)
            for cell in 0..<64 where entry.demo.input.cells[cell] == 1 {
                columns[cell][index / 64] |= mask
            }
        }
        bits = columns
    }
    func mismatch(_ a: Int, _ b: Int, equal: Bool) -> UInt64 {
        var result: UInt64 = 0
        for word in bits[a].indices {
            var mask = equal ? bits[a][word] ^ bits[b][word] : ~(bits[a][word] ^ bits[b][word])
            if word == bits[a].count - 1 && count % 64 != 0 {
                mask &= (UInt64(1) << (count % 64)) - 1
            }
            while mask != 0 {
                let bit = mask.trailingZeroBitCount
                result += weights[word * 64 + bit]
                mask &= mask - 1
            }
        }
        return result
    }
}
struct CControlRun: Codable {
    let method: String
    let repetition: Int
    let boundary: String
    let sealedCorrect: Int
    let sealedTotal: Int
    let screenedPairs: Int
    let evaluatedProposals: Int
    let initializationMS: Double
    let proposalMS: Double
    let commitMS: Double
    let snapshotMS: Double
    let writeMS: Double
    let evaluationMS: Double
    let totalMS: Double
    let snapshotBytes: Int
}
private func ccPacked(_ accepted: RAccepted, repetition: Int) -> CControlRun {
    let start = ContinuousClock.now
    let (train, valid, _, sealed) = rStageRows(.first)
    let traces = train.map { accepted.root.trace($0.input) }
    let wrong = train.indices.filter { traces[$0].0 != train[$0].output }
    let common = wrong.dropFirst().reduce(Set(traces[wrong[0]].1)) { $0.intersection(traces[$1].1) }
    let target = traces[wrong[0]].1.reversed().first { common.contains($0) }!
    let old = accepted.evidence.filter { accepted.root.trace($0.demo.input).1.contains(target) }
    let incorrect = wrong.map { RCounted(demo: train[$0], count: 1) }
    let oldBits = CCBitPack(old), wrongBits = CCBitPack(incorrect)
    var ranked: [(Int, Int, Bool, UInt64)] = []
    for a in 0..<63 {
        for b in (a + 1)..<64 {
            for equal in [true, false] {
                ranked.append((a, b, equal,
                               oldBits.mismatch(a, b, equal: equal) +
                               wrongBits.mismatch(a, b, equal: !equal)))
            }
        }
    }
    ranked.sort {
        if $0.3 != $1.3 { return $0.3 < $1.3 }
        if $0.0 != $1.0 { return $0.0 < $1.0 }
        if $0.1 != $1.1 { return $0.1 < $1.1 }
        return $0.2 && !$1.2
    }
    var alternativeRatings: [(Int, Int)] = []
    for cell in 0..<64 {
        var hits = 0
        for index in wrong {
            if train[index].input.cells[cell] == train[index].output { hits += 1 }
        }
        alternativeRatings.append((cell, hits))
    }
    alternativeRatings.sort { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 > $1.1 }
    let alternatives = alternativeRatings.prefix(8).map(\.0)
    func prediction(_ row: GDemo, _ pair: (Int, Int, Bool), _ alt: Int) -> UInt8? {
        let trace = accepted.root.trace(row.input)
        guard let f = trace.0 else { return nil }
        if !trace.1.contains(target) { return f }
        return ((row.input.cells[pair.0] == row.input.cells[pair.1]) == pair.2) ? f : row.input.cells[alt]
    }
    var scores: [String: Score] = [:]
    var proposals: [String: (Int, Int, Bool, Int)] = [:]
    for pair in ranked.prefix(8) {
        for alt in alternatives where alt != pair.0 && alt != pair.1 {
            let key = "\(pair.0),\(pair.1),\(pair.2),\(alt)"
            let p = (pair.0, pair.1, pair.2)
            let t = train.reduce(0) { $0 + (prediction($1, p, alt) == $1.output ? 1 : 0) }
            let v = valid.reduce(0) { $0 + (prediction($1, p, alt) == $1.output ? 1 : 0) }
            scores[key] = (Score(Int64(t * 100), Int64(train.count)) +
                           Score(Int64(v * 100), Int64(valid.count))) / 2
            proposals[key] = (pair.0, pair.1, pair.2, alt)
        }
    }
    let selected = select(scores)
    let chosen = proposals[selected.winner]!
    let oldPreserved = old.allSatisfy {
        ($0.demo.input.cells[chosen.0] == $0.demo.input.cells[chosen.1]) == chosen.2
    }
    let correct = sealed.reduce(0) { sum, row in
        let predicted = oldPreserved ? prediction(row, (chosen.0, chosen.1, chosen.2), chosen.3) :
            accepted.infer(row.input)
        return sum + (predicted == row.output ? 1 : 0)
    }
    let elapsed = ccMS(start.duration(to: .now))
    return CControlRun(method: "independent_packed", repetition: repetition,
                       boundary: "search_plus_sealed_only", sealedCorrect: correct,
                       sealedTotal: sealed.count, screenedPairs: ranked.count,
                       evaluatedProposals: scores.count, initializationMS: 0,
                       proposalMS: elapsed, commitMS: 0, snapshotMS: 0, writeMS: 0,
                       evaluationMS: 0, totalMS: elapsed, snapshotBytes: 0)
}
private func ccPersistent(_ accepted: RAccepted, repetition: Int,
                          method: String, certificate: Bool, root: URL) async throws -> CControlRun {
    let (train, valid, third, sealed) = rStageRows(.first)
    let start = ContinuousClock.now
    let initStart = ContinuousClock.now
    let network = try CNetwork(accepted)
    let initMS = ccMS(initStart.duration(to: .now))
    let capture = await network.capture()
    let proposalStart = ContinuousClock.now
    let proposal = proposeRelational(capture.accepted, train: train,
                                      validation: valid, third: third).proposal
    let proposalMS = ccMS(proposalStart.duration(to: .now))
    guard let proposal else { throw MemoryError.invalid }
    let committed = try await network.commit(CPlan(proposal, token: capture.token), certificate: certificate)
    guard committed.accepted else { throw MemoryError.invalid }
    let snapshotStart = ContinuousClock.now
    let snapshot = try await network.snapshot()
    let snapshotMS = ccMS(snapshotStart.duration(to: .now))
    let path = root.appendingPathComponent("control-\(method)-\(repetition).phcx")
    let writeStart = ContinuousClock.now
    try snapshot.write(to: path, options: .atomic)
    let writeMS = ccMS(writeStart.duration(to: .now))
    try FileManager.default.removeItem(at: path)
    let evalStart = ContinuousClock.now
    let after = await network.capture().accepted
    let correct = sealed.reduce(0) { $0 + (after.infer($1.input) == $1.output ? 1 : 0) }
    let evaluationMS = ccMS(evalStart.duration(to: .now))
    return CControlRun(method: method, repetition: repetition,
                       boundary: "init_proposal_commit_snapshot_write_sealed",
                       sealedCorrect: correct, sealedTotal: sealed.count,
                       screenedPairs: proposal.screenedPairs, evaluatedProposals: proposal.evaluated,
                       initializationMS: initMS, proposalMS: proposalMS,
                       commitMS: committed.commitMS, snapshotMS: snapshotMS,
                       writeMS: writeMS, evaluationMS: evaluationMS,
                       totalMS: ccMS(start.duration(to: .now)), snapshotBytes: snapshot.count)
}
private func ccPhiR(_ accepted: RAccepted, repetition: Int, root: URL) async throws -> CControlRun {
    let (train, valid, third, sealed) = rStageRows(.first)
    let start = ContinuousClock.now
    let initStart = ContinuousClock.now
    let network = try RNetwork(identity: accepted.identity, root: accepted.root,
                               units: accepted.units, evidence: accepted.evidence.map(\.demo))
    let initMS = ccMS(initStart.duration(to: .now))
    let proposalStart = ContinuousClock.now
    let proposal = proposeRelational(await network.capture(), train: train,
                                      validation: valid, third: third).proposal
    let proposalMS = ccMS(proposalStart.duration(to: .now))
    guard let proposal else { throw MemoryError.invalid }
    let committed = try await network.commit(proposal)
    guard committed.0 else { throw MemoryError.invalid }
    let snapshotStart = ContinuousClock.now
    let snapshot = try await network.snapshot()
    let snapshotMS = ccMS(snapshotStart.duration(to: .now))
    let path = root.appendingPathComponent("control-phi-r-\(repetition).phsr")
    let writeStart = ContinuousClock.now
    try snapshot.write(to: path, options: .atomic)
    let writeMS = ccMS(writeStart.duration(to: .now))
    try FileManager.default.removeItem(at: path)
    let evalStart = ContinuousClock.now
    let after = await network.capture()
    let correct = sealed.reduce(0) { $0 + (after.infer($1.input) == $1.output ? 1 : 0) }
    let evaluationMS = ccMS(evalStart.duration(to: .now))
    return CControlRun(method: "historical_phi_r", repetition: repetition,
                       boundary: "init_proposal_commit_snapshot_write_sealed",
                       sealedCorrect: correct, sealedTotal: sealed.count,
                       screenedPairs: proposal.screenedPairs, evaluatedProposals: proposal.evaluated,
                       initializationMS: initMS, proposalMS: proposalMS,
                       commitMS: committed.3, snapshotMS: snapshotMS,
                       writeMS: writeMS, evaluationMS: evaluationMS,
                       totalMS: ccMS(start.duration(to: .now)), snapshotBytes: snapshot.count)
}
func constraintControls(root: URL, accepted: RAccepted) async throws -> [CControlRun] {
    var results: [CControlRun] = []
    for repetition in 0..<7 {
        let historical = try await relationalControls(accepted)
        for item in historical {
            results.append(CControlRun(method: item.method, repetition: repetition,
                boundary: item.storageBytes == nil ? "search_plus_sealed_only" :
                    "search_graph_snapshot_sealed_no_write",
                sealedCorrect: item.sealedCorrect, sealedTotal: item.sealedTotal,
                screenedPairs: item.pairScreens, evaluatedProposals: item.candidates,
                initializationMS: 0, proposalMS: item.milliseconds,
                commitMS: 0, snapshotMS: 0, writeMS: 0, evaluationMS: 0,
                totalMS: item.milliseconds, snapshotBytes: item.storageBytes ?? 0))
        }
        results.append(ccPacked(accepted, repetition: repetition))
        results.append(try await ccPhiR(accepted, repetition: repetition, root: root))
        results.append(try await ccPersistent(accepted, repetition: repetition,
            method: "phi_c_no_certificate", certificate: false, root: root))
        results.append(try await ccPersistent(accepted, repetition: repetition,
            method: "phi_c_complete", certificate: true, root: root))
    }
    let header = "method,repeat,boundary,sealed_correct,sealed_total,screened_pairs,evaluated_proposals,initialization_ms,proposal_ms,commit_ms,snapshot_ms,write_ms,evaluation_ms,total_ms,snapshot_bytes"
    let lines = [header] + results.map { m in
        "\(m.method),\(m.repetition),\(m.boundary),\(m.sealedCorrect),\(m.sealedTotal),\(m.screenedPairs),\(m.evaluatedProposals),\(m.initializationMS),\(m.proposalMS),\(m.commitMS),\(m.snapshotMS),\(m.writeMS),\(m.evaluationMS),\(m.totalMS),\(m.snapshotBytes)"
    }
    try (lines.joined(separator: "\n") + "\n").write(
        to: root.appendingPathComponent("FUNCTIONAL_CONTROLS.csv"), atomically: true, encoding: .utf8)
    return results
}

struct CAblationRun: Codable {
    let method: String
    let repetition: Int
    let generation: Int
    let reconstructionMS: Double
    let proposalMS: Double
    let commitMS: Double
    let oldExecuted: Int
    let snapshotMS: Double
    let writeMS: Double
    let totalStageMS: Double
    let sealedCorrect: Int
    let snapshotBytes: Int
}
private func caStage2(_ network: CNetwork, method: String,
                      repetition: Int, certificate: Bool, reconstructionMS: Double,
                      root: URL) async throws -> CAblationRun {
    let start = ContinuousClock.now
    let capture = await network.capture()
    let rows = rStageRows(.second)
    let proposalStart = ContinuousClock.now
    let proposal = proposeRelational(capture.accepted, train: rows.0,
                                      validation: rows.1, third: rows.2).proposal
    let proposalMS = ccMS(proposalStart.duration(to: .now))
    guard let proposal else { throw MemoryError.invalid }
    let result = try await network.commit(CPlan(proposal, token: capture.token), certificate: certificate)
    guard result.accepted else { throw MemoryError.invalid }
    let snapshotStart = ContinuousClock.now
    let data = try await network.snapshot()
    let snapshotMS = ccMS(snapshotStart.duration(to: .now))
    let destination = root.appendingPathComponent("ablation-\(method)-\(repetition).phcx")
    let writeStart = ContinuousClock.now
    try data.write(to: destination, options: .atomic)
    let writeMS = ccMS(writeStart.duration(to: .now))
    try FileManager.default.removeItem(at: destination)
    let after = await network.capture()
    let sealedCorrect = rows.3.reduce(0) { $0 + (after.accepted.infer($1.input) == $1.output ? 1 : 0) }
    return CAblationRun(method: method, repetition: repetition, generation: after.token.generation,
                        reconstructionMS: reconstructionMS, proposalMS: proposalMS,
                        commitMS: result.commitMS, oldExecuted: result.oldExecuted,
                        snapshotMS: snapshotMS, writeMS: writeMS,
                        totalStageMS: reconstructionMS + ccMS(start.duration(to: .now)),
                        sealedCorrect: sealedCorrect, snapshotBytes: data.count)
}
func constraintAblations(root: URL, accepted: RAccepted) async throws -> [CAblationRun] {
    var rows: [CAblationRun] = []
    for repetition in 0..<7 {
        let ongoing = try CNetwork(accepted)
        let capture = await ongoing.capture()
        let firstRows = rStageRows(.first)
        guard let first = proposeRelational(capture.accepted, train: firstRows.0,
            validation: firstRows.1, third: firstRows.2).proposal else { throw MemoryError.invalid }
        let firstCommit = try await ongoing.commit(CPlan(first, token: capture.token), certificate: true)
        guard firstCommit.accepted else { throw MemoryError.invalid }
        let acquired = await ongoing.capture().accepted
        let rebuildStart = ContinuousClock.now
        let rebuilt = try CNetwork(acquired)
        let rebuildMS = ccMS(rebuildStart.duration(to: .now))
        let fullStart = ContinuousClock.now
        let full = try CNetwork(acquired)
        let fullBuildMS = ccMS(fullStart.duration(to: .now))
        rows.append(try await caStage2(ongoing, method: "persistent_certificate",
                                       repetition: repetition, certificate: true,
                                       reconstructionMS: 0, root: root))
        rows.append(try await caStage2(rebuilt, method: "rebuild_certificate",
                                       repetition: repetition, certificate: true,
                                       reconstructionMS: rebuildMS, root: root))
        rows.append(try await caStage2(full, method: "rebuild_full_verify",
                                       repetition: repetition, certificate: false,
                                       reconstructionMS: fullBuildMS, root: root))
    }
    let header = "method,repeat,generation,reconstruction_ms,proposal_ms,commit_ms,old_executed,snapshot_ms,write_ms,total_stage_ms,sealed_correct,snapshot_bytes"
    let lines = [header] + rows.map { m in
        "\(m.method),\(m.repetition),\(m.generation),\(m.reconstructionMS),\(m.proposalMS),\(m.commitMS),\(m.oldExecuted),\(m.snapshotMS),\(m.writeMS),\(m.totalStageMS),\(m.sealedCorrect),\(m.snapshotBytes)"
    }
    try (lines.joined(separator: "\n") + "\n").write(
        to: root.appendingPathComponent("ABLATION_RESULTS.csv"), atomically: true, encoding: .utf8)
    return rows
}
