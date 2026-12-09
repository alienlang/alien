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

    private final class EmitBox {
        var delivered: AlienDBLiveHint?
    }

    private let lock = NSLock()
    private var coalesced: [HintKey: UInt64] = [:]
    private var handlers: [UUID: @Sendable (AlienDBLiveHint) -> Void] = [:]

    public init() {}

    /// Validate a bridge store-id: strict database-name charset [A-Za-z0-9_-] (1..64 bytes) plus C validator.
    public static func validateStoreId(_ storeId: String) throws {
        let utf8 = Array(storeId.utf8)
        guard !utf8.isEmpty && utf8.count <= maxStoreIdBytes else {
            throw AlienDBError.invalidBridgeStoreId(storeId)
        }
        for b in utf8 {
            let ok = (b >= 48 && b <= 57)
                || (b >= 65 && b <= 90)
                || (b >= 97 && b <= 122)
                || b == 45 || b == 95
            if !ok {
                throw AlienDBError.invalidBridgeStoreId(storeId)
            }
        }
        let rc: Int32 = storeId.withCString { cStr in
            adm_bridge_validate_store_id(cStr)
        }
        guard rc == Int32(ADM_OK) else {
            throw AlienDBError.invalidBridgeStoreId(storeId)
        }
    }

    /// Validate a bridge query-tag using the same 1..64 ASCII identifier rules as lib/touch/bridges.aln.
    public static func validateQueryTag(_ queryTag: String) throws {
        let utf8 = Array(queryTag.utf8)
        guard !utf8.isEmpty && utf8.count <= maxStoreIdBytes else {
            throw AlienDBError.badArg
        }
        var prev: UInt8 = 0
        for b in utf8 {
            if b == 46 && prev == 46 {
                throw AlienDBError.badArg
            }
            let ok = (b >= 48 && b <= 57)
                || (b >= 65 && b <= 90)
                || (b >= 97 && b <= 122)
                || b == 45 || b == 46 || b == 58 || b == 95
            if !ok {
                throw AlienDBError.badArg
            }
            prev = b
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
        lock.lock()
        handlers[token] = handler
        lock.unlock()
        return token
    }

    /// Remove a previously registered hint callback.
    public func removeHandler(_ token: UUID) {
        lock.lock()
        handlers.removeValue(forKey: token)
        lock.unlock()
    }

    /// Emit a validated hint through C adm_bridge_emit_hint and coalesce by (storeId, queryTag).
    public func emitHint(storeId: String, queryTag: String, generation: UInt64) throws {
        try Self.validateStoreId(storeId)
        try Self.validateQueryTag(queryTag)

        let box = EmitBox()
        let rawBox = Unmanaged.passUnretained(box).toOpaque()
        let rc: Int32 = storeId.withCString { cStore in
            queryTag.withCString { cTag in
                adm_bridge_emit_hint(cStore, cTag, generation, { ctx, sid, qtag, gen in
                    guard let ctx = ctx, let sid = sid, let qtag = qtag else { return }
                    let target = Unmanaged<EmitBox>.fromOpaque(ctx).takeUnretainedValue()
                    target.delivered = AlienDBLiveHint(
                        storeId: String(cString: sid),
                        queryTag: String(cString: qtag),
                        generation: gen
                    )
                }, rawBox)
            }
        }
        try AlienDBError.throwIfError(rc)

        let hint = box.delivered ?? AlienDBLiveHint(storeId: storeId, queryTag: queryTag, generation: generation)
        let key = HintKey(storeId: hint.storeId, queryTag: hint.queryTag)

        lock.lock()
        let prev = coalesced[key] ?? 0
        let shouldDeliver: Bool
        if hint.generation >= prev {
            if coalesced[key] == nil && coalesced.count >= Self.maxCoalescedEntries {
                if let oldest = coalesced.min(by: { $0.value < $1.value })?.key {
                    coalesced.removeValue(forKey: oldest)
                }
            }
            coalesced[key] = hint.generation
            shouldDeliver = true
        } else {
            shouldDeliver = false
        }
        let snapshotHandlers = shouldDeliver ? Array(handlers.values) : []
        lock.unlock()

        for fn in snapshotHandlers {
            fn(hint)
        }
    }

    /// Drain all pending coalesced hints (one latest generation per (storeId, queryTag)).
    public func drainCoalescedHints() -> [AlienDBLiveHint] {
        lock.lock()
        let snapshot = coalesced
        coalesced.removeAll(keepingCapacity: true)
        lock.unlock()
        return snapshot.map { AlienDBLiveHint(storeId: $0.key.storeId, queryTag: $0.key.queryTag, generation: $0.value) }
    }
}
