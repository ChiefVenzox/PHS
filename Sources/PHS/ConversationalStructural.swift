import CryptoKit
import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

// Reversible text-domain extension of the IR idea. IRGraph/IRController remain
// bit typed; no eight-bit coercion or claim that this is original Delta_PHS.
enum CLKind: String, Codable { case fact, question }
enum CLSplit: String, Codable { case train, validation }
struct CLLabel: Codable, Equatable {
    let first: String     // subject or question start
    let relation: String  // predicate or ordered path joined by >
    let last: String      // object for a fact; empty for a question
}
struct CLExample: Codable {
    let kind: CLKind
    let split: CLSplit
    let raw: String
    let label: CLLabel
    var cohort: Int? = nil
}
struct CLSpanPattern: Codable, Equatable {
    let prefix: String
    let middle: String?
    let suffix: String
}
struct CLSlot: Codable, Equatable {
    let index: Int
    let prefix: String
    let suffix: String
}
struct CLRule: Codable {
    let id: String
    let kind: CLKind
    let wordCount: Int
    let literals: [Int: String]
    let first: CLSlot
    let last: CLSlot?
    let relation: String
    var generation: Int
    let validationCorrect: Int
    let validationTotal: Int
    var span: CLSpanPattern? = nil
    var cohort: Int? = nil
    var literalAlternatives: [Int: [String]]? = nil
    var version: Int? = nil
    var contextSource: String? = nil
    var prediction: NVPrediction { .from(correct: validationCorrect, total: validationTotal) }
}
struct CLState: Codable {
    let format: String
    let identity: String
    var structuralGeneration: Int
    var rules: [CLRule]
    var evidence: [CLExample]
    var nextReference: UInt64
    var random: ARandom
    var draws: Int
    var failures: Int
    var justifiedScore: Int?
    var lastValidationWinner: String?
    var lastValidationEligible: [String]
    var continuous: CCState? = nil
}
struct CCInteraction: Codable {
    let raw: String
    let proposed: CLLabel?
    let context: String?
    let userResponse: String?
    let provenance: String
    let outcome: String
}
struct CCPending: Codable {
    let raw: String
    let proposed: CLLabel?
    let kind: CLKind?
    let context: String?
    var contextSnapshot: CDContext? = nil
}
struct CCCoverage: Codable {
    let applicable: Int
    let correct: Int
    let unresolved: Int
    let incorrect: Int
    let total: Int
    var crossCohortConflict: Bool? = nil
    var conditionalBasisPoints: Int? { applicable == 0 ? nil : correct * 10_000 / applicable }
    var fullBasisPoints: Int? { total == 0 ? nil : correct * 10_000 / total }
    var coverageBasisPoints: Int? { total == 0 ? nil : applicable * 10_000 / total }
}
struct CCInductionStats: Codable {
    let groups: Int
    let proposals: Int
    let deduplicated: Int
    let evaluated: Int
    let truncated: Bool
    let winnerCoverage: CCCoverage?
    let eligible: [String]
}
struct CCState: Codable {
    var enabled = false
    var pending: CCPending? = nil
    var interactions: [CCInteraction] = []
    var induction: CCInductionStats? = nil
    var exploredProposals = 0
    var evidenceRevision = 0
    var capabilityCount = 0
    var evidenceCounts: [String: Int]? = nil
    var relationshipHistory: [CLRule]? = nil
    var completedCohorts: [String: [Int]]? = nil
    var eligibleDevelopment: [String: [String]]? = nil
    var context: CDContext? = nil
    var contextEvidence: [CDContextExample]? = nil
    var candidateSuccess: [String: CDSuccess]? = nil
    var lastAnswerID: String? = nil
    var lastAnswerValue: String? = nil
}
struct CDContext: Codable, Equatable {
    var topic: String? = nil
    var previousAnswer: String? = nil
    var speaker: String? = nil
    var addressee: String? = nil
}
struct CDContextExample: Codable {
    let raw: String
    let snapshot: CDContext
    let label: CLLabel
    let split: CLSplit
}
struct CDSuccess: Codable {
    var interpretationCorrect = 0
    var interpretationTotal = 0
    var answerCorrect = 0
    var answerTotal = 0
}
private struct CLEnvelope: Codable { let structural: CLState; let conversational: Data }
struct CLKey: Hashable { let subject: String; let predicate: String }
private func clKey(_ text: String) -> String {
    text.trimmingCharacters(in: .whitespacesAndNewlines)
        .folding(options: [.caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
}
private func clTrim(_ word: String) -> String {
    word.trimmingCharacters(in: CharacterSet(charactersIn: ".?!,;"))
}
private func clWords(_ raw: String, area: Int) -> [String] {
    if area == 1 { return raw.split(whereSeparator: \.isWhitespace).map { clTrim(String($0)) } }
    if area == 2 {
        var words: [String] = [], current = ""
        for character in raw {
            if character.isWhitespace {
                if !current.isEmpty { words.append(clTrim(current)); current = "" }
            } else { current.append(character) }
        }
        if !current.isEmpty { words.append(clTrim(current)) }
        return words
    }
    return raw.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.map(clTrim)
}
private func clWrap(_ token: String, around value: String, index: Int) -> CLSlot? {
    guard !value.isEmpty, let range = token.range(of: value),
          token[range.upperBound...].range(of: value) == nil else { return nil }
    return CLSlot(index: index, prefix: String(token[..<range.lowerBound]),
                  suffix: String(token[range.upperBound...]))
}
private func clExtract(_ token: String, slot: CLSlot) -> String? {
    guard token.hasPrefix(slot.prefix), token.hasSuffix(slot.suffix),
          token.count > slot.prefix.count + slot.suffix.count else { return nil }
    let withoutPrefix = token.dropFirst(slot.prefix.count)
    return String(withoutPrefix.dropLast(slot.suffix.count))
}
func ccMajority<T: Equatable>(_ first: T?, _ second: T?, _ third: T?) -> T? {
    if let first, let second, first == second { return first }
    if let first, let third, first == third { return first }
    if let second, let third, second == third { return second }
    return nil
}
private func clSpanPattern(_ example: CLExample) -> CLSpanPattern? {
    let raw = example.raw
    guard let first = raw.range(of: example.label.first),
          raw[first.upperBound...].range(of: example.label.first) == nil else { return nil }
    let prefix = String(raw[..<first.lowerBound])
    if example.kind == .question {
        return CLSpanPattern(prefix: prefix, middle: nil, suffix: String(raw[first.upperBound...]))
    }
    guard let last = raw[first.upperBound...].range(of: example.label.last),
          raw[last.upperBound...].range(of: example.label.last) == nil else { return nil }
    let middle = String(raw[first.upperBound..<last.lowerBound])
    guard !middle.isEmpty else { return nil }
    return CLSpanPattern(prefix: prefix, middle: middle, suffix: String(raw[last.upperBound...]))
}
private func clApplySpan(_ rule: CLRule, raw: String, span: CLSpanPattern) -> CLLabel? {
    guard raw.hasPrefix(span.prefix), raw.hasSuffix(span.suffix),
          raw.count > span.prefix.count + span.suffix.count else { return nil }
    let body = String(raw.dropFirst(span.prefix.count).dropLast(span.suffix.count))
    if rule.kind == .question {
        let first = body.trimmingCharacters(in: .whitespacesAndNewlines)
        return first.isEmpty ? nil : CLLabel(first: first, relation: rule.relation, last: "")
    }
    guard let middle = span.middle, let split = body.range(of: middle),
          body[split.upperBound...].range(of: middle) == nil else { return nil }
    let first = String(body[..<split.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
    let last = String(body[split.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
    guard !first.isEmpty, !last.isEmpty else { return nil }
    return CLLabel(first: first, relation: rule.relation, last: last)
}
private func clApplySpanSecond(_ rule: CLRule, raw: String, span: CLSpanPattern) -> CLLabel? {
    let characters = Array(raw)
    let prefix = Array(span.prefix), suffix = Array(span.suffix)
    guard characters.count > prefix.count + suffix.count,
          Array(characters.prefix(prefix.count)) == prefix,
          Array(characters.suffix(suffix.count)) == suffix else { return nil }
    let body = String(characters[prefix.count..<(characters.count - suffix.count)])
    if rule.kind == .question {
        let value = body.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : CLLabel(first: value, relation: rule.relation, last: "")
    }
    guard let separator = span.middle else { return nil }
    let pieces = body.components(separatedBy: separator)
    guard pieces.count == 2 else { return nil }
    let first = pieces[0].trimmingCharacters(in: .whitespacesAndNewlines)
    let last = pieces[1].trimmingCharacters(in: .whitespacesAndNewlines)
    return first.isEmpty || last.isEmpty ? nil : CLLabel(first: first, relation: rule.relation, last: last)
}
private func ccExplainedFact(_ text: String) -> CLLabel? {
    let sentence = text.trimmingCharacters(in: .whitespacesAndNewlines)
        .trimmingCharacters(in: CharacterSet(charactersIn: ".?!"))
    guard let owner = sentence.range(of: "'s "),
          let isRange = sentence.range(of: " is ", range: owner.upperBound..<sentence.endIndex) else { return nil }
    let first = String(sentence[..<owner.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
    let relation = String(sentence[owner.upperBound..<isRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
    let last = String(sentence[isRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
    guard !first.isEmpty, !relation.isEmpty, !relation.contains(" "), !last.isEmpty else { return nil }
    return CLLabel(first: first, relation: relation, last: last)
}
private func ccExplainedQuestion(_ text: String) -> CLLabel? {
    var sentence = text.trimmingCharacters(in: .whitespacesAndNewlines)
        .trimmingCharacters(in: CharacterSet(charactersIn: ".?!"))
    if sentence.lowercased().hasPrefix("what is ") { sentence = String(sentence.dropFirst(8)) }
    else if sentence.lowercased().hasPrefix("for ") { sentence = String(sentence.dropFirst(4)) }
    else { return nil }
    guard let split = sentence.range(of: "'s ") else { return nil }
    let first = String(sentence[..<split.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
    let relation = String(sentence[split.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
    guard !first.isEmpty, !relation.isEmpty, relation.split(separator: ">").count <= 4 else { return nil }
    return CLLabel(first: first, relation: relation, last: "")
}
func clApply(_ rule: CLRule, raw: String, area: Int, context: CDContext? = nil) -> CLLabel? {
    if let source = rule.contextSource {
        let words = clWords(raw, area: area)
        guard words.count == rule.wordCount,
              rule.literals.allSatisfy({ words[$0.key] == $0.value }),
              let context else { return nil }
        let value: String?
        switch source {
        case "topic": value = context.topic
        case "previousAnswer": value = context.previousAnswer
        case "speaker": value = context.speaker
        case "addressee": value = context.addressee
        default: return nil
        }
        guard let value, !value.isEmpty else { return nil }
        return CLLabel(first: value, relation: rule.relation, last: "")
    }
    if let span = rule.span {
        guard !clWords(raw, area: area).isEmpty else { return nil }
        return area == 2 ? clApplySpanSecond(rule, raw: raw, span: span) :
            clApplySpan(rule, raw: raw, span: span)
    }
    let words = clWords(raw, area: area)
    guard words.count == rule.wordCount, words.indices.contains(rule.first.index),
          rule.literals.allSatisfy({ words[$0.key] == $0.value ||
              (rule.literalAlternatives?[$0.key]?.contains(words[$0.key]) ?? false) }),
          let first = clExtract(words[rule.first.index], slot: rule.first) else { return nil }
    if rule.kind == .fact {
        guard let slot = rule.last, words.indices.contains(slot.index),
              let last = clExtract(words[slot.index], slot: slot) else { return nil }
        return CLLabel(first: first, relation: rule.relation, last: last)
    }
    return CLLabel(first: first, relation: rule.relation, last: "")
}
func clCandidates(_ examples: [CLExample], kind: CLKind, relation: String) -> [CLRule] {
    guard examples.count >= 3, let sample = examples.first else { return [] }
    let words = clWords(sample.raw, area: 1)
    var candidates: [CLRule] = []
    if (2...12).contains(words.count) { for firstIndex in words.indices {
        guard let firstSlot = clWrap(words[firstIndex], around: sample.label.first, index: firstIndex) else { continue }
        let lastIndices = kind == .fact ? Array(words.indices.filter { $0 != firstIndex }) : [-1]
        for lastIndex in lastIndices {
            let lastSlot: CLSlot?
            if lastIndex >= 0 {
                guard let wrapped = clWrap(words[lastIndex], around: sample.label.last, index: lastIndex) else { continue }
                lastSlot = wrapped
            } else { lastSlot = nil }
            var literals: [Int: String] = [:]
            for index in words.indices where index != firstIndex && index != lastIndex { literals[index] = words[index] }
            let rule = CLRule(id: "proposal", kind: kind, wordCount: words.count,
                              literals: literals, first: firstSlot, last: lastSlot,
                              relation: relation, generation: 0,
                              validationCorrect: 0, validationTotal: 0)
            if examples.allSatisfy({ $0.kind == kind && $0.label.relation == relation &&
                clApply(rule, raw: $0.raw, area: 1) == $0.label }) { candidates.append(rule) }
        }
    } }
    if let span = clSpanPattern(sample),
       examples.allSatisfy({ clSpanPattern($0) == span }) {
        var proposal = CLRule(id: "proposal-span", kind: kind, wordCount: 0, literals: [:],
                              first: CLSlot(index: 0, prefix: "", suffix: ""), last: nil,
                              relation: relation, generation: 0, validationCorrect: 0, validationTotal: 0)
        proposal.span = span
        if examples.allSatisfy({ clApply(proposal, raw: $0.raw, area: 2) == $0.label }) {
            candidates.append(proposal)
        }
    }
    return candidates.sorted { a, b in
        if a.literals.count != b.literals.count { return a.literals.count > b.literals.count }
        if a.first.index != b.first.index { return a.first.index < b.first.index }
        return (a.last?.index ?? -1) < (b.last?.index ?? -1)
    }
}
struct CLFactIndex {
    private(set) var forward: [CLKey: [CVFact]] = [:]
    private(set) var inverse: [CLKey: [CVFact]] = [:]
    private(set) var count = 0
    init(_ facts: [CVFact]) { for fact in facts where fact.active { insert(fact) } }
    mutating func insert(_ fact: CVFact) {
        guard fact.active else { return }
        forward[CLKey(subject: clKey(fact.subject), predicate: clKey(fact.predicate)), default: []].append(fact)
        inverse[CLKey(subject: clKey(fact.object), predicate: clKey(fact.predicate)), default: []].append(fact)
        count += 1
    }
    func resolve(_ start: String, path: [String], area: Int) -> String? {
        guard !path.isEmpty && path.count <= 4 else { return nil }
        var current = start, seen = Set<CLKey>()
        for predicate in path {
            let key = CLKey(subject: clKey(current), predicate: clKey(predicate))
            guard seen.insert(key).inserted else { return nil }
            let facts = forward[key] ?? []
            guard Set(facts.map { clKey($0.object) }).count == 1, let found = area == 1 ? facts.first : facts.last else { return nil }
            current = found.object
        }
        return current
    }
    func inverseResolve(_ object: String, predicate: String) -> String? {
        let facts = inverse[CLKey(subject: clKey(object), predicate: clKey(predicate))] ?? []
        guard Set(facts.map { clKey($0.subject) }).count == 1 else { return nil }
        return facts.first?.subject
    }
}
struct CLTrace {
    let identity: String
    let generation: Int
    let applicable: [String]
    let predictions: [String]
    let area1: String
    let area2: String
    let area3: String
    let actualScore: String
    let alternatives: [String]
    let explorationRate: Int?
    let outcome: String
    let selection: String
    let searchComplete: Bool
    let evaluatedCandidates: Int
    func display() -> String {
        "G=\(identity) structural-generation=\(generation) applicable=\(applicable.joined(separator: ",")) " +
        "predicted-interpretation-before=\(predictions.joined(separator: ",")) " +
        "areas=[\(area1)|\(area2)|\(area3)] actual-score=\(actualScore) " +
        "alternatives=\(alternatives.joined(separator: ",")) exploration-bp=\(explorationRate.map(String.init) ?? "unknown") " +
        "selection=\(selection) complete-search=\(searchComplete) evaluated=\(evaluatedCandidates) outcome=\(outcome)"
    }
    func summary() -> String {
        let matched = applicable.isEmpty ? "none" : applicable.joined(separator: ", ")
        let search = searchComplete ? "complete" : "truncated"
        return [
            "Trace summary (\(identity), structural gen \(generation))",
            "  Outcome: \(outcome) (selection: \(selection))",
            "  Matched rules: \(matched)",
            "  Verification areas: area1=\(area1), area2=\(area2), area3=\(area3)",
            "  Search: \(search) (\(evaluatedCandidates) candidate\(evaluatedCandidates == 1 ? "" : "s") evaluated)",
            "  Tip: Use /trace --raw <question> for full telemetry."
        ].joined(separator: "\n")
    }
}
private struct CCAreaResult: Equatable {
    let interpretation: CLLabel
    let output: String
}
let ccAnswerCandidateBudget = 64
func ccSearchComplete(candidateCount: Int) -> Bool { candidateCount <= ccAnswerCandidateBudget }
final class CLRuntime {
    private(set) var conversation: CVEngine
    private(set) var state: CLState
    private var firstIndex: CLFactIndex
    private var secondIndex: CLFactIndex
    private var evidenceBuckets: [String: [CLExample]]
    private(set) var lastTrace: CLTrace?
    init() {
        conversation = CVEngine()
        state = CLState(format: "PHS-V0.1-Text-IR-1", identity: conversation.state.identity,
                        structuralGeneration: 0, rules: [], evidence: [], nextReference: 1,
                        random: ARandom(state: 0x13579bdf), draws: 0, failures: 0,
                        justifiedScore: nil, lastValidationWinner: nil,
                        lastValidationEligible: [])
        firstIndex = CLFactIndex([]); secondIndex = CLFactIndex([]); evidenceBuckets = [:]
    }
    init(restoring data: Data) throws {
        guard data.count >= 4 else {
            throw CVError.truncatedSnapshot(expected: .phcl, actualBytes: data.count, expectedBytes: 40)
        }
        let detected = CVSnapshotFormat.detect(from: data)
        guard detected.known == .phcl else {
            throw CVError.formatMismatch(expected: .phcl, actual: detected.known, rawHeader: detected.rawHeader)
        }
        guard data.count >= 40 else {
            throw CVError.truncatedSnapshot(expected: .phcl, actualBytes: data.count, expectedBytes: 40)
        }
        let length = data[4..<8].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        guard Int(length) == data.count - 40 else {
            throw CVError.truncatedSnapshot(expected: .phcl, actualBytes: data.count, expectedBytes: Int(length) + 40)
        }
        let payload = Data(data[8..<(8 + Int(length))])
        guard Data(SHA256.hash(data: payload)) == Data(data.suffix(32)) else {
            throw CVError.checksumMismatch(format: .phcl)
        }
        let envelope: CLEnvelope
        do { envelope = try JSONDecoder().decode(CLEnvelope.self, from: payload) }
        catch { throw CVError.corruptedPayload(format: .phcl, detail: "JSON payload is invalid") }
        conversation = try CVEngine(restoring: envelope.conversational)
        state = envelope.structural
        firstIndex = CLFactIndex(conversation.facts)
        secondIndex = CLFactIndex(Array(conversation.facts.reversed()))
        evidenceBuckets = Dictionary(grouping: state.evidence) {
            "\($0.kind.rawValue)|\($0.label.relation)|\($0.cohort ?? 0)"
        }
        guard state.format == "PHS-V0.1-Text-IR-1", state.identity == conversation.state.identity,
              state.structuralGeneration >= 0, state.nextReference >= 1,
              state.nextReference <= UInt64(UInt32.max), state.draws >= 0, state.failures >= 0,
              state.rules.count <= 1000, state.evidence.count <= 100_000,
              Set(state.rules.map(\.id)).count == state.rules.count,
              state.rules.allSatisfy({ $0.generation <= state.structuralGeneration &&
                  $0.validationCorrect <= $0.validationTotal && $0.validationTotal >= 2 &&
                  ($0.cohort ?? 0) >= 0 && ($0.version ?? 1) >= 1 }),
              state.continuous == nil || (state.continuous!.interactions.count <= 100_000 &&
                  state.continuous!.exploredProposals >= 0 && state.continuous!.evidenceRevision >= 0 &&
                  state.continuous!.capabilityCount >= 0 &&
                  (state.continuous!.evidenceCounts == nil ||
                   state.continuous!.evidenceCounts!.values.allSatisfy({ $0 >= 0 }))) else {
            throw CVError.invalidState(format: .phcl, detail: "structural state invariants failed")
        }
    }
    func snapshot() throws -> Data {
        let envelope = CLEnvelope(structural: state, conversational: try conversation.snapshot())
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let payload = try encoder.encode(envelope)
        guard let count = UInt32(exactly: payload.count) else { throw CVError.exhausted }
        var out = Data([80, 72, 67, 76]); appendEngineInteger(count, to: &out)
        out.append(payload); out.append(contentsOf: SHA256.hash(data: payload))
        return out
    }
    func addEvidence(_ example: CLExample) -> Bool {
        guard conversation.state.development, !example.raw.isEmpty, !example.label.first.isEmpty,
              !example.label.relation.isEmpty,
              example.kind != .fact || !example.label.last.isEmpty,
              example.kind != .question || example.label.last.isEmpty,
              clWords(example.raw, area: 1).count <= 32, state.evidence.count < 100_000 else { return false }
        var cc = state.continuous ?? CCState()
        if cc.evidenceCounts == nil {
            var counts: [String: Int] = [:]
            for row in state.evidence { counts["\(row.kind.rawValue)|\(row.label.relation)", default: 0] += 1 }
            cc.evidenceCounts = counts
        }
        let key = "\(example.kind.rawValue)|\(example.label.relation)"
        let prior = cc.evidenceCounts?[key] ?? 0
        var sample = example
        if sample.cohort == nil { sample.cohort = prior / 5 }
        state.evidence.append(sample)
        let bucketKey = "\(sample.kind.rawValue)|\(sample.label.relation)|\(sample.cohort ?? 0)"
        evidenceBuckets[bucketKey, default: []].append(sample)
        cc.evidenceCounts?[key] = prior + 1
        cc.completedCohorts?[key]?.removeAll { $0 == sample.cohort }
        cc.evidenceRevision += 1; state.continuous = cc
        return true
    }
    func setJustifiedScoreForExperiment(_ score: Int?) { state.justifiedScore = score }
    func induction(kind: CLKind, relation: String) -> (Bool, Int, Int) {
        guard conversation.state.development else { return (false, 0, 0) }
        let family = "\(kind.rawValue)|\(relation)"
        let prefix = family + "|"
        var grouped: [Int: [CLExample]] = [:]
        for (key, rows) in evidenceBuckets where key.hasPrefix(prefix) {
            if let cohort = Int(key.dropFirst(prefix.count)) { grouped[cohort] = rows }
        }
        let ccBefore = state.continuous ?? CCState()
        let completed = Set(ccBefore.completedCohorts?[family] ?? [])
        let cohorts = grouped.keys.filter { !completed.contains($0) }.sorted()
        let revisit = grouped.keys.filter { cohort in
            completed.contains(cohort) && (grouped[cohort]?.filter { $0.split == .train }.count ?? 0) >= 4 &&
            !state.rules.contains { $0.kind == kind && $0.relation == relation && ($0.cohort ?? 0) == cohort }
        }.sorted()
        let exploratoryRate = APolicy().rate(mode: true, scoreBasisPoints: state.justifiedScore,
                                             failures: state.failures)
        guard !cohorts.isEmpty || (exploratoryRate != nil && !revisit.isEmpty) else {
            state.failures += 1; return (false, 0, 0)
        }
        let truncated = cohorts.count > 64
        let checkedCohorts = Array(cohorts.prefix(64))
        var proposals: [(CLRule, [CLExample], Bool)] = []
        var seen = Set<String>()
        var deduplicated = 0
        func key(_ candidate: CLRule) -> String {
            let literals = candidate.literals.sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" }.joined(separator: ";")
            return "\(candidate.kind.rawValue)|\(candidate.relation)|\(candidate.wordCount)|\(literals)|\(candidate.first)|\(String(describing: candidate.last))|\(String(describing: candidate.span))"
        }
        for cohort in checkedCohorts.reversed() {
            if state.rules.contains(where: { $0.kind == kind && $0.relation == relation && ($0.cohort ?? 0) == cohort }) {
                continue
            }
            let rows = grouped[cohort] ?? []
            let train = rows.filter { $0.split == .train }
            let validation = rows.filter { $0.split == .validation }
            guard train.count >= 3, validation.count >= 2 else { continue }
            for candidate in clCandidates(Array(train.prefix(3)), kind: kind, relation: relation) {
                if state.rules.contains(where: { key($0) == key(candidate) }) { deduplicated += 1; continue }
                if seen.insert(key(candidate)).inserted { proposals.append((candidate, validation, false)) }
                else { deduplicated += 1 }
            }
        }
        let constructed = proposals.count
        let rate = exploratoryRate
        if let rate, rate > 0, !truncated {
            let draw = state.random.basisPointDraw(); state.draws += 1
            if draw < rate {
                // Exploration constructs and checks additional evidence windows; it never changes a vote.
                let explorationCohorts = checkedCohorts.isEmpty ? Array(revisit.prefix(64)) : checkedCohorts
                for cohort in explorationCohorts.reversed() {
                    if state.rules.contains(where: { $0.kind == kind && $0.relation == relation && ($0.cohort ?? 0) == cohort }) {
                        continue
                    }
                    let rows = grouped[cohort] ?? []
                    let train = rows.filter { $0.split == .train }
                    let validation = rows.filter { $0.split == .validation }
                    guard train.count >= 4, validation.count >= 2 else { continue }
                    for candidate in clCandidates(Array(train.suffix(3)), kind: kind, relation: relation) {
                        if state.rules.contains(where: { key($0) == key(candidate) }) { deduplicated += 1; continue }
                        if seen.insert(key(candidate)).inserted { proposals.append((candidate, validation, true)) }
                        else { deduplicated += 1 }
                    }
                }
            }
        }
        var evaluated = 0
        var scored: [(name: String, rule: CLRule, coverage: CCCoverage, cohort: Int)] = []
        for (index, proposal) in proposals.enumerated() {
            let (candidate, validation, explored) = proposal
            var applicable = 0, correct = 0, unresolved = 0, incorrect = 0
            for example in validation {
                let a = clApply(candidate, raw: example.raw, area: 1)
                let b = clApply(candidate, raw: example.raw, area: 2)
                let ranThird = !(a == b && a != nil)
                let c = ranThird ? clApply(candidate, raw: example.raw, area: 3) : nil
                evaluated += ranThird ? 3 : 2
                if a != nil || b != nil || c != nil { applicable += 1 }
                if let voted = ccMajority(a, b, c) {
                    if voted == example.label { correct += 1 } else { incorrect += 1 }
                } else { unresolved += 1 }
            }
            // A new cohort may extend a relationship, but it may not contradict older labeled evidence.
            let historicalValidation = state.rules.filter { $0.kind == kind && $0.relation == relation }
                .flatMap { evidenceBuckets["\(family)|\($0.cohort ?? 0)"] ?? [] }
                .filter { $0.split == .validation && $0.cohort != validation.first?.cohort }
            let conflict = historicalValidation
                .contains { row in
                    let a = clApply(candidate, raw: row.raw, area: 1)
                    let b = clApply(candidate, raw: row.raw, area: 2)
                    return a != nil && b != nil && a == b && a != row.label
                }
            var coverage = CCCoverage(applicable: applicable, correct: correct, unresolved: unresolved,
                                      incorrect: incorrect, total: validation.count)
            coverage.crossCohortConflict = conflict
            scored.append(("proposal-\(index)", candidate, coverage, validation.first?.cohort ?? 0))
            if explored { var cc = state.continuous ?? CCState(); cc.exploredProposals += 1; state.continuous = cc }
        }
        let scores = Dictionary(uniqueKeysWithValues: scored.map {
            ($0.name, Score(Int64($0.coverage.correct * 100), Int64(max($0.coverage.total, 1))))
        })
        var progress = state.continuous ?? CCState()
        var completedList = progress.completedCohorts ?? [:]
        completedList[family] = Array(Set((completedList[family] ?? []) + checkedCohorts)).sorted()
        progress.completedCohorts = completedList
        state.continuous = progress
        guard case .selected(let winner, let eligible) = selectIfAvailable(scores),
              let chosen = scored.first(where: { $0.name == winner }) else {
            state.failures += 1; return (false, constructed, evaluated)
        }
        state.lastValidationWinner = winner
        state.lastValidationEligible = eligible
        var cc = state.continuous ?? CCState()
        var development = cc.eligibleDevelopment ?? [:]
        for name in eligible { development["\(family)|\(name)"] = ["eligible", "pending-independent-development"] }
        cc.eligibleDevelopment = development
        cc.induction = CCInductionStats(groups: checkedCohorts.count, proposals: constructed,
                                        deduplicated: deduplicated, evaluated: evaluated,
                                        truncated: truncated, winnerCoverage: chosen.coverage, eligible: eligible)
        state.continuous = cc
        guard chosen.coverage.correct == chosen.coverage.total,
              chosen.coverage.applicable == chosen.coverage.total,
              chosen.coverage.incorrect == 0,
              chosen.coverage.crossCohortConflict != true else { state.failures += 1; return (false, constructed, evaluated) }
        let candidate = chosen.rule
        if candidate.span == nil, let oldIndex = state.rules.firstIndex(where: { old in
            old.kind == kind && old.relation == relation && old.contextSource == nil && old.span == nil &&
            old.wordCount == candidate.wordCount && old.first == candidate.first && old.last == candidate.last &&
            Set(old.literals.keys) == Set(candidate.literals.keys) && old.literals.contains(where: { entry in
                entry.value != candidate.literals[entry.key] &&
                    !(old.literalAlternatives?[entry.key]?.contains(candidate.literals[entry.key] ?? "") ?? false)
            })
        }) {
            let old = state.rules[oldIndex]
            let differences = old.literals.keys.filter { key in
                old.literals[key] != candidate.literals[key] &&
                    !(old.literalAlternatives?[key]?.contains(candidate.literals[key] ?? "") ?? false)
            }
            if differences.count == 1, let changedKey = differences.first,
               let newLiteral = candidate.literals[changedKey] {
                var developed = old
                var alternatives = developed.literalAlternatives ?? [:]
                alternatives[changedKey, default: []].append(newLiteral)
                developed.literalAlternatives = alternatives
                developed.version = (old.version ?? 1) + 1
                developed.generation = state.structuralGeneration + 1
                let oldRows = evidenceBuckets["\(family)|\(old.cohort ?? 0)"] ?? []
                let newRows = evidenceBuckets["\(family)|\(chosen.cohort)"] ?? []
                let retained = oldRows.allSatisfy { row in
                    clApply(old, raw: row.raw, area: 1) == clApply(developed, raw: row.raw, area: 1)
                }
                let expanded = newRows.filter { $0.split == .validation }.allSatisfy { row in
                    clApply(developed, raw: row.raw, area: 1) == row.label &&
                    clApply(developed, raw: row.raw, area: 2) == row.label
                }
                if retained && expanded {
                    var cc = state.continuous ?? CCState()
                    cc.relationshipHistory = (cc.relationshipHistory ?? []) + [old]
                    cc.capabilityCount += 1
                    cc.eligibleDevelopment?["\(family)|\(winner)"] = ["eligible", "developed-existing-relationship"]
                    state.continuous = cc
                    state.rules[oldIndex] = developed
                    state.structuralGeneration += 1
                    state.failures = 0
                    return (true, constructed, evaluated)
                }
            }
        }
        var rule = CLRule(id: "text-rule-\(state.structuralGeneration + 1)", kind: kind,
                          wordCount: candidate.wordCount, literals: candidate.literals,
                          first: candidate.first, last: candidate.last, relation: relation,
                          generation: state.structuralGeneration + 1,
                          validationCorrect: chosen.coverage.correct, validationTotal: chosen.coverage.total)
        rule.span = candidate.span
        rule.cohort = chosen.cohort
        state.rules.append(rule)
        state.structuralGeneration += 1
        cc = state.continuous ?? CCState(); cc.capabilityCount += 1
        cc.eligibleDevelopment?["\(family)|\(winner)"] = ["eligible", "admitted-new-relationship"]
        state.continuous = cc
        state.failures = 0
        return (true, constructed, evaluated)
    }
    private func matchedRules(_ raw: String, kind: CLKind) -> [CLRule] {
        let context = state.continuous?.context
        return state.rules.filter { rule in
            rule.kind == kind && (1...3).contains { area in clApply(rule, raw: raw, area: area, context: context) != nil }
        }
    }
    func observe(_ raw: String) -> CVReply {
        guard conversation.state.development else { return missing("development mode is off") }
        let applicable = matchedRules(raw, kind: .fact)
        guard !applicable.isEmpty else { return missing("no learned fact relationship") }
        let interpretations = applicable.compactMap { rule -> (CLRule, CLLabel, Bool)? in
            let a = clApply(rule, raw: raw, area: 1), b = clApply(rule, raw: raw, area: 2)
            let ranThird = !(a == b && a != nil)
            let c = ranThird ? clApply(rule, raw: raw, area: 3) : nil
            guard let label = ccMajority(a, b, c) else { return nil }
            return (rule, label, ranThird)
        }
        guard let selected = interpretations.first,
              interpretations.allSatisfy({ $0.1 == selected.1 }) else {
            return missing("ambiguous or unsupported extracted fact")
        }
        let (rule, label, ranThird) = selected
        let before = conversation.facts.count
        let reply = conversation.learnTyped(subject: label.first, predicate: label.relation,
                                            object: label.last, source: raw,
                                            provenance: "user-observation-via-\(rule.id)")
        if conversation.facts.count > before, let fact = conversation.facts.last {
            firstIndex.insert(fact); secondIndex.insert(fact)
        }
        return CVReply(text: reply.status == "reported" ? "acquired via \(rule.id): \(label.first)|\(label.relation)|\(label.last)" : reply.text,
                       status: reply.status, packed: nil, third: ranThird, prediction: rule.prediction)
    }
    private func missing(_ reason: String) -> CVReply {
        CVReply(text: reason, status: "unresolved", packed: nil,
                third: false, prediction: .from(correct: 0, total: 0))
    }
    private func evaluate(_ label: CLLabel, area: Int) -> String? {
        let path = label.relation.split(separator: ">").map(String.init)
        guard (1...4).contains(path.count) else { return nil }
        if path.count == 1, path[0].hasPrefix("^") {
            let predicate = String(path[0].dropFirst())
            if area == 1 { return firstIndex.inverseResolve(label.first, predicate: predicate) }
            if area == 2 { return secondIndex.inverseResolve(label.first, predicate: predicate) }
            let matches = conversation.facts.filter { $0.active && clKey($0.predicate) == clKey(predicate) && clKey($0.object) == clKey(label.first) }
            guard Set(matches.map { clKey($0.subject) }).count == 1 else { return nil }
            return matches.first?.subject
        }
        if area == 1 { return firstIndex.resolve(label.first, path: path, area: 1) }
        if area == 2 { return secondIndex.resolve(label.first, path: path, area: 2) }
        // Independent fallback scans retained facts, starting fresh for every alternative.
        var current = label.first, seen = Set<CLKey>()
        let facts = conversation.facts.filter(\.active)
        for predicate in path {
            let key = CLKey(subject: clKey(current), predicate: clKey(predicate))
            guard seen.insert(key).inserted else { return nil }
            let matches = facts.filter { clKey($0.subject) == key.subject && clKey($0.predicate) == key.predicate }
            guard Set(matches.map { clKey($0.object) }).count == 1, let found = matches.first else { return nil }
            current = found.object
        }
        return current
    }
    func answer(_ raw: String) -> CVReply {
        // Authoritative facts can change through the shared CVEngine without a CL wrapper.
        firstIndex = CLFactIndex(conversation.facts)
        secondIndex = CLFactIndex(Array(conversation.facts.reversed()))
        let context = state.continuous?.context
        let applicable = matchedRules(raw, kind: .question)
        let rate = APolicy().rate(mode: conversation.state.development,
                                  scoreBasisPoints: state.justifiedScore, failures: state.failures)
        let predictions = applicable.map { "\($0.id):\($0.prediction.basisPoints.map(String.init) ?? "unknown")±800" }
        var alternatives: [String] = []
        let budget = ccAnswerCandidateBudget
        let complete = ccSearchComplete(candidateCount: applicable.count)
        var successful: [(CLRule, String, [String], Bool)] = []
        for rule in applicable.prefix(budget) {
            // Every area starts from the original raw text and independently executes its own interpretation.
            func run(_ area: Int) -> CCAreaResult? {
                guard let label = clApply(rule, raw: raw, area: area, context: context),
                      let value = evaluate(label, area: area) else { return nil }
                return CCAreaResult(interpretation: label, output: value)
            }
            let first = run(1), second = run(2)
            let ranThird = !(first == second && first != nil)
            let third = ranThird ? run(3) : nil
            guard let result = ccMajority(first, second, third) else {
                alternatives.append(rule.id + ":unresolved-or-disagreement")
                continue
            }
            successful.append((rule, result.output,
                               [first?.output ?? "unresolved", second?.output ?? "unresolved", third?.output ?? (ranThird ? "unresolved" : "not-run")], ranThird))
        }
        let values = Set(successful.map { clKey($0.1) })
        let selected = complete && values.count == 1 ? successful.first : nil
        let area = selected?.2 ?? ["unresolved", "unresolved", "unresolved"]
        let outcome = selected?.1 ?? "unresolved"
        let selection = !complete ? "incomplete-search" : values.count > 1 ? "conflicting-valid-routes" :
            selected == nil ? "no-valid-route" : "actual-scores-unknown;all-valid-routes-agree"
        lastTrace = CLTrace(identity: state.identity, generation: state.structuralGeneration,
                            applicable: applicable.map(\.id), predictions: predictions,
                            area1: area[0], area2: area[1], area3: area[2],
                            actualScore: "unknown", alternatives: alternatives,
                            explorationRate: rate, outcome: outcome, selection: selection,
                            searchComplete: complete, evaluatedCandidates: min(applicable.count, budget))
        guard let selected else { return missing(selection) }
        guard state.nextReference <= UInt64(UInt32.max) - 2 else { return missing("reference space exhausted") }
        var arena = CVArena(next: state.nextReference)
        do {
            let id1 = try arena.store(CVResult(domain: "text", text: selected.1), area: 1, computation: state.nextReference)
            let id2 = try arena.store(CVResult(domain: "text", text: selected.1), area: 2, computation: state.nextReference + 1)
            let packed = cvPack(id1, id2)
            guard cvResolvePair(packed, in: arena) != nil else { return missing("reference integrity") }
            state.nextReference = arena.next
            var cc = state.continuous ?? CCState()
            var updated = cc.context ?? CDContext()
            updated.previousAnswer = selected.1
            cc.context = updated; cc.lastAnswerID = selected.0.id
            cc.lastAnswerValue = selected.1; state.continuous = cc
            return CVReply(text: selected.1, status: "reported-from-\(selected.0.id)", packed: packed,
                           third: selected.3, prediction: selected.0.prediction)
        } catch { return missing("reference space exhausted") }
    }
    private func ccReply(_ text: String, _ status: String = "interaction") -> CVReply {
        CVReply(text: text, status: status, packed: nil, third: false,
                prediction: .from(correct: 0, total: 0))
    }
    private func ccRecord(_ pending: CCPending, response: String?, provenance: String, outcome: String) {
        var cc = state.continuous ?? CCState()
        if cc.interactions.count < 100_000 {
            cc.interactions.append(CCInteraction(raw: pending.raw, proposed: pending.proposed,
                                                 context: pending.context, userResponse: response,
                                                 provenance: provenance, outcome: outcome))
        }
        cc.pending = nil; state.continuous = cc
    }
    private func induceContext(raw: String, relation: String) -> Bool {
        let rows = (state.continuous?.contextEvidence ?? []).filter {
            $0.raw == raw && $0.label.relation == relation
        }
        let train = rows.filter { $0.split == .train }, validation = rows.filter { $0.split == .validation }
        let words = clWords(raw, area: 1)
        guard train.count >= 3, validation.count >= 2,
              !state.rules.contains(where: { $0.contextSource != nil && $0.relation == relation &&
                  $0.wordCount == words.count && $0.literals.allSatisfy { words[$0.key] == $0.value } }) else { return false }
        func value(_ snapshot: CDContext, _ field: String) -> String? {
            switch field {
            case "topic": snapshot.topic
            case "previousAnswer": snapshot.previousAnswer
            case "speaker": snapshot.speaker
            case "addressee": snapshot.addressee
            default: nil
            }
        }
        let fields = ["topic", "previousAnswer", "speaker", "addressee"].filter { field in
            train.allSatisfy { value($0.snapshot, field) == $0.label.first } &&
            validation.allSatisfy { value($0.snapshot, field) == $0.label.first }
        }
        guard fields.count == 1, let source = fields.first else { return false }
        guard !words.isEmpty, clWords(raw, area: 2) == words else { return false }
        var rule = CLRule(id: "text-rule-\(state.structuralGeneration + 1)", kind: .question,
                          wordCount: words.count,
                          literals: Dictionary(uniqueKeysWithValues: words.enumerated().map { ($0.offset, $0.element) }),
                          first: CLSlot(index: 0, prefix: "", suffix: ""), last: nil,
                          relation: relation, generation: state.structuralGeneration + 1,
                          validationCorrect: validation.count, validationTotal: validation.count)
        rule.contextSource = source
        state.rules.append(rule); state.structuralGeneration += 1
        var cc = state.continuous ?? CCState(); cc.capabilityCount += 1; state.continuous = cc
        return true
    }
    private func ccAccept(_ pending: CCPending, label: CLLabel, kind: CLKind,
                          response: String, correction: Bool) -> CVReply {
        let key = "\(kind.rawValue)|\(label.relation)"
        let prior = state.continuous?.evidenceCounts?[key] ??
            state.evidence.filter { $0.kind == kind && $0.label.relation == label.relation }.count
        let split: CLSplit = prior % 5 < 3 ? .train : .validation
        let cohort = prior / 5
        let example = CLExample(kind: kind, split: split, raw: pending.raw, label: label, cohort: cohort)
        guard conversation.state.development, state.evidence.count < 100_000 else {
            return missing("feedback cannot be recorded as evidence")
        }
        var factReply: CVReply? = nil
        if kind == .fact {
            factReply = conversation.learnTyped(subject: label.first, predicate: label.relation,
                                                object: label.last, source: pending.raw,
                                                provenance: correction ? "user-correction-via-interaction" : "user-confirmed-meaning",
                                                correction: correction)
            if factReply?.status == "unresolved" { return missing(factReply?.text ?? "typed learning failed") }
        }
        guard addEvidence(example) else { return missing("feedback cannot be recorded as evidence") }
        if kind == .fact {
            firstIndex = CLFactIndex(conversation.facts)
            secondIndex = CLFactIndex(Array(conversation.facts.reversed()))
            var cc = state.continuous ?? CCState()
            var context = cc.context ?? CDContext(); context.topic = label.first
            cc.context = context; state.continuous = cc
        } else if let snapshot = pending.contextSnapshot,
                  !pending.raw.contains(label.first) {
            var cc = state.continuous ?? CCState()
            cc.contextEvidence = (cc.contextEvidence ?? []) + [CDContextExample(raw: pending.raw,
                snapshot: snapshot, label: label, split: split)]
            state.continuous = cc
        }
        ccRecord(pending, response: response, provenance: "explicit-user-feedback",
                 outcome: factReply?.status ?? "meaning-evidence")
        if factReply?.status == "contradictory" { return missing("contradictory observation; say Actually with a correction") }
        var admitted = false
        if (prior + 1) % 5 == 0 {
            admitted = induction(kind: kind, relation: label.relation).0
            if !admitted && kind == .question { admitted = induceContext(raw: pending.raw, relation: label.relation) }
        }
        return ccReply("recorded user meaning for \(kind.rawValue); cohort=\(cohort) \(split.rawValue); " +
                       (admitted ? "admitted G generation \(state.structuralGeneration)" : "no new structural admission") +
                       (factReply?.status == "reported" ? "; observation recorded as user assertion" : ""), "evidence")
    }
    private func ccHandleOrdinary(_ line: String) -> CVReply {
        var cc = state.continuous ?? CCState()
        if cc.pending == nil, let id = cc.lastAnswerID,
           ["yes", "yes.", "correct", "correct.", "no", "no.", "evet", "hayır"].contains(line.lowercased()) {
            let positive = ["yes", "yes.", "correct", "correct.", "evet"].contains(line.lowercased())
            var summaries = cc.candidateSuccess ?? [:]
            var summary = summaries[id] ?? CDSuccess()
            summary.answerTotal += 1
            if positive { summary.answerCorrect += 1 }
            summaries[id] = summary
            cc.candidateSuccess = summaries; cc.lastAnswerID = nil; cc.lastAnswerValue = nil
            state.continuous = cc
            state.justifiedScore = summary.answerCorrect * 10_000 / summary.answerTotal
            return ccReply("recorded user answer feedback for \(id); task score=\(state.justifiedScore ?? 0) basis points; external truth unknown", "evidence")
        }
        if line.lowercased().hasPrefix("actually "),
           let label = ccExplainedFact(String(line.dropFirst(9))) {
            let reply = conversation.learnTyped(subject: label.first, predicate: label.relation,
                                                object: label.last, source: line,
                                                provenance: "explicit-user-world-correction", correction: true)
            firstIndex = CLFactIndex(conversation.facts)
            secondIndex = CLFactIndex(Array(conversation.facts.reversed()))
            if let pending = cc.pending {
                ccRecord(pending, response: line, provenance: "explicit-user-world-correction",
                         outcome: reply.status)
            } else {
                cc.interactions.append(CCInteraction(raw: line, proposed: nil,
                                                     context: conversation.state.context,
                                                     userResponse: line,
                                                     provenance: "explicit-user-world-correction",
                                                     outcome: reply.status))
                state.continuous = cc
            }
            return ccReply(reply.text, reply.status)
        }
        if let pending = cc.pending {
            let lower = line.lowercased()
            if ["yes", "yes.", "correct", "correct.", "evet", "evet."].contains(lower) {
                guard let proposed = pending.proposed, let kind = pending.kind else {
                    return missing("no justified interpretation to confirm; explain its meaning")
                }
                return ccAccept(pending, label: proposed, kind: kind, response: line, correction: false)
            }
            if ["no", "no.", "hayır", "hayır."].contains(lower) {
                ccRecord(pending, response: line, provenance: "explicit-user-rejection", outcome: "rejected")
                return ccReply("interpretation rejected; the observation was not committed")
            }
            if lower.hasPrefix("that means ") || lower.hasPrefix("i meant ") || lower.hasPrefix("that asks ") {
                let prefix = lower.hasPrefix("that means ") ? 11 : lower.hasPrefix("i meant ") ? 8 :
                    10
                let explanation = String(line.dropFirst(prefix))
                let question = lower.hasPrefix("that asks ")
                let label = question ? ccExplainedQuestion(explanation) : ccExplainedFact(explanation)
                guard let label else { return missing("meaning unclear; use a statement such as Ada's pet is Luna, or a question such as what is Ada's pet") }
                return ccAccept(pending, label: label, kind: question ? .question : .fact,
                                response: line, correction: false)
            }
            ccRecord(pending, response: nil, provenance: "no-user-feedback", outcome: "superseded")
            cc = state.continuous ?? CCState()
        }
        let questions = matchedRules(line, kind: .question)
        let facts = matchedRules(line, kind: .fact)
        if !questions.isEmpty && !facts.isEmpty { return missing("ambiguous statement and question interpretations") }
        if !questions.isEmpty { return answer(line) }
        if !facts.isEmpty {
            let interpretations = facts.compactMap { rule -> CLLabel? in
                let a = clApply(rule, raw: line, area: 1), b = clApply(rule, raw: line, area: 2)
                let c = a == b && a != nil ? nil : clApply(rule, raw: line, area: 3)
                return ccMajority(a, b, c)
            }
            guard let proposed = interpretations.first,
                  interpretations.count == facts.count,
                  interpretations.allSatisfy({ $0 == proposed }) else {
                return missing("ambiguous learned statement; no fact committed")
            }
            cc.pending = CCPending(raw: line, proposed: proposed, kind: .fact,
                                   context: conversation.state.context, contextSnapshot: cc.context)
            state.continuous = cc
            return ccReply("I read this as \(proposed.first)'s \(proposed.relation) is \(proposed.last). Is that right?")
        }
        cc.pending = CCPending(raw: line, proposed: nil, kind: nil,
                               context: conversation.state.context, contextSnapshot: cc.context)
        state.continuous = cc
        return missing("meaning unknown; explain with 'That means Ada's pet is Luna.' or 'That asks what is Ada's pet?'")
    }
    private func rawLearningTelemetry() -> String {
        let cc = state.continuous ?? CCState()
        let stats = cc.induction
        let coverage = stats?.winnerCoverage
        return "G=\(state.identity) structural=\(state.structuralGeneration) fact-revision=\(conversation.state.generation) " +
            "evidence-revision=\(cc.evidenceRevision) tokenizer-clock=\(conversation.tokenState.clock) " +
            "tokenizer-compositions=\(conversation.tokenState.compositions.count) capabilities=\(cc.capabilityCount) " +
            "mode=\(cc.enabled) interactions=\(cc.interactions.count) pending=\(cc.pending != nil) " +
            "explored-proposals=\(cc.exploredProposals) proposals=\(stats?.proposals ?? 0) " +
            "coverage=\(coverage?.coverageBasisPoints.map(String.init) ?? "unknown") " +
            "conditional-accuracy=\(coverage?.conditionalBasisPoints.map(String.init) ?? "unknown") " +
            "full-accuracy=\(coverage?.fullBasisPoints.map(String.init) ?? "unknown") " +
            "cross-cohort-conflict=\(coverage?.crossCohortConflict ?? false) " +
            "eligible=\(stats?.eligible.joined(separator: ",") ?? "") " +
            "incomplete-induction=\(stats?.truncated ?? false) " +
            "relationship-versions=\((cc.relationshipHistory ?? []).count) " +
            "completed-cohorts=\((cc.completedCohorts ?? [:]).values.reduce(0) { $0 + $1.count }) " +
            "context-topic=\(cc.context?.topic ?? "unknown") previous-answer=\(cc.context?.previousAnswer ?? "unknown") " +
            "candidate-feedback=\((cc.candidateSuccess ?? [:]).count)"
    }
    private func rawStatusTelemetry() -> String {
        "G=\(state.identity) structural-generation=\(state.structuralGeneration) fact-revision=\(conversation.state.generation) rules=\(state.rules.count) indexed-facts=\(firstIndex.count) temporary-references=0 continuous=\(state.continuous?.enabled ?? false)"
    }
    private func handleCommand(_ id: PHSCommandID, arg: String, rawTelemetryDefault: Bool) throws -> (CVReply, Bool) {
        switch id {
        case .help:
            if arg.isEmpty {
                return (CVReply(text: PHSCommandRegistry.renderHelp(includeStructural: true),
                                status: "help", packed: nil, third: false,
                                prediction: .from(correct: 0, total: 0)), false)
            }
            guard let spec = PHSCommandRegistry.find(arg, includeStructural: true) else {
                return (missing("unknown command '\(arg)'. Type /help to see available commands."), false)
            }
            return (CVReply(text: PHSCommandRegistry.renderCommandHelp(spec),
                            status: "help", packed: nil, third: false,
                            prediction: .from(correct: 0, total: 0)), false)
        case .contextReset:
            guard arg.isEmpty else {
                return (missing("/reset-context takes no arguments (type /help context reset for details)."), false)
            }
            var cc = state.continuous ?? CCState()
            cc.context = CDContext()
            cc.pending = nil
            state.continuous = cc
            conversation.resetContext()
            return (ccReply("context reset; cleared topic, pending confirmation, and pronoun context", "control"), false)
        case .continuous:
            let mode = arg.lowercased()
            guard mode == "on" || mode == "off" else {
                return (missing("missing or invalid argument for /continuous. Usage: /continuous on|off (type /help continuous for details)."), false)
            }
            guard conversation.state.development || mode == "off" else {
                return (missing("development mode is off"), false)
            }
            var cc = state.continuous ?? CCState()
            cc.enabled = mode == "on"
            if !cc.enabled { cc.pending = nil }
            state.continuous = cc
            return (ccReply(cc.enabled ? "continuous learning enabled; interpretations require user feedback" :
                            "continuous learning disabled"), false)
        case .learning:
            guard let parsed = PHSCommandRegistry.extractRawFlag(arg, allowRemaining: false) else {
                return (missing("invalid arguments for /learning. Usage: /learning [--raw] (type /help learning for details)."), false)
            }
            let useRaw = parsed.raw || rawTelemetryDefault
            let text = useRaw ? rawLearningTelemetry() :
                PHSCommandRegistry.formatLearningSummary(
                    identity: state.identity,
                    structuralGeneration: state.structuralGeneration,
                    factRevision: conversation.state.generation,
                    cc: state.continuous ?? CCState()
                )
            return (ccReply(text, "learning"), false)
        case .teach:
            guard !arg.isEmpty else {
                return (missing("missing arguments for /teach. Usage: /teach fact|train|raw|subject|predicate|object (type /help teach for details)."), false)
            }
            let fields = arg.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            guard fields.count == 6, let kind = CLKind(rawValue: fields[0]),
                  let split = CLSplit(rawValue: fields[1]),
                  addEvidence(CLExample(kind: kind, split: split, raw: fields[2],
                                        label: CLLabel(first: fields[3], relation: fields[4], last: fields[5]))) else {
                return (missing("teach format: kind|train/validation|raw|first|relation|last (type /help teach for details)."), false)
            }
            return (CVReply(text: "recorded supervised \(kind.rawValue) example", status: "evidence",
                            packed: nil, third: false, prediction: .from(correct: 0, total: 0)), false)
        case .induce:
            let fields = arg.split(separator: " ", maxSplits: 1).map(String.init)
            guard fields.count == 2, let kind = CLKind(rawValue: fields[0]), !fields[1].isEmpty else {
                return (missing("induce format: /induce fact|question <relation> (type /help induce for details)."), false)
            }
            let result = induction(kind: kind, relation: fields[1])
            return (CVReply(text: result.0 ? "admitted structural generation \(state.structuralGeneration)" : "insufficient or invalid independent evidence",
                            status: result.0 ? "structural" : "unresolved", packed: nil,
                            third: false, prediction: .from(correct: 0, total: 0)), false)
        case .observe:
            guard !arg.isEmpty else {
                return (missing("missing statement for /observe. Usage: /observe <raw statement> (type /help observe for details)."), false)
            }
            return (observe(arg), false)
        case .trace:
            guard let parsed = PHSCommandRegistry.extractRawFlag(arg, allowRemaining: true),
                  !parsed.remaining.isEmpty else {
                return (missing("missing question for /trace. Usage: /trace <question> [--raw] (type /help trace for details)."), false)
            }
            _ = answer(parsed.remaining)
            let useRaw = parsed.raw || rawTelemetryDefault
            let trace = useRaw ? (lastTrace?.display() ?? "unresolved: no trace") :
                (lastTrace?.summary() ?? "unresolved: no trace")
            return (CVReply(text: trace, status: "trace", packed: nil, third: false,
                            prediction: .from(correct: 0, total: 0)), false)
        case .status:
            guard let parsed = PHSCommandRegistry.extractRawFlag(arg, allowRemaining: false) else {
                return (missing("invalid arguments for /status. Usage: /status [--raw] (type /help status for details)."), false)
            }
            let useRaw = parsed.raw || rawTelemetryDefault
            let text = useRaw ? rawStatusTelemetry() :
                PHSCommandRegistry.formatStructuralStatusSummary(
                    identity: state.identity,
                    development: conversation.state.development,
                    continuous: state.continuous?.enabled ?? false,
                    rulesCount: state.rules.count,
                    structuralGeneration: state.structuralGeneration,
                    indexedFacts: firstIndex.count,
                    factRevision: conversation.state.generation
                )
            return (CVReply(text: text, status: "status", packed: nil, third: false,
                            prediction: .from(correct: 0, total: 0)), false)
        case .save:
            guard !arg.isEmpty else {
                return (missing("missing file path for /save. Usage: /save <file> (type /help save for details)."), false)
            }
            try snapshot().write(to: URL(fileURLWithPath: arg), options: .atomic)
            return (CVReply(text: "structural state saved", status: "saved", packed: nil, third: false,
                            prediction: .from(correct: 0, total: 0)), false)
        case .load:
            guard !arg.isEmpty else {
                return (missing("missing file path for /load. Usage: /load <file> (type /help load for details)."), false)
            }
            let restored = try CLRuntime(restoring: Data(contentsOf: URL(fileURLWithPath: arg)))
            conversation = restored.conversation; state = restored.state
            firstIndex = restored.firstIndex; secondIndex = restored.secondIndex
            evidenceBuckets = restored.evidenceBuckets
            lastTrace = nil
            return (CVReply(text: "structural state loaded", status: "loaded", packed: nil, third: false,
                            prediction: .from(correct: 0, total: 0)), false)
        case .development:
            let mode = arg.lowercased()
            guard mode == "on" || mode == "off" else {
                return (missing("missing or invalid argument for /development. Usage: /development on|off (type /help development for details)."), false)
            }
            let result = try conversation.handle("/development \(mode)")
            if mode == "off" {
                var cc = state.continuous ?? CCState(); cc.enabled = false; cc.pending = nil; state.continuous = cc
            }
            return result
        case .learn:
            guard !arg.isEmpty else {
                return (missing("missing statement for /learn. Usage: /learn <statement> (type /help learn for details)."), false)
            }
            let before = conversation.facts.count
            let result = try conversation.handle("/learn \(arg)")
            if conversation.facts.count != before {
                firstIndex = CLFactIndex(conversation.facts)
                secondIndex = CLFactIndex(Array(conversation.facts.reversed()))
            }
            return result
        case .feedback:
            guard !arg.isEmpty else {
                return (missing("missing statement for /feedback. Usage: /feedback <statement> (type /help feedback for details)."), false)
            }
            let result = try conversation.handle("/feedback \(arg)")
            firstIndex = CLFactIndex(conversation.facts)
            secondIndex = CLFactIndex(Array(conversation.facts.reversed()))
            return result
        case .ask:
            guard !arg.isEmpty else {
                return (missing("missing query for /ask. Usage: /ask <entity>|<relation>[|<relation>...] (type /help ask for details)."), false)
            }
            let segments = arg.split(separator: "|", omittingEmptySubsequences: false)
                .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            guard (2...5).contains(segments.count), segments.allSatisfy({ !$0.isEmpty }) else {
                return (missing("invalid /ask syntax. Usage: /ask <entity>|<relation>[|<relation>...] (type /help ask for details)."), false)
            }
            return try conversation.handle("/ask \(arg)")
        case .exit:
            guard arg.isEmpty else {
                return (missing("/exit takes no arguments (type /help exit for details)."), false)
            }
            return try conversation.handle("/exit")
        }
    }
    func handle(_ input: String, rawTelemetryDefault: Bool = false) throws -> (CVReply, Bool) {
        let line = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if line.hasPrefix("/") {
            switch PHSCommandRegistry.parse(line) {
            case .command(let id, let arg):
                return try handleCommand(id, arg: arg, rawTelemetryDefault: rawTelemetryDefault)
            case .error(let message):
                return (missing(message), false)
            }
        }
        if state.continuous?.enabled == true && conversation.state.development {
            return (ccHandleOrdinary(line), false)
        }
        if !matchedRules(line, kind: .question).isEmpty { return (answer(line), false) }
        return try conversation.handle(line)
    }
}
func structuralChatCLI() {
    let engine = CLRuntime()
    let interactive = isatty(STDIN_FILENO) != 0
    if interactive {
        print("PHS V0.1 experimental text relationships.")
        print("Try: /development on, then /learn Ada's pet is Luna., then What is Ada's pet?")
        print("Type /help for commands or /exit to quit.")
    } else {
        print("PHS V0.1 experimental text relationships. /help for supervised pattern commands; unsupported inputs remain unresolved.")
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
        } catch { print("PHS [unresolved]: \(cvFormatCLIError(error))") }
    }
}
