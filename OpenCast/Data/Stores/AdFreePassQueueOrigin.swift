enum AdFreePassQueueOrigin: String, Equatable {
    case manual
    case auto
    /// Queued by a play or a download rather than by a tap.
    var isUnattended: Bool {
        self != .manual
    }
}
