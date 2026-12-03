import Foundation
import OpenCastCore

struct PlaybackMediaSessionValues: Equatable {
    let episodeID: EpisodeID
    let title: String
    let showName: String
    let releaseDate: Date?
    let artworkURL: URL?
    /// The episode artwork, when chapter art is what `artworkURL` names.
    let fallbackArtworkURL: URL?
    let duration: TimeInterval?
    let elapsedTime: TimeInterval
    let defaultPlaybackRate: Float
    let state: PlaybackState

    init?(_ snapshot: PlaybackSnapshot, resolvedDuration: TimeInterval?) {
        guard let episode = snapshot.currentEpisode else { return nil }
        episodeID = episode.id
        title = episode.title
        showName = episode.podcastTitle
        releaseDate = episode.publishedAt
        artworkURL = snapshot.displayArtworkURL
        fallbackArtworkURL = artworkURL == episode.artworkURL ? nil : episode.artworkURL
        duration = snapshot.bestFiniteDuration(preferring: resolvedDuration)
        elapsedTime = clampPlaybackPosition(snapshot.position, to: duration)
        defaultPlaybackRate = snapshot.rate.isFinite && snapshot.rate > 0 ? snapshot.rate : 1
        state = snapshot.state
    }

    var playbackRate: Float {
        state == .playing ? defaultPlaybackRate : 0
    }

    var availableCommands: Set<PlaybackMediaCommand.Kind> {
        // Pause stays available while paused: Siri's audio interruption pauses
        // playback before Siri sends its pause command, and rejecting that command
        // makes Siri report a failure even though playback is paused.
        var commands: Set<PlaybackMediaCommand.Kind> = [
            .pause, .togglePlayPause, .skipForward, .skipBackward, .next, .previous, .changeRate
        ]
        if state != .playing && state != .buffering { commands.insert(.play) }
        if duration != nil { commands.insert(.seek) }
        return commands
    }
}
