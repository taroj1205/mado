import AppCore
import AppKit

@MainActor
final class PermissionsPage {
    private struct Entry {
        let permission: Permission
        let title: String
        let purpose: String
    }

    private static let entries = [
        Entry(
            permission: .accessibility, title: "Accessibility",
            purpose: "Keyboard features, moving windows, pasting"),
        Entry(
            permission: .screenRecording, title: "Screen Recording",
            purpose: "Window previews, text and colours from the screen"),
        Entry(permission: .microphone, title: "Microphone", purpose: "Dictation"),
        Entry(permission: .camera, title: "Camera", purpose: "Camera mirror"),
        Entry(
            permission: .calendars, title: "Calendars",
            purpose: "Next meeting, one-key join, calendar widget"),
        Entry(permission: .location, title: "Location", purpose: "Local weather"),
    ]
    private static let introSize: CGFloat = 12
    private static let intro =
        "Each permission is asked for only when a module that needs it is on. The launcher "
        + "works without any of them, but pasting an answer into another app needs Accessibility."
    private static let pausedNote =
        "Keyboard features are off until Accessibility is allowed. They turn on as soon as you "
        + "allow it."

    private let modules: ModuleManager?
    private let permissions: PermissionManager

    var sections: [SettingsSection] {
        let views = Self.entries.map { entry in
            PermissionStatusView { [weak self] in self?.allow(entry.permission) }
        }
        let note = SettingsNote(Self.pausedNote, symbol: "exclamationmark.triangle.fill")
        var list = SettingsSection(
            nil,
            zip(Self.entries, views).map { entry, view in
                .init(entry.title, view, example: nil) { [weak self] in
                    self?.detail(entry) ?? entry.purpose
                }
            }, footer: nil, accessory: note)
        list.refresh = { [weak self] in
            guard let self else { return }
            for (entry, view) in zip(Self.entries, views) {
                view.show(state(of: entry.permission))
            }
            note.isHidden = state(of: .accessibility) != .needsAccess
        }
        list.refresh?()
        list.onVisibleChange = { [permissions] visible in
            if visible {
                permissions.beginWatching()
            } else {
                permissions.endWatching()
            }
        }
        return [
            SettingsSection(
                content: WrappingLabel(
                    Self.intro, size: Self.introSize, color: .secondaryLabelColor)),
            list,
        ]
    }

    init(modules: ModuleManager?, permissions: PermissionManager) {
        self.modules = modules
        self.permissions = permissions
    }

    private func users(of permission: Permission) -> [ModuleDescriptor] {
        (modules?.descriptors ?? []).filter { $0.permissions.contains(permission) }
    }

    private func detail(_ entry: Entry) -> String {
        let names = users(of: entry.permission).map(\.name)
        return names.isEmpty
            ? entry.purpose : "\(entry.purpose) · used by \(names.joined(separator: ", "))"
    }

    private func state(of permission: Permission) -> PermissionStatusView.State {
        if permissions.status(for: permission) == .granted { return .allowed }
        let users = users(of: permission)
        guard let modules, !users.contains(where: { modules.isEnabled($0.id) }) else {
            return .needsAccess
        }
        let names = users.map(\.name)
        return .notNeeded(
            hint: names.isEmpty ? "" : "Turn on \(names.formatted(.list(type: .or))) to use")
    }

    private func allow(_ permission: Permission) {
        guard permissions.status(for: permission) == .notDetermined else {
            permissions.openSettings(for: permission)
            return
        }
        Task { await permissions.request(permission) }
    }
}
