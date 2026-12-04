import CloudKit
import CoreData
import Foundation
import Observation
import os
import SwiftData

/// One record in the mirror's CloudKit zone, system fields only.
struct ICloudZoneRecord: Equatable {
    var id: CKRecord.ID
    var recordType: String
    var creationDate: Date?
}

/// The mirror's zone in the private database, read and pruned directly.
protocol ICloudSyncedZone {
    func fetchAllRecords() async throws -> [ICloudZoneRecord]
    func deleteRecords(_ ids: [CKRecord.ID]) async throws
}

/// The second half of "Re-upload iCloud Data". After the device's rows were
/// recreated (`SyncedRecordRecreator`), iCloud holds the new copies plus
/// whatever this device doesn't have: records another device wrote, and
/// deletions or edits from this device that never uploaded. Once every
/// recreated row is in iCloud, each synced record created before the
/// re-upload began is deleted. None of them is mapped to a row here any
/// more, so this device's own import of those deletions changes nothing,
/// while other devices drop the rows they hold for them.
///
/// The zone itself is never deleted: a deleted zone can make every device's
/// mirror purge its local store.
enum ICloudReuploadPlan {
    /// Allows for this device's clock running ahead of CloudKit's: a new
    /// copy stamped before the cutoff would be deleted, and its deletion
    /// would then remove the row here.
    static let cutoffMargin: TimeInterval = 5 * 60

    enum Step: Equatable {
        case waitForUpload(uploaded: Int, total: Int)
        case removeLeftovers([CKRecord.ID])
    }

    /// `localCounts` names every synced record type; records of any other
    /// type, and records without a creation date, are left alone.
    static func step(
        zoneRecords: [ICloudZoneRecord],
        localCounts: [String: Int],
        cutoff: Date
    ) -> Step {
        var newCounts: [String: Int] = [:]
        var leftovers: [CKRecord.ID] = []
        for record in zoneRecords where localCounts[record.recordType] != nil {
            guard let creationDate = record.creationDate else {
                continue
            }
            if creationDate.timeIntervalSinceReferenceDate >= cutoff.timeIntervalSinceReferenceDate {
                newCounts[record.recordType, default: 0] += 1
            } else {
                leftovers.append(record.id)
            }
        }
        let total = localCounts.values.reduce(0, +)
        let uploaded = localCounts.reduce(0) { sum, entry in
            sum + min(newCounts[entry.key] ?? 0, entry.value)
        }
        guard uploaded == total else {
            return .waitForUpload(uploaded: uploaded, total: total)
        }
        return .removeLeftovers(leftovers)
    }
}

/// Drives the re-upload's second half. The cutoff is kept in UserDefaults
/// until the leftovers are gone, so a relaunch resumes it. Checks run when
/// it starts or resumes and after each export the mirror finishes.
@Observable
final class ICloudReuploadStore {
    enum Phase: Equatable {
        case idle
        case checking
        case uploading(uploaded: Int, total: Int)
        case removingLeftovers
        case finished(removedCount: Int)
    }

    private static let pendingCutoffKey = "iCloudReupload.pendingCutoff"
    private static let logger = Logger(subsystem: "mk.lan.opencast", category: "ICloudReupload")

    private(set) var phase: Phase = .idle
    /// The latest failed check or export; cleared by the next success.
    private(set) var lastErrorMessage: String?

    @ObservationIgnored private let zone: any ICloudSyncedZone
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let observesExportEvents: Bool
    @ObservationIgnored private var localCounts: (() throws -> [String: Int])?
    @ObservationIgnored private var checkTask: Task<Void, Never>?
    @ObservationIgnored private var recheckRequested = false
    @ObservationIgnored private var exportObservation: Task<Void, Never>?

    init(
        zone: any ICloudSyncedZone = CloudKitSyncedZone(),
        defaults: UserDefaults = .standard,
        observesExportEvents: Bool = true
    ) {
        self.zone = zone
        self.defaults = defaults
        self.observesExportEvents = observesExportEvents
    }

    var pendingCutoff: Date? {
        defaults.object(forKey: Self.pendingCutoffKey) as? Date
    }

    var isRunning: Bool {
        pendingCutoff != nil
    }

    /// Called right after the recreated rows were saved.
    func begin(cutoff: Date, localCounts: @escaping () throws -> [String: Int]) {
        defaults.set(cutoff, forKey: Self.pendingCutoffKey)
        lastErrorMessage = nil
        Self.logger.notice("Re-upload started; leftovers are records created before \(cutoff, privacy: .public)")
        resume(localCounts: localCounts)
    }

    func resumeIfPending(localCounts: @escaping () throws -> [String: Int]) {
        guard isRunning, self.localCounts == nil else {
            return
        }
        Self.logger.notice("Resuming a pending re-upload")
        resume(localCounts: localCounts)
    }

    /// Each finished mirror export; internal so tests can stand in for the
    /// notification.
    func exportFinished(error: (any Error)?) {
        guard isRunning else {
            return
        }
        if let error {
            let message = Self.describe(error)
            lastErrorMessage = "Upload failed: \(message)"
            Self.logger.error("Export failed during re-upload: \(message, privacy: .public)")
            return
        }
        requestCheck()
    }

    /// Waits for the check in flight and any it queued. Test hook.
    func waitForChecks() async {
        while let checkTask {
            await checkTask.value
        }
    }

    private func resume(localCounts: @escaping () throws -> [String: Int]) {
        self.localCounts = localCounts
        phase = .checking
        startObservingExports()
        requestCheck()
    }

    private func requestCheck() {
        guard checkTask == nil else {
            recheckRequested = true
            return
        }
        checkTask = Task { [weak self] in
            guard let self else {
                return
            }
            repeat {
                recheckRequested = false
                await check()
            } while recheckRequested && isRunning
            checkTask = nil
        }
    }

    private func check() async {
        guard let cutoff = pendingCutoff, let localCounts else {
            return
        }
        do {
            let counts = try localCounts()
            let zoneRecords = try await zone.fetchAllRecords()
            switch ICloudReuploadPlan.step(zoneRecords: zoneRecords, localCounts: counts, cutoff: cutoff) {
            case let .waitForUpload(uploaded, total):
                phase = .uploading(uploaded: uploaded, total: total)
                Self.logger.notice("Re-upload waiting: \(uploaded, privacy: .public) of \(total, privacy: .public) in iCloud")
            case let .removeLeftovers(ids):
                phase = .removingLeftovers
                try await zone.deleteRecords(ids)
                finish(removedCount: ids.count)
                return
            }
            lastErrorMessage = nil
        } catch {
            let message = Self.describe(error)
            lastErrorMessage = "Couldn't check iCloud: \(message)"
            Self.logger.error("Re-upload check failed: \(message, privacy: .public)")
        }
    }

    private func finish(removedCount: Int) {
        defaults.removeObject(forKey: Self.pendingCutoffKey)
        localCounts = nil
        exportObservation?.cancel()
        exportObservation = nil
        lastErrorMessage = nil
        phase = .finished(removedCount: removedCount)
        Self.logger.notice("Re-upload finished; removed \(removedCount, privacy: .public) leftover records")
    }

    private func startObservingExports() {
        guard observesExportEvents, exportObservation == nil else {
            return
        }
        exportObservation = Task { [weak self] in
            let events = NotificationCenter.default.notifications(
                named: NSPersistentCloudKitContainer.eventChangedNotification
            )
            for await notification in events {
                guard let event = notification.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey]
                    as? NSPersistentCloudKitContainer.Event,
                    event.type == .export,
                    event.endDate != nil
                else {
                    continue
                }
                guard let self else {
                    return
                }
                exportFinished(error: event.succeeded ? nil : event.error)
            }
        }
    }

    /// A partial failure names how many records were rejected and why.
    static func describe(_ error: any Error) -> String {
        guard let cloudKitError = error as? CKError,
              cloudKitError.code == .partialFailure,
              let itemErrors = cloudKitError.partialErrorsByItemID,
              !itemErrors.isEmpty
        else {
            let nsError = error as NSError
            return "\(nsError.localizedDescription) (\(nsError.domain) \(nsError.code))"
        }
        var countsByCode: [Int: Int] = [:]
        var descriptionByCode: [Int: String] = [:]
        for itemError in itemErrors.values {
            let nsError = itemError as NSError
            countsByCode[nsError.code, default: 0] += 1
            descriptionByCode[nsError.code] = descriptionByCode[nsError.code] ?? nsError.localizedDescription
        }
        let reasons = countsByCode.keys.sorted().map { code in
            "\(countsByCode[code] ?? 0) × CKError \(code): \(descriptionByCode[code] ?? "")"
        }
        return "\(itemErrors.count) records rejected (\(reasons.joined(separator: "; ")))"
    }
}

struct CloudKitSyncedZone: ICloudSyncedZone {
    /// NSPersistentCloudKitContainer's zone.
    static let zoneID = CKRecordZone.ID(zoneName: "com.apple.coredata.cloudkit.zone", ownerName: CKCurrentUserDefaultName)
    private static let deleteBatchSize = 400

    let containerIdentifier: String

    init(containerIdentifier: String = OpenCastModelContainerFactory.cloudKitContainerIdentifier) {
        self.containerIdentifier = containerIdentifier
    }

    private var database: CKDatabase {
        CKContainer(identifier: containerIdentifier).privateCloudDatabase
    }

    func fetchAllRecords() async throws -> [ICloudZoneRecord] {
        var records: [ICloudZoneRecord] = []
        var token: CKServerChangeToken?
        do {
            while true {
                // No desired keys: system fields only.
                let changes = try await database.recordZoneChanges(
                    inZoneWith: Self.zoneID,
                    since: token,
                    desiredKeys: [],
                    resultsLimit: nil
                )
                for (id, result) in changes.modificationResultsByID {
                    // A record that fails to read is neither counted nor
                    // deleted: the plan waits rather than guesses.
                    guard case let .success(modification) = result else {
                        continue
                    }
                    records.append(
                        ICloudZoneRecord(
                            id: id,
                            recordType: modification.record.recordType,
                            creationDate: modification.record.creationDate
                        )
                    )
                }
                token = changes.changeToken
                guard changes.moreComing else {
                    return records
                }
            }
        } catch let error as CKError where error.code == .zoneNotFound {
            return []
        }
    }

    func deleteRecords(_ ids: [CKRecord.ID]) async throws {
        var start = ids.startIndex
        while start < ids.endIndex {
            let end = min(start + Self.deleteBatchSize, ids.endIndex)
            let results = try await database.modifyRecords(
                saving: [],
                deleting: Array(ids[start..<end]),
                atomically: false
            )
            for (_, result) in results.deleteResults {
                if case let .failure(error) = result,
                   (error as? CKError)?.code != .unknownItem {
                    throw error
                }
            }
            start = end
        }
    }
}
