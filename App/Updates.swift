import AppKit
import Sparkle

@MainActor
final class Updates: NSObject, SPUStandardUserDriverDelegate {
    var onWaitingChange: (() -> Void)?
    private(set) var isWaiting = false {
        didSet { if isWaiting != oldValue { onWaitingChange?() } }
    }
    private var controller: SPUStandardUpdaterController?

    var canCheck: Bool {
        controller?.updater.canCheckForUpdates == true
    }

    var checksAutomatically: Bool {
        get { controller?.updater.automaticallyChecksForUpdates == true }
        set { controller?.updater.automaticallyChecksForUpdates = newValue }
    }

    var installsAutomatically: Bool {
        get { controller?.updater.automaticallyDownloadsUpdates == true }
        set { controller?.updater.automaticallyDownloadsUpdates = newValue }
    }

    var canInstallAutomatically: Bool {
        checksAutomatically && controller?.updater.allowsAutomaticUpdates == true
    }

    var supportsGentleScheduledUpdateReminders: Bool {
        true
    }

    override init() {
        super.init()
        #if DEBUG
            let starts = false
        #else
            let starts = true
        #endif
        controller = SPUStandardUpdaterController(
            startingUpdater: starts, updaterDelegate: nil, userDriverDelegate: self)
    }

    func check() {
        controller?.checkForUpdates(nil)
    }

    func standardUserDriverShouldHandleShowingScheduledUpdate(
        _: SUAppcastItem, andInImmediateFocus _: Bool
    ) -> Bool {
        false
    }

    func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool, forUpdate _: SUAppcastItem, state _: SPUUserUpdateState
    ) {
        if !handleShowingUpdate { isWaiting = true }
    }

    func standardUserDriverDidReceiveUserAttention(forUpdate _: SUAppcastItem) {
        isWaiting = false
    }

    func standardUserDriverWillFinishUpdateSession() {
        isWaiting = false
    }
}
