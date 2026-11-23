import CloudKit
import Foundation
import SwiftData
import Testing
@testable import OpenCast

@MainActor
@Suite("Replace iCloud Data")
struct ICloudReuploadTests {
    private static let instant = Date(timeIntervalSince1970: 1_700_000_000)
    private static let cutoff = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: - Recreating rows

    @Test("Every synced row is replaced by a new row with identical values")
    func recreatesEverySyncedRowWithIdenticalValues() throws {
        let container = try OpenCastModelContainerFactory.make(inMemory: true)
        let context = ModelContext(container)
        Self.insertOneOfEach(into: context)
        try context.save()
        let before = try Self.snapshot(context)
        let oldIDs = try Self.persistentIDs(context)

        let count = try SyncedRecordRecreator.recreateAll(modelContext: context)
        try context.save()

        #expect(count == 6)
        #expect(try Self.snapshot(context) == before)
        let newIDs = try Self.persistentIDs(context)
        #expect(newIDs.count == oldIDs.count)
        #expect(newIDs.isDisjoint(with: oldIDs))
    }

    /// A property the recreator doesn't copy would be lost from iCloud on
    /// every re-upload. Adding one to a synced model fails this test until
    /// `SyncedRecordRecreator` copies it and the list here is updated.
    @Test("The recreator knows every synced attribute")
    func recreatorKnowsEverySyncedAttribute() {
        let expected: [String: Set<String>] = [
            "SubscriptionRecord": [
                "feedURL", "title", "author", "artworkURL", "subscribedAt", "lastRefreshAt", "isArchived",
                "isVoiceBoostEnabled", "isAdAutoDetectEnabled", "isTranscriptAnalysisEnabled",
                "skipIntroSeconds", "skipOutroSeconds", "playbackRate", "dedupeUUID"
            ],
            "EpisodeProgressRecord": [
                "episodeID", "podcastID", "position", "duration", "isPlayed", "updatedAt", "dedupeUUID"
            ],
            "SyncTombstoneRecord": ["scope", "feedURL", "episodeID", "deletedAt"],
            "PlaylistRecord": [
                "playlistID", "name", "kindRawValue", "ruleJSON", "hidesPlayed", "tintKey", "originRawValue",
                "createdAt", "updatedAt", "dedupeUUID"
            ],
            "PlaylistItemRecord": [
                "itemID", "playlistID", "episodeID", "podcastID", "sortKey", "addedAt", "updatedAt",
                "episodeTitle", "podcastTitle", "artworkURL", "audioURL", "duration", "publishedAt", "dedupeUUID"
            ],
            "PlaylistTombstoneRecord": ["playlistID", "episodeID", "deletedAt"]
        ]
        let actual = Dictionary(
            uniqueKeysWithValues: OpenCastModelContainerFactory.syncedSchema.entities.map { entity in
                (entity.name, Set(entity.attributes.map(\.name)))
            }
        )
        #expect(actual == expected)
        #expect(entityRelationshipCount() == 0)
    }

    private func entityRelationshipCount() -> Int {
        OpenCastModelContainerFactory.syncedSchema.entities.reduce(0) { $0 + $1.relationships.count }
    }

    @Test("Local counts name every synced record type, empty ones included")
    func localCountsNameEverySyncedType() throws {
        let container = try OpenCastModelContainerFactory.make(inMemory: true)
        let context = ModelContext(container)
        context.insert(SubscriptionRecord(feedURL: "https://example.com/a.xml", title: "A"))
        try context.save()

        let counts = try SyncedRecordRecreator.localCounts(modelContext: context)

        #expect(counts == [
            "CD_SubscriptionRecord": 1,
            "CD_EpisodeProgressRecord": 0,
            "CD_SyncTombstoneRecord": 0,
            "CD_PlaylistRecord": 0,
            "CD_PlaylistItemRecord": 0,
            "CD_PlaylistTombstoneRecord": 0
        ])
    }

    @Test("The library drops its references to the replaced rows")
    func libraryRepublishesRecreatedRows() async throws {
        let container = try OpenCastModelContainerFactory.make(inMemory: true)
        let context = ModelContext(container)
        let library = LibraryStore(localCache: SQLiteLocalLibraryCacheStore.inMemory())
        context.insert(SubscriptionRecord(feedURL: "https://example.com/a.xml", title: "A"))
        context.insert(EpisodeProgressRecord(episodeID: "e1", podcastID: "https://example.com/a.xml", isPlayed: true))
        try context.save()
        _ = try library.reloadSyncedUserData(modelContext: context)
        let oldSubscription = try #require(library.subscriptions.first)
        let oldProgress = try #require(library.progressRecords.first)

        try SyncedRecordRecreator.recreateAll(modelContext: context)
        try library.saveSyncedStore(context)
        try library.republishRecreatedSyncedRecords(modelContext: context)

        let subscription = try #require(library.subscriptions.first)
        let progress = try #require(library.progressRecords.first)
        #expect(subscription !== oldSubscription)
        #expect(progress !== oldProgress)
        #expect(subscription.title == "A")
        #expect(progress.isPlayed)
        let stored = try context.fetch(FetchDescriptor<SubscriptionRecord>())
        #expect(stored.map(\.persistentModelID) == [subscription.persistentModelID])
    }

    // MARK: - Plan

    @Test("Waits until every type's new records cover its local rows")
    func waitsUntilEveryTypeIsUploaded() {
        let counts = ["CD_SubscriptionRecord": 2, "CD_EpisodeProgressRecord": 1]
        let records = [
            Self.record("s1", "CD_SubscriptionRecord", new: true),
            Self.record("s2", "CD_SubscriptionRecord", new: true),
            Self.record("s3", "CD_SubscriptionRecord", new: true),
            Self.record("old", "CD_EpisodeProgressRecord", new: false)
        ]

        let step = ICloudReuploadPlan.step(zoneRecords: records, localCounts: counts, cutoff: Self.cutoff)

        // A surplus of one type doesn't stand in for another.
        #expect(step == .waitForUpload(uploaded: 2, total: 3))
    }

    @Test("Once uploaded, every synced record older than the cutoff is a leftover")
    func removesOldSyncedRecordsOnly() {
        let counts = ["CD_SubscriptionRecord": 1, "CD_PlaylistRecord": 0]
        let records = [
            Self.record("new", "CD_SubscriptionRecord", new: true),
            Self.record("oldSub", "CD_SubscriptionRecord", new: false),
            Self.record("oldPlaylist", "CD_PlaylistRecord", new: false),
            Self.record("foreign", "CDMR", new: false),
            ICloudZoneRecord(id: Self.recordID("undated"), recordType: "CD_SubscriptionRecord", creationDate: nil)
        ]

        let step = ICloudReuploadPlan.step(zoneRecords: records, localCounts: counts, cutoff: Self.cutoff)

        #expect(step == .removeLeftovers([Self.recordID("oldSub"), Self.recordID("oldPlaylist")]))
    }

    @Test("A record created exactly at the cutoff counts as new")
    func cutoffIsInclusiveForNewRecords() {
        let records = [
            ICloudZoneRecord(id: Self.recordID("edge"), recordType: "CD_SubscriptionRecord", creationDate: Self.cutoff)
        ]

        let step = ICloudReuploadPlan.step(
            zoneRecords: records,
            localCounts: ["CD_SubscriptionRecord": 1],
            cutoff: Self.cutoff
        )

        #expect(step == .removeLeftovers([]))
    }

    // MARK: - Store

    @Test("Waits for the upload, then removes the leftovers after an export finishes")
    func removesLeftoversAfterUpload() async {
        let zone = FakeSyncedZone()
        zone.records = [Self.record("old", "CD_SubscriptionRecord", new: false)]
        let store = Self.makeStore(zone: zone)

        store.begin(cutoff: Self.cutoff) { ["CD_SubscriptionRecord": 1] }
        await store.waitForChecks()

        #expect(store.phase == .uploading(uploaded: 0, total: 1))
        #expect(zone.deletedIDs.isEmpty)
        #expect(store.isRunning)

        zone.records.append(Self.record("new", "CD_SubscriptionRecord", new: true))
        store.exportFinished(error: nil)
        await store.waitForChecks()

        #expect(zone.deletedIDs == [Self.recordID("old")])
        #expect(store.phase == .finished(removedCount: 1))
        #expect(!store.isRunning)
        #expect(store.lastErrorMessage == nil)
    }

    @Test("A failed export reports its rejected records and doesn't check")
    func failedExportIsReported() async {
        let zone = FakeSyncedZone()
        let store = Self.makeStore(zone: zone)
        store.begin(cutoff: Self.cutoff) { ["CD_SubscriptionRecord": 1] }
        await store.waitForChecks()
        let fetchesBefore = zone.fetchCount

        let rejected = CKError(.serverRejectedRequest)
        let partial = CKError(
            .partialFailure,
            userInfo: [CKPartialErrorsByItemIDKey: [Self.recordID("a"): rejected, Self.recordID("b"): rejected]]
        )
        store.exportFinished(error: partial)
        await store.waitForChecks()

        #expect(zone.fetchCount == fetchesBefore)
        let message = store.lastErrorMessage ?? ""
        #expect(message.contains("2 records rejected"))
        #expect(message.contains("CKError \(CKError.Code.serverRejectedRequest.rawValue)"))
        #expect(store.isRunning)
    }

    @Test("A failed check keeps the re-upload pending")
    func failedCheckStaysPending() async {
        let zone = FakeSyncedZone()
        zone.fetchError = CKError(.networkUnavailable)
        let store = Self.makeStore(zone: zone)

        store.begin(cutoff: Self.cutoff) { ["CD_SubscriptionRecord": 0] }
        await store.waitForChecks()

        #expect(store.isRunning)
        #expect(store.lastErrorMessage?.hasPrefix("Couldn't check iCloud") == true)
        #expect(zone.deletedIDs.isEmpty)
    }

    @Test("A relaunch resumes a pending re-upload with the same cutoff")
    func relaunchResumes() async {
        let zone = FakeSyncedZone()
        let defaults = Self.makeDefaults()
        let first = ICloudReuploadStore(zone: zone, defaults: defaults, observesExportEvents: false)
        first.begin(cutoff: Self.cutoff) { ["CD_SubscriptionRecord": 1] }
        await first.waitForChecks()
        #expect(first.isRunning)

        zone.records = [
            Self.record("old", "CD_SubscriptionRecord", new: false),
            Self.record("new", "CD_SubscriptionRecord", new: true)
        ]
        let relaunched = ICloudReuploadStore(zone: zone, defaults: defaults, observesExportEvents: false)
        #expect(relaunched.pendingCutoff == Self.cutoff)
        relaunched.resumeIfPending { ["CD_SubscriptionRecord": 1] }
        await relaunched.waitForChecks()

        #expect(zone.deletedIDs == [Self.recordID("old")])
        #expect(!relaunched.isRunning)
    }

    @Test("Nothing resumes without a pending re-upload")
    func nothingToResume() async {
        let zone = FakeSyncedZone()
        let store = Self.makeStore(zone: zone)

        store.resumeIfPending { [:] }
        store.exportFinished(error: nil)
        await store.waitForChecks()

        #expect(store.phase == .idle)
        #expect(zone.fetchCount == 0)
    }

    // MARK: - Fixtures

    private static func makeDefaults() -> UserDefaults {
        let suiteName = "ICloudReuploadTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    private static func makeStore(zone: FakeSyncedZone) -> ICloudReuploadStore {
        ICloudReuploadStore(zone: zone, defaults: makeDefaults(), observesExportEvents: false)
    }

    private static func recordID(_ name: String) -> CKRecord.ID {
        CKRecord.ID(recordName: name, zoneID: CloudKitSyncedZone.zoneID)
    }

    private static func record(_ name: String, _ type: String, new: Bool) -> ICloudZoneRecord {
        ICloudZoneRecord(
            id: recordID(name),
            recordType: type,
            creationDate: new ? cutoff.addingTimeInterval(60) : cutoff.addingTimeInterval(-60)
        )
    }

    private static func insertOneOfEach(into context: ModelContext) {
        context.insert(
            SubscriptionRecord(
                feedURL: "https://example.com/a.xml",
                title: "A",
                author: "Author",
                artworkURL: "https://example.com/a.png",
                subscribedAt: instant,
                lastRefreshAt: instant.addingTimeInterval(1),
                isArchived: true,
                isVoiceBoostEnabled: false,
                isAdAutoDetectEnabled: true,
                isTranscriptAnalysisEnabled: true,
                skipIntroSeconds: 15,
                skipOutroSeconds: 30,
                playbackRate: 1.5,
                dedupeUUID: "sub-uuid"
            )
        )
        context.insert(
            EpisodeProgressRecord(
                episodeID: "e1",
                podcastID: "https://example.com/a.xml",
                position: 42,
                duration: 600,
                isPlayed: true,
                updatedAt: instant,
                dedupeUUID: "progress-uuid"
            )
        )
        let tombstone = SyncTombstoneRecord(
            scope: .subscription,
            feedURL: "https://example.com/gone.xml",
            episodeID: "e9",
            deletedAt: instant
        )
        tombstone.scope = "futureScope"
        context.insert(tombstone)
        let playlist = PlaylistRecord(
            playlistID: "p1",
            name: "Smart",
            ruleJSON: "{}",
            hidesPlayed: true,
            tintKey: "blue",
            createdAt: instant,
            updatedAt: instant.addingTimeInterval(2),
            dedupeUUID: "playlist-uuid"
        )
        playlist.kindRawValue = "smart"
        playlist.originRawValue = "starter"
        context.insert(playlist)
        context.insert(
            PlaylistItemRecord(
                itemID: "i1",
                playlistID: "p1",
                episodeID: "e1",
                podcastID: "https://example.com/a.xml",
                sortKey: "a0",
                addedAt: instant,
                updatedAt: instant.addingTimeInterval(3),
                episodeTitle: "Episode",
                podcastTitle: "A",
                artworkURL: "https://example.com/e.png",
                audioURL: "https://example.com/e.mp3",
                duration: 600,
                publishedAt: instant.addingTimeInterval(-10),
                dedupeUUID: "item-uuid"
            )
        )
        context.insert(PlaylistTombstoneRecord(playlistID: "p2", episodeID: "e2", deletedAt: instant))
    }

    /// Every stored value of every synced row, as text.
    private static func snapshot(_ context: ModelContext) throws -> [String] {
        var rows: [String] = []
        for record in try context.fetch(FetchDescriptor<SubscriptionRecord>()) {
            rows.append(
                "sub \(record.feedURL) \(record.title) \(String(describing: record.author)) "
                    + "\(String(describing: record.artworkURL)) \(record.subscribedAt) "
                    + "\(String(describing: record.lastRefreshAt)) \(record.isArchived) \(record.isVoiceBoostEnabled) "
                    + "\(record.isAdAutoDetectEnabled) \(record.isTranscriptAnalysisEnabled) \(record.skipIntroSeconds) "
                    + "\(record.skipOutroSeconds) \(record.playbackRate) \(record.dedupeUUID)"
            )
        }
        for record in try context.fetch(FetchDescriptor<EpisodeProgressRecord>()) {
            rows.append(
                "progress \(record.episodeID) \(record.podcastID) \(record.position) "
                    + "\(String(describing: record.duration)) \(record.isPlayed) \(record.updatedAt) \(record.dedupeUUID)"
            )
        }
        for record in try context.fetch(FetchDescriptor<SyncTombstoneRecord>()) {
            rows.append(
                "tombstone \(record.scope) \(record.feedURL) \(String(describing: record.episodeID)) \(record.deletedAt)"
            )
        }
        for record in try context.fetch(FetchDescriptor<PlaylistRecord>()) {
            rows.append(
                "playlist \(record.playlistID) \(record.name) \(record.kindRawValue) "
                    + "\(String(describing: record.ruleJSON)) \(record.hidesPlayed) \(String(describing: record.tintKey)) "
                    + "\(record.originRawValue) \(record.createdAt) \(record.updatedAt) \(record.dedupeUUID)"
            )
        }
        for record in try context.fetch(FetchDescriptor<PlaylistItemRecord>()) {
            rows.append(
                "item \(record.itemID) \(record.playlistID) \(record.episodeID) \(record.podcastID) \(record.sortKey) "
                    + "\(record.addedAt) \(record.updatedAt) \(record.episodeTitle) \(record.podcastTitle) "
                    + "\(String(describing: record.artworkURL)) \(String(describing: record.audioURL)) "
                    + "\(String(describing: record.duration)) \(String(describing: record.publishedAt)) \(record.dedupeUUID)"
            )
        }
        for record in try context.fetch(FetchDescriptor<PlaylistTombstoneRecord>()) {
            rows.append(
                "playlistTombstone \(record.playlistID) \(String(describing: record.episodeID)) \(record.deletedAt)"
            )
        }
        return rows.sorted()
    }

    private static func persistentIDs(_ context: ModelContext) throws -> Set<PersistentIdentifier> {
        var ids = Set<PersistentIdentifier>()
        ids.formUnion(try context.fetch(FetchDescriptor<SubscriptionRecord>()).map(\.persistentModelID))
        ids.formUnion(try context.fetch(FetchDescriptor<EpisodeProgressRecord>()).map(\.persistentModelID))
        ids.formUnion(try context.fetch(FetchDescriptor<SyncTombstoneRecord>()).map(\.persistentModelID))
        ids.formUnion(try context.fetch(FetchDescriptor<PlaylistRecord>()).map(\.persistentModelID))
        ids.formUnion(try context.fetch(FetchDescriptor<PlaylistItemRecord>()).map(\.persistentModelID))
        ids.formUnion(try context.fetch(FetchDescriptor<PlaylistTombstoneRecord>()).map(\.persistentModelID))
        return ids
    }
}

@MainActor
private final class FakeSyncedZone: ICloudSyncedZone {
    var records: [ICloudZoneRecord] = []
    var fetchError: (any Error)?
    private(set) var fetchCount = 0
    private(set) var deletedIDs: [CKRecord.ID] = []

    func fetchAllRecords() async throws -> [ICloudZoneRecord] {
        fetchCount += 1
        if let fetchError {
            throw fetchError
        }
        return records
    }

    func deleteRecords(_ ids: [CKRecord.ID]) async throws {
        deletedIDs.append(contentsOf: ids)
        records.removeAll { ids.contains($0.id) }
    }
}
