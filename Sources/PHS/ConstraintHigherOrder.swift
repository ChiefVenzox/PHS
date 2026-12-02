import Foundation

private struct CHORNG {
    var state: UInt64
    mutating func bit() -> UInt8 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return UInt8(truncatingIfNeeded: (z ^ (z >> 31)) & 1)
    }
}
private func choRows(_ role: String, count: Int, seed: UInt64) -> [GDemo] {
    var rng = CHORNG(state: seed)
    return (0..<count).map { index in
        var cells = (0..<64).map { _ in rng.bit() }
        let a = UInt8(index & 1)
        let equal = ((index / 2) & 1) == 0
        cells[0] = a; cells[1] = equal ? a : 1 - a
        cells[2] = role == "old-equal" || role == "old-unequal" || role == "pair-sealed" ?
                   UInt8((index / 2) & 1) : UInt8((index / 4) & 1)
        cells[5] = role == "new" || role == "sealed" ? 0 : 1
        if role == "old-equal" { cells[1] = a }
        if role == "old-unequal" { cells[1] = 1 - a }
        cells[10] = 1; cells[55] = 0; cells[60] = 0; cells[61] = 1
        let equality: UInt8 = cells[0] == cells[1] ? 1 : 0
        let output: UInt8 = role == "new" || role == "sealed" ? equality ^ cells[2] : equality
        return GDemo(input: FunctionalObservation(cells: cells, width: 8,
                                                   start: GridPosition(x: 0, y: 0)), output: output)
    }
}
struct CHigherOrder: Codable {
    let acquiredPair: [Int]
    let initialPairSealedCorrect: Int
    let candidateCount: Int
    let validCandidateCount: Int
    let selectedSourceID: Int
    let sourceIsAcquiredChoose: Bool
    let selectedGateCell: Int
    let zeroConstantCell: Int
    let oneConstantCell: Int
    let nearCount: Int
    let combinedOldCorrect: Int
    let combinedOldTotal: Int
    let newSealedCorrect: Int
    let newSealedTotal: Int
    let builtUnits: Int
    let acceptedCGeneration: Bool
}
func constraintHigherOrder() async throws -> CHigherOrder {
    let read = RUnit(0, .read(10))
    let oldEqual = choRows("old-equal", count: 64, seed: 1000)
    let pair = try RNetwork(identity: "G-C-higher-order", root: read,
                            units: [0: read], evidence: oldEqual)
    let pairTrain = choRows("old-unequal", count: 64, seed: 1001)
    let pairValid = choRows("old-unequal", count: 32, seed: 1002)
    let pairThird = choRows("old-unequal", count: 24, seed: 1003)
    let firstDiscovery = proposeRelational(await pair.capture(), train: pairTrain,
                                            validation: pairValid, third: pairThird)
    guard let first = firstDiscovery.proposal else {
        throw NSError(domain: "HigherOrder", code: 1,
                      userInfo: [NSLocalizedDescriptionKey: "pair discovery \(firstDiscovery.delta.rawValue)"])
    }
    let firstCommit = try await pair.commit(first)
    guard firstCommit.0 else {
        throw NSError(domain: "HigherOrder", code: 2,
                      userInfo: [NSLocalizedDescriptionKey: "pair commit rejected"])
    }
    let acquired = await pair.capture()
    let pairSealed = choRows("pair-sealed", count: 64, seed: 1004)
    let pairCorrect = pairSealed.reduce(0) { $0 + (acquired.infer($1.input) == $1.output ? 1 : 0) }
    let train = choRows("new", count: 64, seed: 1005)
    let valid = choRows("new", count: 32, seed: 1006)
    let sealed = choRows("sealed", count: 64, seed: 1007)
    let prior = acquired.evidence.map(\.demo)
    let allRows = prior + train + valid
    let zeroConstants = (0..<64).filter { cell in allRows.allSatisfy { $0.input.cells[cell] == 0 } }
    let oneConstants = (0..<64).filter { cell in allRows.allSatisfy { $0.input.cells[cell] == 1 } }
    guard let zeroCell = zeroConstants.first, let oneCell = oneConstants.first else {
        throw NSError(domain: "HigherOrder", code: 3,
                      userInfo: [NSLocalizedDescriptionKey: "constant cells missing"])
    }
    let sources = acquired.units.values.sorted { $0.id < $1.id }
    var scores: [String: Score] = [:]
    var candidates: [String: (source: RUnit, gate: Int, direct: Bool)] = [:]
    var candidateCount = 0
    func output(_ source: RUnit, _ gate: Int, _ direct: Bool, _ row: GDemo) -> UInt8? {
        if row.input.cells[5] == 1 { return acquired.infer(row.input) }
        guard let sourceBit = source.trace(row.input).0 else { return nil }
        let bit = row.input.cells[gate]
        let complement = sourceBit == 0 ? row.input.cells[oneCell] : row.input.cells[zeroCell]
        return (bit == 0) == direct ? sourceBit : complement
    }
    search: for source in sources {
        for gate in 0..<64 {
            for direct in [true, false] {
                if candidateCount == 1_024 { break search }
                candidateCount += 1
                let oldCorrect = prior.allSatisfy { output(source, gate, direct, $0) == $0.output }
                guard oldCorrect else { continue }
                let t = train.reduce(0) { $0 + (output(source, gate, direct, $1) == $1.output ? 1 : 0) }
                let v = valid.reduce(0) { $0 + (output(source, gate, direct, $1) == $1.output ? 1 : 0) }
                let name = "s\(source.id):g\(gate):d\(direct)"
                scores[name] = (Score(Int64(t * 100), Int64(train.count)) +
                                Score(Int64(v * 100), Int64(valid.count))) / 2
                candidates[name] = (source, gate, direct)
            }
        }
    }
    guard !scores.isEmpty else {
        throw NSError(domain: "HigherOrder", code: 4,
                      userInfo: [NSLocalizedDescriptionKey: "no old-compatible candidates"])
    }
    let selected = select(scores)
    guard scores[selected.winner] == Score(100), let best = candidates[selected.winner] else {
        throw NSError(domain: "HigherOrder", code: 5,
                      userInfo: [NSLocalizedDescriptionKey: "best=\(selected.winner) score=\(String(describing: scores[selected.winner])) count=\(scores.count)"])
    }
    var units = acquired.units
    func readCell(_ cell: Int) -> RUnit {
        if let known = units.values.first(where: {
            if case .read(let index) = $0.operation { return index == cell }
            return false
        }) { return known }
        let node = RUnit(units.count, .read(cell)); units[node.id] = node; return node
    }
    let gate = readCell(best.gate)
    let zero = readCell(zeroCell), one = readCell(oneCell)
    let complement = RUnit(units.count, .choose(best.source, one, zero))
    units[complement.id] = complement
    let root = RUnit(units.count, .choose(gate,
        best.direct ? best.source : complement,
        best.direct ? complement : best.source))
    units[root.id] = root
    let mode = readCell(5)
    let combined = RUnit(units.count, .choose(mode, root, acquired.root))
    units[combined.id] = combined
    let oldCorrect = prior.reduce(0) { $0 + (combined.trace($1.input).0 == $1.output ? 1 : 0) }
    let sealedCorrect = sealed.reduce(0) { $0 + (combined.trace($1.input).0 == $1.output ? 1 : 0) }
    guard oldCorrect == prior.count, sealedCorrect == sealed.count else {
        throw NSError(domain: "HigherOrder", code: 6,
                      userInfo: [NSLocalizedDescriptionKey: "materialized old=\(oldCorrect)/\(prior.count) sealed=\(sealedCorrect)/\(sealed.count)"])
    }
    let sourceIsChoose: Bool
    if case .choose = best.source.operation { sourceIsChoose = best.source.id > read.id }
    else { sourceIsChoose = false }
    return CHigherOrder(acquiredPair: [first.edit.a, first.edit.b],
                        initialPairSealedCorrect: pairCorrect,
                        candidateCount: candidateCount, validCandidateCount: scores.count,
                        selectedSourceID: best.source.id, sourceIsAcquiredChoose: sourceIsChoose,
                        selectedGateCell: best.gate, zeroConstantCell: zeroCell,
                        oneConstantCell: oneCell, nearCount: selected.near.count,
                        combinedOldCorrect: oldCorrect, combinedOldTotal: prior.count,
                        newSealedCorrect: sealedCorrect, newSealedTotal: sealed.count,
                        builtUnits: units.count, acceptedCGeneration: false)
}
