import CryptoKit
import Foundation

// Experimental-only executable grid task. This does not redefine Path.run or the
// original PHS symbol frames. Labels are retained by the experiment harness and
// are never passed to inference calls.
// Component attribution: PHS-AI cycle; PHS-T encoding; PHS-O evidence scoring;
// PHS-Sync experimental geometry; PHS-Evolution controls; PHS-Compute aggregation;
// PHS-Lab deterministic experiments and reports.
struct FunctionalGrid: Codable, Hashable, Sendable {
    let cells: [UInt8]
    let width: Int
    let start: GridPosition
    let target: GridPosition
    let expected: UInt8 // evaluator-only; stripped before engine inference
    var height: Int { cells.count / width }
    var encodedInput: String {
        "grid|\(width)x\(height)|\(start.x),\(start.y)|" + cells.map(String.init).joined()
    }
    var evaluatorAnswer: UInt8 { cells[target.y * width + target.x] }
}
struct FunctionalObservation: Codable, Hashable, Sendable {
    let cells: [UInt8]; let width: Int; let start: GridPosition
    var height: Int { width > 0 ? cells.count / width : 0 }
    var valid: Bool {
        width > 0 && !cells.isEmpty && cells.count % width == 0 && cells.allSatisfy({ $0 <= 1 }) &&
        start.x >= 0 && start.x < width && start.y >= 0 && start.y < cells.count / width
    }
    var encodedInput: String { "grid|\(width)x\(height)|\(start.x),\(start.y)|" + cells.map(String.init).joined() }
}
struct FunctionalRoute: Codable, Equatable, Hashable, Sendable {
    let symbols: [PHS]
    var identity: String { symbols.map(\.label).joined(separator: ".") }
    var orderedBits: [UInt8] { symbols.flatMap { frame in (0..<Int(frame.frame.length)).reversed().map { UInt8((frame.frame.bits >> $0) & 1) } } }
}
struct FunctionalRouteRecord: Codable, Sendable {
    let route: FunctionalRoute; let confidence: Score; let train: Score; let validation: Score
}
struct FunctionalPersistentState: Codable, Sendable {
    let format: String; let tokenizer: TokenizerPersistentState
    let directionalDefinitions: [DirectionalOperatorDefinition]
    let active: [FunctionalRouteRecord]; let archive: [[FunctionalRouteRecord]]
    let temporalInputRoutes: [Route]
    let train: [FunctionalGrid]; let validation: [FunctionalGrid]; let third: [FunctionalGrid]
    let maxDepth: Int; let backend: Compute; let generation: Int; let revision: Int
}
struct FunctionalCycleResult: Sendable {
    let output: UInt8?; let selected: String?; let structuralValidity: Bool
    let observationalConsistency: Score; let internalConfidence: Score?
    let temporalRouteCount: Int; let verifiedTokenFields: Int; let thirdChecks: Int
}

actor FunctionalEngine {
    private var tokenizer = Tokenizer()
    private var evidenceTrain: [FunctionalGrid]
    private var evidenceValidation: [FunctionalGrid]
    private var evidenceThird: [FunctionalGrid]
    private var candidates: [FunctionalRouteRecord] = []
    private var archive: [[FunctionalRouteRecord]] = []
    private var lastRoutes: [Route] = []
    private var generation = 0
    private var revision = 0
    private let maxDepth: Int
    private let backend: Compute

    init(train: [FunctionalGrid], validation: [FunctionalGrid], third: [FunctionalGrid], maxDepth: Int = 3, backend: Compute = .cpu) {
        precondition(!train.isEmpty && !validation.isEmpty && !third.isEmpty && (1...4).contains(maxDepth))
        evidenceTrain = train; evidenceValidation = validation; evidenceThird = third
        self.maxDepth = maxDepth; self.backend = backend
    }
    private init(restoring state: FunctionalPersistentState, tokenizer: Tokenizer) {
        self.tokenizer = tokenizer
        evidenceTrain = state.train; evidenceValidation = state.validation; evidenceThird = state.third
        candidates = state.active; archive = state.archive; lastRoutes = state.temporalInputRoutes
        maxDepth = state.maxDepth; backend = state.backend; generation = state.generation; revision = state.revision
    }
    static func restore(snapshot data: Data) throws -> FunctionalEngine {
        let state = try decodeFunctionalSnapshot(data)
        let tokenizer = try Tokenizer(restoring: state.tokenizer)
        return FunctionalEngine(restoring: state, tokenizer: tokenizer)
    }

    private func allRoutes() -> [FunctionalRoute] {
        var level = PHS.allCases.map { FunctionalRoute(symbols: [$0]) }
        var result = level
        if maxDepth > 1 {
            for _ in 2...maxDepth {
                level = level.flatMap { prefix in PHS.allCases.map { FunctionalRoute(symbols: prefix.symbols + [$0]) } }
                result.append(contentsOf: level)
            }
        }
        return result
    }
    private func run(_ route: FunctionalRoute, cells: [UInt8], width: Int, start: GridPosition) -> UInt8? {
        guard width > 0, cells.count % width == 0, cells.allSatisfy({ $0 <= 1 }),
              start.x >= 0, start.x < width, start.y >= 0, start.y < cells.count / width else { return nil }
        var machine = PHSBitGrid(cells: cells, width: width, start: start)
        for symbol in route.symbols where !machine.step(frame: symbol.frame) { return nil }
        return machine.output
    }
    private func accuracy(_ route: FunctionalRoute, rows: [FunctionalGrid]) -> Score {
        let correct = rows.reduce(into: 0) { total, row in
            if run(route, cells: row.cells, width: row.width, start: row.start) == row.evaluatorAnswer { total += 1 }
        }
        return Score(Int64(correct * 100), Int64(rows.count))
    }
    private func batchAccuracy(_ routes: [FunctionalRoute], rows: [FunctionalGrid]) -> [Score] {
        let flags = routes.flatMap { route in rows.map { row in
            run(route, cells: row.cells, width: row.width, start: row.start) == row.evaluatorAnswer ? Int32(1) : Int32(0)
        }}
        return backend.counts(flags, rows: routes.count, columns: rows.count).map {
            Score(Int64($0 * 100), Int64(rows.count))
        }
    }
    private func observations(_ route: FunctionalRoute, rows: [FunctionalGrid]) -> [UInt8?] {
        rows.map { run(route, cells: $0.cells, width: $0.width, start: $0.start) }
    }
    func develop() -> (evaluated: Int, selected: String, train: Score, validation: Score, near: Int, thirdScored: Int) {
        // PHS-Sync: route proposals are generated from the six unchanged PHS frames.
        // PHS-T: ordered bit composition, tokenization, T64 route, and both 32-bit checks.
        let routes = allRoutes()
        var trainScores: [FunctionalRoute: Score] = [:]
        var validationScores: [FunctionalRoute: Score] = [:]
        var finalScores: [FunctionalRoute: Score] = [:]
        var encoded = Set<UInt32>()
        for row in evidenceTrain {
            let ids = tokenizer.encode(row.encodedInput, learn: true)
            for id in ids {
                let packed = tokenizer.conversion(id)
                let verified = tokenizer.verify(packed, expected: id)
                precondition(!verified.third && UInt32(truncatingIfNeeded: verified.value) == id)
                let address = tokenizer.routeKey(id)
                precondition(tokenizer.resolve(address) == id)
                encoded.insert(id)
            }
        }
        // Validation can affect candidate selection, but its inputs must not
        // teach persistent compositions or allocate persistent route identities.
        var validationTokenizer = tokenizer
        for row in evidenceValidation {
            let ids = validationTokenizer.encode(row.encodedInput, learn: false)
            for id in ids {
                let packed = validationTokenizer.conversion(id)
                let verified = validationTokenizer.verify(packed, expected: id)
                precondition(!verified.third && UInt32(truncatingIfNeeded: verified.value) == id)
                let address = validationTokenizer.routeKey(id)
                precondition(validationTokenizer.resolve(address) == id)
                encoded.insert(id)
            }
        }
        let trainBatch = batchAccuracy(routes, rows: evidenceTrain)
        let validationBatch = batchAccuracy(routes, rows: evidenceValidation)
        var thirdCount = 0
        for route in routes.indices {
            let candidate = routes[route]
            trainScores[candidate] = trainBatch[route]
            validationScores[candidate] = validationBatch[route]
            if (trainBatch[route] - validationBatch[route]).magnitude > thirdValidationThreshold {
                finalScores[candidate] = (trainBatch[route] + validationBatch[route] + accuracy(candidate, rows: evidenceThird)) / 3
                thirdCount += 1
            } else {
                finalScores[candidate] = (trainBatch[route] + validationBatch[route]) / 2
            }
        }
        let weighted = Dictionary(uniqueKeysWithValues: routes.map { route in
            (route.identity, finalScores[route]!)
        })
        let picked = select(weighted)
        let selected = routes.first { $0.identity == picked.winner }!
        let developed: [FunctionalRouteRecord] = picked.near.compactMap { id in
            guard let route = routes.first(where: { $0.identity == id }) else { return nil }
            return FunctionalRouteRecord(route: route, confidence: weighted[id]!, train: trainScores[route]!, validation: validationScores[route]!)
        }
        if !candidates.isEmpty, candidates.map({ $0.route.identity }) != developed.map({ $0.route.identity }) {
            archive.append(candidates)
            generation += 1
        }
        candidates = developed
        revision += 1
        _ = encoded // Retained through tokenizer state; count is available in cycle records.
        return (routes.count, selected.identity, trainScores[selected]!, validationScores[selected]!, candidates.count, thirdCount)
    }
    func observeAndDevelop(_ additionalTraining: [FunctionalGrid]) -> (evaluated: Int, selected: String, train: Score, validation: Score, near: Int, thirdScored: Int) {
        precondition(!additionalTraining.isEmpty)
        evidenceTrain.append(contentsOf: additionalTraining)
        revision += 1
        return develop()
    }
    // Read-only expanded-evidence oracle for the isolated memory experiment.
    func scoringAudit() -> (train: [Score], validation: [Score], final: [Score], near: [String], thirdScored: Int) {
        let routes = allRoutes()
        let train = batchAccuracy(routes, rows: evidenceTrain)
        let validation = batchAccuracy(routes, rows: evidenceValidation)
        var final: [Score] = [], thirdScored = 0
        for i in routes.indices {
            if (train[i] - validation[i]).magnitude > thirdValidationThreshold {
                final.append((train[i] + validation[i] + accuracy(routes[i], rows: evidenceThird)) / 3)
                thirdScored += 1
            } else { final.append((train[i] + validation[i]) / 2) }
        }
        let scores = Dictionary(uniqueKeysWithValues: zip(routes.map(\.identity), final))
        return (train, validation, final, select(scores).near, thirdScored)
    }
    func infer(_ input: FunctionalObservation, learnTokens: Bool = true) -> FunctionalCycleResult {
        guard input.valid else {
            return FunctionalCycleResult(output: nil, selected: nil, structuralValidity: false,
                observationalConsistency: Score(0), internalConfidence: nil,
                temporalRouteCount: 0, verifiedTokenFields: 0, thirdChecks: 0)
        }
        let text = input.encodedInput
        // A frozen inference uses an ephemeral tokenizer value. Address checks may
        // assign logical routes locally, but no persistent learning state changes.
        var inspectedTokenizer = tokenizer
        let ids = inspectedTokenizer.encode(text, learn: learnTokens)
        var routed: [Route] = [], thirdChecks = 0
        for id in ids {
            let key = inspectedTokenizer.routeKey(id)
            let packed = inspectedTokenizer.conversion(id)
            let result = inspectedTokenizer.verify(packed, expected: id)
            precondition(UInt32(truncatingIfNeeded: result.value) == id)
            if result.third { thirdChecks += 1 }
            routed.append(key)
        }
        if learnTokens { tokenizer = inspectedTokenizer; lastRoutes = routed }
        let decoded = inspectedTokenizer.decode(routed.compactMap { inspectedTokenizer.resolve($0) })
        let structurallyValid = splitInput(decoded).count == 4 && input.valid
        guard structurallyValid, !candidates.isEmpty else {
            return FunctionalCycleResult(output: nil, selected: nil, structuralValidity: false,
                observationalConsistency: Score(0), internalConfidence: nil,
                temporalRouteCount: routed.count, verifiedTokenFields: ids.count * 2, thirdChecks: thirdChecks)
        }
        // Bmax/K remains the owner selection rule. All candidates within eight points
        // are retained. Inference tie-break is the same deterministic route identity.
        let eligible = candidates.compactMap { record -> (FunctionalRouteRecord, UInt8)? in
            guard let output = run(record.route, cells: input.cells, width: input.width, start: input.start) else { return nil }
            return (record, output)
        }.sorted { a, b in
            a.0.confidence == b.0.confidence ? a.0.route.identity < b.0.route.identity : a.0.confidence > b.0.confidence
        }
        guard let best = eligible.first else {
            return FunctionalCycleResult(output: nil, selected: nil, structuralValidity: false,
                observationalConsistency: Score(0), internalConfidence: nil,
                temporalRouteCount: routed.count, verifiedTokenFields: ids.count * 2, thirdChecks: thirdChecks)
        }
        let outputs = eligible.map(\.1)
        let agree = outputs.filter { $0 == outputs.first }.count
        return FunctionalCycleResult(output: best.1,
            selected: best.0.route.identity, structuralValidity: true,
            observationalConsistency: Score(Int64(agree * 100), Int64(max(eligible.count, 1))),
            internalConfidence: best.0.confidence, temporalRouteCount: routed.count,
            verifiedTokenFields: ids.count * 2, thirdChecks: thirdChecks)
    }
    func evolve() -> (copied: Bool, combined: Int, accepted: Int, previousCapabilityPreserved: Bool) {
        // Copy, exact relation union, and sequential concatenation are explicit controls.
        // Every composition already belongs to exhaustive depth<=maxDepth enumeration;
        // this integration therefore records whether a new capability was actually added.
        let previous = candidates
        guard previous.count >= 2 else { return (false, 0, 0, true) }
        let copied = previous.map { FunctionalRouteRecord(route: $0.route, confidence: $0.confidence, train: $0.train, validation: $0.validation) }
        let combinations = previous.flatMap { lhs in previous.compactMap { rhs -> FunctionalRoute? in
            let symbols = lhs.route.symbols + rhs.route.symbols
            guard symbols.count <= maxDepth else { return nil }
            return FunctionalRoute(symbols: symbols)
        }}
        var unique = Set(previous.map { $0.route.identity })
        let newCombinations = combinations.filter { unique.insert($0.identity).inserted }
        let priorMax = previous.map(\.confidence).max() ?? Score(0)
        let proposed = newCombinations.map { route in
            let t = accuracy(route, rows: evidenceTrain), v = accuracy(route, rows: evidenceValidation)
            return FunctionalRouteRecord(route: route, confidence: (t + v) / 2, train: t, validation: v)
        }
        let accepted = proposed.filter { $0.confidence > priorMax }
        candidates = copied
        if !accepted.isEmpty { archive.append(previous); candidates += accepted; generation += 1; revision += 1 }
        // Given complete enumeration at the same maximum depth, a concatenation cannot
        // create a previously unavailable route. Any score gain here is search scope only.
        let preserves = previous.allSatisfy { old in candidates.contains { $0.route.identity == old.route.identity } }
        return (true, newCombinations.count, accepted.count, preserves)
    }
    func snapshot() throws -> Data {
        let state = FunctionalPersistentState(format: "PHS-V0.1-Functional-Experimental-1",
            tokenizer: tokenizer.persistentState, directionalDefinitions: experimentalGridOperators,
            active: candidates, archive: archive, temporalInputRoutes: lastRoutes,
            train: evidenceTrain, validation: evidenceValidation, third: evidenceThird,
            maxDepth: maxDepth, backend: backend, generation: generation, revision: revision)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let payload = try encoder.encode(state)
        var result = Data([0x50, 0x48, 0x46, 0x45]); appendEngineInteger(UInt64(payload.count), to: &result)
        result.append(payload); result.append(contentsOf: SHA256.hash(data: payload))
        return result
    }
    func storageCount() -> Int { tokenizer.persistentState.compositions.count + tokenizer.persistentState.temporalRoutes.count + candidates.count + archive.reduce(0) { $0 + $1.count } }
}

func decodeFunctionalSnapshot(_ data: Data) throws -> FunctionalPersistentState {
    guard data.count >= 44, Array(data.prefix(4)) == [0x50, 0x48, 0x46, 0x45] else { throw EnginePersistenceError.malformed }
    let length = data[4..<12].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
    guard let count = Int(exactly: length), count == data.count - 44 else { throw EnginePersistenceError.malformed }
    let payload = Data(data[12..<(12 + count)])
    let checksum = Data(data[(12 + count)..<(44 + count)])
    guard Data(SHA256.hash(data: payload)) == checksum else { throw EnginePersistenceError.checksumMismatch }
    let state: FunctionalPersistentState
    do { state = try JSONDecoder().decode(FunctionalPersistentState.self, from: payload) }
    catch { throw EnginePersistenceError.malformed }
    let allEvidence = state.train + state.validation + state.third
    let tokenizer = try? Tokenizer(restoring: state.tokenizer)
    let idTimes = Dictionary(uniqueKeysWithValues: state.tokenizer.temporalRoutes.map { ($0.id, $0.time) })
    guard state.format == "PHS-V0.1-Functional-Experimental-1",
          state.directionalDefinitions == experimentalGridOperators,
          (1...4).contains(state.maxDepth), state.generation >= 0, state.revision >= 0,
          !state.train.isEmpty, !state.validation.isEmpty, !state.third.isEmpty, !state.active.isEmpty,
          state.active.allSatisfy({ !$0.route.symbols.isEmpty && $0.route.symbols.count <= state.maxDepth }),
          state.archive.flatMap({ $0 }).allSatisfy({ !$0.route.symbols.isEmpty && $0.route.symbols.count <= state.maxDepth }),
          tokenizer != nil,
          allEvidence.allSatisfy({ row in
              row.width > 0 && !row.cells.isEmpty && row.cells.count % row.width == 0 && row.cells.allSatisfy({ $0 <= 1 }) &&
              row.start.x >= 0 && row.start.x < row.width && row.start.y >= 0 && row.start.y < row.height &&
              row.target.x >= 0 && row.target.x < row.width && row.target.y >= 0 && row.target.y < row.height &&
              row.expected == row.cells[row.target.y * row.width + row.target.x]
          }),
          state.temporalInputRoutes.allSatisfy({ idTimes[$0.id] == $0.time }),
          state.backend != .gpu || Compute.gpuAvailable else {
        throw state.backend == .gpu && !Compute.gpuAvailable ? EnginePersistenceError.unavailableBackend : EnginePersistenceError.invalidState
    }
    return state
}

func makeFunctionalRows(count: Int, seed: UInt64, width: Int, height: Int, start: GridPosition, delta: GridPosition) -> [FunctionalGrid] {
    precondition(width > 0 && height > 0 && start.x >= 0 && start.y >= 0)
    let target = GridPosition(x: start.x + delta.x, y: start.y + delta.y)
    precondition(target.x >= 0 && target.x < width && target.y >= 0 && target.y < height)
    var rng = SeededRNG(state: seed)
    return (0..<count).map { _ in
        let cells = (0..<(width * height)).map { _ in UInt8(rng.next(2)) }
        return FunctionalGrid(cells: cells, width: width, start: start, target: target,
                              expected: cells[target.y * width + target.x])
    }
}

func integratedFunctionalExperiment(root: URL, backend: Compute) async throws -> String {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    // A: unseen inputs; B: changed dimensions/start; C: a distinct displacement task.
    // Evaluation answers stay in the harness and are accessed only after inference.
    let train = makeFunctionalRows(count: 96, seed: 0x46554e4354524149, width: 7, height: 6,
                                   start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let validation = makeFunctionalRows(count: 48, seed: 0x46554e4356414c49, width: 7, height: 6,
                                        start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let third = makeFunctionalRows(count: 24, seed: 0x46554e4354484952, width: 7, height: 6,
                                   start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let sealedA = makeFunctionalRows(count: 128, seed: 0x46554e435345414c, width: 7, height: 6,
                                     start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let sealedB = makeFunctionalRows(count: 128, seed: 0x46554e4344494d53, width: 9, height: 7,
                                     start: GridPosition(x: 3, y: 2), delta: GridPosition(x: 2, y: 1))
    let sealedC = makeFunctionalRows(count: 128, seed: 0x46554e434e455754, width: 8, height: 8,
                                     start: GridPosition(x: 2, y: 2), delta: GridPosition(x: 1, y: 2))
    let developmentTimes = await {
        var samples: [Double] = []
        for _ in 0..<21 {
            let probe = FunctionalEngine(train: train, validation: validation, third: third, maxDepth: 3, backend: backend)
            let begin = ContinuousClock.now
            _ = await probe.develop()
            let elapsed = begin.duration(to: .now).components
            samples.append(Double(elapsed.seconds) * 1000 + Double(elapsed.attoseconds) / 1e15)
        }
        return samples.sorted()[10]
    }()
    let engine = FunctionalEngine(train: train, validation: validation, third: third, maxDepth: 3, backend: backend)
    let primitiveEngine = FunctionalEngine(train: train, validation: validation, third: third, maxDepth: 1, backend: backend)
    let primitiveDevelopment = await primitiveEngine.develop()
    let start = ContinuousClock.now
    let development = await engine.develop()
    var trainInfer: [FunctionalCycleResult] = []
    for row in train { trainInfer.append(await engine.infer(FunctionalObservation(cells: row.cells, width: row.width, start: row.start))) }
    let inference = await engine.infer(FunctionalObservation(cells: sealedA[0].cells, width: sealedA[0].width, start: sealedA[0].start), learnTokens: false)
    let backgroundLearning = Task { await engine.evolve() }
    let inferenceElapsed = start.duration(to: .now).components
    let evolution = await backgroundLearning.value
    let structuralControls = try await functionalEvolutionControls(root: root)
    _ = trainInfer // Full-cycle stage performed for every supervised observation.
    let sealedScore: (Int, Int, Double) = await {
        let t0 = ContinuousClock.now
        var correct = 0, emitted = 0
        for row in sealedA {
            let result = await engine.infer(FunctionalObservation(cells: row.cells, width: row.width, start: row.start), learnTokens: false)
            if result.output != nil { emitted += 1 }
            if result.output == row.evaluatorAnswer { correct += 1 }
        }
        let d = t0.duration(to: .now).components
        return (correct, emitted, Double(d.seconds) * 1000 + Double(d.attoseconds) / 1e15)
    }()
    let bScore = await evaluateFunctional(engine, rows: sealedB)
    let cScore = await evaluateFunctional(engine, rows: sealedC)
    let primitiveScore = await evaluateFunctional(primitiveEngine, rows: sealedA)
    let noRouteCorrect = sealedA.filter { $0.cells[$0.start.y * $0.width + $0.start.x] == $0.evaluatorAnswer }.count
    let snapshot = try await engine.snapshot()
    let snapshotURL = root.appendingPathComponent("functional_engine.phfe")
    try snapshot.write(to: snapshotURL, options: .atomic)
    let disk = (try FileManager.default.attributesOfItem(atPath: snapshotURL.path)[.size] as? NSNumber)?.intValue ?? -1
    guard disk == snapshot.count else { throw EnginePersistenceError.invalidState }
    let restored = try FunctionalEngine.restore(snapshot: Data(contentsOf: snapshotURL))
    guard try await restored.snapshot() == snapshot else { throw EnginePersistenceError.invalidState }
    let restoredInference = await restored.infer(FunctionalObservation(cells: sealedA[0].cells, width: sealedA[0].width, start: sealedA[0].start), learnTokens: false)
    guard restoredInference.output == inference.output, restoredInference.selected == inference.selected else { throw EnginePersistenceError.invalidState }
    do { _ = try FunctionalEngine.restore(snapshot: Data(snapshot.dropLast())); throw EnginePersistenceError.invalidState }
    catch EnginePersistenceError.malformed { }
    var corrupted = snapshot; corrupted[corrupted.index(corrupted.startIndex, offsetBy: 20)] ^= 0x01
    do { _ = try FunctionalEngine.restore(snapshot: corrupted); throw EnginePersistenceError.invalidState }
    catch EnginePersistenceError.checksumMismatch { }
    let processRestart = try verifyFunctionalIndependentRestart(root: root, expectedOutput: inference.output, expectedRoute: inference.selected)
    let elapsedMS = Double(inferenceElapsed.seconds) * 1000 + Double(inferenceElapsed.attoseconds) / 1e15
    let csv = "condition,train_examples,validation_examples,sealed_examples,accuracy_percent,evaluated_routes,mode\n"
        + "A_unseen_inputs,96,48,128,\(sealedScore.0 * 100 / 128),\(development.evaluated),frozen_state\n"
        + "B_changed_dimensions_start,96,48,128,\(bScore.0 * 100 / 128),\(development.evaluated),frozen_state\n"
        + "C_new_displacement_task,96,48,128,\(cScore.0 * 100 / 128),\(development.evaluated),no_retraining\n"
    try csv.write(to: root.appendingPathComponent("FUNCTIONAL_TRANSFER.csv"), atomically: true, encoding: .utf8)
    let ablation = "configuration,train_percent,validation_percent,sealed_correct,sealed_total,candidates,notes\n"
        + "no_directional_route,NA,NA,\(noRouteCorrect),128,0,returns current cell without movement\n"
        + "depth_1_original_symbols,\(primitiveDevelopment.train.description),\(primitiveDevelopment.validation.description),\(primitiveScore.0),128,\(primitiveDevelopment.evaluated),same seeded task and evidence\n"
        + "depth_3_composition,\(development.train.description),\(development.validation.description),\(sealedScore.0),128,\(development.evaluated),ordered compositions with unchanged frames\n"
    try ablation.write(to: root.appendingPathComponent("DIRECTIONAL_ABLATION.csv"), atomically: true, encoding: .utf8)
    let benchmark = "component,backend,samples,median_ms,evaluated_routes,notes\n"
        + "route_construction_and_train_validation_scoring,\(backend.rawValue),21,\(String(format: "%.6f", developmentTimes)),\(development.evaluated),includes tokenizer and train validation third scoring; fixed workload\n"
        + "sealed_inference_batch_128,\(backend.rawValue),1,\(String(format: "%.6f", sealedScore.2)),0,128 complete integrated inference calls; single batch timing\n"
    try benchmark.write(to: root.appendingPathComponent("INTEGRATED_BENCHMARK.csv"), atomically: true, encoding: .utf8)
    let lines = """
    selected route = \(development.selected)
    candidate routes evaluated = \(development.evaluated)
    depth-1 route = \(primitiveDevelopment.selected); sealed = \(primitiveScore.0)/128; no-route baseline = \(noRouteCorrect)/128
    PHS-O train = \(development.train), validation = \(development.validation), eligible within 8 = \(development.near)
    sealed A = \(sealedScore.0)/128; output delivered = \(sealedScore.1)/128
    changed dimensions/start B = \(bScore.0)/128
    new displacement C, no retraining = \(cScore.0)/128
    sample selected route = \(inference.selected ?? "nil"); output = \(inference.output.map(String.init) ?? "nil"); structural valid = \(inference.structuralValidity)
    internal confidence = \(inference.internalConfidence?.description ?? "nil"); observational consistency = \(inference.observationalConsistency)
    temporal routes = \(inference.temporalRouteCount); verified 32-bit fields = \(inference.verifiedTokenFields); conditional third checks = \(inference.thirdChecks)
    conditional third scoring routes = \(development.thirdScored)
    evolution: copied=\(evolution.copied); new combinations=\(evolution.combined); accepted=\(evolution.accepted); previous capabilities preserved=\(evolution.previousCapabilityPreserved)
    controlled independent-route composition: \(structuralControls)
    PHFE snapshot bytes = \(disk); actor tokenizer and route records = \(await engine.storageCount()); complete cycle elapsed preliminary=\(String(format: "%.3f", elapsedMS))ms
    PHFE byte-identical restore = true; restored inference matched = true; malformed/corrupt states rejected = true
    \(processRestart)

    Internal confidence is derived from labeled training/validation history and is not a correctness probability. Sealed answers are used only after inference by the experiment harness. The exhaustive search is not efficient learned route reuse.
    """
    try lines.write(to: root.appendingPathComponent("INTEGRATED_CYCLE.txt"), atomically: true, encoding: .utf8)
    return lines
}

func functionalEvolutionControls(root: URL) async throws -> String {
    let r1Train = makeFunctionalRows(count: 96, seed: 0x45564f4c52543154, width: 7, height: 6,
                                     start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 1, y: 0))
    let r1Valid = makeFunctionalRows(count: 48, seed: 0x45564f4c52543156, width: 7, height: 6,
                                     start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 1, y: 0))
    let r2Train = makeFunctionalRows(count: 96, seed: 0x45564f4c52543254, width: 7, height: 6,
                                     start: GridPosition(x: 2, y: 1), delta: GridPosition(x: 1, y: 1))
    let r2Valid = makeFunctionalRows(count: 48, seed: 0x45564f4c52543256, width: 7, height: 6,
                                     start: GridPosition(x: 2, y: 1), delta: GridPosition(x: 1, y: 1))
    let finalTrain = makeFunctionalRows(count: 96, seed: 0x45564f4c46494e54, width: 7, height: 6,
                                        start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let finalValid = makeFunctionalRows(count: 48, seed: 0x45564f4c46494e56, width: 7, height: 6,
                                        start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let sealed = makeFunctionalRows(count: 128, seed: 0x45564f4c5345414c, width: 7, height: 6,
                                    start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let third = Array(finalValid.prefix(24))
    let a = FunctionalEngine(train: r1Train, validation: r1Valid, third: Array(r1Valid.prefix(24)), maxDepth: 1)
    let b = FunctionalEngine(train: r2Train, validation: r2Valid, third: Array(r2Valid.prefix(24)), maxDepth: 1)
    let aFound = await a.develop(), bFound = await b.develop()
    guard let opA = PHS.allCases.first(where: { $0.label == aFound.selected }),
          let opB = PHS.allCases.first(where: { $0.label == bFound.selected }),
          aFound.train == Score(100), aFound.validation == Score(100),
          bFound.train == Score(100), bFound.validation == Score(100) else { throw EnginePersistenceError.invalidState }
    let N1 = FunctionalRoute(symbols: [opA]), N2 = FunctionalRoute(symbols: [opB])
    func outputs(_ route: FunctionalRoute, _ rows: [FunctionalGrid]) -> [UInt8?] {
        rows.map { row in
            var grid = PHSBitGrid(cells: row.cells, width: row.width, start: row.start)
            for symbol in route.symbols where !grid.step(frame: symbol.frame) { return nil }
            return grid.output
        }
    }
    func score(_ route: FunctionalRoute, _ rows: [FunctionalGrid]) -> Score {
        let got = outputs(route, rows)
        return Score(Int64(zip(got, rows).filter { $0.0 == $0.1.evaluatorAnswer }.count * 100), Int64(rows.count))
    }
    func sealedHits(_ route: FunctionalRoute) -> Int {
        zip(outputs(route, sealed), sealed).filter { $0.0 == $0.1.evaluatorAnswer }.count
    }
    let seq = FunctionalRoute(symbols: N1.symbols + N2.symbols)
    let unionScores = [N1, N2].map { route in (route, (score(route, finalTrain) + score(route, finalValid)) / 2) }
    let union = unionScores.sorted { $0.1 == $1.1 ? $0.0.identity < $1.0.identity : $0.1 > $1.1 }.first!.0
    let evolved = FunctionalRoute(symbols: N1.symbols + N2.symbols)
    let finalSearch = FunctionalEngine(train: finalTrain, validation: finalValid, third: third, maxDepth: 2)
    let searched = await finalSearch.develop()
    let copiedA = FunctionalRoute(symbols: N1.symbols), copiedB = FunctionalRoute(symbols: N2.symbols)
    let results: [(String, Int)] = [
        ("independent_N1", sealedHits(N1)), ("independent_N2", sealedHits(N2)),
        ("copy_N1", sealedHits(copiedA)), ("copy_N2", sealedHits(copiedB)),
        ("simple_relation_union", sealedHits(union)), ("sequential_without_evolution", sealedHits(seq)),
        ("E_N1_N2", sealedHits(evolved))
    ]
    guard results[0].1 < sealed.count, results[1].1 < sealed.count,
          results[5].1 == sealed.count, results[6].1 == sealed.count,
          evolved == seq else { throw EnginePersistenceError.invalidState }
    var csv = "control,route,sealed_correct,sealed_total,candidates_searched\n"
    for (name, hits) in results {
        let route = switch name {
        case "independent_N1", "copy_N1": N1.identity
        case "independent_N2", "copy_N2": N2.identity
        case "simple_relation_union": union.identity
        default: seq.identity
        }
        let searchCost = name == "independent_N1" ? aFound.evaluated : name == "independent_N2" ? bFound.evaluated : name == "E_N1_N2" ? searched.evaluated : 0
        csv += "\(name),\(route),\(hits),\(sealed.count),\(searchCost)\n"
    }
    try csv.write(to: root.appendingPathComponent("EVOLUTION_CONTROLS.csv"), atomically: true, encoding: .utf8)
    return "N1=\(N1.identity) and N2=\(N2.identity) each independently learned at 100% on its own subtask; final sealed controls N1 \(results[0].1)/128, N2 \(results[1].1)/128, relation union \(results[4].1)/128, sequential baseline \(results[5].1)/128, E(N1,N2) \(results[6].1)/128; E is exactly sequential concatenation, so no evolution advantage"
}

private func evaluateFunctional(_ engine: FunctionalEngine, rows: [FunctionalGrid]) async -> (Int, Int) {
    var correct = 0, emitted = 0
    for row in rows {
        let result = await engine.infer(FunctionalObservation(cells: row.cells, width: row.width, start: row.start), learnTokens: false)
        if result.output != nil { emitted += 1 }
        if result.output == row.evaluatorAnswer { correct += 1 }
    }
    return (correct, emitted)
}
