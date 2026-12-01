import Foundation
#if PHS_MLX && canImport(MLX)
import MLX
#endif

enum Compute: String, Sendable, Codable {
    case cpu, gpu
    static var gpuAvailable: Bool {
        #if PHS_MLX && canImport(MLX)
        true // compiled in; runtime Metal availability is checked by the actual parity run
        #else
        false
        #endif
    }
    // Each row is a path; columns are match flags (0 or 1). No MLX learning/optimizer.
    func counts(_ flags: [Int32], rows: Int, columns: Int) -> [Int] {
        precondition(rows > 0 && columns > 0 && columns <= Int(Int32.max))
        precondition(flags.count == rows * columns)
        switch self {
        case .cpu:
            var result = [Int](repeating: 0, count: rows)
            for i in 0..<rows {
                for j in 0..<columns { result[i] += Int(flags[i * columns + j]) }
            }
            return result
        case .gpu:
            #if PHS_MLX && canImport(MLX)
            let input = MLXArray(flags, [rows, columns])
            let output = input.sum(axis: 1, stream: .gpu)
            // Materialization waits for the GPU: timing includes the actual work.
            return output.asArray(Int32.self).map(Int.init)
            #else
            preconditionFailure("GPU backend not built; use PHS_MLX=1 with Xcode on macOS")
            #endif
        }
    }
}
