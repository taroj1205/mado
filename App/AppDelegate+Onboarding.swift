import AppKit

extension AppDelegate {
    func startHotKeys() -> Bool {
        hotKeys.onChange = { [weak self] in
            self?.settings?.refresh()
            self?.onboarding.refresh()
        }
        let onboards = onboarding.isDue
        hotKeys.start(guidingFirstRun: !onboards)
        return onboards
    }

    func showFirstWindow(onboarding onboards: Bool) {
        if onboards {
            onboarding.show()
        } else if OpenOnLaunch.isEnabled(in: modules) {
            showLauncher()
        }
    }
}
