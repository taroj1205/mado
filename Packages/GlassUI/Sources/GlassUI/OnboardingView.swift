public import AppKit

public final class OnboardingView: NSView {
    public static let stepNames = ["Hotkey", "Modules", "Permissions", "Done"]

    private static let margin: CGFloat = 36
    private static let stepsCenter: CGFloat = 28
    private static let contentTop: CGFloat = 68
    private static let bottom: CGFloat = 27
    private static let titleSize: CGFloat = 26
    private static let bodySize: CGFloat = 13.5
    private static let statusSize: CGFloat = 13
    private static let headerGap: CGFloat = 6
    private static let pageGap: CGFloat = 18
    private static let buttonGap: CGFloat = 8
    private static let buttonHeight: CGFloat = 32
    private static let backFill = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? .white.withAlphaComponent(backAlpha.dark) : .black.withAlphaComponent(backAlpha.light)
    }
    private static let backAlpha = (dark: 0.14, light: 0.07)

    public var onBack: (() -> Void)?
    public var onContinue: (() -> Void)?
    public var status: String {
        get { statusLabel.stringValue }
        set { statusLabel.stringValue = newValue }
    }

    let steps = OnboardingSteps(OnboardingView.stepNames)
    let title = NSTextField(labelWithString: "")
    let detail = NSTextField(wrappingLabelWithString: "")
    let statusLabel = NSTextField(labelWithString: "")
    let back = PillButton(
        "Back", height: OnboardingView.buttonHeight, symbol: nil, fill: OnboardingView.backFill,
        text: .labelColor)
    let next = PillButton("Continue", height: OnboardingView.buttonHeight)
    private let pageSlot = NSView()
    private(set) var page: NSView?

    public init() {
        super.init(frame: .zero)
        title.font = .systemFont(ofSize: Self.titleSize, weight: .bold)
        detail.font = .systemFont(ofSize: Self.bodySize)
        detail.textColor = .secondaryLabelColor
        statusLabel.font = .systemFont(ofSize: Self.statusSize)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        back.target = self
        back.action = #selector(goBack)
        next.target = self
        next.action = #selector(goOn)
        next.keyEquivalent = "\r"
        layOut()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    public func show(_ page: NSView, step: Int, title: String, detail: String) {
        self.page?.removeFromSuperview()
        self.page = page
        page.translatesAutoresizingMaskIntoConstraints = false
        pageSlot.addSubview(page)
        NSLayoutConstraint.activate([
            page.topAnchor.constraint(equalTo: pageSlot.topAnchor),
            page.leadingAnchor.constraint(equalTo: pageSlot.leadingAnchor),
            page.trailingAnchor.constraint(equalTo: pageSlot.trailingAnchor),
            page.bottomAnchor.constraint(lessThanOrEqualTo: pageSlot.bottomAnchor),
        ])
        steps.show(current: step)
        self.title.stringValue = title
        self.detail.stringValue = detail
        back.isHidden = step == 0
    }

    private func layOut() {
        let header = NSStackView(views: [title, detail])
        header.orientation = .vertical
        header.alignment = .leading
        header.spacing = Self.headerGap
        detail.widthAnchor.constraint(equalTo: header.widthAnchor).isActive = true
        let footer = NSStackView(views: [statusLabel])
        footer.setViews([back, next], in: .trailing)
        footer.spacing = Self.buttonGap
        for view in [steps, header, pageSlot, footer] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            steps.centerXAnchor.constraint(equalTo: centerXAnchor),
            steps.centerYAnchor.constraint(equalTo: topAnchor, constant: Self.stepsCenter),
            header.topAnchor.constraint(equalTo: topAnchor, constant: Self.contentTop),
            header.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.margin),
            header.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.margin),
            pageSlot.topAnchor.constraint(equalTo: header.bottomAnchor, constant: Self.pageGap),
            pageSlot.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            pageSlot.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            pageSlot.bottomAnchor.constraint(equalTo: footer.topAnchor, constant: -Self.pageGap),
            footer.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            footer.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            footer.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Self.bottom),
        ])
    }

    @objc
    private func goBack() {
        onBack?()
    }

    @objc
    private func goOn() {
        onContinue?()
    }
}
