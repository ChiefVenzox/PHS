import Dispatch
import Foundation

// Small exact rational arithmetic for prototype scoring. Int64 products must fit.
struct Score: Comparable, Sendable, CustomStringConvertible, Codable {
    let n: Int64
    let d: Int64
    init(_ n: Int64, _ d: Int64 = 1) {
        precondition(d > 0)
        var a = Swift.abs(n), b = d
        while b != 0 { (a, b) = (b, a % b) }
        let g = max(a, 1)
        self.n = n / g; self.d = d / g
    }
    static func < (a: Self, b: Self) -> Bool {
        let x = a.n.multipliedFullWidth(by: b.d), y = b.n.multipliedFullWidth(by: a.d)
        return x.high == y.high ? x.low < y.low : x.high < y.high
    }
    static func + (a: Self, b: Self) -> Self { Self(a.n*b.d+b.n*a.d, a.d*b.d) }
    static func - (a: Self, b: Self) -> Self { Self(a.n*b.d-b.n*a.d, a.d*b.d) }
    static func / (a: Self, b: Int64) -> Self { Self(a.n, a.d*b) }
    var magnitude: Self { Self(Swift.abs(n), d) }
    var basisPoints: UInt32 { UInt32(n * 100 / d) }
    var description: String { String(Double(n) / Double(d)) }
}
// Numerically equal only as a provisional experiment: these thresholds have different meanings.
let learningTolerance = Score(8)
let thirdValidationThreshold = Score(8)

struct Frame: Equatable, Sendable, Codable { let length: UInt8; let bits: UInt8 }
enum PHS: CaseIterable, Sendable, Hashable, Codable {
    case up, right, diagonal, back, line, double
    var label: String {
        switch self {
        case .up: "up"
        case .right: "right"
        case .diagonal: "diagonal"
        case .back: "back"
        case .line: "line"
        case .double: "double"
        }
    }
    var frame: Frame {
        switch self {
        case .up:       Frame(length: 1, bits: 0b1)
        case .right:    Frame(length: 2, bits: 0b01)
        case .diagonal: Frame(length: 3, bits: 0b010)
        case .back:     Frame(length: 2, bits: 0b10)
        case .line:     Frame(length: 4, bits: 0b0100)
        case .double:   Frame(length: 4, bits: 0b1010)
        }
    }
    static func decode(_ f: Frame) -> PHS? { allCases.first { $0.frame == f } }
}
struct Pair: Hashable, Sendable, Codable { let left: UInt32; let right: UInt32 }
struct Route: Sendable, Codable { let time: UInt64; let id: UInt32 }
enum PHSArchiveError: Error { case malformed, unsupportedVersion }
struct RestoredPHSArchive { let text: String; let trainingByteCount: UInt64; var tokenizer: Tokenizer }
struct Tokenizer {
    private var pairs: [Pair: UInt32] = [:]
    private var children: [UInt32: Pair] = [:]
    private var times: [UInt32: UInt64] = [:]
    private var routes: [UInt64: UInt32] = [:]
    private var clock: UInt64 = 0
    init() { }
    var compositionRecords: [(id: UInt32, left: UInt32, right: UInt32)] {
        children.map { (id: $0.key, left: $0.value.left, right: $0.value.right) }.sorted { $0.id < $1.id }
    }
    var temporalRecords: [(id: UInt32, time: UInt64)] {
        times.map { (id: $0.key, time: $0.value) }.sorted { $0.id < $1.id }
    }
    var persistentState: TokenizerPersistentState {
        TokenizerPersistentState(
            compositions: compositionRecords.map { CompositionRecord(id: $0.id, left: $0.left, right: $0.right) },
            temporalRoutes: temporalRecords.map { TemporalRecord(id: $0.id, time: $0.time) },
            clock: clock)
    }
    init(restoring state: TokenizerPersistentState) throws {
        guard state.clock <= UInt64(UInt32.max) else { throw EnginePersistenceError.invalidState }
        self.init()
        for (index, record) in state.compositions.enumerated() {
            guard let expected = UInt32(exactly: index), record.id == 256 &+ expected,
                  record.left < record.id, record.right < record.id,
                  (record.left < 256 || children[record.left] != nil),
                  (record.right < 256 || children[record.right] != nil) else {
                throw EnginePersistenceError.invalidState
            }
            let pair = Pair(left: record.left, right: record.right)
            guard pairs[pair] == nil else { throw EnginePersistenceError.invalidState }
            pairs[pair] = record.id
            children[record.id] = pair
        }
        for record in state.temporalRoutes {
            guard record.time > 0, record.time <= state.clock,
                  record.id < 256 || children[record.id] != nil,
                  times[record.id] == nil, routes[record.time] == nil else {
                throw EnginePersistenceError.invalidState
            }
            times[record.id] = record.time
            routes[record.time] = record.id
        }
        guard (state.temporalRoutes.map(\.time).max() ?? 0) == state.clock || state.clock == 0 else {
            throw EnginePersistenceError.invalidState
        }
        clock = state.clock
    }
    mutating func pair(_ a: UInt32, _ b: UInt32) -> UInt32 {
        let key = Pair(left: a, right: b)
        if let id = pairs[key] { return id }
        let id = UInt32(exactly: UInt64(pairs.count) + 256)!
        pairs[key] = id; children[id] = key
        return id
    }
    mutating func encode(_ text: String, learn: Bool = false) -> [UInt32] {
        var seq = text.utf8.map(UInt32.init)
        while seq.count > 1 {
            var next: [UInt32] = []
            next.reserveCapacity(seq.count)
            var j = 0
            while j < seq.count {
                let a = seq[j]
                if j + 1 == seq.count { next.append(a); break }
                let b = seq[j+1]
                if let id = pairs[Pair(left: a, right: b)] { next.append(id) }
                else if learn { next.append(pair(a, b)) }
                else { next.append(a); next.append(b) }
                j += 2
            }
            if next.count == seq.count { break }
            seq = next
        }
        return seq
    }
    func expand(_ id: UInt32) -> [UInt8] {
        var stack = [id], out: [UInt8] = []
        while let n = stack.popLast() {
            if n < 256 { out.append(UInt8(n)) }
            else {
                guard let p = children[n] else { preconditionFailure("Unknown token ID") }
                stack.append(p.right); stack.append(p.left)
            }
        }
        return out
    }
    func decode(_ ids: [UInt32]) -> String {
        let bytes = ids.flatMap { expand($0) }
        guard let text = String(bytes: bytes, encoding: .utf8) else { preconditionFailure("Invalid UTF-8") }
        return text
    }
    mutating func timestamp(_ id: UInt32) -> UInt64 {
        if let a = times[id] { return a }
        precondition(clock < UInt64(UInt32.max), "V0.1 packed address exhausted; no truncation reuse")
        clock += 1; times[id] = clock; routes[clock] = id
        return clock
    }
    mutating func conversion(_ id: UInt32) -> UInt64 {
        let a = timestamp(id)
        // Provisional packing: time low word + token ID. Full time remains in table.
        return (UInt64(UInt32(truncatingIfNeeded: a)) << 32) | UInt64(id)
    }
    mutating func verify(_ c: UInt64, expected id: UInt32) -> (value: UInt64, third: Bool) {
        let a = timestamp(id)
        let v1 = UInt32(truncatingIfNeeded: c) == id
        let v2 = UInt32(c >> 32) == UInt32(truncatingIfNeeded: a)
        // Recovery uses trusted original token ID and time, not autonomous error correction.
        if !v1 || !v2 { return (conversion(id), true) }
        return (c, false)
    }
    mutating func routeKey(_ id: UInt32) -> Route { Route(time: timestamp(id), id: id) }
    func resolve(_ route: Route) -> UInt32? {
        guard routes[route.time] == route.id else { return nil }
        return route.id
    }
    static func restorePHSRecord(_ data: Data) throws -> RestoredPHSArchive {
        guard Array(data.prefix(4)) == [0x50, 0x48, 0x53, 0x31] else { throw PHSArchiveError.malformed }
        var offset = 4
        func read<T: FixedWidthInteger>(_ type: T.Type) -> T? {
            let width = MemoryLayout<T>.size
            guard offset <= data.count, width <= data.count - offset else { return nil }
            var value: T = 0
            for byte in data[offset..<(offset + width)] { value = (value << 8) | T(byte) }
            offset += width
            return value
        }
        guard let version: UInt16 = read(UInt16.self), version == 1 else { throw PHSArchiveError.unsupportedVersion }
        guard let flags: UInt16 = read(UInt16.self), flags == 0,
              let rawLength: UInt64 = read(UInt64.self),
              let trainingLength: UInt64 = read(UInt64.self),
              let tokenCount: UInt64 = read(UInt64.self),
              let definitionCount: UInt32 = read(UInt32.self),
              let routeCount: UInt32 = read(UInt32.self),
              let symbolCount: UInt16 = read(UInt16.self),
              let reserved: UInt32 = read(UInt32.self), reserved == 0,
              let rawLengthInt = Int(exactly: rawLength),
              let tokenCountInt = Int(exactly: tokenCount) else { throw PHSArchiveError.malformed }
        guard UInt64(definitionCount) <= UInt64((data.count - offset) / 12) else { throw PHSArchiveError.malformed }
        var tokenizer = Tokenizer()
        for i in 0..<Int(definitionCount) {
            guard let id: UInt32 = read(UInt32.self), let left: UInt32 = read(UInt32.self), let right: UInt32 = read(UInt32.self),
                  let expectedIndex = UInt32(exactly: i), id == 256 &+ expectedIndex,
                  left < id, right < id,
                  (left < 256 || tokenizer.children[left] != nil),
                  (right < 256 || tokenizer.children[right] != nil) else { throw PHSArchiveError.malformed }
            let pair = Pair(left: left, right: right)
            guard tokenizer.pairs[pair] == nil else { throw PHSArchiveError.malformed }
            tokenizer.pairs[pair] = id
            tokenizer.children[id] = pair
        }
        guard UInt64(routeCount) <= UInt64((data.count - offset) / 12) else { throw PHSArchiveError.malformed }
        for _ in 0..<Int(routeCount) {
            guard let id: UInt32 = read(UInt32.self), let time: UInt64 = read(UInt64.self),
                  time > 0, time <= UInt64(UInt32.max),
                  id < 256 || tokenizer.children[id] != nil,
                  tokenizer.times[id] == nil, tokenizer.routes[time] == nil else { throw PHSArchiveError.malformed }
            tokenizer.times[id] = time
            tokenizer.routes[time] = id
            tokenizer.clock = max(tokenizer.clock, time)
        }
        guard symbolCount == UInt16(PHS.allCases.count) else { throw PHSArchiveError.malformed }
        for expected in PHS.allCases.map(\.frame) {
            guard let length: UInt8 = read(UInt8.self), let bits: UInt8 = read(UInt8.self),
                  Frame(length: length, bits: bits) == expected,
                  PHS.decode(Frame(length: length, bits: bits)) != nil else { throw PHSArchiveError.malformed }
        }
        var output: [UInt8] = []
        for _ in 0..<tokenCountInt {
            guard let packed: UInt64 = read(UInt64.self) else { throw PHSArchiveError.malformed }
            let id = UInt32(truncatingIfNeeded: packed)
            let time = UInt64(UInt32(truncatingIfNeeded: packed >> 32))
            guard tokenizer.routes[time] == id else { throw PHSArchiveError.malformed }
            output.append(contentsOf: tokenizer.expand(id))
        }
        guard offset == data.count, output.count == rawLengthInt,
              let text = String(bytes: output, encoding: .utf8) else { throw PHSArchiveError.malformed }
        return RestoredPHSArchive(text: text, trainingByteCount: trainingLength, tokenizer: tokenizer)
    }
}

struct Example: Sendable, Codable { let input: String; let output: String }
func splitInput(_ s: String) -> [String] { s.split(separator: "|", omittingEmptySubsequences: false).map(String.init) }
// Immutable recursive paths; Swift value semantics allow safe snapshot transfer.
indirect enum Path: Equatable, Sendable, Codable {
    case leaf(String, [Frame])
    case branch(String, [String: Path], Path)
    var name: String { switch self { case .leaf(let n, _), .branch(let n, _, _): n } }
    func copied() -> Path {
        switch self {
        case .leaf(let n, let p): .leaf(n + "c", p)
        case .branch(let n, let b, let f): .branch(n + "c", b, f)
        }
    }
    func containsProgram(_ candidate: Path) -> Bool {
        switch (self, candidate) {
        case (.leaf(_, let a), .leaf(_, let b)): return a == b
        case (.branch(_, let branches, let fallback), _):
            return branches.values.contains { $0.containsProgram(candidate) } || fallback.containsProgram(candidate)
        default: return false
        }
    }
    func run(_ text: String) -> String? {
        let p = splitInput(text)
        guard p.count == 3 else { return nil }
        let (tag, a, b) = (p[0], p[1], p[2])
        switch self {
        case .branch(_, let branches, let fallback): return (branches[tag] ?? fallback).run(text)
        case .leaf(_, let program):
            var value: String?
            for f in program {
                guard let op = PHS.decode(f) else { return nil }
                switch op {
                case .up: value = a
                case .right: value = b
                case .diagonal: value = a + b
                case .back: value = b + a
                case .line: value = text
                case .double: return value
                }
            }
            return nil
        }
    }
    static func make(_ name: String, _ op: PHS) -> Path { .leaf(name, [op.frame, PHS.double.frame]) }
}
func accuracies(_ paths: [Path], _ rows: [Example], _ backend: Compute) -> [Score] {
    precondition(!rows.isEmpty && rows.count <= 1000)
    guard !paths.isEmpty else { return [] }
    let flags: [Int32] = paths.flatMap { p in rows.map { p.run($0.input) == $0.output ? 1 : 0 } }
    return backend.counts(flags, rows: paths.count, columns: rows.count).map { Score(Int64($0) * 100, Int64(rows.count)) }
}
func accuracy(_ path: Path, _ rows: [Example], _ backend: Compute = .cpu) -> Score {
    accuracies([path], rows, backend)[0]
}
struct Evidence: Sendable, Codable {
    let train: [Example]; let check: [Example]; let third: [Example]
    let backend: Compute
    init(train: [Example], check: [Example], third: [Example], backend: Compute = .cpu) {
        precondition([train, check, third].allSatisfy { !$0.isEmpty && $0.count <= 1000 })
        self.train = train; self.check = check; self.third = third; self.backend = backend
    }
    func validations(_ paths: [Path]) -> [(score: Score, packed: UInt64, usedThird: Bool)] {
        let a = accuracies(paths, train, backend), b = accuracies(paths, check, backend)
        let pending = paths.indices.filter { (a[$0] - b[$0]).magnitude > thirdValidationThreshold }
        let extra = accuracies(pending.map { paths[$0] }, third, backend)
        let c = Dictionary(uniqueKeysWithValues: zip(pending, extra))
        return paths.indices.map { i in
            let d1 = a[i], d2 = b[i]
            let packed = (UInt64(d1.basisPoints) << 32) | UInt64(d2.basisPoints)
            let total = c[i].map { (d1 + d2 + $0) / 3 } ?? ((d1 + d2) / 2)
            return (total, packed, c[i] != nil)
        }
    }
    func validation(_ p: Path) -> (score: Score, packed: UInt64, usedThird: Bool) { validations([p])[0] }
    func score(_ p: Path) -> Score { validation(p).score }
    func appended(_ extra: Evidence) -> Evidence {
        Evidence(train: train + extra.train, check: check + extra.check, third: third + extra.third, backend: backend)
    }
}
enum CandidateSelection: Sendable {
    case unresolvedNoValidCandidate
    case selected(winner: String, near: [String])
}
func selectIfAvailable(_ scores: [String: Score]) -> CandidateSelection {
    guard !scores.isEmpty else { return .unresolvedNoValidCandidate }
    let best = scores.values.max()!
    let winner = scores.keys.filter { scores[$0]! == best }.sorted().first!
    return .selected(winner: winner, near: scores.keys.filter { best - scores[$0]! <= learningTolerance }.sorted())
}
func select(_ scores: [String: Score]) -> (winner: String, near: [String]) {
    guard case .selected(let winner, let near) = selectIfAvailable(scores) else {
        preconditionFailure("select requires at least one valid candidate")
    }
    return (winner, near)
}
struct Snapshot: Sendable { let paths: [Path]; let generation: Int; let revision: Int }
enum AnswerResolution: Sendable, Equatable { case selected, unresolvedNoValidCandidate, invalidInputShape }
struct Answer: Sendable { let output: String?; let near: [Path]; let snapshot: Snapshot; let t64: UInt64?; let resolution: AnswerResolution }
struct Proposal: Sendable { let base: Snapshot; let merged: Path }
// Pure background calculation: no mutation of live engine state.
func evolve(_ near: [Path], _ base: Snapshot, _ evidence: Evidence) -> Proposal? {
    guard near.count >= 2 else { return nil }
    let copies = near.map { $0.copied() }
    let tags = Set(evidence.train.map { splitInput($0.input)[0] }).sorted()
    func best(_ paths: [Path], scoring: (Path) -> Score) -> Path {
        paths.sorted { a, b in
            let sa = scoring(a), sb = scoring(b)
            return sa == sb ? a.name < b.name : sa > sb
        }.first!
    }
    var branches: [String: Path] = [:]
    for tag in tags {
        let rows = evidence.train.filter { splitInput($0.input)[0] == tag }
        branches[tag] = best(copies) { accuracy($0, rows, evidence.backend) }
    }
    let fallback = best(near, scoring: evidence.score)
    let merged = Path.branch("E\(base.generation + 1)", branches, fallback)
    let all = evidence.train + evidence.check + evidence.third
    let preserves = all.allSatisfy { row in
        !base.paths.contains { $0.run(row.input) == row.output } || merged.run(row.input) == row.output
    }
    guard preserves, evidence.score(merged) > base.paths.map(evidence.score).max()! else { return nil }
    return Proposal(base: base, merged: merged)
}
actor Engine {
    private var tokenizer: Tokenizer
    private(set) var active: [Path]
    private(set) var archive: [[Path]]
    private(set) var generation: Int
    private(set) var evolutionRecords: [EvolutionRecord]
    private var evidence: Evidence
    private var revision = 0
    init(_ evidence: Evidence) {
        tokenizer = Tokenizer()
        active = [Path.make("N1", .up), Path.make("N2", .right)]
        archive = []
        generation = 0
        evolutionRecords = []
        self.evidence = evidence
    }
    private init(restoring state: EnginePersistentState, tokenizer: Tokenizer) {
        self.tokenizer = tokenizer
        active = state.active
        archive = state.archive
        generation = state.generation
        evolutionRecords = state.evolutionRecords
        evidence = state.evidence
        revision = state.revision
    }
    func snapshotData() throws -> Data { try encodeEngineSnapshot(persistentState) }
    private var persistentState: EnginePersistentState {
        EnginePersistentState(tokenizer: tokenizer.persistentState, directionalDefinitions: experimentalGridOperators,
                             active: active, archive: archive,
                             generation: generation, revision: revision, evidence: evidence,
                             evolutionRecords: evolutionRecords)
    }
    static func restore(snapshot data: Data) throws -> Engine {
        let state = try decodeEngineSnapshot(data)
        let tokenizer = try Tokenizer(restoring: state.tokenizer)
        return Engine(restoring: state, tokenizer: tokenizer)
    }
    // New labeled observations, not automatic natural-language truth discovery.
    func observe(_ extra: Evidence) { evidence = evidence.appended(extra); revision += 1 }
    // Explicit proposal using only the existing PHS primitive vocabulary.
    func offer(_ path: Path) -> Bool {
        guard !active.contains(where: { $0.name == path.name }) else { return false }
        active.append(path); revision += 1; return true
    }
    /// Enumerates one-operation programs encoded by the PHS symbol set.
    /// This finite primitive search is provisional, not open-ended semantic discovery.
    func discoverPrimitiveRoutes() -> [String] {
        var discovered: [String] = []
        for operation in PHS.allCases where operation != .double {
            let candidate = Path.make("primitive.\(operation.label)", operation)
            guard !active.contains(where: { $0.containsProgram(candidate) }) else { continue }
            active.append(candidate)
            discovered.append(candidate.name)
        }
        if !discovered.isEmpty { revision += 1 }
        return discovered
    }
    func answer(_ input: String, learnTokens: Bool = true) -> Answer {
        let ids = tokenizer.encode(input, learn: learnTokens)
        var routes: [Route] = []
        for id in ids {
            let c = tokenizer.conversion(id)
            precondition(!tokenizer.verify(c, expected: id).third)
            routes.append(tokenizer.routeKey(id))
        }
        let resolved = routes.map { tokenizer.resolve($0)! }
        let decoded = tokenizer.decode(resolved)
        let snapshot = Snapshot(paths: active, generation: generation, revision: revision)
        let paths = active.filter { $0.run(decoded) != nil }
        guard !paths.isEmpty else {
            let shapeValid = splitInput(decoded).count == 3
            return Answer(output: nil, near: [], snapshot: snapshot, t64: nil,
                          resolution: shapeValid ? .unresolvedNoValidCandidate : .invalidInputShape)
        }
        let scores = Dictionary(uniqueKeysWithValues: zip(paths.map(\.name), evidence.validations(paths).map(\.score)))
        guard case .selected(let winner, let nearNames) = selectIfAvailable(scores) else {
            return Answer(output: nil, near: [], snapshot: snapshot, t64: nil, resolution: .unresolvedNoValidCandidate)
        }
        let chosen = paths.first { $0.name == winner }!
        let t64 = UInt64(active.firstIndex(of: chosen)! + 1)
        return Answer(output: chosen.run(decoded), near: nearNames.map { n in paths.first { $0.name == n }! },
                      snapshot: snapshot, t64: t64, resolution: .selected)
    }
    func learn(_ answer: Answer) async -> Bool {
        let evidence = self.evidence
        let near = answer.near, base = answer.snapshot
        guard generation == base.generation, revision == base.revision, active == base.paths else {
            evolutionRecords.append(EvolutionRecord(generation: base.generation, revision: base.revision,
                                                     outcome: .rejected, candidate: nil, score: nil,
                                                     validationPacked: nil, usedThirdValidation: nil,
                                                     reason: "stale_before_proposal"))
            return false
        }
        let proposal = await Task.detached(priority: .utility) { evolve(near, base, evidence) }.value
        guard let p = proposal else {
            evolutionRecords.append(EvolutionRecord(generation: base.generation, revision: base.revision,
                                                     outcome: .rejected, candidate: nil, score: nil,
                                                     validationPacked: nil, usedThirdValidation: nil,
                                                     reason: "no_valid_improvement"))
            return false
        }
        guard generation == p.base.generation, revision == p.base.revision, active == p.base.paths else {
            evolutionRecords.append(EvolutionRecord(generation: p.base.generation, revision: p.base.revision,
                                                     outcome: .rejected, candidate: p.merged, score: nil,
                                                     validationPacked: nil, usedThirdValidation: nil,
                                                     reason: "stale_after_proposal"))
            return false
        }
        archive.append(active); active = [p.merged]; generation += 1; revision += 1
        let validation = evidence.validation(p.merged)
        evolutionRecords.append(EvolutionRecord(generation: generation, revision: revision,
                                                 outcome: .accepted, candidate: p.merged, score: validation.score,
                                                 validationPacked: validation.packed,
                                                 usedThirdValidation: validation.usedThird,
                                                 reason: "validated_improvement"))
        return true
    }
}
