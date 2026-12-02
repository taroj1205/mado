import AppCore
import CoreGraphics

struct LyricsPlacement {
    struct Start: Equatable {
        let row: Int
        let offset: CGFloat
    }

    static let even = Self(edges: [0, 1])

    private let edges: [Double]

    private init(edges: [Double]) {
        self.edges = edges
    }

    init(starts: [Start?], widths: [CGFloat]) {
        let total = Double(widths.reduce(0, +))
        guard total > 0, !starts.isEmpty else {
            self = .even
            return
        }
        let offsets = widths.reduce(into: [0.0]) { $0.append($0[$0.count - 1] + Double($1)) }
        var found: [Double] = []
        for start in starts {
            let previous = found.last ?? 0
            guard let start, widths.indices.contains(start.row) else {
                found.append(previous)
                continue
            }
            let inRow = min(max(Double(start.offset), 0), Double(widths[start.row]))
            found.append(max((offsets[start.row] + inRow) / total, previous))
        }
        edges = found + [1]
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
