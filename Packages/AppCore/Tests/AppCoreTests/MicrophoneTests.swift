import AVFAudio
import Foundation
import os
import Testing

@testable import AppCore

@Suite struct MicrophoneTests {
    private enum EngineFailure: Error {
        case formatNotSupported
    }

    private final class TestEngine: AVAudioEngine, @unchecked Sendable {
        private static let maximumFrames: AVAudioFrameCount = 1_024
        private static let startTimeout: DispatchTimeInterval = .seconds(5)
        var failsToStart = false
        var changesConfigurationOnStart = false
        var startGate: DispatchSemaphore?
        let enteredStart = DispatchSemaphore(value: 0)
        private(set) var startedBeforeTimeout = false

        init(format: AVAudioFormat) throws {
            super.init()
            try enableManualRenderingMode(
                .offline, format: format, maximumFrameCount: Self.maximumFrames)
        }

        override func start() throws {
            if let startGate {
                enteredStart.signal()
                let deadline = DispatchTime.now() + Self.startTimeout
                startedBeforeTimeout = startGate.wait(timeout: deadline) == .success
            }
            if changesConfigurationOnStart {
                NotificationCenter.default.post(
                    name: .AVAudioEngineConfigurationChange, object: self)
            }
            if failsToStart { throw EngineFailure.formatNotSupported }
        }
    }

    private final class Engines: Sendable {
        private let prepared: [TestEngine]
        private let taken = OSAllocatedUnfairLock(initialState: 0)

        var made: Int {
            taken.withLock { $0 }
        }

        init(count: Int) throws {
            let format = try #require(
                AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
            prepared = try (0..<count).map { _ in try TestEngine(format: format) }
        }

        func next() -> AVAudioEngine {
            taken.withLock { made in
                defer { made += 1 }
                return prepared[made]
            }
        }

        subscript(index: Int) -> TestEngine {
            prepared[index]
        }
    }

    @Test func levelsSpanQuietRoomToLoudSpeech() {
        #expect(Microphone.level(decibels: -.infinity) == 0)
        #expect(Microphone.level(decibels: -60) == 0)
        #expect(Microphone.level(decibels: -50) == 0)
        #expect(Microphone.level(decibels: -30) == 0.5)
        #expect(Microphone.level(decibels: -10) == 1)
        #expect(Microphone.level(decibels: 0) == 1)
    }

    @Test func aBufferIsMeasuredByItsLoudness() throws {
        #expect(try Microphone.level(of: buffer(0, frames: 480)) == 0)
        let quiet = try Microphone.level(of: buffer(0.01, frames: 480))
        let loud = try Microphone.level(of: buffer(0.2, frames: 480))
        #expect(abs(quiet - 0.25) < 0.001)
        #expect(loud > quiet)
        #expect(try Microphone.level(of: buffer(1, frames: 480)) == 1)
    }

    @Test func anEmptyBufferIsSilent() throws {
        let empty = try buffer(1, frames: 0)
        #expect(Microphone.level(of: empty) == 0)
    }

    @MainActor
    @Test func recordingKeepsSpeechRateMonoAcrossInputRates() {
        let microphone = Microphone(sampleRate: 16_000)
        for _ in 0..<50 {
            microphone.record(tone(frames: 960, at: 48_000), at: 48_000)
        }
        for _ in 0..<25 {
            microphone.record(tone(frames: 960, at: 24_000), at: 24_000)
        }
        let samples = microphone.recorded
        #expect(abs(samples.count - 32_000) < 200)
        #expect(samples.contains { abs($0) > 0.4 })
    }

    @MainActor
    @Test func startingReturnsBeforeTheEngineFinishesStarting() async throws {
        let engines = try Engines(count: 1)
        engines[0].startGate = DispatchSemaphore(value: 0)
        let microphone = Microphone(sampleRate: 16_000, makeEngine: engines.next)
        microphone.start(onLevel: { _ in () }, onFailure: { _ in () })
        engines[0].startGate?.signal()
        await settle(microphone)
        #expect(engines[0].startedBeforeTimeout)
        #expect(microphone.isRunning)
        microphone.stop()
    }

    @MainActor
    @Test func recordingsStoppedBeforeTheirEngineStartsNeverMakeOne() async throws {
        let engines = try Engines(count: 3)
        engines[0].startGate = DispatchSemaphore(value: 0)
        let microphone = Microphone(sampleRate: 16_000, makeEngine: engines.next)
        microphone.start(onLevel: { _ in () }, onFailure: { _ in () })
        let entered = await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                continuation.resume(
                    returning: engines[0].enteredStart.wait(timeout: .now() + .seconds(5)))
            }
        }
        try #require(entered == .success)
        microphone.start(onLevel: { _ in () }, onFailure: { _ in () })
        microphone.start(onLevel: { _ in () }, onFailure: { _ in () })
        engines[0].startGate?.signal()
        await settle(microphone)
        #expect(engines.made == 2)
        #expect(microphone.isRunning)
        microphone.stop()
    }

    @MainActor
    @Test func eachRecordingUsesANewEngineAfterStartFailure() async throws {
        let engines = try Engines(count: 3)
        engines[0].failsToStart = true
        let microphone = Microphone(sampleRate: 16_000, makeEngine: engines.next)
        var failures = 0
        microphone.start(onLevel: { _ in () }, onFailure: { _ in failures += 1 })
        await settle(microphone)
        #expect(!microphone.isRunning)
        #expect(failures == 1)
        microphone.start(onLevel: { _ in () }, onFailure: { _ in failures += 1 })
        await settle(microphone)
        #expect(microphone.isRunning)
        #expect(engines.made == 2)
        microphone.stop()
        microphone.start(onLevel: { _ in () }, onFailure: { _ in failures += 1 })
        await settle(microphone)
        #expect(engines.made == 3)
        #expect(failures == 1)
        microphone.stop()
    }

    @MainActor
    @Test func configurationChangeRebuildsEngineAfterNotificationReturns() async throws {
        let engines = try Engines(count: 3)
        let microphone = Microphone(sampleRate: 16_000, makeEngine: engines.next)
        var failures = 0
        microphone.start(onLevel: { _ in () }, onFailure: { _ in failures += 1 })
        await settle(microphone)
        microphone.record(tone(frames: 960, at: 48_000), at: 48_000)
        let samples = microphone.recorded
        NotificationCenter.default.post(name: .AVAudioEngineConfigurationChange, object: engines[0])
        #expect(engines.made == 1)
        await settle(microphone, rounds: 2)
        #expect(engines.made == 2)
        #expect(microphone.isRunning)
        #expect(microphone.recorded == samples)
        #expect(failures == 0)
        microphone.stop()
    }

    @MainActor
    @Test func configurationChangeDuringStartupRebuildsTheEngine() async throws {
        let engines = try Engines(count: 3)
        engines[0].changesConfigurationOnStart = true
        let microphone = Microphone(sampleRate: 16_000, makeEngine: engines.next)
        var failures = 0
        microphone.start(onLevel: { _ in () }, onFailure: { _ in failures += 1 })
        await settle(microphone, rounds: 2)
        #expect(engines.made == 2)
        #expect(microphone.isRunning)
        #expect(failures == 0)
        microphone.stop()
    }

    @MainActor
    @Test func failedReconfigurationStopsOnceAndNextRecordingCanStart() async throws {
        let engines = try Engines(count: 3)
        engines[1].failsToStart = true
        let microphone = Microphone(sampleRate: 16_000, makeEngine: engines.next)
        var failures = 0
        microphone.start(onLevel: { _ in () }, onFailure: { _ in failures += 1 })
        await settle(microphone)
        NotificationCenter.default.post(name: .AVAudioEngineConfigurationChange, object: engines[0])
        await settle(microphone, rounds: 2)
        #expect(!microphone.isRunning)
        #expect(failures == 1)
        microphone.start(onLevel: { _ in () }, onFailure: { _ in failures += 1 })
        await settle(microphone)
        #expect(microphone.isRunning)
        #expect(engines.made == 3)
        #expect(failures == 1)
        microphone.stop()
    }

    @MainActor
    @Test func queuedConfigurationChangeDoesNotRestartANewerRecording() async throws {
        let engines = try Engines(count: 3)
        let microphone = Microphone(sampleRate: 16_000, makeEngine: engines.next)
        microphone.start(onLevel: { _ in () }, onFailure: { _ in () })
        await settle(microphone)
        NotificationCenter.default.post(name: .AVAudioEngineConfigurationChange, object: engines[0])
        microphone.start(onLevel: { _ in () }, onFailure: { _ in () })
        await settle(microphone, rounds: 2)
        #expect(engines.made == 2)
        #expect(microphone.isRunning)
        microphone.stop()
    }

    @MainActor
    private func settle(_ microphone: Microphone, rounds: Int = 1) async {
        for _ in 0..<rounds {
            await withCheckedContinuation { continuation in
                microphone.hardware.queue.async {
                    DispatchQueue.main.async { continuation.resume() }
                }
            }
        }
    }

    private func tone(frames: Int, at sampleRate: Double) -> [Float] {
        (0..<frames).map { Float(0.5 * sin(2 * Double.pi * 440 * Double($0) / sampleRate)) }
    }

    private func buffer(_ amplitude: Float, frames: AVAudioFrameCount) throws -> AVAudioPCMBuffer {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1))
        let buffer = try #require(
            AVAudioPCMBuffer(pcmFormat: format, frameCapacity: max(frames, 1)))
        buffer.frameLength = frames
        let samples = try unsafe #require(buffer.floatChannelData)
        for index in 0..<Int(frames) {
            unsafe samples[0][index] = index.isMultiple(of: 2) ? amplitude : -amplitude
        }
        return buffer
    }
}
