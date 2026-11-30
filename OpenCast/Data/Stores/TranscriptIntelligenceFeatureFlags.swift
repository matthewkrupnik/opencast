import Foundation

/// Gate for the Private Cloud Compute transcript features (Recap, Ask).
/// Entry points stay hidden while `isEnabled` is false; it is the one
/// switch that removes the feature from a build, and it is off unless the
/// build is entitled to Private Cloud Compute. Each later operation ships
/// behind its own sub-flag until its stage closes, because the main flag is
/// live in Release builds.
enum TranscriptIntelligenceFeatureFlags {
    nonisolated static let isEnabled = PrivateCloudComputeTranscriptIntelligenceClient.isEntitled
    nonisolated static let isAskEnabled = true

    #if DEBUG
    nonisolated static let enableArgument = "--transcript-intelligence-enabled"
    nonisolated static let enableEnvironmentKey = "OPENCAST_TRANSCRIPT_INTELLIGENCE_ENABLED"
    nonisolated static let enableAskArgument = "--transcript-intelligence-ask-enabled"
    nonisolated static let enableAskEnvironmentKey = "OPENCAST_TRANSCRIPT_INTELLIGENCE_ASK_ENABLED"
    #endif

    nonisolated static var isEnabledForProcess: Bool {
        #if DEBUG
        if isRequested(argument: enableArgument, environmentKey: enableEnvironmentKey) {
            return true
        }
        #endif
        return isEnabled
    }

    nonisolated static var isAskEnabledForProcess: Bool {
        guard isEnabledForProcess else {
            return false
        }
        #if DEBUG
        if isRequested(argument: enableAskArgument, environmentKey: enableAskEnvironmentKey) {
            return true
        }
        #endif
        return isAskEnabled
    }

    #if DEBUG
    private nonisolated static func isRequested(argument: String, environmentKey: String) -> Bool {
        let processInfo = ProcessInfo.processInfo
        return processInfo.arguments.contains(argument) || processInfo.environment[environmentKey] == "1"
    }
    #endif
}
