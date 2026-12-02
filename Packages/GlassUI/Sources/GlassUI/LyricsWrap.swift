import AppKit

struct LyricsWrap {
    let rects: [CGRect]
    private let starts: [LyricsPlacement.Start?]

    var height: CGFloat {
        rects.reduce(0) { $0 + $1.height }
    }

    init(_ text: String, font: NSFont, width: CGFloat, lines: Int) {
        let storage = NSTextStorage(
            attributedString: Self.string(text, font: font, color: .labelColor))
        let container = NSTextContainer(
            size: NSSize(width: max(width, 1), height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        container.maximumNumberOfLines = lines
        container.lineBreakMode = .byTruncatingTail
        let manager = NSLayoutManager()
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        let range = manager.glyphRange(for: container)
        var found: [CGRect] = []
        var spots = [LyricsPlacement.Start?](repeating: nil, count: storage.length)
        unsafe manager.enumerateLineFragments(forGlyphRange: range) { rect, used, _, glyphs, _ in
            let hidden = manager.truncatedGlyphRange(inLineFragmentForGlyphAt: glyphs.location)
            for glyph in glyphs.location..<NSMaxRange(glyphs) {
                let character = manager.characterIndexForGlyph(at: glyph)
                guard
                    manager.propertyForGlyph(at: glyph) != .null
                        || NSLocationInRange(glyph, hidden),
                    spots.indices.contains(character), spots[character] == nil
                else { continue }
                let offset = manager.location(forGlyphAt: glyph).x + rect.minX - used.minX
                spots[character] = LyricsPlacement.Start(row: found.count, offset: offset)
            }
            found.append(CGRect(x: used.minX, y: rect.minY, width: used.width, height: rect.height))
        }
        rects = found
        starts = spots
    }

    static func lineHeight(of font: NSFont) -> CGFloat {
        ceil(font.ascender - font.descender + font.leading)
    }

    static func string(_ text: String, font: NSFont, color: NSColor) -> NSAttributedString {
        NSAttributedString(
            string: text,
            attributes: [.font: font, .foregroundColor: color, .paragraphStyle: paragraph(font)])
    }

    private static func paragraph(_ font: NSFont) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.minimumLineHeight = lineHeight(of: font)
        style.maximumLineHeight = lineHeight(of: font)
        return style
    }

    func placement(widths: [CGFloat]) -> LyricsPlacement {
        LyricsPlacement(starts: starts, widths: widths)
    }
}
