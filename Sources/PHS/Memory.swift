import CryptoKit
import Darwin
import Foundation

// Experimental physical evidence store. Equality includes every grid field and
// context; Swift Dictionary verifies equality even when hash values collide.
// Runs retain exact within-partition order without repeating identical payloads.
enum MemoryError: Error { case invalid, overflow, malformed, checksum }

struct MemoryObservation: Codable, Hashable, Sendable {
    let row: FunctionalGrid
    let context: String
}
func validMemoryObservation(_ observation: MemoryObservation) -> Bool {
    let row = observation.row
    return row.width > 0 && !row.cells.isEmpty && row.cells.count % row.width == 0 &&
        row.cells.allSatisfy({ $0 <= 1 }) && row.start.x >= 0 && row.start.x < row.width &&
        row.start.y >= 0 && row.start.y < row.height &&
        row.target.x >= 0 && row.target.x < row.width &&
        row.target.y >= 0 && row.target.y < row.height &&
        row.expected == row.evaluatorAnswer
}
struct MemoryEntry: Codable, Sendable {
    let observation: MemoryObservation
    var count: UInt64
}
struct MemoryRun: Codable, Sendable {
    let id: Int
    var count: UInt64
}
struct MemoryPartition: Codable, Sendable {
    private(set) var entries: [MemoryEntry] = []
    private(set) var runs: [MemoryRun] = []
    private(set) var total: UInt64 = 0
    private var lookup: [MemoryObservation: Int] = [:]
    enum CodingKeys: String, CodingKey { case entries, runs, total }

    init() { }
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        entries = try values.decode([MemoryEntry].self, forKey: .entries)
        runs = try values.decode([MemoryRun].self, forKey: .runs)
        total = try values.decode(UInt64.self, forKey: .total)
        guard total <= 100_008, !entries.contains(where: { $0.count == 0 || !validMemoryObservation($0.observation) }),
              !runs.contains(where: { $0.count == 0 || $0.id < 0 || $0.id >= entries.count }) else {
            throw MemoryError.invalid
        }
        var observed = [UInt64](repeating: 0, count: entries.count)
        var sum: UInt64 = 0
        for run in runs {
            let (next, overflow) = observed[run.id].addingReportingOverflow(run.count)
            let (newSum, sumOverflow) = sum.addingReportingOverflow(run.count)
            guard !overflow, !sumOverflow else { throw MemoryError.overflow }
            observed[run.id] = next; sum = newSum
        }
        guard sum == total, observed == entries.map(\.count),
              Set(entries.map(\.observation)).count == entries.count,
              !zip(runs, runs.dropFirst()).contains(where: { pair in pair.0.id == pair.1.id }) else {
            throw MemoryError.invalid
        }
        lookup = Dictionary(uniqueKeysWithValues: entries.enumerated().map { ($0.element.observation, $0.offset) })
    }
    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(entries, forKey: .entries)
        try values.encode(runs, forKey: .runs)
        try values.encode(total, forKey: .total)
    }
    mutating func add(_ observation: MemoryObservation, count: UInt64 = 1) throws -> (id: Int, isNew: Bool) {
        guard count > 0 else { throw MemoryError.invalid }
        guard validMemoryObservation(observation) else { throw MemoryError.invalid }
        let (nextTotal, overflow) = total.addingReportingOverflow(count)
        guard !overflow, nextTotal <= 100_008 else { throw MemoryError.overflow }
        let id: Int, isNew: Bool
        if let old = lookup[observation] {
            id = old; isNew = false
            let (next, countOverflow) = entries[id].count.addingReportingOverflow(count)
            guard !countOverflow else { throw MemoryError.overflow }
            entries[id].count = next
        } else {
            id = entries.count; isNew = true
            entries.append(MemoryEntry(observation: observation, count: count))
            lookup[observation] = id
        }
        if runs.last?.id == id { runs[runs.count - 1].count += count }
        else { runs.append(MemoryRun(id: id, count: count)) }
        total = nextTotal
        return (id, isNew)
    }
    func expanded() -> [MemoryObservation] {
        runs.flatMap { run in Array(repeating: entries[run.id].observation, count: Int(run.count)) }
    }
}

struct MemoryScoreRecord: Codable, Sendable {
    var correct: [UInt64]
    var flags: [Data] // Packed exact candidate results, one bit per route.
}
func packMemoryFlags(_ flags: [Bool]) -> Data {
    var bytes = [UInt8](repeating: 0, count: (flags.count + 7) / 8)
    for i in flags.indices where flags[i] { bytes[i / 8] |= 1 << (i % 8) }
    return Data(bytes)
}
func memoryFlag(_ bytes: Data, _ index: Int) -> Bool { bytes[index / 8] & (1 << (index % 8)) != 0 }
struct MemoryState: Codable, Sendable {
    let format: String
    let partitions: [MemoryPartition] // train, validation, conditional third
    let records: [MemoryScoreRecord]
    let routeIDs: [String]
    let sharedPrefix: Bool
    let active: [String]
    let archive: [[String]]
    let generation: Int
    let revision: Int
}
struct MemoryChoice {
    let winner: String
    let near: [String]
    let train: [Score]
    let validation: [Score]
    let final: [Score]
    let thirdScored: Int
}

final class StructuralMemory {
    private(set) var state: MemoryState
    private let plan = prefixPlan(depth: 3)
    private(set) var primitiveAttempts = 0
    private(set) var candidateEvaluations = 0
    private(set) var fullPrimitiveAttempts = 0
    private(set) var fullRouteRowEvaluations = 0

    init(train: [MemoryObservation], validation: [MemoryObservation], third: [MemoryObservation], sharedPrefix: Bool) throws {
        guard !train.isEmpty, !validation.isEmpty, !third.isEmpty else { throw MemoryError.invalid }
        let names = prefixPlan(depth: 3).map { $0.route.map(\.label).joined(separator: ".") }
        state = MemoryState(format: "PHS-V0.1-Structural-Memory-1",
                            partitions: [MemoryPartition(), MemoryPartition(), MemoryPartition()],
                            records: (0..<3).map { _ in MemoryScoreRecord(correct: Array(repeating: 0, count: names.count), flags: []) },
                            routeIDs: names, sharedPrefix: sharedPrefix, active: [], archive: [], generation: 0, revision: 0)
        try append(train, partition: 0)
        try append(validation, partition: 1)
        try append(third, partition: 2)
        _ = try choose()
    }
    private init(state: MemoryState) { self.state = state }

    func append(_ observations: [MemoryObservation], partition: Int, count: UInt64 = 1,
                updateScores: Bool = true) throws {
        guard (0..<3).contains(partition) else { throw MemoryError.invalid }
        var partitions = state.partitions, records = state.records
        var deltaByID: [Int: UInt64] = [:]
        for observation in observations {
            let added = try partitions[partition].add(observation, count: count)
            if added.isNew { records[partition].flags.append(Data()) }
            deltaByID[added.id, default: 0] += count
        }
        if updateScores {
            for id in deltaByID.keys.sorted() {
                if records[partition].flags[id].isEmpty {
                    let row = partitions[partition].entries[id].observation.row
                    let run = structuralRouteRun(plan: plan, rows: [row], backend: .cpu, shared: state.sharedPrefix)
                    records[partition].flags[id] = packMemoryFlags(run.scores.map { $0 == Score(100) })
                    primitiveAttempts += run.attempts
                    candidateEvaluations += plan.count
                }
                let flags = records[partition].flags[id]
                for i in plan.indices where memoryFlag(flags, i) {
                    let (next, overflow) = records[partition].correct[i].addingReportingOverflow(deltaByID[id]!)
                    guard !overflow else { throw MemoryError.overflow }
                    records[partition].correct[i] = next
                }
            }
        }
        state = MemoryState(format: state.format, partitions: partitions, records: records,
                            routeIDs: state.routeIDs, sharedPrefix: state.sharedPrefix,
                            active: state.active, archive: state.archive,
                            generation: state.generation, revision: state.revision + 1)
    }
    // Full control: all unique entries are re-evaluated after an append; no
    // incremental flags are consulted. Baseline initialization is excluded.
    func rebuildScores() {
        var computed = state.records
        for partition in 0..<3 {
            computed[partition].correct = Array(repeating: 0, count: plan.count)
            computed[partition].flags = []
            for entry in state.partitions[partition].entries {
                let run = structuralRouteRun(plan: plan, rows: [entry.observation.row], backend: .cpu,
                                             shared: state.sharedPrefix)
                fullPrimitiveAttempts += run.attempts
                fullRouteRowEvaluations += plan.count
                let flags = packMemoryFlags(run.scores.map { $0 == Score(100) })
                computed[partition].flags.append(flags)
                for i in plan.indices where memoryFlag(flags, i) {
                    computed[partition].correct[i] += entry.count
                }
            }
        }
        state = MemoryState(format: state.format, partitions: state.partitions, records: computed,
                            routeIDs: state.routeIDs, sharedPrefix: state.sharedPrefix,
                            active: state.active, archive: state.archive,
                            generation: state.generation, revision: state.revision)
    }
    private func score(_ hits: UInt64, total: UInt64) throws -> Score {
        guard total > 0, total <= 100_008, hits <= total else { throw MemoryError.invalid }
        return Score(Int64(hits * 100), Int64(total))
    }
    func choose() throws -> MemoryChoice {
        guard state.partitions.allSatisfy({ $0.total > 0 }) else { throw MemoryError.invalid }
        let train = try plan.indices.map { try score(state.records[0].correct[$0], total: state.partitions[0].total) }
        let validation = try plan.indices.map { try score(state.records[1].correct[$0], total: state.partitions[1].total) }
        var final: [Score] = [], thirdScored = 0
        for i in plan.indices {
            if (train[i] - validation[i]).magnitude > thirdValidationThreshold {
                let third = try score(state.records[2].correct[i], total: state.partitions[2].total)
                final.append((train[i] + validation[i] + third) / 3)
                thirdScored += 1
            } else { final.append((train[i] + validation[i]) / 2) }
        }
        let selected = select(Dictionary(uniqueKeysWithValues: zip(state.routeIDs, final)))
        return MemoryChoice(winner: selected.winner, near: selected.near,
                            train: train, validation: validation, final: final, thirdScored: thirdScored)
    }
    @discardableResult func develop() throws -> MemoryChoice {
        let result = try choose()
        let changed = !state.active.isEmpty && state.active != result.near
        state = MemoryState(format: state.format, partitions: state.partitions, records: state.records,
                            routeIDs: state.routeIDs, sharedPrefix: state.sharedPrefix,
                            active: result.near, archive: changed ? state.archive + [state.active] : state.archive,
                            generation: state.generation + (changed ? 1 : 0), revision: state.revision + 1)
        return result
    }
    // Independent full recomputation: no cached flags or counts are used.
    func fullRecompute() throws -> MemoryChoice {
        var computed = state.records
        for partition in 0..<3 {
            computed[partition].correct = Array(repeating: 0, count: plan.count)
            for entry in state.partitions[partition].entries {
                let run = structuralRouteRun(plan: plan, rows: [entry.observation.row], backend: .cpu, shared: state.sharedPrefix)
                fullPrimitiveAttempts += run.attempts
                fullRouteRowEvaluations += plan.count
                for i in plan.indices where run.scores[i] == Score(100) {
                    computed[partition].correct[i] += entry.count
                }
            }
        }
        let saved = state
        state = MemoryState(format: saved.format, partitions: saved.partitions, records: computed,
                            routeIDs: saved.routeIDs, sharedPrefix: saved.sharedPrefix,
                            active: saved.active, archive: saved.archive,
                            generation: saved.generation, revision: saved.revision)
        let result = try choose()
        state = saved
        return result
    }
    func snapshot() throws -> Data {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let payload = try encoder.encode(state)
        var data = Data([0x50, 0x48, 0x53, 0x4d]) // PHSM
        appendEngineInteger(UInt16(1), to: &data)
        appendEngineInteger(UInt64(payload.count), to: &data)
        data.append(payload)
        data.append(contentsOf: SHA256.hash(data: payload))
        return data
    }
    static func restore(_ data: Data, minimumRevision: Int = 0) throws -> StructuralMemory {
        guard data.count >= 46, Array(data.prefix(4)) == [0x50, 0x48, 0x53, 0x4d] else { throw MemoryError.malformed }
        let version = data[4..<6].reduce(UInt16(0)) { ($0 << 8) | UInt16($1) }
        guard version == 1 else { throw MemoryError.malformed }
        let length = data[6..<14].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        guard let count = Int(exactly: length), count == data.count - 46 else { throw MemoryError.malformed }
        let payload = Data(data[14..<(14 + count)])
        guard Data(SHA256.hash(data: payload)) == Data(data[(14 + count)..<data.count]) else { throw MemoryError.checksum }
        let state: MemoryState
        do { state = try JSONDecoder().decode(MemoryState.self, from: payload) }
        catch { throw MemoryError.invalid }
        let expected = prefixPlan(depth: 3).map { $0.route.map(\.label).joined(separator: ".") }
        guard state.format == "PHS-V0.1-Structural-Memory-1", state.partitions.count == 3,
              state.records.count == 3, state.routeIDs == expected,
              state.generation >= 0, state.revision >= minimumRevision,
              Set(state.active).isSubset(of: Set(expected)),
              state.archive.flatMap({ $0 }).allSatisfy({ expected.contains($0) }) else { throw MemoryError.invalid }
        let engine = StructuralMemory(state: state)
        for p in 0..<3 {
            guard state.records[p].correct.count == expected.count,
                  state.records[p].flags.count == state.partitions[p].entries.count else { throw MemoryError.invalid }
            var sums = [UInt64](repeating: 0, count: expected.count)
            for (id, entry) in state.partitions[p].entries.enumerated() {
                let flags = state.records[p].flags[id]
                guard flags.count == (expected.count + 7) / 8 else { throw MemoryError.invalid }
                let actual = structuralRouteRun(plan: engine.plan, rows: [entry.observation.row], backend: .cpu, shared: state.sharedPrefix)
                guard flags == packMemoryFlags(actual.scores.map({ $0 == Score(100) })) else { throw MemoryError.invalid }
                for i in expected.indices where memoryFlag(flags, i) { sums[i] += entry.count }
            }
            guard sums == state.records[p].correct else { throw MemoryError.invalid }
        }
        return engine
    }
    static func migrateLegacy(_ data: Data) throws -> StructuralMemory {
        let old = try decodeFunctionalSnapshot(data)
        func observations(_ rows: [FunctionalGrid]) -> [MemoryObservation] {
            rows.map { MemoryObservation(row: $0, context: "") }
        }
        return try StructuralMemory(train: observations(old.train), validation: observations(old.validation),
                                    third: observations(old.third), sharedPrefix: false)
    }
}

func memoryRows(_ condition: String, count: Int, seed: FunctionalGrid) throws -> [MemoryObservation] {
    let common = MemoryObservation(row: seed, context: "")
    switch condition {
    case "identical": return Array(repeating: common, count: count)
    case "patterns":
        return makeFunctionalRows(count: count, seed: UInt64(count) + 0x4d454d4f52590000,
                                  width: 7, height: 6, start: GridPosition(x: 1, y: 1),
                                  delta: GridPosition(x: 2, y: 1)).map { MemoryObservation(row: $0, context: "") }
    case "new_task":
        let right = makeFunctionalRows(count: count, seed: UInt64(count) + 0x4e45575441534b00,
                                       width: 7, height: 6, start: GridPosition(x: 1, y: 1),
                                       delta: GridPosition(x: 1, y: 0))
        return right.map { MemoryObservation(row: $0, context: "") }
    case "new_relationship":
        let firstCount = count / 2
        let right = makeFunctionalRows(count: firstCount, seed: UInt64(count) + 0x52454c4154494f00,
                                       width: 7, height: 6, start: GridPosition(x: 1, y: 1),
                                       delta: GridPosition(x: 1, y: 0))
        let up = makeFunctionalRows(count: count - firstCount, seed: UInt64(count) + 0x52454c4154494f01,
                                    width: 7, height: 6, start: GridPosition(x: 1, y: 1),
                                    delta: GridPosition(x: 0, y: -1))
        return (right + up).map { MemoryObservation(row: $0, context: "") }
    case "contradiction", "context":
        let originalTarget = seed.target
        let other = (0..<seed.height).flatMap { y in (0..<seed.width).map { GridPosition(x: $0, y: y) } }
            .first { seed.cells[$0.y * seed.width + $0.x] != seed.evaluatorAnswer } ?? originalTarget
        let alternate = FunctionalGrid(cells: seed.cells, width: seed.width, start: seed.start,
                                       target: other, expected: seed.cells[other.y * seed.width + other.x])
        return (0..<count).map { i in
            let row = i.isMultiple(of: 2) ? seed : alternate
            return MemoryObservation(row: row, context: condition == "context" ? (i.isMultiple(of: 2) ? "A" : "B") : "")
        }
    default: throw MemoryError.invalid
    }
}

func memoryCase(mode: String, condition: String, count: Int) async throws -> String {
    guard ["original", "consolidated_full", "incremental", "combined"].contains(mode),
          [100, 1000, 10000, 100000].contains(count),
          count != 100000 || condition == "identical" else { throw MemoryError.invalid }
    let train = makeFunctionalRows(count: 8, seed: 0x5355535441494e31, width: 7, height: 6,
                                   start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let validation = makeFunctionalRows(count: 8, seed: 0x5355535441494e32, width: 7, height: 6,
                                        start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let third = Array(validation.prefix(4))
    let sealed = makeFunctionalRows(count: 128, seed: 0x5355535441494e33, width: 7, height: 6,
                                    start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let newObjective: [FunctionalGrid]
    if condition == "new_task" || condition == "new_relationship" {
        let rightCount = condition == "new_task" ? 128 : 64
        let right = makeFunctionalRows(count: rightCount, seed: 0x4d454d4f52595247, width: 7, height: 6,
                                       start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 1, y: 0))
        let up = condition == "new_task" ? [] : makeFunctionalRows(count: 64, seed: 0x4d454d4f52595550,
                                                                    width: 7, height: 6, start: GridPosition(x: 1, y: 1),
                                                                    delta: GridPosition(x: 0, y: -1))
        newObjective = right + up
    } else { newObjective = [] }
    let observations = try memoryRows(condition, count: count, seed: train[0])
    func elapsedMS(_ start: ContinuousClock.Instant) -> Double {
        let part = start.duration(to: .now).components
        return Double(part.seconds) * 1000 + Double(part.attoseconds) / 1e15
    }
    let start = ContinuousClock.now
    var baselineBytes = 0, storedRecords = 0, unique = 0, active = 0, archived = 0, generation = 0
    var candidateEvaluations = 0, routeRowEvaluations = 0, primitiveAttempts = 0, sealedCorrect = 0, retained = 0
    var newObjectiveCorrect = 0
    var nextBytes = 0, winner = "", scoreParity = "na", frozen = "na"
    var learnMS = 0.0, inferMS = 0.0
    var compositions = 0, temporalRoutes = 0, logicalPayloadBytes = 0
    var multiplicityMetadataBytes = 0, packedScoreBytes = 0, temporaryPayloadEstimate = 0
    if mode == "original" {
        let engine = FunctionalEngine(train: train, validation: validation, third: third)
        _ = await engine.develop()
        baselineBytes = try await engine.snapshot().count
        let learnStart = ContinuousClock.now
        let result = await engine.observeAndDevelop(observations.map(\.row))
        learnMS = elapsedMS(learnStart)
        winner = result.selected; candidateEvaluations = result.evaluated
        let snapshot = try await engine.snapshot()
        nextBytes = snapshot.count
        let state = try decodeFunctionalSnapshot(snapshot)
        storedRecords = state.train.count + state.validation.count + state.third.count
        unique = Set((train + validation + third).map { MemoryObservation(row: $0, context: "") } + observations).count
        active = state.active.count; archived = state.archive.reduce(0) { $0 + $1.count }; generation = state.generation
        compositions = state.tokenizer.compositions.count
        temporalRoutes = state.tokenizer.temporalRoutes.count
        logicalPayloadBytes = (state.train + state.validation + state.third).reduce(0) { $0 + $1.cells.count }
        temporaryPayloadEstimate = result.evaluated * (state.train.count + state.validation.count) * MemoryLayout<Int32>.stride
        let ordinary = structuralRouteRun(plan: prefixPlan(depth: 3), rows: state.train + state.validation,
                                          backend: .cpu, shared: false)
        primitiveAttempts = ordinary.attempts
        routeRowEvaluations = result.evaluated * (state.train.count + state.validation.count)
            + result.thirdScored * state.third.count
        let beforeFrozen = snapshot
        let inferStart = ContinuousClock.now
        for row in sealed {
            let output = await engine.infer(FunctionalObservation(cells: row.cells, width: row.width, start: row.start), learnTokens: false)
            if output.output == row.evaluatorAnswer { sealedCorrect += 1 }
        }
        for row in newObjective {
            let output = await engine.infer(FunctionalObservation(cells: row.cells, width: row.width, start: row.start), learnTokens: false)
            if output.output == row.evaluatorAnswer { newObjectiveCorrect += 1 }
        }
        inferMS = elapsedMS(inferStart)
        frozen = (try await engine.snapshot() == beforeFrozen) ? "true" : "false"
        retained = sealedCorrect
    } else {
        func wrap(_ rows: [FunctionalGrid]) -> [MemoryObservation] { rows.map { MemoryObservation(row: $0, context: "") } }
        let engine = try StructuralMemory(train: wrap(train), validation: wrap(validation), third: wrap(third),
                                          sharedPrefix: mode == "combined")
        baselineBytes = try engine.snapshot().count
        let baselineAttempts = engine.primitiveAttempts
        let baselineEvaluations = engine.candidateEvaluations
        let learnStart = ContinuousClock.now
        try engine.append(observations, partition: 0, updateScores: mode != "consolidated_full")
        if mode == "consolidated_full" { engine.rebuildScores() }
        let selected = try engine.develop()
        learnMS = elapsedMS(learnStart)
        let controlAttempts = engine.fullPrimitiveAttempts
        let controlEvaluations = engine.fullRouteRowEvaluations
        if mode == "consolidated_full" {
            let full = try engine.fullRecompute()
            guard selected.final == full.final, selected.near == full.near,
                  selected.thirdScored == full.thirdScored else { throw MemoryError.invalid }
            scoreParity = "true"
        } else {
            let full = try engine.fullRecompute()
            guard selected.train == full.train, selected.validation == full.validation,
                  selected.final == full.final, selected.near == full.near,
                  selected.thirdScored == full.thirdScored else { throw MemoryError.invalid }
            scoreParity = "true"
        }
        winner = selected.winner
        let data = try engine.snapshot()
        nextBytes = data.count
        storedRecords = engine.state.partitions.reduce(0) { $0 + $1.entries.count }
        unique = storedRecords
        active = engine.state.active.count
        archived = engine.state.archive.reduce(0) { $0 + $1.count }
        generation = engine.state.generation
        logicalPayloadBytes = engine.state.partitions.flatMap(\.entries).reduce(0) { $0 + $1.observation.row.cells.count }
        multiplicityMetadataBytes = engine.state.partitions.reduce(0) { total, partition in
            total + partition.entries.count * MemoryLayout<UInt64>.stride
                + partition.runs.count * (MemoryLayout<Int>.stride + MemoryLayout<UInt64>.stride)
        }
        packedScoreBytes = engine.state.records.flatMap(\.flags).reduce(0) { $0 + $1.count }
        temporaryPayloadEstimate = planTemporaryBytes(shared: mode == "combined")
        candidateEvaluations = prefixPlan(depth: 3).count
        routeRowEvaluations = engine.candidateEvaluations - baselineEvaluations
            + (mode == "consolidated_full" ? controlEvaluations : 0)
        primitiveAttempts = engine.primitiveAttempts - baselineAttempts
            + (mode == "consolidated_full" ? controlAttempts : 0)
        guard let route = prefixPlan(depth: 3).first(where: { $0.route.map(\.label).joined(separator: ".") == winner })?.route else {
            throw MemoryError.invalid
        }
        let inferStart = ContinuousClock.now
        for row in sealed {
            var grid = PHSBitGrid(cells: row.cells, width: row.width, start: row.start)
            if route.allSatisfy({ grid.step($0) }) && grid.output == row.evaluatorAnswer { sealedCorrect += 1 }
        }
        for row in newObjective {
            var grid = PHSBitGrid(cells: row.cells, width: row.width, start: row.start)
            if route.allSatisfy({ grid.step($0) }) && grid.output == row.evaluatorAnswer { newObjectiveCorrect += 1 }
        }
        inferMS = elapsedMS(inferStart)
        retained = sealedCorrect
        frozen = (try engine.snapshot() == data) ? "true" : "false"
    }
    let milliseconds = elapsedMS(start)
    var usage = rusage(); _ = getrusage(RUSAGE_SELF, &usage)
    return "\(condition),\(count),\(mode),\(count),\(unique),\(storedRecords),\(active),\(archived),\(generation),\(candidateEvaluations),\(routeRowEvaluations),\(primitiveAttempts),\(sealedCorrect),\(retained),\(newObjectiveCorrect),\(newObjective.count),\(baselineBytes),\(nextBytes),\(usage.ru_maxrss),\(learnMS),\(inferMS),\(milliseconds),\(winner),\(scoreParity),\(frozen),\(compositions),\(temporalRoutes),\(logicalPayloadBytes),\(multiplicityMetadataBytes),\(packedScoreBytes),\(temporaryPayloadEstimate)"
}

func planTemporaryBytes(shared: Bool) -> Int {
    let planSize = prefixPlan(depth: 3).count
    return planSize * MemoryLayout<Int32>.stride
        + (shared ? planSize * MemoryLayout<PrefixState?>.stride : MemoryLayout<PrefixState>.stride)
}

func memoryIntegrityChecks() async throws -> String {
    let seed = makeFunctionalRows(count: 8, seed: 0x5355535441494e31, width: 7, height: 6,
                                  start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let valid = makeFunctionalRows(count: 8, seed: 0x5355535441494e32, width: 7, height: 6,
                                   start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    func wrap(_ rows: [FunctionalGrid]) -> [MemoryObservation] { rows.map { MemoryObservation(row: $0, context: "") } }
    let engine = try StructuralMemory(train: wrap(seed), validation: wrap(valid), third: wrap(Array(valid.prefix(4))), sharedPrefix: true)
    let one = MemoryObservation(row: seed[0], context: "A")
    let two = MemoryObservation(row: seed[0], context: "B")
    try engine.append([one, two, one], partition: 0)
    let p = engine.state.partitions[0]
    guard p.total == 11, p.runs.suffix(3).map(\.count) == [1, 1, 1],
          p.entries.contains(where: { $0.observation == one && $0.count == 2 }),
          p.entries.contains(where: { $0.observation == two && $0.count == 1 }) else { throw MemoryError.invalid }
    let full = try engine.fullRecompute(), cached = try engine.develop()
    guard full.final == cached.final, full.near == cached.near,
          full.thirdScored == cached.thirdScored else { throw MemoryError.invalid }
    let reference = FunctionalEngine(train: seed, validation: valid, third: Array(valid.prefix(4)))
    _ = await reference.develop()
    _ = await reference.observeAndDevelop([seed[0], seed[0], seed[0]])
    let expanded = await reference.scoringAudit()
    guard expanded.train == cached.train, expanded.validation == cached.validation,
          expanded.final == cached.final, expanded.near == cached.near,
          expanded.thirdScored == cached.thirdScored,
          Set(cached.final.map { "\($0.n)/\($0.d)" }).count < cached.final.count else { throw MemoryError.invalid }
    let conflicting = try memoryRows("contradiction", count: 2, seed: seed[0])
    guard conflicting[0].row.encodedInput == conflicting[1].row.encodedInput,
          conflicting[0].row.evaluatorAnswer != conflicting[1].row.evaluatorAnswer else { throw MemoryError.invalid }
    let contradictionMemory = try StructuralMemory(train: wrap(seed), validation: wrap(valid),
                                                    third: wrap(Array(valid.prefix(4))), sharedPrefix: false)
    try contradictionMemory.append(conflicting, partition: 0)
    let contradictionReference = FunctionalEngine(train: seed, validation: valid, third: Array(valid.prefix(4)))
    _ = await contradictionReference.develop()
    _ = await contradictionReference.observeAndDevelop(conflicting.map(\.row))
    let contradictory = try contradictionMemory.choose(), expandedContradiction = await contradictionReference.scoringAudit()
    guard contradictory.train == expandedContradiction.train,
          contradictory.validation == expandedContradiction.validation,
          contradictory.final == expandedContradiction.final,
          contradictory.near == expandedContradiction.near else { throw MemoryError.invalid }
    var emptyRejected = false
    do { _ = try StructuralMemory(train: [], validation: wrap(valid), third: wrap(Array(valid.prefix(4))), sharedPrefix: false) }
    catch MemoryError.invalid { emptyRejected = true }
    guard emptyRejected else { throw MemoryError.invalid }
    let beforeFrozen = try await reference.snapshot()
    _ = await reference.infer(FunctionalObservation(cells: seed[0].cells, width: seed[0].width,
                                                    start: seed[0].start), learnTokens: false)
    guard try await reference.snapshot() == beforeFrozen else { throw MemoryError.invalid }
    let migrated = try StructuralMemory.migrateLegacy(beforeFrozen)
    guard migrated.state.partitions[0].total == 11,
          try migrated.choose().final == expanded.final else { throw MemoryError.invalid }

    let otherTrain = makeFunctionalRows(count: 8, seed: 0x4d41544854524149, width: 7, height: 6,
                                        start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 1, y: 0))
    let conditional = try StructuralMemory(train: wrap(otherTrain), validation: wrap(valid),
                                           third: wrap(Array(otherTrain.prefix(4))), sharedPrefix: false)
    let conditionalReference = FunctionalEngine(train: otherTrain, validation: valid, third: Array(otherTrain.prefix(4)))
    _ = await conditionalReference.develop()
    let conditionalExpanded = await conditionalReference.scoringAudit()
    let conditionalCached = try conditional.choose()
    guard conditionalCached.thirdScored > 0,
          conditionalExpanded.train == conditionalCached.train,
          conditionalExpanded.validation == conditionalCached.validation,
          conditionalExpanded.final == conditionalCached.final,
          conditionalExpanded.near == conditionalCached.near,
          conditionalExpanded.thirdScored == conditionalCached.thirdScored else { throw MemoryError.invalid }
    let data = try engine.snapshot()
    let restored = try StructuralMemory.restore(data)
    guard try restored.snapshot() == data else { throw MemoryError.invalid }
    try restored.append([one], partition: 0, count: 10)
    guard try restored.choose().final == restored.fullRecompute().final else { throw MemoryError.invalid }
    do { try restored.append([one], partition: 0, count: UInt64.max); throw MemoryError.invalid }
    catch MemoryError.overflow { }
    do { _ = try StructuralMemory.restore(Data(data.dropLast())); throw MemoryError.invalid }
    catch MemoryError.malformed { }
    var corrupted = data; corrupted[20] ^= 1
    do { _ = try StructuralMemory.restore(corrupted); throw MemoryError.invalid }
    catch MemoryError.checksum { }
    func revised(_ edit: (inout [String: Any]) throws -> Void) throws -> Data {
        var json = try JSONSerialization.jsonObject(with: Data(data[14..<(data.count - 32)])) as! [String: Any]
        try edit(&json)
        let payload = try JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])
        var result = Data([0x50, 0x48, 0x53, 0x4d])
        appendEngineInteger(UInt16(1), to: &result)
        appendEngineInteger(UInt64(payload.count), to: &result)
        result.append(payload); result.append(contentsOf: SHA256.hash(data: payload))
        return result
    }
    let inconsistent = try revised { json in
        var parts = json["partitions"] as! [[String: Any]]
        parts[0]["total"] = 999
        json["partitions"] = parts
    }
    var rejected = false
    do { _ = try StructuralMemory.restore(inconsistent) }
    catch MemoryError.invalid { rejected = true }
    guard rejected else { throw MemoryError.invalid }
    let duplicate = try revised { json in
        var parts = json["partitions"] as! [[String: Any]]
        var entries = parts[0]["entries"] as! [[String: Any]]
        entries.append(entries[0]); parts[0]["entries"] = entries
        json["partitions"] = parts
    }
    rejected = false
    do { _ = try StructuralMemory.restore(duplicate) }
    catch MemoryError.invalid { rejected = true }
    guard rejected else { throw MemoryError.invalid }
    let stale = try revised { json in json["revision"] = -1 }
    rejected = false
    do { _ = try StructuralMemory.restore(stale) }
    catch MemoryError.invalid { rejected = true }
    guard rejected else { throw MemoryError.invalid }
    rejected = false
    do { _ = try StructuralMemory.restore(data, minimumRevision: engine.state.revision + 1) }
    catch MemoryError.invalid { rejected = true }
    guard rejected else { throw MemoryError.invalid }
    return "identity/context/order/count; all 258 expanded versus cached train/validation/final scores, ties, near-set and conditional third; frozen inference; legacy migration; restore/update; overflow, truncation and corruption passed"
}

func memoryRestartWrite(_ path: String) throws {
    let seed = makeFunctionalRows(count: 8, seed: 0x5355535441494e31, width: 7, height: 6,
                                  start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let valid = makeFunctionalRows(count: 8, seed: 0x5355535441494e32, width: 7, height: 6,
                                   start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    func wrap(_ rows: [FunctionalGrid]) -> [MemoryObservation] { rows.map { MemoryObservation(row: $0, context: "") } }
    let engine = try StructuralMemory(train: wrap(seed), validation: wrap(valid), third: wrap(Array(valid.prefix(4))), sharedPrefix: true)
    try engine.append(try memoryRows("context", count: 100, seed: seed[0]), partition: 0)
    _ = try engine.develop()
    let data = try engine.snapshot()
    try data.write(to: URL(fileURLWithPath: path), options: .atomic)
    print("written_bytes=\(data.count);train_total=\(engine.state.partitions[0].total);unique=\(engine.state.partitions[0].entries.count);active=\(engine.state.active.count)")
}

func memoryRestartRead(_ path: String) throws {
    let original = try Data(contentsOf: URL(fileURLWithPath: path))
    let engine = try StructuralMemory.restore(original)
    guard try engine.snapshot() == original, engine.state.partitions[0].total == 108,
          engine.state.active.count == 8 else { throw MemoryError.invalid }
    let seed = engine.state.partitions[0].entries[0].observation
    try engine.append([seed], partition: 0, count: 100)
    let result = try engine.develop(), full = try engine.fullRecompute()
    guard result.final == full.final, result.near == full.near,
          engine.state.partitions[0].total == 208 else { throw MemoryError.invalid }
    let next = try engine.snapshot()
    try next.write(to: URL(fileURLWithPath: path + ".continued"), options: .atomic)
    print("restored_bytes=\(original.count);continued_bytes=\(next.count);train_total=\(engine.state.partitions[0].total);winner=\(result.winner);active=\(engine.state.active.count);generation=\(engine.state.generation)")
}

func validationIsolationProbe() async throws -> String {
    let train = makeFunctionalRows(count: 8, seed: 0x56414c545241494e, width: 7, height: 6,
                                   start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let first = makeFunctionalRows(count: 8, seed: 0x56414c4649525354, width: 7, height: 6,
                                   start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let second = makeFunctionalRows(count: 8, seed: 0x56414c5345434f4e, width: 7, height: 6,
                                    start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let third = Array(first.prefix(4))
    let a = FunctionalEngine(train: train, validation: first, third: third)
    let b = FunctionalEngine(train: train, validation: second, third: third)
    _ = await a.develop(); _ = await b.develop()
    let stateA = try decodeFunctionalSnapshot(await a.snapshot())
    let stateB = try decodeFunctionalSnapshot(await b.snapshot())
    let compositionEqual = stateA.tokenizer.compositions == stateB.tokenizer.compositions
    let temporalEqual = stateA.tokenizer.temporalRoutes == stateB.tokenizer.temporalRoutes
    let thirdOverlapsValidation = third.allSatisfy { thirdRow in first.contains(thirdRow) }
    guard compositionEqual, temporalEqual, thirdOverlapsValidation else { throw MemoryError.invalid }
    return "same_train=true;validation_changed=true;composition_equal=\(compositionEqual);temporal_routes_equal=\(temporalEqual);third_subset_of_validation=\(thirdOverlapsValidation);compositions_a=\(stateA.tokenizer.compositions.count);compositions_b=\(stateB.tokenizer.compositions.count)"
}
