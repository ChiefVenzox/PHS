import Foundation
func dataset(_ prefix: String, _ n: Int) -> [Example] {
    (0..<n).flatMap { i in
        [Example(input: "ileri|\(prefix)\(i)a|\(prefix)\(i)b", output: "\(prefix)\(i)a"),
         Example(input: "geri|\(prefix)\(i)a|\(prefix)\(i)b", output: "\(prefix)\(i)b")]
    }
}
struct SeededRNG {
    var state: UInt64 = 47
    mutating func next(_ upper: Int) -> Int {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Int((state >> 32) % UInt64(upper))
    }
}

func appendBigEndian<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
    var value = value.bigEndian
    data.append(contentsOf: withUnsafeBytes(of: &value) { Array($0) })
}

/// Provisional serialized PHS record for measuring end-to-end storage, including definitions and routes.
func serializedPHSRecord(_ ids: [UInt32], rawByteCount: Int, trainingByteCount: Int, tokenizer: inout Tokenizer) -> Data {
    for id in Set(ids).sorted() { _ = tokenizer.timestamp(id) }
    let definitions = tokenizer.compositionRecords
    let routes = tokenizer.temporalRecords
    let symbols = PHS.allCases.map(\.frame)
    var data = Data([0x50, 0x48, 0x53, 0x31]) // PHS1
    appendBigEndian(UInt16(1), to: &data)
    appendBigEndian(UInt16(0), to: &data) // reserved flags
    appendBigEndian(UInt64(rawByteCount), to: &data)
    appendBigEndian(UInt64(trainingByteCount), to: &data)
    appendBigEndian(UInt64(ids.count), to: &data)
    appendBigEndian(UInt32(definitions.count), to: &data)
    appendBigEndian(UInt32(routes.count), to: &data)
    appendBigEndian(UInt16(symbols.count), to: &data)
    appendBigEndian(UInt32(0), to: &data) // reserved metadata
    for definition in definitions {
        appendBigEndian(definition.id, to: &data)
        appendBigEndian(definition.left, to: &data)
        appendBigEndian(definition.right, to: &data)
    }
    for route in routes {
        appendBigEndian(route.id, to: &data)
        appendBigEndian(route.time, to: &data)
    }
    for symbol in symbols { data.append(contentsOf: [symbol.length, symbol.bits]) }
    for id in ids { appendBigEndian(tokenizer.conversion(id), to: &data) }
    return data
}

func storageAnalysis() throws {
    let size = 65_536
    var rng = SeededRNG(state: 6_120_126)
    let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 ".utf8)
    let random = String(decoding: (0..<(size / 2)).map { _ in alphabet[rng.next(alphabet.count)] }, as: UTF8.self)
    var secondRNG = SeededRNG(state: 1_201_202_612)
    let randomHoldout = String(decoding: (0..<(size / 2)).map { _ in alphabet[secondRNG.next(alphabet.count)] }, as: UTF8.self)
    let samples: [(String, String, String)] = [
        ("unary", String(repeating: "A", count: size / 2), String(repeating: "A", count: size / 2)),
        ("periodic", String(repeating: "ABCD", count: size / 8), String(repeating: "ABCD", count: size / 8)),
        ("turkish_unicode", String(repeating: "Türkçe çığüşö ıİ — 🧪\n", count: 1024), String(repeating: "Türkçe çığüşö ıİ — 🧪\n", count: 1024)),
        ("seeded_ascii", random, randomHoldout)
    ]
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("Research/V0.1/raw/tokenizer_storage", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let clock = ContinuousClock()
    print("case,training_bytes,holdout_raw_bytes,tokens,unique_representations,composition_records,temporal_routes,encoded_id_bytes,packed_route_token_bytes,dictionary_bytes,route_map_bytes,symbol_frame_bytes,metadata_bytes,serialized_file_bytes,filesystem_file_bytes,training_encode_ms,holdout_encode_ms,compression_ratio")
    for (name, trainingText, text) in samples {
        var tokenizer = Tokenizer()
        let trainingBytes = Array(trainingText.utf8).count
        let rawBytes = Array(text.utf8).count
        let trainingStart = clock.now
        _ = tokenizer.encode(trainingText, learn: true)
        let trainElapsed = trainingStart.duration(to: clock.now).components
        let trainingEncodeMS = Double(trainElapsed.seconds) * 1000 + Double(trainElapsed.attoseconds) / 1e15
        let holdoutStart = clock.now
        let ids = tokenizer.encode(text, learn: false)
        let holdoutElapsed = holdoutStart.duration(to: clock.now).components
        let holdoutEncodeMS = Double(holdoutElapsed.seconds) * 1000 + Double(holdoutElapsed.attoseconds) / 1e15
        let data = serializedPHSRecord(ids, rawByteCount: rawBytes, trainingByteCount: trainingBytes, tokenizer: &tokenizer)
        var repeatTokenizer = Tokenizer()
        _ = repeatTokenizer.encode(trainingText, learn: true)
        let repeatIDs = repeatTokenizer.encode(text, learn: false)
        let repeatData = serializedPHSRecord(repeatIDs, rawByteCount: rawBytes, trainingByteCount: trainingBytes, tokenizer: &repeatTokenizer)
        precondition(repeatIDs == ids && repeatData == data, "archive construction is not deterministic")
        let file = root.appendingPathComponent(name + ".phs")
        try data.write(to: file, options: .atomic)
        let diskBytes = (try FileManager.default.attributesOfItem(atPath: file.path)[.size] as? NSNumber)?.intValue ?? -1
        var reloaded = try Tokenizer.restorePHSRecord(Data(contentsOf: file))
        do {
            _ = try Tokenizer.restorePHSRecord(Data(data.dropLast()))
            preconditionFailure("truncated archive accepted")
        } catch PHSArchiveError.malformed { }
        let idBytes = ids.count * MemoryLayout<UInt32>.stride // Low-word component; already within packed stream.
        let streamBytes = ids.count * MemoryLayout<UInt64>.stride
        let dictionaryBytes = tokenizer.compositionRecords.count * 12
        let routeBytes = tokenizer.temporalRecords.count * 12
        let symbolBytes = PHS.allCases.count * 2
        let metadataBytes = 46
        let ratio = Double(diskBytes) / Double(rawBytes)
        print("\(name),\(trainingBytes),\(rawBytes),\(ids.count),\(Set(ids).count),\(tokenizer.compositionRecords.count),\(tokenizer.temporalRecords.count),\(idBytes),\(streamBytes),\(dictionaryBytes),\(routeBytes),\(symbolBytes),\(metadataBytes),\(data.count),\(diskBytes),\(String(format: "%.3f", trainingEncodeMS)),\(String(format: "%.3f", holdoutEncodeMS)),\(String(format: "%.6f", ratio))")
        precondition(diskBytes == data.count, "filesystem byte size differs from serialized record")
        precondition(streamBytes + dictionaryBytes + routeBytes + symbolBytes + metadataBytes == data.count, "serialized component accounting does not sum to file size")
        precondition(tokenizer.decode(ids) == text && reloaded.text == text, "serialized sample failed original/restart roundtrip")
        precondition(reloaded.tokenizer.encode(text, learn: false) == ids, "reloaded tokenizer differs on heldout encoding")
    }
}

func postConvergenceCycleExperiment() async {
    let clock = ContinuousClock()
    print("attempts,accepted_structural_updates,generation,active_routes,archived_routes,elapsed_seconds")
    for attempts in [1_000, 10_000] {
        let evidence = Evidence(train: dataset("train", 6), check: dataset("valid", 4), third: dataset("third", 3))
        let engine = Engine(evidence)
        var accepted = 0
        let start = clock.now
        for _ in 0..<attempts {
            let answer = await engine.answer("ileri|x|y", learnTokens: false)
            if await engine.learn(answer) { accepted += 1 }
        }
        let d = start.duration(to: clock.now).components
        let elapsed = Double(d.seconds) + Double(d.attoseconds) / 1e18
        let generation = await engine.generation
        let active = await engine.active.count
        let archived = await engine.archive.count
        print("\(attempts),\(accepted),\(generation),\(active),\(archived),\(String(format: "%.6f", elapsed))")
        // The experiment records stability after the architecture reaches its current maximum;
        // it does not claim the no-op attempts constitute new learning.
        precondition(accepted == 1 && generation == 1 && active == 1 && archived == 1)
    }
}

func holdoutAccuracy(_ engine: Engine, _ rows: [Example]) async -> Int {
    var n = 0
    for row in rows { if await engine.answer(row.input, learnTokens: false).output == row.output { n += 1 } }
    return n
}
func check(_ condition: Bool, _ message: String) { precondition(condition, message) }

func runTests(_ backend: Compute) async {
    var t = Tokenizer(), rng = SeededRNG()
    var texts = ["", "AB", "BA", "AAAA", "ABAB", "Merhaba, dünya!", "A🙂B", "İğüşçö", "0123"]
    let chars = Array("ABç🙂012")
    for _ in 0..<100 {
        let length = 1 + rng.next(69)
        texts.append(String((0..<length).map { _ in chars[rng.next(chars.count)] }))
    }
    for text in texts {
        let ids = t.encode(text, learn: true)
        check(Array(t.decode(ids).utf8) == Array(text.utf8), "learned roundtrip")
        let known = t.encode(text)
        check(Array(t.decode(known).utf8) == Array(text.utf8), "known roundtrip")
    }
    let ab = t.encode("AB"), ba = t.encode("BA")
    check(ab != ba, "ordered tokens")
    check(PHS.allCases.allSatisfy { PHS.decode($0.frame) == $0 }, "PHS frame")
    let id = ab[0], c = t.conversion(id), a = t.timestamp(id)
    let valid = t.verify(c, expected: id)
    check(valid.value == c && !valid.third, "valid conversion")
    for bit in 0..<64 {
        let result = t.verify(c ^ (UInt64(1) << bit), expected: id)
        check(result.value == c && result.third, "bit \(bit)")
    }
    check(t.timestamp(id) == a, "stable time")
    check(t.resolve(Route(time: a, id: id)) == id, "route")
    print("Tokenizer roundtrip: \(texts.count)/\(texts.count); all 64 single-bit faults corrected; PHS 6/6")
    let s = select(["N1":Score(72),"N2":Score(94),"N3":Score(88),"N4":Score(98),"N5":Score(81)])
    check(s.winner == "N4" && s.near == ["N2", "N4"], "selection")
    let boundary = select(["a":Score(98),"b":Score(90),"c":Score(8999,100)])
    check(boundary.winner == "a" && boundary.near == ["a","b"], "tolerance boundary")
    print("Selection: 98 output, 94 and 98 learn; tolerance boundary passed")
    let x = Path.make("test", .up)
    let good = [Example(input: "x|A|B", output: "A")], bad = [Example(input: "x|A|B", output: "B")]
    check(Evidence(train: good, check: bad, third: good).validation(x).usedThird, "third on")
    check(!Evidence(train: good, check: good, third: bad).validation(x).usedThird, "third off")
    func exactRows(_ correctCount: Int) -> [Example] {
        (0..<100).map { i in Example(input: "x|a\(i)|b", output: i < correctCount ? "a\(i)" : "wrong") }
    }
    let exactlyEight = Evidence(train: exactRows(92), check: exactRows(100), third: exactRows(100)).validation(x)
    let ninePoints = Evidence(train: exactRows(91), check: exactRows(100), third: exactRows(100)).validation(x)
    check(!exactlyEight.usedThird && ninePoints.usedThird, "third validation threshold boundary independent of retention set")
    print("Third validation: conditional checks passed; 8-point trigger boundary exercised separately from learning retention")
    let e = Evidence(train: dataset("tr",6), check: dataset("va",4), third: dataset("ca",3), backend: backend)
    let holdout = dataset("unseen",10), engine = Engine(e)
    let before = await engine.active
    print("Parent validation scores: \(before.map { "\($0.name)=\(e.score($0))" }.joined(separator: ", "))")
    let b = await holdoutAccuracy(engine, holdout)
    print("Unseen before evolution: \(b)/\(holdout.count)")
    let ans = await engine.answer("ileri|elma|armut")
    print("Output delivered before background evolution: \(ans.output ?? "nil") T64: \(ans.t64 ?? 0)")
    let g0 = await engine.generation
    check(g0 == 0 && ans.near.count == 2, "output before learning")
    let learned = await engine.learn(ans)
    check(learned, "merge")
    let g1 = await engine.generation, active = await engine.active, archive = await engine.archive
    check(g1 == 1 && active.count == 1 && archive.count == 1, "revision state")
    let stale = await engine.learn(ans)
    check(!stale, "stale revision rejected")
    let after = await holdoutAccuracy(engine, holdout)
    print("Unseen after evolution: \(after)/\(holdout.count)")
    check(b == 10 && after == 20, "holdout result")
    print("Merged path validation: \(e.score(active[0]))")
    print("Active paths: 2 -> 1; previous revision retained in archive (not total memory reduction)")
    let invalid = await engine.answer("invalid")
    check(invalid.output == nil && invalid.resolution == .invalidInputShape, "invalid input is explicitly unresolved")
    if case .unresolvedNoValidCandidate = selectIfAvailable([:]) { }
    else { preconditionFailure("empty candidate set must be explicit") }
    let one = await engine.answer("ileri|A|B")
    let repeated = await engine.learn(one)
    check(!repeated, "no repeated identical growth")
    let conflict = [Example(input:"ileri|A|B",output:"A"),Example(input:"ileri|A|B",output:"B")]
    check(accuracy(active[0], conflict) == Score(50), "contradictory labels")
    print("Contradictory input accuracy: 50%; expected failure")
    print("ALL SWIFT PROTOTYPE ASSERTIONS PASSED")
}

func extendedTests(_ backend: Compute) async {
    var tok = Tokenizer(), rng = SeededRNG(state: 712)
    let alphabet = Array("AB012ğş日本🙂\u{0301}")
    for i in 0..<1000 {
        let text = String((0..<(i % 89)).map { _ in alphabet[rng.next(alphabet.count)] })
        let ids = tok.encode(text, learn: i % 2 == 0)
        check(Array(tok.decode(ids).utf8) == Array(text.utf8), "stress roundtrip")
    }
    let id = tok.encode("PHS", learn: true)[0], c = tok.conversion(id)
    var faults = 0
    for i in 0..<64 { for j in (i+1)..<64 {
        let r = tok.verify(c ^ (UInt64(1) << i) ^ (UInt64(1) << j), expected: id)
        check(r.third && r.value == c, "two-bit reference recovery"); faults += 1
    }}
    print("Stress: 1000/1000 UTF-8 roundtrips; \(faults)/2016 two-bit faults recovered using trusted reference")
    for start in [0, 8, 24, 28, 48, 56] {
        var mask: UInt64 = 0
        for bit in start..<min(start + 8, 64) { mask |= UInt64(1) << bit }
        let result = tok.verify(c ^ mask, expected: id)
        check(result.third && result.value == c, "burst corruption at bit \(start)")
    }
    print("Burst corruption: 6/6 eight-bit runs detected and reconstructed from trusted reference")
    let t1 = tok.timestamp(id)
    try? await Task.sleep(for: .milliseconds(10))
    check(t1 == tok.timestamp(id), "elapsed time must not affect route")
    print("Time: route stable across elapsed time")
    let paths = [Path.make("A", .up), Path.make("B", .right), Path.make("AB", .diagonal)]
    let rows = dataset("check", 31)
    check(accuracies(paths, rows, backend) == accuracies(paths, rows, .cpu), "exact reduction parity")
    let cases = [(["a": Score(98), "b": Score(90)], ["a","b"]), (["a": Score(98), "b": Score(89)], ["a"]), (["a": Score(0), "b": Score(0)], ["a","b"])]
    for (scores, expected) in cases { check(select(scores).near == expected, "selection case") }
    print("Selection: inclusive 8-point margin; ties deterministic; zero-score acceptance remains a known limitation")
    let e = Evidence(train: dataset("T",6), check: dataset("V",4), third: dataset("C",3), backend: backend)
    let engine = Engine(e)
    let first = await engine.answer("ileri|x|y")
    // Output is obtained before scheduling an independent learning task.
    let job1 = Task { await engine.learn(first) }
    let did1 = await job1.value
    check(did1, "first evolution")
    func joinRows(_ tag: String, _ n: Int) -> [Example] {
        (0..<n).map { i in
            let a = "\(tag)\(i)a", b = "\(tag)\(i)b"
            return Example(input: "birles|\(a)|\(b)", output: a+b)
        }
    }
    let stale = await engine.answer("ileri|old|new")
    await engine.observe(Evidence(train: joinRows("T2",12), check: joinRows("V2",8), third: joinRows("C2",6), backend: backend))
    let added = await engine.offer(Path.make("joinCandidate", .diagonal)); check(added, "new PHS candidate")
    let reject = await engine.learn(stale); check(!reject, "evidence revision guard")
    let second = await engine.answer("birles|el|ma")
    check(second.near.count == 2, "both complementary paths selected")
    let unseen = dataset("H2",10) + joinRows("H3",20)
    let before = await holdoutAccuracy(engine, unseen)
    let job2 = Task { await engine.learn(second) }
    let did2 = await job2.value; check(did2, "second evolution")
    let after = await holdoutAccuracy(engine, unseen)
    let gen = await engine.generation, active = await engine.active
    check(before == 20 && after == 40 && gen == 2 && active.count == 1, "second generation holdout")
    print("Continuous evidence: generation 2, held-out \(before)/40 -> \(after)/40; earlier relations preserved; stale revision rejected")
    let discoveryEngine = Engine(e)
    let discovered = await discoveryEngine.discoverPrimitiveRoutes()
    let repeatedDiscovery = await discoveryEngine.discoverPrimitiveRoutes()
    check(discovered == ["primitive.diagonal", "primitive.back", "primitive.line"] && repeatedDiscovery.isEmpty, "primitive discovery and duplicate suppression")
    print("Primitive route discovery: 3 novel one-operation programs; 2 duplicates suppressed; repeat pass added 0")
    let contradictory = [Example(input: "birles|el|ma", output: "elma"), Example(input: "birles|el|ma", output: "armut")]
    check(accuracy(active[0], contradictory, backend) == Score(50), "ambiguous evidence")
    print("Limit test: contradictory identical inputs remain at 50%")

    // Validation score cache correctness and regression guard tests
    let rightRows: [Example] = (0..<6).map { i in
        Example(input: "geri|r\(i)a|r\(i)b", output: "r\(i)b")
    }
    let leftRows: [Example] = (0..<12).map { i in
        Example(input: "ileri|l\(i)a|l\(i)b", output: "l\(i)a")
    }
    let joinEvidenceRows: [Example] = (0..<24).map { i in
        Example(input: "birles|j\(i)a|j\(i)b", output: "j\(i)aj\(i)b")
    }
    let cacheEngine = Engine(Evidence(train: rightRows, check: rightRows, third: rightRows, backend: backend))
    let firstCached = await cacheEngine.answer("geri|alpha|beta", learnTokens: false)
    check(firstCached.resolution == .selected && firstCached.output == "beta" && firstCached.t64 == 2,
          "initial cached answer selects N2")
    check(await cacheEngine.validationPassCount == 1, "first answer computes validations once")
    // Regression guard: repeated answers at an unchanged revision must not re-run validation.
    for _ in 0..<25 {
        let repeated = await cacheEngine.answer("geri|alpha|beta", learnTokens: false)
        check(repeated.resolution == firstCached.resolution &&
              repeated.output == firstCached.output &&
              repeated.t64 == firstCached.t64 &&
              repeated.near == firstCached.near &&
              repeated.snapshot.revision == firstCached.snapshot.revision,
              "repeated cached answer matches initial answer")
    }
    check(await cacheEngine.validationPassCount == 1, "validation cache regression guard: expected 1 validation pass for unchanged revision")

    // Mutation 1: observe(_:) increments revision and invalidates cached scores.
    let observed = await cacheEngine.observe(Evidence(train: leftRows, check: leftRows, third: leftRows, backend: backend))
    check(observed, "observe adds evidence")
    let afterObserve = await cacheEngine.answer("ileri|alpha|beta", learnTokens: false)
    check(afterObserve.resolution == .selected && afterObserve.output == "alpha" && afterObserve.t64 == 1,
          "observe invalidates cache and reflects updated N1 winner")
    check(await cacheEngine.validationPassCount == 2, "observe triggers exactly one validation recomputation")
    _ = await cacheEngine.answer("ileri|gamma|delta", learnTokens: false)
    check(await cacheEngine.validationPassCount == 2, "post-observe repeated answer reuses cache")

    // Mutation 2: offer(_:) increments revision and invalidates cached scores; nil-returning paths stay excluded.
    let offeredNil = await cacheEngine.offer(.leaf("incomplete", [PHS.up.frame]))
    check(offeredNil, "offer incomplete path")
    let afterNilOffer = await cacheEngine.answer("ileri|alpha|beta", learnTokens: false)
    check(afterNilOffer.resolution == .selected && afterNilOffer.output == "alpha" &&
          !afterNilOffer.near.contains(where: { $0.name == "incomplete" }),
          "per-input nil filtering excludes incomplete path even with cached validation scores")
    check(await cacheEngine.validationPassCount == 3, "offer triggers validation recomputation")
    let dupOffer = await cacheEngine.offer(.leaf("incomplete", [PHS.up.frame]))
    check(!dupOffer, "duplicate offer rejected without revision bump")
    _ = await cacheEngine.answer("ileri|alpha|beta", learnTokens: false)
    check(await cacheEngine.validationPassCount == 3, "rejected offer preserves cache")

    _ = await cacheEngine.observe(Evidence(train: joinEvidenceRows, check: joinEvidenceRows, third: joinEvidenceRows, backend: backend))
    let offeredJoin = await cacheEngine.offer(Path.make("joinPath", .diagonal))
    check(offeredJoin, "offer join path")
    let afterJoinOffer = await cacheEngine.answer("birles|el|ma", learnTokens: false)
    check(afterJoinOffer.resolution == .selected && afterJoinOffer.output == "elma",
          "offered join path becomes winner after cache invalidation")
    let passCountAfterJoin = await cacheEngine.validationPassCount
    check(passCountAfterJoin == 4, "observe+offer recomputed once on next answer")
    _ = await cacheEngine.answer("birles|el|ma", learnTokens: false)
    check(await cacheEngine.validationPassCount == passCountAfterJoin, "post-offer repeated answer reuses cache")

    // Mutation 3: discoverPrimitiveRoutes() increments revision and invalidates cached scores.
    let discoverCacheEngine = Engine(Evidence(train: joinEvidenceRows, check: joinEvidenceRows, third: joinEvidenceRows, backend: backend))
    let beforeDiscover = await discoverCacheEngine.answer("birles|el|ma", learnTokens: false)
    let beforeDiscoverPasses = await discoverCacheEngine.validationPassCount
    check(beforeDiscover.output == "el" && beforeDiscoverPasses == 1,
          "before discovery N1 wins tie at 0%")
    let newlyDiscovered = await discoverCacheEngine.discoverPrimitiveRoutes()
    check(!newlyDiscovered.isEmpty, "discoverPrimitiveRoutes adds primitives")
    let afterDiscover = await discoverCacheEngine.answer("birles|el|ma", learnTokens: false)
    check(afterDiscover.resolution == .selected && afterDiscover.output == "elma",
          "discoverPrimitiveRoutes invalidates cache and selects primitive.diagonal")
    check(await discoverCacheEngine.validationPassCount == 2, "discoverPrimitiveRoutes triggers validation recomputation")
    let noopDiscover = await discoverCacheEngine.discoverPrimitiveRoutes()
    check(noopDiscover.isEmpty, "repeat discoverPrimitiveRoutes is a no-op")
    _ = await discoverCacheEngine.answer("birles|el|ma", learnTokens: false)
    check(await discoverCacheEngine.validationPassCount == 2, "no-op discoverPrimitiveRoutes preserves cache")

    // Mutation 4: learn(_:) increments revision and invalidates cached scores.
    let learnCacheEngine = Engine(e)
    let beforeLearn = await learnCacheEngine.answer("geri|elma|armut", learnTokens: false)
    let beforeLearnPasses = await learnCacheEngine.validationPassCount
    check(beforeLearn.output == "elma" && beforeLearnPasses == 1,
          "before learn N1 wins tie")
    let didLearn = await learnCacheEngine.learn(beforeLearn)
    check(didLearn, "learn succeeds")
    let afterLearn = await learnCacheEngine.answer("geri|elma|armut", learnTokens: false)
    check(afterLearn.resolution == .selected && afterLearn.output == "armut" && afterLearn.t64 == 1,
          "learn invalidates cache and selects evolved branch E1")
    check(await learnCacheEngine.validationPassCount == 2, "learn triggers validation recomputation")
    _ = await learnCacheEngine.answer("ileri|elma|armut", learnTokens: false)
    check(await learnCacheEngine.validationPassCount == 2, "post-learn repeated answer reuses cache")

    // Snapshot restore starts with an empty cache and preserves exact equivalence.
    let snap = try! await learnCacheEngine.snapshotData()
    let restoredCacheEngine = try! Engine.restore(snapshot: snap)
    check(await restoredCacheEngine.validationPassCount == 0, "restored engine starts with empty cache")
    let restoredAns1 = await restoredCacheEngine.answer("geri|elma|armut", learnTokens: false)
    let restoredAns2 = await restoredCacheEngine.answer("geri|elma|armut", learnTokens: false)
    let restoredPasses = await restoredCacheEngine.validationPassCount
    check(restoredAns1.output == afterLearn.output && restoredAns1.t64 == afterLearn.t64 &&
          restoredAns1.near == afterLearn.near && restoredAns2.output == restoredAns1.output &&
          restoredPasses == 1,
          "restored engine matches original and caches validation scores")
    print("Validation cache: revision invalidation (observe/offer/discover/learn), nil filtering, restore, and regression guard passed")
}

func benchmark(_ includeGPU: Bool) {
    // CPU builds use the exact same row-reduction algorithm as the scoring pipeline.
    let clock = ContinuousClock()
    var rng = SeededRNG(state: 123)
    print("Benchmark: median of 7 synchronized reductions; flags already constructed; not end-to-end AI")
    for (n, m) in [(8, 32), (64, 256), (256, 1024), (1024, 4096)] {
        let flags: [Int32] = (0..<(n*m)).map { _ in Int32(rng.next(2)) }
        let reference = Compute.cpu.counts(flags, rows: n, columns: m)
        for backend in includeGPU ? [Compute.cpu, .gpu] : [.cpu] {
            let warm = backend.counts(flags, rows: n, columns: m); check(warm == reference, "warm-up parity")
            var times: [Double] = []
            for _ in 0..<7 {
                let start = clock.now
                let result = backend.counts(flags, rows: n, columns: m)
                let dt = start.duration(to: clock.now).components
                check(result == reference, "benchmark parity")
                times.append(Double(dt.seconds)*1000 + Double(dt.attoseconds)/1e15)
            }
            print("\(backend.rawValue), rows=\(n), cols=\(m), flagBytes=\(flags.count*MemoryLayout<Int32>.stride), median_ms=\(String(format:"%.6f",times.sorted()[3]))")
        }
    }
}
