import CryptoKit
import Foundation

// Isolated bit-domain fixtures. These are not definitions of the original
// 32-bit fields, owner + or ×, or the still-open local G development law.
struct NVValue: Codable, Hashable, Sendable {
    let bits: [UInt8]
    var valid: Bool { !bits.isEmpty && bits.allSatisfy { $0 <= 1 } }
}
enum NVProgram: String, Codable, CaseIterable, Hashable, Sendable {
    case read0, read1, xor01, invert0, zero, identity64, carry, invertPrior
}
struct NVTask: Codable, Sendable {
    let original: [UInt8]
    let gID: String
    let generation: Int
    let relationship: NVProgram
    let prior: UInt8?
    init(original: [UInt8], gID: String, generation: Int, relationship: NVProgram, prior: UInt8? = nil) {
        self.original = original; self.gID = gID; self.generation = generation
        self.relationship = relationship; self.prior = prior
    }
    var valid: Bool {
        !gID.isEmpty && generation >= 0 && original.allSatisfy { $0 <= 1 } &&
        original.count >= (relationship == .identity64 ? 64 : relationship == .xor01 || relationship == .read1 ? 2 : 1) &&
        (relationship != .carry && relationship != .invertPrior || prior.map { $0 <= 1 } == true)
    }
}
enum NVFault: String, Codable, Sendable { case none, flipFirst, flipHigh, unavailable, different }
struct NVCalculation: Codable, Sendable {
    let area: Int
    let procedure: String
    let originalDigest: String
    let prior: UInt8?
    let gID: String
    let generation: Int
    let value: NVValue?
    let primitiveOperations: Int
}
private func nvDigest(_ bytes: [UInt8]) -> String {
    SHA256.hash(data: Data(bytes)).map { String(format: "%02x", $0) }.joined()
}
// Each procedure allocates and fills its own intermediate state. The only
// shared inputs are immutable original task information and accepted G metadata.
func nvCompute(_ task: NVTask, area: Int, fault: NVFault = .none) -> NVCalculation {
    precondition((1...3).contains(area))
    var state: [UInt8] = []
    if task.valid {
        let x = task.original
        switch area {
        case 1:
            switch task.relationship {
            case .read0: state.append(x[0])
            case .read1: state.append(x[1])
            case .xor01: state.append(x[0] ^ x[1])
            case .invert0: state.append(1 - x[0])
            case .zero: state.append(0)
            case .identity64: for i in 0..<64 { state.append(x[i]) }
            case .carry: state.append(task.prior!)
            case .invertPrior: state.append(1 - task.prior!)
            }
        case 2:
            switch task.relationship {
            case .read0: state.append(x[0] == 1 ? 1 : 0)
            case .read1: state.append(x[1] == 0 ? 0 : 1)
            case .xor01: state.append(x[0] == x[1] ? 0 : 1)
            case .invert0: state.append(x[0] == 0 ? 1 : 0)
            case .zero: state.append(x[0] ^ x[0])
            case .identity64: for bit in x.prefix(64) { state.append(bit == 0 ? 0 : 1) }
            case .carry: state.append(task.prior! == 0 ? 0 : 1)
            case .invertPrior: state.append(task.prior! == 0 ? 1 : 0)
            }
        default:
            switch task.relationship {
            case .read0: state.append(x[0] & 1)
            case .read1: state.append(x[1] & 1)
            case .xor01: state.append((x[0] | x[1]) & (1 - (x[0] & x[1])))
            case .invert0: state.append(x[0] ^ 1)
            case .zero: state.append(UInt8(x.count - x.count))
            case .identity64: state = x.enumerated().compactMap { $0.offset < 64 ? ($0.element & 1) : nil }
            case .carry: state.append(task.prior! & 1)
            case .invertPrior: state.append(task.prior! ^ 1)
            }
        }
    }
    switch fault {
    case .none: break
    case .flipFirst: if !state.isEmpty { state[0] ^= 1 }
    case .flipHigh: if state.count > 40 { state[40] ^= 1 }
    case .unavailable: state.removeAll()
    case .different: state = [1, 0, 1]
    }
    let result = NVValue(bits: state)
    return NVCalculation(area: area, procedure: "independent-procedure-\(area)",
                         originalDigest: nvDigest(task.original), prior: task.prior, gID: task.gID,
                         generation: task.generation, value: result.valid ? result : nil,
                         primitiveOperations: state.count)
}
struct NVConsensus: Codable, Sendable {
    let value: NVValue?
    let status: String
    let first: NVCalculation
    let second: NVCalculation
    let third: NVCalculation?
    let firstTwoMS: Double
    let thirdMS: Double
    let consensusMS: Double
    var calculations: Int { third == nil ? 2 : 3 }
}
private func nvMS(_ start: ContinuousClock.Instant) -> Double {
    let duration = start.duration(to: .now).components
    return Double(duration.seconds) * 1000 + Double(duration.attoseconds) / 1e15
}
func nvVerify(_ task: NVTask, faults: [NVFault] = [.none, .none, .none],
              concurrent: Bool = false, unconditionalThird: Bool = false) async -> NVConsensus {
    precondition(faults.count == 3)
    let start = ContinuousClock.now
    let first: NVCalculation, second: NVCalculation
    if concurrent {
        async let a = nvCompute(task, area: 1, fault: faults[0])
        async let b = nvCompute(task, area: 2, fault: faults[1])
        (first, second) = await (a, b)
    } else {
        first = nvCompute(task, area: 1, fault: faults[0])
        second = nvCompute(task, area: 2, fault: faults[1])
    }
    let firstTwoMS = nvMS(start)
    let decisionStart = ContinuousClock.now
    if let a = first.value, a == second.value, !unconditionalThird {
        return NVConsensus(value: a, status: "agreement", first: first, second: second, third: nil,
                           firstTwoMS: firstTwoMS, thirdMS: 0, consensusMS: nvMS(decisionStart))
    }
    let thirdStart = ContinuousClock.now
    let third = nvCompute(task, area: 3, fault: faults[2])
    let thirdMS = nvMS(thirdStart)
    let consensusStart = ContinuousClock.now
    let votes = [first.value, second.value, third.value].compactMap { $0 }
    let majority = votes.first { candidate in votes.filter { $0 == candidate }.count >= 2 }
    return NVConsensus(value: majority, status: majority == nil ? "unresolved" : "majority",
                       first: first, second: second, third: third,
                       firstTwoMS: firstTwoMS, thirdMS: thirdMS,
                       consensusMS: nvMS(consensusStart))
}
struct NVPrediction: Codable, Sendable {
    let basisPoints: Int?
    let lower: Int?
    let upper: Int?
    let supportCount: Int
    static func from(correct: Int, total: Int) -> NVPrediction {
        guard total > 0, correct >= 0, correct <= total else {
            return NVPrediction(basisPoints: nil, lower: nil, upper: nil, supportCount: 0)
        }
        let point = correct * 10000 / total
        return NVPrediction(basisPoints: point, lower: max(0, point - 800),
                            upper: min(10000, point + 800), supportCount: total)
    }
}
struct NVExample: Codable, Sendable {
    let original: [UInt8]
    let expected: UInt8
}
func nvEvidence(_ rows: [NVExample], program: NVProgram, id: String, generation: Int) async -> NVPrediction {
    guard !rows.isEmpty else { return .from(correct: 0, total: 0) }
    var hits = 0
    for row in rows {
        let task = NVTask(original: row.original, gID: id, generation: generation, relationship: program)
        let consensus = await nvVerify(task)
        if consensus.value?.bits == [row.expected] { hits += 1 }
    }
    return .from(correct: hits, total: rows.count)
}
struct NVCandidate: Sendable { let id: String; let program: NVProgram; let generation: Int }
struct NVSelected: Sendable {
    let order: [String]
    let scores: [String: Score]
    let winner: String
    let learning: [String]
    let candidateEvaluations: Int
    let thirdActivations: Int
}
func nvIntegrated(_ candidates: [NVCandidate], training: [NVExample],
                  validation: [NVExample]) async -> (predictions: [String: NVPrediction], selected: NVSelected?) {
    guard !validation.isEmpty else { return ([:], nil) }
    // PHS-T integrity is an input-representation check, never a truth vote.
    var tokenizer = Tokenizer()
    for row in validation {
        let text = row.original.map(String.init).joined()
        guard let ids = tokenizer.encodeChecked(text, learn: false),
              tokenizer.decodeChecked(ids) == text,
              ids.allSatisfy({ id in
                  guard let packed = tokenizer.conversionChecked(id),
                        let check = tokenizer.verifyChecked(packed, expected: id) else { return false }
                  return !check.third && check.value == packed
              }) else { return ([:], nil) }
    }
    let applicable = candidates.filter { candidate in
        validation.allSatisfy { row in
            NVTask(original: row.original, gID: candidate.id, generation: candidate.generation,
                   relationship: candidate.program).valid
        }
    }
    var predictions: [String: NVPrediction] = [:]
    for candidate in applicable {
        predictions[candidate.id] = await nvEvidence(training, program: candidate.program,
                                                      id: candidate.id, generation: candidate.generation)
    }
    let ordered = applicable.sorted {
        let a = predictions[$0.id]!.basisPoints, b = predictions[$1.id]!.basisPoints
        if a == b { return $0.id < $1.id }
        return (a ?? -1) > (b ?? -1)
    }
    var scores: [String: Score] = [:], evaluations = 0, thirds = 0
    for candidate in ordered {
        var hits = 0, valid = true
        for row in validation {
            let vote = await nvVerify(NVTask(original: row.original, gID: candidate.id,
                                             generation: candidate.generation,
                                             relationship: candidate.program))
            evaluations += 1; if vote.third != nil { thirds += 1 }
            guard let bits = vote.value?.bits, bits.count == 1 else { valid = false; break }
            if bits[0] == row.expected { hits += 1 }
        }
        if valid && !validation.isEmpty { scores[candidate.id] = Score(Int64(hits * 100), Int64(validation.count)) }
    }
    guard case .selected(let winner, let learning) = selectIfAvailable(scores) else {
        return (predictions, nil)
    }
    return (predictions, NVSelected(order: ordered.map(\.id), scores: scores, winner: winner,
                                    learning: learning, candidateEvaluations: evaluations,
                                    thirdActivations: thirds))
}

struct NVRecursiveTrace: Sendable {
    let original: [UInt8]
    let output: NVValue?
    let verified: Bool
    let intermediates: [NVValue]
    let attempted: [NVProgram]
    let firstTwoRestarts: Int
    let loops: Int
    let remainingBudget: Int
}
func nvRecursive(original: [UInt8], gID: String, generation: Int,
                 primary: NVProgram, alternatives: [NVProgram], initial: UInt8?,
                 expected: UInt8?, budget: Int,
                 faultsByProgram: [NVProgram: [NVFault]] = [:]) async -> NVRecursiveTrace {
    guard (1...64).contains(budget) else {
        return NVRecursiveTrace(original: original, output: nil, verified: false,
                                intermediates: [], attempted: [], firstTwoRestarts: 0,
                                loops: 0, remainingBudget: max(0, budget))
    }
    var prior = initial, seen = Set<String>(), tried = Set<NVProgram>()
    var forced: NVProgram?
    var values: [NVValue] = [], attempts: [NVProgram] = [], loops = 0, last: NVValue?
    for _ in 0..<budget {
        let key = "\(gID):\(generation):\(primary.rawValue):\(prior.map(String.init) ?? "nil")"
        var choice = forced ?? primary
        forced = nil
        if choice == primary && !seen.insert(key).inserted {
            loops += 1
            guard let alternative = alternatives.first(where: { !tried.contains($0) &&
                NVTask(original: original, gID: gID, generation: generation,
                       relationship: $0, prior: prior).valid }) else { break }
            choice = alternative; tried.insert(choice)
        }
        attempts.append(choice)
        let outcome = await nvVerify(NVTask(original: original, gID: gID, generation: generation,
                                            relationship: choice, prior: prior),
                                     faults: faultsByProgram[choice] ?? [.none, .none, .none])
        guard let value = outcome.value, value.bits.count == 1 else {
            if let alternative = alternatives.first(where: { !tried.contains($0) &&
                NVTask(original: original, gID: gID, generation: generation,
                       relationship: $0, prior: prior).valid }) {
                forced = alternative; tried.insert(alternative)
                continue
            }
            break
        }
        last = value; values.append(value)
        if expected == value.bits[0] {
            return NVRecursiveTrace(original: original, output: value, verified: true,
                                    intermediates: values, attempted: attempts,
                                    firstTwoRestarts: attempts.count, loops: loops,
                                    remainingBudget: budget - attempts.count)
        }
        prior = value.bits[0]
    }
    return NVRecursiveTrace(original: original, output: last, verified: false,
                            intermediates: values, attempted: attempts,
                            firstTwoRestarts: attempts.count, loops: loops,
                            remainingBudget: budget - attempts.count)
}

struct NVStored: Codable, Sendable {
    let format: String
    let controller: Data
    let predictions: [String: NVPrediction]
    let evidence: [String: [NVExample]]
    let programs: [String: NVProgram]
}
func nvPack(_ state: NVStored) throws -> Data {
    let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
    let payload = try encoder.encode(state)
    var data = Data("PHSV".utf8)
    var length = UInt64(payload.count).bigEndian
    withUnsafeBytes(of: &length) { data.append(contentsOf: $0) }
    data.append(payload); data.append(contentsOf: SHA256.hash(data: payload))
    return data
}
func nvUnpack(_ data: Data) throws -> NVStored {
    guard data.count >= 44, String(data: data.prefix(4), encoding: .utf8) == "PHSV" else { throw AControllerError.invalid }
    var length: UInt64 = 0
    for byte in data[4..<12] { length = (length << 8) | UInt64(byte) }
    guard length <= UInt64(data.count - 44), length == data.count - 44 else { throw AControllerError.invalid }
    let payload = Data(data[12..<(12 + Int(length))])
    guard Data(SHA256.hash(data: payload)) == Data(data[(12 + Int(length))...]) else { throw AControllerError.checksum }
    let decoded = try JSONDecoder().decode(NVStored.self, from: payload)
    guard decoded.format == "PHS-V0.1-NV-1", !decoded.predictions.isEmpty,
          Set(decoded.predictions.keys) == Set(decoded.evidence.keys),
          Set(decoded.predictions.keys) == Set(decoded.programs.keys) else { throw AControllerError.invalid }
    for (key, prediction) in decoded.predictions {
        guard prediction.supportCount >= 0,
              decoded.evidence[key]!.count == prediction.supportCount,
              decoded.evidence[key]!.allSatisfy({ !$0.original.isEmpty &&
                  $0.original.allSatisfy { $0 <= 1 } && $0.expected <= 1 }),
              Set(decoded.evidence[key]!.map(\.original)).count == prediction.supportCount,
              (prediction.basisPoints == nil && prediction.lower == nil && prediction.upper == nil && prediction.supportCount == 0) ||
              (prediction.supportCount > 0 && prediction.basisPoints.map { (0...10000).contains($0) &&
                  prediction.lower == max(0, $0 - 800) && prediction.upper == min(10000, $0 + 800) } == true)
              else { throw AControllerError.invalid }
    }
    _ = try AController.restore(decoded.controller)
    return decoded
}
