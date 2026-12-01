import Foundation

// PHS-Evolution/PHS-Compute experimental execution plan. The original symbol
// frames and owner selection rule are unchanged; geometry remains provisional.
struct PrefixNode { let route: [PHS]; let parent: Int?; let operation: PHS }
struct PrefixState { let x: Int; let y: Int; let bit: UInt8 }
struct RouteRun { let scores: [Score]; let attempts: Int; let logicalStateBytes: Int }

func prefixPlan(depth: Int) -> [PrefixNode] {
    var level = PHS.allCases.map { [$0] }
    var routes = level
    if depth > 1 {
        for _ in 2...depth {
            level = level.flatMap { prefix in PHS.allCases.map { prefix + [$0] } }
            routes += level
        }
    }
    let index = Dictionary(uniqueKeysWithValues: routes.enumerated().map { ($0.element, $0.offset) })
    return routes.map { route in
        PrefixNode(route: route, parent: route.count == 1 ? nil : index[Array(route.dropLast())], operation: route.last!)
    }
}

func structuralRouteRun(plan: [PrefixNode], rows: [FunctionalGrid], backend: Compute, shared: Bool) -> RouteRun {
    let definitions = Dictionary(uniqueKeysWithValues: experimentalGridOperators.map { ($0.operation, $0) })
    var flags = [Int32](repeating: 0, count: plan.count * rows.count)
    var attempts = 0
    for (j, row) in rows.enumerated() {
        let initial = PrefixState(x: row.start.x, y: row.start.y,
                                  bit: row.cells[row.start.y * row.width + row.start.x])
        if shared {
            var states = [PrefixState?](repeating: nil, count: plan.count)
            for (i, node) in plan.enumerated() {
                guard let prior = node.parent.map({ states[$0] }) ?? initial else { continue }
                let op = definitions[node.operation]!
                attempts += 1
                let x = prior.x + op.dx, y = prior.y + op.dy
                guard x >= 0, x < row.width, y >= 0, y < row.height else { continue }
                let state = PrefixState(x: x, y: y, bit: row.cells[y * row.width + x])
                states[i] = state
                if state.bit == row.evaluatorAnswer { flags[i * rows.count + j] = 1 }
            }
        } else {
            for (i, node) in plan.enumerated() {
                var state = initial
                var valid = true
                for symbol in node.route {
                    let op = definitions[symbol]!
                    attempts += 1
                    let x = state.x + op.dx, y = state.y + op.dy
                    guard x >= 0, x < row.width, y >= 0, y < row.height else { valid = false; break }
                    state = PrefixState(x: x, y: y, bit: row.cells[y * row.width + x])
                }
                if valid && state.bit == row.evaluatorAnswer { flags[i * rows.count + j] = 1 }
            }
        }
    }
    let counts = backend.counts(flags, rows: plan.count, columns: rows.count)
    let scores = counts.map { Score(Int64($0 * 100), Int64(rows.count)) }
    let stateBytes = shared ? plan.count * MemoryLayout<PrefixState?>.stride : MemoryLayout<PrefixState>.stride
    return RouteRun(scores: scores, attempts: attempts, logicalStateBytes: stateBytes + flags.count * MemoryLayout<Int32>.stride)
}

func structuralReuseExperiment(root: URL, backend: Compute) throws -> String {
    let train = makeFunctionalRows(count: 96, seed: 0x5354525543545452, width: 7, height: 6,
                                   start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let validation = makeFunctionalRows(count: 48, seed: 0x5354525543545641, width: 7, height: 6,
                                        start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let sealed = makeFunctionalRows(count: 128, seed: 0x5354525543545345, width: 7, height: 6,
                                    start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let plan = prefixPlan(depth: 3)
    func measure(_ shared: Bool) -> (RouteRun, RouteRun, [Double]) {
        var durations: [Double] = []
        var firstA: RouteRun?; var firstB: RouteRun?
        for _ in 0..<21 {
            let begin = ContinuousClock.now
            let a = structuralRouteRun(plan: plan, rows: train, backend: backend, shared: shared)
            let b = structuralRouteRun(plan: plan, rows: validation, backend: backend, shared: shared)
            let d = begin.duration(to: .now).components
            durations.append(Double(d.seconds) * 1000 + Double(d.attoseconds) / 1e15)
            if firstA == nil { firstA = a; firstB = b }
        }
        return (firstA!, firstB!, durations)
    }
    let ordinary = measure(false), reused = measure(true)
    guard ordinary.0.scores == reused.0.scores, ordinary.1.scores == reused.1.scores else {
        throw EnginePersistenceError.invalidState
    }
    func chosen(_ trainScores: [Score], _ validScores: [Score]) -> (String, [PHS]) {
        let byName = Dictionary(uniqueKeysWithValues: plan.indices.map { i in
            (plan[i].route.map(\.label).joined(separator: "."), (trainScores[i] + validScores[i]) / 2)
        })
        let name = select(byName).winner
        return (name, plan.first { $0.route.map(\.label).joined(separator: ".") == name }!.route)
    }
    let winner = chosen(reused.0.scores, reused.1.scores)
    var sealedHits = 0
    for row in sealed {
        var grid = PHSBitGrid(cells: row.cells, width: row.width, start: row.start)
        let valid = winner.1.allSatisfy { grid.step($0) }
        if valid && grid.output == row.evaluatorAnswer { sealedHits += 1 }
    }
    let ordinaryMS = ordinary.2.sorted()[10], reusedMS = reused.2.sorted()[10]
    let ordinaryAttempts = ordinary.0.attempts + ordinary.1.attempts
    let reusedAttempts = reused.0.attempts + reused.1.attempts
    let csv = "backend,mode,candidates,examples,samples,median_ms,min_ms,max_ms,primitive_attempts,logical_temporary_bytes,selected_route,sealed_correct,sealed_total\n"
        + "\(backend.rawValue),ordinary,\(plan.count),144,21,\(ordinaryMS),\(ordinary.2.min()!),\(ordinary.2.max()!),\(ordinaryAttempts),\(ordinary.0.logicalStateBytes),\(winner.0),\(sealedHits),128\n"
        + "\(backend.rawValue),shared_prefix,\(plan.count),144,21,\(reusedMS),\(reused.2.min()!),\(reused.2.max()!),\(reusedAttempts),\(reused.0.logicalStateBytes),\(winner.0),\(sealedHits),128\n"
    try csv.write(to: root.appendingPathComponent("STRUCTURAL_REUSE_\(backend.rawValue.uppercased()).csv"), atomically: true, encoding: .utf8)
    return "\(backend.rawValue): \(ordinaryAttempts) ordinary vs \(reusedAttempts) shared primitive attempts; \(ordinaryMS) vs \(reusedMS) ms; scores identical; sealed \(sealedHits)/128; winner \(winner.0)"
}

// PHS-AI/PHS-Lab: task acquisition after independent subtask observations.
// Warm candidates are formed only from the routes learned on the two subtasks.
func adaptiveTaskExperiment(root: URL) async throws -> String {
    let firstTrain = makeFunctionalRows(count: 96, seed: 0x4144415054315452, width: 7, height: 6,
                                        start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 1, y: 0))
    let firstValid = makeFunctionalRows(count: 48, seed: 0x4144415054315641, width: 7, height: 6,
                                        start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 1, y: 0))
    let secondTrain = makeFunctionalRows(count: 96, seed: 0x4144415054325452, width: 7, height: 6,
                                         start: GridPosition(x: 2, y: 1), delta: GridPosition(x: 1, y: 1))
    let secondValid = makeFunctionalRows(count: 48, seed: 0x4144415054325641, width: 7, height: 6,
                                         start: GridPosition(x: 2, y: 1), delta: GridPosition(x: 1, y: 1))
    let a = FunctionalEngine(train: firstTrain, validation: firstValid, third: Array(firstValid.prefix(24)), maxDepth: 1)
    let b = FunctionalEngine(train: secondTrain, validation: secondValid, third: Array(secondValid.prefix(24)), maxDepth: 1)
    let foundA = await a.develop(), foundB = await b.develop()
    guard let opA = PHS.allCases.first(where: { $0.label == foundA.selected }),
          let opB = PHS.allCases.first(where: { $0.label == foundB.selected }),
          foundA.train == Score(100), foundB.train == Score(100) else { throw EnginePersistenceError.invalidState }
    let train = makeFunctionalRows(count: 96, seed: 0x4144415046495452, width: 7, height: 6,
                                   start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let validation = makeFunctionalRows(count: 48, seed: 0x4144415046495641, width: 7, height: 6,
                                        start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let sealed = makeFunctionalRows(count: 128, seed: 0x414441505345414c, width: 7, height: 6,
                                    start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let cold = prefixPlan(depth: 2)
    let warmRoutes = [[opA, opB], [opB, opA]]
    let warm = warmRoutes.map { PrefixNode(route: $0, parent: nil, operation: $0.last!) }
    let disabled = [[opA], [opB]].map { PrefixNode(route: $0, parent: nil, operation: $0.last!) }
    func measure(_ plan: [PrefixNode]) -> (name: String, hits: Int, attempts: Int, medianMS: Double) {
        var samples: [Double] = []; var result: (RouteRun, RouteRun)?
        for _ in 0..<21 {
            let begin = ContinuousClock.now
            let t = structuralRouteRun(plan: plan, rows: train, backend: .cpu, shared: false)
            let v = structuralRouteRun(plan: plan, rows: validation, backend: .cpu, shared: false)
            let d = begin.duration(to: .now).components
            samples.append(Double(d.seconds) * 1000 + Double(d.attoseconds) / 1e15)
            if result == nil { result = (t, v) }
        }
        let t = result!.0, v = result!.1
        let scores = Dictionary(uniqueKeysWithValues: plan.indices.map { i in
            (plan[i].route.map(\.label).joined(separator: "."), (t.scores[i] + v.scores[i]) / 2)
        })
        let selected = select(scores).winner
        let route = plan.first { $0.route.map(\.label).joined(separator: ".") == selected }!.route
        var hits = 0
        for row in sealed {
            var grid = PHSBitGrid(cells: row.cells, width: row.width, start: row.start)
            if route.allSatisfy({ grid.step($0) }) && grid.output == row.evaluatorAnswer { hits += 1 }
        }
        return (selected, hits, t.attempts + v.attempts, samples.sorted()[10])
    }
    let coldResult = measure(cold), warmResult = measure(warm), disabledResult = measure(disabled)
    guard coldResult.hits == 128, warmResult.hits == 128, disabledResult.hits < 128 else {
        throw EnginePersistenceError.invalidState
    }
    let csv = "mode,prior_candidates,final_candidates,final_candidate_primitive_attempts,median_discovery_ms,sealed_correct,sealed_total,selected_route\n"
        + "cold_exhaustive,0,\(cold.count),\(coldResult.attempts),\(coldResult.medianMS),\(coldResult.hits),128,\(coldResult.name)\n"
        + "prior_structures,12,\(warm.count),\(warmResult.attempts),\(warmResult.medianMS),\(warmResult.hits),128,\(warmResult.name)\n"
        + "evolution_disabled,12,\(disabled.count),\(disabledResult.attempts),\(disabledResult.medianMS),\(disabledResult.hits),128,\(disabledResult.name)\n"
        + "ordinary_sequential,12,\(warm.count),\(warmResult.attempts),\(warmResult.medianMS),\(warmResult.hits),128,\(warmResult.name)\n"
    try csv.write(to: root.appendingPathComponent("ADAPTIVE_TASK_CPU.csv"), atomically: true, encoding: .utf8)
    return "cold \(cold.count) candidates / \(coldResult.hits)/128; prior-structure \(warm.count) candidates plus 12 prior subtask candidates / \(warmResult.hits)/128; evolution-disabled \(disabledResult.hits)/128; sequential identical to warm"
}

// PHS-Compute: calibrate complete candidate scoring on the current workload.
func backendPolicyExperiment(root: URL) throws -> String {
    let train = makeFunctionalRows(count: 96, seed: 0x504f4c4943595452, width: 7, height: 6,
                                   start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let validation = makeFunctionalRows(count: 48, seed: 0x504f4c4943595641, width: 7, height: 6,
                                        start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let plan = prefixPlan(depth: 3)
    let backends: [Compute] = Compute.gpuAvailable ? [.cpu, .gpu] : [.cpu]
    var measured: [(Compute, Double, Double, Double, [Score])] = []
    for backend in backends {
        var timings: [Double] = [], scores: [Score] = []
        for _ in 0..<21 {
            let begin = ContinuousClock.now
            let a = structuralRouteRun(plan: plan, rows: train, backend: backend, shared: true)
            let b = structuralRouteRun(plan: plan, rows: validation, backend: backend, shared: true)
            let d = begin.duration(to: .now).components
            timings.append(Double(d.seconds) * 1000 + Double(d.attoseconds) / 1e15)
            scores = zip(a.scores, b.scores).map { ($0 + $1) / 2 }
        }
        measured.append((backend, timings.sorted()[10], timings.min()!, timings.max()!, scores))
    }
    if measured.count == 2 && measured[0].4 != measured[1].4 { throw EnginePersistenceError.invalidState }
    let chosen = measured.min { $0.1 < $1.1 }!.0
    var csv = "backend,samples,median_full_scoring_ms,min_ms,max_ms,candidate_count,selected_by_policy\n"
    for row in measured {
        csv += "\(row.0.rawValue),21,\(row.1),\(row.2),\(row.3),\(plan.count),\(row.0 == chosen)\n"
    }
    try csv.write(to: root.appendingPathComponent("BACKEND_POLICY.csv"), atomically: true, encoding: .utf8)
    return "calibrated full scoring on \(plan.count) routes; selected \(chosen.rawValue); exact CPU/GPU score parity \(measured.count == 2)"
}
