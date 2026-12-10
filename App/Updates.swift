import AppCore
import AppKit
import os
import Sparkle

@MainActor
final class Updates: NSObject, SPUUserDriver {
    private static let failedTitle = "Couldn't update Mado"
    private static let checkedDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.doesRelativeDateFormatting = true
        formatter.formattingContext = .middleOfSentence
        return formatter
    }()

    var onWaitingChange: (() -> Void)?
    var onShow: (() -> Void)?
    private(set) var phase = UpdatePhase.idle {
        didSet {
            for card in cards.allObjects {
                card.show(phase)
            }
            if phase.isWaiting != oldValue.isWaiting { onWaitingChange?() }
        }
    }
    private let logger = Log.logger("Updates")
    private let cards = NSHashTable<UpdateCard>.weakObjects()
    private var updater: SPUUpdater?
    private var offer: UpdateOffer?
    private var choose: ((SPUUserUpdateChoice) -> Void)?
    private var cancel: (() -> Void)?
    private var acknowledge: (() -> Void)?
    private var expected: UInt64 = 0
    private var received: UInt64 = 0
    private var installs = false

    var isWaiting: Bool {
        phase.isWaiting
    }

    var canCheck: Bool {
        updater?.canCheckForUpdates == true
    }

    var lastCheckDetail: String {
        guard let date = updater?.lastUpdateCheckDate else { return "Not checked yet" }
        return "Last checked \(Self.checkedDate.string(from: date))"
    }

    var checksAutomatically: Bool {
        get { updater?.automaticallyChecksForUpdates == true }
        set { updater?.automaticallyChecksForUpdates = newValue }
    }

    var installsAutomatically: Bool {
        get { updater?.automaticallyDownloadsUpdates == true }
        set { updater?.automaticallyDownloadsUpdates = newValue }
    }

    var canInstallAutomatically: Bool {
        checksAutomatically && updater?.allowsAutomaticUpdates == true
    }

    private var downloadFraction: Double? {
        expected > 0 ? min(1, Double(received) / Double(expected)) : nil
    }

    override init() {
        super.init()
        let made = SPUUpdater(
            hostBundle: .main, applicationBundle: .main, userDriver: self, delegate: nil)
        updater = made
        #if !DEBUG
            do {
                try made.start()
            } catch {
                logger.error("Updater didn't start: \(error, privacy: .public)")
            }
        #endif
    }

    func attach(_ card: UpdateCard) {
        cards.add(card)
        card.show(phase)
    }

    @objc
    func check() {
        updater?.checkForUpdates()
    }

    func bindEnabled(_ control: NSControl) {
        guard let updater else { return }
        control.bind(
            .enabled, to: updater, withKeyPath: #keyPath(SPUUpdater.canCheckForUpdates))
    }

    func install() {
        installs = true
        reply(.install)
    }

    func later() {
        reply(.dismiss)
        phase = .idle
    }

    func openInfo() {
        if let url = offer?.infoURL { NSWorkspace.shared.open(url) }
        later()
    }

    func stop() {
        cancel?()
        cancel = nil
        phase = .idle
    }

    func close() {
        acknowledge?()
        acknowledge = nil
        phase = .idle
    }

    func show(
        _: SPUUpdatePermissionRequest, reply: (SUUpdatePermissionResponse) -> Void
    ) {
        reply(SUUpdatePermissionResponse(automaticUpdateChecks: true, sendSystemProfile: false))
    }

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
        cancel = cancellation
        phase = .checking
        onShow?()
    }

    func showUpdateFound(
        with appcastItem: SUAppcastItem, state: SPUUserUpdateState,
        reply: @escaping (SPUUserUpdateChoice) -> Void
    ) {
        cancel = nil
        choose = reply
        let found = UpdateOffer(appcastItem)
        offer = found
        phase = .found(found)
        if state.userInitiated { onShow?() }
    }

    func showUpdateReleaseNotes(with _: SPUDownloadData) {
        logger.debug("Ignoring linked release notes; the appcast item carries its own")
    }

    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: any Error) {
        logger.error("Release notes didn't download: \(error, privacy: .public)")
    }

    func showUpdateNotFoundWithError(
        _ error: any Error, acknowledgement: @escaping () -> Void
    ) {
        cancel = nil
        acknowledge = acknowledgement
        let reason = error as NSError
        phase = .message(
            reason.localizedDescription, detail: reason.localizedRecoverySuggestion ?? "")
    }

    func showUpdaterError(_ error: any Error, acknowledgement: @escaping () -> Void) {
        logger.error("Update failed: \(error, privacy: .public)")
        cancel = nil
        choose = nil
        acknowledge = acknowledgement
        phase = .message(Self.failedTitle, detail: error.localizedDescription)
    }

    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        cancel = cancellation
        expected = 0
        received = 0
        show { .downloading($0, fraction: nil) }
    }

    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {
        expected = expectedContentLength
        show { .downloading($0, fraction: downloadFraction) }
    }

    func showDownloadDidReceiveData(ofLength length: UInt64) {
        received += length
        show { .downloading($0, fraction: downloadFraction) }
    }

    func showDownloadDidStartExtractingUpdate() {
        cancel = nil
        show { .preparing($0, fraction: nil) }
    }

    func showExtractionReceivedProgress(_ progress: Double) {
        show { .preparing($0, fraction: progress) }
    }

    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        choose = reply
        if installs {
            install()
        } else {
            show { .ready($0) }
        }
    }

    func showInstallingUpdate(
        withApplicationTerminated _: Bool, retryTerminatingApplication _: () -> Void
    ) {
        show { .installing($0) }
    }

    func showUpdateInstalledAndRelaunched(_: Bool, acknowledgement: () -> Void) {
        acknowledgement()
        phase = .idle
    }

    func dismissUpdateInstallation() {
        offer = nil
        installs = false
        choose = nil
        cancel = nil
        acknowledge = nil
        phase = .idle
    }

    func showUpdateInFocus() {
        onShow?()
    }

    private func reply(_ choice: SPUUserUpdateChoice) {
        let reply = choose
        choose = nil
        reply?(choice)
    }

    private func show(_ make: (UpdateOffer) -> UpdatePhase) {
        guard let offer else { return }
        phase = make(offer)
    }
}
