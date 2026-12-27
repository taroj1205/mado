public import AppCore
public import AppKit

public final class HotKeyStepView: NSStackView {
    private static let gap: CGFloat = 10

    public var onCommandSpace: (() -> Void)?
    public var onRecord: ((NSView) -> Void)?

    let key = HotKeyButton()
    let commandSpace = ChoiceCard(
        symbol: "command", tint: .systemBlue, title: "⌘Space",
        detail: "Take it over from Spotlight. Mado shows you how.", accessory: nil)
    let another: ChoiceCard

    public init() {
        another = ChoiceCard(
            symbol: "keyboard", tint: .systemGray, title: "Another key",
            detail: "Record any shortcut, like ⌥Space or ⌃Space.", accessory: key)
        super.init(frame: .zero)
        orientation = .vertical
        alignment = .width
        spacing = Self.gap
        addArrangedSubview(commandSpace)
        addArrangedSubview(another)
        commandSpace.onPress = { [weak self] in self?.onCommandSpace?() }
        another.onPress = { [weak self] in self?.record() }
        key.onPress = { [weak self] in self?.record() }
        key.setAccessibilityLabel("Launcher hotkey")
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    public func show(_ shortcut: Shortcut, usesCommandSpace: Bool) {
        commandSpace.isSelected = usesCommandSpace
        another.isSelected = !usesCommandSpace
        key.shortcut = usesCommandSpace ? nil : shortcut
    }

    private func record() {
        onRecord?(key)
    }
}
