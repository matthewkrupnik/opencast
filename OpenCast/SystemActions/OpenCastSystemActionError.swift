import Foundation

nonisolated enum OpenCastSystemActionError: Error, CustomLocalizedStringResourceConvertible {
    case unavailable
    case noUnplayedEpisode
    case libraryUnavailable
    case playbackFailed
    case queueFailed
    case queryTooLarge
    case unsupportedPlaybackOptions
    case playlistHasNoUnplayedEpisodes
    case nothingPlaying

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .unavailable: "This content is no longer available in Unspliced."
        case .noUnplayedEpisode: "This show has no cached unplayed episodes."
        case .libraryUnavailable: "Unspliced could not load your library. Open the app and try again."
        case .playbackFailed: "Unspliced could not start playback."
        case .queueFailed: "Unspliced could not save the rest of the playlist."
        case .queryTooLarge: "Choose up to 100 items at a time."
        case .unsupportedPlaybackOptions: "Unspliced cannot apply those playback or queue options to this content."
        case .playlistHasNoUnplayedEpisodes: "Nothing to play. Every episode in this playlist is played or unavailable."
        case .nothingPlaying: "Nothing is playing in Unspliced."
        }
    }
}
