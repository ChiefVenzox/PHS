import CryptoKit
import Foundation

// Reversible V0.1 research representation. Every leaf calls an existing NV
// computation or historical Tokenizer operation; there is no new bit primitive.
enum IRDomain: String, Codable, Sendable { case original, bit, token, pairBits }
enum IRValue: Codable, Equatable, Sendable {
    case original([UInt8?]), bit(UInt8), token(UInt32), pairBits([UInt8])
    var domain: IRDomain {
        switch self {
        case .original: .original
        case .bit: .bit
        case .token: .token
        case .pairBits: .pairBits
        }
    }
}
enum IRSource: Codable, Sendable {
    case nv(NVProgram)
    case pairWithOriginal(Int)
    case pairOriginal
    case expandToken
}
struct IRNode: Codable, Sendable {
    let id: String
    let input: IRDomain
    let output: IRDomain
    let source: IRSource?
    let children: [String]
    var sourceValid: Bool {
        guard let source else { return !children.isEmpty }
        guard children.isEmpty else { return false }
        switch source {
        case .nv(let program):
            guard output == .bit else { return false }
            switch program {
            case .read0, .read1: return input == .original || input == .pairBits
            case .xor01: return input == .pairBits
            case .invertPrior, .carry, .zero: return input == .bit
            default: return false
            }
        case .pairWithOriginal(let index): return input == .bit && output == .token && (0..<8).contains(index)
        case .pairOriginal: return input == .original && output == .token
        case .expandToken: return input == .token && output == .pairBits
        }
    }
}
struct IRCapability: Codable, Sendable {
    let id: String
    let root: String
    let requirements: [ARequirement]
    let acceptedGeneration: Int
}
struct IRCase: Codable, Sendable {
    let input: [UInt8?]
    let expected: UInt8
}
struct IRSupported: Codable, Sendable {
    let capability: String
    let row: IRCase
}
struct IRGraph: Codable, Sendable {
    let identity: String
    var generation: Int
    var revision: Int
    var nodes: [String: IRNode]
    var capabilities: [IRCapability]
    var evidence: [IRSupported]
    func nodeCost(_ id: String, visiting: Set<String> = []) -> Int? {
        guard let node = nodes[id], !visiting.contains(id) else { return nil }
        if node.source != nil { return node.children.isEmpty ? 1 : nil }
        guard !node.children.isEmpty else { return nil }
        var next = visiting; next.insert(id)
        var cost = 0, domain = node.input
        for childID in node.children {
            guard let child = nodes[childID], child.input == domain,
                  let childCost = nodeCost(childID, visiting: next),
                  cost <= 64 - childCost else { return nil }
            cost += childCost; domain = child.output
        }
        return domain == node.output ? cost : nil
    }
    func valid() -> Bool {
        !identity.isEmpty && generation >= 0 && revision >= generation &&
        nodes.allSatisfy { $0.key == $0.value.id && $0.value.sourceValid && nodeCost($0.key) != nil } &&
        Set(capabilities.map(\.id)).count == capabilities.count &&
        capabilities.allSatisfy { nodes[$0.root]?.input == .original &&
            nodes[$0.root]?.output == .bit && $0.acceptedGeneration <= generation &&
            $0.requirements.allSatisfy { (0..<8).contains($0.cell) && $0.equals <= 1 } }
    }
}
enum IRApplicability: String, Codable, Sendable { case full, insufficient, inapplicable }
func irApplicability(_ capability: IRCapability, input: [UInt8?]) -> IRApplicability {
    guard input.count == 8 else { return .inapplicable }
    for r in capability.requirements {
        guard (0..<8).contains(r.cell), r.equals <= 1 else { return .inapplicable }
        guard let value = input[r.cell] else { return .insufficient }
        if value != r.equals { return .inapplicable }
    }
    return input.contains(where: { $0 == nil }) ? .insufficient : .full
}
struct IRRun: Sendable {
    let value: IRValue?
    let primitiveOperations: Int
    let trace: [String]
    let unresolved: String?
}
func irRun(_ graph: IRGraph, path: [String], input: [UInt8?], area: Int,
           budget: Int = 16) -> IRRun {
    guard (1...3).contains(area), (1...64).contains(budget), input.count == 8 else {
        return IRRun(value: nil, primitiveOperations: 0, trace: [], unresolved: "invalid-input-or-budget")
    }
    var tokenizer = Tokenizer(), remaining = budget, trace: [String] = []
    let original = input.compactMap { $0 }
    func execute(_ id: String, _ value: IRValue, _ stack: Set<String>) -> IRValue? {
        guard let node = graph.nodes[id], node.input == value.domain,
              !stack.contains(id) else { return nil }
        var next = stack; next.insert(id)
        if let source = node.source {
            guard remaining > 0, node.children.isEmpty else { return nil }
            remaining -= 1; trace.append(id)
            let output: IRValue?
            switch source {
            case .nv(let program):
                guard original.count == 8 else { return nil }
                let task: NVTask
                switch value {
                case .original:
                    guard program == .read0 || program == .read1 else { return nil }
                    task = NVTask(original: original, gID: graph.identity,
                                  generation: graph.generation, relationship: program)
                case .bit(let bit):
                    guard program == .invertPrior || program == .carry || program == .zero else { return nil }
                    task = NVTask(original: original, gID: graph.identity,
                                  generation: graph.generation, relationship: program, prior: bit)
                case .pairBits(let pair):
                    guard program == .xor01 || program == .read0 || program == .read1,
                          pair.count == 2 else { return nil }
                    task = NVTask(original: pair, gID: graph.identity,
                                  generation: graph.generation, relationship: program)
                case .token: return nil
                }
                guard let bits = nvCompute(task, area: area).value?.bits, bits.count == 1 else { return nil }
                output = .bit(bits[0])
            case .pairOriginal:
                guard case .original = value, original.count == 8 else { return nil }
                output = .token(tokenizer.pair(UInt32(48 + original[0]), UInt32(48 + original[1])))
            case .pairWithOriginal(let index):
                guard case .bit(let bit) = value, (0..<8).contains(index),
                      let other = input[index] else { return nil }
                output = .token(tokenizer.pair(UInt32(48 + bit), UInt32(48 + other)))
            case .expandToken:
                guard case .token(let token) = value else { return nil }
                let bytes = tokenizer.expand(token)
                guard bytes.count == 2, bytes.allSatisfy({ $0 == 48 || $0 == 49 }) else { return nil }
                output = .pairBits(bytes.map { $0 - 48 })
            }
            return output?.domain == node.output ? output : nil
        }
        guard !node.children.isEmpty else { return nil }
        var current = value
        for child in node.children {
            guard let result = execute(child, current, next) else { return nil }
            current = result
        }
        return current.domain == node.output ? current : nil
    }
    var current: IRValue = .original(input)
    for id in path {
        guard let result = execute(id, current, []) else {
            return IRRun(value: nil, primitiveOperations: budget - remaining,
                         trace: trace, unresolved: "type-or-execution-unresolved")
        }
        current = result
    }
    return IRRun(value: current, primitiveOperations: budget - remaining,
                 trace: trace, unresolved: nil)
}
struct IRVote: Sendable {
    let value: IRValue?
    let first: IRRun
    let second: IRRun
    let third: IRRun?
    let correct: Bool?
    var calculations: Int { third == nil ? 2 : 3 }
    var primitiveOperations: Int {
        first.primitiveOperations + second.primitiveOperations + (third?.primitiveOperations ?? 0)
    }
}
func irVerify(_ graph: IRGraph, path: [String], row: IRCase,
              faults: [Bool] = [false, false, false]) -> IRVote {
    precondition(faults.count == 3)
    func one(_ area: Int) -> IRRun {
        let result = irRun(graph, path: path, input: row.input, area: area)
        guard faults[area - 1], case .bit(let bit)? = result.value else { return result }
        return IRRun(value: .bit(1 - bit), primitiveOperations: result.primitiveOperations,
                     trace: result.trace, unresolved: result.unresolved)
    }
    let first = one(1), second = one(2)
    let third: IRRun?
    let consensus: IRValue?
    if let a = first.value, a == second.value {
        third = nil; consensus = a
    } else {
        third = one(3)
        let valid = [first.value, second.value, third?.value].compactMap { $0 }
        consensus = valid.first { candidate in valid.filter { $0 == candidate }.count >= 2 }
    }
    let correct: Bool?
    if case .bit(let bit)? = consensus { correct = bit == row.expected }
    else { correct = nil }
    return IRVote(value: consensus, first: first, second: second, third: third, correct: correct)
}
struct IRDiscovery: Sendable {
    let path: [String]?
    let constructed: Int
    let evaluated: Int
    let primitiveOperations: Int
    let applicable: Int
}
func irDiscover(_ graph: IRGraph, rows: [IRCase], maxNodes: Int, maxOperations: Int) -> IRDiscovery {
    guard !rows.isEmpty, (1...6).contains(maxNodes), (1...16).contains(maxOperations) else {
        return IRDiscovery(path: nil, constructed: 0, evaluated: 0,
                           primitiveOperations: 0, applicable: 0)
    }
    var frontier = graph.nodes.values.filter { $0.input == .original && graph.nodeCost($0.id) != nil }
        .map { [$0.id] }.sorted { $0.joined() < $1.joined() }
    var constructed = 0, evaluated = 0, operations = 0, applicable = 0
    for _ in 1...maxNodes {
        var next: [[String]] = []
        for path in frontier {
            guard let last = graph.nodes[path.last!],
                  let costs = path.map({ graph.nodeCost($0) }).reduce(Optional(0), { partial, value -> Int? in
                      guard let partial, let value else { return nil }; return partial + value
                  }), costs <= maxOperations else { continue }
            constructed += 1
            if last.output == .bit {
                applicable += 1
                var allCorrect = true
                for row in rows {
                    let run = irRun(graph, path: path, input: row.input, area: 1, budget: maxOperations)
                    evaluated += 1; operations += run.primitiveOperations
                    if run.value != .bit(row.expected) { allCorrect = false }
                }
                if allCorrect {
                    return IRDiscovery(path: path, constructed: constructed, evaluated: evaluated,
                                       primitiveOperations: operations, applicable: applicable)
                }
            }
            if path.count < maxNodes {
                for node in graph.nodes.values.sorted(by: { $0.id < $1.id }) where node.input == last.output {
                    if path.contains(node.id) { continue }
                    next.append(path + [node.id])
                }
            }
        }
        frontier = next.sorted { $0.joined(separator: "/") < $1.joined(separator: "/") }
    }
    return IRDiscovery(path: nil, constructed: constructed, evaluated: evaluated,
                       primitiveOperations: operations, applicable: applicable)
}
func irInferRequirements(_ rows: [IRCase]) -> [ARequirement] {
    guard !rows.isEmpty, rows.allSatisfy({ $0.input.count == 8 }) else { return [] }
    return (0..<8).compactMap { index in
        guard let first = rows[0].input[index],
              rows.allSatisfy({ $0.input[index] == first }) else { return nil }
        return ARequirement(cell: index, equals: first)
    }
}
private struct IRSignature: Codable { let nodes: [IRNode]; let requirements: [ARequirement] }
func irSemanticDigest(_ graph: IRGraph, root: String, requirements: [ARequirement]) throws -> String {
    var seen = Set<String>(), nodes: [IRNode] = []
    func visit(_ id: String) {
        guard seen.insert(id).inserted, let node = graph.nodes[id] else { return }
        nodes.append(node)
        for child in node.children { visit(child) }
    }
    visit(root)
    let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
    let sorted = nodes.sorted { $0.id < $1.id }
    let data = try encoder.encode(IRSignature(nodes: sorted,
                                              requirements: requirements.sorted { $0.cell < $1.cell }))
    return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}
struct IRSummary: Codable, Sendable {
    let capabilityID: String
    let acceptedGeneration: Int
    let semanticDigest: String
    let requirements: [ARequirement]
    var correct: Int
    var total: Int
    var seen: [String: UInt8]
    var prediction: NVPrediction { .from(correct: correct, total: total) }
}
func irUpdateSummary(_ graph: IRGraph, capability: IRCapability, prior: IRSummary?,
                     rows: [IRCase]) -> (IRSummary, Int, Int)? {
    guard let signature = try? irSemanticDigest(graph, root: capability.root,
                                                requirements: capability.requirements) else { return nil }
    var summary = prior.flatMap { $0.semanticDigest == signature &&
        $0.capabilityID == capability.id && $0.acceptedGeneration == capability.acceptedGeneration ? $0 : nil } ??
        IRSummary(capabilityID: capability.id, acceptedGeneration: capability.acceptedGeneration,
                  semanticDigest: signature, requirements: capability.requirements,
                  correct: 0, total: 0, seen: [:])
    var evaluations = 0, operations = 0
    for row in rows where irApplicability(capability, input: row.input) == .full {
        let key = row.input.map { $0.map(String.init) ?? "?" }.joined()
        if let previous = summary.seen[key] {
            if previous != row.expected { return nil }
            continue
        }
        let verified = irVerify(graph, path: [capability.root], row: row)
        evaluations += 1; operations += verified.primitiveOperations
        summary.seen[key] = row.expected; summary.total += 1
        if verified.correct == true { summary.correct += 1 }
    }
    return (summary, evaluations, operations)
}

enum IRAdmission: String, Codable, Sendable {
    case accepted, stale, invalid, insufficient, conflict, retentionFailure
}
struct IRState: Codable, Sendable {
    let format: String
    var graph: IRGraph
    var summaries: [String: IRSummary]
    var developmentMode: Bool
    var justifiedScore: Int?
    var policy: APolicy
    var random: ARandom
    var failures: Int
    var draws: Int
    var lastAdmissionOperations: Int
}
actor IRController {
    private var state: IRState
    init(graph: IRGraph, mode: Bool, score: Int?, seed: UInt64) throws {
        guard graph.valid(), score == nil || (0...10000).contains(score!) else {
            throw AControllerError.invalid
        }
        state = IRState(format: "PHS-V0.1-Intrinsic-1", graph: graph, summaries: [:],
                        developmentMode: mode, justifiedScore: score,
                        policy: APolicy(), random: ARandom(state: seed), failures: 0, draws: 0,
                        lastAdmissionOperations: 0)
    }
    private init(restored: IRState) { state = restored }
    func capture() -> IRState { state }
    func rate() -> Int? {
        state.policy.rate(mode: state.developmentMode, scoreBasisPoints: state.justifiedScore,
                          failures: state.failures)
    }
    func proposalOpportunity() -> Bool {
        guard state.developmentMode, let rate = rate(), rate > 0 else { return false }
        state.draws += 1
        return state.random.basisPointDraw() < rate
    }
    func failedAttempt(baseGeneration: Int) throws {
        guard state.developmentMode, baseGeneration == state.graph.generation,
              state.failures < Int.max else { throw AControllerError.stale }
        state.failures += 1
    }
    func updateSummary(_ capID: String, rows: [IRCase]) -> (IRSummary, Int, Int)? {
        guard let cap = state.graph.capabilities.first(where: { $0.id == capID }),
              let updated = irUpdateSummary(state.graph, capability: cap,
                                             prior: state.summaries[capID], rows: rows) else { return nil }
        state.summaries[capID] = updated.0
        return updated
    }
    func admit(path: [String], requirements: [ARequirement], evidence: [IRCase],
               baseGeneration: Int, baseRevision: Int) -> IRAdmission {
        guard state.developmentMode, baseGeneration == state.graph.generation,
              baseRevision == state.graph.revision else { return .stale }
        guard !path.isEmpty, !evidence.isEmpty, Set(path).count == path.count,
              Set(requirements.map(\.cell)).count == requirements.count,
              requirements.allSatisfy({ (0..<8).contains($0.cell) && $0.equals <= 1 }),
              let first = state.graph.nodes[path[0]], first.input == .original,
              let last = state.graph.nodes[path.last!], last.output == .bit else { return .invalid }
        var domain = IRDomain.original, cost = 0
        for id in path {
            guard let node = state.graph.nodes[id], node.input == domain,
                  let nodeCost = state.graph.nodeCost(id), cost <= 16 - nodeCost else { return .invalid }
            domain = node.output; cost += nodeCost
        }
        guard domain == .bit else { return .invalid }
        let nextGeneration = state.graph.generation + 1
        let id = "acquired-\(nextGeneration)"
        guard state.graph.nodes[id] == nil else { return .invalid }
        let node = IRNode(id: id, input: .original, output: .bit,
                          source: nil, children: path)
        var proposed = state.graph
        proposed.nodes[id] = node
        let capability = IRCapability(id: id, root: id, requirements: requirements,
                                      acceptedGeneration: nextGeneration)
        guard evidence.allSatisfy({ irApplicability(capability, input: $0.input) == .full }) else {
            return .insufficient
        }
        var admissionOperations = 0
        for row in evidence {
            let vote = irVerify(proposed, path: [id], row: row)
            admissionOperations += vote.primitiveOperations
            guard vote.correct == true else { return .insufficient }
        }
        // Exhaust the finite eight-bit domain. Overlap with a different result
        // cannot be resolved by a vote or by overwriting an accepted capability.
        for existing in proposed.capabilities {
            for number in 0..<256 {
                let input: [UInt8?] = (0..<8).map { UInt8((number >> $0) & 1) }
                guard irApplicability(existing, input: input) == .full,
                      irApplicability(capability, input: input) == .full else { continue }
                let old = irRun(proposed, path: [existing.root], input: input, area: 1)
                let new = irRun(proposed, path: [id], input: input, area: 1)
                admissionOperations += old.primitiveOperations + new.primitiveOperations
                if old.value != new.value { return .conflict }
            }
        }
        for old in proposed.evidence {
            guard let cap = proposed.capabilities.first(where: { $0.id == old.capability }) else { return .retentionFailure }
            let vote = irVerify(proposed, path: [cap.root], row: old.row)
            admissionOperations += vote.primitiveOperations
            guard vote.correct == true else { return .retentionFailure }
        }
        proposed.capabilities.append(capability)
        proposed.evidence += evidence.map { IRSupported(capability: id, row: $0) }
        proposed.generation = nextGeneration; proposed.revision += 1
        guard proposed.valid() else { return .invalid }
        state.graph = proposed
        state.failures = 0
        state.lastAdmissionOperations = admissionOperations
        return .accepted
    }
    func snapshot() throws -> Data {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let payload = try encoder.encode(state)
        var data = Data("PHSI".utf8)
        var length = UInt64(payload.count).bigEndian
        withUnsafeBytes(of: &length) { data.append(contentsOf: $0) }
        data.append(payload); data.append(contentsOf: SHA256.hash(data: payload))
        return data
    }
    static func restore(_ data: Data) throws -> IRController {
        guard data.count >= 44, String(data: data.prefix(4), encoding: .utf8) == "PHSI" else {
            throw AControllerError.invalid
        }
        var length: UInt64 = 0
        for byte in data[4..<12] { length = (length << 8) | UInt64(byte) }
        guard length <= UInt64(data.count - 44), length == data.count - 44 else {
            throw AControllerError.invalid
        }
        let payload = Data(data[12..<(12 + Int(length))])
        guard Data(SHA256.hash(data: payload)) == Data(data[(12 + Int(length))...]) else {
            throw AControllerError.checksum
        }
        let decoded = try JSONDecoder().decode(IRState.self, from: payload)
        guard decoded.format == "PHS-V0.1-Intrinsic-1", decoded.graph.valid(),
              decoded.failures >= 0, decoded.draws >= 0, decoded.lastAdmissionOperations >= 0,
              decoded.justifiedScore == nil || (0...10000).contains(decoded.justifiedScore!),
              decoded.summaries.allSatisfy({ key, summary in
                  key == summary.capabilityID && summary.correct >= 0 &&
                  summary.correct <= summary.total && summary.total == summary.seen.count &&
                  decoded.graph.capabilities.contains(where: { $0.id == key &&
                      $0.acceptedGeneration == summary.acceptedGeneration })
              }) else { throw AControllerError.invalid }
        return IRController(restored: decoded)
    }
}
