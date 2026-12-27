import AppCore
import AppKit
import Carbon.HIToolbox
import GlassUI
import InputKit
import os

@MainActor
final class LauncherHotKeys {
    enum Key: String, LauncherSetting {
        case commandSpace = "command_space"
        case optionSpace = "option_space"
        case recorded = "recorded"

        static let allCases: [Self] = [.commandSpace, .optionSpace, .recorded]
        static let field = "hotkey"
        static let fallback = Self.commandSpace

        var title: String {
            switch self {
            case .commandSpace: "⌘Space"
            case .optionSpace: "⌥Space"
            case .recorded: "Recorded Key"
            }
        }
    }

    private static let commandSpace = Shortcut(keyCode: UInt32(kVK_Space), modifiers: .command)
    private static let optionSpace = Shortcut(keyCode: UInt32(kVK_Space), modifiers: .option)
    private static let recordedField = "recorded_hotkey"
    private static let confirmedField = "command_space_confirmed"
    private static let guideShownField = "spotlight_guide_shown"
    private static let guideWidth: CGFloat = 800
    private static let guideHeight: CGFloat = 660
    private static let guideRadius: CGFloat = 26

    static var areOff: Bool {
        #if DEBUG
            UserDefaults.standard.bool(forKey: "MadoNoHotKey")
        #else
            false
        #endif
    }

    var onChange: (() -> Void)?

    private let logger = Log.logger("App")
    private let modules: ModuleManager?
    private let registry: HotKeyRegistry?
    private let pressed: () -> Void
    private var registrations: [Shortcut: HotKeyRegistration] = [:]
    private var observation: NSKeyValueObservation?
    private var guide: (window: NSWindow, view: SpotlightGuideView)?

    var key: Key {
        let stored = Key.load(from: modules)
        return stored == .recorded && Self.recorded(in: modules) == nil ? .fallback : stored
    }

    var commandSpaceReaches: Bool {
        LauncherSettings.value(Self.confirmedField, in: modules) == .bool(true)
    }

    private var spotlightHasCommandSpace: Bool {
        SystemShortcutConflicts.conflict(for: Self.commandSpace) == .spotlight
    }

    init(modules: ModuleManager?, registry: HotKeyRegistry?, pressed: @escaping () -> Void) {
        self.modules = modules
        self.registry = registry
        self.pressed = pressed
    }

    static func owns(_ shortcut: Shortcut, in modules: ModuleManager?) -> Bool {
        if shortcut == commandSpace || shortcut == optionSpace {
            return true
        }
        return Key.load(from: modules) == .recorded && shortcut == recorded(in: modules)
    }

    private static func recorded(in modules: ModuleManager?) -> Shortcut? {
        guard let value = LauncherSettings.value(recordedField, in: modules) else { return nil }
        return try? JSONDecoder().decode(Shortcut.self, from: JSONEncoder().encode(value))
    }

    static func makeRegistry() -> HotKeyRegistry? {
        if areOff { return nil }
        do {
            return try HotKeyRegistry()
        } catch {
            Log.logger("App").error(
                "Launcher hotkey failed: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    static func pauseKeysIfOff(in modules: ModuleManager) {
        if areOff { modules.setKeysPaused(true) }
    }

    func start(guidingFirstRun: Bool) {
        observation = SystemShortcutConflicts.observe { [weak self] in self?.update() }
        update()
        let shown = LauncherSettings.value(Self.guideShownField, in: modules) == .bool(true)
        if registry != nil, key == .commandSpace, spotlightHasCommandSpace, !shown {
            save(true, for: Self.guideShownField)
            if guidingFirstRun {
                showGuide()
            }
        }
    }

    func shortcut(for key: Key) -> Shortcut? {
        switch key {
        case .commandSpace: Self.commandSpace
        case .optionSpace: Self.optionSpace
        case .recorded: Self.recorded(in: modules)
        }
    }

    func title(of key: Key) -> String {
        shortcut(for: key)?.title ?? key.title
    }

    func record(_ pressed: Shortcut) throws {
        switch pressed {
        case Self.commandSpace: try use(.commandSpace)
        case Self.optionSpace: try use(.optionSpace)
        default: try use(.recorded, recording: pressed)
        }
    }

    func use(_ key: Key) throws {
        try use(key, recording: nil)
    }

    private func use(_ key: Key, recording: Shortcut?) throws {
        var changes: [String: JSONValue] = [Key.field: .string(key.rawValue)]
        if let recording {
            changes[Self.recordedField] = try JSONDecoder().decode(
                JSONValue.self, from: JSONEncoder().encode(recording))
        }
        let added = try reserve(shortcuts(for: key, recording: recording))
        do {
            try LauncherSettings.setValues(changes, in: modules)
        } catch {
            release(added)
            throw error
        }
        update()
        if key == .commandSpace, !commandSpaceReaches {
            showGuide()
        }
    }

    private func shortcuts(for key: Key, recording: Shortcut? = nil) -> [Shortcut] {
        switch key {
        case .commandSpace:
            commandSpaceReaches ? [Self.commandSpace] : [Self.commandSpace, Self.optionSpace]

        case .optionSpace: [Self.optionSpace]
        case .recorded: [recording ?? Self.recorded(in: modules)].compactMap(\.self)
        }
    }

    private func reserve(_ shortcuts: [Shortcut]) throws -> [Shortcut] {
        guard let registry else { return [] }
        var added: [Shortcut] = []
        var refusal: (any Error)?
        for shortcut in shortcuts where registrations[shortcut] == nil {
            do {
                registrations[shortcut] = try registry.register(shortcut) { [weak self] in
                    self?.fire(shortcut)
                }
                added.append(shortcut)
            } catch {
                refusal = error
            }
        }
        if let refusal, !shortcuts.contains(where: { registrations[$0] != nil }) {
            throw refusal
        }
        return added
    }

    private func release(_ shortcuts: [Shortcut]) {
        for shortcut in shortcuts {
            if let registration = registrations.removeValue(forKey: shortcut) {
                registry?.unregister(registration)
            }
        }
    }

    private func update() {
        if spotlightHasCommandSpace, commandSpaceReaches {
            save(false, for: Self.confirmedField)
        }
        let wanted = Set(shortcuts(for: key))
        for (held, registration) in registrations where !wanted.contains(held) {
            registry?.unregister(registration)
            registrations[held] = nil
        }
        for missing in wanted where registrations[missing] == nil {
            register(missing)
        }
        guide?.view.show(
            spotlightHasCommandSpace: spotlightHasCommandSpace,
            commandSpaceReaches: commandSpaceReaches)
        onChange?()
    }

    private func register(_ shortcut: Shortcut) {
        guard let registry else { return }
        do {
            registrations[shortcut] = try registry.register(shortcut) { [weak self] in
                self?.fire(shortcut)
            }
        } catch {
            let reason = String(describing: error)
            let title = shortcut.title
            logger.error(
                "Launcher hotkey \(title, privacy: .public) failed: \(reason, privacy: .public)")
        }
    }

    private func fire(_ shortcut: Shortcut) {
        if shortcut == Self.commandSpace, !commandSpaceReaches, !spotlightHasCommandSpace {
            save(true, for: Self.confirmedField)
            update()
        }
        if guide?.window.isKeyWindow != true {
            pressed()
        }
    }

    private func save(_ value: Bool, for field: String) {
        do {
            try LauncherSettings.setValue(.bool(value), for: field, in: modules)
        } catch {
            logger.error("Saving \(field, privacy: .public) failed: \(error, privacy: .public)")
        }
    }

    private func showGuide() {
        let shown = guide ?? makeGuide()
        guide = shown
        update()
        NSApp.activate()
        shown.window.makeKeyAndOrderFront(nil)
        shown.window.makeFirstResponder(nil)
    }

    private func makeGuide() -> (window: NSWindow, view: SpotlightGuideView) {
        let view = SpotlightGuideView()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Self.guideWidth, height: Self.guideHeight),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: true)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.toolbar = NSToolbar()
        window.toolbarStyle = .unified
        window.title = "Use ⌘Space for Mado"
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        let glass = GlassView(shape: .rounded(Self.guideRadius))
        glass.contentView = view
        window.contentView = glass
        window.center()
        view.onClose = { [weak window] in window?.close() }
        view.onUseOptionSpace = { [weak self, weak window] in
            do {
                try self?.use(.optionSpace)
                window?.close()
            } catch {
                window?.presentError(error)
            }
        }
        return (window, view)
    }
}
