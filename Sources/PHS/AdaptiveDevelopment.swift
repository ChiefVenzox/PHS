import CryptoKit
import Foundation

// Isolated V0.1 controller for owner-approved behavior. The bit-domain operations
// below are explicit experimental fixtures, not definitions of the owner +, ×,
// directional frames, or intrinsic G development operator.
struct AInput: Codable, Hashable, Sendable {
    let cells: [UInt8?]
    let representationHint: String // deliberately excluded from applicability
}
struct ARequirement: Codable, Hashable, Sendable { let cell: Int; let equals: UInt8 }
struct AProofRow: Codable, Sendable {
    let cells: [UInt8?]
    let prior: UInt8?
    let expected: UInt8
}
enum AOperation: Codable, Sendable, Equatable {
    case readOriginal(Int)
    case carryIntermediate
    case invertIntermediate
}
struct ARelationship: Codable, Sendable {
    let id: String
    let width: Int
    let requirements: [ARequirement]
    let operation: AOperation
    let support: [AProofRow]
    var needsIntermediate: Bool {
        if case .readOriginal = operation { return false }
        return true
    }
    func applicability(_ input: AInput, prior: UInt8?) -> AApplicability {
        guard input.cells.count == width else { return .inapplicable }
        for r in requirements {
            guard r.cell >= 0, r.cell < width, r.equals <= 1 else { return .inapplicable }
            guard let value = input.cells[r.cell] else { return .insufficient }
            if value != r.equals { return .inapplicable }
        }
        if needsIntermediate && prior == nil { return .partial }
        if case .readOriginal(let index) = operation {
            guard index >= 0, index < width else { return .inapplicable }
            if input.cells[index] == nil { return .insufficient }
        }
        return .full
    }
    func execute(_ input: AInput, prior: UInt8?) -> UInt8? {
        guard applicability(input, prior: prior) == .full else { return nil }
        switch operation {
        case .readOriginal(let index): return input.cells[index]
        case .carryIntermediate: return prior
        case .invertIntermediate: return prior.map { 1 - $0 }
        }
    }
}
enum AApplicability: String, Codable, Sendable { case full, partial, inapplicable, insufficient }
struct ANetwork: Codable, Sendable {
    let identity: String
    var generation: Int
    var relationships: [ARelationship]
    func classify(_ input: AInput) -> AApplicability {
        let states = relationships.map { $0.applicability(input, prior: nil) }
        if states.contains(.partial) && states.contains(.full) { return .partial }
        if states.contains(.full) { return .full }
        if states.contains(.insufficient) { return .insufficient }
        if states.contains(.partial) { return .insufficient } // no runnable producer
        return .inapplicable
    }
    func relation(_ id: String) -> ARelationship? { relationships.first { $0.id == id } }
}
struct AResolution: Sendable {
    let classes: [(String, AApplicability)]
    let indexedCandidates: Int
    let checkedRelationships: Int
}
struct ARegistry {
    private let byWidth: [Int: [ANetwork]]
    init(_ networks: [ANetwork]) {
        byWidth = Dictionary(grouping: networks, by: { $0.relationships.first?.width ?? -1 })
    }
    func resolve(_ input: AInput) -> AResolution {
        let candidates = byWidth[input.cells.count] ?? []
        return AResolution(classes: candidates.map { ($0.identity, $0.classify(input)) },
                           indexedCandidates: candidates.count,
                           checkedRelationships: candidates.reduce(0) { $0 + $1.relationships.count })
    }
}
enum AVerification: String, Codable, Sendable {
    case verified, unresolved, representationInvalid, structuralInvalid, evidenceConflict, independentWrong
}
struct AFirstStage: Sendable {
    let outcome: AVerification
    let representationChecked: Bool
    let structuralChecked: Bool
    let evidenceChecked: Bool
    let independentChecked: Bool
}
func aFirstStage(_ relationship: ARelationship, input: AInput, prior: UInt8?,
                 trusted: UInt8?, corruptPacked: Bool = false) -> (UInt8?, AFirstStage) {
    guard let value = relationship.execute(input, prior: prior), value <= 1 else {
        return (nil, AFirstStage(outcome: .structuralInvalid, representationChecked: false,
                                 structuralChecked: true, evidenceChecked: false, independentChecked: false))
    }
    // Historical experimental two-area verifier: fresh invocation for every
    // candidate. Trusted token/time fields prove representation integrity only.
    var tokenizer = Tokenizer()
    guard let ids = tokenizer.encodeChecked(String(value), learn: true), let id = ids.first,
          let packed0 = tokenizer.conversionChecked(id) else {
        return (value, AFirstStage(outcome: .representationInvalid, representationChecked: true,
                                    structuralChecked: true, evidenceChecked: false, independentChecked: false))
    }
    let packed = packed0 ^ (corruptPacked ? 1 : 0)
    guard let integrity = tokenizer.verifyChecked(packed, expected: id),
          !integrity.third, integrity.value == packed else {
        return (value, AFirstStage(outcome: .representationInvalid, representationChecked: true,
                                    structuralChecked: true, evidenceChecked: false, independentChecked: false))
    }
    for row in relationship.support where row.cells == input.cells && row.prior == prior {
        if row.expected != value {
            return (value, AFirstStage(outcome: .evidenceConflict, representationChecked: true,
                                        structuralChecked: true, evidenceChecked: true, independentChecked: false))
        }
    }
    guard let trusted else {
        return (value, AFirstStage(outcome: .unresolved, representationChecked: true,
                                    structuralChecked: true, evidenceChecked: true, independentChecked: false))
    }
    return (value, AFirstStage(outcome: value == trusted ? .verified : .independentWrong,
                                representationChecked: true, structuralChecked: true,
                                evidenceChecked: true, independentChecked: true))
}
private struct AExecutionKey: Hashable {
    let original: AInput
    let current: UInt8?
    let network: String
    let generation: Int
    let relationship: String
    let verifiedProgress: Int
}
struct AInference: Sendable {
    let original: AInput
    let output: UInt8?
    let outcome: AVerification
    let intermediates: [UInt8]
    let attempted: [String]
    let firstStageCalls: Int
    let loopsDetected: Int
    let alternatives: Int
    let primitiveOperations: Int
    let budgetUsed: Int
}
func aInfer(_ network: ANetwork, input: AInput, plan: [String], initial: UInt8? = nil,
            trustedByRelation: [String: UInt8] = [:], budget: Int = 8,
            detectLoops: Bool = true, tryAlternatives: Bool = true) -> AInference {
    guard budget > 0, budget <= 64, !plan.isEmpty else {
        return AInference(original: input, output: nil, outcome: .unresolved, intermediates: [],
                          attempted: [], firstStageCalls: 0, loopsDetected: 0, alternatives: 0,
                          primitiveOperations: 0, budgetUsed: 0)
    }
    var current = initial, intermediates: [UInt8] = [], attempted: [String] = []
    var seen = Set<AExecutionKey>(), triedAlternatives = Set<String>()
    var calls = 0, loops = 0, alternatives = 0, operations = 0
    for turn in 0..<budget {
        let plannedID = plan[turn % plan.count]
        guard let planned = network.relation(plannedID) else { break }
        let key = AExecutionKey(original: input, current: current, network: network.identity,
                                generation: network.generation, relationship: plannedID,
                                verifiedProgress: 0)
        var chosen = planned
        if detectLoops && !seen.insert(key).inserted {
            loops += 1
            if tryAlternatives, let candidate = network.relationships.first(where: {
                $0.id != plannedID && !triedAlternatives.contains($0.id) &&
                $0.applicability(input, prior: current) == .full
            }) {
                chosen = candidate; alternatives += 1; triedAlternatives.insert(candidate.id)
            } else { break }
        }
        attempted.append(chosen.id)
        operations += 1
        let (value, check) = aFirstStage(chosen, input: input, prior: current,
                                         trusted: trustedByRelation[chosen.id])
        calls += 1
        if check.outcome == .verified {
            return AInference(original: input, output: value, outcome: .verified,
                              intermediates: intermediates + (value.map { [$0] } ?? []),
                              attempted: attempted, firstStageCalls: calls, loopsDetected: loops,
                              alternatives: alternatives, primitiveOperations: operations, budgetUsed: turn + 1)
        }
        guard (check.outcome == .unresolved || check.outcome == .independentWrong),
              let value else { break }
        current = value; intermediates.append(value)
    }
    return AInference(original: input, output: current, outcome: .unresolved,
                      intermediates: intermediates, attempted: attempted,
                      firstStageCalls: calls, loopsDetected: loops, alternatives: alternatives,
                      primitiveOperations: operations, budgetUsed: attempted.count)
}

struct APolicy: Codable, Sendable {
    let alphaBasisPoints: Int
    let maximumBasisPoints: Int
    init(alphaBasisPoints: Int = 500, maximumBasisPoints: Int = 6000) {
        precondition(alphaBasisPoints >= 0 && (2000...10000).contains(maximumBasisPoints))
        self.alphaBasisPoints = alphaBasisPoints; self.maximumBasisPoints = maximumBasisPoints
    }
    func rate(mode: Bool, scoreBasisPoints: Int?, failures: Int) -> Int? {
        if !mode { return 0 }
        guard let scoreBasisPoints, (0...10000).contains(scoreBasisPoints), failures >= 0 else { return nil }
        let initial = min(2000, 10000 - scoreBasisPoints)
        if initial < 2000 { return initial } // high-success stagnation policy unresolved
        let extra = failures > (Int.max - 2000) / max(alphaBasisPoints, 1) ? Int.max : failures * alphaBasisPoints
        return min(maximumBasisPoints, 2000 + min(extra, Int.max - 2000))
    }
}
struct ARandom: Codable, Sendable {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }
    mutating func basisPointDraw() -> Int {
        let limit = UInt64.max - UInt64.max % 10000
        var value = next()
        while value >= limit { value = next() }
        return Int(value % 10000)
    }
}
struct AControllerState: Codable, Sendable {
    let format: String
    var network: ANetwork
    var revision: Int
    var developmentMode: Bool
    var justifiedScore: Int?
    var policy: APolicy
    var random: ARandom
    var failuresByContext: [String: Int]
    var explorationDraws: Int
    var explored: Int
}
enum AControllerError: Error { case invalid, stale, checksum }
enum ADevelopmentEvent: String, Codable, Sendable {
    case validExistingCapabilityReused
    case alternativeRejected
    case noNewRelationship
    case nonProgressingLoop
    case contradictoryEvidence
    case insufficientEvidence
    case budgetExhausted
}
actor AController {
    private var state: AControllerState
    init(network: ANetwork, mode: Bool, score: Int?, seed: UInt64, policy: APolicy = APolicy()) throws {
        guard !network.identity.isEmpty, network.generation >= 0,
              let width = network.relationships.first?.width, width > 0,
              network.relationships.allSatisfy({ $0.width == width }),
              Set(network.relationships.map(\.id)).count == network.relationships.count,
              score == nil || (0...10000).contains(score!) else { throw AControllerError.invalid }
        state = AControllerState(format: "PHS-V0.1-Adaptive-1", network: network, revision: network.generation,
                                 developmentMode: mode, justifiedScore: score, policy: policy,
                                 random: ARandom(state: seed), failuresByContext: [:],
                                 explorationDraws: 0, explored: 0)
    }
    private init(_ restored: AControllerState) { state = restored }
    func capture() -> AControllerState { state }
    func rate(context: String) -> Int? {
        state.policy.rate(mode: state.developmentMode, scoreBasisPoints: state.justifiedScore,
                          failures: state.failuresByContext[context] ?? 0)
    }
    func opportunity(context: String) -> Bool {
        guard state.developmentMode, let r = rate(context: context), r > 0 else { return false }
        state.explorationDraws += 1
        let explore = state.random.basisPointDraw() < r
        if explore { state.explored += 1 }
        return explore
    }
    func record(_ event: ADevelopmentEvent, context: String, baseGeneration: Int,
                completedDevelopmentAttempt: Bool) throws {
        guard baseGeneration == state.network.generation else { throw AControllerError.stale }
        guard state.developmentMode, completedDevelopmentAttempt else { return }
        switch event {
        case .alternativeRejected, .noNewRelationship, .nonProgressingLoop, .budgetExhausted:
            guard state.failuresByContext[context, default: 0] < Int.max else { throw AControllerError.invalid }
            state.failuresByContext[context, default: 0] += 1
        case .validExistingCapabilityReused, .contradictoryEvidence, .insufficientEvidence:
            break
        }
    }
    func admit(_ relation: ARelationship, context: String, baseGeneration: Int,
               baseRevision: Int, newScore: Int?, independentRows: [AProofRow]) throws -> Bool {
        guard state.developmentMode, baseGeneration == state.network.generation,
              baseRevision == state.revision else { throw AControllerError.stale }
        guard !relation.id.isEmpty, !state.network.relationships.contains(where: { $0.id == relation.id }),
              relation.width == state.network.relationships.first?.width,
              !independentRows.isEmpty, newScore == nil || (0...10000).contains(newScore!) else { return false }
        for row in independentRows {
            let input = AInput(cells: row.cells, representationHint: "verification-only")
            let (_, result) = aFirstStage(relation, input: input, prior: row.prior, trusted: row.expected)
            if result.outcome != .verified { return false }
        }
        // Local registration of a supplied verified relationship. This is not
        // discovery of an owner-defined Δ_PHS or automatic operator invention.
        state.network.relationships.append(relation)
        state.network.generation += 1; state.revision += 1
        state.justifiedScore = newScore
        state.failuresByContext = [context: 0]
        return true
    }
    func snapshot() throws -> Data {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let payload = try encoder.encode(state)
        var data = Data("PHSA".utf8)
        var length = UInt64(payload.count).bigEndian
        withUnsafeBytes(of: &length) { data.append(contentsOf: $0) }
        data.append(payload); data.append(contentsOf: SHA256.hash(data: payload))
        return data
    }
    static func restore(_ data: Data) throws -> AController {
        guard data.count >= 44, String(data: data.prefix(4), encoding: .utf8) == "PHSA" else { throw AControllerError.invalid }
        var count: UInt64 = 0
        for byte in data[4..<12] { count = (count << 8) | UInt64(byte) }
        guard count <= UInt64(data.count - 44), data.count - 44 == Int(count) else { throw AControllerError.invalid }
        let payload = Data(data[12..<(12 + Int(count))])
        guard Data(SHA256.hash(data: payload)) == Data(data[(12 + Int(count))...]) else { throw AControllerError.checksum }
        let decoded = try JSONDecoder().decode(AControllerState.self, from: payload)
        guard decoded.format == "PHS-V0.1-Adaptive-1", !decoded.network.identity.isEmpty,
              decoded.network.generation >= 0, decoded.revision >= decoded.network.generation,
              let width = decoded.network.relationships.first?.width, width > 0,
              decoded.network.relationships.allSatisfy({ $0.width == width }),
              Set(decoded.network.relationships.map(\.id)).count == decoded.network.relationships.count,
              decoded.policy.alphaBasisPoints >= 0, (2000...10000).contains(decoded.policy.maximumBasisPoints),
              decoded.justifiedScore == nil || (0...10000).contains(decoded.justifiedScore!),
              decoded.failuresByContext.values.allSatisfy({ $0 >= 0 }),
              decoded.explorationDraws >= decoded.explored, decoded.explored >= 0 else { throw AControllerError.invalid }
        return AController(decoded)
    }
}
