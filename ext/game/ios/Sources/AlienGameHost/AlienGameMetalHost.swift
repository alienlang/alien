// ext/game/ios/Sources/AlienGameHost/AlienGameMetalHost.swift
// Thin AGDL v1 decoder & Metal/CoreAudio bridge for native arm64 iOS and macOS AlienGames builds.

import Foundation
internal let AG_ABI_VERSION: Int32 = 1
internal let AG_MAGIC_AGIN: UInt32 = 0x4E494741
internal let AG_MAGIC_AGOV: UInt32 = 0x564F4741
internal let AG_MAGIC_AGDL: UInt32 = 0x4C444741
internal let AG_MAGIC_AGST: UInt32 = 0x54534741
internal let AG_ERR_INTERNAL: Int32 = -1
internal let AG_ERR_BAD_INPUT: Int32 = -2
internal let AG_ERR_UNINIT: Int32 = -3
internal let AG_ERR_LIMIT: Int32 = -4
internal let AG_ERR_SCHEMA: Int32 = -5
internal let AG_ERR_BUF_TOO_SMALL: Int32 = -6
internal let AG_ERR_CORRUPT: Int32 = -7
internal typealias MutB = UnsafeMutablePointer<UInt8>?
internal typealias InB = UnsafePointer<UInt8>?
@_silgen_name("alien_lib_init") func alien_lib_init() -> Int32
@_silgen_name("ag_abi_version") func ag_abi_version() -> Int32
@_silgen_name("ag_game_id") func ag_game_id(_ p: MutB, _ c: Int32) -> Int32
@_silgen_name("ag_schema_hash") func ag_schema_hash(_ p: MutB, _ c: Int32) -> Int32
@_silgen_name("ag_param_contract") func ag_param_contract(_ p: MutB, _ c: Int32) -> Int32
@_silgen_name("ag_fixed_dt_us") func ag_fixed_dt_us() -> Int32
@_silgen_name("ag_last_needed") func ag_last_needed() -> Int32
@_silgen_name("ag_init") func ag_init(_ s: Int32, _ w: Int32, _ h: Int32) -> Int32
@_silgen_name("ag_telemetry") func ag_telemetry(_ p: MutB, _ c: Int32) -> Int32
@_silgen_name("ag_step") func ag_step(_ ip: InB, _ il: Int32, _ op: InB, _ ol: Int32, _ dt: Int32) -> Int32
@_silgen_name("ag_render") func ag_render(_ p: MutB, _ c: Int32) -> Int32
@_silgen_name("ag_snapshot") func ag_snapshot(_ p: MutB, _ c: Int32) -> Int32
@_silgen_name("ag_restore") func ag_restore(_ p: InB, _ l: Int32) -> Int32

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
