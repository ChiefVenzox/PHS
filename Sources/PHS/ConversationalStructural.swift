import CryptoKit
import Foundation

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
    let generation: Int
    let validationCorrect: Int
    let validationTotal: Int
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
func clApply(_ rule: CLRule, raw: String, area: Int) -> CLLabel? {
    let words = clWords(raw, area: area)
    guard words.count == rule.wordCount, words.indices.contains(rule.first.index),
          rule.literals.allSatisfy({ words[$0.key] == $0.value }),
          let first = clExtract(words[rule.first.index], slot: rule.first) else { return nil }
    if rule.kind == .fact {
        guard let slot = rule.last, words.indices.contains(slot.index),
              let last = clExtract(words[slot.index], slot: slot) else { return nil }
        return CLLabel(first: first, relation: rule.relation, last: last)
    }
    return CLLabel(first: first, relation: rule.relation, last: "")
}
private func clCandidates(_ examples: [CLExample], kind: CLKind, relation: String) -> [CLRule] {
    guard examples.count >= 3, let sample = examples.first else { return [] }
    let words = clWords(sample.raw, area: 1)
    guard (2...12).contains(words.count) else { return [] }
    var candidates: [CLRule] = []
    for firstIndex in words.indices {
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
    func display() -> String {
        "G=\(identity) structural-generation=\(generation) applicable=\(applicable.joined(separator: ",")) " +
        "predicted-interpretation-before=\(predictions.joined(separator: ",")) " +
        "areas=[\(area1)|\(area2)|\(area3)] actual-score=\(actualScore) " +
        "alternatives=\(alternatives.joined(separator: ",")) exploration-bp=\(explorationRate.map(String.init) ?? "unknown") outcome=\(outcome)"
    }
}
final class CLRuntime {
    private(set) var conversation: CVEngine
    private(set) var state: CLState
    private var firstIndex: CLFactIndex
    private var secondIndex: CLFactIndex
    private(set) var lastTrace: CLTrace?
    init() {
        conversation = CVEngine()
        state = CLState(format: "PHS-V0.1-Text-IR-1", identity: conversation.state.identity,
                        structuralGeneration: 0, rules: [], evidence: [], nextReference: 1,
                        random: ARandom(state: 0x13579bdf), draws: 0, failures: 0,
                        justifiedScore: nil, lastValidationWinner: nil,
                        lastValidationEligible: [])
        firstIndex = CLFactIndex([]); secondIndex = CLFactIndex([])
    }
    init(restoring data: Data) throws {
        guard data.count >= 40, Array(data.prefix(4)) == [80, 72, 67, 76] else { throw CVError.invalid }
        let length = data[4..<8].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        guard Int(length) == data.count - 40 else { throw CVError.invalid }
        let payload = Data(data[8..<(8 + Int(length))])
        guard Data(SHA256.hash(data: payload)) == Data(data.suffix(32)) else { throw CVError.checksum }
        let envelope = try JSONDecoder().decode(CLEnvelope.self, from: payload)
        conversation = try CVEngine(restoring: envelope.conversational)
        state = envelope.structural
        firstIndex = CLFactIndex(conversation.facts)
        secondIndex = CLFactIndex(Array(conversation.facts.reversed()))
        guard state.format == "PHS-V0.1-Text-IR-1", state.identity == conversation.state.identity,
              state.structuralGeneration >= 0, state.nextReference >= 1,
              state.nextReference <= UInt64(UInt32.max), state.draws >= 0, state.failures >= 0,
              state.rules.count <= 1000, state.evidence.count <= 100_000,
              Set(state.rules.map(\.id)).count == state.rules.count,
              state.rules.allSatisfy({ $0.generation <= state.structuralGeneration &&
                  $0.validationCorrect <= $0.validationTotal && $0.validationTotal >= 2 }) else { throw CVError.invalid }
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
              clWords(example.raw, area: 1).count <= 12 else { return false }
        state.evidence.append(example)
        return true
    }
    func setJustifiedScoreForExperiment(_ score: Int?) { state.justifiedScore = score }
    func induction(kind: CLKind, relation: String) -> (Bool, Int, Int) {
        guard conversation.state.development else { return (false, 0, 0) }
        let train = state.evidence.filter { $0.kind == kind && $0.split == .train && $0.label.relation == relation }
        let validation = state.evidence.filter { $0.kind == kind && $0.split == .validation && $0.label.relation == relation }
        guard train.count >= 3, validation.count >= 2 else { state.failures += 1; return (false, 0, 0) }
        var candidates: [CLRule] = []
        for i in 0..<(train.count - 2) {
            for j in (i + 1)..<(train.count - 1) {
                for k in (j + 1)..<train.count {
                    candidates.append(contentsOf: clCandidates([train[i], train[j], train[k]], kind: kind, relation: relation))
                }
            }
        }
        candidates = candidates.filter { candidate in
            !state.rules.contains { old in old.kind == candidate.kind && old.relation == candidate.relation &&
                old.wordCount == candidate.wordCount && old.literals == candidate.literals &&
                old.first == candidate.first && old.last == candidate.last }
        }
        let constructed = candidates.count
        let rate = APolicy().rate(mode: true, scoreBasisPoints: state.justifiedScore,
                                  failures: state.failures)
        if let rate, rate > 0 {
            let draw = state.random.basisPointDraw(); state.draws += 1
            if draw < rate { candidates.reverse() } // proposal investigation order only
        }
        var evaluated = 0
        var scored: [(name: String, rule: CLRule, correct: Int, total: Int)] = []
        for (index, candidate) in candidates.enumerated() {
            var correct = 0
            let applicableValidation = validation.filter { clApply(candidate, raw: $0.raw, area: 1) != nil }
            guard applicableValidation.count >= 2 else { continue }
            for example in applicableValidation {
                // Separate raw-text traversals; truth comes from held-out labels.
                let a = clApply(candidate, raw: example.raw, area: 1)
                let b = clApply(candidate, raw: example.raw, area: 2)
                evaluated += 2
                if a == example.label && b == example.label { correct += 1 }
            }
            scored.append(("proposal-\(index)", candidate, correct, applicableValidation.count))
        }
        let scores = Dictionary(uniqueKeysWithValues: scored.map {
            ($0.name, Score(Int64($0.correct * 100), Int64($0.total)))
        })
        guard case .selected(let winner, let eligible) = selectIfAvailable(scores),
              let chosen = scored.first(where: { $0.name == winner }) else {
            state.failures += 1; return (false, constructed, evaluated)
        }
        state.lastValidationWinner = winner
        state.lastValidationEligible = eligible
        guard chosen.correct == chosen.total else { state.failures += 1; return (false, constructed, evaluated) }
        let candidate = chosen.rule
        let rule = CLRule(id: "text-rule-\(state.structuralGeneration + 1)", kind: kind,
                          wordCount: candidate.wordCount, literals: candidate.literals,
                          first: candidate.first, last: candidate.last, relation: relation,
                          generation: state.structuralGeneration + 1,
                          validationCorrect: chosen.correct, validationTotal: chosen.total)
        state.rules.append(rule)
        state.structuralGeneration += 1
        state.failures = 0
        return (true, constructed, evaluated)
    }
    private func matchedRules(_ raw: String, kind: CLKind) -> [CLRule] {
        state.rules.filter { $0.kind == kind && clApply($0, raw: raw, area: 1) != nil }
    }
    func observe(_ raw: String) -> CVReply {
        guard conversation.state.development else { return missing("development mode is off") }
        let applicable = matchedRules(raw, kind: .fact)
        guard applicable.count == 1, let rule = applicable.first else { return missing("no unique learned fact relationship") }
        let a = clApply(rule, raw: raw, area: 1), b = clApply(rule, raw: raw, area: 2)
        let c = a == b ? nil : clApply(rule, raw: raw, area: 3)
        let label = a == b ? a : (a == c ? a : b == c ? b : nil)
        guard let label, !label.first.contains(" "), !label.relation.contains(" "),
              !label.last.contains(" ") else { return missing("ambiguous or unsupported extracted fact") }
        let before = conversation.facts.count
        let reply = conversation.learn("\(label.first)'s \(label.relation) is \(label.last).")
        if conversation.facts.count > before, let fact = conversation.facts.last {
            firstIndex.insert(fact); secondIndex.insert(fact)
        }
        return CVReply(text: reply.status == "reported" ? "acquired via \(rule.id): \(label.first)|\(label.relation)|\(label.last)" : reply.text,
                       status: reply.status, packed: nil, third: c != nil, prediction: rule.prediction)
    }
    private func missing(_ reason: String) -> CVReply {
        CVReply(text: "unresolved: \(reason)", status: "unresolved", packed: nil,
                third: false, prediction: .from(correct: 0, total: 0))
    }
    private func evaluate(_ label: CLLabel, area: Int) -> String? {
        let path = label.relation.split(separator: ">").map(String.init)
        guard (1...4).contains(path.count) else { return nil }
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
        let applicable = matchedRules(raw, kind: .question)
        let rate = APolicy().rate(mode: conversation.state.development,
                                  scoreBasisPoints: state.justifiedScore, failures: state.failures)
        let predictions = applicable.map { "\($0.id):\($0.prediction.basisPoints.map(String.init) ?? "unknown")±800" }
        var alternatives: [String] = []
        for rule in applicable.prefix(4) {
            guard let a = clApply(rule, raw: raw, area: 1),
                  let b = clApply(rule, raw: raw, area: 2) else { continue }
            let parsed = a == b ? a : (clApply(rule, raw: raw, area: 3) == a ? a : nil)
            guard let parsed else { alternatives.append(rule.id + ":parser-disagreement"); continue }
            // Prediction and applicability are captured before graph execution.
            let one = evaluate(parsed, area: 1)
            let two = evaluate(parsed, area: 2)
            let three = one == two && one != nil ? nil : evaluate(parsed, area: 3)
            let consensus = one == two ? one : (one == three ? one : two == three ? two : nil)
            guard let consensus else { alternatives.append(rule.id + ":unresolved"); continue }
            guard state.nextReference <= UInt64(UInt32.max) - 2 else { return missing("reference space exhausted") }
            var arena = CVArena(next: state.nextReference)
            do {
                let id1 = try arena.store(CVResult(domain: "text", text: one ?? ""), area: 1, computation: state.nextReference)
                let id2 = try arena.store(CVResult(domain: "text", text: two ?? ""), area: 2, computation: state.nextReference + 1)
                let packed = cvPack(id1, id2)
                guard cvResolvePair(packed, in: arena) != nil else { return missing("reference integrity") }
                if let three { _ = try arena.store(CVResult(domain: "text", text: three), area: 3, computation: state.nextReference + 2) }
                state.nextReference = arena.next // old references are never reused; arena is query scoped
                lastTrace = CLTrace(identity: state.identity, generation: state.structuralGeneration,
                                    applicable: applicable.map(\.id), predictions: predictions,
                                    area1: one ?? "unresolved", area2: two ?? "unresolved",
                                    area3: three ?? "not-run", actualScore: "unknown",
                                    alternatives: alternatives, explorationRate: rate,
                                    outcome: consensus)
                return CVReply(text: consensus, status: "reported-from-\(rule.id)", packed: packed,
                               third: three != nil, prediction: rule.prediction)
            } catch { return missing("reference space exhausted") }
        }
        lastTrace = CLTrace(identity: state.identity, generation: state.structuralGeneration,
                            applicable: applicable.map(\.id), predictions: predictions,
                            area1: "unresolved", area2: "unresolved", area3: "unresolved",
                            actualScore: "unknown", alternatives: alternatives,
                            explorationRate: rate, outcome: "unresolved")
        return missing("no applicable verified text relationship")
    }
    func handle(_ input: String) throws -> (CVReply, Bool) {
        let line = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if line.hasPrefix("/teach ") {
            let fields = String(line.dropFirst(7)).split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            guard fields.count == 6, let kind = CLKind(rawValue: fields[0]),
                  let split = CLSplit(rawValue: fields[1]),
                  addEvidence(CLExample(kind: kind, split: split, raw: fields[2],
                                        label: CLLabel(first: fields[3], relation: fields[4], last: fields[5]))) else {
                return (missing("teach format: kind|train/validation|raw|first|relation|last"), false)
            }
            return (CVReply(text: "recorded supervised \(kind.rawValue) example", status: "evidence",
                            packed: nil, third: false, prediction: .from(correct: 0, total: 0)), false)
        }
        if line.hasPrefix("/induce ") {
            let fields = String(line.dropFirst(8)).split(separator: " ", maxSplits: 1).map(String.init)
            guard fields.count == 2, let kind = CLKind(rawValue: fields[0]) else { return (missing("induce format: kind relation"), false) }
            let result = induction(kind: kind, relation: fields[1])
            return (CVReply(text: result.0 ? "admitted structural generation \(state.structuralGeneration)" : "unresolved: insufficient or invalid independent evidence",
                            status: result.0 ? "structural" : "unresolved", packed: nil,
                            third: false, prediction: .from(correct: 0, total: 0)), false)
        }
        if line.hasPrefix("/observe ") { return (observe(String(line.dropFirst(9))), false) }
        if line.hasPrefix("/trace ") {
            _ = answer(String(line.dropFirst(7)))
            let trace = lastTrace?.display() ?? "unresolved: no trace"
            return (CVReply(text: trace, status: "trace", packed: nil, third: false,
                            prediction: .from(correct: 0, total: 0)), false)
        }
        if line == "/status" {
            return (CVReply(text: "G=\(state.identity) structural-generation=\(state.structuralGeneration) fact-revision=\(conversation.state.generation) rules=\(state.rules.count) indexed-facts=\(firstIndex.count) temporary-references=0",
                            status: "status", packed: nil, third: false,
                            prediction: .from(correct: 0, total: 0)), false)
        }
        if line == "/help" {
            return (CVReply(text: "/teach fact|train|raw|subject|predicate|object; /teach question|validation|raw|start|path|; /induce fact predicate; /induce question path; /observe raw; /trace question; historical /learn, /feedback, /save, /load, /development on|off, /exit",
                            status: "help", packed: nil, third: false,
                            prediction: .from(correct: 0, total: 0)), false)
        }
        if line.hasPrefix("/save ") {
            try snapshot().write(to: URL(fileURLWithPath: String(line.dropFirst(6))), options: .atomic)
            return (CVReply(text: "structural state saved", status: "saved", packed: nil, third: false,
                            prediction: .from(correct: 0, total: 0)), false)
        }
        if line.hasPrefix("/load ") {
            let restored = try CLRuntime(restoring: Data(contentsOf: URL(fileURLWithPath: String(line.dropFirst(6)))))
            conversation = restored.conversation; state = restored.state
            firstIndex = restored.firstIndex; secondIndex = restored.secondIndex
            return (CVReply(text: "structural state loaded", status: "loaded", packed: nil, third: false,
                            prediction: .from(correct: 0, total: 0)), false)
        }
        if line.hasPrefix("/") {
            let before = conversation.facts.count
            let result = try conversation.handle(line)
            if conversation.facts.count != before || line.hasPrefix("/feedback ") || line.hasPrefix("/load ") {
                firstIndex = CLFactIndex(conversation.facts)
                secondIndex = CLFactIndex(Array(conversation.facts.reversed()))
            }
            return result
        }
        if !matchedRules(line, kind: .question).isEmpty { return (answer(line), false) }
        return try conversation.handle(line)
    }
}
func structuralChatCLI() {
    let engine = CLRuntime()
    print("PHS V0.1 experimental text relationships. /help for supervised pattern commands; unsupported inputs remain unresolved.")
    while let line = readLine() {
        do {
            let (reply, done) = try engine.handle(line)
            print("PHS [\(reply.status)]: \(reply.text)")
            if done { break }
        } catch { print("PHS [unresolved]: state operation failed (\(error))") }
    }
}
