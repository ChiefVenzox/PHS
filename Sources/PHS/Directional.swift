import Foundation

// Reversible experimental interpretation of PHS-Sync. It does not redefine Path.run.
struct GridPosition: Equatable, Codable, Sendable { let x: Int; let y: Int }
struct DirectionalOperatorDefinition: Codable, Equatable, Sendable {
    let operation: PHS
    let frame: Frame
    let dx: Int
    let dy: Int
    let inverse: PHS
}
let experimentalGridOperators: [DirectionalOperatorDefinition] = [
    .init(operation: .up, frame: PHS.up.frame, dx: 0, dy: -1, inverse: .line),
    .init(operation: .right, frame: PHS.right.frame, dx: 1, dy: 0, inverse: .back),
    .init(operation: .diagonal, frame: PHS.diagonal.frame, dx: 1, dy: 1, inverse: .double),
    .init(operation: .back, frame: PHS.back.frame, dx: -1, dy: 0, inverse: .right),
    .init(operation: .line, frame: PHS.line.frame, dx: 0, dy: 1, inverse: .up),
    .init(operation: .double, frame: PHS.double.frame, dx: -1, dy: -1, inverse: .diagonal)
]
struct GridStep: Equatable, Sendable {
    let operation: PHS
    let previous: GridPosition
    let previousBit: UInt8
}
struct PHSBitGrid: Equatable, Sendable {
    let cells: [UInt8]
    let width: Int
    private(set) var position: GridPosition
    private(set) var currentBit: UInt8
    private(set) var propagatedBits: [UInt8] = []
    private(set) var route: [PHS] = []
    private(set) var trace: [GridStep] = []

    init(cells: [UInt8], width: Int, start: GridPosition) {
        precondition(width > 0 && !cells.isEmpty && cells.allSatisfy { $0 <= 1 })
        precondition(start.x >= 0 && start.x < width && start.y >= 0 && start.y * width + start.x < cells.count)
        self.cells = cells
        self.width = width
        position = start
        currentBit = cells[start.y * width + start.x]
    }

    private func delta(_ operation: PHS) -> (Int, Int) {
        switch operation {
        case .up: (0, -1)
        case .right: (1, 0)
        case .diagonal: (1, 1)
        case .back: (-1, 0)
        case .line: (0, 1)
        case .double: (-1, -1)
        }
    }

    @discardableResult mutating func step(_ operation: PHS) -> Bool {
        step(frame: operation.frame)
    }

    @discardableResult mutating func step(frame: Frame) -> Bool {
        guard let operation = PHS.decode(frame) else { return false }
        guard route.count < 4096 else { return false }
        let (dx, dy) = delta(operation)
        let next = GridPosition(x: position.x + dx, y: position.y + dy)
        let index = next.y * width + next.x
        guard next.x >= 0, next.x < width, next.y >= 0, index >= 0, index < cells.count else { return false }
        trace.append(GridStep(operation: operation, previous: position, previousBit: currentBit))
        route.append(operation)
        position = next
        currentBit = cells[index]
        propagatedBits.append(currentBit)
        return true
    }

    mutating func undoLast() -> Bool {
        guard let previous = trace.popLast(), !route.isEmpty, !propagatedBits.isEmpty else { return false }
        route.removeLast()
        propagatedBits.removeLast()
        position = previous.previous
        currentBit = previous.previousBit
        return true
    }

    var output: UInt8 { currentBit }
    var routeIdentity: String { route.map(\.label).joined(separator: ".") }
}

struct BitTaskExample: Sendable { let cells: [UInt8]; let output: UInt8 }

func makeBitTask(_ count: Int, seed: UInt64) -> [BitTaskExample] {
    var rng = SeededRNG(state: seed)
    // Task: return the bit at (3,2), reached from (1,1) by a two-step route.
    return (0..<count).map { _ in
        let cells = (0..<25).map { _ in UInt8(rng.next(2)) }
        return BitTaskExample(cells: cells, output: cells[2 * 5 + 3])
    }
}

func runBitRoute(_ route: [PHS], _ cells: [UInt8]) -> UInt8? {
    var machine = PHSBitGrid(cells: cells, width: 5, start: GridPosition(x: 1, y: 1))
    for operation in route where !machine.step(operation) { return nil }
    return machine.output
}

struct DirectionalChoice {
    let route: [PHS]
    let train: Score
    let validation: Score
    let combined: Score
    let nearCount: Int
    let elapsedMS: Double
}

func chooseDirectionalRoute(maxDepth: Int, train: [BitTaskExample], validation: [BitTaskExample], backend: Compute) -> DirectionalChoice {
    let clock = ContinuousClock()
    let start = clock.now
    let operations = PHS.allCases
    precondition(maxDepth >= 1 && maxDepth <= 8)
    var depth = operations.map { [$0] }
    var candidates = depth
    if maxDepth > 1 {
        for _ in 2...maxDepth {
            depth = depth.flatMap { prefix in operations.map { prefix + [$0] } }
            candidates += depth
        }
    }
    func scores(_ rows: [BitTaskExample]) -> [Score] {
        let flags: [Int32] = candidates.flatMap { route in
            rows.map { row in runBitRoute(route, row.cells) == row.output ? 1 : 0 }
        }
        return backend.counts(flags, rows: candidates.count, columns: rows.count)
            .map { Score(Int64($0) * 100, Int64(rows.count)) }
    }
    let trainingScores = scores(train)
    let validationScores = scores(validation)
    let scored = candidates.indices.map { i in
        (candidates[i], trainingScores[i], validationScores[i])
    }
    let combinedByID = Dictionary(uniqueKeysWithValues: scored.map { entry in
        (entry.0.map(\.label).joined(separator: "."), (entry.1 + entry.2) / 2)
    })
    let selection = select(combinedByID)
    let winner = scored.first { $0.0.map(\.label).joined(separator: ".") == selection.winner }!
    let elapsed = start.duration(to: clock.now).components
    let elapsedMS = Double(elapsed.seconds) * 1000 + Double(elapsed.attoseconds) / 1e15
    return DirectionalChoice(route: winner.0, train: winner.1, validation: winner.2,
                             combined: (winner.1 + winner.2) / 2, nearCount: selection.near.count,
                             elapsedMS: elapsedMS)
}

func directionalCapabilityExperiment(root: URL, backend: Compute) throws -> String {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let train = makeBitTask(96, seed: 0x504853_20261201)
    let validation = makeBitTask(48, seed: 0x56414c_20261201)
    let sealed = makeBitTask(128, seed: 0x534541_20261201)
    let primitiveRuns = (0..<21).map { _ in chooseDirectionalRoute(maxDepth: 1, train: train, validation: validation, backend: backend) }
    let composedRuns = (0..<21).map { _ in chooseDirectionalRoute(maxDepth: 3, train: train, validation: validation, backend: backend) }
    let primitive = primitiveRuns[6], composed = composedRuns[6]
    let primitiveMedian = primitiveRuns.map(\.elapsedMS).sorted()[10]
    let composedMedian = composedRuns.map(\.elapsedMS).sorted()[10]
    if backend == .gpu {
        let cpuReference = chooseDirectionalRoute(maxDepth: 3, train: train, validation: validation, backend: .cpu)
        guard cpuReference.route == composed.route, cpuReference.train == composed.train,
              cpuReference.validation == composed.validation else { throw EnginePersistenceError.invalidState }
    }
    let testHits = sealed.filter { runBitRoute(composed.route, $0.cells) == $0.output }.count
    let routeText = composed.route.map(\.label).joined(separator: ".")
    let depthOneIDs = Set(PHS.allCases.map(\.label))
    let genuinelyComposed = composed.route.count > 1 && !depthOneIDs.contains(routeText)
    guard genuinelyComposed, testHits == sealed.count else {
        throw EnginePersistenceError.invalidState
    }

    var operatorCSV = "operation,frame_length,frame_bits,dx,dy,inverse_operation,steps_to_neighbor,one_step_result,undo_restores_full_state\n"
    let vectors: [(PHS, Int, Int, PHS)] = [(.up, 0, -1, .line), (.right, 1, 0, .back),
                                           (.diagonal, 1, 1, .double), (.back, -1, 0, .right),
                                           (.line, 0, 1, .up), (.double, -1, -1, .diagonal)]
    let cells = (0..<25).map { UInt8($0 % 2) }
    for (operation, dx, dy, inverse) in vectors {
        var machine = PHSBitGrid(cells: cells, width: 5, start: GridPosition(x: 2, y: 2))
        guard machine.step(frame: operation.frame) else { throw EnginePersistenceError.invalidState }
        operatorCSV += "\(operation.label),\(operation.frame.length),\(operation.frame.bits),\(dx),\(dy),\(inverse.label),1,\(machine.output),true\n"
        let before = PHSBitGrid(cells: cells, width: 5, start: GridPosition(x: 2, y: 2))
        guard machine.undoLast(), machine == before else { throw EnginePersistenceError.invalidState }
        var inverseMachine = before
        guard inverseMachine.step(operation), inverseMachine.step(inverse),
              inverseMachine.position == before.position, inverseMachine.currentBit == before.currentBit else {
            throw EnginePersistenceError.invalidState
        }
    }
    var invalidFrame = PHSBitGrid(cells: cells, width: 5, start: GridPosition(x: 2, y: 2))
    guard !invalidFrame.step(frame: Frame(length: 7, bits: 0xff)),
          invalidFrame == PHSBitGrid(cells: cells, width: 5, start: GridPosition(x: 2, y: 2)) else {
        throw EnginePersistenceError.invalidState
    }
    try operatorCSV.write(to: root.appendingPathComponent("PHS_SYNC_OPERATORS.csv"), atomically: true, encoding: .utf8)

    let maxDepthCSV = "candidate_limit,backend,samples,median_ms,selected_route,train_percent,validation_percent,heldout_percent,near_eight_count\n"
        + "1,\(backend.rawValue),21,\(String(format: "%.6f", primitiveMedian)),\(primitive.route.map(\.label).joined(separator: ".")),\(primitive.train.description),\(primitive.validation.description),\(sealed.filter { runBitRoute(primitive.route, $0.cells) == $0.output }.count * 100 / sealed.count),\(primitive.nearCount)\n"
        + "3,\(backend.rawValue),21,\(String(format: "%.6f", composedMedian)),\(routeText),\(composed.train.description),\(composed.validation.description),\(testHits * 100 / sealed.count),\(composed.nearCount)\n"
    try maxDepthCSV.write(to: root.appendingPathComponent("PHS_SYNC_DISCOVERY_\(backend.rawValue.uppercased())_21SAMPLE.csv"), atomically: true, encoding: .utf8)
    let benchmarkCSV = "backend,candidate_depth,candidates,train_examples,validation_examples,full_scoring_median_ms,samples,route_ops_executed,aggregation_scope\n"
        + "\(backend.rawValue),1,6,\(train.count),\(validation.count),\(String(format: "%.6f", primitiveMedian)),21,CPU,MLX only reduces completed match flags\n"
        + "\(backend.rawValue),3,258,\(train.count),\(validation.count),\(String(format: "%.6f", composedMedian)),21,CPU,MLX only reduces completed match flags\n"
    try benchmarkCSV.write(to: root.appendingPathComponent("PHS_SYNC_BENCHMARK_\(backend.rawValue.uppercased())_21SAMPLE.csv"), atomically: true, encoding: .utf8)
    return "backend \(backend.rawValue); selected \(routeText); train \(composed.train.description), validation \(composed.validation.description), sealed \(testHits)/\(sealed.count); primitive-only sealed \(sealed.filter { runBitRoute(primitive.route, $0.cells) == $0.output }.count)/\(sealed.count); GPU exact CPU score/route parity \(backend == .gpu)"
}
