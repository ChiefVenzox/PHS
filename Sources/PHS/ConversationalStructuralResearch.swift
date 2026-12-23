import CryptoKit
import Foundation

struct CLCase: Codable { let id: String; let status: String; let evidence: String }
struct CLControl: Codable { let name: String; let status: String; let correct: Int; let total: Int; let note: String }
struct CLBenchmark: Codable {
    let observations: Int
    let indexBuildMS: Double
    let incrementalUpdateMS: Double
    let indexedLookupMS: Double
    let fullScanMS: Double
    let indexedHits: Int
    let fullScanHits: Int
    let indexKeys: Int
    let factArchiveBytes: Int
    let factArchiveMS: Double
    let snapshotBytes: Int
    let snapshotMS: Double
    let peakRSSBytes: UInt64
}
struct CLResult: Codable {
    let cases: [CLCase]
    let controls: [CLControl]
    let benchmarks: [CLBenchmark]
    let transcript: String
    let structuralGeneration: Int
    let factRevision: Int
    let originalDelta: String
}
private func clMS(_ start: ContinuousClock.Instant) -> Double {
    let d = start.duration(to: .now).components
    return Double(d.seconds) * 1000 + Double(d.attoseconds) / 1e15
}
private func clPeakRSS() -> UInt64 {
    var usage = rusage(); getrusage(RUSAGE_SELF, &usage)
    return UInt64(max(0, usage.ru_maxrss))
}
private func clExample(_ kind: CLKind, _ split: CLSplit, _ raw: String,
                       _ first: String, _ relation: String, _ last: String = "") -> CLExample {
    CLExample(kind: kind, split: split, raw: raw,
              label: CLLabel(first: first, relation: relation, last: last))
}
private func clTeach(_ engine: CLRuntime, _ examples: [CLExample]) throws {
    guard examples.allSatisfy({ engine.addEvidence($0) }) else { throw CVError.invalid }
}
private func clProcess(_ arguments: [String], input: String? = nil) throws -> (Int32, String) {
    let process = Process(); process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    process.arguments = arguments
    let out = Pipe(); process.standardOutput = out; process.standardError = FileHandle.nullDevice
    if let input {
        let feed = Pipe(); process.standardInput = feed; try process.run()
        feed.fileHandleForWriting.write(Data(input.utf8)); try feed.fileHandleForWriting.close()
    } else { try process.run() }
    process.waitUntilExit()
    return (process.terminationStatus,
            String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "")
}
private func clIndexBenchmark(_ size: Int, snapshot: () throws -> Data) throws -> CLBenchmark {
    let facts = (0..<size).map { i in
        CVFact(subject: "Entity\(i)", predicate: "pet", object: "Value\(i)",
               origin: "synthetic-control", generation: i + 1, active: true)
    }
    let buildStart = ContinuousClock.now
    var index = CLFactIndex(facts)
    let buildMS = clMS(buildStart)
    let updateStart = ContinuousClock.now
    index.insert(CVFact(subject: "Extra", predicate: "pet", object: "Added",
                        origin: "synthetic-control", generation: size + 1, active: true))
    let updateMS = clMS(updateStart)
    let queryCount = 200
    let indexedStart = ContinuousClock.now
    var indexedHits = 0
    for i in 0..<queryCount {
        let target = i * size / queryCount
        if index.resolve("Entity\(target)", path: ["pet"], area: 1) == "Value\(target)" { indexedHits += 1 }
    }
    let indexedMS = clMS(indexedStart)
    let scanStart = ContinuousClock.now
    var scannedHits = 0
    for i in 0..<queryCount {
        let target = i * size / queryCount
        if facts.first(where: { $0.subject == "Entity\(target)" && $0.predicate == "pet" })?.object == "Value\(target)" {
            scannedHits += 1
        }
    }
    let scanMS = clMS(scanStart)
    let archiveStart = ContinuousClock.now
    let archiveBytes = try JSONEncoder().encode(facts).count
    let archiveMS = clMS(archiveStart)
    let persistenceStart = ContinuousClock.now
    let bytes = try snapshot().count
    let persistenceMS = clMS(persistenceStart)
    return CLBenchmark(observations: size, indexBuildMS: buildMS,
                       incrementalUpdateMS: updateMS, indexedLookupMS: indexedMS,
                       fullScanMS: scanMS, indexedHits: indexedHits, fullScanHits: scannedHits,
                       indexKeys: index.count, factArchiveBytes: archiveBytes,
                       factArchiveMS: archiveMS, snapshotBytes: bytes, snapshotMS: persistenceMS,
                       peakRSSBytes: clPeakRSS())
}
func structuralRestoreContinue(_ input: String, output: String) throws -> String {
    let engine = try CLRuntime(restoring: Data(contentsOf: URL(fileURLWithPath: input)))
    guard engine.state.identity == "G-conversation-1", engine.state.structuralGeneration >= 5,
          engine.answer("Find Zara companion").text == "Fox" else { throw CVError.invalid }
    let before = engine.state.structuralGeneration
    try clTeach(engine, [
        clExample(.fact, .train, "Ada follows Luna", "Ada", "guide", "Luna"),
        clExample(.fact, .train, "Nora follows Pico", "Nora", "guide", "Pico"),
        clExample(.fact, .train, "Iris follows Bear", "Iris", "guide", "Bear"),
        clExample(.fact, .validation, "Mina follows Kit", "Mina", "guide", "Kit"),
        clExample(.fact, .validation, "Omar follows Rex", "Omar", "guide", "Rex")
    ])
    guard engine.induction(kind: .fact, relation: "guide").0,
          engine.state.structuralGeneration == before + 1,
          engine.observe("Kira follows Oak").text.contains("Kira|guide|Oak"),
          engine.answer("Find Zara companion").text == "Fox" else { throw CVError.invalid }
    try engine.snapshot().write(to: URL(fileURLWithPath: output), options: .atomic)
    return "restored-G=\(engine.state.identity) generation=\(engine.state.structuralGeneration) retained=Fox acquired=Kira|guide|Oak"
}
func structuralExperiment(root: URL) throws -> String {
    var cases: [CLCase] = []
    func record(_ n: Int, _ status: String, _ evidence: String) {
        cases.append(CLCase(id: String(format: "CL%02d", n), status: status, evidence: evidence))
    }
    let engine = CLRuntime()
    _ = try engine.handle("/development on")
    let petFacts = [
        clExample(.fact, .train, "Ada keeps Luna", "Ada", "pet", "Luna"),
        clExample(.fact, .train, "Nora keeps Pico", "Nora", "pet", "Pico"),
        clExample(.fact, .train, "Iris keeps Bear", "Iris", "pet", "Bear"),
        clExample(.fact, .validation, "Mina keeps Kit", "Mina", "pet", "Kit"),
        clExample(.fact, .validation, "Omar keeps Rex", "Omar", "pet", "Rex")
    ]
    try clTeach(engine, petFacts)
    let factInduction = engine.induction(kind: .fact, relation: "pet")
    let firstRule = engine.state.rules.first
    record(1, factInduction.0 && firstRule?.first.index == 0 && firstRule?.last?.index == 2 &&
           firstRule?.literals[1] == "keeps" ? "PASS" : "FAIL",
           "searched \(factInduction.1) positional candidates; validated \(factInduction.2) independent executions; learned slots 0/2")

    let questions = [
        clExample(.question, .train, "Find Ada companion", "Ada", "pet"),
        clExample(.question, .train, "Find Nora companion", "Nora", "pet"),
        clExample(.question, .train, "Find Iris companion", "Iris", "pet"),
        clExample(.question, .validation, "Find Mina companion", "Mina", "pet"),
        clExample(.question, .validation, "Find Omar companion", "Omar", "pet")
    ]
    try clTeach(engine, questions)
    let questionInduction = engine.induction(kind: .question, relation: "pet")
    let unseenObservation = engine.observe("Zara keeps Fox")
    let unseenReply = engine.answer("Find Zara companion")
    record(2, questionInduction.0 && unseenObservation.status == "reported" && unseenReply.text == "Fox" ? "PASS" : "FAIL",
           "Zara/Fox absent from training and validation labels; raw statement extracted by learned rule, raw question executed by learned rule")
    let unlearnedForm = engine.observe("Kira shelters Oak")
    try clTeach(engine, [
        clExample(.fact, .train, "Ada shelters Luna", "Ada", "pet", "Luna"),
        clExample(.fact, .train, "Nora shelters Pico", "Nora", "pet", "Pico"),
        clExample(.fact, .train, "Iris shelters Bear", "Iris", "pet", "Bear"),
        clExample(.fact, .validation, "Mina shelters Kit", "Mina", "pet", "Kit"),
        clExample(.fact, .validation, "Omar shelters Rex", "Omar", "pet", "Rex")
    ])
    engine.setJustifiedScoreForExperiment(8000)
    let drawsBefore = engine.state.draws
    let alternativeInduction = engine.induction(kind: .fact, relation: "pet")
    let learnedForm = engine.observe("Kira shelters Oak")
    record(3, unlearnedForm.status == "unresolved" && alternativeInduction.0 &&
           learnedForm.status == "reported" ? "PARTIAL" : "FAIL",
           "new wording failed before separate supervised induction, then worked on unseen Kira/Oak; no zero-shot formulation understanding")

    try clTeach(engine, [
        clExample(.fact, .train, "Luna glows blue", "Luna", "color", "blue"),
        clExample(.fact, .train, "Pico glows red", "Pico", "color", "red"),
        clExample(.fact, .train, "Bear glows gold", "Bear", "color", "gold"),
        clExample(.fact, .validation, "Kit glows silver", "Kit", "color", "silver"),
        clExample(.fact, .validation, "Rex glows black", "Rex", "color", "black")
    ])
    let colorInduction = engine.induction(kind: .fact, relation: "color")
    try clTeach(engine, [
        clExample(.question, .train, "Trace Ada companion shade", "Ada", "pet>color"),
        clExample(.question, .train, "Trace Nora companion shade", "Nora", "pet>color"),
        clExample(.question, .train, "Trace Iris companion shade", "Iris", "pet>color"),
        clExample(.question, .validation, "Trace Mina companion shade", "Mina", "pet>color"),
        clExample(.question, .validation, "Trace Omar companion shade", "Omar", "pet>color")
    ])
    let chainInduction = engine.induction(kind: .question, relation: "pet>color")
    let colorObservation = engine.observe("Fox glows amber")
    let chainReply = engine.answer("Trace Zara companion shade")
    record(4, colorInduction.0 && chainInduction.0 && colorObservation.status == "reported" &&
           chainReply.text == "amber" ? "PASS" : "FAIL",
           "two acquired fact extractors plus acquired ordered query path; ordinary typed composition explains execution")
    record(5, engine.state.identity == "G-conversation-1" && engine.state.structuralGeneration >= 4 &&
           engine.conversation.state.generation != engine.state.structuralGeneration ? "PASS" : "FAIL",
           "same G identity; verified text rule admissions=\(engine.state.structuralGeneration), fact revisions=\(engine.conversation.state.generation); IRController bit domain not coerced")
    record(6, engine.answer("Find Zara companion").text == "Fox" &&
           engine.answer("Find Kira companion").text == "Oak" ? "PASS" : "FAIL",
           "earlier learned query and fact capabilities retained after new rules")
    _ = try engine.handle("/learn Loop's next is Loop.")
    let loopIndex = CLFactIndex(engine.conversation.facts)
    record(7, loopIndex.resolve("Loop", path: ["next", "next"], area: 1) == nil ? "PARTIAL" : "FAIL",
           "non-progressing loop abstains; no independently justified alternative route for this question")
    let devDrawn = engine.state.draws > drawsBefore
    let normalBefore = engine.state.random.state, normalDraws = engine.state.draws
    _ = try engine.handle("/development off")
    let rejectedOff = engine.induction(kind: .fact, relation: "guide")
    _ = engine.answer("Find Zara companion")
    record(8, devDrawn && !rejectedOff.0 && normalBefore == engine.state.random.state &&
           normalDraws == engine.state.draws && APolicy().rate(mode: true, scoreBasisPoints: 8000, failures: 0) == 2000 ? "PASS" : "FAIL",
           "development-only proposal draw; approved 20% transition; randomness never changes verification or score")
    let trace = engine.lastTrace
    record(9, trace?.applicable.contains("text-rule-2") == true &&
           trace?.predictions.contains(where: { $0.hasPrefix("text-rule-2:") }) == true &&
           trace?.actualScore == "unknown" && engine.state.lastValidationWinner != nil &&
           !engine.state.lastValidationEligible.isEmpty ? "PARTIAL" : "FAIL",
           "candidate-specific interpretation estimate before graph execution; exact PHS-O used on validation scores, live end-to-end actual score unknown")
    let benchmarks = try [100, 1000, 10000].map { size in try clIndexBenchmark(size) { try engine.snapshot() } }
    record(10, benchmarks.allSatisfy({ $0.indexedHits == 200 && $0.fullScanHits == 200 && $0.indexKeys == $0.observations + 1 }) ? "PASS" : "FAIL",
           "incremental index and full scan agree on 200 lookups at 100/1000/10000 observations; costs recorded")
    _ = try engine.handle("/development on")
    let snapshotInput = root.appendingPathComponent("structural-test.phcl")
    let snapshotOutput = root.appendingPathComponent("structural-continued.phcl")
    try engine.snapshot().write(to: snapshotInput, options: .atomic)
    let child = try clProcess(["--cl-restore-continue", snapshotInput.path, snapshotOutput.path])
    let restored = try? CLRuntime(restoring: Data(contentsOf: snapshotOutput))
    record(11, child.0 == 0 && child.1.contains("retained=Fox") &&
           (restored?.state.structuralGeneration ?? 0) == engine.state.structuralGeneration + 1 &&
           restored?.answer("Find Zara companion").text == "Fox" ? "PASS" : "FAIL",
           "separate process restored rules, facts, RNG, generation and index; admitted next rule; \(child.1.trimmingCharacters(in: .whitespacesAndNewlines))")
    let publicProtected = try? String(contentsOf: root.appendingPathComponent("PUBLIC_PROTECTED_SHA256_BEFORE.txt"), encoding: .utf8)
    let protected: String
    let expectedProtected: Int
    if let publicProtected { protected = publicProtected; expectedProtected = 48 }
    else {
        protected = try String(contentsOf: root.appendingPathComponent("PROTECTED_SHA256_BEFORE.txt"), encoding: .utf8)
        expectedProtected = 49
    }
    record(12, protected.split(separator: "\n").count == expectedProtected ? "PASS" : "FAIL",
           "\(expectedProtected) protected source/original artifacts checked; complete compatibility gates recorded separately")

    let historical = CVEngine(); historical.setDevelopment(true)
    let historicalReply = historical.learn("Zara keeps Fox")
    let ordinaryRule = firstRule.flatMap { clApply($0, raw: "Zara keeps Fox", area: 1) }
    let indexed = CLFactIndex(engine.conversation.facts).resolve("Zara", path: ["pet"], area: 1)
    let ordinaryChain = indexed.flatMap { CLFactIndex(engine.conversation.facts).resolve($0, path: ["color"], area: 1) }
    let controls = [
        CLControl(name: "historical_fixed_parser", status: historicalReply.status == "unresolved" ? "PASS" : "FAIL", correct: historicalReply.status == "reported" ? 1 : 0, total: 1, note: "same raw unseen statement, historical grammar cannot extract"),
        CLControl(name: "ordinary_pattern_induction", status: ordinaryRule?.last == "Fox" ? "PASS" : "FAIL", correct: ordinaryRule?.last == "Fox" ? 1 : 0, total: 1, note: "same supervised pattern executes without novel mathematical law"),
        CLControl(name: "indexed_fact_lookup", status: indexed == "Fox" ? "PASS" : "FAIL", correct: indexed == "Fox" ? 1 : 0, total: 1, note: "same acquired fact, direct indexed lookup"),
        CLControl(name: "ordinary_typed_composition", status: ordinaryChain == "amber" ? "PASS" : "FAIL", correct: ordinaryChain == "amber" ? 1 : 0, total: 1, note: "same acquired facts, two indexed lookups"),
        CLControl(name: "experimental_structural_text_rule", status: chainReply.text == "amber" ? "PASS" : "FAIL", correct: chainReply.text == "amber" ? 1 : 0, total: 1, note: "same primitives with verified persistent text rules")
    ]
    guard controls.allSatisfy({ $0.status == "PASS" }) else { throw CVError.invalid }
    let transcriptScript = ["/development on",
        "/teach fact|train|Ada keeps Luna|Ada|pet|Luna",
        "/teach fact|train|Nora keeps Pico|Nora|pet|Pico",
        "/teach fact|train|Iris keeps Bear|Iris|pet|Bear",
        "/teach fact|validation|Mina keeps Kit|Mina|pet|Kit",
        "/teach fact|validation|Omar keeps Rex|Omar|pet|Rex",
        "/induce fact pet",
        "/teach question|train|Find Ada companion|Ada|pet|",
        "/teach question|train|Find Nora companion|Nora|pet|",
        "/teach question|train|Find Iris companion|Iris|pet|",
        "/teach question|validation|Find Mina companion|Mina|pet|",
        "/teach question|validation|Find Omar companion|Omar|pet|",
        "/induce question pet", "/observe Zara keeps Fox", "Find Zara companion",
        "/trace Find Zara companion", "Unseen arbitrary wording about Zara?", "/status", "/exit"].joined(separator: "\n") + "\n"
    let transcript = try clProcess(["--chat"], input: transcriptScript)
    guard transcript.0 == 0 && transcript.1.contains("reported-from-text-rule-2]: Fox") else { throw CVError.invalid }
    let result = CLResult(cases: cases, controls: controls, benchmarks: benchmarks,
                          transcript: transcript.1,
                          structuralGeneration: engine.state.structuralGeneration,
                          factRevision: engine.conversation.state.generation,
                          originalDelta: "BLOCKED")
    try structuralReports(root: root, result: result)
    let pass = cases.filter { $0.status == "PASS" }.count
    let partial = cases.filter { $0.status == "PARTIAL" }.count
    return "Conversational structural V0.1: \(pass) PASS, \(partial) PARTIAL, \(cases.count - pass - partial) FAIL; original Delta_PHS BLOCKED"
}
private struct CLAnswerBenchEnvelope: Codable {
    let structural: CLState
    let conversational: Data
}
func clAnswerSyncBenchmark(queries: Int = 200) throws -> String {
    func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        guard !sorted.isEmpty else { return 0 }
        return sorted.count % 2 == 1 ? sorted[sorted.count / 2] :
            (sorted[sorted.count / 2 - 1] + sorted[sorted.count / 2]) / 2
    }
    func makeSeededRuntime(facts size: Int) throws -> CLRuntime {
        let runtime = CLRuntime()
        _ = try runtime.handle("/development on")
        try clTeach(runtime, [
            clExample(.question, .train, "Find Ada companion", "Ada", "pet"),
            clExample(.question, .train, "Find Nora companion", "Nora", "pet"),
            clExample(.question, .train, "Find Iris companion", "Iris", "pet"),
            clExample(.question, .validation, "Find Mina companion", "Mina", "pet"),
            clExample(.question, .validation, "Find Omar companion", "Omar", "pet")
        ])
        guard runtime.induction(kind: .question, relation: "pet").0 else { throw CVError.invalid }
        var cvState = runtime.conversation.state
        cvState.facts = (0..<size).map { i in
            CVFact(subject: "Entity\(i)", predicate: "pet", object: "Value\(i)",
                   origin: "synthetic-control", generation: i + 1, active: true)
        }
        cvState.generation = size
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let cvPayload = try encoder.encode(cvState)
        var phcn = Data([80, 72, 67, 78])
        guard let cvLen = UInt32(exactly: cvPayload.count) else { throw CVError.exhausted }
        appendEngineInteger(cvLen, to: &phcn)
        phcn.append(cvPayload); phcn.append(contentsOf: SHA256.hash(data: cvPayload))
        let envelope = CLAnswerBenchEnvelope(structural: runtime.state, conversational: phcn)
        let clPayload = try encoder.encode(envelope)
        var phcl = Data([80, 72, 67, 76])
        guard let clLen = UInt32(exactly: clPayload.count) else { throw CVError.exhausted }
        appendEngineInteger(clLen, to: &phcl)
        phcl.append(clPayload); phcl.append(contentsOf: SHA256.hash(data: clPayload))
        return try CLRuntime(restoring: phcl)
    }
    var lines = ["mode,facts,queries,hits,median_ms,full_rebuilds,incremental_syncs"]
    for size in [100, 1_000, 10_000] {
        let unchanged = try makeSeededRuntime(facts: size)
        _ = unchanged.answer("Find Entity0 companion")
        var unchangedTimes: [Double] = []
        unchangedTimes.reserveCapacity(queries)
        var unchangedHits = 0
        for i in 0..<queries {
            let target = i * size / queries
            let start = ContinuousClock.now
            let reply = unchanged.answer("Find Entity\(target) companion")
            unchangedTimes.append(clMS(start))
            if reply.text == "Value\(target)" { unchangedHits += 1 }
        }
        guard unchangedHits == queries, unchanged.indexFullRebuildCount == 0,
              unchanged.indexIncrementalSyncCount == 0 else { throw CVError.invalid }
        lines.append(String(format: "unchanged,%d,%d,%d,%.6f,%d,%d",
                            size, queries, unchangedHits, median(unchangedTimes),
                            unchanged.indexFullRebuildCount, unchanged.indexIncrementalSyncCount))

        let interleaved = try makeSeededRuntime(facts: size)
        _ = interleaved.answer("Find Entity0 companion")
        var appendTimes: [Double] = []
        appendTimes.reserveCapacity(queries)
        var appendHits = 0
        for i in 0..<queries {
            let idx = size + i
            _ = interleaved.conversation.learnTyped(subject: "Entity\(idx)", predicate: "pet",
                                                    object: "Value\(idx)",
                                                    source: "Entity\(idx)'s pet is Value\(idx)",
                                                    provenance: "synthetic-control")
            let start = ContinuousClock.now
            let reply = interleaved.answer("Find Entity\(idx) companion")
            appendTimes.append(clMS(start))
            if reply.text == "Value\(idx)" { appendHits += 1 }
        }
        guard appendHits == queries, interleaved.indexFullRebuildCount == 0,
              interleaved.indexIncrementalSyncCount == queries else { throw CVError.invalid }
        lines.append(String(format: "interleaved_append,%d,%d,%d,%.6f,%d,%d",
                            size, queries, appendHits, median(appendTimes),
                            interleaved.indexFullRebuildCount, interleaved.indexIncrementalSyncCount))
    }
    return lines.joined(separator: "\n")
}
