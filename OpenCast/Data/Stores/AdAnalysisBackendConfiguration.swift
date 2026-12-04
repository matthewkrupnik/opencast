import Foundation

nonisolated enum AdAnalysisBackendAuthentication: Sendable, Equatable {
    #if DEBUG
    /// The worker's `AD_ANALYSIS_CLIENT_TOKEN`, for simulators and Debug
    /// builds, which cannot attest against a production lane.
    case bearer(clientToken: String)
    #endif
    case appAttest(keychainService: String)
}

/// The self-hosted AdAnalysisWorker that ad detection uses when the
/// listener has saved no key of their own. The host (and optional path) is
/// a build setting (`AD_ANALYSIS_WORKER`, set in the git-ignored
/// `Config/Secrets.xcconfig`) surfaced through Info.plist; blank means no
/// worker, and runs without a key show the key screen.
nonisolated struct AdAnalysisBackendConfiguration: Sendable, Equatable {
    static let infoPlistKey = "OpenCastAdAnalysisWorker"
    /// Debug builds only: `AD_ANALYSIS_CLIENT_TOKEN[config=Debug]` in
    /// `Config/Secrets.xcconfig`. Release builds expand it to nothing.
    static let clientTokenInfoPlistKey = "OpenCastAdAnalysisClientToken"

    let workerBaseURL: URL
    let authentication: AdAnalysisBackendAuthentication

    /// Nil when no worker is configured.
    nonisolated static let current: Self? = {
        let setting = Bundle.main.object(forInfoDictionaryKey: infoPlistKey) as? String
        #if DEBUG
        return debug(
            environment: ProcessInfo.processInfo.environment,
            setting: setting,
            tokenSetting: Bundle.main.object(forInfoDictionaryKey: clientTokenInfoPlistKey) as? String
        )
        #else
        guard let workerBaseURL = NotificationBackendConfiguration.workerURL(from: setting) else { return nil }
        #if INTERNAL_NOTIFICATIONS_DIAGNOSTICS
        let keychainService = AdAnalysisAppAttestKeychainServices.prodStaging
        #else
        let keychainService = AdAnalysisAppAttestKeychainServices.production
        #endif
        return Self(workerBaseURL: workerBaseURL, authentication: .appAttest(keychainService: keychainService))
        #endif
    }()

    #if DEBUG
    /// `OPENCAST_AD_ANALYSIS_BASE_URL` overrides the build setting. A client
    /// token, from `OPENCAST_AD_ANALYSIS_CLIENT_TOKEN` or else the build
    /// setting, selects the bearer lane.
    static func debug(environment: [String: String], setting: String?, tokenSetting: String? = nil) -> Self? {
        guard let workerBaseURL = NotificationBackendConfiguration.workerURL(
            from: environment["OPENCAST_AD_ANALYSIS_BASE_URL"] ?? setting
        ) else {
            return nil
        }
        if let clientToken = (environment["OPENCAST_AD_ANALYSIS_CLIENT_TOKEN"] ?? tokenSetting)?
            .trimmingCharacters(in: .whitespacesAndNewlines), !clientToken.isEmpty, !clientToken.hasPrefix("$(") {
            return Self(workerBaseURL: workerBaseURL, authentication: .bearer(clientToken: clientToken))
        }
        return Self(
            workerBaseURL: workerBaseURL,
            authentication: .appAttest(keychainService: AdAnalysisAppAttestKeychainServices.development)
        )
    }
    #endif
}

nonisolated enum AdAnalysisAppAttestKeychainServices {
    static let development = "mk.lan.opencast.ad-analysis-security.development"
    static let prodStaging = "mk.lan.opencast.ad-analysis-security.prod-staging"
    static let production = "mk.lan.opencast.ad-analysis-security.production"

    static let all = [development, prodStaging, production]
}
