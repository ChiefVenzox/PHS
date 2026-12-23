import CryptoKit
import Foundation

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

private let cvTurkishLocale = Locale(identifier: "tr_TR")
private let cvAsciiLocale = Locale(identifier: "en_US_POSIX")
private let cvTurkishVowels: Set<Character> = ["a", "e", "ı", "i", "o", "ö", "u", "ü"]

private func cvTrim(_ text: String) -> String {
    text.trimmingCharacters(in: .whitespacesAndNewlines)
        .trimmingCharacters(in: CharacterSet(charactersIn: ".?!"))
        .trimmingCharacters(in: .whitespacesAndNewlines)
}
func cvTurkishLowercased(_ text: String) -> String {
    text.precomposedStringWithCanonicalMapping.lowercased(with: cvTurkishLocale)
}
func cvAsciiLowercased(_ text: String) -> String {
    text.precomposedStringWithCanonicalMapping.lowercased(with: cvAsciiLocale)
}
func cvNormalizeKey(_ text: String) -> String {
    cvTurkishLowercased(cvTrim(text))
}
private func cvKey(_ text: String) -> String { cvNormalizeKey(text) }

private func cvTurkishOwner(_ word: String) -> String? {
    let normalized = word.precomposedStringWithCanonicalMapping
    let lower = normalized.lowercased(with: cvTurkishLocale)
    for suffix in ["'nın", "'nin", "'nun", "'nün", "'ın", "'in", "'un", "'ün",
                   "’nın", "’nin", "’nun", "’nün", "’ın", "’in", "’un", "’ün"] {
        if lower.hasSuffix(suffix), normalized.count > suffix.count {
            return String(normalized.dropLast(suffix.count))
        }
    }
    return nil
}
private func cvTurkishDative(_ word: String) -> String? {
    let normalized = word.precomposedStringWithCanonicalMapping
    let lower = normalized.lowercased(with: cvTurkishLocale)
    for suffix in ["'ya", "'ye", "'a", "'e", "’ya", "’ye", "’a", "’e"] {
        if lower.hasSuffix(suffix), normalized.count > suffix.count {
            return String(normalized.dropLast(suffix.count))
        }
    }
    return nil
}
private func cvTurkishSofteningCandidates(_ stem: String) -> [String] {
    let normalized = cvNormalizeKey(stem)
    var candidates = [normalized]
    guard let last = normalized.last else { return candidates }
    let prefix = String(normalized.dropLast())
    switch last {
    case "ğ":
        candidates.append(prefix + "k")
    case "b":
        candidates.append(prefix + "p")
    case "c":
        candidates.append(prefix + "ç")
    case "d":
        candidates.append(prefix + "t")
    case "g" where prefix.hasSuffix("n"):
        candidates.append(prefix + "k")
    default:
        break
    }
    return candidates
}
private func cvTurkishPossessive(_ word: String, knownPredicates: Set<String> = []) -> String? {
    let normalized = word.precomposedStringWithCanonicalMapping
    let lower = normalized.lowercased(with: cvTurkishLocale)
    var rawStem: String? = nil
    for suffix in ["sı", "si", "su", "sü"] {
        if lower.hasSuffix(suffix), normalized.count >= suffix.count + 2 {
            let candidate = String(normalized.dropLast(suffix.count))
            if let lastChar = cvTurkishLowercased(candidate).last, cvTurkishVowels.contains(lastChar) {
                rawStem = candidate
                break
            }
        }
    }
    if rawStem == nil {
        for suffix in ["ı", "i", "u", "ü"] {
            if lower.hasSuffix(suffix), normalized.count >= suffix.count + 2 {
                rawStem = String(normalized.dropLast(suffix.count))
                break
            }
        }
    }
    guard let stem = rawStem else { return nil }
    let rawKey = cvNormalizeKey(stem)
    if knownPredicates.contains(rawKey) { return stem }
    let candidates = cvTurkishSofteningCandidates(stem)
    for hardened in candidates.dropFirst() {
        if knownPredicates.contains(hardened) { return hardened }
    }
    if rawKey.hasSuffix("ğ"), let hardened = candidates.dropFirst().first {
        return hardened
    }
    return stem
}
private func cvTurkishChainPossessive(_ word: String, knownPredicates: Set<String> = []) -> String? {
    let normalized = word.precomposedStringWithCanonicalMapping
    let lower = normalized.lowercased(with: cvTurkishLocale)
    for suffix in ["'nın", "'nin", "'nun", "'nün", "’nın", "’nin", "’nun", "’nün",
                   "nın", "nin", "nun", "nün"] {
        if lower.hasSuffix(suffix), normalized.count > suffix.count {
            let base = String(normalized.dropLast(suffix.count))
            if let property = cvTurkishPossessive(base, knownPredicates: knownPredicates) {
                return property
            }
        }
    }
    return nil
}
func cvParseFact(_ input: String, knownPredicates: Set<String> = []) -> (String, String, String)? {
    let text = cvTrim(input)
    let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
    if words.count == 4, words[0].hasSuffix("'s"), cvAsciiLowercased(words[2]) == "is" {
        return (String(words[0].dropLast(2)), words[1], words[3])
    }
    if words.count == 3, cvAsciiLowercased(words[1]) == "owns" {
        return (words[0], "owns", words[2])
    }
    if words.count == 3, let object = cvTurkishDative(words[1]),
       ["sahip", "sahiptir"].contains(cvTurkishLowercased(words[2])) {
        return (words[0], "owns", object)
    }
    if words.count == 3, let object = cvTurkishOwner(words[1]),
       ["sahibi", "sahibidir"].contains(cvTurkishLowercased(words[2])) {
        return (words[0], "owns", object)
    }
    if words.count == 3, let object = cvTurkishOwner(words[0]),
       cvTurkishLowercased(words[1]) == "sahibi" {
        return (words[2], "owns", object)
    }
    if words.count == 3, let owner = cvTurkishOwner(words[0]),
       let property = cvTurkishPossessive(words[1], knownPredicates: knownPredicates) {
        return (owner, property, words[2])
    }
    return nil
}
func cvParseQuestion(_ input: String, context: String?, knownPredicates: Set<String> = []) -> CVParsedQuery? {
    let text = cvTrim(input)
    if text.hasPrefix("/ask ") {
        let parts = text.dropFirst(5).split(separator: "|", omittingEmptySubsequences: false).map { cvTrim(String($0)) }
        guard (2...5).contains(parts.count), parts.allSatisfy({ !$0.isEmpty }) else { return nil }
        return CVParsedQuery(query: CVQuery(start: parts[0], path: Array(parts.dropFirst()), inverse: false), language: .structured)
    }
    let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
    let asciiText = cvAsciiLowercased(text)
    if asciiText.hasPrefix("tell me ") {
        let remainder = String(text.precomposedStringWithCanonicalMapping.dropFirst(8))
        let chunks = remainder.components(separatedBy: "'s ")
        if (2...5).contains(chunks.count), chunks.allSatisfy({ !$0.isEmpty && !$0.contains(" ") }) {
            return CVParsedQuery(query: CVQuery(start: chunks[0], path: Array(chunks.dropFirst()), inverse: false), language: .en)
        }
    }
    if asciiText.hasPrefix("what is ") {
        let remainder = String(text.precomposedStringWithCanonicalMapping.dropFirst(8))
        let chunks = remainder.components(separatedBy: "'s ")
        if (2...5).contains(chunks.count), chunks.allSatisfy({ !$0.isEmpty && !$0.contains(" ") }) {
            return CVParsedQuery(query: CVQuery(start: chunks[0], path: Array(chunks.dropFirst()), inverse: false), language: .en)
        }
        if words.count == 4, cvAsciiLowercased(words[2]) == "its", let context {
            return CVParsedQuery(query: CVQuery(start: context, path: [words[3]], inverse: false), language: .en)
        }
    }
    if words.count == 3, cvAsciiLowercased(words[0]) == "who", cvAsciiLowercased(words[1]) == "owns" {
        return CVParsedQuery(query: CVQuery(start: words[2], path: ["owns"], inverse: true), language: .en)
    }
    if words.count == 3, let object = cvTurkishOwner(words[0]),
       cvTurkishLowercased(words[1]) == "sahibi",
       ["kim", "kimdir"].contains(cvTurkishLowercased(words[2])) {
        return CVParsedQuery(query: CVQuery(start: object, path: ["owns"], inverse: true), language: .tr)
    }
    if words.count == 3, let object = cvTurkishDative(words[0]),
       cvTurkishLowercased(words[1]) == "kim",
       ["sahip", "sahiptir"].contains(cvTurkishLowercased(words[2])) {
        return CVParsedQuery(query: CVQuery(start: object, path: ["owns"], inverse: true), language: .tr)
    }
    if words.count == 3, cvTurkishLowercased(words[0]) == "kim",
       let object = cvTurkishDative(words[1]),
       ["sahip", "sahiptir"].contains(cvTurkishLowercased(words[2])) {
        return CVParsedQuery(query: CVQuery(start: object, path: ["owns"], inverse: true), language: .tr)
    }
    if words.count == 3, cvTurkishLowercased(words[0]) == "kim",
       let object = cvTurkishOwner(words[1]),
       ["sahibi", "sahibidir"].contains(cvTurkishLowercased(words[2])) {
        return CVParsedQuery(query: CVQuery(start: object, path: ["owns"], inverse: true), language: .tr)
    }
    if (3...6).contains(words.count),
       let lastWord = words.last,
       ["ne", "nedir", "kim", "kimdir"].contains(cvTurkishLowercased(lastWord)) {
        let body = Array(words.dropLast())
        let start: String?
        if let owner = cvTurkishOwner(body[0]) {
            start = owner
        } else if cvTurkishLowercased(body[0]) == "onun" {
            start = context
        } else {
            start = nil
        }
        if let start {
            var path: [String] = []
            var valid = true
            for middle in body.dropFirst().dropLast() {
                guard let hop = cvTurkishChainPossessive(middle, knownPredicates: knownPredicates) else {
                    valid = false
                    break
                }
                path.append(hop)
            }
            if valid, let finalWord = body.last,
               let finalHop = cvTurkishPossessive(finalWord, knownPredicates: knownPredicates) {
                path.append(finalHop)
                return CVParsedQuery(query: CVQuery(start: start, path: path, inverse: false), language: .tr)
            }
        }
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
    private var knownPredicates: Set<String> {
        Set(state.facts.filter(\.active).map { cvKey($0.predicate) })
    }
    func learn(_ input: String, correction: Bool = false) -> CVReply {
        guard state.development else { return unresolved("development mode is off") }
        guard let (subject, predicate, object) = cvParseFact(input, knownPredicates: knownPredicates) else { return unresolved("unsupported statement grammar") }
        let key = cvKey(subject), relation = cvKey(predicate)
        var staged = tokenizer
        guard staged.encodeChecked(input, learn: true) != nil else {
            return unresolved("token allocation failed")
        }
        if correction {
            for index in state.facts.indices where cvKey(state.facts[index].subject) == key &&
                cvKey(state.facts[index].predicate) == relation && state.facts[index].active {
                state.facts[index].active = false
            }
        } else if state.facts.contains(where: { $0.active && cvKey($0.subject) == key &&
                    cvKey($0.predicate) == relation && cvKey($0.object) != cvKey(object) }) {
            state.facts.append(CVFact(subject: subject, predicate: predicate, object: object,
                                      origin: "user-contradiction", generation: state.generation, active: true))
            tokenizer = staged
            return CVReply(text: "unresolved: contradictory user observations", status: "contradictory",
                           packed: nil, third: false, prediction: prediction())
        }
        if !state.facts.contains(where: { $0.active && cvKey($0.subject) == key &&
            cvKey($0.predicate) == relation && cvKey($0.object) == cvKey(object) }) {
            state.generation += 1
            state.facts.append(CVFact(subject: subject, predicate: predicate, object: object,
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
        let key = cvKey(subject), relation = cvKey(predicate)
        var staged = tokenizer
        guard staged.encodeChecked(source, learn: true) != nil else {
            return unresolved("token allocation failed")
        }
        if correction {
            for index in state.facts.indices where state.facts[index].active &&
                cvKey(state.facts[index].subject) == key && cvKey(state.facts[index].predicate) == relation {
                state.facts[index].active = false
            }
        } else if state.facts.contains(where: { $0.active && cvKey($0.subject) == key &&
                    cvKey($0.predicate) == relation && cvKey($0.object) != cvKey(object) }) {
            return CVReply(text: "unresolved: contradictory user observations", status: "contradictory",
                           packed: nil, third: false, prediction: prediction())
        }
        if !state.facts.contains(where: { $0.active && cvKey($0.subject) == key &&
            cvKey($0.predicate) == relation && cvKey($0.object) == cvKey(object) }) {
            state.generation += 1
            state.facts.append(CVFact(subject: subject, predicate: predicate, object: object,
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
        let active = state.facts.filter(\.active)
        if query.inverse {
            let matches: [CVFact]
            if area == 1 { matches = active.filter { cvKey($0.predicate) == cvKey(query.path[0]) && cvKey($0.object) == cvKey(current) } }
            else if area == 2 { matches = active.reversed().filter { cvKey($0.object) == cvKey(current) && cvKey($0.predicate) == cvKey(query.path[0]) } }
            else {
                let index = Dictionary(grouping: active) { CVPairKey(first: cvKey($0.predicate), second: cvKey($0.object)) }
                matches = index[CVPairKey(first: cvKey(query.path[0]), second: cvKey(current))] ?? []
            }
            guard Set(matches.map { cvKey($0.subject) }).count == 1, let found = matches.first else { return nil }
            return CVResult(domain: "text", text: found.subject)
        }
        var visited = Set<CVPairKey>()
        for predicate in query.path {
            let key = CVPairKey(first: cvKey(current), second: cvKey(predicate))
            guard visited.insert(key).inserted else { return nil }
            let matches: [CVFact]
            if area == 1 { matches = active.filter { cvKey($0.subject) == cvKey(current) && cvKey($0.predicate) == cvKey(predicate) } }
            else if area == 2 { matches = active.reversed().filter { cvKey($0.predicate) == cvKey(predicate) && cvKey($0.subject) == cvKey(current) } }
            else {
                let index = Dictionary(grouping: active) { CVPairKey(first: cvKey($0.subject), second: cvKey($0.predicate)) }
                matches = index[CVPairKey(first: cvKey(current), second: cvKey(predicate))] ?? []
            }
            guard Set(matches.map { cvKey($0.object) }).count == 1, let found = matches.first else { return nil }
            current = found.object
        }
        return CVResult(domain: "text", text: current)
    }
    func ask(_ input: String, faultySecond: Bool = false,
             unavailableFirst: Bool = false) -> CVReply {
        let totalStart = ContinuousClock.now
        let parseStart = ContinuousClock.now
        let tokens = tokenizer.encode(input, learn: false)
        guard tokenizer.decode(tokens) == input else { return unresolved("text representation failed") }
        guard let parsed = cvParseQuestion(input, context: state.context, knownPredicates: knownPredicates) else { return unresolved("unsupported question grammar") }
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
            let origin = state.facts.filter { $0.active && cvKey($0.object) == cvKey(result.text) }
                .map(\.origin).sorted().first ?? "user-observation"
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
    func handle(_ line: String) throws -> (CVReply, Bool) {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed == "/exit" { return (CVReply(text: "session ended", status: "exit", packed: nil, third: false, prediction: prediction()), true) }
        if trimmed == "/help" { return (CVReply(text: "commands: /development on|off, /learn <statement>, /feedback <statement>, /ask entity|relation[|relation], /status, /save <file>, /load <file>, /reset-context, /exit", status: "help", packed: nil, third: false, prediction: prediction()), false) }
        if trimmed == "/development on" || trimmed == "/development off" {
            state.development = trimmed.hasSuffix("on")
            return (CVReply(text: "development \(state.development ? "on" : "off")", status: "control", packed: nil, third: false, prediction: prediction()), false)
        }
        if trimmed == "/reset-context" { resetContext(); return (CVReply(text: "context reset", status: "control", packed: nil, third: false, prediction: prediction()), false) }
        if trimmed == "/status" {
            let estimate = prediction()
            let interval = estimate.basisPoints.map { point in
                "\(cvStagePercent(point))% [\(cvStagePercent(estimate.lower ?? 0)),\(cvStagePercent(estimate.upper ?? 10000))] support=\(estimate.supportCount)"
            } ?? "unknown"
            return (CVReply(text: "G=\(state.identity) fact-revision=\(state.generation) active-facts=\(state.facts.filter(\.active).count) references=\(state.arena.entries.count) development=\(state.development) predicted-success=\(interval)", status: "status", packed: nil, third: false, prediction: estimate), false)
        }
        if trimmed.hasPrefix("/learn ") { return (learn(String(trimmed.dropFirst(7))), false) }
        if trimmed.hasPrefix("/feedback ") { return (learn(String(trimmed.dropFirst(10)), correction: true), false) }
        if trimmed.hasPrefix("/save ") {
            let filename = String(trimmed.dropFirst(6))
            guard !filename.isEmpty else { return (unresolved("missing save path"), false) }
            try snapshot().write(to: URL(fileURLWithPath: filename), options: .atomic)
            return (CVReply(text: "state saved", status: "saved", packed: nil, third: false, prediction: prediction()), false)
        }
        if trimmed.hasPrefix("/load ") {
            let filename = String(trimmed.dropFirst(6))
            let restored = try CVEngine(restoring: Data(contentsOf: URL(fileURLWithPath: filename)))
            state = restored.state; tokenizer = restored.tokenizer
            return (CVReply(text: "state loaded", status: "loaded", packed: nil, third: false, prediction: prediction()), false)
        }
        return (ask(trimmed), false)
    }
}
func conversationalCLI() {
    let engine = CVEngine()
    print("PHS V0.1 experimental text interface. /help for commands; responses are reported or unresolved, not independently established truth.")
    while let line = readLine() {
        do {
            let (reply, done) = try engine.handle(line)
            print("PHS [\(reply.status)]: \(reply.text)")
            if done { break }
        } catch { print("PHS [unresolved]: state operation failed (\(error))") }
    }
}
