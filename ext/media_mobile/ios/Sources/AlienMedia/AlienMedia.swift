import Foundation
import AlienMediaCore

/// Frozen error codes matching C11 `AmmError` (0..9).
public enum AlienMediaError: Error, Equatable, Sendable {
    case invalidArg(String), unsupportedFormat(String), limitExceeded(String), corruptInput(String)
    case outOfMemory(String), encodeFailed(String), profileDisabled(String), trapped(String)
    case shutdown(String), unknown(Int32, String)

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

public enum AlienPixelFormat: UInt32, Equatable, Sendable { case gray8 = 1, rgb8 = 2, rgba8 = 3 }

public enum AlienContainerFormat: UInt32, Equatable, Sendable {
    case png = 1, webpLossless = 2, webpVP8 = 3, jpeg = 4, gif = 5, bmp = 6, webpAnimated = 7
}

public struct AlienDecodedImage: Equatable, Sendable {
    public let pixels: Data
    public let width: Int, height: Int, channels: Int
    public let pixelFormat: AlienPixelFormat
    public let orientation: Int
    public let orientationApplied: Bool
}

public enum AlienThumbnailSource: UInt8, Equatable, Sendable { case mainImage, embeddedPreview }

public struct AlienThumbnail: Equatable, Sendable {
    public let image: AlienDecodedImage
    public let source: AlienThumbnailSource
}

public struct AlienMediaProbe: Equatable, Sendable {
    public let format: AlienContainerFormat
    public let width: Int, height: Int, channels: Int, bitDepth: Int
    public let interlaced: Bool, progressive: Bool
    public let orientation: Int
}

public struct AlienMediaMeta: Equatable, Sendable {
    public let icc: Data?
    public let exif: Data?
    public let xmp: Data?

    public init(icc: Data?, exif: Data?, xmp: Data?) {
        self.icc = icc
        self.exif = exif
        self.xmp = xmp
    }

    public var hasIcc: Bool { !(icc?.isEmpty ?? true) }
    public var hasExif: Bool { !(exif?.isEmpty ?? true) }
    public var hasXmp: Bool { !(xmp?.isEmpty ?? true) }
    public var totalBytes: Int { (icc?.count ?? 0) + (exif?.count ?? 0) + (xmp?.count ?? 0) }
    public var xmpString: String? { xmp.flatMap { $0.isEmpty ? nil : String(data: $0, encoding: .utf8) } }

    /// Parses EXIF IFD0 orientation (`1..8`) via Typed Alien-S (`amm_exif_tiff_orientation`), defaulting to `1`.
    public var exifOrientation: Int32 {
        guard let exif = exif, !exif.isEmpty else { return 1 }
        return Int32(exif.withUnsafeBytes { raw in
            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return UInt8(1) }
            return amm_exif_tiff_orientation(base, raw.count)
        })
    }
}

public enum AlienMedia {
    public static var abiVersion: UInt32 { amm_abi_version() }
    public static func defaultLimits() -> AmmLimits { amm_limits_default() }

    private static func requireOK(_ rc: AmmError) throws {
        if rc != AMM_OK { throw AlienMediaError.from(code: rc) }
    }

    private static func withBytes(
        _ data: Data, forceEmpty: Bool = false, _ body: (UnsafePointer<UInt8>, Int) -> AmmError
    ) throws {
        var dummy: UInt8 = 0
        if forceEmpty || data.isEmpty {
            try requireOK(body(&dummy, 0))
        } else {
            try data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
                try requireOK(bytes.bindMemory(to: UInt8.self).baseAddress.map { body($0, bytes.count) } ?? AMM_ERR_INVALID_ARG)
            }
        }
    }

    private static func withLimits(_ limits: AmmLimits?, _ body: (UnsafePointer<AmmLimits>) -> AmmError) -> AmmError {
        var lim = limits ?? defaultLimits()
        return body(&lim)
    }

    private static func runImageOp(
        _ data: Data, forceEmpty: Bool = false, limits: AmmLimits?, kind: String,
        _ call: (UnsafePointer<UInt8>, Int, UnsafePointer<AmmLimits>, UnsafeMutablePointer<AmmImage>) -> AmmError
    ) throws -> AlienThumbnail {
        var img = AmmImage()
        amm_image_init(&img)
        defer { amm_image_free(&img) }
        try withBytes(data, forceEmpty: forceEmpty) { ptr, len in
            withLimits(limits) { call(ptr, len, $0, &img) }
        }
        guard let ptr = img.data, let pfmt = AlienPixelFormat(rawValue: img.pixel_format) else {
            throw AlienMediaError.corruptInput("invalid decoded \(kind) metadata")
        }
        let image = AlienDecodedImage(
            pixels: Data(bytes: ptr, count: img.len), width: Int(img.width), height: Int(img.height),
            channels: Int(img.channels), pixelFormat: pfmt, orientation: Int(img.orientation),
            orientationApplied: img.orientation_applied != 0
        )
        return AlienThumbnail(image: image, source: img.thumbnail_source == 1 ? .embeddedPreview : .mainImage)
    }

    public static func exifOrientation(_ data: Data) throws -> Int {
        guard !data.isEmpty else { throw AlienMediaError.invalidArg("amm: input data must be non-empty") }
        var ori: UInt8 = 1
        try withBytes(data) { amm_exif_orientation($0, $1, &ori) }
        return Int(ori)
    }

    public static func decode(_ data: Data, limits: AmmLimits? = nil) throws -> AlienDecodedImage {
        guard !data.isEmpty else { throw AlienMediaError.invalidArg("amm: input data must be non-empty") }
        return try runImageOp(data, limits: limits, kind: "image", amm_decode).image
    }

    public static func encode(
        pixels: Data, width: Int, height: Int, pixelFormat: AlienPixelFormat,
        format: AlienContainerFormat, quality: UInt8 = 75, limits: AmmLimits? = nil
    ) throws -> Data {
        var outPtr: UnsafeMutablePointer<UInt8>? = nil
        var outLen = 0
        defer { if let p = outPtr { amm_buffer_free(p) } }
        let w = UInt32(exactly: width) ?? 0, h = UInt32(exactly: height) ?? 0
        let bad = pixels.isEmpty || w == 0 || h == 0
        try withBytes(pixels, forceEmpty: bad) { ptr, len in
            withLimits(limits) {
                amm_encode(ptr, len, bad ? 0 : w, bad ? 0 : h,
                           pixelFormat.rawValue, format.rawValue, quality, $0, &outPtr, &outLen)
            }
        }
        guard let p = outPtr else { throw AlienMediaError.encodeFailed("null output buffer") }
        return Data(bytes: p, count: outLen)
    }

    /// Probes container headers without decoding full pixel buffers (AMM_PROFILE=1).
    public static func probe(_ data: Data) throws -> AlienMediaProbe {
        var pr = AmmProbe()
        amm_probe_init(&pr)
        try withBytes(data) { amm_probe($0, $1, &pr) }
        guard let fmt = AlienContainerFormat(rawValue: pr.format) else {
            throw AlienMediaError.unsupportedFormat("unknown container format \(pr.format)")
        }
        return AlienMediaProbe(
            format: fmt, width: Int(pr.width), height: Int(pr.height), channels: Int(pr.channels),
            bitDepth: Int(pr.bit_depth), interlaced: pr.interlaced != 0,
            progressive: pr.progressive != 0, orientation: Int(pr.orientation)
        )
    }

    /// Decodes a stored-orientation region-of-interest [x..x+width) x [y..y+height) (AMM_PROFILE=1).
    public static func decodeRegion(
        _ data: Data, x: Int, y: Int, width: Int, height: Int, limits: AmmLimits? = nil
    ) throws -> AlienDecodedImage {
        let rx = UInt32(exactly: x), ry = UInt32(exactly: y), rw = UInt32(exactly: width), rh = UInt32(exactly: height)
        let bad = data.isEmpty || rx == nil || ry == nil || rw == nil || rw == 0 || rh == nil || rh == 0
        return try runImageOp(data, forceEmpty: bad, limits: limits, kind: "region") {
            amm_decode_region($0, $1, bad ? 0 : rx!, bad ? 0 : ry!, bad ? 0 : rw!, bad ? 0 : rh!, $2, $3)
        }.image
    }

    /// Extracts raw ICC, normalized TIFF EXIF, and NUL-free UTF-8 XMP metadata (AMM_PROFILE=1).
    public static func extractMeta(_ data: Data) throws -> AlienMediaMeta {
        var meta = AmmMeta()
        amm_meta_init(&meta)
        defer { amm_meta_free(&meta) }
        try withBytes(data) { amm_extract_meta($0, $1, &meta) }
        func take(_ p: UnsafePointer<UInt8>?, _ n: Int) -> Data? {
            n > 0 ? p.map { Data(bytes: $0, count: n) } : nil
        }
        return AlienMediaMeta(icc: take(meta.icc_data, meta.icc_len), exif: take(meta.exif_data, meta.exif_len),
                              xmp: take(meta.xmp_data, meta.xmp_len))
    }

    /// Decodes an aspect-preserving, no-upscale thumbnail fitting within (maxWidth, maxHeight) (AMM_PROFILE=1).
    public static func decodeThumbnail(
        _ data: Data, maxWidth: Int, maxHeight: Int, limits: AmmLimits? = nil
    ) throws -> AlienDecodedImage {
        try decodeThumbnail(data, maxWidth: maxWidth, maxHeight: maxHeight,
                            preferEmbeddedPreview: false, limits: limits).image
    }

    /// The embedded preview can show different content from the main image.
    public static func decodeThumbnail(
        _ data: Data, maxWidth: Int, maxHeight: Int, preferEmbeddedPreview: Bool, limits: AmmLimits? = nil
    ) throws -> AlienThumbnail {
        let mw = UInt32(exactly: maxWidth) ?? 0, mh = UInt32(exactly: maxHeight) ?? 0
        let bad = data.isEmpty || mw == 0 || mh == 0
        return try runImageOp(data, forceEmpty: bad, limits: limits, kind: "thumbnail") {
            amm_decode_thumbnail_ex($0, $1, bad ? 0 : mw, bad ? 0 : mh, preferEmbeddedPreview ? 1 : 0, $2, $3)
        }
    }

    public static func shutdown() throws {
        try requireOK(amm_shutdown())
    }
}
