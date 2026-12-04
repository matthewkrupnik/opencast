import Foundation

/// A build with no AdAnalysisWorker: nothing is submitted, and every poll
/// reads as an unknown job.
nonisolated struct NoServiceEpisodeAdAnalysisClient: EpisodeAdAnalysisClient {
    func pollJob(id: String) async throws -> EpisodeAdAnalysisJobPollOutcome {
        throw EpisodeAdAnalysisHTTPError(statusCode: 404, code: "job_not_found", detail: nil)
    }
}
