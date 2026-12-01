// PHS V0.1 — Swift 6, experimental port of PHS_v01.py.
// No Python, external dependencies, MLX, Core ML, or gradient optimizers.
// Run: swiftc -O -swift-version 6 PHS_v01.swift -o phs && ./phs
import Dispatch

// Small exact rational arithmetic for prototype scoring. Int64 products must fit.
struct Score: Comparable, Sendable, CustomStringConvertible {
    let n: Int64
    let d: Int64
    init(_ n: Int64, _ d: Int64 = 1) {
        precondition(d > 0)
        var a = Swift.abs(n), b = d
        while b != 0 { (a, b) = (b, a % b) }
        let g = max(a, 1)
        self.n = n / g; self.d = d / g
    }
    static func < (a: Self, b: Self) -> Bool { a.n * b.d < b.n * a.d }
    static func + (a: Self, b: Self) -> Self { Self(a.n*b.d+b.n*a.d, a.d*b.d) }
    static func - (a: Self, b: Self) -> Self { Self(a.n*b.d-b.n*a.d, a.d*b.d) }
    static func / (a: Self, b: Int64) -> Self { Self(a.n, a.d*b) }
    var magnitude: Self { Self(Swift.abs(n), d) }
    var basisPoints: UInt32 { UInt32(n * 100 / d) }
    var description: String { String(Double(n) / Double(d)) }
}
let tolerance = Score(8)

struct Frame: Equatable, Sendable { let length: UInt8; let bits: UInt8 }
enum PHS: CaseIterable, Sendable {
    case up, right, diagonal, back, line, double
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
struct Pair: Hashable, Sendable { let left: UInt32; let right: UInt32 }
struct Route: Sendable { let time: UInt64; let id: UInt32 }
struct Tokenizer {
    private var pairs: [Pair: UInt32] = [:]
    private var children: [UInt32: Pair] = [:]
    private var times: [UInt32: UInt64] = [:]
    private var routes: [UInt64: UInt32] = [:]
    private var clock: UInt64 = 0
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
        guard let text = String(validating: bytes, as: UTF8.self) else { preconditionFailure("Invalid UTF-8") }
        return text
    }
    mutating func timestamp(_ id: UInt32) -> UInt64 {
        if let a = times[id] { return a }
        precondition(clock < UInt64.max)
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
}

struct Example: Sendable { let input: String; let output: String }
func splitInput(_ s: String) -> [String] { s.split(separator: "|", omittingEmptySubsequences: false).map(String.init) }
// Immutable recursive paths; Swift value semantics allow safe snapshot transfer.
indirect enum Path: Equatable, Sendable {
    case leaf(String, [Frame])
    case branch(String, [String: Path], Path)
    var name: String { switch self { case .leaf(let n, _), .branch(let n, _, _): n } }
    func copied() -> Path {
        switch self {
        case .leaf(let n, let p): .leaf(n + "c", p)
        case .branch(let n, let b, let f): .branch(n + "c", b, f)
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
func accuracy(_ path: Path, _ rows: [Example]) -> Score {
    precondition(!rows.isEmpty)
    let correct = rows.reduce(0) { $0 + (path.run($1.input) == $1.output ? 1 : 0) }
    return Score(Int64(correct) * 100, Int64(rows.count))
}
struct Evidence: Sendable {
    let train: [Example]; let check: [Example]; let third: [Example]
    func validation(_ p: Path) -> (score: Score, packed: UInt64, usedThird: Bool) {
        let d1 = accuracy(p, train), d2 = accuracy(p, check)
        let packed = (UInt64(d1.basisPoints) << 32) | UInt64(d2.basisPoints)
        let use3 = (d1 - d2).magnitude > tolerance
        let total = use3 ? (d1 + d2 + accuracy(p, third)) / 3 : (d1 + d2) / 2
        return (total, packed, use3)
    }
    func score(_ p: Path) -> Score { validation(p).score }
}
func select(_ scores: [String: Score]) -> (winner: String, near: [String]) {
    let best = scores.values.max()!
    let winner = scores.keys.filter { scores[$0]! == best }.sorted().first!
    return (winner, scores.keys.filter { best - scores[$0]! <= tolerance }.sorted())
}
struct Snapshot: Sendable { let paths: [Path]; let generation: Int }
struct Answer: Sendable { let output: String?; let near: [Path]; let snapshot: Snapshot; let t64: UInt64? }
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
        branches[tag] = best(copies) { accuracy($0, rows) }
    }
    let fallback = best(near, scoring: evidence.score)
    let merged = Path.branch("N\(base.generation + 3)", branches, fallback)
    let all = evidence.train + evidence.check + evidence.third
    let preserves = all.allSatisfy { row in
        !base.paths.contains { $0.run(row.input) == row.output } || merged.run(row.input) == row.output
    }
    guard preserves, evidence.score(merged) > base.paths.map(evidence.score).max()! else { return nil }
    return Proposal(base: base, merged: merged)
}
actor Engine {
    private var tokenizer = Tokenizer()
    private(set) var active = [Path.make("N1", .up), Path.make("N2", .right)]
    private(set) var archive: [[Path]] = []
    private(set) var generation = 0
    let evidence: Evidence
    init(_ evidence: Evidence) { self.evidence = evidence }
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
        let snapshot = Snapshot(paths: active, generation: generation)
        let paths = active.filter { $0.run(decoded) != nil }
        guard !paths.isEmpty else { return Answer(output: nil, near: [], snapshot: snapshot, t64: nil) }
        let scores = Dictionary(uniqueKeysWithValues: paths.map { ($0.name, evidence.score($0)) })
        let choice = select(scores)
        let chosen = paths.first { $0.name == choice.winner }!
        let t64 = UInt64(active.firstIndex(of: chosen)! + 1)
        return Answer(output: chosen.run(decoded), near: choice.near.map { n in paths.first { $0.name == n }! }, snapshot: snapshot, t64: t64)
    }
    func learn(_ answer: Answer) async -> Bool {
        let evidence = self.evidence
        let near = answer.near, base = answer.snapshot
        guard generation == base.generation, active == base.paths else { return false }
        let proposal = await Task.detached(priority: .utility) { evolve(near, base, evidence) }.value
        guard let p = proposal, generation == p.base.generation, active == p.base.paths else { return false }
        archive.append(active); active = [p.merged]; generation += 1
        return true
    }
}

func dataset(_ prefix: String, _ n: Int) -> [Example] {
    (0..<n).flatMap { i in
        [Example(input: "ileri|\(prefix)\(i)a|\(prefix)\(i)b", output: "\(prefix)\(i)a"),
         Example(input: "geri|\(prefix)\(i)a|\(prefix)\(i)b", output: "\(prefix)\(i)b")]
    }
}
struct SeededRNG {
    var state: UInt64 = 47
    mutating func next(_ upper: Int) -> Int {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Int((state >> 32) % UInt64(upper))
    }
}
func holdoutAccuracy(_ engine: Engine, _ rows: [Example]) async -> Int {
    var n = 0
    for row in rows { if await engine.answer(row.input, learnTokens: false).output == row.output { n += 1 } }
    return n
}
func check(_ condition: Bool, _ message: String) { precondition(condition, message) }

func runTests() async {
    var t = Tokenizer(), rng = SeededRNG()
    var texts = ["", "AB", "BA", "AAAA", "ABAB", "Merhaba, dünya!", "A🙂B", "İğüşçö", "0123"]
    let chars = Array("ABç🙂012")
    for _ in 0..<100 {
        let length = 1 + rng.next(69)
        texts.append(String((0..<length).map { _ in chars[rng.next(chars.count)] }))
    }
    for text in texts {
        let ids = t.encode(text, learn: true)
        check(Array(t.decode(ids).utf8) == Array(text.utf8), "learned roundtrip")
        let known = t.encode(text)
        check(Array(t.decode(known).utf8) == Array(text.utf8), "known roundtrip")
    }
    let ab = t.encode("AB"), ba = t.encode("BA")
    check(ab != ba, "ordered tokens")
    check(PHS.allCases.allSatisfy { PHS.decode($0.frame) == $0 }, "PHS frame")
    let id = ab[0], c = t.conversion(id), a = t.timestamp(id)
    let valid = t.verify(c, expected: id)
    check(valid.value == c && !valid.third, "valid conversion")
    for bit in 0..<64 {
        let result = t.verify(c ^ (UInt64(1) << bit), expected: id)
        check(result.value == c && result.third, "bit \(bit)")
    }
    check(t.timestamp(id) == a, "stable time")
    check(t.resolve(Route(time: a, id: id)) == id, "route")
    print("Tokenizer roundtrip: \(texts.count)/\(texts.count); all 64 single-bit faults corrected; PHS 6/6")
    let s = select(["N1":Score(72),"N2":Score(94),"N3":Score(88),"N4":Score(98),"N5":Score(81)])
    check(s.winner == "N4" && s.near == ["N2", "N4"], "selection")
    let boundary = select(["a":Score(98),"b":Score(90),"c":Score(8999,100)])
    check(boundary.winner == "a" && boundary.near == ["a","b"], "tolerance boundary")
    print("Selection: 98 output, 94 and 98 learn; tolerance boundary passed")
    let x = Path.make("test", .up)
    let good = [Example(input: "x|A|B", output: "A")], bad = [Example(input: "x|A|B", output: "B")]
    check(Evidence(train: good, check: bad, third: good).validation(x).usedThird, "third on")
    check(!Evidence(train: good, check: good, third: bad).validation(x).usedThird, "third off")
    print("Third validation: conditional checks passed")
    let e = Evidence(train: dataset("tr",6), check: dataset("va",4), third: dataset("ca",3))
    let holdout = dataset("unseen",10), engine = Engine(e)
    let before = await engine.active
    print("Parent validation scores: \(before.map { "\($0.name)=\(e.score($0))" }.joined(separator: ", "))")
    let b = await holdoutAccuracy(engine, holdout)
    print("Unseen before evolution: \(b)/\(holdout.count)")
    let ans = await engine.answer("ileri|elma|armut")
    print("Output delivered before background evolution: \(ans.output ?? "nil") T64: \(ans.t64 ?? 0)")
    let g0 = await engine.generation
    check(g0 == 0 && ans.near.count == 2, "output before learning")
    let learned = await engine.learn(ans)
    check(learned, "merge")
    let g1 = await engine.generation, active = await engine.active, archive = await engine.archive
    check(g1 == 1 && active.count == 1 && archive.count == 1, "revision state")
    let stale = await engine.learn(ans)
    check(!stale, "stale revision rejected")
    let after = await holdoutAccuracy(engine, holdout)
    print("Unseen after evolution: \(after)/\(holdout.count)")
    check(b == 10 && after == 20, "holdout result")
    print("Merged path validation: \(e.score(active[0]))")
    print("Active paths: 2 -> 1; previous revision retained in archive (not total memory reduction)")
    let invalid = await engine.answer("invalid")
    check(invalid.output == nil, "invalid input")
    let one = await engine.answer("ileri|A|B")
    let repeated = await engine.learn(one)
    check(!repeated, "no repeated identical growth")
    let conflict = [Example(input:"ileri|A|B",output:"A"),Example(input:"ileri|A|B",output:"B")]
    check(accuracy(active[0], conflict) == Score(50), "contradictory labels")
    print("Contradictory input accuracy: 50%; expected failure")
    print("ALL SWIFT PROTOTYPE ASSERTIONS PASSED")
}
await runTests()
