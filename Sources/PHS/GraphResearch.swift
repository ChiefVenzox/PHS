import Darwin
import Foundation

private enum GFixture { case old, first, second }
private func graphRows(_ kind: GFixture, count: Int, seed: UInt64) -> [GDemo] {
    var rng = SeededRNG(state: seed)
    return (0..<count).map { _ in
        var cells = (0..<64).map { _ in UInt8(rng.next(2)) }
        cells[0] = kind == .first ? 1 : 0
        cells[2] = kind == .second ? 1 : 0
        let base = cells[10]
        let output: UInt8
        switch kind {
        case .old: output = base
        case .first: output = cells[1] == 1 ? cells[55] : base
        case .second: output = cells[3] == 1 ? cells[54] : base
        }
        return GDemo(input: FunctionalObservation(cells: cells, width: 8,
                                                 start: GridPosition(x: 0, y: 0)), output: output)
    }
}
private func graphHits(_ accepted: GAccepted, _ rows: [GDemo]) -> Int {
    rows.reduce(0) { $0 + (accepted.infer($1.input).value == $1.output ? 1 : 0) }
}
private func graphMS(_ duration: Duration) -> Double {
    let value = duration.components
    return Double(value.seconds) * 1000 + Double(value.attoseconds) / 1e15
}
private func routeControl(_ routes: [[PHS]], train: [GDemo], validation: [GDemo], sealed: [GDemo]) ->
    (winner: String, hits: Int, evaluations: Int, operations: Int, ms: Double) {
    let begin = ContinuousClock.now
    var scores: [String: Score] = [:], evaluated = 0, operations = 0
    func output(_ route: [PHS], _ row: GDemo) -> UInt8? {
        var grid = PHSBitGrid(cells: row.input.cells, width: row.input.width, start: row.input.start)
        for symbol in route {
            operations += 1
            guard grid.step(symbol) else { return nil }
        }
        return grid.output
    }
    for route in routes {
        let t = train.reduce(0) { $0 + (output(route, $1) == $1.output ? 1 : 0) }
        let v = validation.reduce(0) { $0 + (output(route, $1) == $1.output ? 1 : 0) }
        evaluated += train.count + validation.count
        scores[route.map(\.label).joined(separator: ".")] =
            (Score(Int64(t * 100), Int64(train.count)) + Score(Int64(v * 100), Int64(validation.count))) / 2
    }
    let winner = select(scores).winner
    let selected = routes.first { $0.map(\.label).joined(separator: ".") == winner }!
    let hits = sealed.reduce(0) { $0 + (output(selected, $1) == $1.output ? 1 : 0) }
    return (winner, hits, evaluated, operations, graphMS(begin.duration(to: .now)))
}
private func boundedSequentialRoutes(_ count: Int) -> [[PHS]] {
    var rng = SeededRNG(state: 0x4753455155454e43)
    var seen = Set(prefixPlan(depth: 3).map { $0.route.map(\.label).joined(separator: ".") })
    var routes: [[PHS]] = []
    while routes.count < count {
        let route = (0..<(4 + rng.next(6))).map { _ in PHS.allCases[rng.next(6)] }
        if seen.insert(route.map(\.label).joined(separator: ".")).inserted { routes.append(route) }
    }
    return routes
}
private actor GStartSignal {
    private var started = false
    private var done = false
    private var waiter: CheckedContinuation<Void, Never>?
    func markStarted() { started = true; waiter?.resume(); waiter = nil }
    func waitStarted() async {
        if started { return }
        await withCheckedContinuation { waiter = $0 }
    }
    func markDone() { done = true }
    func isDone() -> Bool { done }
}

func graphExperiment(root: URL) async throws -> String {
    try FileManager.default.createDirectory(at: root.appendingPathComponent("raw", isDirectory: true), withIntermediateDirectories: true)
    let oldTrain = graphRows(.old, count: 128, seed: 0x474f4c4430303031)
    let oldValid = graphRows(.old, count: 64, seed: 0x474f4c4430303032)
    let oldSealed = graphRows(.old, count: 128, seed: 0x474f4c4430303033)
    let firstTrain = graphRows(.first, count: 128, seed: 0x474e455731303031)
    let firstValid = graphRows(.first, count: 64, seed: 0x474e455731303032)
    let firstSealed = graphRows(.first, count: 128, seed: 0x474e455731303033)
    let secondTrain = graphRows(.second, count: 128, seed: 0x474e455732303031)
    let secondValid = graphRows(.second, count: 64, seed: 0x474e455732303032)
    let secondSealed = graphRows(.second, count: 128, seed: 0x474e455732303033)
    guard Set(oldTrain.map(\.input)).isDisjoint(with: Set(oldValid.map(\.input))),
          Set(firstTrain.map(\.input)).isDisjoint(with: Set(firstValid.map(\.input))),
          Set(secondTrain.map(\.input)).isDisjoint(with: Set(secondValid.map(\.input))) else { throw MemoryError.invalid }
    let network = try GNetwork(identity: "G-001", initialCell: 10, evidence: oldTrain + oldValid)
    let initial = await network.capture()
    guard graphHits(initial, oldSealed) == 128, graphHits(initial, firstSealed) < 128 else { throw MemoryError.invalid }
    let first = proposeGEvolution(initial, train: firstTrain, validation: firstValid)
    print("G stage 1 proposal: \(first.proposal?.edit.identity ?? "none") delta=\(first.delta.rawValue) candidates=\(first.candidates)")
    guard let p1 = first.proposal else { throw MemoryError.invalid }
    let c1 = try await network.commit(p1)
    let afterFirst = await network.capture()
    print("G stage 1 commit: \(c1.accepted) generation=\(afterFirst.generation) old=\(graphHits(afterFirst, oldSealed)) first=\(graphHits(afterFirst, firstSealed))")
    guard c1.accepted, afterFirst.identity == initial.identity, afterFirst.generation == 1,
          graphHits(afterFirst, oldSealed) == 128, graphHits(afterFirst, firstSealed) == 128,
          await network.unitCount() == 6 else { throw MemoryError.invalid }
    let repeated = proposeGEvolution(afterFirst, train: Array(repeating: firstTrain[0], count: 10_000),
                                     validation: Array(repeating: firstValid[0], count: 32))
    guard repeated.proposal == nil, repeated.delta == .repeated,
          await network.unitCount() == 6 else { throw MemoryError.invalid }
    var ablation = "condition,observations,delta,accepted_generation,unit_count,multiplicity,elapsed_ms\n"
    for (index, count) in [100, 1_000, 10_000].enumerated() {
        let begin = ContinuousClock.now
        for _ in 0..<count { _ = try await network.observeRepeated(firstTrain[index]) }
        let elapsed = graphMS(begin.duration(to: .now))
        let multiplicity = await network.observationMultiplicity(firstTrain[index])
        guard multiplicity == UInt64(count + 1), await network.unitCount() == 6 else { throw MemoryError.invalid }
        ablation += "identical_repeat,\(count),repeated,1,6,\(multiplicity!),\(elapsed)\n"
    }
    let conflicting = GDemo(input: firstTrain[0].input, output: 1 - firstTrain[0].output)
    let contradiction = proposeGEvolution(afterFirst, train: [conflicting] + Array(firstTrain.dropFirst()),
                                          validation: firstValid)
    let insufficient = proposeGEvolution(afterFirst, train: [firstTrain[0]], validation: [firstValid[0]])
    guard contradiction.delta == .contradiction, insufficient.delta == .insufficient else { throw MemoryError.invalid }
    ablation += "conflicting_label,1,contradiction,1,6,NA,NA\n"
    ablation += "one_demonstration,1,insufficient,1,6,NA,NA\n"
    try ablation.write(to: root.appendingPathComponent("ABLATION_RESULTS.csv"), atomically: true, encoding: .utf8)
    let firstSnapshot = try await network.snapshot()
    try firstSnapshot.write(to: root.appendingPathComponent("raw/generation1.phsg"))
    let stale = try await network.commit(p1)
    guard !stale.accepted, await network.unitCount() == 6 else { throw MemoryError.invalid }
    let bad = GProposal(baseGeneration: 1,
                        edit: GEdit(mode: 0, modeNewValue: 1, gate: 1,
                                    gateAlternativeValue: 1, alternative: 10),
                        newTrain: firstTrain, newValidation: firstValid, score: Score(100),
                        nearCount: 0, candidates: 1, evaluations: 0, primitiveOperations: 0,
                        proposalMS: 0, verificationMS: 0)
    let invalid = try await network.commit(bad)
    guard !invalid.accepted, await network.unitCount() == 6,
          try await network.snapshot() == firstSnapshot else { throw MemoryError.invalid }

    let beforeInference = ContinuousClock.now
    let beforeHits = (0..<1000).reduce(0) { sum, i in
        sum + (afterFirst.infer(firstSealed[i % firstSealed.count].input).value == firstSealed[i % firstSealed.count].output ? 1 : 0)
    }
    let noEvolutionMS = graphMS(beforeInference.duration(to: .now))
    let signal = GStartSignal()
    let concurrent = Task.detached(priority: .background) {
        await signal.markStarted()
        let result = proposeGEvolution(afterFirst, train: secondTrain, validation: secondValid)
        await signal.markDone()
        return result
    }
    await signal.waitStarted()
    let duringStart = ContinuousClock.now
    let duringHits = (0..<1000).reduce(0) { sum, i in
        sum + (afterFirst.infer(firstSealed[i % firstSealed.count].input).value == firstSealed[i % firstSealed.count].output ? 1 : 0)
    }
    let duringMS = graphMS(duringStart.duration(to: .now))
    let actuallyOverlapped = !(await signal.isDone())
    let second = await concurrent.value
    guard try await network.snapshot() == firstSnapshot else { throw MemoryError.invalid }
    print("G stage 2 proposal: \(second.proposal?.edit.identity ?? "none") delta=\(second.delta.rawValue) candidates=\(second.candidates)")
    guard let p2 = second.proposal else { throw MemoryError.invalid }
    let c2 = try await network.commit(p2)
    let final = await network.capture()
    print("G stage 2 commit: \(c2.accepted) generation=\(final.generation) old=\(graphHits(final, oldSealed)) first=\(graphHits(final, firstSealed)) second=\(graphHits(final, secondSealed))")
    guard c2.accepted, final.identity == initial.identity, final.generation == 2,
          graphHits(final, oldSealed) == 128, graphHits(final, firstSealed) == 128,
          graphHits(final, secondSealed) == 128, beforeHits == 1000, duringHits == 1000,
          await network.unitCount() == 11 else { throw MemoryError.invalid }
    let finalSnapshot = try await network.snapshot()
    try finalSnapshot.write(to: root.appendingPathComponent("raw/generation2.phsg"))
    let restored = try GNetwork.restore(finalSnapshot)
    let recovered = await restored.capture()
    guard recovered.generation == 2, graphHits(recovered, secondSealed) == 128,
          try await restored.snapshot() == finalSnapshot else { throw MemoryError.invalid }
    let rollbackCopy = try GNetwork.restore(finalSnapshot)
    guard try await rollbackCopy.rollbackLast() else { throw MemoryError.invalid }
    let rolled = await rollbackCopy.capture()
    guard rolled.generation == 1, rolled.identity == initial.identity,
          graphHits(rolled, oldSealed) == 128, graphHits(rolled, firstSealed) == 128,
          await rollbackCopy.unitCount() == 11, await rollbackCopy.inactiveCount() == 1 else { throw MemoryError.invalid }
    let rolledBytes = try await rollbackCopy.snapshot()
    guard try await GNetwork.restore(rolledBytes).snapshot() == rolledBytes else { throw MemoryError.invalid }
    let fixedRoutes = prefixPlan(depth: 3).map(\.route)
    let fixed = routeControl(fixedRoutes, train: firstTrain, validation: firstValid, sealed: firstSealed)
    let sequential = routeControl(fixedRoutes + boundedSequentialRoutes(208),
                                  train: firstTrain, validation: firstValid, sealed: firstSealed)
    let open = OpenEndedLearner()
    func asAnonymous(_ rows: [GDemo]) -> [AnonymousDemo] {
        rows.map { AnonymousDemo(input: $0.input, output: $0.output) }
    }
    _ = try open.acquire(episode: "conditional", context: nil,
                         train: asAnonymous(firstTrain), validation: asAnonymous(firstValid),
                         third: asAnonymous(graphRows(.first, count: 32, seed: 0x474e455731303034)))
    let openHits = firstSealed.reduce(0) { $0 + (open.infer($1.input, episode: "conditional") == $1.output ? 1 : 0) }
    let ordinary = try GNetwork(identity: "G-001", initialCell: 10, evidence: oldTrain + oldValid)
    let ordinaryFirst = proposeGEvolution(await ordinary.capture(), train: firstTrain, validation: firstValid)
    guard let op1 = ordinaryFirst.proposal else { throw MemoryError.invalid }
    let oc1 = try await ordinary.commit(op1)
    guard oc1.accepted else { throw MemoryError.invalid }
    for (index, count) in [100, 1_000, 10_000].enumerated() {
        for _ in 0..<count { _ = try await ordinary.observeRepeated(firstTrain[index]) }
    }
    let ordinarySecond = proposeGEvolution(await ordinary.capture(), train: secondTrain, validation: secondValid)
    guard let op2 = ordinarySecond.proposal else { throw MemoryError.invalid }
    let oc2 = try await ordinary.commit(op2)
    guard oc2.accepted else { throw MemoryError.invalid }
    let ordinaryMS = op1.proposalMS + op1.verificationMS + oc1.commitMS +
        op2.proposalMS + op2.verificationMS + oc2.commitMS
    let graphStageMS = p1.proposalMS + p1.verificationMS + c1.commitMS +
        p2.proposalMS + p2.verificationMS + c2.commitMS
    let ordinaryState = try await ordinary.snapshot()
    guard ordinaryState == finalSnapshot, graphHits(await ordinary.capture(), secondSealed) == 128 else {
        throw MemoryError.invalid
    }
    let controls = "control,first_sealed,second_sealed,proposal_candidates,candidate_evaluations,primitive_operations,elapsed_ms,snapshot_bytes,measurement_basis\n"
        + "fixed_depth3,\(fixed.hits),NA,258,\(fixed.evaluations),\(fixed.operations),\(fixed.ms),NA,measured_new_task_only\n"
        + "open_ended_learner,\(openHits),NA,NA,\(open.candidateEvaluations),\(open.primitiveOperations),NA,\((try open.snapshot()).count),measured_new_task_only\n"
        + "ordinary_sequential,\(sequential.hits),NA,466,\(sequential.evaluations),\(sequential.operations),\(sequential.ms),NA,measured_new_task_only\n"
        + "ordinary_memoization,\(sequential.hits),NA,466,\(sequential.evaluations),\(sequential.operations),\(sequential.ms),NA,no_duplicate_rows_same_sequence_execution\n"
        + "ordinary_graph_and_local_sharing,128,128,\(op1.candidates + op2.candidates),\(op1.evaluations + op2.evaluations + oc1.verifiedRows + oc2.verifiedRows),\(op1.primitiveOperations + op2.primitiveOperations + oc1.primitiveOperations + oc2.primitiveOperations),\(ordinaryMS),\(ordinaryState.count),independent_identical_algorithm_stage_components\n"
        + "PHS_G,128,128,\(p1.candidates + p2.candidates),\(p1.evaluations + p2.evaluations + c1.verifiedRows + c2.verifiedRows),\(p1.primitiveOperations + p2.primitiveOperations + c1.primitiveOperations + c2.primitiveOperations),\(graphStageMS),\(finalSnapshot.count),same_ordinary_graph_algorithm_stage_components\n"
    try controls.write(to: root.appendingPathComponent("FUNCTIONAL_CONTROLS.csv"), atomically: true, encoding: .utf8)
    var samples = "stage,sample,proposal_ms,verification_ms,commit_ms,total_ms\n"
    var firstSamples: [Double] = [], secondSamples: [Double] = []
    for sample in 0..<21 {
        let candidate1 = proposeGEvolution(initial, train: firstTrain, validation: firstValid)
        guard let proposal1 = candidate1.proposal, proposal1.edit == p1.edit else { throw MemoryError.invalid }
        let trial1 = try GNetwork(identity: "G-001", initialCell: 10, evidence: oldTrain + oldValid)
        let accepted1 = try await trial1.commit(proposal1)
        guard accepted1.accepted else { throw MemoryError.invalid }
        let sum1 = proposal1.proposalMS + proposal1.verificationMS + accepted1.commitMS
        samples += "first,\(sample),\(proposal1.proposalMS),\(proposal1.verificationMS),\(accepted1.commitMS),\(sum1)\n"
        firstSamples.append(sum1)
        let candidate2 = proposeGEvolution(afterFirst, train: secondTrain, validation: secondValid)
        guard let proposal2 = candidate2.proposal, proposal2.edit == p2.edit else { throw MemoryError.invalid }
        let trial2 = try GNetwork.restore(firstSnapshot)
        let accepted2 = try await trial2.commit(proposal2)
        guard accepted2.accepted else { throw MemoryError.invalid }
        let sum2 = proposal2.proposalMS + proposal2.verificationMS + accepted2.commitMS
        samples += "second,\(sample),\(proposal2.proposalMS),\(proposal2.verificationMS),\(accepted2.commitMS),\(sum2)\n"
        secondSamples.append(sum2)
    }
    try samples.write(to: root.appendingPathComponent("PERFORMANCE_SAMPLES.csv"), atomically: true, encoding: .utf8)
    func summary(_ name: String, _ values: [Double]) -> String {
        let sorted = values.sorted()
        return "\(name),21,\(sorted[10]),\(sorted[19]),\(sorted[0]),\(sorted[20])\n"
    }
    let performance = "stage,samples,median_total_ms,p95_total_ms,min_total_ms,max_total_ms\n"
        + summary("first", firstSamples) + summary("second", secondSamples)
    try performance.write(to: root.appendingPathComponent("PERFORMANCE_SUMMARY.csv"), atomically: true, encoding: .utf8)
    let csv = "stage,base_generation,accepted_generation,mode,gate,alternative,candidates,near_eight,candidate_evaluations,proposal_primitive_operations,commit_verified_rows,commit_primitive_operations,proposal_ms,verification_ms,commit_ms,added_units,total_units,old_sealed,first_sealed,second_sealed,snapshot_bytes\n"
        + "first,0,1,\(p1.edit.mode),\(p1.edit.gate),\(p1.edit.alternative),\(p1.candidates),\(p1.nearCount),\(p1.evaluations),\(p1.primitiveOperations),\(c1.verifiedRows),\(c1.primitiveOperations),\(p1.proposalMS),\(p1.verificationMS),\(c1.commitMS),\(c1.newUnits),6,128,128,NA,\(firstSnapshot.count)\n"
        + "second,1,2,\(p2.edit.mode),\(p2.edit.gate),\(p2.edit.alternative),\(p2.candidates),\(p2.nearCount),\(p2.evaluations),\(p2.primitiveOperations),\(c2.verifiedRows),\(c2.primitiveOperations),\(p2.proposalMS),\(p2.verificationMS),\(c2.commitMS),\(c2.newUnits),11,128,128,128,\(finalSnapshot.count)\n"
    try csv.write(to: root.appendingPathComponent("EVOLUTION_BENCHMARKS.csv"), atomically: true, encoding: .utf8)
    let json = "{\"identity\":\"\(final.identity)\",\"generation\":2,\"old_retained\":128,\"first_retained\":128,\"second_correct\":128,\"first_edit\":\"\(p1.edit.identity)\",\"second_edit\":\"\(p2.edit.identity)\",\"repeated_delta\":\"\(repeated.delta.rawValue)\",\"stale_rejected\":true,\"inference_without_evolution_ms\":\(noEvolutionMS),\"inference_during_evolution_ms\":\(duringMS),\"overlap_observed\":\(actuallyOverlapped),\"snapshot_bytes\":\(finalSnapshot.count),\"restored_equal\":true}\n"
    try json.write(to: root.appendingPathComponent("EXPERIMENT_RESULTS.json"), atomically: true, encoding: .utf8)
    print(try graphScalingExperiment(root: root))
    return json.trimmingCharacters(in: .whitespacesAndNewlines)
}

func graphRestartContinue(_ firstPath: String, expectedPath: String) async throws -> String {
    let first = try Data(contentsOf: URL(fileURLWithPath: firstPath))
    let network = try GNetwork.restore(first)
    let snapshot = await network.capture()
    let proposal = proposeGEvolution(snapshot,
                                     train: graphRows(.second, count: 128, seed: 0x474e455732303031),
                                     validation: graphRows(.second, count: 64, seed: 0x474e455732303032))
    guard let edit = proposal.proposal, try await network.commit(edit).accepted else { throw MemoryError.invalid }
    let expected = try Data(contentsOf: URL(fileURLWithPath: expectedPath))
    guard try await network.snapshot() == expected else { throw MemoryError.invalid }
    return "PHSG independent-process continuation byte-identical; generation=2"
}
