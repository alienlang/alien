import Foundation
import AlienDBMobileCore

/// Supported query modes registered with AlienTouch's touch.bridge.db.v1 contract.
public enum AlienDBBridgeQueryMode: String, Sendable, Equatable, Hashable {
    case aql = "aql"
    case bm25 = "bm25"
    case hnsw = "hnsw"
    case crdtSync = "crdt-sync"
}

/// Coalesced reactive invalidation hint for AlienTouch (zero result payloads).
public struct AlienDBLiveHint: Sendable, Equatable, Hashable {
    public let storeId: String
    public let queryTag: String
    public let generation: UInt64

    public init(storeId: String, queryTag: String, generation: UInt64) {
        self.storeId = storeId
        self.queryTag = queryTag
        self.generation = generation
    }
}

/// AlienTouch touch.bridge.db.v1 validator and coalesced hint emitter.
public final class AlienDBBridgeEmitter: @unchecked Sendable {
    /// Canonical AlienTouch bridge kind identifier from lib/touch/bridges.aln.
    public static let bridgeKind = "touch.bridge.db.v1"

    /// Bridge identifier byte limit (rejects 65-to-120-byte standalone SDK names).
    public static let maxStoreIdBytes = 64

    /// Maximum coalesced hint entries retained in memory.
    public static let maxCoalescedEntries = 256

    private struct HintKey: Hashable {
        let storeId: String
        let queryTag: String
    }

    private let lock = NSLock()
    private var coalesced: [HintKey: UInt64] = [:]
    private var handlers: [UUID: @Sendable (AlienDBLiveHint) -> Void] = [:]

    public init() {}

    /// Validate a bridge store-id with the native validator: 1..64 bytes of the database-name charset [A-Za-z0-9_-].
    public static func validateStoreId(_ storeId: String) throws {
        guard storeId.isAccepted(by: { adm_bridge_validate_store_id($0) == Int32(ADM_OK) }) else {
            throw AlienDBError.invalidBridgeStoreId(storeId)
        }
    }

    /// Validate a bridge query-tag with the native validator: 1..64 bytes of [A-Za-z0-9_.:-] without "..", the
    /// identifier rules of lib/touch/bridges.aln.
    public static func validateQueryTag(_ queryTag: String) throws {
        guard queryTag.isAccepted(by: adm_bridge_query_tag_valid) else {
            throw AlienDBError.badArg
        }
    }

    /// Build the flat 3-key JSON descriptor matching lib/touch/bridges.aln bridge-db-spec.
    public static func buildFlatDescriptorJSON(
        storeId: String,
        queryMode: AlienDBBridgeQueryMode,
        queryTag: String
    ) throws -> String {
        try validateStoreId(storeId)
        try validateQueryTag(queryTag)
        return "{\"store\":\"\(storeId)\",\"mode\":\"\(queryMode.rawValue)\",\"tag\":\"\(queryTag)\"}"
    }

    /// Register a callback receiving coalesced zero-payload live hints; returns an unsubscribe token.
    @discardableResult
    public func addHandler(_ handler: @escaping @Sendable (AlienDBLiveHint) -> Void) -> UUID {
        let token = UUID()
        lock.withLock { handlers[token] = handler }
        return token
    }

    /// Remove a previously registered hint callback.
    public func removeHandler(_ token: UUID) {
        lock.withLock { _ = handlers.removeValue(forKey: token) }
    }

    /// Emit a validated hint through C adm_bridge_emit_hint and coalesce by (storeId, queryTag).
    public func emitHint(storeId: String, queryTag: String, generation: UInt64) throws {
        _ = try deliver(storeId: storeId, queryTag: queryTag, generation: generation)
    }

    /// Emit a hint and return it, or nil when the pair already had a newer generation.
    internal func deliver(storeId: String, queryTag: String, generation: UInt64) throws -> AlienDBLiveHint? {
        try Self.validateStoreId(storeId)
        try Self.validateQueryTag(queryTag)
        try AlienDBError.throwIfError(adm_bridge_emit_hint(storeId, queryTag, generation, nil, nil))

        let key = HintKey(storeId: storeId, queryTag: queryTag)
        let targets: [@Sendable (AlienDBLiveHint) -> Void]? = lock.withLock {
            guard generation >= coalesced[key] ?? 0 else { return nil }
            if coalesced[key] == nil && coalesced.count >= Self.maxCoalescedEntries,
               let oldest = coalesced.min(by: { $0.value < $1.value })?.key {
                coalesced.removeValue(forKey: oldest)
            }
            coalesced[key] = generation
            return Array(handlers.values)
        }
        guard let targets else { return nil }
        let hint = AlienDBLiveHint(storeId: storeId, queryTag: queryTag, generation: generation)
        targets.forEach { $0(hint) }
        return hint
    }

    /// Drain all pending coalesced hints (one latest generation per (storeId, queryTag)).
    public func drainCoalescedHints() -> [AlienDBLiveHint] {
        let snapshot = lock.withLock {
            defer { coalesced.removeAll(keepingCapacity: true) }
            return coalesced
        }
        return snapshot.map { AlienDBLiveHint(storeId: $0.key.storeId, queryTag: $0.key.queryTag, generation: $0.value) }
    }
}

internal extension String {
    /// True when a native validator accepts the whole string. C strings end at NUL, so refuse one anywhere in it.
    func isAccepted(by valid: (UnsafePointer<CChar>) -> Bool) -> Bool {
        !utf8.contains(0) && withCString(valid)
    }
}
