import Foundation
import AlienDBMobileCore

internal extension Int32 {
    /// Convert a C typedef enum AdmStatus to Int32 cleanly in Swift.
    init(_ status: AdmStatus) {
        self = Int32(status.rawValue)
    }
}

/// Durability mode chosen when creating an AlienDB Mobile database.
public enum AlienDBDurabilityMode: Int32, Sendable, Equatable, Hashable {
    case none = 0
    case normal = 1
    case full = 2
}

/// Platform durability class detected by the native storage adapter.
public enum AlienDBDurabilityClass: Int32, Sendable, Equatable, Hashable {
    case none = 0
    case terminationSafe = 1
    case powerSafe = 2

    /// The class of a native ADM_DUR_CLASS_* code, or none for an unknown one.
    internal init(rawCode: Int32) {
        self = Self(rawValue: rawCode) ?? .none
    }
}

/// Event emitted when a flush fails for already-appended frames in normal or full durability mode.
public struct AlienDBDurabilityLossEvent: Sendable, Equatable, Hashable {
    public let fromLsn: UInt64
    public let toLsn: UInt64

    public init(fromLsn: UInt64, toLsn: UInt64) {
        self.fromLsn = fromLsn
        self.toLsn = toLsn
    }
}

/// Signed 61-bit integer bounds matching Alien's fixnum range [-2^60, 2^60 - 1].
public enum AlienDBIntegerLimits {
    public static let minSigned61: Int64 = -(Int64(1) << 60)
    public static let maxSigned61: Int64 = (Int64(1) << 60) - 1

    /// Validate that an Int64 fits Alien's signed 61-bit fixnum range before ADMQ encoding.
    @discardableResult
    public static func validate(_ value: Int64) throws -> Int64 {
        try AlienDBError.require(value >= minSigned61 && value <= maxSigned61, .integerOutOfRange(value))
        return value
    }
}

/// Typed error surface mapping every C AdmStatus code and Swift boundary validation failure.
public enum AlienDBError: Error, Equatable, Sendable, CustomStringConvertible {
    case badArg
    case badRecord
    case notFound
    case exists
    case locked
    case corrupt
    case persistFailed
    case durabilityUnavailable
    case durabilityDegraded
    case quotaFull
    case capacityExceeded
    case unsupportedPlatform
    case poisoned
    case unknownOutcome
    case durabilityLost(fromLsn: UInt64, toLsn: UInt64)
    case io
    case sealedProfileRequired
    case authFailed
    case wrongKey
    case busy
    case unmapFailed
    case indexUnavailable
    case integerOutOfRange(Int64)
    case invalidBridgeStoreId(String)
    case notOpen
    case alreadyOpen
    case requestTooLarge(Int)
    case responseTooLarge(Int)
    case invalidUtf8
    case nonFiniteDouble
    case nestingTooDeep
    case unknownStatus(Int32)

    /// Another profile is needed, or the sealed one and its key.
    public static var unsupportedProfile: AlienDBError { .sealedProfileRequired }

    /// Map a negative C AdmStatus code to a typed Swift error.
    public static func fromStatus(_ code: Int32) -> AlienDBError {
        switch code {
        case Int32(ADM_ERR_UNSUPPORTED_PROFILE):
            return .unsupportedProfile
        default:
            return knownStatuses[code] ?? .unknownStatus(code)
        }
    }

    /// Every other C AdmStatus code with a dedicated Swift case.
    private static let knownStatuses: [Int32: AlienDBError] = [
        Int32(ADM_ERR_BAD_ARG): .badArg,
        Int32(ADM_ERR_BAD_RECORD): .badRecord,
        Int32(ADM_ERR_NOT_FOUND): .notFound,
        Int32(ADM_ERR_EXISTS): .exists,
        Int32(ADM_ERR_LOCKED): .locked,
        Int32(ADM_ERR_CORRUPT): .corrupt,
        Int32(ADM_ERR_PERSIST_FAILED): .persistFailed,
        Int32(ADM_ERR_DURABILITY_UNAVAILABLE): .durabilityUnavailable,
        Int32(ADM_ERR_DURABILITY_DEGRADED): .durabilityDegraded,
        Int32(ADM_ERR_QUOTA_FULL): .quotaFull,
        Int32(ADM_ERR_CAPACITY_EXCEEDED): .capacityExceeded,
        Int32(ADM_ERR_UNSUPPORTED_PLATFORM): .unsupportedPlatform,
        Int32(ADM_ERR_POISONED): .poisoned,
        Int32(ADM_ERR_UNKNOWN_OUTCOME): .unknownOutcome,
        Int32(ADM_ERR_DURABILITY_LOST): .durabilityLost(fromLsn: 0, toLsn: 0),
        Int32(ADM_ERR_IO): .io,
        Int32(ADM_ERR_AUTH_FAILED): .authFailed,
        Int32(ADM_ERR_WRONG_KEY): .wrongKey,
        Int32(ADM_ERR_BUSY): .busy,
        Int32(ADM_ERR_UNMAP_FAILED): .unmapFailed,
    ]

    /// Throw a typed error whenever a C AdmStatus return code is non-zero.
    internal static func throwIfError(_ code: Int32) throws {
        try require(code == Int32(ADM_OK), fromStatus(code))
    }

    /// Throw `error`, built only on failure, unless `ok` holds.
    internal static func require(_ ok: Bool, _ error: @autoclosure () -> AlienDBError) throws {
        guard ok else { throw error() }
    }

    public var description: String {
        switch self {
        case .badArg: "AlienDBError.badArg: invalid argument"
        case .badRecord: "AlienDBError.badRecord: invalid adapter or protocol record"
        case .notFound: "AlienDBError.notFound: database or record not found"
        case .exists: "AlienDBError.exists: database already exists"
        case .locked: "AlienDBError.locked: database is locked by another handle or process"
        case .corrupt: "AlienDBError.corrupt: database storage corruption detected"
        case .persistFailed: "AlienDBError.persistFailed: storage persistence failed"
        case .durabilityUnavailable: "AlienDBError.durabilityUnavailable: required durability class unavailable"
        case .durabilityDegraded: "AlienDBError.durabilityDegraded: opened read-only due to degraded durability"
        case .quotaFull: "AlienDBError.quotaFull: storage quota or disk space exhausted"
        case .capacityExceeded: "AlienDBError.capacityExceeded: memory or slot capacity budget exceeded"
        case .unsupportedPlatform: "AlienDBError.unsupportedPlatform: required platform storage primitive unsupported"
        case .poisoned: "AlienDBError.poisoned: database handle is poisoned; close and reopen"
        case .unknownOutcome: "AlienDBError.unknownOutcome: engine trapped with unknown commit outcome"
        case let .durabilityLost(fromLsn, toLsn): "AlienDBError.durabilityLost: flush failed for LSN range \(fromLsn)...\(toLsn)"
        case .io: "AlienDBError.io: platform I/O error"
        case .sealedProfileRequired: "AlienDBError.sealedProfileRequired: another profile, or a sealed one and its key, is required"
        case .authFailed: "AlienDBError.authFailed: ADME v1 AEAD authentication failed"
        case .wrongKey: "AlienDBError.wrongKey: invalid or wrong ADME v1 encryption key"
        case .busy: "AlienDBError.busy: operation busy or checkpoint cancelled"
        case .unmapFailed: "AlienDBError.unmapFailed: memory-mapped segment unmap failed"
        case .indexUnavailable: "AlienDBError.indexUnavailable: requested search or vector index is unavailable"
        case let .integerOutOfRange(val): "AlienDBError.integerOutOfRange: \(val) outside signed 61-bit range"
        case let .invalidBridgeStoreId(id): "AlienDBError.invalidBridgeStoreId: '\(id)' violates touch.bridge.db.v1 64-byte ASCII rules"
        case .notOpen: "AlienDBError.notOpen: no database handle is currently open"
        case .alreadyOpen: "AlienDBError.alreadyOpen: database handle is already open"
        case let .requestTooLarge(size): "AlienDBError.requestTooLarge: \(size) bytes exceeds 16 MiB ADMQ limit"
        case let .responseTooLarge(size): "AlienDBError.responseTooLarge: \(size) bytes exceeds 4 MiB ADMR limit"
        case .invalidUtf8: "AlienDBError.invalidUtf8: string is not valid UTF-8"
        case .nonFiniteDouble: "AlienDBError.nonFiniteDouble: ADMQ requires finite IEEE-754 f64 values"
        case .nestingTooDeep: "AlienDBError.nestingTooDeep: ADMQ value nesting exceeds maximum depth 8"
        case let .unknownStatus(code): "AlienDBError.unknownStatus(\(code))"
        }
    }
}
