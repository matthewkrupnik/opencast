import Foundation

/// Everything a playlist's evaluation depends on. A token the rule
/// does not read stays nil, so an unrelated change never recomputes it and a
/// view reading the key never observes it.
nonisolated struct SmartPlaylistEvaluationKey: Hashable, Sendable {
    let ruleJSON: String
    let episodeRevision: Int
    let progressRevision: Int?
    let downloadsRevision: Int?
    let referenceDate: Date?
}
