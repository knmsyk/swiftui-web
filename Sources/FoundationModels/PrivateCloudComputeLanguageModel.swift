// The language model that runs on Private Cloud Compute (macOS 27). Like the on-device model,
// it is never available here, so a session made with it cannot respond.
import Foundation

public final class PrivateCloudComputeLanguageModel: Sendable {
    /// The errors a response from Private Cloud Compute can end with.
    public enum Error: Swift.Error, LocalizedError, Sendable {
        case quotaLimitReached
        case unavailable
        public var errorDescription: String? {
            switch self {
            case .quotaLimitReached: "The Private Cloud Compute quota is used up."
            case .unavailable: "Private Cloud Compute is unavailable."
            }
        }
    }

    /// How much of the account's quota has been used.
    public struct QuotaUsage: Sendable, Equatable {
        public let isLimitReached: Bool
    }

    public init() {}

    public var availability: SystemLanguageModel.Availability { .unavailable(.deviceNotEligible) }
    public var isAvailable: Bool { false }
    public var quotaUsage: QuotaUsage { QuotaUsage(isLimitReached: false) }
}

extension LanguageModelSession {
    /// A session on Private Cloud Compute.
    public convenience init(model: PrivateCloudComputeLanguageModel, tools: [any Tool] = [], instructions: String? = nil) {
        self.init(model: .default, tools: tools, instructions: instructions.map { Instructions(_text: $0) })
    }
}
