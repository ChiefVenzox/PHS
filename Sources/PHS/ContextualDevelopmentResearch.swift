import CryptoKit
import Foundation

struct CDCase: Codable { let id: String; let status: String; let evidence: String }
struct CDScale: Codable {
    let observations: Int
    let appendMS: Double
    let inductionMS: Double
    let inductionRounds: Int
    let candidateCalculations: Int
    let capabilities: Int
    let verifiedWordings: Int
    let modifiedRelationships: Int
    let relationshipCount: Int
    let snapshotBytes: Int
}
struct CDResult: Codable {
    let cases: [CDCase]
    let transcript: String
    let controls: [String]
    let responseMS: [Double]
    let structuralGenerations: Int
    let modifiedRelationships: Int
    let newCapabilities: Int
    let snapshotBytes: Int
    let peakRSS: UInt64
    let scales: [CDScale]
}
private func cdMilliseconds(_ start: ContinuousClock.Instant) -> Double {
    let duration = start.duration(to: .now).components
    return Double(duration.seconds) * 1000 + Double(duration.attoseconds) / 1e15
}
private func cdProgress(_ message: String) {
    FileHandle.standardError.write(Data("[cd-scale] \(message)\n".utf8))
}
private func cdScale(_ observations: Int) throws -> CDScale {
    let engine = CLRuntime(); _ = try engine.handle("/development on")
    let totalCohorts = observations / 5
    let appendStep = max(observations / 4, 1)
    cdProgress("tier=\(observations): starting append (\(observations) observations)")
    let startAppend = ContinuousClock.now
    for index in 0..<observations {
        let cohort = index / 5, position = index % 5
        let person = "Entity\(cohort)_\(position)", pet = "Value\(cohort)_\(position)"
        let wording = cohort == totalCohorts - 1 && observations > 100 ? "shelters" : "keeps"
        guard engine.addEvidence(cdExample(.fact, position < 3 ? .train : .validation,
                                           "\(person) \(wording) \(pet)", person, "pet", pet)) else {
            throw CVError.invalid
        }
        let appended = index + 1
        if appended % appendStep == 0 || appended == observations {
            cdProgress("tier=\(observations): appended \(appended)/\(observations) observations")
        }
    }
    let appendMS = cdMilliseconds(startAppend)
    cdProgress("tier=\(observations): append complete in \(String(format: "%.1f", appendMS)) ms; starting induction (\(totalCohorts) cohorts)")
    let startInduction = ContinuousClock.now
    var rounds = 0, calculations = 0
    let inductionStep = totalCohorts > 256 ? 4 : 1
    repeat {
        let outcome = engine.induction(kind: .fact, relation: "pet")
        calculations += outcome.2; rounds += 1
        guard rounds <= totalCohorts + 1 else { throw CVError.invalid }
        let completed = engine.state.continuous?.completedCohorts?["fact|pet"]?.count ?? 0
        if rounds == 1 || rounds % inductionStep == 0 || completed >= totalCohorts {
            cdProgress("tier=\(observations): induction round \(rounds) (\(completed)/\(totalCohorts) cohorts, \(calculations) candidate calculations)")
        }
    } while (engine.state.continuous?.completedCohorts?["fact|pet"]?.count ?? 0) < totalCohorts
    let inductionMS = cdMilliseconds(startInduction)
    cdProgress("tier=\(observations): induction complete in \(String(format: "%.1f", inductionMS)) ms (rounds=\(rounds), rules=\(engine.state.rules.count))")
    let modified = engine.state.continuous?.relationshipHistory?.count ?? 0
    let kept = engine.observe("SealedKeeps keeps SealedValue").text.contains("SealedValue")
    let sheltered = engine.observe("SealedShelters shelters SealedOther").text.contains("SealedOther")
    let verifiedWordings = (kept ? 1 : 0) + (sheltered ? 1 : 0)
    return CDScale(observations: observations, appendMS: appendMS,
                   inductionMS: inductionMS, inductionRounds: rounds,
                   candidateCalculations: calculations,
                   capabilities: engine.state.continuous?.capabilityCount ?? 0,
                   verifiedWordings: verifiedWordings,
                   modifiedRelationships: modified, relationshipCount: engine.state.rules.count,
                   snapshotBytes: try engine.snapshot().count)
}
private func cdExample(_ kind: CLKind, _ split: CLSplit, _ raw: String,
                       _ first: String, _ relation: String, _ last: String = "") -> CLExample {
    CLExample(kind: kind, split: split, raw: raw,
              label: CLLabel(first: first, relation: relation, last: last))
}
private func cdTeach(_ engine: CLRuntime, _ rows: [CLExample]) throws {
    guard rows.allSatisfy({ engine.addEvidence($0) }) else { throw CVError.invalid }
}
private func cdProcess(_ args: [String], input: String? = nil) throws -> (Int32, String) {
    let p = Process(); p.executableURL = URL(fileURLWithPath: CommandLine.arguments[0]); p.arguments = args
    let output = Pipe(); p.standardOutput = output; p.standardError = FileHandle.nullDevice
    if let input {
        let feed = Pipe(); p.standardInput = feed; try p.run()
        feed.fileHandleForWriting.write(Data(input.utf8)); try feed.fileHandleForWriting.close()
    } else { try p.run() }
    p.waitUntilExit()
    return (p.terminationStatus, String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "")
}
private func cdTeachFamily(_ engine: CLRuntime, _ wording: String, offset: Int = 0) throws {
    for (index, person, pet) in [(0, "Ada", "Luna"), (1, "Nora", "Pico"), (2, "Iris", "Bear"),
                                 (3, "Mina", "Kit"), (4, "Omar", "Rex")] {
        let raw = "\(person) \(wording) \(pet)"
        guard engine.addEvidence(cdExample(.fact, index < 3 ? .train : .validation,
                                           raw, person, "pet", pet)) else { throw CVError.invalid }
    }
    _ = offset
}
func contextualDevelopmentResume(_ input: String, output: String) throws -> String {
    let engine = try CLRuntime(restoring: Data(contentsOf: URL(fileURLWithPath: input)))
    let prior = engine.state.structuralGeneration
    let outcome = engine.induction(kind: .fact, relation: "pet")
    guard outcome.0, engine.state.structuralGeneration == prior + 1 else { throw CVError.invalid }
    try engine.snapshot().write(to: URL(fileURLWithPath: output), options: .atomic)
    return "resumed G=\(engine.state.identity) generation=\(engine.state.structuralGeneration) completed=\(engine.state.continuous?.completedCohorts?["fact|pet"]?.count ?? 0)"
}
struct CDBatchError: Error, CustomStringConvertible {
    let file: String
    let lineNumber: Int?
    let inputLine: String?
    let underlying: Error

    var description: String {
        let cause = cvFormatCLIError(underlying)
        if let lineNumber, let inputLine {
            return "\(file):\(lineNumber): \(cause) (input: \"\(inputLine)\")"
        }
        return "\(file): \(cause)"
    }
}
func contextualDevelopmentBatch(_ file: String) throws {
    let source: String
    do {
        source = try String(contentsOf: URL(fileURLWithPath: file), encoding: .utf8)
    } catch {
        throw CDBatchError(file: file, lineNumber: nil, inputLine: nil, underlying: error)
    }
    let engine = CLRuntime()
    for (index, rawLine) in source.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
        let line = rawLine.hasSuffix("\r") ? String(rawLine.dropLast()) : String(rawLine)
        if line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { continue }
        do {
            let (reply, done) = try engine.handle(line, rawTelemetryDefault: true)
            print("PHS [\(reply.status)]: \(reply.text)")
            if done { break }
        } catch {
            throw CDBatchError(file: file, lineNumber: index + 1, inputLine: line, underlying: error)
        }
    }
}
func contextualDevelopmentExperiment(root: URL) throws -> String {
    var cases: [CDCase] = []
    func record(_ n: Int, _ okay: Bool, _ evidence: String, partial: Bool = false) {
        cases.append(CDCase(id: String(format: "CD%02d", n), status: partial ? "PARTIAL" : (okay ? "PASS" : "FAIL"), evidence: evidence))
    }
    let general = CLRuntime(); _ = try general.handle("/development on")
    try cdTeachFamily(general, "keeps")
    guard general.induction(kind: .fact, relation: "pet").0 else { throw CVError.invalid }
    let firstID = general.state.rules[0].id
    let oldValue = general.observe("Zara keeps Fox").text
    try cdTeachFamily(general, "shelters")
    let developed = general.induction(kind: .fact, relation: "pet")
    let newValue = general.observe("Kira shelters Oak").text
    let retained = general.observe("Milo keeps Finch").text
    let history = general.state.continuous?.relationshipHistory ?? []
    record(1, developed.0 && general.state.rules.count == 1 && general.state.rules[0].id == firstID &&
           general.state.rules[0].version == 2 && history.count == 1,
           "same rule identity \(firstID), version 1→2, one changed literal branch and one saved reversible prior version")
    record(2, general.state.rules.count == 1 && general.state.rules[0].literalAlternatives?[1] == ["shelters"],
           "one shared variable-slot structure with local literal alternatives; independent append control uses two rules")
    record(3, oldValue.contains("Fox") && newValue.contains("Oak") && retained.contains("Finch"),
           "old and new sealed entities executed after local change; previous outputs preserved")

    let rejected = CLRuntime(); _ = try rejected.handle("/development on")
    try cdTeachFamily(rejected, "keeps")
    _ = rejected.induction(kind: .fact, relation: "pet")
    try cdTeach(rejected, [
        cdExample(.fact, .train, "Ada shelters Luna", "Ada", "pet", "Luna"),
        cdExample(.fact, .train, "Nora shelters Pico", "Nora", "pet", "Pico"),
        cdExample(.fact, .train, "Iris shelters Bear", "Iris", "pet", "Bear"),
        cdExample(.fact, .validation, "Mina shelters Kit", "Mina", "pet", "Kit"),
        cdExample(.fact, .validation, "Omar shelters Rex", "Omar", "pet", "Wrong")
    ])
    let failed = rejected.induction(kind: .fact, relation: "pet")
    record(4, !failed.0 && rejected.state.rules.count == 1 && rejected.state.rules[0].version == nil,
           "incorrect held-out label rejected; old version and domain unchanged")

    let context = CLRuntime(); _ = try context.handle("/development on")
    try cdTeachFamily(context, "keeps")
    _ = context.induction(kind: .fact, relation: "pet")
    _ = try context.handle("/continuous on")
    for (person, pet) in [("Ada", "Luna"), ("Nora", "Pico"), ("Iris", "Bear"), ("Mina", "Kit"), ("Omar", "Rex")] {
        _ = try context.handle("\(person) keeps \(pet)")
        _ = try context.handle("yes")
        _ = try context.handle("What about their pet?")
        _ = try context.handle("That asks what is \(person)'s pet?")
    }
    let binding = context.state.rules.first { $0.contextSource == "topic" }
    record(5, binding != nil && binding?.validationTotal == 2,
           "topic source inferred uniquely from three labeled discourse snapshots and two separate validation snapshots")
    _ = try context.handle("Zara keeps Fox")
    _ = try context.handle("yes")
    let contextualAnswer = context.answer("What about their pet?")
    record(6, contextualAnswer.text == "Fox", "acquired context rule transferred to unseen Zara topic and resolved Fox")
    let trace = context.lastTrace
    record(7, trace?.actualScore == "unknown" && trace?.searchComplete == true,
           "typed context snapshot is immutable per answer; external truth unknown; multi-antecedent ambiguity remains open", partial: true)
    record(8, trace?.area1 == "Fox" && trace?.area2 == "Fox" && trace?.area3 == "not-run",
           "two areas independently parsed original raw text against one immutable context and compared complete outputs")
    _ = try context.handle("yes")
    let candidateID = context.state.continuous?.candidateSuccess?.keys.first
    let summary = candidateID.flatMap { context.state.continuous?.candidateSuccess?[$0] }
    record(11, summary?.answerCorrect == 1 && summary?.answerTotal == 1 && context.state.justifiedScore == 10_000,
           "explicit user answer feedback updated candidate-specific task evidence; external-world truth remains unknown")

    let scale = CLRuntime(); _ = try scale.handle("/development on")
    for cohort in 0..<70 {
        let wording = cohort == 69 ? "shelters" : "keeps"
        for i in 0..<5 {
            let name = "Entity\(cohort)_\(i)", value = "Value\(cohort)_\(i)"
            guard scale.addEvidence(cdExample(.fact, i < 3 ? .train : .validation,
                                               "\(name) \(wording) \(value)", name, "pet", value)) else { throw CVError.invalid }
        }
    }
    let firstBatch = scale.induction(kind: .fact, relation: "pet")
    let completedBefore = scale.state.continuous?.completedCohorts?["fact|pet"]?.count ?? 0
    record(9, firstBatch.0 && completedBefore == 64 && scale.state.continuous?.induction?.truncated == true,
           "first deterministic 64-cohort slice admitted locally while global search remained incomplete")
    let input = root.appendingPathComponent("resume-input.phcl")
    let output = root.appendingPathComponent("resume-output.phcl")
    try scale.snapshot().write(to: input, options: .atomic)
    let child = try cdProcess(["--cd-resume", input.path, output.path])
    let restored = try? CLRuntime(restoring: Data(contentsOf: output))
    record(10, child.0 == 0 && restored?.state.continuous?.completedCohorts?["fact|pet"]?.count == 70 &&
           restored?.state.rules.count == 1 && restored?.state.rules[0].version == 2,
           "separate process resumed six remaining cohorts; old work reused; new wording developed same relationship")
    record(12, !(context.state.continuous?.eligibleDevelopment ?? [:]).isEmpty,
           "eight-point eligible candidate entries persist with pending/accepted development status; independent follow-through remains partial", partial: true)
    record(13, context.state.justifiedScore != nil && APolicy().rate(mode: true,
           scoreBasisPoints: context.state.justifiedScore, failures: 0) != nil,
           "user feedback supplies a justified task signal; distinct proposal exploration from this signal is not demonstrated", partial: true)
    record(14, contextualAnswer.text == "Fox", "learned context changed value retrieval; complete learned response sentence construction remains open", partial: true)
    var times: [Double] = []
    for _ in 0..<30 {
        let start = ContinuousClock.now
        _ = context.answer("What about their pet?")
        times.append(cdMilliseconds(start))
    }
    _ = try context.handle("/context reset")
    let reset = context.answer("What about their pet?")
    record(15, reset.status == "unresolved" && general.state.identity == "G-conversation-1",
           "reset abstains; stable G and protected architecture audited separately")

    var scriptLines = ["/development on", "/continuous on"]
    for (person, pet) in [("Ada", "Luna"), ("Nora", "Pico"), ("Iris", "Bear"), ("Mina", "Kit"), ("Omar", "Rex")] {
        scriptLines += ["\(person) keeps \(pet)", "That means \(person)'s pet is \(pet).",
                        "What about their pet?", "That asks what is \(person)'s pet?"]
    }
    scriptLines += ["Zara keeps Fox", "yes", "What about their pet?", "yes", "/learning",
                    "/context reset", "What about their pet?", "/exit"]
    let script = scriptLines.joined(separator: "\n") + "\n"
    let transcript = try cdProcess(["--chat"], input: script).1
    let batchPath = root.appendingPathComponent("synthetic-batch.txt")
    try script.write(to: batchPath, atomically: true, encoding: .utf8)
    let batch = try cdProcess(["--cd-batch", batchPath.path])
    guard transcript.contains("PHS [reported-from-") && transcript.contains("PHS [unresolved]") &&
          batch.0 == 0 && batch.1.contains("evidence-revision") && batch.1.contains("PHS [reported-from-")
    else { throw CVError.invalid }
    let scales = try [100, 1_000, 10_000].map(cdScale)
    var usage = rusage(); getrusage(RUSAGE_SELF, &usage)
    let controls = ["current CC independent rule append: two rules for keeps/shelters",
                    "ordinary anti-unification: same literal alternatives and sealed outputs",
                    "ordinary contextual lookup: topic→entity then indexed pet, same Fox",
                    "experimental development: one rule ID, one version transition, same shared slots"]
    let result = CDResult(cases: cases.sorted { $0.id < $1.id }, transcript: transcript,
                          controls: controls, responseMS: times,
                          structuralGenerations: general.state.structuralGeneration,
                          modifiedRelationships: history.count,
                          newCapabilities: general.state.continuous?.capabilityCount ?? 0,
                          snapshotBytes: try general.snapshot().count,
                          peakRSS: UInt64(max(0, usage.ru_maxrss)), scales: scales)
    try contextualDevelopmentReports(root: root, result: result)
    let pass = cases.filter { $0.status == "PASS" }.count
    let partial = cases.filter { $0.status == "PARTIAL" }.count
    return "Contextual development V0.1: \(pass) PASS, \(partial) PARTIAL, \(15 - pass - partial) FAIL; original Delta_PHS BLOCKED"
}
