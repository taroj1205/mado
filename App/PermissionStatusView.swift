import AppKit
import GlassUI

final class PermissionStatusView: NSStackView {
    enum State: Equatable {
        case allowed
        case needsAccess
        case notNeeded(hint: String)
    }

    private static let textSize: CGFloat = 12
    private static let buttonHeight: CGFloat = 24
    private static let dotSize: CGFloat = 7
    private static let statusWidth: CGFloat = 100
    private static let hintWidth: CGFloat = 170
    private static let gap: CGFloat = 12
    private static let dotGap: CGFloat = 6

    private let hint = WrappingLabel("", size: textSize, color: .secondaryLabelColor)
    private let button: PillButton
    private let dot = NSImageView()
    private let status = NSTextField(labelWithString: "")
    private let allow: () -> Void

    init(allow: @escaping () -> Void) {
        self.allow = allow
        button = PillButton(
            "Open System Settings", height: Self.buttonHeight, symbol: nil,
            fill: .controlAccentColor, text: .white)
        super.init(frame: .zero)
        button.target = self
        button.action = #selector(pressed)
        hint.alignment = .right
        hint.widthAnchor.constraint(lessThanOrEqualToConstant: Self.hintWidth).isActive = true
        status.font = .systemFont(ofSize: Self.textSize, weight: .semibold)
        dot.image = NSImage(systemSymbolName: "circle.fill", accessibilityDescription: nil)
        dot.symbolConfiguration = .init(pointSize: Self.dotSize, weight: .regular)
        let badge = NSStackView(views: [dot, status])
        badge.spacing = Self.dotGap
        badge.widthAnchor.constraint(equalToConstant: Self.statusWidth).isActive = true
        setViews([hint, button, badge], in: .trailing)
        spacing = Self.gap
        setHuggingPriority(.required, for: .horizontal)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    func show(_ state: State) {
        let colour: NSColor
        switch state {
        case .allowed:
            status.stringValue = "Allowed"
            colour = .systemGreen
            hint.stringValue = ""

        case .needsAccess:
            status.stringValue = "Needs access"
            colour = .systemOrange
            hint.stringValue = ""

        case .notNeeded(let text):
            status.stringValue = "Not needed"
            colour = .tertiaryLabelColor
            hint.stringValue = text
        }
        status.textColor = colour
        dot.contentTintColor = colour
        hint.isHidden = hint.stringValue.isEmpty
        button.isHidden = state != .needsAccess
        setAccessibilityValue(status.stringValue)
    }

    @objc
    private func pressed() {
        allow()
    }
}
