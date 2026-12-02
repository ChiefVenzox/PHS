import Darwin
import Foundation

// Synthetic dependency-index measurement. This is graph infrastructure, not learning.
private final class GDependencyIndex {
    private var dependents: [[Int]]
    private var marks: [UInt32]
    private var stamp: UInt32 = 0
    private(set) var relationshipCount = 0
    init(units: Int, degree: Int) {
        precondition(units >= 2 && degree >= 1)
        dependents = Array(repeating: [], count: units)
        marks = Array(repeating: 0, count: units)
        for i in 0..<units {
            for offset in 1...degree where i + offset < units {
                dependents[i].append(i + offset)
                relationshipCount += 1
            }
        }
        if units == 100_000 && degree == 10 {
            for extra in 11...65 { dependents[0].append(extra); relationshipCount += 1 }
        }
    }
    struct Traversal { let visited: Int; let inspected: Int; let queueBytes: Int }
    func affected(from origin: Int) -> Traversal {
        stamp &+= 1
        if stamp == 0 { marks = Array(repeating: 0, count: marks.count); stamp = 1 }
        var queue = [origin]
        marks[origin] = stamp
        var cursor = 0, inspected = 0
        while cursor < queue.count {
            let node = queue[cursor]; cursor += 1
            for dependent in dependents[node] {
                inspected += 1
                if marks[dependent] != stamp {
                    marks[dependent] = stamp
                    queue.append(dependent)
                }
            }
        }
        return Traversal(visited: queue.count, inspected: inspected,
                         queueBytes: queue.capacity * MemoryLayout<Int>.size)
    }
    var lowerBoundStorageBytes: Int {
        relationshipCount * MemoryLayout<Int>.size + marks.count * MemoryLayout<UInt32>.size
    }
    func toggleBatch(start: Int, count: Int, alternate: Bool, degree: Int) {
        for offset in 0..<count {
            let source = start + offset / degree
            let slot = offset % degree
            let target = source + slot + (alternate ? 11 : 1)
            precondition(source >= 0 && source < dependents.count && target < dependents.count)
            dependents[source][slot] = target
        }
    }
}

func graphScalingExperiment(root: URL) throws -> String {
    var csv = "units,relationships,pattern,direct_region,affected_units,transitive_dependencies,relationships_inspected,median_ms,p95_ms,min_ms,max_ms,temporary_queue_capacity_bytes,index_payload_lower_bound_bytes,peak_rss_bytes,samples\n"
    var modificationCSV = "units,relationships,modified_relationships,affected_units,relationships_inspected,median_edit_ms,p95_edit_ms,median_invalidation_ms,peak_rss_bytes,samples,classification\n"
    var finalLocal = 0, finalGlobal = 0
    for size in [100, 1_000, 10_000, 100_000] {
        let degree = size == 100_000 ? 10 : 1
        let index = GDependencyIndex(units: size, degree: degree)
        let localDistances = size == 100_000 ? [1, 3, 10, 100] : [3]
        for distance in localDistances {
            let origin = max(0, size - distance - 1)
            var samples: [Double] = [], measured: GDependencyIndex.Traversal?
            for _ in 0..<11 {
                let start = ContinuousClock.now
                let trace = index.affected(from: origin)
                samples.append(graphMilliseconds(start.duration(to: .now)))
                measured = trace
            }
            let sorted = samples.sorted(), trace = measured!
            var usage = rusage(); getrusage(RUSAGE_SELF, &usage)
            csv += "\(size),\(index.relationshipCount),local,1,\(trace.visited),\(trace.visited - 1),\(trace.inspected),\(sorted[5]),\(sorted[10]),\(sorted[0]),\(sorted[10]),\(trace.queueBytes),\(index.lowerBoundStorageBytes),\(usage.ru_maxrss),11\n"
            if size == 100_000 && distance == 3 { finalLocal = trace.inspected }
        }
        for modified in [1, 3, 10, 100] where modified <= size / 2 {
            let startIndex = size - 200 > 0 ? size - 200 : size - 40
            let source = startIndex
            var editSamples: [Double] = [], invalidationSamples: [Double] = []
            var trace: GDependencyIndex.Traversal?
            for _ in 0..<11 {
                let begin = ContinuousClock.now
                index.toggleBatch(start: startIndex, count: modified, alternate: true, degree: degree)
                editSamples.append(graphMilliseconds(begin.duration(to: .now)))
                let affectedBegin = ContinuousClock.now
                trace = index.affected(from: source)
                invalidationSamples.append(graphMilliseconds(affectedBegin.duration(to: .now)))
                index.toggleBatch(start: startIndex, count: modified, alternate: false, degree: degree)
            }
            let edits = editSamples.sorted(), traversals = invalidationSamples.sorted()
            var usage = rusage(); getrusage(RUSAGE_SELF, &usage)
            modificationCSV += "\(size),\(index.relationshipCount),\(modified),\(trace!.visited),\(trace!.inspected),\(edits[5]),\(edits[10]),\(traversals[5]),\(usage.ru_maxrss),11,graph_index_only_not_learning\n"
        }
        var samples: [Double] = [], measured: GDependencyIndex.Traversal?
        for _ in 0..<11 {
            let start = ContinuousClock.now
            let trace = index.affected(from: 0)
            samples.append(graphMilliseconds(start.duration(to: .now)))
            measured = trace
        }
        let sorted = samples.sorted(), trace = measured!
        var usage = rusage(); getrusage(RUSAGE_SELF, &usage)
        csv += "\(size),\(index.relationshipCount),high_fanout,1,\(trace.visited),\(trace.visited - 1),\(trace.inspected),\(sorted[5]),\(sorted[10]),\(sorted[0]),\(sorted[10]),\(trace.queueBytes),\(index.lowerBoundStorageBytes),\(usage.ru_maxrss),11\n"
        if size == 100_000 { finalGlobal = trace.inspected }
    }
    try csv.write(to: root.appendingPathComponent("SCALING_RESULTS.csv"), atomically: true, encoding: .utf8)
    try modificationCSV.write(to: root.appendingPathComponent("LOCAL_MODIFICATIONS.csv"), atomically: true, encoding: .utf8)
    return "dependency_index_local_inspected=\(finalLocal);high_fanout_inspected=\(finalGlobal)"
}

func graphMilliseconds(_ duration: Duration) -> Double {
    let value = duration.components
    return Double(value.seconds) * 1000 + Double(value.attoseconds) / 1e15
}
