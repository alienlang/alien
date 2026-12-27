import XCTest
import AlienMediaCore
@testable import AlienMedia

final class AlienMediaTests: XCTestCase {
    private static let tinyPng = Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4z8DwHwAFAAH/iZk9HQAAAABJRU5ErkJggg==")!
    private static let minimalGif = Data([0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 4, 0, 3, 0, 0, 0, 0, 0x3b])
    private static let minimalBmp: Data = {
        var b = [UInt8](repeating: 0, count: 54)
        b[0] = 0x42; b[1] = 0x4d; b[2] = 54; b[10] = 54; b[14] = 40; b[18] = 2; b[22] = 2; b[26] = 1; b[28] = 24
        return Data(b)
    }()
    private static let minimalProgressiveJpeg = Data([
        0xff, 0xd8, 0xff, 0xc2, 0, 17, 8, 0, 6, 0, 10, 3, 1, 17, 0, 2, 17, 1, 3, 17, 1, 0xff, 0xd9
    ])
    private static let minimalAnimWebp = Data([
        0x52, 0x49, 0x46, 0x46, 22, 0, 0, 0, 0x57, 0x45, 0x42, 0x50,
        0x56, 0x50, 0x38, 0x58, 10, 0, 0, 0, 2, 0, 0, 0, 4, 0, 0, 3, 0, 0
    ])

    private static let expectedProfile: String = {
        if let env = ProcessInfo.processInfo.environment["AMM_TEST_PROFILE"]?.lowercased(),
           env == "decode" || env == "full" { return env }
        do {
            _ = try AlienMedia.encode(pixels: Data([0, 0, 0, 255]), width: 1, height: 1, pixelFormat: .rgba8, format: .png)
            return "full"
        } catch AlienMediaError.profileDisabled { return "decode" } catch { return "full" }
    }()
    private static var isDecodeOnlyProfile: Bool { expectedProfile == "decode" }

    private static func expectErr(_ ctx: String, _ match: @escaping (AlienMediaError) -> Bool, _ body: () throws -> Any) {
        XCTAssertThrowsError(try body()) { err in
            guard let ae = err as? AlienMediaError, match(ae) else {
                XCTFail("unexpected error for \(ctx): \(err)")
                return
            }
        }
    }

    private static func expectProfileOrInvalid(_ ctx: String, _ body: () throws -> Any) {
        if isDecodeOnlyProfile { expectProfileDisabled(ctx, body) }
        else { expectInvalidArg(ctx, body) }
    }

    private static func expectProfileDisabled(_ ctx: String, _ body: () throws -> Any) {
        expectErr(ctx, {
            if case .profileDisabled = $0 { return true }
            return false
        }, body)
    }

    private static func expectInvalidArg(_ ctx: String, nonEmpty: Bool = false, _ body: () throws -> Any) {
        expectErr(ctx, {
            if case .invalidArg(let m) = $0 { return !nonEmpty || !m.isEmpty }
            return false
        }, body)
    }

    private static func injectJpegMeta(_ jpg: Data, orientation: UInt8, preview: Data? = nil) -> Data {
        var tiff: [UInt8] = [0x49, 0x49, 42, 0, 8, 0, 0, 0, 1, 0, 0x12, 1, 3, 0, 1, 0, 0, 0, orientation, 0, 0, 0, 0, 0, 0, 0]
        if let preview {
            tiff[22] = 26
            tiff += [2, 0, 1, 2, 4, 0, 1, 0, 0, 0, 56, 0, 0, 0, 2, 2, 4, 0, 1, 0, 0, 0]
            tiff += [UInt8(truncatingIfNeeded: preview.count), UInt8(preview.count >> 8), 0, 0, 0, 0, 0, 0]
            tiff += preview
        }
        let segs: [(UInt8, [UInt8], [UInt8])] = [
            (0xe2, Array("ICC_PROFILE".utf8) + [0, 1, 1], [UInt8](repeating: 0x41, count: 16)),
            (0xe1, Array("http://ns.adobe.com/xap/1.0/".utf8) + [0], Array("<x:xmpmeta/>".utf8)),
            (0xe1, Array("Exif".utf8) + [0, 0], tiff),
        ]
        var out = Data([0xff, 0xd8])
        for (m, h, p) in segs {
            let n = 2 + h.count + p.count
            out.append(contentsOf: [0xff, m, UInt8((n >> 8) & 0xff), UInt8(n & 0xff)] + h + p)
        }
        out.append(jpg.dropFirst(2))
        return out
    }

    func testAbiAndDecodeTinyPng() throws {
        XCTAssertEqual(AlienMedia.abiVersion, 1)
        let lim = AlienMedia.defaultLimits()
        XCTAssertEqual(Int(lim.struct_size), MemoryLayout<AmmLimits>.size)
        XCTAssertEqual(lim.max_frames, 64)
        XCTAssertEqual(try AlienMedia.exifOrientation(Self.tinyPng), 1)
        let img = try AlienMedia.decode(Self.tinyPng)
        XCTAssertEqual(img.width, 1)
        XCTAssertEqual(img.height, 1)
        XCTAssertEqual(img.channels, 4)
        XCTAssertEqual(img.pixelFormat, .rgba8)
        XCTAssertEqual(img.pixels.count, 4)
        var badLim = AlienMedia.defaultLimits()
        badLim.struct_size = 0
        Self.expectInvalidArg("decode bad struct_size") { try AlienMedia.decode(Self.tinyPng, limits: badLim) }
        if !Self.isDecodeOnlyProfile {
            Self.expectInvalidArg("decodeRegion bad struct_size") {
                try AlienMedia.decodeRegion(Self.tinyPng, x: 0, y: 0, width: 1, height: 1, limits: badLim)
            }
        }
    }

    func testInvalidInputsThrowWithoutTrapping() {
        Self.expectInvalidArg("empty exif", nonEmpty: true) { try AlienMedia.exifOrientation(Data()) }
        Self.expectInvalidArg("empty decode", nonEmpty: true) { try AlienMedia.decode(Data()) }
        Self.expectProfileOrInvalid("empty probe") { try AlienMedia.probe(Data()) }
        Self.expectProfileOrInvalid("empty extractMeta") { try AlienMedia.extractMeta(Data()) }
        Self.expectProfileOrInvalid("empty decodeRegion") { try AlienMedia.decodeRegion(Data(), x: 0, y: 0, width: 1, height: 1) }
        for (rx, ry, rw, rh) in [(-1, 0, 1, 1), (0, -1, 1, 1), (0, 0, 0, 1), (0, 0, 1, 0)] {
            Self.expectProfileOrInvalid("region (\(rx),\(ry),\(rw),\(rh))") {
                try AlienMedia.decodeRegion(Self.tinyPng, x: rx, y: ry, width: rw, height: rh)
            }
        }
        let px = Data([0, 0, 0, 255])
        for badW in [-1, 0, Int(UInt32.max) + 1] {
            Self.expectProfileOrInvalid("encode width=\(badW)") {
                try AlienMedia.encode(pixels: px, width: badW, height: 1, pixelFormat: .rgba8, format: .png)
            }
        }
    }

    func testProbeContainers() throws {
        if Self.isDecodeOnlyProfile {
            Self.expectProfileDisabled("probe tinyPng") { try AlienMedia.probe(Self.tinyPng) }
            Self.expectProfileDisabled("probe empty") { try AlienMedia.probe(Data()) }
            return
        }
        let pngP = try AlienMedia.probe(Self.tinyPng)
        XCTAssertEqual(pngP.format, .png)
        XCTAssertEqual(pngP.width, 1)
        XCTAssertEqual(pngP.height, 1)
        XCTAssertEqual(pngP.channels, 4)
        XCTAssertEqual(pngP.bitDepth, 8)
        XCTAssertFalse(pngP.interlaced)
        XCTAssertFalse(pngP.progressive)
        XCTAssertEqual(pngP.orientation, 1)

        let gifP = try AlienMedia.probe(Self.minimalGif)
        XCTAssertEqual(gifP.format, .gif)
        XCTAssertEqual(gifP.width, 4)
        XCTAssertEqual(gifP.height, 3)

        let bmpP = try AlienMedia.probe(Self.minimalBmp)
        XCTAssertEqual(bmpP.format, .bmp)
        XCTAssertEqual(bmpP.width, 2)
        XCTAssertEqual(bmpP.height, 2)
        XCTAssertEqual(bmpP.channels, 3)

        let jpgP = try AlienMedia.probe(Self.minimalProgressiveJpeg)
        XCTAssertEqual(jpgP.format, .jpeg)
        XCTAssertEqual(jpgP.width, 10)
        XCTAssertEqual(jpgP.height, 6)
        XCTAssertTrue(jpgP.progressive)

        let animP = try AlienMedia.probe(Self.minimalAnimWebp)
        XCTAssertEqual(animP.format, .webpAnimated)
        XCTAssertEqual(animP.width, 5)
        XCTAssertEqual(animP.height, 4)
    }

    func testDecodeRegionMatchesFullDecodeAndRejectsOOB() throws {
        if Self.isDecodeOnlyProfile {
            Self.expectProfileDisabled("region tinyPng") { try AlienMedia.decodeRegion(Self.tinyPng, x: 0, y: 0, width: 1, height: 1) }
            Self.expectProfileDisabled("region empty") { try AlienMedia.decodeRegion(Data(), x: 0, y: 0, width: 1, height: 1) }
            return
        }
        let w = 8
        let h = 4
        var rgba = Data(count: w * h * 4)
        for y in 0..<h {
            for x in 0..<w {
                let off = (y * w + x) * 4
                rgba[off] = UInt8((x * 31) & 0xff)
                rgba[off + 1] = UInt8((y * 63) & 0xff)
                rgba[off + 2] = UInt8(((x + y) * 19) & 0xff)
                rgba[off + 3] = 255
            }
        }
        let encodedPng = try AlienMedia.encode(pixels: rgba, width: w, height: h, pixelFormat: .rgba8, format: .png)
        let full = try AlienMedia.decode(encodedPng)
        let reg = try AlienMedia.decodeRegion(encodedPng, x: 2, y: 1, width: 5, height: 3)
        XCTAssertEqual(reg.width, 5)
        XCTAssertEqual(reg.height, 3)
        XCTAssertEqual(reg.channels, 4)
        XCTAssertEqual(reg.pixelFormat, .rgba8)
        XCTAssertEqual(reg.orientation, 1)
        XCTAssertFalse(reg.orientationApplied)
        XCTAssertEqual(reg.pixels.count, 5 * 3 * 4)
        for ry in 0..<3 {
            for rx in 0..<5 {
                let srcOff = ((ry + 1) * w + (rx + 2)) * 4
                let dstOff = (ry * 5 + rx) * 4
                XCTAssertEqual(reg.pixels[dstOff..<(dstOff + 4)], full.pixels[srcOff..<(srcOff + 4)])
            }
        }
        Self.expectInvalidArg("OOB region") { try AlienMedia.decodeRegion(encodedPng, x: 8, y: 0, width: 1, height: 1) }
        var tight = AlienMedia.defaultLimits()
        tight.max_output_bytes = 59
        Self.expectErr("tight max_output_bytes", {
            if case .limitExceeded = $0 { return true }
            return false
        }) {
            try AlienMedia.decodeRegion(encodedPng, x: 2, y: 1, width: 5, height: 3, limits: tight)
        }
    }

    func testExtractMetaIccExifXmp() throws {
        if Self.isDecodeOnlyProfile {
            Self.expectProfileDisabled("meta tinyPng") { try AlienMedia.extractMeta(Self.tinyPng) }
            Self.expectProfileDisabled("meta empty") { try AlienMedia.extractMeta(Data()) }
            return
        }
        let plain = try AlienMedia.extractMeta(Self.tinyPng)
        XCTAssertNil(plain.icc)
        XCTAssertNil(plain.exif)
        XCTAssertNil(plain.xmp)
        XCTAssertFalse(plain.hasIcc)
        XCTAssertFalse(plain.hasExif)
        XCTAssertFalse(plain.hasXmp)
        XCTAssertEqual(plain.totalBytes, 0)
        XCTAssertNil(plain.xmpString)
        XCTAssertEqual(plain.exifOrientation, 1)

        let rgb = Data([10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 110, 120])
        let jpg = try AlienMedia.encode(pixels: rgb, width: 2, height: 2, pixelFormat: .rgb8, format: .jpeg, quality: 85)
        let meta = try AlienMedia.extractMeta(Self.injectJpegMeta(jpg, orientation: 6))
        XCTAssertEqual(meta.icc, Data(repeating: 0x41, count: 16))
        XCTAssertEqual(meta.exif?.count, 26)
        XCTAssertEqual(meta.exif?.prefix(3), Data([0x49, 0x49, 42]))
        XCTAssertEqual(meta.xmp, Data("<x:xmpmeta/>".utf8))
        XCTAssertTrue(meta.hasIcc)
        XCTAssertTrue(meta.hasExif)
        XCTAssertTrue(meta.hasXmp)
        XCTAssertEqual(meta.totalBytes, 16 + 26 + "<x:xmpmeta/>".utf8.count)
        XCTAssertEqual(meta.xmpString, "<x:xmpmeta/>")
        XCTAssertEqual(meta.exifOrientation, 6)
    }

    func testAlienMediaMetaTypedHelpers() {
        let empty = AlienMediaMeta(icc: nil, exif: nil, xmp: nil)
        XCTAssertFalse(empty.hasIcc)
        XCTAssertFalse(empty.hasExif)
        XCTAssertFalse(empty.hasXmp)
        XCTAssertEqual(empty.totalBytes, 0)
        XCTAssertNil(empty.xmpString)
        XCTAssertEqual(empty.exifOrientation, 1)

        let beExif = Data([0x4d, 0x4d, 0, 42, 0, 0, 0, 8, 0, 1, 1, 0x12, 0, 3, 0, 0, 0, 1, 0, 8, 0, 0, 0, 0, 0, 0])
        let pop = AlienMediaMeta(icc: Data([1, 2, 3]), exif: beExif, xmp: Data("<x:xmpmeta/>".utf8))
        XCTAssertTrue(pop.hasIcc)
        XCTAssertTrue(pop.hasExif)
        XCTAssertTrue(pop.hasXmp)
        XCTAssertEqual(pop.totalBytes, 3 + 26 + 12)
        XCTAssertEqual(pop.xmpString, "<x:xmpmeta/>")
        XCTAssertEqual(pop.exifOrientation, 8)

        let bad = AlienMediaMeta(icc: nil, exif: Data([0xff, 0xfe]), xmp: Data([0xff, 0xfe]))
        XCTAssertNil(bad.xmpString)
        XCTAssertEqual(bad.exifOrientation, 1)

        // P15 parity: entry index 70 (> 64, <= 256), truncated next-IFD, ifdOff < 8, and duplicate malformed 0x0112.
        var longExif: [UInt8] = [0x49, 0x49, 42, 0, 8, 0, 0, 0, 71, 0]
        for idx in 0..<70 {
            let tag = UInt16(0x0200 + idx)
            longExif.append(contentsOf: [UInt8(tag & 0xff), UInt8(tag >> 8), 3, 0, 1, 0, 0, 0, 0, 0, 0, 0])
        }
        longExif.append(contentsOf: [0x12, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0])
        XCTAssertEqual(AlienMediaMeta(icc: nil, exif: Data(longExif), xmp: nil).exifOrientation, 6)
        XCTAssertEqual(AlienMediaMeta(icc: nil, exif: Data(longExif.dropLast(4)), xmp: nil).exifOrientation, 1)
        let overlap = Data([0x49, 0x49, 42, 0, 2, 0, 0, 0, 1, 0, 0x12, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0])
        let dup = Data([0x49, 0x49, 42, 0, 8, 0, 0, 0, 2, 0, 0x12, 1, 4, 0, 1, 0, 0, 0, 6, 0, 0, 0, 0x12, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0])
        XCTAssertEqual(AlienMediaMeta(icc: nil, exif: overlap, xmp: nil).exifOrientation, 1)
        XCTAssertEqual(AlienMediaMeta(icc: nil, exif: dup, xmp: nil).exifOrientation, 1)
    }

    func testDecodeThumbnail() throws {
        if Self.isDecodeOnlyProfile {
            Self.expectProfileDisabled("thumbnail") { try AlienMedia.decodeThumbnail(Self.tinyPng, maxWidth: 16, maxHeight: 16) }
            return
        }
        let w = 16
        let h = 12
        var rgb = Data(count: w * h * 3)
        for y in 0..<h {
            for x in 0..<w {
                let off = (y * w + x) * 3
                rgb[off] = UInt8((x * 15) & 0xff)
                rgb[off + 1] = UInt8((y * 20) & 0xff)
                rgb[off + 2] = 128
            }
        }
        let jpg = try AlienMedia.encode(pixels: rgb, width: w, height: h, pixelFormat: .rgb8, format: .jpeg, quality: 90)
        let ori6 = Self.injectJpegMeta(jpg, orientation: 6, preview: jpg)

        var limA = AlienMedia.defaultLimits()
        limA.auto_orient = 1
        let thA = try AlienMedia.decodeThumbnail(ori6, maxWidth: 8, maxHeight: 8, limits: limA)
        XCTAssertEqual(thA.width, 6)
        XCTAssertEqual(thA.height, 8)
        XCTAssertEqual(thA.orientation, 6)
        XCTAssertTrue(thA.orientationApplied)

        let preview = try AlienMedia.decodeThumbnail(ori6, maxWidth: 8, maxHeight: 8, preferEmbeddedPreview: true, limits: limA)
        XCTAssertEqual(preview.source, .embeddedPreview)
        XCTAssertEqual(preview.image.pixels, thA.pixels)

        var limR = AlienMedia.defaultLimits()
        limR.auto_orient = 0
        let thR = try AlienMedia.decodeThumbnail(ori6, maxWidth: 8, maxHeight: 8, limits: limR)
        XCTAssertEqual(thR.width, 8)
        XCTAssertEqual(thR.height, 6)
        XCTAssertEqual(thR.orientation, 6)
        XCTAssertFalse(thR.orientationApplied)

        Self.expectInvalidArg("maxWidth=0") { try AlienMedia.decodeThumbnail(jpg, maxWidth: 0, maxHeight: 8) }
    }
}
