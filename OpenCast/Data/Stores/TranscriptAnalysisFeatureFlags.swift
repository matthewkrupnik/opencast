/// Each flag also admits its sentence into the generate disclosure, which must never claim
/// something that isn't live.
enum TranscriptAnalysisFeatureFlags {
    /// Chapters & Summary runs on the device with the listener's own provider
    /// key (or the built-in key), so it never charges transcription minutes.
    /// While false the ready-state cost label, the needs-minutes surfaces and
    /// the disclosure's minutes sentence stay dark.
    nonisolated static let chargesTranscriptionMinutes = false
}
