import AppCore
import AppKit
import Testing

@testable import GlassUI

@MainActor
@Suite struct LyricsPlacementTests {
    private let font = NSFont.systemFont(ofSize: 20, weight: .semibold)

    private func width(_ text: String) -> CGFloat {
        NSAttributedString(string: text, attributes: [.font: font]).size().width
    }

    @Test func aLetterShareLandsOnThatLettersRealEdge() {
        let text = "Wil"
        let placement = LyricsWrap(text, font: font, width: 500, lines: 1)
            .placement(widths: [width(text)])
        #expect(abs(placement.place(1.0 / 3) - width("W") / width(text)) < 0.01)
        #expect(abs(placement.place(2.0 / 3) - width("Wi") / width(text)) < 0.01)
        #expect(placement.place(0) == 0)
        #expect(placement.place(1) == 1)
    }

    @Test func wrappedRowsAreLaidEndToEndInTheWidthsGiven() throws {
        let wrap = LyricsWrap("alpha beta", font: font, width: width("alpha "), lines: 2)
        try #require(wrap.rects.count == 2)
        let widths = wrap.rects.map { ceil($0.width) + 1 }
        let placement = wrap.placement(widths: widths)
        let second = Double(widths[0]) / Double(widths.reduce(0, +))
        #expect(abs(placement.place(6.0 / 10) - second) < 1e-9)
        #expect(placement.place(1) == 1)
    }

    @Test func lettersCutOffByTheEllipsisWaitForTheEnd() {
        let text = "a much longer line than fits"
        let shown = width("a much")
        let placement = LyricsWrap(text, font: font, width: shown, lines: 1)
            .placement(widths: [shown])
        #expect(placement.place(0.1) < placement.place(0.5))
        #expect(placement.place(0.5) == placement.place(0.9))
        #expect(placement.place(0.9) < 1)
        #expect(placement.place(1) == 1)
    }

    @Test func aSweepIsMovedOntoTheLettersButKeepsItsTiming() {
        let placement = LyricsWrap("Wil", font: font, width: 500, lines: 1)
            .placement(widths: [width("Wil")])
        let sweep = WipeSweep(
            start: 1.0 / 3, remaining: 2, ahead: [Lyrics.Step(seconds: 2, reach: 1)])
        let placed = sweep.placed(by: placement)
        #expect(placed.start == placement.place(1.0 / 3))
        #expect(placed.remaining == 2)
        #expect(placed.ahead == [Lyrics.Step(seconds: 2, reach: 1)])
    }

    @Test func lettersJoinedIntoOneGlyphShareItsWidth() {
        let text = "क्षमा"
        let placement = LyricsWrap(text, font: font, width: 500, lines: 1)
            .placement(widths: [width(text)])
        let edges = (0...5).map { placement.place(Double($0) / 5) }
        #expect(zip(edges, edges.dropFirst()).allSatisfy { $0 < $1 })
    }

    @Test func rightToLeftLinesFillEvenlyInsteadOfJumping() {
        let text = "שלום עולם"
        let placement = LyricsWrap(text, font: font, width: 500, lines: 1)
            .placement(widths: [width(text)])
        #expect(placement == .even)
        #expect(placement.place(0.5) == 0.5)
    }

    @Test func refittingWithNewLetterPositionsMovesARunningFill() {
        let wipes = WipeLines()
        let row = [CGRect(x: 0, y: 0, width: 100, height: 24)]
        let scale = { (wipes.strips[0].value(forKeyPath: "transform.scale.x") as? Double) ?? 0 }
        wipes.fit(row, placement: .even)
        wipes.run(WipeSweep(start: 0.5, remaining: 2, ahead: []), playing: false, restart: true)
        #expect(abs(scale() - 0.5) < 1e-9)
        let starts = [LyricsPlacement.Start(row: 0, offset: 0), .init(row: 0, offset: 80)]
        wipes.fit(row, placement: LyricsPlacement(starts: starts, widths: [100]))
        #expect(abs(scale() - 0.8) < 1e-9)
    }
}
