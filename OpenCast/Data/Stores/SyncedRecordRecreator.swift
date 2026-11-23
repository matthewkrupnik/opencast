import Foundation
import SwiftData

/// The first half of "Re-upload iCloud Data": every synced row is replaced
/// by an identical new row (same values, same `dedupeUUID`). The CloudKit
/// mirror exports only changed keys, so rewriting a value in place can't
/// repair a stale or missing iCloud copy; a new row is exported in full as
/// a new record, and the old row's record is deleted.
///
/// Nothing is saved here. The caller saves and, in the same main-actor
/// turn, republishes the stores that hold synced rows by reference
/// (`LibraryStore.republishRecreatedSyncedRecords`), so no view reads a
/// deleted row.
enum SyncedRecordRecreator {
    /// The mirror's CloudKit record type for a synced model.
    static func recordType(_ modelType: any PersistentModel.Type) -> String {
        "CD_\(modelType)"
    }

    /// Row counts by CloudKit record type, every synced type included.
    static func localCounts(modelContext: ModelContext) throws -> [String: Int] {
        [
            recordType(SubscriptionRecord.self): try modelContext.fetchCount(FetchDescriptor<SubscriptionRecord>()),
            recordType(EpisodeProgressRecord.self): try modelContext.fetchCount(FetchDescriptor<EpisodeProgressRecord>()),
            recordType(SyncTombstoneRecord.self): try modelContext.fetchCount(FetchDescriptor<SyncTombstoneRecord>()),
            recordType(PlaylistRecord.self): try modelContext.fetchCount(FetchDescriptor<PlaylistRecord>()),
            recordType(PlaylistItemRecord.self): try modelContext.fetchCount(FetchDescriptor<PlaylistItemRecord>()),
            recordType(PlaylistTombstoneRecord.self): try modelContext.fetchCount(FetchDescriptor<PlaylistTombstoneRecord>())
        ]
    }

    /// Returns how many rows were replaced.
    @discardableResult
    static func recreateAll(modelContext: ModelContext) throws -> Int {
        var count = 0
        count += try recreate(SubscriptionRecord.self, in: modelContext) { record in
            SubscriptionRecord(
                feedURL: record.feedURL,
                title: record.title,
                author: record.author,
                artworkURL: record.artworkURL,
                subscribedAt: record.subscribedAt,
                lastRefreshAt: record.lastRefreshAt,
                isArchived: record.isArchived,
                isVoiceBoostEnabled: record.isVoiceBoostEnabled,
                isAdAutoDetectEnabled: record.isAdAutoDetectEnabled,
                isTranscriptAnalysisEnabled: record.isTranscriptAnalysisEnabled,
                skipIntroSeconds: record.skipIntroSeconds,
                skipOutroSeconds: record.skipOutroSeconds,
                playbackRate: record.playbackRate,
                dedupeUUID: record.dedupeUUID
            )
        }
        count += try recreate(EpisodeProgressRecord.self, in: modelContext) { record in
            EpisodeProgressRecord(
                episodeID: record.episodeID,
                podcastID: record.podcastID,
                position: record.position,
                duration: record.duration,
                isPlayed: record.isPlayed,
                updatedAt: record.updatedAt,
                dedupeUUID: record.dedupeUUID
            )
        }
        count += try recreate(SyncTombstoneRecord.self, in: modelContext) { record in
            let copy = SyncTombstoneRecord(
                scope: .subscription,
                feedURL: record.feedURL,
                episodeID: record.episodeID,
                deletedAt: record.deletedAt
            )
            // Raw, so a scope this build doesn't know survives.
            copy.scope = record.scope
            return copy
        }
        count += try recreate(PlaylistRecord.self, in: modelContext) { record in
            let copy = PlaylistRecord(
                playlistID: record.playlistID,
                name: record.name,
                ruleJSON: record.ruleJSON,
                hidesPlayed: record.hidesPlayed,
                tintKey: record.tintKey,
                createdAt: record.createdAt,
                updatedAt: record.updatedAt,
                dedupeUUID: record.dedupeUUID
            )
            copy.kindRawValue = record.kindRawValue
            copy.originRawValue = record.originRawValue
            return copy
        }
        count += try recreate(PlaylistItemRecord.self, in: modelContext) { record in
            PlaylistItemRecord(
                itemID: record.itemID,
                playlistID: record.playlistID,
                episodeID: record.episodeID,
                podcastID: record.podcastID,
                sortKey: record.sortKey,
                addedAt: record.addedAt,
                updatedAt: record.updatedAt,
                episodeTitle: record.episodeTitle,
                podcastTitle: record.podcastTitle,
                artworkURL: record.artworkURL,
                audioURL: record.audioURL,
                duration: record.duration,
                publishedAt: record.publishedAt,
                dedupeUUID: record.dedupeUUID
            )
        }
        count += try recreate(PlaylistTombstoneRecord.self, in: modelContext) { record in
            PlaylistTombstoneRecord(
                playlistID: record.playlistID,
                episodeID: record.episodeID,
                deletedAt: record.deletedAt
            )
        }
        return count
    }

    private static func recreate<Model: PersistentModel>(
        _ modelType: Model.Type,
        in modelContext: ModelContext,
        copy: (Model) -> Model
    ) throws -> Int {
        let records = try modelContext.fetch(FetchDescriptor<Model>())
        for record in records {
            modelContext.insert(copy(record))
            modelContext.delete(record)
        }
        return records.count
    }
}
