import Foundation
import Testing
@testable import OpenCast

@Suite("Ad analysis backend configuration")
struct AdAnalysisBackendConfigurationTests {
    @Test("A blank or unexpanded build setting means no worker")
    func blankSettingHasNoWorker() {
        #expect(AdAnalysisBackendConfiguration.debug(environment: [:], setting: nil) == nil)
        #expect(AdAnalysisBackendConfiguration.debug(environment: [:], setting: "  ") == nil)
        #expect(AdAnalysisBackendConfiguration.debug(environment: [:], setting: "$(AD_ANALYSIS_WORKER)") == nil)
    }

    @Test("The host setting becomes an https base URL with App Attest")
    func hostSettingUsesAppAttest() throws {
        let configuration = try #require(
            AdAnalysisBackendConfiguration.debug(environment: [:], setting: "ad-analysis.example.com/")
        )
        #expect(configuration.workerBaseURL.absoluteString == "https://ad-analysis.example.com")
        #expect(configuration.authentication == .appAttest(keychainService: AdAnalysisAppAttestKeychainServices.development))
    }

    @Test("Debug environment overrides select the bearer lane")
    func debugOverridesSelectBearer() throws {
        let configuration = try #require(AdAnalysisBackendConfiguration.debug(
            environment: [
                "OPENCAST_AD_ANALYSIS_BASE_URL": "https://staging.example.com",
                "OPENCAST_AD_ANALYSIS_CLIENT_TOKEN": "token",
            ],
            setting: "ad-analysis.example.com"
        ))
        #expect(configuration.workerBaseURL.absoluteString == "https://staging.example.com")
        #expect(configuration.authentication == .bearer(clientToken: "token"))
    }

    @Test("The Debug build setting token selects the bearer lane; the environment wins")
    func buildSettingTokenSelectsBearer() throws {
        let fromSetting = try #require(AdAnalysisBackendConfiguration.debug(
            environment: [:], setting: "ad-analysis.example.com", tokenSetting: "from-xcconfig"
        ))
        #expect(fromSetting.authentication == .bearer(clientToken: "from-xcconfig"))
        let fromEnvironment = try #require(AdAnalysisBackendConfiguration.debug(
            environment: ["OPENCAST_AD_ANALYSIS_CLIENT_TOKEN": "from-scheme"],
            setting: "ad-analysis.example.com",
            tokenSetting: "from-xcconfig"
        ))
        #expect(fromEnvironment.authentication == .bearer(clientToken: "from-scheme"))
        let blank = try #require(AdAnalysisBackendConfiguration.debug(
            environment: [:], setting: "ad-analysis.example.com", tokenSetting: ""
        ))
        #expect(blank.authentication == .appAttest(keychainService: AdAnalysisAppAttestKeychainServices.development))
    }

    @Test("A job handle matches only its own transcript fingerprint")
    func jobHandleMatchesFingerprint() {
        #expect(EpisodeAdAnalysisJobHandle.matches("a3.20261020b.abcdef0123", fingerprint: "abcdef0123"))
        #expect(EpisodeAdAnalysisJobHandle.matches("abcdef0123", fingerprint: "abcdef0123"))
        #expect(!EpisodeAdAnalysisJobHandle.matches("a3.20261020b.abcdef0123", fingerprint: "other00000"))
        #expect(!EpisodeAdAnalysisJobHandle.matches("a3..abcdef0123", fingerprint: "abcdef0123"))
    }
}
