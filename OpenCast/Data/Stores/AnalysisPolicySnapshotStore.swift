import Foundation
import Observation
import OpenCastAnalysis
import OpenCastAnalysisProviders
import OpenCastTranscription

@Observable
final class AnalysisPolicySnapshotStore {
    private(set) var snapshot: AnalysisPolicySnapshot
    /// One per app session, so a rate limit one run meets paces every later run on the same key.
    @ObservationIgnored let pacing: AnalysisKeyPacing
    @ObservationIgnored private let loader: AnalysisPolicyLoader?

    init(
        loader: AnalysisPolicyLoader?,
        pacing: AnalysisKeyPacing = AnalysisKeyPacing(),
        initial: AnalysisPolicySnapshot = .baked
    ) {
        self.loader = loader
        self.pacing = pacing
        snapshot = initial
    }

    /// This build has no model gateway to serve a signed bundle, so the
    /// snapshot is always the baked copy and never fetches.
    static func live() -> AnalysisPolicySnapshotStore {
        AnalysisPolicySnapshotStore(loader: nil)
    }

    static func fixed(_ snapshot: AnalysisPolicySnapshot) -> AnalysisPolicySnapshotStore {
        AnalysisPolicySnapshotStore(loader: nil, initial: snapshot)
    }

    func refreshIfDue() async {
        guard let loader else {
            return
        }
        // The cache first, without the network, so a downloaded bundle is
        // active before a slow or failing fetch returns.
        let cached = await loader.snapshot()
        adopt(cached)
        let refreshed = await loader.refreshIfDue()
        adopt(refreshed)
    }

    private func adopt(_ snapshot: AnalysisPolicySnapshot) {
        guard snapshot != self.snapshot else {
            return
        }
        self.snapshot = snapshot
    }
}
