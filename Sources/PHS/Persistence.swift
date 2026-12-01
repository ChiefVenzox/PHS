import CryptoKit
import Foundation

struct CompositionRecord: Codable, Equatable, Sendable {
    let id: UInt32
    let left: UInt32
    let right: UInt32
}
struct TemporalRecord: Codable, Equatable, Sendable {
    let id: UInt32
    let time: UInt64
}
struct TokenizerPersistentState: Codable, Sendable {
    let compositions: [CompositionRecord]
    let temporalRoutes: [TemporalRecord]
    let clock: UInt64
}

enum EvolutionOutcome: String, Codable, Sendable { case accepted, rejected }
struct EvolutionRecord: Codable, Sendable {
    let generation: Int
    let revision: Int
    let outcome: EvolutionOutcome
    let candidate: Path?
    let score: Score?
    let validationPacked: UInt64?
    let usedThirdValidation: Bool?
    let reason: String
}
struct EnginePersistentState: Codable, Sendable {
    let tokenizer: TokenizerPersistentState
    let directionalDefinitions: [DirectionalOperatorDefinition]
    let active: [Path]
    let archive: [[Path]]
    let generation: Int
    let revision: Int
    let evidence: Evidence
    let evolutionRecords: [EvolutionRecord]
}

enum EnginePersistenceError: Error, Equatable {
    case malformed
    case unsupportedVersion
    case checksumMismatch
    case invalidState
    case unavailableBackend
}

func appendEngineInteger<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
    var value = value.bigEndian
    data.append(contentsOf: withUnsafeBytes(of: &value) { Array($0) })
}

func encodeEngineSnapshot(_ state: EnginePersistentState) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    let payload = try encoder.encode(state)
    var result = Data([0x50, 0x48, 0x53, 0x45]) // PHSE, experimental engine envelope
    appendEngineInteger(UInt16(1), to: &result)
    appendEngineInteger(UInt64(payload.count), to: &result)
    result.append(payload)
    result.append(contentsOf: SHA256.hash(data: payload))
    return result
}

func decodeEngineSnapshot(_ data: Data) throws -> EnginePersistentState {
    guard data.count >= 46, Array(data.prefix(4)) == [0x50, 0x48, 0x53, 0x45] else {
        throw EnginePersistenceError.malformed
    }
    let version = data[4..<6].reduce(UInt16(0)) { ($0 << 8) | UInt16($1) }
    guard version == 1 else { throw EnginePersistenceError.unsupportedVersion }
    let payloadLength = data[6..<14].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
    guard let count = Int(exactly: payloadLength), count <= data.count - 46,
          count == data.count - 46 else { throw EnginePersistenceError.malformed }
    let payload = Data(data[14..<(14 + count)])
    let expected = Data(data[(14 + count)..<(14 + count + 32)])
    let actual = Data(SHA256.hash(data: payload))
    guard expected == actual else { throw EnginePersistenceError.checksumMismatch }
    let state: EnginePersistentState
    do { state = try JSONDecoder().decode(EnginePersistentState.self, from: payload) }
    catch { throw EnginePersistenceError.malformed }
    guard state.generation >= 0, state.revision >= 0, !state.active.isEmpty,
          state.directionalDefinitions == experimentalGridOperators,
          Set(state.active.map(\.name)).count == state.active.count,
          [state.evidence.train, state.evidence.check, state.evidence.third]
            .allSatisfy({ !$0.isEmpty && $0.count <= 1000 }),
          state.tokenizer.clock <= UInt64(UInt32.max),
          state.evidence.backend != .gpu || Compute.gpuAvailable else {
        throw state.evidence.backend == .gpu && !Compute.gpuAvailable
            ? EnginePersistenceError.unavailableBackend : EnginePersistenceError.invalidState
    }
    return state
}

func wholeEnginePersistenceExperiment(root: URL) async throws -> (status: String, bytes: Int, filesystemBytes: Int) {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let evidence = Evidence(train: dataset("persist-train", 6),
                            check: dataset("persist-valid", 4),
                            third: dataset("persist-third", 3))
    let engine = Engine(evidence)
    let first = await engine.answer("ileri|before|after")
    guard await engine.learn(first) else { throw EnginePersistenceError.invalidState }
    guard !(await engine.learn(first)) else { throw EnginePersistenceError.invalidState }

    let bytes = try await engine.snapshotData()
    let file = root.appendingPathComponent("whole_engine.phse")
    try bytes.write(to: file, options: .atomic)
    let disk = try Data(contentsOf: file)
    let filesystemBytes = (try FileManager.default.attributesOfItem(atPath: file.path)[.size] as? NSNumber)?.intValue ?? -1
    guard filesystemBytes == bytes.count else { throw EnginePersistenceError.invalidState }
    let restored = try Engine.restore(snapshot: disk)
    let restoredBytes = try await restored.snapshotData()
    guard restoredBytes == bytes,
          await restored.active == engine.active,
          await restored.archive == engine.archive,
          await restored.generation == engine.generation,
          await restored.evolutionRecords.count == engine.evolutionRecords.count else {
        throw EnginePersistenceError.invalidState
    }

    let beforeRestart = await engine.answer("ileri|before|after", learnTokens: false)
    let afterRestart = await restored.answer("ileri|before|after", learnTokens: false)
    guard beforeRestart.output == afterRestart.output,
          beforeRestart.t64 == afterRestart.t64 else { throw EnginePersistenceError.invalidState }

    do { _ = try Engine.restore(snapshot: Data(disk.dropLast())); throw EnginePersistenceError.invalidState }
    catch EnginePersistenceError.malformed { }
    var corrupt = disk
    corrupt[corrupt.index(corrupt.startIndex, offsetBy: 20)] ^= 0x01
    do { _ = try Engine.restore(snapshot: corrupt); throw EnginePersistenceError.invalidState }
    catch EnginePersistenceError.checksumMismatch { }

    let concurrent = Engine(evidence)
    let concurrentAnswer = await concurrent.answer("ileri|before|after")
    let learningTask = Task { await concurrent.learn(concurrentAnswer) }
    let inferenceTask = Task { await concurrent.answer("ileri|during|update", learnTokens: false) }
    await concurrent.observe(Evidence(train: dataset("new-train", 2),
                                      check: dataset("new-valid", 2),
                                      third: dataset("new-third", 2)))
    let interleavedAnswer = await inferenceTask.value
    let staleCommit = await learningTask.value
    guard interleavedAnswer.output != nil, !staleCommit,
          await concurrent.generation == 0,
          await concurrent.evolutionRecords.last?.outcome == .rejected else {
        throw EnginePersistenceError.invalidState
    }

    return ("save/restore deterministic in-process; accepted and rejected records retained; inference interleaved with observation; stale commit rejected; truncated and corrupted snapshots rejected", disk.count, filesystemBytes)
}
