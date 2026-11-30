import Foundation

struct EpisodeTranscriptionPlan: Equatable {
    var runEngine: EpisodeTranscriptionEngine
    var modelIdentity: EpisodeTranscriptionModelIdentity
    /// Recorded on the document.
    var languageCode: String
    /// Language handed to the engine; diverges from `languageCode` only on
    /// the English-decoding Whisper fallback for non-English podcasts.
    var runLanguageCode: String
    /// Set only by a DEBUG engine override: a completed transcript then counts only when its model
    /// identity matches exactly.
    var isEngineStrict: Bool

    var requiresInstalledWhisperModel: Bool {
        runEngine == .whisper
    }
}
