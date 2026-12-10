import ApplicationServices
import AVFoundation
import CoreLocation
import EventKit

struct SystemPermissionProbe: PermissionProbe {
    @MainActor private static let locations = CLLocationManager()

    static func flag(_ granted: Bool) -> PermissionStatus {
        granted ? .granted : .denied
    }

    static func media(_ status: AVAuthorizationStatus) -> PermissionStatus {
        switch status {
        case .authorized: .granted

        case .notDetermined: .notDetermined

        case .denied, .restricted: .denied

        @unknown default: .denied
        }
    }

    static func calendar(_ status: EKAuthorizationStatus) -> PermissionStatus {
        switch status {
        case .fullAccess: .granted

        case .notDetermined: .notDetermined

        case .denied, .restricted, .writeOnly: .denied

        @unknown default: .denied
        }
    }

    static func location(_ status: CLAuthorizationStatus) -> PermissionStatus {
        switch status {
        case .authorizedAlways: .granted

        case .notDetermined: .notDetermined

        case .denied, .restricted: .denied

        @unknown default: .denied
        }
    }

    func status(for permission: Permission) -> PermissionStatus {
        switch permission {
        case .accessibility:
            Self.flag(AXIsProcessTrusted())

        case .inputMonitoring:
            Self.flag(CGPreflightListenEventAccess())

        case .screenRecording:
            Self.flag(CGPreflightScreenCaptureAccess())

        case .microphone:
            Self.media(AVCaptureDevice.authorizationStatus(for: .audio))

        case .camera:
            Self.media(AVCaptureDevice.authorizationStatus(for: .video))

        case .calendars:
            Self.calendar(EKEventStore.authorizationStatus(for: .event))

        case .location:
            MainActor.assumeIsolated { Self.location(Self.locations.authorizationStatus) }
        }
    }

    func request(_ permission: Permission) async {
        switch permission {
        case .accessibility:
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)

        case .inputMonitoring:
            _ = CGRequestListenEventAccess()

        case .screenRecording:
            _ = CGRequestScreenCaptureAccess()

        case .microphone:
            _ = await AVCaptureDevice.requestAccess(for: .audio)

        case .camera:
            _ = await AVCaptureDevice.requestAccess(for: .video)

        case .calendars:
            _ = try? await EKEventStore().requestFullAccessToEvents()

        case .location:
            await MainActor.run { Self.locations.requestWhenInUseAuthorization() }
        }
    }
}
