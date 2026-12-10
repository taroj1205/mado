import AppKit
import GlassUI

final class UpdateCard: NSBox {
    private enum Action {
        case later, install, release, cancel, done

        var title: String {
            switch self {
            case .later: "Later"
            case .install: "Install and Relaunch"
            case .release: "View Release"
            case .cancel: "Cancel"
            case .done: "OK"
            }
        }

        var isPrimary: Bool {
            switch self {
            case .install, .release, .done: true
            case .later, .cancel: false
            }
        }
    }

    private enum Bar: Equatable {
        case hidden, busy
        case fraction(Double)
    }

    private struct Content {
        var title: String
        var detail = ""
        var notes: [String] = []
        var progress = Bar.hidden
        var actions: [Action] = []
    }

    private static let titleSize: CGFloat = 13
    private static let textSize: CGFloat = 12
    private static let buttonHeight: CGFloat = 26
    private static let radius: CGFloat = 10
    private static let fillAlpha: CGFloat = 0.12
    private static let borderAlpha: CGFloat = 0.45
    private static let inset: CGFloat = 14
    private static let spacing: CGFloat = 8
    private static let lineSpacing: CGFloat = 2
    private static let bulletIndent: CGFloat = 18
    private static let noteSpacing: CGFloat = 4

    private let updates: Updates
    private let titleLabel = NSTextField(labelWithString: "")
    private let detailLabel = WrappingLabel("", size: textSize, color: .secondaryLabelColor)
    private let notesLabel = WrappingLabel("", size: textSize, color: .secondaryLabelColor)
    private let bar = NSProgressIndicator()
    private let buttons = NSStackView()
    private var actions: [Action] = []

    init(_ updates: Updates) {
        self.updates = updates
        super.init(frame: .zero)
        boxType = .custom
        titlePosition = .noTitle
        cornerRadius = Self.radius
        borderWidth = 1
        fillColor = .controlAccentColor.withAlphaComponent(Self.fillAlpha)
        borderColor = .controlAccentColor.withAlphaComponent(Self.borderAlpha)
        contentViewMargins = .zero
        layOut()
        updates.attach(self)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    private static func notes(_ notes: [String]) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.headIndent = bulletIndent
        style.tabStops = [NSTextTab(textAlignment: .left, location: bulletIndent)]
        style.paragraphSpacing = noteSpacing
        return NSAttributedString(
            string: notes.map { "•\t\($0)" }.joined(separator: "\n"),
            attributes: [
                .font: NSFont.systemFont(ofSize: textSize),
                .foregroundColor: NSColor.secondaryLabelColor,
                .paragraphStyle: style,
            ])
    }

    private static func content(_ phase: UpdatePhase) -> Content? {
        switch phase {
        case .idle:
            nil

        case .checking:
            Content(title: "Checking for updates…", progress: .busy, actions: [.cancel])

        case .found(let offer):
            Content(
                title: "Version \(offer.version) is available", detail: offer.summary,
                notes: offer.notes, actions: [.later, offer.infoURL == nil ? .install : .release])

        case let .downloading(offer, fraction):
            Content(
                title: "Downloading version \(offer.version)…",
                progress: fraction.map(Bar.fraction) ?? .busy, actions: [.cancel])

        case let .preparing(offer, fraction):
            Content(
                title: "Preparing version \(offer.version)…",
                progress: fraction.map(Bar.fraction) ?? .busy)

        case .ready(let offer):
            Content(
                title: "Version \(offer.version) is ready to install", detail: offer.summary,
                notes: offer.notes, actions: [.later, .install])

        case .installing(let offer):
            Content(title: "Installing version \(offer.version)…", progress: .busy)

        case let .message(title, detail):
            Content(title: title, detail: detail, actions: [.done])
        }
    }

    func show(_ phase: UpdatePhase) {
        guard let content = Self.content(phase) else {
            isHidden = true
            return
        }
        isHidden = false
        titleLabel.stringValue = content.title
        setAccessibilityLabel(content.title)
        detailLabel.stringValue = content.detail
        detailLabel.isHidden = content.detail.isEmpty
        notesLabel.attributedStringValue = Self.notes(content.notes)
        notesLabel.isHidden = content.notes.isEmpty
        bar.setAccessibilityLabel(content.title)
        showProgress(content.progress)
        if content.actions != actions {
            actions = content.actions
            buttons.setViews(actions.map(button), in: .trailing)
        }
    }

    private func layOut() {
        titleLabel.font = .systemFont(ofSize: Self.titleSize, weight: .semibold)
        let text = NSStackView(views: [titleLabel, detailLabel])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = Self.lineSpacing
        text.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let header = NSStackView(views: [text, buttons])
        header.alignment = .centerY
        header.distribution = .fill
        buttons.setHuggingPriority(.required, for: .horizontal)
        bar.style = .bar
        bar.controlSize = .small
        bar.maxValue = 1
        let column = NSStackView(views: [header, bar, notesLabel])
        column.orientation = .vertical
        column.alignment = .leading
        column.spacing = Self.spacing
        column.edgeInsets = NSEdgeInsets(
            top: Self.inset, left: Self.inset, bottom: Self.inset, right: Self.inset)
        column.translatesAutoresizingMaskIntoConstraints = false
        guard let contentView else { return }
        contentView.addSubview(column)
        NSLayoutConstraint.activate([
            column.topAnchor.constraint(equalTo: contentView.topAnchor),
            column.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            column.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            column.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            header.widthAnchor.constraint(
                equalTo: column.widthAnchor, constant: -Self.inset - Self.inset),
            bar.widthAnchor.constraint(equalTo: header.widthAnchor),
            notesLabel.widthAnchor.constraint(equalTo: header.widthAnchor),
            detailLabel.widthAnchor.constraint(equalTo: text.widthAnchor),
        ])
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
    }

    private func showProgress(_ progress: Bar) {
        bar.isHidden = progress == .hidden
        switch progress {
        case .hidden:
            bar.stopAnimation(nil)

        case .busy:
            bar.isIndeterminate = true
            bar.startAnimation(nil)

        case .fraction(let value):
            bar.stopAnimation(nil)
            bar.isIndeterminate = false
            bar.doubleValue = value
        }
    }

    private func button(_ action: Action) -> NSButton {
        let button = PillButton(
            action.title, height: Self.buttonHeight, symbol: nil,
            fill: action.isPrimary ? .controlAccentColor : .tertiarySystemFill,
            text: action.isPrimary ? .white : .labelColor)
        button.target = self
        button.action = #selector(press)
        button.tag = actions.firstIndex(of: action) ?? 0
        return button
    }

    @objc
    private func press(_ sender: NSButton) {
        guard actions.indices.contains(sender.tag) else { return }
        switch actions[sender.tag] {
        case .later: updates.later()
        case .install: updates.install()
        case .release: updates.openInfo()
        case .cancel: updates.stop()
        case .done: updates.close()
        }
    }
}
