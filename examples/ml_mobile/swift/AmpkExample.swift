// Example Swift wrapper over the Ampk Clang modulemap (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.2, 7.11).
// Example code only (not shipped inside the executor footprint metric).
import Foundation
import Ampk

public enum AmpkSwiftError: Error {
    case runtime(code: Int32, message: String)
    case bufferTooSmall
}

public final class AmpkModel {
    private var handle: OpaquePointer?

    public init(path: String, threads: UInt32 = 0, memoryCeiling: UInt64 = 0, mapWeights: Bool = false) throws {
        var opts = ampk_open_opts()
        opts.threads = threads
        opts.memory_ceiling = memoryCeiling
        opts.weights = mapWeights ? UInt32(AMPK_WEIGHTS_MAP) : UInt32(AMPK_WEIGHTS_COPY)
        var err = ampk_err()
        var ptr: OpaquePointer?
        let rc = path.withCString { cpath in
            ampk_open_path(cpath, &opts, &ptr, &err)
        }
        guard rc == Int32(AMPK_OK), let valid = ptr else {
            let msg = err.message.map { String(cString: $0) } ?? "open failed"
            throw AmpkSwiftError.runtime(code: rc, message: msg)
        }
        self.handle = valid
    }

    deinit {
        close()
    }

    public func close() {
        if let h = handle {
            ampk_close(h)
            handle = nil
        }
    }

    // Qwen2 and Qwen3 expect NFC-normalized input (Section 7.2); set normalizeNFC = true for Qwen models.
    public func tokenize(_ text: String, parseSpecial: Bool = false, normalizeNFC: Bool = false,
                         capacity: Int32 = 4096) throws -> [Int32] {
        guard let h = handle else { throw AmpkSwiftError.runtime(code: Int32(AMPK_ERR_ARG), message: "closed") }
        guard capacity >= 0 else { throw AmpkSwiftError.runtime(code: Int32(AMPK_ERR_ARG), message: "negative capacity") }
        let srcText = normalizeNFC ? text.precomposedStringWithCanonicalMapping : text
        let utf8 = Array(srcText.utf8)
        var out = [Int32](repeating: 0, count: Int(capacity))
        var n: Int32 = 0
        var err = ampk_err()
        let flags: UInt32 = parseSpecial ? UInt32(AMPK_TOK_PARSE_SPECIAL) : 0
        let rc = utf8.withUnsafeBufferPointer { src in
            out.withUnsafeMutableBufferPointer { dst in
                ampk_tokenize(h, src.baseAddress, src.count, flags, dst.baseAddress, capacity, &n, &err)
            }
        }
        guard rc == Int32(AMPK_OK) else {
            let msg = err.message.map { String(cString: $0) } ?? "tokenize failed"
            throw AmpkSwiftError.runtime(code: rc, message: msg)
        }
        return Array(out.prefix(Int(n)))
    }

    public func prefill(_ tokens: [Int32]) throws {
        guard let h = handle else { throw AmpkSwiftError.runtime(code: Int32(AMPK_ERR_ARG), message: "closed") }
        var err = ampk_err()
        let rc = tokens.withUnsafeBufferPointer { buf in
            ampk_prefill(h, buf.baseAddress, Int32(buf.count), &err)
        }
        guard rc == Int32(AMPK_OK) else {
            let msg = err.message.map { String(cString: $0) } ?? "prefill failed"
            throw AmpkSwiftError.runtime(code: rc, message: msg)
        }
    }

    public func decodeGreedy(seed: UInt64 = 0) throws -> Int32 {
        guard let h = handle else { throw AmpkSwiftError.runtime(code: Int32(AMPK_ERR_ARG), message: "closed") }
        var s = ampk_sampling()
        s.temperature = 0.0
        s.top_p = 1.0
        s.repetition_penalty = 1.0
        s.seed = seed
        var tok: Int32 = -1
        var err = ampk_err()
        let rc = ampk_decode(h, &s, &tok, &err)
        guard rc == Int32(AMPK_OK) else {
            let msg = err.message.map { String(cString: $0) } ?? "decode failed"
            throw AmpkSwiftError.runtime(code: rc, message: msg)
        }
        return tok
    }

    public func tokenData(_ token: Int32) -> Data? {
        guard let h = handle else { return nil }
        var p: UnsafePointer<UInt8>?
        var n: Int = 0
        guard ampk_token_bytes(h, token, &p, &n) == Int32(AMPK_OK) else { return nil }
        if n == 0 { return Data() }
        guard let base = p else { return nil }
        return Data(bytes: base, count: n)
    }

    // Encodes 16 kHz mono float32 samples (Whisper); at most the package's audio window.
    public func audioEncode(_ pcm: [Float]) throws {
        guard let h = handle else { throw AmpkSwiftError.runtime(code: Int32(AMPK_ERR_ARG), message: "closed") }
        var err = ampk_err()
        let rc = pcm.withUnsafeBufferPointer { buf in
            ampk_audio_encode(h, buf.baseAddress, Int32(buf.count), &err)
        }
        guard rc == Int32(AMPK_OK) else {
            let msg = err.message.map { String(cString: $0) } ?? "audioEncode failed"
            throw AmpkSwiftError.runtime(code: rc, message: msg)
        }
    }

    // Runs one Silero VAD step over exactly 512 samples and returns the speech probability.
    public func vadStep(_ pcm512: [Float]) throws -> Float {
        guard let h = handle else { throw AmpkSwiftError.runtime(code: Int32(AMPK_ERR_ARG), message: "closed") }
        guard pcm512.count == 512 else { throw AmpkSwiftError.bufferTooSmall }
        var prob: Float = 0
        var err = ampk_err()
        let rc = pcm512.withUnsafeBufferPointer { buf in
            ampk_vad_step(h, buf.baseAddress, &prob, &err)
        }
        guard rc == Int32(AMPK_OK) else {
            let msg = err.message.map { String(cString: $0) } ?? "vadStep failed"
            throw AmpkSwiftError.runtime(code: rc, message: msg)
        }
        return prob
    }

    // Resets the Silero VAD recurrent state.
    public func vadReset() throws {
        guard let h = handle else { throw AmpkSwiftError.runtime(code: Int32(AMPK_ERR_ARG), message: "closed") }
        var err = ampk_err()
        let rc = ampk_vad_reset(h, &err)
        guard rc == Int32(AMPK_OK) else {
            let msg = err.message.map { String(cString: $0) } ?? "vadReset failed"
            throw AmpkSwiftError.runtime(code: rc, message: msg)
        }
    }

    // Passes the real backing buffer extent (`rgb.count`) to ampk_image_embed (Section 7.2).
    public func imageEmbed(rgb: Data, width: Int32, height: Int32, stride: Int32) throws -> [Float] {
        guard let h = handle else { throw AmpkSwiftError.runtime(code: Int32(AMPK_ERR_ARG), message: "closed") }
        var outPtr: UnsafePointer<Float>?
        var outDim: Int32 = 0
        var err = ampk_err()
        let rc = rgb.withUnsafeBytes { raw in
            ampk_image_embed(h, raw.bindMemory(to: UInt8.self).baseAddress, raw.count, width, height, stride,
                             &outPtr, &outDim, &err)
        }
        guard rc == Int32(AMPK_OK), let ptr = outPtr, outDim > 0 else {
            let msg = err.message.map { String(cString: $0) } ?? "imageEmbed failed"
            throw AmpkSwiftError.runtime(code: rc, message: msg)
        }
        return Array(UnsafeBufferPointer(start: ptr, count: Int(outDim)))
    }
}
