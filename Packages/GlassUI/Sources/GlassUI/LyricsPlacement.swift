import AppCore
import CoreGraphics

struct LyricsPlacement: Equatable {
    struct Start: Equatable {
        let row: Int
        let offset: CGFloat
    }

    static let even = Self(edges: [0, 1])
    private static let backstep: CGFloat = 0.5

    private let edges: [Double]

    private init(edges: [Double]) {
        self.edges = edges
    }

    init(starts: [Start?], widths: [CGFloat]) {
        let total = Double(widths.reduce(0, +))
        guard total > 0, !starts.isEmpty, Self.readsLeftToRight(starts) else {
            self = .even
            return
        }
        let offsets = widths.reduce(into: [0.0]) { $0.append($0[$0.count - 1] + Double($1)) }
        let known = starts.map { start -> Double? in
            guard let start, widths.indices.contains(start.row) else { return nil }
            let inRow = min(max(Double(start.offset), 0), Double(widths[start.row]))
            return (offsets[start.row] + inRow) / total
        }
        edges = Self.filled(known + [1])
    }

    private static func readsLeftToRight(_ starts: [Start?]) -> Bool {
        let laid = starts.compactMap(\.self)
        return zip(laid, laid.dropFirst()).allSatisfy { earlier, later in
            later.row != earlier.row || later.offset >= earlier.offset - backstep
        }
    }

    private static func filled(_ known: [Double?]) -> [Double] {
        var result: [Double] = []
        var index = 0
        while index < known.count {
            if let value = known[index] {
                result.append(max(value, result.last ?? 0))
                index += 1
                continue
            }
            let from = result.last ?? 0
            let next = known[index...].firstIndex { $0 != nil } ?? known.count - 1
            let target = max(known[next] ?? 1, from)
            let span = Double(next - index + 1)
            for step in 1..<(next - index + 1) {
                result.append(from + (target - from) * Double(step) / span)
            }
            index = next
        }
        return result
    }

    func place(_ reach: Double) -> Double {
        let last = edges.count - 1
        let point = min(max(reach, 0), 1) * Double(last)
        let lower = min(Int(point), last - 1)
        return edges[lower] + (edges[lower + 1] - edges[lower]) * (point - Double(lower))
    }
}

extension WipeSweep {
    func placed(by placement: LyricsPlacement) -> WipeSweep {
        WipeSweep(
            start: placement.place(start), remaining: remaining,
            ahead: ahead.map { step in
                Lyrics.Step(seconds: step.seconds, reach: placement.place(step.reach))
            })
    }
}
