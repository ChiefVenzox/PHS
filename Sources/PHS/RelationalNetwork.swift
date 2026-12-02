import CryptoKit
import Foundation

struct RUnitRecord: Codable {
    let id: Int
    let cell: Int?
    let gate: Int?
    let zero: Int?
    let one: Int?
}
struct RState: Codable {
    let format: String
    let identity: String
    let generation: Int
    let root: Int
    let archivedRoots: [Int]
    let inactiveRoots: [Int]
    let addedPerGeneration: [Int]
    let units: [RUnitRecord]
    let evidence: [RCounted]
    let nextID: Int
}

actor RNetwork {
    let identity: String
    private var generation: Int
    private var root: RUnit
    private var units: [Int: RUnit]
    private var readByCell: [Int: RUnit]
    private var evidence: [RCounted]
    private var lookup: [FunctionalObservation: Int]
    private var archivedRoots: [Int]
    private var inactiveRoots: [Int]
    private var addedPerGeneration: [Int]
    private var nextID: Int

    init(identity: String, root: RUnit, units: [Int: RUnit], evidence: [GDemo]) throws {
        guard !identity.isEmpty, !evidence.isEmpty, !units.isEmpty,
              units.keys.sorted() == Array(0..<units.count), units[root.id] != nil,
              Set(evidence.map(\.input)).count == evidence.count,
              evidence.allSatisfy({ $0.input.valid && $0.input.cells.count == 64 &&
                                     root.trace($0.input).0 == $0.output }) else { throw MemoryError.invalid }
        self.identity = identity; generation = 0; self.root = root; self.units = units
        readByCell = [:]
        for unit in units.values {
            if case .read(let cell) = unit.operation { readByCell[cell] = unit }
        }
        self.evidence = evidence.map { RCounted(demo: $0, count: 1) }
        lookup = Dictionary(uniqueKeysWithValues: evidence.enumerated().map { ($0.element.input, $0.offset) })
        archivedRoots = []; inactiveRoots = []; addedPerGeneration = []; nextID = units.count
    }
    private init(_ state: RState, units: [Int: RUnit]) throws {
        guard let root = units[state.root] else { throw MemoryError.invalid }
        identity = state.identity; generation = state.generation; self.root = root; self.units = units
        readByCell = [:]
        for unit in units.values { if case .read(let cell) = unit.operation { readByCell[cell] = unit } }
        evidence = state.evidence
        lookup = Dictionary(uniqueKeysWithValues: state.evidence.enumerated().map { ($0.element.demo.input, $0.offset) })
        archivedRoots = state.archivedRoots; inactiveRoots = state.inactiveRoots
        addedPerGeneration = state.addedPerGeneration; nextID = state.nextID
    }
    func capture() -> RAccepted {
        RAccepted(identity: identity, generation: generation, root: root,
                  units: units, evidence: evidence)
    }
    func unitCount() -> Int { units.count }
    func count(_ row: GDemo) -> UInt64? { lookup[row.input].map { evidence[$0].count } }
    func observeRepeated(_ row: GDemo) throws {
        guard let index = lookup[row.input], evidence[index].demo.output == row.output,
              evidence[index].count < UInt64.max else { throw MemoryError.invalid }
        evidence[index].count += 1
    }
    func commit(_ proposal: RProposal) throws -> (Bool, Int, Int, Double, Double, Double, Double) {
        let start = ContinuousClock.now
        let edit = proposal.edit
        guard proposal.baseGeneration == generation, edit.path.first == root.id,
              edit.path.last == edit.target, let target = units[edit.target],
              edit.a >= 0, edit.a < 64, edit.b > edit.a, edit.b < 64,
              edit.alternative >= 0, edit.alternative < 64,
              Set((proposal.train + proposal.validation).map(\.input)).count ==
                proposal.train.count + proposal.validation.count,
              (proposal.train + proposal.validation).allSatisfy({ lookup[$0.input] == nil }) else {
            return (false, 0, 0, 0, 0, 0, 0)
        }
        let oldCheckStart = ContinuousClock.now
        var verifiedOld = 0
        for record in evidence {
            let trace = root.trace(record.demo.input)
            if trace.1.contains(edit.target) {
                verifiedOld += 1
                let equal = record.demo.input.cells[edit.a] == record.demo.input.cells[edit.b]
                guard equal == edit.oldWhenEqual else { return (false, 0, verifiedOld, 0, 0, 0, 0) }
            }
        }
        let oldCheckMS = rDurationMS(oldCheckStart.duration(to: .now))
        let allocationStart = ContinuousClock.now
        var staged: [Int: RUnit] = [:]
        var next = nextID
        func make(_ operation: RUnit.Operation) -> RUnit {
            let node = RUnit(next, operation); staged[next] = node; next += 1; return node
        }
        func read(_ cell: Int) -> RUnit {
            if let old = readByCell[cell] { return old }
            if let new = staged.values.first(where: {
                if case .read(let known) = $0.operation { return known == cell }
                return false
            }) { return new }
            return make(.read(cell))
        }
        let a = read(edit.a), b = read(edit.b), alternative = read(edit.alternative)
        let zeroForA = make(.choose(b,
            edit.oldWhenEqual ? target : alternative,
            edit.oldWhenEqual ? alternative : target))
        let oneForA = make(.choose(b,
            edit.oldWhenEqual ? alternative : target,
            edit.oldWhenEqual ? target : alternative))
        let relation = make(.choose(a, zeroForA, oneForA))
        func replace(_ unit: RUnit, depth: Int) -> RUnit? {
            guard depth < edit.path.count, unit.id == edit.path[depth] else { return nil }
            if depth == edit.path.count - 1 { return relation }
            guard case .choose(let gate, let zero, let one) = unit.operation else { return nil }
            let wanted = edit.path[depth + 1]
            if zero.id == wanted, let changed = replace(zero, depth: depth + 1) {
                return make(.choose(gate, changed, one))
            }
            if one.id == wanted, let changed = replace(one, depth: depth + 1) {
                return make(.choose(gate, zero, changed))
            }
            return nil
        }
        guard let proposedRoot = replace(root, depth: 0) else { return (false, 0, verifiedOld, 0, 0, 0, 0) }
        let allocationMS = rDurationMS(allocationStart.duration(to: .now))
        let verificationStart = ContinuousClock.now
        for record in evidence {
            guard proposedRoot.trace(record.demo.input).0 == record.demo.output else {
                return (false, 0, verifiedOld, 0, 0, 0, 0)
            }
        }
        let added = proposal.train + proposal.validation
        var verifiedNew = 0
        for row in added {
            verifiedNew += 1
            guard proposedRoot.trace(row.input).0 == row.output else { return (false, 0, verifiedOld + verifiedNew, 0, 0, 0, 0) }
        }
        let t = proposal.train.reduce(0) { $0 + (proposedRoot.trace($1.input).0 == $1.output ? 1 : 0) }
        let v = proposal.validation.reduce(0) { $0 + (proposedRoot.trace($1.input).0 == $1.output ? 1 : 0) }
        let ts = Score(Int64(t * 100), Int64(proposal.train.count))
        let vs = Score(Int64(v * 100), Int64(proposal.validation.count))
        if (ts - vs).magnitude > thirdValidationThreshold {
            guard proposal.third.allSatisfy({ proposedRoot.trace($0.input).0 == $0.output }) else {
                return (false, 0, verifiedOld + verifiedNew + proposal.third.count, 0, 0, 0, 0)
            }
        }
        let dependencyVerificationMS = oldCheckMS + rDurationMS(verificationStart.duration(to: .now))
        let storageStart = ContinuousClock.now
        archivedRoots.append(root.id); addedPerGeneration.append(added.count)
        for (id, node) in staged {
            units[id] = node
            if case .read(let cell) = node.operation { readByCell[cell] = node }
        }
        nextID = next; root = proposedRoot
        for row in added {
            lookup[row.input] = evidence.count
            evidence.append(RCounted(demo: row, count: 1))
        }
        generation += 1
        return (true, staged.count, evidence.count,
                rDurationMS(start.duration(to: .now)), allocationMS,
                dependencyVerificationMS, rDurationMS(storageStart.duration(to: .now)))
    }
    func rollbackLast() throws -> Bool {
        guard let priorID = archivedRoots.last, let prior = units[priorID],
              let added = addedPerGeneration.last, added <= evidence.count else { return false }
        inactiveRoots.append(root.id); root = prior
        archivedRoots.removeLast(); addedPerGeneration.removeLast(); generation -= 1
        let removed = Array(evidence.suffix(added))
        evidence.removeLast(added)
        for record in removed { lookup.removeValue(forKey: record.demo.input) }
        return true
    }
    func snapshot() throws -> Data {
        let records = units.values.sorted { $0.id < $1.id }.map { unit -> RUnitRecord in
            switch unit.operation {
            case .read(let cell): return RUnitRecord(id: unit.id, cell: cell, gate: nil, zero: nil, one: nil)
            case .choose(let gate, let zero, let one):
                return RUnitRecord(id: unit.id, cell: nil, gate: gate.id, zero: zero.id, one: one.id)
            }
        }
        let state = RState(format: "PHS-V0.1-R-1", identity: identity, generation: generation,
                           root: root.id, archivedRoots: archivedRoots, inactiveRoots: inactiveRoots,
                           addedPerGeneration: addedPerGeneration, units: records,
                           evidence: evidence, nextID: nextID)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let payload = try encoder.encode(state)
        var data = Data([0x50, 0x48, 0x53, 0x52]) // PHSR
        appendEngineInteger(UInt16(1), to: &data)
        appendEngineInteger(UInt64(payload.count), to: &data)
        data.append(payload); data.append(contentsOf: SHA256.hash(data: payload))
        return data
    }
    static func restore(_ data: Data) throws -> RNetwork {
        guard data.count >= 46, Array(data.prefix(4)) == [0x50, 0x48, 0x53, 0x52] else { throw MemoryError.malformed }
        let version = data[4..<6].reduce(UInt16(0)) { ($0 << 8) | UInt16($1) }
        let length = data[6..<14].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        guard version == 1, let count = Int(exactly: length), count == data.count - 46 else { throw MemoryError.malformed }
        let payload = Data(data[14..<(14 + count)])
        guard Data(SHA256.hash(data: payload)) == Data(data[(14 + count)..<data.count]) else { throw MemoryError.checksum }
        let state = try JSONDecoder().decode(RState.self, from: payload)
        guard state.format == "PHS-V0.1-R-1", !state.identity.isEmpty,
              state.generation == state.archivedRoots.count,
              state.generation == state.addedPerGeneration.count,
              state.units.count == state.nextID,
              state.units.map(\.id) == Array(0..<state.nextID),
              state.archivedRoots.allSatisfy({ $0 >= 0 && $0 < state.nextID }),
              state.inactiveRoots.allSatisfy({ $0 >= 0 && $0 < state.nextID }),
              state.addedPerGeneration.reduce(0, +) <= state.evidence.count,
              Set(state.evidence.map { $0.demo.input }).count == state.evidence.count,
              state.evidence.allSatisfy({ $0.count > 0 && $0.demo.input.valid &&
                                           $0.demo.input.cells.count == 64 }) else { throw MemoryError.invalid }
        var units: [Int: RUnit] = [:]
        for item in state.units {
            let operation: RUnit.Operation
            if let cell = item.cell, cell >= 0, cell < 64,
               item.gate == nil, item.zero == nil, item.one == nil { operation = .read(cell) }
            else if item.cell == nil, let gate = item.gate, let zero = item.zero, let one = item.one,
                    let g = units[gate], let z = units[zero], let o = units[one] {
                operation = .choose(g, z, o)
            } else { throw MemoryError.invalid }
            units[item.id] = RUnit(item.id, operation)
        }
        guard let root = units[state.root],
              state.evidence.allSatisfy({ root.trace($0.demo.input).0 == $0.demo.output }) else { throw MemoryError.invalid }
        return try RNetwork(state, units: units)
    }
}

private func rDurationMS(_ duration: Duration) -> Double {
    let c = duration.components
    return Double(c.seconds) * 1000 + Double(c.attoseconds) / 1e15
}
