import Foundation
import AlienMediaCore

/// Frozen error codes matching C11 `AmmError` (0..9).
public enum AlienMediaError: Error, Equatable, Sendable {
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

public enum AlienPixelFormat: UInt32, Equatable, Sendable {
    case gray8 = 1
    case rgb8 = 2
    case rgba8 = 3
}

public enum AlienContainerFormat: UInt32, Equatable, Sendable {
    case png = 1
    case webpLossless = 2
    case webpVP8 = 3
    case jpeg = 4
    case gif = 5
    case bmp = 6
    case webpAnimated = 7
}

public struct AlienDecodedImage: Equatable, Sendable {
    public let pixels: Data
    public let width: Int
    public let height: Int
    public let channels: Int
    public let pixelFormat: AlienPixelFormat
    public let orientation: Int
    public let orientationApplied: Bool
}

public struct AlienMediaProbe: Equatable, Sendable {
    public let format: AlienContainerFormat
    public let width: Int
    public let height: Int
    public let channels: Int
    public let bitDepth: Int
    public let interlaced: Bool
    public let progressive: Bool
    public let orientation: Int
}

public struct AlienMediaMeta: Equatable, Sendable {
    public let icc: Data?
    public let exif: Data?
    public let xmp: Data?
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
        var outPtr: UnsafeMutablePointer<UInt8>? = nil
        var outLen: Int = 0
        defer {
            if let p = outPtr { amm_buffer_free(p) }
        }
        var lim = limits ?? amm_limits_default()
        let w32 = UInt32(exactly: width)
        let h32 = UInt32(exactly: height)
        let rc: AmmError
        if pixels.isEmpty || w32 == nil || w32 == 0 || h32 == nil || h32 == 0 {
            var dummy: UInt8 = 0
            rc = withUnsafePointer(to: &dummy) { ptr in
                withUnsafePointer(to: &lim) { limPtr in
                    amm_encode(
                        ptr, 0,
                        0, 0,
                        pixelFormat.rawValue, format.rawValue,
                        quality, limPtr, &outPtr, &outLen
                    )
                }
            }
        } else {
            rc = pixels.withUnsafeBytes { raw in
                guard let base = raw.bindMemory(to: UInt8.self).baseAddress else {
                    return AMM_ERR_INVALID_ARG
                }
                return withUnsafePointer(to: &lim) { limPtr in
                    amm_encode(
                        base, raw.count,
                        w32!, h32!,
                        pixelFormat.rawValue, format.rawValue,
                        quality, limPtr, &outPtr, &outLen
                    )
                }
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

    /// Probes container headers without decoding full pixel buffers (AMM_PROFILE=1).
    public static func probe(_ data: Data) throws -> AlienMediaProbe {
        var pr = AmmProbe()
        amm_probe_init(&pr)

        let rc: AmmError
        if data.isEmpty {
            var dummy: UInt8 = 0
            rc = withUnsafePointer(to: &dummy) { ptr in
                amm_probe(ptr, 0, &pr)
            }
        } else {
            rc = data.withUnsafeBytes { raw in
                guard let base = raw.bindMemory(to: UInt8.self).baseAddress else {
                    return AMM_ERR_INVALID_ARG
                }
                return amm_probe(base, raw.count, &pr)
            }
        }
        if rc != AMM_OK {
            throw AlienMediaError.from(code: rc)
        }
        guard let fmt = AlienContainerFormat(rawValue: pr.format) else {
            throw AlienMediaError.unsupportedFormat("unknown container format \(pr.format)")
        }
        return AlienMediaProbe(
            format: fmt,
            width: Int(pr.width),
            height: Int(pr.height),
            channels: Int(pr.channels),
            bitDepth: Int(pr.bit_depth),
            interlaced: pr.interlaced != 0,
            progressive: pr.progressive != 0,
            orientation: Int(pr.orientation)
        )
    }

    /// Decodes a stored-orientation region-of-interest [x..x+width) x [y..y+height) (AMM_PROFILE=1).
    public static func decodeRegion(
        _ data: Data,
        x: Int,
        y: Int,
        width: Int,
        height: Int,
        limits: AmmLimits? = nil
    ) throws -> AlienDecodedImage {
        var img = AmmImage()
        amm_image_init(&img)
        defer { amm_image_free(&img) }

        var lim = limits ?? amm_limits_default()
        let rx = UInt32(exactly: x)
        let ry = UInt32(exactly: y)
        let rw = UInt32(exactly: width)
        let rh = UInt32(exactly: height)
        let rc: AmmError
        if data.isEmpty || rx == nil || ry == nil || rw == nil || rw == 0 || rh == nil || rh == 0 {
            var dummy: UInt8 = 0
            rc = withUnsafePointer(to: &dummy) { ptr in
                withUnsafePointer(to: &lim) { limPtr in
                    amm_decode_region(ptr, 0, 0, 0, 0, 0, limPtr, &img)
                }
            }
        } else {
            rc = data.withUnsafeBytes { raw in
                guard let base = raw.bindMemory(to: UInt8.self).baseAddress else {
                    return AMM_ERR_INVALID_ARG
                }
                return withUnsafePointer(to: &lim) { limPtr in
                    amm_decode_region(base, raw.count, rx!, ry!, rw!, rh!, limPtr, &img)
                }
            }
        }
        if rc != AMM_OK {
            throw AlienMediaError.from(code: rc)
        }
        guard let ptr = img.data, let pfmt = AlienPixelFormat(rawValue: img.pixel_format) else {
            throw AlienMediaError.corruptInput("invalid decoded region metadata")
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

    /// Extracts raw ICC, normalized TIFF EXIF, and NUL-free UTF-8 XMP metadata (AMM_PROFILE=1).
    public static func extractMeta(_ data: Data) throws -> AlienMediaMeta {
        var meta = AmmMeta()
        amm_meta_init(&meta)
        defer { amm_meta_free(&meta) }

        let rc: AmmError
        if data.isEmpty {
            var dummy: UInt8 = 0
            rc = withUnsafePointer(to: &dummy) { ptr in
                amm_extract_meta(ptr, 0, &meta)
            }
        } else {
            rc = data.withUnsafeBytes { raw in
                guard let base = raw.bindMemory(to: UInt8.self).baseAddress else {
                    return AMM_ERR_INVALID_ARG
                }
                return amm_extract_meta(base, raw.count, &meta)
            }
        }
        if rc != AMM_OK {
            throw AlienMediaError.from(code: rc)
        }
        let icc: Data? = (meta.icc_data != nil && meta.icc_len > 0)
            ? Data(bytes: meta.icc_data!, count: meta.icc_len)
            : nil
        let exif: Data? = (meta.exif_data != nil && meta.exif_len > 0)
            ? Data(bytes: meta.exif_data!, count: meta.exif_len)
            : nil
        let xmp: Data? = (meta.xmp_data != nil && meta.xmp_len > 0)
            ? Data(bytes: meta.xmp_data!, count: meta.xmp_len)
            : nil
        return AlienMediaMeta(icc: icc, exif: exif, xmp: xmp)
    }

    /// Decodes an aspect-preserving, no-upscale thumbnail fitting within (maxWidth, maxHeight) (AMM_PROFILE=1).
    public static func decodeThumbnail(
        _ data: Data,
        maxWidth: Int,
        maxHeight: Int,
        limits: AmmLimits? = nil
    ) throws -> AlienDecodedImage {
        var img = AmmImage()
        amm_image_init(&img)
        defer { amm_image_free(&img) }

        var lim = limits ?? amm_limits_default()
        let mw = UInt32(exactly: maxWidth)
        let mh = UInt32(exactly: maxHeight)
        let rc: AmmError
        if data.isEmpty || mw == nil || mw == 0 || mh == nil || mh == 0 {
            var dummy: UInt8 = 0
            rc = withUnsafePointer(to: &dummy) { ptr in
                withUnsafePointer(to: &lim) { limPtr in
                    amm_decode_thumbnail(ptr, 0, 0, 0, limPtr, &img)
                }
            }
        } else {
            rc = data.withUnsafeBytes { raw in
                guard let base = raw.bindMemory(to: UInt8.self).baseAddress else {
                    return AMM_ERR_INVALID_ARG
                }
                return withUnsafePointer(to: &lim) { limPtr in
                    amm_decode_thumbnail(base, raw.count, mw!, mh!, limPtr, &img)
                }
            }
        }
        if rc != AMM_OK {
            throw AlienMediaError.from(code: rc)
        }
        guard let ptr = img.data, let pfmt = AlienPixelFormat(rawValue: img.pixel_format) else {
            throw AlienMediaError.corruptInput("invalid decoded thumbnail metadata")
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

    public static func shutdown() throws {
        let rc = amm_shutdown()
        if rc != AMM_OK {
            throw AlienMediaError.from(code: rc)
        }
    }
}
