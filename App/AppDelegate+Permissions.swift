import AppCore

extension AppDelegate {
    func connectPermissions() {
        var hadAccessibility = permissions.status(for: .accessibility) == .granted
        if !hadAccessibility { permissions.beginWatching() }
        permissions.onChange = { [weak self] in
            guard let self else { return }
            let hasAccessibility = permissions.status(for: .accessibility) == .granted
            if hasAccessibility != hadAccessibility {
                hadAccessibility = hasAccessibility
                if hasAccessibility {
                    modules?.restartKeyFeatures()
                    permissions.endWatching()
                } else {
                    permissions.beginWatching()
                }
            }
            settings?.refresh()
        }
    }
}
