import AppKit

extension SettingsPage {
    private static let aboutIconSize: CGFloat = 64
    private static let aboutNameSize: CGFloat = 17
    private static let aboutVersionSize: CGFloat = 12
    private static let aboutSpacing: CGFloat = 14
    private static let aboutLineSpacing: CGFloat = 2
    private static let cardSpacing: CGFloat = 18
    private static let releaseNotes = "Release notes"
    private static let checkNow = "Check Now"
    private static let releasesURL = "https://github.com/taroj1205/mado/releases"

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

    static func about(_ updates: Updates) -> [SettingsSection] {
        let links = NSMutableAttributedString(
            attributedString: SettingsSection.footnote(releaseNotes))
        links.addAttribute(
            .link, value: releasesURL, range: NSRange(location: 0, length: links.length))
        let top = NSStackView(views: [aboutHeader, UpdateCard(updates)])
        top.orientation = .vertical
        top.alignment = .leading
        top.spacing = cardSpacing
        top.arrangedSubviews[1].widthAnchor.constraint(equalTo: top.widthAnchor).isActive = true
        return [
            SettingsSection(content: top),
            updatesSection(updates),
            SettingsSection(nil, [], footer: links, accessory: nil),
        ]
    }

    private static func updatesSection(_ updates: Updates) -> SettingsSection {
        let installs = SettingsSwitch(
            read: { updates.installsAutomatically },
            write: { updates.installsAutomatically = $0 })
        let checks = SettingsSwitch(
            read: { updates.checksAutomatically },
            write: { checks in
                updates.checksAutomatically = checks
                installs.isEnabled = updates.canInstallAutomatically
            })
        installs.isEnabled = updates.canInstallAutomatically
        let check = NSButton(title: checkNow, target: updates, action: #selector(Updates.check))
        updates.bindEnabled(check)
        var section = SettingsSection(
            "Updates",
            [
                .init("Check for updates automatically", checks),
                .init("Download and install in the background", installs),
                .init("Check for updates", check, icon: nil) { updates.lastCheckDetail },
            ])
        section.refresh = { installs.isEnabled = updates.canInstallAutomatically }
        return section
    }
}
