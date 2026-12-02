import AppKit

extension SettingsPage {
    private static let aboutIconSize: CGFloat = 64
    private static let aboutNameSize: CGFloat = 17
    private static let aboutVersionSize: CGFloat = 12
    private static let aboutSpacing: CGFloat = 14
    private static let aboutLineSpacing: CGFloat = 2
    private static let releaseNotes = "Release notes"
    private static let releasesURL = "https://github.com/taroj1205/mado/releases"

    static var about: [SettingsSection] {
        let links = NSMutableAttributedString(
            attributedString: SettingsSection.footnote(releaseNotes))
        links.addAttribute(
            .link, value: releasesURL, range: NSRange(location: 0, length: links.length))
        return [
            SettingsSection(content: aboutHeader),
            SettingsSection(nil, [], footer: links, accessory: nil),
        ]
    }

    private static var versionLine: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        let system = ProcessInfo.processInfo.operatingSystemVersion
        return "Version \(version) (\(build)) · macOS \(system.majorVersion).\(system.minorVersion)"
    }

    private static var aboutHeader: NSView {
        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.setAccessibilityElement(false)
        let name = NSTextField(labelWithString: "Mado")
        name.font = .systemFont(ofSize: aboutNameSize, weight: .semibold)
        let version = NSTextField(labelWithString: versionLine)
        version.font = .systemFont(ofSize: aboutVersionSize)
        version.textColor = .secondaryLabelColor
        version.isSelectable = true
        let text = NSStackView(views: [name, version])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = aboutLineSpacing
        let header = NSStackView(views: [icon, text])
        header.spacing = aboutSpacing
        header.edgeInsets = NSEdgeInsets(
            top: 0, left: SettingsPageController.headerInset, bottom: 0, right: 0)
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: aboutIconSize),
            icon.heightAnchor.constraint(equalToConstant: aboutIconSize),
        ])
        return header
    }
}
