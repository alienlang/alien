#!/usr/bin/env node
/**
 * Comprehensive raw-Wasm + JS bridge test suite for ext/media_mobile/web/ (Wave 11).
 * Runs identically on Node (v24.19.0) and Bun (1.3.11).
 * Usage: node ext/media_mobile/web/test_web_sdk.mjs <WASM_DIST_DIR>
 */
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import {
  AMM_OK,
  AMM_ERR_INVALID_ARG,
  AMM_ERR_UNSUPPORTED_FORMAT,
  AMM_ERR_LIMIT_EXCEEDED,
  AMM_ERR_CORRUPT_INPUT,
  AMM_ERR_OOM,
  AMM_ERR_ENCODE_FAILED,
  AMM_ERR_PROFILE_DISABLED,
  AMM_ERR_TRAPPED,
  AMM_ERR_SHUTDOWN,
  AMM_PIX_GRAY8,
  AMM_PIX_RGB8,
  AMM_PIX_RGBA8,
  AMM_FMT_PNG,
  AMM_FMT_WEBP_LL,
  AMM_FMT_WEBP_VP8,
  AMM_FMT_JPEG,
  AMM_FMT_GIF,
  AMM_FMT_BMP,
  AMM_FMT_WEBP_ANIM,
  AlienMediaError,
  AlienMediaWasm,
  defaultWasmLimits,
  encodeWireLimits,
  FULL_W12_EXPORTS,
} from './index.mjs';

// Independent hardcoded ABI allowlists (NOT imported from index.mjs).
const INDEPENDENT_DECODE_EXPORTS = [
  'memory',
  'alien_wasm_alloc',
  'alien_wasm_free',
  'alien_wasm_reset',
  'alien_abi_version',
  'alien_last_error',
  'alien_wasm_gc_stress',
  'alien_wasm_gc_stress_count',
  'alien_out_ptr',
  'alien_out_len',
  'alien_out_reset',
  'alien_exit_code',
  'alien_lib_init',
  'alien_lib_thread_detach',
  'alien_lib_thread_trim',
  'alien_lib_shutdown',
  'alien_gc_stats',
  'amm_profile_level',
  'amm_wasm_exif_orient',
  'amm_wasm_decode',
  'amm_wasm_last_error_len',
  'amm_wasm_last_error_copy',
];

const INDEPENDENT_FULL_EXPORTS = [
  ...INDEPENDENT_DECODE_EXPORTS,
  'amm_wasm_encode',
  'amm_wasm_camera_grade',
  'amm_wasm_probe',
  'amm_wasm_decode_region',
  'amm_wasm_extract_meta',
  'amm_wasm_decode_thumbnail',
];

const distDir = process.argv[2] || 'ext/media_mobile/web/dist';
const decodeWasmPath = path.join(distDir, 'alien_media_decode.wasm');
const fullWasmPath = path.join(distDir, 'alien_media_full.wasm');

const decodeBytes = new Uint8Array(fs.readFileSync(decodeWasmPath));
const fullBytes = new Uint8Array(fs.readFileSync(fullWasmPath));

// Build a minimal valid TIFF IFD0 orientation payload (II, 42, ifd0=8, count=1, tag=0x0112, SHORT, 1, ori).
function makeExifTiff(ori) {
  const b = new Uint8Array(26);
  const dv = new DataView(b.buffer);
  b[0] = 0x49; b[1] = 0x49; // II
  dv.setUint16(2, 42, true);
  dv.setUint32(4, 8, true);
  dv.setUint16(8, 1, true);
  dv.setUint16(10, 0x0112, true);
  dv.setUint16(12, 3, true); // SHORT
  dv.setUint32(14, 1, true);
  dv.setUint16(18, ori, true);
  dv.setUint32(22, 0, true);
  return b;
}

// Injects an APP1 Exif\0\0 segment immediately after JPEG SOI (FF D8).
function injectJpegExif(jpegBytes, ori) {
  assert.equal(jpegBytes[0], 0xff);
  assert.equal(jpegBytes[1], 0xd8);
  const tiff = makeExifTiff(ori);
  const segLen = 2 + 6 + tiff.length;
  const out = new Uint8Array(2 + 2 + segLen + (jpegBytes.length - 2));
  out[0] = 0xff; out[1] = 0xd8;
  out[2] = 0xff; out[3] = 0xe1;
  out[4] = (segLen >> 8) & 0xff;
  out[5] = segLen & 0xff;
  out.set([0x45, 0x78, 0x69, 0x66, 0x00, 0x00], 6);
  out.set(tiff, 12);
  out.set(jpegBytes.subarray(2), 12 + tiff.length);
  return out;
}

// Helper to verify exact export allowlist, export kinds, alien_gc_stats signature & 0 imports.
function testModuleSurface(bytes, expectedList, expectedProfile) {
  const mod = new WebAssembly.Module(bytes);
  assert.equal(WebAssembly.Module.imports(mod).length, 0, 'must have 0 Wasm imports');
  const exps = WebAssembly.Module.exports(mod);
  for (const ex of exps) {
    const wantKind = ex.name === 'memory' ? 'memory' : 'function';
    assert.equal(ex.kind, wantKind, `export ${ex.name} must have kind ${wantKind}`);
  }
  const got = exps.map((e) => e.name).sort();
  const want = [...expectedList].sort();
  assert.deepEqual(got, want, `export allowlist mismatch for profile ${expectedProfile}`);
  const inst = new WebAssembly.Instance(mod, {});
  assert.equal(Number(inst.exports.alien_lib_init()), 0);
  assert.equal(Number(inst.exports.amm_profile_level()), expectedProfile);
  // Independently pin alien_gc_stats(out_ptr: i32) -> i32 signature & live bounds behavior
  assert.equal(typeof inst.exports.alien_gc_stats, 'function');
  assert.equal(inst.exports.alien_gc_stats.length, 1, 'alien_gc_stats must take 1 i32 arg');
  const stPtr = Number(inst.exports.alien_wasm_alloc(128)) >>> 0;
  const stRc = inst.exports.alien_gc_stats(stPtr);
  assert.equal(typeof stRc, 'number', 'alien_gc_stats must return i32');
  assert.equal(stRc, 0, 'alien_gc_stats must succeed on valid 128-byte buffer');
  assert.notEqual(inst.exports.alien_gc_stats(0), 0, 'alien_gc_stats must reject null ptr');
  return inst;
}

// =========================================================================
// 1. Verify 0 imports & exact 22 / 28 independent export allowlists
// =========================================================================
testModuleSurface(decodeBytes, INDEPENDENT_DECODE_EXPORTS, 0);
const rawFull = testModuleSurface(fullBytes, INDEPENDENT_FULL_EXPORTS, 1);

// Produce valid test fixtures (PNG, JPEG, JPEG+EXIF ori=6, WebP-LL, WebP-VP8) using full bridge.
const fullSdk = new AlienMediaWasm(fullBytes, { expectedProfile: 1 });
const W = 8;
const H = 4;
const rgbPixels = new Uint8Array(W * H * 3);
for (let y = 0; y < H; y++) {
  for (let x = 0; x < W; x++) {
    const i = (y * W + x) * 3;
    rgbPixels[i] = (x * 31) & 0xff;
    rgbPixels[i + 1] = (y * 63) & 0xff;
    rgbPixels[i + 2] = ((x + y) * 19) & 0xff;
  }
}
const rgbaPixels = new Uint8Array(W * H * 4);
for (let i = 0; i < W * H; i++) {
  rgbaPixels[i * 4 + 0] = rgbPixels[i * 3 + 0];
  rgbaPixels[i * 4 + 1] = rgbPixels[i * 3 + 1];
  rgbaPixels[i * 4 + 2] = rgbPixels[i * 3 + 2];
  rgbaPixels[i * 4 + 3] = 255;
}

const pngFixture = fullSdk.encode(rgbaPixels, W, H, AMM_PIX_RGBA8, AMM_FMT_PNG, 75);
const webpLlFixture = fullSdk.encode(rgbaPixels, W, H, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 75);
const webpVp8Fixture = fullSdk.encode(rgbPixels, W, H, AMM_PIX_RGB8, AMM_FMT_WEBP_VP8, 75);
const jpegFixture = fullSdk.encode(rgbPixels, W, H, AMM_PIX_RGB8, AMM_FMT_JPEG, 85);
const jpegOri6 = injectJpegExif(jpegFixture, 6);

assert.ok(pngFixture.length > 20 && pngFixture[0] === 0x89 && pngFixture[1] === 0x50);
assert.ok(webpLlFixture.length > 20);
assert.ok(webpVp8Fixture.length > 20);
assert.ok(jpegFixture.length > 20 && jpegFixture[0] === 0xff && jpegFixture[1] === 0xd8);

// =========================================================================
// 2. Raw-Wasm caller tests (bypassing JS bridge!)
// =========================================================================
{
  const e = rawFull.exports;
  const inPtr = Number(e.alien_wasm_alloc(65536)) >>> 0;
  const outPtr = Number(e.alien_wasm_alloc(65536)) >>> 0;
  const limPtr = Number(e.alien_wasm_alloc(56)) >>> 0;
  const metaPtr = Number(e.alien_wasm_alloc(24)) >>> 0;
  const errPtr = Number(e.alien_wasm_alloc(512)) >>> 0;

  const writeLim = (lim) => {
    new Uint8Array(e.memory.buffer, limPtr, 56).set(encodeWireLimits(lim));
  };
  const fillMeta = (byteVal) => {
    new Uint8Array(e.memory.buffer, metaPtr, 24).fill(byteVal);
  };
  const metaAllZero = () => {
    const m = new Uint8Array(e.memory.buffer, metaPtr, 24);
    return m.every((b) => b === 0);
  };

  // 2a. INT64_MAX length rejection -> -AMM_ERR_INVALID_ARG (-1), ZERO writes to metaPtr.
  new Uint8Array(e.memory.buffer, inPtr, pngFixture.length).set(pngFixture);
  writeLim({});
  fillMeta(0xaa);
  const INT64_MAX = 9223372036854775807n;
  assert.equal(
    e.amm_wasm_decode(inPtr, INT64_MAX, limPtr, outPtr, 65536n, metaPtr),
    BigInt(-AMM_ERR_INVALID_ARG),
  );
  assert.ok(
    new Uint8Array(e.memory.buffer, metaPtr, 24).every((b) => b === 0xaa),
    'INT64_MAX invalid span must perform ZERO writes to meta_ptr',
  );

  // 2b. Overlapping span rejection: meta_ptr == in_ptr -> -1 AND ZERO writes (sentinel preserved)!
  new Uint8Array(e.memory.buffer, inPtr, 32).fill(0xa5);
  assert.equal(
    e.amm_wasm_decode(inPtr, 32n, limPtr, outPtr, 65536n, inPtr),
    BigInt(-AMM_ERR_INVALID_ARG),
  );
  assert.ok(
    new Uint8Array(e.memory.buffer, inPtr, 32).every((b) => b === 0xa5),
    'overlapping meta_ptr == in_ptr must perform ZERO writes',
  );

  // 2c. Scalar boundary checks on limits_ptr (56 B):
  //     2^60 - 1 accepted; 2^60 rejected; > UINT32_MAX rejected; bit-63 rejected; reserved bits rejected; max_frames=0 rejected.
  new Uint8Array(e.memory.buffer, inPtr, pngFixture.length).set(pngFixture);
  const U60_MAX = (1n << 60n) - 1n;
  const U60_OVER = 1n << 60n;
  const BIT63 = 1n << 63n;

  // 2^60 - 1 accepted for max_pixels / max_bytes
  {
    const limBuf = encodeWireLimits({});
    const dv = new DataView(limBuf.buffer);
    dv.setBigUint64(16, U60_MAX, true);
    dv.setBigUint64(24, U60_MAX, true);
    new Uint8Array(e.memory.buffer, limPtr, 56).set(limBuf);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr),
      1n,
      '2^60 - 1 max_pixels/max_bytes must be accepted',
    );
  }

  // 2^60 rejected -> -1 and meta_ptr zeroed
  {
    const limBuf = encodeWireLimits({});
    new DataView(limBuf.buffer).setBigUint64(16, U60_OVER, true);
    new Uint8Array(e.memory.buffer, limPtr, 56).set(limBuf);
    fillMeta(0xff);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.ok(metaAllZero(), 'invalid limits must zero meta_ptr after span check');
  }

  // > UINT32_MAX rejected for 32-bit field (max_width)
  {
    const limBuf = encodeWireLimits({});
    new DataView(limBuf.buffer).setBigUint64(0, 4294967296n, true);
    new Uint8Array(e.memory.buffer, limPtr, 56).set(limBuf);
    fillMeta(0xff);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.ok(metaAllZero());
  }

  // Bit-63 rejected
  {
    const limBuf = encodeWireLimits({});
    new DataView(limBuf.buffer).setBigUint64(24, BIT63 | 1024n, true);
    new Uint8Array(e.memory.buffer, limPtr, 56).set(limBuf);
    fillMeta(0xff);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.ok(metaAllZero());
  }

  // Reserved bits 1..31 in word [48] rejected
  {
    const limBuf = encodeWireLimits({});
    new DataView(limBuf.buffer).setUint32(48, 0x00000003, true); // bit 1 set
    new Uint8Array(e.memory.buffer, limPtr, 56).set(limBuf);
    fillMeta(0xff);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.ok(metaAllZero());
  }

  // max_frames == 0 rejected
  {
    const limBuf = encodeWireLimits({ maxFrames: 0 });
    new Uint8Array(e.memory.buffer, limPtr, 56).set(limBuf);
    fillMeta(0xff);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.ok(metaAllZero());
  }

  // 2d. 56 B limits_ptr max_input_bytes enforcement directly inside Wasm -> -3 & meta_ptr zeroed.
  {
    writeLim({ maxInputBytes: 8 });
    fillMeta(0xff);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(pngFixture.length), limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_LIMIT_EXCEEDED),
    );
    assert.ok(metaAllZero());
  }

  // 2e. 24 B meta_ptr decode success layout (6x u32 LE) + out_cap limit error.
  {
    writeLim({ autoOrient: true });
    new Uint8Array(e.memory.buffer, inPtr, jpegOri6.length).set(jpegOri6);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(jpegOri6.length), limPtr, outPtr, 65536n, metaPtr),
      1n,
    );
    const dv = new DataView(e.memory.buffer, metaPtr, 24);
    assert.equal(dv.getUint32(0, true), H, 'orientation 6 swaps width=H');
    assert.equal(dv.getUint32(4, true), W, 'orientation 6 swaps height=W');
    assert.equal(dv.getUint32(8, true), 3);
    assert.equal(dv.getUint32(12, true), AMM_PIX_RGB8);
    assert.equal(dv.getUint32(16, true), 6 | (1 << 8));
    assert.equal(dv.getUint32(20, true), W * H * 3);

    // out_cap too small -> -3 & meta_ptr zeroed
    fillMeta(0xee);
    assert.equal(
      e.amm_wasm_decode(inPtr, BigInt(jpegOri6.length), limPtr, outPtr, 16n, metaPtr),
      BigInt(-AMM_ERR_LIMIT_EXCEEDED),
    );
    assert.ok(metaAllZero());
  }

  // 2f. Unsupported format (-2) and corrupt input (-4) + last_error_len/copy.
  {
    writeLim({});
    new Uint8Array(e.memory.buffer, inPtr, 8).set([1, 2, 3, 4, 5, 6, 7, 8]);
    fillMeta(0xff);
    assert.equal(
      e.amm_wasm_decode(inPtr, 8n, limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_UNSUPPORTED_FORMAT),
    );
    assert.ok(metaAllZero());
    const elen = Number(e.amm_wasm_last_error_len());
    assert.ok(elen > 0);
    const copied = Number(e.amm_wasm_last_error_copy(errPtr, 512n));
    assert.equal(copied, elen);
    assert.equal(e.amm_wasm_last_error_copy(0, 16n), -1n);

    // Corrupt PNG header -> -4
    new Uint8Array(e.memory.buffer, inPtr, 12).set([
      0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x00,
    ]);
    assert.equal(
      e.amm_wasm_decode(inPtr, 12n, limPtr, outPtr, 65536n, metaPtr),
      BigInt(-AMM_ERR_CORRUPT_INPUT),
    );
  }

  // 2g. Raw encode: oversized pixel product, RGBA8 rejected for JPEG/VP8, 24 B meta_ptr success layout.
  {
    writeLim({});
    new Uint8Array(e.memory.buffer, inPtr, rgbPixels.length).set(rgbPixels);
    // Oversized product: 65536 * 65536 * 4 overflows 256 MiB -> -1 & meta zeroed
    fillMeta(0xdd);
    assert.equal(
      e.amm_wasm_encode(
        inPtr, BigInt(rgbPixels.length), 65536n, 65536n,
        BigInt(AMM_PIX_RGBA8), BigInt(AMM_FMT_PNG), 75n,
        limPtr, outPtr, 65536n, metaPtr,
      ),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.ok(metaAllZero());

    // RGBA8 rejected for JPEG & VP8 -> -1
    new Uint8Array(e.memory.buffer, inPtr, rgbaPixels.length).set(rgbaPixels);
    assert.equal(
      e.amm_wasm_encode(
        inPtr, BigInt(rgbaPixels.length), BigInt(W), BigInt(H),
        BigInt(AMM_PIX_RGBA8), BigInt(AMM_FMT_JPEG), 75n,
        limPtr, outPtr, 65536n, metaPtr,
      ),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.equal(
      e.amm_wasm_encode(
        inPtr, BigInt(rgbaPixels.length), BigInt(W), BigInt(H),
        BigInt(AMM_PIX_RGBA8), BigInt(AMM_FMT_WEBP_VP8), 75n,
        limPtr, outPtr, 65536n, metaPtr,
      ),
      BigInt(-AMM_ERR_INVALID_ARG),
    );

    // Unsupported dst_fmt=99 -> -2
    assert.equal(
      e.amm_wasm_encode(
        inPtr, BigInt(rgbaPixels.length), BigInt(W), BigInt(H),
        BigInt(AMM_PIX_RGBA8), 99n, 75n,
        limPtr, outPtr, 65536n, metaPtr,
      ),
      BigInt(-AMM_ERR_UNSUPPORTED_FORMAT),
    );

    // Raw encode: w = 2^32, INT64_MAX length, and meta_ptr / out_ptr overlap -> -1
    fillMeta(0xcc);
    assert.equal(
      e.amm_wasm_encode(
        inPtr, BigInt(rgbPixels.length), 4294967296n, BigInt(H),
        BigInt(AMM_PIX_RGB8), BigInt(AMM_FMT_PNG), 75n,
        limPtr, outPtr, 65536n, metaPtr,
      ),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.ok(metaAllZero());

    fillMeta(0xbb);
    assert.equal(
      e.amm_wasm_encode(
        inPtr, INT64_MAX, BigInt(W), BigInt(H),
        BigInt(AMM_PIX_RGB8), BigInt(AMM_FMT_PNG), 75n,
        limPtr, outPtr, 65536n, metaPtr,
      ),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.ok(
      new Uint8Array(e.memory.buffer, metaPtr, 24).every((b) => b === 0xbb),
      'INT64_MAX encode span must perform ZERO writes to meta_ptr',
    );

    // Overlapping meta_ptr and out_ptr -> -1 with ZERO writes
    new Uint8Array(e.memory.buffer, outPtr, 24).fill(0x5a);
    assert.equal(
      e.amm_wasm_encode(
        inPtr, BigInt(rgbPixels.length), BigInt(W), BigInt(H),
        BigInt(AMM_PIX_RGB8), BigInt(AMM_FMT_PNG), 75n,
        limPtr, outPtr, 65536n, outPtr,
      ),
      BigInt(-AMM_ERR_INVALID_ARG),
    );
    assert.ok(
      new Uint8Array(e.memory.buffer, outPtr, 24).every((b) => b === 0x5a),
      'overlapping meta_ptr == out_ptr must perform ZERO writes',
    );

    // Success 24 B meta_ptr layout
    new Uint8Array(e.memory.buffer, inPtr, rgbPixels.length).set(rgbPixels);
    assert.equal(
      e.amm_wasm_encode(
        inPtr, BigInt(rgbPixels.length), BigInt(W), BigInt(H),
        BigInt(AMM_PIX_RGB8), BigInt(AMM_FMT_WEBP_VP8), 75n,
        limPtr, outPtr, 65536n, metaPtr,
      ),
      1n,
    );
    const dv = new DataView(e.memory.buffer, metaPtr, 24);
    assert.equal(dv.getUint32(0, true), W);
    assert.equal(dv.getUint32(4, true), H);
    assert.equal(dv.getUint32(8, true), 3);
    assert.equal(dv.getUint32(12, true), AMM_PIX_RGB8);
    assert.equal(dv.getUint32(16, true), AMM_FMT_WEBP_VP8);
    assert.ok(dv.getUint32(20, true) > 20);
  }

  // 2h. Raw EXIF orient, exact NV21 length, and non-trapping live-memory OOB (-1, NOT 0n)!
  {
    new Uint8Array(e.memory.buffer, inPtr, jpegOri6.length).set(jpegOri6);
    assert.equal(e.amm_wasm_exif_orient(inPtr, BigInt(jpegOri6.length)), 6n);
    assert.equal(e.amm_wasm_exif_orient(0, 16n), BigInt(-AMM_ERR_INVALID_ARG));

    // Exact NV21 length: 2x2 packed requires 6 bytes; 7 bytes (trailing byte) must fail -1!
    new Uint8Array(e.memory.buffer, inPtr, 7).fill(128);
    assert.equal(
      e.amm_wasm_camera_grade(inPtr, 6n, 2n, 2n, 2n, 2n, 2n, 2n, 0n, 1n, outPtr, 65536n),
      1n,
    );
    assert.equal(
      e.amm_wasm_camera_grade(inPtr, 7n, 2n, 2n, 2n, 2n, 2n, 2n, 0n, 1n, outPtr, 65536n),
      BigInt(-AMM_ERR_INVALID_ARG),
      'NV21 with trailing byte must be rejected with -1',
    );

    // Live-memory OOB (ptr = mem_bytes - 1, len = 2) fails closed via export-c's 0 trap sentinel
    // across ALL 5 Wasm exports with ZERO writes to meta_ptr (wasm32-web forbids !try and has no
    // user-level memory.size builtin, so check-span-live! traps cleanly via rt_ffi_ptr_add_raw).
    const memBytes = e.memory.buffer.byteLength;
    const oobPtr = memBytes - 1;
    fillMeta(0x99);
    assert.equal(
      e.amm_wasm_exif_orient(oobPtr, 2n),
      0n,
      'exif_orient live OOB must fail closed with 0 trap sentinel',
    );
    assert.equal(
      e.amm_wasm_decode(oobPtr, 2n, limPtr, outPtr, 65536n, metaPtr),
      0n,
      'decode live OOB must fail closed with 0 trap sentinel',
    );
    assert.ok(
      new Uint8Array(e.memory.buffer, metaPtr, 24).every((b) => b === 0x99),
      'live OOB decode must perform ZERO writes to meta_ptr',
    );
    assert.equal(
      e.amm_wasm_encode(
        oobPtr, 2n, BigInt(W), BigInt(H), BigInt(AMM_PIX_RGB8), BigInt(AMM_FMT_PNG),
        75n, limPtr, outPtr, 65536n, metaPtr,
      ),
      0n,
      'encode live OOB must fail closed with 0 trap sentinel',
    );
    assert.equal(
      e.amm_wasm_camera_grade(oobPtr, 6n, 2n, 2n, 2n, 2n, 2n, 2n, 0n, 1n, outPtr, 65536n),
      0n,
      'camera_grade live OOB must fail closed with 0 trap sentinel',
    );
    assert.equal(
      e.amm_wasm_last_error_copy(outPtr, 0n),
      0n,
      'last_error_copy valid 0-cap copy must return 0n (distinct from -8n trap sentinel)',
    );
    assert.equal(
      e.amm_wasm_last_error_copy(oobPtr, 2n),
      BigInt(-AMM_ERR_TRAPPED),
      'last_error_copy live OOB must fail closed with -8n trap sentinel',
    );
  }

  // 2h-decode. Raw decode-profile live OOB trap checks (ensures decode Wasm carries explicit :on-error sentinels)
  {
    const dInst = new WebAssembly.Instance(new WebAssembly.Module(decodeBytes), {});
    const de = dInst.exports;
    assert.equal(Number(de.alien_lib_init()), 0);
    const dLim = Number(de.alien_wasm_alloc(56)) >>> 0;
    const dMeta = Number(de.alien_wasm_alloc(24)) >>> 0;
    const dOut = Number(de.alien_wasm_alloc(1024)) >>> 0;
    new Uint8Array(de.memory.buffer, dLim, 56).set(encodeWireLimits());
    const dOob = de.memory.buffer.byteLength - 1;
    // Empty error after init returns 0n; valid 0-cap returns 0n; live OOB returns -8n.
    assert.equal(de.amm_wasm_last_error_copy(dOut, 64n), 0n, 'decode empty last_error_copy must return 0n');
    assert.equal(de.amm_wasm_last_error_copy(dOut, 0n), 0n, 'decode 0-cap last_error_copy must return 0n');
    assert.equal(de.amm_wasm_exif_orient(dOob, 2n), 0n, 'decode exif_orient live OOB must return 0n');
    new Uint8Array(de.memory.buffer, dMeta, 24).fill(0x77);
    assert.equal(de.amm_wasm_decode(dOob, 2n, dLim, dOut, 1024n, dMeta), 0n, 'decode live OOB must return 0n');
    assert.ok(
      new Uint8Array(de.memory.buffer, dMeta, 24).every((b) => b === 0x77),
      'decode live OOB must perform ZERO writes to meta_ptr',
    );
    assert.equal(
      de.amm_wasm_last_error_copy(dOob, 2n),
      BigInt(-AMM_ERR_TRAPPED),
      'decode last_error_copy live OOB must return -8n trap sentinel',
    );
  }

  // 2i. Over-64-MiB input cap on raw Wasm32 amm_wasm_exif_orient and amm_wasm_decode (both profiles):
  //     grow linear memory past pIn + 64 MiB + 1 so check-span-live! passes and verify -3 (NOT 0n trap!).
  for (const [label, bytes] of [['decode', decodeBytes], ['full', fullBytes]]) {
    const inst = new WebAssembly.Instance(new WebAssembly.Module(bytes), {});
    const we = inst.exports;
    assert.equal(Number(we.alien_lib_init()), 0);
    const pLim = Number(we.alien_wasm_alloc(56)) >>> 0;
    const pMeta = Number(we.alien_wasm_alloc(24)) >>> 0;
    const pOut = Number(we.alien_wasm_alloc(2048)) >>> 0;
    const pIn = Number(we.alien_wasm_alloc(4096)) >>> 0;
    const overLen = 67108865; // 64 MiB + 1
    const needPages = Math.ceil((pIn + overLen + 4096 - we.memory.buffer.byteLength) / 65536);
    if (needPages > 0) we.memory.grow(needPages);
    const wire128m = encodeWireLimits({ maxInputBytes: 134217728 });
    new Uint8Array(we.memory.buffer, pLim, 56).set(wire128m);
    new Uint8Array(we.memory.buffer, pIn, jpegOri6.length).set(jpegOri6);
    assert.equal(
      we.amm_wasm_exif_orient(pIn, BigInt(overLen)),
      BigInt(-AMM_ERR_LIMIT_EXCEEDED),
      `${label}: amm_wasm_exif_orient >64 MiB must return -3 without trapping`,
    );
    assert.equal(
      we.amm_wasm_exif_orient(pIn, BigInt(jpegOri6.length)),
      6n,
      `${label}: amm_wasm_exif_orient must remain healthy after >64 MiB rejection`,
    );
    assert.equal(
      we.amm_wasm_decode(pIn, BigInt(overLen), pLim, pOut, 2048n, pMeta),
      BigInt(-AMM_ERR_LIMIT_EXCEEDED),
      `${label}: amm_wasm_decode >64 MiB must return -3 without trapping`,
    );
    new Uint8Array(we.memory.buffer, pIn, pngFixture.length).set(pngFixture);
    assert.equal(
      we.amm_wasm_decode(pIn, BigInt(pngFixture.length), pLim, pOut, 2048n, pMeta),
      1n,
      `${label}: amm_wasm_decode must remain healthy after >64 MiB rejection`,
    );
  }
}

// =========================================================================
// 3. JS Bridge (AlienMediaWasm) tests: Decode-only vs Full, EXIF, NV21,
//    memory.grow view reacquisition, 20-call soak, trap-sentinel discard!
// =========================================================================
{
  const decSdk = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
  assert.equal(decSdk.profileLevel, 0);

  // Decode-only rejects encode & cameraGrade with AMM_ERR_PROFILE_DISABLED (7).
  assert.throws(
    () => decSdk.encode(rgbaPixels, W, H, AMM_PIX_RGBA8, AMM_FMT_PNG),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_PROFILE_DISABLED,
  );
  assert.throws(
    () => decSdk.cameraGrade(new Uint8Array(64), 4, 4, 4, 4, 4, 4, 0, 1),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_PROFILE_DISABLED,
  );

  // EXIF orientation 6 & autoOrient true vs false
  assert.equal(decSdk.exifOrientation(jpegOri6), 6);
  const dAuto = decSdk.decode(jpegOri6, { autoOrient: true });
  assert.equal(dAuto.width, H);
  assert.equal(dAuto.height, W);
  assert.equal(dAuto.orientation, 6);
  assert.equal(dAuto.orientationApplied, true);

  const dRaw = decSdk.decode(jpegOri6, { autoOrient: false });
  assert.equal(dRaw.width, W);
  assert.equal(dRaw.height, H);
  assert.equal(dRaw.orientation, 6);
  assert.equal(dRaw.orientationApplied, false);

  // Round-trip lossless PNG & WebP-LL pixel equality
  const decPng = decSdk.decode(pngFixture);
  assert.equal(decPng.width, W);
  assert.equal(decPng.height, H);
  assert.deepEqual(decPng.pixels, rgbaPixels);

  const decWebpLl = decSdk.decode(webpLlFixture);
  assert.equal(decWebpLl.width, W);
  assert.equal(decWebpLl.height, H);
  assert.deepEqual(decWebpLl.pixels, rgbaPixels);

  // Decode VP8 lossy WebP
  const decVp8 = decSdk.decode(webpVp8Fixture);
  assert.equal(decVp8.width, W);
  assert.equal(decVp8.height, H);
  assert.equal(decVp8.pixels.length, W * H * 4);

  // Memory grow view reacquisition: force memory.grow on live instance and decode again!
  const memBefore = decSdk.memoryByteLength;
  decSdk._exports.memory.grow(4);
  assert.ok(decSdk.memoryByteLength > memBefore);
  const decAfterGrow = decSdk.decode(pngFixture);
  assert.deepEqual(decAfterGrow.pixels, rgbaPixels);

  // 20-call same-instance soak test
  for (let i = 0; i < 20; i++) {
    const r = decSdk.decode(i % 2 === 0 ? pngFixture : webpLlFixture);
    assert.equal(r.width, W);
    assert.equal(r.height, H);
    assert.equal(r.pixels[0], rgbaPixels[0]);
  }

  // Dispose -> subsequent calls throw AMM_ERR_SHUTDOWN (9)
  decSdk.dispose();
  assert.equal(decSdk.disposed, true);
  assert.throws(
    () => decSdk.decode(pngFixture),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_SHUTDOWN,
  );
}

// 3b. Full profile NV21 camera grading + 20-call encode/decode soak + 0 trap sentinel discard
{
  const nvW = 16;
  const nvH = 16;
  const nv21 = new Uint8Array(nvW * nvH + (nvW * nvH) / 2);
  nv21.fill(128);
  const graded = fullSdk.cameraGrade(nv21, nvW, nvH, nvW, nvW, 8, 8, 1, 42);
  assert.equal(graded.length, 8 * 8 * 4);

  // JS input & capacity validation: reject oversized inCap/outCap, maxOutputBytes > UINT32_MAX,
  // negative/float/NaN scalars BEFORE touching Wasm!
  assert.throws(
    () => new AlienMediaWasm(decodeBytes, { expectedProfile: 0, inCap: 4_294_967_297 }),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_INVALID_ARG,
  );
  assert.throws(
    () => new AlienMediaWasm(decodeBytes, { expectedProfile: 0, outCap: 0 }),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_INVALID_ARG,
  );
  assert.throws(
    () => encodeWireLimits({ maxOutputBytes: 4_294_967_297 }),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_INVALID_ARG,
  );
  assert.throws(
    () => encodeWireLimits({ maxWidth: -1 }),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_INVALID_ARG,
  );
  assert.throws(
    () => fullSdk.encode(rgbPixels, W, H, AMM_PIX_RGB8, AMM_FMT_JPEG, 2 ** 64),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_INVALID_ARG,
  );
  assert.throws(
    () => fullSdk.encode(rgbPixels, -1, H, AMM_PIX_RGB8, AMM_FMT_JPEG, 75),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_INVALID_ARG,
  );

  // In-call memory.grow test: fresh instance with small exchange buffers starts near
  // minimum memory so decoding a large 1024x1024 image triggers memory.grow INSIDE the Wasm decode call!
  // Also verifies earlier returned Uint8Array copies are NOT corrupted by subsequent calls!
  const growW = 1024;
  const growH = 1024;
  const growRgb = new Uint8Array(growW * growH * 3);
  for (let i = 0; i < growRgb.length; i++) growRgb[i] = (i * 13 + 7) & 0xff;
  const growPng = fullSdk.encode(growRgb, growW, growH, AMM_PIX_RGB8, AMM_FMT_PNG, 75);

  const growSdk = new AlienMediaWasm(decodeBytes, {
    expectedProfile: 0,
    inCap: Math.max(growPng.length + 1024, 262144),
    outCap: growW * growH * 4,
  });
  const snap1 = growSdk.decode(pngFixture);
  const snap1Copy = new Uint8Array(snap1.pixels);
  const memBeforeInCall = growSdk.memoryByteLength;
  const snap2 = growSdk.decode(growPng);
  assert.ok(
    growSdk.memoryByteLength > memBeforeInCall,
    `expected in-call memory.grow (before=${memBeforeInCall}, after=${growSdk.memoryByteLength})`,
  );
  assert.equal(snap2.width, growW);
  assert.equal(snap2.height, growH);
  assert.deepEqual(snap2.pixels, growRgb);
  // Verify earlier returned Uint8Array was NOT corrupted by subsequent calls or memory.grow
  assert.deepEqual(snap1.pixels, snap1Copy);
  growSdk.dispose();

  // Genuine near-capacity multi-MiB fixture: 1024x1024 RGB8 (3 MiB raw) 20-call encode/decode soak!
  const sw = 1024;
  const sh = 1024;
  const bigRgb = new Uint8Array(sw * sh * 3);
  for (let y = 0; y < sh; y++) {
    for (let x = 0; x < sw; x++) {
      const idx = (y * sw + x) * 3;
      bigRgb[idx + 0] = (x >> 2) & 0xff;
      bigRgb[idx + 1] = (y >> 2) & 0xff;
      bigRgb[idx + 2] = ((x + y) >> 3) & 0xff;
    }
  }
  const bigJpeg = fullSdk.encode(bigRgb, sw, sh, AMM_PIX_RGB8, AMM_FMT_JPEG, 75);
  for (let i = 0; i < 20; i++) {
    const dec = fullSdk.decode(bigJpeg);
    assert.equal(dec.width, sw);
    assert.equal(dec.height, sh);
    assert.equal(dec.pixels.length, sw * sh * 3);
  }

  // Test 0 trap sentinel poisoning & instance discard via wrapped export returning 0n
  const trapSdk1 = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
  const origExif = trapSdk1._exports.amm_wasm_exif_orient;
  trapSdk1._exports = { ...trapSdk1._exports, amm_wasm_exif_orient: () => 0n };
  assert.throws(
    () => trapSdk1.exifOrientation(jpegOri6),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_TRAPPED,
  );
  assert.equal(trapSdk1.trapped, true);
  assert.equal(trapSdk1.disposed, true);
  assert.throws(
    () => trapSdk1.decode(pngFixture),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_TRAPPED,
  );
  assert.ok(typeof origExif === 'function');

  // Test WebAssembly.RuntimeError poisoning & instance discard
  const trapSdk2 = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
  trapSdk2._exports = {
    ...trapSdk2._exports,
    amm_wasm_decode: () => {
      throw new WebAssembly.RuntimeError('unreachable');
    },
  };
  assert.throws(
    () => trapSdk2.decode(pngFixture),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_TRAPPED,
  );
  assert.equal(trapSdk2.trapped, true);
  assert.equal(trapSdk2.disposed, true);

  // Test non-RuntimeError (RangeError from V8 Wasm stack overflow) poisoning & instance discard
  const trapSdk3 = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
  trapSdk3._exports = {
    ...trapSdk3._exports,
    amm_wasm_decode: () => {
      throw new RangeError('Maximum call stack size exceeded');
    },
  };
  assert.throws(
    () => trapSdk3.decode(pngFixture),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_TRAPPED,
  );
  assert.equal(trapSdk3.trapped, true);
  assert.equal(trapSdk3.disposed, true);

  // Test _readLastError trap / 0-sentinel poisoning
  const trapSdk4 = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
  trapSdk4._exports = {
    ...trapSdk4._exports,
    amm_wasm_last_error_copy: () => 0n,
  };
  assert.throws(
    () => trapSdk4.decode(new Uint8Array([1, 2, 3, 4, 5, 6, 7, 8])),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_TRAPPED,
  );
  assert.equal(trapSdk4.trapped, true);
  assert.equal(trapSdk4.disposed, true);

  const trapSdk5 = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
  trapSdk5._exports = {
    ...trapSdk5._exports,
    amm_wasm_last_error_copy: () => {
      throw new WebAssembly.RuntimeError('oob in last_error_copy');
    },
  };
  assert.throws(
    () => trapSdk5.decode(new Uint8Array([1, 2, 3, 4, 5, 6, 7, 8])),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_TRAPPED,
  );
  assert.equal(trapSdk5.trapped, true);
  assert.equal(trapSdk5.disposed, true);

  assert.throws(
    () => new AlienMediaWasm(decodeBytes, null),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_INVALID_ARG,
  );

  // WebP-LL small exact maxOutputBytes (80 B accepts 1x1 44 B output; 20 B rejects with LIMIT_EXCEEDED).
  {
    const px1 = new Uint8Array([10, 20, 30, 255]);
    const wllSmall = fullSdk.encode(px1, 1, 1, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 75, {
      maxOutputBytes: 80,
    });
    assert.ok(wllSmall.length > 0 && wllSmall.length <= 80);
    assert.throws(
      () => fullSdk.encode(px1, 1, 1, AMM_PIX_RGBA8, AMM_FMT_WEBP_LL, 75, { maxOutputBytes: 20 }),
      (err) => err instanceof AlienMediaError && err.code === AMM_ERR_LIMIT_EXCEEDED,
    );
  }

  // Test unexpected positive/out-of-range status codes poison & discard the Wasm instance!
  for (const [fnName, retVal, callFn] of [
    ['amm_wasm_exif_orient', 9n, (s) => s.exifOrientation(jpegOri6)],
    ['amm_wasm_decode', 2n, (s) => s.decode(pngFixture)],
    ['amm_wasm_decode', -99n, (s) => s.decode(pngFixture)],
  ]) {
    const trapBadRc = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
    trapBadRc._exports = { ...trapBadRc._exports, [fnName]: () => retVal };
    assert.throws(
      () => callFn(trapBadRc),
      (err) => err instanceof AlienMediaError && err.code === AMM_ERR_TRAPPED,
    );
    assert.equal(trapBadRc.trapped, true);
    assert.equal(trapBadRc.disposed, true);
  }

  // R581: encode and cameraGrade poison on positive statuses other than 1; TRAPPED/SHUTDOWN statuses poison too.
  for (const [prof, fnName, retVal, callFn] of [
    [1, 'amm_wasm_encode', 2n, (s) => s.encode(new Uint8Array([1, 2, 3, 4]), 1, 1, AMM_PIX_RGBA8, AMM_FMT_PNG, 75)],
    [1, 'amm_wasm_camera_grade', 2n, (s) => s.cameraGrade(new Uint8Array(6), 2, 2, 2, 2, 2, 2, 0, 1)],
    [0, 'amm_wasm_decode', -8n, (s) => s.decode(pngFixture)],
    [0, 'amm_wasm_decode', -9n, (s) => s.decode(pngFixture)],
    [0, 'amm_wasm_exif_orient', -8n, (s) => s.exifOrientation(jpegOri6)],
  ]) {
    const sdkR581 = new AlienMediaWasm(prof === 1 ? fullBytes : decodeBytes, { expectedProfile: prof });
    sdkR581._exports = { ...sdkR581._exports, [fnName]: () => retVal };
    assert.throws(
      () => callFn(sdkR581),
      (err) => err instanceof AlienMediaError && err.code === AMM_ERR_TRAPPED,
    );
    assert.equal(sdkR581.trapped, true);
    assert.equal(sdkR581.disposed, true);
  }
  {
    const sdkR581 = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
    sdkR581._exports = { ...sdkR581._exports, amm_wasm_decode: () => -3n };
    assert.throws(
      () => sdkR581.decode(pngFixture),
      (err) => err instanceof AlienMediaError && err.code === AMM_ERR_LIMIT_EXCEEDED,
    );
    assert.equal(sdkR581.trapped, false);
    sdkR581.dispose();
  }

  fullSdk.dispose();
}

// =========================================================================
// 4. Wave 12 raw Wasm + JS bridge tests: probe, decodeRegion, extractMeta
//    (0 imports, 22/28 exports, overlap rejection, OOB trap, exact-fit, size-discovery!)
// =========================================================================
{
  const decW12 = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
  assert.throws(
    () => decW12.probe(pngFixture),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_PROFILE_DISABLED,
  );
  assert.throws(
    () => decW12.decodeRegion(pngFixture, 0, 0, 2, 2),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_PROFILE_DISABLED,
  );
  assert.throws(
    () => decW12.extractMeta(jpegOri6),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_PROFILE_DISABLED,
  );
  decW12.dispose();

  const w12 = new AlienMediaWasm(fullBytes, { expectedProfile: 1 });
  // 4a. probe() across PNG, JPEG (EXIF ori=6), WebP-LL, WebP-VP8
  const pPng = w12.probe(pngFixture);
  assert.equal(pPng.format, AMM_FMT_PNG);
  assert.equal(pPng.width, W);
  assert.equal(pPng.height, H);
  assert.equal(pPng.channels, 4);
  assert.equal(pPng.bitDepth, 8);
  assert.equal(pPng.interlaced, false);
  assert.equal(pPng.progressive, false);
  assert.equal(pPng.orientation, 1);

  const pJpg = w12.probe(jpegOri6);
  assert.equal(pJpg.format, AMM_FMT_JPEG);
  assert.equal(pJpg.width, W);
  assert.equal(pJpg.height, H);
  assert.equal(pJpg.channels, 3);
  assert.equal(pJpg.bitDepth, 8);
  assert.equal(pJpg.progressive, false);
  assert.equal(pJpg.orientation, 6);

  const pWll = w12.probe(webpLlFixture);
  assert.equal(pWll.format, AMM_FMT_WEBP_LL);
  assert.equal(pWll.width, W);
  assert.equal(pWll.height, H);

  const pVp8 = w12.probe(webpVp8Fixture);
  assert.equal(pVp8.format, AMM_FMT_WEBP_VP8);
  assert.equal(pVp8.width, W);
  assert.equal(pVp8.height, H);
  assert.equal(pVp8.channels, 3);

  // 4b. decodeRegion() exact pixel match vs full decode slice
  const roiPng = w12.decodeRegion(pngFixture, 2, 1, 5, 3);
  assert.equal(roiPng.width, 5);
  assert.equal(roiPng.height, 3);
  assert.equal(roiPng.channels, 4);
  assert.equal(roiPng.orientation, 1);
  assert.equal(roiPng.orientationApplied, false);
  for (let y = 0; y < 3; y++) {
    for (let x = 0; x < 5; x++) {
      const srcOff = ((y + 1) * W + (x + 2)) * 4;
      const dstOff = (y * 5 + x) * 4;
      for (let c = 0; c < 4; c++) {
        assert.equal(roiPng.pixels[dstOff + c], rgbaPixels[srcOff + c]);
      }
    }
  }

  // 4c. extractMeta() on JPEG with EXIF, JPEG with EXIF+XMP, and PNG without metadata
  const mJpg = w12.extractMeta(jpegOri6);
  assert.equal(mJpg.icc, null);
  assert.ok(mJpg.exif instanceof Uint8Array && mJpg.exif.length >= 26);
  assert.equal(mJpg.exif[0], 0x49); // 'I'
  assert.equal(mJpg.exif[1], 0x49); // 'I'
  assert.equal(mJpg.exif[2], 0x2a);
  assert.equal(mJpg.xmp, null);
  assert.equal(mJpg.hasIcc, false);
  assert.equal(mJpg.hasExif, true);
  assert.equal(mJpg.hasXmp, false);
  assert.equal(mJpg.totalBytes, mJpg.exif.length);
  assert.equal(mJpg.xmpText, null);

  // Inject APP1 XMP segment right after JPEG SOI
  const xmpNs = new TextEncoder().encode('http://ns.adobe.com/xap/1.0/\0');
  const xmpXml = '<x:xmpmeta xmlns:x="adobe:ns:meta/">AlienMediaW14</x:xmpmeta>';
  const xmpPayload = new TextEncoder().encode(xmpXml);
  const xmpSegLen = 2 + xmpNs.length + xmpPayload.length;
  const jpegOri6Xmp = new Uint8Array(2 + 2 + xmpSegLen + (jpegOri6.length - 2));
  jpegOri6Xmp[0] = 0xff;
  jpegOri6Xmp[1] = 0xd8;
  jpegOri6Xmp[2] = 0xff;
  jpegOri6Xmp[3] = 0xe1;
  jpegOri6Xmp[4] = (xmpSegLen >> 8) & 0xff;
  jpegOri6Xmp[5] = xmpSegLen & 0xff;
  jpegOri6Xmp.set(xmpNs, 6);
  jpegOri6Xmp.set(xmpPayload, 6 + xmpNs.length);
  jpegOri6Xmp.set(jpegOri6.subarray(2), 6 + xmpNs.length + xmpPayload.length);
  const mJpgXmp = w12.extractMeta(jpegOri6Xmp);
  assert.equal(mJpgXmp.hasExif, true);
  assert.equal(mJpgXmp.hasXmp, true);
  assert.equal(mJpgXmp.hasIcc, false);
  assert.equal(mJpgXmp.xmpText, xmpXml);
  assert.equal(mJpgXmp.totalBytes, mJpgXmp.exif.length + mJpgXmp.xmp.length);

  const mPng = w12.extractMeta(pngFixture);
  assert.equal(mPng.icc, null);
  assert.equal(mPng.exif, null);
  assert.equal(mPng.xmp, null);
  assert.equal(mPng.hasIcc, false);
  assert.equal(mPng.hasExif, false);
  assert.equal(mPng.hasXmp, false);
  assert.equal(mPng.totalBytes, 0);
  assert.equal(mPng.xmpText, null);

  // 4d. JS bridge automatic size-discovery retry when outCap is tiny (4 bytes)
  const tinyOut = new AlienMediaWasm(fullBytes, { expectedProfile: 1, inCap: 65536, outCap: 4 });
  const roiRetry = tinyOut.decodeRegion(pngFixture, 2, 1, 5, 3);
  assert.deepEqual(roiRetry.pixels, roiPng.pixels);
  const metaRetry = tinyOut.extractMeta(jpegOri6);
  assert.deepEqual(metaRetry.exif, mJpg.exif);
  tinyOut.dispose();
  w12.dispose();

  // 4e. Raw Wasm32 Wave 12 exports: overlap rejection, exact-fit, size-discovery (0 writes to out_ptr), OOB trap
  const rawW12 = new WebAssembly.Instance(new WebAssembly.Module(fullBytes), {});
  const e = rawW12.exports;
  assert.equal(e.alien_lib_init(), 0);
  const inPtr = Number(e.alien_wasm_alloc(65536)) >>> 0;
  const outPtr = Number(e.alien_wasm_alloc(65536)) >>> 0;
  const meta8Ptr = Number(e.alien_wasm_alloc(32)) >>> 0;
  new Uint8Array(e.memory.buffer, inPtr, pngFixture.length).set(pngFixture);

  // Overlap rejection: out_meta8 overlaps in_ptr
  assert.equal(
    e.amm_wasm_probe(inPtr, BigInt(pngFixture.length), inPtr),
    BigInt(-AMM_ERR_INVALID_ARG),
  );
  assert.equal(
    e.amm_wasm_decode_region(inPtr, BigInt(pngFixture.length), 0n, 0n, 2n, 2n, outPtr, 64n, outPtr),
    BigInt(-AMM_ERR_INVALID_ARG),
  );
  assert.equal(
    e.amm_wasm_extract_meta(inPtr, BigInt(pngFixture.length), outPtr, 64n, outPtr),
    BigInt(-AMM_ERR_INVALID_ARG),
  );

  // Size-discovery & exact-fit for amm_wasm_decode_region (2x2 RGBA = 16 B)
  new Uint8Array(e.memory.buffer, outPtr, 32).fill(0xaa);
  assert.equal(
    e.amm_wasm_decode_region(inPtr, BigInt(pngFixture.length), 0n, 0n, 2n, 2n, outPtr, 15n, meta8Ptr),
    BigInt(-AMM_ERR_LIMIT_EXCEEDED),
  );
  {
    const dv = new DataView(e.memory.buffer, meta8Ptr, 32);
    assert.equal(dv.getUint32(0, true), 2);
    assert.equal(dv.getUint32(4, true), 2);
    assert.equal(dv.getUint32(24, true), 16);
    assert.ok(
      new Uint8Array(e.memory.buffer, outPtr, 32).every((b) => b === 0xaa),
      'decode_region -LIMIT_EXCEEDED must perform zero writes to out_ptr',
    );
  }
  assert.equal(
    e.amm_wasm_decode_region(inPtr, BigInt(pngFixture.length), 0n, 0n, 2n, 2n, outPtr, 16n, meta8Ptr),
    1n,
    'decode_region exact-fit (out_cap == 16) must succeed',
  );

  // Size-discovery & exact-fit for amm_wasm_extract_meta on jpegOri6
  new Uint8Array(e.memory.buffer, inPtr, jpegOri6.length).set(jpegOri6);
  new Uint8Array(e.memory.buffer, outPtr, 64).fill(0xbb);
  const exifNeed = mJpg.exif.length;
  assert.equal(
    e.amm_wasm_extract_meta(inPtr, BigInt(jpegOri6.length), outPtr, BigInt(exifNeed - 1), meta8Ptr),
    BigInt(-AMM_ERR_LIMIT_EXCEEDED),
  );
  {
    const dv = new DataView(e.memory.buffer, meta8Ptr, 16);
    assert.equal(dv.getUint32(0, true), 0);
    assert.equal(dv.getUint32(4, true), exifNeed);
    assert.equal(dv.getUint32(8, true), 0);
    assert.equal(dv.getUint32(12, true), exifNeed);
    assert.ok(
      new Uint8Array(e.memory.buffer, outPtr, 64).every((b) => b === 0xbb),
      'extract_meta -LIMIT_EXCEEDED must perform zero writes to out_ptr',
    );
  }
  assert.equal(
    e.amm_wasm_extract_meta(inPtr, BigInt(jpegOri6.length), outPtr, BigInt(exifNeed), meta8Ptr),
    1n,
    'extract_meta exact-fit must succeed',
  );

  // Repeated size-discovery retries must pass size to alien_wasm_free and reuse the exact freed block (zero leak)
  {
    const mSmall = new AlienMediaWasm(fullBytes, { expectedProfile: 1, inCap: 65536, outCap: 16 });
    const allocs = [];
    const origExports = mSmall._exports;
    mSmall._exports = {
      ...origExports,
      alien_wasm_alloc: (n) => {
        const p = origExports.alien_wasm_alloc(n);
        allocs.push([Number(p) >>> 0, Number(n)]);
        return p;
      },
    };
    try {
      for (let i = 0; i < 3; i += 1) {
        const reg = mSmall.decodeRegion(jpegOri6, 0, 0, 8, 4);
        assert.equal(reg.width, 8);
        assert.equal(reg.height, 4);
        assert.equal(reg.pixels.byteLength, 96);
      }
      assert.equal(allocs.length, 3, 'expected 3 temporary retry allocations');
      assert.equal(allocs[0][0], allocs[1][0], '2nd retry must reuse freed block from 1st retry');
      assert.equal(allocs[1][0], allocs[2][0], '3rd retry must reuse freed block from 2nd retry');
    } finally {
      mSmall._exports = origExports;
      mSmall.dispose();
    }
  }

  // Adversarial trap during size-discovery alien_wasm_alloc in decodeRegion & extractMeta must permanently poison instance.
  for (const op of ['decodeRegion', 'extractMeta']) {
    const mTrap = new AlienMediaWasm(fullBytes, { expectedProfile: 1, inCap: 65536, outCap: 16 });
    const origExports = mTrap._exports;
    mTrap._exports = {
      ...origExports,
      alien_wasm_alloc: () => {
        throw new WebAssembly.RuntimeError('simulated alloc trap');
      },
    };
    try {
      assert.throws(
        () => (op === 'decodeRegion' ? mTrap.decodeRegion(jpegOri6, 0, 0, 8, 4) : mTrap.extractMeta(jpegOri6)),
        (err) => err instanceof AlienMediaError && err.code === AMM_ERR_TRAPPED,
        `${op} alloc trap must throw AlienMediaError(AMM_ERR_TRAPPED)`,
      );
      mTrap._exports = origExports;
      assert.throws(
        () => mTrap.probe(jpegOri6),
        (err) => err instanceof AlienMediaError && err.code === AMM_ERR_TRAPPED,
        `${op} alloc trap must permanently poison instance`,
      );
    } finally {
      mTrap._exports = origExports;
      mTrap.dispose();
    }
  }

  // Live OOB trap (0n sentinel) on all Wave 12 + Wave 13 exports
  const oobPtr = e.memory.buffer.byteLength - 1;
  assert.equal(e.amm_wasm_probe(oobPtr, 2n, meta8Ptr), 0n);
  assert.equal(e.amm_wasm_decode_region(oobPtr, 2n, 0n, 0n, 1n, 1n, outPtr, 64n, meta8Ptr), 0n);
  assert.equal(e.amm_wasm_extract_meta(oobPtr, 2n, outPtr, 64n, meta8Ptr), 0n);
  assert.equal(e.amm_wasm_decode_thumbnail(oobPtr, 2n, 8n, 8n, 1n, outPtr, 64n, meta8Ptr), 0n);
}

// ---------------------------------------------------------------------------
// 5. Wave 13 amm_wasm_decode_thumbnail contract & high-level decodeThumbnail
// ---------------------------------------------------------------------------
{
  // Decode-only profile must throw AMM_ERR_PROFILE_DISABLED on decodeThumbnail
  const mDec = new AlienMediaWasm(decodeBytes, { expectedProfile: 0 });
  assert.throws(
    () => mDec.decodeThumbnail(jpegOri6, 8, 8),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_PROFILE_DISABLED,
  );
  mDec.dispose();

  // High-level decodeThumbnail with autoOrient=true and autoOrient=false + size-discovery retry
  const mFull = new AlienMediaWasm(fullBytes, { expectedProfile: 1, inCap: 65536, outCap: 16 });
  const thAuto = mFull.decodeThumbnail(jpegOri6, 8, 8, { autoOrient: true });
  assert.ok(thAuto.width >= 1 && thAuto.width <= 8);
  assert.ok(thAuto.height >= 1 && thAuto.height <= 8);
  assert.equal(thAuto.orientation, 6);
  assert.equal(thAuto.orientationApplied, true);
  assert.equal(thAuto.pixels.byteLength, thAuto.width * thAuto.height * thAuto.channels);

  const thRaw = mFull.decodeThumbnail(jpegOri6, 8, 8, { autoOrient: false });
  assert.equal(thRaw.width, thAuto.height);
  assert.equal(thRaw.height, thAuto.width);
  assert.equal(thRaw.orientation, 6);
  assert.equal(thRaw.orientationApplied, false);

  // Strict options validation on decodeThumbnail (matching encodeWireLimits)
  assert.throws(
    () => mFull.decodeThumbnail(jpegOri6, 8, 8, null),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_INVALID_ARG,
  );
  assert.throws(
    () => mFull.decodeThumbnail(jpegOri6, 8, 8, { autoOrient: 'false' }),
    (err) => err instanceof AlienMediaError && err.code === AMM_ERR_INVALID_ARG,
  );
  mFull.dispose();

  // Raw Wasm32 contract checks: invalid span no-write, >256 MiB (-1 no-write), post-span invalid flags/dims (-1 zeroed),
  // out_cap < required_bytes (-3 with required_bytes > 0 at +24), and +1 success.
  const inst = new WebAssembly.Instance(new WebAssembly.Module(fullBytes), {});
  const e = inst.exports;
  assert.equal(Number(e.alien_lib_init()), 0);
  const inPtr = Number(e.alien_wasm_alloc(65536)) >>> 0;
  const outPtr = Number(e.alien_wasm_alloc(65536)) >>> 0;
  const meta8Ptr = Number(e.alien_wasm_alloc(32)) >>> 0;
  new Uint8Array(e.memory.buffer, inPtr, jpegOri6.length).set(jpegOri6);

  // Overlapping out_ptr / meta8Ptr -> -1 with ZERO bytes written to meta8Ptr
  new Uint8Array(e.memory.buffer, meta8Ptr, 32).fill(0xaa);
  assert.equal(
    e.amm_wasm_decode_thumbnail(inPtr, BigInt(jpegOri6.length), 8n, 8n, 1n, meta8Ptr, 32n, meta8Ptr),
    -1n,
  );
  assert.ok(new Uint8Array(e.memory.buffer, meta8Ptr, 32).every((b) => b === 0xaa));

  // > 256 MiB input -> -1 with ZERO bytes written to meta8Ptr
  new Uint8Array(e.memory.buffer, meta8Ptr, 32).fill(0xbb);
  assert.equal(
    e.amm_wasm_decode_thumbnail(inPtr, 268435457n, 8n, 8n, 1n, outPtr, 65536n, meta8Ptr),
    -1n,
  );
  assert.ok(new Uint8Array(e.memory.buffer, meta8Ptr, 32).every((b) => b === 0xbb));

  // Post-span invalid flags=2 -> -1 with meta8Ptr zeroed
  new Uint8Array(e.memory.buffer, meta8Ptr, 32).fill(0xcc);
  assert.equal(
    e.amm_wasm_decode_thumbnail(inPtr, BigInt(jpegOri6.length), 8n, 8n, 2n, outPtr, 65536n, meta8Ptr),
    -1n,
  );
  assert.ok(new Uint8Array(e.memory.buffer, meta8Ptr, 32).every((b) => b === 0));

  // Post-span invalid max_w=0 -> -1 with meta8Ptr zeroed
  new Uint8Array(e.memory.buffer, meta8Ptr, 32).fill(0xdd);
  assert.equal(
    e.amm_wasm_decode_thumbnail(inPtr, BigInt(jpegOri6.length), 0n, 8n, 1n, outPtr, 65536n, meta8Ptr),
    -1n,
  );
  assert.ok(new Uint8Array(e.memory.buffer, meta8Ptr, 32).every((b) => b === 0));

  // out_cap < required_bytes -> -3 with required_bytes > 0 at +24
  assert.equal(
    e.amm_wasm_decode_thumbnail(inPtr, BigInt(jpegOri6.length), 8n, 8n, 1n, outPtr, 4n, meta8Ptr),
    -3n,
  );
  const dvNeed = new DataView(e.memory.buffer, meta8Ptr, 32);
  const reqBytes = dvNeed.getUint32(24, true);
  assert.ok(reqBytes > 4);

  // Success -> +1
  assert.equal(
    e.amm_wasm_decode_thumbnail(inPtr, BigInt(jpegOri6.length), 8n, 8n, 1n, outPtr, BigInt(reqBytes), meta8Ptr),
    1n,
  );

  // Live 64 MiB + 1 input-limit test -> -3 with meta8Ptr zeroed (no trap)
  const bigLen = 67108865;
  const bigPtr = Number(e.alien_wasm_alloc(bigLen)) >>> 0;
  assert.ok(bigPtr > 0);
  new Uint8Array(e.memory.buffer, meta8Ptr, 32).fill(0xee);
  assert.equal(
    e.amm_wasm_decode_thumbnail(bigPtr, BigInt(bigLen), 8n, 8n, 1n, outPtr, 65536n, meta8Ptr),
    -3n,
  );
  assert.ok(new Uint8Array(e.memory.buffer, meta8Ptr, 32).every((b) => b === 0));

  // 258-APP15 + EXIF-6 orientation-parity test (single source of truth: >256 pre-SOS segments caps EXIF parsing -> ori=1)
  {
    const app15 = new Uint8Array([0xff, 0xef, 0x00, 0x02]);
    const chunks = [jpegOri6.subarray(0, 2)];
    for (let i = 0; i < 258; i++) chunks.push(app15);
    chunks.push(jpegOri6.subarray(2));
    const totalLen = chunks.reduce((s, c) => s + c.length, 0);
    const jpeg258 = new Uint8Array(totalLen);
    let pos = 0;
    for (const c of chunks) {
      jpeg258.set(c, pos);
      pos += c.length;
    }
    const mPar = new AlienMediaWasm(fullBytes, { expectedProfile: 1 });
    const th258 = mPar.decodeThumbnail(jpeg258, 8, 8, { autoOrient: true });
    assert.equal(th258.orientation, 1);
    assert.equal(th258.orientationApplied, false);
    mPar.dispose();
  }

  // Legacy 27-export W12 manifest loader test (no amm_wasm_decode_thumbnail -> loads cleanly, decodeThumbnail throws PROFILE_DISABLED)
  {
    const encUleb = (n) => {
      const out = [];
      let v = n >>> 0;
      do {
        let b = v & 0x7f;
        v >>>= 7;
        if (v) b |= 0x80;
        out.push(b);
      } while (v);
      return out;
    };
    const sec = (id, body) => [id, ...encUleb(body.length), ...body];
    const fnNames = FULL_W12_EXPORTS.filter((nm) => nm !== 'memory');
    // Types: 0: ()->i32, 1: ()->i64, 2: (i32)->i32
    const typeSec = sec(1, [3, 0x60, 0, 1, 0x7f, 0x60, 0, 1, 0x7e, 0x60, 1, 0x7f, 1, 0x7f]);
    const funcTypes = fnNames.map((nm) =>
      nm === 'amm_profile_level' || nm === 'alien_lib_thread_trim'
        ? 1
        : nm === 'alien_wasm_alloc' || nm === 'alien_gc_stats'
          ? 2
          : 0,
    );
    const funcSec = sec(3, [...encUleb(funcTypes.length), ...funcTypes]);
    const memSec = sec(5, [1, 0, 64]); // 4 MiB linear memory
    // Mutable i32 global 0 = bump ptr starting at 1024
    const globSec = sec(6, [1, 0x7f, 0x01, 0x41, 0x80, 0x08, 0x0b]);
    const expEntries = [
      [...'memory'].map((c) => c.charCodeAt(0)),
      ...fnNames.map((nm) => [...nm].map((c) => c.charCodeAt(0))),
    ];
    const expBody = [...encUleb(expEntries.length)];
    expBody.push(...encUleb(expEntries[0].length), ...expEntries[0], 0x02, 0x00);
    for (let i = 0; i < fnNames.length; i++) {
      const nb = expEntries[i + 1];
      expBody.push(...encUleb(nb.length), ...nb, 0x00, ...encUleb(i));
    }
    const expSec = sec(7, expBody);
    const codeBodies = fnNames.map((nm) => {
      if (nm === 'amm_profile_level') return [4, 0, 0x42, 0x01, 0x0b]; // i64.const 1
      if (nm === 'alien_lib_thread_trim') return [4, 0, 0x42, 0x00, 0x0b]; // i64.const 0
      if (nm === 'alien_wasm_alloc') {
        // local 1 = old ptr; global.set 0 (old + ((size + 15) & ~15)); return old
        const body = [
          1, 1, 0x7f, // 1 local i32 (idx 1)
          0x23, 0x00, // global.get 0
          0x22, 0x01, // local.tee 1
          0x20, 0x00, // local.get 0
          0x41, 0x0f, 0x6a, // + 15
          0x41, 0x70, 0x71, // & -16
          0x6a, // + old
          0x24, 0x00, // global.set 0
          0x20, 0x01, // local.get 1
          0x0b,
        ];
        return [...encUleb(body.length), ...body];
      }
      return [4, 0, 0x41, 0x00, 0x0b]; // i32.const 0
    });
    const codeSec = sec(10, [...encUleb(codeBodies.length), ...codeBodies.flat()]);
    const w12Bytes = new Uint8Array([
      0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
      ...typeSec, ...funcSec, ...memSec, ...globSec, ...expSec, ...codeSec,
    ]);
    const mW12 = new AlienMediaWasm(w12Bytes, { expectedProfile: 1, inCap: 16, outCap: 16 });
    assert.equal(mW12.profileLevel, 1);
    assert.throws(
      () => mW12.decodeThumbnail(jpegOri6, 8, 8),
      (err) => err instanceof AlienMediaError && err.code === AMM_ERR_PROFILE_DISABLED,
    );
    mW12.dispose();

    // Negative test 1: pre-alien_gc_stats 26-export W12 module must fail closed
    const preGcFnNames = fnNames.filter((nm) => nm !== 'alien_gc_stats');
    const preGcFuncTypes = preGcFnNames.map((nm) =>
      nm === 'amm_profile_level' || nm === 'alien_lib_thread_trim'
        ? 1
        : nm === 'alien_wasm_alloc'
          ? 2
          : 0,
    );
    const preGcFuncSec = sec(3, [...encUleb(preGcFuncTypes.length), ...preGcFuncTypes]);
    const preGcExpBody = [...encUleb(preGcFnNames.length + 1)];
    const memNameB = [...'memory'].map((c) => c.charCodeAt(0));
    preGcExpBody.push(...encUleb(memNameB.length), ...memNameB, 0x02, 0x00);
    for (let i = 0; i < preGcFnNames.length; i++) {
      const nb = [...preGcFnNames[i]].map((c) => c.charCodeAt(0));
      preGcExpBody.push(...encUleb(nb.length), ...nb, 0x00, ...encUleb(i));
    }
    const preGcBodies = preGcFnNames.map((nm) => {
      if (nm === 'amm_profile_level') return [4, 0, 0x42, 0x01, 0x0b];
      if (nm === 'alien_lib_thread_trim') return [4, 0, 0x42, 0x00, 0x0b];
      if (nm === 'alien_wasm_alloc') return [4, 0, 0x41, 0x00, 0x0b];
      return [4, 0, 0x41, 0x00, 0x0b];
    });
    const preGcBytes = new Uint8Array([
      0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
      ...typeSec, ...preGcFuncSec, ...memSec, ...globSec,
      ...sec(7, preGcExpBody), ...sec(10, [...encUleb(preGcBodies.length), ...preGcBodies.flat()]),
    ]);
    assert.throws(
      () => new AlienMediaWasm(preGcBytes, { expectedProfile: 1 }),
      (err) => err instanceof AlienMediaError && err.code === AMM_ERR_INVALID_ARG,
      'pre-alien_gc_stats 26-export W12 binary must fail closed',
    );

    // Negative test 2: wrong export kind (alien_gc_stats exported as memory instead of function) must fail closed
    const badKindExpBody = [...encUleb(fnNames.length + 1)];
    badKindExpBody.push(...encUleb(memNameB.length), ...memNameB, 0x02, 0x00);
    for (let i = 0; i < fnNames.length; i++) {
      const nb = [...fnNames[i]].map((c) => c.charCodeAt(0));
      const kindByte = fnNames[i] === 'alien_gc_stats' ? 0x02 : 0x00;
      const idx = fnNames[i] === 'alien_gc_stats' ? 0 : i;
      badKindExpBody.push(...encUleb(nb.length), ...nb, kindByte, ...encUleb(idx));
    }
    const badKindBytes = new Uint8Array([
      0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
      ...typeSec, ...funcSec, ...memSec, ...globSec,
      ...sec(7, badKindExpBody), ...codeSec,
    ]);
    assert.throws(
      () => new AlienMediaWasm(badKindBytes, { expectedProfile: 1 }),
      (err) => err instanceof AlienMediaError && err.code === AMM_ERR_INVALID_ARG,
      'wrong export kind for alien_gc_stats must fail closed',
    );

    // Negative test 3: O(1) length reject on huge export list (2000 exports) without sorting
    const manyCount = 2000;
    const manyTypeSec = sec(1, [1, 0x60, 0, 0]);
    const manyFuncSec = sec(3, [1, 0]);
    const manyExpBody = [...encUleb(manyCount)];
    for (let i = 0; i < manyCount; i++) {
      const nm = `x${i}`;
      const nb = [...nm].map((c) => c.charCodeAt(0));
      manyExpBody.push(...encUleb(nb.length), ...nb, 0x00, 0x00);
    }
    const manyCodeSec = sec(10, [1, 2, 0, 0x0b]);
    const manyBytes = new Uint8Array([
      0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
      ...manyTypeSec, ...manyFuncSec, ...sec(7, manyExpBody), ...manyCodeSec,
    ]);
    assert.throws(
      () => new AlienMediaWasm(manyBytes),
      (err) => err instanceof AlienMediaError && err.code === AMM_ERR_INVALID_ARG,
      'oversized export list must fail closed in O(1)',
    );
  }
}

// Source-level :on-error contract lint across all 4 lib/media_ffi_* files (prevents silent drift under --strict-c-abi).
{
  const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../..');
  const ffiFiles = [
    'lib/media_ffi_decode_wasm.aln',
    'lib/media_ffi_full_wasm.aln',
    'lib/media_ffi_decode_native.aln',
    'lib/media_ffi_full_native.aln',
  ];
  let checked = 0;
  for (const rel of ffiFiles) {
    const abs = path.join(repoRoot, rel);
    if (!fs.existsSync(abs)) continue;
    const src = fs.readFileSync(abs, 'utf8');
    const declRe = /\(export-c\s+"(amm_[^"]+)"[\s\S]*?->\s+i64([^)]*)\)/g;
    let m;
    while ((m = declRe.exec(src)) !== null) {
      const name = m[1];
      const tail = m[2].trim();
      checked++;
      if (name === 'amm_profile_level' || name === 'amm_wasm_last_error_len') {
        assert.equal(tail, '', `${rel}: ${name} must omit :on-error (uses strict -1 default)`);
      } else if (name === 'amm_wasm_last_error_copy') {
        assert.equal(tail, ':on-error -8', `${rel}: ${name} must declare :on-error -8`);
      } else {
        assert.equal(tail, ':on-error 0', `${rel}: ${name} must declare :on-error 0`);
      }
    }
  }
  assert.equal(checked, 28, `expected 28 amm_* export-c declarations across 4 FFI files, got ${checked}`);
}

// Verify frozen format constants 1..7
assert.deepEqual(
  [AMM_FMT_PNG, AMM_FMT_WEBP_LL, AMM_FMT_WEBP_VP8, AMM_FMT_JPEG, AMM_FMT_GIF, AMM_FMT_BMP, AMM_FMT_WEBP_ANIM],
  [1, 2, 3, 4, 5, 6, 7],
);

if (process.platform !== 'darwin') {
  console.log('[SKIP] Mobile Safari iOS Simulator: macOS/Xcode simulator tools unavailable');
}

// Verify frozen error-code constants 0..9
assert.deepEqual(
  [
    AMM_OK,
    AMM_ERR_INVALID_ARG,
    AMM_ERR_UNSUPPORTED_FORMAT,
    AMM_ERR_LIMIT_EXCEEDED,
    AMM_ERR_CORRUPT_INPUT,
    AMM_ERR_OOM,
    AMM_ERR_ENCODE_FAILED,
    AMM_ERR_PROFILE_DISABLED,
    AMM_ERR_TRAPPED,
    AMM_ERR_SHUTDOWN,
  ],
  [0, 1, 2, 3, 4, 5, 6, 7, 8, 9],
);

console.log('AMM_WEB_SDK_ALL_OK');
