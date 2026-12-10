import Foundation
import whisper

@safe
final class WhisperEngine: Engine, @unchecked Sendable {
    private static let automatic = "auto"
    private static let english = "en"
    private static let tokenBuffer = 1_024
    private static let promptShareOfContext = 2
    private static let reservedForPreviousMarker = 1

    private let pointer: OpaquePointer

    init(model: URL) throws {
        var params = unsafe whisper_context_default_params()
        unsafe params.use_gpu = true
        guard
            let loaded = unsafe whisper_init_from_file_with_params(
                model.path(percentEncoded: false), params)
        else { throw Transcriber.Failure.notLoaded }
        unsafe pointer = loaded
    }

    private func language(
        of samples: [Float], among languages: [String], threads: Int32
    ) -> String {
        guard unsafe whisper_is_multilingual(pointer) != 0 else { return Self.english }
        let usable = SpeechLanguages.usable(
            languages, vocabulary: Int(unsafe whisper_model_n_vocab(pointer)))
        guard usable.count > 1 else { return usable.first ?? Self.automatic }
        let converted = samples.withUnsafeBufferPointer { buffer in
            unsafe whisper_pcm_to_mel(pointer, buffer.baseAddress, Int32(buffer.count), threads)
        }
        var probabilities = [Float](repeating: 0, count: Int(whisper_lang_max_id()) + 1)
        guard converted == 0,
            unsafe whisper_lang_auto_detect(pointer, 0, threads, &probabilities) >= 0
        else { return Self.automatic }
        let scored = usable.compactMap { code -> (code: String, score: Float)? in
            let id = Int(unsafe whisper_lang_id(code))
            return probabilities.indices.contains(id) ? (code, probabilities[id]) : nil
        }
        return scored.max { $0.score < $1.score }?.code ?? Self.automatic
    }

    func language(of samples: [Float], among languages: [String]) -> String? {
        let threads = unsafe whisper_full_default_params(WHISPER_SAMPLING_BEAM_SEARCH).n_threads
        let spoken = language(of: samples, among: languages, threads: threads)
        return spoken == Self.automatic ? nil : spoken
    }

    private func tokenCount(of text: String) -> Int {
        var tokens = [whisper_token](repeating: 0, count: Self.tokenBuffer)
        let count = unsafe whisper_tokenize(pointer, text, &tokens, Int32(tokens.count))
        return Int(abs(count))
    }

    private func initialPrompt(for words: SpeechWords, in language: String) -> String {
        let budget =
            Int(unsafe whisper_n_text_ctx(pointer)) / Self.promptShareOfContext
            - Self.reservedForPreviousMarker
        return words.prompt(in: language, fitting: budget, counting: tokenCount(of:)) ?? ""
    }

    func transcribe(
        _ samples: [Float], languages: [String], words: SpeechWords
    ) async throws -> String {
        let abort = AbortFlag()
        return try await withTaskCancellationHandler {
            try transcribe(samples, languages: languages, words: words, abort: abort)
        } onCancel: {
            abort.raise()
        }
    }

    private func transcribe(
        _ samples: [Float], languages: [String], words: SpeechWords, abort: AbortFlag
    ) throws -> String {
        var params = unsafe whisper_full_default_params(WHISPER_SAMPLING_BEAM_SEARCH)
        unsafe params.print_progress = false
        unsafe params.abort_callback = { data in
            guard let flag = unsafe data else { return false }
            return unsafe Unmanaged<AbortFlag>.fromOpaque(flag).takeUnretainedValue().isRaised
        }
        unsafe params.abort_callback_user_data = unsafe Unmanaged.passUnretained(abort).toOpaque()
        let spoken = language(of: samples, among: languages, threads: unsafe params.n_threads)
        let prompt = initialPrompt(for: words, in: spoken)
        unsafe params.carry_initial_prompt = !prompt.isEmpty
        let code = spoken.withCString { language in
            prompt.withCString { prompt in
                unsafe params.language = language
                unsafe params.initial_prompt = prompt
                return withExtendedLifetime(abort) {
                    samples.withUnsafeBufferPointer { buffer in
                        unsafe whisper_full(
                            pointer, params, buffer.baseAddress, Int32(buffer.count))
                    }
                }
            }
        }
        try Task.checkCancellation()
        guard code == 0 else { throw Transcriber.Failure.failed(code: code) }
        return Transcriber.text(
            unsafe (0..<whisper_full_n_segments(pointer)).map { index in
                unsafe String(cString: whisper_full_get_segment_text(pointer, index))
            })
    }

    deinit {
        unsafe whisper_free(pointer)
    }
}
