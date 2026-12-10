import AppKit

struct SettingsSection {
    struct Row {
        let label: String
        let control: NSView
        let icon: NSView?
        let example: String?
        let detail: (() -> String)?
        var key: String
        var isSearchable = true

        init(_ label: String, _ control: NSView) {
            self.init(label, control, icon: nil, example: nil, detail: nil)
        }

        init(_ label: String, _ control: NSView, icon: NSView?) {
            self.init(label, control, icon: icon, example: nil, detail: nil)
        }

        init(_ label: String, _ control: NSView, example: String?, detail: (() -> String)?) {
            self.init(label, control, icon: nil, example: example, detail: detail)
        }

        init(_ label: String, _ control: NSView, icon: NSView?, detail: (() -> String)?) {
            self.init(label, control, icon: icon, example: nil, detail: detail)
        }

        private init(
            _ label: String, _ control: NSView, icon: NSView?, example: String?,
            detail: (() -> String)?
        ) {
            self.label = label
            key = label
            self.control = control
            self.icon = icon
            self.example = example
            self.detail = detail
        }
    }

    private static let footnoteSize: CGFloat = 12

    let title: String?
    let note: String?
    var rows: [Row]
    let footer: NSAttributedString?
    let accessory: NSView?
    let headerAccessory: NSView?
    let content: NSView?
    var refresh: (() -> Void)?
    var onVisibleChange: ((Bool) -> Void)?
    var reorder: ((_ key: String, _ before: String?) -> Void)?
    private(set) var columns = 1

    var columnRows: [[Row]] {
        let height = max(1, (rows.count + columns - 1) / columns)
        return stride(from: 0, to: rows.count, by: height).map { start in
            Array(rows[start..<min(start + height, rows.count)])
        }
    }

    init(_ title: String?, _ rows: [Row]) {
        self.init(title, note: nil, rows, footer: nil, accessory: nil, content: nil)
    }

    init(_ title: String?, columns: Int, _ rows: [Row]) {
        self.init(title, note: nil, rows, footer: nil, accessory: nil, content: nil)
        self.columns = columns
    }

    init(_ title: String?, note: String?, _ rows: [Row]) {
        self.init(title, note: note, rows, footer: nil, accessory: nil, content: nil)
    }

    init(_ title: String?, _ rows: [Row], footer: NSAttributedString?, accessory: NSView?) {
        self.init(title, note: nil, rows, footer: footer, accessory: accessory, content: nil)
    }

    init(_ title: String, headerAccessory: NSView, _ rows: [Row]) {
        self.init(
            title, note: nil, rows, footer: nil, accessory: nil, content: nil,
            headerAccessory: headerAccessory)
    }

    init(_ title: String, headerAccessory: NSView, _ rows: [Row], footer: NSAttributedString) {
        self.init(
            title, note: nil, rows, footer: footer, accessory: nil, content: nil,
            headerAccessory: headerAccessory)
    }

    init(_ title: String, _ rows: [Row], content: NSView) {
        self.init(title, note: nil, rows, footer: nil, accessory: nil, content: content)
    }

    init(_ title: String, content: NSView) {
        self.init(title, note: nil, [], footer: nil, accessory: nil, content: content)
    }

    init(content: NSView) {
        self.init(nil, note: nil, [], footer: nil, accessory: nil, content: content)
    }

    private init(
        _ title: String?, note: String?, _ rows: [Row], footer: NSAttributedString?,
        accessory: NSView?, content: NSView?, headerAccessory: NSView? = nil
    ) {
        self.title = title
        self.note = note
        self.rows = rows
        self.footer = footer
        self.accessory = accessory
        self.headerAccessory = headerAccessory
        self.content = content
    }

    static func footnote(_ text: String) -> NSAttributedString {
        NSAttributedString(
            string: text,
            attributes: [
                .font: NSFont.systemFont(ofSize: footnoteSize),
                .foregroundColor: NSColor.secondaryLabelColor,
            ])
    }
}
