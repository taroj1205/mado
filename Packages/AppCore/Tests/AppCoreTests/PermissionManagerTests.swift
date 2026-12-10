import AVFoundation
import CoreLocation
import EventKit
import Foundation
import Testing

@testable import AppCore

@MainActor
@Suite struct PermissionManagerTests {
    final class OpenedURLs {
        var urls: [URL] = []
    }

    func makeManager(_ probe: FakeProbe, opened: OpenedURLs) -> PermissionManager {
        PermissionManager(probe: probe, interval: .milliseconds(10)) { opened.urls.append($0) }
    }

    func makeManager(_ probe: FakeProbe) -> PermissionManager {
        makeManager(probe, opened: OpenedURLs())
    }

    @Test func readsInitialStatuses() {
        let probe = FakeProbe()
        probe.set(.accessibility, .granted)
        probe.set(.microphone, .notDetermined)
        let manager = makeManager(probe)
        #expect(manager.status(for: .accessibility) == .granted)
        #expect(manager.status(for: .inputMonitoring) == .denied)
        #expect(manager.status(for: .screenRecording) == .denied)
        #expect(manager.status(for: .microphone) == .notDetermined)
    }

    @Test func refreshReflectsToggling() {
        let probe = FakeProbe()
        let manager = makeManager(probe)
        probe.set(.screenRecording, .granted)
        #expect(manager.status(for: .screenRecording) == .denied)
        manager.refresh()
        #expect(manager.status(for: .screenRecording) == .granted)
        probe.set(.screenRecording, .denied)
        manager.refresh()
        #expect(manager.status(for: .screenRecording) == .denied)
    }

    @Test func calendarsAndLocationAreManaged() {
        let probe = FakeProbe()
        probe.set(.calendars, .granted)
        probe.set(.location, .notDetermined)
        let manager = makeManager(probe)
        #expect(manager.statuses[.calendars] == .granted)
        #expect(manager.statuses[.location] == .notDetermined)
    }

    @Test func onChangeRunsOnlyWhenAStatusChanges() {
        let probe = FakeProbe()
        let manager = makeManager(probe)
        var changes = 0
        manager.onChange = { changes += 1 }
        manager.refresh()
        #expect(changes == 0)
        probe.set(.accessibility, .granted)
        manager.refresh()
        manager.refresh()
        #expect(changes == 1)
    }

    @Test func pollingRunsOnlyWhileWatched() async throws {
        let probe = FakeProbe()
        let manager = makeManager(probe)
        #expect(!manager.isPolling)
        manager.beginWatching()
        #expect(manager.isPolling)
        probe.set(.inputMonitoring, .granted)
        try await waitUntil { manager.status(for: .inputMonitoring) == .granted }
        manager.endWatching()
        #expect(!manager.isPolling)
        probe.set(.inputMonitoring, .denied)
        try await Task.sleep(for: .milliseconds(80))
        #expect(manager.status(for: .inputMonitoring) == .granted)
    }

    @Test func watchingFromOnChangeDuringTheFirstRefreshStillStopsPolling() async throws {
        let probe = FakeProbe()
        probe.set(.accessibility, .granted)
        let manager = makeManager(probe)
        manager.onChange = { manager.beginWatching() }
        probe.set(.accessibility, .denied)
        manager.beginWatching()
        manager.onChange = nil
        manager.endWatching()
        manager.endWatching()
        #expect(!manager.isPolling)
        probe.set(.screenRecording, .granted)
        try await Task.sleep(for: .milliseconds(80))
        #expect(manager.status(for: .screenRecording) == .denied)
    }

    @Test func overlappingScreensShareOnePoll() {
        let manager = makeManager(FakeProbe())
        manager.beginWatching()
        manager.beginWatching()
        manager.endWatching()
        #expect(manager.isPolling)
        manager.endWatching()
        #expect(!manager.isPolling)
        manager.endWatching()
        #expect(!manager.isPolling)
    }

    @Test func opensSettingsPane() {
        let opened = OpenedURLs()
        let manager = makeManager(FakeProbe(), opened: opened)
        for permission in PermissionManager.managed {
            manager.openSettings(for: permission)
        }
        let base = "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?"
        #expect(
            opened.urls.map(\.absoluteString) == [
                base + "Privacy_Accessibility",
                base + "Privacy_ListenEvent",
                base + "Privacy_ScreenCapture",
                base + "Privacy_Microphone",
                base + "Privacy_Camera",
                base + "Privacy_Calendars",
                base + "Privacy_LocationServices",
            ])
    }

    @Test func requestAsksTheSystemAndReadsTheAnswer() async {
        let probe = FakeProbe()
        probe.set(.microphone, .notDetermined)
        probe.answer(.microphone, with: .granted)
        let manager = makeManager(probe)
        #expect(await manager.request(.microphone) == .granted)
        #expect(manager.statuses[.microphone] == .granted)
        #expect(probe.requests == [.microphone])
    }

    @Test func mapsMediaStatus() {
        #expect(SystemPermissionProbe.media(.authorized) == .granted)
        #expect(SystemPermissionProbe.media(.notDetermined) == .notDetermined)
        #expect(SystemPermissionProbe.media(.denied) == .denied)
        #expect(SystemPermissionProbe.media(.restricted) == .denied)
    }

    @Test func mapsCalendarStatus() {
        #expect(SystemPermissionProbe.calendar(.fullAccess) == .granted)
        #expect(SystemPermissionProbe.calendar(.notDetermined) == .notDetermined)
        #expect(SystemPermissionProbe.calendar(.writeOnly) == .denied)
        #expect(SystemPermissionProbe.calendar(.denied) == .denied)
        #expect(SystemPermissionProbe.calendar(.restricted) == .denied)
    }

    @Test func mapsLocationStatusAndOpensLocationServices() {
        #expect(SystemPermissionProbe.location(.authorizedAlways) == .granted)
        #expect(SystemPermissionProbe.location(.notDetermined) == .notDetermined)
        #expect(SystemPermissionProbe.location(.denied) == .denied)
        #expect(SystemPermissionProbe.location(.restricted) == .denied)
        #expect(
            PermissionManager.settingsURL(for: .location).absoluteString
                == "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?"
                + "Privacy_LocationServices")
    }

    func waitUntil(_ condition: @MainActor () -> Bool) async throws {
        for _ in 0..<200 where !condition() {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(condition())
    }
}
