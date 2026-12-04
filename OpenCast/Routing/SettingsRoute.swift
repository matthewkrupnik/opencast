import Foundation

enum SettingsRoute: Hashable {
    case playback
    case sleepTimer
    case lookAndFeel
    case appIcon
    case notifications
    case transcription
    case adSkipping
    case skipSound
    case aiServices
    case sync
    case storage
    case importExport
    case listeningHistory
    case help
    case helpTopic(id: String)
    case about
    case acknowledgements
    case acknowledgement(id: String)
    case diagnostics
    case refreshLogs
    case deleteData
}
