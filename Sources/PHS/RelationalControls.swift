import Foundation

struct RControlOutcome: Codable {
    let method: String
    let sealedCorrect: Int
    let sealedTotal: Int
    let candidates: Int
    let pairScreens: Int
    let milliseconds: Double
    let pair: [Int]
    let alternative: Int
    let storageBytes: Int?
}

// Independent scalar search. This implementation never calls Phi-R, RPacked,
// RProposal, or RNetwork.commit. It sees the same observations and read/choose
// outputs and obeys the same 4,032 pair screens / 64 proposal limit.
private func scalarControl(_ accepted: RAccepted, train: [GDemo], validation: [GDemo],
                           sealed: [GDemo], exhaustive: Bool) -> RControlOutcome {
    let clock = ContinuousClock.now
    let traces = train.map { accepted.root.trace($0.input) }
    let wrong = train.indices.filter { traces[$0].0 != train[$0].output }
    let shared = wrong.dropFirst().reduce(Set(traces[wrong[0]].1)) { $0.intersection(traces[$1].1) }
    let target = traces[wrong[0]].1.reversed().first { shared.contains($0) }!
    let old = accepted.evidence.filter { accepted.root.trace($0.demo.input).1.contains(target) }
    var rated: [(a: Int, b: Int, eq: Bool, errors: UInt64)] = []
    for a in 0..<63 {
        for b in (a + 1)..<64 {
            for eq in [true, false] {
                var errors: UInt64 = 0
                for record in old where (record.demo.input.cells[a] == record.demo.input.cells[b]) != eq {
                    errors += record.count
                }
                for index in wrong where (train[index].input.cells[a] == train[index].input.cells[b]) == eq {
                    errors += 1
                }
                rated.append((a, b, eq, errors))
            }
        }
    }
    rated.sort { l, r in
        if l.errors != r.errors { return l.errors < r.errors }
        if l.a != r.a { return l.a < r.a }
        if l.b != r.b { return l.b < r.b }
        return l.eq && !r.eq
    }
    var altRatings: [(Int, Int)] = []
    for cell in 0..<64 {
        var hits = 0
        for index in wrong where train[index].input.cells[cell] == train[index].output { hits += 1 }
        altRatings.append((cell, hits))
    }
    altRatings.sort { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 > $1.1 }
    let rankedPairs = exhaustive ? rated : Array(rated.prefix(8))
    let alternatives = exhaustive ? Array(0..<64) : altRatings.prefix(8).map(\.0)
    var best: (Int, Int, Bool, Int, Int)?
    var candidates = 0
    func predicted(_ row: GDemo, a: Int, b: Int, eq: Bool, alt: Int) -> UInt8? {
        let trace = accepted.root.trace(row.input)
        if !trace.1.contains(target) { return trace.0 }
        return (row.input.cells[a] == row.input.cells[b]) == eq ? trace.0 : row.input.cells[alt]
    }
    search: for pair in rankedPairs {
        for alt in alternatives where alt != pair.a && alt != pair.b {
            candidates += 1
            let correct = (train + validation).reduce(0) { sum, row in
                sum + (predicted(row, a: pair.a, b: pair.b, eq: pair.eq, alt: alt) == row.output ? 1 : 0)
            }
            if best == nil || correct > best!.4 { best = (pair.a, pair.b, pair.eq, alt, correct) }
            if candidates == 64 { break search }
        }
    }
    let acceptedEdit: (Int, Int, Bool, Int)?
    if let best, best.4 == train.count + validation.count,
       old.allSatisfy({ ($0.demo.input.cells[best.0] == $0.demo.input.cells[best.1]) == best.2 }) {
        acceptedEdit = (best.0, best.1, best.2, best.3)
    } else { acceptedEdit = nil }
    let correct = sealed.reduce(0) { sum, row in
        guard let edit = acceptedEdit else { return sum + (accepted.infer(row.input) == row.output ? 1 : 0) }
        return sum + (predicted(row, a: edit.0, b: edit.1, eq: edit.2, alt: edit.3) == row.output ? 1 : 0)
    }
    let elapsed = clock.duration(to: .now).components
    return RControlOutcome(method: exhaustive ? "independent_exhaustive_budget64" : "independent_bounded_scalar",
                           sealedCorrect: correct, sealedTotal: sealed.count,
                           candidates: candidates, pairScreens: rated.count,
                           milliseconds: Double(elapsed.seconds) * 1000 + Double(elapsed.attoseconds) / 1e15,
                           pair: acceptedEdit.map { [$0.0, $0.1] } ?? [],
                           alternative: acceptedEdit?.3 ?? -1, storageBytes: nil)
}

private func ordinarySharedControl(_ accepted: RAccepted, rows: ([GDemo], [GDemo], [GDemo], [GDemo])) async throws -> RControlOutcome {
    let start = ContinuousClock.now
    let found = scalarControl(accepted, train: rows.0, validation: rows.1,
                              sealed: rows.3, exhaustive: false)
    guard found.pair.count == 2, found.alternative >= 0,
          case .choose(let mode, let zero, let old) = accepted.root.operation else { throw MemoryError.invalid }
    var units = accepted.units
    func make(_ operation: RUnit.Operation) -> RUnit {
        let node = RUnit(units.count, operation)
        units[node.id] = node
        return node
    }
    let a = make(.read(found.pair[0]))
    let b = make(.read(found.pair[1]))
    let w = make(.read(found.alternative))
    let oldEqual = accepted.evidence.filter { $0.demo.input.cells[5] == 1 }
        .allSatisfy { $0.demo.input.cells[found.pair[0]] == $0.demo.input.cells[found.pair[1]] }
    let low = make(.choose(b, oldEqual ? old : w, oldEqual ? w : old))
    let high = make(.choose(b, oldEqual ? w : old, oldEqual ? old : w))
    let relation = make(.choose(a, low, high))
    let root = make(.choose(mode, zero, relation))
    let ordinary = try RNetwork(identity: "ordinary-shared", root: root, units: units,
                                evidence: accepted.evidence.map(\.demo) + rows.0 + rows.1)
    let outcome = await ordinary.capture()
    let correct = rows.3.reduce(0) { $0 + (outcome.infer($1.input) == $1.output ? 1 : 0) }
    let bytes = try await ordinary.snapshot().count
    let duration = start.duration(to: .now).components
    return RControlOutcome(method: "ordinary_shared_memoized_graph", sealedCorrect: correct,
                           sealedTotal: rows.3.count, candidates: found.candidates,
                           pairScreens: found.pairScreens,
                           milliseconds: Double(duration.seconds) * 1000 + Double(duration.attoseconds) / 1e15,
                           pair: found.pair, alternative: found.alternative, storageBytes: bytes)
}

func relationalControls(_ accepted: RAccepted) async throws -> [RControlOutcome] {
    let rows = rStageRows(.first)
    let begin = ContinuousClock.now
    let fixed = rAccuracy(accepted, rows.3)
    let elapsed = begin.duration(to: .now).components
    let oldGraph = try GNetwork(identity: "G-control", initialCell: 11,
                                evidence: rRows(.baseOne, count: 64, seed: 2))
    let phiStart = ContinuousClock.now
    let prior = proposeGEvolution(await oldGraph.capture(), train: rows.0, validation: rows.1)
    let phiElapsed = phiStart.duration(to: .now).components
    let phiMS = Double(phiElapsed.seconds) * 1000 + Double(phiElapsed.attoseconds) / 1e15
    let shared = try await ordinarySharedControl(accepted, rows: rows)
    return [RControlOutcome(method: "fixed_existing_graph", sealedCorrect: fixed,
                            sealedTotal: rows.3.count, candidates: 0, pairScreens: 0,
                            milliseconds: Double(elapsed.seconds) * 1000 + Double(elapsed.attoseconds) / 1e15,
                            pair: [], alternative: -1, storageBytes: nil),
            RControlOutcome(method: "phi0_root_wrap", sealedCorrect: prior.proposal == nil ? fixed : -1,
                            sealedTotal: rows.3.count, candidates: prior.candidates, pairScreens: 0,
                            milliseconds: phiMS, pair: [], alternative: -1, storageBytes: nil),
            scalarControl(accepted, train: rows.0, validation: rows.1, sealed: rows.3, exhaustive: false),
            scalarControl(accepted, train: rows.0, validation: rows.1, sealed: rows.3, exhaustive: true),
            shared]
}
