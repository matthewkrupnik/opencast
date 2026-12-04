import Foundation

typealias EpisodeAdAnalysisSubmitOutcome = AnalysisJobSubmitOutcome<EpisodeAdAnalysisAPIResponse>

/// Talks to the self-hosted AdAnalysisWorker: submits a transcript and polls
/// the job it accepts. Public builds authenticate with App Attest; Debug
/// builds may use the worker's bearer token instead.
nonisolated struct URLSessionEpisodeAdAnalysisClient: EpisodeAdAnalysisClient {
    private static let analyzePath = "/v1/ad-analysis/transcript"

    /// Submits answer promptly (202, or a cached completed result); the
    /// ceiling covers App Attest handshakes and large cached bodies, not model time.
    static let analyzeTimeout: TimeInterval = 90
    static let pollTimeout: TimeInterval = 30

    let configuration: AdAnalysisBackendConfiguration
    private let transport: any AppAttestHTTPTransport
    private let appAttestService: any AppAttestServiceProtocol
    private let credentials: AppAttestCredentialService
    private let secureClient: AppAttestSecureAPIClient

    init(
        configuration: AdAnalysisBackendConfiguration,
        transport: any AppAttestHTTPTransport = URLSession.shared,
        appAttestService: any AppAttestServiceProtocol = DeviceCheckAppAttestService.shared
    ) {
        self.configuration = configuration
        self.transport = transport
        self.appAttestService = appAttestService
        let keychainService = switch configuration.authentication {
        #if DEBUG
        case .bearer: AdAnalysisAppAttestKeychainServices.development
        #endif
        case .appAttest(let keychainService): keychainService
        }
        let api = AppAttestAPIClient(
            configuration: .init(baseURL: configuration.workerBaseURL, keychainService: keychainService),
            transport: transport
        )
        credentials = AppAttestCredentialService(
            appAttestService: appAttestService,
            apiClient: api,
            keychain: AppAttestKeychain(service: keychainService)
        )
        secureClient = AppAttestSecureAPIClient(apiClient: api, appAttestService: appAttestService)
    }

    var isConfigured: Bool { true }

    func analyze(_ requestBody: EpisodeAdAnalysisAPIRequest) async throws -> EpisodeAdAnalysisSubmitOutcome {
        let outcome = try await send(
            path: Self.analyzePath,
            payload: requestBody,
            timeout: Self.analyzeTimeout,
            response: EpisodeAdAnalysisSubmitOutcome.self
        )
        if case .accepted(let jobID, _) = outcome,
           !EpisodeAdAnalysisJobHandle.matches(jobID, fingerprint: requestBody.transcript.fingerprint) {
            throw EpisodeAdAnalysisHTTPError(statusCode: -1, code: "job_id_mismatch", detail: nil)
        }
        return outcome
    }

    func deregisterInstall() async throws {
        guard case .appAttest(let keychainService) = configuration.authentication else { return }
        _ = try await AppAttestInstallDeregistration(
            baseURL: configuration.workerBaseURL,
            keychainService: keychainService,
            transport: transport,
            appAttestService: appAttestService,
            keepsInstallID: false
        ).deregisterIfRegistered()
    }

    func pollJob(id: String) async throws -> EpisodeAdAnalysisJobPollOutcome {
        try await send(
            path: "/v1/ad-analysis/jobs/\(id)",
            payload: EpisodeAdAnalysisJobPollRequest(jobID: id),
            timeout: Self.pollTimeout,
            response: EpisodeAdAnalysisJobPollOutcome.self
        )
    }

    private func send<Payload: Encodable & Sendable, Response: Decodable & Sendable>(
        path: String,
        payload: Payload,
        timeout: TimeInterval,
        response: Response.Type
    ) async throws -> Response {
        switch configuration.authentication {
        #if DEBUG
        case .bearer(let clientToken):
            var request = URLRequest(url: configuration.workerBaseURL.appending(path: path))
            request.httpMethod = "POST"
            request.timeoutInterval = timeout
            request.setValue("application/json", forHTTPHeaderField: "content-type")
            request.setValue("application/json", forHTTPHeaderField: "accept")
            request.setValue("Bearer \(clientToken)", forHTTPHeaderField: "authorization")
            request.httpBody = try EpisodeAdAnalysisJSONCoding.encoder().encode(payload)
            let (data, urlResponse) = try await transport.data(for: request)
            return try Self.decode(data: data, urlResponse: urlResponse, response: response)
        #endif
        case .appAttest:
            guard appAttestService.isSupported else {
                throw EpisodeAdAnalysisError.appAttestUnavailable
            }
            do {
                return try await credentials.withFreshCredentialOnRecoverableFailure { credential in
                    try await secureClient.sendRawPayload(
                        path: path,
                        installID: credential.installID,
                        keyID: credential.keyID,
                        payload: try AppAttestSignedPayloadJSONCoding.payloadString(payload),
                        timeout: timeout,
                        response: response
                    )
                }
            } catch let error as AppAttestHTTPError {
                throw EpisodeAdAnalysisHTTPError(
                    statusCode: error.statusCode,
                    code: error.code,
                    detail: error.detail,
                    failure: error.failure
                )
            }
        }
    }

    #if DEBUG
    private static func decode<Response: Decodable>(
        data: Data,
        urlResponse: URLResponse,
        response: Response.Type
    ) throws -> Response {
        guard let httpResponse = urlResponse as? HTTPURLResponse else {
            throw EpisodeAdAnalysisHTTPError(statusCode: -1, code: "invalid_response", detail: nil)
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            let error = try? EpisodeAdAnalysisJSONCoding.decoder().decode(AppAttestErrorResponse.self, from: data)
            throw EpisodeAdAnalysisHTTPError(
                statusCode: httpResponse.statusCode,
                code: error?.error ?? "http_\(httpResponse.statusCode)",
                detail: error?.detail,
                failure: error?.failure
            )
        }
        return try EpisodeAdAnalysisJSONCoding.decoder().decode(response, from: data)
    }
    #endif
}

nonisolated struct EpisodeAdAnalysisJobPollRequest: Codable, Sendable, Equatable {
    var jobID: String

    enum CodingKeys: String, CodingKey {
        case jobID = "job_id"
    }
}

/// A worker's answer to a job submit: the finished response when it ran
/// synchronously, or the accepted job to poll.
nonisolated enum AnalysisJobSubmitOutcome<Response: Decodable & Sendable & Equatable>: Decodable, Sendable, Equatable {
    case completed(Response)
    case accepted(jobID: String, pollAfter: TimeInterval)

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: AnalysisJobEnvelopeCodingKeys.self)
        guard container.contains(.jobID) else {
            self = .completed(try Response(from: decoder))
            return
        }
        let jobID = try container.decode(String.self, forKey: .jobID)
        let state = try container.decode(String.self, forKey: .state)
        guard state == "running" else {
            throw DecodingError.dataCorruptedError(
                forKey: .state,
                in: container,
                debugDescription: "Unknown analysis job state: \(state)"
            )
        }
        self = .accepted(
            jobID: jobID,
            pollAfter: try container.decodeIfPresent(TimeInterval.self, forKey: .pollAfter) ?? 5
        )
    }
}

/// The worker's job handle carries the transcript fingerprint, optionally
/// behind an `a3.<revision>.` namespace.
nonisolated enum EpisodeAdAnalysisJobHandle {
    static func fingerprint(_ handle: String) -> String? {
        let value: String
        if handle.hasPrefix("a3.") {
            let parts = handle.split(separator: ".", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count == 3, (1...24).contains(parts[1].utf8.count),
                  parts[1].utf8.allSatisfy({ (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) })
            else { return nil }
            value = String(parts[2])
        } else {
            value = handle
        }
        guard (8...128).contains(value.utf8.count), value.utf8.allSatisfy({
            (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || [45, 46, 95].contains($0)
        }) else { return nil }
        return value
    }

    static func matches(_ handle: String, fingerprint expected: String) -> Bool {
        fingerprint(handle) == expected
    }
}
