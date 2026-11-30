import Foundation

/// Grammar agreement resolves only on the attributed localization path, which also parses
/// Markdown in interpolated values, so only the count phrase goes through it; names and
/// titles use `String(localized:)`.
enum PlaylistPlaybackSourceText {
    static func miniPlayerRemainingSegment(remainingCount: Int) -> String {
        String(localized: " · \(remainingCount) left")
    }

    static func miniPlayerAccessibilityValue(title: String, name: String, remainingCount: Int) -> String {
        guard remainingCount >= 1 else {
            return String(localized: "\(title), playing from \(name)")
        }
        return String(localized: "\(title), playing from \(name), \(remainingCount) left")
    }

    static func pillLabel(name: String) -> String {
        String(localized: "Playing from \(name)")
    }

    static func showPlaylistMenuTitle(name: String) -> String {
        String(localized: "Go to \(name)")
    }
}
