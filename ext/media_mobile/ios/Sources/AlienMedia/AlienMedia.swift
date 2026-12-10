import Foundation
import AlienMediaCore

/// Frozen error codes matching C11 `AmmError` (0..9).
public enum AlienMediaError: Error, Equatable {
    case invalidArg(String)
    case unsupportedFormat(String)
    case limitExceeded(String)
    case corruptInput(String)
    case outOfMemory(String)
    case encodeFailed(String)
    case profileDisabled(String)
    case trapped(String)
    case shutdown(String)
    case unknown(Int32, String)

    static func from(code: AmmError) -> AlienMediaError {
        let msg = amm_last_error().map { String(cString: $0) } ?? ""
        switch code {
        case AMM_ERR_INVALID_ARG: return .invalidArg(msg)
        case AMM_ERR_UNSUPPORTED_FORMAT: return .unsupportedFormat(msg)
        case AMM_ERR_LIMIT_EXCEEDED: return .limitExceeded(msg)
        case AMM_ERR_CORRUPT_INPUT: return .corruptInput(msg)
        case AMM_ERR_OOM: return .outOfMemory(msg)
        case AMM_ERR_ENCODE_FAILED: return .encodeFailed(msg)
        case AMM_ERR_PROFILE_DISABLED: return .profileDisabled(msg)
        case AMM_ERR_TRAPPED: return .trapped(msg)
        case AMM_ERR_SHUTDOWN: return .shutdown(msg)
        default: return .unknown(code, msg)
        }
    }
}

public enum AlienPixelFormat: UInt32 {
    case gray8 = 1
    case rgb8 = 2
    case rgba8 = 3
}

public enum AlienContainerFormat: UInt32 {
    case png = 1
    case webpLossless = 2
    case webpVP8 = 3
    case jpeg = 4
}

public struct AlienDecodedImage {
    public let pixels: Data
    public let width: Int
    public let height: Int
    public let channels: Int
    public let pixelFormat: AlienPixelFormat
    public let orientation: Int
    public let orientationApplied: Bool
}

public enum AlienMedia {
    public static var abiVersion: UInt32 {
        amm_abi_version()
    }

    public static func defaultLimits() -> AmmLimits {
        amm_limits_default()
    }

    public static func exifOrientation(_ data: Data) throws -> Int {
        guard !data.isEmpty else {
            throw AlienMediaError.invalidArg("amm: input data must be non-empty")
        }
        var ori: UInt8 = 1
        let rc: AmmError = data.withUnsafeBytes { raw in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else {
                return AMM_ERR_INVALID_ARG
            }
            return amm_exif_orientation(base, raw.count, &ori)
        }
        if rc != AMM_OK {
            throw AlienMediaError.from(code: rc)
        }
        return Int(ori)
    }

    public static func decode(_ data: Data, limits: AmmLimits? = nil) throws -> AlienDecodedImage {
        guard !data.isEmpty else {
            throw AlienMediaError.invalidArg("amm: input data must be non-empty")
        }
        var img = AmmImage()
        amm_image_init(&img)
        defer { amm_image_free(&img) }

        var lim = limits ?? amm_limits_default()
        let rc: AmmError = data.withUnsafeBytes { raw in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else {
                return AMM_ERR_INVALID_ARG
            }
            return withUnsafePointer(to: &lim) { limPtr in
                amm_decode(base, raw.count, limPtr, &img)
            }
        }
        if rc != AMM_OK {
            throw AlienMediaError.from(code: rc)
        }
        guard let ptr = img.data, let pfmt = AlienPixelFormat(rawValue: img.pixel_format) else {
            throw AlienMediaError.corruptInput("invalid decoded image metadata")
        }
        let pixels = Data(bytes: ptr, count: img.len)
        return AlienDecodedImage(
            pixels: pixels,
            width: Int(img.width),
            height: Int(img.height),
            channels: Int(img.channels),
            pixelFormat: pfmt,
            orientation: Int(img.orientation),
            orientationApplied: img.orientation_applied != 0
        )
    }

    public static func encode(
        pixels: Data,
        width: Int,
        height: Int,
        pixelFormat: AlienPixelFormat,
        format: AlienContainerFormat,
        quality: UInt8 = 75,
        limits: AmmLimits? = nil
    ) throws -> Data {
        guard !pixels.isEmpty else {
            throw AlienMediaError.invalidArg("amm: pixels must be non-empty")
        }
        guard let w32 = UInt32(exactly: width), w32 > 0,
              let h32 = UInt32(exactly: height), h32 > 0 else {
            throw AlienMediaError.invalidArg("amm: width and height must be in 1..UINT32_MAX")
        }
        var outPtr: UnsafeMutablePointer<UInt8>? = nil
        var outLen: Int = 0
        defer {
            if let p = outPtr { amm_buffer_free(p) }
        }
        var lim = limits ?? amm_limits_default()
        let rc: AmmError = pixels.withUnsafeBytes { raw in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else {
                return AMM_ERR_INVALID_ARG
            }
            return withUnsafePointer(to: &lim) { limPtr in
                amm_encode(
                    base, raw.count,
                    w32, h32,
                    pixelFormat.rawValue, format.rawValue,
                    quality, limPtr, &outPtr, &outLen
                )
            }
        }
        if rc != AMM_OK {
            throw AlienMediaError.from(code: rc)
        }
        guard let p = outPtr else {
            throw AlienMediaError.encodeFailed("null output buffer")
        }
        return Data(bytes: p, count: outLen)
    }

    public static func shutdown() throws {
        let rc = amm_shutdown()
        if rc != AMM_OK {
            throw AlienMediaError.from(code: rc)
        }
    }
}
