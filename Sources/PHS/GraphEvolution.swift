import CryptoKit
import Foundation

// PHS-G is an isolated V0.1 hypothesis inside PHS-Evolution. Its three framed
// edge roles are provisional, not owner-approved meanings of the six symbols.
struct GDemo: Codable, Hashable, Sendable {
    let input: FunctionalObservation
    let output: UInt8
}
struct GTrace: Sendable { let value: UInt8?; let visited: [Int]; let links: Int }
struct GMaskSummary: Codable, Sendable, Equatable {
    var allZero: [Bool]
    var allOne: [Bool]
    init(_ rows: [GDemo], width: Int) {
        allZero = Array(repeating: true, count: width)
        allOne = Array(repeating: true, count: width)
        for row in rows { include(row) }
    }
    mutating func include(_ row: GDemo) {
        for index in allZero.indices {
            if row.input.cells[index] != 0 { allZero[index] = false }
            if row.input.cells[index] != 1 { allOne[index] = false }
        }
    }
    func oldBranchGuaranteed(_ edit: GEdit) -> Bool {
        guard edit.mode >= 0, edit.mode < allZero.count else { return false }
        return edit.modeNewValue == 1 ? allZero[edit.mode] : allOne[edit.mode]
    }
}

final class GUnit: @unchecked Sendable {
    enum Operation {
        case read(Int)
        case choose(gate: GUnit, zero: GUnit, one: GUnit)
    }
    let id: Int
    let operation: Operation
    init(id: Int, operation: Operation) { self.id = id; self.operation = operation }
    func run(_ input: FunctionalObservation) -> GTrace {
        guard input.valid else { return GTrace(value: nil, visited: [], links: 0) }
        switch operation {
        case .read(let index):
            return GTrace(value: index < input.cells.count ? input.cells[index] : nil, visited: [id], links: 0)
        case .choose(let gate, let zero, let one):
            let g = gate.run(input)
            guard let bit = g.value else { return GTrace(value: nil, visited: [id] + g.visited, links: g.links + 1) }
            let branch = bit == 0 ? zero : one
            let result = branch.run(input)
            return GTrace(value: result.value, visited: [id] + g.visited + result.visited,
                          links: g.links + result.links + 2)
        }
    }
}

struct GAccepted: Sendable {
    let identity: String
    let generation: Int
    let root: GUnit
    let evidence: [GDemo]
    let summary: GMaskSummary
    func infer(_ input: FunctionalObservation) -> GTrace { root.run(input) }
}
struct GEdit: Codable, Sendable, Equatable {
    let mode: Int
    let modeNewValue: UInt8
    let gate: Int
    let gateAlternativeValue: UInt8
    let alternative: Int
    var identity: String { "m\(mode)=\(modeNewValue):g\(gate)=\(gateAlternativeValue):a\(alternative)" }
}
struct GProposal: Sendable {
    let baseGeneration: Int
    let edit: GEdit
    let newTrain: [GDemo]
    let newValidation: [GDemo]
    let score: Score
    let nearCount: Int
    let candidates: Int
    let evaluations: Int
    let primitiveOperations: Int
    let proposalMS: Double
    let verificationMS: Double
}
enum GDelta: String, Sendable { case repeated, newInputKnown, contradiction, insufficient, missingOperation, missingRelationship }
struct GProposalResult: Sendable { let proposal: GProposal?; let delta: GDelta; let candidates: Int }

// An ordinary, bounded local graph edit search. It is the experimental Φ rule,
// not a claim of original graph-learning mathematics.
func proposeGEvolution(_ accepted: GAccepted, train: [GDemo], validation: [GDemo]) -> GProposalResult {
    guard train.count >= 32, validation.count >= 16,
          (train + validation).allSatisfy({ $0.input.valid && $0.output <= 1 }) else {
        return GProposalResult(proposal: nil, delta: .insufficient, candidates: 0)
    }
    guard Set(train.map(\.input)).isDisjoint(with: Set(validation.map(\.input))) else {
        return GProposalResult(proposal: nil, delta: .insufficient, candidates: 0)
    }
    let groups = Dictionary(grouping: train + validation, by: \.input)
    if groups.values.contains(where: { Set($0.map(\.output)).count > 1 }) {
        return GProposalResult(proposal: nil, delta: .contradiction, candidates: 0)
    }
    let begin = ContinuousClock.now
    let oldMap = Dictionary(grouping: accepted.evidence, by: \.input)
    if (train + validation).contains(where: { row in oldMap[row.input]?.contains(where: { $0.output != row.output }) == true }) {
        return GProposalResult(proposal: nil, delta: .contradiction, candidates: 0)
    }
    var baseline: [FunctionalObservation: UInt8] = [:], baselineOperations = 0
    for row in train + validation where baseline[row.input] == nil {
        let trace = accepted.root.run(row.input)
        guard let value = trace.value else {
            return GProposalResult(proposal: nil, delta: .missingOperation, candidates: 0)
        }
        baseline[row.input] = value; baselineOperations += trace.visited.count
    }
    if (train + validation).allSatisfy({ baseline[$0.input] == $0.output }) {
        let repeated = (train + validation).allSatisfy { oldMap[$0.input] != nil }
        return GProposalResult(proposal: nil, delta: repeated ? .repeated : .newInputKnown, candidates: 0)
    }
    let width = train[0].input.cells.count
    guard (train + validation + accepted.evidence).allSatisfy({ $0.input.cells.count == width }) else {
        return GProposalResult(proposal: nil, delta: .missingOperation, candidates: 0)
    }
    let old = accepted.evidence
    func top(_ ratings: [(Int, Int)], count: Int) -> [Int] {
        ratings.sorted { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 > $1.1 }.prefix(count).map(\.0)
    }
    let modes = (0..<width).filter { index in
        let value = train[0].input.cells[index]
        return train.allSatisfy({ $0.input.cells[index] == value }) &&
            (value == 1 ? accepted.summary.allZero[index] : accepted.summary.allOne[index])
    }.prefix(4)
    let wrong = train.filter { baseline[$0.input] != $0.output }
    let gates = top((0..<width).map { index in
        let ones = wrong.reduce(0) { $0 + Int($1.input.cells[index]) }
        let majority = max(ones, wrong.count - ones)
        return (index, majority)
    }, count: 8)
    let alternatives = top((0..<width).map { index in
        (index, wrong.reduce(0) { $0 + ($1.input.cells[index] == $1.output ? 1 : 0) })
    }, count: 8)
    var best: (GEdit, Score)?
    var scores: [String: Score] = [:]
    var proposals = 0, evaluations = 0, operations = baselineOperations
    func output(_ edit: GEdit, _ row: GDemo) -> UInt8? {
        let cells = row.input.cells
        operations += 2
        let base = baseline[row.input]
        guard let base else { return nil }
        if cells[edit.mode] != edit.modeNewValue { return base }
        operations += 1
        return cells[edit.gate] == edit.gateAlternativeValue ? cells[edit.alternative] : base
    }
    for mode in modes {
        let modeValue = UInt8(train.reduce(0) { $0 + Int($1.input.cells[mode]) } * 2 >= train.count ? 1 : 0)
        for gate in gates where gate != mode {
            for alternative in alternatives where alternative != gate && alternative != mode {
                for gateValue: UInt8 in [0, 1] {
                    let edit = GEdit(mode: mode, modeNewValue: modeValue, gate: gate,
                                     gateAlternativeValue: gateValue, alternative: alternative)
                    proposals += 1
                    let t = train.reduce(0) { $0 + (output(edit, $1) == $1.output ? 1 : 0) }
                    let v = validation.reduce(0) { $0 + (output(edit, $1) == $1.output ? 1 : 0) }
                    evaluations += train.count + validation.count
                    let ts = Score(Int64(t * 100), Int64(train.count))
                    let vs = Score(Int64(v * 100), Int64(validation.count))
                    let score = (ts + vs) / 2
                    scores[edit.identity] = score
                    if best == nil || score > best!.1 || (score == best!.1 && edit.identity < best!.0.identity) {
                        best = (edit, score)
                    }
                }
            }
        }
    }
    let proposalDuration = begin.duration(to: .now).components
    let proposalMS = Double(proposalDuration.seconds) * 1000 + Double(proposalDuration.attoseconds) / 1e15
    guard let (edit, score) = best else { return GProposalResult(proposal: nil, delta: .missingRelationship, candidates: proposals) }
    let choice = select(scores)
    guard choice.winner == edit.identity else { return GProposalResult(proposal: nil, delta: .missingRelationship, candidates: proposals) }
    let verifyStart = ContinuousClock.now
    // Acceptance is stronger than Bmax/K eligibility: independently check old
    // evidence and both new partitions before any actor state is changed.
    let oldPreserved = accepted.summary.oldBranchGuaranteed(edit)
    let newCorrect = (train + validation).allSatisfy { output(edit, $0) == $0.output }
    let verifyDuration = verifyStart.duration(to: .now).components
    let verifyMS = Double(verifyDuration.seconds) * 1000 + Double(verifyDuration.attoseconds) / 1e15
    guard oldPreserved, newCorrect, score == Score(100) else {
        return GProposalResult(proposal: nil, delta: .missingRelationship, candidates: proposals)
    }
    return GProposalResult(proposal: GProposal(baseGeneration: accepted.generation, edit: edit,
                                             newTrain: train, newValidation: validation,
                                             score: score, nearCount: choice.near.count, candidates: proposals,
                                             evaluations: evaluations, primitiveOperations: operations,
                                             proposalMS: proposalMS, verificationMS: verifyMS),
                           delta: .missingRelationship, candidates: proposals)
}

struct GUnitRecord: Codable {
    let id: Int
    let cell: Int?
    let gate: Int?
    let zero: Int?
    let one: Int?
    // Up, Right, Diagonal are provisional ordered input-port labels.
    var links: [(PHS, Int)] {
        guard let gate, let zero, let one else { return [] }
        return [(.up, gate), (.right, zero), (.diagonal, one)]
    }
}
struct GPersistentState: Codable {
    let format: String
    let identity: String
    let generation: Int
    let activeRoot: Int
    let archiveRoots: [Int]
    let inactiveRoots: [Int]
    let addedPerGeneration: [Int]
    let units: [GUnitRecord]
    let evidence: [GDemo]
    let multiplicity: [UInt64]
    let summary: GMaskSummary
    let archivedSummaries: [GMaskSummary]
    let nextID: Int
}
actor GNetwork {
    let identity: String
    private var generation: Int
    private var activeRoot: GUnit
    private var units: [Int: GUnit]
    private var archive: [Int]
    private var inactive: [Int]
    private var addedPerGeneration: [Int]
    private var evidence: [GDemo]
    private var multiplicity: [UInt64]
    private var summary: GMaskSummary
    private var archivedSummaries: [GMaskSummary]
    private var evidenceLookup: [GDemo: Int]
    private var nextID: Int

    init(identity: String, initialCell: Int, evidence: [GDemo]) throws {
        guard !identity.isEmpty, !evidence.isEmpty, initialCell >= 0,
              Set(evidence).count == evidence.count,
              evidence[0].input.cells.count == 64,
              evidence.allSatisfy({ $0.input.cells.count == 64 }),
              evidence.allSatisfy({ $0.input.valid && initialCell < $0.input.cells.count &&
                                     $0.input.cells[initialCell] == $0.output }) else { throw MemoryError.invalid }
        self.identity = identity; generation = 0
        let root = GUnit(id: 0, operation: .read(initialCell))
        activeRoot = root; units = [0: root]; archive = []; inactive = []; addedPerGeneration = []
        self.evidence = evidence
        multiplicity = Array(repeating: 1, count: evidence.count)
        summary = GMaskSummary(evidence, width: evidence[0].input.cells.count)
        archivedSummaries = []
        evidenceLookup = Dictionary(uniqueKeysWithValues: evidence.enumerated().map { ($0.element, $0.offset) })
        nextID = 1
    }
    private init(_ state: GPersistentState, units: [Int: GUnit]) throws {
        guard let root = units[state.activeRoot] else { throw MemoryError.invalid }
        identity = state.identity; generation = state.generation; activeRoot = root
        self.units = units; archive = state.archiveRoots; inactive = state.inactiveRoots
        addedPerGeneration = state.addedPerGeneration; evidence = state.evidence
        multiplicity = state.multiplicity; summary = state.summary
        archivedSummaries = state.archivedSummaries
        evidenceLookup = Dictionary(uniqueKeysWithValues: state.evidence.enumerated().map { ($0.element, $0.offset) })
        nextID = state.nextID
    }
    func capture() -> GAccepted {
        GAccepted(identity: identity, generation: generation, root: activeRoot,
                  evidence: evidence, summary: summary)
    }
    func unitCount() -> Int { units.count }
    func archiveCount() -> Int { archive.count }
    func inactiveCount() -> Int { inactive.count }
    func rollbackLast() throws -> Bool {
        guard let priorID = archive.last, let prior = units[priorID],
              let added = addedPerGeneration.last, added <= evidence.count else { return false }
        let removed = Array(evidence.suffix(added))
        guard removed.allSatisfy({ evidenceLookup[$0] != nil }) else { throw MemoryError.invalid }
        inactive.append(activeRoot.id)
        activeRoot = prior
        archive.removeLast(); addedPerGeneration.removeLast(); generation -= 1
        summary = archivedSummaries.removeLast()
        evidence.removeLast(added); multiplicity.removeLast(added)
        for row in removed { evidenceLookup.removeValue(forKey: row) }
        return true
    }
    func observeRepeated(_ row: GDemo) throws -> UInt64 {
        guard let index = evidenceLookup[row], activeRoot.run(row.input).value == row.output,
              multiplicity[index] < UInt64.max else { throw MemoryError.invalid }
        multiplicity[index] += 1
        return multiplicity[index]
    }
    func observationMultiplicity(_ row: GDemo) -> UInt64? {
        evidenceLookup[row].map { multiplicity[$0] }
    }
    func commit(_ proposal: GProposal) throws ->
        (accepted: Bool, newUnits: Int, commitMS: Double, verifiedRows: Int, primitiveOperations: Int) {
        let start = ContinuousClock.now
        guard proposal.baseGeneration == generation else { return (false, 0, 0, 0, 0) }
        let edit = proposal.edit
        let additions = proposal.newTrain + proposal.newValidation
        guard Set(additions.map(\.input)).count == additions.count,
              additions.allSatisfy({ $0.input.valid && $0.input.cells.count == summary.allZero.count }),
              additions.allSatisfy({ evidenceLookup[$0] == nil }),
              summary.oldBranchGuaranteed(edit) else { return (false, 0, 0, 0, 0) }
        var commitOperations = 0, checkedRows = 0
        guard additions.allSatisfy({ row in
            let trace = activeRoot.run(row.input)
            let base = trace.value
            checkedRows += 1; commitOperations += trace.visited.count + 2
            guard let base, edit.mode >= 0, edit.gate >= 0, edit.alternative >= 0,
                  edit.mode < row.input.cells.count,
                  edit.gate < row.input.cells.count, edit.alternative < row.input.cells.count else { return false }
            let inNewMode = row.input.cells[edit.mode] == edit.modeNewValue
            if inNewMode { commitOperations += 1 }
            let value = inNewMode && row.input.cells[edit.gate] == edit.gateAlternativeValue
                ? row.input.cells[edit.alternative] : base
            return value == row.output
        }) else { return (false, 0, 0, checkedRows, commitOperations) }
        func make(_ operation: GUnit.Operation) -> GUnit {
            let node = GUnit(id: nextID, operation: operation)
            units[nextID] = node; nextID += 1
            return node
        }
        let mode = make(.read(edit.mode))
        let gate = make(.read(edit.gate))
        let alternative = make(.read(edit.alternative))
        let inner = edit.gateAlternativeValue == 1
            ? make(.choose(gate: gate, zero: activeRoot, one: alternative))
            : make(.choose(gate: gate, zero: alternative, one: activeRoot))
        let next = edit.modeNewValue == 1
            ? make(.choose(gate: mode, zero: activeRoot, one: inner))
            : make(.choose(gate: mode, zero: inner, one: activeRoot))
        archive.append(activeRoot.id); addedPerGeneration.append(additions.count)
        archivedSummaries.append(summary)
        activeRoot = next
        for row in additions {
            evidenceLookup[row] = evidence.count
            evidence.append(row); multiplicity.append(1)
            summary.include(row)
        }
        generation += 1
        let duration = start.duration(to: .now).components
        return (true, 5, Double(duration.seconds) * 1000 + Double(duration.attoseconds) / 1e15,
                checkedRows, commitOperations)
    }
    func snapshot() throws -> Data {
        let records = units.values.sorted { $0.id < $1.id }.map { unit -> GUnitRecord in
            switch unit.operation {
            case .read(let cell): return GUnitRecord(id: unit.id, cell: cell, gate: nil, zero: nil, one: nil)
            case .choose(let gate, let zero, let one):
                return GUnitRecord(id: unit.id, cell: nil, gate: gate.id, zero: zero.id, one: one.id)
            }
        }
        let state = GPersistentState(format: "PHS-V0.1-G-1", identity: identity,
                                     generation: generation, activeRoot: activeRoot.id,
                                     archiveRoots: archive, inactiveRoots: inactive,
                                     addedPerGeneration: addedPerGeneration,
                                     units: records, evidence: evidence,
                                     multiplicity: multiplicity, summary: summary,
                                     archivedSummaries: archivedSummaries, nextID: nextID)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let payload = try encoder.encode(state)
        var data = Data([0x50, 0x48, 0x53, 0x47]) // PHSG
        appendEngineInteger(UInt16(1), to: &data)
        appendEngineInteger(UInt64(payload.count), to: &data)
        data.append(payload); data.append(contentsOf: SHA256.hash(data: payload))
        return data
    }
    static func restore(_ data: Data) throws -> GNetwork {
        guard data.count >= 46, Array(data.prefix(4)) == [0x50, 0x48, 0x53, 0x47] else { throw MemoryError.malformed }
        let version = data[4..<6].reduce(UInt16(0)) { ($0 << 8) | UInt16($1) }
        let length = data[6..<14].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        guard version == 1, let count = Int(exactly: length), count == data.count - 46 else { throw MemoryError.malformed }
        let payload = Data(data[14..<(14 + count)])
        guard Data(SHA256.hash(data: payload)) == Data(data[(14 + count)..<data.count]) else { throw MemoryError.checksum }
        let state = try JSONDecoder().decode(GPersistentState.self, from: payload)
        guard state.format == "PHS-V0.1-G-1", !state.identity.isEmpty,
              state.generation == state.archiveRoots.count, state.units.count == state.nextID,
              state.units.map(\.id) == Array(0..<state.nextID),
              state.archiveRoots.allSatisfy({ $0 >= 0 && $0 < state.nextID }),
              state.inactiveRoots.allSatisfy({ $0 >= 0 && $0 < state.nextID }),
              state.addedPerGeneration.count == state.generation,
              state.archivedSummaries.count == state.generation,
              state.addedPerGeneration.allSatisfy({ $0 > 0 }),
              state.addedPerGeneration.reduce(0, +) <= state.evidence.count,
              state.evidence.count == state.multiplicity.count,
              !state.evidence.isEmpty,
              state.summary.allZero.count == 64,
              state.evidence.allSatisfy({ $0.input.valid && $0.input.cells.count == 64 }),
              state.multiplicity.allSatisfy({ $0 > 0 }),
              Set(state.evidence).count == state.evidence.count,
              state.summary == GMaskSummary(state.evidence, width: state.summary.allZero.count),
              state.summary.allZero.count == state.summary.allOne.count,
              state.archivedSummaries.allSatisfy({ $0.allZero.count == state.summary.allZero.count &&
                                                   $0.allOne.count == state.summary.allOne.count }) else { throw MemoryError.invalid }
        var prefixCount = state.evidence.count - state.addedPerGeneration.reduce(0, +)
        for index in state.archivedSummaries.indices {
            let prefix = GMaskSummary(Array(state.evidence.prefix(prefixCount)), width: 64)
            guard state.archivedSummaries[index] == prefix else { throw MemoryError.invalid }
            prefixCount += state.addedPerGeneration[index]
        }
        var units: [Int: GUnit] = [:]
        for record in state.units {
            let operation: GUnit.Operation
            if let cell = record.cell, cell >= 0, cell < 64,
               record.gate == nil, record.zero == nil, record.one == nil { operation = .read(cell) }
            else if record.cell == nil, let gate = record.gate, let zero = record.zero, let one = record.one,
                    let g = units[gate], let z = units[zero], let o = units[one] {
                operation = .choose(gate: g, zero: z, one: o)
            } else { throw MemoryError.invalid }
            units[record.id] = GUnit(id: record.id, operation: operation)
        }
        guard let root = units[state.activeRoot],
              state.evidence.allSatisfy({ root.run($0.input).value == $0.output }) else { throw MemoryError.invalid }
        let network = try GNetwork(state, units: units)
        return network
    }
}
