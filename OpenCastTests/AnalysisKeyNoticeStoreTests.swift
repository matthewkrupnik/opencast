import Foundation
import OpenCastAnalysis
import OpenCastAnalysisProviders
import SwiftData
import Testing
@testable import OpenCast

@MainActor
@Suite("Analysis key notice store")
struct AnalysisKeyNoticeStoreTests {
    @Test("The value 2 reads as seen; the value true that 2026.11.1 wrote reads as unseen")
    func seenLiterals() throws {
        #expect(AnalysisKeyNoticeStore.seenPreferenceKey == "aiServices.keyNoticeSeen")
        #expect(AnalysisKeyNoticeStore.seenPreferenceValue == "2")

        let container = try OpenCastModelContainerFactory.make(inMemory: true)
        let context = ModelContext(container)
        let store = AnalysisKeyNoticeStore()

        try LocalPreferenceRecord.upsert(key: AnalysisKeyNoticeStore.seenPreferenceKey, value: "true", modelContext: context)
        try context.save()
        store.load(modelContext: context)
        #expect(!store.hasSeenAIKeyNotice)

        try LocalPreferenceRecord.upsert(key: AnalysisKeyNoticeStore.seenPreferenceKey, value: "2", modelContext: context)
        try context.save()
        store.load(modelContext: context)
        #expect(store.hasSeenAIKeyNotice)
    }

    @Test("The notice is due only unseen, with no key, and with the trial service reachable")
    func gateTable() throws {
        let container = try OpenCastModelContainerFactory.make(inMemory: true)
        let context = ModelContext(container)
        let store = AnalysisKeyNoticeStore()
        store.load(modelContext: context)

        #expect(store.isNoticeDue(hasSavedKey: false, reachability: .available))
        #expect(!store.isNoticeDue(hasSavedKey: false, reachability: .unavailable))
        #expect(!store.isNoticeDue(hasSavedKey: false, reachability: .unknown))
        #expect(!store.isNoticeDue(hasSavedKey: true, reachability: .available))

        store.markSeen(modelContext: context)

        #expect(store.hasSeenAIKeyNotice)
        #expect(!store.isNoticeDue(hasSavedKey: false, reachability: .available))
    }

    @Test("Only an unseen notice with no key waits on unknown reachability")
    func awaitingReachability() throws {
        let container = try OpenCastModelContainerFactory.make(inMemory: true)
        let store = AnalysisKeyNoticeStore()

        #expect(store.isAwaitingReachability(hasSavedKey: false, reachability: .unknown))
        #expect(!store.isAwaitingReachability(hasSavedKey: false, reachability: .available))
        #expect(!store.isAwaitingReachability(hasSavedKey: false, reachability: .unavailable))
        #expect(!store.isAwaitingReachability(hasSavedKey: true, reachability: .unknown))

        store.markSeen(modelContext: ModelContext(container))

        #expect(!store.isAwaitingReachability(hasSavedKey: false, reachability: .unknown))
    }

    @Test("The Settings row ignores the seen flag, hides with a key and needs the trial service reachable")
    func settingsRowRule() throws {
        let container = try OpenCastModelContainerFactory.make(inMemory: true)
        let store = AnalysisKeyNoticeStore()
        store.markSeen(modelContext: ModelContext(container))

        #expect(store.showsSettingsNoticeRow(hasSavedKey: false, reachability: .available))
        #expect(!store.showsSettingsNoticeRow(hasSavedKey: true, reachability: .available))
        #expect(!store.showsSettingsNoticeRow(hasSavedKey: false, reachability: .unknown))
        #expect(!store.showsSettingsNoticeRow(hasSavedKey: false, reachability: .unavailable))
    }

    @Test("Marking the notice seen persists across a reload")
    func markSeenPersists() throws {
        let container = try OpenCastModelContainerFactory.make(inMemory: true)
        let store = AnalysisKeyNoticeStore()
        store.load(modelContext: ModelContext(container))
        #expect(!store.hasSeenAIKeyNotice)

        store.markSeen(modelContext: ModelContext(container))

        let reloaded = AnalysisKeyNoticeStore()
        reloaded.load(modelContext: ModelContext(container))
        #expect(reloaded.hasSeenAIKeyNotice)
    }

    @Test("A failed save stands for the session only")
    func failedSaveStandsForTheSession() throws {
        let container = try OpenCastModelContainerFactory.make(inMemory: true)
        struct SaveFailed: Error {}
        let store = AnalysisKeyNoticeStore(save: { _ in throw SaveFailed() })

        store.markSeen(modelContext: ModelContext(container))

        #expect(store.hasSeenAIKeyNotice)
        let reloaded = AnalysisKeyNoticeStore()
        reloaded.load(modelContext: ModelContext(container))
        #expect(!reloaded.hasSeenAIKeyNotice)
    }

    @Test("The sheet never promises free analyses: it always asks for the listener's own key")
    func sheetAsksForOwnKey() {
        let trial = AnalysisPolicyBundle.baked.trial
        let body = "Ad detection and Chapters & Summary use an API key from Google or OpenAI that you add in Settings › AI Services, and that provider bills you for what you use."

        let before = AnalysisKeyNoticeStore().sheetCopy(trial: trial, now: trial.startsAt.addingTimeInterval(-1))
        #expect(before.title == "Ad detection and Chapters & Summary use your own key")
        #expect(before.paragraphs == [
            "These features send an episode's transcript text, never its audio, to the AI provider you choose.",
            body
        ])

        let statuses: [AnalysisTrialStatus?] = [nil, .notStarted, .unitsLeft(0), .unitsLeft(1), .unitsLeft(5), .exhausted]
        for status in statuses {
            let copy = AnalysisKeyNoticeStore(trialStatus: status).sheetCopy(trial: trial, now: trial.startsAt)
            #expect(copy.title == "Ad detection and Chapters & Summary use your own key")
            #expect(copy.paragraphs == [body])
        }
    }

    @Test("The Settings row says the features use the listener's own key, whatever the status")
    func settingsRowText() {
        let trial = AnalysisPolicyBundle.baked.trial
        let statuses: [AnalysisTrialStatus?] = [nil, .notStarted, .unitsLeft(0), .unitsLeft(1), .unitsLeft(3), .exhausted]
        for now in [trial.startsAt.addingTimeInterval(-1), trial.startsAt] {
            for status in statuses {
                #expect(AnalysisKeyNoticeStore(trialStatus: status).settingsRowText(trial: trial, now: now) == "Uses your own API key")
            }
        }
    }

    @Test("The app model's notice check reads reachability and the saved keys, not the bundle's notice")
    func appModelNoticeCheck() async throws {
        var bundle = AnalysisPolicySnapshot.baked.bundle
        bundle.notice?.startsAt = .distantFuture
        let snapshot = AnalysisPolicySnapshot(bundle: bundle, source: .baked, fallbackReason: nil, lastRefreshFailure: nil)
        let reachable = AnalysisTrialReachability { true }
        let appModel = makeAppModel(snapshot: snapshot, reachability: reachable)

        #expect(!appModel.isAnalysisKeyNoticeDue())
        #expect(appModel.isAnalysisKeyNoticeAwaitingReachability())

        await reachable.resolve()
        #expect(appModel.isAnalysisKeyNoticeDue())
        #expect(!appModel.isAnalysisKeyNoticeAwaitingReachability())

        try appModel.analysisKeys.save(AnalysisKeyFixtures.key(AnalysisKeyFixtures.googleText), provider: .google, syncs: true)
        #expect(!appModel.isAnalysisKeyNoticeDue())

        let unreachable = AnalysisTrialReachability { false }
        let noTrial = makeAppModel(snapshot: .baked, reachability: unreachable)
        await unreachable.resolve()
        #expect(!noTrial.isAnalysisKeyNoticeDue())
        #expect(!noTrial.isAnalysisKeyNoticeAwaitingReachability())
    }

    private func makeAppModel(snapshot: AnalysisPolicySnapshot, reachability: AnalysisTrialReachability) -> OpenCastAppModel {
        OpenCastAppModel(
            library: LibraryStore(localCache: SQLiteLocalLibraryCacheStore.inMemory()),
            analysisPolicy: .fixed(snapshot),
            analysisKeys: AnalysisProviderKeyStore(storage: InMemoryAnalysisProviderKeyStorage()),
            analysisKeyTester: FixedAnalysisKeyTester(),
            analysisTrialReachability: reachability,
            allowsAutomaticFeedRefresh: false
        )
    }
}
