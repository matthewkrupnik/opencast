nonisolated struct CarPlayBrowseSnapshots: Equatable, Sendable {
    let playlists: CarPlayBrowseSnapshot
    let library: CarPlayBrowseSnapshot
    let downloads: CarPlayBrowseSnapshot
}
