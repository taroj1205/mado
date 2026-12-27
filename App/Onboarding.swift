import AppCore
import AppKit
import GlassUI
import os

@MainActor
final class Onboarding: NSObject, NSWindowDelegate {
    private static let doneField = "onboarding_done"
    private static let width: CGFloat = 880
    private static let height: CGFloat = 640
    private static let radius: CGFloat = 26
    private static let refused = "macOS wouldn’t register this hotkey. Try another."

    private let modules: ModuleManager?
    private let hotKeys: LauncherHotKeys
    private let editor: ItemEditor
    private lazy var recorder = HotKeyPopover(items: editor)
    private let view = OnboardingView()
    private let hotKeyStep = HotKeyStepView()
    private var window: NSWindow?

    var isDue: Bool {
        guard let modules, !LauncherHotKeys.areOff else { return false }
        return switch LauncherSettings.value(Self.doneField, in: modules) {
        case .bool(let done): !done
        default: modules.isNewInstall
        }
    }

    init(modules: ModuleManager?, hotKeys: LauncherHotKeys, editor: ItemEditor) {
        self.modules = modules
        self.hotKeys = hotKeys
        self.editor = editor
        super.init()
        hotKeyStep.onCommandSpace = { [weak self] in self?.useCommandSpace() }
        hotKeyStep.onRecord = { [weak self] in self?.record(from: $0) }
        view.onContinue = { [weak self] in self?.window?.close() }
    }

    func show() {
        save(done: false)
        let shown = window ?? makeWindow()
        window = shown
        view.show(
            hotKeyStep, step: 0, title: "How do you want to open Mado?",
            detail: "Mado opens with a hotkey. Take over ⌘Space from Spotlight, or record any "
                + "other shortcut. You can change it any time in Settings.")
        refresh()
        NSApp.activate()
        shown.makeKeyAndOrderFront(nil)
        shown.makeFirstResponder(nil)
    }

    func refresh() {
        let key = hotKeys.key
        if let shortcut = hotKeys.shortcut(for: key) {
            hotKeyStep.show(shortcut, usesCommandSpace: key == .commandSpace)
        }
        view.status =
            if key == .commandSpace, !hotKeys.commandSpaceReaches {
                "⌥Space opens Mado until ⌘Space is free."
            } else {
                "Mado opens with \(hotKeys.title(of: key))."
            }
    }

    func windowWillClose(_: Notification) {
        save(done: true)
    }

    private func makeWindow() -> NSWindow {
        let made = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Self.width, height: Self.height),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: true)
        made.titlebarAppearsTransparent = true
        made.titleVisibility = .hidden
        made.toolbar = NSToolbar()
        made.toolbarStyle = .unified
        made.title = "Welcome to Mado"
        made.isReleasedWhenClosed = false
        made.isOpaque = false
        made.backgroundColor = .clear
        made.delegate = self
        let glass = GlassView(shape: .rounded(Self.radius))
        glass.contentView = view
        made.contentView = glass
        made.center()
        return made
    }

    private func useCommandSpace() {
        do {
            try hotKeys.use(.commandSpace)
        } catch {
            window?.presentError(error)
        }
    }

    private func record(from anchor: NSView) {
        guard NSApp.isActive else {
            NSApp.activate()
            return
        }
        recorder.record(
            named: "Mado", clearable: false, from: anchor,
            conflict: { [weak self] shortcut in
                guard let self, !LauncherHotKeys.owns(shortcut, in: modules) else { return nil }
                return editor.conflict(for: shortcut, besides: "")
            },
            assign: { [weak self] shortcut in
                guard let self, let shortcut else { return nil }
                return assign(shortcut)
            })
    }

    private func assign(_ shortcut: Shortcut) -> String? {
        guard LauncherHotKeys.owns(shortcut, in: modules) || recorder.accepts(shortcut) else {
            return Self.refused
        }
        do {
            try hotKeys.record(shortcut)
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    private func save(done: Bool) {
        do {
            try LauncherSettings.setValue(.bool(done), for: Self.doneField, in: modules)
        } catch {
            Log.logger("App").error("Saving onboarding failed: \(error, privacy: .public)")
        }
    }
}
