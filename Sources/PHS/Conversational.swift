import CryptoKit
import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

// Isolated V0.1 conversational research. Grammar rules below are explicit
// finite parsers; they are not a learned language model or original Delta_PHS.
enum CVSnapshotFormat: String, Sendable {
    case phcl = "PHCL"
    case phcn = "PHCN"
    case phse = "PHSE"

    var label: String {
        switch self {
        case .phcl: return "PHCL (structural chat snapshot)"
        case .phcn: return "PHCN (conversational snapshot)"
        case .phse: return "PHSE (whole-engine snapshot)"
        }
    }

    static func detect(from data: Data) -> (known: CVSnapshotFormat?, rawHeader: String?) {
        guard data.count >= 4 else { return (nil, nil) }
        let bytes = Array(data.prefix(4))
        switch bytes {
        case [80, 72, 67, 76]: return (.phcl, "PHCL")
        case [80, 72, 67, 78]: return (.phcn, "PHCN")
        case [0x50, 0x48, 0x53, 0x45]: return (.phse, "PHSE")
        default:
            let printable = bytes.allSatisfy { (0x20...0x7E).contains($0) }
            let raw = printable
                ? String(decoding: bytes, as: UTF8.self)
                : bytes.map { String(format: "%02X", $0) }.joined(separator: " ")
            return (nil, raw)
        }
    }
}

enum CVError: Error, CustomStringConvertible {
    case invalid
    case exhausted
    case checksum
    case formatMismatch(expected: CVSnapshotFormat, actual: CVSnapshotFormat?, rawHeader: String?)
    case truncatedSnapshot(expected: CVSnapshotFormat, actualBytes: Int, expectedBytes: Int?)
    case checksumMismatch(format: CVSnapshotFormat)
    case corruptedPayload(format: CVSnapshotFormat, detail: String)
    case invalidState(format: CVSnapshotFormat, detail: String)

    var description: String {
        cvFormatCLIError(self)
    }
}

func cvFormatCLIError(_ error: Error) -> String {
    if let cvError = error as? CVError {
        switch cvError {
        case .formatMismatch(let expected, let actual, let rawHeader):
            if let actual {
                let consumer = expected == .phcl ? "structural chat" : "conversational engine"
                return "incompatible snapshot format: detected \(actual.label), but \(consumer) requires a \(expected.rawValue) snapshot. Load a \(expected.rawValue) file or create one with /save <file>."
            }
            return "unrecognized snapshot format (header '\(rawHeader ?? "unknown")'); expected \(expected.label). Verify the file path or create a snapshot with /save <file>."
        case .truncatedSnapshot(let expected, let actualBytes, let expectedBytes):
            if let expectedBytes {
                if actualBytes < expectedBytes {
                    return "truncated \(expected.rawValue) snapshot (\(actualBytes) bytes read, expected \(expectedBytes) bytes). Verify the file finished writing or restore from a backup."
                }
                return "malformed \(expected.rawValue) snapshot size (\(actualBytes) bytes read, header declares \(expectedBytes) bytes). Verify the file is an unmodified \(expected.rawValue) snapshot."
            }
            return "truncated \(expected.rawValue) snapshot (\(actualBytes) bytes). Verify the file is complete or restore from a backup."
        case .checksumMismatch(let format):
            return "checksum mismatch in \(format.rawValue) snapshot: file content is corrupted or modified. Restore from an intact backup or save a fresh snapshot with /save <file>."
        case .corruptedPayload(let format, let detail):
            return "corrupted \(format.rawValue) snapshot payload (\(detail)). Restore from an intact backup or save a fresh snapshot with /save <file>."
        case .invalidState(let format, let detail):
            return "invalid \(format.rawValue) snapshot state (\(detail)). Ensure the snapshot was created by a compatible PHS version."
        case .checksum:
            return "snapshot checksum mismatch: file content is corrupted or modified. Restore from an intact backup or save a fresh snapshot with /save <file>."
        case .exhausted:
            return "snapshot or reference capacity exceeded. Start a new session or trim stored state before retrying."
        case .invalid:
            return "invalid snapshot or runtime state. Verify the file format and retry."
        }
    }
    if let persistError = error as? EnginePersistenceError {
        switch persistError {
        case .malformed:
            return "malformed engine snapshot file. Verify the snapshot file and retry."
        case .unsupportedVersion:
            return "unsupported engine snapshot version. Use a snapshot created by a compatible PHS version."
        case .checksumMismatch:
            return "engine snapshot checksum mismatch: file content is corrupted or modified. Restore from an intact backup."
        case .invalidState:
            return "invalid engine snapshot state. Ensure the snapshot was created by a compatible PHS version."
        case .unavailableBackend:
            return "required compute backend is unavailable on this machine."
        }
    }
    let nsError = error as NSError
    let path = (nsError.userInfo[NSFilePathErrorKey] as? String)
        ?? (nsError.userInfo[NSURLErrorKey] as? URL)?.path
    let pathSuffix = path.map { " '\($0)'" } ?? ""
    if let posix = (error as? POSIXError) ?? (nsError.userInfo[NSUnderlyingErrorKey] as? POSIXError) {
        switch posix.code {
        case .ENOENT:
            return "file or directory not found\(pathSuffix). Check the path and retry."
        case .EACCES, .EPERM:
            return "permission denied\(pathSuffix). Check file or directory permissions and retry."
        case .EISDIR:
            return "path\(pathSuffix) is a directory, not a file. Specify a file path such as /save state.phcl or /load state.phcl."
        case .ENOTDIR:
            return "a path component\(pathSuffix) is not a directory. Check the path and retry."
        case .ENOSPC:
            return "insufficient disk space\(pathSuffix). Free disk space and retry."
        case .EROFS:
            return "filesystem is read-only\(pathSuffix). Choose a writable path."
        default:
            break
        }
    }
    if let cocoa = error as? CocoaError {
        switch cocoa.code {
        case .fileReadNoSuchFile, .fileNoSuchFile:
            return "file not found\(pathSuffix). Check the path and retry with /load <file>."
        case .fileReadNoPermission:
            return "permission denied while reading\(pathSuffix). Check file permissions and retry."
        case .fileWriteNoPermission:
            return "permission denied while writing\(pathSuffix). Choose a writable path for /save <file>."
        case .fileWriteOutOfSpace:
            return "insufficient disk space while saving\(pathSuffix). Free disk space and retry /save <file>."
        case .fileWriteInvalidFileName:
            return "invalid file path\(pathSuffix). Provide a valid path such as /save state.phcl."
        case .fileReadCorruptFile, .fileReadUnknown:
            return "could not read file\(pathSuffix). Verify the path points to a readable file (not a directory)."
        case .fileWriteUnknown:
            return "could not write file\(pathSuffix). Verify the parent directory exists and is writable."
        default:
            return "file operation failed\(pathSuffix): \(cocoa.localizedDescription). Check the path and permissions."
        }
    }
    if error is EncodingError {
        return "failed to encode snapshot data. Retry or inspect the current session state."
    }
    if error is DecodingError {
        return "corrupted snapshot payload: JSON structure could not be decoded. Restore from an intact backup or save a new snapshot."
    }
    return "operation failed: \(error.localizedDescription). Check the command arguments and retry."
}

enum CVEvaluationOutcome: Equatable, Sendable {
    case resolved(CVResult)
    case missingFact(subject: String, predicate: String, inverse: Bool)
    case conflictingFacts(subject: String, predicate: String, inverse: Bool, values: [String])
    case cyclicPath(subject: String, predicate: String)
}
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
    init() {
        tokenizer = Tokenizer()
        state = CVState(format: "PHS-V0.1-Conversation-1", identity: "G-conversation-1",
                        generation: 0, facts: [], tokenizer: tokenizer.persistentState,
                        context: nil, development: false, random: ARandom(state: 1),
                        failures: 0, draws: 0, arena: CVArena(), computation: 0,
                        verifiedCorrect: 0, verifiedTotal: 0)
    }
    init(restoring data: Data) throws {
        guard data.count >= 4 else {
            throw CVError.truncatedSnapshot(expected: .phcn, actualBytes: data.count, expectedBytes: 40)
        }
        let detected = CVSnapshotFormat.detect(from: data)
        guard detected.known == .phcn else {
            throw CVError.formatMismatch(expected: .phcn, actual: detected.known, rawHeader: detected.rawHeader)
        }
        guard data.count >= 40 else {
            throw CVError.truncatedSnapshot(expected: .phcn, actualBytes: data.count, expectedBytes: 40)
        }
        let length = data[4..<8].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        guard Int(length) == data.count - 40 else {
            throw CVError.truncatedSnapshot(expected: .phcn, actualBytes: data.count, expectedBytes: Int(length) + 40)
        }
        let payload = Data(data[8..<(8 + Int(length))])
        guard Data(SHA256.hash(data: payload)) == Data(data.suffix(32)) else {
            throw CVError.checksumMismatch(format: .phcn)
        }
        let saved: CVState
        do { saved = try JSONDecoder().decode(CVState.self, from: payload) }
        catch { throw CVError.corruptedPayload(format: .phcn, detail: "JSON payload is invalid") }
        guard saved.format == "PHS-V0.1-Conversation-1", saved.identity == "G-conversation-1",
              saved.generation >= 0, saved.facts.count <= 100_000, saved.arena.valid(),
              saved.arena.entries.values.allSatisfy({ $0.computation <= saved.computation }),
              saved.verifiedTotal >= saved.verifiedCorrect, saved.verifiedCorrect >= 0,
              saved.failures >= 0, saved.draws >= 0 else {
            throw CVError.invalidState(format: .phcn, detail: "conversational state invariants failed")
        }
        do { tokenizer = try Tokenizer(restoring: saved.tokenizer) }
        catch { throw CVError.invalidState(format: .phcn, detail: "tokenizer state invariants failed") }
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
    func learn(_ input: String, correction: Bool = false) -> CVReply {
        guard state.development else { return unresolved("development mode is off") }
        guard let (subject, predicate, object) = cvParseFact(input) else { return unresolved("unsupported statement grammar") }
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
            return CVReply(text: "contradictory user observations", status: "contradictory",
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
            return CVReply(text: "contradictory user observations", status: "contradictory",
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
        CVReply(text: reason, status: "unresolved", packed: nil,
                third: false, prediction: prediction())
    }
    private func evaluate(_ query: CVQuery, area: Int) -> CVEvaluationOutcome {
        var current = query.start
        let active = state.facts.filter(\.active)
        if query.inverse {
            let predicate = query.path[0]
            let matches: [CVFact]
            if area == 1 { matches = active.filter { cvKey($0.predicate) == cvKey(predicate) && cvKey($0.object) == cvKey(current) } }
            else if area == 2 { matches = active.reversed().filter { cvKey($0.object) == cvKey(current) && cvKey($0.predicate) == cvKey(predicate) } }
            else {
                let index = Dictionary(grouping: active) { CVPairKey(first: cvKey($0.predicate), second: cvKey($0.object)) }
                matches = index[CVPairKey(first: cvKey(predicate), second: cvKey(current))] ?? []
            }
            let distinctKeys = Set(matches.map { cvKey($0.subject) })
            if distinctKeys.isEmpty {
                return .missingFact(subject: current, predicate: predicate, inverse: true)
            }
            if distinctKeys.count > 1 {
                var seen = Set<String>()
                let values = matches.map(\.subject).filter { seen.insert(cvKey($0)).inserted }.sorted()
                return .conflictingFacts(subject: current, predicate: predicate, inverse: true, values: values)
            }
            return .resolved(CVResult(domain: "text", text: matches[0].subject))
        }
        var visited = Set<CVPairKey>()
        for predicate in query.path {
            let key = CVPairKey(first: cvKey(current), second: cvKey(predicate))
            guard visited.insert(key).inserted else {
                return .cyclicPath(subject: current, predicate: predicate)
            }
            let matches: [CVFact]
            if area == 1 { matches = active.filter { cvKey($0.subject) == cvKey(current) && cvKey($0.predicate) == cvKey(predicate) } }
            else if area == 2 { matches = active.reversed().filter { cvKey($0.predicate) == cvKey(predicate) && cvKey($0.subject) == cvKey(current) } }
            else {
                let index = Dictionary(grouping: active) { CVPairKey(first: cvKey($0.subject), second: cvKey($0.predicate)) }
                matches = index[CVPairKey(first: cvKey(current), second: cvKey(predicate))] ?? []
            }
            let distinctKeys = Set(matches.map { cvKey($0.object) })
            if distinctKeys.isEmpty {
                return .missingFact(subject: current, predicate: predicate, inverse: false)
            }
            if distinctKeys.count > 1 {
                var seen = Set<String>()
                let values = matches.map(\.object).filter { seen.insert(cvKey($0)).inserted }.sorted()
                return .conflictingFacts(subject: current, predicate: predicate, inverse: false, values: values)
            }
            current = matches[0].object
        }
        return .resolved(CVResult(domain: "text", text: current))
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
        let firstOutcome = evaluate(parsed.query, area: 1)
        let a: CVResult?
        if unavailableFirst {
            a = nil
        } else if case .resolved(let value) = firstOutcome {
            a = value
        } else {
            a = nil
        }
        let secondOutcome = evaluate(parsed.query, area: 2)
        let b: CVResult?
        if case .resolved(let value) = secondOutcome {
            b = faultySecond ? CVResult(domain: "text", text: "test-fault") : value
        } else {
            b = nil
        }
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
            var thirdOutcome: CVEvaluationOutcome?
            if pair.0.result.domain != "unresolved" && pair.0.result == pair.1.result {
                result = pair.0.result
            } else {
                let outcome3 = evaluate(parsed.query, area: 3)
                thirdOutcome = outcome3
                if case .resolved(let c) = outcome3 {
                    computation += 1
                    thirdID = try arena.store(c, area: 3, computation: computation)
                    if c.domain != "unresolved" && (c == pair.0.result || c == pair.1.result) { result = c }
                }
            }
            guard let result else {
                let outcomes = [unavailableFirst ? nil : firstOutcome, secondOutcome, thirdOutcome].compactMap { $0 }
                if let conflict = outcomes.first(where: { if case .conflictingFacts = $0 { return true }; return false }),
                   case .conflictingFacts(let subject, let predicate, let inverse, let values) = conflict {
                    let relationDesc = inverse ? "inverse '\(predicate)' for '\(subject)'" : "'\(subject)'s \(predicate)'"
                    return unresolved("conflicting active facts for \(relationDesc) (\(values.joined(separator: ", "))); resolve with /feedback <statement>")
                }
                if let cycle = outcomes.first(where: { if case .cyclicPath = $0 { return true }; return false }),
                   case .cyclicPath(let subject, let predicate) = cycle {
                    return unresolved("cyclic relationship detected at '\(subject)' via '\(predicate)'; break the loop with /feedback <statement> or inspect with /trace <question>")
                }
                if let missing = outcomes.first(where: { if case .missingFact = $0 { return true }; return false }),
                   case .missingFact(let subject, let predicate, let inverse) = missing {
                    let relationDesc = inverse ? "inverse '\(predicate)' for '\(subject)'" : "'\(subject)'s \(predicate)'"
                    return unresolved("no active fact found for \(relationDesc); teach it with /learn <statement> (enable /development on first)")
                }
                return unresolved("independent verification disagreement across calculation areas; inspect with /trace <question>")
            }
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
                        "G=\(state.identity) fact-revision=\(state.generation) active-facts=\(state.facts.filter(\.active).count) references=\(state.arena.entries.count) development=\(state.development) predicted-success=\(interval)" :
                        PHSCommandRegistry.formatConversationalStatusSummary(
                            identity: state.identity,
                            development: state.development,
                            activeFacts: state.facts.filter(\.active).count,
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
        } catch { print("PHS [unresolved]: \(cvFormatCLIError(error))") }
    }
}
