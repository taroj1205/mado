import AVFAudio
import Foundation
import os

@MainActor
public final class Microphone {
    struct Chunk: Sendable {
        let session: Int
        let samples: [Float]
        let sampleRate: Double
    }

    nonisolated private static let silence = -50.0
    nonisolated private static let loud = -10.0
    nonisolated private static let decibelsPerPowerDecade = 10.0

    let hardware: MicrophoneEngine
    private let sampleRate: Double
    nonisolated private let pending = OSAllocatedUnfairLock<[Chunk]>(initialState: [])
    private var converter: AVAudioConverter?
    public private(set) var recorded: [Float] = []
    private var onLevel: (@MainActor (Double) -> Void)?
    private var onFailure: (@MainActor (any Error) -> Void)?
    private var session = 0

    public var isRunning: Bool {
        onLevel != nil
    }

    public convenience init(sampleRate: Double) {
        self.init(sampleRate: sampleRate, makeEngine: AVAudioEngine.init)
    }

    init(sampleRate: Double, makeEngine: @escaping @Sendable () -> AVAudioEngine) {
        self.sampleRate = sampleRate
        hardware = MicrophoneEngine(makeEngine: makeEngine)
    }

    nonisolated private static func mono(at rate: Double) -> AVAudioFormat? {
        AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: 1, interleaved: false)
    }

    nonisolated static func level(decibels: Double) -> Double {
        min(max((decibels - silence) / (loud - silence), 0), 1)
    }

    nonisolated static func level(of buffer: AVAudioPCMBuffer) -> Double {
        let count = Int(buffer.frameLength)
        guard count > 0, let channels = unsafe buffer.floatChannelData else { return 0 }
        let samples = unsafe UnsafeBufferPointer(start: channels[0], count: count)
        let power = unsafe samples.reduce(0) { $0 + Double($1) * Double($1) } / Double(count)
        return level(decibels: decibelsPerPowerDecade * log10(power))
    }

    nonisolated static func samples(of buffer: AVAudioPCMBuffer) -> [Float] {
        guard let channels = unsafe buffer.floatChannelData else { return [] }
        return unsafe Array(UnsafeBufferPointer(start: channels[0], count: Int(buffer.frameLength)))
    }

    public func start(
        onLevel: @escaping @MainActor (Double) -> Void,
        onFailure: @escaping @MainActor (any Error) -> Void
    ) {
        stop()
        self.onLevel = onLevel
        self.onFailure = onFailure
        open()
    }

    @discardableResult
    public func stop() -> [Float] {
        guard isRunning else { return [] }
        defer {
            recorded = []
            converter = nil
        }
        drain()
        onLevel = nil
        onFailure = nil
        session += 1
        hardware.close()
        return recorded
    }

    private func drain() {
        let chunks = pending.withLock { queued in
            defer { queued = [] }
            return queued
        }
        for chunk in chunks where chunk.session == session {
            record(chunk.samples, at: chunk.sampleRate)
        }
    }

    func record(_ chunk: [Float], at chunkRate: Double) {
        guard let input = Self.mono(at: chunkRate), let speech = Self.mono(at: sampleRate),
            let buffer = AVAudioPCMBuffer(
                pcmFormat: input, frameCapacity: AVAudioFrameCount(chunk.count)),
            let channels = unsafe buffer.floatChannelData
        else { return }
        if converter?.inputFormat != input {
            converter = AVAudioConverter(from: input, to: speech)
        }
        let frames = AVAudioFrameCount((Double(chunk.count) * sampleRate / chunkRate).rounded(.up))
        guard let converter,
            let output = AVAudioPCMBuffer(pcmFormat: speech, frameCapacity: frames)
        else { return }
        buffer.frameLength = buffer.frameCapacity
        _ = unsafe UnsafeMutableBufferPointer(start: channels[0], count: chunk.count)
            .update(fromContentsOf: chunk)
        var unread: AVAudioPCMBuffer? = buffer
        unsafe converter.convert(to: output, error: nil) { _, status in
            defer { unread = nil }
            unsafe status.pointee = unread == nil ? .noDataNow : .haveData
            return unread
        }
        recorded += Self.samples(of: output)
    }

    private func open() {
        session += 1
        let current = session
        hardware.open { [weak self, pending] buffer in
            let chunk = Chunk(
                session: current, samples: Self.samples(of: buffer),
                sampleRate: buffer.format.sampleRate)
            pending.withLock { $0.append(chunk) }
            let level = Self.level(of: buffer)
            DispatchQueue.main.async { self?.deliver(level, in: current) }
        } onChange: { [weak self] in
            DispatchQueue.main.async { self?.restart(in: current) }
        } onFailure: { [weak self] error in
            DispatchQueue.main.async { self?.fail(error, in: current) }
        }
    }

    private func deliver(_ level: Double, in delivered: Int) {
        guard delivered == session, isRunning else { return }
        drain()
        onLevel?(level)
    }

    private func restart(in current: Int) {
        guard current == session, isRunning else { return }
        drain()
        hardware.close()
        open()
    }

    private func fail(_ error: any Error, in current: Int) {
        guard current == session, isRunning else { return }
        let failed = onFailure
        stop()
        failed?(error)
    }
}
