import CryptoKit
import Foundation

// Phi-R is a separate V0.1 hypothesis. It does not change Phi-0 or owner mathematics.
final class RUnit: @unchecked Sendable {
    enum Operation { case read(Int), choose(RUnit, RUnit, RUnit) }
    let id: Int
    let operation: Operation
    init(_ id: Int, _ operation: Operation) { self.id = id; self.operation = operation }
    func trace(_ input: FunctionalObservation) -> (UInt8?, [Int], Int) {
        guard input.valid else { return (nil, [], 0) }
        switch operation {
        case .read(let cell):
            return (cell >= 0 && cell < input.cells.count ? input.cells[cell] : nil, [id], 1)
        case .choose(let gate, let zero, let one):
            let g = gate.trace(input)
            guard let bit = g.0 else { return (nil, [id], 1 + g.2) }
            let branch = (bit == 0 ? zero : one).trace(input)
            return (branch.0, [id] + branch.1, 1 + g.2 + branch.2)
        }
    }
    func node(_ id: Int) -> RUnit? {
        if self.id == id { return self }
        switch operation {
        case .read: return nil
        case .choose(let gate, let zero, let one):
            return gate.node(id) ?? zero.node(id) ?? one.node(id)
        }
    }
}

struct RCounted: Codable, Hashable, Sendable { let demo: GDemo; var count: UInt64 }
struct RAccepted: Sendable {
    let identity: String
    let generation: Int
    let root: RUnit
    let units: [Int: RUnit]
    let evidence: [RCounted]
    func infer(_ input: FunctionalObservation) -> UInt8? { root.trace(input).0 }
}
struct REdit: Codable, Equatable, Sendable {
    let target: Int
    let path: [Int]
    let a: Int
    let b: Int
    let alternative: Int
    let oldWhenEqual: Bool
    var identity: String { "t\(target):\(a),\(b):w\(alternative):eq\(oldWhenEqual)" }
}
struct RProposal: Sendable {
    let baseGeneration: Int
    let edit: REdit
    let train: [GDemo]
    let validation: [GDemo]
    let third: [GDemo]
    let near: [String]
    let screenedPairs: Int
    let evaluated: Int
    let candidateRows: Int
    let primitiveOperations: Int
    let analysisMS: Double
    let signatureMS: Double
    let candidateGenerationMS: Double
    let preprocessingMS: Double
    let scoringMS: Double
    let verificationMS: Double
}
enum RDelta: String, Sendable { case repeated, known, contradiction, insufficient, missingOperation, noLocalRelation }
struct RDiscovery: Sendable { let proposal: RProposal?; let delta: RDelta; let target: Int? }

private func rMilliseconds(_ interval: Duration) -> Double {
    let c = interval.components
    return Double(c.seconds) * 1000 + Double(c.attoseconds) / 1e15
}
private struct RPacked {
    let cells: [[UInt64]]
    let active: [UInt64]
    let wrong: [UInt64]
    let words: Int
    let weights: [UInt64]
    init(_ records: [RCounted], root: RUnit, target: Int) {
        let rows = records.map(\.demo)
        words = (rows.count + 63) / 64
        weights = records.map(\.count)
        var bits = Array(repeating: Array(repeating: UInt64(0), count: words), count: 64)
        var act = Array(repeating: UInt64(0), count: words)
        var mismatch = Array(repeating: UInt64(0), count: words)
        for (index, row) in rows.enumerated() {
            let word = index / 64, mask = UInt64(1) << (index % 64)
            for cell in 0..<64 where row.input.cells[cell] == 1 { bits[cell][word] |= mask }
            let trace = root.trace(row.input)
            if trace.1.contains(target) { act[word] |= mask }
            if trace.0 != row.output { mismatch[word] |= mask }
        }
        cells = bits; active = act; wrong = mismatch
    }
    func weightedMismatch(a: Int, b: Int, mask: [UInt64], equalWanted: Bool) -> UInt64 {
        var errors: UInt64 = 0
        for word in 0..<words {
            let unequal = cells[a][word] ^ cells[b][word]
            var mismatches = mask[word] & (equalWanted ? unequal : ~unequal)
            while mismatches != 0 {
                let bit = mismatches.trailingZeroBitCount
                errors += weights[word * 64 + bit]
                mismatches &= mismatches - 1
            }
        }
        return errors
    }
}

func proposeRelational(_ accepted: RAccepted, train: [GDemo], validation: [GDemo], third: [GDemo]) -> RDiscovery {
    guard train.count >= 32, validation.count >= 16, !third.isEmpty,
          (train + validation + third).allSatisfy({ $0.input.valid && $0.input.cells.count == 64 && $0.output <= 1 }),
          Set(train.map(\.input)).count == train.count,
          Set(validation.map(\.input)).count == validation.count,
          Set(third.map(\.input)).count == third.count,
          Set(train.map(\.input)).isDisjoint(with: Set(validation.map(\.input))),
          Set(train.map(\.input)).isDisjoint(with: Set(third.map(\.input))),
          Set(validation.map(\.input)).isDisjoint(with: Set(third.map(\.input))) else {
        return RDiscovery(proposal: nil, delta: .insufficient, target: nil)
    }
    let oldByInput = Dictionary(uniqueKeysWithValues: accepted.evidence.map { ($0.demo.input, $0.demo.output) })
    if (train + validation + third).contains(where: { row in
        oldByInput[row.input].map { $0 != row.output } ?? false
    }) { return RDiscovery(proposal: nil, delta: .contradiction, target: nil) }
    let analysisStart = ContinuousClock.now
    let firstTrace = train.map { accepted.root.trace($0.input) }
    if firstTrace.contains(where: { $0.0 == nil }) ||
        validation.contains(where: { accepted.root.trace($0.input).0 == nil }) {
        return RDiscovery(proposal: nil, delta: .missingOperation, target: nil)
    }
    let wrongIndices = train.indices.filter { firstTrace[$0].0 != train[$0].output }
    if wrongIndices.isEmpty {
        let allKnown = (train + validation).allSatisfy { oldByInput[$0.input] != nil }
        return RDiscovery(proposal: nil, delta: allKnown ? .repeated : .known, target: nil)
    }
    let common = wrongIndices.dropFirst().reduce(Set(firstTrace[wrongIndices[0]].1)) { common, index in
        common.intersection(firstTrace[index].1)
    }
    guard let target = firstTrace[wrongIndices[0]].1.reversed().first(where: { common.contains($0) }),
          let targetNode = accepted.units[target],
          !wrongIndices.contains(where: { !firstTrace[$0].1.contains(target) }) else {
        return RDiscovery(proposal: nil, delta: .noLocalRelation, target: nil)
    }
    let path = Array(firstTrace[wrongIndices[0]].1.prefix { $0 != target }) + [target]
    let analysisMS = rMilliseconds(analysisStart.duration(to: .now))
    let preprocessingStart = ContinuousClock.now
    let oldRecords = accepted.evidence.filter { accepted.root.trace($0.demo.input).1.contains(target) }
    let oldActive = oldRecords.map(\.demo)
    guard !oldActive.isEmpty else { return RDiscovery(proposal: nil, delta: .insufficient, target: target) }
    let oldPack = RPacked(oldRecords, root: accepted.root, target: target)
    let newPack = RPacked(train.map { RCounted(demo: $0, count: 1) }, root: accepted.root, target: target)
    let signatureMS = rMilliseconds(preprocessingStart.duration(to: .now))
    let candidateGenerationStart = ContinuousClock.now
    var pairRatings: [(a: Int, b: Int, oldEqual: Bool, errors: UInt64)] = []
    for a in 0..<63 {
        for b in (a + 1)..<64 {
            for oldEqual in [true, false] {
                let oldErrors = oldPack.weightedMismatch(a: a, b: b, mask: oldPack.active,
                                                         equalWanted: oldEqual)
                let newErrors = newPack.weightedMismatch(a: a, b: b, mask: newPack.wrong,
                                                         equalWanted: !oldEqual)
                pairRatings.append((a, b, oldEqual, oldErrors + newErrors))
            }
        }
    }
    pairRatings.sort { lhs, rhs in
        if lhs.errors != rhs.errors { return lhs.errors < rhs.errors }
        if lhs.a != rhs.a { return lhs.a < rhs.a }
        if lhs.b != rhs.b { return lhs.b < rhs.b }
        return lhs.oldEqual && !rhs.oldEqual
    }
    let pairs = Array(pairRatings.prefix(8))
    var alternativeRatings: [(cell: Int, hits: Int)] = []
    for cell in 0..<64 {
        var hits = 0
        for index in wrongIndices {
            if train[index].input.cells[cell] == train[index].output { hits += 1 }
        }
        alternativeRatings.append((cell, hits))
    }
    alternativeRatings.sort { lhs, rhs in
        lhs.hits == rhs.hits ? lhs.cell < rhs.cell : lhs.hits > rhs.hits
    }
    let alternatives = alternativeRatings.prefix(8).map { $0.cell }
    let candidateGenerationMS = rMilliseconds(candidateGenerationStart.duration(to: .now))
    let preprocessingMS = rMilliseconds(preprocessingStart.duration(to: .now))
    let scoringStart = ContinuousClock.now
    var scores: [String: Score] = [:], edits: [String: REdit] = [:]
    var primitiveOperations = oldActive.count * 2 + train.count * 64
    func candidateOutput(_ edit: REdit, _ row: GDemo, trace: (UInt8?, [Int], Int)) -> UInt8? {
        primitiveOperations += 2
        guard let base = trace.0 else { return nil }
        guard trace.1.contains(target) else { return base }
        let equal = row.input.cells[edit.a] == row.input.cells[edit.b]
        return equal == edit.oldWhenEqual ? base : row.input.cells[edit.alternative]
    }
    let validationTraces = validation.map { accepted.root.trace($0.input) }
    var evaluated = 0, candidateRows = 0
    for pair in pairs {
        for alternative in alternatives where alternative != pair.a && alternative != pair.b {
            let edit = REdit(target: target, path: path, a: pair.a, b: pair.b,
                             alternative: alternative, oldWhenEqual: pair.oldEqual)
            let t = train.indices.reduce(0) { $0 + (candidateOutput(edit, train[$1], trace: firstTrace[$1]) == train[$1].output ? 1 : 0) }
            let v = validation.indices.reduce(0) { $0 + (candidateOutput(edit, validation[$1], trace: validationTraces[$1]) == validation[$1].output ? 1 : 0) }
            evaluated += 1; candidateRows += train.count + validation.count
            let ts = Score(Int64(t * 100), Int64(train.count)), vs = Score(Int64(v * 100), Int64(validation.count))
            let score = (ts + vs) / 2
            scores[edit.identity] = score; edits[edit.identity] = edit
        }
    }
    guard !scores.isEmpty else { return RDiscovery(proposal: nil, delta: .noLocalRelation, target: target) }
    let choice = select(scores)
    guard let edit = edits[choice.winner] else { return RDiscovery(proposal: nil, delta: .noLocalRelation, target: target) }
    let scoringMS = rMilliseconds(scoringStart.duration(to: .now))
    let verifyStart = ContinuousClock.now
    // Exact prior preservation for this output-path replacement: every previously
    // active example must select the old target result. Inactive branches share IDs.
    let oldPreserved = oldActive.allSatisfy { ($0.input.cells[edit.a] == $0.input.cells[edit.b]) == edit.oldWhenEqual }
    let newCorrect = train.indices.allSatisfy { candidateOutput(edit, train[$0], trace: firstTrace[$0]) == train[$0].output } &&
        validation.indices.allSatisfy { candidateOutput(edit, validation[$0], trace: validationTraces[$0]) == validation[$0].output }
    let trainScore = Score(Int64(train.indices.reduce(0) { $0 + (candidateOutput(edit, train[$1], trace: firstTrace[$1]) == train[$1].output ? 1 : 0) } * 100), Int64(train.count))
    let validScore = Score(Int64(validation.indices.reduce(0) { $0 + (candidateOutput(edit, validation[$1], trace: validationTraces[$1]) == validation[$1].output ? 1 : 0) } * 100), Int64(validation.count))
    if (trainScore - validScore).magnitude > thirdValidationThreshold {
        let thirdTraces = third.map { accepted.root.trace($0.input) }
        guard third.indices.allSatisfy({ candidateOutput(edit, third[$0], trace: thirdTraces[$0]) == third[$0].output }) else {
            return RDiscovery(proposal: nil, delta: .noLocalRelation, target: target)
        }
    }
    let verificationMS = rMilliseconds(verifyStart.duration(to: .now))
    guard oldPreserved, newCorrect, scores[choice.winner] == Score(100) else {
        return RDiscovery(proposal: nil, delta: .noLocalRelation, target: target)
    }
    _ = targetNode // Confirms that the selected unit exists in the accepted graph.
    let proposal = RProposal(baseGeneration: accepted.generation, edit: edit,
                             train: train, validation: validation, third: third,
                             near: choice.near, screenedPairs: pairRatings.count,
                             evaluated: evaluated, candidateRows: candidateRows,
                             primitiveOperations: primitiveOperations,
                             analysisMS: analysisMS, signatureMS: signatureMS,
                             candidateGenerationMS: candidateGenerationMS,
                             preprocessingMS: preprocessingMS, scoringMS: scoringMS,
                             verificationMS: verificationMS)
    return RDiscovery(proposal: proposal, delta: .noLocalRelation, target: target)
}

func packedRelationalParityAudit() -> Bool {
    let root = RUnit(0, .read(10))
    let records = rRows(.first, count: 64, seed: 990).enumerated().map {
        RCounted(demo: $0.element, count: UInt64($0.offset % 5 + 1))
    }
    let packed = RPacked(records, root: root, target: 0)
    for a in 0..<63 {
        for b in (a + 1)..<64 {
            for equal in [true, false] {
                let activeExpected = records.reduce(UInt64(0)) { sum, record in
                    sum + (((record.demo.input.cells[a] == record.demo.input.cells[b]) != equal) ? record.count : 0)
                }
                let wrongExpected = records.reduce(UInt64(0)) { sum, record in
                    let wrong = root.trace(record.demo.input).0 != record.demo.output
                    return sum + (wrong && ((record.demo.input.cells[a] == record.demo.input.cells[b]) != equal) ? record.count : 0)
                }
                if packed.weightedMismatch(a: a, b: b, mask: packed.active, equalWanted: equal) != activeExpected ||
                    packed.weightedMismatch(a: a, b: b, mask: packed.wrong, equalWanted: equal) != wrongExpected {
                    return false
                }
            }
        }
    }
    return true
}
