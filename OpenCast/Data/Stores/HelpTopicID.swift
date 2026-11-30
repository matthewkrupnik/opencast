import Foundation

nonisolated enum HelpTopicID {
    static let voiceBoost = "voice-boost"
    static let adDetection = "ad-detection"
    static let aiKeys = "ai-keys"
    static let transcriptionEngines = "transcription-engines"
    static let iCloudSync = "icloud-sync"
    static let storage = "storage"
    static let notifications = "notifications"
    static let siri = "siri"

    static let all = [
        voiceBoost,
        adDetection,
        aiKeys,
        transcriptionEngines,
        iCloudSync,
        storage,
        notifications,
        siri,
    ]
}
