import AppCore
import SearchKit

extension AppDelegate {
    var appCommands: [Command] {
        [
            Command(
                id: "mado.settings", name: "Mado Settings", icon: "gearshape",
                actions: [
                    CommandAction(id: "open", title: "Open Mado Settings") { [weak self] in
                        self?.showSettings()
                    }
                ],
                keywords: ["preferences", "options", "configure"]),
            Command(
                id: "mado.updates", name: "Check for Updates", icon: "arrow.down.circle",
                actions: [
                    CommandAction(id: "check", title: "Check for Updates") { [weak self] in
                        self?.updates.check()
                    }
                ],
                keywords: ["update", "upgrade", "new version", "mado"]),
            Command(
                id: "widgets.edit", name: "Edit Widgets", icon: "square.grid.2x2",
                actions: [
                    CommandAction(id: "edit", title: "Edit Widgets") { [weak self] in
                        self?.editWidgetsInLauncher()
                    }
                ],
                keywords: ["widgets", "arrange", "customize", "customise"]),
            Command(
                id: "widgets.add", name: "Add Widgets", icon: "plus.square",
                actions: [
                    CommandAction(id: "add", title: "Add Widgets") { [weak self] in
                        self?.editWidgetsInLauncher()
                    }
                ],
                keywords: ["widgets", "gallery", "new"]),
            CalculatorHistory.command { [weak self] in self?.openCalculatorHistory() },
            textCapture.command,
            Quicklink.createCommand { [weak self] in self?.createQuicklink() },
            colourPicker.command,
            cameraMirror.command,
        ]
    }

    func shutDown() {
        notes.flush()
        cameraMirror.quit()
    }
}
