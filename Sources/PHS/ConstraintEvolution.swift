import CryptoKit
import Foundation

// Phi-C is opt-in experimental infrastructure. It does not define owner Phi.
// Only one output-path occurrence is replaced; gate edits are outside this proof.
struct CTrace {
    let value: UInt8?
    let branches: [UInt8]
    let nodes: [Int]
    let visits: Int
}
private func cTrace(_ node: RUnit, _ input: FunctionalObservation) -> CTrace {
    guard input.valid else { return CTrace(value: nil, branches: [], nodes: [], visits: 0) }
    switch node.operation {
    case .read(let cell):
        return CTrace(value: cell >= 0 && cell < input.cells.count ? input.cells[cell] : nil,
                      branches: [], nodes: [node.id], visits: 1)
    case .choose(let gate, let zero, let one):
        let decision = gate.trace(input)
        guard let bit = decision.0 else {
            return CTrace(value: nil, branches: [], nodes: [node.id], visits: 1 + decision.2)
        }
        let selected = cTrace(bit == 0 ? zero : one, input)
        return CTrace(value: selected.value, branches: [bit] + selected.branches,
                      nodes: [node.id] + selected.nodes, visits: 1 + decision.2 + selected.visits)
    }
}
private func cMS(_ duration: Duration) -> Double {
    let p = duration.components
    return Double(p.seconds) * 1000 + Double(p.attoseconds) / 1e15
}
private func cPrefixes(_ path: [UInt8]) -> [[UInt8]] {
    (0...path.count).map { Array(path.prefix($0)) }
}
private func cOccurrence(_ root: RUnit, _ ids: [Int]) -> [UInt8]? {
    guard !ids.isEmpty, ids[0] == root.id else { return nil }
    var current = root
    var branches: [UInt8] = []
    for id in ids.dropFirst() {
        guard case .choose(_, let zero, let one) = current.operation else { return nil }
        if zero.id == id && one.id == id { return nil } // ambiguous shared occurrence
        if zero.id == id { branches.append(0); current = zero }
        else if one.id == id { branches.append(1); current = one }
        else { return nil }
    }
    return branches
}
private func cFingerprint(root: Int, units: [Int: RUnit]) -> String {
    var bytes = Data("root=\(root);".utf8)
    for id in units.keys.sorted() {
        guard let node = units[id] else { continue }
        switch node.operation {
        case .read(let cell): bytes.append(Data("\(id):r\(cell);".utf8))
        case .choose(let gate, let zero, let one):
            bytes.append(Data("\(id):c\(gate.id),\(zero.id),\(one.id);".utf8))
        }
    }
    return SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
}

struct CRecord: Codable, Sendable {
    let demo: GDemo
    var count: UInt64
    let partition: String
    var value: UInt8
    var branches: [UInt8]
}
struct CToken: Sendable {
    let generation: Int
    let revision: Int
    let fingerprint: String
}
struct CCapture: Sendable {
    let accepted: RAccepted
    let token: CToken
}
struct CPlan: Sendable {
    let token: CToken
    let edit: REdit
    let train: [GDemo]
    let validation: [GDemo]
    let third: [GDemo]
    let near: [String]
    init(_ proposal: RProposal, token: CToken) {
        self.token = token; edit = proposal.edit
        train = proposal.train; validation = proposal.validation; third = proposal.third
        near = proposal.near
    }
    init(token: CToken, edit: REdit, train: [GDemo], validation: [GDemo], third: [GDemo], near: [String]) {
        self.token = token; self.edit = edit; self.train = train
        self.validation = validation; self.third = third; self.near = near
    }
}
struct CCommit: Sendable {
    let accepted: Bool
    let reason: String
    let oldExecuted: Int
    let affectedRefreshed: Int
    let newExecuted: Int
    let candidateScore: Score
    let certificateMS: Double
    let allocationMS: Double
    let verificationMS: Double
    let refreshMS: Double
    let commitMS: Double
    let newUnits: Int
}
private struct CPersist: Codable {
    let format: String
    let identity: String
    let generation: Int
    let revision: Int
    let root: Int
    let archivedRoots: [Int]
    let units: [RUnitRecord]
    let records: [CRecord]
    let fingerprint: String
}

actor CNetwork {
    let identity: String
    private var generation: Int
    private var revision: Int
    private var root: RUnit
    private var units: [Int: RUnit]
    private var records: [CRecord]
    private var lookup: [FunctionalObservation: Int]
    private var prefixIndex: [[UInt8]: Set<Int>]
    private var archivedRoots: [Int]
    private var fingerprint: String
    static let evidenceLimit = 20_000

    init(_ accepted: RAccepted) throws {
        guard !accepted.identity.isEmpty, accepted.generation >= 0, !accepted.evidence.isEmpty,
              accepted.evidence.count <= Self.evidenceLimit,
              accepted.units.keys.sorted() == Array(0..<accepted.units.count),
              accepted.units[accepted.root.id] != nil,
              Set(accepted.evidence.map { $0.demo.input }).count == accepted.evidence.count else {
            throw MemoryError.invalid
        }
        identity = accepted.identity; generation = accepted.generation
        revision = accepted.generation
        root = accepted.root; units = accepted.units; records = []
        lookup = [:]; prefixIndex = [:]; archivedRoots = []
        fingerprint = cFingerprint(root: accepted.root.id, units: accepted.units)
        for entry in accepted.evidence {
            let trace = cTrace(accepted.root, entry.demo.input)
            guard entry.count > 0, trace.value == entry.demo.output else { throw MemoryError.invalid }
            let index = records.count
            records.append(CRecord(demo: entry.demo, count: entry.count, partition: "historical",
                                   value: entry.demo.output, branches: trace.branches))
            lookup[entry.demo.input] = index
            for prefix in cPrefixes(trace.branches) { prefixIndex[prefix, default: []].insert(index) }
        }
    }
    private init(_ state: CPersist, units: [Int: RUnit]) throws {
        guard let active = units[state.root] else { throw MemoryError.invalid }
        identity = state.identity; generation = state.generation; revision = state.revision
        root = active; self.units = units; records = state.records
        lookup = [:]; prefixIndex = [:]; archivedRoots = state.archivedRoots
        fingerprint = state.fingerprint
        for (index, record) in records.enumerated() {
            lookup[record.demo.input] = index
            for prefix in cPrefixes(record.branches) { prefixIndex[prefix, default: []].insert(index) }
        }
    }
    func capture() -> CCapture {
        let accepted = RAccepted(identity: identity, generation: generation, root: root, units: units,
                                 evidence: records.map { RCounted(demo: $0.demo, count: $0.count) })
        return CCapture(accepted: accepted,
                        token: CToken(generation: generation, revision: revision, fingerprint: fingerprint))
    }
    func frozenRoot() -> RUnit { root }
    func recordCount() -> Int { records.count }
    func unitCount() -> Int { units.count }
    func signatureBytesEstimate() -> Int {
        records.reduce(0) { $0 + 1 + $1.branches.count + MemoryLayout<UInt64>.size } +
            prefixIndex.values.reduce(0) { $0 + $1.count * MemoryLayout<Int>.size }
    }
    func auditSignatures() -> (Bool, Int) {
        for (index, record) in records.enumerated() {
            let trace = cTrace(root, record.demo.input)
            if trace.value != record.value || trace.value != record.demo.output ||
                trace.branches != record.branches ||
                !cPrefixes(record.branches).allSatisfy({ prefixIndex[$0]?.contains(index) == true }) {
                return (false, index + 1)
            }
        }
        return (true, records.count)
    }
    func observeRepeated(_ row: GDemo) throws {
        guard let index = lookup[row.input], records[index].demo.output == row.output,
              records[index].count < UInt64.max, revision < Int.max else { throw MemoryError.invalid }
        records[index].count += 1; revision += 1
    }
    func commit(_ plan: CPlan, certificate: Bool) throws -> CCommit {
        let start = ContinuousClock.now
        let edit = plan.edit
        func rejected(_ reason: String, score: Score = Score(0)) -> CCommit {
            CCommit(accepted: false, reason: reason, oldExecuted: 0, affectedRefreshed: 0,
                    newExecuted: 0, candidateScore: score, certificateMS: 0, allocationMS: 0,
                    verificationMS: 0, refreshMS: 0, commitMS: cMS(start.duration(to: .now)), newUnits: 0)
        }
        guard generation < Int.max, revision < Int.max,
              plan.token.generation == generation, plan.token.revision == revision,
              plan.token.fingerprint == fingerprint,
              edit.path.first == root.id, edit.path.last == edit.target,
              units[edit.target] != nil, edit.a >= 0, edit.b > edit.a, edit.b < 64,
              edit.alternative >= 0, edit.alternative < 64,
              records.count + plan.train.count + plan.validation.count <= Self.evidenceLimit,
              Set((plan.train + plan.validation + plan.third).map(\.input)).count ==
                plan.train.count + plan.validation.count + plan.third.count,
              (plan.train + plan.validation + plan.third).allSatisfy({ $0.input.valid && $0.input.cells.count == 64 && $0.output <= 1 }) else {
            return rejected("stale-or-invalid")
        }
        if (plan.train + plan.validation + plan.third).contains(where: { row in
            lookup[row.input].map { records[$0].demo.output != row.output } ?? false
        }) { return rejected("contradiction") }
        guard (plan.train + plan.validation).allSatisfy({ lookup[$0.input] == nil }) else {
            return rejected("known-evidence")
        }
        let occurrence = cOccurrence(root, edit.path)
        let certificateStart = ContinuousClock.now
        var oldExecuted = 0
        if certificate, let occurrence {
            for index in prefixIndex[occurrence] ?? [] {
                let old = records[index]
                let q = ((old.demo.input.cells[edit.a] == old.demo.input.cells[edit.b]) != edit.oldWhenEqual)
                let d = old.value != old.demo.input.cells[edit.alternative]
                if q && d { return rejected("preservation-certificate-failed") }
            }
        }
        let certificateMS = cMS(certificateStart.duration(to: .now))
        let allocationStart = ContinuousClock.now
        var staged: [Int: RUnit] = [:]
        var next = units.count
        func make(_ operation: RUnit.Operation) -> RUnit {
            let node = RUnit(next, operation); staged[next] = node; next += 1; return node
        }
        func read(_ cell: Int) -> RUnit {
            if let found = units.values.first(where: {
                if case .read(let known) = $0.operation { return known == cell }
                return false
            }) { return found }
            if let found = staged.values.first(where: {
                if case .read(let known) = $0.operation { return known == cell }
                return false
            }) { return found }
            return make(.read(cell))
        }
        let old = units[edit.target]!
        let a = read(edit.a), b = read(edit.b), alt = read(edit.alternative)
        let low = make(.choose(b, edit.oldWhenEqual ? old : alt, edit.oldWhenEqual ? alt : old))
        let high = make(.choose(b, edit.oldWhenEqual ? alt : old, edit.oldWhenEqual ? old : alt))
        let relation = make(.choose(a, low, high))
        func replace(_ node: RUnit, depth: Int) -> RUnit? {
            guard depth < edit.path.count, node.id == edit.path[depth] else { return nil }
            if depth == edit.path.count - 1 { return relation }
            guard case .choose(let gate, let zero, let one) = node.operation else { return nil }
            let wanted = edit.path[depth + 1]
            if zero.id == wanted, let changed = replace(zero, depth: depth + 1) {
                return make(.choose(gate, changed, one))
            }
            if one.id == wanted, let changed = replace(one, depth: depth + 1) {
                return make(.choose(gate, zero, changed))
            }
            return nil
        }
        guard let proposedRoot = replace(root, depth: 0) else { return rejected("invalid-output-path") }
        let allocationMS = cMS(allocationStart.duration(to: .now))
        let verificationStart = ContinuousClock.now
        if !certificate || occurrence == nil {
            for record in records {
                oldExecuted += 1
                if proposedRoot.trace(record.demo.input).0 != record.demo.output {
                    return rejected("full-preservation-failed")
                }
            }
        }
        var newExecuted = 0
        for row in plan.train + plan.validation {
            newExecuted += 1
            if proposedRoot.trace(row.input).0 != row.output { return rejected("new-evidence-failed") }
        }
        let t = plan.train.reduce(0) { $0 + (proposedRoot.trace($1.input).0 == $1.output ? 1 : 0) }
        let v = plan.validation.reduce(0) { $0 + (proposedRoot.trace($1.input).0 == $1.output ? 1 : 0) }
        let trainScore = Score(Int64(t * 100), Int64(plan.train.count))
        let validScore = Score(Int64(v * 100), Int64(plan.validation.count))
        let score = (trainScore + validScore) / 2
        guard score == Score(100) else { return rejected("structural-score", score: score) }
        if (trainScore - validScore).magnitude > thirdValidationThreshold {
            for row in plan.third {
                newExecuted += 1
                if proposedRoot.trace(row.input).0 != row.output { return rejected("conditional-third-failed", score: score) }
            }
        }
        let verificationMS = cMS(verificationStart.duration(to: .now))
        let refreshStart = ContinuousClock.now
        let affected = occurrence.flatMap { prefixIndex[$0] } ?? Set(records.indices)
        var refreshed: [(Int, CTrace)] = []
        for index in affected {
            let trace = cTrace(proposedRoot, records[index].demo.input)
            guard trace.value == records[index].demo.output else { return rejected("signature-refresh-failed", score: score) }
            refreshed.append((index, trace))
        }
        var additions: [(GDemo, String, CTrace)] = []
        for (partition, rows) in [("training", plan.train), ("validation", plan.validation)] {
            for row in rows {
                let trace = cTrace(proposedRoot, row.input)
                guard trace.value == row.output else { return rejected("new-signature-failed", score: score) }
                additions.append((row, partition, trace))
            }
        }
        let refreshMS = cMS(refreshStart.duration(to: .now))
        // All changes above are staged. Mutation begins only after every check passes.
        archivedRoots.append(root.id)
        for (id, unit) in staged { units[id] = unit }
        root = proposedRoot
        for (index, trace) in refreshed {
            for prefix in cPrefixes(records[index].branches) { prefixIndex[prefix]?.remove(index) }
            records[index].branches = trace.branches
            records[index].value = trace.value!
            for prefix in cPrefixes(trace.branches) { prefixIndex[prefix, default: []].insert(index) }
        }
        for (row, partition, trace) in additions {
            let index = records.count
            records.append(CRecord(demo: row, count: 1, partition: partition,
                                   value: trace.value!, branches: trace.branches))
            lookup[row.input] = index
            for prefix in cPrefixes(trace.branches) { prefixIndex[prefix, default: []].insert(index) }
        }
        generation += 1; revision += 1
        fingerprint = cFingerprint(root: root.id, units: units)
        return CCommit(accepted: true, reason: "accepted", oldExecuted: oldExecuted,
                       affectedRefreshed: refreshed.count, newExecuted: newExecuted,
                       candidateScore: score, certificateMS: certificateMS, allocationMS: allocationMS,
                       verificationMS: verificationMS, refreshMS: refreshMS,
                       commitMS: cMS(start.duration(to: .now)), newUnits: staged.count)
    }
    func snapshot() throws -> Data {
        let unitRecords = units.values.sorted { $0.id < $1.id }.map { node -> RUnitRecord in
            switch node.operation {
            case .read(let cell): return RUnitRecord(id: node.id, cell: cell, gate: nil, zero: nil, one: nil)
            case .choose(let gate, let zero, let one):
                return RUnitRecord(id: node.id, cell: nil, gate: gate.id, zero: zero.id, one: one.id)
            }
        }
        let state = CPersist(format: "PHS-V0.1-C-1", identity: identity, generation: generation,
                             revision: revision, root: root.id, archivedRoots: archivedRoots,
                             units: unitRecords, records: records, fingerprint: fingerprint)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let payload = try encoder.encode(state)
        var envelope = Data([0x50, 0x48, 0x43, 0x58]) // PHCX
        appendEngineInteger(UInt16(1), to: &envelope)
        appendEngineInteger(UInt64(payload.count), to: &envelope)
        envelope.append(payload)
        envelope.append(contentsOf: SHA256.hash(data: payload))
        return envelope
    }
    static func restore(_ data: Data) throws -> CNetwork {
        guard data.count >= 46, Array(data.prefix(4)) == [0x50, 0x48, 0x43, 0x58] else { throw MemoryError.malformed }
        let version = data[4..<6].reduce(UInt16(0)) { ($0 << 8) | UInt16($1) }
        let length = data[6..<14].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        guard version == 1, let count = Int(exactly: length), count == data.count - 46 else { throw MemoryError.malformed }
        let payload = Data(data[14..<(14 + count)])
        guard Data(SHA256.hash(data: payload)) == Data(data[(14 + count)..<data.count]) else { throw MemoryError.checksum }
        let state = try JSONDecoder().decode(CPersist.self, from: payload)
        guard state.format == "PHS-V0.1-C-1", !state.identity.isEmpty,
              state.generation >= 0, state.revision >= state.generation,
              state.records.count > 0, state.records.count <= Self.evidenceLimit,
              Set(state.records.map { $0.demo.input }).count == state.records.count,
              state.units.map(\.id) == Array(0..<state.units.count),
              state.archivedRoots.allSatisfy({ $0 >= 0 && $0 < state.units.count }),
              state.records.allSatisfy({ record in
                  record.count > 0 && record.demo.input.valid && record.demo.input.cells.count == 64 &&
                  ["historical", "training", "validation"].contains(record.partition)
              }) else {
            throw MemoryError.invalid
        }
        var units: [Int: RUnit] = [:]
        for entry in state.units {
            let op: RUnit.Operation
            if let cell = entry.cell, cell >= 0, cell < 64,
               entry.gate == nil, entry.zero == nil, entry.one == nil { op = .read(cell) }
            else if entry.cell == nil, let gate = entry.gate, let zero = entry.zero, let one = entry.one,
                    let g = units[gate], let z = units[zero], let o = units[one] { op = .choose(g, z, o) }
            else { throw MemoryError.invalid }
            units[entry.id] = RUnit(entry.id, op)
        }
        guard let root = units[state.root],
              cFingerprint(root: root.id, units: units) == state.fingerprint else { throw MemoryError.invalid }
        for record in state.records {
            let trace = cTrace(root, record.demo.input)
            guard trace.value == record.demo.output, trace.value == record.value,
                  trace.branches == record.branches else { throw MemoryError.invalid }
        }
        return try CNetwork(state, units: units)
    }
}
