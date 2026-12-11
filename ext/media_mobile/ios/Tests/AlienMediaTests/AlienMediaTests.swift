import XCTest
import AlienMediaCore
@testable import AlienMedia

final class AlienMediaTests: XCTestCase {
    private static let tinyPng = Data([
        0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d,
        0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x1f, 0x15, 0xc4, 0x89, 0x00, 0x00, 0x00,
        0x0d, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9c, 0x63, 0xf8, 0xcf, 0xc0, 0xf0,
        0x1f, 0x00, 0x05, 0x00, 0x01, 0xff, 0x89, 0x99, 0x3d, 0x1d, 0x00, 0x00,
        0x00, 0x00, 0x49, 0x45, 0x4e, 0x44, 0xae, 0x42, 0x60, 0x82
    ])

    /// Resolves the expected AMM profile ("decode" vs "full").
    /// Setting AMM_TEST_PROFILE=full in CI fails loudly if probe/decodeRegion/extractMeta return profileDisabled.
    private static let expectedProfile: String = {
        if let env = ProcessInfo.processInfo.environment["AMM_TEST_PROFILE"]?.lowercased(),
           env == "decode" || env == "full" {
            return env
        }
        do {
            _ = try AlienMedia.encode(
                pixels: Data([0, 0, 0, 255]),
                width: 1,
                height: 1,
                pixelFormat: .rgba8,
                format: .png
            )
            return "full"
        } catch AlienMediaError.profileDisabled {
            return "decode"
        } catch {
            return "full"
        }
    }()

    private static var isDecodeOnlyProfile: Bool {
        expectedProfile == "decode"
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
        XCTAssertThrowsError(try AlienMedia.decode(Self.tinyPng, limits: badLim)) { err in
            guard case AlienMediaError.invalidArg = err else {
                return XCTFail("expected invalidArg for bad AmmLimits.struct_size, got \(err)")
            }
        }
        if !Self.isDecodeOnlyProfile {
            XCTAssertThrowsError(
                try AlienMedia.decodeRegion(Self.tinyPng, x: 0, y: 0, width: 1, height: 1, limits: badLim)
            ) { err in
                guard case AlienMediaError.invalidArg = err else {
                    return XCTFail("expected invalidArg for bad AmmLimits.struct_size in decodeRegion, got \(err)")
                }
            }
        }
    }

    private static let minimalGif = Data([
        0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 0x04, 0x00, 0x03, 0x00, 0x00, 0x00, 0x00, 0x3b
    ])

    private static let minimalBmp: Data = {
        var bytes = [UInt8](repeating: 0, count: 54)
        bytes[0] = 0x42; bytes[1] = 0x4d; bytes[2] = 54; bytes[10] = 54
        bytes[14] = 40; bytes[18] = 2; bytes[22] = 2; bytes[26] = 1; bytes[28] = 24
        return Data(bytes)
    }()

    private static let minimalProgressiveJpeg = Data([
        0xff, 0xd8, 0xff, 0xc2, 0x00, 0x11, 0x08,
        0x00, 0x06, 0x00, 0x0a, 0x03,
        0x01, 0x11, 0x00, 0x02, 0x11, 0x01, 0x03, 0x11, 0x01,
        0xff, 0xd9
    ])

    private static let minimalAnimWebp = Data([
        0x52, 0x49, 0x46, 0x46, 22, 0, 0, 0, 0x57, 0x45, 0x42, 0x50,
        0x56, 0x50, 0x38, 0x58, 10, 0, 0, 0, 0x02, 0, 0, 0,
        4, 0, 0, 3, 0, 0
    ])

    private static func injectJpegMeta(_ jpg: Data, orientation: UInt8) -> Data {
        var tiff: [UInt8] = [
            0x49, 0x49, 42, 0, 8, 0, 0, 0,
            1, 0,
            0x12, 0x01, 3, 0, 1, 0, 0, 0, 0, 0, 0, 0,
            0, 0, 0, 0
        ]
        tiff[18] = orientation
        let iccHdr: [UInt8] = Array("ICC_PROFILE".utf8) + [0, 1, 1]
        let iccPayload = [UInt8](repeating: 0x41, count: 16)
        let xmpHdr: [UInt8] = Array("http://ns.adobe.com/xap/1.0/".utf8) + [0]
        let xmpPayload: [UInt8] = Array("<x:xmpmeta/>".utf8)
        let exifHdr: [UInt8] = Array("Exif".utf8) + [0, 0]

        var out = Data([0xff, 0xd8])
        let iccLen = 2 + iccHdr.count + iccPayload.count
        out.append(contentsOf: [0xff, 0xe2, UInt8((iccLen >> 8) & 0xff), UInt8(iccLen & 0xff)])
        out.append(contentsOf: iccHdr)
        out.append(contentsOf: iccPayload)

        let xmpLen = 2 + xmpHdr.count + xmpPayload.count
        out.append(contentsOf: [0xff, 0xe1, UInt8((xmpLen >> 8) & 0xff), UInt8(xmpLen & 0xff)])
        out.append(contentsOf: xmpHdr)
        out.append(contentsOf: xmpPayload)

        let exifLen = 2 + exifHdr.count + tiff.count
        out.append(contentsOf: [0xff, 0xe1, UInt8((exifLen >> 8) & 0xff), UInt8(exifLen & 0xff)])
        out.append(contentsOf: exifHdr)
        out.append(contentsOf: tiff)

        out.append(jpg.dropFirst(2))
        return out
    }

    private static func assertProfileOrInvalidArg(_ err: Error, context: String) {
        if Self.isDecodeOnlyProfile {
            guard case AlienMediaError.profileDisabled = err else {
                return XCTFail("expected profileDisabled for \(context) in decode profile, got \(err)")
            }
        } else {
            guard case AlienMediaError.invalidArg = err else {
                return XCTFail("expected invalidArg for \(context) in full profile, got \(err)")
            }
        }
    }

    func testInvalidInputsThrowWithoutTrapping() {
        XCTAssertThrowsError(try AlienMedia.exifOrientation(Data())) { err in
            guard case AlienMediaError.invalidArg(let msg) = err else {
                return XCTFail("expected invalidArg, got \(err)")
            }
            XCTAssertFalse(msg.isEmpty)
        }
        XCTAssertThrowsError(try AlienMedia.decode(Data())) { err in
            guard case AlienMediaError.invalidArg(let msg) = err else {
                return XCTFail("expected invalidArg, got \(err)")
            }
            XCTAssertFalse(msg.isEmpty)
        }
        XCTAssertThrowsError(try AlienMedia.probe(Data())) { err in
            Self.assertProfileOrInvalidArg(err, context: "empty probe")
        }
        XCTAssertThrowsError(try AlienMedia.extractMeta(Data())) { err in
            Self.assertProfileOrInvalidArg(err, context: "empty extractMeta")
        }
        XCTAssertThrowsError(try AlienMedia.decodeRegion(Data(), x: 0, y: 0, width: 1, height: 1)) { err in
            Self.assertProfileOrInvalidArg(err, context: "empty decodeRegion")
        }
        for (rx, ry, rw, rh) in [(-1, 0, 1, 1), (0, -1, 1, 1), (0, 0, 0, 1), (0, 0, 1, 0)] {
            XCTAssertThrowsError(
                try AlienMedia.decodeRegion(Self.tinyPng, x: rx, y: ry, width: rw, height: rh)
            ) { err in
                Self.assertProfileOrInvalidArg(err, context: "region (\(rx),\(ry),\(rw),\(rh))")
            }
        }
        let px = Data([0, 0, 0, 255])
        for badW in [-1, 0, Int(UInt32.max) + 1] {
            XCTAssertThrowsError(
                try AlienMedia.encode(
                    pixels: px,
                    width: badW,
                    height: 1,
                    pixelFormat: .rgba8,
                    format: .png
                )
            ) { err in
                Self.assertProfileOrInvalidArg(err, context: "encode width=\(badW)")
            }
        }
    }

    func testProbeContainers() throws {
        if Self.isDecodeOnlyProfile {
            XCTAssertThrowsError(try AlienMedia.probe(Self.tinyPng)) { err in
                guard case AlienMediaError.profileDisabled = err else {
                    return XCTFail("expected profileDisabled for probe(tinyPng), got \(err)")
                }
            }
            XCTAssertThrowsError(try AlienMedia.probe(Data())) { err in
                guard case AlienMediaError.profileDisabled = err else {
                    return XCTFail("expected profileDisabled for probe(Data()), got \(err)")
                }
            }
            return
        }

        let pngProbe = try AlienMedia.probe(Self.tinyPng)
        XCTAssertEqual(pngProbe.format, .png)
        XCTAssertEqual(pngProbe.width, 1)
        XCTAssertEqual(pngProbe.height, 1)
        XCTAssertEqual(pngProbe.channels, 4)
        XCTAssertEqual(pngProbe.bitDepth, 8)
        XCTAssertFalse(pngProbe.interlaced)
        XCTAssertFalse(pngProbe.progressive)
        XCTAssertEqual(pngProbe.orientation, 1)

        let gifProbe = try AlienMedia.probe(Self.minimalGif)
        XCTAssertEqual(gifProbe.format, .gif)
        XCTAssertEqual(gifProbe.width, 4)
        XCTAssertEqual(gifProbe.height, 3)

        let bmpProbe = try AlienMedia.probe(Self.minimalBmp)
        XCTAssertEqual(bmpProbe.format, .bmp)
        XCTAssertEqual(bmpProbe.width, 2)
        XCTAssertEqual(bmpProbe.height, 2)
        XCTAssertEqual(bmpProbe.channels, 3)

        let jpgProbe = try AlienMedia.probe(Self.minimalProgressiveJpeg)
        XCTAssertEqual(jpgProbe.format, .jpeg)
        XCTAssertEqual(jpgProbe.width, 10)
        XCTAssertEqual(jpgProbe.height, 6)
        XCTAssertTrue(jpgProbe.progressive)

        let animProbe = try AlienMedia.probe(Self.minimalAnimWebp)
        XCTAssertEqual(animProbe.format, .webpAnimated)
        XCTAssertEqual(animProbe.width, 5)
        XCTAssertEqual(animProbe.height, 4)
    }

    func testDecodeRegionMatchesFullDecodeAndRejectsOOB() throws {
        if Self.isDecodeOnlyProfile {
            XCTAssertThrowsError(try AlienMedia.decodeRegion(Self.tinyPng, x: 0, y: 0, width: 1, height: 1)) { err in
                guard case AlienMediaError.profileDisabled = err else {
                    return XCTFail("expected profileDisabled for decodeRegion(tinyPng), got \(err)")
                }
            }
            XCTAssertThrowsError(try AlienMedia.decodeRegion(Data(), x: 0, y: 0, width: 1, height: 1)) { err in
                guard case AlienMediaError.profileDisabled = err else {
                    return XCTFail("expected profileDisabled for decodeRegion(Data()), got \(err)")
                }
            }
            return
        }

        let w = 8
        let h = 4
        var rgba = Data(count: w * h * 4)
        for y in 0..<h {
            for x in 0..<w {
                let off = (y * w + x) * 4
                rgba[off + 0] = UInt8((x * 31) & 0xff)
                rgba[off + 1] = UInt8((y * 63) & 0xff)
                rgba[off + 2] = UInt8(((x + y) * 19) & 0xff)
                rgba[off + 3] = 255
            }
        }
        let encodedPng = try AlienMedia.encode(
            pixels: rgba,
            width: w,
            height: h,
            pixelFormat: .rgba8,
            format: .png
        )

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

        XCTAssertThrowsError(try AlienMedia.decodeRegion(encodedPng, x: 8, y: 0, width: 1, height: 1)) { err in
            guard case AlienMediaError.invalidArg = err else {
                return XCTFail("expected invalidArg for OOB region, got \(err)")
            }
        }

        var tight = AlienMedia.defaultLimits()
        tight.max_output_bytes = 59
        XCTAssertThrowsError(
            try AlienMedia.decodeRegion(encodedPng, x: 2, y: 1, width: 5, height: 3, limits: tight)
        ) { err in
            guard case AlienMediaError.limitExceeded = err else {
                return XCTFail("expected limitExceeded for tight max_output_bytes, got \(err)")
            }
        }
    }

    func testExtractMetaIccExifXmp() throws {
        if Self.isDecodeOnlyProfile {
            XCTAssertThrowsError(try AlienMedia.extractMeta(Self.tinyPng)) { err in
                guard case AlienMediaError.profileDisabled = err else {
                    return XCTFail("expected profileDisabled for extractMeta(tinyPng), got \(err)")
                }
            }
            XCTAssertThrowsError(try AlienMedia.extractMeta(Data())) { err in
                guard case AlienMediaError.profileDisabled = err else {
                    return XCTFail("expected profileDisabled for extractMeta(Data()), got \(err)")
                }
            }
            return
        }

        let plainMeta = try AlienMedia.extractMeta(Self.tinyPng)
        XCTAssertNil(plainMeta.icc)
        XCTAssertNil(plainMeta.exif)
        XCTAssertNil(plainMeta.xmp)
        XCTAssertFalse(plainMeta.hasIcc)
        XCTAssertFalse(plainMeta.hasExif)
        XCTAssertFalse(plainMeta.hasXmp)
        XCTAssertEqual(plainMeta.totalBytes, 0)
        XCTAssertNil(plainMeta.xmpString)
        XCTAssertEqual(plainMeta.exifOrientation, 1)

        let rgb = Data([10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 110, 120])
        let jpg = try AlienMedia.encode(
            pixels: rgb,
            width: 2,
            height: 2,
            pixelFormat: .rgb8,
            format: .jpeg,
            quality: 85
        )
        let withMeta = Self.injectJpegMeta(jpg, orientation: 6)
        let meta = try AlienMedia.extractMeta(withMeta)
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

        // Big-endian TIFF IFD0 with Orientation = 8
        let beExif = Data([
            0x4d, 0x4d, 0x00, 42,
            0x00, 0x00, 0x00, 8,
            0x00, 1,
            0x01, 0x12, 0x00, 3, 0x00, 0x00, 0x00, 1, 0x00, 8, 0x00, 0x00,
            0x00, 0x00, 0x00, 0x00,
        ])
        let populated = AlienMediaMeta(
            icc: Data([1, 2, 3]),
            exif: beExif,
            xmp: Data("<x:xmpmeta/>".utf8)
        )
        XCTAssertTrue(populated.hasIcc)
        XCTAssertTrue(populated.hasExif)
        XCTAssertTrue(populated.hasXmp)
        XCTAssertEqual(populated.totalBytes, 3 + 26 + 12)
        XCTAssertEqual(populated.xmpString, "<x:xmpmeta/>")
        XCTAssertEqual(populated.exifOrientation, 8)

        let badUtf8 = AlienMediaMeta(icc: nil, exif: Data([0xff, 0xfe]), xmp: Data([0xff, 0xfe]))
        XCTAssertNil(badUtf8.xmpString)
        XCTAssertEqual(badUtf8.exifOrientation, 1)

        // P15 parity: valid EXIF with Orientation=6 at IFD0 entry index 70 (> 64, <= 256)
        var longExif: [UInt8] = [0x49, 0x49, 42, 0, 8, 0, 0, 0, 71, 0]
        for idx in 0..<70 {
            let tag = UInt16(0x0200 + idx)
            longExif.append(contentsOf: [UInt8(tag & 0xff), UInt8(tag >> 8), 3, 0, 1, 0, 0, 0, 0, 0, 0, 0])
        }
        longExif.append(contentsOf: [0x12, 0x01, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0])
        longExif.append(contentsOf: [0, 0, 0, 0])
        XCTAssertEqual(AlienMediaMeta(icc: nil, exif: Data(longExif), xmp: nil).exifOrientation, 6)

        // P15 parity: truncated IFD0 (missing 4-byte next-IFD pointer) must fail closed to 1
        let truncExif = Data(longExif.dropLast(4))
        XCTAssertEqual(AlienMediaMeta(icc: nil, exif: truncExif, xmp: nil).exifOrientation, 1)

        // P15 parity: ifdOff < 8 (overlapping TIFF header) must fail closed to 1
        let overlapExif = Data([0x49, 0x49, 42, 0, 2, 0, 0, 0, 1, 0, 0x12, 0x01, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0])
        XCTAssertEqual(AlienMediaMeta(icc: nil, exif: overlapExif, xmp: nil).exifOrientation, 1)

        // P15 parity: malformed first 0x0112 tag (type=4) must fail closed to 1 even if followed by valid 0x0112
        let dupExif = Data([
            0x49, 0x49, 42, 0, 8, 0, 0, 0,
            2, 0,
            0x12, 0x01, 4, 0, 1, 0, 0, 0, 6, 0, 0, 0,
            0x12, 0x01, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0,
            0, 0, 0, 0,
        ])
        XCTAssertEqual(AlienMediaMeta(icc: nil, exif: dupExif, xmp: nil).exifOrientation, 1)
    }

    func testDecodeThumbnail() throws {
        if Self.isDecodeOnlyProfile {
            XCTAssertThrowsError(try AlienMedia.decodeThumbnail(Self.tinyPng, maxWidth: 16, maxHeight: 16)) { err in
                guard case AlienMediaError.profileDisabled = err else {
                    return XCTFail("expected profileDisabled for decodeThumbnail in decode profile, got \(err)")
                }
            }
            return
        }

        let w = 16, h = 12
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
        let withOri6 = Self.injectJpegMeta(jpg, orientation: 6)

        var limAuto = AlienMedia.defaultLimits()
        limAuto.auto_orient = 1
        let thAuto = try AlienMedia.decodeThumbnail(withOri6, maxWidth: 8, maxHeight: 8, limits: limAuto)
        XCTAssertEqual(thAuto.width, 6)
        XCTAssertEqual(thAuto.height, 8)
        XCTAssertEqual(thAuto.orientation, 6)
        XCTAssertTrue(thAuto.orientationApplied)

        var limRaw = AlienMedia.defaultLimits()
        limRaw.auto_orient = 0
        let thRaw = try AlienMedia.decodeThumbnail(withOri6, maxWidth: 8, maxHeight: 8, limits: limRaw)
        XCTAssertEqual(thRaw.width, 8)
        XCTAssertEqual(thRaw.height, 6)
        XCTAssertEqual(thRaw.orientation, 6)
        XCTAssertFalse(thRaw.orientationApplied)

        XCTAssertThrowsError(try AlienMedia.decodeThumbnail(jpg, maxWidth: 0, maxHeight: 8)) { err in
            guard case AlienMediaError.invalidArg = err else {
                return XCTFail("expected invalidArg for maxWidth=0, got \(err)")
            }
        }
    }
}
