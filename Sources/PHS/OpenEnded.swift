import CryptoKit
import Foundation

// Isolated V0.1 experiment. The caller owns episode labels and sealed answers;
// this learner receives only observable inputs and demonstrated output bits.
struct AnonymousDemo: Codable, Hashable {
    let input: FunctionalObservation
    let output: UInt8
}
struct AcquiredRelation: Codable {
    let episode: String
    let context: String?
    let route: FunctionalRoute
    let trainCorrect: Int
    let validationCorrect: Int
    let thirdCorrect: Int?
}
struct OpenCandidate: Codable {
    let route: FunctionalRoute
    let origin: String
    let fingerprint: String
}
struct OpenEvent: Codable {
    let kind: String
    let route: String
    let episode: String
}
struct OpenState: Codable {
    let format: String
    let semantics: [DirectionalOperatorDefinition]
    var tokenizer: TokenizerPersistentState
    var temporalRoutes: [Route]
    var relations: [AcquiredRelation]
    var candidates: [OpenCandidate]
    var train: [String: [AnonymousDemo]]
    var validation: [String: [AnonymousDemo]]
    var third: [String: [AnonymousDemo]]
    var events: [OpenEvent]
    var generation: Int
}
final class OpenEndedLearner {
    private(set) var state: OpenState
    private var tokenizer: Tokenizer
    private(set) var candidateEvaluations = 0
    private(set) var primitiveOperations = 0
    private let maxGenerated = 64

    init() {
        tokenizer = Tokenizer()
        state = OpenState(format: "PHS-V0.1-Open-1", semantics: experimentalGridOperators,
                          tokenizer: tokenizer.persistentState, temporalRoutes: [], relations: [],
                          candidates: [], train: [:], validation: [:], third: [:], events: [], generation: 0)
    }
    private init(_ state: OpenState, tokenizer: Tokenizer) { self.state = state; self.tokenizer = tokenizer }
    private func signature() throws -> String {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let bytes = try encoder.encode(state.semantics)
        return SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
    }
    private func execute(_ route: FunctionalRoute, _ input: FunctionalObservation, count: Bool) -> UInt8? {
        guard input.valid else { return nil }
        var grid = PHSBitGrid(cells: input.cells, width: input.width, start: input.start)
        for op in route.symbols {
            if count { primitiveOperations += 1 }
            guard grid.step(op) else { return nil }
        }
        return grid.output
    }
    private func correct(_ route: FunctionalRoute, _ rows: [AnonymousDemo]) -> Int {
        rows.reduce(0) { $0 + (execute(route, $1.input, count: true) == $1.output ? 1 : 0) }
    }
    private func fixedRoutes() -> [FunctionalRoute] {
        prefixPlan(depth: 3).map { FunctionalRoute(symbols: $0.route) }
    }
    private func propose() throws -> [FunctionalRoute] {
        let components = state.relations.map(\.route)
        var seen = Set(fixedRoutes().map(\.identity))
        var result: [FunctionalRoute] = []
        // Reproduce and concatenate acquired structures, then permit one more generation.
        // No desired final route or target coordinate enters this construction.
        var frontier = components
        for _ in 0..<2 {
            var next: [FunctionalRoute] = []
            for a in frontier {
                for b in components {
                    let route = FunctionalRoute(symbols: a.symbols + b.symbols)
                    guard route.symbols.count <= 9, seen.insert(route.identity).inserted else { continue }
                    result.append(route); next.append(route)
                    if result.count >= maxGenerated { return result }
                }
            }
            frontier = next
        }
        return result
    }
    private func admit(_ route: FunctionalRoute, origin: String, episode: String) throws {
        guard state.candidates.count < maxGenerated,
              !state.candidates.contains(where: { $0.route.identity == route.identity }) else { return }
        state.candidates.append(OpenCandidate(route: route, origin: origin, fingerprint: try signature()))
        state.events.append(OpenEvent(kind: "candidate_construction", route: route.identity, episode: episode))
    }
    func acquire(episode: String, context: String?, train: [AnonymousDemo],
                 validation: [AnonymousDemo], third: [AnonymousDemo]) throws -> AcquiredRelation? {
        guard !episode.isEmpty, state.train[episode] == nil, !train.isEmpty, !validation.isEmpty, !third.isEmpty,
              (train + validation + third).allSatisfy({ $0.input.valid && $0.output <= 1 }),
              Set(train.map(\.input)).isDisjoint(with: Set(validation.map(\.input))),
              Set(train.map(\.input)).isDisjoint(with: Set(third.map(\.input))),
              Set(validation.map(\.input)).isDisjoint(with: Set(third.map(\.input))) else { throw MemoryError.invalid }
        for row in train {
            guard let ids = tokenizer.encodeChecked((context ?? "") + "|" + row.input.encodedInput, learn: true) else {
                throw MemoryError.invalid
            }
            var routes: [Route] = []
            for id in ids {
                guard let route = tokenizer.routeKeyChecked(id) else { throw MemoryError.invalid }
                routes.append(route)
            }
            state.temporalRoutes = routes
        }
        state.tokenizer = tokenizer.persistentState
        state.train[episode] = train; state.validation[episode] = validation; state.third[episode] = third
        let generated = try propose()
        for route in generated { try admit(route, origin: "acquired_composition", episode: episode) }
        let pool = fixedRoutes() + state.candidates.map(\.route)
        var scores: [String: Score] = [:]
        var counts: [String: (Int, Int, Int?)] = [:]
        for route in pool {
            let t = correct(route, train), v = correct(route, validation)
            candidateEvaluations += train.count + validation.count
            let ts = Score(Int64(t * 100), Int64(train.count))
            let vs = Score(Int64(v * 100), Int64(validation.count))
            let useThird = (ts - vs).magnitude > thirdValidationThreshold
            let h = useThird ? correct(route, third) : nil
            if useThird { candidateEvaluations += third.count }
            let score = h.map { (ts + vs + Score(Int64($0 * 100), Int64(third.count))) / 3 } ?? (ts + vs) / 2
            scores[route.identity] = score; counts[route.identity] = (t, v, h)
        }
        let choice = select(scores)
        guard let winner = pool.first(where: { $0.identity == choice.winner }),
              let hits = counts[choice.winner] else { throw MemoryError.invalid }
        // An ambiguous demonstration set must not be promoted as a discovered law.
        let equivalent = pool.filter { route in
            guard route.identity != winner.identity else { return false }
            candidateEvaluations += train.count + validation.count
            return correct(route, train + validation) == train.count + validation.count
        }
        // One-hot probes expose different final-cell functions without evaluator labels.
        // Ties with distinct behavior mean the demonstrations do not identify a law.
        let shape = train[0].input
        let probes = (0..<shape.cells.count).map { index -> FunctionalObservation in
            var cells = [UInt8](repeating: 0, count: shape.cells.count); cells[index] = 1
            return FunctionalObservation(cells: cells, width: shape.width, start: shape.start)
        }
        if equivalent.contains(where: { other in
            probes.contains { execute(other, $0, count: true) != execute(winner, $0, count: true) }
        }) { return nil }
        // A route is admitted only when it generalizes on development validation.
        guard hits.0 == train.count, hits.1 == validation.count else { return nil }
        let relation = AcquiredRelation(episode: episode, context: context, route: winner,
                                        trainCorrect: hits.0, validationCorrect: hits.1, thirdCorrect: hits.2)
        state.relations.append(relation)
        state.events.append(OpenEvent(kind: "route_activation", route: winner.identity, episode: episode))
        if state.candidates.contains(where: { $0.route.identity == winner.identity }) {
            state.events.append(OpenEvent(kind: "combination_activation", route: winner.identity, episode: episode))
        }
        if !equivalent.isEmpty { state.events.append(OpenEvent(kind: "behavioral_equivalence_observed", route: winner.identity, episode: episode)) }
        return relation
    }
    func infer(_ input: FunctionalObservation, episode: String? = nil, context: String? = nil) -> UInt8? {
        guard input.valid else { return nil }
        let matches: [AcquiredRelation]
        if let episode { matches = state.relations.filter { $0.episode == episode } }
        else if let context { matches = state.relations.filter { $0.context == context } }
        else { matches = state.relations }
        guard !matches.isEmpty else { return nil }
        let routes = Set(matches.map { $0.route.identity })
        guard routes.count == 1 else { return nil }
        var frozen = tokenizer
        let representation = (matches[0].context ?? "") + "|" + input.encodedInput
        let ids = frozen.encode(representation, learn: false)
        guard frozen.decode(ids.map { frozen.routeKey($0) }.compactMap { frozen.resolve($0) }) == representation else { return nil }
        return execute(matches[0].route, input, count: false)
    }
    func snapshot() throws -> Data {
        guard state.candidates.count <= maxGenerated,
              state.candidates.allSatisfy({ $0.fingerprint == (try? signature()) }) else { throw MemoryError.invalid }
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let payload = try encoder.encode(state)
        var data = Data([0x50, 0x48, 0x53, 0x58]) // PHSX, experimental and separate from PHSC.
        appendEngineInteger(UInt16(1), to: &data)
        appendEngineInteger(UInt64(payload.count), to: &data)
        data.append(payload); data.append(contentsOf: SHA256.hash(data: payload))
        return data
    }
    static func restore(_ data: Data) throws -> OpenEndedLearner {
        guard data.count >= 46, Array(data.prefix(4)) == [0x50, 0x48, 0x53, 0x58] else { throw MemoryError.malformed }
        let version = data[4..<6].reduce(UInt16(0)) { ($0 << 8) | UInt16($1) }
        let length = data[6..<14].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        guard version == 1, let count = Int(exactly: length), count == data.count - 46 else { throw MemoryError.malformed }
        let payload = Data(data[14..<(14 + count)])
        guard Data(SHA256.hash(data: payload)) == Data(data[(14 + count)..<data.count]) else { throw MemoryError.checksum }
        let decoded = try JSONDecoder().decode(OpenState.self, from: payload)
        guard decoded.format == "PHS-V0.1-Open-1", decoded.relations.allSatisfy({ decoded.train[$0.episode] != nil }),
              Set(decoded.relations.map(\.episode)).count == decoded.relations.count,
              Set(decoded.candidates.map { $0.route.identity }).count == decoded.candidates.count else { throw MemoryError.invalid }
        let token = try Tokenizer(restoring: decoded.tokenizer)
        let restored = OpenEndedLearner(decoded, tokenizer: token)
        _ = try restored.snapshot()
        return restored
    }
}
