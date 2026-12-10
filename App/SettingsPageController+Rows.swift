import AppKit

extension SettingsPageController {
    static let rowPadding: CGFloat = 12
    private static let cornerRadius: CGFloat = 10
    private static let captionSize: CGFloat = 11
    private static let rowHeight: CGFloat = 40
    private static let iconMargin: CGFloat = 18
    private static let iconGap: CGFloat = 10
    private static let detailSpacing: CGFloat = 2
    private static let rowMargin: CGFloat = 4

    static func box(_ views: [NSView]) -> NSView {
        let rows = NSStackView()
        rows.orientation = .vertical
        rows.spacing = 0
        rows.translatesAutoresizingMaskIntoConstraints = false
        for (index, view) in views.enumerated() {
            if index > 0 {
                rows.addArrangedSubview(separator())
            }
            rows.addArrangedSubview(view)
        }
        for row in rows.arrangedSubviews {
            row.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true
        }
        let box = NSBox()
        box.boxType = .custom
        box.titlePosition = .noTitle
        box.cornerRadius = cornerRadius
        box.fillColor = .quaternarySystemFill
        box.borderColor = .separatorColor
        box.wantsLayer = true
        box.layer?.cornerRadius = cornerRadius
        box.layer?.masksToBounds = true
        box.addSubview(rows)
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: box.topAnchor),
            rows.bottomAnchor.constraint(equalTo: box.bottomAnchor),
            rows.leadingAnchor.constraint(equalTo: box.leadingAnchor),
            rows.trailingAnchor.constraint(equalTo: box.trailingAnchor),
        ])
        return box
    }

    private static func separator() -> NSView {
        let line = NSBox()
        line.boxType = .separator
        let inset = NSStackView(views: [line])
        inset.edgeInsets = NSEdgeInsets(top: 0, left: rowPadding, bottom: 0, right: rowPadding)
        return inset
    }

    func rowView(_ row: SettingsSection.Row) -> (view: NSView, label: NSTextField) {
        row.control.setAccessibilityLabel(row.label)
        let label = NSTextField(labelWithString: row.label)
        var title: NSView = label
        if let detail = row.detail {
            let detailLabel = WrappingLabel(
                detail(), size: Self.captionSize, color: .secondaryLabelColor)
            details.append((detailLabel, detail))
            let lines = NSStackView(views: [label, detailLabel])
            lines.orientation = .vertical
            lines.alignment = .leading
            lines.spacing = Self.detailSpacing
            detailLabel.widthAnchor.constraint(equalTo: lines.widthAnchor).isActive = true
            title = lines
        }
        title.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let view = NSStackView(views: [title])
        if let example = row.example {
            let exampleLabel = NSTextField(labelWithString: example)
            exampleLabel.font = .monospacedSystemFont(ofSize: Self.captionSize, weight: .regular)
            exampleLabel.textColor = .secondaryLabelColor
            view.addArrangedSubview(exampleLabel)
        }
        view.addArrangedSubview(row.control)
        view.distribution = .fill
        view.edgeInsets = NSEdgeInsets(
            top: Self.rowMargin, left: Self.rowPadding, bottom: Self.rowMargin,
            right: Self.rowPadding)
        if let icon = row.icon {
            view.insertArrangedSubview(icon, at: 0)
            view.setCustomSpacing(Self.iconGap, after: icon)
        }
        let height = max(Self.rowHeight, (row.icon?.fittingSize.height ?? 0) + Self.iconMargin)
        view.heightAnchor.constraint(greaterThanOrEqualToConstant: height).isActive = true
        return (view, label)
    }
}
