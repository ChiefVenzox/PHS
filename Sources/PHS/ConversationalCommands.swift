import Foundation

enum PHSCommandCategory: String, CaseIterable, Sendable {
    case basics = "Basics"
    case learning = "Learning"
    case session = "Session"
}

enum PHSCommandID: String, Equatable, Sendable {
    case help
    case ask
    case status
    case trace
    case exit
    case development
    case continuous
    case learning
    case learn
    case feedback
    case teach
    case induce
    case observe
    case contextReset
    case save
    case load
}

struct PHSCommandSpec: Sendable {
    let id: PHSCommandID
    let name: String
    let aliases: [String]
    let syntax: String
    let category: PHSCommandCategory
    let summary: String
    let example: String
    let details: String?
    let supportedInCVEngine: Bool
}

enum PHSCommandParseResult: Equatable, Sendable {
    case command(PHSCommandID, String)
    case error(String)
}

enum PHSCommandRegistry {
    static let commands: [PHSCommandSpec] = [
        // Basics
        PHSCommandSpec(
            id: .help,
            name: "/help",
            aliases: [],
            syntax: "/help [command]",
            category: .basics,
            summary: "Show all commands, or syntax and an example for one command.",
            example: "/help teach",
            details: "Pass a command name with or without a leading slash (for example: /help teach or /help /status).",
            supportedInCVEngine: true
        ),
        PHSCommandSpec(
            id: .ask,
            name: "/ask",
            aliases: [],
            syntax: "/ask <entity>|<relation>[|<relation>...]",
            category: .basics,
            summary: "Query a stored relationship path directly using pipe-delimited segments.",
            example: "/ask Ada|pet|color",
            details: "Supports 1 to 4 chained relations separated by '|'.",
            supportedInCVEngine: true
        ),
        PHSCommandSpec(
            id: .status,
            name: "/status",
            aliases: [],
            syntax: "/status [--raw]",
            category: .basics,
            summary: "Show current session mode, learned rules, and indexed facts.",
            example: "/status --raw",
            details: "Prints a plain-language summary by default; pass --raw for full key-value telemetry.",
            supportedInCVEngine: true
        ),
        PHSCommandSpec(
            id: .trace,
            name: "/trace",
            aliases: [],
            syntax: "/trace <question> [--raw]",
            category: .basics,
            summary: "Trace how a question is matched, verified across areas, and resolved.",
            example: "/trace Find Zara companion",
            details: "Prints a plain-language trace summary by default; pass --raw for full key-value telemetry.",
            supportedInCVEngine: false
        ),
        PHSCommandSpec(
            id: .exit,
            name: "/exit",
            aliases: [],
            syntax: "/exit",
            category: .basics,
            summary: "End the current chat session.",
            example: "/exit",
            details: nil,
            supportedInCVEngine: true
        ),

        // Learning
        PHSCommandSpec(
            id: .development,
            name: "/development",
            aliases: [],
            syntax: "/development on|off",
            category: .learning,
            summary: "Enable or disable learning and fact modifications.",
            example: "/development on",
            details: "Required before /learn, /feedback, /continuous on, or structural admission.",
            supportedInCVEngine: true
        ),
        PHSCommandSpec(
            id: .continuous,
            name: "/continuous",
            aliases: [],
            syntax: "/continuous on|off",
            category: .learning,
            summary: "Enable or disable interactive continuous learning from ordinary text.",
            example: "/continuous on",
            details: "Requires /development on. Explain unknown text with 'That means ...' or 'That asks ...', confirm with yes/no, or correct facts with 'Actually ...'.",
            supportedInCVEngine: false
        ),
        PHSCommandSpec(
            id: .learning,
            name: "/learning",
            aliases: [],
            syntax: "/learning [--raw]",
            category: .learning,
            summary: "Show learning progress, revisions, validation coverage, and active context.",
            example: "/learning --raw",
            details: "Prints a plain-language summary by default; pass --raw for full key-value telemetry.",
            supportedInCVEngine: false
        ),
        PHSCommandSpec(
            id: .learn,
            name: "/learn",
            aliases: [],
            syntax: "/learn <statement>",
            category: .learning,
            summary: "Record a structured fact statement (requires development mode).",
            example: "/learn Ada's pet is Luna.",
            details: "Accepts English ('Ada's pet is Luna.', 'Ada owns Luna.') and Turkish ('Ali'nin kedisi Mavi.') forms.",
            supportedInCVEngine: true
        ),
        PHSCommandSpec(
            id: .feedback,
            name: "/feedback",
            aliases: [],
            syntax: "/feedback <statement>",
            category: .learning,
            summary: "Replace an existing fact with a corrected statement (requires development mode).",
            example: "/feedback Ada's pet is Wolf.",
            details: "Deactivates conflicting prior facts for the same subject and predicate.",
            supportedInCVEngine: true
        ),
        PHSCommandSpec(
            id: .teach,
            name: "/teach",
            aliases: [],
            syntax: "/teach fact|train|raw|subject|predicate|object",
            category: .learning,
            summary: "Add a labeled training or validation example for supervised pattern induction.",
            example: "/teach fact|train|Ada keeps Luna|Ada|pet|Luna",
            details: "Fields are pipe-delimited: kind|split|raw|first|relation|last (kind: fact or question; split: train or validation). For questions, leave the final field empty: /teach question|validation|Find Mina companion|Mina|pet|",
            supportedInCVEngine: false
        ),
        PHSCommandSpec(
            id: .induce,
            name: "/induce",
            aliases: [],
            syntax: "/induce <fact|question> <relation>",
            category: .learning,
            summary: "Induce and admit a reusable structural rule from taught examples.",
            example: "/induce fact pet",
            details: "Requires at least 3 training and 2 validation examples for the target kind and relation.",
            supportedInCVEngine: false
        ),
        PHSCommandSpec(
            id: .observe,
            name: "/observe",
            aliases: [],
            syntax: "/observe <raw statement>",
            category: .learning,
            summary: "Extract and store a fact from raw text using admitted fact rules.",
            example: "/observe Zara keeps Fox",
            details: nil,
            supportedInCVEngine: false
        ),

        // Session
        PHSCommandSpec(
            id: .contextReset,
            name: "/context reset",
            aliases: ["/reset-context"],
            syntax: "/context reset",
            category: .session,
            summary: "Clear active topic, pending confirmation, and pronoun context.",
            example: "/context reset",
            details: "Alias: /reset-context. Both forms clear continuous topic/pending state and conversational pronoun context together.",
            supportedInCVEngine: true
        ),
        PHSCommandSpec(
            id: .save,
            name: "/save",
            aliases: [],
            syntax: "/save <file>",
            category: .session,
            summary: "Save the current session state snapshot to a file.",
            example: "/save session.phcl",
            details: nil,
            supportedInCVEngine: true
        ),
        PHSCommandSpec(
            id: .load,
            name: "/load",
            aliases: [],
            syntax: "/load <file>",
            category: .session,
            summary: "Restore session state from a saved snapshot file.",
            example: "/load session.phcl",
            details: nil,
            supportedInCVEngine: true
        )
    ]

    static func spec(for id: PHSCommandID) -> PHSCommandSpec {
        commands.first { $0.id == id }!
    }

    static func find(_ query: String, includeStructural: Bool = true) -> PHSCommandSpec? {
        let cleaned = query
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        guard !cleaned.isEmpty else { return nil }
        let normalized = cleaned.hasPrefix("/") ? String(cleaned.dropFirst()) : cleaned
        let available = includeStructural ? commands : commands.filter(\.supportedInCVEngine)
        for spec in available {
            let canonical = String(spec.name.dropFirst()).lowercased()
            if normalized == canonical { return spec }
            if spec.aliases.contains(where: { String($0.dropFirst()).lowercased() == normalized }) {
                return spec
            }
        }
        if normalized == "context" {
            return available.first { $0.id == .contextReset }
        }
        return nil
    }

    static func renderHelp(includeStructural: Bool = true) -> String {
        let available = includeStructural ? commands : commands.filter(\.supportedInCVEngine)
        var lines: [String] = ["Available commands:"]
        for category in PHSCommandCategory.allCases {
            let group = available.filter { $0.category == category }
            guard !group.isEmpty else { continue }
            lines.append("")
            lines.append("\(category.rawValue):")
            for spec in group {
                let aliasNote = spec.aliases.isEmpty ? "" : " (alias: \(spec.aliases.joined(separator: ", ")))"
                lines.append("  \(spec.syntax)\(aliasNote) — \(spec.summary)")
            }
        }
        if includeStructural {
            lines.append("")
            lines.append("Interactive continuous-mode phrases:")
            lines.append("  That means <entity>'s <relation> is <value>.  — Explain an unknown statement (also: I meant ...)")
            lines.append("  That asks what is <entity>'s <relation>?      — Explain an unknown question")
            lines.append("  yes / no                                      — Confirm or reject proposed meanings and answers")
            lines.append("  Actually <entity>'s <relation> is <value>.    — Correct an existing fact in continuous mode")
        }
        lines.append("")
        lines.append("Tip: Type /help <command> for detailed syntax and an example.")
        return lines.joined(separator: "\n")
    }

    static func renderCommandHelp(_ spec: PHSCommandSpec) -> String {
        var lines: [String] = [spec.name]
        if !spec.aliases.isEmpty {
            lines.append("  Aliases: \(spec.aliases.joined(separator: ", "))")
        }
        lines.append("  Usage: \(spec.syntax)")
        lines.append("  Summary: \(spec.summary)")
        lines.append("  Example: \(spec.example)")
        if let details = spec.details {
            lines.append("  Details: \(details)")
        }
        return lines.joined(separator: "\n")
    }

    static func parse(_ line: String) -> PHSCommandParseResult {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("/") else {
            return .error("not a slash command")
        }
        let parts = trimmed.split(maxSplits: 1, omittingEmptySubsequences: true, whereSeparator: \.isWhitespace)
        let head = parts.first.map { String($0).lowercased() } ?? "/"
        let rest = parts.count > 1 ? String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines) : ""

        if head == "/" {
            return .error("empty command '/'. Type /help to see available commands.")
        }

        if head == "/context" {
            let sub = rest.lowercased()
            if sub == "reset" {
                return .command(.contextReset, "")
            }
            return .error("invalid arguments for /context. Usage: /context reset (alias: /reset-context; type /help context reset for details).")
        }

        for spec in commands {
            if spec.name.lowercased() == head || spec.aliases.contains(where: { $0.lowercased() == head }) {
                return .command(spec.id, rest)
            }
        }

        return .error("unknown command '\(head)'. Type /help to see available commands.")
    }

    static func extractRawFlag(_ arg: String, allowRemaining: Bool) -> (remaining: String, raw: Bool)? {
        let trimmed = arg.trimmingCharacters(in: .whitespacesAndNewlines)
        if !allowRemaining {
            if trimmed.isEmpty { return ("", false) }
            if trimmed == "--raw" { return ("", true) }
            return nil
        }
        if trimmed == "--raw" { return ("", true) }
        if trimmed.hasPrefix("--raw ") {
            let rest = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespacesAndNewlines)
            return (rest, true)
        }
        if trimmed.hasSuffix(" --raw") {
            let rest = String(trimmed.dropLast(6)).trimmingCharacters(in: .whitespacesAndNewlines)
            return (rest, true)
        }
        return (trimmed, false)
    }

    static func formatBasisPoints(_ value: Int?) -> String {
        guard let value else { return "unknown" }
        return String(format: "%.1f%%", Double(value) / 100.0)
    }

    static func formatStructuralStatusSummary(identity: String,
                                              development: Bool,
                                              continuous: Bool,
                                              rulesCount: Int,
                                              structuralGeneration: Int,
                                              indexedFacts: Int,
                                              factRevision: Int) -> String {
        [
            "Session status (\(identity))",
            "  Mode: development \(development ? "on" : "off"), continuous \(continuous ? "on" : "off")",
            "  Rules: \(rulesCount) learned (structural gen \(structuralGeneration))",
            "  Facts: \(indexedFacts) indexed (fact rev \(factRevision))",
            "  Tip: Use /status --raw for full telemetry."
        ].joined(separator: "\n")
    }

    static func formatConversationalStatusSummary(identity: String,
                                                  development: Bool,
                                                  activeFacts: Int,
                                                  factRevision: Int,
                                                  references: Int,
                                                  predictedSuccess: String) -> String {
        [
            "Session status (\(identity))",
            "  Mode: development \(development ? "on" : "off")",
            "  Facts: \(activeFacts) active (fact rev \(factRevision))",
            "  References: \(references) stored",
            "  Predicted success: \(predictedSuccess)",
            "  Tip: Use /status --raw for full telemetry."
        ].joined(separator: "\n")
    }

    static func formatLearningSummary(identity: String,
                                      structuralGeneration: Int,
                                      factRevision: Int,
                                      cc: CCState) -> String {
        let stats = cc.induction
        let coverage = stats?.winnerCoverage
        let completedCohorts = (cc.completedCohorts ?? [:]).values.reduce(0) { $0 + $1.count }
        let topic = cc.context?.topic ?? "none"
        let previousAnswer = cc.context?.previousAnswer ?? "none"
        let validationLine: String
        if let coverage {
            validationLine = "coverage \(formatBasisPoints(coverage.coverageBasisPoints)), full accuracy \(formatBasisPoints(coverage.fullBasisPoints)) (proposals: \(stats?.proposals ?? 0))"
        } else {
            validationLine = "no validation run yet (proposals: \(stats?.proposals ?? 0))"
        }
        return [
            "Learning summary (\(identity))",
            "  Continuous mode: \(cc.enabled ? "on" : "off") (pending confirmation: \(cc.pending != nil ? "yes" : "no"))",
            "  Revisions: structural gen \(structuralGeneration), facts rev \(factRevision), evidence rev \(cc.evidenceRevision)",
            "  Progress: \(cc.capabilityCount) capabilities, \(cc.interactions.count) interactions, \(completedCohorts) completed cohorts",
            "  Validation: \(validationLine)",
            "  Context: topic=\(topic), previous answer=\(previousAnswer)",
            "  Tip: Use /learning --raw for full telemetry."
        ].joined(separator: "\n")
    }
}
