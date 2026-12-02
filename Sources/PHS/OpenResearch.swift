import Foundation

private func openRows(_ count: Int, seed: UInt64, dx: Int, dy: Int) -> [FunctionalGrid] {
    makeFunctionalRows(count: count, seed: seed, width: 9, height: 7,
                       start: GridPosition(x: 2, y: 3), delta: GridPosition(x: dx, y: dy))
}
private func demos(_ rows: [FunctionalGrid]) -> [AnonymousDemo] {
    rows.map { AnonymousDemo(input: FunctionalObservation(cells: $0.cells, width: $0.width, start: $0.start),
                             output: $0.expected) }
}
private func openStage(_ learner: OpenEndedLearner, name: String, cue: String,
                       dx: Int, dy: Int, seed: UInt64) throws -> (AcquiredRelation?, Int, Int, [FunctionalGrid]) {
    let train = openRows(64, seed: seed, dx: dx, dy: dy)
    let validation = openRows(32, seed: seed + 1, dx: dx, dy: dy)
    let third = openRows(16, seed: seed + 2, dx: dx, dy: dy)
    let sealed = openRows(128, seed: seed + 3, dx: dx, dy: dy)
    let relation = try learner.acquire(episode: name, context: cue, train: demos(train),
                                       validation: demos(validation), third: demos(third))
    let hits = sealed.filter { row in
        let input = FunctionalObservation(cells: row.cells, width: row.width, start: row.start)
        return learner.infer(input, context: cue) == row.expected
    }.count
    return (relation, hits, sealed.count, sealed)
}
private struct ControlResult {
    let winner: String; let hits: Int; let evaluations: Int; let operations: Int; let ms: Double
}
private func control(_ routes: [FunctionalRoute], train: [FunctionalGrid],
                     validation: [FunctionalGrid], third: [FunctionalGrid], sealed: [FunctionalGrid]) -> ControlResult {
    let start = ContinuousClock.now
    var scores: [String: Score] = [:], evaluations = 0, operations = 0
    func correct(_ route: FunctionalRoute, _ rows: [FunctionalGrid]) -> Int {
        rows.reduce(0) { sum, row in
            var grid = PHSBitGrid(cells: row.cells, width: row.width, start: row.start)
            var valid = true
            for op in route.symbols {
                operations += 1
                if !grid.step(op) { valid = false; break }
            }
            return sum + (valid && grid.output == row.expected ? 1 : 0)
        }
    }
    for route in routes {
        let t = correct(route, train), v = correct(route, validation)
        evaluations += train.count + validation.count
        let ts = Score(Int64(t * 100), Int64(train.count)), vs = Score(Int64(v * 100), Int64(validation.count))
        if (ts - vs).magnitude > thirdValidationThreshold {
            let h = correct(route, third); evaluations += third.count
            scores[route.identity] = (ts + vs + Score(Int64(h * 100), Int64(third.count))) / 3
        } else { scores[route.identity] = (ts + vs) / 2 }
    }
    let winner = select(scores).winner
    let route = routes.first { $0.identity == winner }!
    let hits = correct(route, sealed)
    let elapsed = start.duration(to: .now).components
    let ms = Double(elapsed.seconds) * 1000 + Double(elapsed.attoseconds) / 1e15
    return ControlResult(winner: winner, hits: hits, evaluations: evaluations, operations: operations, ms: ms)
}
private func coldRoutes(count: Int) -> [FunctionalRoute] {
    var rng = SeededRNG(state: 0x434f4c4453454152)
    var seen = Set(prefixPlan(depth: 3).map { $0.route.map(\.label).joined(separator: ".") })
    var result: [FunctionalRoute] = []
    while result.count < count {
        let length = 4 + rng.next(6)
        let route = FunctionalRoute(symbols: (0..<length).map { _ in PHS.allCases[rng.next(6)] })
        if seen.insert(route.identity).inserted { result.append(route) }
    }
    return result
}

func openExperiment(root: URL) throws -> String {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: root.appendingPathComponent("raw", isDirectory: true), withIntermediateDirectories: true)
    let learner = OpenEndedLearner()
    let clock = ContinuousClock.now
    let a = try openStage(learner, name: "episode-73", cue: "east twice", dx: 2, dy: 0, seed: 0x4f50454e41000001)
    print("open stage A: \(a.0?.route.identity ?? "none") \(a.1)/\(a.2)")
    let b = try openStage(learner, name: "episode-19", cue: "north once", dx: 0, dy: -1, seed: 0x4f50454e42000001)
    print("open stage B: \(b.0?.route.identity ?? "none") \(b.1)/\(b.2)")
    let priorEvaluations = learner.candidateEvaluations
    let priorOperations = learner.primitiveOperations
    let priorElapsed = clock.duration(to: .now).components
    let priorMS = Double(priorElapsed.seconds) * 1000 + Double(priorElapsed.attoseconds) / 1e15
    let c = try openStage(learner, name: "episode-42", cue: "four east then north", dx: 4, dy: -1, seed: 0x4f50454e43000001)
    print("open stage C: \(c.0?.route.identity ?? "none") \(c.1)/\(c.2)")
    func sparse(_ index: Int) -> AnonymousDemo {
        var cells = [UInt8](repeating: 0, count: 63); cells[index] = 1
        return AnonymousDemo(input: FunctionalObservation(cells: cells, width: 9,
                                                         start: GridPosition(x: 2, y: 3)), output: 0)
    }
    let overlapRejected: Bool
    do {
        let conflicting = AnonymousDemo(input: sparse(62).input, output: 1)
        _ = try OpenEndedLearner().acquire(episode: "overlap-probe", context: nil,
                                          train: [sparse(62)], validation: [conflicting], third: [sparse(60)])
        overlapRejected = false
    } catch { overlapRejected = true }
    let insufficient = try learner.acquire(episode: "episode-ambiguous", context: "unknown movement",
                                           train: [sparse(62)], validation: [sparse(61)], third: [sparse(60)]) == nil
    let duration = clock.duration(to: .now).components
    let ms = Double(duration.seconds) * 1000 + Double(duration.attoseconds) / 1e15
    let trainC = openRows(64, seed: 0x4f50454e43000001, dx: 4, dy: -1)
    let validC = openRows(32, seed: 0x4f50454e43000002, dx: 4, dy: -1)
    let thirdC = openRows(16, seed: 0x4f50454e43000003, dx: 4, dy: -1)
    let noRepeatedEvidence = Set(demos(trainC + validC + thirdC)).count == 112
    let fixedRoutes = prefixPlan(depth: 3).map { FunctionalRoute(symbols: $0.route) }
    let fixed = control(fixedRoutes, train: trainC, validation: validC, third: thirdC, sealed: c.3)
    let cold = control(fixedRoutes + coldRoutes(count: 1300), train: trainC, validation: validC, third: thirdC, sealed: c.3)
    let parts = [a.0!.route, b.0!.route]
    let sequences = (2...3).flatMap { length -> [FunctionalRoute] in
        (0..<(1 << length)).map { mask in
            FunctionalRoute(symbols: (0..<length).flatMap { position in
                parts[(mask >> position) & 1].symbols
            })
        }
    }
    let ordinary = control(sequences, train: trainC, validation: validC, third: thirdC, sealed: c.3)
    let frozen = try learner.snapshot()
    let input = FunctionalObservation(cells: c.3[0].cells, width: c.3[0].width, start: c.3[0].start)
    _ = learner.infer(input, context: "four east then north")
    let immutable = frozen == (try learner.snapshot())
    let restored = try OpenEndedLearner.restore(frozen)
    let restoreHits = c.3.filter { row in
        restored.infer(FunctionalObservation(cells: row.cells, width: row.width, start: row.start), context: "four east then north") == row.expected
    }.count
    let retained = [a, b].reduce(0) { sum, stage in
        sum + stage.3.filter { row in
            learner.infer(FunctionalObservation(cells: row.cells, width: row.width, start: row.start),
                          context: stage.0?.context) == row.expected
        }.count
    }
    let ambiguous = learner.infer(input) == nil
    let unknown = learner.infer(input, context: "unseen context") == nil
    let concatenate = IntrinsicRoute.apply(.diagonal, .left, .right)
    let reverse = IntrinsicRoute.apply(.back, .left, .right)
    let propagated = IntrinsicRoute.apply(.diagonal, concatenate, .right)
    let orderedDomain = concatenate.run("01", "10") == "0110" &&
        reverse.run("01", "10") == "1001" && propagated.run("01", "10") == "011010"
    let selected = c.0?.route.identity ?? "none"
    let generation = learner.state.events.filter { $0.kind == "combination_activation" }.count
    let csv = "control,sealed_correct,sealed_total,selected_route,candidate_evaluations,primitive_operations,elapsed_ms,persistent_bytes,prior_acquisition_included,measurement_basis\n"
        + "fixed_depth3,\(fixed.hits),128,\(fixed.winner),\(fixed.evaluations),\(fixed.operations),\(fixed.ms),NA,false,measured_new_task_only\n"
        + "cold_bounded_1300,\(cold.hits),128,\(cold.winner),\(cold.evaluations),\(cold.operations),\(cold.ms),NA,false,measured_new_task_only\n"
        + "direct_episode_lookup,\(c.1),128,\(selected),NA,NA,NA,NA,true,correctness_only_mapping_from_acquired_relation\n"
        + "ordinary_sequential_composition,\(ordinary.hits),128,\(ordinary.winner),\(priorEvaluations + ordinary.evaluations),\(priorOperations + ordinary.operations),\(priorMS + ordinary.ms),NA,true,measured_new_task_plus_prior_acquisition\n"
        + "ordinary_memoization,\(ordinary.hits),128,\(ordinary.winner),\(priorEvaluations + ordinary.evaluations),\(priorOperations + ordinary.operations),\(priorMS + ordinary.ms),NA,true,no_duplicate_rows_same_execution_as_sequence\n"
        + "reuse_acquired_components,\(ordinary.hits),128,\(ordinary.winner),\(priorEvaluations + ordinary.evaluations),\(priorOperations + ordinary.operations),\(priorMS + ordinary.ms),NA,true,same_sequence_algorithm\n"
        + "open_structural_development,\(c.1),128,\(selected),\(learner.candidateEvaluations),\(learner.primitiveOperations),\(ms),\(frozen.count),true,measured_all_acquisition\n"
    try csv.write(to: root.appendingPathComponent("STRUCTURAL_DEVELOPMENT_CONTROLS.csv"), atomically: true, encoding: .utf8)
    let result = "{\"prior_east\":\(a.1),\"prior_north\":\(b.1),\"retained_correct\":\(retained),\"new_correct\":\(c.1),\"fixed_correct\":\(fixed.hits),\"cold_correct\":\(cold.hits),\"ordinary_correct\":\(ordinary.hits),\"selected\":\"\(selected)\",\"generated_activations\":\(generation),\"candidate_evaluations\":\(learner.candidateEvaluations),\"primitive_operations\":\(learner.primitiveOperations),\"snapshot_bytes\":\(frozen.count),\"restored_correct\":\(restoreHits),\"ambiguous_abstained\":\(ambiguous),\"insufficient_demo_abstained\":\(insufficient),\"overlap_rejected\":\(overlapRejected),\"unknown_abstained\":\(unknown),\"frozen_unchanged\":\(immutable),\"ordered_bit_composition\":\(orderedDomain)}\n"
    try result.write(to: root.appendingPathComponent("EXPERIMENT_RESULTS.json"), atomically: true, encoding: .utf8)
    try frozen.write(to: root.appendingPathComponent("raw/open.phsx"))
    guard a.1 == 128, b.1 == 128, retained == 256, c.1 == 128, ordinary.hits == 128,
          noRepeatedEvidence,
          fixed.hits < 128, restoreHits == 128,
          ambiguous, insufficient, overlapRejected, unknown, immutable, orderedDomain, generation > 0 else { throw MemoryError.invalid }
    let continuing = learner
    let d = try openStage(continuing, name: "episode-88", cue: "four east", dx: 4, dy: 0,
                          seed: 0x4f50454e44000001)
    guard d.1 == 128 else { throw MemoryError.invalid }
    try continuing.snapshot().write(to: root.appendingPathComponent("raw/open.continued.phsx"))
    return result.trimmingCharacters(in: .whitespacesAndNewlines)
}

func openRestartRead(_ path: String) throws -> String {
    let data = try Data(contentsOf: URL(fileURLWithPath: path))
    let learner = try OpenEndedLearner.restore(data)
    let c = openRows(128, seed: 0x4f50454e43000004, dx: 4, dy: -1)
    let hits = c.filter { row in
        learner.infer(FunctionalObservation(cells: row.cells, width: row.width, start: row.start), context: "four east then north") == row.expected
    }.count
    guard hits == 128, try learner.snapshot() == data else { throw MemoryError.invalid }
    return "independent_process_restored=128/128;byte_identical=true"
}

func openRestartContinue(_ path: String, expected: String) throws -> String {
    let learner = try OpenEndedLearner.restore(Data(contentsOf: URL(fileURLWithPath: path)))
    let d = try openStage(learner, name: "episode-88", cue: "four east", dx: 4, dy: 0,
                          seed: 0x4f50454e44000001)
    let actual = try learner.snapshot()
    let reference = try Data(contentsOf: URL(fileURLWithPath: expected))
    guard d.1 == 128, actual == reference else { throw MemoryError.invalid }
    return "independent_process_continued=128/128;state_matches_uninterrupted=true"
}
