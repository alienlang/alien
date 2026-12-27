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

    internal init(rawCode: Int32) {
        switch rawCode {
        case Int32(ADM_DUR_CLASS_POWER):
            self = .powerSafe
        case Int32(ADM_DUR_CLASS_TERM):
            self = .terminationSafe
        default:
            self = .none
        }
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
        guard value >= minSigned61 && value <= maxSigned61 else {
            throw AlienDBError.integerOutOfRange(value)
        }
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
        case Int32(ADM_ERR_BAD_ARG):
            return .badArg
        case Int32(ADM_ERR_BAD_RECORD):
            return .badRecord
        case Int32(ADM_ERR_NOT_FOUND):
            return .notFound
        case Int32(ADM_ERR_EXISTS):
            return .exists
        case Int32(ADM_ERR_LOCKED):
            return .locked
        case Int32(ADM_ERR_CORRUPT):
            return .corrupt
        case Int32(ADM_ERR_PERSIST_FAILED):
            return .persistFailed
        case Int32(ADM_ERR_DURABILITY_UNAVAILABLE):
            return .durabilityUnavailable
        case Int32(ADM_ERR_DURABILITY_DEGRADED):
            return .durabilityDegraded
        case Int32(ADM_ERR_QUOTA_FULL):
            return .quotaFull
        case Int32(ADM_ERR_CAPACITY_EXCEEDED):
            return .capacityExceeded
        case Int32(ADM_ERR_UNSUPPORTED_PLATFORM):
            return .unsupportedPlatform
        case Int32(ADM_ERR_POISONED):
            return .poisoned
        case Int32(ADM_ERR_UNKNOWN_OUTCOME):
            return .unknownOutcome
        case Int32(ADM_ERR_DURABILITY_LOST):
            return .durabilityLost(fromLsn: 0, toLsn: 0)
        case Int32(ADM_ERR_IO):
            return .io
        case Int32(ADM_ERR_UNSUPPORTED_PROFILE):
            return .unsupportedProfile
        case Int32(ADM_ERR_AUTH_FAILED):
            return .authFailed
        case Int32(ADM_ERR_WRONG_KEY):
            return .wrongKey
        case Int32(ADM_ERR_BUSY):
            return .busy
        case Int32(ADM_ERR_UNMAP_FAILED):
            return .unmapFailed
        default:
            return .unknownStatus(code)
        }
    }

    /// Throw a typed error whenever a C AdmStatus return code is non-zero.
    internal static func throwIfError(_ code: Int32) throws {
        guard code == Int32(ADM_OK) else {
            throw AlienDBError.fromStatus(code)
        }
    }

    public var description: String {
        switch self {
        case .badArg:
            return "AlienDBError.badArg: invalid argument"
        case .badRecord:
            return "AlienDBError.badRecord: invalid adapter or protocol record"
        case .notFound:
            return "AlienDBError.notFound: database or record not found"
        case .exists:
            return "AlienDBError.exists: database already exists"
        case .locked:
            return "AlienDBError.locked: database is locked by another handle or process"
        case .corrupt:
            return "AlienDBError.corrupt: database storage corruption detected"
        case .persistFailed:
            return "AlienDBError.persistFailed: storage persistence failed"
        case .durabilityUnavailable:
            return "AlienDBError.durabilityUnavailable: required durability class unavailable"
        case .durabilityDegraded:
            return "AlienDBError.durabilityDegraded: opened read-only due to degraded durability"
        case .quotaFull:
            return "AlienDBError.quotaFull: storage quota or disk space exhausted"
        case .capacityExceeded:
            return "AlienDBError.capacityExceeded: memory or slot capacity budget exceeded"
        case .unsupportedPlatform:
            return "AlienDBError.unsupportedPlatform: required platform storage primitive unsupported"
        case .poisoned:
            return "AlienDBError.poisoned: database handle is poisoned; close and reopen"
        case .unknownOutcome:
            return "AlienDBError.unknownOutcome: engine trapped with unknown commit outcome"
        case let .durabilityLost(fromLsn, toLsn):
            return "AlienDBError.durabilityLost: flush failed for LSN range \(fromLsn)...\(toLsn)"
        case .io:
            return "AlienDBError.io: platform I/O error"
        case .sealedProfileRequired:
            return "AlienDBError.sealedProfileRequired: another profile, or a sealed one and its key, is required"
        case .authFailed:
            return "AlienDBError.authFailed: ADME v1 AEAD authentication failed"
        case .wrongKey:
            return "AlienDBError.wrongKey: invalid or wrong ADME v1 encryption key"
        case .busy:
            return "AlienDBError.busy: operation busy or checkpoint cancelled"
        case .unmapFailed:
            return "AlienDBError.unmapFailed: memory-mapped segment unmap failed"
        case .indexUnavailable:
            return "AlienDBError.indexUnavailable: requested search or vector index is unavailable"
        case let .integerOutOfRange(val):
            return "AlienDBError.integerOutOfRange: \(val) outside signed 61-bit range"
        case let .invalidBridgeStoreId(id):
            return "AlienDBError.invalidBridgeStoreId: '\(id)' violates touch.bridge.db.v1 64-byte ASCII rules"
        case .notOpen:
            return "AlienDBError.notOpen: no database handle is currently open"
        case .alreadyOpen:
            return "AlienDBError.alreadyOpen: database handle is already open"
        case let .requestTooLarge(size):
            return "AlienDBError.requestTooLarge: \(size) bytes exceeds 16 MiB ADMQ limit"
        case let .responseTooLarge(size):
            return "AlienDBError.responseTooLarge: \(size) bytes exceeds 4 MiB ADMR limit"
        case .invalidUtf8:
            return "AlienDBError.invalidUtf8: string is not valid UTF-8"
        case .nonFiniteDouble:
            return "AlienDBError.nonFiniteDouble: ADMQ requires finite IEEE-754 f64 values"
        case .nestingTooDeep:
            return "AlienDBError.nestingTooDeep: ADMQ value nesting exceeds maximum depth 8"
        case let .unknownStatus(code):
            return "AlienDBError.unknownStatus(\(code))"
        }
    }
}
