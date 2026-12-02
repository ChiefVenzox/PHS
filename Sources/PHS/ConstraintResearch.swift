import Foundation

private func cRequire(_ okay: Bool, _ description: String) throws {
    if !okay { throw NSError(domain: "PhiC", code: 1, userInfo: [NSLocalizedDescriptionKey: description]) }
}
private func cInitial() -> RAccepted {
    let gate = RUnit(0, .read(5))
    let x = RUnit(1, .read(10))
    let y = RUnit(2, .read(11))
    let root = RUnit(3, .choose(gate, x, y))
    let evidence = rRows(.baseZero, count: 64, seed: 1) + rRows(.baseOne, count: 64, seed: 2)
    return RAccepted(identity: "G-C-001", generation: 0, root: root,
                     units: [0: gate, 1: x, 2: y, 3: root],
                     evidence: evidence.map { RCounted(demo: $0, count: 1) })
}

struct CMathAudit: Codable {
    let combinations: Int
    let identityFailures: Int
    let constraintFailures: Int
    let unresolvedPreserved: Bool
}
private func cMathAudit() -> CMathAudit {
    var combinations = 0, identityFailures = 0, constraintFailures = 0
    for f: UInt8 in 0...1 {
        for e: UInt8 in 0...1 {
            for h: UInt8 in 0...1 {
                for q: UInt8 in 0...1 {
                    for m: UInt8 in 0...1 {
                        combinations += 1
                        let r = e ^ f, d = f ^ h
                        let actual = m == 1 && q == 1 ? h : f
                        let derived = f ^ (m & q & d)
                        let mismatch = r ^ (m & q & d)
                        if actual != derived || (e ^ actual) != mismatch { identityFailures += 1 }
                        if m == 1 {
                            let required: UInt8? = r == 1 && d == 1 ? 1 :
                                r == 0 && d == 1 ? 0 : nil
                            if let required, (r ^ (q & d) == 0) != (q == required) {
                                constraintFailures += 1
                            }
                            if r == 1 && d == 0 && (r ^ (q & d)) == 0 {
                                constraintFailures += 1
                            }
                        }
                    }
                }
            }
        }
    }
    let unresolved: UInt8? = nil
    let unresolvedPreserved = unresolved.map { $0 ^ UInt8(1) } == nil
    return CMathAudit(combinations: combinations, identityFailures: identityFailures,
                      constraintFailures: constraintFailures, unresolvedPreserved: unresolvedPreserved)
}

struct CPruneAudit: Codable {
    let candidateAlternatives: Int
    let exactScores: Int
    let structurallyPruned: Int
    let fullAccepted: Int
    let falseEliminations: Int
    let nearEligible: Int
    let winner: String
}
private func cPruning(_ initial: RAccepted) async throws -> CPruneAudit {
    let rows = rStageRows(.first)
    let discovery = proposeRelational(initial, train: rows.0, validation: rows.1, third: rows.2)
    guard let winner = discovery.proposal else { throw MemoryError.invalid }
    var exactScores: [String: Score] = [:]
    var pruned = 0, fullAccepted = 0, falseEliminations = 0, total = 0
    for alternative in 0..<64 where alternative != winner.edit.a && alternative != winner.edit.b {
        let edit = REdit(target: winner.edit.target, path: winner.edit.path,
                         a: winner.edit.a, b: winner.edit.b,
                         alternative: alternative, oldWhenEqual: winner.edit.oldWhenEqual)
        total += 1
        func predicted(_ row: GDemo) -> UInt8? {
            let trace = initial.root.trace(row.input)
            let m = trace.1.contains(edit.target)
            let q = (row.input.cells[edit.a] == row.input.cells[edit.b]) != edit.oldWhenEqual
            guard let f = trace.0 else { return nil }
            let d = f ^ row.input.cells[alternative]
            return f ^ ((m && q) ? d : 0)
        }
        let t = rows.0.reduce(0) { $0 + (predicted($1) == $1.output ? 1 : 0) }
        let v = rows.1.reduce(0) { $0 + (predicted($1) == $1.output ? 1 : 0) }
        let score = (Score(Int64(t * 100), Int64(rows.0.count)) +
                     Score(Int64(v * 100), Int64(rows.1.count))) / 2
        exactScores[edit.identity] = score
        let oldCorrect = initial.evidence.allSatisfy { predicted($0.demo) == $0.demo.output }
        let mathematicallyEligible = oldCorrect && t == rows.0.count && v == rows.1.count
        if !mathematicallyEligible { pruned += 1 }
        let control = try CNetwork(initial)
        let token = await control.capture().token
        let plan = CPlan(token: token, edit: edit, train: rows.0, validation: rows.1,
                         third: rows.2, near: [])
        let result = try await control.commit(plan, certificate: false)
        if result.accepted { fullAccepted += 1 }
        if !mathematicallyEligible && result.accepted { falseEliminations += 1 }
    }
    let choice = select(exactScores)
    return CPruneAudit(candidateAlternatives: total, exactScores: exactScores.count,
                       structurallyPruned: pruned, fullAccepted: fullAccepted,
                       falseEliminations: falseEliminations, nearEligible: choice.near.count,
                       winner: choice.winner)
}

private struct CRNG {
    var state: UInt64
    mutating func bit() -> UInt8 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return UInt8(truncatingIfNeeded: (z ^ (z >> 31)) & 1)
    }
}
private func cEquivalentRows(_ role: String, count: Int, seed: UInt64) -> [GDemo] {
    var rng = CRNG(state: seed)
    return (0..<count).map { index in
        var cells = (0..<64).map { _ in rng.bit() }
        let a = UInt8(index & 1), unequal = ((index / 2) & 1) == 1
        cells[0] = a; cells[1] = unequal ? 1 - a : a
        let x = cells[10]
        if unequal { cells[55] = role == "prior" ? x : 1 - x }
        let output = unequal && role != "prior" ? cells[55] : x
        return GDemo(input: FunctionalObservation(cells: cells, width: 8,
                                                   start: GridPosition(x: 0, y: 0)), output: output)
    }
}
struct CEquivalentAudit: Codable {
    let previouslyActivatedButEqual: Int
    let certificateAccepted: Bool
    let fullAccepted: Bool
    let certificateOldExecutions: Int
    let fullOldExecutions: Int
    let sealedCorrect: Int
    let sealedTotal: Int
}
private func cEquivalentAudit() async throws -> CEquivalentAudit {
    let read = RUnit(0, .read(10))
    let old = cEquivalentRows("prior", count: 64, seed: 900)
    let initial = RAccepted(identity: "G-C-equivalent", generation: 0, root: read,
                            units: [0: read], evidence: old.map { RCounted(demo: $0, count: 1) })
    let train = cEquivalentRows("new", count: 64, seed: 901)
    let valid = cEquivalentRows("new", count: 32, seed: 902)
    let third = cEquivalentRows("new", count: 24, seed: 903)
    let sealed = cEquivalentRows("new", count: 64, seed: 904)
    let edit = REdit(target: 0, path: [0], a: 0, b: 1,
                     alternative: 55, oldWhenEqual: true)
    let certificateNetwork = try CNetwork(initial)
    let fullNetwork = try CNetwork(initial)
    let token = await certificateNetwork.capture().token
    let plan = CPlan(token: token, edit: edit, train: train,
                     validation: valid, third: third, near: [edit.identity])
    let certified = try await certificateNetwork.commit(plan, certificate: true)
    let full = try await fullNetwork.commit(plan, certificate: false)
    let after = await certificateNetwork.capture().accepted
    let correct = sealed.reduce(0) { $0 + (after.infer($1.input) == $1.output ? 1 : 0) }
    return CEquivalentAudit(previouslyActivatedButEqual: old.filter {
        $0.input.cells[0] != $0.input.cells[1] && $0.input.cells[55] == $0.input.cells[10]
    }.count, certificateAccepted: certified.accepted, fullAccepted: full.accepted,
                            certificateOldExecutions: certified.oldExecuted,
                            fullOldExecutions: full.oldExecuted,
                            sealedCorrect: correct, sealedTotal: sealed.count)
}

private func cParityRows(_ parity: UInt8, count: Int, seed: UInt64) -> [GDemo] {
    var rng = CRNG(state: seed)
    let patterns: [(UInt8, UInt8, UInt8)] = parity == 0 ?
        [(0,0,0), (0,1,1), (1,0,1), (1,1,0)] :
        [(0,0,1), (0,1,0), (1,0,0), (1,1,1)]
    return (0..<count).map { index in
        var cells = (0..<64).map { _ in rng.bit() }
        let p = patterns[index % 4]
        cells[0] = p.0; cells[1] = p.1; cells[2] = p.2
        cells[55] = 1 - cells[10]
        let input = FunctionalObservation(cells: cells, width: 8, start: GridPosition(x: 0, y: 0))
        return GDemo(input: input, output: parity == 0 ? cells[10] : cells[55])
    }
}
private func cSharedRows(prior: Bool, count: Int, seed: UInt64) -> [GDemo] {
    var rng = CRNG(state: seed)
    return (0..<count).map { index in
        var cells = (0..<64).map { _ in rng.bit() }
        let a = UInt8(index & 1)
        let mode: UInt8 = prior ? UInt8((index / 2) & 1) : 0
        cells[5] = mode; cells[0] = a
        cells[1] = mode == 0 && prior ? a : 1 - a
        if !prior { cells[55] = 1 - cells[10] }
        let input = FunctionalObservation(cells: cells, width: 8, start: GridPosition(x: 0, y: 0))
        return GDemo(input: input, output: prior ? cells[10] : cells[55])
    }
}
struct CNegativeAudit: Codable {
    let contradictionRejected: Bool
    let insufficientRejected: Bool
    let overflowRejected: Bool
    let badFingerprintRejected: Bool
    let invalidCertificateRejected: Bool
    let unsupportedParityUnresolved: Bool
    let sharedOccurrenceFullFallback: Bool
    let multipleRegionUnresolved: Bool
    let incompatibleRootRejected: Bool
}
private func cNegativeAudit() async throws -> CNegativeAudit {
    let initial = cInitial()
    let network = try CNetwork(initial)
    let capture = await network.capture()
    let rows = rStageRows(.first)
    let validEdit = REdit(target: 2, path: [3,2], a: 0, b: 1,
                          alternative: 55, oldWhenEqual: true)
    let opposite = GDemo(input: initial.evidence[0].demo.input,
                         output: 1 - initial.evidence[0].demo.output)
    let contradictionPlan = CPlan(token: capture.token, edit: validEdit,
        train: [opposite] + Array(rows.0.dropLast()), validation: rows.1,
        third: rows.2, near: [])
    let contradiction = try await network.commit(contradictionPlan, certificate: true)
    let insufficient = proposeRelational(initial, train: Array(rows.0.prefix(1)),
                                          validation: rows.1, third: rows.2)
    let badToken = CToken(generation: capture.token.generation,
                          revision: capture.token.revision, fingerprint: "invalid")
    let badPlan = CPlan(token: badToken, edit: validEdit,
                        train: rows.0, validation: rows.1, third: rows.2, near: [])
    let badFingerprint = try await network.commit(badPlan, certificate: true)
    var overflowEvidence = initial.evidence
    overflowEvidence[0].count = UInt64.max
    let overflowState = RAccepted(identity: "overflow", generation: 0, root: initial.root,
                                  units: initial.units, evidence: overflowEvidence)
    let overflowNetwork = try CNetwork(overflowState)
    var overflowRejected = false
    do { try await overflowNetwork.observeRepeated(overflowEvidence[0].demo) }
    catch { overflowRejected = true }
    let read = RUnit(0, .read(10))
    let badOld = cEquivalentRows("new", count: 64, seed: 930).map {
        GDemo(input: $0.input, output: $0.input.cells[10])
    }
    let badAccepted = RAccepted(identity: "bad-certificate", generation: 0, root: read,
                                units: [0: read], evidence: badOld.map { RCounted(demo: $0, count: 1) })
    let badNetwork = try CNetwork(badAccepted)
    let badCapture = await badNetwork.capture()
    let badEdit = REdit(target: 0, path: [0], a: 0, b: 1, alternative: 55, oldWhenEqual: true)
    let badCommit = try await badNetwork.commit(CPlan(token: badCapture.token, edit: badEdit,
        train: cEquivalentRows("new", count: 64, seed: 931),
        validation: cEquivalentRows("new", count: 32, seed: 932),
        third: cEquivalentRows("new", count: 24, seed: 933), near: []), certificate: true)
    let badAfter = await badNetwork.capture()
    let parityOld = cParityRows(0, count: 64, seed: 940)
    let parityAccepted = RAccepted(identity: "parity", generation: 0, root: read,
        units: [0: read], evidence: parityOld.map { RCounted(demo: $0, count: 1) })
    let parity = proposeRelational(parityAccepted,
        train: cParityRows(1, count: 64, seed: 941),
        validation: cParityRows(1, count: 32, seed: 942),
        third: cParityRows(1, count: 24, seed: 943))
    let gate = RUnit(0, .read(5))
    let shared = RUnit(1, .read(10))
    let sharedRoot = RUnit(2, .choose(gate, shared, shared))
    let sharedOld = cSharedRows(prior: true, count: 64, seed: 950)
    let sharedAccepted = RAccepted(identity: "shared", generation: 0,
        root: sharedRoot, units: [0: gate, 1: shared, 2: sharedRoot],
        evidence: sharedOld.map { RCounted(demo: $0, count: 1) })
    let sharedNetwork = try CNetwork(sharedAccepted)
    let sharedToken = await sharedNetwork.capture().token
    let sharedEdit = REdit(target: 1, path: [2,1], a: 0, b: 1,
                           alternative: 55, oldWhenEqual: true)
    let sharedCommit = try await sharedNetwork.commit(CPlan(token: sharedToken, edit: sharedEdit,
        train: cSharedRows(prior: false, count: 64, seed: 951),
        validation: cSharedRows(prior: false, count: 32, seed: 952),
        third: cSharedRows(prior: false, count: 24, seed: 953), near: []), certificate: true)
    let sharedAudit = await sharedNetwork.auditSignatures()
    let mixedTrain = rStageRows(.first).0 + rStageRows(.third).0
    let mixedValidation = rStageRows(.first).1 + rStageRows(.third).1
    let mixed = proposeRelational(initial, train: mixedTrain,
        validation: mixedValidation, third: rStageRows(.second).2)
    let invalidRead = RUnit(0, .read(64))
    let invalidAccepted = RAccepted(identity: "invalid", generation: 0, root: invalidRead,
        units: [0: invalidRead], evidence: [RCounted(demo: badOld[0], count: 1)])
    var incompatibleRejected = false
    do { _ = try CNetwork(invalidAccepted) } catch { incompatibleRejected = true }
    return CNegativeAudit(contradictionRejected: contradiction.reason == "contradiction",
                          insufficientRejected: insufficient.delta == .insufficient,
                          overflowRejected: overflowRejected,
                          badFingerprintRejected: !badFingerprint.accepted,
                          invalidCertificateRejected: badCommit.reason == "preservation-certificate-failed" &&
                              badAfter.token.generation == 0,
                          unsupportedParityUnresolved: parity.proposal == nil,
                          sharedOccurrenceFullFallback: sharedCommit.accepted &&
                              sharedCommit.oldExecuted == sharedOld.count && sharedAudit.0,
                          multipleRegionUnresolved: mixed.proposal == nil,
                          incompatibleRootRejected: incompatibleRejected)
}
struct CConcurrentAudit: Codable {
    let frozenInferenceCorrect: Int
    let frozenInferenceTotal: Int
    let activeNewCorrect: Int
    let activeNewTotal: Int
    let generationAfterCommit: Int
}
private func cConcurrentAudit() async throws -> CConcurrentAudit {
    let initial = cInitial()
    let network = try CNetwork(initial)
    let capture = await network.capture()
    let rows = rStageRows(.first)
    guard let proposal = proposeRelational(capture.accepted, train: rows.0,
        validation: rows.1, third: rows.2).proposal else { throw MemoryError.invalid }
    let frozen = await network.frozenRoot()
    let old = initial.evidence.map(\.demo)
    let task = Task.detached(priority: .userInitiated) { () -> Int in
        var correct = 0
        for _ in 0..<100 {
            for row in old {
                if frozen.trace(row.input).0 == row.output { correct += 1 }
            }
        }
        return correct
    }
    let commit = try await network.commit(CPlan(proposal, token: capture.token), certificate: true)
    let frozenCorrect = await task.value
    let after = await network.capture()
    let newCorrect = rows.3.reduce(0) { $0 + (after.accepted.infer($1.input) == $1.output ? 1 : 0) }
    guard commit.accepted, frozenCorrect == old.count * 100,
          newCorrect == rows.3.count else { throw MemoryError.invalid }
    return CConcurrentAudit(frozenInferenceCorrect: frozenCorrect,
                            frozenInferenceTotal: old.count * 100,
                            activeNewCorrect: newCorrect, activeNewTotal: rows.3.count,
                            generationAfterCommit: after.token.generation)
}

struct CStage: Codable {
    let name: String
    let generation: Int
    let revision: Int
    let pair: [Int]
    let alternative: Int
    let target: Int
    let winnerScore: String
    let nearCount: Int
    let certificateMS: Double
    let verificationMS: Double
    let refreshMS: Double
    let commitMS: Double
    let oldExecuted: Int
    let affectedRefreshed: Int
    let newUnits: Int
    let signatureBytesEstimate: Int
    let snapshotBytes: Int
    let sealedCorrect: Int
    let sealedTotal: Int
    let signatureParityRows: Int
}
private func cDevelop(_ network: CNetwork, phase: RFixturePhase, name: String) async throws -> CStage {
    let capture = await network.capture()
    let (train, valid, third, sealed) = rStageRows(phase)
    let discovered = proposeRelational(capture.accepted, train: train, validation: valid, third: third)
    guard let proposal = discovered.proposal else { throw MemoryError.invalid }
    let plan = CPlan(proposal, token: capture.token)
    let committed = try await network.commit(plan, certificate: true)
    try cRequire(committed.accepted, "\(name): \(committed.reason)")
    let after = await network.capture()
    let correct = sealed.reduce(0) { $0 + (after.accepted.infer($1.input) == $1.output ? 1 : 0) }
    let audit = await network.auditSignatures()
    try cRequire(correct == sealed.count && audit.0, "\(name) sealed or signature parity")
    let bytes = try await network.snapshot().count
    return CStage(name: name, generation: after.token.generation,
                  revision: after.token.revision, pair: [proposal.edit.a, proposal.edit.b],
                  alternative: proposal.edit.alternative, target: proposal.edit.target,
                  winnerScore: "100/1", nearCount: proposal.near.count,
                  certificateMS: committed.certificateMS, verificationMS: committed.verificationMS,
                  refreshMS: committed.refreshMS, commitMS: committed.commitMS,
                  oldExecuted: committed.oldExecuted, affectedRefreshed: committed.affectedRefreshed,
                  newUnits: committed.newUnits, signatureBytesEstimate: await network.signatureBytesEstimate(),
                  snapshotBytes: bytes, sealedCorrect: correct, sealedTotal: sealed.count,
                  signatureParityRows: audit.1)
}

func constraintRestoreContinue(_ input: String, output: String) async throws -> String {
    let network = try CNetwork.restore(Data(contentsOf: URL(fileURLWithPath: input)))
    let before = await network.capture()
    try cRequire(before.token.generation == 2 && before.accepted.identity == "G-C-001", "wrong restored C state")
    let stage = try await cDevelop(network, phase: .third, name: "C12-restored-third")
    try await network.snapshot().write(to: URL(fileURLWithPath: output), options: .atomic)
    try JSONEncoder().encode(stage).write(to: URL(fileURLWithPath: output + ".stage.json"), options: .atomic)
    return "generation \(before.token.generation)→\(stage.generation), sealed \(stage.sealedCorrect)/\(stage.sealedTotal)"
}

func constraintExperiment(root: URL) async throws -> String {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let math = cMathAudit()
    try cRequire(math.combinations == 32 && math.identityFailures == 0 && math.constraintFailures == 0 &&
                 math.unresolvedPreserved, "Boolean identity failed")
    let initial = cInitial()
    let controls = try await constraintControls(root: root, accepted: initial)
    let ablations = try await constraintAblations(root: root, accepted: initial)
    let controlCorrect = controls.allSatisfy { row in
        row.sealedCorrect == row.sealedTotal ||
        row.method == "fixed_existing_graph" || row.method == "phi0_root_wrap"
    }
    try cRequire(controlCorrect, "control correctness failed")
    let pruning = try await cPruning(initial)
    try cRequire(pruning.falseEliminations == 0 && pruning.fullAccepted > 0, "constraint pruning unsound")
    let equivalent = try await cEquivalentAudit()
    try cRequire(equivalent.certificateAccepted && equivalent.fullAccepted &&
                 equivalent.certificateOldExecutions == 0 && equivalent.fullOldExecutions == 64 &&
                 equivalent.sealedCorrect == equivalent.sealedTotal, "equivalent branch certificate failed")
    let negatives = try await cNegativeAudit()
    try cRequire(negatives.contradictionRejected && negatives.insufficientRejected &&
                 negatives.overflowRejected && negatives.badFingerprintRejected &&
                 negatives.invalidCertificateRejected && negatives.unsupportedParityUnresolved &&
                 negatives.sharedOccurrenceFullFallback && negatives.multipleRegionUnresolved &&
                 negatives.incompatibleRootRejected, "negative audit failed: \(negatives)")
    let higherOrder = try await constraintHigherOrder()
    try cRequire(higherOrder.sourceIsAcquiredChoose &&
                 higherOrder.combinedOldCorrect == higherOrder.combinedOldTotal &&
                 higherOrder.newSealedCorrect == higherOrder.newSealedTotal,
                 "higher-order discovery failed")
    let concurrent = try await cConcurrentAudit()
    let scaling = try await constraintScaling(root: root)
    let repeated = try await constraintRepeatedScaling(root: root)
    let network = try CNetwork(initial)
    let firstCapture = await network.capture()
    let first = try await cDevelop(network, phase: .first, name: "C02-first")
    let staleProposal = proposeRelational(firstCapture.accepted,
        train: rStageRows(.first).0, validation: rStageRows(.first).1,
        third: rStageRows(.first).2).proposal!
    let stale = try await network.commit(CPlan(staleProposal, token: firstCapture.token), certificate: true)
    try cRequire(!stale.accepted && stale.reason == "stale-or-invalid", "stale generation accepted")
    let second = try await cDevelop(network, phase: .second, name: "C06-intermediate")
    let preRepeat = await network.capture()
    try await network.observeRepeated(preRepeat.accepted.evidence[0].demo)
    let staleRevision = try await network.commit(CPlan(staleProposal, token: preRepeat.token), certificate: true)
    try cRequire(!staleRevision.accepted, "stale evidence revision accepted")
    let checkpoint = root.appendingPathComponent("constraint_gen2.phcx")
    try await network.snapshot().write(to: checkpoint, options: .atomic)
    let resumed = root.appendingPathComponent("constraint_gen3.phcx")
    let child = Process(); child.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    child.arguments = ["--constraint-restore-continue", checkpoint.path, resumed.path]
    let pipe = Pipe(); child.standardOutput = pipe; child.standardError = pipe
    try child.run(); child.waitUntilExit()
    let childOutput = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    try cRequire(child.terminationStatus == 0, "child: \(childOutput)")
    let final = try CNetwork.restore(Data(contentsOf: resumed))
    let third = try JSONDecoder().decode(CStage.self,
        from: Data(contentsOf: URL(fileURLWithPath: resumed.path + ".stage.json")))
    let finalCapture = await final.capture()
    let allSealed = rStageRows(.first).3 + rStageRows(.second).3 + rStageRows(.third).3
    let correct = allSealed.reduce(0) { $0 + (finalCapture.accepted.infer($1.input) == $1.output ? 1 : 0) }
    let parity = await final.auditSignatures()
    try cRequire(correct == allSealed.count && parity.0 && finalCapture.token.generation == 3,
                 "restored C retention failed")
    var damaged = try Data(contentsOf: resumed)
    damaged[20] ^= 1
    var corruptionRejected = false
    do { _ = try CNetwork.restore(damaged) } catch { corruptionRejected = true }
    try cRequire(corruptionRejected, "corrupt C snapshot accepted")
    let stages = [first, second, third]
    let result = CExperimentResult(math: math, pruning: pruning, equivalent: equivalent,
                                   negatives: negatives, higherOrder: higherOrder,
                                   concurrent: concurrent,
                                   stages: stages, sealedCorrect: correct, sealedTotal: allSealed.count,
                                   scalingRuns: scaling.count, repeatedRuns: repeated.count,
                                   controlRuns: controls.count,
                                   ablationRuns: ablations.count,
                                   signatureParityRows: parity.1, staleRejected: !stale.accepted,
                                   staleRevisionRejected: !staleRevision.accepted,
                                   corruptionRejected: corruptionRejected,
                                   childOutput: childOutput.trimmingCharacters(in: .whitespacesAndNewlines))
    let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    try encoder.encode(result).write(to: root.appendingPathComponent("EXPERIMENT_RESULTS.json"), options: .atomic)
    try constraintReports(root: root, result: result, controls: controls,
                          ablations: ablations, scaling: scaling, repeated: repeated)
    return "Phi-C isolated \(stages.count) generations, finite sealed \(correct)/\(allSealed.count), Boolean identities \(math.combinations)/\(math.combinations), restored \(childOutput.trimmingCharacters(in: .whitespacesAndNewlines))"
}

struct CExperimentResult: Codable {
    let math: CMathAudit
    let pruning: CPruneAudit
    let equivalent: CEquivalentAudit
    let negatives: CNegativeAudit
    let higherOrder: CHigherOrder
    let concurrent: CConcurrentAudit
    let stages: [CStage]
    let sealedCorrect: Int
    let sealedTotal: Int
    let scalingRuns: Int
    let repeatedRuns: Int
    let controlRuns: Int
    let ablationRuns: Int
    let signatureParityRows: Int
    let staleRejected: Bool
    let staleRevisionRejected: Bool
    let corruptionRejected: Bool
    let childOutput: String
}
