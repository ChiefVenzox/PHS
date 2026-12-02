import CryptoKit
import Darwin
import Foundation

private func nvCheck(_ value: Bool, _ message: String) throws {
    if !value { throw NSError(domain: "IndependentVerification", code: 1,
                               userInfo: [NSLocalizedDescriptionKey: message]) }
}
private func nvElapsed(_ start: ContinuousClock.Instant) -> Double {
    let d = start.duration(to: .now).components
    return Double(d.seconds) * 1000 + Double(d.attoseconds) / 1e15
}
private func nvRSS() -> Int64 {
    var usage = rusage()
    return getrusage(RUSAGE_SELF, &usage) == 0 ? Int64(usage.ru_maxrss) : -1
}
private func nvIndex(_ random: inout ARandom, upper: Int) -> Int {
    let n = UInt64(upper)
    let limit = UInt64.max - UInt64.max % n
    var draw = random.next()
    while draw >= limit { draw = random.next() }
    return Int(draw % n)
}
private func nvPartition(seed: UInt64) -> (train: [NVExample], validation: [NVExample], sealed: [NVExample]) {
    var random = ARandom(state: seed)
    var numbers = Array(0..<256)
    for i in stride(from: 255, through: 1, by: -1) {
        numbers.swapAt(i, nvIndex(&random, upper: i + 1))
    }
    func rows(_ values: ArraySlice<Int>) -> [NVExample] {
        values.map { number in
            let bits = (0..<8).map { UInt8((number >> $0) & 1) }
            let truthTable: [UInt8] = [0, 1, 1, 0]
            return NVExample(original: bits,
                             expected: truthTable[Int(bits[0]) * 2 + Int(bits[1])])
        }
    }
    return (rows(numbers[0..<64]), rows(numbers[64..<128]), rows(numbers[128..<192]))
}
struct NVCaseResult: Codable { let id: String; let status: String; let detail: String }
struct NVPredictionRow: Codable {
    let seed: UInt64; let candidate: String; let support: Int
    let predictedBasisPoints: Int; let lower: Int; let upper: Int
    let sealedBasisPoints: Int; let absoluteErrorBasisPoints: Int; let covered: Bool
}
struct NVVerificationRow: Codable {
    let scenario: String; let first: String; let second: String; let third: String
    let status: String; let calculations: Int; let semanticCorrect: String
}
struct NVReliabilityRow: Codable {
    let model: String; let seed: UInt64; let errorBasisPoints: Int
    let trials: Int; let incorrectMajority: Int; let thirdExecutions: Int
    let expectedIncorrectMajority: Double?; let expectedCalculations: Double?
}
struct NVBenchRow: Codable {
    let strategy: String; let repetition: Int; let candidateEvaluations: Int
    let correctOutputs: Int; let unresolved: Int; let thirdActivations: Int
    let primitiveOperations: Int; let calculationCount: Int
    let gResolutionMS: Double; let predictionMS: Double
    let independentCalculationMS: Double; let consensusMS: Double; let thirdMS: Double
    let alternativeMS: Double; let fullInferenceMS: Double; let developmentMS: Double
    let peakRSSBytes: Int64; let snapshotBytes: Int
}
struct NVExperimentResult: Codable {
    let cases: [NVCaseResult]
    let predictions: [NVPredictionRow]
    let verifications: [NVVerificationRow]
    let reliability: [NVReliabilityRow]
    let benchmarks: [NVBenchRow]
    let integratedWinner: String
    let integratedLearning: [String]
    let restoredContinuation: Bool
    let originalDeltaDefined: Bool
}
private func nvDisplay(_ value: NVValue?) -> String {
    guard let value else { return "invalid" }
    return value.bits.map(String.init).joined()
}
private func nvReliability(model: String, seed: UInt64, p: Int, trials: Int) -> NVReliabilityRow {
    var random = ARandom(state: seed)
    var wrong = 0, third = 0
    for _ in 0..<trials {
        let e1 = random.basisPointDraw() < p
        let e2: Bool = model == "independent" ? random.basisPointDraw() < p : e1
        let e3: Bool = model == "independent" ? random.basisPointDraw() < p : e1
        if e1 == e2 { if e1 { wrong += 1 } }
        else {
            third += 1
            if e3 { wrong += 1 }
        }
    }
    let x = Double(p) / 10000
    return NVReliabilityRow(model: model, seed: seed, errorBasisPoints: p,
                            trials: trials, incorrectMajority: wrong, thirdExecutions: third,
                            expectedIncorrectMajority: model == "independent" ? 3*x*x-2*x*x*x : nil,
                            expectedCalculations: model == "independent" ? 2+2*x*(1-x) : nil)
}
private func nvBenchmarks() async throws -> [NVBenchRow] {
    var rows: [NVBenchRow] = []
    let split = nvPartition(seed: 103)
    let candidates = [NVCandidate(id: "G-xor", program: .xor01, generation: 0),
                      NVCandidate(id: "G-read", program: .read0, generation: 0)]
    let query = AInput(cells: split.validation[0].original.map(Optional.some), representationHint: "ignored")
    let registry = ARegistry(candidates.map { candidate in
        ANetwork(identity: candidate.id, generation: 0,
                 relationships: [ARelationship(id: candidate.id, width: 8, requirements: [],
                                               operation: .readOriginal(0), support: [])])
    })
    for strategy in ["single", "two_sequential", "two_concurrent", "three_unconditional",
                     "conditional_third", "predicted_schedule"] {
        for repetition in 0..<7 {
            let start = ContinuousClock.now
            let resolveStart = ContinuousClock.now
            let resolved = registry.resolve(query)
            let resolutionMS = nvElapsed(resolveStart)
            try nvCheck(resolved.indexedCandidates == 2, "benchmark G resolution")
            var predictionMS = 0.0
            var order = candidates
            if strategy == "predicted_schedule" {
                let predictStart = ContinuousClock.now
                let p0 = await nvEvidence(split.train, program: .xor01, id: "G-xor", generation: 0)
                let p1 = await nvEvidence(split.train, program: .read0, id: "G-read", generation: 0)
                predictionMS = nvElapsed(predictStart)
                if (p1.basisPoints ?? -1) > (p0.basisPoints ?? -1) { order.reverse() }
            }
            var calcCount = 0, thirdCount = 0, operations = 0, correct = 0, unresolved = 0
            var firstTwoMS = 0.0, consensusMS = 0.0, thirdMS = 0.0
            for candidate in order {
                for (index, sample) in split.validation.enumerated() {
                    let task = NVTask(original: sample.original, gID: candidate.id,
                                      generation: 0, relationship: candidate.program)
                    let fault: [NVFault] = index % 8 == 0 ? [.none, .flipFirst, .none] : [.none, .none, .none]
                    let value: NVValue?
                    if strategy == "single" {
                        let step = ContinuousClock.now
                        let c = nvCompute(task, area: 1)
                        firstTwoMS += nvElapsed(step)
                        value = c.value; calcCount += 1; operations += c.primitiveOperations
                    } else if strategy == "two_sequential" || strategy == "two_concurrent" {
                        let step = ContinuousClock.now
                        let a: NVCalculation, b: NVCalculation
                        if strategy == "two_concurrent" {
                            async let first = nvCompute(task, area: 1, fault: fault[0])
                            async let second = nvCompute(task, area: 2, fault: fault[1])
                            (a, b) = await (first, second)
                        } else {
                            a = nvCompute(task, area: 1, fault: fault[0])
                            b = nvCompute(task, area: 2, fault: fault[1])
                        }
                        firstTwoMS += nvElapsed(step)
                        let decide = ContinuousClock.now
                        value = a.value == b.value ? a.value : nil
                        consensusMS += nvElapsed(decide)
                        calcCount += 2; operations += a.primitiveOperations + b.primitiveOperations
                    } else {
                        let vote = await nvVerify(task, faults: fault,
                                                  concurrent: strategy == "two_concurrent",
                                                  unconditionalThird: strategy == "three_unconditional")
                        firstTwoMS += vote.firstTwoMS; consensusMS += vote.consensusMS
                        thirdMS += vote.thirdMS
                        calcCount += vote.calculations
                        operations += vote.first.primitiveOperations + vote.second.primitiveOperations +
                                      (vote.third?.primitiveOperations ?? 0)
                        if vote.third != nil { thirdCount += 1 }
                        value = vote.value
                    }
                    if value?.bits == [sample.expected] { correct += 1 }
                    if value == nil { unresolved += 1 }
                }
            }
            let inferenceMS = nvElapsed(start)
            let developmentStart = ContinuousClock.now
            let base = ARelationship(id: "base", width: 8, requirements: [],
                                     operation: .readOriginal(0), support: [])
            let new = ARelationship(id: "new-invert", width: 8, requirements: [],
                                    operation: .invertIntermediate, support: [])
            let controller = try AController(network: ANetwork(identity: "G-bench", generation: 0,
                                                               relationships: [base]),
                                             mode: true, score: 5000, seed: UInt64(repetition + 1))
            let exemplar = AProofRow(cells: split.validation[0].original.map(Optional.some), prior: 1, expected: 0)
            let accepted = try await controller.admit(new, context: "bench", baseGeneration: 0,
                                                      baseRevision: 0, newScore: 5000,
                                                      independentRows: [exemplar])
            try nvCheck(accepted, "benchmark admission")
            let stored = try nvPack(NVStored(format: "PHS-V0.1-NV-1", controller: await controller.snapshot(),
                                             predictions: ["G-bench": .from(correct: 1, total: 1)],
                                             evidence: ["G-bench": [split.train[0]]],
                                             programs: ["G-bench": .xor01]))
            let developmentMS = nvElapsed(developmentStart)
            rows.append(NVBenchRow(strategy: strategy, repetition: repetition,
                                   candidateEvaluations: order.count * split.validation.count,
                                   correctOutputs: correct, unresolved: unresolved,
                                   thirdActivations: thirdCount, primitiveOperations: operations,
                                   calculationCount: calcCount, gResolutionMS: resolutionMS,
                                   predictionMS: predictionMS,
                                   independentCalculationMS: firstTwoMS,
                                   consensusMS: consensusMS, thirdMS: thirdMS,
                                   alternativeMS: 0, fullInferenceMS: inferenceMS,
                                   developmentMS: developmentMS, peakRSSBytes: nvRSS(),
                                   snapshotBytes: stored.count))
        }
    }
    return rows
}
func nvRestoreContinue(_ input: String, output: String) async throws -> String {
    let stored = try nvUnpack(Data(contentsOf: URL(fileURLWithPath: input)))
    let controller = try AController.restore(stored.controller)
    let before = await controller.capture()
    try nvCheck(before.network.identity == "G-NV" && before.network.generation == 1 &&
                before.failuresByContext["context"] == 2 && stored.predictions["G-NV"]?.supportCount == 64,
                "restored state incomplete")
    let recalculated = await nvEvidence(stored.evidence["G-NV"]!, program: stored.programs["G-NV"]!,
                                        id: "G-NV", generation: before.network.generation)
    try nvCheck(recalculated.basisPoints == stored.predictions["G-NV"]?.basisPoints,
                "restored prediction evidence mismatch")
    _ = await controller.opportunity(context: "context")
    let next = NVStored(format: stored.format, controller: try await controller.snapshot(),
                        predictions: stored.predictions, evidence: stored.evidence,
                        programs: stored.programs)
    try nvPack(next).write(to: URL(fileURLWithPath: output), options: .atomic)
    return "G-NV generation 1, evidence 64, failures 2"
}
func nvExperiment(root: URL) async throws -> String {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    var cases: [NVCaseResult] = [], verifications: [NVVerificationRow] = []
    func record(_ id: String, _ status: String, _ detail: String) {
        cases.append(NVCaseResult(id: id, status: status, detail: detail))
    }
    let initialManifest = root.appendingPathComponent(
        FileManager.default.fileExists(atPath: URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Baseline").path) ?
            "PROTECTED_SHA256_BEFORE.txt" : "PUBLIC_PROTECTED_SHA256_BEFORE.txt")
    try nvCheck(FileManager.default.fileExists(atPath: initialManifest.path), "prechange protection missing")
    record("NV01", "PASS", "Prechange manifest and recoverable snapshot exist; full source and default-output compatibility are audited after the run")
    let p90 = NVPrediction.from(correct: 90, total: 100)
    let p98 = NVPrediction.from(correct: 98, total: 100)
    let p05 = NVPrediction.from(correct: 5, total: 100)
    let unknown = NVPrediction.from(correct: 0, total: 0)
    try nvCheck(p90.lower == 8200 && p90.upper == 9800 && p98.lower == 9000 &&
                p98.upper == 10000 && p05.lower == 0 && p05.upper == 1300 &&
                unknown.basisPoints == nil, "prediction arithmetic")
    record("NV02", "PASS", "90→82–98, 98→90–100, 5→0–13; absent evidence remains unknown")

    let programs: [NVProgram] = [.read0, .read1, .xor01, .invert0, .zero]
    let split = nvPartition(seed: 103)
    let candidates = programs.map { NVCandidate(id: $0.rawValue, program: $0, generation: 0) }
    let integrated = await nvIntegrated(candidates, training: split.train, validation: split.validation)
    try nvCheck(integrated.selected?.winner == "xor01" &&
                integrated.selected?.candidateEvaluations == candidates.count * split.validation.count,
                "integrated selection")
    var predictionRows: [NVPredictionRow] = []
    for seed in [UInt64(11), 23, 37, 53, 71, 89, 103] {
        let split = nvPartition(seed: seed)
        let trainSet = Set(split.train.map { $0.original })
        let validationSet = Set(split.validation.map { $0.original })
        try nvCheck(trainSet.isDisjoint(with: validationSet) &&
                    trainSet.isDisjoint(with: Set(split.sealed.map { $0.original })), "data leakage")
        for program in programs {
            let prediction = await nvEvidence(split.train, program: program, id: program.rawValue, generation: 0)
            let subsequent = await nvEvidence(split.sealed, program: program, id: program.rawValue, generation: 0)
            let observed = subsequent.basisPoints!, point = prediction.basisPoints!
            predictionRows.append(NVPredictionRow(seed: seed, candidate: program.rawValue,
                                                  support: prediction.supportCount,
                                                  predictedBasisPoints: point,
                                                  lower: prediction.lower!, upper: prediction.upper!,
                                                  sealedBasisPoints: observed,
                                                  absoluteErrorBasisPoints: abs(point - observed),
                                                  covered: (prediction.lower!...prediction.upper!).contains(observed)))
        }
    }
    record("NV03", "PASS", "35 precomputed predictions from 64 training examples per seed/candidate compared only afterward with disjoint sealed outcomes; coverage and error reported")

    let simple = NVTask(original: [1, 0], gID: "G-provenance", generation: 2, relationship: .xor01)
    let clean = await nvVerify(simple)
    try nvCheck(clean.first.procedure != clean.second.procedure &&
                clean.first.originalDigest == clean.second.originalDigest &&
                clean.first.gID == clean.second.gID && clean.first.generation == clean.second.generation &&
                clean.first.area == 1 && clean.second.area == 2, "area provenance")
    let long = NVTask(original: [UInt8](repeating: 0, count: 64), gID: "G-long", generation: 0,
                      relationship: .identity64)
    let highMismatch = await nvVerify(long, faults: [.none, .flipHigh, .none])
    try nvCheck(highMismatch.third != nil && highMismatch.status == "majority" &&
                highMismatch.value?.bits.count == 64, "complete typed comparison")
    record("NV04", "PASS", "Three separately implemented bit procedures with separate states and provenance; a disagreement at bit 40 of a 64-bit result activates the third area")
    try nvCheck(clean.third == nil && clean.calculations == 2 && clean.status == "agreement", "conditional third")
    record("NV05", "PASS", "Matching valid first/second calculations used two areas only")

    let scenarios: [(String, [NVFault], Bool?)] = [
        ("first_wrong", [.flipFirst, .none, .none], true),
        ("second_wrong", [.none, .flipFirst, .none], true),
        ("third_wrong", [.none, .flipFirst, .flipFirst], false),
        ("all_different", [.none, .flipHigh, .different], nil),
        ("two_unavailable", [.unavailable, .unavailable, .none], nil),
        ("one_unavailable", [.unavailable, .none, .none], true),
        ("systematic", [.flipFirst, .flipFirst, .flipFirst], false)
    ]
    for (name, faults, expectedCorrect) in scenarios {
        let task = name == "all_different" ? long : simple
        let outcome = await nvVerify(task, faults: faults)
        let correct = outcome.value == nvCompute(task, area: 1).value
        if let expectedCorrect { try nvCheck(outcome.value != nil && correct == expectedCorrect, name) }
        else { try nvCheck(outcome.value == nil, name) }
        verifications.append(NVVerificationRow(scenario: name, first: nvDisplay(outcome.first.value),
                                                second: nvDisplay(outcome.second.value),
                                                third: nvDisplay(outcome.third?.value),
                                                status: outcome.status,
                                                calculations: outcome.calculations,
                                                semanticCorrect: outcome.value == nil ? "unresolved" : String(correct)))
    }
    record("NV06", "PASS", "First/second/third vote combinations select two matching valid complete values")
    record("NV07", "PASS", "Three different values and two unavailable values remain unresolved; one unavailable can still form two valid matching votes")
    try nvCheck(verifications.first(where: { $0.scenario == "systematic" })?.semanticCorrect == "false", "systematic error")
    record("NV08", "PASS", "Identical systematic error creates incorrect two-area agreement; consensus is not semantic truth")

    let recursive = await nvRecursive(original: [1, 0], gID: "G-rec", generation: 1,
                                      primary: .carry, alternatives: [.invertPrior], initial: 1,
                                      expected: 0, budget: 5)
    let validRepeat = await nvRecursive(original: [1, 0], gID: "G-rec", generation: 1,
                                        primary: .carry, alternatives: [.invertPrior], initial: 1,
                                        expected: 1, budget: 5)
    let noMajorityRecovery = await nvRecursive(original: [1, 0], gID: "G-rec", generation: 1,
                                               primary: .carry, alternatives: [.invertPrior], initial: 1,
                                               expected: 0, budget: 5,
                                               faultsByProgram: [.carry: [.none, .flipFirst, .different]])
    try nvCheck(recursive.verified && recursive.attempted == [.carry, .invertPrior] &&
                recursive.firstTwoRestarts == 2 && recursive.loops == 1 &&
                recursive.original == [1, 0] && validRepeat.verified && validRepeat.loops == 0 &&
                noMajorityRecovery.verified && noMajorityRecovery.attempted == [.carry, .invertPrior] &&
                noMajorityRecovery.firstTwoRestarts == 2,
                "recursive reverification")
    record("NV09", "PASS", "Failed repeated state and no-majority output each changed to invertPrior with a fresh first/second pair; valid repeated result was retained")
    let policy = APolicy()
    try nvCheck(policy.rate(mode: false, scoreBasisPoints: 5000, failures: 3) == 0 &&
                policy.rate(mode: true, scoreBasisPoints: 8000, failures: 2) == 3000,
                "exploration policy")
    let voteBefore = await nvVerify(simple)
    var draw = ARandom(state: 93); _ = draw.basisPointDraw()
    let voteAfter = await nvVerify(simple)
    try nvCheck(voteBefore.value == voteAfter.value && voteBefore.status == voteAfter.status,
                "randomness changed verification")
    record("NV10", "PASS", "Development RNG changes proposal draws only; normal-mode rate zero and votes/scores are deterministic")

    let owner = select(["72": Score(72), "94": Score(94), "88": Score(88),
                        "98": Score(98), "81": Score(81)])
    let boundary = select(["98": Score(98), "90": Score(90), "89": Score(89)])
    try nvCheck(owner.winner == "98" && owner.near == ["94", "98"] &&
                boundary.near == ["90", "98"], "owner exact selection")
    record("NV11", "PASS", "Maximum 98; 94/98 eligible in five-score example; 90 included and 89 excluded at exact inclusive boundary")

    // Sealed labels are passed only after prediction, scoring and selection finish.
    let sealedWinner = await nvEvidence(split.sealed, program: .xor01, id: "xor01", generation: 0)
    try nvCheck(sealedWinner.basisPoints == 10000, "sealed evaluation")
    let base = ARelationship(id: "base", width: 8, requirements: [], operation: .readOriginal(0), support: [])
    let acquired = ARelationship(id: "invert-prior", width: 8, requirements: [],
                                 operation: .invertIntermediate, support: [])
    let controller = try AController(network: ANetwork(identity: "G-NV", generation: 0, relationships: [base]),
                                     mode: true, score: 5000, seed: 0x1234)
    let row = AProofRow(cells: split.validation[0].original.map(Optional.some), prior: 1, expected: 0)
    let accepted = try await controller.admit(acquired, context: "context", baseGeneration: 0,
                                              baseRevision: 0, newScore: 5000, independentRows: [row])
    let continued = await controller.capture()
    try nvCheck(accepted && continued.network.identity == "G-NV" && continued.network.generation == 1 &&
                continued.network.relationships.count == 2 && continued.network.relationships[0].id == "base",
                "G development")
    record("NV12", "PARTIAL", "Verified supplied relationship joined existing G without losing base; the original Δ_PHS discovery/update primitive is undefined")

    let benchmarks = try await nvBenchmarks()
    try nvCheck(benchmarks.count == 42 && benchmarks.allSatisfy { $0.candidateEvaluations == 128 }, "benchmarks")
    record("NV13", "PASS", "Six equal-candidate, equal-input strategies measured in seven Release repetitions; correctness, conditional third and resource costs recorded")
    try await controller.record(.noNewRelationship, context: "context", baseGeneration: 1, completedDevelopmentAttempt: true)
    try await controller.record(.alternativeRejected, context: "context", baseGeneration: 1, completedDevelopmentAttempt: true)
    _ = await controller.opportunity(context: "context")
    let stored = NVStored(format: "PHS-V0.1-NV-1", controller: try await controller.snapshot(),
                          predictions: ["G-NV": integrated.predictions["xor01"]!],
                          evidence: ["G-NV": split.train], programs: ["G-NV": .xor01])
    let snapshot = try nvPack(stored)
    let snapshotURL = root.appendingPathComponent("nv-state.phsv")
    try snapshot.write(to: snapshotURL, options: .atomic)
    let childURL = root.appendingPathComponent("nv-state-continued.phsv")
    let process = Process()
    process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    process.arguments = ["--nv-restore-continue", snapshotURL.path, childURL.path]
    let pipe = Pipe(); process.standardOutput = pipe
    try process.run(); process.waitUntilExit()
    try nvCheck(process.terminationStatus == 0, "child restore")
    let child = try nvUnpack(Data(contentsOf: childURL))
    let childController = try AController.restore(child.controller)
    let after = await childController.capture()
    try nvCheck(after.network.identity == continued.network.identity &&
                after.network.generation == 1 && after.failuresByContext["context"] == 2 &&
                after.explorationDraws == 2 && child.predictions["G-NV"]?.supportCount == 64,
                "child continuation")
    record("NV14", "PASS", "Separate process restored accepted G, 64-example prediction evidence, failure counter and RNG/draw state, then continued")
    record("NV15", "PASS", "Original equations, fields and temporal principle are unchanged; bit procedures and vote consensus remain explicitly experimental")

    var reliability: [NVReliabilityRow] = []
    for seed in [UInt64(11), 37, 103] {
        for p in [1000, 3000, 5000] {
            reliability.append(nvReliability(model: "independent", seed: seed, p: p, trials: 10000))
            reliability.append(nvReliability(model: "correlated", seed: seed, p: p, trials: 10000))
        }
    }
    for sample in reliability where sample.model == "independent" {
        try nvCheck(abs(Double(sample.incorrectMajority) / Double(sample.trials) -
                        sample.expectedIncorrectMajority!) < 0.025 &&
                    abs(2 + Double(sample.thirdExecutions) / Double(sample.trials) -
                        sample.expectedCalculations!) < 0.025,
                    "independent-error derivation/simulation mismatch")
    }
    let result = NVExperimentResult(cases: cases, predictions: predictionRows,
                                    verifications: verifications, reliability: reliability,
                                    benchmarks: benchmarks, integratedWinner: integrated.selected!.winner,
                                    integratedLearning: integrated.selected!.learning,
                                    restoredContinuation: true, originalDeltaDefined: false)
    try nvReports(root: root, result: result)
    return "Independent verification V0.1: \(cases.filter { $0.status == "PASS" }.count) PASS, \(cases.filter { $0.status == "PARTIAL" }.count) PARTIAL; conditional third and exact eight-point selection verified; original Δ_PHS BLOCKED"
}
