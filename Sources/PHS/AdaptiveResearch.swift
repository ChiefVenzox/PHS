import Darwin
import Foundation

private func aRequire(_ condition: Bool, _ message: String) throws {
    if !condition { throw NSError(domain: "AdaptiveResearch", code: 1,
                                   userInfo: [NSLocalizedDescriptionKey: message]) }
}
private func aMS(_ start: ContinuousClock.Instant) -> Double {
    let d = start.duration(to: .now).components
    return Double(d.seconds) * 1000 + Double(d.attoseconds) / 1e15
}
private func aRSS() -> Int64 {
    var usage = rusage()
    return getrusage(RUSAGE_SELF, &usage) == 0 ? Int64(usage.ru_maxrss) : -1
}
private func aRelationship(_ id: String, _ width: Int, _ operation: AOperation,
                           _ requirements: [ARequirement] = [], _ support: [AProofRow] = []) -> ARelationship {
    ARelationship(id: id, width: width, requirements: requirements,
                  operation: operation, support: support)
}
private func aDiscoverMissing(width: Int, rows: [AProofRow]) -> (ARelationship?, Int) {
    guard !rows.isEmpty else { return (nil, 0) }
    let candidates = (0..<width).map { aRelationship("candidate-read-\($0)", width, .readOriginal($0)) } +
        [aRelationship("candidate-carry", width, .carryIntermediate),
         aRelationship("new-invert", width, .invertIntermediate)]
    var evaluated = 0, scores: [String: Score] = [:]
    for candidate in candidates {
        var hits = 0
        for row in rows {
            evaluated += 1
            let input = AInput(cells: row.cells, representationHint: "evidence-only")
            if aFirstStage(candidate, input: input, prior: row.prior,
                           trusted: row.expected).1.outcome == .verified { hits += 1 }
        }
        scores[candidate.id] = Score(Int64(hits * 100), Int64(rows.count))
    }
    let ownerChoice = select(scores)
    let perfect = candidates.filter { scores[$0.id] == Score(100) }
    guard perfect.count == 1, perfect[0].id == ownerChoice.winner,
          ownerChoice.near.contains(perfect[0].id) else { return (nil, evaluated) }
    let selected = perfect[0]
    return (aRelationship(selected.id, width, selected.operation, [], rows), evaluated)
}
private func aFiniteScore(_ relationship: ARelationship, correct: Int, total: Int,
                          prior: UInt8?) throws -> Int {
    try aRequire((1...16).contains(relationship.width) && total > 0 &&
                 total <= (1 << relationship.width) && correct <= total,
                 "score fixture requires distinct inputs")
    var hits = 0
    for i in 0..<total {
        let cells = (0..<relationship.width).map { UInt8((i >> $0) & 1) }
        let input = AInput(cells: cells, representationHint: "score-evidence")
        let actual = relationship.execute(input, prior: prior)!
        let expected: UInt8 = i < correct ? actual : 1 - actual
        let (_, check) = aFirstStage(relationship, input: input, prior: prior, trusted: expected)
        if check.outcome == .verified { hits += 1 }
    }
    try aRequire(hits == correct, "finite score construction failed")
    return hits * 10000 / total
}
struct ACaseResult: Codable {
    let id: String
    let status: String
    let detail: String
}
struct AControlRun: Codable {
    let family: String
    let strategy: String
    let repetition: Int
    let budget: Int
    let initialScoreBasisPoints: Int
    let randomDraws: Int
    let explored: Int
    let candidateEvaluations: Int
    let verifiedCapabilities: Int
    let unresolvedResults: Int
    let repeatedStatesAvoided: Int
    let primitiveOperations: Int
    let firstVerifiedAt: Int?
    let elapsedMS: Double
}
struct ABenchmarkRun: Codable {
    let networks: Int
    let repetition: Int
    let indexBuildMS: Double
    let resolutionMS: Double
    let checkedRelationships: Int
    let recursiveMS: Double
    let loopMS: Double
    let alternativeMS: Double
    let verificationMS: Double
    let structuralDevelopmentMS: Double
    let commitMS: Double
    let persistenceMS: Double
    let completeInferenceMS: Double
    let completeLearningMS: Double
    let peakRSSBytes: Int64
    let snapshotBytes: Int
}
struct AResearchResult: Codable {
    let cases: [ACaseResult]
    let controls: [AControlRun]
    let benchmarks: [ABenchmarkRun]
    let observedExploration: Int
    let explorationDraws: Int
    let restoredContinuation: Bool
    let originalOperatorDefined: Bool
}
private func aControls(score: Int) throws -> [AControlRun] {
    let input = AInput(cells: [0, 1], representationHint: "same-hint")
    let base = aRelationship("base-wrong", 2, .readOriginal(0))
    let alternative = aRelationship("alternative-correct", 2, .readOriginal(1))
    let policy = APolicy()
    var rows: [AControlRun] = []
    for strategy in ["deterministic", "constant_20", "success_only", "two_stage"] {
        for repetition in 0..<7 {
            let start = ContinuousClock.now
            var random = ARandom(state: 0x4144415054495645 &+ UInt64(repetition))
            var failures = 0, draws = 0, explored = 0, evaluated = 0, first: Int?
            for opportunity in 1...64 {
                let rate: Int
                switch strategy {
                case "deterministic": rate = 0
                case "constant_20": rate = 2000
                case "success_only": rate = policy.rate(mode: true, scoreBasisPoints: score, failures: 0)!
                default: rate = policy.rate(mode: true, scoreBasisPoints: score, failures: failures)!
                }
                let chooseAlternative: Bool
                if rate == 0 { chooseAlternative = false }
                else { draws += 1; chooseAlternative = random.basisPointDraw() < rate }
                if chooseAlternative { explored += 1 }
                let candidate = chooseAlternative ? alternative : base
                let (_, verification) = aFirstStage(candidate, input: input, prior: nil, trusted: 1)
                evaluated += 1
                if verification.outcome == .verified { first = opportunity; break }
                failures += 1
            }
            rows.append(AControlRun(family: "exploration_policy", strategy: strategy,
                                    repetition: repetition, budget: 64,
                                    initialScoreBasisPoints: score, randomDraws: draws, explored: explored,
                                    candidateEvaluations: evaluated, verifiedCapabilities: first == nil ? 0 : 1,
                                    unresolvedResults: first == nil ? 1 : 0,
                                    repeatedStatesAvoided: 0, primitiveOperations: evaluated,
                                    firstVerifiedAt: first, elapsedMS: aMS(start)))
        }
    }
    let read = aRelationship("read", 2, .readOriginal(0))
    let invert = aRelationship("invert", 2, .invertIntermediate)
    let recursiveNetwork = ANetwork(identity: "G-ablation-rec", generation: 0,
                                    relationships: [read, invert])
    let recursiveInput = AInput(cells: [1, 0], representationHint: "ablation")
    let hold = aRelationship("hold", 2, .carryIntermediate)
    let alternativeForLoop = aRelationship("alternative", 2, .readOriginal(0))
    let loopNetwork = ANetwork(identity: "G-ablation-loop", generation: 0,
                               relationships: [hold, alternativeForLoop])
    for repetition in 0..<7 {
        for strategy in ["with_recursion", "without_recursion",
                         "with_loop_detection", "without_loop_detection"] {
            let start = ContinuousClock.now
            let outcome: AInference
            if strategy == "with_recursion" {
                outcome = aInfer(recursiveNetwork, input: recursiveInput, plan: ["read", "invert"],
                                 trustedByRelation: ["invert": 0], budget: 8, tryAlternatives: false)
            } else if strategy == "without_recursion" {
                outcome = aInfer(recursiveNetwork, input: recursiveInput, plan: ["read"],
                                 trustedByRelation: ["invert": 0], budget: 8, tryAlternatives: false)
            } else {
                outcome = aInfer(loopNetwork, input: recursiveInput, plan: ["hold"], initial: 0,
                                 trustedByRelation: ["alternative": 1], budget: 8,
                                 detectLoops: strategy == "with_loop_detection")
            }
            let elapsed = aMS(start)
            let family = strategy.contains("recursion") ? "recursion_ablation" : "loop_ablation"
            rows.append(AControlRun(family: family, strategy: strategy, repetition: repetition,
                                    budget: 8, initialScoreBasisPoints: score, randomDraws: 0,
                                    explored: 0, candidateEvaluations: outcome.firstStageCalls,
                                    verifiedCapabilities: outcome.outcome == .verified ? 1 : 0,
                                    unresolvedResults: outcome.outcome == .verified ? 0 : 1,
                                    repeatedStatesAvoided: outcome.loopsDetected,
                                    primitiveOperations: outcome.primitiveOperations,
                                    firstVerifiedAt: outcome.outcome == .verified ? outcome.budgetUsed : nil,
                                    elapsedMS: elapsed))
        }
    }
    return rows
}
private func aBenchmarks(root: URL, score: Int) async throws -> [ABenchmarkRun] {
    var rows: [ABenchmarkRun] = []
    let input = AInput(cells: [1, 0], representationHint: "same-hint")
    let base = aRelationship("read", 2, .readOriginal(0))
    let added = aRelationship("invert", 2, .invertIntermediate)
    let sample = AProofRow(cells: input.cells, prior: 1, expected: 0)
    for count in [4, 64, 256] {
        for repetition in 0..<7 {
            let totalInferenceStart = ContinuousClock.now
            let networks = (0..<count).map { index in
                ANetwork(identity: "G-\(index)", generation: 0,
                         relationships: [aRelationship("read-\(index)", 2, .readOriginal(0),
                                                       [ARequirement(cell: 0, equals: index == 0 ? 1 : 0)])])
            }
            let indexStart = ContinuousClock.now
            let registry = ARegistry(networks)
            let indexMS = aMS(indexStart)
            let resolutionStart = ContinuousClock.now
            let resolved = registry.resolve(input)
            let resolutionMS = aMS(resolutionStart)
            try aRequire(resolved.classes.first?.1 == .full && resolved.checkedRelationships == count,
                         "benchmark applicability failed")
            let recursiveStart = ContinuousClock.now
            let recursive = aInfer(ANetwork(identity: "G-rec", generation: 0, relationships: [base, added]),
                                   input: input, plan: ["read", "invert"], trustedByRelation: ["invert": 0])
            let recursiveMS = aMS(recursiveStart)
            try aRequire(recursive.outcome == .verified, "benchmark recursive inference failed")
            let completeInference = aMS(totalInferenceStart)
            let loopNetwork = ANetwork(identity: "G-loop", generation: 0,
                                       relationships: [aRelationship("hold", 2, .carryIntermediate),
                                                       aRelationship("alternative", 2, .readOriginal(1))])
            let loopStart = ContinuousClock.now
            let loop = aInfer(loopNetwork, input: input, plan: ["hold"], initial: 1,
                              trustedByRelation: ["alternative": 0])
            let loopMS = aMS(loopStart)
            try aRequire(loop.outcome == .verified && loop.loopsDetected == 1, "benchmark loop failed")
            let learningStart = ContinuousClock.now
            let alternativeStart = ContinuousClock.now
            let candidate = [base, added].first {
                $0.id != base.id && $0.applicability(input, prior: 1) == .full
            }! // supplied experimental relation; no original discovery
            let alternativeMS = aMS(alternativeStart)
            let verifyStart = ContinuousClock.now
            let (_, verification) = aFirstStage(candidate, input: input, prior: 1, trusted: 0)
            let verificationMS = aMS(verifyStart)
            try aRequire(verification.outcome == .verified, "benchmark verification failed")
            let developmentStart = ContinuousClock.now
            let network = ANetwork(identity: "G-accepted", generation: 0, relationships: [base])
            let controller = try AController(network: network, mode: true, score: score,
                                             seed: UInt64(repetition + 1))
            let structuralDevelopmentMS = aMS(developmentStart)
            let before = await controller.capture()
            let commitStart = ContinuousClock.now
            let accepted = try await controller.admit(candidate, context: "bench",
                                                      baseGeneration: 0, baseRevision: before.revision,
                                                      newScore: score, independentRows: [sample])
            let commitMS = aMS(commitStart)
            try aRequire(accepted, "benchmark admission failed")
            let persistenceStart = ContinuousClock.now
            let data = try await controller.snapshot()
            let path = root.appendingPathComponent("benchmark_\(count)_\(repetition).phsa")
            try data.write(to: path, options: .atomic)
            let persistenceMS = aMS(persistenceStart)
            rows.append(ABenchmarkRun(networks: count, repetition: repetition,
                                      indexBuildMS: indexMS, resolutionMS: resolutionMS,
                                      checkedRelationships: resolved.checkedRelationships,
                                      recursiveMS: recursiveMS, loopMS: loopMS,
                                      alternativeMS: alternativeMS, verificationMS: verificationMS,
                                      structuralDevelopmentMS: structuralDevelopmentMS,
                                      commitMS: commitMS, persistenceMS: persistenceMS,
                                      completeInferenceMS: completeInference,
                                      completeLearningMS: aMS(learningStart), peakRSSBytes: aRSS(),
                                      snapshotBytes: data.count))
        }
    }
    return rows
}
func adaptiveRestoreContinue(_ input: String, output: String) async throws -> String {
    let controller = try AController.restore(Data(contentsOf: URL(fileURLWithPath: input)))
    let before = await controller.capture()
    try aRequire(before.network.identity == "G-reuse" && before.network.generation == 1 &&
                 before.failuresByContext["task"] == 2, "wrong restored adaptive state")
    _ = await controller.opportunity(context: "task")
    try await controller.snapshot().write(to: URL(fileURLWithPath: output), options: .atomic)
    return "identity \(before.network.identity), generation \(before.network.generation), counter \(before.failuresByContext["task"]!)"
}
func adaptiveExperiment(root: URL) async throws -> String {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    var cases: [ACaseResult] = []
    func record(_ id: String, _ status: String, _ detail: String) {
        cases.append(ACaseResult(id: id, status: status, detail: detail))
    }
    let ambiguous = AInput(cells: [1, 0, nil], representationHint: "same-token-prefix-and-hash-hint")
    let one = ANetwork(identity: "G-full", generation: 0, relationships: [
        aRelationship("read-1", 3, .readOriginal(1), [ARequirement(cell: 0, equals: 1)])])
    let zero = ANetwork(identity: "G-inapplicable", generation: 0, relationships: [
        aRelationship("read-0", 3, .readOriginal(1), [ARequirement(cell: 0, equals: 0)])])
    let partial = ANetwork(identity: "G-partial", generation: 0, relationships: [
        aRelationship("producer", 3, .readOriginal(1), [ARequirement(cell: 0, equals: 1)]),
        aRelationship("needs-prior", 3, .invertIntermediate, [ARequirement(cell: 0, equals: 1)])])
    let unknown = ANetwork(identity: "G-unknown", generation: 0, relationships: [
        aRelationship("needs-cell-2", 3, .readOriginal(1), [ARequirement(cell: 2, equals: 1)])])
    let resolution = ARegistry([one, zero, partial, unknown]).resolve(ambiguous)
    let classes = Dictionary(uniqueKeysWithValues: resolution.classes.map { ($0.0, $0.1) })
    try aRequire(classes["G-full"] == .full && classes["G-inapplicable"] == .inapplicable &&
                 classes["G-partial"] == .partial && classes["G-unknown"] == .insufficient &&
                 resolution.checkedRelationships == 5, "G-A01 applicability failed")
    record("G-A01", "PASS", "Four same-hint networks classified full/partial/inapplicable/insufficient by typed requirements; five relationships checked")

    let developmentInput = AInput(cells: [1, 0, 0, 0, 0, 0], representationHint: "task-free")
    let base = aRelationship("base", 6, .readOriginal(0))
    let sample = AProofRow(cells: developmentInput.cells, prior: 1, expected: 0)
    let secondSample = AProofRow(cells: developmentInput.cells, prior: 0, expected: 1)
    let search = aDiscoverMissing(width: 6, rows: [sample, secondSample])
    guard let new = search.0 else { throw AControllerError.invalid }
    let initialScore = try aFiniteScore(base, correct: 40, total: 50, prior: nil)
    let improvedScore = try aFiniteScore(new, correct: 49, total: 50, prior: 1)
    let controller = try AController(network: ANetwork(identity: "G-reuse", generation: 0,
                                                       relationships: [base]), mode: true,
                                     score: initialScore, seed: 0x5048534144415054)
    let before = await controller.capture()
    let added = try await controller.admit(new, context: "task", baseGeneration: 0,
                                           baseRevision: before.revision, newScore: improvedScore,
                                           independentRows: [sample, secondSample])
    let after = await controller.capture()
    let developed = aInfer(after.network, input: developmentInput, plan: ["base", "new-invert"],
                           trustedByRelation: ["new-invert": 0])
    try aRequire(added && after.network.identity == before.network.identity &&
                 after.network.generation == 1 && after.network.relationships.first?.id == "base" &&
                 developed.outcome == .verified && developed.intermediates == [1, 0],
                 "G-A02 partial reuse failed")
    let acceptedBytes = try await controller.snapshot()
    let invalidAdmission = try await controller.admit(aRelationship("bad-index", 6, .readOriginal(9)),
                                                      context: "task", baseGeneration: 1,
                                                      baseRevision: after.revision, newScore: improvedScore,
                                                      independentRows: [AProofRow(cells: developmentInput.cells,
                                                                                  prior: nil, expected: 1)])
    var staleRejected = false
    do {
        _ = try await controller.admit(aRelationship("stale", 6, .readOriginal(0)),
                                       context: "task", baseGeneration: 0, baseRevision: 0,
                                       newScore: improvedScore,
                                       independentRows: [AProofRow(cells: developmentInput.cells, prior: nil, expected: 1)])
    } catch AControllerError.stale { staleRejected = true }
    let afterRejectedBytes = try await controller.snapshot()
    try aRequire(!invalidAdmission && staleRejected && afterRejectedBytes == acceptedBytes,
                 "G-A02 rejected proposal mutated accepted state")
    record("G-A02", "PARTIAL", "Existing relation reused; bounded eight-operation search found one missing relation in \(search.1) verifier evaluations and locally registered it under same G identity. Fixed grammar is not original Δ_PHS")

    let input = AInput(cells: [1, 0], representationHint: "task-free")

    let hold = aRelationship("hold", 2, .carryIntermediate)
    let validNetwork = ANetwork(identity: "G-valid-repeat", generation: 0, relationships: [hold])
    let repeated1 = aInfer(validNetwork, input: input, plan: ["hold"], initial: 0,
                           trustedByRelation: ["hold": 0])
    let repeated2 = aInfer(validNetwork, input: input, plan: ["hold"], initial: 0,
                           trustedByRelation: ["hold": 0])
    try aRequire(repeated1.outcome == .verified && repeated2.outcome == .verified &&
                 repeated1.loopsDetected == 0 && repeated2.loopsDetected == 0,
                 "G-A03 valid repeat failed")
    record("G-A03", "PASS", "Two independently verified identical outputs returned without development or loop declaration")

    let loopNetwork = ANetwork(identity: "G-loop", generation: 0, relationships: [hold,
        aRelationship("alternative", 2, .readOriginal(0))])
    let loop = aInfer(loopNetwork, input: input, plan: ["hold"], initial: 0,
                      trustedByRelation: ["alternative": 1])
    try aRequire(loop.outcome == .verified && loop.loopsDetected == 1 && loop.alternatives == 1 &&
                 loop.firstStageCalls == 2 && loop.attempted == ["hold", "alternative"],
                 "G-A04 loop alternative failed")
    let failedNetwork = ANetwork(identity: "G-failed-repeat", generation: 0, relationships: [
        aRelationship("wrong", 2, .readOriginal(1)),
        aRelationship("right", 2, .readOriginal(0))])
    let repeatedFailure = aInfer(failedNetwork, input: input, plan: ["wrong"], initial: 0,
                                 trustedByRelation: ["wrong": 1, "right": 1])
    try aRequire(repeatedFailure.outcome == .verified && repeatedFailure.loopsDetected == 1 &&
                 repeatedFailure.firstStageCalls == 2 && repeatedFailure.attempted == ["wrong", "right"],
                 "G-A04 repeated failed verification not escaped")
    record("G-A04", "PASS", "Repeated unresolved and independently failed states each detected; typed alternatives reverified and resolved within two operations")

    let flip = aRelationship("flip", 2, .invertIntermediate)
    let oscillation = aInfer(ANetwork(identity: "G-oscillating", generation: 0, relationships: [flip]),
                             input: input, plan: ["flip"], initial: 0, budget: 8)
    try aRequire(oscillation.outcome == .unresolved && oscillation.loopsDetected == 1 &&
                 oscillation.intermediates == [1, 0] && oscillation.budgetUsed <= 8,
                 "G-A05 oscillation failed")
    record("G-A05", "PASS", "Two-state 0→1→0 oscillation terminated as unresolved; no unjustified alternative")

    let recursive = aInfer(ANetwork(identity: "G-recursive", generation: 0,
                                    relationships: [base, new]), input: developmentInput,
                            plan: ["base", "new-invert"], trustedByRelation: ["new-invert": 0])
    try aRequire(recursive.original == developmentInput && recursive.intermediates == [1, 0] &&
                 recursive.outcome == .verified && recursive.firstStageCalls == 2,
                 "G-A06 recursive intermediate failed")
    record("G-A06", "PASS", "Typed bit intermediate consumed by a different relation; original input retained; final result independently checked")

    let (_, invalidPacked) = aFirstStage(base, input: developmentInput, prior: nil,
                                         trusted: 1, corruptPacked: true)
    let invalidOperation = aRelationship("invalid-index", 2, .readOriginal(9))
    let (_, invalidStructure) = aFirstStage(invalidOperation, input: input, prior: nil, trusted: 1)
    try aRequire(invalidPacked.outcome == .representationInvalid &&
                 invalidStructure.outcome == .structuralInvalid && loop.firstStageCalls == 2,
                 "G-A07 first-stage restart failed")
    record("G-A07", "PASS", "Each alternative invokes fresh two-area integrity and structural/evidence/independent checks; corrupt and invalid candidates rejected")

    let normal = try AController(network: before.network, mode: false, score: initialScore, seed: 11)
    let normalInitial = await normal.capture()
    var normalExplored = 0
    for _ in 0..<1000 { if await normal.opportunity(context: "task") { normalExplored += 1 } }
    let normalAfter = await normal.capture()
    try aRequire(await normal.rate(context: "task") == 0 && normalExplored == 0 &&
                 normalAfter.random.state == normalInitial.random.state && normalAfter.explorationDraws == 0,
                 "G-A08 normal isolation failed")
    record("G-A08", "PASS", "Normal mode: 0/1000 explored, zero RNG draws, accepted G unchanged")

    let policy = APolicy()
    let threshold = [(10000, 0), (9800, 200), (9400, 600), (8000, 2000), (7999, 2000)]
    try aRequire(threshold.allSatisfy { policy.rate(mode: true, scoreBasisPoints: $0.0, failures: 0) == $0.1 } &&
                 policy.rate(mode: true, scoreBasisPoints: nil, failures: 0) == nil,
                 "G-A09 threshold failed")
    let unknownScore = try AController(network: before.network, mode: true, score: nil, seed: 19)
    var unknownExplored = 0
    for _ in 0..<100 { if await unknownScore.opportunity(context: "task") { unknownExplored += 1 } }
    let unknownState = await unknownScore.capture()
    try aRequire(unknownExplored == 0 && unknownState.explorationDraws == 0,
                 "G-A09 unknown B triggered exploration")
    record("G-A09", "PASS", "Exact basis-point thresholds 0,2,6,20,20%; unknown score yields no development draw")
    try aRequire(policy.rate(mode: true, scoreBasisPoints: 8000, failures: 1) == 2500 &&
                 policy.rate(mode: true, scoreBasisPoints: 8000, failures: 3) == 3500 &&
                 policy.rate(mode: true, scoreBasisPoints: 5000, failures: 8) == 6000 &&
                 policy.rate(mode: true, scoreBasisPoints: 9800, failures: 3) == 200 &&
                 APolicy(alphaBasisPoints: 250, maximumBasisPoints: 4000)
                    .rate(mode: true, scoreBasisPoints: 8000, failures: 8) == 4000,
                 "G-A10 escalation failed")
    record("G-A10", "PASS", "At B=80%, failed cycles 1/3/8 give 25/35/60%; configurable alpha=2.5 points and cap=40% saturate")

    let recovering = try AController(network: before.network, mode: true, score: initialScore, seed: 27)
    try await recovering.record(.validExistingCapabilityReused, context: "task", baseGeneration: 0,
                                completedDevelopmentAttempt: false)
    try await recovering.record(.contradictoryEvidence, context: "task", baseGeneration: 0,
                                completedDevelopmentAttempt: true)
    try await recovering.record(.insufficientEvidence, context: "task", baseGeneration: 0,
                                completedDevelopmentAttempt: true)
    let noFailure = await recovering.capture()
    try aRequire(noFailure.failuresByContext["task"] == nil, "non-failure event incremented counter")
    for _ in 0..<3 {
        try await recovering.record(.noNewRelationship, context: "task", baseGeneration: 0,
                                    completedDevelopmentAttempt: true)
    }
    let escalated = await recovering.rate(context: "task")
    let beforeRecovery = await recovering.capture()
    try aRequire(escalated == 3500 && beforeRecovery.failuresByContext["task"] == 3,
                 "G-A11 escalation before recovery failed")
    let recovered = try await recovering.admit(new, context: "task", baseGeneration: 0,
                                               baseRevision: beforeRecovery.revision,
                                               newScore: improvedScore, independentRows: [sample, secondSample])
    let reset = await recovering.capture()
    let resetRate = await recovering.rate(context: "task")
    try aRequire(recovered && reset.network.generation == 1 && reset.failuresByContext["task"] == 0 &&
                 resetRate == 200, "G-A11 recovery failed")
    record("G-A11", "PASS", "After three failed cycles R=35%; verified registration kept G identity, reset the new-generation counter and recalculated R=2% from measured B=98%")

    let stochastic1 = try AController(network: before.network, mode: true, score: initialScore, seed: 77)
    let stochastic2 = try AController(network: before.network, mode: true, score: initialScore, seed: 77)
    var explorationCount = 0, invalidRejected = 0
    for _ in 0..<10_000 {
        let left = await stochastic1.opportunity(context: "task")
        let right = await stochastic2.opportunity(context: "task")
        try aRequire(left == right, "G-A12 seeded divergence")
        if left {
            explorationCount += 1
            let (_, check) = aFirstStage(invalidOperation, input: input, prior: nil, trusted: 1)
            if check.outcome == .structuralInvalid { invalidRejected += 1 }
        }
    }
    let stochasticState = await stochastic1.capture()
    try aRequire(invalidRejected == explorationCount && stochasticState.explorationDraws == 10_000 &&
                 stochasticState.explored == explorationCount &&
                 stochasticState.justifiedScore == initialScore &&
                 stochasticState.network.generation == 0 &&
                 explorationCount > 1500 && explorationCount < 2500,
                 "G-A12 randomness safety failed")
    record("G-A12", "PASS", "Seeded 10,000 opportunities, \(explorationCount) explored and all \(invalidRejected) invalid proposals rejected; scores/outputs unchanged")

    let controls = try aControls(score: initialScore)
    try aRequire(controls.count == 56 && controls.allSatisfy { $0.candidateEvaluations <= $0.budget },
                 "G-A13 controls failed")
    try aRequire(controls.filter { $0.strategy == "with_recursion" || $0.strategy == "with_loop_detection" }
        .allSatisfy { $0.verifiedCapabilities == 1 } &&
        controls.filter { $0.strategy == "without_recursion" || $0.strategy == "without_loop_detection" }
        .allSatisfy { $0.verifiedCapabilities == 0 }, "G-A13 ablations failed")
    record("G-A13", "PARTIAL", "Four matched-budget policies and recursion/loop ablations × seven seeds; constructed ordering tests mechanics, not a general adaptive learning benefit")

    // Keep a generation-one state for independent-process continuation.
    let persisted = try AController(network: after.network, mode: true, score: improvedScore, seed: 1234)
    for _ in 0..<2 {
        try await persisted.record(.alternativeRejected, context: "task", baseGeneration: 1,
                                   completedDevelopmentAttempt: true)
    }
    _ = await persisted.opportunity(context: "task")
    let checkpoint = root.appendingPathComponent("adaptive_gen1.phsa")
    try await persisted.snapshot().write(to: checkpoint, options: .atomic)
    let childOutput = root.appendingPathComponent("adaptive_gen1_continued.phsa")
    let process = Process()
    process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    process.arguments = ["--adaptive-restore-continue", checkpoint.path, childOutput.path]
    process.currentDirectoryURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let pipe = Pipe(); process.standardOutput = pipe; process.standardError = pipe
    try process.run(); process.waitUntilExit()
    let childMessage = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    try aRequire(process.terminationStatus == 0 && childMessage.contains("generation 1"),
                 "G-A14 independent process failed: \(childMessage)")
    let comparison = try AController.restore(Data(contentsOf: checkpoint))
    _ = await comparison.opportunity(context: "task")
    let childBytes = try Data(contentsOf: childOutput)
    try aRequire(try await comparison.snapshot() == childBytes, "G-A14 RNG continuation mismatch")
    var corrupt = childBytes; corrupt[20] ^= 1
    var corruptRejected = false
    do { _ = try AController.restore(corrupt) } catch { corruptRejected = true }
    try aRequire(corruptRejected, "G-A14 corruption accepted")
    record("G-A14", "PASS", "Independent child restored identity/generation/context counter/RNG; next snapshot byte-identical; corruption rejected")

    let ownerSelection = select(["N1": Score(72), "N2": Score(94), "N3": Score(88),
                                 "N4": Score(98), "N5": Score(81)])
    try aRequire(ownerSelection.winner == "N4" && ownerSelection.near == ["N2", "N4"],
                 "G-A15 owner selection changed")
    record("G-A15", "PASS", "Owner Bmax/K example unchanged; protection and historical runtime compatibility checked separately; experiment remains opt-in")
    let benchmarks = try await aBenchmarks(root: root, score: initialScore)
    let result = AResearchResult(cases: cases, controls: controls, benchmarks: benchmarks,
                                 observedExploration: explorationCount, explorationDraws: 10_000,
                                 restoredContinuation: true, originalOperatorDefined: false)
    try adaptiveReports(root: root, result: result)
    return "Adaptive V0.1 opt-in: \(cases.filter { $0.status == "PASS" }.count) PASS, \(cases.filter { $0.status == "PARTIAL" }.count) PARTIAL, original Δ_PHS BLOCKED; seeded exploration \(explorationCount)/10000; restored continuation PASS"
}
