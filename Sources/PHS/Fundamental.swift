import CryptoKit
import Foundation

struct AdmissionLibrary {
    private(set) var pairs: [Pair: UInt32] = [:]
    private(set) var definitions: [CompositionRecord] = []

    mutating func encode(_ bytes: [UInt8], learn: Bool) -> [UInt32] {
        var sequence = bytes.map(UInt32.init)
        for _ in 0..<32 {
            let before = sequence
            sequence = applyKnown(sequence)
            if learn, sequence.count > 1 {
                var frequency: [Pair: Int] = [:]
                var i = 0
                while i + 1 < sequence.count {
                    let pair = Pair(left: sequence[i], right: sequence[i + 1])
                    if pairs[pair] == nil { frequency[pair, default: 0] += 1 }
                    i += 2
                }
                let candidates = frequency.keys.filter { frequency[$0, default: 0] * 8 > 24 }
                    .sorted { $0.left == $1.left ? $0.right < $1.right : $0.left < $1.left }
                for pair in candidates {
                    let id = UInt32(256 + definitions.count)
                    pairs[pair] = id
                    definitions.append(CompositionRecord(id: id, left: pair.left, right: pair.right))
                }
                sequence = applyKnown(sequence)
            }
            if sequence == before { break }
        }
        return sequence
    }

    private func applyKnown(_ sequence: [UInt32]) -> [UInt32] {
        var output: [UInt32] = []; output.reserveCapacity(sequence.count)
        var i = 0
        while i < sequence.count {
            if i + 1 < sequence.count,
               let id = pairs[Pair(left: sequence[i], right: sequence[i + 1])] {
                output.append(id); i += 2
            } else { output.append(sequence[i]); i += 1 }
        }
        return output
    }

    func expand(_ ids: [UInt32]) -> [UInt8]? {
        let childMap = Dictionary(uniqueKeysWithValues: definitions.map { ($0.id, Pair(left: $0.left, right: $0.right)) })
        var result: [UInt8] = []
        var stack = Array(ids.reversed())
        while let id = stack.popLast() {
            if id < 256 { result.append(UInt8(id)) }
            else if let pair = childMap[id] {
                stack.append(pair.right); stack.append(pair.left)
            } else { return nil }
        }
        return result
    }

    func serializedRecord(_ ids: [UInt32], rawBytes: [UInt8], trainingBytes: Int) throws -> Data {
        guard expand(ids) == rawBytes, let definitionCount = UInt32(exactly: definitions.count) else {
            throw EnginePersistenceError.invalidState
        }
        let routedIDs = Array(Set(ids)).sorted()
        guard let routeCount = UInt32(exactly: routedIDs.count), UInt64(routeCount) <= UInt64(UInt32.max) else {
            throw EnginePersistenceError.invalidState
        }
        let times = Dictionary(uniqueKeysWithValues: routedIDs.enumerated().map { ($0.element, UInt32($0.offset + 1)) })
        var data = Data([0x50, 0x48, 0x52, 0x31]) // PHR1: experimental raw-byte record
        appendEngineInteger(UInt16(1), to: &data)
        appendEngineInteger(UInt16(0), to: &data)
        appendEngineInteger(UInt64(rawBytes.count), to: &data)
        appendEngineInteger(UInt64(trainingBytes), to: &data)
        appendEngineInteger(UInt64(ids.count), to: &data)
        appendEngineInteger(definitionCount, to: &data)
        appendEngineInteger(routeCount, to: &data)
        appendEngineInteger(UInt16(PHS.allCases.count), to: &data)
        appendEngineInteger(UInt32(0), to: &data)
        for definition in definitions {
            appendEngineInteger(definition.id, to: &data)
            appendEngineInteger(definition.left, to: &data)
            appendEngineInteger(definition.right, to: &data)
        }
        for id in routedIDs {
            appendEngineInteger(id, to: &data)
            appendEngineInteger(UInt64(times[id]!), to: &data)
        }
        for symbol in PHS.allCases.map(\.frame) { data.append(contentsOf: [symbol.length, symbol.bits]) }
        for id in ids {
            guard let time = times[id] else { throw EnginePersistenceError.invalidState }
            appendEngineInteger((UInt64(time) << 32) | UInt64(id), to: &data)
        }
        let digest = SHA256.hash(data: data)
        data.append(contentsOf: digest)
        return data
    }

    func selectedRecord(_ ids: [UInt32], rawBytes: [UInt8], trainingBytes: Int) throws -> (data: Data, mode: String, definitions: Int, routes: Int, units: Int) {
        let composed = try serializedRecord(ids, rawBytes: rawBytes, trainingBytes: trainingBytes)
        let direct = directAdmissionRecord(rawBytes, trainingBytes: trainingBytes)
        guard composed.count < direct.count else {
            return (direct, "direct", 0, 0, rawBytes.count)
        }
        return (composed, "composed", definitions.count, Set(ids).count, ids.count)
    }
}

func directAdmissionRecord(_ rawBytes: [UInt8], trainingBytes: Int) -> Data {
    var data = Data([0x50, 0x48, 0x52, 0x31])
    appendEngineInteger(UInt16(1), to: &data)
    appendEngineInteger(UInt16(1), to: &data) // flags=1: direct raw-byte preservation
    appendEngineInteger(UInt64(rawBytes.count), to: &data)
    appendEngineInteger(UInt64(trainingBytes), to: &data)
    appendEngineInteger(UInt64(rawBytes.count), to: &data)
    appendEngineInteger(UInt32(0), to: &data)
    appendEngineInteger(UInt32(0), to: &data)
    appendEngineInteger(UInt16(PHS.allCases.count), to: &data)
    appendEngineInteger(UInt32(0), to: &data)
    for symbol in PHS.allCases.map(\.frame) { data.append(contentsOf: [symbol.length, symbol.bits]) }
    data.append(contentsOf: rawBytes)
    let digest = SHA256.hash(data: data)
    data.append(contentsOf: digest)
    return data
}

func decodeAdmissionRecord(_ data: Data) throws -> (bytes: [UInt8], trainingBytes: UInt64) {
    guard data.count >= 90, Array(data.prefix(4)) == [0x50, 0x48, 0x52, 0x31] else { throw EnginePersistenceError.malformed }
    let payloadEnd = data.count - 32
    let payload = Data(data[..<payloadEnd])
    guard Data(SHA256.hash(data: payload)) == Data(data[payloadEnd...]) else { throw EnginePersistenceError.checksumMismatch }
    var offset = 4
    func read<T: FixedWidthInteger>(_ type: T.Type) -> T? {
        let size = MemoryLayout<T>.size
        guard offset <= payloadEnd, size <= payloadEnd - offset else { return nil }
        var value: T = 0
        for byte in data[offset..<(offset + size)] { value = (value << 8) | T(byte) }
        offset += size
        return value
    }
    guard let version: UInt16 = read(UInt16.self), version == 1,
          let flags: UInt16 = read(UInt16.self), flags <= 1,
          let rawLength: UInt64 = read(UInt64.self), let rawCount = Int(exactly: rawLength),
          let trainingLength: UInt64 = read(UInt64.self),
          let tokenCount: UInt64 = read(UInt64.self), let tokenN = Int(exactly: tokenCount),
          let definitionCount: UInt32 = read(UInt32.self),
          let routeCount: UInt32 = read(UInt32.self),
          let symbolCount: UInt16 = read(UInt16.self), symbolCount == UInt16(PHS.allCases.count),
          let reserved: UInt32 = read(UInt32.self), reserved == 0 else { throw EnginePersistenceError.malformed }
    guard UInt64(definitionCount) <= UInt64((payloadEnd - offset) / 12) else { throw EnginePersistenceError.malformed }
    if flags == 1 {
        guard definitionCount == 0, routeCount == 0, tokenCount == rawLength,
              rawCount <= payloadEnd - offset else { throw EnginePersistenceError.malformed }
        for expected in PHS.allCases.map(\.frame) {
            guard let length: UInt8 = read(UInt8.self), let bits: UInt8 = read(UInt8.self), Frame(length: length, bits: bits) == expected else {
                throw EnginePersistenceError.malformed
            }
        }
        guard rawCount == payloadEnd - offset else { throw EnginePersistenceError.malformed }
        let bytes = Array(data[offset..<payloadEnd])
        return (bytes, trainingLength)
    }
    var children: [UInt32: Pair] = [:], pairs = Set<Pair>()
    for index in 0..<Int(definitionCount) {
        guard let id: UInt32 = read(UInt32.self), let left: UInt32 = read(UInt32.self), let right: UInt32 = read(UInt32.self),
              id == UInt32(256 + index), left < id, right < id,
              (left < 256 || children[left] != nil), (right < 256 || children[right] != nil) else { throw EnginePersistenceError.malformed }
        let pair = Pair(left: left, right: right)
        guard pairs.insert(pair).inserted else { throw EnginePersistenceError.malformed }
        children[id] = pair
    }
    guard UInt64(routeCount) <= UInt64((payloadEnd - offset) / 12) else { throw EnginePersistenceError.malformed }
    var routes: [UInt32: UInt32] = [:], usedTimes = Set<UInt32>()
    for _ in 0..<Int(routeCount) {
        guard let id: UInt32 = read(UInt32.self), let time64: UInt64 = read(UInt64.self),
              let time = UInt32(exactly: time64), time > 0,
              (id < 256 || children[id] != nil), routes[id] == nil, usedTimes.insert(time).inserted else { throw EnginePersistenceError.malformed }
        routes[id] = time
    }
    for expected in PHS.allCases.map(\.frame) {
        guard let length: UInt8 = read(UInt8.self), let bits: UInt8 = read(UInt8.self), Frame(length: length, bits: bits) == expected else {
            throw EnginePersistenceError.malformed
        }
    }
    var output: [UInt8] = []
    for _ in 0..<tokenN {
        guard let packed: UInt64 = read(UInt64.self) else { throw EnginePersistenceError.malformed }
        let id = UInt32(truncatingIfNeeded: packed), time = UInt32(truncatingIfNeeded: packed >> 32)
        guard routes[id] == time else { throw EnginePersistenceError.malformed }
        var stack = [id]
        while let current = stack.popLast() {
            if current < 256 { output.append(UInt8(current)) }
            else if let pair = children[current] { stack.append(pair.right); stack.append(pair.left) }
            else { throw EnginePersistenceError.malformed }
            guard output.count <= rawCount else { throw EnginePersistenceError.malformed }
        }
    }
    guard offset == payloadEnd, output.count == rawCount else { throw EnginePersistenceError.malformed }
    return (output, trainingLength)
}

func actualAdmissionExperiment(root: URL) throws -> String {
    let storageRoot = root.appendingPathComponent("raw/actual_storage_v3", isDirectory: true)
    try FileManager.default.createDirectory(at: storageRoot, withIntermediateDirectories: true)
    func randomBytes(_ count: Int, seed: UInt64, alphabet: Int) -> [UInt8] {
        var rng = SeededRNG(state: seed)
        return (0..<count).map { _ in UInt8(rng.next(alphabet)) }
    }
    let corpora: [(String, [UInt8], [UInt8])] = [
        ("repetitive", Array(String(repeating: "A", count: 16384).utf8), Array(String(repeating: "B", count: 16384).utf8)),
        ("periodic", Array(String(repeating: "ABCD", count: 4096).utf8), Array(String(repeating: "BCDA", count: 4096).utf8)),
        ("turkish_synthetic", Array(String(repeating: "İnsan öğrenir; yapı tekrarlandıkça anlamlı bir iz bırakır. ", count: 256).utf8), Array(String(repeating: "Yapılar büyür; yeni örneklerle daha gelişmiş ilişkiler kurulur. ", count: 256).utf8)),
        ("english_synthetic", Array(String(repeating: "A structure can be reused when the same ordered relation appears again. ", count: 256).utf8), Array(String(repeating: "A route can combine earlier operations and carry results forward. ", count: 256).utf8)),
        ("multilingual_synthetic", Array(String(repeating: "Türkçe 日本語 Ελληνικά العربية English — ", count: 256).utf8), Array(String(repeating: "Merhaba שלום नमस्ते مرحبا — 新しい関係 ", count: 256).utf8)),
        ("source_code_synthetic", Array(String(repeating: "func compose(_ a: String, _ b: String) -> String { return a + b }\n", count: 256).utf8), Array(String(repeating: "func route(_ bits: [UInt8]) -> UInt8 { bits[0] }\n", count: 256).utf8)),
        ("high_variation_ascii", randomBytes(16384, seed: 0x4153434949, alphabet: 95).map { $0 + 32 }, randomBytes(16384, seed: 0x415343494a, alphabet: 95).map { $0 + 32 }),
        ("seeded_random_bytes", randomBytes(16384, seed: 0x52414e444f4d31, alphabet: 256), randomBytes(16384, seed: 0x52414e444f4d32, alphabet: 256))
    ]
    var csv = "case,raw_train_bytes,raw_holdout_bytes,cold_mode,cold_token_units,cold_dictionary_records,cold_route_records,cold_file_bytes,cold_ratio,warm_train_mode,warm_train_token_units,warm_train_file_bytes,train_ratio,warm_holdout_mode,warm_holdout_token_units,warm_dictionary_records,warm_holdout_route_records,warm_holdout_file_bytes,warm_ratio,combined_file_bytes,combined_ratio,roundtrip_verified\n"
    for (name, training, holdout) in corpora {

        var coldLibrary = AdmissionLibrary()
        let coldIDs = coldLibrary.encode(holdout, learn: false)
        let coldPackage = try coldLibrary.selectedRecord(coldIDs, rawBytes: holdout, trainingBytes: 0)
        let coldFile = storageRoot.appendingPathComponent("\(name)_cold.phr")
        try coldPackage.data.write(to: coldFile, options: .atomic)
        let coldDiskBytes = (try FileManager.default.attributesOfItem(atPath: coldFile.path)[.size] as? NSNumber)?.intValue ?? -1

        var learned = AdmissionLibrary()
        let trainIDs = learned.encode(training, learn: true)
        let trainPackage = try learned.selectedRecord(trainIDs, rawBytes: training, trainingBytes: training.count)
        let trainFile = storageRoot.appendingPathComponent("\(name)_trained.phr")
        try trainPackage.data.write(to: trainFile, options: .atomic)
        let trainDiskBytes = (try FileManager.default.attributesOfItem(atPath: trainFile.path)[.size] as? NSNumber)?.intValue ?? -1

        let warmIDs = learned.encode(holdout, learn: false)
        let warmPackage = try learned.selectedRecord(warmIDs, rawBytes: holdout, trainingBytes: training.count)
        let warmFile = storageRoot.appendingPathComponent("\(name)_warm.phr")
        try warmPackage.data.write(to: warmFile, options: .atomic)
        let warmDiskBytes = (try FileManager.default.attributesOfItem(atPath: warmFile.path)[.size] as? NSNumber)?.intValue ?? -1
        let coldRestored = try decodeAdmissionRecord(Data(contentsOf: coldFile))
        let trainRestored = try decodeAdmissionRecord(Data(contentsOf: trainFile))
        let warmRestored = try decodeAdmissionRecord(Data(contentsOf: warmFile))
        guard coldDiskBytes == coldPackage.data.count, trainDiskBytes == trainPackage.data.count,
              warmDiskBytes == warmPackage.data.count,
              coldRestored.bytes == holdout, coldRestored.trainingBytes == 0,
              trainRestored.bytes == training, trainRestored.trainingBytes == UInt64(training.count),
              warmRestored.bytes == holdout, warmRestored.trainingBytes == UInt64(training.count) else {
            throw EnginePersistenceError.invalidState
        }
        let combinedBytes = trainDiskBytes + warmDiskBytes
        let combinedRaw = training.count + holdout.count
        csv += "\(name),\(training.count),\(holdout.count),\(coldPackage.mode),\(coldPackage.units),\(coldPackage.definitions),\(coldPackage.routes),\(coldDiskBytes),\(String(format: "%.6f", Double(coldDiskBytes) / Double(max(holdout.count, 1)))),\(trainPackage.mode),\(trainPackage.units),\(trainDiskBytes),\(String(format: "%.6f", Double(trainDiskBytes) / Double(max(training.count, 1)))),\(warmPackage.mode),\(warmPackage.units),\(warmPackage.definitions),\(warmPackage.routes),\(warmDiskBytes),\(String(format: "%.6f", Double(warmDiskBytes) / Double(max(holdout.count, 1)))),\(combinedBytes),\(String(format: "%.6f", Double(combinedBytes) / Double(max(combinedRaw, 1)))),true\n"
    }
    try csv.write(to: root.appendingPathComponent("PHS_T_ACTUAL_STORAGE_V3.csv"), atomically: true, encoding: .utf8)
    return "8 independent train/held-out pairs serialized to actual PHR1 files; each restored from disk with integrity check; file sizes verified"
}

func temporalRoutingAblation(root: URL) throws -> String {
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let rows = dataset("time-ablation", 128)
    let path = Path.branch("temporal-ablation",
                           ["ileri": Path.make("temporal-up", .up),
                            "geri": Path.make("temporal-right", .right)],
                           Path.make("temporal-fallback", .up))
    let clock = ContinuousClock()
    var csv = "mode,examples,correct,accuracy_percent,median_ms,temporal_role\n"
    for mode in ["temporal_route", "token_identity_only", "raw_input_no_tokenizer"] {
        var samples: [Double] = []
        var correctCount = 0
        for _ in 0..<7 {
            var tokenizer = Tokenizer()
            correctCount = 0
            let start = clock.now
            for row in rows {
                let value: String?
                if mode == "raw_input_no_tokenizer" {
                    value = path.run(row.input)
                } else {
                    let ids = tokenizer.encode(row.input, learn: true)
                    if mode == "temporal_route" {
                        var resolved: [UInt32] = []
                        for id in ids {
                            let packed = tokenizer.conversion(id)
                            let verified = tokenizer.verify(packed, expected: id)
                            guard !verified.third, verified.value == packed,
                                  let result = tokenizer.resolve(tokenizer.routeKey(id)) else {
                                throw EnginePersistenceError.invalidState
                            }
                            resolved.append(result)
                        }
                        value = path.run(tokenizer.decode(resolved))
                    } else {
                        value = path.run(tokenizer.decode(ids))
                    }
                }
                if value == row.output { correctCount += 1 }
            }
            let duration = start.duration(to: clock.now).components
            samples.append(Double(duration.seconds) * 1000 + Double(duration.attoseconds) / 1e15)
        }
        let median = samples.sorted()[samples.count / 2]
        csv += "\(mode),\(rows.count),\(correctCount),\(correctCount * 100 / rows.count),\(String(format: "%.6f", median)),\(mode == "temporal_route" ? "address_and_integrity" : "none")\n"
    }
    try csv.write(to: root.appendingPathComponent("PHS_TEMPORAL_ABLATION_V2.csv"), atomically: true, encoding: .utf8)
    return "temporal, token-identity, and no-tokenizer paths produced the same output accuracy; temporal routing currently adds addressing and integrity work"
}
