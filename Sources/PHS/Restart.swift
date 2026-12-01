import Foundation

func restartChildWrite(_ path: String) async throws {
    let evidence = Evidence(train: dataset("restart-train", 6),
                            check: dataset("restart-valid", 4),
                            third: dataset("restart-third", 3))
    let engine = Engine(evidence)
    let answer = await engine.answer("ileri|persisted-left|persisted-right")
    guard answer.output != nil, await engine.learn(answer) else { throw EnginePersistenceError.invalidState }
    let data = try await engine.snapshotData()
    try data.write(to: URL(fileURLWithPath: path), options: .atomic)
    print("writer_saved=\(data.count);generation=\(await engine.generation);active=\(await engine.active.count);archive=\(await engine.archive.count)")
}

func restartChildRead(_ path: String) async throws {
    let url = URL(fileURLWithPath: path)
    let data = try Data(contentsOf: url)
    let engine = try Engine.restore(snapshot: data)
    let before = await engine.answer("ileri|persisted-left|persisted-right", learnTokens: false)
    guard before.resolution == .selected, before.output != nil,
          await engine.generation == 1, await engine.active.count == 1,
          await engine.archive.count == 1, await engine.evolutionRecords.count == 1,
          before.t64 != nil else { throw EnginePersistenceError.invalidState }
    let stateBytes = try await engine.snapshotData()
    guard stateBytes == data else { throw EnginePersistenceError.invalidState }
    // Continue learning in the independent process by observing a new relation and
    // running inference again. Token and temporal state must advance normally.
    await engine.observe(Evidence(train: dataset("continued-train", 2),
                                  check: dataset("continued-valid", 2),
                                  third: dataset("continued-third", 2)))
    let continued = await engine.answer("ileri|post-restart-left|post-restart-right")
    guard continued.output != nil, continued.t64 != nil else { throw EnginePersistenceError.invalidState }
    let next = try await engine.snapshotData()
    let nextURL = url.deletingLastPathComponent().appendingPathComponent("process_b_continued.phse")
    try next.write(to: nextURL, options: .atomic)
    for malformed in [Data(data.dropLast()), Data([0x50, 0x48, 0x53, 0x45, 0, 1, 0])] {
        do { _ = try Engine.restore(snapshot: malformed); throw EnginePersistenceError.invalidState }
        catch EnginePersistenceError.malformed { }
    }
    var corrupted = data
    corrupted[corrupted.index(corrupted.startIndex, offsetBy: 19)] ^= 0x04
    do { _ = try Engine.restore(snapshot: corrupted); throw EnginePersistenceError.invalidState }
    catch EnginePersistenceError.checksumMismatch { }
    let size = (try FileManager.default.attributesOfItem(atPath: nextURL.path)[.size] as? NSNumber)?.intValue ?? -1
    guard size == next.count else { throw EnginePersistenceError.invalidState }
    print("reader_restored=\(data.count);generation=\(await engine.generation);active=\(await engine.active.count);archive=\(await engine.archive.count);evolution=\(await engine.evolutionRecords.count);output=\(before.output ?? "nil");t64=\(before.t64 ?? 0);continued_output=\(continued.output ?? "nil");continued_t64=\(continued.t64 ?? 0);post_update_bytes=\(size);corruption_checks=passed")
}

func functionalRestartChildRead(_ path: String) async throws {
    let url = URL(fileURLWithPath: path)
    let data = try Data(contentsOf: url)
    let state = try decodeFunctionalSnapshot(data)
    let engine = try FunctionalEngine.restore(snapshot: data)
    guard try await engine.snapshot() == data,
          state.generation >= 0, state.revision > 0,
          !state.active.isEmpty, !state.temporalInputRoutes.isEmpty else {
        throw EnginePersistenceError.invalidState
    }
    let row = state.train[0]
    let first = await engine.infer(FunctionalObservation(cells: row.cells, width: row.width, start: row.start), learnTokens: false)
    guard first.output == row.evaluatorAnswer, first.selected != nil else { throw EnginePersistenceError.invalidState }
    let continuedRows = makeFunctionalRows(count: 48, seed: 0x46554e4350524f43, width: 9, height: 7,
                                           start: GridPosition(x: 3, y: 2), delta: GridPosition(x: 2, y: 1))
    let newEvidence = await engine.observeAndDevelop(continuedRows)
    let development = await engine.evolve()
    let row2 = state.validation[0]
    let continued = await engine.infer(FunctionalObservation(cells: row2.cells, width: row2.width, start: row2.start), learnTokens: false)
    guard continued.output == row2.evaluatorAnswer else { throw EnginePersistenceError.invalidState }
    let next = try await engine.snapshot()
    let nextURL = url.deletingLastPathComponent().appendingPathComponent("process_b_continued.phfe")
    try next.write(to: nextURL, options: .atomic)
    let bytes = (try FileManager.default.attributesOfItem(atPath: nextURL.path)[.size] as? NSNumber)?.intValue ?? -1
    guard bytes == next.count else { throw EnginePersistenceError.invalidState }
    print("output=\(first.output!);route=\(first.selected!);active=\(state.active.count);archive=\(state.archive.count);generation=\(state.generation);revision=\(state.revision);temporal_routes=\(state.temporalInputRoutes.count);continued=\(continued.output!);continued_correct=true;new_evidence=\(continuedRows.count);new_selected=\(newEvidence.selected);copied=\(development.copied);new_combinations=\(development.combined);accepted=\(development.accepted);updated_bytes=\(bytes)")
}

func functionalRestartChildWrite(_ path: String) async throws {
    let train = makeFunctionalRows(count: 96, seed: 0x46554e4354524149, width: 7, height: 6,
                                   start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let validation = makeFunctionalRows(count: 48, seed: 0x46554e4356414c49, width: 7, height: 6,
                                        start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let third = makeFunctionalRows(count: 24, seed: 0x46554e4354484952, width: 7, height: 6,
                                   start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let sealed = makeFunctionalRows(count: 128, seed: 0x46554e435345414c, width: 7, height: 6,
                                    start: GridPosition(x: 1, y: 1), delta: GridPosition(x: 2, y: 1))
    let engine = FunctionalEngine(train: train, validation: validation, third: third)
    _ = await engine.develop()
    for row in train { _ = await engine.infer(FunctionalObservation(cells: row.cells, width: row.width, start: row.start)) }
    let prediction = await engine.infer(FunctionalObservation(cells: sealed[0].cells, width: sealed[0].width, start: sealed[0].start), learnTokens: false)
    let learning = Task { await engine.evolve() }
    _ = await learning.value
    let data = try await engine.snapshot()
    try data.write(to: URL(fileURLWithPath: path), options: .atomic)
    let state = try decodeFunctionalSnapshot(data)
    print("writer_bytes=\(data.count);output=\(prediction.output.map(String.init) ?? "nil");route=\(prediction.selected ?? "nil");generation=\(state.generation);active=\(state.active.count);archive=\(state.archive.count)")
}

func verifyFunctionalIndependentRestart(root: URL, expectedOutput: UInt8?, expectedRoute: String?) throws -> String {
    let url = root.appendingPathComponent("restart/process_a.phfe")
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let writer = try runChild("--functional-restart-writer", url.path)
    guard writer.status == 0,
          writer.output.contains("output=\(expectedOutput.map(String.init) ?? "nil")"),
          writer.output.contains("route=\(expectedRoute ?? "nil")") else {
        throw EnginePersistenceError.invalidState
    }
    let reader = try runChild("--functional-restart-reader", url.path)
    guard reader.status == 0,
          reader.output.contains("output=\(expectedOutput.map(String.init) ?? "nil")"),
          reader.output.contains("route=\(expectedRoute ?? "nil")") else {
        throw EnginePersistenceError.invalidState
    }
    return "PHFE Process A independently initialized, developed, inferred, evolved, saved \((try Data(contentsOf: url)).count) bytes, and exited. Process B restored byte-identically, reproduced output/route, continued inference/evolution, and saved new state.\nA: \(writer.output.trimmingCharacters(in: .whitespacesAndNewlines))\nB: \(reader.output.trimmingCharacters(in: .whitespacesAndNewlines))"
}

func independentRestartExperiment(root: URL) async throws -> String {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let state = root.appendingPathComponent("process_a.phse")
    let writer = try runChild("--restart-writer", state.path)
    guard writer.status == 0 else { throw EnginePersistenceError.invalidState }
    let reader = try runChild("--restart-reader", state.path)
    guard reader.status == 0 else { throw EnginePersistenceError.invalidState }

    let uninterrupted = Engine(Evidence(train: dataset("restart-train", 6),
                                        check: dataset("restart-valid", 4),
                                        third: dataset("restart-third", 3)))
    let before = await uninterrupted.answer("ileri|persisted-left|persisted-right")
    guard await uninterrupted.learn(before) else { throw EnginePersistenceError.invalidState }
    let expected = await uninterrupted.answer("ileri|persisted-left|persisted-right", learnTokens: false)
    guard reader.output.contains("output=\(expected.output ?? "nil")"),
          reader.output.contains("t64=\(expected.t64 ?? 0)") else { throw EnginePersistenceError.invalidState }
    let initialBytes = (try FileManager.default.attributesOfItem(atPath: state.path)[.size] as? NSNumber)?.intValue ?? -1
    return "Process A exited after writing \(initialBytes) bytes. Independent Process B restored representation IDs, temporal routes, active/archive structures and evolution history; output and T64 match uninterrupted execution. Process B continued with new observations and saved updated state. Corrupt/truncated data rejected.\nA: \(writer.output.trimmingCharacters(in: .whitespacesAndNewlines))\nB: \(reader.output.trimmingCharacters(in: .whitespacesAndNewlines))"
}

private func runChild(_ mode: String, _ path: String) throws -> (status: Int32, output: String) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: CommandLine.arguments[0])
    process.arguments = [mode, path]
    let pipe = Pipe(); process.standardOutput = pipe; process.standardError = pipe
    try process.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return (process.terminationStatus, String(decoding: data, as: UTF8.self))
}
