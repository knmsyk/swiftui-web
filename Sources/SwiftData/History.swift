// SwiftData history (iOS 18): the transactions a store records as models change. The store here
// keeps models in memory and records no history, so every fetch finds no transaction; the types
// are there so apps that read history build and take their "nothing changed" path.
import Foundation
import WebFoundation

/// A token marking a point in a store's history.
public protocol HistoryToken: Hashable, Codable, Sendable {}

/// The default store's history token.
public struct DefaultHistoryToken: HistoryToken, Comparable {
    public let tokenValue: [String: Int64]
    public init(tokenValue: [String: Int64] = [:]) { self.tokenValue = tokenValue }
    public static func < (lhs: DefaultHistoryToken, rhs: DefaultHistoryToken) -> Bool {
        lhs.tokenValue.values.max() ?? 0 < rhs.tokenValue.values.max() ?? 0
    }
}

/// A change in a transaction: a model inserted, updated or deleted.
public protocol HistoryInsert { var changedPersistentIdentifier: PersistentIdentifier { get } }
public protocol HistoryUpdate { var changedPersistentIdentifier: PersistentIdentifier { get } }
public protocol HistoryDelete { var changedPersistentIdentifier: PersistentIdentifier { get } }

public enum HistoryChange {
    case insert(any HistoryInsert)
    case update(any HistoryUpdate)
    case delete(any HistoryDelete)

    /// The model the change is about.
    public var changedPersistentIdentifier: PersistentIdentifier {
        switch self {
        case .insert(let change): change.changedPersistentIdentifier
        case .update(let change): change.changedPersistentIdentifier
        case .delete(let change): change.changedPersistentIdentifier
        }
    }
}

/// A set of changes saved together.
public protocol HistoryTransaction: Hashable, Identifiable {
    associatedtype TokenType: HistoryToken
    var changes: [HistoryChange] { get }
    var transactionIdentifier: Int64 { get }
    var token: TokenType { get }
    var author: String? { get }
    var timestamp: Date { get }
    var storeIdentifier: String { get }
    var bundleIdentifier: String { get }
    var processIdentifier: String { get }
}

/// The default store's transaction.
public struct DefaultHistoryTransaction: HistoryTransaction {
    public let changes: [HistoryChange]
    public let transactionIdentifier: Int64
    public let token: DefaultHistoryToken
    public let author: String?
    public let timestamp: Date
    public let storeIdentifier: String
    public let bundleIdentifier: String
    public let processIdentifier: String
    public var id: Int64 { transactionIdentifier }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.transactionIdentifier == rhs.transactionIdentifier && lhs.storeIdentifier == rhs.storeIdentifier
    }
    public func hash(into hasher: inout Hasher) { hasher.combine(transactionIdentifier); hasher.combine(storeIdentifier) }
}

/// Which transactions a history fetch returns, in what order and how many.
public struct HistoryDescriptor<T: HistoryTransaction> {
    public var predicate: WebFoundation.Predicate<T>?
    public var sortBy: [SortDescriptor<T>]
    public var fetchLimit: Int?
    public init(predicate: WebFoundation.Predicate<T>? = nil, sortBy: [SortDescriptor<T>] = []) {
        self.predicate = predicate
        self.sortBy = sortBy
    }
}

extension ModelContext {
    /// The transactions the descriptor names: none, as no history is recorded here.
    public func fetchHistory<T: HistoryTransaction>(_ descriptor: HistoryDescriptor<T>) throws -> [T] { [] }

    /// Deletes the transactions the descriptor names (there are none).
    public func deleteHistory<T: HistoryTransaction>(_ descriptor: HistoryDescriptor<T>) throws {}
}

extension Schema {
    /// The entity name a model type is stored under.
    public static func entityName<T: PersistentModel>(for type: T.Type) -> String { T._entityName }
}
