import Foundation

/// The AdAnalysisWorker: runs without a key of the listener's own submit
/// there, and server jobs an earlier launch started are polled to the end.
nonisolated protocol EpisodeAdAnalysisClient: Sendable {
    /// False for a build with no worker: runs without a key show the key screen.
    var isConfigured: Bool { get }
    func analyze(_ request: EpisodeAdAnalysisAPIRequest) async throws -> EpisodeAdAnalysisSubmitOutcome
    func pollJob(id: String) async throws -> EpisodeAdAnalysisJobPollOutcome
    /// Delete Data: asks the worker to forget this install's App Attest key.
    func deregisterInstall() async throws
}

/// Defaults for a client that only polls jobs an earlier launch started.
nonisolated extension EpisodeAdAnalysisClient {
    var isConfigured: Bool { false }

    func analyze(_ request: EpisodeAdAnalysisAPIRequest) async throws -> EpisodeAdAnalysisSubmitOutcome {
        throw EpisodeAdAnalysisError.clientDisabled
    }

    func deregisterInstall() async throws {}
}
