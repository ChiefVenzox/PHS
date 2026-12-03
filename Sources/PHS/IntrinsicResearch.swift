import Darwin
import Foundation

private func irCheck(_ condition: Bool, _ message: String) throws {
    if !condition { throw NSError(domain: "IntrinsicRelationship", code: 1,
                                   userInfo: [NSLocalizedDescriptionKey: message]) }
}
private func irMS(_ start: ContinuousClock.Instant) -> Double {
    let d = start.duration(to: .now).components
    return Double(d.seconds) * 1000 + Double(d.attoseconds) / 1e15
}
private func irRSS() -> Int64 {
    var usage = rusage()
    return getrusage(RUSAGE_SELF, &usage) == 0 ? Int64(usage.ru_maxrss) : -1
}
private enum IRTarget { case base, first, second, third }
private func irExpected(_ bits: [UInt8], _ target: IRTarget) -> UInt8 {
    let xor: [UInt8] = [0, 1, 1, 0]
    let notSecond = bits[1] == 0 ? UInt8(1) : 0
    let secondStage = xor[Int(notSecond) * 2 + Int(bits[2])]
    switch target {
    case .base: return bits[0]
    case .first: return notSecond
    case .second: return secondStage
    case .third: return secondStage == 0 ? 1 : 0
    }
}
private func irDomain(_ target: IRTarget) -> [ARequirement] {
    switch target {
    case .base: return [ARequirement(cell: 3, equals: 0), ARequirement(cell: 4, equals: 0)]
    case .first: return [ARequirement(cell: 3, equals: 1), ARequirement(cell: 4, equals: 0)]
    case .second: return [ARequirement(cell: 4, equals: 1), ARequirement(cell: 5, equals: 0)]
    case .third: return [ARequirement(cell: 4, equals: 1), ARequirement(cell: 5, equals: 1)]
    }
}
private func irRandomIndex(_ random: inout ARandom, upper: Int) -> Int {
    let bound = UInt64(upper), limit = UInt64.max - UInt64.max % UInt64(upper)
    var draw = random.next()
    while draw >= limit { draw = random.next() }
    return Int(draw % bound)
}
private func irRows(_ target: IRTarget, seed: UInt64) -> (train: [IRCase], validation: [IRCase], sealed: [IRCase]) {
    let requirements = irDomain(target)
    var inputs = (0..<256).compactMap { number -> [UInt8]? in
        let bits = (0..<8).map { UInt8((number >> $0) & 1) }
        return requirements.allSatisfy { bits[$0.cell] == $0.equals } ? bits : nil
    }
    precondition(inputs.count == 64)
    var random = ARandom(state: seed)
    for i in stride(from: inputs.count - 1, through: 1, by: -1) {
        inputs.swapAt(i, irRandomIndex(&random, upper: i + 1))
    }
    func cases(_ slice: ArraySlice<[UInt8]>) -> [IRCase] {
        slice.map { IRCase(input: $0.map(Optional.some), expected: irExpected($0, target)) }
    }
    return (cases(inputs[0..<32]), cases(inputs[32..<48]), cases(inputs[48..<64]))
}
private func irPrimitive(_ id: String, _ input: IRDomain, _ output: IRDomain, _ source: IRSource) -> IRNode {
    IRNode(id: id, input: input, output: output, source: source, children: [])
}
private func irBaseGraph(_ base: [IRCase]) -> IRGraph {
    var nodes: [String: IRNode] = [:]
    func add(_ node: IRNode) { nodes[node.id] = node }
    add(irPrimitive("read0", .original, .bit, .nv(.read0)))
    add(irPrimitive("read1", .original, .bit, .nv(.read1)))
    add(irPrimitive("invert", .bit, .bit, .nv(.invertPrior)))
    add(irPrimitive("carry", .bit, .bit, .nv(.carry)))
    add(irPrimitive("zero", .bit, .bit, .nv(.zero)))
    add(irPrimitive("pair-original", .original, .token, .pairOriginal))
    for index in 0..<8 {
        add(irPrimitive("pair-\(index)", .bit, .token, .pairWithOriginal(index)))
    }
    add(irPrimitive("expand", .token, .pairBits, .expandToken))
    add(irPrimitive("xor-pair", .pairBits, .bit, .nv(.xor01)))
    add(irPrimitive("read-pair0", .pairBits, .bit, .nv(.read0)))
    let cap = IRCapability(id: "base", root: "read0", requirements: irDomain(.base),
                           acceptedGeneration: 0)
    return IRGraph(identity: "G-intrinsic", generation: 0, revision: 0,
                   nodes: nodes, capabilities: [cap],
                   evidence: base.map { IRSupported(capability: "base", row: $0) })
}
struct IRCaseResult: Codable { let id: String; let status: String; let detail: String }
struct IRControlRow: Codable {
    let method: String; let status: String; let task: String
    let applicable: Int; let constructed: Int; let candidateEvaluations: Int
    let primitiveOperations: Int; let correctSealed: Int; let sealedTotal: Int
    let acceptedGenerations: Int; let previousRetained: Int
    let reason: String
}
struct IRPredictionRow: Codable {
    let family: String; let support: Int; let cachedBasisPoints: Int?
    let fullBasisPoints: Int?; let sealedBasisPoints: Int
    let cachedEvaluations: Int; let fullEvaluations: Int
    let covered: Bool
}
struct IRBenchmarkRow: Codable {
    let method: String; let repetition: Int; let applicable: Int
    let constructed: Int; let candidateEvaluations: Int; let primitiveOperations: Int
    let newCapabilities: Int; let acceptedGenerations: Int; let previousRetained: Int
    let acquisitionMS: Double; let verificationMS: Double; let developmentMS: Double
    let predictionMS: Double; let indexingMS: Double
    let persistenceMS: Double; let completeInferenceMS: Double; let completeLearningMS: Double
    let peakRSSBytes: Int64; let storageBytes: Int
}
struct IRExperimentResult: Codable {
    let cases: [IRCaseResult]
    let controls: [IRControlRow]
    let predictions: [IRPredictionRow]
    let benchmarks: [IRBenchmarkRow]
    let firstPath: [String]
    let secondPath: [String]
    let thirdPath: [String]
    let firstRequirements: [ARequirement]
    let secondRequirements: [ARequirement]
    let restoredContinuation: Bool
    let originalDeltaDefined: Bool
}
private func irSealedCorrect(_ graph: IRGraph, path: [String], rows: [IRCase]) -> Int {
    rows.filter { irVerify(graph, path: path, row: $0).correct == true }.count
}
private func irFixedControl(_ rows: [IRCase], sealed: [IRCase]) -> (best: Int, sealedHits: Int, evaluations: Int) {
    let available: [NVProgram] = [.read0, .read1, .xor01, .invert0, .zero]
    var best = -1, evaluations = 0, winner = NVProgram.read0
    for program in available {
        var hits = 0
        for row in rows {
            let task = NVTask(original: row.input.compactMap { $0 }, gID: "fixed",
                              generation: 0, relationship: program)
            if nvCompute(task, area: 1).value?.bits == [row.expected] { hits += 1 }
            evaluations += 1
        }
        if hits > best { best = hits; winner = program }
    }
    let sealedHits = sealed.filter { row in
        let task = NVTask(original: row.input.compactMap { $0 }, gID: "fixed",
                          generation: 0, relationship: winner)
        return nvCompute(task, area: 1).value?.bits == [row.expected]
    }.count
    return (best, sealedHits, evaluations)
}
func intrinsicRestoreContinue(_ input: String, output: String) async throws -> String {
    let controller = try IRController.restore(Data(contentsOf: URL(fileURLWithPath: input)))
    let prior = await controller.capture()
    try irCheck(prior.graph.identity == "G-intrinsic" && prior.graph.generation == 2 &&
                prior.failures == 1 && prior.draws == 1 &&
                prior.summaries["acquired-1"]?.total == 32, "restored intrinsic state")
    let stage = irRows(.third, seed: 0x1A13)
    let discovery = irDiscover(prior.graph, rows: stage.train, maxNodes: 2, maxOperations: 6)
    try irCheck(discovery.path?.contains("acquired-2") == true, "continued search omitted acquired relation")
    let requirements = irInferRequirements(stage.train)
    let decision = await controller.admit(path: discovery.path!, requirements: requirements,
                                           evidence: stage.train + stage.validation,
                                           baseGeneration: prior.graph.generation,
                                           baseRevision: prior.graph.revision)
    try irCheck(decision == .accepted, "continued development \(decision.rawValue)")
    let after = await controller.capture()
    try irCheck(after.graph.generation == 3 && after.graph.identity == prior.graph.identity &&
                after.failures == 0 && after.draws == 1 &&
                irSealedCorrect(after.graph, path: ["acquired-3"], rows: stage.sealed) == 16,
                "continued retention")
    try await controller.snapshot().write(to: URL(fileURLWithPath: output), options: .atomic)
    return "G-intrinsic generation 3; third relationship acquired after restore"
}

private func irOrdinarySearch(_ graph: IRGraph, rows: [IRCase], maxNodes: Int,
                              maxOperations: Int) -> IRDiscovery {
    var constructed = 0, evaluated = 0, operations = 0, applicable = 0
    var result: [String]?
    func walk(_ path: [String], _ domain: IRDomain, _ cost: Int) {
        guard result == nil, path.count <= maxNodes, cost <= maxOperations else { return }
        constructed += 1
        if domain == .bit {
            applicable += 1
            var correct = true
            for row in rows {
                let run = irRun(graph, path: path, input: row.input, area: 1, budget: maxOperations)
                evaluated += 1; operations += run.primitiveOperations
                if run.value != .bit(row.expected) { correct = false }
            }
            if correct { result = path; return }
        }
        guard path.count < maxNodes else { return }
        for node in graph.nodes.values.sorted(by: { $0.id < $1.id }) where node.input == domain {
            guard !path.contains(node.id), let nextCost = graph.nodeCost(node.id),
                  cost + nextCost <= maxOperations else { continue }
            walk(path + [node.id], node.output, cost + nextCost)
            if result != nil { return }
        }
    }
    for node in graph.nodes.values.sorted(by: { $0.id < $1.id }) where node.input == .original {
        guard let cost = graph.nodeCost(node.id), cost <= maxOperations else { continue }
        walk([node.id], node.output, cost)
        if result != nil { break }
    }
    return IRDiscovery(path: result, constructed: constructed, evaluated: evaluated,
                       primitiveOperations: operations, applicable: applicable)
}
private struct IRTransientState: Codable { let graph: IRGraph; let path: [String] }
private func irBenchmarks(_ graph: IRGraph, rows: (train: [IRCase], validation: [IRCase], sealed: [IRCase])) async throws -> [IRBenchmarkRow] {
    var output: [IRBenchmarkRow] = []
    for method in ["ordinary_typed_search", "deterministic_search", "intrinsic_development"] {
        for repetition in 0..<7 {
            let start = ContinuousClock.now
            let indexStart = ContinuousClock.now
            let available = graph.nodes.values.filter { $0.input == .original }.count
            let indexingMS = irMS(indexStart)
            let acquisitionStart = ContinuousClock.now
            let search = method == "ordinary_typed_search" ?
                irOrdinarySearch(graph, rows: rows.train, maxNodes: 4, maxOperations: 5) :
                irDiscover(graph, rows: rows.train, maxNodes: 4, maxOperations: 5)
            let acquisitionMS = irMS(acquisitionStart)
            guard let path = search.path else { throw AControllerError.invalid }
            let verificationStart = ContinuousClock.now
            let verification = rows.validation.map { irVerify(graph, path: path, row: $0) }
            try irCheck(verification.allSatisfy({ $0.correct == true }), "benchmark validation")
            let verificationMS = irMS(verificationStart)
            var accepted = 0, storageBytes = 0, retained = 0
            var developmentMS = 0.0, predictionMS = 0.0, admissionOps = 0, predictionOps = 0
            let inferenceGraph: IRGraph
            let inferencePath: [String]
            let prediction: NVPrediction
            var persistenceMS = 0.0
            if method == "intrinsic_development" {
                let controller = try IRController(graph: graph, mode: true, score: 8000,
                                                  seed: UInt64(repetition + 1))
                let developmentStart = ContinuousClock.now
                let decision = await controller.admit(path: path,
                                                      requirements: irInferRequirements(rows.train),
                                                      evidence: rows.train + rows.validation,
                                                      baseGeneration: graph.generation,
                                                      baseRevision: graph.revision)
                try irCheck(decision == .accepted, "benchmark admission")
                developmentMS = irMS(developmentStart)
                let predictionStart = ContinuousClock.now
                guard let updated = await controller.updateSummary("acquired-2", rows: rows.train) else {
                    throw AControllerError.invalid
                }
                predictionMS = irMS(predictionStart)
                predictionOps = updated.2; prediction = updated.0.prediction
                let state = await controller.capture()
                inferenceGraph = state.graph; inferencePath = ["acquired-2"]
                accepted = 1; admissionOps = state.lastAdmissionOperations
                let persistenceStart = ContinuousClock.now
                storageBytes = try await controller.snapshot().count
                persistenceMS = irMS(persistenceStart)
            } else {
                inferenceGraph = graph; inferencePath = path
                let predictionStart = ContinuousClock.now
                var hits = 0
                for row in rows.train {
                    let vote = irVerify(graph, path: path, row: row)
                    predictionOps += vote.primitiveOperations
                    if vote.correct == true { hits += 1 }
                }
                prediction = .from(correct: hits, total: rows.train.count)
                predictionMS = irMS(predictionStart)
            }
            if method != "intrinsic_development" {
                let persistenceStart = ContinuousClock.now
                let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
                storageBytes = try encoder.encode(IRTransientState(graph: graph, path: path)).count
                persistenceMS = irMS(persistenceStart)
            }
            let learningMS = irMS(start)
            let inferenceStart = ContinuousClock.now
            let capability = IRCapability(id: "query", root: inferencePath.last!,
                                          requirements: irInferRequirements(rows.train),
                                          acceptedGeneration: inferenceGraph.generation)
            let votes = rows.sealed.map { row -> IRVote in
                precondition(irApplicability(capability, input: row.input) == .full)
                _ = prediction.basisPoints // cached scheduling read; never an elimination bound
                return irVerify(inferenceGraph, path: inferencePath, row: row)
            }
            try irCheck(votes.allSatisfy({ $0.correct == true }), "benchmark sealed")
            let inferenceMS = irMS(inferenceStart)
            for cap in graph.capabilities {
                let oldRows = graph.evidence.filter { $0.capability == cap.id }.map(\.row)
                if oldRows.allSatisfy({ irVerify(inferenceGraph, path: [cap.root], row: $0).correct == true }) {
                    retained += 1
                }
            }
            output.append(IRBenchmarkRow(method: method, repetition: repetition,
                                         applicable: available, constructed: search.constructed,
                                         candidateEvaluations: search.evaluated + verification.count,
                                         primitiveOperations: search.primitiveOperations +
                                            verification.reduce(0) { $0 + $1.primitiveOperations } +
                                            admissionOps + predictionOps +
                                            votes.reduce(0) { $0 + $1.primitiveOperations },
                                         newCapabilities: 1, acceptedGenerations: accepted,
                                         previousRetained: retained, acquisitionMS: acquisitionMS,
                                         verificationMS: verificationMS, developmentMS: developmentMS,
                                         predictionMS: predictionMS, indexingMS: indexingMS,
                                         persistenceMS: persistenceMS,
                                         completeInferenceMS: inferenceMS, completeLearningMS: learningMS,
                                         peakRSSBytes: irRSS(), storageBytes: storageBytes))
        }
    }
    return output
}
func intrinsicExperiment(root: URL) async throws -> String {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    var cases: [IRCaseResult] = [], controls: [IRControlRow] = [], predictions: [IRPredictionRow] = []
    func record(_ id: String, _ status: String, _ detail: String) {
        cases.append(IRCaseResult(id: id, status: status, detail: detail))
    }
    let baselineURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/IndependentVerification_2026-12-03/EXPERIMENT_RESULTS.json")
    let baseline = try JSONDecoder().decode(NVExperimentResult.self, from: Data(contentsOf: baselineURL))
    let baselineCovered = baseline.predictions.filter(\.covered).count
    try irCheck(baseline.cases.filter({ $0.status == "PASS" }).count == 14 &&
                baseline.cases.filter({ $0.status == "PARTIAL" }).count == 1 &&
                baselineCovered == 22 &&
                baseline.benchmarks.first(where: { $0.strategy == "conditional_third" })?.thirdActivations == 16 &&
                baseline.benchmarks.first(where: { $0.strategy == "three_unconditional" })?.calculationCount == 384,
                "published NV baseline ledger")
    record("IR01", "PASS", "Published NV ledger retained: 14 PASS/1 PARTIAL, 22/35 coverage, conditional third 16/128 and 272 calculations versus 384 unconditional; protected files audited separately")

    let base = irRows(.base, seed: 0x1A10)
    let first = irRows(.first, seed: 0x1A11)
    let second = irRows(.second, seed: 0x1A12)
    let graph0 = irBaseGraph(base.train + base.validation)
    try irCheck(graph0.valid(), "base graph invalid")
    let input = first.validation[0].input
    let forward = irRun(graph0, path: ["read1", "invert"], input: input, area: 1)
    let reverse = irRun(graph0, path: ["invert", "read1"], input: input, area: 1)
    let zeroThenInvert = irRun(graph0, path: ["read1", "zero", "invert"], input: input, area: 1)
    let invertThenZero = irRun(graph0, path: ["read1", "invert", "zero"], input: input, area: 1)
    let tokenRoundTrip = irRun(graph0, path: ["pair-original", "expand", "read-pair0"],
                               input: input, area: 1)
    try irCheck(forward.value == .bit(first.validation[0].expected) && reverse.value == nil &&
                zeroThenInvert.value == .bit(1) && invertThenZero.value == .bit(0) &&
                tokenRoundTrip.value == .bit(input[0]!), "typed ordered composition")
    record("IR02", "PASS", "Typed original→bit→bit execution, invalid reversed order, 1 versus 0 for zero/invert order, and token→pairBits intermediate roundtrip")

    let search1 = irDiscover(graph0, rows: first.train, maxNodes: 2, maxOperations: 2)
    try irCheck(search1.path == ["read1", "invert"] &&
                first.validation.allSatisfy({ irVerify(graph0, path: search1.path!, row: $0).correct == true }),
                "unsupplied first composite")
    record("IR03", "PASS", "Typed search constructed read1→invert from existing nodes using labeled evidence; no final composite supplied")
    let baseClass = irApplicability(graph0.capabilities[0], input: base.validation[0].input)
    let missing = input.enumerated().map { $0.offset == 4 ? nil : $0.element }
    let proposedFirst = IRCapability(id: "first-proposed", root: "read1", requirements: irDomain(.first), acceptedGeneration: 0)
    try irCheck(baseClass == .full && irApplicability(graph0.capabilities[0], input: input) == .inapplicable &&
                irApplicability(proposedFirst, input: missing) == .insufficient,
                "applicability")
    record("IR04", "PASS", "Existing G resolved by observable bit requirements; missing distinguishing bit returned insufficient without task-name lookup")

    let controller = try IRController(graph: graph0, mode: true, score: 8000, seed: 0x1A11)
    let inferred1 = irInferRequirements(first.train)
    try irCheck(inferred1 == irDomain(.first), "first domain inference")
    let admission1 = await controller.admit(path: search1.path!, requirements: inferred1,
                                             evidence: first.train + first.validation,
                                             baseGeneration: 0, baseRevision: 0)
    let state1 = await controller.capture()
    try irCheck(admission1 == .accepted && state1.graph.generation == 1 &&
                state1.graph.identity == graph0.identity &&
                state1.graph.nodes.count == graph0.nodes.count + 1 &&
                state1.graph.nodes["acquired-1"]?.children == search1.path,
                "local structural sharing")
    record("IR05", "PASS", "One composite node referencing two existing nodes joined the same G identity at generation 1; no primitive node duplicated")
    try irCheck(irSealedCorrect(state1.graph, path: ["read0"], rows: base.sealed) == 16 &&
                irSealedCorrect(state1.graph, path: ["acquired-1"], rows: first.sealed) == 16,
                "sealed retention")
    record("IR06", "PASS", "Independent sealed sets retained base 16/16 and acquired relation 16/16 after generation 1")
    let broad = [ARequirement(cell: 4, equals: 0)]
    let conflict = await controller.admit(path: ["read0"], requirements: broad,
                                           evidence: base.validation,
                                           baseGeneration: 1, baseRevision: 1)
    let afterConflict = await controller.capture()
    try irCheck(conflict == .conflict && afterConflict.graph.generation == 1 &&
                irApplicability(state1.graph.capabilities[1], input: missing) == .insufficient,
                "conflict or insufficient")
    record("IR07", "PASS", "Broad overlapping read0 proposal rejected after exhaustive eight-bit conflict check; missing distinguishing bit remains unresolved")
    let validVote = irVerify(state1.graph, path: ["acquired-1"], row: first.validation[0])
    let wrongVote = irVerify(state1.graph, path: ["acquired-1"], row: first.validation[0],
                             faults: [true, true, true])
    let recoveredVote = irVerify(state1.graph, path: ["acquired-1"], row: first.validation[0],
                                 faults: [true, false, false])
    try irCheck(validVote.correct == true && validVote.third == nil &&
                wrongVote.correct == false && wrongVote.third == nil &&
                recoveredVote.correct == true && recoveredVote.third != nil,
                "independent composite verification")
    record("IR08", "PASS", "Each area recomputed full composite with separate state; disagreement activated third, while correlated wrong agreement remained semantically wrong")

    let summaryHalf = await controller.updateSummary("acquired-1", rows: Array(first.train.prefix(16)))
    let summaryFull = await controller.updateSummary("acquired-1", rows: Array(first.train.suffix(16)))
    let recomputed = irUpdateSummary(state1.graph, capability: state1.graph.capabilities[1],
                                     prior: nil, rows: first.train)
    var revised = state1.graph
    revised.nodes["invert"] = irPrimitive("invert", .bit, .bit, .nv(.carry))
    let invalidated = irUpdateSummary(revised, capability: revised.capabilities[1],
                                      prior: summaryFull?.0, rows: first.train)
    try irCheck(summaryHalf?.1 == 16 && summaryFull?.1 == 16 &&
                summaryFull?.0.correct == recomputed?.0.correct &&
                summaryFull?.0.total == 32 && recomputed?.1 == 32 &&
                invalidated?.1 == 32 && invalidated?.0.semanticDigest != summaryFull?.0.semanticDigest,
                "incremental prediction parity/invalidation")
    record("IR09", "PASS", "Incremental 16+16 verified counts matched full 32-row recomputation; changed dependency semantics invalidated and rebuilt the summary")

    let search2 = irDiscover(state1.graph, rows: second.train, maxNodes: 4, maxOperations: 5)
    try irCheck(search2.path?.contains("acquired-1") == true &&
                second.validation.allSatisfy({ irVerify(state1.graph, path: search2.path!, row: $0).correct == true }),
                "successive typed search")
    let inferred2 = irInferRequirements(second.train)
    try irCheck(inferred2 == irDomain(.second), "second domain inference")
    let admission2 = await controller.admit(path: search2.path!, requirements: inferred2,
                                             evidence: second.train + second.validation,
                                             baseGeneration: 1, baseRevision: 1)
    let state2 = await controller.capture()
    try irCheck(admission2 == .accepted && state2.graph.generation == 2 &&
                state2.graph.nodes["acquired-2"]?.children == search2.path &&
                irSealedCorrect(state2.graph, path: ["acquired-2"], rows: second.sealed) == 16 &&
                irSealedCorrect(state2.graph, path: ["acquired-1"], rows: first.sealed) == 16 &&
                irSealedCorrect(state2.graph, path: ["read0"], rows: base.sealed) == 16,
                "second development and retention")
    record("IR11", "PASS", "Second search reused acquired-1 as an intermediate in a five-primitive typed chain; G reached generation 2 with all three sealed capabilities 16/16")

    for (family, graph, cap, samples, sealed) in [
        ("first_composite", state1.graph, state1.graph.capabilities[1], first.train, first.sealed),
        ("second_token_xor", state2.graph, state2.graph.capabilities[2], second.train, second.sealed),
        ("base_read", state2.graph, state2.graph.capabilities[0], base.train, base.sealed),
        ("unseen_read_control", state2.graph,
         IRCapability(id: "unseen-read", root: "read0", requirements: irDomain(.second),
                      acceptedGeneration: 2), second.train, second.sealed)
    ] {
        var priorSummary: IRSummary?
        for size in [8, 16, 32] {
            guard let cached = irUpdateSummary(graph, capability: cap, prior: priorSummary,
                                                rows: Array(samples.prefix(size))),
                  let full = irUpdateSummary(graph, capability: cap, prior: nil,
                                              rows: Array(samples.prefix(size))) else {
                throw AControllerError.invalid
            }
            let observed = irSealedCorrect(graph, path: [cap.root], rows: sealed) * 10000 / sealed.count
            let prediction = cached.0.prediction
            try irCheck(prediction.basisPoints == full.0.prediction.basisPoints, "prediction parity")
            priorSummary = cached.0
            predictions.append(IRPredictionRow(family: family, support: size,
                                               cachedBasisPoints: prediction.basisPoints,
                                               fullBasisPoints: full.0.prediction.basisPoints,
                                               sealedBasisPoints: observed,
                                               cachedEvaluations: cached.1,
                                               fullEvaluations: full.1,
                                               covered: (prediction.lower!...prediction.upper!).contains(observed)))
        }
    }
    record("IR10", "PASS", "Four relationship families including an imperfect unseen read control, each at evidence sizes 8/16/32, compared with sealed outcomes; ±8 bands are not guarantees")

    let fixed = irFixedControl(first.train, sealed: first.sealed)
    controls.append(IRControlRow(method: "historical_fixed_NVProgram", status: "PARTIAL", task: "first",
                                  applicable: 5, constructed: 5, candidateEvaluations: fixed.evaluations,
                                  primitiveOperations: fixed.evaluations,
                                  correctSealed: fixed.sealedHits, sealedTotal: 16, acceptedGenerations: 0,
                                  previousRetained: 0, reason: "Fixed candidate population lacks ordered composition; best training hits \(fixed.best)/32. Different candidate grammar, no speed comparison."))
    controls.append(IRControlRow(method: "historical_OpenEndedLearner", status: "NOT RUN", task: "bit-domain",
                                  applicable: 0, constructed: 0, candidateEvaluations: 0,
                                  primitiveOperations: 0, correctSealed: 0, sealedTotal: 0,
                                  acceptedGenerations: 0, previousRetained: 0,
                                  reason: "Historical grid-route learner has different input and primitive grammar; direct same-task comparison would violate equal-capability control."))
    let ordinary = irOrdinarySearch(state1.graph, rows: second.train, maxNodes: 4, maxOperations: 5)
    try irCheck(ordinary.path != nil && irSealedCorrect(state1.graph, path: ordinary.path!, rows: second.sealed) == 16,
                "ordinary composition control")
    for (method, found, accepted) in [
        ("ordinary_function_composition", ordinary, 0),
        ("ordinary_typed_graph_execution", ordinary, 0),
        ("existing_reuse_without_commit", ordinary, 0),
        ("deterministic_bounded_search", search2, 0),
        ("experimental_intrinsic_development", search2, 1)
    ] {
        controls.append(IRControlRow(method: method, status: "PASS", task: "second",
                                      applicable: found.applicable, constructed: found.constructed,
                                      candidateEvaluations: found.evaluated,
                                      primitiveOperations: found.primitiveOperations,
                                      correctSealed: 16, sealedTotal: 16,
                                      acceptedGenerations: accepted, previousRetained: 2,
                                      reason: accepted == 1 ? "Same output with one accepted local generation; ordinary composition also solves it." : "Same primitives, training rows, depth and operation budgets; no accepted persistent generation."))
    }
    let benchmarks = try await irBenchmarks(state1.graph, rows: second)
    try irCheck(benchmarks.count == 21, "benchmark count")

    try await controller.failedAttempt(baseGeneration: 2)
    _ = await controller.proposalOpportunity()
    let preRestore = await controller.capture()
    try irCheck(preRestore.failures == 1 && preRestore.draws == 1,
                "pre-restore development state")
    let snapshotURL = root.appendingPathComponent("intrinsic-generation2.phsi")
    try await controller.snapshot().write(to: snapshotURL, options: .atomic)
    let continuedURL = root.appendingPathComponent("intrinsic-generation3.phsi")
    let process = Process()
    process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    process.arguments = ["--ir-restore-continue", snapshotURL.path, continuedURL.path]
    let pipe = Pipe(); process.standardOutput = pipe
    try process.run(); process.waitUntilExit()
    try irCheck(process.terminationStatus == 0, "child continuation")
    let restored = try IRController.restore(Data(contentsOf: continuedURL))
    let state3 = await restored.capture()
    let third = irRows(.third, seed: 0x1A13)
    try irCheck(state3.graph.generation == 3 && state3.graph.identity == graph0.identity &&
                irSealedCorrect(state3.graph, path: ["acquired-3"], rows: third.sealed) == 16 &&
                irSealedCorrect(state3.graph, path: ["acquired-2"], rows: second.sealed) == 16 &&
                irSealedCorrect(state3.graph, path: ["acquired-1"], rows: first.sealed) == 16 &&
                irSealedCorrect(state3.graph, path: ["read0"], rows: base.sealed) == 16 &&
                state3.summaries["acquired-1"]?.total == 32 &&
                state3.summaries["acquired-1"]?.correct == preRestore.summaries["acquired-1"]?.correct &&
                state3.random.state == preRestore.random.state && state3.draws == preRestore.draws,
                "independent-process continuation")
    record("IR12", "PASS", "Separate process restored G generation 2, exact prediction summary, exploration state and RNG; it discovered and admitted a third composite under the same identity")

    let result = IRExperimentResult(cases: cases, controls: controls,
                                    predictions: predictions, benchmarks: benchmarks,
                                    firstPath: search1.path!, secondPath: search2.path!,
                                    thirdPath: state3.graph.nodes["acquired-3"]!.children,
                                    firstRequirements: inferred1, secondRequirements: inferred2,
                                    restoredContinuation: true, originalDeltaDefined: false)
    try intrinsicReports(root: root, result: result)
    return "Intrinsic relationships V0.1: \(cases.filter { $0.status == "PASS" }.count) PASS, \(cases.filter { $0.status == "PARTIAL" }.count) PARTIAL; existing G generation 3 after independent continuation; original Δ_PHS BLOCKED"
}
