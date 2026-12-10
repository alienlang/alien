// ext/game/ios/Sources/AlienGameHost/AlienGameMetalHost.swift
// Thin AGDL v1 decoder & Metal/CoreAudio bridge for native arm64 iOS and macOS AlienGames builds.

import Foundation
import CAlienGameABI

public struct AgdlHeader {
    public let cmdCount: UInt32
    public let totalBytes: UInt32
    public let vw: UInt32
    public let vh: UInt32
    public let tick: UInt32
    public let commitSeq: UInt32
    public let mutatorGen: UInt32
}

public final class AlienGameNativeHost {
    private var agdlBuf = [UInt8](repeating: 0, count: 65536)

    public init() {}

    public func boot(seed: Int32, width: Int32 = 360, height: Int32 = 640) -> Bool {
        guard alien_lib_init() == 0, ag_abi_version() == AG_ABI_VERSION else { return false }
        return ag_init(seed, width, height) == 0
    }

    public func stepAndDecode(agin: [UInt8], dtUs: Int32) -> (AgdlHeader, Data)? {
        guard agin.count >= 64 && agin.count <= 128 else { return nil }
        let rc = agin.withUnsafeBufferPointer { ptr in
            ag_step(ptr.baseAddress, Int32(ptr.count), nil, 0, dtUs)
        }
        guard rc >= 0 else { return nil }
        var n = agdlBuf.withUnsafeMutableBufferPointer { ptr in
            ag_render(ptr.baseAddress, Int32(ptr.count))
        }
        if n == AG_ERR_BUF_TOO_SMALL {
            let need = Int(ag_last_needed())
            guard need >= 40 && need <= 524_288 else { return nil }
            agdlBuf = [UInt8](repeating: 0, count: need)
            n = agdlBuf.withUnsafeMutableBufferPointer { ptr in
                ag_render(ptr.baseAddress, Int32(ptr.count))
            }
        }
        guard n >= 40 && Int(n) <= agdlBuf.count else { return nil }
        let data = Data(agdlBuf.prefix(Int(n)))
        let magic = data.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: 0, as: UInt32.self)) }
        guard magic == UInt32(AG_MAGIC_AGDL) else { return nil }
        let hdr = data.withUnsafeBytes { buf in
            AgdlHeader(
                cmdCount: UInt32(littleEndian: buf.loadUnaligned(fromByteOffset: 8, as: UInt32.self)),
                totalBytes: UInt32(littleEndian: buf.loadUnaligned(fromByteOffset: 12, as: UInt32.self)),
                vw: UInt32(littleEndian: buf.loadUnaligned(fromByteOffset: 16, as: UInt32.self)),
                vh: UInt32(littleEndian: buf.loadUnaligned(fromByteOffset: 20, as: UInt32.self)),
                tick: UInt32(littleEndian: buf.loadUnaligned(fromByteOffset: 28, as: UInt32.self)),
                commitSeq: UInt32(littleEndian: buf.loadUnaligned(fromByteOffset: 32, as: UInt32.self)),
                mutatorGen: UInt32(littleEndian: buf.loadUnaligned(fromByteOffset: 36, as: UInt32.self))
            )
        }
        guard hdr.totalBytes == UInt32(n) else { return nil }
        return (hdr, data)
    }
}
