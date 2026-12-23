import Foundation

enum CLIHelpTopic: Equatable, Sendable {
    case root
    case research
    case internalHelpers
    case core(String)
}

enum CLICommand: Equatable, Sendable {
    case help(CLIHelpTopic)

    // Core user commands
    case chat
    case batch(file: String)
    case test
    case bench
    case safetyChecks

    // Research experiments & reproduction suites
    case adaptiveExperiment
    case nvExperiment
    case irExperiment
    case chatExperiment
    case clExperiment
    case clAnswerBench
    case ccExperiment
    case cdExperiment
    case constraintExperiment
    case relationalExperiment
    case graphExperiment
    case graphRestartContinue(input: String, expected: String)
    case openExperiment
    case openRestartRead(path: String)
    case openRestartContinue(input: String, expected: String)
    case dynamicCandidate
    case contextTrace
    case contextSequence
    case validationAudit
    case memoryCase(mode: String, condition: String, count: Int)
    case memoryChecks
    case storage
    case cycles
    case intrinsic
    case integrated
    case structural
    case adaptive
    case sustained
    case policy
    case restartTest
    case fundamental

    // Hidden internal subprocess helpers
    case internalAdaptiveRestoreContinue(input: String, output: String)
    case internalNVRestoreContinue(input: String, output: String)
    case internalIRRestoreContinue(input: String, output: String)
    case internalChatRestoreContinue(input: String, output: String, oldPacked: UInt64)
    case internalCLRestoreContinue(input: String, output: String)
    case internalCCRestoreContinue(input: String, output: String)
    case internalCDResume(input: String, output: String)
    case internalConstraintRestoreContinue(input: String, output: String)
    case internalRelationalRestartContinue(input: String, output: String)
    case internalContextRestartWrite(path: String)
    case internalContextRestartRead(path: String)
    case internalMemoryRestartWrite(path: String)
    case internalMemoryRestartRead(path: String)
    case internalRestartWriter(path: String)
    case internalRestartReader(path: String)
    case internalFunctionalRestartWriter(path: String)
    case internalFunctionalRestartReader(path: String)
}

struct ParsedCLI: Equatable, Sendable {
    let gpu: Bool
    let command: CLICommand
}

enum CLIParseError: Error, Equatable, Sendable, CustomStringConvertible {
    case missingCommandForGPU
    case unknownCommand(String, suggestion: String?)
    case unknownResearchCommand(String, suggestion: String?)
    case unknownInternalCommand(String)
    case missingArguments(usage: String, expected: Int, actual: Int)
    case unexpectedArguments(command: String, extra: [String], hint: String)
    case invalidArgument(command: String, name: String, value: String, expected: String)

    var description: String {
        switch self {
        case .missingCommandForGPU:
            return """
            Error: '--gpu' requires a command (for example: 'PHS --gpu test' or 'PHS --gpu research structural').
            Run 'PHS --help' for usage.
            """
        case .unknownCommand(let token, let suggestion):
            let kind = token.hasPrefix("-") ? "option" : "command"
            let suggestText = suggestion.map { " Did you mean '\($0)'?" } ?? ""
            return """
            Error: Unknown \(kind) '\(token)'.\(suggestText)
            Run 'PHS --help' for usage.
            """
        case .unknownResearchCommand(let token, let suggestion):
            let suggestText = suggestion.map { " Did you mean '\($0)'?" } ?? ""
            return """
            Error: Unknown research command '\(token)'.\(suggestText)
            Run 'PHS research --help' for available research commands.
            """
        case .unknownInternalCommand(let token):
            return """
            Error: Unknown internal command '\(token)'.
            Run 'PHS internal --help' for available internal helpers.
            """
        case .missingArguments(let usage, let expected, let actual):
            let noun = expected == 1 ? "argument" : "arguments"
            return """
            Error: Missing required \(noun) (expected \(expected), got \(actual)).
            Usage: \(usage)
            """
        case .unexpectedArguments(let command, let extra, let hint):
            let joined = extra.joined(separator: " ")
            return """
            Error: Unexpected argument(s) for '\(command)': \(joined)
            Run '\(hint)' for usage.
            """
        case .invalidArgument(let command, let name, let value, let expected):
            return """
            Error: Invalid value '\(value)' for <\(name)> in '\(command)' (expected \(expected)).
            """
        }
    }
}

enum CLIRouter {
    private static let coreCommandNames: [String] = [
        "chat", "batch", "test", "bench", "safety-checks"
    ]

    private static let publicResearchNames: [String] = [
        "adaptive-experiment", "nv-experiment", "ir-experiment",
        "chat-experiment", "cl-experiment", "cl-answer-bench", "cc-experiment", "cd-experiment",
        "constraint-experiment", "relational-experiment", "graph-experiment",
        "graph-restart-continue", "open-experiment", "open-restart-read",
        "open-restart-continue", "dynamic-candidate", "context-trace",
        "context-sequence", "validation-audit", "memory-case", "memory-checks",
        "storage", "cycles", "intrinsic", "integrated", "structural",
        "adaptive", "sustained", "policy", "restart-test", "fundamental"
    ]

    private static let publicLegacyFlags: [String] = [
        "--chat", "--cd-batch", "--bench", "--safety-checks", "--gpu",
        "--adaptive-experiment", "--nv-experiment", "--ir-experiment",
        "--chat-experiment", "--cl-experiment", "--cl-answer-bench", "--cc-experiment", "--cd-experiment",
        "--constraint-experiment", "--relational-experiment", "--graph-experiment",
        "--graph-restart-continue", "--open-experiment", "--open-restart-read",
        "--open-restart-continue", "--dynamic-candidate", "--context-trace",
        "--context-sequence", "--validation-audit", "--memory-case", "--memory-checks",
        "--storage", "--cycles", "--intrinsic", "--integrated", "--structural",
        "--adaptive", "--sustained", "--policy", "--restart-test", "--fundamental"
    ]

    static func parse(_ arguments: [String]) -> Result<ParsedCLI, CLIParseError> {
        if arguments.isEmpty {
            return .success(ParsedCLI(gpu: false, command: .help(.root)))
        }

        // Extract global --gpu flag regardless of position (until '--' end-of-options).
        var gpu = false
        var tokens: [String] = []
        var optionParsingActive = true
        var helpFlagsBeforeSeparator = false
        for arg in arguments {
            if optionParsingActive && arg == "--" {
                optionParsingActive = false
                continue
            }
            if optionParsingActive && arg == "--gpu" {
                gpu = true
                continue
            }
            if optionParsingActive && (arg == "--help" || arg == "-h") {
                helpFlagsBeforeSeparator = true
            }
            tokens.append(arg)
        }

        if tokens.isEmpty {
            return .failure(.missingCommandForGPU)
        }

        let first = tokens[0]
        let rest = Array(tokens.dropFirst())

        // Root help
        if first == "--help" || first == "-h" {
            return .success(ParsedCLI(gpu: gpu, command: .help(.root)))
        }

        // Subcommand groups
        if first == "research" {
            if rest.isEmpty || (helpFlagsBeforeSeparator && rest.contains(where: { $0 == "--help" || $0 == "-h" })) {
                return .success(ParsedCLI(gpu: gpu, command: .help(.research)))
            }
            return parseResearch(subcommand: rest[0], args: Array(rest.dropFirst()), gpu: gpu)
        }

        if first == "internal" {
            if rest.isEmpty || (helpFlagsBeforeSeparator && rest.contains(where: { $0 == "--help" || $0 == "-h" })) {
                return .success(ParsedCLI(gpu: gpu, command: .help(.internalHelpers)))
            }
            return parseInternal(subcommand: rest[0], args: Array(rest.dropFirst()), gpu: gpu)
        }

        // Core commands
        if coreCommandNames.contains(first) {
            if helpFlagsBeforeSeparator && rest.contains(where: { $0 == "--help" || $0 == "-h" }) {
                return .success(ParsedCLI(gpu: gpu, command: .help(.core(first))))
            }
            return parseCore(command: first, args: rest, gpu: gpu)
        }

        // Legacy --* flag compatibility aliases
        if first.hasPrefix("--") {
            return parseLegacyFlag(flag: first, args: rest, gpu: gpu)
        }

        let candidates = coreCommandNames + ["research"]
        return .failure(.unknownCommand(first, suggestion: closestMatch(for: first, in: candidates)))
    }

    private static func parseCore(command: String, args: [String], gpu: Bool) -> Result<ParsedCLI, CLIParseError> {
        switch command {
        case "chat":
            return requireZeroArgs(command: "chat", args: args, hint: "PHS chat --help")
                .map { ParsedCLI(gpu: gpu, command: .chat) }
        case "batch":
            return requireArgs(command: "batch", usage: "PHS batch <file>", args: args, count: 1, hint: "PHS batch --help")
                .map { ParsedCLI(gpu: gpu, command: .batch(file: $0[0])) }
        case "test":
            return requireZeroArgs(command: "test", args: args, hint: "PHS test --help")
                .map { ParsedCLI(gpu: gpu, command: .test) }
        case "bench":
            return requireZeroArgs(command: "bench", args: args, hint: "PHS bench --help")
                .map { ParsedCLI(gpu: gpu, command: .bench) }
        case "safety-checks":
            return requireZeroArgs(command: "safety-checks", args: args, hint: "PHS safety-checks --help")
                .map { ParsedCLI(gpu: gpu, command: .safetyChecks) }
        default:
            return .failure(.unknownCommand(command, suggestion: nil))
        }
    }

    private static func parseResearch(subcommand: String, args: [String], gpu: Bool) -> Result<ParsedCLI, CLIParseError> {
        let display = "research \(subcommand)"
        let hint = "PHS research --help"
        switch subcommand {
        case "adaptive-experiment":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .adaptiveExperiment) }
        case "nv-experiment":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .nvExperiment) }
        case "ir-experiment":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .irExperiment) }
        case "chat-experiment":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .chatExperiment) }
        case "cl-experiment":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .clExperiment) }
        case "cl-answer-bench":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .clAnswerBench) }
        case "cc-experiment":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .ccExperiment) }
        case "cd-experiment":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .cdExperiment) }
        case "constraint-experiment":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .constraintExperiment) }
        case "relational-experiment":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .relationalExperiment) }
        case "graph-experiment":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .graphExperiment) }
        case "graph-restart-continue":
            return requireArgs(command: display, usage: "PHS research graph-restart-continue <input> <expected>", args: args, count: 2, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .graphRestartContinue(input: $0[0], expected: $0[1])) }
        case "open-experiment":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .openExperiment) }
        case "open-restart-read":
            return requireArgs(command: display, usage: "PHS research open-restart-read <path>", args: args, count: 1, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .openRestartRead(path: $0[0])) }
        case "open-restart-continue":
            return requireArgs(command: display, usage: "PHS research open-restart-continue <input> <expected>", args: args, count: 2, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .openRestartContinue(input: $0[0], expected: $0[1])) }
        case "dynamic-candidate":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .dynamicCandidate) }
        case "context-trace":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .contextTrace) }
        case "context-sequence":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .contextSequence) }
        case "validation-audit":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .validationAudit) }
        case "memory-case":
            return parseMemoryCase(display: display, usage: "PHS research memory-case <mode> <condition> <count>", args: args, gpu: gpu, hint: hint)
        case "memory-checks":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .memoryChecks) }
        case "storage":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .storage) }
        case "cycles":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .cycles) }
        case "intrinsic":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .intrinsic) }
        case "integrated":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .integrated) }
        case "structural":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .structural) }
        case "adaptive":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .adaptive) }
        case "sustained":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .sustained) }
        case "policy":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .policy) }
        case "restart-test":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .restartTest) }
        case "fundamental":
            return requireZeroArgs(command: display, args: args, hint: hint).map { ParsedCLI(gpu: gpu, command: .fundamental) }
        default:
            let normalized = subcommand.hasPrefix("--") ? String(subcommand.dropFirst(2)) : subcommand
            return .failure(.unknownResearchCommand(subcommand, suggestion: closestMatch(for: normalized, in: publicResearchNames)))
        }
    }

    private static func parseInternal(subcommand: String, args: [String], gpu: Bool) -> Result<ParsedCLI, CLIParseError> {
        let display = "internal \(subcommand)"
        let hint = "PHS internal --help"
        switch subcommand {
        case "adaptive-restore-continue":
            return requireArgs(command: display, usage: "PHS internal adaptive-restore-continue <input> <output>", args: args, count: 2, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalAdaptiveRestoreContinue(input: $0[0], output: $0[1])) }
        case "nv-restore-continue":
            return requireArgs(command: display, usage: "PHS internal nv-restore-continue <input> <output>", args: args, count: 2, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalNVRestoreContinue(input: $0[0], output: $0[1])) }
        case "ir-restore-continue":
            return requireArgs(command: display, usage: "PHS internal ir-restore-continue <input> <output>", args: args, count: 2, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalIRRestoreContinue(input: $0[0], output: $0[1])) }
        case "chat-restore-continue":
            return parseChatRestoreContinue(display: display, usage: "PHS internal chat-restore-continue <input> <output> <oldPacked>", args: args, gpu: gpu, hint: hint)
        case "cl-restore-continue":
            return requireArgs(command: display, usage: "PHS internal cl-restore-continue <input> <output>", args: args, count: 2, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalCLRestoreContinue(input: $0[0], output: $0[1])) }
        case "cc-restore-continue":
            return requireArgs(command: display, usage: "PHS internal cc-restore-continue <input> <output>", args: args, count: 2, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalCCRestoreContinue(input: $0[0], output: $0[1])) }
        case "cd-resume":
            return requireArgs(command: display, usage: "PHS internal cd-resume <input> <output>", args: args, count: 2, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalCDResume(input: $0[0], output: $0[1])) }
        case "constraint-restore-continue":
            return requireArgs(command: display, usage: "PHS internal constraint-restore-continue <input> <output>", args: args, count: 2, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalConstraintRestoreContinue(input: $0[0], output: $0[1])) }
        case "relational-restart-continue":
            return requireArgs(command: display, usage: "PHS internal relational-restart-continue <input> <output>", args: args, count: 2, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalRelationalRestartContinue(input: $0[0], output: $0[1])) }
        case "context-restart-write":
            return requireArgs(command: display, usage: "PHS internal context-restart-write <path>", args: args, count: 1, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalContextRestartWrite(path: $0[0])) }
        case "context-restart-read":
            return requireArgs(command: display, usage: "PHS internal context-restart-read <path>", args: args, count: 1, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalContextRestartRead(path: $0[0])) }
        case "memory-restart-write":
            return requireArgs(command: display, usage: "PHS internal memory-restart-write <path>", args: args, count: 1, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalMemoryRestartWrite(path: $0[0])) }
        case "memory-restart-read":
            return requireArgs(command: display, usage: "PHS internal memory-restart-read <path>", args: args, count: 1, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalMemoryRestartRead(path: $0[0])) }
        case "restart-writer":
            return requireArgs(command: display, usage: "PHS internal restart-writer <path>", args: args, count: 1, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalRestartWriter(path: $0[0])) }
        case "restart-reader":
            return requireArgs(command: display, usage: "PHS internal restart-reader <path>", args: args, count: 1, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalRestartReader(path: $0[0])) }
        case "functional-restart-writer":
            return requireArgs(command: display, usage: "PHS internal functional-restart-writer <path>", args: args, count: 1, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalFunctionalRestartWriter(path: $0[0])) }
        case "functional-restart-reader":
            return requireArgs(command: display, usage: "PHS internal functional-restart-reader <path>", args: args, count: 1, hint: hint)
                .map { ParsedCLI(gpu: gpu, command: .internalFunctionalRestartReader(path: $0[0])) }
        default:
            return .failure(.unknownInternalCommand(subcommand))
        }
    }

    private static func parseLegacyFlag(flag: String, args: [String], gpu: Bool) -> Result<ParsedCLI, CLIParseError> {
        let rootHint = "PHS --help"
        let researchHint = "PHS research --help"
        let internalHint = "PHS internal --help"

        switch flag {
        // Core command legacy aliases
        case "--chat":
            return requireZeroArgs(command: flag, args: args, hint: rootHint).map { ParsedCLI(gpu: gpu, command: .chat) }
        case "--cd-batch":
            return requireArgs(command: flag, usage: "PHS --cd-batch <file>", args: args, count: 1, hint: rootHint)
                .map { ParsedCLI(gpu: gpu, command: .batch(file: $0[0])) }
        case "--bench":
            return requireZeroArgs(command: flag, args: args, hint: rootHint).map { ParsedCLI(gpu: gpu, command: .bench) }
        case "--safety-checks":
            return requireZeroArgs(command: flag, args: args, hint: rootHint).map { ParsedCLI(gpu: gpu, command: .safetyChecks) }

        // Research command legacy aliases
        case "--adaptive-experiment":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .adaptiveExperiment) }
        case "--nv-experiment":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .nvExperiment) }
        case "--ir-experiment":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .irExperiment) }
        case "--chat-experiment":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .chatExperiment) }
        case "--cl-experiment":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .clExperiment) }
        case "--cl-answer-bench":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .clAnswerBench) }
        case "--cc-experiment":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .ccExperiment) }
        case "--cd-experiment":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .cdExperiment) }
        case "--constraint-experiment":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .constraintExperiment) }
        case "--relational-experiment":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .relationalExperiment) }
        case "--graph-experiment":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .graphExperiment) }
        case "--graph-restart-continue":
            return requireArgs(command: flag, usage: "PHS --graph-restart-continue <input> <expected>", args: args, count: 2, hint: researchHint)
                .map { ParsedCLI(gpu: gpu, command: .graphRestartContinue(input: $0[0], expected: $0[1])) }
        case "--open-experiment":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .openExperiment) }
        case "--open-restart-read":
            return requireArgs(command: flag, usage: "PHS --open-restart-read <path>", args: args, count: 1, hint: researchHint)
                .map { ParsedCLI(gpu: gpu, command: .openRestartRead(path: $0[0])) }
        case "--open-restart-continue":
            return requireArgs(command: flag, usage: "PHS --open-restart-continue <input> <expected>", args: args, count: 2, hint: researchHint)
                .map { ParsedCLI(gpu: gpu, command: .openRestartContinue(input: $0[0], expected: $0[1])) }
        case "--dynamic-candidate":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .dynamicCandidate) }
        case "--context-trace":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .contextTrace) }
        case "--context-sequence":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .contextSequence) }
        case "--validation-audit":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .validationAudit) }
        case "--memory-case":
            return parseMemoryCase(display: flag, usage: "PHS --memory-case <mode> <condition> <count>", args: args, gpu: gpu, hint: researchHint)
        case "--memory-checks":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .memoryChecks) }
        case "--storage":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .storage) }
        case "--cycles":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .cycles) }
        case "--intrinsic":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .intrinsic) }
        case "--integrated":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .integrated) }
        case "--structural":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .structural) }
        case "--adaptive":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .adaptive) }
        case "--sustained":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .sustained) }
        case "--policy":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .policy) }
        case "--restart-test":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .restartTest) }
        case "--fundamental":
            return requireZeroArgs(command: flag, args: args, hint: researchHint).map { ParsedCLI(gpu: gpu, command: .fundamental) }

        // Internal subprocess helper legacy aliases
        case "--adaptive-restore-continue":
            return requireArgs(command: flag, usage: "PHS --adaptive-restore-continue <input> <output>", args: args, count: 2, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalAdaptiveRestoreContinue(input: $0[0], output: $0[1])) }
        case "--nv-restore-continue":
            return requireArgs(command: flag, usage: "PHS --nv-restore-continue <input> <output>", args: args, count: 2, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalNVRestoreContinue(input: $0[0], output: $0[1])) }
        case "--ir-restore-continue":
            return requireArgs(command: flag, usage: "PHS --ir-restore-continue <input> <output>", args: args, count: 2, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalIRRestoreContinue(input: $0[0], output: $0[1])) }
        case "--chat-restore-continue":
            return parseChatRestoreContinue(display: flag, usage: "PHS --chat-restore-continue <input> <output> <oldPacked>", args: args, gpu: gpu, hint: internalHint)
        case "--cl-restore-continue":
            return requireArgs(command: flag, usage: "PHS --cl-restore-continue <input> <output>", args: args, count: 2, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalCLRestoreContinue(input: $0[0], output: $0[1])) }
        case "--cc-restore-continue":
            return requireArgs(command: flag, usage: "PHS --cc-restore-continue <input> <output>", args: args, count: 2, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalCCRestoreContinue(input: $0[0], output: $0[1])) }
        case "--cd-resume":
            return requireArgs(command: flag, usage: "PHS --cd-resume <input> <output>", args: args, count: 2, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalCDResume(input: $0[0], output: $0[1])) }
        case "--constraint-restore-continue":
            return requireArgs(command: flag, usage: "PHS --constraint-restore-continue <input> <output>", args: args, count: 2, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalConstraintRestoreContinue(input: $0[0], output: $0[1])) }
        case "--relational-restart-continue":
            return requireArgs(command: flag, usage: "PHS --relational-restart-continue <input> <output>", args: args, count: 2, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalRelationalRestartContinue(input: $0[0], output: $0[1])) }
        case "--context-restart-write":
            return requireArgs(command: flag, usage: "PHS --context-restart-write <path>", args: args, count: 1, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalContextRestartWrite(path: $0[0])) }
        case "--context-restart-read":
            return requireArgs(command: flag, usage: "PHS --context-restart-read <path>", args: args, count: 1, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalContextRestartRead(path: $0[0])) }
        case "--memory-restart-write":
            return requireArgs(command: flag, usage: "PHS --memory-restart-write <path>", args: args, count: 1, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalMemoryRestartWrite(path: $0[0])) }
        case "--memory-restart-read":
            return requireArgs(command: flag, usage: "PHS --memory-restart-read <path>", args: args, count: 1, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalMemoryRestartRead(path: $0[0])) }
        case "--restart-writer":
            return requireArgs(command: flag, usage: "PHS --restart-writer <path>", args: args, count: 1, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalRestartWriter(path: $0[0])) }
        case "--restart-reader":
            return requireArgs(command: flag, usage: "PHS --restart-reader <path>", args: args, count: 1, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalRestartReader(path: $0[0])) }
        case "--functional-restart-writer":
            return requireArgs(command: flag, usage: "PHS --functional-restart-writer <path>", args: args, count: 1, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalFunctionalRestartWriter(path: $0[0])) }
        case "--functional-restart-reader":
            return requireArgs(command: flag, usage: "PHS --functional-restart-reader <path>", args: args, count: 1, hint: internalHint)
                .map { ParsedCLI(gpu: gpu, command: .internalFunctionalRestartReader(path: $0[0])) }
        default:
            return .failure(.unknownCommand(flag, suggestion: closestMatch(for: flag, in: publicLegacyFlags)))
        }
    }

    private static func parseMemoryCase(display: String, usage: String, args: [String], gpu: Bool, hint: String) -> Result<ParsedCLI, CLIParseError> {
        switch requireArgs(command: display, usage: usage, args: args, count: 3, hint: hint) {
        case .failure(let error):
            return .failure(error)
        case .success(let values):
            guard let count = Int(values[2]) else {
                return .failure(.invalidArgument(command: display, name: "count", value: values[2], expected: "integer"))
            }
            return .success(ParsedCLI(gpu: gpu, command: .memoryCase(mode: values[0], condition: values[1], count: count)))
        }
    }

    private static func parseChatRestoreContinue(display: String, usage: String, args: [String], gpu: Bool, hint: String) -> Result<ParsedCLI, CLIParseError> {
        switch requireArgs(command: display, usage: usage, args: args, count: 3, hint: hint) {
        case .failure(let error):
            return .failure(error)
        case .success(let values):
            guard let oldPacked = UInt64(values[2]) else {
                return .failure(.invalidArgument(command: display, name: "oldPacked", value: values[2], expected: "unsigned 64-bit integer"))
            }
            return .success(ParsedCLI(gpu: gpu, command: .internalChatRestoreContinue(input: values[0], output: values[1], oldPacked: oldPacked)))
        }
    }

    private static func requireZeroArgs(command: String, args: [String], hint: String) -> Result<Void, CLIParseError> {
        if !args.isEmpty {
            return .failure(.unexpectedArguments(command: command, extra: args, hint: hint))
        }
        return .success(())
    }

    private static func requireArgs(command: String, usage: String, args: [String], count: Int, hint: String) -> Result<[String], CLIParseError> {
        if args.count < count {
            return .failure(.missingArguments(usage: usage, expected: count, actual: args.count))
        }
        if args.count > count {
            return .failure(.unexpectedArguments(command: command, extra: Array(args.dropFirst(count)), hint: hint))
        }
        return .success(args)
    }

    private static func closestMatch(for input: String, in candidates: [String]) -> String? {
        var best: (candidate: String, distance: Int)?
        for candidate in candidates {
            let d = levenshtein(input, candidate)
            if d <= 2 {
                if let current = best {
                    if d < current.distance { best = (candidate, d) }
                } else {
                    best = (candidate, d)
                }
            }
        }
        return best?.candidate
    }

    private static func levenshtein(_ a: String, _ b: String) -> Int {
        let aChars = Array(a)
        let bChars = Array(b)
        if aChars.isEmpty { return bChars.count }
        if bChars.isEmpty { return aChars.count }
        var prev = Array(0...bChars.count)
        var curr = [Int](repeating: 0, count: bChars.count + 1)
        for i in 1...aChars.count {
            curr[0] = i
            for j in 1...bChars.count {
                let cost = aChars[i - 1] == bChars[j - 1] ? 0 : 1
                curr[j] = min(prev[j] + 1, curr[j - 1] + 1, prev[j - 1] + cost)
            }
            swap(&prev, &curr)
        }
        return prev[bChars.count]
    }

    static func helpText(for topic: CLIHelpTopic) -> String {
        switch topic {
        case .root:
            return """
            PHS V0.1 — Pragmatic Hash Synchronization (experimental symbolic system)

            USAGE:
              PHS [--gpu] <command> [arguments]
              PHS [--gpu] research <experiment> [arguments]

            CORE COMMANDS:
              chat                  Start interactive structural chat session
              batch <file>          Replay interactive chat commands from a file
              test                  Run V0.1 core and extended test suites
              bench                 Run CPU/GPU benchmark suite
              safety-checks         Run public-source safety verification checks

            COMMAND GROUPS:
              research              Run research experiments and reproduction suites
                                    (see 'PHS research --help')

            GLOBAL OPTIONS:
              --gpu                 Use optional MLX GPU backend (macOS MLX build only)
              -h, --help            Show help information

            COMPATIBILITY:
              Legacy --<flag> invocations (e.g. '--chat', '--cd-batch <file>', '--structural')
              remain supported for existing scripts and reproduction workflows.
            """

        case .research:
            return """
            PHS V0.1 — Research Experiments & Reproduction Suites

            USAGE:
              PHS [--gpu] research <experiment> [arguments]

            CONVERSATIONAL & CONTEXTUAL:
              chat-experiment                       Run CHAT-01..17 conversational suite
              cl-experiment                         Run CL01..12 structural learning suite
              cl-answer-bench                       Run conversational structural answer sync benchmark
              cc-experiment                         Run CC01..14 continuous conversation suite
              cd-experiment                         Run CD01..15 contextual development suite
              context-trace                         Run contextual failure trace
              context-sequence                      Run four-stage contextual sequence experiment
              dynamic-candidate                     Run dynamic candidate experiment

            EVOLUTION & VERIFICATION:
              adaptive-experiment                   Run adaptive development suite
              nv-experiment                         Run NV01..15 independent verification suite
              ir-experiment                         Run IR01..12 intrinsic relationship suite
              graph-experiment                      Run PHS-G graph evolution suite
              relational-experiment                 Run Phi-R relational evolution suite
              constraint-experiment                 Run Phi-C constraint evolution suite
              open-experiment                       Run open-ended anonymous-episode suite

            STRUCTURAL, MEMORY & BENCHMARK SUITES:
              structural                            Run structural reuse experiment (supports --gpu)
              adaptive                              Run adaptive task experiment
              sustained                             Run sustained growth experiment
              policy                                Run backend policy experiment
              integrated                            Run integrated functional experiment (supports --gpu)
              fundamental                           Run fundamental experiments (supports --gpu)
              memory-checks                         Run structural memory integrity checks
              memory-case <mode> <condition> <count> Run a specific structural memory case
              validation-audit                      Run validation isolation probe
              storage                               Run storage analysis
              cycles                                Run post-convergence cycle experiment
              intrinsic                             Run intrinsic experiments
              restart-test                          Run independent restart experiment

            RESTART REPRODUCTION:
              open-restart-read <path>              Read an open-ended PHSX snapshot
              open-restart-continue <in> <expected> Continue an open-ended PHSX snapshot
              graph-restart-continue <in> <expected> Continue a PHS-G snapshot

            GLOBAL OPTIONS:
              --gpu                                 Use optional MLX GPU backend
              -h, --help                            Show this help message

            Note: All research commands also remain available via legacy '--<name>' flags.
            """

        case .internalHelpers:
            return """
            PHS V0.1 — Internal Subprocess Helpers (for automated restart harnesses)

            USAGE:
              PHS internal <helper> [arguments]

            HELPERS:
              adaptive-restore-continue <input> <output>
              nv-restore-continue <input> <output>
              ir-restore-continue <input> <output>
              chat-restore-continue <input> <output> <oldPacked>
              cl-restore-continue <input> <output>
              cc-restore-continue <input> <output>
              cd-resume <input> <output>
              constraint-restore-continue <input> <output>
              relational-restart-continue <input> <output>
              context-restart-write <path>
              context-restart-read <path>
              memory-restart-write <path>
              memory-restart-read <path>
              restart-writer <path>
              restart-reader <path>
              functional-restart-writer <path>
              functional-restart-reader <path>
            """

        case .core(let name):
            switch name {
            case "chat":
                return """
                USAGE:
                  PHS chat
                  PHS --chat

                Start an interactive structural chat session. Use '/help' inside chat for
                in-session commands.
                """
            case "batch":
                return """
                USAGE:
                  PHS batch <file>
                  PHS --cd-batch <file>

                Replay interactive structural chat commands line by line from <file>.
                """
            case "test":
                return """
                USAGE:
                  PHS [--gpu] test

                Run the V0.1 core and extended test suites on the selected compute backend.
                """
            case "bench":
                return """
                USAGE:
                  PHS [--gpu] bench
                  PHS [--gpu] --bench

                Run the V0.1 CPU or optional MLX GPU benchmark suite.
                """
            case "safety-checks":
                return """
                USAGE:
                  PHS safety-checks
                  PHS --safety-checks

                Run the public-source safety verification suite. Exits 0 if all checks pass,
                or 1 if any check fails.
                """
            default:
                return helpText(for: .root)
            }
        }
    }
}
