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
            return knownStatuses[AdmStatus(rawValue: code)] ?? .unknownStatus(code)
        }
    }

    /// Every other C AdmStatus code with a dedicated Swift case.
    private static let knownStatuses: [AdmStatus: AlienDBError] = [
        ADM_ERR_BAD_ARG: .badArg,
        ADM_ERR_BAD_RECORD: .badRecord,
        ADM_ERR_NOT_FOUND: .notFound,
        ADM_ERR_EXISTS: .exists,
        ADM_ERR_LOCKED: .locked,
        ADM_ERR_CORRUPT: .corrupt,
        ADM_ERR_PERSIST_FAILED: .persistFailed,
        ADM_ERR_DURABILITY_UNAVAILABLE: .durabilityUnavailable,
        ADM_ERR_DURABILITY_DEGRADED: .durabilityDegraded,
        ADM_ERR_QUOTA_FULL: .quotaFull,
        ADM_ERR_CAPACITY_EXCEEDED: .capacityExceeded,
        ADM_ERR_UNSUPPORTED_PLATFORM: .unsupportedPlatform,
        ADM_ERR_POISONED: .poisoned,
        ADM_ERR_UNKNOWN_OUTCOME: .unknownOutcome,
        ADM_ERR_DURABILITY_LOST: .durabilityLost(fromLsn: 0, toLsn: 0),
        ADM_ERR_IO: .io,
        ADM_ERR_AUTH_FAILED: .authFailed,
        ADM_ERR_WRONG_KEY: .wrongKey,
        ADM_ERR_BUSY: .busy,
        ADM_ERR_UNMAP_FAILED: .unmapFailed,
    ]

    /// Throw a typed error whenever a C AdmStatus return code is non-zero.
    internal static func throwIfError(_ code: Int32) throws {
        try require(code == Int32(ADM_OK), fromStatus(code))
    }

    /// Throw `error`, built only on failure, unless `ok` holds.
    internal static func require(_ ok: Bool, _ error: @autoclosure () -> AlienDBError) throws {
        guard ok else { throw error() }
    }

    public var description: String { "AlienDBError." + summary }

    /// The case name and what it means.
    private var summary: String {
        switch self {
        case .badArg: "badArg: invalid argument"
        case .badRecord: "badRecord: invalid adapter or protocol record"
        case .notFound: "notFound: database or record not found"
        case .exists: "exists: database already exists"
        case .locked: "locked: database is locked by another handle or process"
        case .corrupt: "corrupt: database storage corruption detected"
        case .persistFailed: "persistFailed: storage persistence failed"
        case .durabilityUnavailable: "durabilityUnavailable: required durability class unavailable"
        case .durabilityDegraded: "durabilityDegraded: opened read-only due to degraded durability"
        case .quotaFull: "quotaFull: storage quota or disk space exhausted"
        case .capacityExceeded: "capacityExceeded: memory or slot capacity budget exceeded"
        case .unsupportedPlatform: "unsupportedPlatform: required platform storage primitive unsupported"
        case .poisoned: "poisoned: database handle is poisoned; close and reopen"
        case .unknownOutcome: "unknownOutcome: engine trapped with unknown commit outcome"
        case let .durabilityLost(fromLsn, toLsn): "durabilityLost: flush failed for LSN range \(fromLsn)...\(toLsn)"
        case .io: "io: platform I/O error"
        case .sealedProfileRequired: "sealedProfileRequired: another profile, or a sealed one and its key, is required"
        case .authFailed: "authFailed: ADME v1 AEAD authentication failed"
        case .wrongKey: "wrongKey: invalid or wrong ADME v1 encryption key"
        case .busy: "busy: operation busy or checkpoint cancelled"
        case .unmapFailed: "unmapFailed: memory-mapped segment unmap failed"
        case .indexUnavailable: "indexUnavailable: requested search or vector index is unavailable"
        case let .integerOutOfRange(val): "integerOutOfRange: \(val) outside signed 61-bit range"
        case let .invalidBridgeStoreId(id): "invalidBridgeStoreId: '\(id)' violates touch.bridge.db.v1 64-byte ASCII rules"
        case .notOpen: "notOpen: no database handle is currently open"
        case .alreadyOpen: "alreadyOpen: database handle is already open"
        case let .requestTooLarge(size): "requestTooLarge: \(size) bytes exceeds 16 MiB ADMQ limit"
        case let .responseTooLarge(size): "responseTooLarge: \(size) bytes exceeds 4 MiB ADMR limit"
        case .invalidUtf8: "invalidUtf8: string is not valid UTF-8"
        case .nonFiniteDouble: "nonFiniteDouble: ADMQ requires finite IEEE-754 f64 values"
        case .nestingTooDeep: "nestingTooDeep: ADMQ value nesting exceeds maximum depth 8"
        case let .unknownStatus(code): "unknownStatus(\(code))"
        }
    }
}
