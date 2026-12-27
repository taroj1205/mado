import AppKit
import Carbon.HIToolbox

final class ChoiceCard: NSView {
    private static let height: CGFloat = 60
    private static let radius: CGFloat = 12
    private static let paddingX: CGFloat = 12
    private static let gap: CGFloat = 12
    private static let textGap: CGFloat = 2
    private static let tileSize: CGFloat = 34
    private static let tileRadius: CGFloat = 8
    private static let symbolSize: CGFloat = 15
    private static let titleSize: CGFloat = 13.5
    private static let detailSize: CGFloat = 12
    private static let selectedFill = 0.16
    private static let selectedBorder = 0.7
    private static let fillAlpha = (dark: 0.05, light: 0.035)
    private static let fill = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? .white.withAlphaComponent(fillAlpha.dark) : .black.withAlphaComponent(fillAlpha.light)
    }

    var isSelected = false {
        didSet {
            check.isChecked = isSelected
            setAccessibilityValue(isSelected)
            needsDisplay = true
        }
    }
    var onPress: (() -> Void)?

    override var wantsUpdateLayer: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var canBecomeKeyView: Bool { true }
    override var focusRingMaskBounds: NSRect { bounds }

    let check = CheckCircle()

    init(symbol: String, tint: NSColor, title: String, detail: String, accessory: NSView?) {
        super.init(frame: .zero)
        wantsLayer = true
        let titleLabel = NSTextField(labelWithString: title)
        titleLabel.font = .systemFont(ofSize: Self.titleSize, weight: .semibold)
        let detailLabel = NSTextField(labelWithString: detail)
        detailLabel.font = .systemFont(ofSize: Self.detailSize)
        detailLabel.textColor = .secondaryLabelColor
        detailLabel.lineBreakMode = .byTruncatingTail
        detailLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let text = NSStackView(views: [titleLabel, detailLabel])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = Self.textGap
        let row = NSStackView(views: [Self.tile(symbol, tint: tint), text])
        row.setViews([accessory, check].compactMap(\.self), in: .trailing)
        row.spacing = Self.gap
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: Self.height),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.paddingX),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.paddingX),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        setAccessibilityElement(true)
        setAccessibilityRole(.radioButton)
        setAccessibilityLabel("\(title), \(detail)")
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    private static func tile(_ symbol: String, tint: NSColor) -> NSView {
        let tile = NSBox()
        tile.boxType = .custom
        tile.borderWidth = 0
        tile.cornerRadius = tileRadius
        tile.fillColor = tint
        tile.contentViewMargins = .zero
        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        icon.symbolConfiguration = .init(pointSize: symbolSize, weight: .semibold)
        icon.contentTintColor = .white
        icon.translatesAutoresizingMaskIntoConstraints = false
        tile.addSubview(icon)
        NSLayoutConstraint.activate([
            tile.widthAnchor.constraint(equalToConstant: tileSize),
            tile.heightAnchor.constraint(equalToConstant: tileSize),
            icon.centerXAnchor.constraint(equalTo: tile.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: tile.centerYAnchor),
        ])
        return tile
    }

    override func updateLayer() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let accent = NSColor.controlAccentColor
            layer?.backgroundColor =
                (isSelected ? accent.withAlphaComponent(Self.selectedFill) : Self.fill).cgColor
            layer?.borderColor =
                (isSelected ? accent.withAlphaComponent(Self.selectedBorder) : .separatorColor)
                .cgColor
        }
        layer?.borderWidth = 1
        layer?.cornerRadius = Self.radius
        layer?.cornerCurve = .continuous
    }

    override func acceptsFirstMouse(for _: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with _: NSEvent) {
        onPress?()
    }

    override func keyDown(with event: NSEvent) {
        if Int(event.keyCode) == kVK_Space {
            onPress?()
        } else {
            super.keyDown(with: event)
        }
    }

    override func drawFocusRingMask() {
        NSBezierPath(roundedRect: bounds, xRadius: Self.radius, yRadius: Self.radius).fill()
    }

    override func accessibilityPerformPress() -> Bool {
        onPress?()
        return true
    }
}
