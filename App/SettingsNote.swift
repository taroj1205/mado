import AppKit

final class SettingsNote: NSBox {
    private static let textSize: CGFloat = 12
    private static let radius: CGFloat = 10
    private static let fillAlpha: CGFloat = 0.12
    private static let borderAlpha: CGFloat = 0.45
    private static let inset: CGFloat = 12
    private static let gap: CGFloat = 8

    init(_ text: String, symbol: String) {
        super.init(frame: .zero)
        boxType = .custom
        titlePosition = .noTitle
        cornerRadius = Self.radius
        borderWidth = 1
        fillColor = .systemOrange.withAlphaComponent(Self.fillAlpha)
        borderColor = .systemOrange.withAlphaComponent(Self.borderAlpha)
        contentViewMargins = .zero
        let icon = NSImageView(
            image: NSImage(systemSymbolName: symbol, accessibilityDescription: nil) ?? NSImage())
        icon.symbolConfiguration = .init(pointSize: Self.textSize, weight: .regular)
        icon.contentTintColor = .systemOrange
        let label = WrappingLabel(text, size: Self.textSize, color: .labelColor)
        let row = NSStackView(views: [icon, label])
        row.alignment = .firstBaseline
        row.spacing = Self.gap
        row.edgeInsets = NSEdgeInsets(
            top: Self.inset, left: Self.inset, bottom: Self.inset, right: Self.inset)
        row.translatesAutoresizingMaskIntoConstraints = false
        guard let contentView else { return }
        contentView.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: contentView.topAnchor),
            row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
        ])
        setAccessibilityElement(true)
        setAccessibilityRole(.staticText)
        setAccessibilityLabel(text)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }
}
