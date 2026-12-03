import Foundation

struct CCCaseResult: Codable {
    let id: String
    let status: String
    let evidence: String
}
struct CCBenchmark: Codable {
    let observations: Int
    let evidenceMS: Double
    let inductionMS: Double
    let proposalCount: Int
    let evaluated: Int
    let groups: Int
    let incomplete: Bool
    let snapshotBytes: Int
    let peakRSSBytes: UInt64
}
struct CCControl: Codable {
    let method: String
    let correct: Int
    let total: Int
    let latencyMS: Double
    let candidateEvaluations: Int
    let note: String
}
struct CCResearchResult: Codable {
    let cases: [CCCaseResult]
    let benchmarks: [CCBenchmark]
    let controls: [CCControl]
    let tripleBaselineMS: Double
    let tripleBaselineCount: Int
    let transcript: String
    let originalDelta: String
}
private func ccMS(_ start: ContinuousClock.Instant) -> Double {
    let d = start.duration(to: .now).components
    return Double(d.seconds) * 1000 + Double(d.attoseconds) / 1e15
}
private func ccPeakRSS() -> UInt64 {
    var usage = rusage(); getrusage(RUSAGE_SELF, &usage)
    return UInt64(max(0, usage.ru_maxrss))
}
private func ccExample(_ kind: CLKind, _ split: CLSplit, _ raw: String,
                       _ first: String, _ relation: String, _ last: String = "",
                       cohort: Int? = nil) -> CLExample {
    CLExample(kind: kind, split: split, raw: raw,
              label: CLLabel(first: first, relation: relation, last: last), cohort: cohort)
}
private func ccTeach(_ engine: CLRuntime, _ examples: [CLExample]) throws {
    guard examples.allSatisfy({ engine.addEvidence($0) }) else { throw CVError.invalid }
}
private func ccProcess(_ args: [String], input: String? = nil) throws -> (Int32, String) {
    let process = Process(); process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    process.arguments = args
    let out = Pipe(); process.standardOutput = out; process.standardError = FileHandle.nullDevice
    if let input {
        let feed = Pipe(); process.standardInput = feed; try process.run()
        feed.fileHandleForWriting.write(Data(input.utf8)); try feed.fileHandleForWriting.close()
    } else { try process.run() }
    process.waitUntilExit()
    return (process.terminationStatus,
            String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "")
}
private func ccTeachPet(_ engine: CLRuntime, question: Bool = true) throws {
    try ccTeach(engine, [
        ccExample(.fact, .train, "Ada keeps Luna", "Ada", "pet", "Luna"),
        ccExample(.fact, .train, "Nora keeps Pico", "Nora", "pet", "Pico"),
        ccExample(.fact, .train, "Iris keeps Bear", "Iris", "pet", "Bear"),
        ccExample(.fact, .validation, "Mina keeps Kit", "Mina", "pet", "Kit"),
        ccExample(.fact, .validation, "Omar keeps Rex", "Omar", "pet", "Rex")
    ])
    guard engine.induction(kind: .fact, relation: "pet").0 else { throw CVError.invalid }
    if question {
        try ccTeach(engine, [
            ccExample(.question, .train, "Find Ada companion", "Ada", "pet"),
            ccExample(.question, .train, "Find Nora companion", "Nora", "pet"),
            ccExample(.question, .train, "Find Iris companion", "Iris", "pet"),
            ccExample(.question, .validation, "Find Mina companion", "Mina", "pet"),
            ccExample(.question, .validation, "Find Omar companion", "Omar", "pet")
        ])
        guard engine.induction(kind: .question, relation: "pet").0 else { throw CVError.invalid }
    }
}
private func ccInteractivePair(_ engine: CLRuntime, _ raw: String, _ meaning: String) throws -> String {
    let first = try engine.handle(raw).0
    let second = try engine.handle(meaning).0
    return "\(first.status)|\(second.status)|\(second.text)"
}
func continuousRestoreContinue(_ input: String, output: String) throws -> String {
    let engine = try CLRuntime(restoring: Data(contentsOf: URL(fileURLWithPath: input)))
    let before = engine.state.structuralGeneration
    let result = try ccInteractivePair(engine, "Omar shelters Rex", "That means Omar's pet is Rex.")
    guard result.contains("admitted G generation"), engine.state.structuralGeneration == before + 1,
          try engine.handle("Zara shelters Fox").0.text.contains("Zara's pet is Fox") else { throw CVError.invalid }
    try engine.snapshot().write(to: URL(fileURLWithPath: output), options: .atomic)
    return "restored=\(engine.state.identity) generation=\(engine.state.structuralGeneration) pending=\(engine.state.continuous?.pending != nil)"
}
private func ccBench(_ size: Int) throws -> CCBenchmark {
    let engine = CLRuntime(); _ = try engine.handle("/development on")
    let start = ContinuousClock.now
    for i in 0..<size {
        let example = ccExample(.fact, i % 5 < 3 ? .train : .validation,
                                "Entity\(i) keeps Value\(i)", "Entity\(i)", "pet", "Value\(i)")
        guard engine.addEvidence(example) else { throw CVError.invalid }
    }
    let evidenceMS = ccMS(start)
    let inductionStart = ContinuousClock.now
    _ = engine.induction(kind: .fact, relation: "pet")
    let inductionMS = ccMS(inductionStart)
    let stats = engine.state.continuous?.induction
    let snapshotBytes = try engine.snapshot().count
    return CCBenchmark(observations: size, evidenceMS: evidenceMS, inductionMS: inductionMS,
                       proposalCount: stats?.proposals ?? 0, evaluated: stats?.evaluated ?? 0,
                       groups: stats?.groups ?? 0, incomplete: stats?.truncated ?? true,
                       snapshotBytes: snapshotBytes, peakRSSBytes: ccPeakRSS())
}
func continuousExperiment(root: URL) throws -> String {
    var cases: [CCCaseResult] = []
    func record(_ n: Int, _ status: String, _ evidence: String) {
        cases.append(CCCaseResult(id: String(format: "CC%02d", n), status: status, evidence: evidence))
    }
    let majority = ccMajority("A", "B", "A") == "A" && ccMajority("A", "B", "B") == "B" &&
        ccMajority(nil, "A", "A") == "A" && ccMajority("A", "B", "C") == nil &&
        ccMajority(nil as String?, "A", nil) == nil
    record(1, majority ? "PASS" : "FAIL", "first-third, second-third, unavailable and three-way disagreement checked symmetrically")

    let knownScores = ["a": Score(100, 1), "b": Score(92, 1), "c": Score(91, 1)]
    let optimizerCorrect: Bool
    if case .selected(let winner, let eligible) = selectIfAvailable(knownScores) {
        optimizerCorrect = winner == "a" && Set(eligible) == Set(["a", "b"])
    } else { optimizerCorrect = false }
    let selectionEngine = CLRuntime(); _ = try selectionEngine.handle("/development on")
    try ccTeachPet(selectionEngine)
    _ = selectionEngine.observe("Zara keeps Fox")
    let selectedAnswer = selectionEngine.answer("Find Zara companion")
    let crowded = CLRuntime(); _ = try crowded.handle("/development on")
    for index in 0..<65 {
        let relation = "unknown\(index)"
        try ccTeach(crowded, [
            ccExample(.question, .train, "Locate Ada answer", "Ada", relation),
            ccExample(.question, .train, "Locate Nora answer", "Nora", relation),
            ccExample(.question, .train, "Locate Iris answer", "Iris", relation),
            ccExample(.question, .validation, "Locate Mina answer", "Mina", relation),
            ccExample(.question, .validation, "Locate Omar answer", "Omar", relation)
        ])
        guard crowded.induction(kind: .question, relation: relation).0 else { throw CVError.invalid }
    }
    let crowdedReply = crowded.answer("Locate Zara answer")
    record(2, optimizerCorrect && selectedAnswer.text == "Fox" &&
           selectionEngine.lastTrace?.actualScore == "unknown" &&
           selectionEngine.lastTrace?.selection.contains("actual-scores-unknown") == true &&
           !ccSearchComplete(candidateCount: 65) && crowdedReply.status == "unresolved" &&
           crowded.lastTrace?.selection == "incomplete-search" &&
           crowded.lastTrace?.evaluatedCandidates == 64 ? "PASS" : "FAIL",
           "known 100/92/91 scores retain inclusive 8-point set; live actual remains unknown; 65 executable candidates triggered 64-route incomplete-search abstention")

    let narrow = CLRuntime(); _ = try narrow.handle("/development on")
    try ccTeach(narrow, [
        ccExample(.fact, .train, "Ada keeps Luna", "Ada", "pet", "Luna"),
        ccExample(.fact, .train, "Nora keeps Pico", "Nora", "pet", "Pico"),
        ccExample(.fact, .train, "Iris keeps Bear", "Iris", "pet", "Bear"),
        ccExample(.fact, .validation, "Mina keeps Kit", "Mina", "pet", "Kit"),
        ccExample(.fact, .validation, "Omar shelters Rex", "Omar", "pet", "Rex")
    ])
    let narrowAccepted = narrow.induction(kind: .fact, relation: "pet").0
    let coverage = narrow.state.continuous?.induction?.winnerCoverage
    record(3, !narrowAccepted && coverage?.applicable == 1 && coverage?.correct == 1 &&
           coverage?.unresolved == 1 && coverage?.total == 2 && coverage?.conditionalBasisPoints == 10_000 &&
           coverage?.fullBasisPoints == 5_000 && coverage?.coverageBasisPoints == 5_000 ? "PASS" : "FAIL",
           "one applicable/correct and one unresolved held-out row: conditional 100%, full 50%, coverage 50%; admission rejected")

    let benchmarks = try [100, 1000, 10000].map { try ccBench($0) }
    let naive = (0..<30).map { i in ccExample(.fact, .train, "Entity\(i) keeps Value\(i)", "Entity\(i)", "pet", "Value\(i)") }
    let tripleStart = ContinuousClock.now
    var tripleCount = 0
    for i in 0..<(naive.count - 2) {
        for j in (i + 1)..<(naive.count - 1) {
            for k in (j + 1)..<naive.count {
                tripleCount += clCandidates([naive[i], naive[j], naive[k]], kind: .fact, relation: "pet").count
            }
        }
    }
    let tripleMS = ccMS(tripleStart)
    record(4, benchmarks.count == 3 && benchmarks[0].groups == 20 &&
           benchmarks[1].incomplete && benchmarks[2].incomplete && tripleCount > 0 ? "PASS" : "FAIL",
           "bounded 64-cohort proposal search at 100/1000/10000; 30-row exhaustive triple baseline constructed \(tripleCount) candidates; larger search explicitly incomplete")

    let conversation = CLRuntime(); _ = try conversation.handle("/development on")
    try ccTeachPet(conversation)
    _ = try conversation.handle("/continuous on")
    let proposal = try conversation.handle("Zara keeps Fox").0
    let noFactBefore = conversation.conversation.facts.isEmpty
    let confirmed = try conversation.handle("yes").0
    let recall = conversation.answer("Find Zara companion")
    record(5, proposal.text.contains("Is that right") && noFactBefore && confirmed.status == "evidence" &&
           recall.text == "Fox" ? "PASS" : "FAIL",
           "ordinary learned statement stayed pending until explicit yes; fact then recorded with user provenance and recalled")

    let interactive = CLRuntime(); _ = try interactive.handle("/development on")
    _ = try interactive.handle("/continuous on")
    for (person, pet) in [("Ada", "Luna"), ("Nora", "Pico"), ("Iris", "Bear"), ("Mina", "Kit"), ("Omar", "Rex")] {
        _ = try ccInteractivePair(interactive, "\(person) shelters \(pet)", "That means \(person)'s pet is \(pet).")
    }
    let admittedFromFeedback = interactive.state.structuralGeneration == 1
    let transfer = try interactive.handle("Zara shelters Fox").0
    let rejected = try interactive.handle("no").0
    let afterRejection = interactive.conversation.facts.contains { $0.subject == "Zara" }
    _ = try interactive.handle("Zara shelters Fox")
    let accepted = try interactive.handle("yes").0
    let corrected = try interactive.handle("Actually Zara's pet is Wolf.").0
    let activeZara = interactive.conversation.facts.filter { $0.active && $0.subject == "Zara" && $0.predicate == "pet" }
    record(6, admittedFromFeedback && transfer.text.contains("Zara's pet is Fox") &&
           rejected.text.contains("not committed") && !afterRejection && accepted.status == "evidence" &&
           corrected.status == "reported" && activeZara.count == 1 && activeZara[0].object == "Wolf" &&
           interactive.state.continuous?.interactions.count == 8 ? "PASS" : "FAIL",
           "five ordinary raw-text/meaning turns admitted a rule; no was reversible, yes recorded an assertion, Actually corrected world state without teaching a false text label")

    let spans = CLRuntime(); _ = try spans.handle("/development on")
    try ccTeach(spans, [
        ccExample(.fact, .train, "Ada Rivers keeps Blue Luna", "Ada Rivers", "pet", "Blue Luna"),
        ccExample(.fact, .train, "Nora keeps Pico", "Nora", "pet", "Pico"),
        ccExample(.fact, .train, "Iris Vale keeps Golden Bear", "Iris Vale", "pet", "Golden Bear"),
        ccExample(.fact, .validation, "Mina keeps Silver Kit", "Mina", "pet", "Silver Kit"),
        ccExample(.fact, .validation, "Omar Stone keeps Rex", "Omar Stone", "pet", "Rex")
    ])
    let spanFact = spans.induction(kind: .fact, relation: "pet").0
    try ccTeach(spans, [
        ccExample(.question, .train, "Find Ada Rivers companion", "Ada Rivers", "pet"),
        ccExample(.question, .train, "Find Nora companion", "Nora", "pet"),
        ccExample(.question, .train, "Find Iris Vale companion", "Iris Vale", "pet"),
        ccExample(.question, .validation, "Find Mina companion", "Mina", "pet"),
        ccExample(.question, .validation, "Find Omar Stone companion", "Omar Stone", "pet")
    ])
    let spanQuestion = spans.induction(kind: .question, relation: "pet").0
    let spanObservation = spans.observe("Zara Vale keeps Silver Fox")
    let spanAnswer = spans.answer("Find Zara Vale companion")
    let turkish = CLRuntime(); _ = try turkish.handle("/development on")
    try ccTeach(turkish, [
        ccExample(.fact, .train, "Ada'nın arkadaşı Luna", "Ada", "friend", "Luna"),
        ccExample(.fact, .train, "Nora'nın arkadaşı Pico", "Nora", "friend", "Pico"),
        ccExample(.fact, .train, "Mira'nın arkadaşı Bear", "Mira", "friend", "Bear"),
        ccExample(.fact, .validation, "Mina'nın arkadaşı Kit", "Mina", "friend", "Kit"),
        ccExample(.fact, .validation, "Oya'nın arkadaşı Rex", "Oya", "friend", "Rex")
    ])
    let turkishRule = turkish.induction(kind: .fact, relation: "friend").0
    let turkishTransfer = turkish.observe("Zara'nın arkadaşı Fox")
    let multiSentence = CLRuntime(); _ = try multiSentence.handle("/development on")
    try ccTeach(multiSentence, [
        ccExample(.fact, .train, "Ada keeps Blue Luna. Observation complete.", "Ada", "pet", "Blue Luna"),
        ccExample(.fact, .train, "Nora keeps Pico. Observation complete.", "Nora", "pet", "Pico"),
        ccExample(.fact, .train, "Iris keeps Golden Bear. Observation complete.", "Iris", "pet", "Golden Bear"),
        ccExample(.fact, .validation, "Mina keeps Silver Kit. Observation complete.", "Mina", "pet", "Silver Kit"),
        ccExample(.fact, .validation, "Omar keeps Rex. Observation complete.", "Omar", "pet", "Rex")
    ])
    let multiRule = multiSentence.induction(kind: .fact, relation: "pet").0
    let multiTransfer = multiSentence.observe("Zara keeps Silver Fox. Observation complete.")
    record(7, spanFact && spanQuestion && spanObservation.status == "reported" &&
           spanAnswer.text == "Silver Fox" && turkishRule && turkishTransfer.status == "reported" &&
           multiRule && multiTransfer.status == "reported" ? "PASS" : "FAIL",
           "variable-length spans, multiword values, one supervised Turkish surface and one two-sentence surface transferred to sealed identifiers")

    record(8, "PARTIAL", "historical context can be stored, but acquired question rules do not yet bind a context placeholder from independently labeled discourse")

    let alternate = CLRuntime(); _ = try alternate.handle("/development on")
    for relation in ["guide", "pet"] {
        try ccTeach(alternate, [
            ccExample(.question, .train, "Locate Ada friend", "Ada", relation),
            ccExample(.question, .train, "Locate Nora friend", "Nora", relation),
            ccExample(.question, .train, "Locate Iris friend", "Iris", relation),
            ccExample(.question, .validation, "Locate Mina friend", "Mina", relation),
            ccExample(.question, .validation, "Locate Omar friend", "Omar", relation)
        ])
        guard alternate.induction(kind: .question, relation: relation).0 else { throw CVError.invalid }
    }
    _ = try alternate.handle("/learn Zara's pet is Fox.")
    let alternativeAnswer = alternate.answer("Locate Zara friend")
    let alternativeTrace = alternate.lastTrace
    try ccTeach(alternate, [
        ccExample(.question, .train, "Who has Luna", "Luna", "^pet"),
        ccExample(.question, .train, "Who has Pico", "Pico", "^pet"),
        ccExample(.question, .train, "Who has Bear", "Bear", "^pet"),
        ccExample(.question, .validation, "Who has Kit", "Kit", "^pet"),
        ccExample(.question, .validation, "Who has Rex", "Rex", "^pet")
    ])
    let inverseRule = alternate.induction(kind: .question, relation: "^pet").0
    let inverseAnswer = alternate.answer("Who has Fox")
    record(9, alternativeAnswer.text == "Fox" &&
           alternativeTrace?.alternatives.contains("text-rule-1:unresolved-or-disagreement") == true &&
           alternativeAnswer.status.contains("text-rule-2") && inverseRule && inverseAnswer.text == "Zara" ? "PASS" : "FAIL",
           "failed guide path led to pet path with both areas restarted; learned inverse ^pet question resolved through inverse index")

    record(10, conversation.state.identity == "G-conversation-1" &&
           interactive.state.structuralGeneration == 1 && conversation.answer("Find Zara companion").text == "Fox" ? "PARTIAL" : "FAIL",
           "stable G and prior capability retained; local update is rule append, not a demonstrated generalization of an existing rule")

    let continued = CLRuntime(); _ = try continued.handle("/development on")
    _ = try continued.handle("/continuous on")
    for (person, pet) in [("Ada", "Luna"), ("Nora", "Pico"), ("Iris", "Bear"), ("Mina", "Kit")] {
        _ = try ccInteractivePair(continued, "\(person) shelters \(pet)", "That means \(person)'s pet is \(pet).")
    }
    let input = root.appendingPathComponent("continuous-test.phcl")
    let output = root.appendingPathComponent("continuous-continued.phcl")
    try continued.snapshot().write(to: input, options: .atomic)
    let child = try ccProcess(["--cc-restore-continue", input.path, output.path])
    let restored = try? CLRuntime(restoring: Data(contentsOf: output))
    record(11, child.0 == 0 && restored?.state.structuralGeneration == 1 &&
           restored?.state.continuous?.enabled == true && restored?.state.continuous?.interactions.count == 5 ? "PASS" : "FAIL",
           "separate process restored pending interaction/evidence and admitted next generation: \(child.1.trimmingCharacters(in: .whitespacesAndNewlines))")

    let script = ["/development on", "/continuous on",
        "Ada shelters Luna", "That means Ada's pet is Luna.",
        "Nora shelters Pico", "That means Nora's pet is Pico.",
        "Iris shelters Bear", "That means Iris's pet is Bear.",
        "Mina shelters Kit", "That means Mina's pet is Kit.",
        "Omar shelters Rex", "That means Omar's pet is Rex.",
        "Find Ada companion", "That asks what is Ada's pet?",
        "Find Nora companion", "That asks what is Nora's pet?",
        "Find Iris companion", "That asks what is Iris's pet?",
        "Find Mina companion", "That asks what is Mina's pet?",
        "Find Omar companion", "That asks what is Omar's pet?",
        "Zara shelters Fox", "yes", "Find Zara companion", "/trace Find Zara companion",
        "Unseen arbitrary wording?", "no", "/learning", "/exit"].joined(separator: "\n") + "\n"
    let transcript = try ccProcess(["--chat"], input: script)
    record(12, transcript.0 == 0 && transcript.1.contains("reported-from-text-rule-2]: Fox") &&
           transcript.1.contains("unresolved") && transcript.1.contains("admitted G generation 2") ? "PASS" : "FAIL",
           "native CLI multi-turn transcript includes two auto-acquired rules, unseen transfer, trace, unresolved and rejection")

    let isolated = CLRuntime()
    let offReply = try isolated.handle("/continuous on").0
    _ = try isolated.handle("/development on")
    _ = try isolated.handle("/continuous on")
    _ = try isolated.handle("/development off")
    let normalReply = try isolated.handle("Unexplained raw sentence").0
    let exploratory = CLRuntime(); _ = try exploratory.handle("/development on")
    exploratory.setJustifiedScoreForExperiment(0)
    try ccTeach(exploratory, [
        ccExample(.fact, .train, "Ada plus owns Luna", "Ada", "pet", "Luna", cohort: 0),
        ccExample(.fact, .train, "Nora and owns Pico", "Nora", "pet", "Pico", cohort: 0),
        ccExample(.fact, .train, "Iris and owns Bear", "Iris", "pet", "Bear", cohort: 0),
        ccExample(.fact, .train, "Zara and owns Fox", "Zara", "pet", "Fox", cohort: 0),
        ccExample(.fact, .validation, "Mina and owns Kit", "Mina", "pet", "Kit", cohort: 0),
        ccExample(.fact, .validation, "Omar and owns Rex", "Omar", "pet", "Rex", cohort: 0)
    ])
    for _ in 0..<20 where exploratory.state.structuralGeneration == 0 {
        _ = exploratory.induction(kind: .fact, relation: "pet")
    }
    record(13, offReply.status == "unresolved" && isolated.state.continuous?.enabled == false &&
           normalReply.status == "unresolved" && isolated.state.draws == 0 &&
           (exploratory.state.continuous?.exploredProposals ?? 0) > 0 &&
           exploratory.state.structuralGeneration == 1 &&
           APolicy().rate(mode: true, scoreBasisPoints: 8000, failures: 0) == 2000 &&
           APolicy().rate(mode: true, scoreBasisPoints: 0, failures: 8) == 6000 &&
           APolicy().rate(mode: false, scoreBasisPoints: 0, failures: 8) == 0 &&
           APolicy().rate(mode: true, scoreBasisPoints: nil, failures: 0) == nil ? "PASS" : "FAIL",
           "normal mode has no draws; seeded development evaluated a unique suffix proposal; 20% transition, configurable failure escalation, 60% cap and unknown success checked")

    let protected = try ccVerifyProtected(root: root)
    record(14, protected.0 && protected.1 >= 50 ? "PASS" : "FAIL",
           "\(protected.1) protected prechange source/original files audited; authorized continuation changes listed separately")

    let historical = CVEngine(); historical.setDevelopment(true)
    let historicalStart = ContinuousClock.now
    let historicalReply = historical.learn("Zara shelters Fox")
    let historicalMS = ccMS(historicalStart)
    let controlRows = [
        ccExample(.fact, .train, "Ada shelters Luna", "Ada", "pet", "Luna"),
        ccExample(.fact, .train, "Nora shelters Pico", "Nora", "pet", "Pico"),
        ccExample(.fact, .train, "Iris shelters Bear", "Iris", "pet", "Bear")
    ]
    let positionalStart = ContinuousClock.now
    let positional = clCandidates(controlRows, kind: .fact, relation: "pet")
    let positionalValue = positional.first.flatMap { clApply($0, raw: "Zara shelters Fox", area: 1)?.last }
    let positionalMS = ccMS(positionalStart)
    let ordinaryStart = ContinuousClock.now
    let words = controlRows.map { $0.raw.split(separator: " ").map(String.init) }
    let invariant = words[0].indices.filter { i in words.allSatisfy { $0.count == words[0].count && $0[i] == words[0][i] } }
    let sealedWords = "Zara shelters Fox".split(separator: " ").map(String.init)
    let ordinaryValue = invariant == [1] && sealedWords[1] == words[0][1] ? sealedWords[2] : nil
    let ordinaryMS = ccMS(ordinaryStart)
    let index = CLFactIndex(conversation.conversation.facts)
    let indexStart = ContinuousClock.now
    let indexedValue = index.resolve("Zara", path: ["pet"], area: 1)
    let indexedMS = ccMS(indexStart)
    _ = conversation.conversation.learnTyped(subject: "Fox", predicate: "color", object: "amber",
                                             source: "synthetic user observation", provenance: "synthetic-user-observation")
    let compositionIndex = CLFactIndex(conversation.conversation.facts)
    let compositionStart = ContinuousClock.now
    let composedValue = compositionIndex.resolve("Zara", path: ["pet", "color"], area: 1)
    let compositionMS = ccMS(compositionStart)
    let responseStart = ContinuousClock.now
    let continuousValue = conversation.answer("Find Zara companion").text
    let responseMS = ccMS(responseStart)
    let controls = [
        CCControl(method: "historical_fixed_parser", correct: historicalReply.status == "unresolved" ? 0 : 1,
                  total: 1, latencyMS: historicalMS, candidateEvaluations: 1,
                  note: "cannot parse sealed shelters wording"),
        CCControl(method: "current_CL_positional_induction", correct: positionalValue == "Fox" ? 1 : 0,
                  total: 1, latencyMS: positionalMS, candidateEvaluations: positional.count,
                  note: "same three labels and sealed raw text"),
        CCControl(method: "ordinary_incremental_anti_unification", correct: ordinaryValue == "Fox" ? 1 : 0,
                  total: 1, latencyMS: ordinaryMS, candidateEvaluations: invariant.count,
                  note: "independent scalar invariant-position control"),
        CCControl(method: "indexed_relationship_lookup", correct: indexedValue == "Fox" ? 1 : 0,
                  total: 1, latencyMS: indexedMS, candidateEvaluations: 1,
                  note: "same user-confirmed fact"),
        CCControl(method: "ordinary_typed_composition", correct: composedValue == "amber" ? 1 : 0,
                  total: 1, latencyMS: compositionMS, candidateEvaluations: 2,
                  note: "pet then color over same indexed facts"),
        CCControl(method: "continuous_acquired_route", correct: continuousValue == "Fox" ? 1 : 0,
                  total: 1, latencyMS: responseMS, candidateEvaluations: 1,
                  note: "complete response through acquired question rule")
    ]
    guard controls.dropFirst().allSatisfy({ $0.correct == 1 }) else { throw CVError.invalid }
    let result = CCResearchResult(cases: cases, benchmarks: benchmarks, controls: controls,
                                  tripleBaselineMS: tripleMS, tripleBaselineCount: tripleCount,
                                  transcript: transcript.1, originalDelta: "BLOCKED")
    try continuousReports(root: root, result: result, protected: protected)
    let pass = cases.filter { $0.status == "PASS" }.count
    let partial = cases.filter { $0.status == "PARTIAL" }.count
    let fail = cases.filter { $0.status == "FAIL" }.count
    return "Continuous conversation V0.1: \(pass) PASS, \(partial) PARTIAL, \(fail) FAIL; original Delta_PHS BLOCKED"
}
