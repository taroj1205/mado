import AppCore
import AppKit
import SearchKit

extension AppDelegate: NSMenuItemValidation {
    private var statusIcon: NSImage {
        StatusMenu.icon(
            keysPaused: modules?.keysPaused == true, updateWaiting: updates.isWaiting)
    }

    func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool {
        statusItem?.isVisible = true
        settings?.refresh()
        return true
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(toggleKeysPaused):
            item.state = modules?.keysPaused == true ? .on : .off
            return modules != nil

        case #selector(checkForUpdates):
            return updates.canCheck

        default:
            return true
        }
    }

    func makeStatusItem(settings: Selector) -> NSStatusItem {
        modules?.onKeysPausedChange = { [weak self] in self?.keysPausedChanged() }
        menuBar.agenda.openSettings = { [weak self] in
            self?.settingsWindow().open(.init(page: "Notes", tab: nil), entry: nil)
        }
        menuBar.timer.openLauncher = { [weak self] in self?.openTimerSearch() }
        updates.onWaitingChange = { [weak self] in self?.refreshStatusIcon() }
        updates.onShow = { [weak self] in
            guard let window = self?.settingsWindow() else { return }
            window.open(.init(page: "About", tab: nil), entry: nil)
            window.refresh()
        }
        let item = StatusMenu.makeItem(
            target: self,
            actions: .init(
                open: #selector(showLauncher), settings: settings,
                update: #selector(checkForUpdates), pauseKeys: #selector(toggleKeysPaused),
                hide: #selector(hideStatusItem)))
        item.button?.image = statusIcon
        StatusItemHover.install(on: item.button)
        return item
    }

    @objc
    func hideStatusItem() {
        statusItem?.isVisible = false
        settings?.refresh()
    }

    @objc
    func toggleKeysPaused() {
        guard let modules else { return }
        modules.setKeysPaused(!modules.keysPaused)
    }

    @objc
    func checkForUpdates() {
        updates.check()
    }

    func keysPausedChanged() {
        refreshStatusIcon()
        editor.refreshHotKeys()
    }

    private func refreshStatusIcon() {
        statusItem?.button?.image = statusIcon
    }
}
