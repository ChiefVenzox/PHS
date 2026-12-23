import CryptoKit
import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

// Isolated V0.1 conversational research. Grammar rules below are explicit
// finite parsers; they are not a learned language model or original Delta_PHS.
enum CVError: Error { case invalid, exhausted, checksum }
struct CVFact: Codable, Equatable, Sendable {
    let subject: String
    let predicate: String
    let object: String
    let origin: String
    let generation: Int
    var active: Bool
}
struct CVResult: Codable, Equatable, Sendable {
    let domain: String
    let text: String
}
struct CVReference: Codable, Equatable, Sendable {
    let id: UInt32
    let area: UInt8
    let computation: UInt64
    let result: CVResult
}
struct CVArena: Codable, Sendable {
    var next: UInt64 = 1
    var limit: UInt64 = UInt64(UInt32.max)
    var entries: [UInt32: CVReference] = [:]
    mutating func store(_ result: CVResult, area: UInt8, computation: UInt64) throws -> UInt32 {
        guard (1...3).contains(area), next <= limit, next <= UInt64(UInt32.max),
              let id = UInt32(exactly: next), entries[id] == nil else { throw CVError.exhausted }
        entries[id] = CVReference(id: id, area: area, computation: computation, result: result)
        next += 1
        return id
    }
    func resolve(_ id: UInt32, area: UInt8) -> CVReference? {
        guard let found = entries[id], found.area == area else { return nil }
        return found
    }
    func valid() -> Bool {
        next >= 1 && limit >= 1 && limit <= UInt64(UInt32.max) &&
        entries.allSatisfy { key, value in key == value.id && UInt64(key) < next &&
            (1...3).contains(value.area) && value.computation > 0 }
    }
}
struct CVConsensus: Sendable {
    let packed: UInt64?
    let first: UInt32?
    let second: UInt32?
    let third: UInt32?
    let value: CVResult?
    let areaCount: Int
}
func cvPack(_ first: UInt32, _ second: UInt32) -> UInt64 {
    (UInt64(first) << 32) | UInt64(second)
}
func cvResolvePair(_ packed: UInt64, in arena: CVArena) -> (CVReference, CVReference)? {
    guard let a = arena.resolve(UInt32(packed >> 32), area: 1),
          let b = arena.resolve(UInt32(truncatingIfNeeded: packed), area: 2),
          a.id != b.id, b.computation == a.computation + 1 else { return nil }
    return (a, b)
}
struct CVQuery: Sendable {
    let start: String
    let path: [String]
    let inverse: Bool
}
enum CVLanguage: String, Codable, Sendable { case en, tr, structured }
struct CVParsedQuery: Sendable { let query: CVQuery; let language: CVLanguage }
private struct CVPairKey: Hashable { let first: String; let second: String }

private func cvTrim(_ text: String) -> String {
    text.trimmingCharacters(in: .whitespacesAndNewlines)
        .trimmingCharacters(in: CharacterSet(charactersIn: ".?!"))
        .trimmingCharacters(in: .whitespacesAndNewlines)
}
private func cvKey(_ text: String) -> String { cvTrim(text).folding(options: [.caseInsensitive], locale: Locale(identifier: "en_US_POSIX")) }
private func cvTurkishOwner(_ word: String) -> String? {
    let lower = word.lowercased()
    for suffix in ["'nın", "'nin", "'nun", "'nün", "'ın", "'in", "'un", "'ün"] {
        if lower.hasSuffix(suffix) { return String(word.dropLast(suffix.count)) }
    }
    return nil
}
private func cvTurkishPossessive(_ word: String) -> String? {
    let lower = word.lowercased()
    for suffix in ["sı", "si", "su", "sü"] {
        if lower.hasSuffix(suffix) { return String(word.dropLast(suffix.count)) }
    }
    return nil
}
func cvParseFact(_ input: String) -> (String, String, String)? {
    let text = cvTrim(input)
    let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
    if words.count == 4, words[0].hasSuffix("'s"), words[2].lowercased() == "is" {
        return (String(words[0].dropLast(2)), words[1], words[3])
    }
    if words.count == 3, let owner = cvTurkishOwner(words[0]),
       let property = cvTurkishPossessive(words[1]) {
        return (owner, property, words[2])
    }
    if words.count == 3, words[1].lowercased() == "owns" {
        return (words[0], "owns", words[2])
    }
    return nil
}
func cvParseQuestion(_ input: String, context: String?) -> CVParsedQuery? {
    let text = cvTrim(input)
    if text.hasPrefix("/ask ") {
        let parts = text.dropFirst(5).split(separator: "|", omittingEmptySubsequences: false).map { cvTrim(String($0)) }
        guard (2...5).contains(parts.count), parts.allSatisfy({ !$0.isEmpty }) else { return nil }
        return CVParsedQuery(query: CVQuery(start: parts[0], path: Array(parts.dropFirst()), inverse: false), language: .structured)
    }
    let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
    if text.lowercased().hasPrefix("tell me ") {
        let remainder = String(text.dropFirst(8))
        let chunks = remainder.components(separatedBy: "'s ")
        if (2...5).contains(chunks.count), chunks.allSatisfy({ !$0.isEmpty && !$0.contains(" ") }) {
            return CVParsedQuery(query: CVQuery(start: chunks[0], path: Array(chunks.dropFirst()), inverse: false), language: .en)
        }
    }
    if text.lowercased().hasPrefix("what is ") {
        let remainder = String(text.dropFirst(8))
        let chunks = remainder.components(separatedBy: "'s ")
        if (2...5).contains(chunks.count), chunks.allSatisfy({ !$0.isEmpty && !$0.contains(" ") }) {
            return CVParsedQuery(query: CVQuery(start: chunks[0], path: Array(chunks.dropFirst()), inverse: false), language: .en)
        }
        if words.count == 4, words[2].lowercased() == "its", let context {
            return CVParsedQuery(query: CVQuery(start: context, path: [words[3]], inverse: false), language: .en)
        }
    }
    if words.count == 3, words[0].lowercased() == "who", words[1].lowercased() == "owns" {
        return CVParsedQuery(query: CVQuery(start: words[2], path: ["owns"], inverse: true), language: .en)
    }
    if words.count == 3, let owner = cvTurkishOwner(words[0]),
       let property = cvTurkishPossessive(words[1]),
       ["ne", "nedir"].contains(words[2].lowercased()) {
        return CVParsedQuery(query: CVQuery(start: owner, path: [property], inverse: false), language: .tr)
    }
    return nil
}
struct CVState: Codable, Sendable {
    let format: String
    var identity: String
    var generation: Int
    var facts: [CVFact]
    var tokenizer: TokenizerPersistentState
    var context: String?
    var development: Bool
    var random: ARandom
    var failures: Int
    var draws: Int
    var arena: CVArena
    var computation: UInt64
    var verifiedCorrect: Int
    var verifiedTotal: Int
}
struct CVReply: Sendable {
    let text: String
    let status: String
    let packed: UInt64?
    let third: Bool
    let prediction: NVPrediction
}
struct CVProfile {
    let representationAndParsingMS: Double
    let relationshipResolutionMS: Double
    let independentVerificationMS: Double
    let predictionMS: Double
    let completeResponseMS: Double
    static let zero = CVProfile(representationAndParsingMS: 0, relationshipResolutionMS: 0,
                                independentVerificationMS: 0, predictionMS: 0, completeResponseMS: 0)
}
private func cvStageMS(_ start: ContinuousClock.Instant) -> Double {
    let d = start.duration(to: .now).components
    return Double(d.seconds) * 1000 + Double(d.attoseconds) / 1e15
}
private func cvStagePercent(_ basisPoints: Int) -> String {
    String(format: "%.2f", Double(basisPoints) / 100)
}
final class CVEngine {
    private(set) var state: CVState
    private var tokenizer: Tokenizer
    private(set) var lastProfile = CVProfile.zero
    private var forwardIndex: [CVPairKey: [Int]] = [:]
    private var inverseIndex: [CVPairKey: [Int]] = [:]
    private var objectIndex: [String: [Int]] = [:]
    private var activeFactCount: Int = 0
    private(set) var factRevision: UInt64 = 0
    private(set) var factResetRevision: UInt64 = 0
    init() {
        tokenizer = Tokenizer()
        state = CVState(format: "PHS-V0.1-Conversation-1", identity: "G-conversation-1",
                        generation: 0, facts: [], tokenizer: tokenizer.persistentState,
                        context: nil, development: false, random: ARandom(state: 1),
                        failures: 0, draws: 0, arena: CVArena(), computation: 0,
                        verifiedCorrect: 0, verifiedTotal: 0)
    }
    init(restoring data: Data) throws {
        guard data.count >= 40, Array(data.prefix(4)) == [80, 72, 67, 78] else { throw CVError.invalid }
        let length = data[4..<8].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        guard Int(length) == data.count - 40 else { throw CVError.invalid }
        let payload = Data(data[8..<(8 + Int(length))])
        guard Data(SHA256.hash(data: payload)) == Data(data.suffix(32)) else { throw CVError.checksum }
        let saved = try JSONDecoder().decode(CVState.self, from: payload)
        guard saved.format == "PHS-V0.1-Conversation-1", saved.identity == "G-conversation-1",
              saved.generation >= 0, saved.facts.count <= 100_000, saved.arena.valid(),
              saved.arena.entries.values.allSatisfy({ $0.computation <= saved.computation }),
              saved.verifiedTotal >= saved.verifiedCorrect, saved.verifiedCorrect >= 0,
              saved.failures >= 0, saved.draws >= 0 else { throw CVError.invalid }
        tokenizer = try Tokenizer(restoring: saved.tokenizer)
        state = saved
        rebuildIndexes()
    }
    func snapshot() throws -> Data {
        var saved = state; saved.tokenizer = tokenizer.persistentState
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let payload = try encoder.encode(saved)
        guard let length = UInt32(exactly: payload.count) else { throw CVError.exhausted }
        var out = Data([80, 72, 67, 78])
        appendEngineInteger(length, to: &out)
        out.append(payload); out.append(contentsOf: SHA256.hash(data: payload))
        return out
    }
    func setDevelopment(_ enabled: Bool) { state.development = enabled }
    func resetContext() { state.context = nil }
    func encode(_ text: String, learn: Bool) -> [UInt32] { tokenizer.encode(text, learn: learn) }
    func decode(_ ids: [UInt32]) -> String { tokenizer.decode(ids) }
    var tokenState: TokenizerPersistentState { tokenizer.persistentState }
    var facts: [CVFact] { state.facts }
    private func indexFact(at index: Int) {
        let fact = state.facts[index]
        guard fact.active else { return }
        let subjectKey = cvKey(fact.subject)
        let predicateKey = cvKey(fact.predicate)
        let objectKey = cvKey(fact.object)
        forwardIndex[CVPairKey(first: subjectKey, second: predicateKey), default: []].append(index)
        inverseIndex[CVPairKey(first: predicateKey, second: objectKey), default: []].append(index)
        objectIndex[objectKey, default: []].append(index)
        activeFactCount += 1
    }
    private func appendActiveFact(_ fact: CVFact) {
        let index = state.facts.count
        state.facts.append(fact)
        indexFact(at: index)
        factRevision &+= 1
    }
    private func deactivateForwardBucket(_ pairKey: CVPairKey) {
        guard let indices = forwardIndex.removeValue(forKey: pairKey), !indices.isEmpty else { return }
        var affectedInverse = Set<CVPairKey>()
        var affectedObjects = Set<String>()
        var deactivatedAny = false
        let deactivated = Set(indices)
        for index in indices where state.facts[index].active {
            state.facts[index].active = false
            activeFactCount -= 1
            deactivatedAny = true
            let objectKey = cvKey(state.facts[index].object)
            affectedInverse.insert(CVPairKey(first: pairKey.second, second: objectKey))
            affectedObjects.insert(objectKey)
        }
        if deactivatedAny {
            factRevision &+= 1
            factResetRevision &+= 1
        }
        for inverseKey in affectedInverse {
            if var bucket = inverseIndex[inverseKey] {
                bucket.removeAll { deactivated.contains($0) }
                if bucket.isEmpty { inverseIndex.removeValue(forKey: inverseKey) }
                else { inverseIndex[inverseKey] = bucket }
            }
        }
        for objectKey in affectedObjects {
            if var bucket = objectIndex[objectKey] {
                bucket.removeAll { deactivated.contains($0) }
                if bucket.isEmpty { objectIndex.removeValue(forKey: objectKey) }
                else { objectIndex[objectKey] = bucket }
            }
        }
    }
    private func rebuildIndexes() {
        forwardIndex.removeAll(keepingCapacity: true)
        inverseIndex.removeAll(keepingCapacity: true)
        objectIndex.removeAll(keepingCapacity: true)
        activeFactCount = 0
        for index in state.facts.indices where state.facts[index].active {
            indexFact(at: index)
        }
    }
    func learn(_ input: String, correction: Bool = false) -> CVReply {
        guard state.development else { return unresolved("development mode is off") }
        guard let (subject, predicate, object) = cvParseFact(input) else { return unresolved("unsupported statement grammar") }
        let key = cvKey(subject), relation = cvKey(predicate), objectKey = cvKey(object)
        let pairKey = CVPairKey(first: key, second: relation)
        var staged = tokenizer
        guard staged.encodeChecked(input, learn: true) != nil else {
            return unresolved("token allocation failed")
        }
        if correction {
            deactivateForwardBucket(pairKey)
        } else if let existing = forwardIndex[pairKey],
                  existing.contains(where: { cvKey(state.facts[$0].object) != objectKey }) {
            appendActiveFact(CVFact(subject: subject, predicate: predicate, object: object,
                                    origin: "user-contradiction", generation: state.generation, active: true))
            tokenizer = staged
            return CVReply(text: "unresolved: contradictory user observations", status: "contradictory",
                           packed: nil, third: false, prediction: prediction())
        }
        if !(forwardIndex[pairKey]?.contains(where: { cvKey(state.facts[$0].object) == objectKey }) ?? false) {
            state.generation += 1
            appendActiveFact(CVFact(subject: subject, predicate: predicate, object: object,
                                    origin: correction ? "user-correction" : "user-observation",
                                    generation: state.generation, active: true))
        }
        tokenizer = staged
        return CVReply(text: correction ? "recorded user correction" : "recorded user observation",
                       status: "reported", packed: nil, third: false, prediction: prediction())
    }
    func learnTyped(subject: String, predicate: String, object: String,
                    source: String, provenance: String, correction: Bool = false) -> CVReply {
        guard state.development else { return unresolved("development mode is off") }
        let subject = subject.trimmingCharacters(in: .whitespacesAndNewlines)
        let predicate = predicate.trimmingCharacters(in: .whitespacesAndNewlines)
        let object = object.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !subject.isEmpty, !predicate.isEmpty, !object.isEmpty,
              !subject.contains("|"), !predicate.contains("|"), !object.contains("|"),
              subject.count <= 256, predicate.count <= 128, object.count <= 256 else {
            return unresolved("invalid typed relationship")
        }
        let key = cvKey(subject), relation = cvKey(predicate), objectKey = cvKey(object)
        let pairKey = CVPairKey(first: key, second: relation)
        var staged = tokenizer
        guard staged.encodeChecked(source, learn: true) != nil else {
            return unresolved("token allocation failed")
        }
        if correction {
            deactivateForwardBucket(pairKey)
        } else if let existing = forwardIndex[pairKey],
                  existing.contains(where: { cvKey(state.facts[$0].object) != objectKey }) {
            return CVReply(text: "unresolved: contradictory user observations", status: "contradictory",
                           packed: nil, third: false, prediction: prediction())
        }
        if !(forwardIndex[pairKey]?.contains(where: { cvKey(state.facts[$0].object) == objectKey }) ?? false) {
            state.generation += 1
            appendActiveFact(CVFact(subject: subject, predicate: predicate, object: object,
                                    origin: provenance, generation: state.generation, active: true))
        }
        tokenizer = staged
        return CVReply(text: correction ? "recorded user correction" : "recorded user observation",
                       status: "reported", packed: nil, third: false, prediction: prediction())
    }
    func prediction() -> NVPrediction { .from(correct: state.verifiedCorrect, total: state.verifiedTotal) }
    func recordIndependentEvaluation(correct: Bool) {
        state.verifiedTotal += 1
        if correct { state.verifiedCorrect += 1 }
    }
    private func unresolved(_ reason: String) -> CVReply {
        CVReply(text: "unresolved: \(reason)", status: "unresolved", packed: nil,
                third: false, prediction: prediction())
    }
    private func evaluate(_ query: CVQuery, area: Int) -> CVResult? {
        var current = query.start
        if query.inverse {
            guard let predicate = query.path.first else { return nil }
            let key = CVPairKey(first: cvKey(predicate), second: cvKey(current))
            guard let indices = inverseIndex[key], let firstIndex = indices.first else { return nil }
            if indices.count > 1 {
                let expectedKey = cvKey(state.facts[firstIndex].subject)
                for index in indices.dropFirst() {
                    if cvKey(state.facts[index].subject) != expectedKey { return nil }
                }
            }
            let chosenIndex = area == 2 ? indices.last! : firstIndex
            return CVResult(domain: "text", text: state.facts[chosenIndex].subject)
        }
        var visited = Set<CVPairKey>()
        for predicate in query.path {
            let key = CVPairKey(first: cvKey(current), second: cvKey(predicate))
            guard visited.insert(key).inserted else { return nil }
            guard let indices = forwardIndex[key], let firstIndex = indices.first else { return nil }
            if indices.count > 1 {
                let expectedKey = cvKey(state.facts[firstIndex].object)
                for index in indices.dropFirst() {
                    if cvKey(state.facts[index].object) != expectedKey { return nil }
                }
            }
            let chosenIndex = area == 2 ? indices.last! : firstIndex
            current = state.facts[chosenIndex].object
        }
        return CVResult(domain: "text", text: current)
    }
    func ask(_ input: String, faultySecond: Bool = false,
             unavailableFirst: Bool = false) -> CVReply {
        let totalStart = ContinuousClock.now
        let parseStart = ContinuousClock.now
        let tokens = tokenizer.encode(input, learn: false)
        guard tokenizer.decode(tokens) == input else { return unresolved("text representation failed") }
        guard let parsed = cvParseQuestion(input, context: state.context) else { return unresolved("unsupported question grammar") }
        guard parsed.query.path.count <= 4 else { return unresolved("computation budget") }
        let parsingMS = cvStageMS(parseStart)
        let resolutionStart = ContinuousClock.now
        let computedFirst = evaluate(parsed.query, area: 1)
        let a = unavailableFirst ? nil : computedFirst
        let computedSecond = evaluate(parsed.query, area: 2)
        let b = faultySecond && computedSecond != nil ? CVResult(domain: "text", text: "test-fault") : computedSecond
        let resolutionMS = cvStageMS(resolutionStart)
        let verificationStart = ContinuousClock.now
        do {
            var arena = state.arena
            var computation = state.computation
            computation += 1
            let first = try arena.store(a ?? CVResult(domain: "unresolved", text: ""),
                                        area: 1, computation: computation)
            computation += 1
            let second = try arena.store(b ?? CVResult(domain: "unresolved", text: ""),
                                         area: 2, computation: computation)
            let packed = cvPack(first, second)
            guard let pair = cvResolvePair(packed, in: arena) else { return unresolved("reference resolution failed") }
            var thirdID: UInt32?
            var result: CVResult?
            if pair.0.result.domain != "unresolved" && pair.0.result == pair.1.result {
                result = pair.0.result
            }
            else if let c = evaluate(parsed.query, area: 3) {
                computation += 1
                thirdID = try arena.store(c, area: 3, computation: computation)
                if c.domain != "unresolved" && (c == pair.0.result || c == pair.1.result) { result = c }
            }
            guard let result else { return unresolved("unknown, conflicting, looping, or disagreeing relationship") }
            state.arena = arena
            state.computation = computation
            state.context = result.text
            let origin = (objectIndex[cvKey(result.text)] ?? [])
                .map { state.facts[$0].origin }.sorted().first ?? "user-observation"
            let verificationMS = cvStageMS(verificationStart)
            let predictionStart = ContinuousClock.now
            let estimate = prediction()
            let predictionMS = cvStageMS(predictionStart)
            lastProfile = CVProfile(representationAndParsingMS: parsingMS,
                                    relationshipResolutionMS: resolutionMS,
                                    independentVerificationMS: verificationMS,
                                    predictionMS: predictionMS,
                                    completeResponseMS: cvStageMS(totalStart))
            return CVReply(text: result.text, status: "reported-from-\(origin)", packed: packed,
                           third: thirdID != nil, prediction: estimate)
        } catch { return unresolved("reference address exhausted") }
    }
    func handle(_ line: String, rawTelemetryDefault: Bool = false) throws -> (CVReply, Bool) {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("/") {
            switch PHSCommandRegistry.parse(trimmed) {
            case .error(let message):
                return (unresolved(message), false)
            case .command(let id, let arg):
                switch id {
                case .exit:
                    guard arg.isEmpty else {
                        return (unresolved("/exit takes no arguments (type /help exit for details)."), false)
                    }
                    return (CVReply(text: "session ended", status: "exit", packed: nil, third: false, prediction: prediction()), true)
                case .help:
                    if arg.isEmpty {
                        return (CVReply(text: PHSCommandRegistry.renderHelp(includeStructural: false),
                                        status: "help", packed: nil, third: false, prediction: prediction()), false)
                    }
                    guard let spec = PHSCommandRegistry.find(arg, includeStructural: false) else {
                        return (unresolved("unknown command '\(arg)'. Type /help to see available commands."), false)
                    }
                    return (CVReply(text: PHSCommandRegistry.renderCommandHelp(spec),
                                    status: "help", packed: nil, third: false, prediction: prediction()), false)
                case .development:
                    let mode = arg.lowercased()
                    guard mode == "on" || mode == "off" else {
                        return (unresolved("missing or invalid argument for /development. Usage: /development on|off (type /help development for details)."), false)
                    }
                    state.development = mode == "on"
                    return (CVReply(text: "development \(state.development ? "on" : "off")", status: "control", packed: nil, third: false, prediction: prediction()), false)
                case .contextReset:
                    guard arg.isEmpty else {
                        return (unresolved("/reset-context takes no arguments (type /help context reset for details)."), false)
                    }
                    resetContext()
                    return (CVReply(text: "context reset", status: "control", packed: nil, third: false, prediction: prediction()), false)
                case .status:
                    guard let parsed = PHSCommandRegistry.extractRawFlag(arg, allowRemaining: false) else {
                        return (unresolved("invalid arguments for /status. Usage: /status [--raw] (type /help status for details)."), false)
                    }
                    let estimate = prediction()
                    let interval = estimate.basisPoints.map { point in
                        "\(cvStagePercent(point))% [\(cvStagePercent(estimate.lower ?? 0)),\(cvStagePercent(estimate.upper ?? 10000))] support=\(estimate.supportCount)"
                    } ?? "unknown"
                    let useRaw = parsed.raw || rawTelemetryDefault
                    let text = useRaw ?
                        "G=\(state.identity) fact-revision=\(state.generation) active-facts=\(activeFactCount) references=\(state.arena.entries.count) development=\(state.development) predicted-success=\(interval)" :
                        PHSCommandRegistry.formatConversationalStatusSummary(
                            identity: state.identity,
                            development: state.development,
                            activeFacts: activeFactCount,
                            factRevision: state.generation,
                            references: state.arena.entries.count,
                            predictedSuccess: interval
                        )
                    return (CVReply(text: text, status: "status", packed: nil, third: false, prediction: estimate), false)
                case .learn:
                    guard !arg.isEmpty else {
                        return (unresolved("missing statement for /learn. Usage: /learn <statement> (type /help learn for details)."), false)
                    }
                    return (learn(arg), false)
                case .feedback:
                    guard !arg.isEmpty else {
                        return (unresolved("missing statement for /feedback. Usage: /feedback <statement> (type /help feedback for details)."), false)
                    }
                    return (learn(arg, correction: true), false)
                case .ask:
                    guard !arg.isEmpty else {
                        return (unresolved("missing query for /ask. Usage: /ask <entity>|<relation>[|<relation>...] (type /help ask for details)."), false)
                    }
                    let segments = arg.split(separator: "|", omittingEmptySubsequences: false)
                        .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                    guard (2...5).contains(segments.count), segments.allSatisfy({ !$0.isEmpty }) else {
                        return (unresolved("invalid /ask syntax. Usage: /ask <entity>|<relation>[|<relation>...] (type /help ask for details)."), false)
                    }
                    return (ask("/ask \(arg)"), false)
                case .save:
                    guard !arg.isEmpty else {
                        return (unresolved("missing file path for /save. Usage: /save <file> (type /help save for details)."), false)
                    }
                    try snapshot().write(to: URL(fileURLWithPath: arg), options: .atomic)
                    return (CVReply(text: "state saved", status: "saved", packed: nil, third: false, prediction: prediction()), false)
                case .load:
                    guard !arg.isEmpty else {
                        return (unresolved("missing file path for /load. Usage: /load <file> (type /help load for details)."), false)
                    }
                    let restored = try CVEngine(restoring: Data(contentsOf: URL(fileURLWithPath: arg)))
                    state = restored.state; tokenizer = restored.tokenizer
                    rebuildIndexes()
                    factRevision &+= 1
                    factResetRevision &+= 1
                    return (CVReply(text: "state loaded", status: "loaded", packed: nil, third: false, prediction: prediction()), false)
                case .continuous, .learning, .teach, .induce, .observe, .trace:
                    let spec = PHSCommandRegistry.spec(for: id)
                    return (unresolved("command '\(spec.name)' is only available in structural chat mode. Type /help to see available commands."), false)
                }
            }
        }
        return (ask(trimmed), false)
    }
}
func conversationalCLI() {
    let engine = CVEngine()
    let interactive = isatty(STDIN_FILENO) != 0
    if interactive {
        print("PHS V0.1 experimental text interface.")
        print("Try: /development on, then /learn Ada's pet is Luna., then What is Ada's pet?")
        print("Type /help for commands or /exit to quit.")
    } else {
        print("PHS V0.1 experimental text interface. /help for commands; responses are reported or unresolved, not independently established truth.")
    }
    while true {
        if interactive {
            FileHandle.standardOutput.write(Data(" >  ".utf8))
        }
        guard let line = readLine() else { break }
        do {
            let (reply, done) = try engine.handle(line)
            print("PHS [\(reply.status)]: \(reply.text)")
            if done { break }
        } catch { print("PHS [unresolved]: state operation failed (\(error))") }
    }
}
