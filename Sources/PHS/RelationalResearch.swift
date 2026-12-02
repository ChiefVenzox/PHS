import Foundation

private struct RRNG {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }
}

enum RFixturePhase { case baseZero, baseOne, first, second, third }
func rRows(_ phase: RFixturePhase, count: Int, seed: UInt64) -> [GDemo] {
    var rng = RRNG(state: seed)
    return (0..<count).map { index in
        var cells = (0..<64).map { _ in UInt8(truncatingIfNeeded: rng.next() & 1) }
        let a = UInt8(index & 1)
        let equal = phase == .baseOne || phase == .baseZero ? true : ((index / 2) & 1) == 0
        cells[0] = a
        cells[1] = equal ? a : 1 - a
        cells[2] = phase == .second ? 1 - a : a
        cells[3] = phase == .third ? 1 - a : a
        cells[5] = phase == .baseZero || phase == .third ? 0 : 1
        if phase == .first { cells[1] = 1 - a }
        if phase == .baseOne { cells[1] = a }
        let branchOne = cells[1] == a ? cells[11] : cells[55]
        switch phase {
        case .first: cells[55] = 1 - cells[11]
        case .second: cells[56] = 1 - branchOne
        case .third: cells[57] = 1 - cells[10]
        default: break
        }
        let output: UInt8
        switch phase {
        case .baseZero: output = cells[10]
        case .baseOne: output = cells[11]
        case .first: output = cells[55]
        case .second: output = cells[56]
        case .third: output = cells[57]
        }
        return GDemo(input: FunctionalObservation(cells: cells, width: 8,
                                                   start: GridPosition(x: 0, y: 0)), output: output)
    }
}

private func rCheck(_ condition: Bool, _ message: String) throws {
    if !condition { throw NSError(domain: "RelationalResearch", code: 1,
                                  userInfo: [NSLocalizedDescriptionKey: message]) }
}
private func rNoSingleSeparator(_ old: [GDemo], _ new: [GDemo]) -> Bool {
    (0..<64).allSatisfy { cell in
        let prior = Set(old.map { $0.input.cells[cell] })
        let later = Set(new.map { $0.input.cells[cell] })
        return !prior.isDisjoint(with: later)
    }
}
private func rGraph() throws -> RNetwork {
    let mode = RUnit(0, .read(5))
    let x = RUnit(1, .read(10))
    let y = RUnit(2, .read(11))
    let root = RUnit(3, .choose(mode, x, y))
    let evidence = rRows(.baseZero, count: 64, seed: 1) + rRows(.baseOne, count: 64, seed: 2)
    return try RNetwork(identity: "G-R-001", root: root,
                        units: [0: mode, 1: x, 2: y, 3: root], evidence: evidence)
}
func rStageRows(_ phase: RFixturePhase) -> ([GDemo], [GDemo], [GDemo], [GDemo]) {
    let base: UInt64 = phase == .first ? 100 : phase == .second ? 200 : 300
    return (rRows(phase, count: 64, seed: base),
            rRows(phase, count: 32, seed: base + 1),
            rRows(phase, count: 24, seed: base + 2),
            rRows(phase, count: 64, seed: base + 3))
}
func rAccuracy(_ accepted: RAccepted, _ rows: [GDemo]) -> Int {
    rows.reduce(0) { $0 + (accepted.infer($1.input) == $1.output ? 1 : 0) }
}
private func rParityRows(parity: UInt8, count: Int, seed: UInt64) -> [GDemo] {
    var rng = RRNG(state: seed)
    let patterns: [(UInt8, UInt8, UInt8)] = parity == 0 ?
        [(0,0,0), (0,1,1), (1,0,1), (1,1,0)] :
        [(0,0,1), (0,1,0), (1,0,0), (1,1,1)]
    return (0..<count).map { index in
        var cells = (0..<64).map { _ in UInt8(truncatingIfNeeded: rng.next() & 1) }
        let pattern = patterns[index % 4]
        cells[0] = pattern.0; cells[1] = pattern.1; cells[2] = pattern.2
        cells[55] = 1 - cells[10]
        return GDemo(input: FunctionalObservation(cells: cells, width: 8,
                                                   start: GridPosition(x: 0, y: 0)),
                     output: parity == 0 ? cells[10] : cells[55])
    }
}
private func rNegativeParity() throws -> String {
    let read = RUnit(0, .read(10))
    let prior = rParityRows(parity: 0, count: 64, seed: 800)
    let accepted = RAccepted(identity: "R-negative", generation: 0, root: read,
                             units: [0: read], evidence: prior.map { RCounted(demo: $0, count: 1) })
    let discovery = proposeRelational(accepted,
        train: rParityRows(parity: 1, count: 64, seed: 801),
        validation: rParityRows(parity: 1, count: 32, seed: 802),
        third: rParityRows(parity: 1, count: 24, seed: 803))
    try rCheck(discovery.proposal == nil, "parity outside pair grammar was falsely accepted")
    return discovery.delta.rawValue
}

struct RStageMetric: Codable {
    let stage: String
    let generation: Int
    let target: Int
    let pathLength: Int
    let pair: [Int]
    let alternative: Int
    let screenedPairs: Int
    let evaluated: Int
    let candidateRows: Int
    let primitiveOperations: Int
    let proposalMS: Double
    let analysisMS: Double
    let signatureMS: Double
    let candidateGenerationMS: Double
    let preprocessingMS: Double
    let scoringMS: Double
    let verificationMS: Double
    let commitMS: Double
    let allocationMS: Double
    let dependencyVerificationMS: Double
    let storageCommitMS: Double
    let newUnits: Int
    let snapshotBytes: Int
    let verifiedRows: Int
    let sealedCorrect: Int
    let sealedTotal: Int
    let retainedCorrect: Int
    let retainedTotal: Int
    let nearCount: Int
}
private func rDevelop(_ network: RNetwork, phase: RFixturePhase, name: String,
                      retained: [GDemo]) async throws -> (RStageMetric, [GDemo]) {
    let (train, valid, third, sealed) = rStageRows(phase)
    let accepted = await network.capture()
    try rCheck(rNoSingleSeparator(accepted.evidence.map(\.demo), train), "single-bit separator in \(name)")
    let proposalStart = ContinuousClock.now
    let discovery = proposeRelational(accepted, train: train, validation: valid, third: third)
    let proposalInterval = proposalStart.duration(to: .now).components
    let proposalMS = Double(proposalInterval.seconds) * 1000 + Double(proposalInterval.attoseconds) / 1e15
    guard let proposal = discovery.proposal else {
        throw NSError(domain: "RelationalResearch", code: 2,
                      userInfo: [NSLocalizedDescriptionKey: "\(name): \(discovery.delta.rawValue) at \(String(describing: discovery.target))"])
    }
    let committed = try await network.commit(proposal)
    try rCheck(committed.0, "commit rejected \(name)")
    let after = await network.capture()
    let snapshotBytes = try await network.snapshot().count
    let retainedNow = retained + sealed
    let retention = rAccuracy(after, retainedNow)
    try rCheck(retention == retainedNow.count, "observed retention failed \(name)")
    let metric = RStageMetric(stage: name, generation: after.generation, target: proposal.edit.target,
                              pathLength: proposal.edit.path.count,
                              pair: [proposal.edit.a, proposal.edit.b], alternative: proposal.edit.alternative,
                              screenedPairs: proposal.screenedPairs, evaluated: proposal.evaluated,
                              candidateRows: proposal.candidateRows, primitiveOperations: proposal.primitiveOperations,
                              proposalMS: proposalMS,
                              analysisMS: proposal.analysisMS, signatureMS: proposal.signatureMS,
                              candidateGenerationMS: proposal.candidateGenerationMS,
                              preprocessingMS: proposal.preprocessingMS, scoringMS: proposal.scoringMS,
                              verificationMS: proposal.verificationMS, commitMS: committed.3,
                              allocationMS: committed.4, dependencyVerificationMS: committed.5,
                              storageCommitMS: committed.6,
                              newUnits: committed.1, snapshotBytes: snapshotBytes,
                              verifiedRows: committed.2,
                              sealedCorrect: rAccuracy(after, sealed), sealedTotal: sealed.count,
                              retainedCorrect: retention, retainedTotal: retainedNow.count,
                              nearCount: proposal.near.count)
    return (metric, retainedNow)
}

func relationalRestartContinue(_ path: String, output: String) async throws -> String {
    let network = try RNetwork.restore(Data(contentsOf: URL(fileURLWithPath: path)))
    let before = await network.capture()
    try rCheck(before.generation == 2 && before.identity == "G-R-001", "wrong restored state")
    let prior = rRows(.baseZero, count: 64, seed: 1) + rRows(.baseOne, count: 64, seed: 2) +
        rStageRows(.first).3 + rStageRows(.second).3
    let (metric, _) = try await rDevelop(network, phase: .third, name: "R06-third-objective", retained: prior)
    try await network.snapshot().write(to: URL(fileURLWithPath: output), options: .atomic)
    try JSONEncoder().encode(metric).write(to: URL(fileURLWithPath: output + ".metric.json"), options: .atomic)
    return "restored generation \(before.generation), continued generation \(metric.generation), sealed \(metric.sealedCorrect)/\(metric.sealedTotal)"
}

func relationalExperiment(root: URL) async throws -> String {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let network = try rGraph()
    let baseline = await network.capture()
    try rCheck(packedRelationalParityAudit(), "packed multiplicity parity failed")
    var controls = try await relationalControls(baseline)
    let parity = try rNegativeParity()
    let scaling = try await relationalScaling(root: root)
    var retained = rRows(.baseZero, count: 64, seed: 1) + rRows(.baseOne, count: 64, seed: 2)
    try rCheck(rAccuracy(baseline, retained) == retained.count, "initial graph incorrect")
    var metrics: [RStageMetric] = []
    for (phase, name) in [(RFixturePhase.first, "R02-R03-R05"), (.second, "R04-intermediate")] {
        let result = try await rDevelop(network, phase: phase, name: name, retained: retained)
        metrics.append(result.0); retained = result.1
    }
    if let first = metrics.first {
        controls.append(RControlOutcome(method: "phi_r_full", sealedCorrect: first.sealedCorrect,
                                        sealedTotal: first.sealedTotal, candidates: first.evaluated,
                                        pairScreens: first.screenedPairs,
                                        milliseconds: first.proposalMS + first.commitMS,
                                        pair: first.pair, alternative: first.alternative,
                                        storageBytes: first.snapshotBytes))
    }
    let afterTwo = await network.capture()
    try rCheck(afterTwo.generation == 2, "two generations absent")
    let repeated = afterTwo.evidence[0].demo
    let beforeUnits = await network.unitCount()
    try await network.observeRepeated(repeated)
    let repeatedCount = await network.count(repeated)
    let repeatedUnits = await network.unitCount()
    try rCheck(repeatedCount == 2 && repeatedUnits == beforeUnits,
               "repeat handling grew structure")
    var contradictory = repeated
    contradictory = GDemo(input: contradictory.input, output: 1 - contradictory.output)
    let valid = rStageRows(.third)
    let contradiction = proposeRelational(await network.capture(), train: [contradictory] + valid.0,
                                           validation: valid.1, third: valid.2)
    let insufficient = proposeRelational(await network.capture(), train: Array(valid.0.prefix(1)),
                                          validation: valid.1, third: valid.2)
    try rCheck(contradiction.delta == .contradiction && insufficient.delta == .insufficient,
               "negative evidence handling failed")
    let checkpoint = root.appendingPathComponent("relational_gen2.phsr")
    try await network.snapshot().write(to: checkpoint, options: .atomic)
    let resumed = root.appendingPathComponent("relational_gen3.phsr")
    let process = Process()
    process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    process.arguments = ["--relational-restart-continue", checkpoint.path, resumed.path]
    let pipe = Pipe(); process.standardOutput = pipe; process.standardError = pipe
    try process.run(); process.waitUntilExit()
    let childOutput = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    try rCheck(process.terminationStatus == 0, "child failed: \(childOutput)")
    let final = try RNetwork.restore(Data(contentsOf: resumed))
    let finalState = await final.capture()
    let finalSealed = rStageRows(.third).3
    try rCheck(finalState.generation == 3 && rAccuracy(finalState, retained + finalSealed) == retained.count + finalSealed.count,
               "restored continuation lost capabilities")
    let staleProposal = proposeRelational(afterTwo, train: valid.0,
                                          validation: valid.1, third: valid.2).proposal
    try rCheck(staleProposal != nil, "stale proposal fixture failed")
    let staleRejected = try await final.commit(staleProposal!).0 == false
    try rCheck(staleRejected, "stale proposal accepted")
    let rollbackCopy = try RNetwork.restore(Data(contentsOf: resumed))
    try rCheck(try await rollbackCopy.rollbackLast(), "rollback rejected")
    let rolledBack = await rollbackCopy.capture()
    try rCheck(rolledBack.generation == 2 && rAccuracy(rolledBack, retained) == retained.count,
               "rollback failed prior retention")
    var corruptedData = try Data(contentsOf: resumed)
    corruptedData[20] ^= 1
    var checksumRejected = false
    do { _ = try RNetwork.restore(corruptedData) } catch { checksumRejected = true }
    try rCheck(checksumRejected, "corrupt snapshot accepted")
    let thirdMetric = try JSONDecoder().decode(RStageMetric.self,
        from: Data(contentsOf: URL(fileURLWithPath: resumed.path + ".metric.json")))
    metrics.append(thirdMetric)
    let result: [String: Any] = ["identity": finalState.identity, "generation": finalState.generation,
                                 "initialUnits": 4, "finalUnits": await final.unitCount(),
                                 "repeatCount": await network.count(repeated) ?? 0,
                                 "contradiction": contradiction.delta.rawValue,
                                 "insufficient": insufficient.delta.rawValue,
                                 "childOutput": childOutput.trimmingCharacters(in: .whitespacesAndNewlines),
                                 "parityNegative": parity,
                                 "staleRejected": staleRejected,
                                 "rollbackRetained": true,
                                 "checksumRejected": checksumRejected,
                                 "packedMultiplicityParity": true,
                                 "scalingRuns": scaling.count,
                                 "controls": try JSONSerialization.jsonObject(with: JSONEncoder().encode(controls)),
                                 "stages": try JSONSerialization.jsonObject(with: JSONEncoder().encode(metrics))]
    let json = try JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys])
    try json.write(to: root.appendingPathComponent("EXPERIMENT_RESULTS.json"), options: .atomic)
    let controlLines = ["method,sealed_correct,sealed_total,candidates,pair_screens,milliseconds,pair,alternative,storage_bytes"] +
        controls.map { "\($0.method),\($0.sealedCorrect),\($0.sealedTotal),\($0.candidates),\($0.pairScreens),\($0.milliseconds),\($0.pair.map(String.init).joined(separator: ";")),\($0.alternative),\($0.storageBytes.map(String.init) ?? "")" } +
        ["historical_openended_noncomparable,,,,,,,,"]
    try (controlLines.joined(separator: "\n") + "\n").write(
        to: root.appendingPathComponent("FUNCTIONAL_CONTROLS.csv"), atomically: true, encoding: .utf8)
    try relationalReports(root: root, stages: metrics, controls: controls, scale: scaling, parity: parity)
    return "Phi-R generations \(finalState.generation), units 4→\(await final.unitCount()), sealed retention \(retained.count + finalSealed.count)/\(retained.count + finalSealed.count); \(childOutput)"
}
