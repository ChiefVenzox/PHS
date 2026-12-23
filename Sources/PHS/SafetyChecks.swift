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

        // 1. Append via observe(_:) -> incremental sync, 0 full rebuilds
        let obs = runtime.observe("Ada keeps Luna")
        let a1 = runtime.answer("Find Ada companion")
        let incAfterObserve = runtime.indexIncrementalSyncCount
        let fullAfterObserve = runtime.indexFullRebuildCount

        // 2. Repeated answer(_:) over unchanged facts -> 0 rebuilds, 0 incremental syncs
        let a1Repeat = runtime.answer("Find Ada companion")
        let a1Repeat2 = runtime.answer("Find Ada companion")
        let unchangedOK = a1.text == "Luna" && a1Repeat.text == "Luna" && a1Repeat2.text == "Luna" &&
            runtime.indexIncrementalSyncCount == incAfterObserve &&
            runtime.indexFullRebuildCount == fullAfterObserve

        // 3. Append via direct conversation.learn(_:) -> incremental sync, 0 full rebuilds
        _ = runtime.conversation.learn("Zara's pet is Fox")
        let a2 = runtime.answer("Find Zara companion")
        let directLearnOK = a2.text == "Fox" &&
            runtime.indexIncrementalSyncCount == incAfterObserve + 1 &&
            runtime.indexFullRebuildCount == fullAfterObserve

        // 4. Append via ccAccept (continuous mode confirmation) -> incremental sync, 0 full rebuilds
        _ = try runtime.handle("/continuous on")
        _ = try runtime.handle("Kira keeps Oak")
        _ = try runtime.handle("yes")
        let a3 = runtime.answer("Find Kira companion")
        let ccAcceptOK = a3.text == "Oak" &&
            runtime.indexIncrementalSyncCount == incAfterObserve + 2 &&
            runtime.indexFullRebuildCount == fullAfterObserve

        // 5. Contradiction via conversation.learn(_:) -> abstains without full rebuild
        let contra = runtime.conversation.learn("Zara's pet is Cat")
        let aContra = runtime.answer("Find Zara companion")
        let contraOK = contra.status == "contradictory" && aContra.status == "unresolved" &&
            runtime.indexIncrementalSyncCount == incAfterObserve + 3 &&
            runtime.indexFullRebuildCount == fullAfterObserve

        // 6. Correction via /feedback -> deactivates old facts and triggers reset rebuild
        _ = try runtime.handle("/feedback Zara's pet is Wolf")
        let aFeedback = runtime.answer("Find Zara companion")
        let feedbackOK = aFeedback.text == "Wolf" &&
            runtime.indexFullRebuildCount == fullAfterObserve + 1

        // 7. Correction via "Actually ..." -> deactivates old fact and triggers reset rebuild
        _ = try runtime.handle("Actually Kira's pet is Pine")
        let aActually = runtime.answer("Find Kira companion")
        let actuallyOK = aActually.text == "Pine" &&
            runtime.indexFullRebuildCount == fullAfterObserve + 2

        // 8. /load followed by answer(_:) and /status reflects restored facts
        let clPath = FileManager.default.temporaryDirectory.appendingPathComponent("phs-sa021.phcl")
        try runtime.snapshot().write(to: clPath, options: .atomic)
        let loaded = CLRuntime()
        _ = try loaded.handle("/load \(clPath.path)")
        let loadedAnswer = loaded.answer("Find Zara companion")
        let loadedStatus = try loaded.handle("/status --raw").0.text
        let loadOK = loadedAnswer.text == "Wolf" && loaded.indexFullRebuildCount == 0 &&
            loadedStatus.contains("indexed-facts=3")

        // 9. Direct conversation /load triggers reset rebuild on next answer(_:)
        let cvPath = FileManager.default.temporaryDirectory.appendingPathComponent("phs-sa021.phcn")
        let altCV = CVEngine()
        altCV.setDevelopment(true)
        _ = altCV.learn("Zara's pet is Lynx")
        try altCV.snapshot().write(to: cvPath, options: .atomic)
        _ = try loaded.conversation.handle("/load \(cvPath.path)")
        let directLoadAnswer = loaded.answer("Find Zara companion")
        let directLoadStatus = try loaded.handle("/status --raw").0.text
        let directLoadOK = directLoadAnswer.text == "Lynx" && loaded.indexFullRebuildCount == 1 &&
            directLoadStatus.contains("indexed-facts=1")

        let allOK = obs.status == "reported" && fullAfterObserve == 0 && unchangedOK &&
            directLearnOK && ccAcceptOK && contraOK && feedbackOK && actuallyOK && loadOK && directLoadOK
        record("SA-021", allOK,
               "versioned incremental index sync: unchanged=\(unchangedOK) direct=\(directLearnOK) ccAccept=\(ccAcceptOK) contra=\(contraOK) feedback=\(feedbackOK) actually=\(actuallyOK) load=\(loadOK) directLoad=\(directLoadOK)")
    } catch {
        record("SA-021", false, "incremental index sync probe failed: \(error)")
    }

    do {
        let engine = CVEngine()
        engine.setDevelopment(true)
        let first = engine.learn("Ada's cat is Luna.")
        let genAfterFirst = engine.state.generation
        let factsAfterFirst = engine.facts.count
        let dupCase = engine.learn("ADA's CAT is luna.")
        let dupOK = first.status == "reported" && dupCase.status == "reported" &&
            engine.state.generation == genAfterFirst && engine.facts.count == factsAfterFirst &&
            engine.ask("What is ada's cat?").text == "Luna"

        let own1 = engine.learn("Ada owns Luna.")
        let ownDup = engine.learn("ada owns luna!")
        let invDirect = engine.ask("Who owns luna?")
        let ownConflict = engine.learn("Bea owns Luna.")
        let invConflict = engine.ask("Who owns Luna?")
        let invRetract = try engine.handle("/feedback Bea owns Moth.")
        let invAfterRetract = engine.ask("Who owns Luna?")
        let invNew = engine.ask("Who owns Moth?")
        let inverseOK = own1.status == "reported" && ownDup.status == "reported" &&
            invDirect.text == "Ada" && ownConflict.status == "reported" &&
            invConflict.status == "unresolved" && invRetract.0.status == "reported" &&
            invAfterRetract.text == "Ada" && invNew.text == "Bea"

        let tokenEncoder = JSONEncoder(); tokenEncoder.outputFormatting = [.sortedKeys]
        let tokenBeforeTyped = try tokenEncoder.encode(engine.tokenState)
        let factsBeforeTyped = engine.facts.count
        let genBeforeTyped = engine.state.generation
        let typedContra = engine.learnTyped(subject: "Ada", predicate: "cat", object: "Miko",
                                            source: "Ada keeps unique_typed_token Miko",
                                            provenance: "typed-probe")
        let tokenAfterTyped = try tokenEncoder.encode(engine.tokenState)
        let typedContraOK = typedContra.status == "contradictory" &&
            engine.facts.count == factsBeforeTyped &&
            engine.state.generation == genBeforeTyped &&
            tokenAfterTyped == tokenBeforeTyped

        let learnContra = engine.learn("Ada's cat is Miko.")
        let tokenAfterLearn = try tokenEncoder.encode(engine.tokenState)
        let learnContraOK = learnContra.status == "contradictory" &&
            engine.facts.count == factsBeforeTyped + 1 &&
            engine.facts.last?.origin == "user-contradiction" &&
            engine.facts.last?.active == true &&
            engine.state.generation == genBeforeTyped &&
            tokenAfterLearn != tokenBeforeTyped &&
            engine.ask("What is Ada's cat?").status == "unresolved"

        let feedbackReply = try engine.handle("/feedback Ada's cat is Shadow.")
        let afterFeedback = engine.ask("What is Ada's cat?")
        let rawStatus = try engine.handle("/status --raw")
        let expectedActive = engine.facts.filter(\.active).count
        let feedbackOK = feedbackReply.0.status == "reported" &&
            afterFeedback.text == "Shadow" &&
            afterFeedback.status == "reported-from-user-correction" &&
            engine.facts.contains(where: { !$0.active && $0.object == "Luna" && $0.predicate == "cat" }) &&
            engine.facts.contains(where: { !$0.active && $0.object == "Miko" && $0.origin == "user-contradiction" }) &&
            rawStatus.0.text.contains("active-facts=\(expectedActive)")

        let path = FileManager.default.temporaryDirectory.appendingPathComponent("phs-cv-index-probe.phcn")
        let savedReply = try engine.handle("/save \(path.path)")
        let savedBytes = try Data(contentsOf: path)
        let reloaded = CVEngine()
        let loadedReply = try reloaded.handle("/load \(path.path)")
        let restoredDirect = try CVEngine(restoring: savedBytes)
        let reloadedBytes = try reloaded.snapshot()
        let reloadedStatus = try reloaded.handle("/status --raw")
        let reloadOK = savedReply.0.status == "saved" && loadedReply.0.status == "loaded" &&
            reloadedBytes.count == savedBytes.count &&
            reloaded.state.facts == engine.state.facts &&
            reloaded.state.arena.entries == engine.state.arena.entries &&
            restoredDirect.state.facts == engine.state.facts &&
            restoredDirect.ask("What is Ada's cat?").text == "Shadow" &&
            reloaded.ask("What is Ada's cat?").text == "Shadow" &&
            reloaded.ask("Who owns Luna?").text == "Ada" &&
            reloaded.ask("What is Ada's cat?", faultySecond: true).text == "Shadow" &&
            reloadedStatus.0.text.contains("active-facts=\(expectedActive)")

        record("SA-022", dupOK && inverseOK && typedContraOK && learnContraOK && feedbackOK && reloadOK,
               "CVEngine hash indexes preserve duplicates=\(dupOK) inverse=\(inverseOK) learnTypedContra=\(typedContraOK) learnContra=\(learnContraOK) feedback=\(feedbackOK) reload=\(reloadOK)")
    } catch {
        record("SA-022", false, "CVEngine index regression probe failed: \(error)")
    }

    do {
        func measureScale(_ count: Int) -> (resolutionMS: Double, verificationMS: Double) {
            let engine = CVEngine()
            engine.setDevelopment(true)
            for i in 0..<count {
                _ = engine.learn(String(format: "Item%05d's tag is Tag%05d.", i, i))
            }
            for i in 0..<10 {
                _ = engine.ask(String(format: "What is Item%05d's tag?", i))
            }
            var res: [Double] = [], ver: [Double] = []
            for i in 0..<100 {
                let idx = (i * 7) % count
                let reply = engine.ask(String(format: "What is Item%05d's tag?", idx))
                if reply.text == String(format: "Tag%05d", idx) {
                    res.append(engine.lastProfile.relationshipResolutionMS)
                    ver.append(engine.lastProfile.independentVerificationMS)
                }
            }
            res.sort(); ver.sort()
            return (res.isEmpty ? .infinity : res[res.count / 2],
                    ver.isEmpty ? .infinity : ver[ver.count / 2])
        }
        let small = measureScale(100)
        let large = measureScale(1_000)
        let resRatio = large.resolutionMS / max(small.resolutionMS, 0.0001)
        let verRatio = large.verificationMS / max(small.verificationMS, 0.0001)
        record("SA-023", resRatio < 3.0 && verRatio < 3.0,
               String(format: "CVEngine 1000/100 scaling ratio resolution=%.2fx (%.4f/%.4fms) verification=%.2fx (%.4f/%.4fms)",
                      resRatio, large.resolutionMS, small.resolutionMS, verRatio, large.verificationMS, small.verificationMS))
    }

    let failed = rowsFailed(rows)
    return "Safety checks: \(rows.count - failed) PASS, \(failed) FAIL; original Δ_PHS BLOCKED"
}

private func rowsFailed(_ rows: [SafetyRow]) -> Int { rows.filter { $0.status == "FAIL" }.count }
