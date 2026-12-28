import Foundation
import AlienDBMobileCore

/// Typed ADMQ/ADMR v1 value tree (pure Swift 6 Sendable).
public indirect enum AlienDBValue: Sendable, Equatable {
    case null
    case bool(Bool)
    case int(Int64)
    case real(Double)
    case string(String)
    case bytes(Data)
    case list([AlienDBValue])

    public var asInt: Int64? {
        if case let .int(v) = self { return v }
        return nil
    }

    public var asBool: Bool? {
        if case let .bool(v) = self { return v }
        return nil
    }

    public var asReal: Double? {
        if case let .real(v) = self { return v }
        return nil
    }

    public var asString: String? {
        if case let .string(v) = self { return v }
        return nil
    }

    public var asBytes: Data? {
        if case let .bytes(v) = self { return v }
        return nil
    }

    public var asList: [AlienDBValue]? {
        if case let .list(v) = self { return v }
        return nil
    }
}

/// One row stored in an AlienDB Mobile table.
public struct AlienDBRow: Sendable, Equatable {
    public let pk: Int64
    public let values: [AlienDBValue]

    public init(pk: Int64, values: [AlienDBValue]) {
        self.pk = pk
        self.values = values
    }
}

/// Column patch for an `AlienDBWriteOp.update` mutation.
public struct AlienDBColumnPatch: Sendable, Equatable {
    public let colIndex: Int64
    public let value: AlienDBValue

    public init(colIndex: Int64, value: AlienDBValue) {
        self.colIndex = colIndex
        self.value = value
    }
}

/// Typed write operation for `AlienDB.write(ops:physicalTimeMs:flush:)`.
public enum AlienDBWriteOp: Sendable, Equatable {
    case insert(tableId: Int64, row: AlienDBRow)
    case upsert(tableId: Int64, row: AlienDBRow)
    case update(tableId: Int64, pk: Int64, patches: [AlienDBColumnPatch])
    case delete(tableId: Int64, pk: Int64)

    public func toValue() -> AlienDBValue {
        switch self {
        case let .insert(tableId, row):
            return Self.put(1, tableId, row)
        case let .upsert(tableId, row):
            return Self.put(2, tableId, row)
        case let .update(tableId, pk, patches):
            let pList: [AlienDBValue] = patches.map { p in
                .list([.int(p.colIndex), p.value])
            }
            return .list([.int(3), .int(tableId), .int(pk), .list(pList)])
        case let .delete(tableId, pk):
            return .list([.int(4), .int(tableId), .int(pk)])
        }
    }

    private static func put(_ kind: Int64, _ tableId: Int64, _ row: AlienDBRow) -> AlienDBValue {
        .list([.int(kind), .int(tableId), .list([.int(row.pk), .list(row.values)])])
    }
}

/// Result returned by `AlienDB.write(ops:physicalTimeMs:flush:)`.
public struct AlienDBWriteResult: Sendable, Equatable {
    public let publishedLsn: Int64
    public let durableFrontier: Int64
    public let dirtySubscriptionIds: [Int64]

    public init(publishedLsn: Int64, durableFrontier: Int64, dirtySubscriptionIds: [Int64]) {
        self.publishedLsn = publishedLsn
        self.durableFrontier = durableFrontier
        self.dirtySubscriptionIds = dirtySubscriptionIds
    }
}

/// Result returned by `AlienDB.query(spec:)`.
public struct AlienDBQueryResult: Sendable, Equatable {
    public let handleId: Int64
    public let lsn: Int64
    public let rows: [AlienDBRow]
    public let hasMore: Bool
    public let nextPk: Int64
    public let workCharged: Int64
    public let heapCharged: Int64
    public let rawBody: [AlienDBValue]

    public init(
        handleId: Int64,
        lsn: Int64,
        rows: [AlienDBRow],
        hasMore: Bool,
        nextPk: Int64,
        workCharged: Int64,
        heapCharged: Int64,
        rawBody: [AlienDBValue]
    ) {
        self.handleId = handleId
        self.lsn = lsn
        self.rows = rows
        self.hasMore = hasMore
        self.nextPk = nextPk
        self.workCharged = workCharged
        self.heapCharged = heapCharged
        self.rawBody = rawBody
    }
}

/// Ranked BM25 search hit.
public struct AlienDBSearchHit: Sendable, Equatable {
    public let pk: Int64
    public let score: Double

    public init(pk: Int64, score: Double) {
        self.pk = pk
        self.score = score
    }
}

/// Result returned by `AlienDB.search(...)`.
public struct AlienDBSearchResult: Sendable, Equatable {
    public let handleId: Int64
    public let lsn: Int64
    public let hits: [AlienDBSearchHit]
    public let pks: [Int64]
    public let cacheHit: Bool
    public let indexGen: Int64

    public init(
        handleId: Int64,
        lsn: Int64,
        hits: [AlienDBSearchHit],
        pks: [Int64],
        cacheHit: Bool,
        indexGen: Int64
    ) {
        self.handleId = handleId
        self.lsn = lsn
        self.hits = hits
        self.pks = pks
        self.cacheHit = cacheHit
        self.indexGen = indexGen
    }
}

/// Per-open POSIX mmap override matching AdmOpenOpts.mmap_override in adm_core.h.
public enum AlienDBMmapOverride: Int32, Sendable, Equatable, Hashable {
    case shellDefault = 0
    case forceOn = 1
    case forceOff = 2
}

/// Per-open ADMS verification policy matching AdmOpenOptsV2.open_verify in adm_core.h.
public enum AlienDBOpenVerify: Int32, Sendable, Equatable, Hashable {
    case defaultPolicy = 0
    case full = 1
    case lazyBlock = 2
    case rescue = 3
}

/// Per-open or runtime ADMS segment format matching AdmOpenOptsV2.seg_format_override / adm_db_set_seg_format.
public enum AlienDBSegFormat: Int32, Sendable, Equatable, Hashable {
    case defaultFormat = 0
    case v1 = 1
    case v2 = 2
}

/// Weighted text field specification inside an AlienDBSearchDef.
public struct AlienDBSearchField: Sendable, Equatable, Hashable {
    public let colIndex: Int64
    public let weight: Double

    public init(colIndex: Int64, weight: Double) {
        self.colIndex = colIndex
        self.weight = weight
    }
}

/// Pre-replay BM25 SearchDef matching OP-OPEN-DEFS ([tid, defVer, [[colIdx, weight], ...], hasRank, rankCol, rankDesc]).
public struct AlienDBSearchDef: Sendable, Equatable, Hashable {
    public static let maxFields = 16
    public static let maxFieldWeight: Double = 1000.0

    public let tableId: Int64
    public let defVersion: Int64
    public let fields: [AlienDBSearchField]
    public let hasRank: Bool
    public let rankCol: Int64
    public let rankDesc: Bool

    public init(
        tableId: Int64,
        defVersion: Int64 = 1,
        fields: [AlienDBSearchField],
        hasRank: Bool = false,
        rankCol: Int64 = 0,
        rankDesc: Bool = false
    ) {
        self.tableId = tableId
        self.defVersion = defVersion
        self.fields = fields
        self.hasRank = hasRank
        self.rankCol = rankCol
        self.rankDesc = rankDesc
    }

    /// Validate and convert to canonical OP-OPEN-DEFS ADMP value list.
    public func toValue() throws -> AlienDBValue {
        _ = try AlienDBIntegerLimits.validate(tableId)
        _ = try AlienDBIntegerLimits.validate(defVersion)
        _ = try AlienDBIntegerLimits.validate(rankCol)
        guard tableId >= 1, defVersion >= 1,
              !fields.isEmpty, fields.count <= Self.maxFields,
              (!hasRank || rankCol >= 0) else {
            throw AlienDBError.badArg
        }
        var seenCols: Set<Int64> = []
        seenCols.reserveCapacity(fields.count)
        var fieldVals: [AlienDBValue] = []
        fieldVals.reserveCapacity(fields.count)
        for field in fields {
            _ = try AlienDBIntegerLimits.validate(field.colIndex)
            guard field.colIndex >= 0,
                  field.weight.isFinite,
                  field.weight >= 0.0,
                  field.weight <= Self.maxFieldWeight,
                  seenCols.insert(field.colIndex).inserted else {
                throw AlienDBError.badArg
            }
            fieldVals.append(.list([.int(field.colIndex), .real(field.weight)]))
        }
        return .list([
            .int(tableId),
            .int(defVersion),
            .list(fieldVals),
            .bool(hasRank),
            .int(rankCol),
            .bool(rankDesc),
        ])
    }

    /// Encode a list of SearchDefs into raw ADMP MvList bytes for AdmOpenOpts.open_defs_mv.
    public static func encodeOpenDefs(_ defs: [AlienDBSearchDef]) throws -> Data {
        guard !defs.isEmpty else {
            return Data()
        }
        guard defs.count <= AlienDBCodec.maxListItems else {
            throw AlienDBError.badArg
        }
        var seenTables: Set<Int64> = []
        seenTables.reserveCapacity(defs.count)
        var encodedDefs: [AlienDBValue] = []
        encodedDefs.reserveCapacity(defs.count)
        for sd in defs {
            guard seenTables.insert(sd.tableId).inserted else {
                throw AlienDBError.badArg
            }
            encodedDefs.append(try sd.toValue())
        }
        return try AlienDBCodec.encodeValue(.list(encodedDefs))
    }
}

/// Typed options for opening an AlienDB Mobile database via adm_db_open_with_opts2.
/// Note: A corrupt/unsupported-profile error when opening an ADMS v2 database on an older binary after
/// downgrade MUST fail closed and NEVER trigger automatic database recreation.
public struct AlienDBOpenOptions: Sendable, Equatable, Hashable {
    public let requireWritable: Bool
    public let mmapOverride: AlienDBMmapOverride
    public let searchDefs: [AlienDBSearchDef]
    public let openVerify: AlienDBOpenVerify
    public let segFormat: AlienDBSegFormat

    public init(
        requireWritable: Bool = true,
        mmapOverride: AlienDBMmapOverride = .shellDefault,
        searchDefs: [AlienDBSearchDef] = [],
        openVerify: AlienDBOpenVerify = .defaultPolicy,
        segFormat: AlienDBSegFormat = .defaultFormat
    ) {
        self.requireWritable = requireWritable
        self.mmapOverride = mmapOverride
        self.searchDefs = searchDefs
        self.openVerify = openVerify
        self.segFormat = segFormat
    }
}

/// Result returned by `AlienDB.loadVectorIndex(...)` (OP-MAINTAIN action 26).
public struct AlienDBVectorLoadResult: Sendable, Equatable, Hashable {
    public let liveCount: Int64
    public let shardCount: Int64

    public init(liveCount: Int64, shardCount: Int64) {
        self.liveCount = liveCount
        self.shardCount = shardCount
    }
}

/// Vector or hybrid RRF search hit.
public struct AlienDBVectorHit: Sendable, Equatable {
    public let pk: Int64
    public let score: Double

    public init(pk: Int64, score: Double) {
        self.pk = pk
        self.score = score
    }
}

/// Engine and handle counters returned by `AlienDB.stats()`.
public struct AlienDBStats: Sendable, Equatable {
    public let phase: Int64
    public let profile: Int64
    public let durMode: Int64
    public let durClass: Int64
    public let readOnly: Bool
    public let poisoned: Bool
    public let publishedLsn: Int64
    public let durableFrontier: Int64
    public let cutLsn: Int64
    public let nextLsn: Int64
    public let manifestGen: Int64
    public let activeLogSeq: Int64
    public let liveBytes: Int64
    public let dirtySubscriptions: Int64

    public init(
        phase: Int64,
        profile: Int64,
        durMode: Int64,
        durClass: Int64,
        readOnly: Bool,
        poisoned: Bool,
        publishedLsn: Int64,
        durableFrontier: Int64,
        cutLsn: Int64,
        nextLsn: Int64,
        manifestGen: Int64,
        activeLogSeq: Int64,
        liveBytes: Int64,
        dirtySubscriptions: Int64
    ) {
        self.phase = phase
        self.profile = profile
        self.durMode = durMode
        self.durClass = durClass
        self.readOnly = readOnly
        self.poisoned = poisoned
        self.publishedLsn = publishedLsn
        self.durableFrontier = durableFrontier
        self.cutLsn = cutLsn
        self.nextLsn = nextLsn
        self.manifestGen = manifestGen
        self.activeLogSeq = activeLogSeq
        self.liveBytes = liveBytes
        self.dirtySubscriptions = dirtySubscriptions
    }
}

/// Result returned by `AlienDB.poll()`.
public struct AlienDBPollResult: Sendable, Equatable {
    public let dirtyIds: [Int64]
    public let poisoned: Bool
    public let readOnly: Bool
    public let rebuildFencePending: Bool

    public init(dirtyIds: [Int64], poisoned: Bool, readOnly: Bool, rebuildFencePending: Bool) {
        self.dirtyIds = dirtyIds
        self.poisoned = poisoned
        self.readOnly = readOnly
        self.rebuildFencePending = rebuildFencePending
    }
}

/// Result returned by `AlienDB.maintainCheckpoint()`.
public struct AlienDBCheckpointResult: Sendable, Equatable {
    public let obsoleteFiles: [String]

    public init(obsoleteFiles: [String]) {
        self.obsoleteFiles = obsoleteFiles
    }
}

/// Result returned by `AlienDB.syncCreateGroup(...)` and `AlienDB.syncJoin(...)`.
public struct AlienDBSyncBindResult: Sendable, Equatable {
    public let groupId: Int64
    public let lsn: Int64
    public let flushBeforePublish: Bool

    public init(groupId: Int64, lsn: Int64, flushBeforePublish: Bool) {
        self.groupId = groupId
        self.lsn = lsn
        self.flushBeforePublish = flushBeforePublish
    }
}

/// Requester step result returned by `AlienDB.syncPass(...)` or requester-role `syncStep(...)`.
public struct AlienDBSyncPassStep: Sendable, Equatable {
    public let kind: Int64
    public let wire: Data?
    public let clockSkew: Bool
    public let stageLsn: Int64

    public init(kind: Int64, wire: Data?, clockSkew: Bool, stageLsn: Int64) {
        self.kind = kind
        self.wire = wire
        self.clockSkew = clockSkew
        self.stageLsn = stageLsn
    }
}

/// Responder step result returned by responder-role `AlienDB.syncStep(...)`.
public struct AlienDBSyncRespondResult: Sendable, Equatable {
    public let responseWire: Data?
    public let changed: Bool
    public let clockSkew: Bool
    public let stageLsn: Int64

    public init(responseWire: Data?, changed: Bool, clockSkew: Bool, stageLsn: Int64) {
        self.responseWire = responseWire
        self.changed = changed
        self.clockSkew = clockSkew
        self.stageLsn = stageLsn
    }
}

/// ADMQ encoding and ADMR decoding for Swift values.
public enum AlienDBCodec {
    private static let headerBytes = 16
    private static let trailerBytes = 4
    private static let maxBodyBytes = AlienDB.maxRequestBytes - headerBytes - trailerBytes

    /// Compute Castagnoli CRC32C over raw bytes.
    public static func crc32c(_ data: Data) -> UInt32 {
        data.withUnsafeBytes { adm_crc32c($0.bindMemory(to: UInt8.self).baseAddress, data.count) }
    }

    /// Encode one raw ADMP v1 value body (without ADMQ framing, e.g. for AdmOpenOpts.open_defs_mv).
    public static func encodeValue(_ body: AlienDBValue) throws -> Data {
        var encoder = Encoder(limit: maxBodyBytes)
        try encoder.append(body, depth: 1)
        return encoder.out
    }

    /// Encode one ADMQ v1 request envelope with CRC32C trailer.
    public static func encodeRequest(opCode: UInt32, body: AlienDBValue) throws -> Data {
        try encodeRequest(opCode: opCode, body: body, limit: maxBodyBytes)
    }

    // The original ADMQValue API reports an individual oversized blob, or the full envelope size.
    internal static func encodeLegacyRequest(opCode: UInt32, body: ADMQValue) throws -> Data {
        try encodeRequest(opCode: opCode, body: body, limit: nil)
    }

    private static func encodeRequest<V: EncodableValue>(opCode: UInt32, body: V, limit: Int?) throws -> Data {
        var encoder = Encoder(limit: limit)
        encoder.out.appendLE(admqMagic)
        encoder.out.appendLE(version)
        encoder.out.appendLE(UInt32(0))
        encoder.out.appendLE(opCode)
        try encoder.append(body, depth: 1)
        let total = encoder.out.count + trailerBytes
        guard total <= AlienDB.maxRequestBytes else {
            throw AlienDBError.requestTooLarge(total)
        }
        encoder.out.withUnsafeMutableBytes { bytes in
            adm_put_le32(bytes.bindMemory(to: UInt8.self).baseAddress!.advanced(by: 8), UInt32(total))
        }
        encoder.out.appendLE(crc32c(encoder.out))
        return encoder.out
    }

    /// Decode one ADMR v1 response envelope, validating magic, version, total length, and CRC32C.
    public static func decodeResponse(_ data: Data) throws -> (status: UInt32, body: AlienDBValue) {
        guard (minMessageBytes...AlienDB.maxResponseBytes).contains(data.count) else {
            throw AlienDBError.badRecord
        }
        return try data.withUnsafeBytes { raw in
            let bytes = raw.bindMemory(to: UInt8.self)
            let base = bytes.baseAddress!
            let end = bytes.count - trailerBytes
            guard adm_get_le32(base) == admrMagic,
                  adm_get_le32(base + 4) == version,
                  adm_get_le32(base + 8) == bytes.count,
                  adm_get_le32(base + end) == adm_crc32c(base, end) else {
                throw AlienDBError.badRecord
            }
            var decoder = Decoder(bytes: UnsafeBufferPointer(start: base, count: end))
            let body = try decoder.read(depth: 1)
            guard decoder.pos == end else { throw AlienDBError.badRecord }
            return (adm_get_le32(base + 12), body)
        }
    }

    /// Decode an ADMR response and throw a typed AlienDBError if status != 0.
    public static func decodeOkBody(_ data: Data) throws -> AlienDBValue {
        let (status, body) = try decodeResponse(data)
        if status != 0 {
            throw mapAdmrStatus(status)
        }
        return body
    }

    // Inspect only the prefix required by the SDK's raw-execution policy. The core validates the envelope.
    internal static func requiresDurableExecution(_ request: Data) -> Bool {
        guard request.count >= headerBytes else { return false }
        return request.withUnsafeBytes { raw in
            let base = raw.bindMemory(to: UInt8.self).baseAddress!
            let op = adm_get_le32(base + 12)
            if op == AlienDBOpcode.write.rawValue
                || (AlienDBOpcode.syncCreateGroup.rawValue...AlienDBOpcode.syncStep.rawValue).contains(op)
                || (AlienDBOpcode.persisted.rawValue...AlienDBOpcode.manifestFailed.rawValue).contains(op) {
                return true
            }
            guard op == AlienDBOpcode.maintain.rawValue, raw.count >= 30,
                  adm_get_le32(base) == admqMagic,
                  base[16] == ADMPTag.list.rawValue, adm_get_le32(base + 17) >= 1,
                  base[21] == ADMPTag.int.rawValue else {
                return false
            }
            let action = adm_get_le64(base + 22)
            return action == 1 || action == 2
        }
    }

    /// The values of a successful answer: a list of `count` values, or of any length for nil.
    internal static func decodeFields(_ data: Data, count: Int?) throws -> [AlienDBValue] {
        guard let items = try decodeOkBody(data).asList, count == nil || items.count == count else {
            throw AlienDBError.badRecord
        }
        return items
    }

    internal static func decodeRow(_ val: AlienDBValue) throws -> AlienDBRow {
        guard let pair = val.asList, pair.count == 2,
              let pk = pair[0].asInt,
              let vals = pair[1].asList else {
            throw AlienDBError.badRecord
        }
        return AlienDBRow(pk: pk, values: vals)
    }

    /// Decode a list whose items `get` can all read.
    private static func decodeList<T>(_ val: AlienDBValue, _ get: (AlienDBValue) -> T?) throws -> [T] {
        guard let items = val.asList else { throw AlienDBError.badRecord }
        return try items.map { item in
            guard let v = get(item) else { throw AlienDBError.badRecord }
            return v
        }
    }

    internal static func decodeIntList(_ val: AlienDBValue) throws -> [Int64] {
        try decodeList(val) { $0.asInt }
    }

    internal static func decodeStringList(_ val: AlienDBValue) throws -> [String] {
        try decodeList(val) { $0.asString }
    }

    /// Decode the [pk, score] pairs of a search.
    internal static func decodeHits<T>(_ val: AlienDBValue, _ make: (Int64, Double) -> T) throws -> [T] {
        try decodeList(val) { hit in
            guard let pair = hit.asList, pair.count == 2, let pk = pair[0].asInt, let score = pair[1].asReal else {
                return nil
            }
            return make(pk, score)
        }
    }

    private struct Encoder {
        var out = Data()
        private var remaining: Int?

        init(limit: Int?) {
            remaining = limit
            out.reserveCapacity(64)
        }

        // For a list, check that every item can fit at least its tag before writing the header.
        private mutating func charge(_ size: Int, payload: Int = 0, reserveOnly: Bool = false) throws {
            guard let room = remaining else {
                if !reserveOnly && payload > AlienDB.maxRequestBytes {
                    throw AlienDBError.requestTooLarge(payload)
                }
                return
            }
            guard room >= size, payload <= room - size else {
                let total = payload <= Int.max - size - out.count
                    ? out.count + size + payload
                    : AlienDB.maxRequestBytes + 1
                throw AlienDBError.requestTooLarge(total)
            }
            remaining = room - size - (reserveOnly ? 0 : payload)
        }

        mutating func append<V: EncodableValue>(_ value: V, depth: Int) throws {
            guard depth <= maxDepth else { throw AlienDBError.nestingTooDeep }
            switch value.wireValue {
            case .null:
                try charge(1)
                out.append(ADMPTag.null.rawValue)
            case let .bool(flag):
                try charge(1)
                out.append((flag ? ADMPTag.trueValue : .falseValue).rawValue)
            case let .int(num):
                let checked = try AlienDBIntegerLimits.validate(num)
                try charge(9)
                out.append(ADMPTag.int.rawValue)
                out.appendLE(checked)
            case let .real(dbl):
                guard dbl.isFinite else { throw AlienDBError.nonFiniteDouble }
                try charge(9)
                out.append(ADMPTag.real.rawValue)
                out.appendLE(dbl == 0 ? UInt64(0) : dbl.bitPattern)
            case let .string(str):
                let count = str.utf8.count
                try charge(5, payload: count)
                out.append(ADMPTag.string.rawValue)
                out.appendLE(UInt32(count))
                out.append(contentsOf: str.utf8)
            case let .bytes(bytes):
                try charge(5, payload: bytes.count)
                out.append(ADMPTag.bytes.rawValue)
                out.appendLE(UInt32(bytes.count))
                out.append(bytes)
            case let .list(items):
                guard items.count <= maxListItems else { throw AlienDBError.badArg }
                try charge(5, payload: items.count, reserveOnly: true)
                out.append(ADMPTag.list.rawValue)
                out.appendLE(UInt32(items.count))
                for item in items {
                    try append(item, depth: depth + 1)
                }
            }
        }
    }

    private struct Decoder {
        let bytes: UnsafeBufferPointer<UInt8>
        var pos = headerBytes

        // Return the next bounded span of bytes and advance the cursor.
        private mutating func take(_ count: Int) throws -> UnsafePointer<UInt8> {
            guard count <= bytes.count - pos else { throw AlienDBError.badRecord }
            let start = bytes.baseAddress! + pos
            pos += count
            return start
        }

        mutating func read(depth: Int) throws -> AlienDBValue {
            guard depth <= maxDepth else { throw AlienDBError.nestingTooDeep }
            switch ADMPTag(rawValue: try take(1).pointee) {
            case .null: return .null
            case .falseValue: return .bool(false)
            case .trueValue: return .bool(true)
            case .int:
                return .int(try AlienDBIntegerLimits.validate(Int64(bitPattern: adm_get_le64(try take(8)))))
            case .real:
                let number = Double(bitPattern: adm_get_le64(try take(8)))
                guard number.isFinite else { throw AlienDBError.nonFiniteDouble }
                return .real(number)
            case .string:
                let count = Int(adm_get_le32(try take(4)))
                let data = Data(bytes: try take(count), count: count)
                guard let value = String(data: data, encoding: .utf8) else { throw AlienDBError.invalidUtf8 }
                return .string(value)
            case .bytes:
                let count = Int(adm_get_le32(try take(4)))
                return .bytes(Data(bytes: try take(count), count: count))
            case .list:
                let count = Int(adm_get_le32(try take(4)))
                guard count <= maxListItems, count <= bytes.count - pos else { throw AlienDBError.badRecord }
                var items: [AlienDBValue] = []
                items.reserveCapacity(count)
                for _ in 0..<count {
                    items.append(try read(depth: depth + 1))
                }
                return .list(items)
            case nil:
                throw AlienDBError.badRecord
            }
        }
    }
}

internal extension Array where Element == AlienDBValue {
    /// Read answer item `i` with the expected type.
    func field<T>(_ i: Int, _ get: (AlienDBValue) -> T?) throws -> T {
        guard indices.contains(i), let value = get(self[i]) else { throw AlienDBError.badRecord }
        return value
    }
}

private extension Data {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        var bytes = value.littleEndian
        Swift.withUnsafeBytes(of: &bytes) { append(contentsOf: $0) }
    }
}

// A shallow view lets both public value types share one traversal and its depth checks.
private protocol EncodableValue {
    var wireValue: WireValue<Self> { get }
}

private enum WireValue<V> {
    case null, bool(Bool), int(Int64), real(Double), string(String), bytes(Data), list([V])
}

extension AlienDBValue: EncodableValue {
    fileprivate var wireValue: WireValue<AlienDBValue> {
        switch self {
        case .null: return .null
        case let .bool(value): return .bool(value)
        case let .int(value): return .int(value)
        case let .real(value): return .real(value)
        case let .string(value): return .string(value)
        case let .bytes(value): return .bytes(value)
        case let .list(values): return .list(values)
        }
    }
}

extension ADMQValue: EncodableValue {
    fileprivate var wireValue: WireValue<ADMQValue> {
        switch self {
        case .null: return .null
        case let .bool(value): return .bool(value)
        case let .int64(value): return .int(value)
        case let .double(value): return .real(value)
        case let .string(value): return .string(value)
        case let .bytes(value): return .bytes(value)
        case let .list(values): return .list(values)
        }
    }
}

// BEGIN GENERATED ADMP DECLARATIONS
// Generated by ext/db_mobile/ios/gen_swift_admp.aln.
// docs/designs/db/alien-db-mobile-design.md
/// ADMQ v1 opcodes, excluding checkpoints 71, 72.
public enum AlienDBOpcode: UInt32, Sendable, Equatable, Hashable {
    case create = 1
    case openSelect = 2
    case openBegin = 3
    case inspect = 4
    case load = 5
    case openEnd = 6
    case stats = 7
    case poll = 8
    case loadChunk = 9
    case openDefs = 10
    case write = 16
    case newId = 17
    case get = 18
    case query = 19
    case search = 20
    case vectorSearch = 21
    case subscribe = 32
    case unsubscribe = 33
    case subscriptionResult = 34
    case syncCreateGroup = 48
    case syncJoin = 49
    case syncPass = 50
    case syncStep = 51
    case syncAbort = 52
    case persisted = 64
    case flushed = 65
    case persistFailed = 66
    case written = 67
    case manifestPublished = 68
    case manifestFailed = 69
    case maintain = 70
}

internal enum ADMPTag: UInt8 {
    case null = 0
    case falseValue = 1
    case trueValue = 2
    case int = 3
    case real = 4
    case string = 5
    case bytes = 6
    case list = 7
}

extension AlienDB {
    /// ADMQ envelope size limit in bytes.
    public static let maxRequestBytes = 16777216
    /// ADMR envelope size limit in bytes.
    public static let maxResponseBytes = 4194304
}

extension AlienDBCodec {
    public static let version: UInt32 = 1
    public static let minMessageBytes = 21
    /// Max depth (body is level 1).
    public static let maxDepth = 8
    public static let maxListItems = 65536
    internal static let admqMagic: UInt32 = 1364018241
    internal static let admrMagic: UInt32 = 1380795457
    /// Map an ADMR status to a Swift error.
    public static func mapAdmrStatus(_ status: UInt32) -> AlienDBError {
        switch status {
        case 1, 907:
            return .capacityExceeded
        case 110:
            return .quotaFull
        case 115:
            return .unsupportedProfile
        case 901:
            return .badArg
        case 902:
            return .notOpen
        case 903:
            return .alreadyOpen
        case 904:
            return .unsupportedPlatform
        case 905:
            return .durabilityUnavailable
        case 906:
            return .durabilityDegraded
        case 908:
            return .indexUnavailable
        case 909:
            return .poisoned
        case 911:
            return .exists
        case 912:
            return .notFound
        case 913:
            return .busy
        case 914:
            return .corrupt
        default:
            return .unknownStatus(Int32(bitPattern: status))
        }
    }
}
// END GENERATED ADMP DECLARATIONS
