import CryptoKit
import Foundation

// An isolated candidate-population experiment. It does not redefine the owner
// frames or the fixed 258-route PHSM scorer. New routes require explicit calls.
struct DynamicRouteRecord: Codable {
    let route: FunctionalRoute
    var semanticsFingerprint: String
    var correct: [UInt64]
    var flags: [[Bool]] // Candidate-specific evidence by partition and unique ID.
}
struct DynamicState: Codable {
    let format: String
    var definitions: [DirectionalOperatorDefinition]
    var partitions: [MemoryPartition]
    var records: [DynamicRouteRecord]
    var revision: Int
    var invalidations: Int
}

final class DynamicCandidateBank {
    private(set) var state: DynamicState
    private(set) var primitiveAttempts = 0
    private(set) var routeRowEvaluations = 0
    private let maxCandidates = 512
    private let maxDepth = 4

    init(train: [MemoryObservation], validation: [MemoryObservation], third: [MemoryObservation]) throws {
        guard !train.isEmpty, !validation.isEmpty, !third.isEmpty else { throw MemoryError.invalid }
        state = DynamicState(format: "PHS-V0.1-Dynamic-Candidate-1", definitions: experimentalGridOperators,
                             partitions: [MemoryPartition(), MemoryPartition(), MemoryPartition()],
                             records: [], revision: 0, invalidations: 0)
        for (partition, rows) in [train, validation, third].enumerated() {
            for row in rows { _ = try state.partitions[partition].add(row) }
        }
    }
    private init(state: DynamicState) { self.state = state }
    private func fingerprint(_ definitions: [DirectionalOperatorDefinition]) throws -> String {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let bytes = try encoder.encode(definitions)
        return SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
    }
    private func run(_ route: FunctionalRoute, _ row: FunctionalGrid,
                     definitions: [DirectionalOperatorDefinition]) -> (UInt8?, Int) {
        let ops = Dictionary(uniqueKeysWithValues: definitions.map { ($0.operation, $0) })
        var x = row.start.x, y = row.start.y, attempts = 0
        for symbol in route.symbols {
            guard let op = ops[symbol] else { return (nil, attempts) }
            attempts += 1
            x += op.dx; y += op.dy
            guard x >= 0, x < row.width, y >= 0, y < row.height else { return (nil, attempts) }
        }
        return (row.cells[y * row.width + x], attempts)
    }
    private func evaluate(_ route: FunctionalRoute, _ partition: MemoryPartition,
                          definitions: [DirectionalOperatorDefinition]) -> ([Bool], UInt64, Int) {
        var flags: [Bool] = [], correct: UInt64 = 0, attempts = 0
        for entry in partition.entries {
            let result = run(route, entry.observation.row, definitions: definitions)
            attempts += result.1
            let match = result.0 == entry.observation.row.evaluatorAnswer
            flags.append(match)
            if match { correct += entry.count }
        }
        return (flags, correct, attempts)
    }
    @discardableResult func add(_ symbols: [PHS]) throws -> Bool {
        guard !symbols.isEmpty, symbols.count <= maxDepth,
              state.records.count < maxCandidates else { throw MemoryError.invalid }
        let route = FunctionalRoute(symbols: symbols)
        if state.records.contains(where: { $0.route.identity == route.identity }) { return false }
        let signature = try fingerprint(state.definitions)
        var flags: [[Bool]] = [], correct: [UInt64] = []
        for partition in state.partitions {
            let result = evaluate(route, partition, definitions: state.definitions)
            flags.append(result.0); correct.append(result.1)
            primitiveAttempts += result.2
            routeRowEvaluations += partition.entries.count
        }
        state.records.append(DynamicRouteRecord(route: route, semanticsFingerprint: signature,
                                                correct: correct, flags: flags))
        state.revision += 1
        return true
    }
    func appendTraining(_ rows: [MemoryObservation]) throws {
        for row in rows {
            let added = try state.partitions[0].add(row)
            for i in state.records.indices {
                if added.isNew {
                    let result = run(state.records[i].route, row.row, definitions: state.definitions)
                    state.records[i].flags[0].append(result.0 == row.row.evaluatorAnswer)
                    primitiveAttempts += result.1; routeRowEvaluations += 1
                }
                if state.records[i].flags[0][added.id] { state.records[i].correct[0] += 1 }
            }
        }
        state.revision += 1
    }
    func replaceDefinitions(_ definitions: [DirectionalOperatorDefinition]) throws {
        guard definitions.count == PHS.allCases.count,
              Set(definitions.map(\.operation)).count == definitions.count,
              definitions.allSatisfy({ $0.frame == $0.operation.frame }) else { throw MemoryError.invalid }
        guard definitions != state.definitions else { return }
        let signature = try fingerprint(definitions)
        state.definitions = definitions
        for i in state.records.indices {
            state.records[i].flags = []; state.records[i].correct = []
            for partition in state.partitions {
                let result = evaluate(state.records[i].route, partition, definitions: definitions)
                state.records[i].flags.append(result.0)
                state.records[i].correct.append(result.1)
                primitiveAttempts += result.2; routeRowEvaluations += partition.entries.count
            }
            state.records[i].semanticsFingerprint = signature
        }
        state.invalidations += 1; state.revision += 1
    }
    func scores(_ route: FunctionalRoute) throws -> [Score] {
        guard let record = state.records.first(where: { $0.route == route }) else { throw MemoryError.invalid }
        return try (0..<3).map { p in
            let total = state.partitions[p].total
            guard total > 0, total <= 100_008 else { throw MemoryError.invalid }
            return Score(Int64(record.correct[p] * 100), Int64(total))
        }
    }
    func verifyFull() throws {
        let signature = try fingerprint(state.definitions)
        guard state.format == "PHS-V0.1-Dynamic-Candidate-1", state.partitions.count == 3,
              state.revision >= 0, state.invalidations >= 0,
              state.records.count <= maxCandidates,
              Set(state.records.map { $0.route.identity }).count == state.records.count else { throw MemoryError.invalid }
        for record in state.records {
            guard !record.route.symbols.isEmpty, record.route.symbols.count <= maxDepth,
                  record.semanticsFingerprint == signature,
                  record.correct.count == 3, record.flags.count == 3 else { throw MemoryError.invalid }
            for p in 0..<3 {
                let full = evaluate(record.route, state.partitions[p], definitions: state.definitions)
                guard record.flags[p] == full.0, record.correct[p] == full.1 else { throw MemoryError.invalid }
            }
        }
    }
    func snapshot() throws -> Data {
        try verifyFull()
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let payload = try encoder.encode(state)
        var data = Data([0x50, 0x48, 0x53, 0x44]) // PHSD
        appendEngineInteger(UInt16(1), to: &data)
        appendEngineInteger(UInt64(payload.count), to: &data)
        data.append(payload); data.append(contentsOf: SHA256.hash(data: payload))
        return data
    }
    static func restore(_ data: Data) throws -> DynamicCandidateBank {
        guard data.count >= 46, Array(data.prefix(4)) == [0x50, 0x48, 0x53, 0x44] else { throw MemoryError.malformed }
        let version = data[4..<6].reduce(UInt16(0)) { ($0 << 8) | UInt16($1) }
        guard version == 1 else { throw MemoryError.malformed }
        let length = data[6..<14].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        guard let count = Int(exactly: length), count == data.count - 46 else { throw MemoryError.malformed }
        let payload = Data(data[14..<(14 + count)])
        guard Data(SHA256.hash(data: payload)) == Data(data[(14 + count)..<data.count]) else { throw MemoryError.checksum }
        let state: DynamicState
        do { state = try JSONDecoder().decode(DynamicState.self, from: payload) }
        catch { throw MemoryError.invalid }
        let bank = DynamicCandidateBank(state: state)
        try bank.verifyFull()
        return bank
    }
}

func dynamicCandidateExperiment(root: URL) throws -> String {
    let evidence = contextualEvidence(.composed, budget: 32)
    func wrap(_ rows: [FunctionalGrid]) -> [MemoryObservation] {
        rows.map { MemoryObservation(row: $0, context: ResearchTask.composed.cue) }
    }
    let bank = try DynamicCandidateBank(train: wrap(evidence.train), validation: wrap(evidence.validation),
                                        third: wrap(evidence.third))
    let componentRoute: [PHS] = [.right, .right, .up]
    let depthFour: [PHS] = [.right, .right, .up, .back]
    let start = ContinuousClock.now
    guard try bank.add(componentRoute), try bank.add(depthFour),
          try !bank.add(componentRoute) else { throw MemoryError.invalid }
    try bank.verifyFull()
    let before = try bank.scores(FunctionalRoute(symbols: componentRoute))
    let fixedIndex = prefixPlan(depth: 3).firstIndex { $0.route == componentRoute }!
    let fixed = structuralRouteRun(plan: prefixPlan(depth: 3), rows: evidence.train,
                                   backend: .cpu, shared: true).scores[fixedIndex]
    guard before[0] == fixed, before[0] == Score(100),
          try directRouteHits(FunctionalRoute(symbols: componentRoute).identity, rows: evidence.sealed) == 128 else {
        throw MemoryError.invalid
    }
    try bank.appendTraining(wrap(contextualRows(.composed, count: 8, seed: contextualSeed(.composed, 5))))
    try bank.verifyFull()
    var changed = experimentalGridOperators
    let rightIndex = changed.firstIndex(where: { $0.operation == .right })!
    let right = changed[rightIndex]
    changed[rightIndex] = DirectionalOperatorDefinition(operation: right.operation, frame: right.frame,
                                                        dx: 2, dy: right.dy, inverse: right.inverse)
    try bank.replaceDefinitions(changed)
    try bank.verifyFull()
    let after = try bank.scores(FunctionalRoute(symbols: componentRoute))
    guard after != before, bank.state.invalidations == 1 else { throw MemoryError.invalid }
    let data = try bank.snapshot()
    let restored = try DynamicCandidateBank.restore(data)
    guard try restored.snapshot() == data else { throw MemoryError.invalid }
    let duration = start.duration(to: .now).components
    let ms = Double(duration.seconds) * 1000 + Double(duration.attoseconds) / 1e15
    let csv = "candidate,depth,duplicate_rejected,train_score_before,train_score_after_semantics_change,fixed_258_score,full_parity,semantic_invalidations,route_row_evaluations,primitive_attempts,serialized_bytes,total_ms,capability_beyond_fixed_or_sequence\n"
        + "right.right.up,3,true,\(exactScore(before[0])),\(exactScore(after[0])),\(exactScore(fixed)),true,\(bank.state.invalidations),\(bank.routeRowEvaluations),\(bank.primitiveAttempts),\(data.count),\(ms),false\n"
    try csv.write(to: root.appendingPathComponent("DYNAMIC_CANDIDATE_RESULTS.csv"), atomically: true, encoding: .utf8)
    return "dynamic_depth4_added=true;duplicate_rejected=true;candidate_cache_full_parity=true;semantics_change_recomputed=true;fixed_depth3_already_solves_composed_task=true;bytes=\(data.count)"
}
