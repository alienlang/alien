import Foundation
import AlienDBMobileCore

/// ADMQ v1 operation codes matching lib/db_mobile/proto.aln.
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
            return .list([
                .int(1),
                .int(tableId),
                .list([.int(row.pk), .list(row.values)]),
            ])
        case let .upsert(tableId, row):
            return .list([
                .int(2),
                .int(tableId),
                .list([.int(row.pk), .list(row.values)]),
            ])
        case let .update(tableId, pk, patches):
            let pList: [AlienDBValue] = patches.map { p in
                .list([.int(p.colIndex), p.value])
            }
            return .list([.int(3), .int(tableId), .int(pk), .list(pList)])
        case let .delete(tableId, pk):
            return .list([.int(4), .int(tableId), .int(pk)])
        }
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

/// Pure Swift 6 ADMQ encoder and ADMR decoder (CRC32C + signed 61-bit range enforcement).
public enum AlienDBCodec {
    public static let version: UInt32 = 1
    public static let minMessageBytes = 21
    public static let maxDepth = 8
    public static let maxListItems = 65_536
    private static let maxBodyBytes = AlienDB.maxRequestBytes - 20

    /// Compute IEEE/Castagnoli CRC32C over raw bytes.
    public static func crc32c(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                if (crc & 1) != 0 {
                    crc = (crc >> 1) ^ 0x82F6_3B78
                } else {
                    crc >>= 1
                }
            }
        }
        return crc ^ 0xFFFF_FFFF
    }

    /// Encode one raw ADMP v1 value body (without ADMQ framing, e.g. for AdmOpenOpts.open_defs_mv).
    public static func encodeValue(_ body: AlienDBValue) throws -> Data {
        var out = Data()
        out.reserveCapacity(64)
        var remaining = maxBodyBytes
        try encodeValue(body, depth: 1, remaining: &remaining, into: &out)
        return out
    }

    /// Encode one ADMQ v1 request envelope with CRC32C trailer.
    public static func encodeRequest(opCode: UInt32, body: AlienDBValue) throws -> Data {
        var out = Data()
        out.reserveCapacity(64)
        out.append(contentsOf: [0x41, 0x44, 0x4D, 0x51]) // "ADMQ"
        appendLE32(&out, version)
        appendLE32(&out, 0)
        appendLE32(&out, opCode)
        var remaining = maxBodyBytes
        try encodeValue(body, depth: 1, remaining: &remaining, into: &out)
        let totalLen = out.count + 4
        guard totalLen <= AlienDB.maxRequestBytes else {
            throw AlienDBError.requestTooLarge(totalLen)
        }
        writeLE32(&out, at: 8, value: UInt32(totalLen))
        let crc = crc32c(out)
        appendLE32(&out, crc)
        return out
    }

    /// Decode one ADMR v1 response envelope, validating magic, version, total length, and CRC32C.
    public static func decodeResponse(_ data: Data) throws -> (status: UInt32, body: AlienDBValue) {
        guard data.count >= minMessageBytes && data.count <= AlienDB.maxResponseBytes else {
            throw AlienDBError.badRecord
        }
        let bytes = [UInt8](data)
        guard bytes[0] == 0x41 && bytes[1] == 0x44 && bytes[2] == 0x4D && bytes[3] == 0x52 else {
            throw AlienDBError.badRecord
        }
        let ver = readLE32(bytes, at: 4)
        let total = Int(readLE32(bytes, at: 8))
        guard ver == version && total == bytes.count else {
            throw AlienDBError.badRecord
        }
        let wantCrc = readLE32(bytes, at: bytes.count - 4)
        let gotCrc = crc32c(data.prefix(bytes.count - 4))
        guard wantCrc == gotCrc else {
            throw AlienDBError.badRecord
        }
        let status = readLE32(bytes, at: 12)
        var pos = 16
        let end = bytes.count - 4
        let body = try decodeValue(bytes, pos: &pos, end: end, depth: 1)
        guard pos == end else {
            throw AlienDBError.badRecord
        }
        return (status, body)
    }

    /// Decode an ADMR response and throw a typed AlienDBError if status != 0.
    public static func decodeOkBody(_ data: Data) throws -> AlienDBValue {
        let (status, body) = try decodeResponse(data)
        if status != 0 {
            throw mapAdmrStatus(status)
        }
        return body
    }

    /// Map ADMR protocol status codes (lib/db_mobile/step_codec.aln) to typed AlienDBError.
    public static func mapAdmrStatus(_ status: UInt32) -> AlienDBError {
        switch status {
        case 1:
            return .capacityExceeded
        case 110:
            return .quotaFull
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
        case 907:
            return .capacityExceeded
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

    internal static func decodeRow(_ val: AlienDBValue) throws -> AlienDBRow {
        guard let pair = val.asList, pair.count == 2,
              let pk = pair[0].asInt,
              let vals = pair[1].asList else {
            throw AlienDBError.badRecord
        }
        return AlienDBRow(pk: pk, values: vals)
    }

    internal static func decodeIntList(_ val: AlienDBValue) throws -> [Int64] {
        guard let items = val.asList else {
            throw AlienDBError.badRecord
        }
        var out: [Int64] = []
        out.reserveCapacity(items.count)
        for item in items {
            guard let v = item.asInt else { throw AlienDBError.badRecord }
            out.append(v)
        }
        return out
    }

    internal static func decodeStringList(_ val: AlienDBValue) throws -> [String] {
        guard let items = val.asList else {
            throw AlienDBError.badRecord
        }
        var out: [String] = []
        out.reserveCapacity(items.count)
        for item in items {
            guard let s = item.asString else { throw AlienDBError.badRecord }
            out.append(s)
        }
        return out
    }

    private static func consumeBudget(_ needed: Int, remaining: inout Int, currentLen: Int) throws {
        guard needed >= 0 && needed <= remaining else {
            let overflowLen = (needed > 0 && currentLen <= Int.max - needed)
                ? (currentLen + needed)
                : (AlienDB.maxRequestBytes + 1)
            throw AlienDBError.requestTooLarge(overflowLen)
        }
        remaining -= needed
    }

    private static func encodeValue(
        _ val: AlienDBValue,
        depth: Int,
        remaining: inout Int,
        into out: inout Data
    ) throws {
        guard depth <= maxDepth else {
            throw AlienDBError.nestingTooDeep
        }
        switch val {
        case .null:
            try consumeBudget(1, remaining: &remaining, currentLen: out.count)
            out.append(0)
        case let .bool(flag):
            try consumeBudget(1, remaining: &remaining, currentLen: out.count)
            out.append(flag ? 2 : 1)
        case let .int(num):
            let checked = try AlienDBIntegerLimits.validate(num)
            try consumeBudget(9, remaining: &remaining, currentLen: out.count)
            out.append(3)
            appendLE64(&out, UInt64(bitPattern: checked))
        case let .real(dbl):
            guard dbl.isFinite else {
                throw AlienDBError.nonFiniteDouble
            }
            try consumeBudget(9, remaining: &remaining, currentLen: out.count)
            let canonical = (dbl == 0.0) ? 0.0 : dbl
            out.append(4)
            appendLE64(&out, canonical.bitPattern)
        case let .string(str):
            let byteCount = str.utf8.count
            guard remaining >= 5 && byteCount <= remaining - 5 else {
                let overflowLen = (byteCount <= Int.max - 5 - out.count)
                    ? (out.count + 5 + byteCount)
                    : (AlienDB.maxRequestBytes + 1)
                throw AlienDBError.requestTooLarge(overflowLen)
            }
            remaining -= 5 + byteCount
            out.append(5)
            appendLE32(&out, UInt32(byteCount))
            out.append(contentsOf: str.utf8)
        case let .bytes(raw):
            let byteCount = raw.count
            guard remaining >= 5 && byteCount <= remaining - 5 else {
                let overflowLen = (byteCount <= Int.max - 5 - out.count)
                    ? (out.count + 5 + byteCount)
                    : (AlienDB.maxRequestBytes + 1)
                throw AlienDBError.requestTooLarge(overflowLen)
            }
            remaining -= 5 + byteCount
            out.append(6)
            appendLE32(&out, UInt32(byteCount))
            out.append(raw)
        case let .list(items):
            let itemCount = items.count
            guard itemCount <= maxListItems else {
                throw AlienDBError.badArg
            }
            guard remaining >= 5 && itemCount <= remaining - 5 else {
                let overflowLen = (itemCount <= Int.max - 5 - out.count)
                    ? (out.count + 5 + itemCount)
                    : (AlienDB.maxRequestBytes + 1)
                throw AlienDBError.requestTooLarge(overflowLen)
            }
            remaining -= 5
            out.append(7)
            appendLE32(&out, UInt32(itemCount))
            for item in items {
                try encodeValue(item, depth: depth + 1, remaining: &remaining, into: &out)
            }
        }
    }

    private static func decodeValue(
        _ bytes: [UInt8],
        pos: inout Int,
        end: Int,
        depth: Int
    ) throws -> AlienDBValue {
        guard depth <= maxDepth else {
            throw AlienDBError.nestingTooDeep
        }
        guard pos < end else {
            throw AlienDBError.badRecord
        }
        let tag = bytes[pos]
        pos += 1
        switch tag {
        case 0:
            return .null
        case 1:
            return .bool(false)
        case 2:
            return .bool(true)
        case 3:
            guard pos + 8 <= end else { throw AlienDBError.badRecord }
            let raw = Int64(bitPattern: readLE64(bytes, at: pos))
            pos += 8
            _ = try AlienDBIntegerLimits.validate(raw)
            return .int(raw)
        case 4:
            guard pos + 8 <= end else { throw AlienDBError.badRecord }
            let bits = readLE64(bytes, at: pos)
            pos += 8
            let d = Double(bitPattern: bits)
            guard d.isFinite else { throw AlienDBError.nonFiniteDouble }
            return .real(d)
        case 5:
            guard pos + 4 <= end else { throw AlienDBError.badRecord }
            let n = Int(readLE32(bytes, at: pos))
            pos += 4
            guard n >= 0 && pos + n <= end else { throw AlienDBError.badRecord }
            let slice = Data(bytes[pos..<(pos + n)])
            pos += n
            guard let s = String(data: slice, encoding: .utf8) else {
                throw AlienDBError.invalidUtf8
            }
            return .string(s)
        case 6:
            guard pos + 4 <= end else { throw AlienDBError.badRecord }
            let n = Int(readLE32(bytes, at: pos))
            pos += 4
            guard n >= 0 && pos + n <= end else { throw AlienDBError.badRecord }
            let slice = Data(bytes[pos..<(pos + n)])
            pos += n
            return .bytes(slice)
        case 7:
            guard pos + 4 <= end else { throw AlienDBError.badRecord }
            let cnt = Int(readLE32(bytes, at: pos))
            pos += 4
            guard cnt >= 0 && cnt <= maxListItems && cnt <= end - pos else {
                throw AlienDBError.badRecord
            }
            var items: [AlienDBValue] = []
            items.reserveCapacity(cnt)
            for _ in 0..<cnt {
                items.append(try decodeValue(bytes, pos: &pos, end: end, depth: depth + 1))
            }
            return .list(items)
        default:
            throw AlienDBError.badRecord
        }
    }

    private static func appendLE32(_ out: inout Data, _ v: UInt32) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { out.append(contentsOf: $0) }
    }

    private static func writeLE32(_ out: inout Data, at offset: Int, value: UInt32) {
        var le = value.littleEndian
        withUnsafeBytes(of: &le) { bytes in
            out.replaceSubrange(offset..<(offset + 4), with: bytes)
        }
    }

    private static func appendLE64(_ out: inout Data, _ v: UInt64) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { out.append(contentsOf: $0) }
    }

    private static func readLE32(_ bytes: [UInt8], at offset: Int) -> UInt32 {
        UInt32(bytes[offset])
            | (UInt32(bytes[offset + 1]) << 8)
            | (UInt32(bytes[offset + 2]) << 16)
            | (UInt32(bytes[offset + 3]) << 24)
    }

    private static func readLE64(_ bytes: [UInt8], at offset: Int) -> UInt64 {
        let lo = UInt64(readLE32(bytes, at: offset))
        let hi = UInt64(readLE32(bytes, at: offset + 4))
        return lo | (hi << 32)
    }
}
