import Foundation
import Dispatch

let args = Set(CommandLine.arguments.dropFirst())
if args.contains("--adaptive-experiment") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/AdaptiveDevelopment_2026-12-02", isDirectory: true)
    do { print(try await adaptiveExperiment(root: root)) }
    catch { fputs("Adaptive experiment failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 4, CommandLine.arguments[1] == "--adaptive-restore-continue" {
    do { print(try await adaptiveRestoreContinue(CommandLine.arguments[2], output: CommandLine.arguments[3])) }
    catch { fputs("Adaptive continuation failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--nv-experiment") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/IndependentVerification_2026-12-03", isDirectory: true)
    do { print(try await nvExperiment(root: root)) }
    catch { fputs("Independent verification failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 4, CommandLine.arguments[1] == "--nv-restore-continue" {
    do { print(try await nvRestoreContinue(CommandLine.arguments[2], output: CommandLine.arguments[3])) }
    catch { fputs("Independent continuation failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--ir-experiment") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/IntrinsicRelationshipDevelopment_2026-12-03", isDirectory: true)
    do { print(try await intrinsicExperiment(root: root)) }
    catch { fputs("Intrinsic relationship experiment failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 4, CommandLine.arguments[1] == "--ir-restore-continue" {
    do { print(try await intrinsicRestoreContinue(CommandLine.arguments[2], output: CommandLine.arguments[3])) }
    catch { fputs("Intrinsic continuation failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--chat") {
    structuralChatCLI()
    exit(0)
}
if args.contains("--chat-experiment") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/ConversationalIntelligence_2026-12-03", isDirectory: true)
    do { print(try conversationalExperiment(root: root)) }
    catch { fputs("Conversational experiment failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 5, CommandLine.arguments[1] == "--chat-restore-continue" {
    do { print(try conversationalRestoreContinue(CommandLine.arguments[2], output: CommandLine.arguments[3],
                                                 oldPacked: UInt64(CommandLine.arguments[4]) ?? 0)) }
    catch { fputs("Conversational continuation failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--cl-experiment") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/ConversationalStructuralLearning_2026-12-03", isDirectory: true)
    do { print(try structuralExperiment(root: root)) }
    catch { fputs("Conversational structural experiment failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 4, CommandLine.arguments[1] == "--cl-restore-continue" {
    do { print(try structuralRestoreContinue(CommandLine.arguments[2], output: CommandLine.arguments[3])) }
    catch { fputs("Conversational structural continuation failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--cl-answer-bench") {
    do { print(try clAnswerSyncBenchmark()) }
    catch { fputs("Conversational structural answer benchmark failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--cc-experiment") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/ContinuousConversation_2026-12-03", isDirectory: true)
    do { print(try continuousExperiment(root: root)) }
    catch { fputs("Continuous conversation experiment failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 4, CommandLine.arguments[1] == "--cc-restore-continue" {
    do { print(try continuousRestoreContinue(CommandLine.arguments[2], output: CommandLine.arguments[3])) }
    catch { fputs("Continuous conversation continuation failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--cd-experiment") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/ContextualDevelopment_2026-12-03", isDirectory: true)
    do { print(try contextualDevelopmentExperiment(root: root)) }
    catch { fputs("Contextual development experiment failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 4, CommandLine.arguments[1] == "--cd-resume" {
    do { print(try contextualDevelopmentResume(CommandLine.arguments[2], output: CommandLine.arguments[3])) }
    catch { fputs("Contextual development continuation failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 3, CommandLine.arguments[1] == "--cd-batch" {
    do { try contextualDevelopmentBatch(CommandLine.arguments[2]) }
    catch { fputs("Contextual batch failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--constraint-experiment") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/ConstraintEvolution_2026-12-02", isDirectory: true)
    do { print(try await constraintExperiment(root: root)) }
    catch { fputs("Constraint experiment failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 4, CommandLine.arguments[1] == "--constraint-restore-continue" {
    do { print(try await constraintRestoreContinue(CommandLine.arguments[2], output: CommandLine.arguments[3])) }
    catch { fputs("Constraint continuation failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--relational-experiment") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/RelationalEvolution_2026-12-02", isDirectory: true)
    do { print(try await relationalExperiment(root: root)) }
    catch { fputs("Relational experiment failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 4, CommandLine.arguments[1] == "--relational-restart-continue" {
    do { print(try await relationalRestartContinue(CommandLine.arguments[2], output: CommandLine.arguments[3])) }
    catch { fputs("Relational continuation failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--graph-experiment") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/GraphEvolution_2026-12-02", isDirectory: true)
    do { print(try await graphExperiment(root: root)) }
    catch { fputs("Graph experiment failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 4, CommandLine.arguments[1] == "--graph-restart-continue" {
    do { print(try await graphRestartContinue(CommandLine.arguments[2], expectedPath: CommandLine.arguments[3])) }
    catch { fputs("Graph restart failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--open-experiment") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/OpenEnded_2026-12-02", isDirectory: true)
    do { print(try openExperiment(root: root)) }
    catch { fputs("Open experiment failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 3, CommandLine.arguments[1] == "--open-restart-read" {
    do { print(try openRestartRead(CommandLine.arguments[2])) }
    catch { fputs("Open restart failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 4, CommandLine.arguments[1] == "--open-restart-continue" {
    do { print(try openRestartContinue(CommandLine.arguments[2], expected: CommandLine.arguments[3])) }
    catch { fputs("Open continuation failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--dynamic-candidate") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/Contextual_2026-12-02", isDirectory: true)
    do { print(try dynamicCandidateExperiment(root: root)) }
    catch { fputs("Dynamic candidate audit failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 3, CommandLine.arguments[1] == "--context-restart-write" {
    do { try contextualRestartWriter(CommandLine.arguments[2]) }
    catch { fputs("Context restart writer failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 3, CommandLine.arguments[1] == "--context-restart-read" {
    do { try contextualRestartReader(CommandLine.arguments[2]) }
    catch { fputs("Context restart reader failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--context-trace") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/Contextual_2026-12-02", isDirectory: true)
    do { print(try await contextualFailureTrace(root: root)) }
    catch { fputs("Context trace failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--context-sequence") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/Contextual_2026-12-02", isDirectory: true)
    do { print(try await contextualSequenceExperiment(root: root)) }
    catch { fputs("Context sequence failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--validation-audit") {
    do { print(try await validationIsolationProbe()) }
    catch { fputs("Validation audit failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 3, CommandLine.arguments[1] == "--memory-restart-write" {
    do { try memoryRestartWrite(CommandLine.arguments[2]) }
    catch { fputs("Memory restart writer failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 3, CommandLine.arguments[1] == "--memory-restart-read" {
    do { try memoryRestartRead(CommandLine.arguments[2]) }
    catch { fputs("Memory restart reader failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 5, CommandLine.arguments[1] == "--memory-case" {
    do { print(try await memoryCase(mode: CommandLine.arguments[2], condition: CommandLine.arguments[3],
                                    count: Int(CommandLine.arguments[4]) ?? -1)) }
    catch { fputs("Memory case failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--memory-checks") {
    do { print(try await memoryIntegrityChecks()) }
    catch { fputs("Memory checks failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 3, args.contains("--restart-writer") {
    do { try await restartChildWrite(CommandLine.arguments[2]) }
    catch { fputs("Restart writer failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 3, args.contains("--restart-reader") {
    do { try await restartChildRead(CommandLine.arguments[2]) }
    catch { fputs("Restart reader failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 3, args.contains("--functional-restart-writer") {
    do { try await functionalRestartChildWrite(CommandLine.arguments[2]) }
    catch { fputs("Functional restart writer failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if CommandLine.arguments.count >= 3, args.contains("--functional-restart-reader") {
    do { try await functionalRestartChildRead(CommandLine.arguments[2]) }
    catch { fputs("Functional restart reader failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
let gpu = args.contains("--gpu")
if gpu && !Compute.gpuAvailable {
    print("MLX GPU NOT BUILT. CPU-only build; no fake GPU results.")
    exit(2)
}
let backend: Compute = gpu ? .gpu : .cpu
if args.contains("--storage") {
    do { try storageAnalysis() } catch { fputs("Storage analysis failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--cycles") {
    await postConvergenceCycleExperiment()
    exit(0)
}
if args.contains("--intrinsic") {
    do { try intrinsicExperiments() } catch { fputs("Intrinsic experiments failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--integrated") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/Functional_2026-12-01", isDirectory: true)
    do {
        let report = try await integratedFunctionalExperiment(root: root, backend: backend)
        print(report)
    } catch { fputs("Integrated experiment failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--structural") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/Structural_2026-12-01", isDirectory: true)
    do { print(try structuralReuseExperiment(root: root, backend: backend)) }
    catch { fputs("Structural experiment failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--adaptive") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/Structural_2026-12-01", isDirectory: true)
    do { print(try await adaptiveTaskExperiment(root: root)) }
    catch { fputs("Adaptive task experiment failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--sustained") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/Structural_2026-12-01", isDirectory: true)
    do { print(try await sustainedGrowthExperiment(root: root)) }
    catch { fputs("Sustained experiment failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--policy") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/Structural_2026-12-01", isDirectory: true)
    do { print(try backendPolicyExperiment(root: root)) }
    catch { fputs("Backend policy failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--restart-test") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/Functional_2026-12-01/restart", isDirectory: true)
    do { print(try await independentRestartExperiment(root: root)) }
    catch { fputs("Independent restart experiment failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--fundamental") {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/Fundamental_2026-12-01", isDirectory: true)
    do {
        let directional = try directionalCapabilityExperiment(root: root, backend: backend)
        let actualStorage = try actualAdmissionExperiment(root: root)
        let temporal = try temporalRoutingAblation(root: root)
        let persistence = try await wholeEnginePersistenceExperiment(root: root.appendingPathComponent("raw", isDirectory: true))
        print("PHS-Sync provisional direction/search: \(directional)")
        print("PHS-T actual storage: \(actualStorage)")
        print("PHS temporal ablation: \(temporal)")
        print("Whole-engine persistence: \(persistence.status); serialized_bytes=\(persistence.bytes); filesystem_bytes=\(persistence.filesystemBytes)")
    } catch { fputs("Fundamental experiments failed: \(error)\n", stderr); exit(1) }
    exit(0)
}
if args.contains("--safety-checks") {
    let report = await safetyChecks()
    print(report)
    exit(report.contains(" 0 FAIL") ? 0 : 1)
}
print("PHS V0.1 | backend: \(backend.rawValue) | experimental symbolic system")
if args.contains("--bench") {
    benchmark(gpu)
} else {
    await runTests(backend)
    await extendedTests(backend)
    if gpu { print("GPU path tested; benchmark separately with --gpu --bench") }
    else { print("MLX GPU tests: NOT RUN in this CPU execution") }
    print("ALL V0.1 EXECUTED TESTS PASSED")
}
