import CryptoKit
import Foundation

private struct SafetyRow {
    let id: String
    let status: String
    let detail: String
}

func safetyChecks() async -> String {
    var rows: [SafetyRow] = []
    func record(_ id: String, _ pass: Bool, _ detail: String) {
        rows.append(SafetyRow(id: id, status: pass ? "PASS" : "FAIL", detail: detail))
        print("\(id) \(pass ? "PASS" : "FAIL"): \(detail)")
    }

    let invalidWins = selectIfAvailable(["bad": Score(101), "ok": Score(100)])
    if case .selected(let winner, let near) = invalidWins {
        record("SA-003", winner == "ok" && !near.contains("bad"),
               "invalid 101 excluded; winner=\(winner) near=\(near)")
    } else {
        record("SA-003", false, "selector abstained after excluding the only valid score")
    }

    var decodeRejected = false
    do { _ = try JSONDecoder().decode(Score.self, from: Data("{\"n\":1,\"d\":0}".utf8)) }
    catch { decodeRejected = true }
    var noncanonicalRejected = false
    do { _ = try JSONDecoder().decode(Score.self, from: Data("{\"n\":2,\"d\":4}".utf8)) }
    catch { noncanonicalRejected = true }
    let largeA = Score(Int64.max / 4, Int64.max / 2)
    let largeB = Score(Int64.max / 4 - 1, Int64.max / 2)
    let largeSelection = selectIfAvailable(["a": largeA, "b": largeB])
    let largeOK: Bool
    if case .selected = largeSelection { largeOK = true } else { largeOK = false }
    record("SA-004", decodeRejected && noncanonicalRejected && largeOK &&
           Score(90).withinLearningTolerance(of: Score(98)) &&
           !Score(89).withinLearningTolerance(of: Score(98)) &&
           Score(1, Int64.max).checkedSubtract(Score(1, Int64.max - 1)) == nil,
           "canonical decode, inclusive eight-point boundary, and large-denominator eligibility")

    var tokenizer = Tokenizer()
    let beforePairs = tokenizer.compositionRecords.count
    let forged = tokenizer.pairChecked(256, 65)
    record("SA-005", forged == nil && tokenizer.compositionRecords.count == beforePairs &&
           tokenizer.decodeChecked([256]) == nil && tokenizer.timestampChecked(256) == nil,
           "unknown child, decode and timestamp rejected without mutation")

    // Bound Tokenizer DAG expanded lengths and output budgets (self-doubling chain & budget caps).
    func makeSelfDoublingCompositions(count: Int) -> [CompositionRecord] {
        (0..<count).map { i in
            let id = UInt32(256 + i)
            let child: UInt32 = i == 0 ? 65 : UInt32(256 + i - 1)
            return CompositionRecord(id: id, left: child, right: child)
        }
    }
    func makeCraftedPHS1(rawLength: UInt64, definitions: [CompositionRecord],
                         routes: [(id: UInt32, time: UInt64)], tokens: [UInt64]) -> Data {
        var data = Data([0x50, 0x48, 0x53, 0x31])
        appendBigEndian(UInt16(1), to: &data)
        appendBigEndian(UInt16(0), to: &data)
        appendBigEndian(rawLength, to: &data)
        appendBigEndian(rawLength, to: &data)
        appendBigEndian(UInt64(tokens.count), to: &data)
        appendBigEndian(UInt32(definitions.count), to: &data)
        appendBigEndian(UInt32(routes.count), to: &data)
        appendBigEndian(UInt16(PHS.allCases.count), to: &data)
        appendBigEndian(UInt32(0), to: &data)
        for def in definitions {
            appendBigEndian(def.id, to: &data)
            appendBigEndian(def.left, to: &data)
            appendBigEndian(def.right, to: &data)
        }
        for route in routes {
            appendBigEndian(route.id, to: &data)
            appendBigEndian(route.time, to: &data)
        }
        for symbol in PHS.allCases.map(\.frame) {
            data.append(contentsOf: [symbol.length, symbol.bits])
        }
        for packed in tokens {
            appendBigEndian(packed, to: &data)
        }
        return data
    }
    let bombCompositions = makeSelfDoublingCompositions(count: 30)
    let bombArchive = makeCraftedPHS1(
        rawLength: 1,
        definitions: bombCompositions,
        routes: [(id: 285, time: 1)],
        tokens: [(UInt64(1) << 32) | UInt64(285)]
    )
    var phs1BombRejected = false
    do { _ = try Tokenizer.restorePHSRecord(bombArchive) }
    catch PHSArchiveError.malformed { phs1BombRejected = true }
    catch { }

    let bombArchiveLargeRaw = makeCraftedPHS1(
        rawLength: UInt64(1) << 30,
        definitions: bombCompositions,
        routes: [(id: 285, time: 1)],
        tokens: [(UInt64(1) << 32) | UInt64(285)]
    )
    var phs1BombLargeRawRejected = false
    do { _ = try Tokenizer.restorePHSRecord(bombArchiveLargeRaw) }
    catch PHSArchiveError.malformed { phs1BombLargeRawRejected = true }
    catch { }

    let oversizedRawArchive = makeCraftedPHS1(
        rawLength: UInt64(Tokenizer.maxDecodedBytes) + 1,
        definitions: [],
        routes: [],
        tokens: []
    )
    var rawBudgetRejected = false
    do { _ = try Tokenizer.restorePHSRecord(oversizedRawArchive) }
    catch PHSArchiveError.malformed { rawBudgetRejected = true }
    catch { }

    let underDeclaredArchive = makeCraftedPHS1(
        rawLength: 1,
        definitions: [CompositionRecord(id: 256, left: 65, right: 65)],
        routes: [(id: 256, time: 1)],
        tokens: [(UInt64(1) << 32) | UInt64(256)]
    )
    var underDeclaredRejected = false
    do { _ = try Tokenizer.restorePHSRecord(underDeclaredArchive) }
    catch PHSArchiveError.malformed { underDeclaredRejected = true }
    catch { }

    record("SA-021", phs1BombRejected && phs1BombLargeRawRejected && rawBudgetRejected && underDeclaredRejected,
           "PHS1 self-doubling DAG, oversized rawLength, and under-declared budget rejected as malformed")

    let bombState = TokenizerPersistentState(
        compositions: bombCompositions,
        temporalRoutes: [TemporalRecord(id: 285, time: 1)],
        clock: 1
    )
    var snapshotBombRejected = false
    do { _ = try Tokenizer(restoring: bombState) }
    catch EnginePersistenceError.invalidState { snapshotBombRejected = true }
    catch { }

    let overflowState = TokenizerPersistentState(
        compositions: makeSelfDoublingCompositions(count: 64),
        temporalRoutes: [],
        clock: 0
    )
    var snapshotOverflowRejected = false
    do { _ = try Tokenizer(restoring: overflowState) }
    catch EnginePersistenceError.invalidState { snapshotOverflowRejected = true }
    catch { }

    record("SA-022", snapshotBombRejected && snapshotOverflowRejected,
           "TokenizerPersistentState self-doubling and 64-bit overflow DAGs rejected as invalidState")

    var budgetTok = Tokenizer()
    let p2 = budgetTok.pair(65, 65)
    let p4 = budgetTok.pair(p2, p2)
    let p8 = budgetTok.pair(p4, p4)
    let expandExact = budgetTok.expandChecked(p8, maxBytes: 8) == Array(repeating: UInt8(65), count: 8)
    let expandExceeded = budgetTok.expandChecked(p8, maxBytes: 7) == nil
    let expandZero = budgetTok.expandChecked(65, maxBytes: 0) == nil
    let decodeExact = budgetTok.decodeChecked([p8, p8], maxBytes: 16) == String(repeating: "A", count: 16)
    let decodeExceeded = budgetTok.decodeChecked([p8, p8], maxBytes: 15) == nil
    record("SA-023", expandExact && expandExceeded && expandZero && decodeExact && decodeExceeded,
           "expandChecked and decodeChecked enforce exact and exceeded byte budgets")

    let examples = (0..<8).map { Example(input: "a|b|\($0)", output: "a") }
    let engine = Engine(Evidence(train: examples, check: examples, third: examples))
    let fill = (0..<992).map { Example(input: "a|b|\($0 % 8)", output: "a") }
    let filled = await engine.observe(Evidence(train: fill, check: fill, third: fill))
    let beforeOverflow = try! await engine.snapshotData()
    let extra = (0..<2).map { Example(input: "a|b|\($0)", output: "a") }
    let overflow = await engine.observe(Evidence(train: extra, check: extra, third: extra))
    let afterOverflow = try! await engine.snapshotData()
    record("SA-013", filled && !overflow && beforeOverflow == afterOverflow,
           "capacity overflow rejected without snapshot mutation")

    let shapeEngine = Engine(Evidence(train: examples, check: examples, third: examples))
    let beforeShape = try! await shapeEngine.snapshotData()
    let shapeAnswer = await shapeEngine.answer("unsupported free text", learnTokens: true)
    let afterShape = try! await shapeEngine.snapshotData()
    record("SA-017", shapeAnswer.resolution == .invalidInputShape && beforeShape == afterShape,
           "invalid answer shape leaves tokenizer snapshot unchanged")

    var arena = CVArena()
    let first = try! arena.store(CVResult(domain: "text", text: "A"), area: 1, computation: 1)
    _ = try! arena.store(CVResult(domain: "text", text: "Q2"), area: 1, computation: 2)
    let foreign = try! arena.store(CVResult(domain: "text", text: "B"), area: 2, computation: 3)
    let adjacentSecond = try! arena.store(CVResult(domain: "text", text: "A"), area: 2, computation: 2)
    record("SA-019", cvResolvePair(cvPack(first, foreign), in: arena) == nil &&
           cvResolvePair(cvPack(first, adjacentSecond), in: arena) != nil,
           "cross-query pair rejected; adjacent same-query pair accepted")

    let chat = CVEngine()
    chat.setDevelopment(true)
    _ = chat.learn("Zara's pet is Fox")
    _ = chat.learn("Fox's color is amber")
    let contra = chat.learn("Zara's pet is Cat")
    let direct = chat.ask("What is Zara's pet?")
    let composed = chat.ask("/ask Zara|pet|color")
    record("SA-001", contra.status == "contradictory" && direct.status == "unresolved" &&
           composed.status == "unresolved",
           "conflict abstains on parser and composed routes")

    do {
        let runtime = CLRuntime()
        _ = try runtime.handle("/development on")
        let taught = [
            ("train", "Ada keeps Luna", "Ada", "Luna"),
            ("train", "Bea keeps Moth", "Bea", "Moth"),
            ("train", "Cora keeps Finch", "Cora", "Finch"),
            ("validation", "Dina keeps Wren", "Dina", "Wren"),
            ("validation", "Eva keeps Lark", "Eva", "Lark")
        ]
        for row in taught {
            _ = runtime.addEvidence(CLExample(kind: .fact, split: row.0 == "train" ? .train : .validation,
                                              raw: row.1, label: CLLabel(first: row.2, relation: "pet", last: row.3)))
        }
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("phs-safety.phcl")
        try runtime.snapshot().write(to: path)
        let loaded = CLRuntime()
        _ = try loaded.handle("/development on")
        _ = try loaded.handle("/load \(path.path)")
        let induced = loaded.induction(kind: .fact, relation: "pet")
        record("SA-014", induced.1 > 0, "in-place load rebuilt evidence index; constructed=\(induced.1) evaluated=\(induced.2)")

        if induced.0 {
            let snapshot = try loaded.snapshot()
            if snapshot.count >= 40 {
                let length = snapshot[4..<8].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
                var payload = Data(snapshot[8..<(8 + Int(length))])
                if var json = try JSONSerialization.jsonObject(with: payload) as? [String: Any],
                   var structural = json["structural"] as? [String: Any],
                   var rules = structural["rules"] as? [[String: Any]], !rules.isEmpty {
                    rules[0]["version"] = 0
                    structural["rules"] = rules
                    json["structural"] = structural
                    payload = try JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])
                    var rebuilt = Data([80, 72, 67, 76])
                    var count = UInt32(payload.count).bigEndian
                    rebuilt.append(contentsOf: withUnsafeBytes(of: &count) { Array($0) })
                    rebuilt.append(payload)
                    rebuilt.append(contentsOf: SHA256.hash(data: payload))
                    var rejected = false
                    do { _ = try CLRuntime(restoring: rebuilt) } catch { rejected = true }
                    record("SA-015", rejected, "checksummed rule version zero rejected")
                } else {
                    record("SA-015", false, "could not rewrite restored rule version")
                }
            }
        } else {
            record("SA-015", false, "no admitted rule available for version tamper")
        }
    } catch {
        record("SA-014", false, "load/induction probe failed: \(error)")
        record("SA-015", false, "version probe failed: \(error)")
    }

    do {
        let engine = CVEngine()
        engine.setDevelopment(true)
        _ = engine.learn("Ada's pet is Luna")
        let saved = try engine.snapshot()
        let length = saved[4..<8].reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        var payload = Data(saved[8..<(8 + Int(length))])
        if var json = try JSONSerialization.jsonObject(with: payload) as? [String: Any],
           var arenaJSON = json["arena"] as? [String: Any] {
            arenaJSON["limit"] = 1
            json["arena"] = arenaJSON
            payload = try JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])
            var rebuilt = Data([80, 72, 67, 78])
            var count = UInt32(payload.count).bigEndian
            rebuilt.append(contentsOf: withUnsafeBytes(of: &count) { Array($0) })
            rebuilt.append(payload)
            rebuilt.append(contentsOf: SHA256.hash(data: payload))
            let restored = try CVEngine(restoring: rebuilt)
            let before = try restored.snapshot()
            let reply = restored.ask("What is Ada's pet?")
            let after = try restored.snapshot()
            record("SA-016", reply.status == "unresolved" && before == after,
                   "second reference exhaustion left consensus state unchanged; status=\(reply.status)")
        } else {
            record("SA-016", false, "could not rewrite arena limit")
        }
    } catch {
        record("SA-016", false, "reference exhaustion probe failed: \(error)")
    }

    var train: [NVExample] = []
    for i in 0..<8 {
        let a = UInt8(i % 2)
        let b = UInt8((i / 2) % 2)
        train.append(NVExample(original: [a, b], expected: a ^ b))
    }
    let validation = [NVExample(original: [1, 0], expected: 1), NVExample(original: [0, 1], expected: 1)]
    let nv = await nvIntegrated([NVCandidate(id: "xor01", program: .xor01, generation: 0)],
                                training: train, validation: validation)
    record("NV-INT", nv.selected?.winner == "xor01",
           "fixed short-input integrated selection still succeeds")
    let injected = await nvIntegrated([NVCandidate(id: "xor01", program: .xor01, generation: 0)],
                                      training: train, validation: [])
    record("NV-FAIL", injected.selected == nil && Tokenizer().decodeChecked([256]) == nil,
           "empty validation and unknown token ID fail closed without a selected candidate")

    do {
        let runtime = CLRuntime()
        _ = try runtime.handle("/development on")
        let factRows = [
            "/teach fact|train|Ada keeps Luna|Ada|pet|Luna",
            "/teach fact|train|Bea keeps Moth|Bea|pet|Moth",
            "/teach fact|train|Cora keeps Finch|Cora|pet|Finch",
            "/teach fact|validation|Dina keeps Wren|Dina|pet|Wren",
            "/teach fact|validation|Eva keeps Lark|Eva|pet|Lark"
        ]
        let questionRows = [
            "/teach question|train|Find Ada companion|Ada|pet|",
            "/teach question|train|Find Nora companion|Nora|pet|",
            "/teach question|train|Find Iris companion|Iris|pet|",
            "/teach question|validation|Find Mina companion|Mina|pet|",
            "/teach question|validation|Find Omar companion|Omar|pet|"
        ]
        for row in factRows + questionRows { _ = try runtime.handle(row) }
        _ = try runtime.handle("/induce fact pet")
        _ = try runtime.handle("/induce question pet")
        _ = runtime.conversation.learn("Ada's pet is Luna")
        let before = runtime.answer("Find Ada companion")
        _ = runtime.conversation.learn("Zara's pet is Fox")
        let after = runtime.answer("Find Zara companion")
        record("SA-020", before.text.contains("Luna") && after.text.contains("Fox"),
               "derived index followed authoritative facts after cross-component mutation; before=\(before.text) after=\(after.text)")
    } catch {
        record("SA-020", false, "cross-component index probe failed: \(error)")
    }

    do {
        let runtime = CLRuntime()
        _ = try runtime.handle("/development on")
        _ = try runtime.handle("/continuous on")
        _ = try runtime.handle("Ada keeps Luna")
        let before = try runtime.snapshot()
        let failed = try runtime.handle("That means Ada|x's pet is Luna")
        let after = try runtime.snapshot()
        record("SA-012", failed.0.status == "unresolved" && before == after,
               "failed typed learning left continuous snapshot unchanged; status=\(failed.0.status)")
    } catch {
        record("SA-012", false, "continuous failure probe failed: \(error)")
    }

    let failed = rowsFailed(rows)
    return "Safety checks: \(rows.count - failed) PASS, \(failed) FAIL; original Δ_PHS BLOCKED"
}

private func rowsFailed(_ rows: [SafetyRow]) -> Int { rows.filter { $0.status == "FAIL" }.count }
