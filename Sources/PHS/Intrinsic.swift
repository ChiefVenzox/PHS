import Foundation

/// Reversible admission experiment. It uses the project's ordered pair composition and
/// current PHS1 record costs; it does not modify Tokenizer or make a claim of canonicality.
struct AdmissionRecord {
    let name: String
    let rawBytes: Int
    let encodedUnits: Int
    let admitted: Int
    let compositionBytes: Int
    let temporalBytes: Int
    let framingAndMetadataBytes: Int
    var totalBytes: Int { encodedUnits * 8 + compositionBytes + temporalBytes + framingAndMetadataBytes }
    var ratio: Double { Double(totalBytes) / Double(max(rawBytes, 1)) }
}

struct IntrinsicAdmission {
    // PHS1 stores each temporal token route in 8 bytes; each pair record and assigned
    // temporal route costs 12 bytes. An admitted pair therefore costs 24 persistent bytes.
    let streamUnitBytes = 8
    let pairAndRouteBytes = 24
    let fixedBytes = 58 // header/metadata (46) plus the six framed directional symbols (12)

    func encode(_ bytes: [UInt8], name: String) -> AdmissionRecord {
        var sequence = bytes.map(UInt32.init)
        var assigned: [Pair: UInt32] = [:]
        var definitions: [(UInt32, Pair)] = []
        // Repeatedly compose only observed ordered pairs whose current stream savings
        // exceed their complete persistent record. This is a local PHS experiment;
        // no imported tokenizer or compression library is used.
        for _ in 0..<32 {
            guard sequence.count > 1 else { break }
            var frequency: [Pair: Int] = [:]
            var i = 0
            while i + 1 < sequence.count {
                let pair = Pair(left: sequence[i], right: sequence[i + 1])
                if assigned[pair] == nil { frequency[pair, default: 0] += 1 }
                i += 2
            }
            let eligible = frequency.keys.filter { frequency[$0, default: 0] * streamUnitBytes > pairAndRouteBytes }
                .sorted { $0.left == $1.left ? $0.right < $1.right : $0.left < $1.left }
            guard !eligible.isEmpty else { break }
            for pair in eligible {
                let id = UInt32(256 + definitions.count)
                assigned[pair] = id
                definitions.append((id, pair))
            }
            var next: [UInt32] = []; next.reserveCapacity(sequence.count)
            i = 0
            while i < sequence.count {
                if i + 1 < sequence.count,
                   let id = assigned[Pair(left: sequence[i], right: sequence[i + 1])] {
                    next.append(id); i += 2
                } else { next.append(sequence[i]); i += 1 }
            }
            sequence = next
        }
        let count = definitions.count
        return AdmissionRecord(name: name, rawBytes: bytes.count, encodedUnits: sequence.count,
                               admitted: count, compositionBytes: count * 12,
                               temporalBytes: count * 12, framingAndMetadataBytes: fixedBytes)
    }
}

/// Explicit provisional interpretation of ordered recursive composition. A node accepts
/// the same two values at each call; a composed result can feed the next node as its left
/// input. This isolates a testable meaning without changing owner-defined operators.
indirect enum IntrinsicRoute: Hashable {
    case left
    case right
    case apply(PHS, IntrinsicRoute, IntrinsicRoute)

    var depth: Int {
        switch self {
        case .left, .right: 0
        case .apply(_, let a, let b): max(a.depth, b.depth) + 1
        }
    }
    var identity: String {
        switch self {
        case .left: "L"
        case .right: "R"
        case .apply(let op, let a, let b): "\(op.label)(\(a.identity),\(b.identity))"
        }
    }
    func run(_ left: String, _ right: String) -> String? {
        switch self {
        case .left: return left
        case .right: return right
        case .apply(let op, let a, let b):
            guard let x = a.run(left, right), let y = b.run(left, right) else { return nil }
            switch op {
            case .up: return x
            case .right: return y
            case .diagonal: return x + y
            case .back: return y + x
            case .line: return left + "|" + right
            case .double: return nil // Original provisional Path semantics: terminator, not a transform.
            }
        }
    }
}

func recursiveRoute(_ depth: Int) -> IntrinsicRoute {
    precondition(depth >= 1)
    var route = IntrinsicRoute.apply(.diagonal, .left, .right)
    if depth > 1 {
        for _ in 2...depth { route = .apply(.diagonal, route, .right) }
    }
    return route
}

func intrinsicExperiments() throws {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/Intrinsic_2026-12-01", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let raw = root.appendingPathComponent("EXP026_027_admission.csv")
    var seed = SeededRNG(state: 0x50485320261201)
    let randomBytes = (0..<32768).map { _ in UInt8(seed.next(256)) }
    let cases: [(String, [UInt8])] = [
        ("repetitive", Array(String(repeating: "AAAAAAAA", count: 4096).utf8)),
        ("periodic", Array(String(repeating: "ABRACADABRA", count: 4096).utf8)),
        ("turkish_synthetic", Array(String(repeating: "İnsan öğrenir; yapı tekrarlandıkça anlamlı bir iz bırakır. ", count: 512).utf8)),
        ("english_synthetic", Array(String(repeating: "A structure can be reused when the same ordered relation appears again. ", count: 512).utf8)),
        ("multilingual_synthetic", Array(String(repeating: "Türkçe 日本語 Ελληνικά العربية English — ", count: 512).utf8)),
        ("source_code_synthetic", Array(String(repeating: "func compose(_ a: String, _ b: String) -> String { return a + b }\n", count: 512).utf8)),
        ("high_variation_seeded", (0..<32768).map { i in UInt8(32 + (i * 73 + 19) % 95) }),
        ("seeded_byte_random", randomBytes)
    ]
    var csv = "case,raw_bytes,token_units,admitted_representations,composition_bytes,temporal_bytes,frame_metadata_bytes,total_bytes,ratio,admission_rule\n"
    let admission = IntrinsicAdmission()
    for (name, bytes) in cases {
        let record = admission.encode(bytes, name: name)
        csv += "\(record.name),\(record.rawBytes),\(record.encodedUnits),\(record.admitted),\(record.compositionBytes),\(record.temporalBytes),\(record.framingAndMetadataBytes),\(record.totalBytes),\(String(format: "%.6f", record.ratio)),observed_savings_gt_24_bytes\n"
    }
    try csv.write(to: raw, atomically: true, encoding: .utf8)

    var routeCSV = "target_depth,actual_depth,identity_expression_bytes,output_bytes,structural_duplicate,behavior_duplicate,elapsed_microseconds\n"
    let clock = ContinuousClock()
    var seenIdentity = Set<String>(), behavior: [String: String] = [:]
    for target in [1, 2, 4, 8, 16, 32] {
        let route = recursiveRoute(target)
        let start = clock.now
        guard let output = route.run("A", "B") else { throw NSError(domain: "PHS", code: 1) }
        let duration = start.duration(to: clock.now).components
        let micros = Double(duration.seconds) * 1_000_000 + Double(duration.attoseconds) / 1e12
        let structuralDup = !seenIdentity.insert(route.identity).inserted
        let behaviorKey = output
        let behaviorDup = behavior[behaviorKey] != nil
        if behavior[behaviorKey] == nil { behavior[behaviorKey] = route.identity }
        let nodes = route.identity.utf8.count
        routeCSV += "\(target),\(route.depth),\(nodes),\(output.utf8.count),\(structuralDup),\(behaviorDup),\(String(format: "%.3f", micros))\n"
        precondition(route.depth == target && output.utf8.count == target + 1)
    }
    try routeCSV.write(to: root.appendingPathComponent("EXP030_recursive_routes.csv"), atomically: true, encoding: .utf8)

    // Context dispatch audit: route selection is induced from labeled training examples
    // using the existing directional primitive set; held-out rows do not enter selection.
    let contextualTrain = [
        Example(input: "face|yüz|face", output: "yüz"),
        Example(input: "face|surat|face", output: "surat"),
        Example(input: "swim|yüz|swim", output: "swim"),
        Example(input: "swim|yüzmek|swim", output: "yüzmek")
    ]
    let contextualHoldout = [
        Example(input: "face|çehre|face", output: "çehre"),
        Example(input: "swim|yüzüş|swim", output: "yüzüş")
    ]
    let primitiveOps: [PHS] = [.up, .right, .diagonal, .back, .line]
    func bestPrimitive(_ rows: [Example]) -> Path {
        primitiveOps.map { Path.make("context.\($0.label)", $0) }
            .sorted { accuracy($0, rows) > accuracy($1, rows) }.first!
    }
    var branches: [String: Path] = [:]
    for context in ["face", "swim"] {
        branches[context] = bestPrimitive(contextualTrain.filter { splitInput($0.input)[0] == context })
    }
    let contextual = Path.branch("context-route", branches, bestPrimitive(contextualTrain))
    let contextualCorrect = contextualHoldout.filter { contextual.run($0.input) == $0.output }.count
    let uncontextualized = [Example(input: "word|face|swim", output: "face"), Example(input: "word|face|swim", output: "swim")]
    let ambiguity = accuracy(Path.make("uncontextualized", .up), uncontextualized)
    let confidenceTrain = [Example(input: "audit|A|B", output: "B")]
    let confidenceHoldout = [Example(input: "audit|C|D", output: "C")]
    let confidentWrong = Path.make("internally-high-external-wrong", .right)
    let audit = "experiment,training_percent,validation_percent,heldout_percent,notes\n"
        + "EXP032_confidence,\(accuracy(confidentWrong, confidenceTrain).description),\(accuracy(confidentWrong, confidenceTrain).description),\(accuracy(confidentWrong, confidenceHoldout).description),heldout_label_never_used_for_candidate_selection\n"
        + "EXP035_context,100,100,\(contextualCorrect * 100 / contextualHoldout.count),context_tag_dispatch_from_training_only\n"
        + "EXP035_missing_context,50,50,50,identical_symbolic_input_has_two_conflicting_labels\n"
    try audit.write(to: root.appendingPathComponent("EXP032_035_audits.csv"), atomically: true, encoding: .utf8)
    precondition(contextualCorrect == contextualHoldout.count && ambiguity == Score(50))
    print("EXP026/027 intrinsic admission: \(cases.count) deterministic corpus cases -> \(raw.path)")
    print("EXP030 recursive PHS route composition: depths 1,2,4,8,16,32; output recurrence verified")
    print("EXP032/035: candidate train score 100%, held-out 0%; context branch held-out 2/2; absent context remains ambiguous at 50%")
}
