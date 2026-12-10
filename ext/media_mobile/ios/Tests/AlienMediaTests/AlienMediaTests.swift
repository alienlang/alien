import XCTest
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

    func testAbiAndDecodeTinyPng() throws {
        XCTAssertEqual(AlienMedia.abiVersion, 1)
        let lim = AlienMedia.defaultLimits()
        XCTAssertEqual(lim.max_frames, 64)
        XCTAssertEqual(try AlienMedia.exifOrientation(Self.tinyPng), 1)

        let img = try AlienMedia.decode(Self.tinyPng)
        XCTAssertEqual(img.width, 1)
        XCTAssertEqual(img.height, 1)
        XCTAssertEqual(img.channels, 4)
        XCTAssertEqual(img.pixelFormat, .rgba8)
        XCTAssertEqual(img.pixels.count, 4)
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
                guard case AlienMediaError.invalidArg = err else {
                    return XCTFail("expected invalidArg for width=\(badW), got \(err)")
                }
            }
        }
    }
}
