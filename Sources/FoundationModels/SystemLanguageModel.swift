// Foundation Models on the web (iOS 26): the on-device language model's API, so an app that
// offers writing help or tagging builds and runs. A browser has no on-device model, so the
// system model reports itself unavailable (`.deviceNotEligible`, as on a device without Apple
// Intelligence) and every request fails with `GenerationError.assetsUnavailable`. Apps check
// `availability` or `isAvailable` first and hide the feature, as they do on such a device.
// `@Generable` and `@Guide` build the same conformances and schemas as Apple's macros, and
// `GeneratedContent` reads and writes JSON, so the app's own types and tools round-trip.
@_exported import WebFoundation

/// The on-device language model behind Apple Intelligence.
public final class SystemLanguageModel: Sendable {
    /// The base model, for general use.
    public static let `default` = SystemLanguageModel()

    /// What the model is used for.
    public struct UseCase: Sendable, Equatable, Hashable {
        let name: String
        /// Chat, writing help and other general tasks.
        public static let general = UseCase(name: "general")
        /// Tagging and extracting entities from text.
        public static let contentTagging = UseCase(name: "contentTagging")
    }

    /// The safety checks applied to the model's input and output.
    public struct Guardrails: Sendable, Equatable {
        let permissive: Bool
        /// The standard checks.
        public static let `default` = Guardrails(permissive: false)
        /// Checks relaxed for transforming the user's own text.
        public static let permissiveContentTransformations = Guardrails(permissive: true)
    }

    /// Whether the model can be used.
    public enum Availability: Equatable, Sendable {
        /// Why the model can't be used.
        public enum UnavailableReason: Equatable, Sendable {
            /// The device doesn't support Apple Intelligence.
            case deviceNotEligible
            /// Apple Intelligence is turned off.
            case appleIntelligenceNotEnabled
            /// The model is still downloading or otherwise not ready.
            case modelNotReady
        }
        case available
        case unavailable(UnavailableReason)
    }

    /// The variant of an on-device model (iOS 27).
    public struct Variant: Hashable, Sendable {
        /// The user-facing name of the variant.
        public let displayName: String
        /// AFM 3 Core.
        public static var core3: Variant { Variant(displayName: "AFM 3 Core") }
        /// AFM 3 Core Advanced.
        public static var coreAdvanced3: Variant { Variant(displayName: "AFM 3 Core Advanced") }
    }

    /// The variant backing the model: the core model, as on the base devices this renders.
    public var variant: Variant { .core3 }

    /// The use case the model was made for.
    public let useCase: UseCase
    /// The checks the model applies.
    public let guardrails: Guardrails

    /// The model for `useCase`.
    public init(useCase: UseCase = .general, guardrails: Guardrails = .default) {
        self.useCase = useCase
        self.guardrails = guardrails
    }

    /// What `availability` reports: unavailable by default, as there is no on-device model to
    /// run. A host that draws screens the way a device with Apple Intelligence shows them (a
    /// preview renderer) can set `.available`; requests still fail, as nothing runs here.
    nonisolated(unsafe) public static var reportedAvailability: Availability = .unavailable(.deviceNotEligible)

    /// Unavailable in a browser (unless the host says otherwise): there is no on-device model.
    public var availability: Availability { Self.reportedAvailability }

    /// Whether `availability` is `.available`.
    public var isAvailable: Bool { availability == .available }

    /// Whether the model supports `locale`: any, when the host reports the model available.
    public func supportsLocale(_ locale: Locale = Locale.current) -> Bool { isAvailable }
}
