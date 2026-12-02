import CryptoKit
import Foundation

// All task semantics in this file are controlled, provisional bit-grid tasks.
// A task instruction is supplied independently of the target bit and label.
enum ResearchTask: String, CaseIterable, Codable, Sendable {
    case original, right, up, composed
    var delta: GridPosition {
        switch self {
        case .original: GridPosition(x: 2, y: 1)
        case .right: GridPosition(x: 1, y: 0)
        case .up: GridPosition(x: 0, y: -1)
        case .composed: GridPosition(x: 2, y: -1)
        }
    }
    var cue: String {
        switch self {
        case .original: "grid advance"
        case .right: "grid east"
        case .up: "grid north"
        case .composed: "grid east east north"
        }
    }
}

func contextualRows(_ task: ResearchTask, count: Int, seed: UInt64) -> [FunctionalGrid] {
    makeFunctionalRows(count: count, seed: seed, width: 7, height: 6,
                       start: GridPosition(x: 2, y: 2), delta: task.delta)
}

func exactScore(_ score: Score) -> String { "\(score.n)/\(score.d)" }

func contextualFailureTrace(root: URL) async throws -> String {
    let oldTrain = makeFunctionalRows(count: 8, seed: 0x5355535441494e31, width: 7, height: 6,
                                      start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let oldValid = makeFunctionalRows(count: 8, seed: 0x5355535441494e32, width: 7, height: 6,
                                      start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let oldThird = Array(oldValid.prefix(4))
    let newTrain = try memoryRows("new_task", count: 10_000, seed: oldTrain[0]).map(\.row)
    let newValid = makeFunctionalRows(count: 128, seed: 0x434f4e545256414c, width: 7, height: 6,
                                      start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 1, y: 0))
    let newThird = makeFunctionalRows(count: 64, seed: 0x434f4e5452544849, width: 7, height: 6,
                                      start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 1, y: 0))
    let plan = prefixPlan(depth: 3)
    func scores(_ rows: [FunctionalGrid]) -> [Score] {
        structuralRouteRun(plan: plan, rows: rows, backend: .cpu, shared: true).scores
    }
    let oldT = scores(oldTrain), oldV = scores(oldValid), newT = scores(newTrain)
    let newV = scores(newValid), oldThirdScores = scores(oldThird), newThirdScores = scores(newThird)
    let globalT = scores(oldTrain + newTrain)
    var globalFinal: [Score] = [], contextualFinal: [Score] = []
    for i in plan.indices {
        let oldThirdNeeded = (globalT[i] - oldV[i]).magnitude > thirdValidationThreshold
        globalFinal.append(oldThirdNeeded ? (globalT[i] + oldV[i] + oldThirdScores[i]) / 3
                                           : (globalT[i] + oldV[i]) / 2)
        let newThirdNeeded = (newT[i] - newV[i]).magnitude > thirdValidationThreshold
        contextualFinal.append(newThirdNeeded ? (newT[i] + newV[i] + newThirdScores[i]) / 3
                                                  : (newT[i] + newV[i]) / 2)
    }
    let names = plan.map { $0.route.map(\.label).joined(separator: ".") }
    let global = select(Dictionary(uniqueKeysWithValues: zip(names, globalFinal)))
    let contextual = select(Dictionary(uniqueKeysWithValues: zip(names, contextualFinal)))
    let oracle = FunctionalEngine(train: oldTrain + newTrain, validation: oldValid, third: oldThird)
    let actual = await oracle.develop()
    guard actual.selected == global.winner else { throw MemoryError.invalid }
    var csv = "route,old_train,old_validation,new_train,new_validation,old_third,new_third,global_train,global_final,global_winner,global_eight_point,new_context_final,new_context_winner,new_context_eight_point\n"
    for i in plan.indices {
        csv += "\(names[i]),\(exactScore(oldT[i])),\(exactScore(oldV[i])),\(exactScore(newT[i])),\(exactScore(newV[i])),\(exactScore(oldThirdScores[i])),\(exactScore(newThirdScores[i])),\(exactScore(globalT[i])),\(exactScore(globalFinal[i])),\(names[i] == global.winner),\(global.near.contains(names[i])),\(exactScore(contextualFinal[i])),\(names[i] == contextual.winner),\(contextual.near.contains(names[i]))\n"
    }
    try csv.write(to: root.appendingPathComponent("CANDIDATE_SCORE_TRACE.csv"), atomically: true, encoding: .utf8)
    return "candidates=\(plan.count);global_winner=\(global.winner);contextual_winner=\(contextual.winner);global_near=\(global.near.count);contextual_near=\(contextual.near.count);original_engine_winner=\(actual.selected)"
}

struct ContextualTaskRecord: Codable {
    let task: ResearchTask
    let cue: String
    let memory: Data
    let selected: String
}
struct ContextualDevelopmentRecord: Codable {
    let revision: Int
    let task: ResearchTask
    let event: String
    let route: String
    let independentlyValidated: Bool
}
struct ContextualPersistentState: Codable {
    let format: String
    let sharedPrefix: Bool
    let tokenizer: TokenizerPersistentState
    let temporalInputRoutes: [Route]
    let tasks: [ContextualTaskRecord]
    let dynamicBank: Data?
    let development: [ContextualDevelopmentRecord]
    let revision: Int
    let generation: Int // Functional development only; selection never increments it.
}

final class ContextualLearner {
    private var tokenizer = Tokenizer()
    private var lastTrainingRoutes: [Route] = []
    private var memories: [ResearchTask: StructuralMemory] = [:]
    private var dynamicBank: DynamicCandidateBank?
    private var selected: [ResearchTask: String] = [:]
    private var events: [ContextualDevelopmentRecord] = []
    private var revision = 0
    private var generation = 0
    let sharedPrefix: Bool

    init(sharedPrefix: Bool) { self.sharedPrefix = sharedPrefix }
    private init(sharedPrefix: Bool, tokenizer: Tokenizer, routes: [Route],
                 memories: [ResearchTask: StructuralMemory], selected: [ResearchTask: String],
                 dynamicBank: DynamicCandidateBank?,
                 events: [ContextualDevelopmentRecord], revision: Int, generation: Int) {
        self.sharedPrefix = sharedPrefix; self.tokenizer = tokenizer; lastTrainingRoutes = routes
        self.memories = memories; self.selected = selected; self.events = events
        self.dynamicBank = dynamicBank
        self.revision = revision; self.generation = generation
    }
    private func encodeTraining(_ rows: [FunctionalGrid], cue: String) {
        for row in rows {
            let ids = tokenizer.encode(cue + "|" + row.encodedInput, learn: true)
            lastTrainingRoutes = ids.map { id in
                let packed = tokenizer.conversion(id)
                let checked = tokenizer.verify(packed, expected: id)
                precondition(!checked.third)
                return tokenizer.routeKey(id)
            }
        }
    }
    private func inspectFrozen(_ rows: [FunctionalGrid], cue: String) {
        var readOnly = tokenizer
        for row in rows {
            let ids = readOnly.encode(cue + "|" + row.encodedInput, learn: false)
            for id in ids {
                let packed = readOnly.conversion(id)
                let checked = readOnly.verify(packed, expected: id)
                precondition(!checked.third)
                _ = readOnly.routeKey(id)
            }
        }
    }
    @discardableResult func acquire(_ task: ResearchTask, train: [FunctionalGrid],
                                    validation: [FunctionalGrid], third: [FunctionalGrid]) throws -> MemoryChoice {
        guard memories[task] == nil, !train.isEmpty, !validation.isEmpty, !third.isEmpty,
              Set(train).isDisjoint(with: Set(validation)),
              Set(train).isDisjoint(with: Set(third)),
              Set(validation).isDisjoint(with: Set(third)) else { throw MemoryError.invalid }
        encodeTraining(train, cue: task.cue)
        inspectFrozen(validation + third, cue: task.cue)
        func wrap(_ rows: [FunctionalGrid]) -> [MemoryObservation] {
            rows.map { MemoryObservation(row: $0, context: task.cue) }
        }
        let memory = try StructuralMemory(train: wrap(train), validation: wrap(validation),
                                          third: wrap(third), sharedPrefix: sharedPrefix)
        let choice = try memory.develop()
        memories[task] = memory; selected[task] = choice.winner
        revision += 1
        events.append(ContextualDevelopmentRecord(revision: revision, task: task, event: "route_activation",
                                                 route: choice.winner, independentlyValidated: false))
        if task == .composed,
           memories[.right]?.state.active.contains("right") == true,
           memories[.up]?.state.active.contains("up") == true {
            let bank = try DynamicCandidateBank(train: wrap(train), validation: wrap(validation),
                                                third: wrap(third))
            guard try bank.add([.right, .right, .up]),
                  try bank.add([.right, .right, .up, .back]) else { throw MemoryError.invalid }
            dynamicBank = bank
            events.append(ContextualDevelopmentRecord(revision: revision, task: task,
                                                      event: "combination_proposal",
                                                      route: "right.right.up",
                                                      independentlyValidated: false))
            events.append(ContextualDevelopmentRecord(revision: revision, task: task,
                                                      event: "candidate_construction",
                                                      route: "right.right.up;right.right.up.back",
                                                      independentlyValidated: false))
        }
        return choice
    }
    func scoreChoice(_ task: ResearchTask) throws -> MemoryChoice {
        guard let memory = memories[task] else { throw MemoryError.invalid }
        return try memory.choose()
    }
    func memory(_ task: ResearchTask) -> StructuralMemory? { memories[task] }
    func selectedRoute(_ task: ResearchTask) -> String? { selected[task] }
    var activeStructureCount: Int { memories.count }
    var developmentRecords: [ContextualDevelopmentRecord] { events }
    var constructedCandidateCount: Int { dynamicBank?.state.records.count ?? 0 }
    var structuralGeneration: Int { generation }

    enum ContextResolution { case explicitID, observableCue, ambiguous, unknown }
    func infer(_ input: FunctionalObservation, taskID: ResearchTask? = nil,
               cue: String? = nil) -> (UInt8?, ContextResolution) {
        guard input.valid else { return (nil, .unknown) }
        let task: ResearchTask, source: ContextResolution
        if let taskID { task = taskID; source = .explicitID }
        else if let cue, let found = memories.keys.first(where: { $0.cue == cue }) {
            task = found; source = .observableCue
        } else if memories.count > 1 { return (nil, .ambiguous) }
        else { return (nil, .unknown) }
        let representation = task.cue + "|" + input.encodedInput
        var frozenTokenizer = tokenizer
        let ids = frozenTokenizer.encode(representation, learn: false)
        let addresses = ids.map { frozenTokenizer.routeKey($0) }
        guard frozenTokenizer.decode(addresses.compactMap { frozenTokenizer.resolve($0) }) == representation else {
            return (nil, .unknown)
        }
        guard let name = selected[task],
              let route = prefixPlan(depth: 3).first(where: { $0.route.map(\.label).joined(separator: ".") == name })?.route else {
            return (nil, .unknown)
        }
        var grid = PHSBitGrid(cells: input.cells, width: input.width, start: input.start)
        guard route.allSatisfy({ grid.step($0) }) else { return (nil, source) }
        return (grid.output, source)
    }
    func snapshot() throws -> Data {
        let tasks = try memories.keys.sorted { $0.rawValue < $1.rawValue }.map { task in
            ContextualTaskRecord(task: task, cue: task.cue, memory: try memories[task]!.snapshot(),
                                 selected: selected[task]!)
        }
        let state = ContextualPersistentState(format: "PHS-V0.1-Contextual-Complete-1",
                                               sharedPrefix: sharedPrefix,
                                               tokenizer: tokenizer.persistentState,
                                               temporalInputRoutes: lastTrainingRoutes,
                                               tasks: tasks, dynamicBank: try dynamicBank?.snapshot(),
                                               development: events,
                                               revision: revision, generation: generation)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let payload = try encoder.encode(state)
        var data = Data([0x50, 0x48, 0x53, 0x43]) // PHSC
        appendEngineInteger(UInt16(1), to: &data)
        appendEngineInteger(UInt64(payload.count), to: &data)
        data.append(payload); data.append(contentsOf: SHA256.hash(data: payload))
        return data
    }
    static func restore(_ data: Data, minimumRevision: Int = 0) throws -> ContextualLearner {
        guard data.count >= 46, Array(data.prefix(4)) == [0x50, 0x48, 0x53, 0x43] else { throw MemoryError.malformed }
        let version = data[4..<6].reduce(UInt16(0)) { ($0 << 8) | UInt16($1) }
        guard version == 1 else { throw MemoryError.malformed }
        let length = data[6..<14].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        guard let count = Int(exactly: length), count == data.count - 46 else { throw MemoryError.malformed }
        let payload = Data(data[14..<(14 + count)])
        guard Data(SHA256.hash(data: payload)) == Data(data[(14 + count)..<data.count]) else { throw MemoryError.checksum }
        let state: ContextualPersistentState
        do { state = try JSONDecoder().decode(ContextualPersistentState.self, from: payload) }
        catch { throw MemoryError.invalid }
        guard state.format == "PHS-V0.1-Contextual-Complete-1", state.revision >= minimumRevision,
              state.generation >= 0, state.tasks.count <= ResearchTask.allCases.count,
              Set(state.tasks.map(\.task)).count == state.tasks.count,
              Set(state.tasks.map(\.cue)).count == state.tasks.count,
              state.tasks.allSatisfy({ $0.cue == $0.task.cue }),
              state.development.filter({ $0.event == "route_activation" }).count == state.tasks.count,
              state.development.allSatisfy({ $0.revision > 0 && $0.revision <= state.revision &&
                  ($0.event == "route_activation" || $0.event == "candidate_construction" ||
                   $0.event == "combination_proposal") }) else {
            throw MemoryError.invalid
        }
        let tokenizer = try Tokenizer(restoring: state.tokenizer)
        guard state.temporalInputRoutes.allSatisfy({ tokenizer.resolve($0) == $0.id }) else { throw MemoryError.invalid }
        var memories: [ResearchTask: StructuralMemory] = [:], selected: [ResearchTask: String] = [:]
        for item in state.tasks {
            let memory = try StructuralMemory.restore(item.memory)
            let choice = try memory.choose()
            guard choice.winner == item.selected, memory.state.active.contains(item.selected),
                  memory.state.sharedPrefix == state.sharedPrefix,
                  memory.state.partitions.flatMap(\.entries).allSatisfy({ $0.observation.context == item.cue }) else {
                throw MemoryError.invalid
            }
            memories[item.task] = memory; selected[item.task] = item.selected
        }
        let dynamicBank = try state.dynamicBank.map { try DynamicCandidateBank.restore($0) }
        if let dynamicBank {
            guard memories[.composed] != nil,
                  dynamicBank.state.partitions.flatMap(\.entries).allSatisfy({ $0.observation.context == ResearchTask.composed.cue }),
                  state.development.contains(where: { $0.event == "candidate_construction" && $0.task == .composed }) else {
                throw MemoryError.invalid
            }
        }
        return ContextualLearner(sharedPrefix: state.sharedPrefix, tokenizer: tokenizer,
                                 routes: state.temporalInputRoutes, memories: memories,
                                 selected: selected, dynamicBank: dynamicBank, events: state.development,
                                 revision: state.revision, generation: state.generation)
    }
}

func contextualSeed(_ task: ResearchTask, _ phase: UInt64) -> UInt64 {
    let index = UInt64(ResearchTask.allCases.firstIndex(of: task)!)
    return 0x4354582026120200 &+ index * 0x100 &+ phase
}
func contextualEvidence(_ task: ResearchTask, budget: Int) ->
    (train: [FunctionalGrid], validation: [FunctionalGrid], third: [FunctionalGrid], sealed: [FunctionalGrid]) {
    (contextualRows(task, count: budget, seed: contextualSeed(task, 1)),
     contextualRows(task, count: 32, seed: contextualSeed(task, 2)),
     contextualRows(task, count: 16, seed: contextualSeed(task, 3)),
     contextualRows(task, count: 128, seed: contextualSeed(task, 4)))
}
func contextualHits(_ learner: ContextualLearner, task: ResearchTask,
                    rows: [FunctionalGrid], useCue: Bool) -> Int {
    rows.filter { row in
        let input = FunctionalObservation(cells: row.cells, width: row.width, start: row.start)
        let result = useCue ? learner.infer(input, cue: task.cue) : learner.infer(input, taskID: task)
        return result.0 == row.evaluatorAnswer
    }.count
}
func directRouteHits(_ identity: String, rows: [FunctionalGrid]) throws -> Int {
    guard let route = prefixPlan(depth: 3).first(where: { $0.route.map(\.label).joined(separator: ".") == identity })?.route else {
        throw MemoryError.invalid
    }
    return rows.filter { row in
        var grid = PHSBitGrid(cells: row.cells, width: row.width, start: row.start)
        return route.allSatisfy { grid.step($0) } && grid.output == row.evaluatorAnswer
    }.count
}

func contextualSequenceExperiment(root: URL) async throws -> String {
    var csv = "train_budget,stage,task,selected_route,new_correct,new_total,previous_correct,previous_total,cue_correct,lookup_correct,candidates,route_row_evaluations,primitive_attempts,learning_ms,verification_ms,complete_snapshot_bytes,active_structures,archived_routes,route_activations,selection_changes,reproductions,combination_proposals,constructed_candidates,accepted_generations,validated_capabilities,frozen_state_unchanged\n"
    var controls = "train_budget,control,old_task_correct,new_task_correct,selected_route,near_count,train_score,validation_score,third_scored,snapshot_bytes,learning_ms,primitive_attempts\n"
    var storage = "train_budget,complete_contextual_phsc_bytes,four_independent_complete_phfe_bytes,contextual_tasks,phsc_includes_tokenizer_temporal_and_evidence,comparison_note\n"
    var ambiguity = "train_budget,same_observable_input,incompatible_labels,cue_outputs_differ,no_cue_abstained\n"
    let budgets = [8, 16, 32, 64, 128, 256]
    for budget in budgets {
        let learner = ContextualLearner(sharedPrefix: true)
        var acquired: [ResearchTask] = []
        for (stageIndex, task) in ResearchTask.allCases.enumerated() {
            let evidence = contextualEvidence(task, budget: budget)
            let learningStart = ContinuousClock.now
            let choice = try learner.acquire(task, train: evidence.train,
                                             validation: evidence.validation, third: evidence.third)
            let learningDuration = learningStart.duration(to: .now).components
            let learnMS = Double(learningDuration.seconds) * 1000 + Double(learningDuration.attoseconds) / 1e15
            let beforeFrozen = try learner.snapshot()
            let verificationStart = ContinuousClock.now
            let newHits = contextualHits(learner, task: task, rows: evidence.sealed, useCue: false)
            let cueHits = contextualHits(learner, task: task, rows: evidence.sealed, useCue: true)
            let lookupHits = try directRouteHits(choice.winner, rows: evidence.sealed)
            var oldHits = 0
            for oldTask in acquired {
                oldHits += contextualHits(learner, task: oldTask,
                                          rows: contextualEvidence(oldTask, budget: budget).sealed, useCue: false)
            }
            let verificationDuration = verificationStart.duration(to: .now).components
            let verifyMS = Double(verificationDuration.seconds) * 1000 + Double(verificationDuration.attoseconds) / 1e15
            guard newHits == cueHits, newHits == lookupHits else { throw MemoryError.invalid }
            acquired.append(task)
            let validated = acquired.filter { item in
                contextualHits(learner, task: item, rows: contextualEvidence(item, budget: budget).sealed,
                               useCue: false) == 128
            }.count
            let memory = learner.memory(task)!
            let snapshot = try learner.snapshot()
            guard snapshot == beforeFrozen else { throw MemoryError.invalid }
            let stageLetter = String(UnicodeScalar(65 + stageIndex)!)
            let archiveCount = memory.state.archive.reduce(0) { $0 + $1.count }
            let activations = learner.developmentRecords.filter { $0.event == "route_activation" }.count
            let proposals = learner.developmentRecords.filter { $0.event == "combination_proposal" }.count
            csv += "\(budget),\(stageLetter),\(task.rawValue),\(choice.winner),\(newHits),128,\(oldHits),\(stageIndex * 128),\(cueHits),\(lookupHits),258,\(memory.candidateEvaluations),\(memory.primitiveAttempts),\(learnMS),\(verifyMS),\(snapshot.count),\(learner.activeStructureCount),\(archiveCount),\(activations),0,0,\(proposals),\(learner.constructedCandidateCount),\(learner.structuralGeneration),\(validated),true\n"
            if task == .right {
                let oldEvidence = contextualEvidence(.original, budget: budget)
                let global = FunctionalEngine(train: oldEvidence.train + evidence.train,
                                              validation: oldEvidence.validation, third: oldEvidence.third)
                let globalStart = ContinuousClock.now
                let globalChoice = await global.develop()
                let globalDuration = globalStart.duration(to: .now).components
                let globalMS = Double(globalDuration.seconds) * 1000 + Double(globalDuration.attoseconds) / 1e15
                let globalOld = try directRouteHits(globalChoice.selected, rows: oldEvidence.sealed)
                let globalNew = try directRouteHits(globalChoice.selected, rows: evidence.sealed)
                let globalBytes = try await global.snapshot().count
                let globalAttempts = structuralRouteRun(plan: prefixPlan(depth: 3),
                    rows: oldEvidence.train + evidence.train + oldEvidence.validation,
                    backend: .cpu, shared: false).attempts
                controls += "\(budget),global_fixed_validation,\(globalOld),\(globalNew),\(globalChoice.selected),\(globalChoice.near),\(exactScore(globalChoice.train)),\(exactScore(globalChoice.validation)),\(globalChoice.thirdScored),\(globalBytes),\(globalMS),\(globalAttempts)\n"
                let specific = FunctionalEngine(train: evidence.train, validation: evidence.validation, third: evidence.third)
                let specificStart = ContinuousClock.now
                let specificChoice = await specific.develop()
                let specificDuration = specificStart.duration(to: .now).components
                let specificMS = Double(specificDuration.seconds) * 1000 + Double(specificDuration.attoseconds) / 1e15
                let specificNew = try directRouteHits(specificChoice.selected, rows: evidence.sealed)
                let specificBytes = try await specific.snapshot().count
                let specificAttempts = structuralRouteRun(plan: prefixPlan(depth: 3),
                    rows: evidence.train + evidence.validation, backend: .cpu, shared: false).attempts
                controls += "\(budget),objective_partition,0,\(specificNew),\(specificChoice.selected),\(specificChoice.near),\(exactScore(specificChoice.train)),\(exactScore(specificChoice.validation)),\(specificChoice.thirdScored),\(specificBytes),\(specificMS),\(specificAttempts)\n"
                let plain = try StructuralMemory(train: evidence.train.map { MemoryObservation(row: $0, context: task.cue) },
                    validation: evidence.validation.map { MemoryObservation(row: $0, context: task.cue) },
                    third: evidence.third.map { MemoryObservation(row: $0, context: task.cue) }, sharedPrefix: false)
                let plainChoice = try plain.develop()
                guard plainChoice.final == choice.final, plainChoice.near == choice.near,
                      specificChoice.selected == choice.winner else { throw MemoryError.invalid }
                controls += "\(budget),context_unshared,0,\(specificNew),\(plainChoice.winner),\(plainChoice.near.count),\(exactScore(plainChoice.train[prefixPlan(depth: 3).firstIndex(where: { $0.route.map(\.label).joined(separator: ".") == plainChoice.winner })!])),\(exactScore(plainChoice.validation[prefixPlan(depth: 3).firstIndex(where: { $0.route.map(\.label).joined(separator: ".") == plainChoice.winner })!])),\(plainChoice.thirdScored),\((try plain.snapshot()).count),0,\(plain.primitiveAttempts)\n"
            }
        }
        // The same observable grid can have different requested outputs. Without
        // the task cue the interface must abstain, not silently choose a route.
        let old = contextualEvidence(.original, budget: budget).sealed
        guard let conflicting = old.first(where: { row in
            let right = GridPosition(x: row.start.x + 1, y: row.start.y)
            return row.evaluatorAnswer != row.cells[right.y * row.width + right.x]
        }) else { throw MemoryError.invalid }
        let input = FunctionalObservation(cells: conflicting.cells, width: conflicting.width, start: conflicting.start)
        let missing = learner.infer(input)
        let oldOutput = learner.infer(input, cue: ResearchTask.original.cue).0
        let rightOutput = learner.infer(input, cue: ResearchTask.right.cue).0
        guard missing.0 == nil, case .ambiguous = missing.1,
              oldOutput != rightOutput else { throw MemoryError.invalid }
        ambiguity += "\(budget),true,true,true,true\n"
        var fullPHFEBytes = 0
        for task in ResearchTask.allCases {
            let e = contextualEvidence(task, budget: budget)
            let conventional = FunctionalEngine(train: e.train, validation: e.validation, third: e.third)
            _ = await conventional.develop()
            fullPHFEBytes += try await conventional.snapshot().count
        }
        let completeBytes = try learner.snapshot().count
        storage += "\(budget),\(completeBytes),\(fullPHFEBytes),4,true,PHFE_has_four_independent_tokenizers_and_no_shared_context_state\n"
    }
    try csv.write(to: root.appendingPathComponent("BENCHMARK_RESULTS.csv"), atomically: true, encoding: .utf8)
    try controls.write(to: root.appendingPathComponent("CONTEXTUAL_CONTROLS.csv"), atomically: true, encoding: .utf8)
    try storage.write(to: root.appendingPathComponent("COMPLETE_STORAGE_COMPARISON.csv"), atomically: true, encoding: .utf8)
    try ambiguity.write(to: root.appendingPathComponent("AMBIGUITY_RESULTS.csv"), atomically: true, encoding: .utf8)
    return "six budgets 8..256; four sequential tasks each; global/objective/context controls; complete-state sizes and no-cue ambiguity recorded"
}

func contextualRestartWriter(_ path: String) throws {
    let learner = ContextualLearner(sharedPrefix: true)
    for task in [ResearchTask.original, .right] {
        let e = contextualEvidence(task, budget: 32)
        try learner.acquire(task, train: e.train, validation: e.validation, third: e.third)
    }
    let data = try learner.snapshot()
    try data.write(to: URL(fileURLWithPath: path), options: .atomic)
    print("writer_bytes=\(data.count);tasks=\(learner.activeStructureCount);generation=\(learner.structuralGeneration)")
}
func contextualRestartReader(_ path: String) throws {
    let saved = try Data(contentsOf: URL(fileURLWithPath: path))
    let learner = try ContextualLearner.restore(saved)
    guard try learner.snapshot() == saved, learner.activeStructureCount == 2,
          learner.structuralGeneration == 0 else { throw MemoryError.invalid }
    for task in [ResearchTask.original, .right] {
        let e = contextualEvidence(task, budget: 32)
        guard contextualHits(learner, task: task, rows: e.sealed, useCue: false) == 128 else { throw MemoryError.invalid }
    }
    for task in [ResearchTask.up, .composed] {
        let e = contextualEvidence(task, budget: 32)
        try learner.acquire(task, train: e.train, validation: e.validation, third: e.third)
    }
    let continued = try learner.snapshot()
    try continued.write(to: URL(fileURLWithPath: path + ".continued"), options: .atomic)
    let uninterrupted = ContextualLearner(sharedPrefix: true)
    for task in ResearchTask.allCases {
        let e = contextualEvidence(task, budget: 32)
        try uninterrupted.acquire(task, train: e.train, validation: e.validation, third: e.third)
    }
    guard try uninterrupted.snapshot() == continued else { throw MemoryError.invalid }
    for task in ResearchTask.allCases {
        guard contextualHits(learner, task: task,
                             rows: contextualEvidence(task, budget: 32).sealed, useCue: true) == 128 else {
            throw MemoryError.invalid
        }
    }
    var rejected = false
    do { _ = try ContextualLearner.restore(Data(saved.dropLast())) }
    catch MemoryError.malformed { rejected = true }
    guard rejected else { throw MemoryError.invalid }
    var corrupted = saved; corrupted[20] ^= 1
    rejected = false
    do { _ = try ContextualLearner.restore(corrupted) }
    catch MemoryError.checksum { rejected = true }
    guard rejected else { throw MemoryError.invalid }
    rejected = false
    do { _ = try ContextualLearner.restore(saved, minimumRevision: 3) }
    catch MemoryError.invalid { rejected = true }
    guard rejected else { throw MemoryError.invalid }
    print("reader_restored=\(saved.count);continued=\(continued.count);tasks=\(learner.activeStructureCount);old_and_new=128/128_each;uninterrupted_byte_equal=true;malformed_corrupt_stale_rejected=true")
}
