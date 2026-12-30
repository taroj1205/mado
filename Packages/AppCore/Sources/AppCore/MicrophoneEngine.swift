import AVFAudio
import Foundation
import os

final class MicrophoneEngine: @unchecked Sendable {
    enum Failure: Error {
        case noInput
    }

    private static let bus: AVAudioNodeBus = 0
    private static let bufferSize: AVAudioFrameCount = 1_024

    let queue = DispatchQueue(label: "\(Log.subsystem).microphone")
    private let makeEngine: @Sendable () -> AVAudioEngine
    private let latest = OSAllocatedUnfairLock(initialState: 0)
    private var engine: AVAudioEngine?
    private var observer: (any NSObjectProtocol)?

    init(makeEngine: @escaping @Sendable () -> AVAudioEngine) {
        self.makeEngine = makeEngine
    }

    func open(
        hear: @escaping @Sendable (AVAudioPCMBuffer) -> Void,
        onChange: @escaping @Sendable () -> Void,
        onFailure: @escaping @Sendable (any Error) -> Void
    ) {
        let request = latest.withLock { count in
            count += 1
            return count
        }
        queue.async {
            guard self.latest.withLock({ $0 }) == request else { return }
            do {
                try self.run(hear: hear, onChange: onChange)
            } catch {
                onFailure(error)
            }
        }
    }

    func close() {
        latest.withLock { $0 += 1 }
        queue.async { self.tearDown() }
    }

    private func run(
        hear: @escaping @Sendable (AVAudioPCMBuffer) -> Void,
        onChange: @escaping @Sendable () -> Void
    ) throws {
        let fresh = makeEngine()
        let input = fresh.inputNode
        let hardware = input.inputFormat(forBus: Self.bus)
        guard hardware.channelCount > 0, hardware.sampleRate > 0 else { throw Failure.noInput }
        input.installTap(onBus: Self.bus, bufferSize: Self.bufferSize, format: nil) { buffer, _ in
            hear(buffer)
        }
        observer = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: fresh, queue: nil
        ) { _ in onChange() }
        engine = fresh
        do {
            try fresh.start()
        } catch {
            tearDown()
            throw error
        }
    }

    private func tearDown() {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
        observer = nil
        engine?.inputNode.removeTap(onBus: Self.bus)
        engine?.stop()
        engine = nil
    }
}
