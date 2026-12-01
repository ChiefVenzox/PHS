import Darwin
import Foundation

// PHS-Lab/PHS-T resource experiment. No observations are dropped or merged.
func sustainedGrowthExperiment(root: URL) async throws -> String {
    let seedTrain = makeFunctionalRows(count: 8, seed: 0x5355535441494e31, width: 7, height: 6,
                                       start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let seedValid = makeFunctionalRows(count: 8, seed: 0x5355535441494e32, width: 7, height: 6,
                                       start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let sealed = makeFunctionalRows(count: 128, seed: 0x5355535441494e33, width: 7, height: 6,
                                    start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    var csv = "condition,observations_added,stored_train,active,archived,accepted_generation,baseline_bytes,continued_bytes,growth_bytes,learn_ms,seal_infer_ms,sealed_correct,peak_process_rss_bytes\n"
    for count in [100, 1000, 10000] {
        for unique in [false, true] {
            let engine = FunctionalEngine(train: seedTrain, validation: seedValid, third: Array(seedValid.prefix(4)))
            _ = await engine.develop()
            let baseline = try await engine.snapshot().count
            let newRows: [FunctionalGrid] = unique
                ? makeFunctionalRows(count: count, seed: UInt64(count) + 0x5355535400000000, width: 7, height: 6,
                                     start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
                : Array(repeating: seedTrain[0], count: count)
            let start = ContinuousClock.now
            _ = await engine.observeAndDevelop(newRows)
            let duration = start.duration(to: .now).components
            let learnMS = Double(duration.seconds) * 1000 + Double(duration.attoseconds) / 1e15
            let inferStart = ContinuousClock.now
            var correct = 0
            for row in sealed {
                let result = await engine.infer(FunctionalObservation(cells: row.cells, width: row.width, start: row.start), learnTokens: false)
                if result.output == row.evaluatorAnswer { correct += 1 }
            }
            let inferDuration = inferStart.duration(to: .now).components
            let inferMS = Double(inferDuration.seconds) * 1000 + Double(inferDuration.attoseconds) / 1e15
            let snapshot = try await engine.snapshot()
            let state = try decodeFunctionalSnapshot(snapshot)
            var usage = rusage()
            _ = getrusage(RUSAGE_SELF, &usage)
            let label = unique ? "new_patterns" : "identical_repeats"
            csv += "\(label),\(count),\(state.train.count),\(state.active.count),\(state.archive.reduce(0) { $0 + $1.count }),\(state.generation),\(baseline),\(snapshot.count),\(snapshot.count-baseline),\(learnMS),\(inferMS),\(correct),\(usage.ru_maxrss)\n"
        }
    }
    try csv.write(to: root.appendingPathComponent("SUSTAINED_GROWTH.csv"), atomically: true, encoding: .utf8)
    return "100/1000/10000 identical and new-pattern observations completed; actual PHFE sizes, process peak RSS, latencies and sealed accuracy recorded"
}
