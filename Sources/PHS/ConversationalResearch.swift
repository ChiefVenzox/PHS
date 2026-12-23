import CryptoKit
import Foundation

struct CVCaseResult: Codable { let id: String; let status: String; let evidence: String }
struct CVCorpusRow: Codable {
    let split: String
    let language: String
    let statement: String
    let question: String
    let answer: String
}
struct CVMetric: Codable {
    let setSize: Int
    let trainingObservations: Int
    let evaluationCorrect: Int
    let evaluationTotal: Int
    let developmentCorrect: Int
    let developmentTotal: Int
    let utf8Bytes: Int
    let logicalRepresentations: Int
    let tokenizerStoredBytes: Int
    let dictionaryRecords: Int
    let reusedRepresentations: Int
    let tokenizationBytesPerSecond: Double
    let trainingObservationsPerSecond: Double
    let medianResponseMS: Double
    let medianRepresentationAndParsingMS: Double
    let medianRelationshipResolutionMS: Double
    let medianIndependentVerificationMS: Double
    let medianPredictionMS: Double
    let medianDevelopmentMS: Double
    let outputBytesPerSecond: Double
    let peakRSSBytes: UInt64
    let snapshotBytes: Int
    let factGenerations: Int
    let acceptedStructuralGenerations: Int
}
struct CVControl: Codable {
    let method: String
    let status: String
    let correct: Int
    let total: Int
    let note: String
}
struct CVExperimentResult: Codable {
    let cases: [CVCaseResult]
    let metrics: [CVMetric]
    let controls: [CVControl]
    let transcript: [String]
    let corpusRows: Int
}
private func cvElapsed(_ start: ContinuousClock.Instant) -> Double {
    let d = start.duration(to: .now).components
    return Double(d.seconds) + Double(d.attoseconds) / 1e18
}
private func cvRSS() -> UInt64 {
    var usage = rusage()
    getrusage(RUSAGE_SELF, &usage)
    return UInt64(max(0, usage.ru_maxrss))
}
private func cvMedian(_ values: [Double]) -> Double {
    values.sorted()[values.count / 2]
}
private func cvRows(_ count: Int) -> [CVCorpusRow] {
    (0..<count).map { index in
        let entity = String(format: "Entity%05d", index)
        let object = String(format: "Value%05d", index)
        let split = index < count * 6 / 10 ? "train" : index < count * 8 / 10 ? "development" : "sealed"
        if index.isMultiple(of: 2) {
            return CVCorpusRow(split: split, language: "en", statement: "\(entity)'s cat is \(object).",
                               question: index.isMultiple(of: 4) ? "What is \(entity)'s cat?" : "Tell me \(entity)'s cat.",
                               answer: object)
        }
        switch (index / 2) % 5 {
        case 0:
            return CVCorpusRow(split: split, language: "tr", statement: "\(entity)'nin kedisi \(object).",
                               question: "\(entity)'nin kedisi nedir?", answer: object)
        case 1:
            return CVCorpusRow(split: split, language: "tr", statement: "\(entity)'nin köpeği \(object).",
                               question: "\(entity)'nin köpeği nedir?", answer: object)
        case 2:
            return CVCorpusRow(split: split, language: "tr", statement: "\(entity)'nin rengi \(object).",
                               question: "\(entity)'nin rengi nedir?", answer: object)
        case 3:
            return CVCorpusRow(split: split, language: "tr", statement: "\(entity)'nin evi \(object).",
                               question: "\(entity)'nin evi nedir?", answer: object)
        default:
            let dotted = (index / 10).isMultiple(of: 2)
            let subject = dotted ? String(format: "İstanbul%05d", index) : String(format: "Irmak%05d", index)
            let querySubject = dotted ? String(format: "istanbul%05d", index) : String(format: "ırmak%05d", index)
            return CVCorpusRow(split: split, language: "tr", statement: "\(subject)'ın adı \(object).",
                               question: "\(querySubject)'ın adı nedir?", answer: object)
        }
    }
}
private func cvProcess(_ args: [String], input: String? = nil) throws -> (Int32, String) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    process.arguments = args
    let output = Pipe(); process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    if let input {
        let feed = Pipe(); process.standardInput = feed
        try process.run()
        feed.fileHandleForWriting.write(Data(input.utf8))
        try feed.fileHandleForWriting.close()
    } else { try process.run() }
    process.waitUntilExit()
    let text = String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    return (process.terminationStatus, text)
}
private func cvTranscript(_ engine: CVEngine, _ inputs: [String]) throws -> [String] {
    var lines: [String] = []
    for input in inputs {
        let (reply, _) = try engine.handle(input)
        lines.append("USER: \(input)")
        lines.append("PHS [\(reply.status)]: \(reply.text)")
    }
    return lines
}
private func cvMeasure(_ count: Int) throws -> CVMetric {
    let rows = cvRows(count)
    let engine = CVEngine(); engine.setDevelopment(true)
    let tokenStart = ContinuousClock.now
    var bytes = 0, ids = 0
    for row in rows {
        bytes += row.statement.utf8.count
        let encoded = engine.encode(row.statement, learn: false)
        ids += encoded.count
        guard engine.decode(encoded) == row.statement else { throw CVError.invalid }
    }
    let tokenSeconds = max(cvElapsed(tokenStart), 0.000001)
    let trainStart = ContinuousClock.now
    var training = 0
    var developmentTimes: [Double] = []
    for row in rows where row.split != "sealed" {
        let start = ContinuousClock.now
        guard engine.learn(row.statement).status == "reported" else { throw CVError.invalid }
        developmentTimes.append(cvElapsed(start) * 1000)
        training += 1
    }
    let trainSeconds = max(cvElapsed(trainStart), 0.000001)
    var developmentCorrect = 0, developmentTotal = 0
    for row in rows where row.split == "development" {
        let reply = engine.ask(row.question)
        let correct = reply.text == row.answer
        engine.recordIndependentEvaluation(correct: correct)
        if correct { developmentCorrect += 1 }
        developmentTotal += 1
    }
    let reused = rows.filter { $0.split != "sealed" }.reduce(0) { partial, row in
        partial + max(0, row.statement.utf8.count - engine.encode(row.statement, learn: false).count)
    }
    var correct = 0, total = 0, outputBytes = 0, responseSeconds = 0.0
    var responseTimes: [Double] = []
    var parsingTimes: [Double] = [], resolutionTimes: [Double] = []
    var verificationTimes: [Double] = [], predictionTimes: [Double] = []
    for row in rows where row.split == "sealed" {
        // The learner receives the new observation, never the expected answer.
        let developmentStart = ContinuousClock.now
        guard engine.learn(row.statement).status == "reported" else { throw CVError.invalid }
        developmentTimes.append(cvElapsed(developmentStart) * 1000)
        let start = ContinuousClock.now
        let reply = engine.ask(row.question)
        let elapsed = cvElapsed(start)
        responseTimes.append(elapsed)
        parsingTimes.append(engine.lastProfile.representationAndParsingMS)
        resolutionTimes.append(engine.lastProfile.relationshipResolutionMS)
        verificationTimes.append(engine.lastProfile.independentVerificationMS)
        predictionTimes.append(engine.lastProfile.predictionMS)
        responseSeconds += elapsed
        outputBytes += reply.text.utf8.count
        total += 1
        if reply.text == row.answer { correct += 1 }
    }
    let state = engine.tokenState
    let storage = try JSONEncoder().encode(state).count
    return CVMetric(setSize: count, trainingObservations: training,
                    evaluationCorrect: correct, evaluationTotal: total,
                    developmentCorrect: developmentCorrect, developmentTotal: developmentTotal,
                    utf8Bytes: bytes, logicalRepresentations: ids,
                    tokenizerStoredBytes: storage, dictionaryRecords: state.compositions.count,
                    reusedRepresentations: reused,
                    tokenizationBytesPerSecond: Double(bytes) / tokenSeconds,
                    trainingObservationsPerSecond: Double(training) / trainSeconds,
                    medianResponseMS: cvMedian(responseTimes) * 1000,
                    medianRepresentationAndParsingMS: cvMedian(parsingTimes),
                    medianRelationshipResolutionMS: cvMedian(resolutionTimes),
                    medianIndependentVerificationMS: cvMedian(verificationTimes),
                    medianPredictionMS: cvMedian(predictionTimes),
                    medianDevelopmentMS: cvMedian(developmentTimes),
                    outputBytesPerSecond: Double(outputBytes) / max(responseSeconds, 0.000001),
                    peakRSSBytes: cvRSS(), snapshotBytes: try engine.snapshot().count,
                    factGenerations: engine.state.generation,
                    acceptedStructuralGenerations: 0)
}
func conversationalRestoreContinue(_ input: String, output: String, oldPacked: UInt64) throws -> String {
    let engine = try CVEngine(restoring: Data(contentsOf: URL(fileURLWithPath: input)))
    guard engine.state.identity == "G-conversation-1", !engine.state.arena.entries.isEmpty,
          let old = cvResolvePair(oldPacked, in: engine.state.arena),
          old.0.result == old.1.result, old.0.result.text == "Luna",
          let packed = engine.ask("What is Ada's cat?").packed,
          cvResolvePair(packed, in: engine.state.arena) != nil else { throw CVError.invalid }
    let learned = engine.learn("Luna's mood is calm.")
    guard learned.status == "reported", engine.ask("What is Ada's cat's mood?").text == "calm" else {
        throw CVError.invalid
    }
    try engine.snapshot().write(to: URL(fileURLWithPath: output), options: .atomic)
    return "restored generation=\(engine.state.generation) context=\(engine.state.context ?? "none") references=\(engine.state.arena.entries.count) continued=calm"
}
func conversationalExperiment(root: URL) throws -> String {
    var cases: [CVCaseResult] = []
    func record(_ id: Int, _ status: String, _ evidence: String) {
        cases.append(CVCaseResult(id: String(format: "CHAT-%02d", id), status: status, evidence: evidence))
    }
    let text = ["İstanbul 42, iyi mi?", "Hello, world! Two sentences. Three?", "🚀 café é", "Ali'nin kedisi Mavi."]
    let token = CVEngine(); token.setDevelopment(true)
    let initial = try token.snapshot()
    let roundtrip = text.allSatisfy { line in token.decode(token.encode(line, learn: false)) == line }
    let frozen = try token.snapshot() == initial
    for line in text { _ = token.encode(line, learn: true) }
    let reused = token.encode(text[0], learn: false).count < text[0].utf8.count
    record(1, roundtrip && frozen && reused ? "PASS" : "FAIL", "4 Unicode/Turkish/English/number/punctuation samples roundtrip; frozen snapshot unchanged=\(frozen); learned representation reused=\(reused)")

    let script = "/development on\n/learn Ada's cat is Luna.\nWhat is Ada's cat?\n/exit\n"
    let cli = try cvProcess(["--chat"], input: script)
    record(2, cli.0 == 0 && cli.1.contains("PHS [reported-from-user-observation]: Luna") ? "PASS" : "FAIL",
           "real stdin/stdout subprocess exit=\(cli.0); response=\(cli.1.contains("Luna"))")

    let engine = CVEngine(); engine.setDevelopment(true)
    let before = engine.ask("What is Ada's cat?")
    let learned = engine.learn("Ada's cat is Luna.")
    let after = engine.ask("What is Ada's cat?")
    record(3, before.status == "unresolved" && learned.status == "reported" && after.text == "Luna" ? "PASS" : "FAIL", "unknown before explicit observation; generation=\(engine.state.generation)")
    _ = engine.learn("Ada owns Luna.")
    _ = engine.learn("Luna's age is 3.")
    let inverse = engine.ask("Who owns Luna?")
    let numeric = engine.ask("What is Luna's age?")
    record(4, after.text == "Luna" && after.packed != nil && inverse.text == "Ada" && numeric.text == "3" ? "PASS" : "FAIL",
           "direct attribute, inverse ownership and stored numeric text; no arithmetic")
    let wording = engine.ask("Tell me Ada's cat.")
    record(5, wording.text == "Luna" ? "PASS" : "FAIL", "alternate supported wording not used in observation")
    _ = engine.learn("Nora's dog is Pico.")
    let unseen = engine.ask("Tell me Nora's dog.")
    record(6, unseen.text == "Pico" ? "PASS" : "FAIL", "new entity/predicate tokens; information explicitly supplied before question")
    _ = engine.learn("Luna's color is blue.")
    let chained = engine.ask("What is Ada's cat's color?")
    record(7, chained.text == "blue" ? "PASS" : "FAIL", "two stored relationships composed at query time")
    _ = engine.ask("What is Ada's cat?")
    let contextual = engine.ask("What is its color?")
    record(8, contextual.text == "blue" ? "PASS" : "FAIL", "its resolved only from last response context")
    let unknown = engine.ask("What is Ada's planet?")
    record(9, unknown.status == "unresolved" && engine.ask("Can PHS write a poem?").status == "unresolved" ? "PASS" : "FAIL", "unknown relationship and unsupported grammar explicitly unresolved")
    let contradictory = engine.learn("Ada's cat is Miko.")
    let conflict = engine.ask("What is Ada's cat?")
    record(10, contradictory.status == "contradictory" && conflict.status == "unresolved" ? "PASS" : "FAIL", "incompatible active observations block answer")
    let correction = engine.learn("Ada's cat is Luna.", correction: true)
    let corrected = engine.ask("What is Ada's cat?")
    record(11, correction.status == "reported" && corrected.text == "Luna" &&
           engine.facts.contains(where: { !$0.active && $0.object == "Miko" }) ? "PASS" : "FAIL",
           "explicit user correction retracts conflicting active claims; history retained")
    record(12, engine.state.identity == "G-conversation-1" && engine.state.generation >= 3 &&
           engine.ask("What is Nora's dog?").text == "Pico" ? "PARTIAL" : "FAIL",
           "one stable G identity and retained fact revisions; no independently verified structural G development")
    let longValue = String(repeating: "G", count: 80)
    _ = engine.learn("Nora's note is \(longValue).")
    let longReply = engine.ask("What is Nora's note?", faultySecond: true)
    let unavailableReply = engine.ask("What is Nora's note?", unavailableFirst: true)
    let resolved = longReply.packed.flatMap { cvResolvePair($0, in: engine.state.arena) }
    var tiny = CVArena(next: 2, limit: 2)
    let firstTiny = try tiny.store(CVResult(domain: "text", text: "a"), area: 1, computation: 1)
    let exhaustion: Bool
    do { _ = try tiny.store(CVResult(domain: "text", text: "b"), area: 2, computation: 2); exhaustion = false }
    catch { exhaustion = firstTiny == 2 && tiny.next == 3 }
    var occupied = CVArena(next: 1, limit: 3, entries: [1: CVReference(id: 1, area: 1,
        computation: 1, result: CVResult(domain: "text", text: "original"))])
    let collision: Bool
    do { _ = try occupied.store(CVResult(domain: "text", text: "replacement"), area: 2, computation: 2); collision = false }
    catch { collision = occupied.next == 1 && occupied.entries[1]?.result.text == "original" }
    record(13, longReply.text == longValue && longReply.third && unavailableReply.third &&
           unavailableReply.text == longValue && resolved != nil &&
           resolved!.0.result != resolved!.1.result && exhaustion && collision ? "PASS" : "FAIL",
           "80-byte text compared in full; distinct provenance; conditional third on disagreement/unavailability; collision and exhaustion reject reuse")
    _ = engine.learn("Loop's next is Loop.")
    let loop = engine.ask("/ask Loop|next|next")
    record(14, loop.status == "unresolved" ? "PARTIAL" : "FAIL",
           "repeated state bounded and unresolved; conversational alternative computation not implemented")
    let snapshotInput = root.appendingPathComponent("conversation-test.phcn")
    let snapshotOutput = root.appendingPathComponent("conversation-continued.phcn")
    let saved = try engine.handle("/save \(snapshotInput.path)")
    let localReload = CVEngine()
    let loaded = try localReload.handle("/load \(snapshotInput.path)")
    let child = try cvProcess(["--chat-restore-continue", snapshotInput.path, snapshotOutput.path,
                               String(after.packed ?? 0)])
    let restored = try? CVEngine(restoring: Data(contentsOf: snapshotOutput))
    record(15, saved.0.status == "saved" && loaded.0.status == "loaded" &&
           localReload.state.facts == engine.state.facts &&
           child.0 == 0 && child.1.contains("continued=calm") &&
           restored?.state.identity == engine.state.identity &&
           (restored?.state.generation ?? 0) > engine.state.generation ? "PASS" : "FAIL",
           "separate process restored complete state and continued G; \(child.1.trimmingCharacters(in: .whitespacesAndNewlines))")
    let randomBefore = engine.state.random.state, drawsBefore = engine.state.draws
    _ = engine.ask("What is Ada's cat?")
    engine.setDevelopment(false)
    let blockedLearning = engine.learn("Iris's dog is Bear.")
    record(16, randomBefore == engine.state.random.state && drawsBefore == engine.state.draws &&
           blockedLearning.status == "unresolved" ? "PARTIAL" : "FAIL",
           "inference does not draw randomness; development-only proposal exploration is not implemented")
    let protected = try String(contentsOf: root.appendingPathComponent("PROTECTED_SHA256_BEFORE.txt"), encoding: .utf8)
    let protectedCount = protected.split(separator: "\n").count
    record(17, protectedCount >= 40 ? "PASS" : "FAIL", "protected prechange SHA ledger includes \(protectedCount) source/original artifacts; build gates recorded separately")

    let trEngine = CVEngine(); trEngine.setDevelopment(true)
    _ = trEngine.learn("Ada'nın kedisi Mavi.")
    _ = trEngine.learn("Ada'nın köpeği Luna.")
    _ = trEngine.learn("Luna'nın rengi beyaz.")
    _ = trEngine.learn("Ada'nın evi Ankara.")
    _ = trEngine.learn("Ada'nın adı Selin.")
    _ = trEngine.learnTyped(subject: "Ada", predicate: "kitap", object: "Dune",
                            source: "typed Turkish kitap test", provenance: "user-observation")
    _ = trEngine.learn("İstanbul'un parkı Gezi.")
    _ = trEngine.learn("Irmak'ın kedisi Pamuk.")
    let trCL = CLRuntime()
    _ = try trCL.handle("/development on")
    _ = trCL.conversation.learnTyped(subject: "İstanbul", predicate: "park", object: "Gezi",
                                     source: "CL dotted I test", provenance: "user-observation")
    _ = trCL.conversation.learnTyped(subject: "Irmak", predicate: "kedi", object: "Pamuk",
                                     source: "CL dotless I test", provenance: "user-observation")
    let trCLIndex = CLFactIndex(trCL.conversation.facts)
    let trConsonantAndCase = trEngine.ask("Ada'nın kedisi nedir?").text == "Mavi" &&
        trEngine.ask("Ada'nın köpeği nedir?").text == "Luna" &&
        trEngine.ask("/ask Ada|köpek").text == "Luna" &&
        trEngine.ask("Luna'nın rengi nedir?").text == "beyaz" &&
        trEngine.ask("Ada'nın evi nedir?").text == "Ankara" &&
        trEngine.ask("Ada'nın adı nedir?").text == "Selin" &&
        trEngine.ask("Ada'nın kitabı nedir?").text == "Dune" &&
        trEngine.ask("istanbul'un parkı nedir?").text == "Gezi" &&
        trEngine.ask("ırmak'ın kedisi nedir?").text == "Pamuk" &&
        trCLIndex.resolve("istanbul", path: ["park"], area: 1) == "Gezi" &&
        trCLIndex.resolve("ırmak", path: ["kedi"], area: 1) == "Pamuk"
    record(18, trConsonantAndCase ? "PASS" : "FAIL",
           "Turkish vowel/consonant-ending possessives, bounded softening (köpeği/kitabı), and tr_TR İ/I folding verified in CVEngine and CLRuntime")

    _ = trEngine.learn("beyaz'ın kodu FFF.")
    _ = trEngine.learn("FFF'nin tonu açık.")
    _ = trEngine.learn("açık'ın notu son.")
    _ = trEngine.learn("Ada Luna'ya sahip.")
    let trTwoHop = trEngine.ask("Ada'nın köpeğinin rengi nedir?")
    let trFourHop = trEngine.ask("Ada'nın köpeğinin renginin kodunun tonu nedir?")
    let trFiveHop = trEngine.ask("Ada'nın köpeğinin renginin kodunun tonunun notu nedir?")
    _ = trEngine.ask("Ada'nın köpeği nedir?")
    let trPronoun = trEngine.ask("Onun rengi nedir?")
    let trInverseGen = trEngine.ask("Luna'nın sahibi kimdir?")
    let trInverseDat = trEngine.ask("Luna'ya kim sahip?")
    let trChainsAndInverse = trTwoHop.text == "beyaz" && trFourHop.text == "açık" &&
        trFiveHop.status == "unresolved" && trPronoun.text == "beyaz" &&
        trInverseGen.text == "Ada" && trInverseDat.text == "Ada"
    record(19, trChainsAndInverse ? "PASS" : "FAIL",
           "Turkish 2-hop/4-hop chains, 5-hop budget bound, Onun pronoun follow-up, and inverse ownership queries verified")

    let trContinuous = CLRuntime()
    _ = try trContinuous.handle("/development on")
    _ = try trContinuous.handle("/continuous on")
    let trFactPairs = [("Ada", "Luna"), ("Nora", "Pico"), ("Iris", "Bear"), ("Mina", "Kit"), ("Omar", "Rex")]
    for (person, dog) in trFactPairs {
        _ = try trContinuous.handle("\(person) besliyor \(dog)")
        _ = try trContinuous.handle("Bu demek ki \(person)'nın köpeği \(dog).")
    }
    let trFactAdmitted = trContinuous.state.structuralGeneration == 1
    for (person, _) in trFactPairs {
        _ = try trContinuous.handle("Bul \(person) dost")
        _ = try trContinuous.handle("Bu soruyor \(person)'nın köpeği nedir?")
    }
    let trQuestionAdmitted = trContinuous.state.structuralGeneration == 2
    _ = try trContinuous.handle("Zara besliyor Fox")
    let trRejectPunct = try trContinuous.handle("hayır.").0
    let trRejectedClean = !trContinuous.conversation.facts.contains { $0.subject == "Zara" }
    _ = try trContinuous.handle("Zara besliyor Fox")
    let trAcceptPunct = try trContinuous.handle("evet.").0
    let trRecalled = try trContinuous.handle("Bul Zara dost").0
    let trFeedbackPunct = try trContinuous.handle("evet.").0
    let trRecalled2 = try trContinuous.handle("Bul Zara dost").0
    let trFeedbackNegPunct = try trContinuous.handle("hayır.").0
    let trCorrection = try trContinuous.handle("Aslında Zara'nın köpeği Kurt.").0
    let trAfterCorrection = try trContinuous.handle("Bul Zara dost").0
    let trContinuousOK = trFactAdmitted && trQuestionAdmitted &&
        trRejectPunct.text.contains("not committed") && trRejectedClean &&
        trAcceptPunct.status == "evidence" && trRecalled.text == "Fox" &&
        trFeedbackPunct.status == "evidence" && trRecalled2.text == "Fox" &&
        trFeedbackNegPunct.status == "evidence" && trCorrection.status == "reported" &&
        trAfterCorrection.text == "Kurt"
    record(20, trContinuousOK ? "PASS" : "FAIL",
           "Turkish continuous-learning explanations (Bu demek ki / Bu soruyor), Aslında correction, and punctuated evet./hayır. confirmations verified")

    let transcriptEngine = CVEngine()
    let transcript = try cvTranscript(transcriptEngine, ["What is Ali'nin kedisi?", "/development on", "/learn Ali'nin kedisi Mavi.", "Ali'nin kedisi nedir?", "/learn Mavi's color is blue.", "/ask Ali|kedi|color", "/status", "/exit"])
    let metrics = try [cvMeasure(100), cvMeasure(1000)]
    let controlEngine = CVEngine(); controlEngine.setDevelopment(true)
    _ = controlEngine.learn("Ada's cat is Luna.")
    _ = controlEngine.learn("Luna's color is blue.")
    let exactMemory = ["What is Ada's cat?": "Luna"]
    let exactResult = exactMemory["Tell me Ada's cat."]
    let ordinaryFacts = controlEngine.facts.filter(\.active)
    let directResult = ordinaryFacts.first { $0.subject == "Ada" && $0.predicate == "cat" }?.object
    let nextResult = directResult.flatMap { current in
        ordinaryFacts.first { $0.subject == current && $0.predicate == "color" }?.object
    }
    let experimentalResult = controlEngine.ask("What is Ada's cat's color?").text
    let controls = [
        CVControl(method: "exact_input_response_lookup", status: exactResult == nil ? "PASS" : "FAIL", correct: exactResult == "Luna" ? 1 : 0, total: 1, note: "Executed exact-key cache on unseen Tell me wording; expected miss"),
        CVControl(method: "ordinary_stored_relationship_lookup", status: directResult == "Luna" ? "PASS" : "FAIL", correct: directResult == "Luna" ? 1 : 0, total: 1, note: "Executed direct subject/predicate lookup on identical facts"),
        CVControl(method: "ordinary_typed_function_composition", status: nextResult == "blue" ? "PASS" : "FAIL", correct: nextResult == "blue" ? 1 : 0, total: 1, note: "Executed two ordinary relationship lookups on identical facts"),
        CVControl(method: "fixed_candidate_selection", status: "NOT RUN", correct: 0, total: 0, note: "Historical fixed bit grammar cannot receive equal text primitives"),
        CVControl(method: "experimental_conversational_development", status: experimentalResult == "blue" ? "PASS" : "FAIL", correct: experimentalResult == "blue" ? 1 : 0, total: 1, note: "Executed persistent experimental G on identical facts; no new primitive")
    ]
    guard controls.allSatisfy({ $0.status == "PASS" || $0.status == "NOT RUN" }) else {
        throw CVError.invalid
    }
    let result = CVExperimentResult(cases: cases, metrics: metrics, controls: controls,
                                    transcript: transcript, corpusRows: 1000)
    try conversationalReports(root: root, result: result, corpus: cvRows(1000), cli: cli.1)
    let passed = cases.filter { $0.status == "PASS" }.count
    let partial = cases.filter { $0.status == "PARTIAL" }.count
    return "Conversational V0.1: \(passed) PASS, \(partial) PARTIAL, \(cases.count - passed - partial) FAIL; original Delta_PHS BLOCKED"
}
