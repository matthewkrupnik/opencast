import OpenCastAnalysis
import Synchronization

/// `input` includes `cached` and `write`; `output` includes `reasoning`.
public struct AnalysisBilledUsage: Sendable, Hashable, Codable {
    public var input: UInt64
    public var cached: UInt64
    public var write: UInt64
    public var output: UInt64
    public var reasoning: UInt64

    public init(input: UInt64, cached: UInt64, write: UInt64, output: UInt64, reasoning: UInt64) {
        self.input = input
        self.cached = cached
        self.write = write
        self.output = output
        self.reasoning = reasoning
    }
}

/// What one provider send did, for the run record and diagnostics. Never
/// carries a header or the key: every field is a closed value or a number,
/// and the model id is the entry's, kept only when it is 1 to 64 of
/// `[A-Za-z0-9._:-]` (``invalidModelID`` otherwise), so an observer that
/// sees a record before any logger sees nothing to scrub. The one provider
/// text is ``providerError``'s key-checked message, which no logger reads.
public struct AnalysisProviderSendRecord: Sendable, Hashable {
    public static let invalidModelID = "invalid_model_id"

    static func scrubbedModelID(_ modelID: String) -> String {
        let allowed = (1...64).contains(modelID.utf8.count) && modelID.utf8.allSatisfy { byte in
            (0x30...0x39).contains(byte) || (0x41...0x5A).contains(byte) || (0x61...0x7A).contains(byte)
                || byte == 0x2E || byte == 0x5F || byte == 0x3A || byte == 0x2D
        }
        return allowed ? modelID : invalidModelID
    }

    public var provider: AnalysisProvider
    public var modelID: String
    public var feature: AnalysisFeature
    public var purpose: AnalysisProviderRequest.Purpose
    public var sendIndex: Int
    public var status: Int?
    public var finishReason: AnalysisFinishReason?
    public var failure: AnalysisProviderFailure?
    /// What the provider's error body said, when a non-2xx carried one.
    public var providerError: AnalysisProviderErrorDetail?
    /// The run cancelled the send (another window had already failed, or
    /// the caller stopped the run); the provider said nothing about it.
    public var cancelled: Bool
    public var freeTier: Bool
    public var usage: AnalysisBilledUsage?
    public var pacedSeconds: Double
    public var exchangeSeconds: Double

    public init(
        provider: AnalysisProvider,
        modelID: String,
        feature: AnalysisFeature,
        purpose: AnalysisProviderRequest.Purpose,
        sendIndex: Int,
        status: Int?,
        finishReason: AnalysisFinishReason?,
        failure: AnalysisProviderFailure?,
        providerError: AnalysisProviderErrorDetail? = nil,
        cancelled: Bool = false,
        freeTier: Bool = false,
        usage: AnalysisBilledUsage?,
        pacedSeconds: Double,
        exchangeSeconds: Double
    ) {
        self.provider = provider
        self.modelID = Self.scrubbedModelID(modelID)
        self.feature = feature
        self.purpose = purpose
        self.sendIndex = sendIndex
        self.status = status
        self.finishReason = finishReason
        self.failure = failure
        self.providerError = providerError
        self.cancelled = cancelled
        self.freeTier = freeTier
        self.usage = usage
        self.pacedSeconds = pacedSeconds
        self.exchangeSeconds = exchangeSeconds
    }
}

extension AnalysisProviderRequest.Purpose {
    /// The purpose as logs and diagnostics name it (`ad_window_2`).
    public var logName: String {
        switch self {
        case .adWindow(let index): "ad_window_\(index)"
        case .adRepair(let index): "ad_repair_\(index)"
        case .chapters(let attempt): "chapters_attempt_\(attempt)"
        }
    }
}

/// Receives a record of every send a transport makes.
public protocol AnalysisProviderSendObserver: Sendable {
    func record(_ send: AnalysisProviderSendRecord)
}

/// In completion order.
public final class AnalysisProviderSendLog: AnalysisProviderSendObserver {
    private let storage = Mutex<[AnalysisProviderSendRecord]>([])

    public init() {}

    public func record(_ send: AnalysisProviderSendRecord) {
        storage.withLock { $0.append(send) }
    }

    public var sends: [AnalysisProviderSendRecord] {
        storage.withLock { $0 }
    }
}
