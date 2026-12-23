import Foundation
import Dispatch

private func writeStderr(_ message: String) {
    FileHandle.standardError.write(Data(message.utf8))
}

private func researchRoot(_ subpath: String) -> URL {
    URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/\(subpath)", isDirectory: true)
}

let parsed: ParsedCLI
switch CLIRouter.parse(Array(CommandLine.arguments.dropFirst())) {
case .success(let value):
    parsed = value
case .failure(let error):
    writeStderr("\(error)\n")
    exit(2)
}

if case .help(let topic) = parsed.command {
    print(CLIRouter.helpText(for: topic))
    exit(0)
}

let gpu = parsed.gpu
if gpu && !Compute.gpuAvailable {
    print("MLX GPU NOT BUILT. CPU-only build; no fake GPU results.")
    exit(2)
}
let backend: Compute = gpu ? .gpu : .cpu

switch parsed.command {
case .help:
    exit(0)

// Core user commands
case .chat:
    structuralChatCLI()
    exit(0)
case .batch(let file):
    do { try contextualDevelopmentBatch(file) }
    catch { writeStderr("Contextual batch failed: \(error)\n"); exit(1) }
    exit(0)
case .safetyChecks:
    let report = await safetyChecks()
    print(report)
    exit(report.contains(" 0 FAIL") ? 0 : 1)
case .bench:
    print("PHS V0.1 | backend: \(backend.rawValue) | experimental symbolic system")
    benchmark(gpu)
    exit(0)
case .test:
    print("PHS V0.1 | backend: \(backend.rawValue) | experimental symbolic system")
    await runTests(backend)
    await extendedTests(backend)
    if gpu { print("GPU path tested; benchmark separately with --gpu bench") }
    else { print("MLX GPU tests: NOT RUN in this CPU execution") }
    print("ALL V0.1 EXECUTED TESTS PASSED")
    exit(0)

// Research experiments & reproduction suites
case .adaptiveExperiment:
    do { print(try await adaptiveExperiment(root: researchRoot("AdaptiveDevelopment_2026-12-02"))) }
    catch { writeStderr("Adaptive experiment failed: \(error)\n"); exit(1) }
    exit(0)
case .nvExperiment:
    do { print(try await nvExperiment(root: researchRoot("IndependentVerification_2026-12-03"))) }
    catch { writeStderr("Independent verification failed: \(error)\n"); exit(1) }
    exit(0)
case .irExperiment:
    do { print(try await intrinsicExperiment(root: researchRoot("IntrinsicRelationshipDevelopment_2026-12-03"))) }
    catch { writeStderr("Intrinsic relationship experiment failed: \(error)\n"); exit(1) }
    exit(0)
case .chatExperiment:
    do { print(try conversationalExperiment(root: researchRoot("ConversationalIntelligence_2026-12-03"))) }
    catch { writeStderr("Conversational experiment failed: \(error)\n"); exit(1) }
    exit(0)
case .clExperiment:
    do { print(try structuralExperiment(root: researchRoot("ConversationalStructuralLearning_2026-12-03"))) }
    catch { writeStderr("Conversational structural experiment failed: \(error)\n"); exit(1) }
    exit(0)
case .clAnswerBench:
    do { print(try clAnswerSyncBenchmark()) }
    catch { writeStderr("Conversational structural answer benchmark failed: \(error)\n"); exit(1) }
    exit(0)
case .ccExperiment:
    do { print(try continuousExperiment(root: researchRoot("ContinuousConversation_2026-12-03"))) }
    catch { writeStderr("Continuous conversation experiment failed: \(error)\n"); exit(1) }
    exit(0)
case .cdExperiment:
    do { print(try contextualDevelopmentExperiment(root: researchRoot("ContextualDevelopment_2026-12-03"))) }
    catch { writeStderr("Contextual development experiment failed: \(error)\n"); exit(1) }
    exit(0)
case .constraintExperiment:
    do { print(try await constraintExperiment(root: researchRoot("ConstraintEvolution_2026-12-02"))) }
    catch { writeStderr("Constraint experiment failed: \(error)\n"); exit(1) }
    exit(0)
case .relationalExperiment:
    do { print(try await relationalExperiment(root: researchRoot("RelationalEvolution_2026-12-02"))) }
    catch { writeStderr("Relational experiment failed: \(error)\n"); exit(1) }
    exit(0)
case .graphExperiment:
    do { print(try await graphExperiment(root: researchRoot("GraphEvolution_2026-12-02"))) }
    catch { writeStderr("Graph experiment failed: \(error)\n"); exit(1) }
    exit(0)
case .graphRestartContinue(let input, let expected):
    do { print(try await graphRestartContinue(input, expectedPath: expected)) }
    catch { writeStderr("Graph restart failed: \(error)\n"); exit(1) }
    exit(0)
case .openExperiment:
    do { print(try openExperiment(root: researchRoot("OpenEnded_2026-12-02"))) }
    catch { writeStderr("Open experiment failed: \(error)\n"); exit(1) }
    exit(0)
case .openRestartRead(let path):
    do { print(try openRestartRead(path)) }
    catch { writeStderr("Open restart failed: \(error)\n"); exit(1) }
    exit(0)
case .openRestartContinue(let input, let expected):
    do { print(try openRestartContinue(input, expected: expected)) }
    catch { writeStderr("Open continuation failed: \(error)\n"); exit(1) }
    exit(0)
case .dynamicCandidate:
    do { print(try dynamicCandidateExperiment(root: researchRoot("Contextual_2026-12-02"))) }
    catch { writeStderr("Dynamic candidate audit failed: \(error)\n"); exit(1) }
    exit(0)
case .contextTrace:
    do { print(try await contextualFailureTrace(root: researchRoot("Contextual_2026-12-02"))) }
    catch { writeStderr("Context trace failed: \(error)\n"); exit(1) }
    exit(0)
case .contextSequence:
    do { print(try await contextualSequenceExperiment(root: researchRoot("Contextual_2026-12-02"))) }
    catch { writeStderr("Context sequence failed: \(error)\n"); exit(1) }
    exit(0)
case .validationAudit:
    do { print(try await validationIsolationProbe()) }
    catch { writeStderr("Validation audit failed: \(error)\n"); exit(1) }
    exit(0)
case .memoryCase(let mode, let condition, let count):
    do { print(try await memoryCase(mode: mode, condition: condition, count: count)) }
    catch { writeStderr("Memory case failed: \(error)\n"); exit(1) }
    exit(0)
case .memoryChecks:
    do { print(try await memoryIntegrityChecks()) }
    catch { writeStderr("Memory checks failed: \(error)\n"); exit(1) }
    exit(0)
case .storage:
    do { try storageAnalysis() }
    catch { writeStderr("Storage analysis failed: \(error)\n"); exit(1) }
    exit(0)
case .cycles:
    await postConvergenceCycleExperiment()
    exit(0)
case .intrinsic:
    do { try intrinsicExperiments() }
    catch { writeStderr("Intrinsic experiments failed: \(error)\n"); exit(1) }
    exit(0)
case .integrated:
    do {
        let report = try await integratedFunctionalExperiment(root: researchRoot("Functional_2026-12-01"), backend: backend)
        print(report)
    } catch { writeStderr("Integrated experiment failed: \(error)\n"); exit(1) }
    exit(0)
case .structural:
    do { print(try structuralReuseExperiment(root: researchRoot("Structural_2026-12-01"), backend: backend)) }
    catch { writeStderr("Structural experiment failed: \(error)\n"); exit(1) }
    exit(0)
case .adaptive:
    do { print(try await adaptiveTaskExperiment(root: researchRoot("Structural_2026-12-01"))) }
    catch { writeStderr("Adaptive task experiment failed: \(error)\n"); exit(1) }
    exit(0)
case .sustained:
    do { print(try await sustainedGrowthExperiment(root: researchRoot("Structural_2026-12-01"))) }
    catch { writeStderr("Sustained experiment failed: \(error)\n"); exit(1) }
    exit(0)
case .policy:
    do { print(try backendPolicyExperiment(root: researchRoot("Structural_2026-12-01"))) }
    catch { writeStderr("Backend policy failed: \(error)\n"); exit(1) }
    exit(0)
case .restartTest:
    do { print(try await independentRestartExperiment(root: researchRoot("Functional_2026-12-01/restart"))) }
    catch { writeStderr("Independent restart experiment failed: \(error)\n"); exit(1) }
    exit(0)
case .fundamental:
    let root = researchRoot("Fundamental_2026-12-01")
    do {
        let directional = try directionalCapabilityExperiment(root: root, backend: backend)
        let actualStorage = try actualAdmissionExperiment(root: root)
        let temporal = try temporalRoutingAblation(root: root)
        let persistence = try await wholeEnginePersistenceExperiment(root: root.appendingPathComponent("raw", isDirectory: true))
        print("PHS-Sync provisional direction/search: \(directional)")
        print("PHS-T actual storage: \(actualStorage)")
        print("PHS temporal ablation: \(temporal)")
        print("Whole-engine persistence: \(persistence.status); serialized_bytes=\(persistence.bytes); filesystem_bytes=\(persistence.filesystemBytes)")
    } catch { writeStderr("Fundamental experiments failed: \(error)\n"); exit(1) }
    exit(0)

// Hidden internal subprocess helpers
case .internalAdaptiveRestoreContinue(let input, let output):
    do { print(try await adaptiveRestoreContinue(input, output: output)) }
    catch { writeStderr("Adaptive continuation failed: \(error)\n"); exit(1) }
    exit(0)
case .internalNVRestoreContinue(let input, let output):
    do { print(try await nvRestoreContinue(input, output: output)) }
    catch { writeStderr("Independent continuation failed: \(error)\n"); exit(1) }
    exit(0)
case .internalIRRestoreContinue(let input, let output):
    do { print(try await intrinsicRestoreContinue(input, output: output)) }
    catch { writeStderr("Intrinsic continuation failed: \(error)\n"); exit(1) }
    exit(0)
case .internalChatRestoreContinue(let input, let output, let oldPacked):
    do { print(try conversationalRestoreContinue(input, output: output, oldPacked: oldPacked)) }
    catch { writeStderr("Conversational continuation failed: \(error)\n"); exit(1) }
    exit(0)
case .internalCLRestoreContinue(let input, let output):
    do { print(try structuralRestoreContinue(input, output: output)) }
    catch { writeStderr("Conversational structural continuation failed: \(error)\n"); exit(1) }
    exit(0)
case .internalCCRestoreContinue(let input, let output):
    do { print(try continuousRestoreContinue(input, output: output)) }
    catch { writeStderr("Continuous conversation continuation failed: \(error)\n"); exit(1) }
    exit(0)
case .internalCDResume(let input, let output):
    do { print(try contextualDevelopmentResume(input, output: output)) }
    catch { writeStderr("Contextual development continuation failed: \(error)\n"); exit(1) }
    exit(0)
case .internalConstraintRestoreContinue(let input, let output):
    do { print(try await constraintRestoreContinue(input, output: output)) }
    catch { writeStderr("Constraint continuation failed: \(error)\n"); exit(1) }
    exit(0)
case .internalRelationalRestartContinue(let input, let output):
    do { print(try await relationalRestartContinue(input, output: output)) }
    catch { writeStderr("Relational continuation failed: \(error)\n"); exit(1) }
    exit(0)
case .internalContextRestartWrite(let path):
    do { try contextualRestartWriter(path) }
    catch { writeStderr("Context restart writer failed: \(error)\n"); exit(1) }
    exit(0)
case .internalContextRestartRead(let path):
    do { try contextualRestartReader(path) }
    catch { writeStderr("Context restart reader failed: \(error)\n"); exit(1) }
    exit(0)
case .internalMemoryRestartWrite(let path):
    do { try memoryRestartWrite(path) }
    catch { writeStderr("Memory restart writer failed: \(error)\n"); exit(1) }
    exit(0)
case .internalMemoryRestartRead(let path):
    do { try memoryRestartRead(path) }
    catch { writeStderr("Memory restart reader failed: \(error)\n"); exit(1) }
    exit(0)
case .internalRestartWriter(let path):
    do { try await restartChildWrite(path) }
    catch { writeStderr("Restart writer failed: \(error)\n"); exit(1) }
    exit(0)
case .internalRestartReader(let path):
    do { try await restartChildRead(path) }
    catch { writeStderr("Restart reader failed: \(error)\n"); exit(1) }
    exit(0)
case .internalFunctionalRestartWriter(let path):
    do { try await functionalRestartChildWrite(path) }
    catch { writeStderr("Functional restart writer failed: \(error)\n"); exit(1) }
    exit(0)
case .internalFunctionalRestartReader(let path):
    do { try await functionalRestartChildRead(path) }
    catch { writeStderr("Functional restart reader failed: \(error)\n"); exit(1) }
    exit(0)
}
