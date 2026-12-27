import AppKit

final class OnboardingSteps: NSStackView {
    enum State {
        case current
        case done
        case pending
    }

    private static let badgeSize: CGFloat = 20
    private static let half: CGFloat = 0.5
    private static let numberSize: CGFloat = 11
    private static let checkSize: CGFloat = 9
    private static let titleSize: CGFloat = 12.5
    private static let badgeGap: CGFloat = 7
    private static let lineWidth: CGFloat = 28
    private static let lineGap: CGFloat = 10
    private static let currentAlpha = 0.28

    private var badges: [NSBox] = []
    private var numbers: [NSTextField] = []
    private var checks: [NSImageView] = []
    private var titles: [NSTextField] = []
    private var items: [NSStackView] = []
    private(set) var states: [State] = []

    init(_ names: [String]) {
        super.init(frame: .zero)
        spacing = Self.lineGap
        for (index, name) in names.enumerated() {
            if index > 0 {
                addArrangedSubview(Self.line())
            }
            addArrangedSubview(item(name, position: index + 1))
        }
        show(current: 0)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    private static func line() -> NSView {
        let line = NSBox()
        line.boxType = .custom
        line.borderWidth = 0
        line.fillColor = .separatorColor
        NSLayoutConstraint.activate([
            line.widthAnchor.constraint(equalToConstant: lineWidth),
            line.heightAnchor.constraint(equalToConstant: 1),
        ])
        return line
    }

    private static func state(at index: Int, current: Int) -> State {
        if index < current {
            .done
        } else if index == current {
            .current
        } else {
            .pending
        }
    }

    private static func progress(_ state: State) -> String {
        switch state {
        case .done: "done"
        case .current: "current"
        case .pending: "next"
        }
    }

    func show(current: Int) {
        states = badges.indices.map { Self.state(at: $0, current: current) }
        for (index, state) in states.enumerated() {
            style(index, as: state)
        }
    }

    private func style(_ index: Int, as state: State) {
        let accent = NSColor.controlAccentColor
        badges[index].fillColor =
            switch state {
            case .done: accent
            case .current: accent.withAlphaComponent(Self.currentAlpha)
            case .pending: .quaternaryLabelColor
            }
        let colour: NSColor = state == .pending ? .tertiaryLabelColor : .labelColor
        checks[index].isHidden = state != .done
        numbers[index].isHidden = state == .done
        numbers[index].textColor = colour
        titles[index].textColor = colour
        titles[index].font = .systemFont(
            ofSize: Self.titleSize, weight: state == .pending ? .medium : .semibold)
        items[index].setAccessibilityValue(
            "Step \(index + 1) of \(states.count), \(Self.progress(state))")
    }

    private func item(_ name: String, position: Int) -> NSView {
        let badge = NSBox()
        badge.boxType = .custom
        badge.borderWidth = 0
        badge.cornerRadius = Self.badgeSize * Self.half
        badge.contentViewMargins = .zero
        let number = NSTextField(labelWithString: "\(position)")
        number.font = .systemFont(ofSize: Self.numberSize, weight: .bold)
        let check = NSImageView()
        check.image = NSImage(systemSymbolName: "checkmark", accessibilityDescription: nil)
        check.symbolConfiguration = .init(pointSize: Self.checkSize, weight: .heavy)
        check.contentTintColor = .white
        for mark in [number, check] {
            mark.translatesAutoresizingMaskIntoConstraints = false
            badge.addSubview(mark)
            mark.centerXAnchor.constraint(equalTo: badge.centerXAnchor).isActive = true
            mark.centerYAnchor.constraint(equalTo: badge.centerYAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: Self.badgeSize),
            badge.heightAnchor.constraint(equalToConstant: Self.badgeSize),
        ])
        let title = NSTextField(labelWithString: name)
        let item = NSStackView(views: [badge, title])
        item.spacing = Self.badgeGap
        item.setAccessibilityElement(true)
        item.setAccessibilityRole(.staticText)
        item.setAccessibilityLabel(name)
        badges.append(badge)
        numbers.append(number)
        checks.append(check)
        titles.append(title)
        items.append(item)
        return item
    }
}
