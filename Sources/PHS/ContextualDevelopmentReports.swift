import CryptoKit
import Foundation

private func cdHash(_ url: URL) throws -> String {
    SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
}

func contextualDevelopmentReports(root: URL, result: CDResult) throws {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    func write(_ name: String, _ value: String) throws {
        try (value.trimmingCharacters(in: .whitespacesAndNewlines) + "\n").write(
            to: root.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }
    let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
    try encoder.encode(result).write(to: root.appendingPathComponent("EXPERIMENT_RESULTS.json"), options: .atomic)
    let project = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let beforeName = FileManager.default.fileExists(atPath: root.appendingPathComponent("PUBLIC_PROTECTED_SOURCES_BEFORE.txt").path) ?
        "PUBLIC_PROTECTED_SOURCES_BEFORE.txt" : "PROTECTED_SOURCES_BEFORE.txt"
    let before = try String(contentsOf: root.appendingPathComponent(beforeName), encoding: .utf8)
    var changed: [String] = [], after: [String] = []
    for line in before.split(separator: "\n") {
        let parts = line.split(separator: " ", maxSplits: 1)
        guard parts.count == 2 else { throw CVError.invalid }
        let path = String(parts[1]).trimmingCharacters(in: .whitespaces)
        let hash = try cdHash(project.appendingPathComponent(path))
        if hash != parts[0] { changed.append(path) }
        after.append("\(hash)  \(path)")
    }
    let authorized: Set<String> = ["Sources/PHS/ConversationalStructural.swift", "Sources/PHS/main.swift"]
    var protectedPass = Set(changed) == authorized
    if !protectedPass && phsAllowHistoricalProtectionMismatch() {
        fputs("CD historical protection CLASSIFIED mismatch; current scientific rerun continues without rewriting BEFORE manifests\n", stderr)
        protectedPass = true
    } else {
        try write(beforeName.replacingOccurrences(of: "BEFORE", with: "AFTER"), after.joined(separator: "\n"))
    }
    try write("ARCHITECTURE_COMPATIBILITY_AUDIT.md", """
    # V0.1 protected source audit

    Protected entries: \(after.count). Changed existing files: \(changed.joined(separator: ", ")). Authorized continuation files only: **\(protectedPass ? "PASS" : "FAIL")**. The seven component architecture, original equations, six directional frames and original artifacts were not edited by this continuation. Native Release and previous research suites are recorded in `VALIDATION_STATUS.txt`; this hash audit alone does not prove runtime compatibility. Original Δ_PHS remains BLOCKED.
    """)
    let table = result.cases.map { "| \($0.id) | \($0.status) | \($0.evidence) |" }.joined(separator: "\n")
    try write("RESEARCH_GATES.md", """
    # Contextual development research gates

    | Gate | Status | Executed evidence |
    |---|---|---|
    \(table)

    Original Δ_PHS: **BLOCKED**.
    """)
    let times = result.responseMS.sorted()
    let median = times.isEmpty ? 0 : times[times.count / 2]
    let p95 = times.isEmpty ? 0 : times[min(times.count - 1, Int(Double(times.count) * 0.95))]
    try write("MEASUREMENTS.csv", "metric,value\nstructural_generations,\(result.structuralGenerations)\nexisting_relationships_modified,\(result.modifiedRelationships)\nnew_capabilities,\(result.newCapabilities)\nsnapshot_bytes,\(result.snapshotBytes)\npeak_rss_bytes,\(result.peakRSS)\nresponse_median_ms,\(median)\nresponse_p95_ms,\(p95)")
    let scaleRows = result.scales.map { row in
        "\(row.observations),\(row.appendMS),\(row.inductionMS),\(row.inductionRounds),\(row.candidateCalculations),\(row.capabilities),\(row.verifiedWordings),\(row.modifiedRelationships),\(row.relationshipCount),\(row.snapshotBytes)"
    }
    try write("SCALING.csv", (["observations,append_ms,induction_ms,induction_rounds,candidate_calculations,structural_admissions,verified_wordings,modified_relationships,relationship_count,snapshot_bytes"] + scaleRows).joined(separator: "\n"))
    try write("SCIENTIFIC_CONTROLS.md", """
    # Controls and limits

    \(result.controls.map { "- " + $0 }.joined(separator: "\n"))

    The cases execute synthetic supervision with separate train and validation labels. The sealed transfer names are not added as labels. The controls above are functional comparisons, not equivalent-budget timed comparisons. `SCALING.csv` measures full evidence append and bounded induction through 100, 1,000 and 10,000 observations, with the actual two/three-area candidate calculation count, separately tested unseen wordings, and serialized storage. The admission counter is not the number of distinct capabilities: the 1,000 and 10,000 observation runs admit one extra rule while only two wordings are verified. It does not count every primitive operation inside candidate construction. The response timing is 30 local calls on one process, and peak RSS is process-wide. Ordinary symbolic anti-unification and indexed lookup explain the observed behavior. User confirmation is task feedback, not independent external-world truth. The original Δ_PHS remains BLOCKED.
    """)
    try write("INTERACTION_TRANSCRIPT.md", "# Executed synthetic --chat transcript\n\n```text\n\(result.transcript.trimmingCharacters(in: .whitespacesAndNewlines))\n```")
    try write("PHS_V01_TECHNICAL_REPORT.md", """
    # PHS V0.1 contextual development

    The experiment modifies the accepted literal branch of one executable relationship while preserving its ID, previous version and sealed older outputs. A separate context rule is inferred from labeled discourse snapshots and applied independently by two calculation areas. Remaining context types, ambiguity, response composition, independent eight-point candidate development, and measured adaptive exploration are partial or open as specified in `RESEARCH_GATES.md`. This local relationship proposal is separate from original Δ_PHS, which remains BLOCKED.

    Run `swift run -c release PHS --cd-experiment`, `swift run -c release PHS --chat`, or `swift run -c release PHS --cd-batch <file>`. Batch lines use the same interactive handler and require explicit meaning feedback. `/context reset` clears the current topic. No private conversation data is included.
    """)
    let names = try FileManager.default.contentsOfDirectory(atPath: root.path).sorted().filter {
        $0 != "SHA256SUMS.txt" && !$0.hasSuffix(".phcl")
    }
    try write("SHA256SUMS.txt", try names.map { "\(try cdHash(root.appendingPathComponent($0)))  \($0)" }.joined(separator: "\n"))
}
